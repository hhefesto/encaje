import Base

# Exact integers, as big as they need to be.
#
# Bend's Nat stops at 2^48 - 1 and its U32 wraps, so an N (a natural) is a
# list of 16-bit limbs in U32s, lowest first: ⟦[d0, d1, ..]⟧ = Σ dᵢ·65536ⁱ.
# A product of two limbs plus a carry fits a U32, so no step overflows.
# Normal form: no zero limb on top, so 0 is [] and each natural has exactly
# one list. Every def below builds its result through n.cons, which keeps it.
#
# A Z is a sign and an N: ⟦Z{neg, m}⟧ = (neg ? -1 : 1)·⟦m⟧, with 0 never
# negative, so each integer has exactly one Z.
#
# Defs are prefixed n. and z. (a program's defs share one namespace).

# Naturals
# --------

def n.cons.top(+d: U32, z: Bool) -> List<&2, U32>:
  match z:
    case True{}:
      Nil{}
    case False{}:
      d <> Nil{}

# d + 65536·r, in normal form (a zero limb on top is dropped)
def n.cons(+d: U32, r: List<&2, U32>) -> List<&2, U32>:
  match r:
    case Nil{}:
      n.cons.top(d, U32.is_zero(d))
    case Con{+h, t}:
      d <> (h <> t)

def n.lo(+s: U32) -> U32:
  U32.and(s, 65535)

def n.hi(+s: U32) -> U32:
  U32.shrn(s, 16n)

# a small natural (below 2^32) as an N
def n.of(+x: U32) -> List<&2, U32>:
  n.cons(n.lo(x), n.cons(n.hi(x), Nil{}))

# a + c, for a carry c below 65536
def n.carry(a: List<&2, U32>, +c: U32) -> List<&2, U32>:
  match a:
    case Nil{}:
      n.cons(c, Nil{})
    case Con{x, t}:
      +s = U32.add(x, c)
      n.cons(n.lo(s), n.carry(t, n.hi(s)))

def n.add.go(a: List<&2, U32>, b: List<&2, U32>, +c: U32) -> List<&2, U32>:
  match a b:
    case Nil{} Nil{}:
      n.cons(c, Nil{})
    case Nil{} Con{y, u}:
      n.carry(y <> u, c)
    case Con{x, t} Nil{}:
      n.carry(x <> t, c)
    case Con{x, t} Con{y, u}:
      +s = U32.add(U32.add(x, y), c)
      n.cons(n.lo(s), n.add.go(t, u, n.hi(s)))

def n.add(a: List<&2, U32>, b: List<&2, U32>) -> List<&2, U32>:
  n.add.go(a, b, 0)

# a - w, for a borrow w of 0 or 1 (and a >= w)
def n.borrow(a: List<&2, U32>, +w: U32) -> List<&2, U32>:
  match a:
    case Nil{}:
      Nil{}
    case Con{x, t}:
      +s = U32.sub(U32.add(x, 65536), w)
      n.cons(n.lo(s), n.borrow(t, U32.sub(1, n.hi(s))))

# a - b - w, when a >= b + w (else not meaningful)
def n.sub.go(a: List<&2, U32>, b: List<&2, U32>, +w: U32) -> List<&2, U32>:
  match a b:
    case Nil{} Nil{}:
      Nil{}
    case Nil{} Con{y, u}:
      Nil{}
    case Con{x, t} Nil{}:
      n.borrow(x <> t, w)
    case Con{x, t} Con{y, u}:
      +s = U32.sub(U32.add(x, 65536), U32.add(y, w))
      n.cons(n.lo(s), n.sub.go(t, u, U32.sub(1, n.hi(s))))

def n.sub(a: List<&2, U32>, b: List<&2, U32>) -> List<&2, U32>:
  n.sub.go(a, b, 0)

# the higher limbs decide; on a tie, the lower ones
def n.cmp.then(hi: Cmp, lo: Cmp) -> Cmp:
  match hi:
    case EQ{}:
      lo
    case LT{}:
      LT{}
    case GT{}:
      GT{}

# Normal form makes a longer list the larger number
def n.cmp(a: List<&2, U32>, b: List<&2, U32>) -> Cmp:
  match a b:
    case Nil{} Nil{}:
      EQ{}
    case Nil{} Con{y, u}:
      LT{}
    case Con{x, t} Nil{}:
      GT{}
    case Con{x, t} Con{y, u}:
      n.cmp.then(n.cmp(t, u), U32.cmp(x, y))

def n.is_zero(a: List<&2, U32>) -> Bool:
  match a:
    case Nil{}:
      True{}
    case Con{x, t}:
      False{}

def n.is_eq.of(c: Cmp) -> Bool:
  match c:
    case EQ{}:
      True{}
    case LT{}:
      False{}
    case GT{}:
      False{}

def n.is_eq(a: List<&2, U32>, b: List<&2, U32>) -> Bool:
  n.is_eq.of(n.cmp(a, b))

# a·d + c, for a limb d and a carry c below 65536
def n.mul.small(a: List<&2, U32>, +d: U32, +c: U32) -> List<&2, U32>:
  match a:
    case Nil{}:
      n.cons(c, Nil{})
    case Con{x, t}:
      +s = U32.add(U32.mul(x, d), c)
      n.cons(n.lo(s), n.mul.small(t, d, n.hi(s)))

# a·b, a limb of a at a time: a = x + 65536·t, so a·b = x·b + 65536·(t·b).
# The two products are independent: a parallel let.
def n.mul(a: List<&2, U32>, +b: List<&2, U32>) -> List<&2, U32>:
  match a:
    case Nil{}:
      Nil{}
    case Con{+x, t}:
      lo hi = n.mul.small(b, x, 0) n.mul(t, b)
      n.add(lo, n.cons(0, hi))

# Bits, highest first: the bits of x's low k bits, in front of acc
def n.bits.limb(k: Nat, +x: U32, acc: List<&2, Bool>) -> List<&2, Bool>:
  match k:
    case 0n:
      acc
    case 1n+p:
      n.bits.limb(p, U32.shr(x), Bool.not(U32.is_zero(U32.and(x, 1))) <> acc)

# a's bits, highest first, in front of acc (16 per limb, so with leading 0s)
def n.bits(a: List<&2, U32>, acc: List<&2, Bool>) -> List<&2, Bool>:
  match a:
    case Nil{}:
      acc
    case Con{+x, t}:
      n.bits(t, n.bits.limb(16n, x, acc))

# 2·r + bit
def n.dbl(r: List<&2, U32>, bit: Bool) -> List<&2, U32>:
  n.mul.small(r, 2, Bool.to_u32(bit))

# One step of long division: the next bit of the quotient, and what is left
def n.divmod.step(+r: List<&2, U32>, +b: List<&2, U32>, lt: Cmp) -> Bool & List<&2, U32>:
  match lt:
    case LT{}:
      (False{}, r)
    case EQ{}:
      (True{}, Nil{})
    case GT{}:
      (True{}, n.sub(r, b))

# s: the last step's (quotient bit, remainder); it comes in as a parameter,
# as a let can't take apart a computed pair
def n.divmod.go(bs: List<&2, Bool>, +b: List<&2, U32>, q: List<&2, U32>, s: Bool & List<&2, U32>) -> List<&2, U32> & List<&2, U32>:
  match bs:
    case Nil{}:
      (bit, r) = s
      (n.dbl(q, bit), r)
    case Con{h, t}:
      (bit, r) = s
      +r2 = n.dbl(r, h)
      n.divmod.go(t, b, n.dbl(q, bit), n.divmod.step(r2, b, n.cmp(r2, b)))

# (a / b, a % b), schoolbook binary long division; b = 0 gives (all ones, a)
def n.divmod(a: List<&2, U32>, +b: List<&2, U32>) -> List<&2, U32> & List<&2, U32>:
  n.divmod.go(n.bits(a, Nil{}), b, Nil{}, (False{}, Nil{}))

def n.fst(p: List<&2, U32> & List<&2, U32>) -> List<&2, U32>:
  (q, r) = p
  q

def n.snd(p: List<&2, U32> & List<&2, U32>) -> List<&2, U32>:
  (q, r) = p
  r

def n.div(a: List<&2, U32>, +b: List<&2, U32>) -> List<&2, U32>:
  n.fst(n.divmod(a, b))

def n.mod(a: List<&2, U32>, +b: List<&2, U32>) -> List<&2, U32>:
  n.snd(n.divmod(a, b))

# How many bits a has (with the leading zeros of its top limb): a bound on
# how many steps Euclid's algorithm, or printing a, can take
def n.size(a: List<&2, U32>) -> Nat:
  List.length(&2, Bool, n.bits(a, Nil{}))

def n.gcd.go(fuel: Nat, +a: List<&2, U32>, b: List<&2, U32>) -> List<&2, U32>:
  match fuel b:
    case 0n _:
      a
    case 1n+p Nil{}:
      a
    case 1n+p Con{+y, u}:
      +b2: List<&2, U32> = y <> u
      n.gcd.go(p, b2, n.mod(a, b2))

# Euclid's algorithm. Every two steps at least halve the smaller number, so
# 2·(bits of a + bits of b) + 2 steps always reach a remainder of 0.
def n.gcd(+a: List<&2, U32>, +b: List<&2, U32>) -> List<&2, U32>:
  +s = Nat.add(n.size(a), n.size(b))
  n.gcd.go(Nat.add(Nat.add(s, s), 2n), a, b)

def n.digit(r: List<&2, U32>) -> String:
  match r:
    case Nil{}:
      "0"
    case Con{x, t}:
      U32.show(x)

# printing is not hot: a / 10 and a % 10 are two divisions
def n.show.go(fuel: Nat, a: List<&2, U32>, acc: String) -> String:
  match fuel a:
    case 0n _:
      acc
    case 1n+p Nil{}:
      acc
    case 1n+p Con{+x, +t}:
      n.show.go(p, n.div(x <> t, n.of(10)), n.digit(n.mod(x <> t, n.of(10))) ++ acc)

# in decimal
# (normal form: 0 is the empty list)
def n.show(+a: List<&2, U32>) -> String:
  match a:
    case Nil{}:
      "0"
    case Con{+x, +t}:
      n.show.go(n.size(x <> t), x <> t, "")

# Integers
# --------

type Z is Data:
  Z{neg: Bool, +mag: List<&2, U32>}

# the integer with this sign and magnitude (0 is never negative)
def z.mk(neg: Bool, m: List<&2, U32>) -> Z:
  match m:
    case Nil{}:
      Z{False{}, Nil{}}
    case Con{x, t}:
      Z{neg, x <> t}

def z.of(+x: U32) -> Z:
  z.mk(False{}, n.of(x))

def z.zero() -> Z:
  Z{False{}, Nil{}}

def z.neg(a: Z) -> Z:
  match a:
    case Z{s, m}:
      z.mk(Bool.not(s), m)

# m with sign s, plus o with the other sign: the larger magnitude's sign wins
def z.add.diff(s: Bool, +m: List<&2, U32>, +o: List<&2, U32>, c: Cmp) -> Z:
  match c:
    case GT{}:
      z.mk(s, n.sub(m, o))
    case LT{}:
      z.mk(Bool.not(s), n.sub(o, m))
    case EQ{}:
      z.zero()

def z.add.signs(s: Bool, t: Bool, +m: List<&2, U32>, +o: List<&2, U32>) -> Z:
  match s t:
    case False{} False{}:
      z.mk(False{}, n.add(m, o))
    case True{} True{}:
      z.mk(True{}, n.add(m, o))
    case False{} True{}:
      z.add.diff(False{}, m, o, n.cmp(m, o))
    case True{} False{}:
      z.add.diff(True{}, m, o, n.cmp(m, o))

def z.add(a: Z, b: Z) -> Z:
  match a b:
    case Z{s, m} Z{t, o}:
      z.add.signs(s, t, m, o)

def z.sub(a: Z, b: Z) -> Z:
  z.add(a, z.neg(b))

def z.mul(a: Z, b: Z) -> Z:
  match a b:
    case Z{s, m} Z{t, o}:
      z.mk(Bool.xor(s, t), n.mul(m, o))

# a times a natural
def z.muln(a: Z, +o: List<&2, U32>) -> Z:
  match a:
    case Z{s, m}:
      z.mk(s, n.mul(m, o))

def z.is_zero(a: Z) -> Bool:
  match a:
    case Z{s, m}:
      n.is_zero(m)

def z.is_neg(a: Z) -> Bool:
  match a:
    case Z{s, m}:
      s

def z.sign.go(zero: Bool, s: Bool) -> Cmp:
  match zero s:
    case True{} _:
      EQ{}
    case False{} True{}:
      LT{}
    case False{} False{}:
      GT{}

def z.sign(a: Z) -> Cmp:
  match a:
    case Z{s, +m}:
      z.sign.go(n.is_zero(m), s)

def z.cmp(a: Z, b: Z) -> Cmp:
  z.sign(z.sub(a, b))

def z.is_eq(a: Z, b: Z) -> Bool:
  z.is_zero(z.sub(a, b))

def z.mag(a: Z) -> List<&2, U32>:
  match a:
    case Z{s, m}:
      m

def z.show.go(s: Bool, +m: List<&2, U32>) -> String:
  match s:
    case True{}:
      "-" ++ n.show(m)
    case False{}:
      n.show(m)

def z.show(a: Z) -> String:
  match a:
    case Z{s, m}:
      z.show.go(s, m)

# Square roots
# ------------

# Newton's step from above: x is at least ⌊√a⌋ and the step only lowers it,
# until it would not; then x = ⌊√a⌋. From x = a + 1 each step at least
# halves the excess while it is large, so twice a's bits, plus 4, suffice.
def n.isqrt.next(fuel: Nat, +a: List<&2, U32>, +x: List<&2, U32>, +y: List<&2, U32>, c: Cmp) -> List<&2, U32>:
  match fuel c:
    case 0n _:
      x
    case 1n+p LT{}:
      n.isqrt.next(p, a, y, n.div(n.add(y, n.div(a, y)), n.of(2)), n.cmp(n.div(n.add(y, n.div(a, y)), n.of(2)), y))
    case 1n+p EQ{}:
      x
    case 1n+p GT{}:
      x

def n.isqrt.from(+a: List<&2, U32>, +x: List<&2, U32>) -> List<&2, U32>:
  n.isqrt.next(Nat.add(Nat.add(n.size(a), n.size(a)), 4n), a, x, n.div(n.add(x, n.div(a, x)), n.of(2)), n.cmp(n.div(n.add(x, n.div(a, x)), n.of(2)), x))

# ⌊√a⌋
def n.isqrt(+a: List<&2, U32>) -> List<&2, U32>:
  n.isqrt.from(a, n.add(a, n.of(1)))

