# AMBILIGHT — LED Strip Control

> Available since: v3.2.5.dev1 | **Ultima devices only**

Control the WS2812B LED ambilight: set effects, colors, brightness and speed, or draw every LED yourself.

## Quick Example

```berry
AMBILIGHT.setColor(0xFF0000)          # red
AMBILIGHT.setBrightness(254)          # full brightness
AMBILIGHT.setEffect(AMBILIGHT.Eff_Solid)  # static color
```

## API Reference

### Effect Control

| Function | Description |
|----------|-------------|
| `AMBILIGHT.setEffect(effect:int) -> nil` | Set LED effect (use effect constants below). |
| `AMBILIGHT.getEffect() -> int` | Get current effect. |

### Brightness

| Function | Description |
|----------|-------------|
| `AMBILIGHT.setBrightness(bri:int) -> nil` | Set brightness, 0–255. Also scales the frames a script draws. |
| `AMBILIGHT.getBrightness() -> int` | Get current brightness. |

### Speed

| Function | Description |
|----------|-------------|
| `AMBILIGHT.setSpeed(speed:int) -> nil` | Set the time of one animation step in ms, 10–255: smaller is faster. |
| `AMBILIGHT.getSpeed() -> int` | Get current speed. |

### Colors

| Function | Description |
|----------|-------------|
| `AMBILIGHT.setColor(color:int) -> nil` | Set primary color as `0xRRGGBB`. |
| `AMBILIGHT.getColor() -> int` | Get current primary color. |
| `AMBILIGHT.setColor2(color:int) -> nil` | Set secondary color (used by Gradient effect). |
| `AMBILIGHT.getColor2() -> int` | Get current secondary color. |

### Direction

| Function | Description |
|----------|-------------|
| `AMBILIGHT.setDirection(dir:int) -> nil` | `0` = Forward, `1` = Reverse. |
| `AMBILIGHT.getDirection() -> int` | Get current direction. |

### LEDs Off

| Function | Description |
|----------|-------------|
| `AMBILIGHT.isBlanked() -> bool` | `true` while the LEDs are switched off (Settings → LEDs: disabled, or the night mode's dark hours). The strip stays dark then, whatever the effect or the frame of a script. *(since v3.5.0)* |

### Drawing the Strip Yourself

*(since v3.5.0)* A script can take the strip and set every LED itself. While it holds the strip, the effect stops and the system effects (`Sys_*`) are not shown: the strip shows only what the script draws.

| Function | Description |
|----------|-------------|
| `AMBILIGHT.take() -> bool` | Take the strip for this script. `true`: it is this script's (also when it was before). `false`: another script holds it. A strip taken now starts dark. |
| `AMBILIGHT.release() -> bool` | Give the strip back: the effect runs again. `true`: the strip was this script's. A script that ends gives it back by itself. |
| `AMBILIGHT.setPixel(index:int, color:int) -> nil` | Set LED `index` (0 .. `LED_COUNT` - 1) to `0xRRGGBB`. |
| `AMBILIGHT.getPixel(index:int) -> int` | The color of LED `index` in the frame being drawn. |
| `AMBILIGHT.fill(color:int, start:int=0, count:int?) -> nil` | Set `count` LEDs from `start` on (all to the last LED when `count` is not given) to `0xRRGGBB`. |
| `AMBILIGHT.setPixels(rgb:bytes, start:int=0) -> nil` | Set LEDs from `start` on: 3 bytes per LED, R G B. |
| `AMBILIGHT.show() -> nil` | Show the frame drawn so far. The strip changes within a few milliseconds; nothing changes on the strip until `show()`. |

The drawing functions raise `resource_busy` when the strip is not this script's: call `AMBILIGHT.take()` first.

## Constants

| Constant | Value | Description |
|----------|-------|-------------|
| `AMBILIGHT.LED_COUNT` | 12 | Number of LEDs on the strip |

## Effect Constants

Type `AMBILIGHT.Eff` in the script editor to autocomplete all visual effects, or `AMBILIGHT.Sys` for system notifications.

| Constant | Value | Description |
|----------|-------|-------------|
| `AMBILIGHT.Eff_Solid` | 0 | Static solid color |
| `AMBILIGHT.Eff_Off` | 1 | LEDs off |
| `AMBILIGHT.Eff_Blur` | 2 | Moving dot with blur trail |
| `AMBILIGHT.Eff_Rainbow` | 3 | Rotating rainbow |
| `AMBILIGHT.Eff_Breathing` | 4 | Pulsing brightness |
| `AMBILIGHT.Eff_ColorWipe` | 5 | Fill LEDs one-by-one, then clear |
| `AMBILIGHT.Eff_Comet` | 6 | Moving dot with fading tail |
| `AMBILIGHT.Eff_Fire` | 7 | Fire simulation |
| `AMBILIGHT.Eff_Twinkle` | 8 | Random sparkles |
| `AMBILIGHT.Eff_Police` | 9 | Alternating red/blue halves |
| `AMBILIGHT.Eff_Chase` | 10 | Group of LEDs chasing |
| `AMBILIGHT.Eff_ColorCycle` | 11 | All LEDs shift through hues |
| `AMBILIGHT.Eff_Gradient` | 12 | Scrolling blend between color and color2 |
| `AMBILIGHT.Eff_Strobe` | 13 | Fast on/off flash |
| `AMBILIGHT.Sys_Warning` | 14 | 3 yellow blinks, then reverts |
| `AMBILIGHT.Sys_Error` | 15 | 3 red blinks, then reverts |
| `AMBILIGHT.Sys_Ok` | 16 | 3 green blinks, then reverts |
| `AMBILIGHT.Sys_Info` | 17 | 3 blue blinks, then reverts |

## Notes

- All `set*` functions apply immediately and are saved to the config 3 seconds after the last change, at the latest 30 seconds after the first change not saved yet, and before a planned restart *(before v3.5.0: with every call, so a script that animated with `setColor()` wrote the flash with every step; draw the LEDs yourself for animations)*.
- A value out of range raises `value_error` *(since v3.5.0; before, it was taken as it was: effect 30 left the strip without an effect)*. On a device without the strip every function raises `value_error`.
- System effects (`Sys_*`) are one-shot: they blink 3 times and automatically revert to the previous effect. While a script draws the strip they are not shown.
- Color values are 24-bit RGB packed as uint32: `0xRRGGBB`.
- The `color2` field is only used by the Gradient effect.
- Direction applies to: Blur, Rainbow, Color Wipe, Comet, Chase, Gradient.
- The settings (effect, colors, brightness, speed, direction) still change while a script draws the strip; the effect shows them when the strip is given back. The brightness also scales the script's frames.
- The web interface's Ambilight page shows which script draws the strip.

## Examples

### Gradient between two colors

```berry
AMBILIGHT.setColor(0xFF0000)    # red
AMBILIGHT.setColor2(0x0000FF)   # blue
AMBILIGHT.setSpeed(30)
AMBILIGHT.setEffect(AMBILIGHT.Eff_Gradient)
```

### Flash a success notification

```berry
AMBILIGHT.setEffect(AMBILIGHT.Sys_Ok)
# LEDs blink green 3 times, then return to previous effect
```

### Read current state

```berry
var effect = AMBILIGHT.getEffect()
var bri = AMBILIGHT.getBrightness()
var color = AMBILIGHT.getColor()
SLZB.log("Effect: " .. effect .. " Brightness: " .. bri)
```

### A dot running around the strip

```berry
import AMBILIGHT, TIMER

if AMBILIGHT.take()
  var pos = 0
  TIMER.setInterval(def ()
    AMBILIGHT.fill(0x000010)              # dim blue background
    AMBILIGHT.setPixel(pos, 0xFF8000)     # orange dot
    AMBILIGHT.show()
    pos = (pos + 1) % AMBILIGHT.LED_COUNT
  end, 80)
else
  SLZB.log("another script draws the strip")
end
```

### A whole frame at once

```berry
import AMBILIGHT

AMBILIGHT.take()
var frame = bytes()
for i : 0 .. AMBILIGHT.LED_COUNT - 1
  frame.add(i * 20, 1)        # R
  frame.add(0, 1)             # G
  frame.add(255 - i * 20, 1)  # B
end
AMBILIGHT.setPixels(frame)
AMBILIGHT.show()
```

## See Also

- [IR Receiver](ir_receiver.md) — Combine: trigger LED effects from IR remote
- [IR Transmitter](ir_transmitter.md) — Another Ultima-only module
- [BUTTON — Physical button](button.md) — Combine: change LED effect on button press
- [ZHB — Zigbee Hub](zhb.md) — Combine: change LED color based on Zigbee sensor data
- [TIMER — Timers](timer.md) — Run a drawing function every few milliseconds
- [Example: Effects demo](../../examples/ambilight/effects_demo.be)
- [Example: Cycle colors with Zigbee button](../../examples/ambilight/color_cycle_on_button.be)
- [Example: Draw the strip yourself](../../examples/ambilight/pixel_runner.be)
- [Example: Clock face](../../examples/ambilight/clock.be)
- [Example: Plasma](../../examples/ambilight/plasma.be)
- [Example: Scanner](../../examples/ambilight/scanner.be)
- [Example: Fireflies](../../examples/ambilight/fireflies.be)
- [Example: Temperature gauge](../../examples/ambilight/temp_gauge.be)
