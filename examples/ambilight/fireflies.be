#META {"start":0}
# Fireflies: LEDs light up one by one at random in warm colors, glow and fade out slowly.
# Ultima devices only!

import AMBILIGHT, math

var N = AMBILIGHT.LED_COUNT
var CHANCE = 6   # % per frame that a dark LED lights up
var SPEED = 30   # ms per frame
var level = []   # 0..255
var rising = []  # true while the LED lights up
var tint = []    # its color at full brightness
for i : 0 .. N - 1
  level.push(0)
  rising.push(false)
  tint.push(0)
end

def dim(c, k)
  var r = (((c >> 16) & 0xFF) * k) >> 8
  var g = (((c >> 8) & 0xFF) * k) >> 8
  var b = ((c & 0xFF) * k) >> 8
  return (r << 16) | (g << 8) | b
end

# a warm color: red at full, green from orange to light yellow, a little blue
def warm()
  return 0xFF0000 | ((70 + math.rand() % 150) << 8) | (math.rand() % 30)
end

math.srand(SLZB.millis())
if !AMBILIGHT.take()
  SLZB.log("fireflies: another script draws the strip")
  return
end
SLZB.log("fireflies: started")

while true
  if math.rand() % 100 < CHANCE
    var i = math.rand() % N
    if level[i] == 0 && !rising[i]
      rising[i] = true
      tint[i] = warm()
    end
  end
  for i : 0 .. N - 1
    if rising[i]
      level[i] += 18
      if level[i] >= 255
        level[i] = 255
        rising[i] = false
      end
    elif level[i] > 0
      level[i] = level[i] * 245 / 256  # a slow fade
      if level[i] < 3 level[i] = 0 end
    end
    AMBILIGHT.setPixel(i, dim(tint[i], level[i]))
  end
  AMBILIGHT.show()
  SLZB.delay(SPEED)
end
