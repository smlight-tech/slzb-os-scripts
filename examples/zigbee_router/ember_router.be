#META {"start":1}
# Zigbee router on a Silicon Labs radio (EFR32MG21 / MG24 / MG26) with the Zigbee coordinator (EZSP / NCP) firmware,
# without reflashing it: the script talks EZSP to the radio and joins it to a Zigbee network as a router.
#
# Needs the module "ember": built into SLZB-OS, or the file ember.be of this folder uploaded next to this script.
#
# Before the start:
# - radio mode on the Mode page: Zigbee coordinator (the network socket), not Zigbee Hub
# - nothing connected to this radio (Zigbee2MQTT / ZHA of this coordinator): they would form their own network again
# - open permit join on the network the radio has to join
#
# The script holds the radio UART while it runs (ZB.suspend) and answers the Basic cluster reads of the interview.
# The routing itself runs in the radio. With the script stopped the radio stays in the network (it still answers the
# network's own requests), but nobody answers the Basic cluster reads, so a coordinator that checks its devices that
# way shows it offline. After a radio / device restart the radio is back in the network only with the script running
# ("start": 1 above). Stopping the script hands the UART back to the Zigbee socket.
#
# A firmware update of this radio takes the radio from the script: the script waits for the end of the update and sets
# the radio up again. The other radio tools of the web UI answer that the radio is used by a script while this one runs.
import ZB
import string
import sys

var CHIP = 1                 # radio module number
var CHANNELS = 0x07FFF800    # channels to search, bit n = channel n: 11..26
var EXT_PAN_ID = nil         # extended PAN ID of the network to join ("00124b0001abcdef"), nil = the first open network
var REJOIN = false           # true: leave the network the radio is in and search again
var TX_POWER = 20            # transmit power, dBm (the radio lowers what it cannot do)
var MANUFACTURER = "SMLIGHT"
var MODEL = "SLZB EZSP router"

def log(s)
  SLZB.log("[EZSP router] " .. s)
end

sys.path().push("/be")       # where an uploaded ember.be is

var ember = nil
try
  import ember as m
  ember = m
except 'import_error'
  log("module \"ember\" not found: upload ember.be (the examples of slzb-os-scripts, folder zigbee_router) to the device")
  return
end

class EmberRouter
  var e, attrs

  static CHECK_MS = 60000      # how often the running script asks the radio for its state
  static LINK_KEY = bytes("5A6967426565416C6C69616E63653039")   # "ZigBeeAlliance09": the key a joining node starts with

  def init(chip)
    self.e = ember.Ember(chip)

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
      0x4000: [0x42, zstr("ezsp-router")],        # software build
    }
  end

  # true when a command answered OK; a log line otherwise
  def ok(what, st)
    if st == self.e.OK return true end
    log(format("%s failed (%s)", what, st == nil ? str(self.e.error) : format("status 0x%X", st)))
    return false
  end

  # what the radio forgets with every restart: the stack settings and the endpoint
  def setup()
    var e = self.e
    return self.ok("stack profile", e.setConfig(0x0C, 2))                    # Zigbee PRO
        && self.ok("security level", e.setConfig(0x0D, 5))
        && self.ok("children", e.setConfig(0x11, 32))                        # end devices this router takes
        # endpoint 1, Home Automation, range extender, in: Basic + Identify
        && self.ok("endpoint", e.addEndpoint(1, 0x0104, 0x0008, [0x0000, 0x0003], []))
  end

  # the keys of a node that joins a Zigbee 3.0 network with a trust center (a coordinator)
  def security()
    var e = self.e
    # the trust center's global link key, we have it, the network key has to come encrypted with it; frame counters kept
    return self.ok("security state", e.setInitialSecurityState(0x1904, self.LINK_KEY))
        && self.ok("security options", e.setExtendedSecurityBitmask(0x0030))
  end

  # one search: the open networks of the channels, the best heard first; extPan (8 bytes, low byte first): only that one
  def search(chanMask, extPan)
    var found = self.e.scan(chanMask, 3)
    if found == nil
      log("network search failed (" .. str(self.e.error) .. ")")
      return []
    end

    var nets = []
    for n: found
      if !n["open"] || n["stackProfile"] != 2 continue end
      if extPan != nil && n["extPanId"] != extPan continue end

      var known = false
      for k: nets
        if k["extPanId"] == n["extPanId"]                      # another router of the same network
          if n["lqi"] > k["lqi"] k["lqi"] = n["lqi"] end
          known = true
        end
      end
      if !known nets.push(n) end
    end

    # the best heard first
    for i: 1 .. size(nets) - 1
      var j = i
      while j > 0 && nets[j]["lqi"] > nets[j - 1]["lqi"]
        var t = nets[j]
        nets[j] = nets[j - 1]
        nets[j - 1] = t
        j -= 1
      end
    end

    if size(nets) == 0
      log(size(found) == 0 ? "no network heard" : "networks heard, none open for joining")
    end
    return nets
  end

  # joins nwk: true when the radio is in it
  def join(nwk)
    var e = self.e
    log(format("joining PAN 0x%04X, channel %d...", nwk["panId"], nwk["channel"]))

    if !self.ok("join", e.joinNetwork(e.ROUTER, nwk, TX_POWER)) return false end

    var st = e.waitStackStatus(30000)
    if st != e.NETWORK_UP
      log(st == nil ? "the network did not answer the join" : format("the network did not let the radio in (status 0x%X)", st))
      return false
    end

    # Zigbee 3.0: a link key of this node's own from the trust center. A trust center that asks for it removes a node
    # that does not get one
    if self.ok("link key request", e.updateTcLinkKey(3))
      var k = e.waitFor(e.ZIGBEE_KEY_ESTABLISHMENT_HANDLER, 20000)
      var ks = k != nil && size(k) >= 9 ? k[8] : nil

      if ks == 0x03                                            # the key came: its check follows
        k = e.waitFor(e.ZIGBEE_KEY_ESTABLISHMENT_HANDLER, 20000)
        ks = k != nil && size(k) >= 9 ? k[8] : ks
      end

      if ks == 0x65 || ks == 0x03
        log("link key from the trust center received")
      elif ks == 0x1E
        log("the trust center is older than Zigbee 3.0: no link key of its own")
      else
        log(ks == nil ? "no answer to the link key request" : format("link key request failed (status 0x%02X)", ks))
      end
    end

    return true
  end

  # the radio in the network as a router: true, false when it cannot be a router at all
  def start(chanMask, extPan, rejoin)
    var e = self.e

    if !e.start()
      log("the radio does not talk EZSP (" .. str(e.error) .. "): Zigbee coordinator firmware needed")
      return false
    end
    log(format("EZSP %d, EmberZNet %X.%X.%X", e.ver, (e.stack >> 12) & 0x0F, (e.stack >> 8) & 0x0F, (e.stack >> 4) & 0x0F))

    if !self.setup() return false end

    var st = e.networkInit()
    if st == e.OK                                              # the radio has a network saved
      var up = e.waitStackStatus(10000) == e.NETWORK_UP
      var np = e.networkParameters()

      if up && !rejoin && np != nil && np["nodeType"] == e.ROUTER
        log(format("back in the network: PAN 0x%04X, channel %d, address 0x%04X", np["panId"], np["channel"], e.nodeId()))
        return true
      end

      log(rejoin ? "leaving the network (REJOIN)" : "the radio has a network of its own (it was a coordinator): leaving it")
      if !self.ok("leave", e.leaveNetwork()) return false end
      if e.waitFor(e.STACK_STATUS_HANDLER, 10000) == nil
        log("the radio did not leave its network")
        return false
      end

    elif st != e.NOT_JOINED
      self.ok("network start", st)
      return false
    end

    if !self.security() return false end

    while true
      log("searching for an open network...")

      for nwk: self.search(chanMask, extPan)
        if self.join(nwk)
          var id = e.nodeId()
          var ieee = e.eui64()
          log(format("joined as a router, address 0x%04X, IEEE %s", id != nil ? id : 0xFFFF, ieee != nil ? ieee.reverse().tohex() : "?"))
          return true
        end
        if e.failed return true end                            # the radio restarted: set up again (serve() returns at once)
      end
      if e.failed return true end

      log("open permit join on the network to join; next try in 10 s")
      e.wait(10000)
    end
  end

  # ---- running ----

  # an incoming message: Basic cluster Read Attributes are answered
  def on_msg(m)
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

    self.e.sendUnicast(m["sender"], m["profile"], m["cluster"], m["dstEp"], m["srcEp"], z)
  end

  # a callback of the running radio; false: the radio is out of the network
  def handle(cb)
    var e = self.e

    if cb[0] == e.INCOMING_MESSAGE_HANDLER
      var m = e.incoming(cb[1])
      if m != nil self.on_msg(m) end

    elif cb[0] == e.STACK_STATUS_HANDLER
      var st = e.status(cb[1])
      log(format("stack status 0x%X", st != nil ? st : -1))
      if st == e.NETWORK_DOWN
        log("the radio left the network")
        return false
      end
    end
    return true
  end

  # until the radio is out of the network, restarts or stops answering
  def serve()
    var e = self.e
    var checked = SLZB.millis()

    while true
      var cb = e.poll(1000)
      if cb != nil && !self.handle(cb) return end

      if !e.failed && SLZB.millis() - checked >= self.CHECK_MS
        checked = SLZB.millis()
        var state = e.networkState()
        if state != nil && state != e.JOINED
          log("the radio is in no network any more (state " .. str(state) .. "), setting it up again")
          return
        end
      end

      if e.failed
        log("link to the radio lost (" .. str(e.error) .. "), setting it up again")
        return
      end
    end
  end
end

# extended PAN ID as written ("00124b0001abcdef", "0x..", "00:12:..") -> 8 bytes low byte first, nil for nil
def ext_pan_bytes(s)
  if s == nil return nil end

  var hex = string.replace(string.replace(string.tolower(s), "0x", ""), ":", "")
  if size(hex) != 16 raise "value_error", "EXT_PAN_ID: 16 hex digits expected" end
  return bytes(hex).reverse()
end

if !ZB.isEFR(CHIP) || ZB.isZW(CHIP)
  log("radio " .. CHIP .. " is not a Silicon Labs Zigbee chip")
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
# of the web UI runs, another script holds it
def take_radio()
  var told = false

  while ZB.suspend(CHIP, true) == false
    if !told
      log("radio " .. CHIP .. " is busy (a firmware update, a radio tool or another script): waiting for it")
      told = true
    end
    SLZB.delay(5000)
  end

  SLZB.delay(500)
  ZB.readBytes(CHIP)                                            # drop what came before
end

var router = nil
var rejoin = REJOIN

while true
  try
    if router == nil
      take_radio()
      router = EmberRouter(CHIP)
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
