import Base
import ./Z.bend as Z

# Exact rationals over Z.bend's integers (DESIGN.md, "Numbers"): what pins,
# the fit and the errors are computed in, so no answer is a rounding's.
#
# Normal form: Q{num, den}, den > 0, gcd(|num|, den) = 1; 0 is 0/1. Every
# operation answers its result in normal form (q.norm), so two equal
# rationals are one term, and q.is_eq is the equality of the parts.

type Q is Data:
  Q{+num: Z.Z, +den: List<&2, U32>}

def q.one.n() -> List<&2, U32>:
  Z.n.of(1)

# num / den over the gcd; den = 0 (never asked for) answers 0
def q.norm.by(neg: Bool, +m: List<&2, U32>, +d: List<&2, U32>, +g: List<&2, U32>) -> Q:
  Q{Z.z.mk(neg, Z.n.div(m, g)), Z.n.div(d, g)}

def q.norm.mag(neg: Bool, +m: List<&2, U32>, +d: List<&2, U32>) -> Q:
  match m:
    case Nil{}:
      Q{Z.z.zero(), q.one.n()}
    case Con{+x, +t}:
      q.norm.by(neg, x <> t, d, Z.n.gcd(x <> t, d))

def q.norm(num: Z.Z, +d: List<&2, U32>) -> Q:
  match num:
    case Z.Z{neg, +m}:
      q.norm.mag(neg, m, d)

def q.of_z(a: Z.Z) -> Q:
  Q{a, q.one.n()}

def q.of(+x: U32) -> Q:
  q.of_z(Z.z.of(x))

def q.zero() -> Q:
  q.of(0)

# x / y, for small whole numbers
def q.ratio(+x: U32, +y: U32) -> Q:
  q.norm(Z.z.of(x), Z.n.of(y))

def q.neg(a: Q) -> Q:
  match a:
    case Q{n, d}:
      Q{Z.z.neg(n), d}

def q.add(a: Q, b: Q) -> Q:
  match a b:
    case Q{an, +ad} Q{bn, +bd}:
      q.norm(Z.z.add(Z.z.muln(an, bd), Z.z.muln(bn, ad)), Z.n.mul(ad, bd))

def q.sub(a: Q, b: Q) -> Q:
  q.add(a, q.neg(b))

def q.mul(a: Q, b: Q) -> Q:
  match a b:
    case Q{an, ad} Q{bn, bd}:
      q.norm(Z.z.mul(an, bn), Z.n.mul(ad, bd))

# 1 / a; the inverse of 0 is taken to be 0 (q.div by 0 answers 0, and the
# fit never divides by a zero it has not ruled out)
def q.inv(a: Q) -> Q:
  match a:
    case Q{Z.Z{neg, +m}, +d}:
      q.norm(Z.z.mk(neg, d), m)

def q.div(a: Q, b: Q) -> Q:
  q.mul(a, q.inv(b))

def q.cmp(a: Q, b: Q) -> Cmp:
  match a b:
    case Q{an, +ad} Q{bn, +bd}:
      Z.z.cmp(Z.z.muln(an, bd), Z.z.muln(bn, ad))

def q.is_eq(a: Q, b: Q) -> Bool:
  match a b:
    case Q{an, ad} Q{bn, bd}:
      Bool.and(Z.z.is_eq(an, bn), Z.n.is_eq(ad, bd))

def q.is_zero(a: Q) -> Bool:
  match a:
    case Q{n, d}:
      Z.z.is_zero(n)

def q.is_neg(a: Q) -> Bool:
  match a:
    case Q{n, d}:
      Z.z.is_neg(n)

def q.sq(+a: Q) -> Q:
  q.mul(a, a)

# Decimals
# --------

def q.pow10(k: Nat) -> List<&2, U32>:
  match k:
    case 0n:
      q.one.n()
    case 1n+p:
      Z.n.mul(q.pow10(p), Z.n.of(10))

def q.point.lead(s: String) -> String:
  match s:
    case SNil{}:
      "0"
    case SCon{c, t}:
      SCon{c, t}

# k digits after the point, d the digits of the whole scaled magnitude,
# lowest first; acc the digits after the point taken so far
def q.point.go(k: Nat, d: String, acc: String) -> String:
  match k d:
    case 0n d:
      q.point.lead(String.reverse(d)) ++ "." ++ acc
    case 1n+p SNil{}:
      q.point.go(p, SNil{}, "0" ++ acc)
    case 1n+p SCon{c, t}:
      q.point.go(p, t, SCon{c, acc})

# the digits of m / 10^k, with k digits after a point
def q.point(k: Nat, +ds: String) -> String:
  match k:
    case 0n:
      ds
    case 1n+p:
      q.point.go(1n+p, String.reverse(ds), "")

def q.sign.str(neg: Bool, +s: String) -> String:
  match neg:
    case True{}:
      "-" ++ s
    case False{}:
      s

def q.sign.of(zero: Bool, neg: Bool) -> Bool:
  match zero:
    case True{}:
      False{}
    case False{}:
      neg

# a, rounded to k digits after the point (half away from zero): "-1.25"
def q.fixed.out(neg: Bool, +r: List<&2, U32>, k: Nat) -> String:
  q.sign.str(q.sign.of(Z.n.is_zero(r), neg), q.point(k, Z.n.show(r)))

def q.fixed.mag(neg: Bool, +m: List<&2, U32>, +d: List<&2, U32>, +k: Nat) -> String:
  q.fixed.out(neg, Z.n.div(Z.n.add(Z.n.mul(Z.n.mul(m, q.pow10(k)), Z.n.of(2)), d), Z.n.mul(d, Z.n.of(2))), k)

def q.fixed(a: Q, k: Nat) -> String:
  match a:
    case Q{Z.Z{neg, m}, d}:
      q.fixed.mag(neg, m, d, k)

# A decimal as the browser writes a length ("-12.375", "40", "0.5"): the
# exact rational it names. Characters other than a sign, digits and one
# point are skipped.
type Dec is Data:
  Dec{neg: Bool, +num: List<&2, U32>, +den: List<&2, U32>, frac: Bool}

def q.dec.digit(st: Dec, +x: U32) -> Dec:
  match st:
    case Dec{neg, num, +den, +frac}:
      Dec{neg, Z.n.add(Z.n.mul(num, Z.n.of(10)), Z.n.of(U32.sub(x, 48))), Bool.pick(List<&2, U32>, frac, Z.n.mul(den, Z.n.of(10)), den), frac}

def q.dec.mark(st: Dec, minus: Bool, point: Bool) -> Dec:
  match st:
    case Dec{neg, num, den, frac}:
      Dec{Bool.or(neg, minus), num, den, Bool.or(frac, point)}

def q.dec.pick(st: Dec, +x: U32, digit: Bool) -> Dec:
  match digit:
    case True{}:
      q.dec.digit(st, x)
    case False{}:
      q.dec.mark(st, U32.is_eq(x, 45), U32.is_eq(x, 46))

def q.dec.char(st: Dec, +x: U32) -> Dec:
  q.dec.pick(st, x, Bool.and(U32.is_ge(x, 48), U32.is_le(x, 57)))

def q.dec.go(s: String, st: Dec) -> Dec:
  match s:
    case SNil{}:
      st
    case SCon{Chr{+x}, t}:
      q.dec.go(t, q.dec.char(st, x))

def q.dec.done(st: Dec) -> Q:
  match st:
    case Dec{neg, num, den, frac}:
      q.norm(Z.z.mk(neg, num), den)

def q.of_dec(s: String) -> Q:
  q.dec.done(q.dec.go(s, Dec{False{}, Nil{}, q.one.n(), False{}}))

def q.show(a: Q) -> String:
  match a:
    case Q{n, +d}:
      Bool.pick(String, Z.n.is_eq(d, q.one.n()), Z.z.show(n), Z.z.show(n) ++ "/" ++ Z.n.show(d))

# √a for a ≥ 0, to k digits after the point, rounded to the nearest (from
# one digit more, rounded down): for lengths shown to people, so they agree
# with q.fixed's rounding of their parts; |a| is taken for a < 0
def q.sqrt.mag(+m: List<&2, U32>, +d: List<&2, U32>, +k: Nat) -> String:
  q.point(k, Z.n.show(Z.n.div(Z.n.add(Z.n.isqrt(Z.n.div(Z.n.mul(m, q.pow10(Nat.add(Nat.add(k, k), 2n))), d)), Z.n.of(5)), Z.n.of(10))))

def q.sqrt_fixed(a: Q, k: Nat) -> String:
  match a:
    case Q{Z.Z{neg, m}, d}:
      q.sqrt.mag(m, d, k)
