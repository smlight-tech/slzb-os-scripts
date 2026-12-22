#META {"start":0}
# Plasma: a rainbow that turns slowly around the strip while two waves of brightness run the other way.
# Ultima devices only!

import AMBILIGHT, math

var N = AMBILIGHT.LED_COUNT
var SPEED = 30  # ms per frame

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
  SLZB.log("plasma: another script draws the strip")
  return
end
SLZB.log("plasma: started")

var hue = 0      # 0..255, the rainbow's turn
var phase = 0.0  # radians, the waves' run
while true
  for i : 0 .. N - 1
    var wave = math.sin(phase - i * 4 * math.pi / N)  # two waves around the strip
    var level = int(150 + 105 * wave)
    AMBILIGHT.setPixel(i, hsv(hue + i * 256 / N, 255, level))
  end
  AMBILIGHT.show()
  hue = (hue + 1) % 256
  phase += 0.12
  if phase > 2 * math.pi
    phase -= 2 * math.pi
  end
  SLZB.delay(SPEED)
end
