#META {"start":0}
# Ambilight clock: the 12 LEDs are a clock face.
#   hour    - red
#   minutes - green, between two LEDs as the minutes go on
#   seconds - blue, between two LEDs as the seconds go on
#   12, 3, 6 and 9 o'clock - dim white marks
# Set TOP (the LED at 12 o'clock) and CW (LED numbers grow clockwise) for your device.
# Ultima devices only!

import AMBILIGHT, TIME

var TOP = 0
var CW = true
var N = AMBILIGHT.LED_COUNT
var px = []
for i : 0 .. N - 1
  px.push(0)
end

# clock position 0..11 -> LED index
def ledAt(pos)
  var i = CW ? pos : N - pos
  return (TOP + i) % N
end

# adds a color to the LED at clock position pos, each channel at most 255
def add(pos, r, g, b)
  var i = ledAt(pos % N)
  var c = px[i]
  var nr = ((c >> 16) & 0xFF) + r
  var ng = ((c >> 8) & 0xFF) + g
  var nb = (c & 0xFF) + b
  if nr > 255 nr = 255 end
  if ng > 255 ng = 255 end
  if nb > 255 nb = 255 end
  px[i] = (nr << 16) | (ng << 8) | nb
end

# a hand between two positions: value 0..59, 5 per position
def hand(value, r, g, b)
  var pos = value / 5
  var part = value % 5
  add(pos, r * (5 - part) / 5, g * (5 - part) / 5, b * (5 - part) / 5)
  add(pos + 1, r * part / 5, g * part / 5, b * part / 5)
end

if !TIME.waitSync(60)
  SLZB.log("clock: the time is not synchronized yet, waiting for it")
end
if !AMBILIGHT.take()
  SLZB.log("clock: another script draws the strip")
  return
end
SLZB.log("clock: started")

while true
  var t = TIME.getTime()
  if t != nil
    for i : 0 .. N - 1
      px[i] = 0
    end
    for m : [0, 3, 6, 9]
      add(m, 6, 6, 6)
    end
    add(t["hour"] % 12, 220, 0, 0)
    hand(t["min"], 0, 180, 0)
    hand(t["sec"], 0, 0, 255)
    for i : 0 .. N - 1
      AMBILIGHT.setPixel(i, px[i])
    end
    AMBILIGHT.show()
  end
  SLZB.delay(250)
end
