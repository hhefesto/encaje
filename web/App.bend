import Base
import ../bend-frp/Web.bend as W
import ../Blob.bend as B
import ../Flat.bend as F
import ../Lines.bend as L
import ../Default.bend as D

# encaje: the page. A bend-frp app: every state is a fold of the page's
# inputs, and the view a function of the state.
#
#   1 Reference   a photo of the model, or a picture chosen
#   2 Canvas      a photo of the painting, its four corners in it; the
#                 corners marked (dragged onto them), and the photo
#                 straightened through them (Flat.bend; the drawing again
#                 is the host's "warp"), so the canvas is a true rectangle
#                 however the photo was taken
#   3 Outline     on each picture, the subject covered: closed loops drawn
#                 with a finger (or the mouse), each moved onto the picture's
#                 edges near it as the finger lifts (Blob.bend's snap; it can
#                 be turned off); a brush then adds to the cover or takes
#                 from it. One loop round the whole subject will do; more
#                 loops add parts that stick out (an arm, a hand), and where
#                 they overlap they join. A phone shows one picture at a
#                 time: once the one shown has its outline and the other
#                 not, the bar's Next goes on to the other
#   4 Compare     the reference's cover, scaled to the canvas's area,
#                 centred on it and turned to where the two overlap most
#                 (Blob.bend's fit), and what it brings over the canvas: the
#                 reference's own lines inside its cover (Lines.bend: the
#                 result, the default), the reference itself cut to it, or
#                 the two covers' outlines. The covers only choose where the
#                 lines are traced: the result does not show them (the
#                 user, 12-08). On Lines the result is both ways (the user,
#                 12-11: "the same thing encaje already does, but inverted
#                 ... Both outputs should be the result"): beside the
#                 reference's lines over the canvas, the canvas's own lines
#                 (traced inside its cover) over the reference, laid by the
#                 fit's inverse (Blob.bend's fit.inv): one fit, so the two
#                 pictures say one thing. Export makes what it shows PNG
#                 files, one a picture (the host's "export"; see Ex)
#
# The default result (the user, 12-11: "also include a default result (from
# the default canvas and reference)"): one press on the first step and the
# page goes through these steps itself with the default pair, covered by
# the outlines kept in Default.bend, to Compare (see on.demo).
#
# Pictures come from web/encaje.js (the host's "images"): "slot w h url".
# Drawing is three Listens on the document: pointerdown starts a loop or a
# stroke on the picture under it (data-pane), pointermove adds the points
# (the offset in the picture, times its pixels over its width on the page:
# its own pixels), pointerup (or pointercancel) ends it. A loop, once kept,
# asks the host's "samples" for the picture's colours along its normals; the
# answer (Input "snap") moves it onto the edges.

# A picture: its object URL ("": none yet) and its size in pixels
type Img is Data:
  Img{+url: String, +w: U32, +h: U32}

# The drawing tools: tool 0 loop, 1 brush that adds, 2 brush that takes
# away; size: the brush's radius in thousandths of the picture's longer
# side; snap: loops go onto the edges
type T is Data:
  T{+tool: U32, +size: U32, +snap: Bool}

# A picture's lines (Compare's result): none yet, being traced (the page
# was asked for the picture's pixels, as Compare opened), or traced: SVG
# path data d in the pixels of the picture read w × h (Lines.bend)
type Ln is Data:
  LNone{}
  LBusy{}
  LDone{+d: String, +w: U32, +h: U32}

# The lines of both pictures (the result both ways): r, the reference's,
# laid over the canvas; c, the canvas's, laid over the reference. The
# reference's are traced first, then the canvas's
type Ls is Data:
  Ls{+r: Ln, +c: Ln}

def ls.r(+l: Ls) -> Ln:
  match l:
    case Ls{r, c}:
      r

def ls.c(+l: Ls) -> Ln:
  match l:
    case Ls{r, c}:
      c

# The fit moved by hand on Compare (the fit is the covers', and the covers
# only say roughly where the subject is: the painting's own proportions,
# which it is checking, pull it; a drag on the result and two sliders put
# the reference's lines where one wants them, eyes on eyes): moved by (dx,
# dy) canvas pixels, scaled by ks and turned by kt degrees about the
# canvas's middle; held: the picture a drag is on (0: none; 1: the canvas's,
# 2: the reference's, the result the other way), begun with the pointer at
# (gx, gy) and the move at (ox, oy). Both pictures show the one fit so
# moved: the reference's lines on the canvas by it, the canvas's lines on
# the reference by its inverse
type Nd is Data:
  Nd{+dx: F32, +dy: F32, +ks: F32, +kt: F32, +held: U32, +gx: F32, +gy: F32, +ox: F32, +oy: F32}

def nd.none() -> Nd:
  Nd{0.0, 0.0, 1.0, 0.0, 0, 0.0, 0.0, 0.0, 0.0}

# The result as a picture file (Compare's Export, the user, 12-08: "Now I
# want a button to export the result"): none, being made, made (its files:
# one, or on Lines two, the result both ways; and whether this device's
# share sheet takes them: a phone's, which saves them to its photos), or it
# could not be made. It is what Compare showed as Export was pressed:
# whatever changes that (the view, the lines moved, the reference's opacity,
# another step) takes it away

# a file made: its object URL, its name, its size in pixels
type Xf is Data:
  Xf{+url: String, +name: String, +w: U32, +h: U32}

type Ex is Data:
  ENone{}
  EBusy{}
  EDone{+fs: List<&2, Xf>, +share: Bool}
  EFail{}

# The canvas's straightening (step 2) and the fit: raw, the canvas's photo
# as taken; qd, the canvas's four corners marked on it (its own pixels, in
# any order); grab, the corner being moved (1..4; 0: none), and g0, c0,
# where the finger and that corner were as the move began; cw, ch, the
# canvas's width and height as typed ("": not given); ft, the fit, made as
# Compare opens (the covers cannot change there); ln, both pictures' lines,
# traced as Compare opens; nd, the fit moved by hand (none as Compare opens);
# ex, the result exported
type Fl is Data:
  Fl{+raw: Img, +qd: List<&2, B.P>, +grab: U32, +g0: B.P, +c0: B.P, +cw: String, +ch: String, +ft: Maybe<&2, B.Fit>, +ln: Ls, +nd: Nd, +ex: Ex}

# step: 1..4; ref, can: the pictures (can: the canvas straightened); br,
# bc: their covers (what was done on each, in order); side: the picture
# shown for drawing on a phone (0 reference, 1 canvas), and the one Undo and
# Clear act on; pen: the picture a loop or stroke is being drawn on (0 none,
# 1 reference, 2 canvas), live: its points so far, last first; mode: what
# Compare shows ("lines", "ghost", "diff", "outline"); busy: the slot a picture is
# being read for ("": none); note: a passing message (on the outline step
# said in the card, in place of what to do: see outline.told); tl: the
# tools; fl: the straightening, and the fit
type S is Data:
  S{+step: U32, +ref: Img, +can: Img, +br: List<&2, B.Op>, +bc: List<&2, B.Op>, +side: U32, +pen: U32, +live: List<&2, B.P>, +mode: String, +busy: String, +note: String, +tl: T, +fl: Fl}

def img.none() -> Img:
  Img{"", 0, 0}

def fl.none() -> Fl:
  Fl{img.none(), [], 0, B.P{0, 0}, B.P{0, 0}, "", "", None{}, Ls{LNone{}, LNone{}}, nd.none(), ENone{}}

def init() -> S:
  S{1, img.none(), img.none(), [], [], 0, 0, [], "lines", "", "", T{0, 20, True{}}, fl.none()}

# Small helpers
# -------------

def u32.of(+s: String) -> U32:
  Maybe.default(&2, U32, U32.read(s), 0)

def f32.of(+s: String) -> F32:
  Maybe.default(&2, F32, F32.read(s), 0.0)

def nth(xs: List<&2, String>, n: Nat) -> String:
  Maybe.default(&2, String, List.get(&2, String, xs, n), "")

def img.has(+i: Img) -> Bool:
  match i:
    case Img{u, w, h}:
      U32.is_ne(w, 0)

def img.w(+i: Img) -> U32:
  match i:
    case Img{u, w, h}:
      w

def img.h(+i: Img) -> U32:
  match i:
    case Img{u, w, h}:
      h

def img.url(+i: Img) -> String:
  match i:
    case Img{u, w, h}:
      u

def ops.n(os: List<&2, B.Op>) -> U32:
  U32.from_nat(List.length(&2, B.Op, os))

def is_ref(+side: U32) -> Bool:
  U32.is_eq(side, 0)

def side.name(+side: U32) -> String:
  Bool.pick(String, is_ref(side), "reference", "canvas")

def side.slot(+side: U32) -> String:
  Bool.pick(String, is_ref(side), "ref", "can")

def t.tool(+t: T) -> U32:
  match t:
    case T{k, z, s}:
      k

def t.size(+t: T) -> U32:
  match t:
    case T{k, z, s}:
      z

def t.snap(+t: T) -> Bool:
  match t:
    case T{k, z, s}:
      s

# the brush's radius on a picture, in its pixels
def rad(+t: T, +i: Img) -> U32:
  U32.max(U32.div(U32.mul(t.size(t), U32.max(img.w(i), img.h(i))), 1000), 1)

# Updating
# --------

def s.note(s: S, +n: String) -> S:
  match s:
    case S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl, fl}:
      S{st, rf, cv, br, bc, sd, pn, lv, md, bz, n, tl, fl}

def fl.ex(+f: Fl) -> Ex:
  match f:
    case Fl{raw, qd, gb, g0, c0, cw, ch, ft, ln, nd, ex}:
      ex

def fl.put.ex(+f: Fl, +e: Ex) -> Fl:
  match f:
    case Fl{raw, qd, gb, g0, c0, cw, ch, ft, ln, nd, ex}:
      Fl{raw, qd, gb, g0, c0, cw, ch, ft, ln, nd, e}

# the fit, made as Compare opens
def fl.fit(now: Bool, f: Fl, +br: List<&2, B.Op>, +bc: List<&2, B.Op>) -> Fl:
  match now f:
    case False{} g:
      g
    case True{} Fl{raw, qd, gb, g0, c0, cw, ch, ft, ln, nd, ex}:
      Fl{raw, qd, gb, g0, c0, cw, ch, B.fit(br, bc), Ls{LBusy{}, LBusy{}}, nd.none(), ENone{}}

def s.go(s: S, +k: U32) -> S:
  match s:
    case S{st, rf, cv, +br, +bc, sd, pn, lv, md, bz, no, tl, fl}:
      S{k, rf, cv, br, bc, sd, 0, [], md, bz, "", tl, fl.put.ex(fl.fit(U32.is_eq(k, 4), fl, br, bc), ENone{})}

# a step: the page goes to its top; Compare asks the page for the
# reference's pixels, the lines are traced from them ("lines"); the
# canvas's are asked for once those are traced (on.lines)
def go.fx(+k: U32, +rf: Img) -> List<&2, W.Effect>:
  Bool.pick(List<&2, W.Effect>, U32.is_eq(k, 4),
    [W.ScrollTo{0.0, False{}}, W.Host{"lines", "pixels", L.ask(img.w(rf), img.h(rf))}],
    [W.ScrollTo{0.0, False{}}])

def on.go(s: S, +k: U32) -> S & W.Next:
  match s:
    case S{st, +rf, cv, br, bc, sd, pn, lv, md, bz, no, tl, fl}:
      (s.go(S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl, fl}, k), W.Draw{go.fx(k, rf)})

# The page's answer: "W H px…" (the reference read w × h, three characters
# a pixel), or "fail". The lines are traced inside the reference's cover
def ln.got(ok: Bool, +os: List<&2, B.Op>, +rw: U32, +w: U32, +h: U32, +px: String) -> Ln:
  match ok:
    case True{}:
      LDone{L.lines.of(os, rw, w, h, px), w, h}
    case False{}:
      LNone{}

def ln.head(+os: List<&2, B.Op>, +rw: U32, +v: String, +hd: List<&2, String>) -> Ln:
  ln.got(Bool.and(U32.is_ne(u32.of(nth(hd, 0n)), 0), U32.is_ne(u32.of(nth(hd, 1n)), 0)), os, rw, u32.of(nth(hd, 0n)), u32.of(nth(hd, 1n)), String.drop(v, Nat.add(Nat.add(String.length(nth(hd, 0n)), String.length(nth(hd, 1n))), 2n)))

def ln.of(+os: List<&2, B.Op>, +rw: U32, +v: String) -> Ln:
  ln.head(os, rw, v, String.split(String.take(v, 16n), Chr{32}))

# the reference's lines are traced; the page is asked for the canvas's
# pixels next ("linesc"; answered a frame later, so the reference's lines
# show while the canvas's are traced)
def on.lines(s: S, +v: String) -> S & W.Next:
  match s:
    case S{st, +rf, +cv, +br, bc, sd, pn, lv, md, bz, no, tl, Fl{raw, qd, gb, g0, c0, cw, ch, ft, Ls{lr, lc}, nd, ex}}:
      (S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl, Fl{raw, qd, gb, g0, c0, cw, ch, ft, Ls{ln.of(br, img.w(rf), v), lc}, nd, ex}}, W.Draw{[W.Host{"linesc", "pixels", L.ask.of("can", img.w(cv), img.h(cv))}]})

# the canvas's lines (the result the other way), traced inside the canvas's
# cover
def on.linesc(s: S, +v: String) -> S:
  match s:
    case S{st, rf, +cv, br, +bc, sd, pn, lv, md, bz, no, tl, Fl{raw, qd, gb, g0, c0, cw, ch, ft, Ls{lr, lc}, nd, ex}}:
      S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl, Fl{raw, qd, gb, g0, c0, cw, ch, ft, Ls{lr, ln.of(bc, img.w(cv), v)}, nd, ex}}

# the picture shown for drawing (a tab, or Next on the outline step): what
# was said of the other one goes
def s.side(s: S, +k: U32) -> S:
  match s:
    case S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl, fl}:
      S{st, rf, cv, br, bc, k, 0, [], md, bz, "", tl, fl}

def s.mode(s: S, +m: String) -> S:
  match s:
    case S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl, +fl}:
      S{st, rf, cv, br, bc, sd, pn, lv, m, bz, no, tl, fl.put.ex(fl, ENone{})}

def s.busy(s: S, +b: String) -> S:
  match s:
    case S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl, fl}:
      S{st, rf, cv, br, bc, sd, pn, lv, md, b, "", tl, fl}

def s.tool(s: S, +k: U32) -> S:
  match s:
    case S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, T{tk, z, sn}, fl}:
      S{st, rf, cv, br, bc, sd, 0, [], md, bz, "", T{k, z, sn}, fl}

def s.size(s: S, +k: U32) -> S:
  match s:
    case S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, T{tk, z, sn}, fl}:
      S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, T{tk, U32.clamp(k, 4, 120), sn}, fl}

def s.snap(s: S) -> S:
  match s:
    case S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, T{tk, z, sn}, fl}:
      S{st, rf, cv, br, bc, sd, pn, lv, md, bz, Bool.pick(String, sn, "New loops stay as drawn.", "New loops go onto the picture's edges near them."), T{tk, z, Bool.not(sn)}, fl}

# a new picture in a slot: its cover goes (it was drawn on the old one)
def s.img(s: S, is_r: Bool, +i: Img) -> S:
  match s is_r:
    case S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl, fl} True{}:
      S{st, i, cv, [], bc, sd, 0, [], md, "", "", tl, fl}
    case S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl, fl} False{}:
      S{st, rf, i, br, [], sd, 0, [], md, "", "", tl, fl}

# the default canvas's corners (web/default/can.jpg, 1800 × 2400: the
# canvas's outline as photographed, read off the picture), or, for any
# other photo, the whole photo's (straightening then changes nothing)
def corners.of(+i: Img, preset: Bool) -> List<&2, B.P>:
  match preset:
    case True{}:
      [B.P{92, 104}, B.P{1752, 101}, B.P{1757, 2210}, B.P{50, 2185}]
    case False{}:
      F.corners.all(img.w(i), img.h(i))

# a new photo of the canvas: its corners as above; the canvas straightened
# before, and its cover, go
def s.raw(s: S, +i: Img, preset: Bool) -> S:
  match s:
    case S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl, Fl{raw, qd, gb, g0, c0, cw, ch, ft, ln, nd, ex}}:
      S{st, rf, img.none(), br, [], sd, 0, [], md, "", "", tl, Fl{i, corners.of(i, preset), 0, g0, c0, cw, ch, None{}, Ls{LNone{}, LNone{}}, nd.none(), ENone{}}}

def s.img.raw(is_raw: Bool, s: S, +slot: String, +i: Img, preset: Bool) -> S:
  match is_raw:
    case True{}:
      s.raw(s, i, preset)
    case False{}:
      s.img(s, String.eq(slot, "ref"), i)

def s.img.slot(s: S, +slot: String, +i: Img, preset: Bool) -> S:
  s.img.raw(String.eq(slot, "raw"), s, slot, i, preset)

def on.img.kind(s: S, +slot: String, busy: Bool, fail: Bool, +a: String, +b: String, +c: String, +d: String) -> S:
  match busy fail:
    case True{} _:
      s.busy(s, slot)
    case False{} True{}:
      s.note(s.busy(s, ""), "That picture could not be read. Try another one.")
    case False{} False{}:
      s.img.slot(s, slot, Img{c, u32.of(a), u32.of(b)}, Bool.or(String.eq(d, "preset"), String.eq(d, "demo")))

# "ref 800 600 blob:..." / "ref busy" / "ref fail"; slots ref, raw (the
# canvas as photographed; "preset" after it: the default picture; "demo":
# the default picture, read for the default result, see on.demo) and can
# (the canvas straightened)
def on.img.parts(s: S, +slot: String, +a: String, +b: String, +c: String, +d: String) -> S:
  on.img.kind(s, slot, String.eq(a, "busy"), String.eq(a, "fail"), a, b, c, d)

def on.img.go(s: S, +xs: List<&2, String>) -> S:
  on.img.parts(s, nth(xs, 0n), nth(xs, 1n), nth(xs, 2n), nth(xs, 3n), nth(xs, 4n))

def on.img(s: S, +v: String) -> S:
  on.img.go(s, String.split(v, Chr{32}))

# Drawing
# -------

# A pointer on a picture: on it (ok), which (side), and the picture's own
# pixel under it
type Ptr is Data:
  Ptr{+ok: Bool, +side: U32, +p: B.P}

# offset × (the picture's pixels / its width on the page), within the picture
def px.of(+v: F32, +k: F32, +lim: U32) -> U32:
  U32.min(F32.to_u32(F32.mul(v, k)), lim)

def ptr.at(ok: Bool, +side: U32, +x: F32, +y: F32, +box: F32, +i: Img) -> Ptr:
  match ok:
    case False{}:
      Ptr{False{}, side, B.P{0, 0}}
    case True{}:
      Ptr{True{}, side, B.P{px.of(x, F32.div(U32.to_f32(img.w(i)), box), img.w(i)), px.of(y, F32.div(U32.to_f32(img.w(i)), box), img.h(i))}}

def ptr.side(+hit: Bool, +side: U32, +x: F32, +y: F32, +box: F32, +i: Img) -> Ptr:
  ptr.at(Bool.and(hit, Bool.and(F32.is_gt(box, 0.0), img.has(i))), side, x, y, box, i)

# the pointer's fields (Listen "down" and "move"): the target (found, slot,
# tag, id), the offset (x, y), then each picture's box (found, top, bottom,
# height, width, hidden): the reference's, the canvas's, the canvas's photo
# as taken (side 2: its corners are marked on it), Compare's result on the
# canvas, the pointer's type, and Compare's result on the reference (see
# vp.of)
def ptr.slot(+slot: String, +fs: List<&2, String>, +rf: Img, +cv: Img, +rw: Img, +is_ref: Bool, +is_raw: Bool) -> Ptr:
  ptr.side(Bool.and(String.eq(nth(fs, 0n), "1"), String.eq(nth(fs, 2n), "IMG")), Bool.pick(U32, is_ref, 0, Bool.pick(U32, is_raw, 2, 1)), f32.of(nth(fs, 4n)), f32.of(nth(fs, 5n)), f32.of(nth(fs, Bool.pick(Nat, is_ref, 10n, Bool.pick(Nat, is_raw, 22n, 16n)))), Bool.pick(Img, is_ref, rf, Bool.pick(Img, is_raw, rw, cv)))

def ptr.of(+rf: Img, +cv: Img, +rw: Img, +fs: List<&2, String>) -> Ptr:
  ptr.slot(nth(fs, 1n), fs, rf, cv, rw, String.eq(nth(fs, 1n), "ref"), String.eq(nth(fs, 1n), "raw"))

def ptr.qs() -> List<&2, W.Query>:
  [W.QTarget{"[data-pane]", "data-pane"}, W.QEvent{"offsetX"}, W.QEvent{"offsetY"}, W.QBox{"#photo-ref"}, W.QBox{"#photo-can"}, W.QBox{"#photo-raw"}, W.QBox{".view"}, W.QEvent{"pointerType"}, W.QBox{".rear"}]

def fl.raw(+f: Fl) -> Img:
  match f:
    case Fl{raw, qd, gb, g0, c0, cw, ch, ft, ln, nd, ex}:
      raw

def fl.qd(+f: Fl) -> List<&2, B.P>:
  match f:
    case Fl{raw, qd, gb, g0, c0, cw, ch, ft, ln, nd, ex}:
      qd

def fl.grab(+f: Fl) -> U32:
  match f:
    case Fl{raw, qd, gb, g0, c0, cw, ch, ft, ln, nd, ex}:
      gb

# Corners (step 2)
# ----------------
#
# A finger down near a corner (within a fifth of the photo's shorter side,
# the nearest) takes it; as the finger moves the corner moves with it, as
# far and the same way (so the finger need not cover it), within the photo.

def u32.dist(+a: U32, +b: U32) -> U32:
  Bool.pick(U32, U32.is_lt(a, b), U32.sub(b, a), U32.sub(a, b))

def d1(+p: B.P, +q: B.P) -> U32:
  match p q:
    case B.P{+x, +y} B.P{+u, +v}:
      (u32.dist(x, u) + u32.dist(y, v) : U32)

# the place (1..4) of the corner nearest p, under reach; 0: none
def near.go(qs: List<&2, B.P>, +p: B.P, +i: U32, +bi: U32, +bd: U32) -> U32:
  match qs:
    case Nil{}:
      bi
    case Con{+q, t}:
      near.go(t, p, (i + 1 : U32), Bool.pick(U32, U32.is_lt(d1(p, q), bd), i, bi), U32.min(d1(p, q), bd))

def reach(+i: Img) -> U32:
  U32.div(U32.min(img.w(i), img.h(i)), 5)

def nth.p(xs: List<&2, B.P>, +k: U32) -> B.P:
  Maybe.default(&2, B.P, List.get(&2, B.P, xs, U32.to_nat(k)), B.P{0, 0})

# xs with its k-th (from 0) put to v
def list.set(+xs: List<&2, B.P>, +k: U32, +v: B.P) -> List<&2, B.P>:
  List.append(&2, B.P, List.take(&2, B.P, xs, U32.to_nat(k)), v <> List.drop(&2, B.P, xs, Nat.add(U32.to_nat(k), 1n)))

def corner.take.if(none: Bool, +k: U32, s: S, +p: B.P) -> S & W.Next:
  match none s:
    case True{} t:
      (t, W.Keep{[]})
    case False{} S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl, Fl{raw, +qd, gb, g0, c0, cw, ch, ft, ln, nd, ex}}:
      (S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl, Fl{raw, qd, k, p, nth.p(qd, U32.sub(k, 1)), cw, ch, ft, ln, nd, ex}}, W.Draw{[W.Prevent{}]})

def corner.take(+k: U32, s: S, +p: B.P) -> S & W.Next:
  corner.take.if(U32.is_eq(k, 0), k, s, p)

def corner.down(ok: Bool, s: S, +p: B.P) -> S & W.Next:
  match ok s:
    case False{} t:
      (t, W.Keep{[]})
    case True{} S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl, +fl}:
      corner.take(near.go(fl.qd(fl), p, 1, 0, reach(fl.raw(fl))), S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl, fl}, p)

# c + (p − g), within 0..lim
def shift(+c: U32, +p: U32, +g: U32, +lim: U32) -> U32:
  U32.min(Bool.pick(U32, U32.is_lt(U32.add(c, p), g), 0, U32.sub(U32.add(c, p), g)), lim)

def corner.to(+c: B.P, +p: B.P, +g: B.P, +i: Img) -> B.P:
  match c p g:
    case B.P{cx, cy} B.P{px, py} B.P{gx, gy}:
      B.P{shift(cx, px, gx, img.w(i)), shift(cy, py, gy, img.h(i))}

def corner.move(ok: Bool, s: S, +p: B.P) -> S & W.Next:
  match ok s:
    case False{} t:
      (t, W.Keep{[]})
    case True{} S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl, Fl{+raw, qd, +gb, +g0, +c0, cw, ch, ft, ln, nd, ex}}:
      (S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl, Fl{raw, list.set(qd, U32.sub(gb, 1), corner.to(c0, p, g0, raw)), gb, g0, c0, cw, ch, ft, ln, nd, ex}}, W.Draw{[]})

def corner.ptr(s: S, +q: Ptr, down: Bool) -> S & W.Next:
  match q down:
    case Ptr{ok, +side, +p} True{}:
      corner.down(Bool.and(ok, U32.is_eq(side, 2)), s, p)
    case Ptr{ok, +side, +p} False{}:
      corner.move(Bool.and(ok, U32.is_eq(side, 2)), s, p)

# the finger lifts: no corner is held
def corner.drop(s: S) -> S:
  match s:
    case S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl, Fl{raw, qd, gb, g0, c0, cw, ch, ft, ln, nd, ex}}:
      S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl, Fl{raw, qd, 0, g0, c0, cw, ch, ft, ln, nd, ex}}

# a loop or a stroke starts (on the outline step, on a picture)
def down.go(ok: Bool, s: S, +side: U32, +p: B.P) -> S & W.Next:
  match ok s:
    case False{} t:
      (t, W.Keep{[]})
    case True{} S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl, fl}:
      (S{st, rf, cv, br, bc, side, (side + 1 : U32), [p], md, bz, no, tl, fl}, W.Draw{[W.Prevent{}]})

def on.down.at(s: S, +q: Ptr) -> S & W.Next:
  match s q:
    case S{+st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl, fl} Ptr{ok, +side, p}:
      down.go(Bool.and(ok, U32.is_eq(st, 3)), S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl, fl}, side, p)

# Moving the fit by hand (Compare)
# --------------------------------
#
# The mouse (or a pen) down on the result (its pane, data-pane "view"; on
# Lines also the result the other way, data-pane "rear") takes the lines; as
# it moves they move with it, as far and the same way; let go, they stay. A
# finger does not (on a phone a finger on the picture scrolls the page, as
# it should): there the sliders under the pictures move them, across, down,
# size and turn. The pointer's place is in the canvas's pixels (see Vp).

# the picture a drag is on (0: none)
def nd.pane(+n: Nd) -> U32:
  match n:
    case Nd{dx, dy, ks, kt, held, gx, gy, ox, oy}:
      held

def nd.held(+n: Nd) -> Bool:
  U32.is_ne(nd.pane(n), 0)

def nd.grab(+n: Nd, +pane: U32, +x: F32, +y: F32) -> Nd:
  match n:
    case Nd{+dx, +dy, ks, kt, held, gx, gy, ox, oy}:
      Nd{dx, dy, ks, kt, pane, x, y, dx, dy}

def nd.drag(+n: Nd, +x: F32, +y: F32) -> Nd:
  match n:
    case Nd{dx, dy, ks, kt, held, +gx, +gy, +ox, +oy}:
      Nd{F32.add(ox, F32.sub(x, gx)), F32.add(oy, F32.sub(y, gy)), ks, kt, held, gx, gy, ox, oy}

def nd.drop(+n: Nd) -> Nd:
  match n:
    case Nd{dx, dy, ks, kt, held, gx, gy, ox, oy}:
      Nd{dx, dy, ks, kt, 0, gx, gy, ox, oy}

# the sliders: across and down in percent of the canvas's width and height
def nd.across(+n: Nd, +v: F32, +w: F32) -> Nd:
  match n:
    case Nd{dx, dy, ks, kt, held, gx, gy, ox, oy}:
      Nd{F32.mul(F32.div(F32.clamp(v, F32.sub(0.0, 50.0), 50.0), 100.0), w), dy, ks, kt, held, gx, gy, ox, oy}

def nd.down(+n: Nd, +v: F32, +h: F32) -> Nd:
  match n:
    case Nd{dx, dy, ks, kt, held, gx, gy, ox, oy}:
      Nd{dx, F32.mul(F32.div(F32.clamp(v, F32.sub(0.0, 50.0), 50.0), 100.0), h), ks, kt, held, gx, gy, ox, oy}

def nd.size(+n: Nd, +v: F32) -> Nd:
  match n:
    case Nd{dx, dy, ks, kt, held, gx, gy, ox, oy}:
      Nd{dx, dy, F32.div(F32.clamp(v, 50.0, 200.0), 100.0), kt, held, gx, gy, ox, oy}

def nd.turn(+n: Nd, +v: F32) -> Nd:
  match n:
    case Nd{dx, dy, ks, kt, held, gx, gy, ox, oy}:
      Nd{dx, dy, ks, F32.clamp(v, F32.sub(0.0, 45.0), 45.0), held, gx, gy, ox, oy}

def fl.nd(+f: Fl) -> Nd:
  match f:
    case Fl{raw, qd, gb, g0, c0, cw, ch, ft, ln, nd, ex}:
      nd

def fl.put.nd(+f: Fl, +n: Nd) -> Fl:
  match f:
    case Fl{raw, qd, gb, g0, c0, cw, ch, ft, ln, nd, ex}:
      Fl{raw, qd, gb, g0, c0, cw, ch, ft, ln, n, ex}

# the lines moved: what was exported is no longer what Compare shows
def s.nd(s: S, +n: Nd) -> S:
  match s:
    case S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl, +fl}:
      S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl, fl.put.ex(fl.put.nd(fl, n), ENone{})}

# the lines taken or let go, not moved: what was exported stays (a finger
# lifted anywhere, on Save too, lets them go)
def s.hold(s: S, +n: Nd) -> S:
  match s:
    case S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl, +fl}:
      S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl, fl.put.nd(fl, n)}

def s.ex(s: S, +e: Ex) -> S:
  match s:
    case S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl, +fl}:
      S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl, fl.put.ex(fl, e)}

def s.exof(+s: S) -> Ex:
  match s:
    case S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl, +fl}:
      fl.ex(fl)

def s.ndof(+s: S) -> Nd:
  match s:
    case S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl, +fl}:
      fl.nd(fl)

def fl.ft(+f: Fl) -> Maybe<&2, B.Fit>:
  match f:
    case Fl{raw, qd, gb, g0, c0, cw, ch, ft, ln, nd, ex}:
      ft

# the fit as moved by hand: about the canvas's middle
def fit.shown(+f: B.Fit, +n: Nd, +cv: Img) -> B.Fit:
  match n:
    case Nd{+dx, +dy, +ks, +kt, held, gx, gy, ox, oy}:
      B.fit.moved(f, ks, F32.div(F32.mul(kt, F32.pi()), 180.0), F32.mul(0.5, U32.to_f32(img.w(cv))), F32.mul(0.5, U32.to_f32(img.h(cv))), dx, dy)

# The pointer on the result: the picture it is on (pane: 0 none, 1 the
# canvas's, 2 the reference's: the result the other way) and its place, in
# the canvas's pixels. On the reference's picture it is the canvas's lines
# that are dragged, and they lie by the fit's inverse: moved by d there, the
# fit has moved by −a·d on the canvas (z ↦ (z − b)/a + d is the inverse of
# z ↦ a·z + b − a·d). So a place p there counts as −a·p on the canvas: a
# drag is then the same sum on either picture, and the two keep one fit (a
# is the fit's as moved by hand: a drag changes b alone)
type Vp is Data:
  Vp{+pane: U32, +x: F32, +y: F32}

def vp.none() -> Vp:
  Vp{0, 0.0, 0.0}

def vp.fore(ok: Bool, +x: F32, +y: F32) -> Vp:
  match ok:
    case True{}:
      Vp{1, x, y}
    case False{}:
      vp.none()

def vp.back(+f: B.Fit, +x: F32, +y: F32) -> Vp:
  match f:
    case B.Fit{+ax, +ay, bx, by, o}:
      Vp{2, F32.sub(F32.mul(ay, y), F32.mul(ax, x)), F32.sub(0.0, F32.add(F32.mul(ay, x), F32.mul(ax, y)))}

def vp.rear(ok: Bool, m: Maybe<&2, B.Fit>, +n: Nd, +cv: Img, +x: F32, +y: F32) -> Vp:
  match ok m:
    case True{} Some{+f}:
      vp.back(fit.shown(f, n, cv), x, y)
    case True{} None{}:
      vp.none()
    case False{} _:
      vp.none()

# a picture's pixels a pixel of the page: its width over its box's
def vp.k(+i: Img, +box: String) -> F32:
  F32.div(U32.to_f32(img.w(i)), F32.max(f32.of(box), 0.000001))

# the pointer's fields (see ptr.qs): the target (found, its pane), the
# offset (4, 5), then the boxes: the result on the canvas is the fourth (its
# width at 28), the pointer's type at 30, the result on the reference after
# it (its width at 35). A finger is no pointer here (it scrolls the page)
def vp.pick(mouse: Bool, fore: Bool, rear: Bool, +rf: Img, +cv: Img, +fl: Fl, +fs: List<&2, String>) -> Vp:
  match mouse fore rear:
    case False{} _ _:
      vp.none()
    case True{} True{} _:
      vp.fore(Bool.and(img.has(cv), F32.is_gt(f32.of(nth(fs, 28n)), 0.0)), F32.mul(f32.of(nth(fs, 4n)), vp.k(cv, nth(fs, 28n))), F32.mul(f32.of(nth(fs, 5n)), vp.k(cv, nth(fs, 28n))))
    case True{} False{} True{}:
      vp.rear(Bool.and(img.has(rf), F32.is_gt(f32.of(nth(fs, 35n)), 0.0)), fl.ft(fl), fl.nd(fl), cv, F32.mul(f32.of(nth(fs, 4n)), vp.k(rf, nth(fs, 35n))), F32.mul(f32.of(nth(fs, 5n)), vp.k(rf, nth(fs, 35n))))
    case True{} False{} False{}:
      vp.none()

def vp.of(+rf: Img, +cv: Img, +fl: Fl, +fs: List<&2, String>) -> Vp:
  vp.pick(Bool.and(String.eq(nth(fs, 0n), "1"), Bool.not(String.eq(nth(fs, 30n), "touch"))), String.eq(nth(fs, 1n), "view"), String.eq(nth(fs, 1n), "rear"), rf, cv, fl, fs)

def nudge.down(ok: Bool, +s: S, +pane: U32, +x: F32, +y: F32) -> S & W.Next:
  match ok:
    case False{}:
      (s, W.Keep{[]})
    case True{}:
      (s.hold(s, nd.grab(s.ndof(s), pane, x, y)), W.Draw{[W.Prevent{}]})

def nudge.at(+s: S, +p: Vp) -> S & W.Next:
  match p:
    case Vp{+pane, +x, +y}:
      nudge.down(U32.is_ne(pane, 0), s, pane, x, y)

def nudge.go(ok: Bool, +s: S, +x: F32, +y: F32) -> S & W.Next:
  match ok:
    case False{}:
      (s, W.Keep{[]})
    case True{}:
      (s.nd(s, nd.drag(s.ndof(s), x, y)), W.Draw{[]})

# (the pointer on the picture the drag began on: off it, nothing moves)
def nudge.move(+s: S, +p: Vp) -> S & W.Next:
  match p:
    case Vp{+pane, +x, +y}:
      nudge.go(Bool.and(U32.is_ne(pane, 0), U32.is_eq(pane, nd.pane(s.ndof(s)))), s, x, y)

# the finger lifts: the lines stay where they are
def nudge.drop(+s: S) -> S:
  s.hold(s, nd.drop(s.ndof(s)))

# the sliders: across and down in percent of the canvas, the size in
# percent, the turn in degrees
def s.cv(+s: S) -> Img:
  match s:
    case S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl, fl}:
      cv

def on.nacross(+s: S, +v: String) -> S:
  s.nd(s, nd.across(s.ndof(s), f32.of(v), U32.to_f32(img.w(s.cv(s)))))

def on.ndown(+s: S, +v: String) -> S:
  s.nd(s, nd.down(s.ndof(s), f32.of(v), U32.to_f32(img.h(s.cv(s)))))

def on.nsize(+s: S, +v: String) -> S:
  s.nd(s, nd.size(s.ndof(s), f32.of(v)))

def on.nturn(+s: S, +v: String) -> S:
  s.nd(s, nd.turn(s.ndof(s), f32.of(v)))

# on step 2 a finger down takes a corner; on step 3 it starts a loop or a
# stroke; on step 4 it takes the lines
def on.down.step(corners: Bool, nudge: Bool, s: S, +q: Ptr, +vp: Vp) -> S & W.Next:
  match corners nudge:
    case True{} _:
      corner.ptr(s, q, True{})
    case False{} True{}:
      nudge.at(s, vp)
    case False{} False{}:
      on.down.at(s, q)

def on.down(s: S, +v: String) -> S & W.Next:
  match s:
    case S{+st, +rf, +cv, br, bc, sd, pn, lv, md, bz, no, tl, +fl}:
      on.down.step(U32.is_eq(st, 2), U32.is_eq(st, 4), S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl, fl}, ptr.of(rf, cv, fl.raw(fl), W.fields(v)), vp.of(rf, cv, fl, W.fields(v)))

# a point is kept when it is far enough from the last: |dx| + |dy| ≥ gap
def far.from(+p: B.P, +q: B.P, +gap: U32) -> Bool:
  match p q:
    case B.P{+x, +y} B.P{+u, +v}:
      U32.is_ge((u32.dist(x, u) + u32.dist(y, v) : U32), gap)

def far(+p: B.P, lv: List<&2, B.P>, +gap: U32) -> Bool:
  match lv:
    case Nil{}:
      True{}
    case Con{+q, t}:
      far.from(p, q, gap)

def move.go(ok: Bool, s: S, +p: B.P) -> S & W.Next:
  match ok s:
    case False{} t:
      (t, W.Keep{[]})
    case True{} S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl, fl}:
      (S{st, rf, cv, br, bc, sd, pn, p <> lv, md, bz, no, tl, fl}, W.Draw{[]})

# a loop: a point every 1/150 of the picture's width (at least 2 pixels); a
# stroke: every third of the brush's radius (Blob.bend fills between)
def move.gap(+t: T, +i: Img) -> U32:
  Bool.pick(U32, U32.is_eq(t.tool(t), 0), U32.max(U32.div(img.w(i), 150), 2), U32.max(U32.div(rad(t, i), 3), 1))

def on.move.at(s: S, +q: Ptr) -> S & W.Next:
  match s q:
    case S{st, +rf, +cv, br, bc, sd, +pn, +lv, md, bz, no, +tl, fl} Ptr{ok, +side, +p}:
      move.go(Bool.and(Bool.and(ok, U32.is_eq(pn, (side + 1 : U32))), far(p, lv, move.gap(tl, Bool.pick(Img, is_ref(side), rf, cv)))), S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl, fl}, p)

# (no corner held: the lines may be held, on Compare)
def on.move.nudge(held: Bool, s: S, +v: String) -> S & W.Next:
  match held s:
    case False{} t:
      (t, W.Keep{[]})
    case True{} S{st, +rf, +cv, br, bc, sd, pn, lv, md, bz, no, tl, +fl}:
      nudge.move(S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl, fl}, vp.of(rf, cv, fl, W.fields(v)))

# (no loop being drawn: a corner may be held)
def on.move.corner(held: Bool, s: S, +v: String) -> S & W.Next:
  match held s:
    case False{} S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl, +fl}:
      on.move.nudge(nd.held(fl.nd(fl)), S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl, fl}, v)
    case True{} S{st, +rf, +cv, br, bc, sd, pn, lv, md, bz, no, tl, +fl}:
      corner.ptr(S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl, fl}, ptr.of(rf, cv, fl.raw(fl), W.fields(v)), False{})

def on.move.if(idle: Bool, s: S, +v: String) -> S & W.Next:
  match idle s:
    case True{} S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl, +fl}:
      on.move.corner(U32.is_ne(fl.grab(fl), 0), S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl, fl}, v)
    case False{} S{st, +rf, +cv, br, bc, sd, pn, lv, md, bz, no, tl, +fl}:
      on.move.at(S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl, fl}, ptr.of(rf, cv, fl.raw(fl), W.fields(v)))

# (no loop being drawn, no corner held: nothing to read)
def on.move(s: S, +v: String) -> S & W.Next:
  match s:
    case S{st, rf, cv, br, bc, sd, +pn, lv, md, bz, no, tl, fl}:
      on.move.if(U32.is_eq(pn, 0), S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl, fl}, v)

# a loop with area under 1/400 of the picture's is a slip, not a loop
def big(+lv: List<&2, B.P>, +i: Img) -> Bool:
  Bool.and(Nat.is_ge(List.length(&2, B.P, lv), 3n), F32.is_ge(F32.mul(400.0, B.cov.area(B.cover([B.Loop{lv}]))), F32.mul(U32.to_f32(img.w(i)), U32.to_f32(img.h(i)))))

# (the first loop: nothing; the outline step's own words say what next)
def up.say(+side: U32, +n: U32) -> String:
  Bool.pick(String, U32.is_eq(n, 1),
    "",
    "The " ++ side.name(side) ++ " has " ++ U32.show(n) ++ " loops and strokes; where they overlap they join.")

# a slip: a tap (under three points: the finger hardly moved) or a loop too
# small, as a swipe to scroll the page makes (the picture does not scroll:
# a finger on it draws)
def slip.say(lv: List<&2, B.P>) -> String:
  Bool.pick(String, Nat.is_ge(List.length(&2, B.P, lv), 3n),
    "That loop was too small. Draw round the whole subject and lift your finger to close it. To scroll the page, swipe outside the picture.",
    "A tap does not make a loop: keep your finger on the picture, draw round the whole subject, then lift it.")

def side.put(+side: U32, +o: B.Op, os: List<&2, B.Op>, put: Bool) -> List<&2, B.Op>:
  match put:
    case True{}:
      List.append(&2, B.Op, os, [o])
    case False{}:
      os

# what to ask the host for: the samples along the new loop's normals
def snap.fx(on: Bool, +side: U32, +i: Img, +lv: List<&2, B.P>) -> List<&2, W.Effect>:
  match on:
    case True{}:
      [W.Host{"snap", "samples", side.slot(side) ++ " " ++ B.snap.ask(B.plan(lv, img.w(i), img.h(i)))}]
    case False{}:
      []

# a loop ends: kept (if not a slip), and sent to be snapped
def up.loop(keep: Bool, s: S) -> S & W.Next:
  match keep s:
    case False{} S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl, fl}:
      (S{st, rf, cv, br, bc, sd, 0, [], md, bz, slip.say(lv), tl, fl}, W.Draw{[]})
    case True{} S{st, +rf, +cv, +br, +bc, +sd, pn, +lv, md, bz, no, +tl, fl}:
      (S{st, rf, cv, side.put(sd, B.Loop{lv}, br, is_ref(sd)), side.put(sd, B.Loop{lv}, bc, Bool.not(is_ref(sd))), sd, 0, [], md, bz, up.say(sd, (ops.n(Bool.pick(List<&2, B.Op>, is_ref(sd), br, bc)) + 1 : U32)), tl, fl}, W.Draw{snap.fx(t.snap(tl), sd, Bool.pick(Img, is_ref(sd), rf, cv), lv)})

# a stroke ends: kept as it is
def up.brush(s: S) -> S & W.Next:
  match s:
    case S{st, +rf, +cv, +br, +bc, +sd, pn, +lv, md, bz, no, +tl, fl}:
      (S{st, rf, cv, side.put(sd, B.Brush{U32.is_eq(t.tool(tl), 1), rad(tl, Bool.pick(Img, is_ref(sd), rf, cv)), lv}, br, is_ref(sd)), side.put(sd, B.Brush{U32.is_eq(t.tool(tl), 1), rad(tl, Bool.pick(Img, is_ref(sd), rf, cv)), lv}, bc, Bool.not(is_ref(sd))), sd, 0, [], md, bz, "", tl, fl}, W.Draw{[]})

def up.kind(loop: Bool, s: S) -> S & W.Next:
  match loop s:
    case True{} S{st, +rf, +cv, br, bc, +sd, pn, +lv, md, bz, no, tl, fl}:
      up.loop(big(lv, Bool.pick(Img, is_ref(sd), rf, cv)), S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl, fl})
    case False{} t:
      up.brush(t)

def on.up.if(idle: Bool, s: S) -> S & W.Next:
  match idle s:
    case True{} t:
      (nudge.drop(corner.drop(t)), W.Keep{[]})
    case False{} S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, +tl, fl}:
      up.kind(U32.is_eq(t.tool(tl), 0), S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl, fl})

def on.up(s: S) -> S & W.Next:
  match s:
    case S{st, rf, cv, br, bc, sd, +pn, lv, md, bz, no, tl, fl}:
      on.up.if(U32.is_eq(pn, 0), S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl, fl})

# The host's answer: "ref …" or "can …", the colours read. The side's last
# loop (the one just drawn: the answer comes straight back) moves onto the
# edges; if it no longer fits (Undo came first) nothing changes
def snap.put(m: Maybe<&2, List<&2, B.P>>, +ps: List<&2, B.P>) -> B.Op:
  match m:
    case None{}:
      B.Loop{ps}
    case Some{qs}:
      B.Loop{qs}

def snap.op(o: B.Op, +i: Img, +d: String) -> B.Op:
  match o:
    case B.Loop{+ps}:
      snap.put(B.snap.done(B.plan(ps, img.w(i), img.h(i)), d), ps)
    case B.Brush{a, r, ps}:
      B.Brush{a, r, ps}

def snap.last(rs: List<&2, B.Op>, +i: Img, +d: String) -> List<&2, B.Op>:
  match rs:
    case Nil{}:
      Nil{}
    case Con{o, t}:
      List.reverse(&2, B.Op, snap.op(o, i, d) <> t)

def on.snap.side(is_r: Bool, s: S, +d: String) -> S:
  match is_r s:
    case True{} S{st, +rf, cv, br, bc, sd, pn, lv, md, bz, no, tl, fl}:
      S{st, rf, cv, snap.last(List.reverse(&2, B.Op, br), rf, d), bc, sd, pn, lv, md, bz, no, tl, fl}
    case False{} S{st, rf, +cv, br, bc, sd, pn, lv, md, bz, no, tl, fl}:
      S{st, rf, cv, br, snap.last(List.reverse(&2, B.Op, bc), cv, d), sd, pn, lv, md, bz, no, tl, fl}

def on.snap(s: S, +v: String) -> S:
  on.snap.side(String.eq(String.take(v, 3n), "ref"), s, String.drop(v, 4n))

def drop.last(os: List<&2, B.Op>) -> List<&2, B.Op>:
  List.reverse(&2, B.Op, List.drop(&2, B.Op, List.reverse(&2, B.Op, os), 1n))

# Undo: the side's last loop or stroke; Clear: all of the side's
def on.undo(s: S) -> S:
  match s:
    case S{st, rf, cv, br, bc, +sd, pn, lv, md, bz, no, tl, fl}:
      S{st, rf, cv, Bool.pick(List<&2, B.Op>, is_ref(sd), drop.last(br), br), Bool.pick(List<&2, B.Op>, is_ref(sd), bc, drop.last(bc)), sd, 0, [], md, bz, "", tl, fl}

def on.clear(s: S) -> S:
  match s:
    case S{st, rf, cv, br, bc, +sd, pn, lv, md, bz, no, tl, fl}:
      S{st, rf, cv, Bool.pick(List<&2, B.Op>, is_ref(sd), [], br), Bool.pick(List<&2, B.Op>, is_ref(sd), bc, []), sd, 0, [], md, bz, "The " ++ side.name(sd) ++ "'s outline is cleared.", tl, fl}

# Straightening (step 2)
# ----------------------

# the canvas's width over its height, as typed (0: not given)
def size.k(+cw: String, +ch: String) -> F32:
  Bool.pick(F32, Bool.and(F32.is_gt(f32.of(cw), 0.0), F32.is_gt(f32.of(ch), 0.0)), F32.div(f32.of(cw), F32.max(f32.of(ch), 0.000001)), 0.0)

def fl.k(+f: Fl) -> F32:
  match f:
    case Fl{raw, qd, gb, g0, c0, cw, ch, ft, ln, nd, ex}:
      size.k(cw, ch)

# the corners, the photo and the size typed: the straightening (none if the
# corners do not make a four-sided shape)
def fl.flat(+f: Fl) -> Maybe<&2, F.Flat>:
  match f:
    case Fl{+raw, qd, gb, g0, c0, +cw, +ch, ft, ln, nd, ex}:
      F.flat(qd, img.w(raw), img.h(raw), size.k(cw, ch))

# what the host's warp is asked: "same" (the corners are the whole photo's
# and no size was typed: nothing to redraw), else the rectangle's size and
# the map; "" for no straightening
def warp.arg(+f: Fl, m: Maybe<&2, F.Flat>) -> String:
  match m:
    case None{}:
      ""
    case Some{+x}:
      Bool.pick(String, Bool.and(F.is.all(fl.qd(f), img.w(fl.raw(f)), img.h(fl.raw(f))), F32.is_eq(fl.k(f), 0.0)), "same", F.flat.ask(x))

def on.flat.if(bad: Bool, s: S, +arg: String) -> S & W.Next:
  match bad:
    case True{}:
      (s.note(s, "Those corners don't make a four-sided shape. Put each dot on one corner of the canvas."), W.Draw{[]})
    case False{}:
      (s.busy(s, "can"), W.Draw{[W.Host{"warp", "warp", arg}]})

def on.flat.arg(s: S, +arg: String) -> S & W.Next:
  on.flat.if(String.eq(arg, ""), s, arg)

# Straighten: the host draws the photo again through the corners; its
# answer comes as the picture for "can"
def on.flat(s: S) -> S & W.Next:
  match s:
    case S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl, +fl}:
      on.flat.arg(S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl, fl}, warp.arg(fl, fl.flat(fl)))

# The default result
# ------------------
#
# The user, 12-11: "For the encaje app, also include a default result (from
# the default canvas and reference)." One press ("demo") and the page goes
# through its own steps with the default pair: the reference read; the
# canvas's photo read; the canvas straightened through the corners known
# for it (corners.of); both covered by the outlines kept in Default.bend
# (the user's own of 12-08: nothing is drawn or snapped again); Compare
# opened, where the fit is made and the lines are traced as for any pair:
# the result, both ways. Each picture, as it comes, asks for the next
# thing (it comes marked "demo": the host's "preset" and "warp" give the
# mark back after the picture), so the steps go in one order whichever
# picture is read faster, and a picture chosen by hand meanwhile is not
# taken for the default's.

# the host's "preset": a default picture read into a slot, marked
def demo.ask(+slot: String, +file: String) -> W.Effect:
  W.Host{"preset", "preset", slot ++ " default/" ++ file ++ " demo"}

def on.demo(s: S) -> S & W.Next:
  (s.go(s, 1), W.Draw{[W.ScrollTo{0.0, False{}}, demo.ask("ref", "ref.jpg")]})

# the covers kept for the default pair, each on its picture as read
def s.cover.r(s: S) -> S:
  match s:
    case S{st, +rf, cv, br, bc, sd, pn, lv, md, bz, no, tl, fl}:
      S{st, rf, cv, D.ref(img.w(rf), img.h(rf)), bc, sd, pn, lv, md, bz, no, tl, fl}

def s.cover.c(s: S) -> S:
  match s:
    case S{st, rf, +cv, br, bc, sd, pn, lv, md, bz, no, tl, fl}:
      S{st, rf, cv, br, D.can(img.w(cv), img.h(cv)), sd, pn, lv, md, bz, no, tl, fl}

# what the warp is asked, marked ("": no straightening, left so)
def demo.mark(+arg: String) -> String:
  Bool.pick(String, String.eq(arg, ""), "", arg ++ " demo")

# the canvas's photo is in: straightened at once, as Straighten does
def demo.flat(s: S) -> S & W.Next:
  match s:
    case S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl, +fl}:
      on.flat.arg(S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl, fl}, demo.mark(warp.arg(fl, fl.flat(fl))))

# a default picture has come: the reference (its cover; on to the canvas,
# step 2), the canvas's photo (straightened), or the canvas straightened
# (its cover; Compare)
def demo.step(is_ref: Bool, is_raw: Bool, s: S) -> S & W.Next:
  match is_ref is_raw:
    case True{} _:
      (s.go(s.cover.r(s), 2), W.Draw{[W.ScrollTo{0.0, False{}}, demo.ask("raw", "can.jpg")]})
    case False{} True{}:
      demo.flat(s)
    case False{} False{}:
      on.go(s.cover.c(s), 4)

def on.pic.then(demo: Bool, s: S, +slot: String) -> S & W.Next:
  match demo:
    case False{}:
      (s, W.Draw{[]})
    case True{}:
      demo.step(String.eq(slot, "ref"), String.eq(slot, "raw"), s)

def on.pic.go(s: S, +xs: List<&2, String>) -> S & W.Next:
  on.pic.then(String.eq(nth(xs, 4n), "demo"), on.img.go(s, xs), nth(xs, 0n))

# the host's word of a picture (on.img), and, in the default result, what
# it asks next
def on.pic(s: S, +v: String) -> S & W.Next:
  on.pic.go(s, String.split(v, Chr{32}))

# the canvas's size as typed: its width (w) or its height
def s.csize(s: S, w: Bool, +v: String) -> S:
  match s w:
    case S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl, Fl{raw, qd, gb, g0, c0, cw, ch, ft, ln, nd, ex}} True{}:
      S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl, Fl{raw, qd, gb, g0, c0, v, ch, ft, ln, nd, ex}}
    case S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl, Fl{raw, qd, gb, g0, c0, cw, ch, ft, ln, nd, ex}} False{}:
      S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl, Fl{raw, qd, gb, g0, c0, cw, v, ft, ln, nd, ex}}

# Drawing (SVG, as text, in a picture's own pixels)
# -------------------------------------------------

def REF() -> String:
  "#00e5ff"

def CAN() -> String:
  "#ff3da5"

def svg.open(+w: U32, +h: U32) -> String:
  "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 " ++ U32.show(w) ++ " " ++ U32.show(h) ++ "' preserveAspectRatio='none'>"

# a cover as a mask, painted in order: loops (even-odd inside, as
# Blob.bend's) and strokes that add in white, strokes that take away in
# black
def svg.op(o: B.Op) -> String:
  match o:
    case B.Loop{ps}:
      "<path d='" ++ B.path(ps) ++ "' fill='#fff' fill-rule='evenodd'/>"
    case B.Brush{add, +r, ps}:
      "<path d='" ++ B.path.dot(ps) ++ "' fill='none' stroke='" ++ Bool.pick(String, add, "#fff", "#000") ++ "' stroke-width='" ++ U32.show(U32.mul(2, r)) ++ "' stroke-linecap='round' stroke-linejoin='round'/>"

def svg.ops(os: List<&2, B.Op>) -> String:
  match os:
    case Nil{}:
      ""
    case Con{o, t}:
      svg.op(o) ++ svg.ops(t)

def svg.mask(+id: String, os: List<&2, B.Op>) -> String:
  "<mask id='" ++ id ++ "' maskUnits='userSpaceOnUse' x='-100000' y='-100000' width='200000' height='200000'>" ++ svg.ops(os) ++ "</mask>"

# the cover's outline, sw wide, just outside it: the cover grown by sw
# (feMorphology), less the cover
def svg.edge(+id: String, +color: String, +sw: F32, +w: U32, +h: U32) -> String:
  "<filter id='" ++ id ++ "-f' x='-0.05' y='-0.05' width='1.1' height='1.1'><feMorphology in='SourceAlpha' operator='dilate' radius='" ++ F32.show(sw) ++ "' result='d'/><feComposite in='d' in2='SourceAlpha' operator='out' result='ring'/><feFlood flood-color='" ++ color ++ "'/><feComposite in2='ring' operator='in'/></filter><g class='edge' filter='url(#" ++ id ++ "-f)'><rect width='" ++ U32.show(w) ++ "' height='" ++ U32.show(h) ++ "' fill='#fff' mask='url(#" ++ id ++ ")'/></g>"

# a cover: its mask, tinted (tint) and outlined
def svg.cover(+id: String, os: List<&2, B.Op>, +color: String, +sw: F32, +w: U32, +h: U32, tint: Bool) -> String:
  svg.mask(id, os) ++ Bool.pick(String, tint, "<rect class='tint' width='" ++ U32.show(w) ++ "' height='" ++ U32.show(h) ++ "' fill='" ++ color ++ "' opacity='0.22' mask='url(#" ++ id ++ ")'/>", "") ++ svg.edge(id, color, sw, w, h)

# the stroke's width: 1/250 of the picture's longer side
def sw.of(+i: Img) -> F32:
  F32.div(U32.to_f32(U32.max(img.w(i), img.h(i))), 250.0)

# what is being drawn: a loop (a thin line), or a stroke (the brush's own
# width: yellow adds, red takes away)
def live.of(+tool: U32, +r: U32, +lv: List<&2, B.P>, +sw: F32) -> String:
  Bool.pick(String, U32.is_eq(tool, 0),
    "<path class='live' d='" ++ B.path.open(lv) ++ "' fill='none' stroke='#ffd23f' stroke-width='" ++ F32.show(sw) ++ "' stroke-linecap='round' stroke-linejoin='round'/>",
    "<path class='live' d='" ++ B.path.dot(lv) ++ "' fill='none' stroke='" ++ Bool.pick(String, U32.is_eq(tool, 1), "#ffd23f", "#ff4d4d") ++ "' stroke-opacity='0.55' stroke-width='" ++ U32.show(U32.mul(2, r)) ++ "' stroke-linecap='round' stroke-linejoin='round'/>")

# a picture's cover while drawing: tinted, outlined, and what is being drawn
def marks(+id: String, +i: Img, +os: List<&2, B.Op>, +color: String, +t: T, +lv: List<&2, B.P>, live: Bool) -> String:
  svg.open(img.w(i), img.h(i)) ++ svg.cover(id, os, color, sw.of(i), img.w(i), img.h(i), True{}) ++ Bool.pick(String, live, live.of(t.tool(t), rad(t, i), lv, sw.of(i)), "") ++ "</svg>"

# the fit as SVG's matrix(a b c d e f): (x, y) ↦ (a·x + c·y + e, b·x +
# d·y + f); here a = d = ax, b = ay, c = −ay
def matrix(+f: B.Fit) -> String:
  match f:
    case B.Fit{+ax, +ay, bx, by, o}:
      "matrix(" ++ F32.show(ax) ++ " " ++ F32.show(ay) ++ " " ++ F32.show(F32.sub(0.0, ay)) ++ " " ++ F32.show(ax) ++ " " ++ F32.show(bx) ++ " " ++ F32.show(by) ++ ")"

# Compare: over the canvas, what the reference's cover brings, fitted
# (scaled, turned, moved)

# the lines' width on the canvas: 1/600 of its longer side (3.5 pixels on
# a canvas 2100 high, as the lines drawn by hand on 12-05 were on theirs)
def lw.of(+i: Img) -> F32:
  F32.div(U32.to_f32(U32.max(img.w(i), img.h(i))), 600.0)

# a picture's lines, fitted onto the other picture (the reference's onto the
# canvas by the fit, the canvas's onto the reference by its inverse): their
# path data is in the pixels of the picture read w wide, so scaled by rw / w
# (and moved to the pixels' middles); the width is lw on the picture they
# are laid over; color: the reference's lines cyan, the canvas's pink
def lines.path(+d: String, +k: F32, +s: F32, +lw: F32, +color: String) -> String:
  "<path class='line' transform='scale(" ++ F32.show(k) ++ ") translate(0.5 0.5)' d='" ++ d ++ "' fill='none' stroke='" ++ color ++ "' stroke-width='" ++ F32.show(F32.div(lw, F32.max(F32.mul(s, k), 0.000001))) ++ "' stroke-linecap='round' stroke-linejoin='round'/>"

def lines.g(+ln: Ln, +f: B.Fit, +rw: U32, +lw: F32, +color: String) -> String:
  match ln:
    case LDone{d, +w, h}:
      "<g class='fitted lines' transform='" ++ matrix(f) ++ "'>" ++ lines.path(d, F32.div(U32.to_f32(rw), U32.to_f32(U32.max(w, 1))), B.fit.s(f), lw, color) ++ "</g>"
    case LBusy{}:
      "<g class='fitted' transform='" ++ matrix(f) ++ "'></g>"
    case LNone{}:
      "<g class='fitted' transform='" ++ matrix(f) ++ "'></g>"

def dim(+can: Img) -> String:
  "<rect class='dim' width='" ++ U32.show(img.w(can)) ++ "' height='" ++ U32.show(img.h(can)) ++ "' fill='#000' opacity='0.5'/>"

# what each way of comparing lays over the canvas (its own pixels):
# "lines", the canvas dimmed and the reference's lines over it, nothing
# else (the result: the covers are not shown, the user, 12-08); "ghost" and
# "diff", the reference cut to its cover (its opacity the page's --ghost);
# "outline", the canvas dimmed and the two covers' outlines (to check the
# fit)
def overlay.mode(+ref: Img, +can: Img, +br: List<&2, B.Op>, +bc: List<&2, B.Op>, +f: B.Fit, +ln: Ln, lines: Bool, outline: Bool) -> String:
  match lines outline:
    case True{} _:
      dim(can) ++ lines.g(ln, f, img.w(ref), lw.of(can), REF())
    case False{} True{}:
      dim(can) ++ svg.cover("o-can", bc, CAN(), sw.of(can), img.w(can), img.h(can), False{}) ++
      "<g class='fitted' transform='" ++ matrix(f) ++ "'>" ++ svg.cover("o-ref", br, REF(), F32.div(sw.of(can), B.fit.s(f)), img.w(ref), img.h(ref), False{}) ++ "</g>"
    case False{} False{}:
      "<g class='fitted' transform='" ++ matrix(f) ++ "'>" ++ svg.mask("cut", br) ++ "<image class='ghost' mask='url(#cut)' href='" ++ img.url(ref) ++ "' width='" ++ U32.show(img.w(ref)) ++ "' height='" ++ U32.show(img.h(ref)) ++ "'/></g>"

# the canvas, and what the way of comparing lays over it
def overlay.in(+ref: Img, +can: Img, +br: List<&2, B.Op>, +bc: List<&2, B.Op>, +f: B.Fit, +mode: String, +ln: Ln) -> String:
  "<image href='" ++ img.url(can) ++ "' width='" ++ U32.show(img.w(can)) ++ "' height='" ++ U32.show(img.h(can)) ++ "'/>" ++
  overlay.mode(ref, can, br, bc, f, ln, String.eq(mode, "lines"), String.eq(mode, "outline"))

def overlay(+ref: Img, +can: Img, +br: List<&2, B.Op>, +bc: List<&2, B.Op>, +f: B.Fit, +mode: String, +ln: Ln) -> String:
  svg.open(img.w(can), img.h(can)) ++ overlay.in(ref, can, br, bc, f, mode, ln) ++ "</svg>"

# The result the other way (the user, 12-11: "the same thing encaje already
# does, but inverted. I want a trace of the canvas over the reference
# picture"): the reference, dimmed, and over it the canvas's own lines
# (traced inside the canvas's cover), laid by the fit's inverse g, in the
# canvas's colour; in the reference's own pixels
def back.in(+ref: Img, +can: Img, +g: B.Fit, +lc: Ln) -> String:
  "<image href='" ++ img.url(ref) ++ "' width='" ++ U32.show(img.w(ref)) ++ "' height='" ++ U32.show(img.h(ref)) ++ "'/>" ++
  dim(ref) ++ lines.g(lc, g, img.w(can), lw.of(ref), CAN())

def back(+ref: Img, +can: Img, +g: B.Fit, +lc: Ln) -> String:
  svg.open(img.w(ref), img.h(ref)) ++ back.in(ref, can, g, lc) ++ "</svg>"

# The result as a file: the overlay as Compare shows it, at the canvas's own
# pixels. Its SVG has a size (a browser draws one without a size 300 × 150,
# or not at all), and what the page's CSS does to it is written into it (an
# SVG drawn as a picture sees none of the page's CSS): the reference's
# opacity on Ghost and Difference (gh, the page's --ghost), and on
# Difference its blending
def export.svg(+ref: Img, +can: Img, +br: List<&2, B.Op>, +bc: List<&2, B.Op>, +f: B.Fit, +mode: String, +ln: Ln, +gh: F32) -> String:
  "<svg xmlns='http://www.w3.org/2000/svg' width='" ++ U32.show(img.w(can)) ++ "' height='" ++ U32.show(img.h(can)) ++ "' viewBox='0 0 " ++ U32.show(img.w(can)) ++ " " ++ U32.show(img.h(can)) ++ "'>" ++
  "<style>.ghost{opacity:" ++ F32.show(gh) ++ Bool.pick(String, String.eq(mode, "diff"), ";mix-blend-mode:difference", "") ++ "}</style>" ++
  overlay.in(ref, can, br, bc, f, mode, ln) ++ "</svg>"

# the result the other way as a file: at the reference's own pixels
def export.svg.back(+ref: Img, +can: Img, +g: B.Fit, +lc: Ln) -> String:
  "<svg xmlns='http://www.w3.org/2000/svg' width='" ++ U32.show(img.w(ref)) ++ "' height='" ++ U32.show(img.h(ref)) ++ "' viewBox='0 0 " ++ U32.show(img.w(ref)) ++ " " ++ U32.show(img.h(ref)) ++ "'>" ++
  back.in(ref, can, g, lc) ++ "</svg>"

# its file's name: the way of comparing it shows
def export.name(+mode: String) -> String:
  "encaje-" ++ mode ++ ".png"

# the other way's file (the canvas's lines on the reference)
def export.name.back() -> String:
  "encaje-lines-reference.png"

# what stands between the pictures the host is asked for: U+001E (no SVG
# has it)
def RS() -> String:
  String.from_list([Chr{30}])

# Inputs
# ------

# Export (Compare): the result as picture files. The page's --ghost (the
# reference's opacity on Ghost and Difference, the slider's) is read first
# ("exg"); then the host draws the result's SVG at the canvas's own pixels
# as a PNG file and, on Lines, the result the other way at the reference's
# own pixels as another (encaje.js's "export"; its answer "exp"). Pressed
# again while it is being made: nothing
def ex.busy(+e: Ex) -> Bool:
  match e:
    case EBusy{}:
      True{}
    case ENone{}:
      False{}
    case EDone{fs, share}:
      False{}
    case EFail{}:
      False{}

def on.export.if(busy: Bool, s: S) -> S & W.Next:
  match busy:
    case True{}:
      (s, W.Keep{[]})
    case False{}:
      (s.ex(s, EBusy{}), W.Draw{[W.Measure{"exg", [W.QStyle{"--ghost"}]}]})

def on.export(+s: S) -> S & W.Next:
  on.export.if(ex.busy(s.exof(s)), s)

# the reference's opacity as the page has it (" 0.55"), as a number (0.55
# if it cannot be read)
def ghost.of(+v: String) -> F32:
  F32.clamp(Maybe.default(&2, F32, F32.read(String.trim(nth(W.fields(v), 0n))), 0.55), 0.0, 1.0)

# on Lines, the result the other way: RS, then "W H name svg" (the
# reference's own pixels; g: the fit's inverse)
def export.back(lines: Bool, +rf: Img, +cv: Img, +g: B.Fit, +lc: Ln) -> String:
  match lines:
    case True{}:
      RS() ++ U32.show(img.w(rf)) ++ " " ++ U32.show(img.h(rf)) ++ " " ++ export.name.back() ++ " " ++ export.svg.back(rf, cv, g, lc)
    case False{}:
      ""

# what the host is asked: its pictures, RS between them, each "W H name
# svg": the result as shown and, on Lines, the result the other way (none:
# no fit, nothing to draw)
def export.of(+rf: Img, +cv: Img, +br: List<&2, B.Op>, +bc: List<&2, B.Op>, +mode: String, +ls: Ls, +nd: Nd, +gh: F32, m: Maybe<&2, B.Fit>) -> Maybe<&2, String>:
  match m:
    case None{}:
      None{}
    case Some{+f}:
      Some{U32.show(img.w(cv)) ++ " " ++ U32.show(img.h(cv)) ++ " " ++ export.name(mode) ++ " " ++ export.svg(rf, cv, br, bc, fit.shown(f, nd, cv), mode, ls.r(ls), gh) ++ export.back(String.eq(mode, "lines"), rf, cv, B.fit.inv(fit.shown(f, nd, cv)), ls.c(ls))}

def fl.ln(+f: Fl) -> Ls:
  match f:
    case Fl{raw, qd, gb, g0, c0, cw, ch, ft, ln, nd, ex}:
      ln

def export.s(+s: S, +gh: F32) -> Maybe<&2, String>:
  match s:
    case S{st, +rf, +cv, +br, +bc, sd, pn, lv, +md, bz, no, tl, +fl}:
      export.of(rf, cv, br, bc, md, fl.ln(fl), fl.nd(fl), gh, fl.ft(fl))

def on.exg.ask(s: S, m: Maybe<&2, String>) -> S & W.Next:
  match m:
    case None{}:
      (s.ex(s, EFail{}), W.Draw{[]})
    case Some{+a}:
      (s, W.Keep{[W.Host{"exp", "export", a}]})

# (an export no longer asked for, the view changed meanwhile: nothing)
def on.exg.if(busy: Bool, +s: S, +v: String) -> S & W.Next:
  match busy:
    case False{}:
      (s, W.Keep{[]})
    case True{}:
      on.exg.ask(s, export.s(s, ghost.of(v)))

def on.exg(+s: S, +v: String) -> S & W.Next:
  on.exg.if(ex.busy(s.exof(s)), s, v)

def s.mdof(+s: S) -> String:
  match s:
    case S{st, rf, cv, br, bc, sd, pn, lv, +md, bz, no, tl, fl}:
      md

# made: a phone is offered its share sheet at once (it opens if the tap on
# Export is recent enough for the browser; if not, Share, a tap, opens it),
# anything else saves the files (their Save links, clicked: f0, and f1 when
# there are two, 0.4 s later, "save2": a browser takes two clicks at once
# as one download, WebKit measured 12-11)
def on.exp.offer(share: Bool, two: Bool, s: S) -> S & W.Next:
  match share two:
    case True{} _:
      (s, W.Draw{[W.Host{"shared", "share", ""}]})
    case False{} False{}:
      (s, W.Draw{[W.Click{".exp a.save.f0"}]})
    case False{} True{}:
      (s, W.Draw{[W.Click{".exp a.save.f0"}, W.After{"save2", 400}]})

# a file of the host's answer: "W H url" from its k-th field on
def xf.at(+fs: List<&2, String>, +k: Nat, +name: String) -> Xf:
  Xf{nth(fs, Nat.add(k, 2n)), name, u32.of(nth(fs, k)), u32.of(nth(fs, Nat.add(k, 1n)))}

# the files made, named as they were asked for: the result, then (two) the
# result the other way
def xfs.of(two: Bool, +fs: List<&2, String>, +mode: String) -> List<&2, Xf>:
  match two:
    case True{}:
      [xf.at(fs, 1n, export.name(mode)), xf.at(fs, 4n, export.name.back())]
    case False{}:
      [xf.at(fs, 1n, export.name(mode))]

def on.exp.got(ok: Bool, +two: Bool, +s: S, +fs: List<&2, String>) -> S & W.Next:
  match ok:
    case False{}:
      (s.ex(s, EFail{}), W.Draw{[]})
    case True{}:
      on.exp.offer(String.eq(nth(fs, 0n), "1"), two, s.ex(s, EDone{xfs.of(two, fs, s.mdof(s)), String.eq(nth(fs, 0n), "1")}))

# the host's answer: "share W H url", and " W H url" again when two
# pictures were asked for (share: 1 if this device's share sheet takes the
# files and its pointer is a finger; each file made: its size and its
# object URL), or "fail"
def exp.ok(+fs: List<&2, String>) -> Bool:
  Bool.and(U32.is_ne(u32.of(nth(fs, 1n)), 0), String.starts_with(nth(fs, 3n), "blob:"))

def on.exp.if(busy: Bool, +s: S, +v: String) -> S & W.Next:
  match busy:
    case False{}:
      (s, W.Keep{[]})
    case True{}:
      on.exp.got(exp.ok(String.split(v, Chr{32})), String.starts_with(nth(String.split(v, Chr{32}), 6n), "blob:"), s, String.split(v, Chr{32}))

def on.exp(+s: S, +v: String) -> S & W.Next:
  on.exp.if(ex.busy(s.exof(s)), s, v)

def on.start(s: S) -> S & W.Next:
  (s, W.Draw{[W.Host{"img", "images", ""}, W.listen("down", W.SDoc{}, "pointerdown", ptr.qs()), W.listen("move", W.SDoc{}, "pointermove", ptr.qs()), W.listen("up", W.SDoc{}, "pointerup", []), W.listen("cancel", W.SDoc{}, "pointercancel", []), W.SetVar{"--ghost", "0.55"}]})

def draw(s: S) -> S & W.Next:
  (s, W.Draw{[]})

type Msg is Data:
  MStart{}
  MImg{+v: String}
  MGo{+k: U32}
  MSide{+k: U32}
  MDown{+v: String}
  MMove{+v: String}
  MUp{}
  MUndo{}
  MClear{}
  MGhost{+v: String}
  MMode{+m: String}
  MTool{+k: U32}
  MSize{+v: String}
  MSnapOn{}
  MSnap{+v: String}
  MLines{+v: String}
  MLinesC{+v: String}
  MNAcross{+v: String}
  MNDown{+v: String}
  MNSize{+v: String}
  MNTurn{+v: String}
  MNReset{}
  MFlat{}
  MRecorner{}
  MCw{+v: String}
  MCh{+v: String}
  MExport{}
  MExGhost{+v: String}
  MExp{+v: String}
  MSave2{}
  MDemo{}
  MOther{}

# (the rest is a thunk: Bend's JavaScript is strict)
def msg.if(hit: Bool, +m: Msg, more: Unit -> Msg) -> Msg:
  match hit:
    case True{}:
      m
    case False{}:
      more(Unit{})

def msg.of(+tag: String, +v: String) -> Msg:
  msg.if(String.eq(tag, "move"), MMove{v}, u =>
  msg.if(String.eq(tag, "down"), MDown{v}, u =>
  msg.if(Bool.or(String.eq(tag, "up"), String.eq(tag, "cancel")), MUp{}, u =>
  msg.if(String.eq(tag, "start"), MStart{}, u =>
  msg.if(String.eq(tag, "img"), MImg{v}, u =>
  msg.if(String.eq(tag, "snap"), MSnap{v}, u =>
  msg.if(String.eq(tag, "lines"), MLines{v}, u =>
  msg.if(String.eq(tag, "linesc"), MLinesC{v}, u =>
  msg.if(String.eq(tag, "nacross"), MNAcross{v}, u =>
  msg.if(String.eq(tag, "ndown"), MNDown{v}, u =>
  msg.if(String.eq(tag, "nsize"), MNSize{v}, u =>
  msg.if(String.eq(tag, "nturn"), MNTurn{v}, u =>
  msg.if(String.eq(tag, "nreset"), MNReset{}, u =>
  msg.if(String.starts_with(tag, "go:"), MGo{u32.of(String.drop(tag, 3n))}, u =>
  msg.if(String.starts_with(tag, "side:"), MSide{u32.of(String.drop(tag, 5n))}, u =>
  msg.if(String.starts_with(tag, "tool:"), MTool{u32.of(String.drop(tag, 5n))}, u =>
  msg.if(String.eq(tag, "size"), MSize{v}, u =>
  msg.if(String.eq(tag, "snapon"), MSnapOn{}, u =>
  msg.if(String.eq(tag, "undo"), MUndo{}, u =>
  msg.if(String.eq(tag, "clear"), MClear{}, u =>
  msg.if(String.eq(tag, "ghost"), MGhost{v}, u =>
  msg.if(String.eq(tag, "flat"), MFlat{}, u =>
  msg.if(String.eq(tag, "recorner"), MRecorner{}, u =>
  msg.if(String.eq(tag, "cw"), MCw{v}, u =>
  msg.if(String.eq(tag, "ch"), MCh{v}, u =>
  msg.if(String.eq(tag, "export"), MExport{}, u =>
  msg.if(String.eq(tag, "exg"), MExGhost{v}, u =>
  msg.if(String.eq(tag, "exp"), MExp{v}, u =>
  msg.if(String.eq(tag, "save2"), MSave2{}, u =>
  msg.if(String.eq(tag, "demo"), MDemo{}, u =>
  msg.if(String.starts_with(tag, "mode:"), MMode{String.drop(tag, 5n)}, u => MOther{})))))))))))))))))))))))))))))))

def apply(s: S, m: Msg) -> S & W.Next:
  match m:
    case MStart{}:
      on.start(s)
    case MImg{v}:
      on.pic(s, v)
    case MDemo{}:
      on.demo(s)
    case MGo{k}:
      on.go(s, k)
    case MSide{k}:
      draw(s.side(s, k))
    case MDown{v}:
      on.down(s, v)
    case MMove{v}:
      on.move(s, v)
    case MUp{}:
      on.up(s)
    case MUndo{}:
      draw(on.undo(s))
    case MClear{}:
      draw(on.clear(s))
    case MGhost{+v}:
      (s.ex(s, ENone{}), W.Draw{[W.SetVar{"--ghost", v}]})
    case MMode{m}:
      draw(s.mode(s, m))
    case MTool{k}:
      draw(s.tool(s, k))
    case MSize{v}:
      draw(s.size(s, u32.of(v)))
    case MSnapOn{}:
      draw(s.snap(s))
    case MSnap{v}:
      draw(on.snap(s, v))
    case MLines{v}:
      on.lines(s, v)
    case MLinesC{v}:
      draw(on.linesc(s, v))
    case MNAcross{v}:
      draw(on.nacross(s, v))
    case MNDown{v}:
      draw(on.ndown(s, v))
    case MNSize{v}:
      draw(on.nsize(s, v))
    case MNTurn{v}:
      draw(on.nturn(s, v))
    case MNReset{}:
      draw(s.nd(s, nd.none()))
    case MFlat{}:
      on.flat(s)
    case MRecorner{}:
      draw(s.note(s.img(s, False{}, img.none()), "Moving the corners starts the canvas's outline again."))
    case MCw{v}:
      draw(s.csize(s, True{}, v))
    case MCh{v}:
      draw(s.csize(s, False{}, v))
    case MExport{}:
      on.export(s)
    case MExGhost{v}:
      on.exg(s, v)
    case MExp{v}:
      on.exp(s, v)
    case MSave2{}:
      # the second file's Save link (no such link by now: nothing)
      (s, W.Keep{[W.Click{".exp a.save.f1"}]})
    case MOther{}:
      (s, W.Keep{[]})

def update(s: S, i: W.Input) -> S & W.Next:
  match i:
    case W.Input{at, +tag, +v}:
      apply(s, msg.of(tag, v))

# The view
# --------

def btn(+tag: String, +cls: String, +label: String) -> W.Html:
  W.el("button", [W.Prop{"type", "button"}, W.cls(cls), W.On{"click", tag}], [W.text(label)])

def btn.if(on: Bool, +tag: String, +cls: String, +label: String) -> W.Html:
  match on:
    case True{}:
      btn(tag, cls, label)
    case False{}:
      W.el("button", [W.Prop{"type", "button"}, W.cls(cls), W.Prop{"disabled", "true"}], [W.text(label)])

# a file input behind a label that looks like a button: the camera (cam) or
# the library
def picker(+slot: String, cam: Bool, +cls: String, +label: String, +icon: String) -> W.Html:
  W.el("label", [W.cls("pick " ++ cls)],
    [W.el("input", Bool.pick(List<&2, W.Attr>, cam,
        [W.Prop{"type", "file"}, W.Prop{"accept", "image/*"}, W.Prop{"capture", "environment"}, W.Prop{"data-slot", slot}],
        [W.Prop{"type", "file"}, W.Prop{"accept", "image/*"}, W.Prop{"data-slot", slot}]), []),
     W.el("span", [W.cls("ic")], [W.text(icon)]),
     W.el("span", [], [W.text(label)])])

# the default picture of a slot (web/default/ref.jpg, can.jpg: the reference
# and the canvas the page is used with most): a button the shim answers by
# reading data-src as it would a chosen file
def preset(+slot: String, +file: String, +label: String) -> W.Html:
  W.el("button", [W.Prop{"type", "button"}, W.cls("pick preset"), W.Prop{"data-slot", slot}, W.Prop{"data-src", "default/" ++ file}],
    [W.el("span", [W.cls("ic")], [W.text("★")]),
     W.el("span", [], [W.text(label)])])

def nav.item(+cur: U32, +k: U32, on: Bool, +label: String) -> W.Html:
  W.el("li", [W.cls(Bool.pick(String, U32.is_eq(cur, k), "on", Bool.pick(String, U32.is_lt(k, cur), "done", "")))],
    [btn.if(on, "go:" ++ U32.show(k), "navb", U32.show(k) ++ "  " ++ label)])

def nav(+st: U32, +hasr: Bool, +hasc: Bool, +covered: Bool) -> W.Html:
  W.el("ol", [W.cls("steps")],
    [nav.item(st, 1, True{}, "Reference"),
     nav.item(st, 2, hasr, "Canvas"),
     nav.item(st, 3, Bool.and(hasr, hasc), "Outline"),
     nav.item(st, 4, Bool.and(Bool.and(hasr, hasc), covered), "Compare")])

def head(+st: U32, +hasr: Bool, +hasc: Bool, +covered: Bool) -> W.Html:
  W.el("header", [W.cls("top")],
    [W.el("div", [W.cls("brand")],
      [W.el("h1", [], [W.text("encaje")]),
       W.el("p", [], [W.text("Check your drawing's proportions against its reference.")])]),
     nav(st, hasr, hasc, covered)])

def note(+n: String) -> W.Html:
  W.el("p", [W.cls(Bool.pick(String, String.eq(n, ""), "note off", "note")), W.Prop{"role", "status"}], [W.text(n)])

# Steps 1 and 2: a picture, taken or chosen (file: the slot's default)
def photo.empty(+slot: String, +file: String, +busy: Bool, +title: String, +tip: String) -> W.Html:
  W.el("div", [W.cls(Bool.pick(String, busy, "drop busy", "drop"))],
    [W.el("h2", [], [W.text(title)]),
     W.el("p", [W.cls("tip")], [W.text(tip)]),
     W.el("div", [W.cls("picks")],
       [picker(slot, True{}, "primary", "Take a photo", "◉"),
        picker(slot, False{}, "", "Choose a picture", "▤"),
        preset(slot, file, "Use the default")]),
     W.el("p", [W.cls("wait")], [W.text("Reading the picture…")])])

# the picture, and what to do: other buttons (more), then the next step
def photo.full(+slot: String, +file: String, +i: Img, +busy: Bool, +title: String, +dims: String, more: List<&2, W.Html>, +next: U32, +next_label: String) -> W.Html:
  W.el("div", [W.cls(Bool.pick(String, busy, "shot busy", "shot"))],
    [W.el("h2", [], [W.text(title)]),
     W.el("div", [W.cls("frame")], [W.el("img", [W.Prop{"src", img.url(i)}, W.Prop{"alt", title}], [])]),
     W.el("p", [W.cls("dims")], [W.text(U32.show(img.w(i)) ++ " × " ++ U32.show(img.h(i)) ++ " px" ++ dims)]),
     W.el("div", [W.cls("picks")],
       List.append(&2, W.Html, more,
       [picker(slot, True{}, "", "Retake", "◉"),
        picker(slot, False{}, "", "Choose another", "▤"),
        preset(slot, file, "Default"),
        btn("go:" ++ U32.show(next), "primary", next_label)]))])

def photo.step.go(+slot: String, +file: String, +i: Img, +busy: Bool, +title: String, +tip: String, +next: U32, +next_label: String, has: Bool) -> W.Html:
  match has:
    case False{}:
      photo.empty(slot, file, busy, title, tip)
    case True{}:
      photo.full(slot, file, i, busy, title, "", [], next, next_label)

def photo.step(+slot: String, +file: String, +i: Img, +busy: Bool, +title: String, +tip: String, +next: U32, +next_label: String) -> W.Html:
  photo.step.go(slot, file, i, busy, title, tip, next, next_label, img.has(i))

# under the first step: the default result, one press away (on.demo)
def demo.view() -> W.Html:
  W.el("div", [W.cls("demo")],
    [W.el("p", [], [W.text("Or see what it gives first: the default reference and canvas, outlined already, compared both ways.")]),
     btn("demo", "", "See the default result →")])

def first.step(+rf: Img, +busy: String) -> W.Html:
  W.el("div", [W.cls("first")],
    [photo.step("ref", "ref.jpg", rf, String.eq(busy, "ref"), "The reference", "Photograph your model or the picture you are copying, or choose one from your library.", 2, "Next: the canvas →"),
     demo.view()])

# Step 3: the outlines. A picture shows whole, at most --tall high (a finger
# on it draws, so the page cannot scroll it into view): its width is the
# pane's, or --tall times its width over its height if less
def aspect(+i: Img) -> String:
  F32.show(F32.div(U32.to_f32(img.w(i)), U32.to_f32(U32.max(img.h(i), 1))))

def pane(+slot: String, +i: Img, +on: Bool, +marks_svg: String) -> W.Html:
  W.el("div", [W.cls(Bool.pick(String, on, "pane on", "pane")), W.Prop{"data-pane", slot}],
    [W.el("div", [W.cls("zoomer"), W.Prop{"style", "width:min(100%, calc(var(--tall) * " ++ aspect(i) ++ "))"}],
      [W.el("img", [W.Prop{"id", "photo-" ++ slot}, W.Prop{"src", img.url(i)}, W.Prop{"alt", Bool.pick(String, String.eq(slot, "ref"), "Reference", "Canvas")}, W.Prop{"draggable", "false"}], []),
       W.HRaw{"div", "", [W.cls("marks")], marks_svg}])])

# Step 2: the canvas. Its photo as taken, with its corners to drag; once
# straightened, the canvas as it will be outlined

def dec(+x: F32, +k: F32) -> String:
  F32.show(F32.div(F32.round(F32.mul(x, k)), k))

# a corner: a ring (filled more while held) and a dot at its middle
def handle(+p: B.P, +r: F32, +sw: F32, held: Bool) -> String:
  match p:
    case B.P{+x, +y}:
      "<circle class='corner' cx='" ++ U32.show(x) ++ "' cy='" ++ U32.show(y) ++ "' r='" ++ F32.show(r) ++ "' fill='" ++ Bool.pick(String, held, "rgba(255,210,63,.45)", "rgba(255,210,63,.18)") ++ "' stroke='#ffd23f' stroke-width='" ++ F32.show(sw) ++ "'/><circle cx='" ++ U32.show(x) ++ "' cy='" ++ U32.show(y) ++ "' r='" ++ F32.show(sw) ++ "' fill='#ffd23f'/>"

def handles(qs: List<&2, B.P>, +r: F32, +sw: F32, +k: U32, +held: U32) -> String:
  match qs:
    case Nil{}:
      ""
    case Con{+p, t}:
      handle(p, r, sw, U32.is_eq(k, held)) ++ handles(t, r, sw, (k + 1 : U32), held)

# the photo with the corners: outside them dimmed, their four sides, and
# the corners themselves
def corners.svg(+i: Img, +qs: List<&2, B.P>, +held: U32) -> String:
  svg.open(img.w(i), img.h(i)) ++
  "<path d='M0 0 H" ++ U32.show(img.w(i)) ++ " V" ++ U32.show(img.h(i)) ++ " H0 Z " ++ B.path(qs) ++ "' fill='#000' fill-opacity='0.5' fill-rule='evenodd'/>" ++
  "<path class='quad' d='" ++ B.path(qs) ++ "' fill='none' stroke='#ffd23f' stroke-width='" ++ F32.show(F32.mul(0.6, sw.of(i))) ++ "' stroke-linejoin='round'/>" ++
  handles(qs, F32.mul(9.0, sw.of(i)), F32.mul(0.6, sw.of(i)), 1, held) ++ "</svg>"

# what the corners give: the canvas's shape, from the photo or as typed
def seen.say(m: Maybe<&2, F.Flat>, +k: F32) -> String:
  match m:
    case None{}:
      "Those corners don't make a four-sided shape: put each dot on one corner of the canvas."
    case Some{F.Flat{w, h, mm, +seen}}:
      Bool.pick(String, F32.is_gt(k, 0.0),
        "It will be straightened to that size: " ++ dec(k, 100.0) ++ " times as wide as it is tall (the photo says " ++ dec(seen, 100.0) ++ ").",
        "From the photo the canvas is " ++ dec(seen, 100.0) ++ " times as wide as it is tall. If you know its size, give it: the photo alone can be off by a little.")

def size.in(+tag: String, +ph: String, +v: String) -> W.Html:
  W.el("input", [W.Prop{"type", "number"}, W.Prop{"inputmode", "decimal"}, W.Prop{"min", "0"}, W.Prop{"step", "any"}, W.Prop{"placeholder", ph}, W.Prop{"aria-label", "The canvas's " ++ ph}, W.Prop{"data-size", tag}, W.Once{"value", v}, W.On{"input", tag}], [])

def corners.view(+fl: Fl, +busy: String) -> W.Html:
  match fl:
    case Fl{+raw, +qd, +gb, g0, c0, +cw, +ch, ft, ln, nd, ex}:
      W.el("section", [W.cls(Bool.pick(String, String.eq(busy, ""), "pins blobs corners", "pins blobs corners busy"))],
        [W.el("h2", [], [W.text("Your canvas: its corners")]),
         W.el("p", [W.cls("say")], [W.text("Drag the four dots onto the canvas's corners, where the painting ends. The photo is then straightened, so the canvas is a true rectangle however the photo was taken.")]),
         W.el("div", [W.cls("panes")], [pane("raw", raw, True{}, corners.svg(raw, qd, gb))]),
         W.el("div", [W.cls("cm")],
           [W.el("span", [], [W.text("The canvas's size, if you know it (any unit)")]),
            W.el("div", [W.cls("cmrow")], [size.in("cw", "width", cw), W.el("span", [], [W.text("×")]), size.in("ch", "height", ch)]),
            W.el("small", [W.cls("seen")], [W.text(seen.say(F.flat(qd, img.w(raw), img.h(raw), size.k(cw, ch)), size.k(cw, ch)))])]),
         W.el("div", [W.cls("bar")],
           [picker("raw", True{}, "", "Retake", "◉"),
            picker("raw", False{}, "", "Choose another", "▤"),
            preset("raw", "can.jpg", "Default"),
            btn("flat", "primary", "Straighten →")]),
         W.el("p", [W.cls("wait")], [W.text(Bool.pick(String, String.eq(busy, "can"), "Straightening…", "Reading the picture…"))])])

def canvas.go(+cv: Img, +fl: Fl, +busy: String, has_raw: Bool, has_can: Bool) -> W.Html:
  match has_raw has_can:
    case False{} _:
      photo.empty("raw", "can.jpg", String.eq(busy, "raw"), "Your canvas", "Photograph your canvas from in front, all four of its corners in the photo, in even light.")
    case True{} False{}:
      corners.view(fl, busy)
    case True{} True{}:
      photo.full("raw", "can.jpg", cv, String.eq(busy, "raw"), "Your canvas, straightened", ", straightened", [btn("recorner", "", "Move the corners")], 3, "Next: outline →")

def canvas.step(+cv: Img, +fl: Fl, +busy: String) -> W.Html:
  canvas.go(cv, fl, busy, img.has(fl.raw(fl)), img.has(cv))

# a picture's tab (phones: one picture shows at a time); go: the way on,
# the other picture's tab once the one shown has its outline and it not
# (it stands out: it sits just over the picture, where the eye is)
def tab(+side: U32, +k: U32, +label: String, +n: U32, +go: Bool) -> W.Html:
  W.el("button", [W.Prop{"type", "button"}, W.cls(Bool.pick(String, U32.is_eq(side, k), "tab on", Bool.pick(String, go, "tab go", "tab"))), W.On{"click", "side:" ++ U32.show(k)}], [W.text(label ++ Bool.pick(String, U32.is_eq(n, 0), Bool.pick(String, go, " →", ""), " ✓"))])

def tool.btn(+cur: U32, +k: U32, +label: String) -> W.Html:
  W.el("button", [W.Prop{"type", "button"}, W.cls(Bool.pick(String, U32.is_eq(cur, k), "tab on", "tab")), W.Prop{"data-tool", U32.show(k)}, W.On{"click", "tool:" ++ U32.show(k)}], [W.text(label)])

# the tools: loop, brush +, brush −; the brush's size (brushes only); snap
def tools.view(+t: T) -> W.Html:
  W.el("div", [W.cls("tabs tool")],
    [tool.btn(t.tool(t), 0, "Loop"),
     tool.btn(t.tool(t), 1, "Brush +"),
     tool.btn(t.tool(t), 2, "Brush −")])

def size.view(+t: T) -> W.Html:
  W.el("label", [W.cls(Bool.pick(String, U32.is_eq(t.tool(t), 0), "size off", "size"))],
    [W.el("span", [], [W.text("Size")]),
     W.el("input", [W.Prop{"type", "range"}, W.Prop{"min", "4"}, W.Prop{"max", "120"}, W.Prop{"step", "1"}, W.Once{"value", "20"}, W.On{"input", "size"}], [])])

def snap.view(+t: T) -> W.Html:
  W.el("button", [W.Prop{"type", "button"}, W.cls(Bool.pick(String, t.snap(t), "snap on", "snap")), W.Prop{"aria-pressed", Bool.pick(String, t.snap(t), "true", "false")}, W.On{"click", "snapon"}], [W.text(Bool.pick(String, t.snap(t), "Snap to edges ✓", "Snap to edges"))])

def side.other(+side: U32) -> U32:
  Bool.pick(U32, is_ref(side), 1, 0)

# (nothing above the pictures changes while a loop is drawn: the page would
# move under the finger)
def outline.say(+side: U32, +nr: U32, +nc: U32) -> String:
  Bool.pick(String, U32.is_eq(Bool.pick(U32, is_ref(side), nr, nc), 0),
    "Draw one closed loop round the whole subject on the " ++ side.name(side) ++ ". It goes onto the picture's edges as you lift your finger; then touch it up with the brush.",
  Bool.pick(String, U32.is_eq(Bool.pick(U32, is_ref(side), nc, nr), 0),
    "The " ++ side.name(side) ++ " has its outline. Now the same subject on the " ++ side.name(side.other(side)) ++ ".",
    "Touch up with the brush (+ adds, − takes away), add loops, or compare. Undo takes the last loop or stroke away."))

# what the outline step says: what just happened (the note: a slip, the
# loops counted, ...), else what to do. It is said here, at the top of the
# card, by the pictures: the page's note, above the card, is scrolled off a
# phone's screen once the picture is in view (the user, 12-08: "I got to
# that screen and couldn't get to the next step")
def outline.told(+no: String, +side: U32, +nr: U32, +nc: U32) -> String:
  Bool.pick(String, String.eq(no, ""), outline.say(side, nr, nc), no)

# the way on: both outlined, Compare; the picture shown outlined and the
# other not, on to the other (a phone shows one picture at a time: the
# tabs alone were too easily missed); else Compare, not yet
def outline.next(+side: U32, +nr: U32, +nc: U32) -> W.Html:
  Bool.pick(W.Html, Bool.and(U32.is_ne(nr, 0), U32.is_ne(nc, 0)),
    btn("go:4", "primary", "Compare →"),
  Bool.pick(W.Html, U32.is_ne(Bool.pick(U32, is_ref(side), nr, nc), 0),
    btn("side:" ++ U32.show(side.other(side)), "primary next", "Next: the " ++ side.name(side.other(side)) ++ " →"),
    btn.if(False{}, "go:4", "primary", "Compare →")))

def outline.view(+rf: Img, +cv: Img, +br: List<&2, B.Op>, +bc: List<&2, B.Op>, +side: U32, +pen: U32, +lv: List<&2, B.P>, +t: T, +no: String) -> W.Html:
  W.el("section", [W.cls("pins blobs")],
    [W.el("p", [W.cls("say"), W.Prop{"role", "status"}], [W.text(outline.told(no, side, ops.n(br), ops.n(bc)))]),
     W.el("div", [W.cls("tools")],
       [W.el("div", [W.cls("tabs sides")], [tab(side, 0, "Reference", ops.n(br), Bool.and(U32.is_ne(ops.n(bc), 0), U32.is_eq(ops.n(br), 0))), tab(side, 1, "Canvas", ops.n(bc), Bool.and(U32.is_ne(ops.n(br), 0), U32.is_eq(ops.n(bc), 0)))]),
        tools.view(t),
        size.view(t),
        snap.view(t)]),
     W.el("div", [W.cls("panes")],
       [pane("ref", rf, is_ref(side), marks("m-ref", rf, br, REF(), t, lv, U32.is_eq(pen, 1))),
        pane("can", cv, Bool.not(is_ref(side)), marks("m-can", cv, bc, CAN(), t, lv, U32.is_eq(pen, 2)))]),
     W.el("div", [W.cls("bar")],
       [btn.if(U32.is_ne(ops.n(Bool.pick(List<&2, B.Op>, is_ref(side), br, bc)), 0), "undo", "", "Undo"),
        btn.if(U32.is_ne(ops.n(Bool.pick(List<&2, B.Op>, is_ref(side), br, bc)), 0), "clear", "", "Clear"),
        outline.next(side, ops.n(br), ops.n(bc))])])

# Step 4: compare
def mode.btn(+cur: String, +m: String, +label: String) -> W.Html:
  W.el("button", [W.Prop{"type", "button"}, W.cls(Bool.pick(String, String.eq(cur, m), "tab on", "tab")), W.On{"click", "mode:" ++ m}], [W.text(label)])

def legend(+color: String, +label: String) -> W.Html:
  W.el("span", [W.cls("key"), W.Prop{"style", "--c:" ++ color}], [W.text(label)])

# the turn, in words (none under a twentieth of a degree)
def turn.say(+f: B.Fit) -> String:
  Bool.pick(String, F32.is_lt(F32.abs(B.fit.deg(f)), 0.05), "", ", turned " ++ dec(F32.abs(B.fit.deg(f)), 10.0) ++ "° " ++ Bool.pick(String, F32.is_gt(B.fit.deg(f), 0.0), "clockwise", "anticlockwise"))

def ln.busy(+ln: Ln) -> Bool:
  match ln:
    case LBusy{}:
      True{}
    case LDone{d, w, h}:
      False{}
    case LNone{}:
      False{}

# the share of the canvas's cover that the fitted reference's covers
# (the fit as moved by hand)
def share(+f: B.Fit, +br: List<&2, B.Op>, +bc: List<&2, B.Op>) -> F32:
  F32.div(B.ov(B.rows(bc), B.pres.fit(f, br)), F32.max(B.cov.area(B.cover(bc)), 1.0))

# what Lines says: the result both ways (or what is being traced: the
# reference's lines first, then the canvas's)
def lines.say(+f: B.Fit, +ls: Ls) -> String:
  Bool.pick(String, ln.busy(ls.r(ls)),
    "Tracing the reference's lines…",
  Bool.pick(String, ln.busy(ls.c(ls)),
    "Tracing your canvas's lines…",
    "Both ways, by one fit: the reference's own lines, scaled to your canvas" ++ turn.say(f) ++ " and laid over it (cyan), and your canvas's own lines laid over the reference (pink). Where your painting's lines part from the reference's, the proportions differ."))

# what Compare says: of the covers, or of the lines (or that they are
# being traced)
def compare.say(outline: Bool, lines: Bool, +f: B.Fit, +br: List<&2, B.Op>, +bc: List<&2, B.Op>, +ls: Ls) -> String:
  match outline lines:
    case True{} _:
      "The reference's outline, scaled to the same area as yours" ++ turn.say(f) ++ " and centred on it. They share " ++ dec(F32.mul(100.0, share(f, br, bc)), 10.0) ++ "% of their area; where they part, the proportions differ."
    case False{} True{}:
      lines.say(f, ls)
    case False{} False{}:
      Bool.pick(String, ln.busy(ls.r(ls)),
        "Tracing the reference's lines…",
        "The reference's own lines, scaled to your canvas" ++ turn.say(f) ++ " and laid over it. Where your painting's lines part from the cyan ones, the proportions differ.")

# moving the lines by hand: a drag on the picture, and two sliders
def nd.ks(+n: Nd) -> F32:
  match n:
    case Nd{dx, dy, ks, kt, held, gx, gy, ox, oy}:
      ks

def nd.kt(+n: Nd) -> F32:
  match n:
    case Nd{dx, dy, ks, kt, held, gx, gy, ox, oy}:
      kt

# the move in percent of the canvas's width (across) or height (down)
def nd.pa(+n: Nd, +w: F32) -> F32:
  match n:
    case Nd{dx, dy, ks, kt, held, gx, gy, ox, oy}:
      F32.div(F32.mul(100.0, dx), F32.max(w, 1.0))

def nd.pd(+n: Nd, +h: F32) -> F32:
  match n:
    case Nd{dx, dy, ks, kt, held, gx, gy, ox, oy}:
      F32.div(F32.mul(100.0, dy), F32.max(h, 1.0))

def knob(+label: String, +tag: String, +lo: String, +hi: String, +v: F32, +shown: String) -> W.Html:
  W.el("label", [W.cls("knob")],
    [W.el("span", [], [W.text(label)]),
     W.el("input", [W.Prop{"type", "range"}, W.Prop{"min", lo}, W.Prop{"max", hi}, W.Prop{"step", "0.1"}, W.Prop{"value", F32.show(v)}, W.Prop{"data-knob", tag}, W.On{"input", tag}], []),
     W.el("output", [], [W.text(shown)])])

def nudge.view(+n: Nd, +cv: Img) -> W.Html:
  W.el("div", [W.cls("nudge")],
    [W.el("p", [W.cls("tip")], [W.text("Not where you want them? Move, size or turn the lines until one feature sits on its own (eyes on eyes). With a mouse, drag a picture. Both pictures move as one: they share the fit.")]),
     knob("Across", "nacross", "-10", "10", nd.pa(n, U32.to_f32(img.w(cv))), dec(nd.pa(n, U32.to_f32(img.w(cv))), 10.0) ++ "%"),
     knob("Down", "ndown", "-10", "10", nd.pd(n, U32.to_f32(img.h(cv))), dec(nd.pd(n, U32.to_f32(img.h(cv))), 10.0) ++ "%"),
     knob("Size", "nsize", "90", "110", F32.mul(100.0, nd.ks(n)), dec(F32.mul(100.0, nd.ks(n)), 10.0) ++ "%"),
     knob("Turn", "nturn", "-10", "10", nd.kt(n), dec(nd.kt(n), 10.0) ++ "°"),
     btn("nreset", "", "Reset")])

def compare.keys(+mode: String) -> List<&2, W.Html>:
  Bool.pick(List<&2, W.Html>, String.eq(mode, "outline"), [legend(REF(), "reference"), legend(CAN(), "your canvas")],
  Bool.pick(List<&2, W.Html>, String.eq(mode, "lines"), [legend(REF(), "the reference's lines"), legend(CAN(), "your canvas's lines")], [legend(REF(), "the reference's lines")]))

# Export, and once the file is made, Save (a link to it, the browser's own
# download) and, where the device's share sheet takes it, Share (encaje.js
# answers the tap: the sheet opens only within one)
def save.link(+url: String, +name: String, +cls: String, +label: String) -> W.Html:
  W.el("a", [W.cls("save " ++ cls), W.Prop{"href", url}, W.Prop{"download", name}], [W.text(label)])

def export.said(+name: String, +w: U32, +h: U32, +more: String) -> W.Html:
  W.el("p", [W.cls("exsay"), W.Prop{"role", "status"}], [W.text(more ++ name ++ ", " ++ U32.show(w) ++ " × " ++ U32.show(h) ++ " px")])

# a file's Save link (class f0, f1: its place among the files) and what is
# said of it
def xf.save(+x: Xf, +k: U32, +cls: String, +label: String) -> W.Html:
  match x:
    case Xf{+url, +name, w, h}:
      save.link(url, name, "f" ++ U32.show(k) ++ " " ++ cls, label)

def xf.said(+x: Xf, +more: String) -> W.Html:
  match x:
    case Xf{url, +name, +w, +h}:
      export.said(name, w, h, more)

# one file: Save (saved at once: Save again); two (Lines, the result both
# ways): one each, named by the picture underneath
def save.label(+n: U32, +k: U32, share: Bool) -> String:
  Bool.pick(String, U32.is_eq(n, 1), Bool.pick(String, share, "Save", "Save again"),
    Bool.pick(String, U32.is_eq(k, 0), "Save: on the canvas", "Save: on the reference"))

def saves(fs: List<&2, Xf>, +n: U32, +k: U32, +share: Bool) -> List<&2, W.Html>:
  match fs:
    case Nil{}:
      Nil{}
    case Con{+x, t}:
      xf.save(x, k, Bool.pick(String, share, "", "primary"), save.label(n, k, share)) <> saves(t, n, (k + 1 : U32), share)

def saids(fs: List<&2, Xf>, +more: String) -> List<&2, W.Html>:
  match fs:
    case Nil{}:
      Nil{}
    case Con{+x, t}:
      xf.said(x, more) <> saids(t, more)

# the Save links; where the share sheet takes the files, Share (one tap for
# them all); then what is said of each
def export.done(+share: Bool, +fs: List<&2, Xf>) -> List<&2, W.Html>:
  List.append(&2, W.Html, saves(fs, U32.from_nat(List.length(&2, Xf, fs)), 0, share),
    List.append(&2, W.Html,
      Bool.pick(List<&2, W.Html>, share, [W.el("button", [W.Prop{"type", "button"}, W.cls("primary"), W.Prop{"data-share", "1"}], [W.text("Share…")])], []),
      saids(fs, Bool.pick(String, share, "", "Saved: "))))

def export.items(+e: Ex) -> List<&2, W.Html>:
  match e:
    case ENone{}:
      [btn("export", "primary", "Export")]
    case EBusy{}:
      [btn.if(False{}, "export", "primary", "Making the picture…")]
    case EFail{}:
      [btn("export", "primary", "Export"), W.el("p", [W.cls("exsay"), W.Prop{"role", "status"}], [W.text("The picture could not be made. Try again?")])]
    case EDone{+fs, +share}:
      export.done(share, fs)

def export.view(+e: Ex) -> W.Html:
  W.el("div", [W.cls("exp")], export.items(e))

# the result on the canvas: the canvas, and what the way of comparing lays
# over it
def view.pane(+rf: Img, +cv: Img, +br: List<&2, B.Op>, +bc: List<&2, B.Op>, +f: B.Fit, +mode: String, +lr: Ln) -> W.Html:
  W.el("div", [W.cls("pane on view " ++ mode), W.Prop{"data-pane", "view"}, W.Prop{"style", "width:min(100%, calc(var(--tall) * " ++ aspect(cv) ++ "))"}],
    [W.el("img", [W.Prop{"src", img.url(cv)}, W.Prop{"alt", "Canvas"}, W.Prop{"draggable", "false"}], []),
     W.HRaw{"div", "", [W.cls("marks")], overlay(rf, cv, br, bc, f, mode, lr)}])

# the result the other way: the reference, and the canvas's lines over it
# (g: the fit's inverse)
def rear.pane(+rf: Img, +cv: Img, +g: B.Fit, +lc: Ln) -> W.Html:
  W.el("div", [W.cls("pane on rear"), W.Prop{"data-pane", "rear"}, W.Prop{"style", "width:min(100%, calc(var(--tall) * " ++ aspect(rf) ++ "))"}],
    [W.el("img", [W.Prop{"src", img.url(rf)}, W.Prop{"alt", "Reference"}, W.Prop{"draggable", "false"}], []),
     W.HRaw{"div", "", [W.cls("marks")], back(rf, cv, g, lc)}])

# a picture of the result under what it is
def res(+cap: String, pane: W.Html) -> W.Html:
  W.el("div", [W.cls("res")], [W.el("p", [W.cls("cap")], [W.text(cap)]), pane])

# what Compare shows: on Lines the result both ways (side by side on a wide
# screen, one under the other on a phone: nothing behind a tab); on the
# other views the canvas's picture alone
def results(lines: Bool, +rf: Img, +cv: Img, +br: List<&2, B.Op>, +bc: List<&2, B.Op>, +f: B.Fit, +mode: String, +ls: Ls) -> W.Html:
  match lines:
    case True{}:
      W.el("div", [W.cls("pair")],
        [res("The reference's lines on your canvas", view.pane(rf, cv, br, bc, f, mode, ls.r(ls))),
         res("Your canvas's lines on the reference", rear.pane(rf, cv, B.fit.inv(f), ls.c(ls)))])
    case False{}:
      view.pane(rf, cv, br, bc, f, mode, ls.r(ls))

# (tracing: the reference's lines, both pictures wait; tracing2: the
# canvas's, the result the other way waits)
def compare.cls(+ls: Ls) -> String:
  Bool.pick(String, ln.busy(ls.r(ls)), "compare tracing", Bool.pick(String, ln.busy(ls.c(ls)), "compare tracing2", "compare"))

def compare.view(+rf: Img, +cv: Img, +br: List<&2, B.Op>, +bc: List<&2, B.Op>, +f: B.Fit, +mode: String, +ls: Ls, +nd: Nd, +ex: Ex) -> W.Html:
  W.el("section", [W.cls(compare.cls(ls))],
    [W.el("p", [W.cls("say"), W.Prop{"role", "status"}], [W.text(compare.say(String.eq(mode, "outline"), String.eq(mode, "lines"), f, br, bc, ls))]),
     W.el("div", [W.cls("keys")], compare.keys(mode)),
     W.el("div", [W.cls("tabs")], [mode.btn(mode, "lines", "Lines"), mode.btn(mode, "ghost", "Ghost"), mode.btn(mode, "diff", "Difference"), mode.btn(mode, "outline", "Outlines")]),
     W.el("label", [W.cls(Bool.pick(String, Bool.or(String.eq(mode, "outline"), String.eq(mode, "lines")), "fade off", "fade"))],
       [W.el("span", [], [W.text("Reference")]),
        W.el("input", [W.Prop{"type", "range"}, W.Prop{"min", "0"}, W.Prop{"max", "1"}, W.Prop{"step", "0.01"}, W.Once{"value", "0.55"}, W.On{"input", "ghost"}], [])]),
     results(String.eq(mode, "lines"), rf, cv, br, bc, f, mode, ls),
     nudge.view(nd, cv),
     W.el("div", [W.cls("bar")], [btn("go:3", "", "← Adjust the outlines"), export.view(ex)])])

def compare.go(+rf: Img, +cv: Img, +br: List<&2, B.Op>, +bc: List<&2, B.Op>, +mode: String, +ln: Ls, +nd: Nd, +ex: Ex, m: Maybe<&2, B.Fit>) -> W.Html:
  match m:
    case None{}:
      W.el("section", [W.cls("compare")],
        [W.el("p", [W.cls("say")], [W.text("Outline the subject on both pictures first.")]),
         btn("go:3", "primary", "← Outline")])
    case Some{+f}:
      compare.view(rf, cv, br, bc, fit.shown(f, nd, cv), mode, ln, nd, ex)

# (the fit as made when Compare opened, and the lines traced then)
def compare(+rf: Img, +cv: Img, +br: List<&2, B.Op>, +bc: List<&2, B.Op>, +mode: String, +fl: Fl) -> W.Html:
  compare.go(rf, cv, br, bc, mode, fl.ln(fl), fl.nd(fl), fl.ex(fl), fl.ft(fl))

def body.go(+rf: Img, +cv: Img, +br: List<&2, B.Op>, +bc: List<&2, B.Op>, +side: U32, +pen: U32, +lv: List<&2, B.P>, +mode: String, +busy: String, +t: T, +fl: Fl, +no: String, a: Bool, b: Bool, c: Bool) -> W.Html:
  match a b c:
    case True{} _ _:
      first.step(rf, busy)
    case False{} True{} _:
      canvas.step(cv, fl, busy)
    case False{} False{} True{}:
      outline.view(rf, cv, br, bc, side, pen, lv, t, no)
    case False{} False{} False{}:
      compare(rf, cv, br, bc, mode, fl)

def view(s: S) -> W.Html:
  match s:
    case S{+st, +rf, +cv, +br, +bc, +side, +pen, +lv, +mode, +busy, +no, +tl, +fl}:
      W.el("main", [W.cls("app s" ++ U32.show(st))],
        [head(st, img.has(rf), img.has(cv), Bool.and(U32.is_ne(ops.n(br), 0), U32.is_ne(ops.n(bc), 0))),
         note(Bool.pick(String, U32.is_eq(st, 3), "", no)),
         body.go(rf, cv, br, bc, side, pen, lv, mode, busy, tl, fl, no, U32.is_eq(st, 1), U32.is_eq(st, 2), U32.is_eq(st, 3)),
         W.el("footer", [], [W.text("Photos stay on this device. The fit and the snapping run in Bend, here.")])])

def step(s: S, i: W.Input) -> S & W.Out:
  W.app.keep.step(~S, ~update, ~view, s, i)

