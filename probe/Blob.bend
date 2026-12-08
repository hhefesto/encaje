import Base
import ../Blob.bend as B

# Blob.bend's covers and fit on worked examples (the flake's `fit` check
# compares the output with probe/Blob.expected).

def show.cov(+c: B.Cov) -> String:
  match c:
    case B.Cov{a, x, y}:
      "area " ++ F32.show(a) ++ " centroid (" ++ F32.show(x) ++ ", " ++ F32.show(y) ++ ")"

def show.fit(m: Maybe<&2, B.Fit>) -> String:
  match m:
    case None{}:
      "none"
    case Some{B.Fit{+ax, +ay, x, y, o}}:
      "s=" ++ F32.show(B.fit.s(B.Fit{ax, ay, x, y, o})) ++ " turn=" ++ F32.show(B.fit.deg(B.Fit{ax, ay, x, y, o})) ++ "° b=(" ++ F32.show(x) ++ ", " ++ F32.show(y) ++ ") share=" ++ F32.show(o)

def sq(+x: U32, +y: U32, +n: U32) -> List<&2, B.P>:
  [B.P{x, y}, B.P{(x + n : U32), y}, B.P{(x + n : U32), (y + n : U32)}, B.P{x, (y + n : U32)}]

# a 10 x 10 square, and its image under z ↦ 2z + (3, 4), drawn the other way
def sq2() -> List<&2, B.P>:
  [B.P{3, 4}, B.P{3, 24}, B.P{23, 24}, B.P{23, 4}]

# an L: the 20 x 20 square without its top-right 10 x 10; area 300, centroid
# (25/3, 35/3)
def ell() -> List<&2, B.P>:
  [B.P{0, 0}, B.P{10, 0}, B.P{10, 10}, B.P{20, 10}, B.P{20, 20}, B.P{0, 20}]

# a triangle of area 200: centroid (20/3, 40/3)
def tri() -> List<&2, B.P>:
  [B.P{0, 0}, B.P{20, 20}, B.P{0, 20}]

# a figure eight (crosses itself): two triangles of area 25 each
def eight() -> List<&2, B.P>:
  [B.P{0, 0}, B.P{10, 0}, B.P{0, 10}, B.P{10, 10}]


# A page that reads a 400 × 400 picture: a white disc of radius 100 round
# (200, 200) on black (as web/encaje.js would answer: three characters a
# place, '0'..'o')
def px(+x: U32, +y: U32) -> String:
  Bool.pick(String, F32.is_le(F32.add(F32.square(F32.sub(U32.to_f32(x), 200.0)), F32.square(F32.sub(U32.to_f32(y), 200.0))), 10000.0), "ooo", "000")

# the numbers of "x y x y …", read one character at a time (tail calls:
# the string is long); n: the number so far, any: a digit was read
def nums.go(s: String, +n: U32, any: Bool, +acc: List<&2, U32>) -> List<&2, U32>:
  match s:
    case SNil{}:
      List.reverse(&2, U32, Bool.pick(List<&2, U32>, any, n <> acc, acc))
    case SCon{Chr{+c}, t}:
      nums.go(t, Bool.pick(U32, Bool.and(U32.is_ge(c, 48), U32.is_le(c, 57)), U32.add(U32.mul(n, 10), U32.sub(c, 48)), 0), Bool.and(U32.is_ge(c, 48), U32.is_le(c, 57)), Bool.pick(List<&2, U32>, Bool.and(any, Bool.not(Bool.and(U32.is_ge(c, 48), U32.is_le(c, 57)))), n <> acc, acc))

def page.go(xs: List<&2, U32>, acc: List<&2, String>) -> String:
  match xs:
    case Con{+a, Con{+b, t}}:
      page.go(t, px(a, b) <> acc)
    case _:
      String.concat(List.reverse(&2, String, acc))

def page(+ask: String) -> String:
  page.go(nums.go(ask, 0, False{}, []), [])

# a circle of radius r round (200, 200), n points
def circ.go(n: Nat, +k: F32, +r: F32, +m: F32, acc: List<&2, B.P>) -> List<&2, B.P>:
  match n:
    case 0n:
      acc
    case 1n+j:
      circ.go(j, F32.add(k, 1.0), r, m, B.P{F32.to_u32(F32.round(F32.add(200.0, F32.mul(r, F32.cos(F32.div(F32.mul(F32.mul(2.0, F32.pi()), k), m)))))), F32.to_u32(F32.round(F32.add(200.0, F32.mul(r, F32.sin(F32.div(F32.mul(F32.mul(2.0, F32.pi()), k), m))))))} <> acc)

def circ(+r: F32, +n: Nat) -> List<&2, B.P>:
  circ.go(n, 0.0, r, F32.from_nat(n), [])

# the farthest any point is from radius 100 (rounded to a pixel), and how
# many points
type Dev is Data:
  Dev{+lo: F32, +hi: F32, +n: U32}

def dev.go(ps: List<&2, B.P>, +d: Dev) -> Dev:
  match ps:
    case Nil{}:
      d
    case Con{B.P{+x, +y}, t}:
      match d:
        case Dev{lo, hi, n}:
          dev.go(t, Dev{F32.min(lo, F32.hypot(F32.sub(U32.to_f32(x), 200.0), F32.sub(U32.to_f32(y), 200.0))), F32.max(hi, F32.hypot(F32.sub(U32.to_f32(x), 200.0), F32.sub(U32.to_f32(y), 200.0))), (n + 1 : U32)})

def show.d(+d: Dev) -> String:
  match d:
    case Dev{lo, hi, n}:
      U32.show(n) ++ " points, radius " ++ F32.show(F32.round(lo)) ++ " to " ++ F32.show(F32.round(hi))

def show.dev(m: Maybe<&2, List<&2, B.P>>) -> String:
  match m:
    case None{}:
      "no snap"
    case Some{ps}:
      show.d(dev.go(ps, Dev{100000.0, 0.0, 0}))

def snap.try(+r: F32) -> String:
  show.dev(B.snap.done(B.plan(circ(r, 40n), 400, 400), page(B.snap.ask(B.plan(circ(r, 40n), 400, 400)))))

def main() -> IO(Unit):
  do IO<Unit>:
    IO.print("square " ++ show.cov(B.cover(B.loops([sq(0, 0, 10)]))))
    IO.print("L " ++ show.cov(B.cover(B.loops([ell()]))))
    IO.print("triangle " ++ show.cov(B.cover(B.loops([tri()]))))
    IO.print("eight " ++ show.cov(B.cover(B.loops([eight()]))))
    # two squares overlapping by half: the union, 150, centroid (7.5, 5)
    IO.print("overlap " ++ show.cov(B.cover(B.loops([sq(0, 0, 10), sq(5, 0, 10)]))))
    # an arm drawn inside the figure adds nothing
    IO.print("inside " ++ show.cov(B.cover(B.loops([sq(0, 0, 10), sq(2, 2, 3)]))))
    # two apart: 200, centroid (15, 5)
    IO.print("apart " ++ show.cov(B.cover(B.loops([sq(0, 0, 10), sq(20, 0, 10)]))))
    IO.print(show.fit(B.fit(B.loops([sq(0, 0, 10)]), B.loops([sq2()]))))
    IO.print(show.fit(B.fit(B.loops([[B.P{0, 0}, B.P{5, 5}, B.P{10, 10}]]), B.loops([sq(0, 0, 10)]))))
    IO.print(B.paths([sq(0, 0, 1), sq(5, 5, 1)]))
    # brushes: a 100 × 100 square with a band 20 wide brushed out across it
    # (8000, centroid (50, 50)); one dab of radius 10 (π·100); the square
    # with a stroke 100 long added beside it (10000 + 2000 + π·100); the
    # square brushed out, then drawn again (10000)
    IO.print("erase " ++ show.cov(B.cover([B.Loop{sq(0, 0, 100)}, B.Brush{False{}, 10, [B.P{50, 0}, B.P{50, 100}]}])))
    IO.print("dab " ++ show.cov(B.cover([B.Brush{True{}, 10, [B.P{200, 200}]}])))
    IO.print("add " ++ show.cov(B.cover([B.Loop{sq(0, 0, 100)}, B.Brush{True{}, 10, [B.P{150, 50}, B.P{250, 50}]}])))
    IO.print("again " ++ show.cov(B.cover([B.Loop{sq(0, 0, 100)}, B.Brush{False{}, 10, [B.P{50, 0}, B.P{50, 100}]}, B.Loop{sq(0, 0, 100)}])))
    # snapping: a disc of radius 100, the loop drawn 15 inside it, 15
    # outside, and on it
    IO.print("snap in " ++ snap.try(85.0))
    IO.print("snap out " ++ snap.try(115.0))
    IO.print("snap on " ++ snap.try(100.0))
