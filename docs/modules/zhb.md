# ZHB — Zigbee Hub (Device Control)

> Available since: v2.9.6. Individual additions noted below.

Access and control your Zigbee devices — relays, lamps, sensors, buttons — directly from Berry scripts.

## Quick Example

```berry
import ZHB

ZHB.waitForStart(0xff)

var relay = ZHB.getDevice("Kitchen Relay")
relay.sendOnOff(1)  # turn on
```

## API Reference

### Module Functions

| Function | Description |
|----------|-------------|
| `ZHB.getDevice(identifier:string\|int) -> ZigbeeDevice` | Get device by name (`string`), network address (`int`), or IEEE address (`string`, format `"0x0000000000000000"`). Returns: `ZigbeeDevice` (or error if not found). |
| `ZHB.getDevices() -> list` | All paired devices as a `list` of `ZigbeeDevice` instances (may be empty). *(since v3.3.8.dev8)* |
| `ZHB.dataReceive(timeout:int=0) -> map` | Next parsed value or command from any paired device, `nil` if nothing arrived. `timeout`: ms, `0` — just check, `-1` — wait forever. Result keys: `ieee`, `name`, `nwk`, `ep`, `cl`, `lqi`, `status`, `manufCode`, `zType`, attributes: `attr`, `value`; commands: `cmd`, `action`. See *Receiving Device Data* below. ESP32-S3 devices only. *(since v3.3.8.dev8)* |
| `ZHB.zclReceive(timeout:int=0) -> map` | Next raw incoming ZCL frame from any device, `nil` if nothing arrived. `timeout`: ms, `0` — just check, `-1` — wait forever. Result keys: `ieee`, `nwk`, `ep`, `dstEp`, `cl`, `group`, `lqi`, `broadcast`, `specific`, `dir`, `manufCode`, `seq`, `cmd`, `zcl`, `payload`. See *Raw ZCL Frames* below. ESP32-S3 devices only. *(since v3.3.8.dev8)* |
| `ZHB.waitForStart(timeout:int) -> nil` | Block until Zigbee Hub is fully started. Max 254 seconds. Use `255` to wait forever. |
| `ZHB.permitJoin(time:int, addr:int?) -> nil` | Open network for new devices. `time`: 1–254 sec (more is 254: a network is never left open for good), `0` = close. `addr` (optional): specific device address. *(since v3.0.6)* |
| `ZHB.mqttAction(topic:string, payload:string) -> int\|nil` | Run a Zigbee Hub MQTT command locally (same handlers as a real MQTT message on `{base}/cmd/...` or `{base}/write/...`, incl. ZCN converters). *(since v3.3.8: returns a request id for `ZHB.await()`)* Returns: request id (`int`) for cmd/write topics, `nil` otherwise. |
| `ZHB.await(seq:int, timeoutMs:int=3000) -> bool` | Block until the device answers the request `seq`. See *Waiting for a Response* below. *(since v3.3.8)* |
| `ZHB.on_response(seq:int, callback:function(ok:bool, status:int\|nil) -> nil, timeoutMs:int=3000) -> bool` | Non-blocking variant: `callback(ok, status)`. *(since v3.3.8)* |
| `ZHB.lastStatus() -> int\|nil` | Raw ZCL status of the last `ZHB.await()`. *(since v3.3.8)* |

### Class ZigbeeDevice

#### Device Information

| Function | Description |
|----------|-------------|
| `ZigbeeDevice.getName() -> string` | User-set device name |
| `ZigbeeDevice.getIeee() -> string` | Device IEEE as HEX string |
| `ZigbeeDevice.getModel() -> string` | Device model |
| `ZigbeeDevice.getManuf() -> string` | Device manufacturer |
| `ZigbeeDevice.getNwk() -> int` | Network address |
| `ZigbeeDevice.getAppVersion() -> int` | Application version (Basic `0x0001`), `-1` if not known. *(since v3.5.0.dev1)* |
| `ZigbeeDevice.getHwVersion() -> int` | Hardware version (Basic `0x0003`), `-1` if not known. *(since v3.5.0.dev1)* |
| `ZigbeeDevice.getDateCode() -> string` | Date code (Basic `0x0006`), `""` if not known. *(since v3.5.0.dev1)* |
| `ZigbeeDevice.getSwBuildId() -> string` | Software build ID (Basic `0x4000`), `""` if not known. *(since v3.5.0.dev1)* |
| `ZigbeeDevice.getManufCode() -> int` | Manufacturer code of the node descriptor, `-1` if not known. *(since v3.5.0.dev1)* |
| `ZigbeeDevice.getEpProfile(endpoint:int) -> int` | Profile ID of the endpoint (`0x0104` Home Automation), `-1` if the endpoint or its ID is not known. *(since v3.5.0.dev1)* |
| `ZigbeeDevice.getEpDeviceId(endpoint:int) -> int` | Device ID of the endpoint (`0x0302` temperature sensor, ...), `-1` if the endpoint or its ID is not known. *(since v3.5.0.dev1)* |
| `ZigbeeDevice.getPS() -> int` | Power source |
| `ZigbeeDevice.getBattery() -> int` | Battery percentage |
| `ZigbeeDevice.getIAS() -> int` | IAS type |
| `ZigbeeDevice.getLastSeen() -> int` | Timestamp of last received packet |
| `ZigbeeDevice.getLqi() -> int` | Link quality indicator |
| `ZigbeeDevice.matcher(manufacturer:string, model:string) -> bool` | Check if device matches manufacturer and model. **Case sensitive.** |

#### Control Commands

| Function | Description |
|----------|-------------|
| `ZigbeeDevice.sendOnOff(state:int, channel:int=1) -> int` | Turn on (`1`), off (`0`), or toggle (`2`). `channel` optional, defaults to 1. |
| `ZigbeeDevice.sendBri(brightness:int, channel:int=1) -> int` | Set brightness (1–254). `channel` optional. |
| `ZigbeeDevice.sendColor(color:string, channel:int=1) -> int` | Set color. Format: `"#rrggbb"` or `"r,g,b"`. `channel` optional. |
| `ZigbeeDevice.sendColorTemp(mireds:int, channel:int=1) -> int` | Set color temperature in [mireds](https://en.wikipedia.org/wiki/Mired). `channel` optional. |
| `ZigbeeDevice.sendCmd(endpoint:int, cluster:int, command:int, payload:bytes?, manufCode:int?) -> int` | Send any ZCL command. `payload` (`bytes`) optional. `manufCode` builds a manufacturer-specific frame *(since v3.3.8.dev7)*. Returns ZCL transaction number (`int`). |
| `ZigbeeDevice.readAttr(endpoint:int, cluster:int, attr:int, ...attrs:int) -> int` | Request attribute read. Does **not** wait for response. Supports multiple attributes. Returns ZCL transaction number (`int`). *(since v3.0.6)* |
| `ZigbeeDevice.writeAttr(endpoint:int, cluster:int, attr:int, dtype:int, payload:bytes, manufCode:int?) -> int` | ZCL Write Attribute with a raw payload. `manufCode` makes the write manufacturer-specific *(since v3.3.8.dev7)*. Returns ZCL transaction number (`int`). |

```berry
dev.sendOnOff(1)         # turn on relay
dev.sendOnOff(0)         # turn off relay
dev.sendOnOff(2)         # toggle relay (on→off or off→on)
dev.sendOnOff(1, 2)      # turn on relay channel 2
dev.sendColor("#0062ff") # send hex color
dev.sendColor("0,0,255") # send RGB color
dev.sendColorTemp(180)   # daylight color temperature
dev.sendCmd(1, 6, 1)     # turn on via raw ZCL command

# readAttr examples:
dev.readAttr(1, 0x0b04, 0x0505)                # request AC voltage (Electrical Measurement cluster)
dev.readAttr(1, 0x0b04, 0x0505, 0x0508, 0x050b) # request voltage, current, and power at once
```

#### Reading Values

| Function | Description |
|----------|-------------|
| `ZigbeeDevice.getVal(endpoint:int, cluster:int, attribute:int) -> bool\|real\|int\|string\|bytes` | Last saved value from the device. Returns `nil` if not yet reported. |

```berry
# Read temperature from a sensor (cluster 0x0402, attribute 0)
var temp = sensor.getVal(1, 0x0402, 0)

# Read on/off state of a relay (cluster 6, attribute 0)
var state = relay.getVal(1, 6, 0)
```

#### Waiting for a Response *(since v3.3.8)*

Every send function (`sendOnOff`, `sendBri`, `sendColor`, `sendColorTemp`, `sendCmd`,
`sendTuyaData`, `readAttr`, `writeAttr`, `confReporting`) returns a ZCL transaction
number (`seq`). The `ZHB` module offers two ways to get the device's answer for it
(the target device is resolved from `seq` automatically):

| Function | Description |
|----------|-------------|
| `ZHB.await(seq:int, timeoutMs:int=3000) -> bool` | **Blocking.** Waits until the response for `seq` arrives. Default timeout 3000 ms (also for `timeoutMs` ≤ 0), max 30000 (larger values are cut to it). Returns: `true` only when the device answered with ZCL **SUCCESS**; `false` on any error status, timeout or failed send. Raises an error when `seq` is unknown (not one of the last remembered requests) or no wait slot is free, and when called outside the main script code (see the rules below). |
| `ZHB.lastStatus() -> int\|nil` | Raw ZCL status of the last `ZHB.await()` in this script (for diagnostics after a `false`). Returns: `int` (`0` = success) or `nil` on timeout / failed send. |
| `ZHB.on_response(seq:int, callback:function(ok:bool, status:int\|nil) -> nil, timeoutMs:int=3000) -> bool` | **Non-blocking.** `callback(ok, status)` is called when the response (or timeout) arrives and the script is free to run it (see the rules below): `ok` — `bool` like `await()`, `status` — raw ZCL status or `nil` on timeout. Timeout limits as for `await()`. Returns: `bool` — `false` if `seq` is unknown or too many pending waits. |

`ZHB.mqttAction()` is awaitable too: for `cmd`/`write` topics it returns a request id and the
wait resolves on the **next** response from the target endpoint/cluster (the MQTT/ZCN handlers
behind it may send several packets, so there is no single transaction number to match).

Which response counts:

- commands (`sendOnOff`, `sendCmd`, ...) — the ZCL *Default Response*;
- `mqttAction("<base>/cmd/...")` / `mqttAction("<base>/write/...")` — the first response from
  that endpoint/cluster after the call;
- `readAttr` — the *Read Attributes Response*; by the time `await()` returns / the callback
  runs, the values are already stored, read them with `getVal()`;
- `writeAttr` — *Write Attributes Response*; `confReporting` — *Configure Reporting Response*.

```berry
import ZHB
var relay = ZHB.getDevice("0xa4c1389ffb198304")
var sensor = ZHB.getDevice("0x00158d0001a2b3c4")

# synchronous style - plain sequential code
if ZHB.await(relay.sendOnOff(1))
  SLZB.log("relay is on")
else
  SLZB.log("relay failed, ZCL status: " .. str(ZHB.lastStatus()))  # nil = no answer
end

if ZHB.await(sensor.readAttr(1, 0x0402, 0), 2000)
  SLZB.log("temperature: " .. sensor.getVal(1, 0x0402, 0))
end

# MQTT-style action (goes through ZCN converters like a real MQTT message)
if ZHB.await(ZHB.mqttAction("zhub/cmd/a4c1389ffb198304/1/0006/01", ""))
  SLZB.log("relay confirmed the ON command")
end

# asynchronous style - the script continues, the callback fires later
ZHB.on_response(relay.sendOnOff(2), def (ok, status)
  if ok
    SLZB.log("toggled " .. relay.getName())
  elif status == nil
    SLZB.log("toggle timed out")
  else
    SLZB.log("toggle refused, ZCL status " .. status)
  end
end)
```

Rules:

- `ZHB.await()` works in the **main script code only**. Inside any callback it raises an error —
  use `ZHB.on_response()` there: ZCN converter callbacks and `ZHB.on_message` handlers run on the
  Zigbee Hub task that delivers the responses (blocking there would deadlock), the other callbacks
  (TIMER, MQTT, ...) run on system tasks that must not block for seconds.
- While a script is blocked in `ZHB.await()` its callbacks (TIMER, ZCN, on_message, on_response)
  **keep running** as usual — the wait only pauses the code that called `await()`. If one of these
  callbacks fails meanwhile, `await()` raises an error when it returns and the script stops (as
  after any callback error). If a callback still holds the script 10 s after the wait ended, the
  script is stopped with an error.
- An `on_response()` callback runs only when the script is free: its main code has finished, or
  waits in `ZHB.await()`. When the response arrives while the main code is busy (a running loop,
  `SLZB.delay()`, a blocking `ZHB.dataReceive()` / `ISC.receive()`, ...) for more than 50 ms, the
  callback is dropped (a line in the system log). A script with an endless main loop should wait
  with `ZHB.await()` instead.
- Commands sent with the "disable default response" flag never get a Default Response:
  `await()` returns `false` (`lastStatus()` is `nil`) / the callback receives `status = nil`.
- Call `await()`/`on_response()` right after the send: `seq` is an 8-bit rolling counter and
  only the last 16 requests are remembered (5 on ESP32 devices without the S3 chip).
- Up to 16 pending waits at a time across all scripts (5 on ESP32 devices without the S3 chip).

#### Binding *(since v3.0.6)*

| Function | Description |
|----------|-------------|
| `ZigbeeDevice.bindToHub(srcEp:int, srcCl:int) -> bool` | Bind endpoint/cluster to the hub. |
| `ZigbeeDevice.bindToDevice(srcEp:int, srcCl:int, dstIeee:string, dstEp:int) -> bool` | Bind to another device. `dstIeee` in hex string format. |
| `ZigbeeDevice.bindToGroup(srcEp:int, srcCl:int, dstGroupAddr:int) -> bool` | Bind to a group address. |

### Class ZclAttrRecord

One value or command a device sent, as the hub parsed it: an attribute value (a report or a read response) or a ZCL command (a remote's button). Scripts get it in the callbacks of a ZCN device converter (`import ZCN`) — `on_normalize(record, dev)`, `on_serialization(record, dev, data)` and the cluster's `on_cmd(dev, record)` — and never create one. A record is valid **only inside the callback** it was passed to: do not keep it in a variable for later (a `TIMER`, the next callback).

#### Address and Type

| Function | Description |
|----------|-------------|
| `ZclAttrRecord.getEp() -> int` | Endpoint the value or command came from. |
| `ZclAttrRecord.getCl() -> int` | Cluster id (`0x0006` On/Off, `0x0402` Temperature, `0xEF00` Tuya, ...). |
| `ZclAttrRecord.getAttr() -> int` | Attribute id of a value. For a command: the command id — except the Tuya On/Off commands `0xFC` / `0xFD`, where it is the first payload byte (the button event); use `cmdId()` for commands. |
| `ZclAttrRecord.getSub() -> int` | Field of the attribute value the record holds (several entities of one value: voltage, current and power of one Tuya datapoint); `0` — the whole value. |
| `ZclAttrRecord.getStatus() -> int` | ZCL status of the value: `0` success, `0x86` unsupported attribute, ... |
| `ZclAttrRecord.getZtype() -> int` | ZCL data type of the value (`0x10` bool, `0x20` uint8, `0x21` uint16, `0x29` int16, `0x42` string, ...; a Tuya datapoint type on cluster `0xEF00`); `255` for a command. |
| `ZclAttrRecord.getSMtype() -> int` | How the hub stores the value — compare with the `ZclAttrRecord.TYPE_*` constants below. |
| `ZclAttrRecord.getManufCode() -> int` *(since v3.3.8.dev7)* | Manufacturer code of the frame, `0` for a standard frame. |
| `ZclAttrRecord.matcher(cl:int, attr:int, ep:int?) -> bool` | `true` when the record is that cluster and attribute (and endpoint, when given). |
| `ZclAttrRecord.isTuya() -> bool` | `true` for the Tuya cluster `0xEF00` (a datapoint: `getAttr()` is its number). |
| `ZclAttrRecord.hasPayload() -> bool` | `true` when the record holds a value (any type but `TYPE_NONE`; a command record too). |

#### Reading the Value

| Function | Description |
|----------|-------------|
| `ZclAttrRecord.asInt() -> int` | The value as a signed 32-bit integer (`TYPE_I32`, `TYPE_U32`, `TYPE_BOOL`: 0 / 1). |
| `ZclAttrRecord.asFloat() -> real` | The value of a `TYPE_FLOAT` record. |
| `ZclAttrRecord.asStr() -> string` | The value of a `TYPE_STR` record; raises an error for any other type. |
| `ZclAttrRecord.asBytes() -> bytes` *(working since v3.4.5.dev2)* | The bytes of a `TYPE_BUF` record (octet strings, Tuya raw datapoints, arrays) or of a `TYPE_STR` one; raises an error for any other type. |
| `ZclAttrRecord.asLumiStruct(start:int=0) -> map` | Xiaomi / Aqara TLV records of a `TYPE_BUF` value (Basic `0xFF01`, `0xFCC0` attribute `0x00F7`) as `{tag: number}` (`int`, `real` for float types; strings are skipped). `start`: offset of the first record. |
| `ZclAttrRecord.getMSB16() -> int` | High 16 bits of the 32-bit value. |
| `ZclAttrRecord.getLSB16() -> int` | Low 16 bits of the 32-bit value. |

#### Commands

| Function | Description |
|----------|-------------|
| `ZclAttrRecord.isCmd() -> bool` | `true` for a command record. |
| `ZclAttrRecord.cmdId() -> int` *(since v3.4.5.dev2)* | ZCL command id of a command record (Tuya On/Off `0xFC` / `0xFD` included), `-1` for an attribute value. |
| `ZclAttrRecord.cmdPayload() -> bytes\|nil` *(since v3.4.5.dev2)* | Payload of the command: the bytes after the ZCL header and command id, empty `bytes()` for a command without one. Only inside the `on_cmd` callback the record was passed to; `nil` anywhere else, for an attribute value and for a command a converter made of a value. |
| `ZclAttrRecord.isCmdPayload() -> bool` | `true` for a record of type `TYPE_CMD_PAYLOAD` (the hub makes none today: read the payload with `cmdPayload()`). |

#### Changing the Record

Inside `on_normalize` a converter rewrites the record before the hub stores and publishes it: a new value (scaled, decoded), another address (a proprietary value redirected to a standard attribute — the target attribute must exist in the converter with `ram: true`), or a command made of a value (`setCmd()`: the hub then hands it to the cluster's `on_cmd`).

| Function | Description |
|----------|-------------|
| `ZclAttrRecord.setInt(value:int) -> nil` | Store a signed integer (`TYPE_I32`). |
| `ZclAttrRecord.setUInt(value:int) -> nil` | Store an unsigned integer (`TYPE_U32`). |
| `ZclAttrRecord.setFloat(value:real) -> nil` | Store a float (`TYPE_FLOAT`). |
| `ZclAttrRecord.setBool(value:bool) -> nil` | Store a bool (`TYPE_BOOL`). |
| `ZclAttrRecord.setStr(value:string) -> nil` | Store a string (`TYPE_STR`, a copy). |
| `ZclAttrRecord.setBuf(data:bytes) -> nil` | Store a copy of `data` (`TYPE_BUF`, 1–255 bytes). |
| `ZclAttrRecord.setCmd(cmdId:int, tuyaCluster:int=0) -> nil` | Turn the record into a command record with id `cmdId` (`tuyaCluster`: the value of the record, `0xFC` / `0xFD` for a Tuya On/Off command). |
| `ZclAttrRecord.setMSB16(value:int) -> nil` | Replace the high 16 bits of the 32-bit value. |
| `ZclAttrRecord.setLSB16(value:int) -> nil` | Replace the low 16 bits of the 32-bit value. |
| `ZclAttrRecord.setEp(ep:int) -> nil` | Move the record to another endpoint. |
| `ZclAttrRecord.setCl(cl:int) -> nil` | Move the record to another cluster. |
| `ZclAttrRecord.setAttr(attr:int) -> nil` | Move the record to another attribute. |

#### Storage Types

| Constant | Value | Description |
|----------|-------|-------------|
| `ZclAttrRecord.TYPE_NONE` | 0 | No value. |
| `ZclAttrRecord.TYPE_U32` | 1 | Unsigned integer, bitmap, enum (`asInt()`). |
| `ZclAttrRecord.TYPE_I32` | 2 | Signed integer (`asInt()`). |
| `ZclAttrRecord.TYPE_FLOAT` | 3 | Float, also integers wider than 32 bits (`asFloat()`). |
| `ZclAttrRecord.TYPE_BUF` | 4 | Byte array (`asBytes()`). |
| `ZclAttrRecord.TYPE_STR` | 5 | String (`asStr()`). |
| `ZclAttrRecord.TYPE_BOOL` | 6 | Bool (`asInt()`: 0 / 1). |
| `ZclAttrRecord.TYPE_CMD` | 7 | A command. |
| `ZclAttrRecord.TYPE_CMD_PAYLOAD` | 8 | A command with its payload stored (not made by the hub today). |

```berry
# on_normalize: a temperature the device reports in 0.01 °C as a signed integer
def norm_temp(record, dev)
  record.setFloat(record.asInt() / 100.0)
end

# on_cmd of the On/Off cluster: a remote sending its zone button as 0xFD 00 00 NN
def on_cmd_onoff(dev, record)
  var p = record.cmdPayload()
  if record.cmdId() == 0xfd && p != nil && size(p) == 3 && p[2] > 0
    return "zone_" .. p[2]       # the action, published as an HA trigger
  end
  return nil                     # no action: the command goes to MQTT as data (cmd, payload)
end
```

### Identifying Devices in Callbacks

ZigbeeDevice has **no `getIeee()` method**. To identify which device triggered an `on_action` callback, look up the device by IEEE once at startup, then compare by network address (`getNwk()`) inside the callback:

```berry
# Look up once at startup
var btn = ZHB.getDevice("0xe456acfffe603d1e")

def on_action(action, dev)
  # Compare by network address — works even if device has no name
  if dev.getNwk() == btn.getNwk() && action == "single"
    SLZB.log("Button pressed!")
  end
end
ZHB.on_action(on_action)
```

If the device has a **custom name** set, you can also match by name:

```berry
var btn = ZHB.getDevice("My Button")
var btnName = btn.getName()

def on_action(action, dev)
  if dev.getName() == btnName && action == "single"
    SLZB.log("Button pressed!")
  end
end
ZHB.on_action(on_action)
```

> **Important:** Many devices have **no custom name** — `getName()` returns `""`. In that case, always use the IEEE/NWK matching pattern above.

### Listing Paired Devices (since v3.3.8.dev8)

`ZHB.getDevices()` returns every paired device as a regular Berry `list` of `ZigbeeDevice` instances — iterate it, filter it, take its `.size()`:

```berry
import ZHB
import SLZB

ZHB.waitForStart(255)

var devs = ZHB.getDevices()
SLZB.log("paired devices: " .. str(devs.size()))

for dev: devs
  SLZB.log(dev.getIeee() .. " " .. dev.getModel() ..
           " (" .. (dev.hasName() ? dev.getName() : "no name") .. "), lqi " .. str(dev.getLqi()))
end
```

### Receiving Device Data (since v3.3.8.dev8)

`ZHB.dataReceive()` gives a script every value the hub receives from paired devices, already decoded: temperature in °C, humidity in %, on/off as `bool`, and so on. These are the same values the hub shows on the dashboard and publishes to MQTT. Commands sent by devices (button clicks, remotes) arrive too, with the recognized action string. Available on ESP32-S3 devices (U-series, MRU, Ultima).

Each value goes to **every** script that uses `dataReceive()`, and each script gets its own copy. A script starts receiving with its **first** `dataReceive()` call, and values that arrived before it are not delivered, so call it once at the script start. Up to 8 values are buffered per script: when the script does not keep up, the oldest are dropped. The subscription ends when the script stops.

A waiting `dataReceive()` blocks the whole script. Inside `TIMER` or event callbacks call it only with `timeout = 0` (poll): callbacks of all scripts are serialized, so a blocking wait there stalls every script.

| Key | Type | Description |
|-----|------|-------------|
| `ieee` | string | Device IEEE, same format as `ZigbeeDevice.getIeee()` |
| `name` | string | Device name, `""` if not set |
| `nwk` | int | Device network address — `ZHB.getDevice(msg["nwk"])` |
| `ep` | int | Endpoint |
| `cl` | int | Cluster id, e.g. `0x0402` temperature |
| `lqi` | int | Link quality of the device |
| `status` | int | ZCL status, `0` = success. A failed read arrives with an error status and no `value` |
| `manufCode` | int | Manufacturer code of a manufacturer-specific attribute, `0` otherwise |
| `zType` | int | ZCL data type of the attribute (Tuya DP type for cluster `0xEF00`) |
| `attr` | int | Attribute: attribute id (Tuya: DP number) |
| `sub` | int | Attribute: part of the attribute value this entry holds, when the device converter splits one value into several entities (e.g. voltage, current and power of one Tuya datapoint). Missing for an ordinary attribute *(since v3.4.1.dev1)* |
| `value` | int\|real\|bool\|string\|bytes | Attribute: decoded value, the same one published to MQTT. Missing if the attribute had no value |
| `cmd` | int | Command: ZCL command id (instead of `attr` / `value`) |
| `action` | string | Command: the recognized action, e.g. `"single"`, `"double"`, `"on"`, the same string as in `ZHB.on_action()`. Missing if the command is not mapped to an action |

Common clusters and their `value`:

| Cluster | `cl` | `value` |
|---------|------|---------|
| On/Off | `0x0006` | `bool` |
| Level | `0x0008` | `int`, 0–254 |
| Illuminance | `0x0400` | `real`, lux |
| Temperature | `0x0402` | `real`, °C |
| Pressure | `0x0403` | `real`, kPa |
| Humidity | `0x0405` | `real`, % |
| Occupancy | `0x0406` | `int`, `1` — occupied |
| IAS Zone (motion, door, water leak, smoke) | `0x0500` | `int`, zone status bits: bit 0 — alarm |
| Power Configuration (battery) | `0x0001` | `int`, % |

Devices with a converter (Tuya, Aqara and others) may use their own clusters and values — log the messages to see them.

To check the exact values of your devices, log every message first:

```berry
import ZHB
import SLZB

ZHB.waitForStart(255)

while true
  var msg = ZHB.dataReceive(-1)
  if msg != nil
    SLZB.log(msg["name"] .. " " .. str(msg))
  end
end
```

Temperature alert from one sensor:

```berry
import ZHB
import SLZB

ZHB.waitForStart(255)
var sensor = ZHB.getDevice("Bedroom sensor")

while true
  var msg = ZHB.dataReceive(-1)
  if msg != nil && msg["nwk"] == sensor.getNwk() && msg["cl"] == 0x0402 && msg.contains("value")
    if msg["value"] > 30
      SLZB.log("Too hot: " .. str(msg["value"]) .. " C")
    end
  end
end
```

`ZHB.dataReceive()` fits scripts that react to many devices in one place. For button actions of one device, `ZHB.on_action()` works as well. For frames the hub does not decode, use `ZHB.zclReceive()`.

### Raw ZCL Frames (since v3.3.8.dev8)

`ZHB.zclReceive()` gives a script every incoming ZCL frame exactly as the device sent it — any cluster, any command (attribute reports, read responses, cluster commands, manufacturer-specific frames), before converters and MQTT processing. Use it for devices or commands the hub does not decode itself. Available on ESP32-S3 devices (U-series, MRU, Ultima).

Each frame is delivered to **every** script that uses `zclReceive()` — each script gets its own copy. A script starts receiving with its **first** `zclReceive()` call; frames that arrived before it are not delivered, so call it once at the script start. Up to 8 frames are buffered per script: when the script does not keep up, the oldest are dropped. The subscription ends when the script stops.

A waiting `zclReceive()` blocks the whole script. Inside `TIMER` or event callbacks call it with `timeout = 0` (poll) only — callbacks of all scripts are serialized, so a blocking wait there stalls every script.

| Key | Type | Description |
|-----|------|-------------|
| `ieee` | string | Sender IEEE, same format as `ZigbeeDevice.getIeee()`. Missing when the sender is not in the device list yet (joining) |
| `nwk` | int | Sender network address — `ZHB.getDevice(msg["nwk"])` |
| `ep` | int | Source endpoint |
| `dstEp` | int | Destination endpoint |
| `cl` | int | Cluster id |
| `group` | int | Group id for group-addressed frames, `0` otherwise |
| `lqi` | int | Link quality of the frame |
| `broadcast` | bool | Frame was sent as a broadcast |
| `specific` | bool | `true` — cluster-specific command, `false` — global (profile-wide) command such as attribute report `0x0A` |
| `dir` | int | `0` — client to server, `1` — server to client |
| `manufCode` | int | Manufacturer code of a manufacturer-specific frame, `0` otherwise |
| `seq` | int | ZCL transaction sequence number |
| `cmd` | int | ZCL command id |
| `zcl` | bytes | The whole ZCL frame: header + payload |
| `payload` | bytes | ZCL payload only (after the header) |

```berry
import ZHB
import SLZB

ZHB.waitForStart(255)

while true
  var msg = ZHB.zclReceive(-1)
  if msg == nil continue end

  # Scenes cluster (0x0005) recall command from a remote
  if msg["cl"] == 0x0005 && msg["specific"] && msg["cmd"] == 0x05
    var p = msg["payload"]
    # payload: group id (u16, little endian), scene id (u8)
    SLZB.log("recall scene " .. str(p[2]) .. " of group " .. str(p.get(0, 2)) .. " from nwk " .. str(msg["nwk"]))
  end
end
```

### Events

| Function | Description |
|----------|-------------|
| `ZHB.on_action(callback:function(action:string, dev:ZigbeeDevice) -> nil) -> nil` *(since v3.2.6.dev1)* | Called when a Zigbee device sends an action — button click, double click, long press, rotary encoder rotation, etc. |

#### ZHB.on_action(callback:function(action:string, dev:ZigbeeDevice) -> nil) -> nil *(since v3.2.6.dev1)*

Called when a Zigbee device sends an action — button click, double click, long press, rotary encoder rotation, etc.

Callback receives two arguments:
- `action` (`string`) — e.g. `"single"`, `"btn_double_1"`, `"rotate_right_1"`
- `dev` (`ZigbeeDevice`) — the device that triggered the action

```berry
var btn = ZHB.getDevice("0xe456acfffe603d1e")

def on_action(action, dev)
  if dev.getNwk() == btn.getNwk()
    SLZB.log("[" .. action .. "] from button")
  end
end

ZHB.on_action(on_action)
```

For the full guide with action string tables and advanced examples, see the [Zigbee Button & Action Events guide](../guides/zigbee-button-actions.md).

## See Also

- [Full Guide: Zigbee Button & Action Events](../guides/zigbee-button-actions.md)
- [ZB — Low-level Zigbee Access](zb.md)
- [MQTT — Publish device state](mqtt.md) — Combine ZHB + MQTT for notifications
- [HTTP — Send alerts](http.md) — Combine ZHB + HTTP for webhook notifications
- [Example: Simple Thermostat](../../examples/zigbee_hub/simple_thermostat.be)
