import Base
import ../Blob.bend as B
import ../Flat.bend as F

# Flat.bend on worked examples (the flake's `fit` check compares the output
# with probe/Flat.expected): a 40 × 50 canvas photographed by a camera of
# known focal length, tilted, its corners rounded to the photo's pixels:
# the map must send the rectangle's corners onto them, and the shape seen
# must be 40 / 50 = 0.8 (whatever order the corners are marked in).

def show.q(+p: B.Q) -> String:
  match p:
    case B.Q{x, y}:
      "(" ++ F32.show(F32.div(F32.round(F32.mul(x, 100.0)), 100.0)) ++ ", " ++ F32.show(F32.div(F32.round(F32.mul(y, 100.0)), 100.0)) ++ ")"

def show.p(+p: B.P) -> String:
  match p:
    case B.P{x, y}:
      "(" ++ U32.show(x) ++ ", " ++ U32.show(y) ++ ")"

def show.ps(ps: List<&2, B.P>) -> String:
  match ps:
    case Nil{}:
      ""
    case Con{+p, t}:
      show.p(p) ++ " " ++ show.ps(t)

# a point of the canvas's plane (x, y; the canvas's middle at 0), turned by
# al about the x axis and be about the y axis, d away, seen with focal
# length f from the photo's middle (cx, cy)
def cam.z(+x: F32, +y: F32, +ca: F32, +sa: F32, +cb: F32, +sb: F32, +d: F32) -> F32:
  F32.add(d, F32.add(F32.mul(F32.sub(0.0, sb), x), F32.mul(F32.mul(cb, sa), y)))

def cam.at(+x: F32, +y: F32, +ca: F32, +sa: F32, +cb: F32, +sb: F32, +d: F32, +f: F32, +cx: F32, +cy: F32) -> B.P:
  B.P{F32.to_u32(F32.round(F32.add(cx, F32.div(F32.mul(f, F32.add(F32.mul(cb, x), F32.mul(F32.mul(sb, sa), y))), cam.z(x, y, ca, sa, cb, sb, d))))), F32.to_u32(F32.round(F32.add(cy, F32.div(F32.mul(f, F32.mul(ca, y)), cam.z(x, y, ca, sa, cb, sb, d)))))}

def cam(+x: F32, +y: F32, +al: F32, +be: F32, +f: F32) -> B.P:
  cam.at(x, y, F32.cos(al), F32.sin(al), F32.cos(be), F32.sin(be), 80.0, f, 1500.0, 2000.0)

def neg(+x: F32) -> F32:
  F32.sub(0.0, x)

# the canvas's corners (top left, top right, bottom right, bottom left), seen
def shot(+al: F32, +be: F32, +f: F32) -> List<&2, B.P>:
  [cam(neg(20.0), neg(25.0), al, be, f), cam(20.0, neg(25.0), al, be, f), cam(20.0, 25.0, al, be, f), cam(neg(20.0), 25.0, al, be, f)]

def show.flat(m: Maybe<&2, F.Flat>) -> String:
  match m:
    case None{}:
      "none"
    case Some{F.Flat{+w, +h, +m, seen}}:
      U32.show(w) ++ " x " ++ U32.show(h) ++ " seen " ++ F32.show(F32.div(F32.round(F32.mul(seen, 10000.0)), 10000.0)) ++ " corners " ++ show.q(F.h.apply(m, B.Q{0.0, 0.0})) ++ " " ++ show.q(F.h.apply(m, B.Q{U32.to_f32(w), 0.0})) ++ " " ++ show.q(F.h.apply(m, B.Q{U32.to_f32(w), U32.to_f32(h)})) ++ " " ++ show.q(F.h.apply(m, B.Q{0.0, U32.to_f32(h)}))

def try(+name: String, +ps: List<&2, B.P>, +k: F32) -> String:
  name ++ ": " ++ show.ps(ps) ++ "-> " ++ show.flat(F.flat(ps, 3000, 4000, k))

def ask.of(m: Maybe<&2, F.Flat>) -> String:
  match m:
    case None{}:
      "none"
    case Some{+f}:
      F.flat.ask(f)

def deg(+d: F32) -> F32:
  F32.div(F32.mul(d, F32.pi()), 180.0)

def main() -> IO(Unit):
  do IO<Unit>:
    # square on: the photo's rectangle as it is
    IO.print(try("square on", shot(0.0, 0.0, 3000.0), 0.0))
    # tilted 15 degrees about its horizontal axis (its foot farther)
    IO.print(try("tilt 15", shot(deg(15.0), 0.0, 3000.0), 0.0))
    # tilted one way only, a longer lens than a phone's usual: f cannot be
    # found (h1·h2 = 0 whatever f), the usual one stands in: how far off
    IO.print(try("tilt 15, f 4500", shot(deg(15.0), 0.0, 4500.0), 0.0))
    # tilted both ways, the longer lens (f found from h1·h2)
    IO.print(try("tilt 12, 9, f 4500", shot(deg(12.0), deg(9.0), 4500.0), 0.0))
    # the same corners in another order
    IO.print(try("shuffled", [cam(20.0, 25.0, deg(12.0), deg(9.0), 4500.0), cam(neg(20.0), neg(25.0), deg(12.0), deg(9.0), 4500.0), cam(neg(20.0), 25.0, deg(12.0), deg(9.0), 4500.0), cam(20.0, neg(25.0), deg(12.0), deg(9.0), 4500.0)], 0.0))
    # the size typed in wins: 30 × 40
    IO.print(try("typed 3:4", shot(deg(15.0), 0.0, 3000.0), 0.75))
    # three corners in a line, and three corners only: none
    IO.print(try("flat", [B.P{0, 0}, B.P{1000, 0}, B.P{2000, 0}, B.P{1000, 3000}], 0.0))
    IO.print(try("three", [B.P{0, 0}, B.P{1000, 0}, B.P{2000, 3000}], 0.0))
    # the whole photo: its own shape (at most 2400 pixels long)
    IO.print(try("whole", F.corners.all(3000, 4000), 0.0) ++ " " ++ Bool.show(F.is.all(F.corners.all(3000, 4000), 3000, 4000)))
    # what the page is asked to draw
    IO.print(ask.of(F.flat(shot(deg(15.0), 0.0, 3000.0), 3000, 4000, 0.0)))
