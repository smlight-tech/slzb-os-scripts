# Zigbee router on a radio with the coordinator firmware

Two scripts that turn a radio module with the Zigbee **coordinator** firmware into a Zigbee **router** of another network, without flashing the router firmware, and the two modules they are built on.

| File | What it is |
|------|------------|
| [znp_router.be](znp_router.be) | Router on a TI radio (CC2652P / CC2652P7 / CC2674P10) with the Z-Stack coordinator (ZNP) firmware |
| [znp.be](znp.be) | Module `znp`: Z-Stack Monitor and Test (MT) frames and commands. Needed by `znp_router.be` |
| [ember_router.be](ember_router.be) | Router on a Silicon Labs radio (EFR32MG21 / MG24 / MG26) with the EZSP (NCP) coordinator firmware |
| [ember.be](ember.be) | Module `ember`: the EZSP protocol (ASH framing and commands). Needed by `ember_router.be` |

Upload the router script **and its module** to the device (Scripts page), both with their own names. A script finds its module with `import znp` / `import ember`: the one built into SLZB-OS when there is one, otherwise the uploaded file. Only the router script is started; the module is a library and does nothing on its own.

## Before the start
- Mode page: the radio works as a **Zigbee coordinator** (network socket), not in Zigbee Hub mode.
- Nothing is connected to this radio (Zigbee2MQTT / ZHA of this coordinator): they would form their own network on it again.
- **Permit join** is open on the network the radio has to join.

> [!WARNING]
> The first run **clears the network of the radio** (its PAN, keys and devices): the radio stops being a coordinator. To make it a coordinator again, start Zigbee2MQTT / ZHA on it — they form a new network on it, or flash the coordinator firmware again.

## Settings
At the top of each router script:

| Variable | Default | Description |
|----------|---------|-------------|
| `CHIP` | `1` | Radio module number |
| `CHANNELS` | `0x07FFF800` | Channels to search: bit n = channel n (11..26 by default). `0x00000800` = channel 11 only |
| `EXT_PAN_ID` | `nil` | Extended PAN ID of the network to join, e.g. `"00124b0001abcdef"`; `nil` joins the first open network |
| `REJOIN` | `false` | `true`: leave the current network and search again (set it back to `false` afterwards) |
| `TX_POWER` | `20` | `ember_router.be` only: transmit power in dBm (the radio lowers what it cannot do) |
| `MANUFACTURER`, `MODEL` | `"SMLIGHT"`, `"SLZB ZNP router"` / `"SLZB EZSP router"` | What the coordinator shows for the router |

## znp_router.be
**Requires SLZB-OS v3.4.2 or higher.** TI radios with the Z-Stack coordinator firmware.

The script talks to the radio over the Z-Stack Monitor and Test API (MT): it switches the radio's logical type to router, joins an open network (BDB network steering) and then answers the Basic cluster reads of the coordinator's interview. The routing itself runs in the radio.

1. Checks that the radio is a TI chip with the coordinator firmware, that no socket client is connected and that the firmware has the router role compiled in (`UTIL_GET_DEVICE_INFO`).
2. If the radio is not a router yet (or `REJOIN = true`): clears the network state (`STARTUP_OPTION`), writes the router settings to NV (logical type, any PAN, extended PAN ID, channels, network key from the trust center) and restarts the radio.
3. A radio that already runs as a router in its network (the script was stopped and started again) is used as it is. A restarted radio comes back to its saved network (`ZDO_STARTUP_FROM_APP`); a saved network that does not come back is cleared. A radio without a network searches for an open one until one lets it in: the next pass starts 10 s after the previous one ended.
4. While it runs, the script answers Basic cluster reads (manufacturer, model, power source, ...) so the coordinator finishes the interview. When the radio restarts (a Leave from the coordinator, a crash), the script sets it up again. Once a minute it asks the radio for its state: a radio that restarted unnoticed is set up again too, and the script ends when the radio does not answer any more.

> [!NOTE]
> **ZeroStack firmware:** its coordinator firmware cannot join a network as a router this way; the script says so and ends without changing the radio. Switch the radio to the **Zigbee router** mode on the Mode page instead — no firmware download is needed.

## ember_router.be
**Requires SLZB-OS v3.5.0 or higher.** Silicon Labs radios with the coordinator firmware of EmberZNet 7.4 or newer (EZSP 13+).

The script talks EZSP to the radio: it restarts the radio's firmware, sets the stack up as a router, searches the channels for an open network, joins it, asks the trust center for a link key of its own and then answers the Basic cluster reads of the coordinator's interview. The routing itself runs in the radio.

1. Checks that the radio is a Silicon Labs Zigbee chip with the coordinator firmware and that no socket client is connected.
2. A radio with a saved network it joined as a router comes back into it. A network of the radio's own (it was a coordinator), or any network with `REJOIN = true`, is left first.
3. A radio without a network searches for an open one (an active scan of `CHANNELS`) and joins the best heard one, until one lets it in: the next search starts 10 s after the previous one.
4. While it runs, the script answers Basic cluster reads. Once a minute it asks the radio for its state. When the radio leaves the network, restarts or stops answering, the script sets it up again.

With the script stopped the radio stays in the network and keeps answering the network's own requests, but nobody answers the Basic cluster reads: a coordinator that checks its devices that way shows the router offline until the script runs again.

## Notes
- A script holds the radio UART (`ZB.suspend`) while it runs. Stopping it hands the UART back to the Zigbee socket; the radio stays in the network as a router until it restarts.
- After a reboot of the device or the radio, the radio is back in the network only with the script running — keep **autostart** on (`#META {"start":1}` at the top of the script).
- A firmware update of this radio takes the radio from the script (SLZB-OS v3.5.0 and newer): the script waits until the update is over and sets the radio up again. The other radio tools of the web UI (restart, flash mode, IEEE address) say that the radio is used by a script while this one runs - stop the script to use them. **On older SLZB-OS stop the script before you update the radio or use a radio tool**: the script keeps reading the radio UART and takes the bytes meant for them.
- Progress and errors are in the device log, prefixed with `[ZNP router]` / `[EZSP router]`.

## The modules in your own scripts
```berry
import sys
sys.path().push("/be")       # where an uploaded znp.be / ember.be is
import ember
import ZB

ZB.suspend(1, true)          # the radio for the script
var e = ember.Ember(1)       # radio module number
if e.start()                 # restart the radio's firmware, agree on the EZSP version
  SLZB.log(format("EZSP %d, network state %d", e.ver, e.networkState()))
end
ZB.suspend(1, false)
```

- **`znp.Znp(chip)`**: `send()`, `cmd()` (a request and its response), `poll()` (the next frame), `waitFor()`, `keep()`, `flush()`, and the commands `ping()`, `reset()`, `version()`, `nvRead()`, `nvWrite()`, `deviceInfo()`, `extNwkInfo()`, `nwkDiscovery()` (the networks around), `mgmtLqi()` (a neighbour table), `afRegister()`, `afIncoming()`, `afDataRequest()`.
- **`ember.Ember(chip)`**: `start()`, `cmd()` (a command and its response), `poll()` (the next callback), `wait()`, `waitFor()`, `status()`, and the commands `setConfig()`, `addEndpoint()`, `networkInit()`, `networkState()`, `networkParameters()`, `nodeId()`, `eui64()`, `setInitialSecurityState()`, `setExtendedSecurityBitmask()`, `scan()`, `networkFound()`, `joinNetwork()`, `leaveNetwork()`, `updateTcLinkKey()`, `waitStackStatus()`, `neighbors()`, `childCount()`, `childJoin()`, `incoming()`, `sendUnicast()`.
- Both have `idle`: a function the class calls while a method waits for the radio, e.g. to serve the page of an app (it must not call the class itself). The SLZB-OS app **Software Zigbee Router** (repository slzb-os-apps, folder `zb_router`) is built on these modules.

Every method is described in a comment above it in the module's file. An EFR32 radio expects an acknowledgement of everything it reports: a script that uses `ember` waits with `e.wait(ms)` or `e.poll(ms)`, not with `SLZB.delay()`.
