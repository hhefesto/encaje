import Base
import ../Blob.bend as B

# Blob.bend's fit with a turn, on worked examples (the flake's `fit` check
# compares the output with probe/Turn.expected): covers whose canvas side is
# the reference's put through a known similarity, with integer corners (the
# turn's cosine and sine from the Pythagorean triple 60, 899, 901: 3.8183°,
# its scale 901), so the fit must find that similarity: its scale, its turn,
# its move, and a share of 1.

def fit.bx(+f: B.Fit) -> F32:
  match f:
    case B.Fit{ax, ay, bx, by, o}:
      bx

def fit.by(+f: B.Fit) -> F32:
  match f:
    case B.Fit{ax, ay, bx, by, o}:
      by

def show.fit(m: Maybe<&2, B.Fit>) -> String:
  match m:
    case None{}:
      "none"
    case Some{+f}:
      "s=" ++ F32.show(B.fit.s(f)) ++ " turn=" ++ F32.show(B.fit.deg(f)) ++ "° b=(" ++ F32.show(fit.bx(f)) ++ ", " ++ F32.show(fit.by(f)) ++ ") share=" ++ F32.show(B.fit.o(f))

# the fit the other way (Blob.bend's fit.inv: the canvas's lines over the
# reference go by it), and there and back
def inv.of(m: Maybe<&2, B.Fit>) -> Maybe<&2, B.Fit>:
  match m:
    case None{}:
      None{}
    case Some{+f}:
      Some{B.fit.inv(f)}

# (x, y) through z ↦ (c + i·s)·z + (500, 500) (s ≥ 0: y down, so the turn is
# clockwise on the screen), and through its mirror turn (c − i·s)
def tw(+c: U32, +s: U32, +p: B.P) -> B.P:
  match p:
    case B.P{+x, +y}:
      B.P{U32.sub(U32.add(500, U32.mul(c, x)), U32.mul(s, y)), U32.add(U32.add(500, U32.mul(s, x)), U32.mul(c, y))}

def tw.back(+c: U32, +s: U32, +p: B.P) -> B.P:
  match p:
    case B.P{+x, +y}:
      B.P{U32.add(U32.add(500, U32.mul(c, x)), U32.mul(s, y)), U32.sub(U32.add(3000, U32.mul(c, y)), U32.mul(s, x))}

def tws(+c: U32, +s: U32, ps: List<&2, B.P>) -> List<&2, B.P>:
  match ps:
    case Nil{}:
      Nil{}
    case Con{+p, t}:
      tw(c, s, p) <> tws(c, s, t)

def tws.back(+c: U32, +s: U32, ps: List<&2, B.P>) -> List<&2, B.P>:
  match ps:
    case Nil{}:
      Nil{}
    case Con{+p, t}:
      tw.back(c, s, p) <> tws.back(c, s, t)

def tri() -> List<&2, B.P>:
  [B.P{0, 0}, B.P{2, 0}, B.P{1, 3}]

# an L (no symmetry a turn could hide in)
def ell() -> List<&2, B.P>:
  [B.P{0, 0}, B.P{1, 0}, B.P{1, 2}, B.P{2, 2}, B.P{2, 3}, B.P{0, 3}]

def ell2() -> List<&2, B.P>:
  [B.P{2, 2}, B.P{3, 2}, B.P{3, 4}, B.P{4, 4}, B.P{4, 5}, B.P{2, 5}]

def sq(+x: U32, +y: U32, +n: U32) -> List<&2, B.P>:
  [B.P{x, y}, B.P{(x + n : U32), y}, B.P{(x + n : U32), (y + n : U32)}, B.P{x, (y + n : U32)}]

# a polygon close to a circle, radius r round (2000, 2000), n points
def circ.go(n: Nat, +k: F32, +r: F32, +m: F32, acc: List<&2, B.P>) -> List<&2, B.P>:
  match n:
    case 0n:
      acc
    case 1n+j:
      circ.go(j, F32.add(k, 1.0), r, m, B.P{F32.to_u32(F32.round(F32.add(2000.0, F32.mul(r, F32.cos(F32.div(F32.mul(F32.mul(2.0, F32.pi()), k), m)))))), F32.to_u32(F32.round(F32.add(2000.0, F32.mul(r, F32.sin(F32.div(F32.mul(F32.mul(2.0, F32.pi()), k), m))))))} <> acc)

def circ(+r: F32, +n: Nat) -> List<&2, B.P>:
  circ.go(n, 0.0, r, F32.from_nat(n), [])

# a lumpy loop of n points round (1500, 1500), radius 700 to 1300 (a real
# loop's size and count), and the same turned 3.8183° about (0, 0) (not
# scaled: (899 + 60i)/901), moved by (500, 500), rounded to whole pixels
def blob.r(+a: F32, +r: F32) -> B.P:
  B.P{F32.to_u32(F32.round(F32.add(1500.0, F32.mul(r, F32.cos(a))))), F32.to_u32(F32.round(F32.add(1500.0, F32.mul(r, F32.sin(a)))))}

def blob.at(+a: F32) -> B.P:
  blob.r(a, F32.add(1000.0, F32.mul(300.0, F32.sin(F32.mul(3.0, a)))))

def blob.go(n: Nat, +k: F32, +m: F32, acc: List<&2, B.P>) -> List<&2, B.P>:
  match n:
    case 0n:
      acc
    case 1n+j:
      blob.go(j, F32.add(k, 1.0), m, blob.at(F32.div(F32.mul(F32.mul(2.0, F32.pi()), k), m)) <> acc)

def blob(+n: Nat) -> List<&2, B.P>:
  blob.go(n, 0.0, F32.from_nat(n), [])

def tw.unit(+p: B.P) -> B.P:
  match p:
    case B.P{+x, +y}:
      B.P{U32.div(U32.add(U32.sub(450500, U32.mul(60, y)), U32.mul(899, x)), 901), U32.div(U32.add(U32.add(450500, U32.mul(60, x)), U32.mul(899, y)), 901)}

def tws.unit(ps: List<&2, B.P>) -> List<&2, B.P>:
  match ps:
    case Nil{}:
      Nil{}
    case Con{+p, t}:
      tw.unit(p) <> tws.unit(t)

def main() -> IO(Unit):
  do IO<Unit>:
    # the triangle and the L, turned 3.8183° clockwise, and back
    IO.print("tri +3.82 " ++ show.fit(B.fit(B.loops([tri()]), B.loops([tws(899, 60, tri())]))))
    IO.print("tri -3.82 " ++ show.fit(B.fit(B.loops([tri()]), B.loops([tws.back(899, 60, tri())]))))
    IO.print("L +3.82 " ++ show.fit(B.fit(B.loops([ell()]), B.loops([tws(899, 60, ell())]))))
    # the same without the turn: scaled and moved only, the share less
    IO.print("L plain " ++ show.fit(B.fit.plain(B.loops([ell()]), B.loops([tws(899, 60, ell())]))))
    # a square onto a square twice as big: no turn
    IO.print("square " ++ show.fit(B.fit(B.loops([sq(0, 0, 10)]), B.loops([sq(3, 4, 20)]))))
    # a near circle onto a bigger one: turning changes nothing, none is made
    IO.print("circle " ++ show.fit(B.fit(B.loops([circ(100.0, 60n)]), B.loops([circ(300.0, 60n)]))))
    # a brush stroke rides with the fit: the L moved by (2, 2), with a dab
    # of radius 1 added at (4, 2)
    IO.print("L+dab " ++ show.fit(B.fit([B.Loop{ell2()}, B.Brush{True{}, 1, [B.P{4, 2}]}], [B.Loop{tws(899, 60, ell2())}, B.Brush{True{}, 901, [tw(899, 60, B.P{4, 2})]}])))
    # a loop of 300 points, radius about 1000 (a real one's size)
    IO.print("big " ++ show.fit(B.fit(B.loops([blob(300n)]), B.loops([tws.unit(blob(300n))]))))
    # the other way: z ↦ 2·z + (3, 4) undone is z ↦ z/2 − (1.5, 2); the
    # turn of 3.8183° undone is one of −3.8183°, its scale 1/901, its move
    # −(899 − 60i)·(500 + 500i)/901² = −(0.5907, 0.5168); and there and
    # back is the fit again
    IO.print("square inv " ++ show.fit(inv.of(B.fit(B.loops([sq(0, 0, 10)]), B.loops([sq(3, 4, 20)])))))
    IO.print("tri inv " ++ show.fit(inv.of(B.fit(B.loops([tri()]), B.loops([tws(899, 60, tri())])))))
    IO.print("tri inv inv " ++ show.fit(inv.of(inv.of(B.fit(B.loops([tri()]), B.loops([tws(899, 60, tri())]))))))
