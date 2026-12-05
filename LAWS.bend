import Base
import ./Z.bend as Z
import ./Q.bend as Q
import ./Geom.bend as G

# encaje's laws (DESIGN.md). Each is stated here and proved in PROOF.bend;
# `bend PROOF.bend` prints ALL PROOFS CHECK only when every one holds.
#
# These are laws over worked examples: each is a computation the checker
# carries out (Z's limbs, Q's gcds, the fit's sums) and finds equal. They pin
# the fit down on cases chosen to break a wrong one (a turn and a move, a
# fit with the sides swapped, pins with no spread); the laws for every
# input (Q a field, the fit's optimality) are not stated yet.

# the examples: z ↦ (2 + i)·z + (10 − 3i), and four reference points
def ex.s() -> G.Sim:
  G.Sim{G.C{Q.q.of(2), Q.q.of(1)}, G.C{Q.q.of(10), Q.q.neg(Q.q.of(3))}}

# z ↦ (1/2 − 1/3·i)·z + (−7 + 5/4·i): a canvas moved by another similarity
def ex.t() -> G.Sim:
  G.Sim{G.C{Q.q.ratio(1, 2), Q.q.neg(Q.q.ratio(1, 3))}, G.C{Q.q.neg(Q.q.of(7)), Q.q.ratio(5, 4)}}

def ex.rs() -> List<&2, G.C>:
  [G.c.of(0, 0), G.c.of(100, 0), G.c.of(0, 50), G.c.of(37, 81)]

# one canvas pin off (the third, by (3, −1))
def ex.noisy() -> List<&2, G.Pin>:
  [G.Pin{G.c.of(0, 0), G.c.of(0, 0)}, G.Pin{G.c.of(100, 0), G.c.of(200, 0)}, G.Pin{G.c.of(0, 100), G.c.of(3, 199)}]

def maybe.sim.then(t: G.Sim, m: Maybe<&2, G.Sim>) -> Maybe<&2, G.Sim>:
  match m:
    case None{}:
      None{}
    case Some{s}:
      Some{G.sim.then(t, s)}

def maybe.sim.same(a: Maybe<&2, G.Sim>, b: Maybe<&2, G.Sim>) -> Bool:
  match a b:
    case None{} None{}:
      True{}
    case Some{s} Some{t}:
      G.sim.is_eq(s, t)
    case None{} Some{t}:
      False{}
    case Some{s} None{}:
      False{}

def maybe.sse(ps: List<&2, G.Pin>, m: Maybe<&2, G.Sim>) -> Q.Q:
  match m:
    case None{}:
      Q.q.of(1)
    case Some{s}:
      G.sse(s, ps)

# Exact recovery: pins made by a similarity give back that similarity.
law fit_recovers:
  {G.maybe.sim.is(G.fit(G.pairs.by(ex.s(), ex.rs())), ex.s()) == True{} : Bool}

# ... and its errors are all 0 (its squared error sums to 0).
law fit_recovers_exactly:
  {Q.q.is_zero(maybe.sse(G.pairs.by(ex.s(), ex.rs()), G.fit(G.pairs.by(ex.s(), ex.rs())))) == True{} : Bool}

# Equivariance on the canvas side: moving the canvas by t moves the fit by t.
law fit_moves_with_canvas:
  {maybe.sim.same(G.fit(G.pairs.map_w(ex.t(), ex.noisy())), maybe.sim.then(ex.t(), G.fit(ex.noisy()))) == True{} : Bool}

# Least squares, worked by hand (DESIGN.md): a = 159/80 − i/80, b = 1 + i/2.
law fit_noisy:
  {G.maybe.sim.is(G.fit(ex.noisy()), G.Sim{G.C{Q.q.ratio(159, 80), Q.q.neg(Q.q.ratio(1, 80))}, G.C{Q.q.of(1), Q.q.ratio(1, 2)}}) == True{} : Bool}

# No spread on the reference (every pin at one point): no fit.
law fit_needs_spread:
  {Maybe.is_none(&2, G.Sim, G.fit([G.Pin{G.c.of(5, 5), G.c.of(1, 1)}, G.Pin{G.c.of(5, 5), G.c.of(9, 9)}])) == True{} : Bool}

# Q: normal form and the browser's decimals.
law q_normal:
  {Q.q.is_eq(Q.q.add(Q.q.ratio(1, 2), Q.q.ratio(1, 3)), Q.q.ratio(5, 6)) == True{} : Bool}

law q_decimal:
  {Q.q.is_eq(Q.q.of_dec("-12.375"), Q.q.neg(Q.q.ratio(99, 8))) == True{} : Bool}

# Z: past the 2^48 of Bend's Nat literals, exactly: (2^32 − 1)² = 2^64 − 2^33 + 1.
law z_big:
  {String.eq(Z.n.show(Z.n.mul(Z.n.of(4294967295), Z.n.of(4294967295))), "18446744065119617025") == True{} : Bool}

# Shown lengths round to the nearest: √2 to 3 places is 1.414, √0.0225 to 1 is 0.2 (0.15, up).
law sqrt_rounds:
  {Bool.and(String.eq(Q.q.sqrt_fixed(Q.q.of(2), 3n), "1.414"), String.eq(Q.q.sqrt_fixed(Q.q.ratio(225, 10000), 1n), "0.2")) == True{} : Bool}
