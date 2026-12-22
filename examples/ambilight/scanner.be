#META {"start":0}
# Scanner: two comets with fading tails start at one LED, run around both halves of the strip, meet on the far
# side and run back. Every meeting changes their color.
# Ultima devices only!

import AMBILIGHT

var N = AMBILIGHT.LED_COUNT
var HALF = N / 2
var TAIL = 150   # how much of a LED is left after each step, of 256: smaller = shorter tail
var SPEED = 70   # ms per step
var COLORS = [0xFF2000, 0x00FF40, 0x2040FF, 0xFF00C0, 0xFFC000, 0x00E0FF]

# each channel of c scaled to k / 256
def dim(c, k)
  var r = (((c >> 16) & 0xFF) * k) >> 8
  var g = (((c >> 8) & 0xFF) * k) >> 8
  var b = ((c & 0xFF) * k) >> 8
  return (r << 16) | (g << 8) | b
end

if !AMBILIGHT.take()
  SLZB.log("scanner: another script draws the strip")
  return
end
SLZB.log("scanner: started")

var pos = 0
var step = 1
var color = 0
while true
  for i : 0 .. N - 1
    AMBILIGHT.setPixel(i, dim(AMBILIGHT.getPixel(i), TAIL))
  end
  AMBILIGHT.setPixel(pos, COLORS[color])
  AMBILIGHT.setPixel((N - pos) % N, COLORS[color])
  AMBILIGHT.show()

  pos += step
  if pos == HALF || pos == 0  # the comets met: back, in the next color
    step = -step
    color = (color + 1) % size(COLORS)
  end
  SLZB.delay(SPEED)
end
