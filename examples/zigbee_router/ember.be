# EZSP host for a Silicon Labs EFR32 radio with NCP firmware (the "Zigbee coordinator" firmware of EmberZNet 7.4 / 8.x:
# EZSP 13 and newer), as a module for other scripts:
#
#   import sys
#   sys.path().push("/be")       # SLZB-OS without the built-in module: this file uploaded as ember.be
#   import ember
#
#   var e = ember.Ember(1)       # radio module number
#   if e.start() ... end
#
# The class speaks ASH (the serial framing of EZSP: CRC, byte stuffing, acknowledgements, retransmissions) and EZSP
# commands over ZB.writeBytes() / ZB.readBytes(). The script has to hold the radio (ZB.suspend(chip, true)).
#
# The radio expects an acknowledgement of every frame it sends: about 10 s after the first one nobody acknowledged it
# gives the link up (its Zigbee stack keeps running) and takes commands again only after start(). So the script keeps
# calling poll() or wait() - never SLZB.delay() or another call that waits long - while it talks to the radio.
#
# idle: a function the class calls while one of its methods waits for the radio (an app serves its page from it). It
# must not call this class.

var ember = module("ember")

class Ember
  var chip
  var ver                # EZSP protocol version of the radio (nil before start())
  var stack              # its stack version, e.g. 0x7450 = EmberZNet 7.4.5.0
  var failed             # the link is lost: the radio reported a fatal error or stopped answering. start() again
  var error              # why: text
  var dropped            # callbacks lost because nobody took them (the queue holds CB_MAX)
  var idle               # function called while a method waits for the radio, nil = none

  var _cbs               # callbacks waiting for poll(): [id, data]
  var _rnd, _crcTab      # ASH pseudo-random sequence, CRC table
  var _frame, _esc, _bad # the frame being received (unstuffed), an escape byte came, garbage until the next flag
  var _rxNext            # frame number expected next from the radio (= the ack number we send)
  var _reject            # a NAK was sent, the frame it asked for did not come yet
  var _txNum             # frame number of our next DATA frame
  var _tx, _txFrm        # our last DATA frame (EZSP bytes) and its frame number
  var _txWait            # ... is not acknowledged yet
  var _txAt, _txTries
  var _seq               # EZSP sequence number of the next command
  var _wantSeq, _wantId  # the command in flight
  var _rsp               # its response: bytes, false = refused by the radio
  var _rstack            # reset code of the last RSTACK, nil = none since start() began

  static VERSION = 3
  static CB_MAX = 32
  static ACK_MS = 800              # resend a DATA frame the radio did not acknowledge
  # the pause between two looks at an idle UART while waiting for callbacks: the radio waits 0.4 s or more for the
  # acknowledgement of a frame of its own. Shorter pauses cost CPU for nothing (5 ms: 12 % of a core on an ESP32-S3)
  static POLL_MS = 50
  static TX_TRIES = 3
  static EZSP_MIN = 13

  # EZSP frame ids
  static VERSION_CMD = 0x0000
  static ADD_ENDPOINT = 0x0002
  static NETWORK_INIT = 0x0017
  static NETWORK_STATE = 0x0018
  static STACK_STATUS_HANDLER = 0x0019
  static START_SCAN = 0x001A
  static NETWORK_FOUND_HANDLER = 0x001B
  static SCAN_COMPLETE_HANDLER = 0x001C
  static JOIN_NETWORK = 0x001F
  static LEAVE_NETWORK = 0x0020
  static CHILD_JOIN_HANDLER = 0x0023
  static GET_EUI64 = 0x0026
  static GET_NODE_ID = 0x0027
  static GET_NETWORK_PARAMETERS = 0x0028
  static GET_PARENT_CHILD_PARAMETERS = 0x0029
  static SEND_UNICAST = 0x0034
  static MESSAGE_SENT_HANDLER = 0x003F
  static INCOMING_MESSAGE_HANDLER = 0x0045
  static SET_CONFIGURATION_VALUE = 0x0053
  static INVALID_COMMAND = 0x0058
  static SET_INITIAL_SECURITY_STATE = 0x0068
  static UPDATE_TC_LINK_KEY = 0x006C
  static GET_NEIGHBOR = 0x0079
  static NEIGHBOR_COUNT = 0x007A
  static ZIGBEE_KEY_ESTABLISHMENT_HANDLER = 0x009B
  static SET_VALUE = 0x00AB

  # status of a command / of the stack (status()): the same numbers for every EZSP version
  static OK = 0x00
  static NETWORK_UP = 0x15
  static NETWORK_DOWN = 0x16
  static NOT_JOINED = 0x17
  static NO_BEACONS = 0x18

  # node types
  static COORDINATOR = 1
  static ROUTER = 2

  # networkState()
  static NO_NETWORK = 0
  static JOINING = 1
  static JOINED = 2
  static JOINED_NO_PARENT = 3
  static LEAVING = 4

  def init(chip)
    self.chip = chip
    self.failed = true
    self.error = "not started"
    self.dropped = 0
    self._cbs = []

    # CRC-16 CCITT (polynomial 0x1021), four bits a step
    self._crcTab = [0x0000, 0x1021, 0x2042, 0x3063, 0x4084, 0x50A5, 0x60C6, 0x70E7,
                    0x8108, 0x9129, 0xA14A, 0xB16B, 0xC18C, 0xD1AD, 0xE1CE, 0xF1EF]

    # the bytes the data field of a DATA frame is XORed with (ASH "randomization")
    var r = bytes()
    var v = 0x42
    for i: 0 .. 255
      r.add(v, 1)
      v = (v & 1) ? ((v >> 1) ^ 0xB8) : (v >> 1)
    end
    self._rnd = r

    self._reset()
  end

  # ---- ASH ----

  def _reset()
    self._frame = bytes()
    self._esc = false
    self._bad = false
    self._rxNext = 0
    self._reject = false
    self._txNum = 0
    self._tx = nil
    self._txWait = false
    self._seq = 0
    self._wantId = nil
    self._rsp = nil
    self._rstack = nil
    self._cbs = []
  end

  def _fail(why)
    if !self.failed
      self.failed = true
      self.error = why
    end
    self._txWait = false
  end

  def _crc(b, n)
    var t = self._crcTab
    var c = 0xFFFF
    var i = 0
    while i < n
      var x = b[i]
      c = ((c << 4) & 0xFFFF) ^ t[((c >> 12) ^ (x >> 4)) & 0x0F]
      c = ((c << 4) & 0xFFFF) ^ t[((c >> 12) ^ x) & 0x0F]
      i += 1
    end
    return c
  end

  # body (control byte + data field) + CRC, with byte stuffing and the flag byte, to the radio
  def _write(body)
    import ZB
    body.add(self._crc(body, size(body)), -2)

    var out = bytes()
    var i = 0
    var n = size(body)
    while i < n
      var x = body[i]
      if x == 0x7E || x == 0x7D || x == 0x11 || x == 0x13 || x == 0x18 || x == 0x1A
        out.add(0x7D, 1)
        out.add(x ^ 0x20, 1)
      else
        out.add(x, 1)
      end
      i += 1
    end
    out.add(0x7E, 1)

    ZB.writeBytes(self.chip, out)
  end

  def _ack()
    var b = bytes()
    b.add(0x80 | self._rxNext, 1)
    self._write(b)
  end

  def _nak()
    var b = bytes()
    b.add(0xA0 | self._rxNext, 1)
    self._write(b)
  end

  # our DATA frame, again when resend
  def _sendData(resend)
    var d = self._tx
    var r = self._rnd
    var b = bytes()
    b.add((self._txFrm << 4) | (resend ? 0x08 : 0) | self._rxNext, 1)

    var i = 0
    var n = size(d)
    while i < n
      b.add(d[i] ^ r[i], 1)
      i += 1
    end

    self._write(b)
    self._txAt = SLZB.millis()
  end

  # the radio acknowledged every frame of ours below ackNum
  def _acked(ackNum)
    if self._txWait && ackNum == ((self._txFrm + 1) & 7)
      self._txWait = false
    end
  end

  # an EZSP frame of the radio: seq, frame control (2), frame id (2), data
  def _onEzsp(d)
    var id = d.get(3, 2)
    var data = d[5 .. -1]

    # the response of the command in flight: its sequence number, a response (0x80), no callback (0x18)
    if self._wantId != nil && d[0] == self._wantSeq && (d[1] & 0x98) == 0x80
      if id == self._wantId
        self._rsp = data
        return
      end
      if id == self.INVALID_COMMAND
        self.error = format("command 0x%04X refused by the radio (reason 0x%02X)", self._wantId, size(data) > 0 ? data[0] : 0)
        self._rsp = false
        return
      end
    end

    if size(self._cbs) >= self.CB_MAX
      self._cbs.pop(0)
      self.dropped += 1
    end
    self._cbs.push([id, data])
  end

  # a complete frame without stuffing: control byte, data field, CRC
  def _onFrame(f)
    var n = size(f)
    if n < 3 return end

    if self._crc(f, n - 2) != f.get(n - 2, -2)
      if !self._reject                       # one NAK per burst of errors: the radio sends again from that frame
        self._reject = true
        self._nak()
      end
      return
    end

    var c = f[0]

    if (c & 0x80) == 0                       # DATA
      if n < 8 return end                    # control + EZSP header (5) + CRC
      self._acked(c & 7)

      var frm = (c >> 4) & 7
      if frm != self._rxNext
        if ((frm - self._rxNext) & 7) <= 4   # ahead: a frame was lost
          if !self._reject
            self._reject = true
            self._nak()
          end
        else                                 # a frame taken before: our ACK was lost
          self._ack()
        end
        return
      end

      self._reject = false
      self._rxNext = (frm + 1) & 7
      self._ack()

      var r = self._rnd
      var d = bytes()
      var i = 1
      while i < n - 2
        d.add(f[i] ^ r[i - 1], 1)
        i += 1
      end
      self._onEzsp(d)

    elif (c & 0xE0) == 0x80                  # ACK
      self._acked(c & 7)

    elif (c & 0xE0) == 0xA0                  # NAK: our frame arrived damaged
      if self._txWait && (c & 7) == self._txFrm
        self._sendData(true)
      end

    elif c == 0xC1                           # RSTACK: version, reset code
      self._rstack = n >= 5 ? f[2] : 0

    elif c == 0xC2                           # ERROR: the radio stopped its side of the link
      self._fail(format("the radio reported a fatal error (code 0x%02X)", n >= 5 ? f[2] : 0))
    end
  end

  # the bytes the radio sent since the last call; true when there were any
  def _pump()
    import ZB
    var b = ZB.available(self.chip) > 0 ? ZB.readBytes(self.chip) : nil
    var n = b != nil ? size(b) : 0
    var i = 0

    while i < n
      var x = b[i]
      i += 1

      if x == 0x7E                           # flag: the frame is complete
        var f = self._frame
        var bad = self._bad
        self._frame = bytes()
        self._esc = false
        self._bad = false
        if !bad && size(f) > 0 self._onFrame(f) end
      elif x == 0x7D
        self._esc = true
      elif x == 0x11 || x == 0x13            # XON / XOFF
      elif x == 0x18                         # substitute: the radio saw a line error
        self._bad = true
      elif x == 0x1A                         # cancel
        self._frame = bytes()
        self._esc = false
        self._bad = false
      elif size(self._frame) < 220
        self._frame.add(self._esc ? (x ^ 0x20) : x, 1)
        self._esc = false
      else
        self._bad = true
      end
    end

    if self._txWait && SLZB.millis() - self._txAt >= self.ACK_MS
      if self._txTries >= self.TX_TRIES
        self._fail("the radio does not acknowledge commands")
      else
        self._txTries += 1
        self._sendData(true)
      end
    end

    return n > 0
  end

  # nothing came from the radio: the idle function, then a pause of ms
  def _wait(ms)
    if self.idle != nil self.idle() end
    SLZB.delay(ms)
  end

  # ---- link ----

  # restarts the firmware of the radio (its network settings in RAM are gone, a saved network stays) and agrees on the
  # EZSP version. False: no answer, or a firmware older than EZSP 13
  def start()
    import ZB
    self.failed = false
    self.error = nil
    self.ver = nil

    for attempt: 1 .. 5
      self._reset()
      ZB.writeBytes(self.chip, bytes("1AC038BC7E"))            # cancel + RST frame

      var t = SLZB.millis()
      while self._rstack == nil && SLZB.millis() - t < 3000
        if !self._pump() self._wait(5) end
      end
      if self._rstack != nil break end
    end

    if self._rstack == nil
      self._fail("no answer to the reset (not an EZSP firmware?)")
      return false
    end

    self.wait(100)                                             # a radio that was starting anyway answers twice
    self.failed = false
    self._rxNext = 0

    var r = self.cmd(self.VERSION_CMD, bytes("0D"), 2000)
    if r != nil && size(r) >= 4 && r[0] != 0x0D                # the radio names its version: ask again with it
      var v = bytes()
      v.add(r[0], 1)
      r = self.cmd(self.VERSION_CMD, v, 2000)
    end
    if r == nil || size(r) < 4
      self._fail("no answer to the version command")
      return false
    end

    self.ver = r[0]
    self.stack = r.get(2, 2)

    if self.ver < self.EZSP_MIN
      self._fail(format("EZSP %d is too old (EZSP %d or newer needed)", self.ver, self.EZSP_MIN))
      return false
    end
    return true
  end

  # an EZSP command: the data of its response, nil when the radio did not answer within timeout_ms (the link is failed
  # then) or refused the command (error has the reason). Callbacks that come meanwhile wait for poll()
  def cmd(id, params, timeout_ms)
    if self.failed return nil end

    var d = bytes()
    d.add(self._seq, 1)
    d.add(0x0100, 2)                                           # frame control: a command, frame format 1
    d.add(id, 2)
    if params != nil d = d + params end

    self._wantSeq = self._seq
    self._wantId = id
    self._rsp = nil
    self._seq = (self._seq + 1) & 0xFF

    self._tx = d
    self._txFrm = self._txNum
    self._txNum = (self._txNum + 1) & 7
    self._txWait = true
    self._txTries = 0
    self._sendData(false)

    var t = SLZB.millis()
    while self._rsp == nil && !self.failed
      if SLZB.millis() - t >= timeout_ms
        # a command sent before the previous one was answered makes the firmware of the radio stop
        self._fail(format("no answer to command 0x%04X", id))
        break
      end
      if !self._pump() self._wait(2) end
    end

    var r = self._rsp
    self._wantId = nil
    self._rsp = nil
    self._txWait = false

    return r == false ? nil : r
  end

  # the next callback of the radio as [frame id, data], nil when none came within timeout_ms (0: do not wait)
  def poll(timeout_ms)
    var t = SLZB.millis()

    while true
      if size(self._cbs) > 0 return self._cbs.pop(0) end
      if self.failed return nil end

      var got = self._pump()
      if size(self._cbs) > 0 return self._cbs.pop(0) end
      var left = timeout_ms - (SLZB.millis() - t)
      if left <= 0 return nil end
      if !got self._wait(left < self.POLL_MS ? left : self.POLL_MS) end
    end
  end

  # keeps the link running for ms; the callbacks that come wait for poll(). Use it instead of SLZB.delay()
  def wait(ms)
    var t = SLZB.millis()
    while !self.failed && SLZB.millis() - t < ms
      if !self._pump() self._wait(self.POLL_MS) end
    end
  end

  # the callback with this id as its data, nil when it did not come within timeout_ms. Other callbacks stay queued
  def waitFor(id, timeout_ms)
    var t = SLZB.millis()

    while true
      for i: 0 .. size(self._cbs) - 1
        if self._cbs[i][0] == id
          var cb = self._cbs[i]
          self._cbs.remove(i)
          return cb[1]
        end
      end

      if self.failed || SLZB.millis() - t >= timeout_ms return nil end
      if !self._pump() self._wait(self.POLL_MS) end
    end
  end

  # ---- EZSP values ----

  # the status at offset off of a response / callback: one byte up to EZSP 13, four since EZSP 14. The states of the
  # stack come out as the numbers of EZSP 14 (NETWORK_UP, NETWORK_DOWN, NOT_JOINED, NO_BEACONS), nil without the bytes
  def status(r, off)
    if off == nil off = 0 end
    if r == nil return nil end

    if self.ver >= 14
      return size(r) >= off + 4 ? r.get(off, 4) : nil
    end

    if size(r) < off + 1 return nil end
    var s = r[off]
    if s == 0x90 return self.NETWORK_UP end
    if s == 0x91 return self.NETWORK_DOWN end
    if s == 0x93 return self.NOT_JOINED end
    if s == 0xAB return self.NO_BEACONS end
    return s
  end

  # bytes a status takes
  def statusLen()
    return self.ver >= 14 ? 4 : 1
  end

  # the status of a command that answers only a status; nil without an answer
  def _st(id, params, timeout_ms)
    return self.status(self.cmd(id, params, timeout_ms == nil ? 2000 : timeout_ms))
  end

  # ---- EZSP commands ----

  def setConfig(id, value)
    var p = bytes()
    p.add(id, 1)
    p.add(value, 2)
    return self._st(self.SET_CONFIGURATION_VALUE, p)
  end

  # an endpoint of this node; inClusters / outClusters: lists of cluster ids. Before the network starts
  def addEndpoint(ep, profile, device, inClusters, outClusters)
    var p = bytes()
    p.add(ep, 1)
    p.add(profile, 2)
    p.add(device, 2)
    p.add(0, 1)                                                # device version
    p.add(size(inClusters), 1)
    p.add(size(outClusters), 1)
    for c: inClusters p.add(c, 2) end
    for c: outClusters p.add(c, 2) end
    return self._st(self.ADD_ENDPOINT, p)
  end

  # starts the network saved in the radio: OK (NETWORK_UP follows as a stack status), NOT_JOINED when there is none
  def networkInit()
    return self._st(self.NETWORK_INIT, bytes("0000"), 5000)
  end

  # NO_NETWORK, JOINING, JOINED, JOINED_NO_PARENT, LEAVING; nil without an answer
  def networkState()
    var r = self.cmd(self.NETWORK_STATE, nil, 2000)
    return r != nil && size(r) >= 1 ? r[0] : nil
  end

  def nodeId()
    var r = self.cmd(self.GET_NODE_ID, nil, 2000)
    return r != nil && size(r) >= 2 ? r.get(0, 2) : nil
  end

  # the IEEE address as it goes on air (8 bytes, low byte first)
  def eui64()
    var r = self.cmd(self.GET_EUI64, nil, 2000)
    return r != nil && size(r) >= 8 ? r[0 .. 7] : nil
  end

  # the network the radio is in: {"nodeType", "extPanId" (8 bytes, low byte first), "panId", "txPower", "channel"},
  # nil when it is in none
  def networkParameters()
    var r = self.cmd(self.GET_NETWORK_PARAMETERS, nil, 2000)
    var n = self.statusLen()
    if self.status(r) != self.OK || size(r) < n + 13 return nil end

    return {
      "nodeType": r[n],
      "extPanId": r[n + 1 .. n + 8],
      "panId": r.get(n + 9, 2),
      "txPower": r.geti(n + 11, 1),
      "channel": r[n + 12],
    }
  end

  # the keys a joining node starts with: bitmask (EmberInitialSecurityBitmask), the link key it has before the trust
  # center gives it one (16 bytes)
  def setInitialSecurityState(bitmask, linkKey)
    var p = bytes()
    p.add(bitmask, 2)
    p = p + linkKey
    p = p + bytes("00000000000000000000000000000000")          # network key: from the trust center
    p.add(0, 1)                                                # its sequence number
    p = p + bytes("0000000000000000")                          # trust center address: learnt when joining
    return self._st(self.SET_INITIAL_SECURITY_STATE, p)
  end

  # more of the keys' rules (EmberExtendedSecurityBitmask); it is a value of the radio, not a command of its own
  def setExtendedSecurityBitmask(bitmask)
    var p = bytes("0A02")                                      # value id, its length
    p.add(bitmask, 2)
    return self._st(self.SET_VALUE, p)
  end

  # searches the channels of mask (bit n = channel n) for networks, about 0.25 s a channel with duration 3:
  # a list of {"channel", "panId", "extPanId", "open" (permit join), "stackProfile", "lqi", "rssi"}, nil on an error
  def scan(mask, duration)
    var p = bytes()
    p.add(1, 1)                                                # active scan
    p.add(mask, 4)
    p.add(duration, 1)

    var r = self.cmd(self.START_SCAN, p, 2000)
    if r == nil || size(r) < 4 || r.get(0, 4) != 0             # this status has four bytes in every version
      return nil
    end

    var found = []
    var t = SLZB.millis()

    while !self.failed && SLZB.millis() - t < 30000
      var cb = self.poll(500)
      if cb == nil continue end

      if cb[0] == self.NETWORK_FOUND_HANDLER
        var n = self.networkFound(cb[1])
        if n != nil found.push(n) end
      elif cb[0] == self.SCAN_COMPLETE_HANDLER
        return found
      end
    end

    return nil
  end

  # a network found by a scan (the data of NETWORK_FOUND_HANDLER) as {"channel", "panId", "extPanId" (8 bytes, low byte
  # first), "open" (permit join), "stackProfile", "lqi", "rssi"}, nil when it is cut short
  def networkFound(d)
    if size(d) < 16 return nil end

    return {
      "channel": d[0],
      "panId": d.get(1, 2),
      "extPanId": d[3 .. 10],
      "open": d[11] != 0,
      "stackProfile": d[12],
      "lqi": d[14],
      "rssi": d.geti(15, 1),
    }
  end

  # joins the network nwk (an entry of scan()) as nodeType. OK: the join began, its outcome comes as a stack status
  def joinNetwork(nodeType, nwk, txPower)
    var p = bytes()
    p.add(nodeType, 1)
    p = p + nwk["extPanId"]
    p.add(nwk["panId"], 2)
    p.add(txPower, 1)
    p.add(nwk["channel"], 1)
    p.add(0, 1)                                                # join method: MAC association
    p.add(0xFFFF, 2)                                           # network manager: learnt
    p.add(0, 1)                                                # network update id
    p.add(0, 4)                                                # channels: none preferred
    return self._st(self.JOIN_NETWORK, p, 5000)
  end

  # OK: leaving began, NETWORK_DOWN follows as a stack status
  def leaveNetwork()
    return self._st(self.LEAVE_NETWORK, self.ver >= 14 ? bytes("00") : nil, 5000)
  end

  # asks the trust center for a link key of this node's own (Zigbee 3.0). OK: asked, the outcome comes as the callback
  # ZIGBEE_KEY_ESTABLISHMENT_HANDLER
  def updateTcLinkKey(attempts)
    var p = bytes()
    p.add(attempts, 1)
    return self._st(self.UPDATE_TC_LINK_KEY, p)
  end

  # the next stack status within timeout_ms (NETWORK_UP, NETWORK_DOWN, a failure code), nil when none came
  def waitStackStatus(timeout_ms)
    return self.status(self.waitFor(self.STACK_STATUS_HANDLER, timeout_ms))
  end

  # an incoming message (the data of INCOMING_MESSAGE_HANDLER) as {"type" (0 unicast, 4 broadcast, ...), "profile",
  # "cluster", "srcEp", "dstEp", "sender", "lqi", "rssi", "data"}, nil when it is cut short
  def incoming(d)
    if size(d) < 20 return nil end

    var m = {
      "type": d[0],
      "profile": d.get(1, 2),
      "cluster": d.get(3, 2),
      "srcEp": d[5],
      "dstEp": d[6],
    }
    var at                                                     # the length byte of the message

    if self.ver >= 14        # sender (2), its IEEE (8), binding, address index, LQI, RSSI, time (4)
      if size(d) < 31 return nil end
      m["sender"] = d.get(12, 2)
      m["lqi"] = d[24]
      m["rssi"] = d.geti(25, 1)
      at = 30
    else                     # LQI, RSSI, sender (2), binding, address index
      m["lqi"] = d[12]
      m["rssi"] = d.geti(13, 1)
      m["sender"] = d.get(14, 2)
      at = 18
    end

    var len = d[at]
    if size(d) < at + 1 + len return nil end
    m["data"] = len > 0 ? d[at + 1 .. at + len] : bytes()
    return m
  end

  # the neighbour table: a list of {"short", "ieee" (8 bytes, low byte first), "lqi", "inCost", "outCost", "age"}, nil
  # without an answer
  def neighbors()
    var r = self.cmd(self.NEIGHBOR_COUNT, nil, 2000)
    if r == nil || size(r) < 1 return nil end

    var n = self.statusLen()
    var out = []

    for i: 0 .. r[0] - 1
      var p = bytes()
      p.add(i, 1)
      var e = self.cmd(self.GET_NEIGHBOR, p, 2000)
      if e == nil return nil end
      if self.status(e) != self.OK || size(e) < n + 14 continue end

      out.push({
        "short": e.get(n, 2),
        "lqi": e[n + 2],
        "inCost": e[n + 3],
        "outCost": e[n + 4],
        "age": e[n + 5],
        "ieee": e[n + 6 .. n + 13],
      })
    end
    return out
  end

  # the end devices this node is the parent of; nil without an answer
  def childCount()
    var r = self.cmd(self.GET_PARENT_CHILD_PARAMETERS, nil, 2000)
    return r != nil && size(r) >= 1 ? r[0] : nil
  end

  # an end device that joined or left this node (the data of CHILD_JOIN_HANDLER) as {"joining", "short", "ieee" (8 bytes,
  # low byte first), "type"}, nil when it is cut short
  def childJoin(d)
    if size(d) < 13 return nil end
    return {"joining": d[1] != 0, "short": d.get(2, 2), "ieee": d[4 .. 11], "type": d[12]}
  end

  # an APS message to the node dst: the status (OK: taken for sending)
  def sendUnicast(dst, profile, cluster, srcEp, dstEp, data)
    var p = bytes()
    p.add(0, 1)                                                # direct: dst is a node id
    p.add(dst, 2)
    p.add(profile, 2)
    p.add(cluster, 2)
    p.add(srcEp, 1)
    p.add(dstEp, 1)
    p.add(0x1140, 2)                                           # APS retry, route discovery, address discovery
    p.add(0, 2)                                                # group
    p.add(0, 1)                                                # APS sequence: set by the radio
    p.add(0, self.ver >= 14 ? 2 : 1)                           # message tag
    p.add(size(data), 1)
    p = p + data
    return self._st(self.SEND_UNICAST, p)
  end
end

ember.Ember = Ember
ember.VERSION = Ember.VERSION

return ember
