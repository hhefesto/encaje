import Base
import ./Blob.bend as B

# Lines: a picture's own lines, inside its cover: the reference's (laid over
# the canvas) and, the other way (the user, 12-11: "a trace of the canvas
# over the reference picture"), the canvas's (laid over the reference). What
# is said of the reference below holds for either picture.
#
# The user, 12-08: the loops (the covers) are "just a tool to define what
# subarea needs the tracing, not something to show in the last result"; the
# result is what was made by hand on 12-05: the reference's real edges (its
# outer shell and the lines inside it: the hairline, the elbow, the folds),
# laid over the canvas in cyan. So:
#
#   1 the reference, as the page reads it (web/encaje.js, "grey": three
#     characters a pixel, '0' + each channel, 8 bits), at most LONG pixels on
#     its longer side; its luminance (Rec. 601: 77 R + 150 G + 29 B over 256)
#   2 smoothed: the binomial 1 4 6 4 1 across, then down (a Gaussian of
#     σ = 1 pixel), kept times 256
#   3 its gradient (Sobel): the size, and the way it points in four (across,
#     down, and the two diagonals); the place in the selection or not: the
#     cover, grown by MARGIN of the longer side (its own edge, where the
#     snap put the loop, falls inside), drawn row by row from Blob.bend's
#     spans
#   4 thinned (Canny): a place is a line's only if its size is the most
#     along the way it points (strictly over the one behind, at least the
#     one ahead), it is in the selection, and its size is at least LO times
#     the mean over the whole picture; HI times the mean makes it a strong
#     one
#   5 kept: the strong places, and the weak ones joined to them (8
#     neighbours: a flood from each strong place)
#   6 walked into lines: from each kept place not yet walked, in reading
#     order, on to a kept neighbour (across and down first) while there is
#     one; a line under MINLEN places is a speck and goes; each line is
#     SVG path data, "M x y" then "l dx dy" a straight run (pixel centres:
#     the page shifts it by half a pixel), in the working picture's pixels
#
# The picture is in Arrays (one owner, written in place; the JavaScript lane
# runs them as its own arrays): a read hands the array back with the value,
# so each pass is a loop whose next value is read as its next step is
# called. A place's neighbour outside the picture is the cell past the last
# (index n, never written: 0).
#
# Parallel: each pass is one sweep over the picture on one lane. The page
# runs it in the browser, and Bend's JavaScript lane runs sequentially
# (GUIDE: "The JavaScript target ... just runs sequentially"); the flood and
# the walk are sequential by nature (each step needs the last). On the C
# lane the blur and Sobel passes could be split into row bands, but the page
# never runs there.

def LONG() -> U32:
  1400

def MARGIN() -> F32:
  0.01

def LO() -> F32:
  1.3

def HI() -> F32:
  3.5

def MINLEN() -> U32:
  6

def ROUNDS() -> Nat:
  6n

# Sizes
# -----

# the working picture's size: w × h for a picture rw × rh
type Wh is Data:
  Wh{+w: U32, +h: U32}

def wh.k(+rw: U32, +rh: U32) -> F32:
  F32.min(1.0, F32.div(U32.to_f32(LONG()), U32.to_f32(U32.max(U32.max(rw, rh), 1))))

def wh.of(+rw: U32, +rh: U32) -> Wh:
  Wh{U32.max(F32.to_u32(F32.round(F32.mul(U32.to_f32(rw), wh.k(rw, rh)))), 1), U32.max(F32.to_u32(F32.round(F32.mul(U32.to_f32(rh), wh.k(rw, rh)))), 1)}

def wh.w(+s: Wh) -> U32:
  match s:
    case Wh{w, h}:
      w

def wh.h(+s: Wh) -> U32:
  match s:
    case Wh{w, h}:
      h

# what the page is asked for: "SLOT W H", the slot's picture (rw × rh) at
# its working size ("ref": the reference; "can": the canvas, whose own
# lines go over the reference, the result the other way)
def ask.of(+slot: String, +rw: U32, +rh: U32) -> String:
  slot ++ " " ++ U32.show(wh.w(wh.of(rw, rh))) ++ " " ++ U32.show(wh.h(wh.of(rw, rh)))

# the reference: "ref W H"
def ask(+rw: U32, +rh: U32) -> String:
  ask.of("ref", rw, rh)

# the depth of an array with a cell past n: 2^d > n
def depth.go(k: Nat, +n: U32, +d: Nat, +p: U32) -> Nat:
  match k:
    case 0n:
      d
    case 1n+j:
      Bool.pick(Nat, U32.is_gt(p, n), d, depth.go(j, n, Nat.add(d, 1n), U32.shl(p)))

def depth(+n: U32) -> Nat:
  depth.go(31n, n, 0n, 1)

# Reading the picture
# -------------------

def lum(+r: U32, +g: U32, +b: U32) -> U32:
  U32.shrn((((77 * U32.sub(r, 48) : U32) + (150 * U32.sub(g, 48) : U32) : U32) + (29 * U32.sub(b, 48) : U32) : U32), 8n)

def grey.go(s: String, a: Array<U32>, +i: U32) -> Array<U32>:
  match s:
    case SCon{Chr{+r}, SCon{Chr{+g}, SCon{Chr{+b}, t}}}:
      a[i] <- lum(r, g, b)
      grey.go(t, a, (i + 1 : U32))
    case _:
      a

# Reading several cells: a sum of weighted cells, carried with the array
def acc.v(r: Array<U32> & U32, +k: U32, +s: U32) -> Array<U32> & U32:
  (a, v) = r
  (a, (s + (k * v : U32) : U32))

def acc.at(p: Array<U32> & U32, +j: U32, +k: U32) -> Array<U32> & U32:
  (a, s) = p
  acc.v(a[j], k, s)

def acc.zero(a: Array<U32>) -> Array<U32> & U32:
  (a, 0)

# 1 4 6 4 1 round i, st apart (1 across, w down); p: i's place along the
# way (x or y), lim: the way's length; clamped at the ends
def t5(a: Array<U32>, +i: U32, +p: U32, +lim: U32, +st: U32) -> Array<U32> & U32:
  +l1 = Bool.pick(U32, U32.is_ge(p, 1), U32.sub(i, st), i)
  +l2 = Bool.pick(U32, U32.is_ge(p, 2), U32.sub(l1, st), l1)
  +r1 = Bool.pick(U32, U32.is_lt((p + 1 : U32), lim), (i + st : U32), i)
  +r2 = Bool.pick(U32, U32.is_lt((p + 2 : U32), lim), (r1 + st : U32), r1)
  acc.at(acc.at(acc.at(acc.at(acc.at(acc.zero(a), l2, 1), l1, 4), i, 6), r1, 4), r2, 1)

# a place's coordinates, one on: (x + 1, y) or the next row's first
def nx(+x: U32, +w: U32) -> U32:
  Bool.pick(U32, U32.is_lt((x + 1 : U32), w), (x + 1 : U32), 0)

def ny(+x: U32, +y: U32, +w: U32) -> U32:
  Bool.pick(U32, U32.is_lt((x + 1 : U32), w), y, (y + 1 : U32))

def t5.at(a: Array<U32>, +i: U32, +x: U32, +y: U32, +w: U32, +h: U32, down: Bool) -> Array<U32> & U32:
  match down:
    case False{}:
      t5(a, i, x, w, 1)
    case True{}:
      t5(a, i, y, h, w)

# one way of the blur: o[i] = the 5 cells round i of a, shifted down by sh
# bits
def blur.go(n: Nat, p: Array<U32> & U32, o: Array<U32>, +i: U32, +x: U32, +y: U32, +w: U32, +h: U32, +down: Bool, +sh: Nat) -> Array<U32> & Array<U32>:
  match n:
    case 0n:
      (a, s) = p
      (a, o)
    case 1n+k:
      (a, s) = p
      o[i] <- U32.shrn(s, sh)
      blur.go(k, t5.at(a, (i + 1 : U32), nx(x, w), ny(x, y, w), w, h, down), o, (i + 1 : U32), nx(x, w), ny(x, y, w), w, h, down, sh)

def blur.one(+n: U32, a: Array<U32>, o: Array<U32>, +w: U32, +h: U32, +down: Bool, +sh: Nat) -> Array<U32> & Array<U32>:
  blur.go(U32.to_nat(n), t5.at(a, 0, 0, 0, w, h, down), o, 0, 0, 0, w, h, down, sh)

# a round: across (a into b), then down (b into a); the picture stays 256
# times the grey (the first round makes it so: sh 0; later ones take the
# 256 off again: sh 8). Answers (the picture, the spare)
def blur.swap(r: Array<U32> & Array<U32>) -> Array<U32> & Array<U32>:
  (b, a) = r
  (a, b)

def blur.down(r: Array<U32> & Array<U32>, +n: U32, +w: U32, +h: U32, +sh: Nat) -> Array<U32> & Array<U32>:
  (a, b) = r
  blur.swap(blur.one(n, b, a, w, h, True{}, sh))

def blur.rounds(k: Nat, r: Array<U32> & Array<U32>, +n: U32, +w: U32, +h: U32, +sh: Nat) -> Array<U32> & Array<U32>:
  match k:
    case 0n:
      r
    case 1n+j:
      (a, b) = r
      blur.rounds(j, blur.down(blur.one(n, a, b, w, h, False{}, 0n), n, w, h, sh), n, w, h, 8n)

# The gradient
# ------------

# Sobel's sums: what adds to gx (px) and takes from it (nx), and gy's
type G4 is Data:
  G4{+px: U32, +nx: U32, +py: U32, +ny: U32}

def g4.v(r: Array<U32> & U32, +g: G4, +a1: U32, +a2: U32, +a3: U32, +a4: U32) -> Array<U32> & G4:
  (a, +v) = r
  match g:
    case G4{px, nx, py, ny}:
      (a, G4{(px + (a1 * v : U32) : U32), (nx + (a2 * v : U32) : U32), (py + (a3 * v : U32) : U32), (ny + (a4 * v : U32) : U32)})

def g4.at(p: Array<U32> & G4, +j: U32, +a1: U32, +a2: U32, +a3: U32, +a4: U32) -> Array<U32> & G4:
  (a, g) = p
  g4.v(a[j], g, a1, a2, a3, a4)

def g4.zero(a: Array<U32>) -> Array<U32> & G4:
  (a, G4{0, 0, 0, 0})

# the eight cells round i (meant inside the picture: the border is dropped)
def sob(a: Array<U32>, +i: U32, +w: U32) -> Array<U32> & G4:
  +u = U32.sub(i, w)
  +d = (i + w : U32)
  g4.at(g4.at(g4.at(g4.at(g4.at(g4.at(g4.at(g4.at(g4.zero(a),
    U32.sub(u, 1), 0, 1, 0, 1), u, 0, 0, 0, 2), (u + 1 : U32), 1, 0, 0, 1),
    U32.sub(i, 1), 0, 2, 0, 0), (i + 1 : U32), 2, 0, 0, 0),
    U32.sub(d, 1), 0, 1, 1, 0), d, 0, 0, 2, 0), (d + 1 : U32), 1, 0, 1, 0)

def f.diff(+p: U32, +n: U32) -> F32:
  F32.sub(U32.to_f32(p), U32.to_f32(n))

# the way the gradient points: 0 across, 2 down, 1 and 3 the diagonals
# (1: down and right, or up and left)
def dir(+gx: F32, +gy: F32) -> U32:
  Bool.pick(U32, F32.is_le(F32.abs(gy), F32.mul(0.41421357, F32.abs(gx))), 0,
  Bool.pick(U32, F32.is_le(F32.abs(gx), F32.mul(0.41421357, F32.abs(gy))), 2,
  Bool.pick(U32, F32.is_gt(F32.mul(gx, gy), 0.0), 1, 3)))

def mag(+gx: F32, +gy: F32) -> U32:
  F32.to_u32(F32.round(F32.sqrt(F32.add(F32.mul(gx, gx), F32.mul(gy, gy)))))

# a cell of M: the size, the way, and whether it is in the selection
def cell(+g: G4, +sel: U32) -> U32:
  match g:
    case G4{+px, +nx, +py, +ny}:
      U32.or(U32.or(U32.shln(mag(f.diff(px, nx), f.diff(py, ny)), 3n), U32.shln(dir(f.diff(px, nx), f.diff(py, ny)), 1n)), U32.and(sel, 1))

def c.mag(+c: U32) -> U32:
  U32.shrn(c, 3n)

def c.dir(+c: U32) -> U32:
  U32.and(U32.shrn(c, 1n), 3)

def c.sel(+c: U32) -> Bool:
  U32.is_eq(U32.and(c, 1), 1)

def inner(+x: U32, +y: U32, +w: U32, +h: U32) -> Bool:
  Bool.and(Bool.and(U32.is_ge(x, 1), U32.is_ge(y, 1)), Bool.and(U32.is_lt((x + 1 : U32), w), U32.is_lt((y + 1 : U32), h)))

# the gradient's sizes over the whole picture (not the selection: what is
# a line where the cover is does not hang on how the cover was drawn):
# their sum and how many
type St is Data:
  St{+sum: F32, +n: U32}

def st.add(+s: St, +c: U32) -> St:
  match s:
    case St{sum, n}:
      St{F32.add(sum, U32.to_f32(c.mag(c))), (n + 1 : U32)}

def st.mean(+s: St) -> F32:
  match s:
    case St{sum, n}:
      F32.div(sum, U32.to_f32(U32.max(n, 1)))

# M, and what it says of the selection
type Gm is Type:
  Gm{m: Array<U32>, st: St}

def sob.go(n: Nat, p: Array<U32> & G4, q: Array<U32> & U32, m: Array<U32>, +i: U32, +x: U32, +y: U32, +w: U32, +h: U32, +st: St) -> Gm:
  match n:
    case 0n:
      Gm{m, st}
    case 1n+k:
      (a, g) = p
      (s, sel) = q
      +c = Bool.pick(U32, inner(x, y, w, h), cell(g, sel), 0)
      m[i] <- c
      sob.go(k, sob(a, (i + 1 : U32), w), s[(i + 1 : U32)], m, (i + 1 : U32), nx(x, w), ny(x, y, w), w, h, st.add(st, c))

# Thinning
# --------

# the step to the neighbour the gradient points to
def off(+d: U32, +w: U32) -> U32:
  Bool.pick(U32, U32.is_eq(d, 0), 1, Bool.pick(U32, U32.is_eq(d, 2), w, Bool.pick(U32, U32.is_eq(d, 1), (w + 1 : U32), U32.sub(w, 1))))

# a place's class: 0 none, 1 weak, 2 strong (c: its cell; m1, m2: the sizes
# behind and ahead)
def cls(+c: U32, +m1: U32, +m2: U32, +lo: U32, +hi: U32) -> U32:
  Bool.pick(U32, Bool.and(Bool.and(c.sel(c), U32.is_ge(c.mag(c), lo)), Bool.and(U32.is_gt(c.mag(c), m1), U32.is_ge(c.mag(c), m2))), Bool.pick(U32, U32.is_ge(c.mag(c), hi), 2, 1), 0)

def nms.b(r: Array<U32> & U32, +c: U32, +m1: U32, +lo: U32, +hi: U32) -> Array<U32> & U32:
  (a, v) = r
  (a, cls(c, m1, c.mag(v), lo, hi))

def nms.a(r: Array<U32> & U32, +c: U32, +j: U32, +lo: U32, +hi: U32) -> Array<U32> & U32:
  (a, v) = r
  nms.b(a[j], c, c.mag(v), lo, hi)

def nms.c(r: Array<U32> & U32, +i: U32, +w: U32, +lo: U32, +hi: U32) -> Array<U32> & U32:
  (a, +c) = r
  nms.a(a[U32.sub(i, off(c.dir(c), w))], c, (i + off(c.dir(c), w) : U32), lo, hi)

def nms.at(a: Array<U32>, +i: U32, +w: U32, +lo: U32, +hi: U32) -> Array<U32> & U32:
  nms.c(a[i], i, w, lo, hi)

def nms.go(n: Nat, p: Array<U32> & U32, e: Array<U32>, +i: U32, +x: U32, +y: U32, +w: U32, +h: U32, +lo: U32, +hi: U32) -> Array<U32>:
  match n:
    case 0n:
      e
    case 1n+k:
      (a, c) = p
      e[i] <- Bool.pick(U32, inner(x, y, w, h), c, 0)
      nms.go(k, nms.at(a, (i + 1 : U32), w, lo, hi), e, (i + 1 : U32), nx(x, w), ny(x, y, w), w, h, lo, hi)

# Neighbours
# ----------

# the k-th neighbour of place i (k = 0..7: right, down, left, up, then the
# diagonals); outside the picture: n, the cell past the last
def nb.dx(+k: U32) -> U32:
  Bool.pick(U32, Bool.or(U32.is_eq(k, 0), Bool.or(U32.is_eq(k, 4), U32.is_eq(k, 7))), 2, Bool.pick(U32, Bool.or(U32.is_eq(k, 2), Bool.or(U32.is_eq(k, 5), U32.is_eq(k, 6))), 0, 1))

def nb.dy(+k: U32) -> U32:
  Bool.pick(U32, Bool.or(U32.is_eq(k, 1), Bool.or(U32.is_eq(k, 4), U32.is_eq(k, 5))), 2, Bool.pick(U32, Bool.or(U32.is_eq(k, 3), Bool.or(U32.is_eq(k, 6), U32.is_eq(k, 7))), 0, 1))

# x + d − 1 (d = 0, 1, 2), or lim if outside 0..lim−1
def step1(+x: U32, +d: U32, +lim: U32) -> U32:
  Bool.pick(U32, Bool.and(U32.is_eq(d, 0), U32.is_eq(x, 0)), lim, Bool.pick(U32, U32.is_ge(U32.sub((x + d : U32), 1), lim), lim, U32.sub((x + d : U32), 1)))

def nb.at(+x2: U32, +y2: U32, +w: U32, +h: U32, +n: U32) -> U32:
  Bool.pick(U32, Bool.or(U32.is_eq(x2, w), U32.is_eq(y2, h)), n, ((y2 * w : U32) + x2 : U32))

def nb(+i: U32, +k: U32, +w: U32, +h: U32, +n: U32) -> U32:
  nb.at(step1(U32.mod(i, w), nb.dx(k), w), step1(U32.div(i, w), nb.dy(k), h), w, h, n)

# Keeping (hysteresis)
# --------------------
#
# A flood from each strong place (2) through the strong and weak (1) ones:
# each reached is marked 3. A step reads one cell.

type Hs is Data:
  HScan{+i: U32}
  HFlood{+i: U32, +cur: U32, +k: U32, +stack: List<&2, U32>}

type Hy is Type:
  HRun{a: Array<U32>, v: U32, s: Hs}
  HEnd{a: Array<U32>}

def hy.mk(r: Array<U32> & U32, +s: Hs) -> Hy:
  (a, v) = r
  HRun{a, v, s}

def hy.read(a: Array<U32>, +j: U32, +s: Hs) -> Hy:
  hy.mk(a[j], s)

# on to the next place in reading order, or the end
def hy.next(more: Bool, a: Array<U32>, +i: U32) -> Hy:
  match more:
    case True{}:
      hy.read(a, i, HScan{i})
    case False{}:
      HEnd{a}

def hy.scan(hit: Bool, a: Array<U32>, +i: U32, +w: U32, +h: U32, +n: U32) -> Hy:
  match hit:
    case True{}:
      a[i] <- 3
      hy.read(a, nb(i, 0, w, h, n), HFlood{i, i, 0, []})
    case False{}:
      hy.next(U32.is_lt((i + 1 : U32), n), a, (i + 1 : U32))

# the place being flooded from: its next neighbour, or the next on the stack
def hy.pop(st: List<&2, U32>, a: Array<U32>, +i: U32, +w: U32, +h: U32, +n: U32) -> Hy:
  match st:
    case Nil{}:
      hy.next(U32.is_lt((i + 1 : U32), n), a, (i + 1 : U32))
    case Con{+c, t}:
      hy.read(a, nb(c, 0, w, h, n), HFlood{i, c, 0, t})

def hy.on(last: Bool, a: Array<U32>, +i: U32, +cur: U32, +k: U32, +st: List<&2, U32>, +w: U32, +h: U32, +n: U32) -> Hy:
  match last:
    case True{}:
      hy.pop(st, a, i, w, h, n)
    case False{}:
      hy.read(a, nb(cur, (k + 1 : U32), w, h, n), HFlood{i, cur, (k + 1 : U32), st})

def hy.flood(hit: Bool, a: Array<U32>, +i: U32, +cur: U32, +k: U32, +st: List<&2, U32>, +w: U32, +h: U32, +n: U32) -> Hy:
  match hit:
    case True{}:
      +j = nb(cur, k, w, h, n)
      a[j] <- 3
      hy.on(U32.is_eq(k, 7), a, i, cur, k, j <> st, w, h, n)
    case False{}:
      hy.on(U32.is_eq(k, 7), a, i, cur, k, st, w, h, n)

def hy.step(a: Array<U32>, +v: U32, +s: Hs, +w: U32, +h: U32, +n: U32) -> Hy:
  match s:
    case HScan{i}:
      hy.scan(U32.is_eq(v, 2), a, i, w, h, n)
    case HFlood{i, cur, k, st}:
      hy.flood(Bool.or(U32.is_eq(v, 1), U32.is_eq(v, 2)), a, i, cur, k, st, w, h, n)

def hy.go(fuel: Nat, p: Hy, +w: U32, +h: U32, +n: U32) -> Array<U32>:
  match fuel p:
    case _ HEnd{a}:
      a
    case 0n HRun{a, v, s}:
      a
    case 1n+f HRun{a, +v, +s}:
      hy.go(f, hy.step(a, v, s, w, h, n), w, h, n)

def keep(e: Array<U32>, +w: U32, +h: U32, +n: U32) -> Array<U32>:
  hy.go(Nat.mul(U32.to_nat(n), 10n), hy.read(e, 0, HScan{0}), w, h, n)

# Walking (the lines)
# -------------------
#
# From each kept place (3) not yet walked, in reading order: marked walked
# (4), then on to its first kept neighbour while there is one. A straight
# run (the same step again) is one "l": dx, dy are the run's step (0, 1, 2
# for −1, 0, 1) and run its length; ch is the line so far, len its places.

type Ls is Data:
  LScan{+i: U32, +out: String}
  LWalk{+i: U32, +out: String, +cur: U32, +k: U32, +dx: U32, +dy: U32, +run: U32, +len: U32, +ch: String}

type Lk is Type:
  LRun{a: Array<U32>, v: U32, s: Ls}
  LEnd{a: Array<U32>, out: String}

def lk.mk(r: Array<U32> & U32, +s: Ls) -> Lk:
  (a, v) = r
  LRun{a, v, s}

def lk.read(a: Array<U32>, +j: U32, +s: Ls) -> Lk:
  lk.mk(a[j], s)

def lk.next(more: Bool, a: Array<U32>, +i: U32, +out: String) -> Lk:
  match more:
    case True{}:
      lk.read(a, i, LScan{i, out})
    case False{}:
      LEnd{a, out}

# a signed coordinate: d (0, 1, 2 for −1, 0, 1) times n
def sg(+d: U32, +n: U32) -> String:
  Bool.pick(String, U32.is_eq(d, 1), "0", Bool.pick(String, U32.is_eq(d, 0), "-" ++ U32.show(n), U32.show(n)))

def run.say(+dx: U32, +dy: U32, +run: U32) -> String:
  Bool.pick(String, U32.is_eq(run, 0), "", "l" ++ sg(dx, run) ++ " " ++ sg(dy, run))

def lk.scan(hit: Bool, a: Array<U32>, +i: U32, +out: String, +w: U32, +h: U32, +n: U32) -> Lk:
  match hit:
    case True{}:
      a[i] <- 4
      lk.read(a, nb(i, 0, w, h, n), LWalk{i, out, i, 0, 1, 1, 0, 1, "M" ++ U32.show(U32.mod(i, w)) ++ " " ++ U32.show(U32.div(i, w))})
    case False{}:
      lk.next(U32.is_lt((i + 1 : U32), n), a, (i + 1 : U32), out)

# a line ends: kept if long enough; the scan goes on after where it began
def lk.end(a: Array<U32>, +i: U32, +out: String, +dx: U32, +dy: U32, +run: U32, +len: U32, +ch: String, +n: U32) -> Lk:
  lk.next(U32.is_lt((i + 1 : U32), n), a, (i + 1 : U32), Bool.pick(String, U32.is_ge(len, MINLEN()), out ++ ch ++ run.say(dx, dy, run), out))

def lk.on(last: Bool, a: Array<U32>, +i: U32, +out: String, +cur: U32, +k: U32, +dx: U32, +dy: U32, +run: U32, +len: U32, +ch: String, +w: U32, +h: U32, +n: U32) -> Lk:
  match last:
    case True{}:
      lk.end(a, i, out, dx, dy, run, len, ch, n)
    case False{}:
      lk.read(a, nb(cur, (k + 1 : U32), w, h, n), LWalk{i, out, cur, (k + 1 : U32), dx, dy, run, len, ch})

# a step to the k-th neighbour: the run goes on if it is the same step
def lk.go.to(+j: U32, a: Array<U32>, +i: U32, +out: String, +k: U32, +dx: U32, +dy: U32, +run: U32, +len: U32, +ch: String, +w: U32, +h: U32, +n: U32) -> Lk:
  +same = Bool.and(U32.is_eq(nb.dx(k), dx), U32.is_eq(nb.dy(k), dy))
  lk.read(a, nb(j, 0, w, h, n), LWalk{i, out, j, 0, nb.dx(k), nb.dy(k), Bool.pick(U32, same, (run + 1 : U32), 1), (len + 1 : U32), Bool.pick(String, same, ch, ch ++ run.say(dx, dy, run))})

def lk.walk(hit: Bool, a: Array<U32>, +i: U32, +out: String, +cur: U32, +k: U32, +dx: U32, +dy: U32, +run: U32, +len: U32, +ch: String, +w: U32, +h: U32, +n: U32) -> Lk:
  match hit:
    case True{}:
      +j = nb(cur, k, w, h, n)
      a[j] <- 4
      lk.go.to(j, a, i, out, k, dx, dy, run, len, ch, w, h, n)
    case False{}:
      lk.on(U32.is_eq(k, 7), a, i, out, cur, k, dx, dy, run, len, ch, w, h, n)

def lk.step(a: Array<U32>, +v: U32, +s: Ls, +w: U32, +h: U32, +n: U32) -> Lk:
  match s:
    case LScan{i, out}:
      lk.scan(U32.is_eq(v, 3), a, i, out, w, h, n)
    case LWalk{i, out, cur, k, dx, dy, run, len, ch}:
      lk.walk(U32.is_eq(v, 3), a, i, out, cur, k, dx, dy, run, len, ch, w, h, n)

def lk.go(fuel: Nat, p: Lk, +w: U32, +h: U32, +n: U32) -> Array<U32> & String:
  match fuel p:
    case _ LEnd{a, out}:
      (a, out)
    case 0n LRun{a, v, s}:
      (a, "")
    case 1n+f LRun{a, +v, +s}:
      lk.go(f, lk.step(a, v, s, w, h, n), w, h, n)

# the lines (and the picture, every place on them marked 4)
def walk(e: Array<U32>, +w: U32, +h: U32, +n: U32) -> Array<U32> & String:
  lk.go(Nat.mul(U32.to_nat(n), 10n), lk.read(e, 0, LScan{0, ""}), w, h, n)

# The selection
# -------------
#
# The cover's spans on each row of the working picture (Blob.bend's, at the
# row's middle, in the reference's pixels, then in the working picture's),
# each widened by r, and each row joined with the r rows either side of it:
# the cover grown by r (a square's reach).

def i.scale(sp: List<&2, B.I>, +k: F32, +r: F32) -> List<&2, B.I>:
  match sp:
    case Nil{}:
      Nil{}
    case Con{B.I{+a, +b}, t}:
      B.I{F32.sub(F32.mul(a, k), r), F32.add(F32.mul(b, k), r)} <> i.scale(t, k, r)

# the rows, the first first; k: the working picture's pixels a reference's
def sel.rows(n: Nat, +ps: List<&2, B.Pre>, +k: F32, +r: F32, +y: F32, acc: List<&2, List<&2, B.I>>) -> List<&2, List<&2, B.I>>:
  match n:
    case 0n:
      List.reverse(&2, List<&2, B.I>, acc)
    case 1n+j:
      sel.rows(j, ps, k, r, F32.add(y, 1.0), i.scale(B.row.ops(ps, F32.div(F32.add(y, 0.5), k), Nil{}), k, r) <> acc)

def concat(xs: List<&2, List<&2, B.I>>) -> List<&2, B.I>:
  match xs:
    case Nil{}:
      Nil{}
    case Con{x, t}:
      List.append(&2, B.I, x, concat(t))

# row y joined with the rows within m of it; from: the rows from max(0, y − m)
def sel.grow(n: Nat, +from: List<&2, List<&2, B.I>>, +y: U32, +m: U32, acc: List<&2, List<&2, B.I>>) -> List<&2, List<&2, B.I>>:
  match n:
    case 0n:
      List.reverse(&2, List<&2, B.I>, acc)
    case 1n+j:
      sel.grow(j, Bool.pick(List<&2, List<&2, B.I>>, U32.is_ge(y, m), List.drop(&2, List<&2, B.I>, from, 1n), from), (y + 1 : U32), m, B.norm(concat(List.take(&2, List<&2, B.I>, from, U32.to_nat(((U32.min(y, m) + m : U32) + 1 : U32))))) <> acc)

# the cells of a span on row y: x from ⌈a − ½⌉ to ⌊b − ½⌋, within 0..w−1
def fill.run(n: Nat, s: Array<U32>, +i: U32) -> Array<U32>:
  match n:
    case 0n:
      s
    case 1n+k:
      s[i] <- 1
      fill.run(k, s, (i + 1 : U32))

def lo.x(+a: F32) -> U32:
  F32.to_u32(F32.max(F32.ceil(F32.sub(a, 0.5)), 0.0))

def hi.x(+b: F32, +w: U32) -> U32:
  U32.min(F32.to_u32(F32.max(F32.add(F32.floor(F32.sub(b, 0.5)), 1.0), 0.0)), w)

def fill.spans(sp: List<&2, B.I>, s: Array<U32>, +row: U32, +w: U32) -> Array<U32>:
  match sp:
    case Nil{}:
      s
    case Con{B.I{+a, +b}, t}:
      fill.spans(t, fill.run(U32.to_nat(U32.sub(U32.max(hi.x(b, w), lo.x(a)), lo.x(a))), s, (row + lo.x(a) : U32)), row, w)

def fill.rows(rs: List<&2, List<&2, B.I>>, s: Array<U32>, +y: U32, +w: U32) -> Array<U32>:
  match rs:
    case Nil{}:
      s
    case Con{sp, t}:
      fill.rows(t, fill.spans(sp, s, (y * w : U32), w), (y + 1 : U32), w)

def sel(+os: List<&2, B.Op>, +rw: U32, +w: U32, +h: U32, +d: Nat, +grow: F32) -> Array<U32>:
  +k = F32.div(U32.to_f32(w), U32.to_f32(U32.max(rw, 1)))
  +m = F32.to_u32(F32.round(F32.mul(grow, U32.to_f32(U32.max(w, h)))))
  fill.rows(sel.grow(U32.to_nat(h), sel.rows(U32.to_nat(h), B.pres(os), k, U32.to_f32(m), 0.0, Nil{}), 0, m, Nil{}), Array.new(U32, d, 0), 0, w)

# All of it
# ---------

def thr(+mean: F32, +k: F32) -> U32:
  U32.max(F32.to_u32(F32.round(F32.mul(mean, k))), 1)

def kept.gm(g: Gm, e: Array<U32>, +w: U32, +h: U32, +n: U32) -> Array<U32>:
  match g:
    case Gm{m, +st}:
      keep(nms.go(U32.to_nat(n), nms.at(m, 0, w, thr(st.mean(st), LO()), thr(st.mean(st), HI())), e, 0, 0, 0, w, h, thr(st.mean(st), LO()), thr(st.mean(st), HI())), w, h, n)

def kept.blur(r: Array<U32> & Array<U32>, s: Array<U32>, m: Array<U32>, +w: U32, +h: U32, +n: U32) -> Array<U32>:
  (b, e) = r
  kept.gm(sob.go(U32.to_nat(n), sob(b, 0, w), s[0], m, 0, 0, 0, w, h, St{0.0, 0}), e, w, h, n)

def lines.pair(a: Array<U32>, b: Array<U32>) -> Array<U32> & Array<U32>:
  (a, b)

# the places kept (3; else under 3; the cell past the last, n, is 0) of the
# picture read (px: three characters a pixel), w × h, inside the cover os
# (drawn on the picture rw wide) grown by grow of the longer side
def kept.of(+os: List<&2, B.Op>, +rw: U32, +w: U32, +h: U32, px: String, +grow: F32) -> Array<U32>:
  +n = (w * h : U32)
  +d = depth(n)
  kept.blur(blur.rounds(ROUNDS(), lines.pair(grey.go(px, Array.new(U32, d, 0), 0), Array.new(U32, d, 0)), n, w, h, 0n), sel(os, rw, w, h, d, grow), Array.new(U32, d, 0), w, h, n)

def lines.d(r: Array<U32> & String) -> String:
  (a, d) = r
  d

# the lines (SVG path data in the working picture's pixels) of the picture
# read (px: three characters a pixel), w × h, inside the cover os (drawn on
# the picture rw wide) grown by MARGIN
def lines.of(+os: List<&2, B.Op>, +rw: U32, +w: U32, +h: U32, px: String) -> String:
  lines.d(walk(kept.of(os, rw, w, h, px, MARGIN()), w, h, (w * h : U32)))
