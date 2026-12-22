#META {"start":0}
# Draw the strip yourself: a dot with a fading tail runs around the strip for 30 seconds,
# then the strip is given back and the effect set on the Ambilight page runs again.
# Ultima devices only!

import AMBILIGHT, TIMER

if !AMBILIGHT.take()
  SLZB.log("another script draws the strip")
  return
end

var pos = 0
var steps = 0

# the color `c` (0xRRGGBB) with each channel scaled to `level` / 255
def dim(c, level)
  var r = ((c >> 16) & 0xFF) * level / 255
  var g = ((c >> 8) & 0xFF) * level / 255
  var b = (c & 0xFF) * level / 255
  return (r << 16) | (g << 8) | b
end

var timer_id
timer_id = TIMER.setInterval(def ()
  # every LED a bit darker: the tail
  for i : 0 .. AMBILIGHT.LED_COUNT - 1
    AMBILIGHT.setPixel(i, dim(AMBILIGHT.getPixel(i), 140))
  end
  AMBILIGHT.setPixel(pos, 0xFF6000)
  AMBILIGHT.show()

  pos = (pos + 1) % AMBILIGHT.LED_COUNT
  steps += 1
  if steps >= 30000 / 60
    TIMER.clear(timer_id)
    AMBILIGHT.release()
    SLZB.log("done, the strip is given back")
  end
end, 60)
