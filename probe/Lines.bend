import Base
import ../Blob.bend as B
import ../Lines.bend as L

# Lines.bend on a worked example (the flake's `fit` check compares the
# output with probe/Lines.expected): a 60 × 40 picture, dark (40), with a
# light rectangle (200) on x 15..44, y 10..29, and a light speck (3 × 3) at
# x 51..53, y 2..4, as web/encaje.js would hand it over (three characters a
# pixel, '0' + each channel)

def px.v(+x: U32, +y: U32) -> U32:
  Bool.pick(U32, Bool.or(Bool.and(Bool.and(U32.is_ge(x, 15), U32.is_le(x, 44)), Bool.and(U32.is_ge(y, 10), U32.is_le(y, 29))), Bool.and(Bool.and(U32.is_ge(x, 51), U32.is_le(x, 53)), Bool.and(U32.is_ge(y, 2), U32.is_le(y, 4)))), 200, 40)

def px.c(+v: U32) -> String:
  String.from_list([Chr{(48 + v : U32)}, Chr{(48 + v : U32)}, Chr{(48 + v : U32)}])

def pic.go(n: Nat, +i: U32, acc: List<&2, String>) -> String:
  match n:
    case 0n:
      String.concat(List.reverse(&2, String, acc))
    case 1n+k:
      pic.go(k, (i + 1 : U32), px.c(px.v(U32.mod(i, 60), U32.div(i, 60))) <> acc)

def pic() -> String:
  pic.go(2400n, 0, [])

def sq(+x0: U32, +y0: U32, +x1: U32, +y1: U32) -> List<&2, B.P>:
  [B.P{x0, y0}, B.P{x1, y0}, B.P{x1, y1}, B.P{x0, y1}]

def main() -> IO(Unit):
  do IO<Unit>:
    IO.print("size " ++ L.ask(801, 1397) ++ ", " ++ L.ask(3000, 4000) ++ ", " ++ L.ask(60, 40))
    # the canvas's pixels, asked for the same way (its lines go over the
    # reference)
    IO.print("size " ++ L.ask.of("can", 801, 1397) ++ ", " ++ L.ask.of("can", 4000, 3000))
    # a cover round the rectangle: its outline, one closed line on its
    # border's pixels (x 15 and 44, y 10 and 29, give or take one; the
    # corners rounded by the smoothing)
    IO.print("rectangle " ++ L.lines.of(B.loops([sq(10, 6, 49, 34)]), 60, 60, 40, pic()))
    # a cover round both: the same (the speck, smoothed, is too faint to be
    # a line)
    IO.print("both " ++ L.lines.of(B.loops([sq(1, 1, 58, 38)]), 60, 60, 40, pic()))
    # a cover on the dark only: nothing
    IO.print("dark " ++ L.lines.of(B.loops([sq(1, 32, 58, 38)]), 60, 60, 40, pic()))
    # a cover drawn on a picture twice as wide (the reference as shown, 120
    # wide): the same lines
    IO.print("scaled " ++ L.lines.of(B.loops([sq(20, 12, 98, 68)]), 120, 60, 40, pic()))
