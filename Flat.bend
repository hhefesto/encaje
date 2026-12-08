import Base
import ./Blob.bend as B

# Straightening the canvas's photo (DESIGN.md, "The plane, and maps of it":
# rectify). A photo of a canvas not taken square on shows it as a
# four-sided shape, not a rectangle: far edges shorter, sides leaning. A
# similarity cannot undo that, so the fit would count it as the drawing's
# error. Here the canvas's four corners, marked on the photo, go to a
# rectangle's corners by a projective map, and the page draws the photo
# again through it (web/encaje.js, "warp": every pixel of the rectangle
# read from where the map puts it on the photo). Everything after that
# (the outlines, the fit) is on the straightened canvas.
#
# The rectangle's shape: the canvas's own width over height if it was
# typed in, else what the photo says. A rectangle seen by a camera (focal
# length f, the photo's middle on its axis) shows its sides' true ratio
# through the map's two columns (Zhang & He, "Whiteboard scanning", 2004):
# with h1, h2 the columns for the rectangle's width and height, taken from
# the photo's middle, h1·h2 = 0 under ω = diag(1/f², 1/f², 1) gives f, and
# (w/h)² = h1ᵀωh1 / h2ᵀωh2. Where the photo is too nearly square on to give
# f, a phone's usual one (FOCAL times the photo's longer side) stands in; f
# then matters little, the photo being nearly square on.

# a projective map (u, v) ↦ ((a·u + b·v + c) / (g·u + h·v + 1),
# (d·u + e·v + f) / (g·u + h·v + 1))
type H is Data:
  H{+a: F32, +b: F32, +c: F32, +d: F32, +e: F32, +f: F32, +g: F32, +h: F32}

def det(+a: F32, +b: F32, +c: F32, +d: F32) -> F32:
  F32.sub(F32.mul(a, d), F32.mul(b, c))

def h.div(+x: F32, +y: F32, +z: F32) -> B.Q:
  B.Q{F32.div(x, z), F32.div(y, z)}

def h.apply(+m: H, +p: B.Q) -> B.Q:
  match m p:
    case H{+a, +b, +c, +d, +e, +f, +g, +h} B.Q{+u, +v}:
      h.div(F32.add(F32.add(F32.mul(a, u), F32.mul(b, v)), c), F32.add(F32.add(F32.mul(d, u), F32.mul(e, v)), f), F32.add(F32.add(F32.mul(g, u), F32.mul(h, v)), 1.0))

# The unit square onto the four corners p0 p1 p2 p3: (0, 0) to p0, (1, 0)
# to p1, (1, 1) to p2, (0, 1) to p3 (Heckbert, "Fundamentals of Texture
# Mapping", 1989, §2.2.3). With Σ = p0 − p1 + p2 − p3, Δ1 = p1 − p2,
# Δ2 = p3 − p2: g = det(Σ, Δ2) / det(Δ1, Δ2), h = det(Δ1, Σ) / det(Δ1, Δ2),
# a = x1 − x0 + g·x1, b = x3 − x0 + h·x3, c = x0, and likewise in y. (A
# parallelogram gives g = h = 0: an affine map.)
def h.sq.gh(+x0: F32, +y0: F32, +x1: F32, +y1: F32, +x3: F32, +y3: F32, +g: F32, +h: F32) -> H:
  H{F32.add(F32.sub(x1, x0), F32.mul(g, x1)), F32.add(F32.sub(x3, x0), F32.mul(h, x3)), x0, F32.add(F32.sub(y1, y0), F32.mul(g, y1)), F32.add(F32.sub(y3, y0), F32.mul(h, y3)), y0, g, h}

def h.sq.d(+x0: F32, +y0: F32, +x1: F32, +y1: F32, +x3: F32, +y3: F32, +sx: F32, +sy: F32, +dx1: F32, +dy1: F32, +dx2: F32, +dy2: F32, +dd: F32) -> H:
  h.sq.gh(x0, y0, x1, y1, x3, y3, F32.div(det(sx, dx2, sy, dy2), dd), F32.div(det(dx1, sx, dy1, sy), dd))

def h.sq.xy(+x0: F32, +y0: F32, +x1: F32, +y1: F32, +x2: F32, +y2: F32, +x3: F32, +y3: F32) -> H:
  h.sq.d(x0, y0, x1, y1, x3, y3, F32.add(F32.sub(x0, x1), F32.sub(x2, x3)), F32.add(F32.sub(y0, y1), F32.sub(y2, y3)), F32.sub(x1, x2), F32.sub(y1, y2), F32.sub(x3, x2), F32.sub(y3, y2), det(F32.sub(x1, x2), F32.sub(x3, x2), F32.sub(y1, y2), F32.sub(y3, y2)))

def h.sq(+p0: B.Q, +p1: B.Q, +p2: B.Q, +p3: B.Q) -> H:
  match p0 p1 p2 p3:
    case B.Q{x0, y0} B.Q{x1, y1} B.Q{x2, y2} B.Q{x3, y3}:
      h.sq.xy(x0, y0, x1, y1, x2, y2, x3, y3)

# the map scaled on its input: (u, v) ↦ m(u / w, v / h), the rectangle of
# w × h pixels onto the corners
def h.by(+m: H, +w: F32, +ht: F32) -> H:
  match m:
    case H{+a, +b, +c, +d, +e, +f, +g, +h}:
      H{F32.div(a, w), F32.div(b, ht), c, F32.div(d, w), F32.div(e, ht), f, F32.div(g, w), F32.div(h, ht)}

# Corners in order
# ----------------
#
# The four corners as marked, in any order, put in order round the
# canvas: top left, top right, bottom right, bottom left (clockwise on the
# screen, y down): sorted by their angle round their mean, then turned to
# start at the one with the least x + y.

type QA is Data:
  QA{+a: F32, +q: B.Q}

def qa.le(i: QA, j: QA) -> Bool:
  match i j:
    case QA{a, p} QA{b, q}:
      F32.is_le(a, b)

def qa.q(+i: QA) -> B.Q:
  match i:
    case QA{a, q}:
      q

def mean.go(ps: List<&2, B.Q>, +sx: F32, +sy: F32, +n: F32) -> B.Q:
  match ps:
    case Nil{}:
      B.Q{F32.div(sx, F32.max(n, 1.0)), F32.div(sy, F32.max(n, 1.0))}
    case Con{B.Q{+x, +y}, t}:
      mean.go(t, F32.add(sx, x), F32.add(sy, y), F32.add(n, 1.0))

def ang(+p: B.Q, +m: B.Q) -> F32:
  match p m:
    case B.Q{x, y} B.Q{u, v}:
      F32.atan2(F32.sub(y, v), F32.sub(x, u))

def angled(ps: List<&2, B.Q>, +m: B.Q) -> List<&2, QA>:
  match ps:
    case Nil{}:
      Nil{}
    case Con{+p, t}:
      QA{ang(p, m), p} <> angled(t, m)

def unangle(qs: List<&2, QA>) -> List<&2, B.Q>:
  match qs:
    case Nil{}:
      Nil{}
    case Con{+i, t}:
      qa.q(i) <> unangle(t)

def xy.sum(+p: B.Q) -> F32:
  match p:
    case B.Q{x, y}:
      F32.add(x, y)

# the place of the least x + y
def least.go(ps: List<&2, B.Q>, +i: Nat, +bi: Nat, +bv: F32) -> Nat:
  match ps:
    case Nil{}:
      bi
    case Con{+p, t}:
      least.go(t, Nat.add(i, 1n), Bool.pick(Nat, F32.is_lt(xy.sum(p), bv), i, bi), F32.min(xy.sum(p), bv))

def turn.to(+ps: List<&2, B.Q>, +k: Nat) -> List<&2, B.Q>:
  List.append(&2, B.Q, List.drop(&2, B.Q, ps, k), List.take(&2, B.Q, ps, k))

def ordered.go(+ps: List<&2, B.Q>) -> List<&2, B.Q>:
  turn.to(ps, least.go(ps, 0n, 0n, 1000000000.0))

def ordered(+ps: List<&2, B.Q>) -> List<&2, B.Q>:
  ordered.go(unangle(List.sort(~QA, ~qa.le, angled(ps, mean.go(ps, 0.0, 0.0, 0.0)))))

# twice the area each corner's two edges span (positive: the corners go
# clockwise on the screen and the shape bends the same way there)
def turn.at(+a: B.Q, +b: B.Q, +c: B.Q) -> F32:
  match a b c:
    case B.Q{ax, ay} B.Q{+bx, +by} B.Q{cx, cy}:
      det(F32.sub(bx, ax), F32.sub(cx, bx), F32.sub(by, ay), F32.sub(cy, by))

# A quad is good when its corners are four, it is convex, and no corner is
# too flat: each corner's turn at least 1/50 of the shape's size squared
def good.q(+p0: B.Q, +p1: B.Q, +p2: B.Q, +p3: B.Q, +min: F32) -> Bool:
  Bool.and(Bool.and(F32.is_gt(turn.at(p3, p0, p1), min), F32.is_gt(turn.at(p0, p1, p2), min)), Bool.and(F32.is_gt(turn.at(p1, p2, p3), min), F32.is_gt(turn.at(p2, p3, p0), min)))

def q.d(+a: B.Q, +b: B.Q) -> F32:
  match a b:
    case B.Q{x, y} B.Q{u, v}:
      F32.hypot(F32.sub(u, x), F32.sub(v, y))

# The answer: the rectangle's size in pixels, the map from its pixels to
# the photo's (what the page reads the photo through), and the rectangle's
# shape as the photo gave it (width over height, before any typed in)
type Flat is Data:
  Flat{+w: U32, +h: U32, +m: H, +seen: F32}

# what the photo says of the canvas's width over its height: f from h1·h2 =
# 0 if that gives a focal length within 0.3 to 3 times the photo's longer
# side, else FOCAL times it
def FOCAL() -> F32:
  0.75

def f2.pick(+est: F32, +usual: F32, +lo: F32, +hi: F32, some: Bool) -> F32:
  match some:
    case False{}:
      usual
    case True{}:
      Bool.pick(F32, Bool.and(F32.is_ge(est, lo), F32.is_le(est, hi)), est, usual)

def f2.of(+h1x: F32, +h1y: F32, +h1z: F32, +h2x: F32, +h2y: F32, +h2z: F32, +big: F32) -> F32:
  f2.pick(F32.div(F32.sub(0.0, F32.add(F32.mul(h1x, h2x), F32.mul(h1y, h2y))), F32.mul(h1z, h2z)), F32.square(F32.mul(FOCAL(), big)), F32.square(F32.mul(0.3, big)), F32.square(F32.mul(3.0, big)), F32.is_gt(F32.abs(F32.mul(h1z, h2z)), 0.0))

def seen.f2(+h1x: F32, +h1y: F32, +h1z: F32, +h2x: F32, +h2y: F32, +h2z: F32, +f2: F32) -> F32:
  F32.sqrt(F32.div(F32.add(F32.add(F32.square(h1x), F32.square(h1y)), F32.mul(f2, F32.square(h1z))), F32.max(F32.add(F32.add(F32.square(h2x), F32.square(h2y)), F32.mul(f2, F32.square(h2z))), 0.000001)))

def seen.cols(+h1x: F32, +h1y: F32, +h1z: F32, +h2x: F32, +h2y: F32, +h2z: F32, +big: F32) -> F32:
  seen.f2(h1x, h1y, h1z, h2x, h2y, h2z, f2.of(h1x, h1y, h1z, h2x, h2y, h2z, big))

# the columns from the photo's middle (cx, cy)
def seen(+m: H, +cx: F32, +cy: F32, +big: F32) -> F32:
  match m:
    case H{+a, +b, c, +d, +e, f, +g, +h}:
      seen.cols(F32.sub(a, F32.mul(cx, g)), F32.sub(d, F32.mul(cy, g)), g, F32.sub(b, F32.mul(cx, h)), F32.sub(e, F32.mul(cy, h)), h, big)

# the rectangle: width over height k; as many pixels as the quad's mean
# sides give, at most MOST on its longer side
def MOST() -> F32:
  2400.0

def size.cap(+w: F32, +h: F32) -> B.Q:
  B.Q{F32.mul(w, F32.min(1.0, F32.div(MOST(), F32.max(w, h)))), F32.mul(h, F32.min(1.0, F32.div(MOST(), F32.max(w, h))))}

def size.k(+area: F32, +k: F32) -> B.Q:
  size.cap(F32.sqrt(F32.mul(area, k)), F32.sqrt(F32.div(area, k)))

def to.u(+v: F32) -> U32:
  U32.max(F32.to_u32(F32.round(v)), 1)

def flat.wh(+sq: H, +seen: F32, +wh: B.Q) -> Flat:
  match wh:
    case B.Q{+w, +h}:
      Flat{to.u(w), to.u(h), h.by(sq, U32.to_f32(to.u(w)), U32.to_f32(to.u(h))), seen}

def flat.k(+sq: H, +seen: F32, +k: F32, +area: F32) -> Flat:
  flat.wh(sq, seen, size.k(area, k))

def flat.seen(+sq: H, +seen: F32, +k: F32, +area: F32) -> Flat:
  flat.k(sq, seen, Bool.pick(F32, F32.is_gt(k, 0.0), k, seen), area)

# k: the width over height typed in, or 0 (the photo's)
def flat.go(+p0: B.Q, +p1: B.Q, +p2: B.Q, +p3: B.Q, +sq: H, +pw: U32, +ph: U32, +k: F32) -> Flat:
  flat.seen(sq, seen(sq, F32.mul(0.5, U32.to_f32(pw)), F32.mul(0.5, U32.to_f32(ph)), U32.to_f32(U32.max(pw, ph))), k, F32.mul(F32.mul(0.5, F32.add(q.d(p0, p1), q.d(p3, p2))), F32.mul(0.5, F32.add(q.d(p0, p3), q.d(p1, p2)))))

def flat.four(+p0: B.Q, +p1: B.Q, +p2: B.Q, +p3: B.Q, +pw: U32, +ph: U32, +k: F32, ok: Bool) -> Maybe<&2, Flat>:
  match ok:
    case False{}:
      None{}
    case True{}:
      Some{flat.go(p0, p1, p2, p3, h.sq(p0, p1, p2, p3), pw, ph, k)}

def flat.list(+qs: List<&2, B.Q>, +pw: U32, +ph: U32, +k: F32) -> Maybe<&2, Flat>:
  match qs:
    case Con{+p0, Con{+p1, Con{+p2, Con{+p3, Nil{}}}}}:
      flat.four(p0, p1, p2, p3, pw, ph, k, good.q(p0, p1, p2, p3, F32.mul(0.02, F32.square(U32.to_f32(U32.min(pw, ph))))))
    case _:
      None{}

def qs.of(ps: List<&2, B.P>) -> List<&2, B.Q>:
  match ps:
    case Nil{}:
      Nil{}
    case Con{+p, t}:
      B.q.of(p) <> qs.of(t)

# The canvas straightened: the four corners marked on a photo of pw × ph
# pixels (any order), and the canvas's width over its height (k, or 0: as
# the photo shows it). None if the corners do not make a four-sided shape
def flat(+ps: List<&2, B.P>, +pw: U32, +ph: U32, +k: F32) -> Maybe<&2, Flat>:
  flat.list(ordered(qs.of(ps)), pw, ph, k)

# what the page is asked: "w h" and the map's nine numbers, row by row
def h.show(+m: H) -> String:
  match m:
    case H{a, b, c, d, e, f, g, h}:
      F32.show(a) ++ " " ++ F32.show(b) ++ " " ++ F32.show(c) ++ " " ++ F32.show(d) ++ " " ++ F32.show(e) ++ " " ++ F32.show(f) ++ " " ++ F32.show(g) ++ " " ++ F32.show(h) ++ " 1"

def flat.ask(+fl: Flat) -> String:
  match fl:
    case Flat{w, h, m, seen}:
      U32.show(w) ++ " " ++ U32.show(h) ++ " " ++ h.show(m)

# the corners of the whole photo: what is marked until they are moved (and
# what changes nothing)
def corners.all(+w: U32, +h: U32) -> List<&2, B.P>:
  [B.P{0, 0}, B.P{w, 0}, B.P{w, h}, B.P{0, h}]

def is.all(ps: List<&2, B.P>, +w: U32, +h: U32) -> Bool:
  match ps:
    case Con{B.P{x0, y0}, Con{B.P{x1, y1}, Con{B.P{x2, y2}, Con{B.P{x3, y3}, Nil{}}}}}:
      Bool.and(Bool.and(Bool.and(U32.is_eq(x0, 0), U32.is_eq(y0, 0)), Bool.and(U32.is_eq(x1, w), U32.is_eq(y1, 0))), Bool.and(Bool.and(U32.is_eq(x2, w), U32.is_eq(y2, h)), Bool.and(U32.is_eq(x3, 0), U32.is_eq(y3, h))))
    case _:
      False{}

