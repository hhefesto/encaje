import Base
import ./Z.bend as Z
import ./Q.bend as Q

# The plane and the fit (DESIGN.md, "The plane", "The fit", "The answer").
#
# A point is a complex rational x + i·y (C), in a picture's own pixels: x to
# the right, y down, as the browser gives them. A similarity (scale, turn,
# move; no flip) is z ↦ a·z + b (Sim). Pins come in pairs, the same feature
# on the reference (r) and on the canvas (w).
#
# fit: the similarity that sends the reference's pins nearest to the
# canvas's, in the least squares sense, in closed form and exactly:
#   a = Σ conj(rᵢ − r̄)·(wᵢ − w̄) / Σ |rᵢ − r̄|²,   b = w̄ − a·r̄
# (r̄, w̄ the means). It needs two reference pins apart; with fewer there is
# no fit (None).
#
# err: per pin, how far the canvas's pin is from where the fit says the
# feature should be: S(rᵢ) − wᵢ, the way to move it.

type C is Data:
  C{+re: Q.Q, +im: Q.Q}

def c.zero() -> C:
  C{Q.q.zero(), Q.q.zero()}

def c.add(a: C, b: C) -> C:
  match a b:
    case C{x, y} C{u, v}:
      C{Q.q.add(x, u), Q.q.add(y, v)}

def c.neg(a: C) -> C:
  match a:
    case C{x, y}:
      C{Q.q.neg(x), Q.q.neg(y)}

def c.sub(a: C, b: C) -> C:
  c.add(a, c.neg(b))

# (x + iy)(u + iv) = (xu − yv) + i(xv + yu)
def c.mul(a: C, b: C) -> C:
  match a b:
    case C{+x, +y} C{+u, +v}:
      C{Q.q.sub(Q.q.mul(x, u), Q.q.mul(y, v)), Q.q.add(Q.q.mul(x, v), Q.q.mul(y, u))}

def c.conj(a: C) -> C:
  match a:
    case C{x, y}:
      C{x, Q.q.neg(y)}

# |a|²
def c.norm2(a: C) -> Q.Q:
  match a:
    case C{+x, +y}:
      Q.q.add(Q.q.mul(x, x), Q.q.mul(y, y))

def c.scale(+k: Q.Q, a: C) -> C:
  match a:
    case C{x, y}:
      C{Q.q.mul(k, x), Q.q.mul(k, y)}

def c.is_eq(a: C, b: C) -> Bool:
  match a b:
    case C{x, y} C{u, v}:
      Bool.and(Q.q.is_eq(x, u), Q.q.is_eq(y, v))

def c.of(+x: U32, +y: U32) -> C:
  C{Q.q.of(x), Q.q.of(y)}

type Sim is Data:
  Sim{+a: C, +b: C}

def sim.id() -> Sim:
  Sim{C{Q.q.of(1), Q.q.zero()}, c.zero()}

def sim.apply(s: Sim, z: C) -> C:
  match s:
    case Sim{a, b}:
      c.add(c.mul(a, z), b)

# s after t: z ↦ s(t(z))
def sim.then(s: Sim, t: Sim) -> Sim:
  match s t:
    case Sim{+a, b} Sim{c2, d}:
      Sim{c.mul(a, c2), c.add(c.mul(a, d), b)}

def sim.is_eq(s: Sim, t: Sim) -> Bool:
  match s t:
    case Sim{a, b} Sim{c2, d}:
      Bool.and(c.is_eq(a, c2), c.is_eq(b, d))

# 1 / a: conj(a) / |a|² (of 0, 0: Q.q.inv's)
def c.inv(a: C) -> C:
  match a:
    case C{+x, +y}:
      c.scale(Q.q.inv(Q.q.add(Q.q.mul(x, x), Q.q.mul(y, y))), C{x, Q.q.neg(y)})

# s the other way, z ↦ (z − b) / a: where s puts the reference's points on
# the canvas, its inverse puts the canvas's back on the reference (DESIGN.md,
# "The result, both ways"). None when a = 0: s sends every point to b, and
# nothing comes back
def sim.inv.if(zero: Bool, +ia: C, b: C) -> Maybe<&2, Sim>:
  match zero:
    case True{}:
      None{}
    case False{}:
      Some{Sim{ia, c.neg(c.mul(ia, b))}}

def sim.inv(s: Sim) -> Maybe<&2, Sim>:
  match s:
    case Sim{+a, b}:
      sim.inv.if(Q.q.is_zero(c.norm2(a)), c.inv(a), b)

# a pin: the reference's point and the canvas's
type Pin is Data:
  Pin{+r: C, +w: C}

# the sums of the reference's and the canvas's points, and how many
type Sums is Data:
  Sums{+r: C, +w: C, +n: U32}

def fit.sums(ps: List<&2, Pin>, acc: Sums) -> Sums:
  match ps acc:
    case Nil{} acc:
      acc
    case Con{Pin{r, w}, t} Sums{sr, sw, k}:
      fit.sums(t, Sums{c.add(sr, r), c.add(sw, w), (k + 1 : U32)})

# Σ conj(rᵢ − r̄)(wᵢ − w̄) and Σ |rᵢ − r̄|²
type Moments is Data:
  Moments{+cross: C, +var: Q.Q}

def fit.moments(ps: List<&2, Pin>, +mr: C, +mw: C, acc: Moments) -> Moments:
  match ps acc:
    case Nil{} acc:
      acc
    case Con{Pin{r, w}, t} Moments{x, v}:
      +dr: C = c.sub(r, mr)
      fit.moments(t, mr, mw, Moments{c.add(x, c.mul(c.conj(dr), c.sub(w, mw))), Q.q.add(v, c.norm2(dr))})

def fit.solve.a(mr: C, mw: C, +a: C) -> Maybe<&2, Sim>:
  Some{Sim{a, c.sub(mw, c.mul(a, mr))}}

def fit.solve.by(+mr: C, mw: C, x: C, +v: Q.Q, zero: Bool) -> Maybe<&2, Sim>:
  match zero:
    case True{}:
      None{}
    case False{}:
      fit.solve.a(mr, mw, c.scale(Q.q.inv(v), x))

def fit.solve(+mr: C, +mw: C, m: Moments) -> Maybe<&2, Sim>:
  match m:
    case Moments{x, +v}:
      fit.solve.by(mr, mw, x, v, Q.q.is_zero(v))

def fit.means.go(+ps: List<&2, Pin>, +mr: C, +mw: C) -> Maybe<&2, Sim>:
  fit.solve(mr, mw, fit.moments(ps, mr, mw, Moments{c.zero(), Q.q.zero()}))

def fit.means(+ps: List<&2, Pin>, s: Sums) -> Maybe<&2, Sim>:
  match s:
    case Sums{sr, sw, +k}:
      fit.means.go(ps, c.scale(Q.q.ratio(1, k), sr), c.scale(Q.q.ratio(1, k), sw))

def fit(+ps: List<&2, Pin>) -> Maybe<&2, Sim>:
  fit.means(ps, fit.sums(ps, Sums{c.zero(), c.zero(), 0}))

# where the fit puts the reference's point, minus where the canvas has it
def err(+s: Sim, p: Pin) -> C:
  match p:
    case Pin{r, w}:
      c.sub(sim.apply(s, r), w)

def errs(+s: Sim, ps: List<&2, Pin>) -> List<&2, C>:
  match ps:
    case Nil{}:
      Nil{}
    case Con{p, t}:
      err(s, p) <> errs(s, t)

def sse.go(es: List<&2, C>, acc: Q.Q) -> Q.Q:
  match es:
    case Nil{}:
      acc
    case Con{e, t}:
      sse.go(t, Q.q.add(acc, c.norm2(e)))

# Σ |errᵢ|²: what the fit makes least
def sse(+s: Sim, +ps: List<&2, Pin>) -> Q.Q:
  sse.go(errs(s, ps), Q.q.zero())

# the pins moved by t on the reference side, or on the canvas side
def pairs.map_r(+t: Sim, ps: List<&2, Pin>) -> List<&2, Pin>:
  match ps:
    case Nil{}:
      Nil{}
    case Con{Pin{r, w}, rest}:
      Pin{sim.apply(t, r), w} <> pairs.map_r(t, rest)

def pairs.map_w(+t: Sim, ps: List<&2, Pin>) -> List<&2, Pin>:
  match ps:
    case Nil{}:
      Nil{}
    case Con{Pin{r, w}, rest}:
      Pin{r, sim.apply(t, w)} <> pairs.map_w(t, rest)

# the pins the other way: the canvas's point as the reference's, and the
# reference's as the canvas's
def pairs.swap(ps: List<&2, Pin>) -> List<&2, Pin>:
  match ps:
    case Nil{}:
      Nil{}
    case Con{Pin{r, w}, rest}:
      Pin{w, r} <> pairs.swap(rest)

# the pins of a similarity applied to points: wᵢ = s(rᵢ)
def pairs.by(+s: Sim, rs: List<&2, C>) -> List<&2, Pin>:
  match rs:
    case Nil{}:
      Nil{}
    case Con{+r, t}:
      Pin{r, sim.apply(s, r)} <> pairs.by(s, t)

def maybe.sim.is(m: Maybe<&2, Sim>, s: Sim) -> Bool:
  match m:
    case None{}:
      False{}
    case Some{t}:
      sim.is_eq(t, s)
