# Z-Stack Monitor and Test (MT) host for a TI radio (CC2652 / CC2674) with ZNP firmware (the "Zigbee coordinator"
# firmware), as a module for other scripts:
#
#   import sys
#   sys.path().push("/be")       # SLZB-OS without the built-in module: this file uploaded as znp.be
#   import znp
#
#   var z = znp.Znp(1)           # radio module number
#   if z.ping() ... end
#
# The class builds and parses MT frames over ZB.writeBytes() / ZB.readBytes(). The script has to hold the radio
# (ZB.suspend(chip, true)).
#
# idle: a function the class calls while one of its methods waits for the radio (an app serves its page from it). It
# must not call this class.
var znp = module("znp")

class Znp
  var chip
  var dropped            # frames lost because nobody took them (the queue holds QUEUE_MAX)
  var idle               # function called while a method waits for the radio, nil = none

  var _rx                # bytes received, not a complete frame yet
  var _queue             # frames a cmd() / waitFor() passed over: [cmd0, cmd1, data]

  static VERSION = 3
  static QUEUE_MAX = 20
  # the pause between two looks at an idle UART in poll(): the radio's frames wait in a UART buffer of 2 KB (180 ms at
  # 115200 baud). Shorter pauses cost CPU for nothing; an answer to a command is looked for every 10 ms
  static POLL_MS = 50

  def init(chip)
    self.chip = chip
    self.dropped = 0
    self._rx = bytes()
    self._queue = []
  end

  # ---- MT frames: FE <len> <cmd0> <cmd1> <data> <fcs = xor of len .. data> ----

  def send(cmd0, cmd1, data)
    import ZB

    var f = bytes("FE")
    f.add(data != nil ? size(data) : 0, 1)
    f.add(cmd0, 1)
    f.add(cmd1, 1)
    if data != nil f = f + data end

    var fcs = 0
    for i: 1 .. size(f) - 1
      fcs ^= f[i]
    end
    f.add(fcs, 1)

    ZB.writeBytes(self.chip, f)
  end

  # a complete frame [cmd0, cmd1, data] out of the received bytes, nil while none
  def _parse()
    while true
      var rx = self._rx
      var n = size(rx)

      var i = 0
      while i < n && rx[i] != 0xFE i += 1 end                  # bytes before a start byte
      if i > 0
        rx = rx[i .. -1]
        self._rx = rx
        n -= i
      end
      if n < 5 return nil end

      var len = rx[1]
      if n < len + 5 return nil end

      var fcs = 0
      for k: 1 .. len + 3
        fcs ^= rx[k]
      end

      if fcs == rx[len + 4]
        self._rx = rx[len + 5 .. -1]
        return [rx[2], rx[3], rx[4 .. len + 3]]
      end

      self._rx = rx[1 .. -1]                                   # a 0xFE inside other data: look for the next one
    end
  end

  # the next frame from the radio, nil after timeout_ms; pause: ms between two looks at an idle UART (10 when nil)
  def _read(timeout_ms, pause)
    import ZB
    var t = SLZB.millis()
    if pause == nil pause = 10 end

    while true
      var f = self._parse()
      if f != nil return f end
      var left = timeout_ms - (SLZB.millis() - t)
      if left <= 0 return nil end

      if ZB.available(self.chip) > 0             # no read (and no new bytes object) while nothing came
        self._rx = self._rx + ZB.readBytes(self.chip)
      else
        if self.idle != nil self.idle() end
        SLZB.delay(left < pause ? left : pause)
      end
    end
  end

  # puts a frame back for a later poll() (a frame taken with poll() that is another one's to handle)
  def keep(f)
    if size(self._queue) >= self.QUEUE_MAX
      self._queue.pop(0)
      self.dropped += 1
    end
    self._queue.push(f)
  end

  # drops what was received and not taken
  def flush()
    import ZB
    ZB.readBytes(self.chip)
    self._rx = bytes()
    self._queue = []
  end

  # the next frame of the radio as [cmd0, cmd1, data], those a cmd() / waitFor() passed over first;
  # nil when none came within timeout_ms
  def poll(timeout_ms)
    if size(self._queue) > 0 return self._queue.pop(0) end
    return self._read(timeout_ms, self.POLL_MS)
  end

  # the data of the frame cmd0 / cmd1, nil when it did not come within timeout_ms. Other frames stay for poll()
  def waitFor(cmd0, cmd1, timeout_ms)
    for i: 0 .. size(self._queue) - 1
      var q = self._queue[i]
      if q[0] == cmd0 && q[1] == cmd1
        self._queue.remove(i)
        return q[2]
      end
    end

    var t = SLZB.millis()

    while true
      var left = timeout_ms - (SLZB.millis() - t)
      if left <= 0 return nil end

      var f = self._read(left)
      if f == nil return nil end
      if f[0] == cmd0 && f[1] == cmd1 return f[2] end

      self.keep(f)
    end
  end

  # a synchronous request (SREQ, cmd0 0x2x): the data of its response (SRSP, 0x6x), nil without an answer
  def cmd(cmd0, cmd1, data, timeout_ms)
    self.send(cmd0, cmd1, data)
    return self.waitFor((cmd0 & 0x1F) | 0x60, cmd1, timeout_ms)
  end

  # the status byte of a response, nil without an answer or without the byte
  def status(r)
    return r != nil && size(r) > 0 ? r[0] : nil
  end

  # ---- MT commands ----

  # SYS_PING: true when the radio answers MT commands
  def ping()
    return self.cmd(0x21, 0x01, nil, 1000) != nil
  end

  # SYS_RESET_REQ (a soft reset): true when the radio reported its restart (SYS_RESET_IND) within timeout_ms (15 s when
  # nil: Z-Stack 2.7.1 on a CC2652P7 took 6.5 s for a restart that cleared its network state)
  def reset(timeout_ms)
    self._queue = []
    self.send(0x41, 0x00, bytes("00"))
    return self.waitFor(0x41, 0x80, timeout_ms != nil ? timeout_ms : 15000) != nil
  end

  # SYS_OSAL_NV_READ: the value of an NV item, nil when it has none
  def nvRead(id)
    var d = bytes()
    d.add(id, 2)
    d.add(0, 1)                                                # offset

    var r = self.cmd(0x21, 0x08, d, 2000)                      # status, len, value
    if r == nil || size(r) < 2 || r[0] != 0 || r[1] == 0 || size(r) < 2 + r[1] return nil end
    return r[2 .. 1 + r[1]]
  end

  # SYS_OSAL_NV_WRITE: the status (0: written), nil without an answer
  def nvWrite(id, value)
    var d = bytes()
    d.add(id, 2)
    d.add(0, 1)                                                # offset
    d.add(size(value), 1)
    d = d + value

    return self.status(self.cmd(0x21, 0x09, d, 2000))
  end

  # UTIL_GET_DEVICE_INFO: {"ieee" (8 bytes, low byte first), "short", "types" (bit 0 coordinator, 1 router,
  # 2 end device: the roles the firmware has), "state" (Z-Stack device state: 7 router, 9 coordinator), "children"
  # (the end devices this node is the parent of, nil when the answer has no list)}, nil without an answer
  def deviceInfo()
    var r = self.cmd(0x27, 0x00, nil, 1000)
    if r == nil || size(r) < 13 || r[0] != 0 return nil end
    return {"ieee": r[1 .. 8], "short": r.get(9, 2), "types": r[11], "state": r[12],
            "children": size(r) >= 14 ? r[13] : nil}
  end

  # SYS_VERSION: {"transport", "product", "major", "minor", "patch"}, nil without an answer
  def version()
    var r = self.cmd(0x21, 0x02, nil, 1000)
    if r == nil || size(r) < 5 return nil end
    return {"transport": r[0], "product": r[1], "major": r[2], "minor": r[3], "patch": r[4]}
  end

  # ZDO_EXT_NWK_INFO, the network the node is in: {"short", "state", "panId", "parent", "extPanId" (8 bytes, low byte
  # first), "channel"}, nil without an answer
  def extNwkInfo()
    var r = self.cmd(0x25, 0x50, nil, 1000)
    if r == nil || size(r) < 24 return nil end
    return {"short": r.get(0, 2), "state": r[2], "panId": r.get(3, 2), "parent": r.get(5, 2),
            "extPanId": r[7 .. 14], "channel": r[23]}
  end

  # the neighbour table of the node addr (Mgmt_Lqi_req, ZDO_MGMT_LQI_REQ): a list of {"short", "ieee" (8 bytes, low
  # byte first), "type" (0 coordinator, 1 router, 2 end device), "relation" (0 parent, 1 child, 2 sibling, 3 none,
  # 4 former child), "depth", "lqi"}, nil when it did not answer within timeout_ms
  def mgmtLqi(addr, timeout_ms)
    var out = []
    var start = 0

    while true
      var d = bytes()
      d.add(addr, 2)
      d.add(start, 1)
      if self.status(self.cmd(0x25, 0x31, d, 1000)) != 0 return nil end

      var r = self.waitFor(0x45, 0xB1, timeout_ms)          # src (2), status, entries, start, count, entries of 22
      if r == nil || size(r) < 6 || r[2] != 0 return nil end

      var total = r[3]
      var count = r[5]
      if size(r) < 6 + count * 22 return nil end

      for i: 0 .. count - 1
        var o = 6 + i * 22
        out.push({
          "ieee": r[o + 8 .. o + 15],
          "short": r.get(o + 16, 2),
          "type": r[o + 18] & 0x03,
          "relation": (r[o + 18] >> 4) & 0x07,
          "depth": r[o + 20],
          "lqi": r[o + 21],
        })
      end

      start += count
      if count == 0 || start >= total return out end
    end
  end

  # ZDO_NWK_DISCOVERY_REQ, the networks heard on the channels of mask (bit n = channel n), each channel listened to
  # for about (2^duration + 1) x 15.36 ms: a list of {"channel", "panId", "extPanId" (8 bytes, low byte first), "open"
  # (permit join), "stackProfile", "lqi", "routerCapacity", "deviceCapacity", "depth"} - one entry per beacon -, nil
  # when the radio refused the scan or it did not end within timeout_ms. Other frames stay for poll()
  def nwkDiscovery(mask, duration, timeout_ms)
    var d = bytes()
    d.add(mask, 4)
    d.add(duration, 1)
    if self.status(self.cmd(0x25, 0x26, d, 2000)) != 0 return nil end

    var found = []
    var others = []
    var done = false
    var t = SLZB.millis()

    while !done
      var left = timeout_ms - (SLZB.millis() - t)
      if left <= 0 break end
      var f = self._read(left)
      if f == nil break end

      if f[0] == 0x45 && f[1] == 0xC5                          # ZDO_BEACON_NOTIFY_IND: count, beacons of 21 bytes
        var b = f[2]
        var n = size(b) > 0 ? b[0] : 0
        for i: 0 .. n - 1
          var o = 1 + i * 21
          if size(b) < o + 21 break end
          found.push({
            "panId": b.get(o + 2, 2),
            "channel": b[o + 4],
            "open": b[o + 5] != 0,
            "routerCapacity": b[o + 6] != 0,
            "deviceCapacity": b[o + 7] != 0,
            "stackProfile": b[o + 9],
            "lqi": b[o + 10],
            "depth": b[o + 11],
            "extPanId": b[o + 13 .. o + 20],
          })
        end
      elif f[0] == 0x45 && f[1] == 0xC7                        # ZDO_NWK_DISCOVERY_CNF: the scan ended
        done = true
      else
        others.push(f)
      end
    end

    for f: others self.keep(f) end
    return done ? found : nil
  end

  # AF_REGISTER, an endpoint of this node; inClusters / outClusters: lists of cluster ids. The status
  # (0: registered, 0xB8: it was registered before), nil without an answer
  def afRegister(ep, profile, device, inClusters, outClusters)
    var d = bytes()
    d.add(ep, 1)
    d.add(profile, 2)
    d.add(device, 2)
    d.add(0, 1)                                                # device version
    d.add(0, 1)                                                # latency
    d.add(size(inClusters), 1)
    for c: inClusters d.add(c, 2) end
    d.add(size(outClusters), 1)
    for c: outClusters d.add(c, 2) end

    return self.status(self.cmd(0x24, 0x00, d, 2000))
  end

  # an incoming message (the data of AF_INCOMING_MSG, frame 0x44 0x81) as {"cluster", "sender", "srcEp", "dstEp",
  # "broadcast", "lqi", "data"}, nil when it is cut short
  def afIncoming(d)
    if size(d) < 17 || size(d) < 17 + d[16] return nil end

    return {
      "cluster": d.get(2, 2),
      "sender": d.get(4, 2),
      "srcEp": d[6],
      "dstEp": d[7],
      "broadcast": d[8] != 0,
      "lqi": d[9],
      "data": d[16] > 0 ? d[17 .. 16 + d[16]] : bytes(),
    }
  end

  # AF_DATA_REQUEST, a message to the node dst: the status (0: taken for sending), nil without an answer
  def afDataRequest(dst, dstEp, srcEp, cluster, transId, data)
    var d = bytes()
    d.add(dst, 2)
    d.add(dstEp, 1)
    d.add(srcEp, 1)
    d.add(cluster, 2)
    d.add(transId, 1)
    d.add(0, 1)                                                # options
    d.add(30, 1)                                               # radius
    d.add(size(data), 1)
    d = d + data

    return self.status(self.cmd(0x24, 0x01, d, 1000))
  end
end

znp.Znp = Znp
znp.VERSION = Znp.VERSION

return znp
