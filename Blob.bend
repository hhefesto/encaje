import Base

# Covers: the subject outlined by hand, on each picture, with one or more
# blobs (closed outlines). Blobs may overlap: the cover is their union (an arm
# drawn on its own over the whole figure's outline adds only what sticks
# out). A blob is its points in the picture's own pixels, in the order drawn
# (either way round); the last joins the first. A blob that crosses itself
# covers what it goes round an odd number of times.
#
# fit: the reference's cover onto the canvas's, scaled and moved (no turn):
# the scale makes the two areas equal, s = √(A_w / A_r), and the move takes
# the reference's centroid to the canvas's, b = c_w − s·c_r.
#
# The area and centroid of a union are measured on ROWS scanlines across the
# cover's height (at each row's middle): per blob, the row's crossings,
# paired, are the spans inside it; the spans of all blobs, sorted, merged, are
# the union's. In F32: on a polygon the midpoint rule is exact for each
# straight piece between vertices' rows, and off by under a row's height at
# the rows that hold vertices.

type P is Data:
  P{+x: U32, +y: U32}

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

def blobs.edges(bs: List<&2, List<&2, P>>) -> List<&2, List<&2, E>>:
  match bs:
    case Nil{}:
      Nil{}
    case Con{ps, t}:
      edges(ps) <> blobs.edges(t)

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

def row.spans(+bs: List<&2, List<&2, E>>, +y: F32, acc: List<&2, I>) -> List<&2, I>:
  match bs:
    case Nil{}:
      acc
    case Con{+es, t}:
      row.spans(t, y, spans(List.sort(~F32, ~x.le, crosses(es, y, Nil{})), acc))

# the running sums, per unit of row height: Σ length, Σ ∫x dx, Σ y·length
type M is Data:
  M{+m: F32, +mx: F32, +my: F32}

def m.put(+acc: M, +a: F32, +b: F32, +y: F32) -> M:
  match acc:
    case M{m, mx, my}:
      M{F32.add(m, F32.sub(b, a)), F32.add(mx, F32.mul(0.5, F32.sub(F32.mul(b, b), F32.mul(a, a)))), F32.add(my, F32.mul(y, F32.sub(b, a)))}

# sorted spans merged (the open one is [ca, cb]); each merged span counted once
def merge.go(sp: List<&2, I>, +ca: F32, +cb: F32, +y: F32, +acc: M) -> M:
  match sp:
    case Nil{}:
      m.put(acc, ca, cb, y)
    case Con{I{+a, +b}, t}:
      merge.go(t, Bool.pick(F32, F32.is_gt(a, cb), a, ca), Bool.pick(F32, F32.is_gt(a, cb), b, F32.max(cb, b)), y, Bool.pick(M, F32.is_gt(a, cb), m.put(acc, ca, cb, y), acc))

def merge(sp: List<&2, I>, +y: F32, +acc: M) -> M:
  match sp:
    case Nil{}:
      acc
    case Con{I{a, b}, t}:
      merge.go(t, a, b, y, acc)

def row(+bs: List<&2, List<&2, E>>, +y: F32, +acc: M) -> M:
  merge(List.sort(~I, ~i.le, row.spans(bs, y, Nil{})), y, acc)

def rows.go(n: Nat, +bs: List<&2, List<&2, E>>, +y0: F32, +dy: F32, +k: F32, +acc: M) -> M:
  match n:
    case 0n:
      acc
    case 1n+j:
      rows.go(j, bs, y0, dy, F32.add(k, 1.0), row(bs, F32.add(y0, F32.mul(F32.add(k, 0.5), dy)), acc))

# the cover's top and bottom rows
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

def span.blobs(bs: List<&2, List<&2, P>>, +acc: Span) -> Span:
  match bs:
    case Nil{}:
      acc
    case Con{ps, t}:
      span.blobs(t, span.pts(ps, acc))

# the scanlines
def ROWS() -> Nat:
  400n

# a cover's area (square pixels) and centroid; area 0: nothing covered
type Cov is Data:
  Cov{+area: F32, +cx: F32, +cy: F32}

def cov.of(+dy: F32, +acc: M) -> Cov:
  match acc:
    case M{+m, mx, my}:
      Cov{F32.mul(m, dy), F32.div(mx, F32.max(m, 0.000001)), F32.div(my, F32.max(m, 0.000001))}

def cover.span(+es: List<&2, List<&2, E>>, +s: Span) -> Cov:
  match s:
    case Span{+lo, +hi}:
      cov.of(F32.div(F32.sub(U32.to_f32(hi), U32.to_f32(lo)), F32.from_nat(ROWS())), rows.go(ROWS(), es, U32.to_f32(lo), F32.div(F32.sub(U32.to_f32(hi), U32.to_f32(lo)), F32.from_nat(ROWS())), 0.0, M{0.0, 0.0, 0.0}))

def cover(+bs: List<&2, List<&2, P>>) -> Cov:
  cover.span(blobs.edges(bs), span.blobs(bs, Span{4294967295, 0}))

def cov.area(+c: Cov) -> F32:
  match c:
    case Cov{a, x, y}:
      a

# the fit: canvas point = s·(reference point) + (bx, by)
type Fit is Data:
  Fit{+s: F32, +bx: F32, +by: F32}

def fit.by(+s: F32, +r: Cov, +w: Cov) -> Fit:
  match r w:
    case Cov{ra, rx, ry} Cov{wa, wx, wy}:
      Fit{s, F32.sub(wx, F32.mul(s, rx)), F32.sub(wy, F32.mul(s, ry))}

def fit.pick(+r: Cov, +w: Cov, none: Bool) -> Maybe<&2, Fit>:
  match none:
    case True{}:
      None{}
    case False{}:
      Some{fit.by(F32.sqrt(F32.div(cov.area(w), cov.area(r))), r, w)}

# (an area under a pixel is no cover)
def fit.covs(+r: Cov, +w: Cov) -> Maybe<&2, Fit>:
  fit.pick(r, w, Bool.or(F32.is_lt(cov.area(r), 1.0), F32.is_lt(cov.area(w), 1.0)))

def fit(+r: List<&2, List<&2, P>>, +w: List<&2, List<&2, P>>) -> Maybe<&2, Fit>:
  fit.covs(cover(r), cover(w))

# SVG path data: "M x y L x y … Z" per blob (closed), or open while it is
# drawn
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
