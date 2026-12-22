#META {"start":0}
# Temperature gauge: the device's chip temperature as a bar from green (LOW) to red (HIGH). The last LED of the
# bar is lit as far as the temperature has come into it and pulses slowly.
# Ultima devices only!

import AMBILIGHT, math

var LOW = 35.0    # °C: no LED
var HIGH = 75.0   # °C: every LED
var BRIGHT = 160  # of the bar, 0..255
var N = AMBILIGHT.LED_COUNT

# hue, saturation, value 0..255 -> 0xRRGGBB
def hsv(h, s, v)
  var region = (h % 256) / 43
  var rem = ((h % 256) - region * 43) * 6
  var p = (v * (255 - s)) >> 8
  var q = (v * (255 - ((s * rem) >> 8))) >> 8
  var u = (v * (255 - ((s * (255 - rem)) >> 8))) >> 8
  var r = v
  var g = u
  var b = p
  if region == 1
    r = q  g = v  b = p
  elif region == 2
    r = p  g = v  b = u
  elif region == 3
    r = p  g = q  b = v
  elif region == 4
    r = u  g = p  b = v
  elif region == 5
    r = v  g = p  b = q
  end
  return (r << 16) | (g << 8) | b
end

if !AMBILIGHT.take()
  SLZB.log("gauge: another script draws the strip")
  return
end
SLZB.log("gauge: started")

var temp = SLZB.getCoreTemp()
var frame = 0
var phase = 0.0
while true
  if frame % 40 == 0  # every 2 s
    temp = SLZB.getCoreTemp()
  end
  if frame % 600 == 0  # every 30 s
    SLZB.log("gauge: " .. temp .. " °C")
  end

  var fill = (temp - LOW) / (HIGH - LOW) * N  # LEDs, with a part of the last one
  if fill < 0 fill = 0.0 end
  if fill > N fill = real(N) end
  var full = int(fill)
  var pulse = 0.75 + 0.25 * math.sin(phase)

  for i : 0 .. N - 1
    var hue = 85 - 85 * i / (N - 1)  # green .. red along the bar
    var v = 0
    if i < full
      v = BRIGHT
    elif i == full
      v = int(BRIGHT * (fill - full) * pulse)
    end
    AMBILIGHT.setPixel(i, hsv(hue, 255, v))
  end
  AMBILIGHT.show()

  frame += 1
  phase += 0.15
  if phase > 2 * math.pi
    phase -= 2 * math.pi
  end
  SLZB.delay(50)
end
