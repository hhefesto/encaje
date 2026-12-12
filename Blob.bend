import Base

# Covers: the subject outlined by hand, on each picture. A cover is what the
# hand did, in order: loops (closed outlines drawn round the subject or a
# part of it), each added to the cover, and brush strokes, each adding to it
# or taking from it (a round brush of radius r along the stroke). Loops may
# overlap: an arm drawn on its own over the whole figure's outline adds only
# what sticks out. A loop is its points in the picture's own pixels, in the
# order drawn (either way round); the last joins the first. A loop that
# crosses itself covers what it goes round an odd number of times.
#
# fit: the reference's cover onto the canvas's, scaled, turned and moved: the
# scale makes the two areas equal, s = √(A_w / A_r), the move takes the
# reference's centroid to the canvas's, and the turn is the one under which
# the two covers overlap most (see "The fit").
#
# The area and centroid of a cover are measured on ROWS scanlines across its
# height (at each row's middle). Each row is a set of spans (sorted, apart),
# built operation after operation: a loop's spans (its crossings, sorted,
# paired) joined to it; a stroke's (each of its discs' chord, the discs at
# most half the radius apart) joined to it or cut out of it. In F32: on a
# polygon the midpoint rule is exact for each straight piece between
# vertices' rows, and off by under a row's height at the rows that hold
# vertices.
#
# snap: a loop moved onto the picture's edges near it (see "Snapping").

type P is Data:
  P{+x: U32, +y: U32}

# what the hand did: a loop, or a brush stroke (add: True adds, False takes
# away; r: the brush's radius, in the picture's pixels; ps: its path)
type Op is Data:
  Loop{+ps: List<&2, P>}
  Brush{+add: Bool, +r: U32, +ps: List<&2, P>}

# loops only (as drawn before brushes)
def loops(bs: List<&2, List<&2, P>>) -> List<&2, Op>:
  match bs:
    case Nil{}:
      Nil{}
    case Con{ps, t}:
      Loop{ps} <> loops(t)

# a point in F32
type Q is Data:
  Q{+x: F32, +y: F32}

def q.of(+p: P) -> Q:
  match p:
    case P{x, y}:
      Q{U32.to_f32(x), U32.to_f32(y)}

def q.add(+a: Q, +b: Q) -> Q:
  match a b:
    case Q{x, y} Q{u, v}:
      Q{F32.add(x, u), F32.add(y, v)}

def q.sub(+a: Q, +b: Q) -> Q:
  match a b:
    case Q{x, y} Q{u, v}:
      Q{F32.sub(x, u), F32.sub(y, v)}

def q.scale(+k: F32, +a: Q) -> Q:
  match a:
    case Q{x, y}:
      Q{F32.mul(k, x), F32.mul(k, y)}

def q.len(+a: Q) -> F32:
  match a:
    case Q{x, y}:
      F32.sqrt(F32.add(F32.mul(x, x), F32.mul(y, y)))

def q.dist(+a: Q, +b: Q) -> F32:
  q.len(q.sub(b, a))

# a turned a quarter (the normal of a tangent)
def q.perp(+a: Q) -> Q:
  match a:
    case Q{x, y}:
      Q{y, F32.sub(0.0, x)}

def q.unit(+a: Q) -> Q:
  q.scale(F32.div(1.0, F32.max(q.len(a), 0.000001)), a)

# a + k·(b − a)
def q.lerp(+a: Q, +b: Q, +k: F32) -> Q:
  q.add(a, q.scale(k, q.sub(b, a)))

# an edge, from (ax, ay) to (bx, by)
type E is Data:
  E{+ax: F32, +ay: F32, +bx: F32, +by: F32}

def edge(+p: P, +q: P) -> E:
  match p q:
    case P{px, py} P{qx, qy}:
      E{U32.to_f32(px), U32.to_f32(py), U32.to_f32(qx), U32.to_f32(qy)}

def edges.go(ps: List<&2, P>, +first: P, +prev: P, acc: List<&2, E>) -> List<&2, E>:
  match ps:
    case Nil{}:
      edge(prev, first) <> acc
    case Con{+p, t}:
      edges.go(t, first, p, edge(prev, p) <> acc)

def edges(ps: List<&2, P>) -> List<&2, E>:
  match ps:
    case Nil{}:
      Nil{}
    case Con{+p, t}:
      edges.go(t, p, p, Nil{})

# where an edge crosses the line at height y (half-open in y: a vertex on the
# line counts once)
def cross.if(hit: Bool, +ax: F32, +ay: F32, +bx: F32, +by: F32, +y: F32, acc: List<&2, F32>) -> List<&2, F32>:
  match hit:
    case True{}:
      F32.add(ax, F32.mul(F32.div(F32.sub(y, ay), F32.sub(by, ay)), F32.sub(bx, ax))) <> acc
    case False{}:
      acc

def cross(+e: E, +y: F32, acc: List<&2, F32>) -> List<&2, F32>:
  match e:
    case E{+ax, +ay, +bx, +by}:
      cross.if(Bool.xor(F32.is_lt(ay, y), F32.is_lt(by, y)), ax, ay, bx, by, y, acc)

def crosses(es: List<&2, E>, +y: F32, acc: List<&2, F32>) -> List<&2, F32>:
  match es:
    case Nil{}:
      acc
    case Con{+e, t}:
      crosses(t, y, cross(e, y, acc))

# a span [a, b] of a row
type I is Data:
  I{+a: F32, +b: F32}

def i.le(i: I, j: I) -> Bool:
  match i j:
    case I{a, b} I{c, d}:
      F32.is_le(a, c)

def x.le(a: F32, b: F32) -> Bool:
  F32.is_le(a, b)

# sorted crossings, paired: the spans inside
def spans(xs: List<&2, F32>, acc: List<&2, I>) -> List<&2, I>:
  match xs:
    case Nil{}:
      acc
    case Con{a, Nil{}}:
      acc
    case Con{a, Con{b, t}}:
      spans(t, I{a, b} <> acc)

# spans sorted and joined where they meet: the same set, its spans apart
def norm.go(sp: List<&2, I>, +ca: F32, +cb: F32, +acc: List<&2, I>) -> List<&2, I>:
  match sp:
    case Nil{}:
      List.reverse(&2, I, I{ca, cb} <> acc)
    case Con{I{+a, +b}, t}:
      norm.go(t, Bool.pick(F32, F32.is_gt(a, cb), a, ca), Bool.pick(F32, F32.is_gt(a, cb), b, F32.max(cb, b)), Bool.pick(List<&2, I>, F32.is_gt(a, cb), I{ca, cb} <> acc, acc))

def norm.start(sp: List<&2, I>) -> List<&2, I>:
  match sp:
    case Nil{}:
      Nil{}
    case Con{I{a, b}, t}:
      norm.go(t, a, b, Nil{})

def norm(xs: List<&2, I>) -> List<&2, I>:
  norm.start(List.sort(~I, ~i.le, xs))

# xs without ys (both sorted, spans apart), one step at a time: y left of x
# (drop y), y right of x (x kept whole), or they overlap (what of x is left
# of y kept; what is right of y stays to be cut by the next y's). Each step
# drops an x or a y: fuel |xs| + |ys| + 1
def diff.go(fuel: Nat, +xs: List<&2, I>, +ys: List<&2, I>, +acc: List<&2, I>) -> List<&2, I>:
  match fuel xs ys:
    case 0n _ _:
      List.reverse(&2, I, acc)
    case _ Nil{} _:
      List.reverse(&2, I, acc)
    case _ Con{x, xt} Nil{}:
      List.append(&2, I, List.reverse(&2, I, acc), Con{x, xt})
    case 1n+f Con{I{+a0, +a1}, +xt} Con{I{+b0, +b1}, +yt}:
      diff.go(f,
        Bool.pick(List<&2, I>, F32.is_le(b1, a0), I{a0, a1} <> xt, Bool.pick(List<&2, I>, F32.is_ge(b0, a1), xt, Bool.pick(List<&2, I>, F32.is_gt(a1, b1), I{b1, a1} <> xt, xt))),
        Bool.pick(List<&2, I>, F32.is_le(b1, a0), yt, Bool.pick(List<&2, I>, F32.is_ge(b0, a1), I{b0, b1} <> yt, Bool.pick(List<&2, I>, F32.is_gt(a1, b1), yt, I{b0, b1} <> yt))),
        Bool.pick(List<&2, I>, F32.is_le(b1, a0), acc, Bool.pick(List<&2, I>, F32.is_ge(b0, a1), I{a0, a1} <> acc, Bool.pick(List<&2, I>, F32.is_lt(a0, b0), I{a0, b0} <> acc, acc))))

def diff(+xs: List<&2, I>, +ys: List<&2, I>) -> List<&2, I>:
  diff.go(Nat.add(Nat.add(List.length(&2, I, xs), List.length(&2, I, ys)), 1n), xs, ys, Nil{})
# A stroke's discs: its points, with more put between them so that they are
# at most h apart
def fill.go(n: Nat, +a: Q, +d: Q, +k: F32, acc: List<&2, Q>) -> List<&2, Q>:
  match n:
    case 0n:
      acc
    case 1n+j:
      fill.go(j, a, d, F32.add(k, 1.0), q.add(a, q.scale(k, d)) <> acc)

def fill.n(+n: U32, +a: Q, +b: Q, acc: List<&2, Q>) -> List<&2, Q>:
  fill.go(U32.to_nat(n), a, q.scale(F32.div(1.0, U32.to_f32(n)), q.sub(b, a)), 0.0, acc)

# a to b, b left out
def fill.seg(+a: Q, +b: Q, +h: F32, acc: List<&2, Q>) -> List<&2, Q>:
  fill.n(U32.add(F32.to_u32(F32.div(q.dist(a, b), h)), 1), a, b, acc)

def dense.go(ps: List<&2, P>, +prev: Q, +h: F32, acc: List<&2, Q>) -> List<&2, Q>:
  match ps:
    case Nil{}:
      prev <> acc
    case Con{+p, t}:
      dense.go(t, q.of(p), h, fill.seg(prev, q.of(p), h, acc))

def dense(ps: List<&2, P>, +h: F32) -> List<&2, Q>:
  match ps:
    case Nil{}:
      Nil{}
    case Con{+p, t}:
      dense.go(t, q.of(p), h, Nil{})

def disc.put(hit: Bool, +cx: F32, +hw: F32, acc: List<&2, I>) -> List<&2, I>:
  match hit:
    case True{}:
      I{F32.sub(cx, hw), F32.add(cx, hw)} <> acc
    case False{}:
      acc

# each disc's chord on the line at height y
def disc.spans(cs: List<&2, Q>, +r: F32, +y: F32, acc: List<&2, I>) -> List<&2, I>:
  match cs:
    case Nil{}:
      acc
    case Con{Q{+cx, +cy}, t}:
      disc.spans(t, r, y, disc.put(F32.is_lt(F32.abs(F32.sub(cy, y)), r), cx, F32.sqrt(F32.max(F32.sub(F32.mul(r, r), F32.square(F32.sub(cy, y))), 0.0)), acc))

# an operation made ready for the rows: a loop's edges; a stroke's discs
type Pre is Data:
  PLoop{+es: List<&2, E>}
  PBrush{+add: Bool, +r: F32, +cs: List<&2, Q>}

def pre(o: Op) -> Pre:
  match o:
    case Loop{ps}:
      PLoop{edges(ps)}
    case Brush{add, +r, ps}:
      PBrush{add, U32.to_f32(r), dense(ps, F32.max(F32.mul(0.5, U32.to_f32(r)), 0.5))}

def pres(os: List<&2, Op>) -> List<&2, Pre>:
  match os:
    case Nil{}:
      Nil{}
    case Con{o, t}:
      pre(o) <> pres(t)

def row.brush(add: Bool, ds: List<&2, I>, acc: List<&2, I>) -> List<&2, I>:
  match add:
    case True{}:
      norm(List.append(&2, I, ds, acc))
    case False{}:
      diff(acc, ds)

def row.op(p: Pre, +y: F32, acc: List<&2, I>) -> List<&2, I>:
  match p:
    case PLoop{es}:
      norm(spans(List.sort(~F32, ~x.le, crosses(es, y, Nil{})), acc))
    case PBrush{add, +r, cs}:
      row.brush(add, norm(disc.spans(cs, r, y, Nil{})), acc)

def row.ops(ps: List<&2, Pre>, +y: F32, acc: List<&2, I>) -> List<&2, I>:
  match ps:
    case Nil{}:
      acc
    case Con{+p, t}:
      row.ops(t, y, row.op(p, y, acc))

# the running sums, per unit of row height: Σ length, Σ ∫x dx, Σ y·length
type M is Data:
  M{+m: F32, +mx: F32, +my: F32}

def m.put(+acc: M, +a: F32, +b: F32, +y: F32) -> M:
  match acc:
    case M{m, mx, my}:
      M{F32.add(m, F32.sub(b, a)), F32.add(mx, F32.mul(0.5, F32.sub(F32.mul(b, b), F32.mul(a, a)))), F32.add(my, F32.mul(y, F32.sub(b, a)))}

def m.spans(sp: List<&2, I>, +y: F32, +acc: M) -> M:
  match sp:
    case Nil{}:
      acc
    case Con{I{+a, +b}, t}:
      m.spans(t, y, m.put(acc, a, b, y))

# A cover's rows: the first row's top (y0), a row's height (dy), and each
# row's spans, the first row's first
type Rows is Data:
  Rows{+y0: F32, +dy: F32, +rs: List<&2, List<&2, I>>}

def rows.go(n: Nat, +ps: List<&2, Pre>, +y0: F32, +dy: F32, +k: F32, acc: List<&2, List<&2, I>>) -> List<&2, List<&2, I>>:
  match n:
    case 0n:
      List.reverse(&2, List<&2, I>, acc)
    case 1n+j:
      rows.go(j, ps, y0, dy, F32.add(k, 1.0), row.ops(ps, F32.add(y0, F32.mul(F32.add(k, 0.5), dy)), Nil{}) <> acc)

# the cover's top and bottom rows (what is taken away does not widen them)
type Span is Data:
  Span{+lo: U32, +hi: U32}

def span.pts(ps: List<&2, P>, +acc: Span) -> Span:
  match ps:
    case Nil{}:
      acc
    case Con{P{+x, +y}, t}:
      match acc:
        case Span{lo, hi}:
          span.pts(t, Span{U32.min(lo, y), U32.max(hi, y)})

def span.pad(+s: Span, +r: U32, +acc: Span) -> Span:
  match s acc:
    case Span{lo, hi} Span{alo, ahi}:
      Span{U32.min(alo, Bool.pick(U32, U32.is_lt(lo, r), 0, U32.sub(lo, r))), U32.max(ahi, U32.add(hi, r))}

def span.brush(add: Bool, +r: U32, ps: List<&2, P>, +acc: Span) -> Span:
  match add:
    case True{}:
      span.pad(span.pts(ps, Span{4294967295, 0}), r, acc)
    case False{}:
      acc

def span.ops(os: List<&2, Op>, +acc: Span) -> Span:
  match os:
    case Nil{}:
      acc
    case Con{o, t}:
      match o:
        case Loop{ps}:
          span.ops(t, span.pts(ps, acc))
        case Brush{add, +r, ps}:
          span.ops(t, span.brush(add, r, ps, acc))

# the scanlines
def ROWS() -> Nat:
  400n

def rows.dy(+ps: List<&2, Pre>, +y0: F32, +dy: F32) -> Rows:
  Rows{y0, dy, rows.go(ROWS(), ps, y0, dy, 0.0, Nil{})}

def rows.span(+ps: List<&2, Pre>, +s: Span) -> Rows:
  match s:
    case Span{+lo, +hi}:
      rows.dy(ps, U32.to_f32(lo), F32.div(F32.max(F32.sub(U32.to_f32(hi), U32.to_f32(lo)), 0.0), F32.from_nat(ROWS())))

def rows(+os: List<&2, Op>) -> Rows:
  rows.span(pres(os), span.ops(os, Span{4294967295, 0}))

def m.rows(rs: List<&2, List<&2, I>>, +y0: F32, +dy: F32, +k: F32, +acc: M) -> M:
  match rs:
    case Nil{}:
      acc
    case Con{sp, t}:
      m.rows(t, y0, dy, F32.add(k, 1.0), m.spans(sp, F32.add(y0, F32.mul(F32.add(k, 0.5), dy)), acc))

# a cover's area (square pixels) and centroid; area 0: nothing covered
type Cov is Data:
  Cov{+area: F32, +cx: F32, +cy: F32}

def cov.of(+dy: F32, +acc: M) -> Cov:
  match acc:
    case M{+m, mx, my}:
      Cov{F32.mul(m, dy), F32.div(mx, F32.max(m, 0.000001)), F32.div(my, F32.max(m, 0.000001))}

def cov.rows(+r: Rows) -> Cov:
  match r:
    case Rows{+y0, +dy, rs}:
      cov.of(dy, m.rows(rs, y0, dy, 0.0, M{0.0, 0.0, 0.0}))

def cover(+os: List<&2, Op>) -> Cov:
  cov.rows(rows(os))

def cov.area(+c: Cov) -> F32:
  match c:
    case Cov{a, x, y}:
      a

# The fit
# -------
#
# canvas point = a·(reference point) + b, a and b complex: a = (ax, ay) =
# s·(cos t, sin t) scales by s and turns by t (y is down: t > 0 turns
# clockwise on the screen), b = (bx, by) moves. o: the share of the canvas's
# cover that the fitted reference's covers (1: the same shape).
#
# The scale makes the areas equal, s = √(A_w / A_r), and the move takes the
# reference's centroid onto the canvas's (whatever the turn: the centroid
# turns with the cover). The turn is the one, within TMAX either way, under
# which the two covers overlap most: what is left over is the proportions'
# error. Searched: every TSTEP from 0 outwards (a tie keeps the smaller
# turn), then by golden section within TSTEP of the best; a turn pays a
# little (TFEE of the area a radian), so where turning changes nothing (a
# disc) none is made.
type Fit is Data:
  Fit{+ax: F32, +ay: F32, +bx: F32, +by: F32, +o: F32}

def fit.s(+f: Fit) -> F32:
  match f:
    case Fit{ax, ay, bx, by, o}:
      F32.hypot(ax, ay)

# the turn, in degrees
def fit.deg(+f: Fit) -> F32:
  match f:
    case Fit{ax, ay, bx, by, o}:
      F32.div(F32.mul(F32.atan2(ay, ax), 180.0), F32.pi())

def fit.o(+f: Fit) -> F32:
  match f:
    case Fit{ax, ay, bx, by, o}:
      o

# a point of the reference, where the fit puts it on the canvas
def q.fit(+f: Fit, +q: Q) -> Q:
  match f q:
    case Fit{+ax, +ay, +bx, +by, o} Q{+x, +y}:
      Q{F32.add(F32.sub(F32.mul(ax, x), F32.mul(ay, y)), bx), F32.add(F32.add(F32.mul(ay, x), F32.mul(ax, y)), by)}

def qs.fit(+f: Fit, ps: List<&2, P>) -> List<&2, Q>:
  match ps:
    case Nil{}:
      Nil{}
    case Con{+p, t}:
      q.fit(f, q.of(p)) <> qs.fit(f, t)

def edge.q(+a: Q, +b: Q) -> E:
  match a b:
    case Q{x, y} Q{u, v}:
      E{x, y, u, v}

def edges.q.go(qs: List<&2, Q>, +first: Q, +prev: Q, acc: List<&2, E>) -> List<&2, E>:
  match qs:
    case Nil{}:
      edge.q(prev, first) <> acc
    case Con{+q, t}:
      edges.q.go(t, first, q, edge.q(prev, q) <> acc)

def edges.q(qs: List<&2, Q>) -> List<&2, E>:
  match qs:
    case Nil{}:
      Nil{}
    case Con{+q, t}:
      edges.q.go(t, q, q, Nil{})

def dense.q.go(qs: List<&2, Q>, +prev: Q, +h: F32, acc: List<&2, Q>) -> List<&2, Q>:
  match qs:
    case Nil{}:
      prev <> acc
    case Con{+q, t}:
      dense.q.go(t, q, h, fill.seg(prev, q, h, acc))

def dense.q(qs: List<&2, Q>, +h: F32) -> List<&2, Q>:
  match qs:
    case Nil{}:
      Nil{}
    case Con{+q, t}:
      dense.q.go(t, q, h, Nil{})

# the reference's operations, put on the canvas by the fit (a brush's
# radius scaled with it)
def pre.fit.r(+f: Fit, add: Bool, +r: F32, ps: List<&2, P>) -> Pre:
  PBrush{add, r, dense.q(qs.fit(f, ps), F32.max(F32.mul(0.5, r), 0.5))}

def pre.fit(+f: Fit, o: Op) -> Pre:
  match o:
    case Loop{ps}:
      PLoop{edges.q(qs.fit(f, ps))}
    case Brush{add, +r, ps}:
      pre.fit.r(f, add, F32.mul(fit.s(f), U32.to_f32(r)), ps)

def pres.fit(+f: Fit, os: List<&2, Op>) -> List<&2, Pre>:
  match os:
    case Nil{}:
      Nil{}
    case Con{o, t}:
      pre.fit(f, o) <> pres.fit(f, t)

# a row's length, and what two rows share: xs less what of it is not in ys
def len.go(sp: List<&2, I>, +acc: F32) -> F32:
  match sp:
    case Nil{}:
      acc
    case Con{I{+a, +b}, t}:
      len.go(t, F32.add(acc, F32.sub(b, a)))

def shared(+xs: List<&2, I>, +ys: List<&2, I>) -> F32:
  F32.sub(len.go(xs, 0.0), len.go(diff(xs, ys), 0.0))

# the area the canvas's rows share with the fitted reference's cover (an
# empty canvas row shares nothing: the reference's is not drawn)
def ov.row(+sw: List<&2, I>, +pr: List<&2, Pre>, +y: F32) -> F32:
  match sw:
    case Nil{}:
      0.0
    case Con{+i, t}:
      shared(Con{i, t}, row.ops(pr, y, Nil{}))

def ov.go(rs: List<&2, List<&2, I>>, +pr: List<&2, Pre>, +y0: F32, +dy: F32, +k: F32, +acc: F32) -> F32:
  match rs:
    case Nil{}:
      F32.mul(acc, dy)
    case Con{+sw, t}:
      ov.go(t, pr, y0, dy, F32.add(k, 1.0), F32.add(acc, ov.row(sw, pr, F32.add(y0, F32.mul(F32.add(k, 0.5), dy)))))

def ov(+w: Rows, +pr: List<&2, Pre>) -> F32:
  match w:
    case Rows{+y0, +dy, +rs}:
      ov.go(rs, pr, y0, dy, 0.0, 0.0)

# what the search needs: the scale, the reference's centroid (rx, ry) and
# the canvas's (wx, wy), the reference's cover (its operations), the
# canvas's rows and area
type Ctx is Data:
  Ctx{+s: F32, +rx: F32, +ry: F32, +wx: F32, +wy: F32, +ro: List<&2, Op>, +w: Rows, +aw: F32}

def ctx.ro(+c: Ctx) -> List<&2, Op>:
  match c:
    case Ctx{s, rx, ry, wx, wy, ro, w, aw}:
      ro

def ctx.w(+c: Ctx) -> Rows:
  match c:
    case Ctx{s, rx, ry, wx, wy, ro, w, aw}:
      w

def ctx.aw(+c: Ctx) -> F32:
  match c:
    case Ctx{s, rx, ry, wx, wy, ro, w, aw}:
      aw

# a = (ax, ay); b takes the reference's centroid onto the canvas's
def fit.with(+ax: F32, +ay: F32, +rx: F32, +ry: F32, +wx: F32, +wy: F32) -> Fit:
  Fit{ax, ay, F32.sub(wx, F32.sub(F32.mul(ax, rx), F32.mul(ay, ry))), F32.sub(wy, F32.add(F32.mul(ay, rx), F32.mul(ax, ry))), 0.0}

# the fit that turns by t (radians)
def fit.at(+c: Ctx, +t: F32) -> Fit:
  match c:
    case Ctx{+s, +rx, +ry, +wx, +wy, ro, w, aw}:
      fit.with(F32.mul(s, F32.cos(t)), F32.mul(s, F32.sin(t)), rx, ry, wx, wy)

# the area shared under the turn t
def ov.at(+c: Ctx, +t: F32) -> F32:
  ov(ctx.w(c), pres.fit(fit.at(c, t), ctx.ro(c)))

def TMAX() -> F32:
  0.2617994

def TSTEP() -> F32:
  0.08726646

def TFEE() -> F32:
  0.0005

# what the search makes most: the share, less the fee
def score(+c: Ctx, +t: F32) -> F32:
  F32.sub(F32.div(ov.at(c, t), F32.max(ctx.aw(c), 1.0)), F32.mul(TFEE(), F32.abs(t)))

# every TSTEP: 0, then ±TSTEP, ±2·TSTEP, … (n pairs); the best turn and
# its score so far
type TV is Data:
  TV{+t: F32, +v: F32}

def scan.pick(+t: F32, +v: F32, +b: TV) -> TV:
  match b:
    case TV{+bt, +bv}:
      Bool.pick(TV, F32.is_gt(v, bv), TV{t, v}, TV{bt, bv})

def tv.t(+b: TV) -> F32:
  match b:
    case TV{t, v}:
      t

def scan.side(+c: Ctx, +t: F32, +b: TV) -> TV:
  scan.pick(t, score(c, t), b)

def scan.go(n: Nat, +c: Ctx, +k: F32, +b: TV) -> TV:
  match n:
    case 0n:
      b
    case 1n+j:
      scan.go(j, c, F32.add(k, 1.0), scan.side(c, F32.mul(F32.sub(0.0, k), TSTEP()), scan.side(c, F32.mul(k, TSTEP()), b)))

def scan(+c: Ctx) -> TV:
  scan.go(3n, c, 1.0, TV{0.0, score(c, 0.0)})

# golden section: the most on [a, b], with c < d inside it (c = b − φ(b −
# a), d = a + φ(b − a)) and their scores fc, fd; n steps, each keeping φ of
# the interval: if fc ≥ fd the most is in [a, d] (the old c is the new d),
# else in [c, b] (the old d is the new c); one new score a step
def PHI() -> F32:
  0.618034

def gold(n: Nat, +x: Ctx, +a: F32, +b: F32, +c: F32, +d: F32, +fc: F32, +fd: F32) -> F32:
  match n:
    case 0n:
      Bool.pick(F32, F32.is_ge(fc, fd), c, d)
    case 1n+k:
      +l = F32.is_ge(fc, fd)
      +na = Bool.pick(F32, l, a, c)
      +nb = Bool.pick(F32, l, d, b)
      +nc = Bool.pick(F32, l, F32.sub(d, F32.mul(PHI(), F32.sub(d, a))), d)
      +nd = Bool.pick(F32, l, c, F32.add(c, F32.mul(PHI(), F32.sub(b, c))))
      +fp = score(x, Bool.pick(F32, l, nc, nd))
      gold(k, x, na, nb, nc, nd, Bool.pick(F32, l, fp, fd), Bool.pick(F32, l, fc, fp))

def gold.cd(+x: Ctx, +a: F32, +b: F32, +c: F32, +d: F32) -> F32:
  gold(14n, x, a, b, c, d, score(x, c), score(x, d))

def gold.on(+x: Ctx, +a: F32, +b: F32) -> F32:
  gold.cd(x, a, b, F32.sub(b, F32.mul(PHI(), F32.sub(b, a))), F32.add(a, F32.mul(PHI(), F32.sub(b, a))))

# the golden section's turn, unless the scan's best (0 among them) does at
# least as well
def turn.near(+x: Ctx, +t: F32) -> F32:
  gold.on(x, F32.max(F32.sub(t, TSTEP()), F32.sub(0.0, TMAX())), F32.min(F32.add(t, TSTEP()), TMAX()))

def turn.keep(+x: Ctx, +b: TV, +g: F32) -> F32:
  match b:
    case TV{+t, +v}:
      Bool.pick(F32, F32.is_gt(score(x, g), v), g, t)

def turn.from(+x: Ctx, +b: TV) -> F32:
  turn.keep(x, b, turn.near(x, tv.t(b)))

def turn(+x: Ctx) -> F32:
  turn.from(x, scan(x))

# the fit, then moved by hand: z ↦ c + q·(z − c) + t, q = k·(cos r, sin r)
# (scaled by k and turned by r about c, then moved by t); its share kept
def fit.moved(+f: Fit, +k: F32, +r: F32, +cx: F32, +cy: F32, +tx: F32, +ty: F32) -> Fit:
  match f:
    case Fit{+ax, +ay, +bx, +by, o}:
      +qx = F32.mul(k, F32.cos(r))
      +qy = F32.mul(k, F32.sin(r))
      Fit{F32.sub(F32.mul(qx, ax), F32.mul(qy, ay)), F32.add(F32.mul(qy, ax), F32.mul(qx, ay)), F32.add(F32.add(cx, F32.sub(F32.mul(qx, F32.sub(bx, cx)), F32.mul(qy, F32.sub(by, cy)))), tx), F32.add(F32.add(cy, F32.add(F32.mul(qy, F32.sub(bx, cx)), F32.mul(qx, F32.sub(by, cy)))), ty), o}

# the fit the other way, z ↦ (z − b) / a: where the fit puts a point of
# the reference on the canvas, this puts that point of the canvas back on
# the reference (Geom.bend's sim.inv, in F32; LAWS.bend's inv_after,
# inv_before). A fit's scale is never 0 (the covers have area); its share
# kept
def fit.inv(+f: Fit) -> Fit:
  match f:
    case Fit{+ax, +ay, +bx, +by, o}:
      +n = F32.max(F32.add(F32.mul(ax, ax), F32.mul(ay, ay)), 0.000000000001)
      +ix = F32.div(ax, n)
      +iy = F32.sub(0.0, F32.div(ay, n))
      Fit{ix, iy, F32.sub(F32.mul(iy, by), F32.mul(ix, bx)), F32.sub(0.0, F32.add(F32.mul(iy, bx), F32.mul(ix, by))), o}

# the fit under the turn t, with its share
def fit.share(+f: Fit, +o: F32) -> Fit:
  match f:
    case Fit{ax, ay, bx, by, z}:
      Fit{ax, ay, bx, by, o}

def fit.done(+x: Ctx, +t: F32) -> Fit:
  fit.share(fit.at(x, t), F32.div(ov.at(x, t), F32.max(ctx.aw(x), 1.0)))

def ctx.of(+ro: List<&2, Op>, +r: Cov, +w: Cov, +rw: Rows) -> Ctx:
  match r w:
    case Cov{+ra, +rx, +ry} Cov{+wa, +wx, +wy}:
      Ctx{F32.sqrt(F32.div(wa, ra)), rx, ry, wx, wy, ro, rw, wa}

def fit.best(+x: Ctx) -> Fit:
  fit.done(x, turn(x))

def fit.pick(+ro: List<&2, Op>, +r: Cov, +w: Cov, +rw: Rows, none: Bool) -> Maybe<&2, Fit>:
  match none:
    case True{}:
      None{}
    case False{}:
      Some{fit.best(ctx.of(ro, r, w, rw))}

# (an area under a pixel is no cover)
def fit.covs(+ro: List<&2, Op>, +r: Cov, +w: Cov, +rw: Rows) -> Maybe<&2, Fit>:
  fit.pick(ro, r, w, rw, Bool.or(F32.is_lt(cov.area(r), 1.0), F32.is_lt(cov.area(w), 1.0)))

def fit.rows(+ro: List<&2, Op>, +rw: Rows) -> Maybe<&2, Fit>:
  fit.covs(ro, cover(ro), cov.rows(rw), rw)

def fit(+r: List<&2, Op>, +w: List<&2, Op>) -> Maybe<&2, Fit>:
  fit.rows(r, rows(w))

# the fit without the turn (scaled and moved only), and its share
def fit.plain.pick(+ro: List<&2, Op>, +r: Cov, +w: Cov, +rw: Rows, none: Bool) -> Maybe<&2, Fit>:
  match none:
    case True{}:
      None{}
    case False{}:
      Some{fit.done(ctx.of(ro, r, w, rw), 0.0)}

def fit.plain.covs(+ro: List<&2, Op>, +r: Cov, +w: Cov, +rw: Rows) -> Maybe<&2, Fit>:
  fit.plain.pick(ro, r, w, rw, Bool.or(F32.is_lt(cov.area(r), 1.0), F32.is_lt(cov.area(w), 1.0)))

def fit.plain.rows(+ro: List<&2, Op>, +rw: Rows) -> Maybe<&2, Fit>:
  fit.plain.covs(ro, cover(ro), cov.rows(rw), rw)

def fit.plain(+r: List<&2, Op>, +w: List<&2, Op>) -> Maybe<&2, Fit>:
  fit.plain.rows(r, rows(w))

# SVG path data: "M x y L x y … Z" per loop (closed), or open while it is
# drawn; a stroke's starts with a step of length 0 (its first disc shows,
# with round caps, even if it is the only one)
def pt(+p: P) -> String:
  match p:
    case P{x, y}:
      U32.show(x) ++ " " ++ U32.show(y)

def path.rest(ps: List<&2, P>) -> String:
  match ps:
    case Nil{}:
      ""
    case Con{+p, t}:
      " L" ++ pt(p) ++ path.rest(t)

def path.open(ps: List<&2, P>) -> String:
  match ps:
    case Nil{}:
      ""
    case Con{+p, t}:
      "M" ++ pt(p) ++ path.rest(t)

def path.dot(ps: List<&2, P>) -> String:
  match ps:
    case Nil{}:
      ""
    case Con{+p, t}:
      "M" ++ pt(p) ++ " L" ++ pt(p) ++ path.rest(t)

def path(ps: List<&2, P>) -> String:
  match ps:
    case Nil{}:
      ""
    case Con{+p, t}:
      "M" ++ pt(p) ++ path.rest(t) ++ " Z"

def paths(bs: List<&2, List<&2, P>>) -> String:
  match bs:
    case Nil{}:
      ""
    case Con{ps, t}:
      path(ps) ++ " " ++ paths(t)

# Snapping
# --------
#
# A loop drawn by hand runs near the subject's edge, not on it. snap moves it
# there:
#
#   1 the loop is resampled evenly by arc length (a point every 1/160 of the
#     picture's longer side, 24 to 300 points), and each point gets its
#     normal (across the loop, from its neighbours)
#   2 along each normal the picture is read at 2K+3 places, H apart (H: 1/320
#     of the longer side; K = 12, so up to about 4% of the picture either
#     way): the page reads them (web/encaje.js, "samples": each a colour, 6
#     bits a channel, as three characters '0'..'o', from a copy of the
#     picture at most 640 pixels long, so smoothed)
#   3 the edge at offset j: the colour's change across it, |c(j+1) − c(j−1)|
#     summed over the three channels, over its mean on the whole loop
#   4 one offset per point, chosen together (dynamic programming round the
#     loop, twice round so that it closes): the most edge in all, less LAM
#     for each step between neighbours' offsets (at most 2), less MU for
#     each step away from the line as drawn (where no edge is clear the line
#     stays where the hand put it)
#   5 the points moved, then smoothed (¼, ½, ¼ with their neighbours)

def SK() -> Nat:
  12n

def LAM() -> F32:
  0.35

def MU() -> F32:
  0.04

def NEG() -> F32:
  F32.sub(0.0, 1000000000.0)

# a point of the resampled loop and its normal
type Nrm is Data:
  Nrm{+p: Q, +n: Q}

def ring.qs(ps: List<&2, P>, acc: List<&2, Q>) -> List<&2, Q>:
  match ps:
    case Nil{}:
      List.reverse(&2, Q, acc)
    case Con{+p, t}:
      ring.qs(t, q.of(p) <> acc)

def ring.len.go(qs: List<&2, Q>, +prev: Q, +first: Q, +acc: F32) -> F32:
  match qs:
    case Nil{}:
      F32.add(acc, q.dist(prev, first))
    case Con{+b, t}:
      ring.len.go(t, b, first, F32.add(acc, q.dist(prev, b)))

def ring.len(qs: List<&2, Q>) -> F32:
  match qs:
    case Nil{}:
      0.0
    case Con{+a, t}:
      ring.len.go(t, a, a, 0.0)

# walking the loop from a: need, how far to the next point; n points to go.
# Where the next point falls on a to b it is put down (and the walk goes on
# from it, b still ahead); else the walk moves on to b
def rs.go(fuel: Nat, n: Nat, +a: Q, +ps: List<&2, Q>, +need: F32, +h: F32, +acc: List<&2, Q>) -> List<&2, Q>:
  match fuel n ps:
    case 0n _ _:
      List.reverse(&2, Q, acc)
    case _ 0n _:
      List.reverse(&2, Q, acc)
    case _ _ Nil{}:
      List.reverse(&2, Q, acc)
    case 1n+f 1n+m Con{+b, +t}:
      rs.go(f,
        Nat.add(m, Bool.pick(Nat, F32.is_le(need, q.dist(a, b)), 0n, 1n)),
        Bool.pick(Q, F32.is_le(need, q.dist(a, b)), q.lerp(a, b, F32.div(need, F32.max(q.dist(a, b), 0.000001))), b),
        Bool.pick(List<&2, Q>, F32.is_le(need, q.dist(a, b)), Con{b, t}, t),
        Bool.pick(F32, F32.is_le(need, q.dist(a, b)), h, F32.sub(need, q.dist(a, b))),
        h,
        Bool.pick(List<&2, Q>, F32.is_le(need, q.dist(a, b)), q.lerp(a, b, F32.div(need, F32.max(q.dist(a, b), 0.000001))) <> acc, acc))

def ring.resample.go(qs: List<&2, Q>, n: Nat, +h: F32, fuel: Nat) -> List<&2, Q>:
  match qs:
    case Nil{}:
      Nil{}
    case Con{+a, t}:
      rs.go(fuel, n, a, List.append(&2, Q, t, [a]), 0.0, h, Nil{})

def ring.resample(+qs: List<&2, Q>, +n: Nat) -> List<&2, Q>:
  ring.resample.go(qs, n, F32.div(ring.len(qs), F32.from_nat(n)), Nat.add(Nat.add(Nat.add(List.length(&2, Q, qs), n), n), 4n))

# the loop turned by one: each point's next, and each point's previous
def rot.next(qs: List<&2, Q>) -> List<&2, Q>:
  match qs:
    case Nil{}:
      Nil{}
    case Con{+a, t}:
      List.append(&2, Q, t, [a])

def rot.prev(qs: List<&2, Q>) -> List<&2, Q>:
  List.reverse(&2, Q, rot.next(List.reverse(&2, Q, qs)))

def nrms(ps: List<&2, Q>, as: List<&2, Q>, bs: List<&2, Q>, acc: List<&2, Nrm>) -> List<&2, Nrm>:
  match ps as bs:
    case Con{+p, pt} Con{+a, at} Con{+b, bt}:
      nrms(pt, at, bt, Nrm{p, q.unit(q.perp(q.sub(b, a)))} <> acc)
    case _ _ _:
      List.reverse(&2, Nrm, acc)

# a plan: the points and normals, H, and the picture's size
type Plan is Data:
  Plan{+ns: List<&2, Nrm>, +h: F32, +w: U32, +ht: U32}

def plan.of(+qs: List<&2, Q>, +h: F32, +w: U32, +ht: U32) -> Plan:
  Plan{nrms(qs, rot.prev(qs), rot.next(qs), Nil{}), h, w, ht}

def plan.n(+len: F32, +big: F32) -> Nat:
  U32.to_nat(U32.clamp(F32.to_u32(F32.div(F32.mul(len, 160.0), F32.max(big, 1.0))), 24, 300))

def plan.go(+qs: List<&2, Q>, +big: F32, +w: U32, +ht: U32) -> Plan:
  plan.of(ring.resample(qs, plan.n(ring.len(qs), big)), F32.div(big, 320.0), w, ht)

def plan(ps: List<&2, P>, +w: U32, +ht: U32) -> Plan:
  plan.go(ring.qs(ps, Nil{}), U32.to_f32(U32.max(w, ht)), w, ht)

def plan.count(+pl: Plan) -> Nat:
  match pl:
    case Plan{ns, h, w, ht}:
      List.length(&2, Nrm, ns)

def coord(+v: F32, +lim: U32) -> String:
  U32.show(U32.min(F32.to_u32(F32.round(F32.max(v, 0.0))), U32.sub(lim, 1)))

def ask.at(+nr: Nrm, +off: F32, +w: U32, +ht: U32) -> String:
  match nr:
    case Nrm{Q{px, py}, Q{nx, ny}}:
      coord(F32.add(px, F32.mul(off, nx)), w) ++ " " ++ coord(F32.add(py, F32.mul(off, ny)), ht) ++ " "

# the places along one normal, nearest the loop's start first: 2K+3 of them,
# "x y " each, put before acc (last first, so acc grows at its front)
def ask.one(j: Nat, +k: F32, +nr: Nrm, +h: F32, +w: U32, +ht: U32, acc: String) -> String:
  match j:
    case 0n:
      acc
    case 1n+i:
      ask.one(i, F32.sub(k, 1.0), nr, h, w, ht, ask.at(nr, F32.mul(h, F32.sub(k, F32.from_nat(Nat.add(SK(), 1n)))), w, ht) ++ acc)

def ask.go(ns: List<&2, Nrm>, +h: F32, +w: U32, +ht: U32, acc: String) -> String:
  match ns:
    case Nil{}:
      acc
    case Con{+nr, t}:
      ask.go(t, h, w, ht, ask.one(Nat.add(Nat.add(SK(), SK()), 3n), F32.from_nat(Nat.add(Nat.add(SK(), SK()), 2n)), nr, h, w, ht, acc))

# what to read: every place, as "x y x y …" (the picture's own pixels)
def snap.ask(+pl: Plan) -> String:
  match pl:
    case Plan{ns, +h, +w, +ht}:
      ask.go(List.reverse(&2, Nrm, ns), h, w, ht, "")

# what the page read: a colour (three channels, 0..63) a place
type C3 is Data:
  C3{+r: F32, +g: F32, +b: F32}

def ch(+c: U32) -> F32:
  U32.to_f32(U32.sub(c, 48))

def rd.go(s: String, acc: List<&2, C3>) -> List<&2, C3>:
  match s:
    case SCon{Chr{+a}, SCon{Chr{+b}, SCon{Chr{+c}, t}}}:
      rd.go(t, C3{ch(a), ch(b), ch(c)} <> acc)
    case _:
      List.reverse(&2, C3, acc)

def c3.d(+u: C3, +v: C3) -> F32:
  match u v:
    case C3{a, b, c} C3{x, y, z}:
      F32.add(F32.add(F32.abs(F32.sub(a, x)), F32.abs(F32.sub(b, y))), F32.abs(F32.sub(c, z)))

# along one normal: the change across each of its 2K+1 inner places
def grad.go(xs: List<&2, C3>, +a: C3, +b: C3, acc: List<&2, F32>) -> List<&2, F32>:
  match xs:
    case Nil{}:
      List.reverse(&2, F32, acc)
    case Con{+c, t}:
      grad.go(t, b, c, c3.d(a, c) <> acc)

def grad(xs: List<&2, C3>) -> List<&2, F32>:
  match xs:
    case Con{+a, Con{+b, t}}:
      grad.go(t, a, b, Nil{})
    case _:
      Nil{}

def grads(fuel: Nat, +xs: List<&2, C3>, +m: Nat, acc: List<&2, List<&2, F32>>) -> List<&2, List<&2, F32>>:
  match fuel:
    case 0n:
      List.reverse(&2, List<&2, F32>, acc)
    case 1n+f:
      grads(f, List.drop(&2, C3, xs, m), m, grad(List.take(&2, C3, xs, m)) <> acc)

def fs.sum(xs: List<&2, F32>, +acc: F32) -> F32:
  match xs:
    case Nil{}:
      acc
    case Con{+x, t}:
      fs.sum(t, F32.add(acc, x))

def gs.sum(gs: List<&2, List<&2, F32>>, +acc: F32) -> F32:
  match gs:
    case Nil{}:
      acc
    case Con{g, t}:
      gs.sum(t, fs.sum(g, acc))

# a point's score at each offset: its edge over the mean, less MU a step
# from the line
def unary.go(g: List<&2, F32>, +mean: F32, +j: F32, acc: List<&2, F32>) -> List<&2, F32>:
  match g:
    case Nil{}:
      List.reverse(&2, F32, acc)
    case Con{+x, t}:
      unary.go(t, mean, F32.add(j, 1.0), F32.sub(F32.div(x, mean), F32.mul(MU(), F32.abs(F32.sub(j, F32.from_nat(SK()))))) <> acc)

def unaries(gs: List<&2, List<&2, F32>>, +mean: F32, acc: List<&2, List<&2, F32>>) -> List<&2, List<&2, F32>>:
  match gs:
    case Nil{}:
      List.reverse(&2, List<&2, F32>, acc)
    case Con{g, t}:
      unaries(t, mean, unary.go(g, mean, 0.0, Nil{}) <> acc)

# the lists' elementwise sum, and their elementwise most
def v.add(xs: List<&2, F32>, ys: List<&2, F32>) -> List<&2, F32>:
  match xs ys:
    case Con{+x, xt} Con{+y, yt}:
      F32.add(x, y) <> v.add(xt, yt)
    case _ _:
      Nil{}

def v.max(xs: List<&2, F32>, ys: List<&2, F32>) -> List<&2, F32>:
  match xs ys:
    case Con{+x, xt} Con{+y, yt}:
      F32.max(x, y) <> v.max(xt, yt)
    case _ _:
      Nil{}

def v.minus(xs: List<&2, F32>, +c: F32) -> List<&2, F32>:
  match xs:
    case Nil{}:
      Nil{}
    case Con{+x, t}:
      F32.sub(x, c) <> v.minus(t, c)

def v.top(xs: List<&2, F32>, +acc: F32) -> F32:
  match xs:
    case Nil{}:
      acc
    case Con{+x, t}:
      v.top(t, F32.max(acc, x))

# xs moved by one place: each place gets its left neighbour's (right: its
# right one's); nothing beyond the ends
def v.right(+xs: List<&2, F32>) -> List<&2, F32>:
  NEG() <> List.reverse(&2, F32, List.drop(&2, F32, List.reverse(&2, F32, xs), 1n))

def v.left(+xs: List<&2, F32>) -> List<&2, F32>:
  List.append(&2, F32, List.drop(&2, F32, xs, 1n), [NEG()])

# the best of the previous point's scores reachable from each offset (a
# step of at most 2, LAM a step)
def reach(+v: List<&2, F32>) -> List<&2, F32>:
  v.max(v.max(v, v.max(v.minus(v.right(v), LAM()), v.minus(v.left(v), LAM()))), v.max(v.minus(v.right(v.right(v)), F32.mul(2.0, LAM())), v.minus(v.left(v.left(v)), F32.mul(2.0, LAM()))))

# once round: the scores at the last point
def dp.once(us: List<&2, List<&2, F32>>, +v: List<&2, F32>) -> List<&2, F32>:
  match us:
    case Nil{}:
      v
    case Con{u, t}:
      dp.once(t, v.add(u, reach(v)))

# again round, keeping every point's scores (last first)
def dp.keep(us: List<&2, List<&2, F32>>, +v: List<&2, F32>, acc: List<&2, List<&2, F32>>) -> List<&2, List<&2, F32>>:
  match us:
    case Nil{}:
      acc
    case Con{+u, t}:
      dp.keep(t, v.add(u, reach(v)), v.add(u, reach(v)) <> acc)

# the best offset: index and score
type BI is Data:
  BI{+v: F32, +i: Nat}

def bi.pick(better: Bool, +v: F32, +i: Nat, +b: BI) -> BI:
  match better:
    case True{}:
      BI{v, i}
    case False{}:
      b

def bi.i(+b: BI) -> Nat:
  match b:
    case BI{v, i}:
      i

def bi.v(+b: BI) -> F32:
  match b:
    case BI{v, i}:
      v

def argmax.go(xs: List<&2, F32>, +i: Nat, +b: BI) -> BI:
  match xs:
    case Nil{}:
      b
    case Con{+x, t}:
      argmax.go(t, Nat.add(i, 1n), bi.pick(F32.is_gt(x, bi.v(b)), x, i, b))

def argmax(xs: List<&2, F32>) -> Nat:
  bi.i(argmax.go(xs, 0n, BI{NEG(), 0n}))

def cand(m: Maybe<&2, F32>, +i: Nat, +pen: F32, +b: BI) -> BI:
  match m:
    case None{}:
      b
    case Some{+x}:
      bi.pick(F32.is_gt(F32.sub(x, pen), bi.v(b)), F32.sub(x, pen), i, b)

# the offset at a point, given the next point's (j): its best within 2
def back.pick(+v: List<&2, F32>, +j: Nat) -> Nat:
  bi.i(cand(List.get(&2, F32, v, Nat.add(j, 2n)), Nat.add(j, 2n), F32.mul(2.0, LAM()),
       cand(List.get(&2, F32, v, Nat.add(j, 1n)), Nat.add(j, 1n), LAM(),
       cand(List.get(&2, F32, v, Nat.sub(j, 2n)), Nat.sub(j, 2n), F32.mul(2.0, LAM()),
       cand(List.get(&2, F32, v, Nat.sub(j, 1n)), Nat.sub(j, 1n), LAM(),
       cand(List.get(&2, F32, v, j), j, 0.0, BI{NEG(), j}))))))

# the scores, last point first: each point's offset (first point first)
def back.go(vs: List<&2, List<&2, F32>>, +j: Nat, acc: List<&2, Nat>) -> List<&2, Nat>:
  match vs:
    case Nil{}:
      acc
    case Con{+v, t}:
      back.go(t, back.pick(v, j), back.pick(v, j) <> acc)

def back(vs: List<&2, List<&2, F32>>) -> List<&2, Nat>:
  match vs:
    case Nil{}:
      Nil{}
    case Con{+v, t}:
      back.go(t, argmax(v), [argmax(v)])

def offsets.of(+us: List<&2, List<&2, F32>>, +v: List<&2, F32>) -> List<&2, Nat>:
  back(dp.keep(us, v.minus(v, v.top(v, NEG())), Nil{}))

def zeros(n: Nat) -> List<&2, F32>:
  match n:
    case 0n:
      Nil{}
    case 1n+k:
      0.0 <> zeros(k)

def offsets(+us: List<&2, List<&2, F32>>) -> List<&2, Nat>:
  offsets.of(us, dp.once(us, zeros(Nat.add(Nat.add(SK(), SK()), 1n))))

def moved(ns: List<&2, Nrm>, js: List<&2, Nat>, +h: F32, acc: List<&2, Q>) -> List<&2, Q>:
  match ns js:
    case Con{Nrm{+p, +n}, nt} Con{+j, jt}:
      moved(nt, jt, h, q.add(p, q.scale(F32.mul(h, F32.sub(F32.from_nat(j), F32.from_nat(SK()))), n)) <> acc)
    case _ _:
      List.reverse(&2, Q, acc)

def smooth.go(ps: List<&2, Q>, as: List<&2, Q>, bs: List<&2, Q>, acc: List<&2, Q>) -> List<&2, Q>:
  match ps as bs:
    case Con{+p, pt} Con{+a, at} Con{+b, bt}:
      smooth.go(pt, at, bt, q.scale(0.25, q.add(q.add(a, b), q.scale(2.0, p))) <> acc)
    case _ _ _:
      List.reverse(&2, Q, acc)

def smooth(+qs: List<&2, Q>) -> List<&2, Q>:
  smooth.go(qs, rot.prev(qs), rot.next(qs), Nil{})

def to.p(qs: List<&2, Q>, +w: U32, +ht: U32, acc: List<&2, P>) -> List<&2, P>:
  match qs:
    case Nil{}:
      List.reverse(&2, P, acc)
    case Con{Q{+x, +y}, t}:
      to.p(t, w, ht, P{U32.min(F32.to_u32(F32.round(F32.max(x, 0.0))), U32.sub(w, 1)), U32.min(F32.to_u32(F32.round(F32.max(y, 0.0))), U32.sub(ht, 1))} <> acc)

def snap.with(+pl: Plan, +gs: List<&2, List<&2, F32>>) -> List<&2, P>:
  match pl:
    case Plan{+ns, +h, +w, +ht}:
      to.p(smooth(moved(ns, offsets(unaries(gs, F32.max(F32.div(gs.sum(gs, 0.0), F32.from_nat(Nat.mul(List.length(&2, Nrm, ns), Nat.add(Nat.add(SK(), SK()), 1n)))), 0.5), Nil{})), h, Nil{})), w, ht, Nil{})

def snap.if(ok: Bool, +pl: Plan, +cs: List<&2, C3>) -> Maybe<&2, List<&2, P>>:
  match ok:
    case False{}:
      None{}
    case True{}:
      Some{snap.with(pl, grads(plan.count(pl), cs, Nat.add(Nat.add(SK(), SK()), 3n), Nil{}))}

def snap.cs(+pl: Plan, +cs: List<&2, C3>) -> Maybe<&2, List<&2, P>>:
  snap.if(Bool.and(Nat.is_ge(plan.count(pl), 3n), Nat.is_eq(List.length(&2, C3, cs), Nat.mul(plan.count(pl), Nat.add(Nat.add(SK(), SK()), 3n)))), pl, cs)

# the loop on the edges, from what the page read (none if it does not fit
# the plan: a reply for another loop, or none)
def snap.done(+pl: Plan, s: String) -> Maybe<&2, List<&2, P>>:
  snap.cs(pl, rd.go(s, Nil{}))
