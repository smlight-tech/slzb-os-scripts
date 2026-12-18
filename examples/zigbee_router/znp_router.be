#META {"start":1}
# Zigbee router on a TI radio (CC2652 / CC2674) with Z-Stack coordinator (ZNP) firmware, without reflashing it:
# the script configures the radio over the Z-Stack Monitor and Test API (MT) and joins it to a Zigbee network
# as a router.
#
# Needs the module "znp": built into SLZB-OS, or the file znp.be of this folder uploaded next to this script.
#
# Before the start:
# - radio mode on the Mode page: Zigbee coordinator (the network socket), not Zigbee Hub
# - nothing connected to this radio (Zigbee2MQTT / ZHA of this coordinator): they would form their own network again
# - open permit join on the network the radio has to join
#
# The script holds the radio UART while it runs (ZB.suspend) and answers the Basic cluster reads of the interview.
# The routing itself runs in the radio. After a radio / device restart the radio is back in the network only with
# the script running ("start": 1 above). Stopping the script hands the UART back to the Zigbee socket.
#
# A firmware update of this radio takes the radio from the script (SLZB-OS v3.5.0 and newer): the script waits for the
# end of the update and sets the radio up again. The other radio tools of the web UI (restart, flash mode, IEEE
# address) answer that the radio is used by a script while this one runs. On older SLZB-OS stop the script before any
# of them: it keeps reading the radio UART and takes the bytes meant for them.
import ZB
import string
import sys

var CHIP = 1                 # radio module number
var CHANNELS = 0x07FFF800    # channels to search, bit n = channel n: 11..26
var EXT_PAN_ID = nil         # extended PAN ID of the network to join ("00124b0001abcdef"), nil = the first open network
var REJOIN = false           # true: leave the network the radio is in and search again
var MANUFACTURER = "SMLIGHT"
var MODEL = "SLZB ZNP router"

def log(s)
  SLZB.log("[ZNP router] " .. s)
end

sys.path().push("/be")       # where an uploaded znp.be is

var znp = nil
try
  import znp as m
  znp = m
except 'import_error'
  log("module \"znp\" not found: upload znp.be (the examples of slzb-os-scripts, folder zigbee_router) to the device")
  return
end

class ZnpRouter
  var z, attrs, tsn

  # Z-Stack device states (ZDO_STATE_CHANGE_IND)
  static DEV_ROUTER = 7

  static CHECK_MS = 60000      # how often the running script asks the radio for its state

  # NV items
  static NV_STARTUP_OPTION = 0x0003
  static NV_APS_USE_EXT_PANID = 0x0047
  static NV_BDB_NODE_IS_ON_A_NETWORK = 0x0055
  static NV_PRECFGKEYS_ENABLE = 0x0063
  static NV_PANID = 0x0083
  static NV_CHANLIST = 0x0084
  static NV_LOGICAL_TYPE = 0x0087

  def init(chip)
    self.z = znp.Znp(chip)
    self.tsn = 0

    var zstr = def (s)
      var b = bytes()
      b.add(size(s), 1)
      return b + bytes().fromstring(s)
    end

    # Basic cluster: attribute -> [ZCL type, value]
    self.attrs = {
      0x0000: [0x20, bytes("03")],                # ZCL version
      0x0001: [0x20, bytes("01")],                # application version
      0x0003: [0x20, bytes("01")],                # hardware version
      0x0004: [0x42, zstr(MANUFACTURER)],
      0x0005: [0x42, zstr(MODEL)],
      0x0007: [0x30, bytes("01")],                # power source: mains (single phase)
      0x4000: [0x42, zstr("znp-router")],         # software build
    }
  end

  # true, with a log line, when the data of the frame f has less than n bytes (it would be read past its end)
  def short(f, n)
    if size(f[2]) >= n return false end
    log(format("frame %02X %02X ignored: %d data bytes, %d expected", f[0], f[1], size(f[2]), n))
    return true
  end

  def nv_write(id, value)
    var st = self.z.nvWrite(id, value)
    if st != 0
      log(format("NV item 0x%04X not written (%s)", id, st == nil ? "no answer" : str(st)))
      return false
    end
    return true
  end

  # asked by serve() every CHECK_MS: false when the radio is no router in a network any more (it restarted and the
  # script did not see it) or does not answer
  def in_network()
    var info = self.z.deviceInfo()
    if info == nil info = self.z.deviceInfo() end               # one lost answer is no reason

    if info == nil
      log("the radio does not answer")
      return false
    end
    if info["state"] != self.DEV_ROUTER
      log("the radio is no router in a network any more (state " .. info["state"] .. "), setting it up again")
      return false
    end
    return true
  end

  # endpoint 1, Home Automation, range extender, in: Basic + Identify
  def register_ep()
    var st = self.z.afRegister(1, 0x0104, 0x0008, [0x0000, 0x0003], [])
    return st == 0 || st == 0xB8                                # 0xB8: registered before
  end

  # ---- configuration and joining ----

  # role router from scratch: clear the network state and the configuration, write the router settings
  def configure(chanMask, extPan)
    var z = self.z
    log("configuring the radio as a router (its network and configuration are cleared)")

    if !self.nv_write(self.NV_STARTUP_OPTION, bytes("03")) return false end    # clear state + config at the next start
    if !z.reset() return false end

    var ch = bytes()
    ch.add(chanMask, 4)

    if !self.nv_write(self.NV_LOGICAL_TYPE, bytes("01")) return false end
    if !self.nv_write(self.NV_PANID, bytes("FFFF")) return false end           # any PAN
    if !self.nv_write(self.NV_APS_USE_EXT_PANID, extPan) return false end
    if !self.nv_write(self.NV_PRECFGKEYS_ENABLE, bytes("00")) return false end # network key from the trust center
    if !self.nv_write(self.NV_CHANLIST, ch) return false end

    return z.reset()                                             # the logical type is read at the start
  end

  # APP_CNF_BDB_SET_CHANNEL: primary = chanMask, secondary none
  def set_channels(chanMask)
    var p = bytes("01")
    p.add(chanMask, 4)
    var s = bytes("00")
    s.add(0, 4)

    return self.z.cmd(0x2F, 0x08, p, 1000) != nil && self.z.cmd(0x2F, 0x08, s, 1000) != nil
  end

  # what the radio forgets with every restart: the channels of the search and the endpoint
  def setup(chanMask)
    if self.set_channels(chanMask) && self.register_ep() return true end

    log("radio setup failed")
    return false
  end

  # ZDO_STATE_CHANGE_IND DEV_ROUTER within timeout_ms; other frames are kept
  def wait_router(timeout_ms)
    var z = self.z
    var t = SLZB.millis()
    var others = []
    var up = false

    while SLZB.millis() - t < timeout_ms
      var f = z.poll(timeout_ms - (SLZB.millis() - t))
      if f == nil break end

      if f[0] == 0x45 && f[1] == 0xC0                          # ZDO_STATE_CHANGE_IND
        if !self.short(f, 1) && f[2][0] == self.DEV_ROUTER
          up = true
          break
        end

      elif f[0] == 0x4F && f[1] == 0x80                        # APP_CNF_BDB_COMMISSIONING_NOTIFICATION: status, mode, remaining
        # network steering (mode 1) ended without success: 2 no open network, 7 trust center link key exchange failed, ...
        # (other modes report e.g. 13 "network restored": not a failure)
        if !self.short(f, 2) && f[2][1] == 1 && f[2][0] >= 2
          log("network steering: no network let the radio in (status " .. f[2][0] .. ")")
          break
        end

      else
        others.push(f)
      end
    end

    for f: others z.keep(f) end                                 # for serve()
    return up
  end

  # one network steering pass (APP_CNF_BDB_START_COMMISSIONING, mode network steering): true when the radio is in a
  # network, false when none let it in, nil when the radio refused the command. Z-Stack 2.7.1 (CC2652P7) did not answer
  # it within 2 s and joined all the same: a missing answer is no failure, the state change of the radio tells the outcome
  def steer()
    log("searching for an open network...")

    var st = self.z.status(self.z.cmd(0x2F, 0x05, bytes("02"), 2000))
    if st != nil && st != 0 return nil end

    return self.wait_router(90000)
  end

  # the radio in the network as a router: true, false when it cannot be a router at all
  def start(chanMask, extPan, rejoin)
    var z = self.z

    if !z.ping()
      log("the radio does not answer MT commands: Z-Stack coordinator firmware needed")
      return false
    end

    # ZeroStack (the answer to its runtime query, a command Z-Stack does not have): its coordinator firmware names the
    # router role and takes the settings below, but never joins a network. Its router is a mode of the radio
    if z.cmd(0x21, 0x7F, nil, 1000) != nil
      log("this radio runs ZeroStack: switch it to the Zigbee router mode on the Mode page instead (no download needed)")
      return false
    end

    var info = z.deviceInfo()
    if info == nil || !(info["types"] & 0x02)
      log("this radio firmware has no router role compiled in: flash the router firmware instead")
      return false
    end

    var lt = z.nvRead(self.NV_LOGICAL_TYPE)
    var fresh = rejoin || lt == nil || lt[0] != 1

    if fresh && !self.configure(chanMask, extPan)
      log("configuration failed")
      return false
    end
    if !self.setup(chanMask) return false end

    if !fresh
      # the script may start with the radio running (the script was stopped and started, a state check of serve())
      info = z.deviceInfo()
      if info != nil && info["state"] == self.DEV_ROUTER
        log(format("the radio is in the network already, address 0x%04X", info["short"]))
        return true
      end

      var onNwk = z.nvRead(self.NV_BDB_NODE_IS_ON_A_NETWORK)

      if onNwk != nil && onNwk[0] == 1
        var r = z.cmd(0x25, 0x40, bytes("6400"), 5000)         # ZDO_STARTUP_FROM_APP, 100 ms: the network kept in NV
        var up = z.status(r) == 0 && self.wait_router(30000)

        info = z.deviceInfo()
        if !up                                                 # the state too: its change may have been missed
          up = info != nil && info["state"] == self.DEV_ROUTER
        end
        if up
          log("back in the network" .. (info != nil ? format(", address 0x%04X", info["short"]) : ""))
          return true
        end

        # a radio that still counts itself in a network does not search with network steering: it opens that network
        # for joining instead. So the saved network is cleared first
        log("the saved network did not come back: clearing it and searching again")

        if !self.configure(chanMask, extPan)
          log("configuration failed")
          return false
        end
        if !self.setup(chanMask) return false end
      end
    end

    while true
      var joined = self.steer()
      if joined break end

      if joined == nil
        log("the radio refused the search; next try in 10 s")
      else
        log("open permit join on the network to join; next try in 10 s")
      end
      SLZB.delay(10000)
    end

    info = z.deviceInfo()
    if info != nil
      log(format("joined as a router, address 0x%04X, IEEE %s", info["short"], info["ieee"].reverse().tohex()))
    end
    return true
  end

  # ---- running ----

  # an incoming message: Basic cluster Read Attributes are answered
  def on_af(m)
    var zcl = m["data"]
    if m["cluster"] != 0x0000 || size(zcl) < 3 return end

    var fc = zcl[0]
    if (fc & 0x07) != 0 || zcl[2] != 0x00 return end            # a global, not manufacturer specific Read Attributes only

    var z = bytes()
    z.add(0x18, 1)                                              # global, server to client, no default response
    z.add(zcl[1], 1)                                            # sequence number of the request
    z.add(0x01, 1)                                              # Read Attributes Response

    var i = 3
    while i + 1 < size(zcl)
      var id = zcl.get(i, 2)
      var a = self.attrs.find(id)
      z.add(id, 2)

      if a == nil
        z.add(0x86, 1)                                          # UNSUPPORTED_ATTRIBUTE
      else
        z.add(0x00, 1)
        z.add(a[0], 1)
        z = z + a[1]
      end
      i += 2
    end

    self.tsn = (self.tsn + 1) & 0xFF
    self.z.afDataRequest(m["sender"], m["srcEp"], m["dstEp"], m["cluster"], self.tsn, z)
  end

  # a frame of the running radio; false: the radio restarted
  def handle(f)
    if f[0] == 0x44 && f[1] == 0x81                             # AF_INCOMING_MSG
      var m = self.z.afIncoming(f[2])
      if m != nil
        self.on_af(m)
      else
        self.short(f, 17)
      end
    elif f[0] == 0x45 && f[1] == 0xC0                           # ZDO_STATE_CHANGE_IND
      if !self.short(f, 1) log("radio state " .. f[2][0]) end
    elif f[0] == 0x41 && f[1] == 0x80                           # SYS_RESET_IND
      log("the radio restarted")
      return false
    end
    return true
  end

  # until the radio restarts (SYS_RESET_IND: a Leave, a crash) or is found out of the network / silent
  def serve()
    var checked = SLZB.millis()

    while true
      var f = self.z.poll(1000)
      if f != nil && !self.handle(f) return end

      if SLZB.millis() - checked >= self.CHECK_MS               # a difference: right when the counter wraps too
        checked = SLZB.millis()
        if !self.in_network() return end
      end
    end
  end
end

# extended PAN ID as written ("00124b0001abcdef", "0x..", "00:12:..") -> 8 bytes little endian, all zero for nil
def ext_pan_bytes(s)
  var b = bytes("0000000000000000")
  if s == nil return b end

  var hex = string.replace(string.replace(string.tolower(s), "0x", ""), ":", "")
  if size(hex) != 16 raise "value_error", "EXT_PAN_ID: 16 hex digits expected" end
  return bytes(hex).reverse()
end

if !ZB.isCC(CHIP)
  log("radio " .. CHIP .. " is not a TI CC chip")
  return
end
if ZB.getFirmwareType(CHIP) != ZB.FW_COORDINATOR
  log("radio " .. CHIP .. " needs the Zigbee coordinator firmware")
  return
end
if ZB.getZbClients(CHIP) > 0
  log("disconnect Zigbee2MQTT / ZHA from radio " .. CHIP .. " first")
  return
end

var extPan = ext_pan_bytes(EXT_PAN_ID)

# The radio for the script: the UART is the script's from then on, a client that connects to the Zigbee socket does not
# reach the radio any more. ZB.suspend() answers false while the radio is busy - its firmware is updated, a radio tool
# of the web UI runs, another script holds it (SLZB-OS before v3.5.0 answers nothing: nil, the radio is taken)
def take_radio()
  var told = false

  while ZB.suspend(CHIP, true) == false
    if !told
      log("radio " .. CHIP .. " is busy (a firmware update, a radio tool or another script): waiting for it")
      told = true
    end
    SLZB.delay(5000)
  end

  SLZB.delay(6000)
  ZB.readBytes(CHIP)                                            # drop what came before
end

var router = nil
var rejoin = REJOIN

while true
  try
    if router == nil
      take_radio()
      router = ZnpRouter(CHIP)
    end

    if !router.start(CHANNELS, extPan, rejoin) break end
    rejoin = false
    router.serve()
  except 'resource_busy' as e, m
    # a firmware update took the radio (every call to it raises this from then on): the radio is taken again when the
    # update is over, and set up from the start - it was restarted and may be another firmware now
    log(m)
    router = nil
  end
end

ZB.suspend(CHIP, false)
