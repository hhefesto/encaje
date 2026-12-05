import Base
import ../bend-frp/Web.bend as W
import ../Z.bend as Z
import ../Q.bend as Q
import ../Geom.bend as G

# encaje: the page. A bend-frp app: every state is a fold of the page's
# inputs, and the view a function of the state.
#
#   1 Reference   a photo of the model, or a picture chosen
#   2 Canvas      a photo of the painting, straight on, filling the frame
#   3 Pins        the same features tapped on both (eye corners, chin, ...)
#   4 Compare     the reference fitted over the canvas (Geom.bend's fit:
#                 scale, turn and move, least squares, exact), and per pin
#                 how far the canvas is from it, largest first
#
# Pictures come from web/encaje.js (the host's "images"): "slot w h url".
# A tap on a picture is a click Listen on the document, with the clicked
# picture's slot (data-pane), the offset in it, and both pictures' boxes; the
# offset becomes the picture's own pixels exactly (Q.bend: the browser's
# decimals are read as the rationals they name).

# A picture: its object URL ("": none yet) and its size in pixels
type Img is Data:
  Img{+url: String, +w: U32, +h: U32}

# A pin: its number, and its point on the reference and on the canvas, if
# placed (hr, hw)
type Pn is Data:
  Pn{+id: U32, +hr: Bool, +r: G.C, +hw: Bool, +w: G.C}

# zoom: how many times wider than the page the pictures show for pins (1,
# 2 or 4: a tap lands within a CSS pixel, so zooming in places pins finer);
# step: 1..4; side: the picture shown for pins on a phone (0 reference,
# 1 canvas); sel: the pin the next tap places (0: none); nid: the next pin's
# number; mode: what Compare shows ("ghost", "diff", "pins"); cm: the
# canvas's width in centimetres as typed ("": unknown); busy: the slot a
# picture is being read for ("": none); note: a passing message
type S is Data:
  S{+zoom: U32, +step: U32, +ref: Img, +can: Img, +pins: List<&2, Pn>, +side: U32, +sel: U32, +nid: U32, +mode: String, +cm: String, +busy: String, +note: String}

def img.none() -> Img:
  Img{"", 0, 0}

def init() -> S:
  S{1, 1, img.none(), img.none(), [], 0, 0, 1, "ghost", "", "", ""}

# Small helpers
# -------------

def u32.of(+s: String) -> U32:
  Maybe.default(&2, U32, U32.read(s), 0)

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

def pn.done(+p: Pn) -> Bool:
  match p:
    case Pn{i, hr, r, hw, w}:
      Bool.and(hr, hw)

def pn.id(+p: Pn) -> U32:
  match p:
    case Pn{i, hr, r, hw, w}:
      i

def pins.done(ps: List<&2, Pn>) -> List<&2, G.Pin>:
  match ps:
    case Nil{}:
      Nil{}
    case Con{Pn{i, hr, r, hw, w}, t}:
      List.filter.put(G.Pin, G.Pin{r, w}, pins.done(t), Bool.and(hr, hw))

def pins.count(ps: List<&2, Pn>) -> U32:
  match ps:
    case Nil{}:
      0
    case Con{+p, t}:
      (Bool.to_u32(pn.done(p)) + pins.count(t) : U32)

# Updating
# --------

def s.note(s: S, +n: String) -> S:
  match s:
    case S{zm, st, rf, cv, ps, sd, sl, ni, md, cm, bz, no}:
      S{zm, st, rf, cv, ps, sd, sl, ni, md, cm, bz, n}

def s.go(s: S, +k: U32) -> S:
  match s:
    case S{zm, st, rf, cv, ps, sd, sl, ni, md, cm, bz, no}:
      S{zm, k, rf, cv, ps, sd, 0, ni, md, cm, bz, ""}

def s.side(s: S, +k: U32) -> S:
  match s:
    case S{zm, st, rf, cv, ps, sd, sl, ni, md, cm, bz, no}:
      S{zm, st, rf, cv, ps, k, sl, ni, md, cm, bz, no}

def s.mode(s: S, +m: String) -> S:
  match s:
    case S{zm, st, rf, cv, ps, sd, sl, ni, md, cm, bz, no}:
      S{zm, st, rf, cv, ps, sd, sl, ni, m, cm, bz, no}

def s.cm(s: S, +c: String) -> S:
  match s:
    case S{zm, st, rf, cv, ps, sd, sl, ni, md, cm, bz, no}:
      S{zm, st, rf, cv, ps, sd, sl, ni, md, c, bz, no}

def s.busy(s: S, +b: String) -> S:
  match s:
    case S{zm, st, rf, cv, ps, sd, sl, ni, md, cm, bz, no}:
      S{zm, st, rf, cv, ps, sd, sl, ni, md, cm, b, ""}

def s.zoom(s: S, +z: U32) -> S:
  match s:
    case S{zm, st, rf, cv, ps, sd, sl, ni, md, cm, bz, no}:
      S{z, st, rf, cv, ps, sd, sl, ni, md, cm, bz, no}

def s.sel(s: S, +k: U32) -> S:
  match s:
    case S{zm, st, rf, cv, ps, sd, sl, ni, md, cm, bz, no}:
      S{zm, st, rf, cv, ps, sd, k, ni, md, cm, bz, no}

# a new picture in a slot: a new reference or canvas keeps the pins (the
# same features, a new photo: they can be moved); the step moves on
def s.img(s: S, is_ref: Bool, +i: Img) -> S:
  match s is_ref:
    case S{zm, st, rf, cv, ps, sd, sl, ni, md, cm, bz, no} True{}:
      S{zm, st, i, cv, ps, sd, sl, ni, md, cm, "", ""}
    case S{zm, st, rf, cv, ps, sd, sl, ni, md, cm, bz, no} False{}:
      S{zm, st, rf, i, ps, sd, sl, ni, md, cm, "", ""}

def s.pins(s: S, ps: List<&2, Pn>) -> S:
  match s:
    case S{zm, st, rf, cv, old, sd, sl, ni, md, cm, bz, no}:
      S{zm, st, rf, cv, ps, sd, sl, ni, md, cm, bz, no}

def on.img.kind(s: S, +slot: String, busy: Bool, fail: Bool, +a: String, +b: String, +c: String) -> S:
  match busy fail:
    case True{} _:
      s.busy(s, slot)
    case False{} True{}:
      s.note(s.busy(s, ""), "That picture could not be read. Try another one.")
    case False{} False{}:
      s.img(s, String.eq(slot, "ref"), Img{c, u32.of(a), u32.of(b)})

# "ref 800 600 blob:..." / "ref busy" / "ref fail"
def on.img.parts(s: S, +slot: String, +a: String, +b: String, +c: String) -> S:
  on.img.kind(s, slot, String.eq(a, "busy"), String.eq(a, "fail"), a, b, c)

def on.img.go(s: S, +xs: List<&2, String>) -> S:
  on.img.parts(s, nth(xs, 0n), nth(xs, 1n), nth(xs, 2n), nth(xs, 3n))

def on.img(s: S, +v: String) -> S:
  on.img.go(s, String.split(v, Chr{32}))

# Pins
# ----

def pins.drop_last.go(ps: List<&2, Pn>) -> List<&2, Pn>:
  List.reverse(&2, Pn, List.drop(&2, Pn, List.reverse(&2, Pn, ps), 1n))

def pins.without(ps: List<&2, Pn>, +k: U32) -> List<&2, Pn>:
  match ps:
    case Nil{}:
      Nil{}
    case Con{+p, t}:
      List.filter.put(Pn, p, pins.without(t, k), U32.is_ne(pn.id(p), k))

# the pin numbered k, its point on side (0 reference, 1 canvas) set to z
def pn.put.go(is_ref: Bool, p: Pn, z: G.C) -> Pn:
  match is_ref p:
    case True{} Pn{i, hr, r, hw, w}:
      Pn{i, True{}, z, hw, w}
    case False{} Pn{i, hr, r, hw, w}:
      Pn{i, hr, r, True{}, z}

def pn.put(p: Pn, +side: U32, z: G.C) -> Pn:
  pn.put.go(U32.is_eq(side, 0), p, z)

# (a branch's rest is a thunk: Bend's JavaScript is strict, and both of a
# Bool.pick's sides would be computed)
def pins.put.if(hit: Bool, +p: Pn, +side: U32, +z: G.C, t: List<&2, Pn>, more: Unit -> List<&2, Pn>) -> List<&2, Pn>:
  match hit:
    case True{}:
      pn.put(p, side, z) <> t
    case False{}:
      p <> more(Unit{})

def pins.put(ps: List<&2, Pn>, +k: U32, +side: U32, +z: G.C) -> List<&2, Pn>:
  match ps:
    case Nil{}:
      Nil{}
    case Con{+p, +t}:
      pins.put.if(U32.is_eq(pn.id(p), k), p, side, z, t, u => pins.put(t, k, side, z))

def pn.has(+p: Pn, +side: U32) -> Bool:
  match p:
    case Pn{i, hr, r, hw, w}:
      Bool.pick(Bool, U32.is_eq(side, 0), hr, hw)

def pn.at(+p: Pn, +side: U32) -> G.C:
  match p:
    case Pn{i, hr, r, hw, w}:
      Bool.pick(G.C, U32.is_eq(side, 0), r, w)

def pins.find(ps: List<&2, Pn>, +k: U32) -> Maybe<&2, Pn>:
  match ps:
    case Nil{}:
      None{}
    case Con{+p, t}:
      List.find.if(Pn, p, u => pins.find(t, k), U32.is_eq(pn.id(p), k))

def u32.if(hit: Bool, +v: U32, more: Unit -> U32) -> U32:
  match hit:
    case True{}:
      v
    case False{}:
      more(Unit{})

# the first pin that lacks a point on side, or 0
def pins.lacking(ps: List<&2, Pn>, +side: U32) -> U32:
  match ps:
    case Nil{}:
      0
    case Con{+p, t}:
      u32.if(Bool.not(pn.has(p, side)), pn.id(p), u => pins.lacking(t, side))

def is_lt(c: Cmp) -> Bool:
  match c:
    case LT{}:
      True{}
    case EQ{}:
      False{}
    case GT{}:
      False{}

def pins.close(+d2: Q.Q, +reach2: Q.Q) -> Bool:
  is_lt(Q.q.cmp(d2, reach2))

# the pin whose point on side is within reach of z (|z − p|² < reach²), or 0
def pins.near(ps: List<&2, Pn>, +side: U32, +z: G.C, +reach2: Q.Q) -> U32:
  match ps:
    case Nil{}:
      0
    case Con{+p, t}:
      u32.if(Bool.and(pn.has(p, side), pins.close(G.c.norm2(G.c.sub(pn.at(p, side), z)), reach2)), pn.id(p), u => pins.near(t, side, z, reach2))

def other(+side: U32) -> U32:
  Bool.pick(U32, U32.is_eq(side, 0), 1, 0)

# after pin k got its point on side: the picture stays (more pins go on it,
# or one is picked up and moved); nothing waits. The other picture's taps
# place the pins it lacks, in order
def after.place(s: S, +k: U32, +side: U32, waits: Bool) -> S:
  match waits:
    case True{}:
      s.note(s.sel(s, 0), "Pin " ++ U32.show(k) ++ " placed. Add more here, tap a pin to move it, or switch to the " ++ Bool.pick(String, U32.is_eq(side, 0), "canvas", "reference") ++ " to place it there.")
    case False{}:
      s.note(s.sel(s, 0), "Pin " ++ U32.show(k) ++ " placed on both.")

def place.waits(m: Maybe<&2, Pn>, +side: U32) -> Bool:
  match m:
    case None{}:
      False{}
    case Some{p}:
      Bool.not(pn.has(p, side))

def place.then(+s: S, +k: U32, +side: U32) -> S:
  match s:
    case S{zm, st, rf, cv, +ps, sd, sl, ni, md, cm, bz, no}:
      after.place(s, k, side, place.waits(pins.find(ps, k), other(side)))

def place(s: S, +k: U32, +side: U32, +z: G.C) -> S:
  match s:
    case S{zm, st, rf, cv, +ps, sd, sl, ni, md, cm, bz, no}:
      place.then(S{zm, st, rf, cv, pins.put(ps, k, side, z), sd, sl, ni, md, cm, bz, ""}, k, side)

def new.pin(s: S, +side: U32, +z: G.C) -> S:
  match s:
    case S{zm, st, rf, cv, ps, sd, sl, +ni, md, cm, bz, no}:
      place(S{zm, st, rf, cv, List.append(&2, Pn, ps, [Pn{ni, False{}, G.c.zero(), False{}, G.c.zero()}]), sd, sl, (ni + 1 : U32), md, cm, bz, ""}, ni, side, z)

# A tap at z on side (no pin waiting): a pin near it is picked up (the next
# tap moves it); else the first pin lacking this side gets it; else a new pin
def tap.free.go(s: S, +side: U32, +z: G.C, +near: U32, +lack: U32, a: Bool, b: Bool) -> S:
  match a b:
    case True{} _:
      s.note(s.sel(s, near), "Pin " ++ U32.show(near) ++ " picked up: tap where it should go.")
    case False{} True{}:
      place(s, lack, side, z)
    case False{} False{}:
      new.pin(s, side, z)

def tap.free(s: S, +side: U32, +z: G.C, +near: U32, +lack: U32) -> S:
  tap.free.go(s, side, z, near, lack, U32.is_ne(near, 0), U32.is_ne(lack, 0))

def tap.pick(s: S, waiting: Bool, +sl: U32, +side: U32, +z: G.C, +near: U32, +lack: U32) -> S:
  match waiting:
    case True{}:
      place(s, sl, side, z)
    case False{}:
      tap.free(s, side, z, near, lack)

def tap.at(s: S, +side: U32, +z: G.C, +reach2: Q.Q) -> S:
  match s:
    case S{zm, st, rf, cv, +ps, sd, +sl, ni, md, cm, bz, no}:
      tap.pick(S{zm, st, rf, cv, ps, sd, sl, ni, md, cm, bz, no}, U32.is_ne(sl, 0), sl, side, z, pins.near(ps, side, z, reach2), pins.lacking(ps, side))

def tap.k(s: S, +side: U32, +k: Q.Q, +reach2: Q.Q, +x: Q.Q, +y: Q.Q) -> S & W.Next:
  (tap.at(s, side, G.C{Q.q.mul(k, x), Q.q.mul(k, y)}, reach2), W.Draw{[]})

# offset × (the picture's pixels / its width on the page): the picture's
# own pixels; a pin is in reach within 1/20 of the picture's width
def tap.scaled.go(s: S, ok: Bool, +side: U32, +x: Q.Q, +y: Q.Q, +box: Q.Q, +i: Img) -> S & W.Next:
  match ok:
    case False{}:
      (s, W.Keep{[]})
    case True{}:
      tap.k(s, side, Q.q.div(Q.q.of(img.w(i)), box), Q.q.sq(Q.q.ratio(img.w(i), 20)), x, y)

def tap.scaled(s: S, pins_step: Bool, +side: U32, +x: Q.Q, +y: Q.Q, +box: Q.Q, +i: Img) -> S & W.Next:
  tap.scaled.go(s, Bool.and(pins_step, Bool.not(Q.q.is_zero(box))), side, x, y, box, i)

def tap.side(s: S, +side: U32, +x: Q.Q, +y: Q.Q, +box: Q.Q) -> S & W.Next:
  match s:
    case S{zm, st, +rf, +cv, ps, sd, sl, ni, md, cm, bz, no}:
      tap.scaled(S{zm, st, rf, cv, ps, sd, sl, ni, md, cm, bz, no}, U32.is_eq(st, 3), side, x, y, box, Bool.pick(Img, U32.is_eq(side, 0), rf, cv))

def tap.slot(s: S, found: Bool, +slot: String, +x: Q.Q, +y: Q.Q, +wr: Q.Q, +wc: Q.Q) -> S & W.Next:
  match found:
    case False{}:
      (s, W.Keep{[]})
    case True{}:
      tap.side(s, Bool.pick(U32, String.eq(slot, "ref"), 0, 1), x, y, Bool.pick(Q.Q, String.eq(slot, "ref"), wr, wc))

# the tap's fields (Listen "tap"): the target (found, slot, tag, id), the
# offset (x, y), then each picture's box (found, top, bottom, height, width,
# hidden): the reference's, the canvas's
def tap.fields(s: S, +fs: List<&2, String>) -> S & W.Next:
  tap.slot(s, String.eq(nth(fs, 0n), "1"), nth(fs, 1n), Q.q.of_dec(nth(fs, 4n)), Q.q.of_dec(nth(fs, 5n)), Q.q.of_dec(nth(fs, 10n)), Q.q.of_dec(nth(fs, 16n)))

# Inputs
# ------

def tap.qs() -> List<&2, W.Query>:
  [W.QTarget{"[data-pane]", "data-pane"}, W.QEvent{"offsetX"}, W.QEvent{"offsetY"}, W.QBox{"#photo-ref"}, W.QBox{"#photo-can"}]

def on.start(s: S) -> S & W.Next:
  (s, W.Draw{[W.Host{"img", "images", ""}, W.listen("tap", W.SDoc{}, "click", tap.qs()), W.SetVar{"--ghost", "0.55"}, W.StoreGet{"cm", "encaje.cm"}]})

def draw(s: S) -> S & W.Next:
  (s, W.Draw{[]})

def on.undo(s: S) -> S:
  match s:
    case S{zm, st, rf, cv, ps, sd, sl, ni, md, cm, bz, no}:
      S{zm, st, rf, cv, pins.drop_last.go(ps), sd, 0, ni, md, cm, bz, ""}

def on.del(s: S) -> S:
  match s:
    case S{zm, st, rf, cv, ps, sd, +sl, ni, md, cm, bz, no}:
      S{zm, st, rf, cv, pins.without(ps, sl), sd, 0, ni, md, cm, bz, Bool.pick(String, U32.is_eq(sl, 0), "", "Pin " ++ U32.show(sl) ++ " removed.")}

def on.clear(s: S) -> S:
  match s:
    case S{zm, st, rf, cv, ps, sd, sl, ni, md, cm, bz, no}:
      S{zm, st, rf, cv, [], sd, 0, 1, md, cm, bz, "All pins removed."}

# picking a pin from the list: the next tap moves it (picking it again lets go)
def on.pick(s: S, +k: U32) -> S:
  match s:
    case S{zm, st, rf, cv, ps, sd, +sl, ni, md, cm, bz, no}:
      S{zm, st, rf, cv, ps, sd, Bool.pick(U32, U32.is_eq(sl, k), 0, k), ni, md, cm, bz, ""}

type Msg is Data:
  MStart{}
  MImg{+v: String}
  MGo{+k: U32}
  MSide{+k: U32}
  MTap{+v: String}
  MUndo{}
  MDel{}
  MClear{}
  MPick{+k: U32}
  MGhost{+v: String}
  MMode{+m: String}
  MCm{+v: String}
  MCmKept{+v: String}
  MZoom{+k: U32}
  MOther{}

def msg.pick(+tag: String, +v: String, a: Bool, b: Bool, c: Bool, d: Bool, e: Bool, f: Bool, g: Bool, h: Bool, i: Bool, j: Bool, k: Bool, l: Bool, m: Bool) -> Msg:
  match a b c d e f g h i j k l m:
    case True{} _ _ _ _ _ _ _ _ _ _ _ _:
      MStart{}
    case False{} True{} _ _ _ _ _ _ _ _ _ _ _:
      MImg{v}
    case False{} False{} True{} _ _ _ _ _ _ _ _ _ _:
      MGo{u32.of(String.drop(tag, 3n))}
    case False{} False{} False{} True{} _ _ _ _ _ _ _ _ _:
      MSide{u32.of(String.drop(tag, 5n))}
    case False{} False{} False{} False{} True{} _ _ _ _ _ _ _ _:
      MTap{v}
    case False{} False{} False{} False{} False{} True{} _ _ _ _ _ _ _:
      MUndo{}
    case False{} False{} False{} False{} False{} False{} True{} _ _ _ _ _ _:
      MDel{}
    case False{} False{} False{} False{} False{} False{} False{} True{} _ _ _ _ _:
      MClear{}
    case False{} False{} False{} False{} False{} False{} False{} False{} True{} _ _ _ _:
      MPick{u32.of(String.drop(tag, 5n))}
    case False{} False{} False{} False{} False{} False{} False{} False{} False{} True{} _ _ _:
      MGhost{v}
    case False{} False{} False{} False{} False{} False{} False{} False{} False{} False{} True{} _ _:
      MMode{String.drop(tag, 5n)}
    case False{} False{} False{} False{} False{} False{} False{} False{} False{} False{} False{} True{} _:
      MCm{v}
    case False{} False{} False{} False{} False{} False{} False{} False{} False{} False{} False{} False{} True{}:
      MCmKept{v}
    case False{} False{} False{} False{} False{} False{} False{} False{} False{} False{} False{} False{} False{}:
      Bool.pick(Msg, String.starts_with(tag, "zoom:"), MZoom{u32.of(String.drop(tag, 5n))}, MOther{})

def msg.of(+tag: String, +v: String) -> Msg:
  msg.pick(tag, v, String.eq(tag, "start"), String.eq(tag, "img"), String.starts_with(tag, "go:"),
    String.starts_with(tag, "side:"), String.eq(tag, "tap"), String.eq(tag, "undo"), String.eq(tag, "del"),
    String.eq(tag, "clear"), String.starts_with(tag, "pick:"), String.eq(tag, "ghost"),
    String.starts_with(tag, "mode:"), String.eq(tag, "cm"), String.eq(tag, "cm-kept"))

def apply(s: S, m: Msg) -> S & W.Next:
  match m:
    case MStart{}:
      on.start(s)
    case MImg{v}:
      draw(on.img(s, v))
    case MGo{k}:
      (s.go(s, k), W.Draw{[W.ScrollTo{0.0, False{}}]})
    case MSide{k}:
      draw(s.sel(s.side(s, k), 0))
    case MTap{v}:
      tap.fields(s, W.fields(v))
    case MUndo{}:
      draw(on.undo(s))
    case MDel{}:
      draw(on.del(s))
    case MClear{}:
      draw(on.clear(s))
    case MPick{k}:
      draw(on.pick(s, k))
    case MGhost{+v}:
      (s, W.Keep{[W.SetVar{"--ghost", v}]})
    case MMode{m}:
      draw(s.mode(s, m))
    case MCm{+v}:
      (s.cm(s, v), W.Draw{[W.StoreSet{"encaje.cm", v}]})
    case MCmKept{v}:
      draw(s.cm(s, v))
    case MZoom{k}:
      draw(s.zoom(s, U32.clamp(k, 1, 4)))
    case MOther{}:
      (s, W.Keep{[]})

def update(s: S, i: W.Input) -> S & W.Next:
  match i:
    case W.Input{at, +tag, +v}:
      apply(s, msg.of(tag, v))

# The fit and its numbers
# -----------------------

# Q to a decimal for SVG and CSS
def dec(a: Q.Q) -> String:
  Q.q.fixed(a, 3n)

def c.x(+z: G.C) -> Q.Q:
  match z:
    case G.C{x, y}:
      x

def c.y(+z: G.C) -> Q.Q:
  match z:
    case G.C{x, y}:
      y

# A correction: pin id, the canvas point, where the fit puts the feature, and
# |that − the canvas point|²
type Row is Data:
  Row{+id: U32, +w: G.C, +t: G.C, +d2: Q.Q}

def rows.one(+i: U32, +w: G.C, +t: G.C) -> Row:
  Row{i, w, t, G.c.norm2(G.c.sub(t, w))}

def rows(+sim: G.Sim, ps: List<&2, Pn>) -> List<&2, Row>:
  match ps:
    case Nil{}:
      Nil{}
    case Con{Pn{i, hr, r, hw, +w}, t}:
      List.filter.put(Row, rows.one(i, w, G.sim.apply(sim, r)), rows(sim, t), Bool.and(hr, hw))

def row.d2(+r: Row) -> Q.Q:
  match r:
    case Row{i, w, t, d}:
      d

# larger errors first
def row.le(a: Row, b: Row) -> Bool:
  Bool.not(is_lt(Q.q.cmp(row.d2(a), row.d2(b))))

# Pixels of the canvas photo to what is shown: centimetres if the canvas's
# width is known, else % of its width
type Units is Data:
  Units{+per: Q.Q, +name: String}

def unit.pick.go(+c: Q.Q, +w: U32, zero: Bool) -> Units:
  match zero:
    case True{}:
      Units{Q.q.ratio(100, w), "%"}
    case False{}:
      Units{Q.q.div(c, Q.q.of(w)), " cm"}

def unit.pick(+c: Q.Q, +w: U32) -> Units:
  unit.pick.go(c, w, Q.q.is_zero(c))

def unit.of(+cm: String, +w: U32) -> Units:
  unit.pick(Q.q.of_dec(cm), w)

def unit.len(+u: Units, +d2: Q.Q) -> String:
  match u:
    case Units{per, name}:
      Q.q.sqrt_fixed(Q.q.mul(Q.q.sq(per), d2), 1n) ++ name

def unit.amount(+u: Units, +v: Q.Q) -> String:
  match u:
    case Units{per, name}:
      Q.q.fixed(Q.q.mul(per, v), 1n) ++ name

def dir.x(+dx: Q.Q) -> String:
  Bool.pick(String, Q.q.is_neg(dx), " left", " right")

def dir.y(+dy: Q.Q) -> String:
  Bool.pick(String, Q.q.is_neg(dy), " up", " down")

def abs(+a: Q.Q) -> Q.Q:
  Bool.pick(Q.Q, Q.q.is_neg(a), Q.q.neg(a), a)

def part.go(+s: String, +dir: String) -> List<&2, String>:
  Bool.pick(List<&2, String>, Bool.or(String.eq(s, "0.0%"), String.eq(s, "0.0 cm")), [], [s ++ dir])

# a part of the move, or nothing if it rounds to 0
def part(+u: Units, +v: Q.Q, +dir: String) -> List<&2, String>:
  part.go(unit.amount(u, abs(v)), dir)

# "move it 1.2 cm: 0.8 cm right, 0.9 cm up"; "move it 0.3 cm left";
# "in place"
def row.how.parts(+len: String, ps: List<&2, String>) -> String:
  match ps:
    case Nil{}:
      "in place"
    case Con{a, Nil{}}:
      "move it " ++ a
    case Con{a, Con{b, t}}:
      "move it " ++ len ++ ": " ++ String.join(a <> b <> t, ", ")

def row.how.d(+u: Units, +d: Q.Q, +e: G.C) -> String:
  row.how.parts(unit.len(u, d), List.append(&2, String, part(u, c.x(e), dir.x(c.x(e))), part(u, c.y(e), dir.y(c.y(e)))))

# "move it 1.2 cm: 0.8 cm right, 0.9 cm up"
def row.how(+u: Units, +r: Row) -> String:
  match r:
    case Row{i, w, t, d}:
      row.how.d(u, d, G.c.sub(t, w))

# Drawing (SVG, as text, in a picture's own pixels)
# -------------------------------------------------

def color.of(+k: U32) -> String:
  Bool.pick(String, U32.is_eq(k, 1), "#e4572e",
  Bool.pick(String, U32.is_eq(k, 2), "#2e86ab",
  Bool.pick(String, U32.is_eq(k, 3), "#f2a541",
  Bool.pick(String, U32.is_eq(k, 4), "#5c946e",
  Bool.pick(String, U32.is_eq(k, 5), "#a14ebf", "#d1495b")))))

def color(+k: U32) -> String:
  color.of(U32.mod(k, 6))

def svg.open(+w: U32, +h: U32) -> String:
  "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 " ++ U32.show(w) ++ " " ++ U32.show(h) ++ "' preserveAspectRatio='none'>"

# a pin's mark: a ring with its number; sel: drawn larger, pulsing
def svg.pin(+z: G.C, +k: U32, +rad: U32, sel: Bool) -> String:
  "<g class='pin" ++ Bool.pick(String, sel, " sel", "") ++ "'><circle cx='" ++ dec(c.x(z)) ++ "' cy='" ++ dec(c.y(z)) ++ "' r='" ++ U32.show(rad) ++ "' fill='" ++ color(k) ++ "' fill-opacity='0.35' stroke='" ++ color(k) ++ "' stroke-width='" ++ U32.show(U32.div(rad, 4)) ++ "'/><circle cx='" ++ dec(c.x(z)) ++ "' cy='" ++ dec(c.y(z)) ++ "' r='" ++ U32.show(U32.div(rad, 6)) ++ "' fill='#fff'/><text x='" ++ dec(c.x(z)) ++ "' y='" ++ dec(c.y(z)) ++ "' dx='" ++ U32.show(rad) ++ "' dy='-" ++ U32.show(rad) ++ "' font-size='" ++ U32.show(U32.mul(rad, 2)) ++ "' fill='" ++ color(k) ++ "' stroke='#fff' stroke-width='" ++ U32.show(U32.div(rad, 3)) ++ "' paint-order='stroke' font-weight='700'>" ++ U32.show(k) ++ "</text></g>"

def svg.pins(ps: List<&2, Pn>, +side: U32, +rad: U32, +sel: U32) -> String:
  match ps:
    case Nil{}:
      ""
    case Con{+p, t}:
      Bool.pick(String, pn.has(p, side), svg.pin(pn.at(p, side), pn.id(p), rad, U32.is_eq(pn.id(p), sel)), "") ++ svg.pins(t, side, rad, sel)

# the mark's size: 1/60 of the picture's longer side
def rad.of(+i: Img) -> U32:
  U32.div(U32.max(img.w(i), img.h(i)), 60)

def marks(+i: Img, ps: List<&2, Pn>, +side: U32, +sel: U32) -> String:
  svg.open(img.w(i), img.h(i)) ++ svg.pins(ps, side, rad.of(i), sel) ++ "</svg>"

# Compare: the reference, fitted, over the canvas (its opacity the page's
# --ghost), then each pin's correction: a line from the canvas's point to
# where the feature should be, a dot there and a ring at the canvas's point
def svg.ghost(+ref: Img, sim: G.Sim) -> String:
  match sim:
    case G.Sim{+a, +b}:
      "<image class='ghost' href='" ++ img.url(ref) ++ "' width='" ++ U32.show(img.w(ref)) ++ "' height='" ++ U32.show(img.h(ref)) ++ "' transform='matrix(" ++ dec(c.x(a)) ++ " " ++ dec(c.y(a)) ++ " " ++ dec(Q.q.neg(c.y(a))) ++ " " ++ dec(c.x(a)) ++ " " ++ dec(c.x(b)) ++ " " ++ dec(c.y(b)) ++ ")'/>"

def svg.row(+rad: U32, r: Row) -> String:
  match r:
    case Row{+k, +w, +t, d}:
      "<g class='fix'><line x1='" ++ dec(c.x(w)) ++ "' y1='" ++ dec(c.y(w)) ++ "' x2='" ++ dec(c.x(t)) ++ "' y2='" ++ dec(c.y(t)) ++ "' stroke='" ++ color(k) ++ "' stroke-width='" ++ U32.show(U32.div(rad, 3)) ++ "' stroke-dasharray='" ++ U32.show(rad) ++ " " ++ U32.show(U32.div(rad, 2)) ++ "'/><circle cx='" ++ dec(c.x(w)) ++ "' cy='" ++ dec(c.y(w)) ++ "' r='" ++ U32.show(rad) ++ "' fill='none' stroke='" ++ color(k) ++ "' stroke-width='" ++ U32.show(U32.div(rad, 4)) ++ "'/><circle cx='" ++ dec(c.x(t)) ++ "' cy='" ++ dec(c.y(t)) ++ "' r='" ++ U32.show(U32.div(rad, 2)) ++ "' fill='" ++ color(k) ++ "' stroke='#fff' stroke-width='" ++ U32.show(U32.div(rad, 6)) ++ "'/><text x='" ++ dec(c.x(w)) ++ "' y='" ++ dec(c.y(w)) ++ "' dx='" ++ U32.show(rad) ++ "' dy='-" ++ U32.show(rad) ++ "' font-size='" ++ U32.show(U32.mul(rad, 2)) ++ "' fill='" ++ color(k) ++ "' stroke='#fff' stroke-width='" ++ U32.show(U32.div(rad, 3)) ++ "' paint-order='stroke' font-weight='700'>" ++ U32.show(k) ++ "</text></g>"

def svg.rows(+rad: U32, rs: List<&2, Row>) -> String:
  match rs:
    case Nil{}:
      ""
    case Con{r, t}:
      svg.row(rad, r) ++ svg.rows(rad, t)

def overlay(+ref: Img, +can: Img, +sim: G.Sim, +rs: List<&2, Row>, +mode: String) -> String:
  svg.open(img.w(can), img.h(can)) ++ "<image href='" ++ img.url(can) ++ "' width='" ++ U32.show(img.w(can)) ++ "' height='" ++ U32.show(img.h(can)) ++ "'/>" ++ Bool.pick(String, String.eq(mode, "pins"), "", svg.ghost(ref, sim)) ++ svg.rows(rad.of(can), rs) ++ "</svg>"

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

def nav.item(+cur: U32, +k: U32, on: Bool, +label: String) -> W.Html:
  W.el("li", [W.cls(Bool.pick(String, U32.is_eq(cur, k), "on", Bool.pick(String, U32.is_lt(k, cur), "done", "")))],
    [btn.if(on, "go:" ++ U32.show(k), "navb", U32.show(k) ++ "  " ++ label)])

def nav(+st: U32, +hasr: Bool, +hasc: Bool, +n: U32) -> W.Html:
  W.el("ol", [W.cls("steps")],
    [nav.item(st, 1, True{}, "Reference"),
     nav.item(st, 2, hasr, "Canvas"),
     nav.item(st, 3, Bool.and(hasr, hasc), "Pins"),
     nav.item(st, 4, Bool.and(Bool.and(hasr, hasc), U32.is_ge(n, 2)), "Compare")])

def head(+st: U32, +hasr: Bool, +hasc: Bool, +n: U32) -> W.Html:
  W.el("header", [W.cls("top")],
    [W.el("div", [W.cls("brand")],
      [W.el("h1", [], [W.text("encaje")]),
       W.el("p", [], [W.text("Check your drawing's proportions against its reference.")])]),
     nav(st, hasr, hasc, n)])

def note(+n: String) -> W.Html:
  W.el("p", [W.cls(Bool.pick(String, String.eq(n, ""), "note off", "note")), W.Prop{"role", "status"}], [W.text(n)])

# Steps 1 and 2: a picture, taken or chosen
def photo.empty(+slot: String, +busy: Bool, +title: String, +tip: String) -> W.Html:
  W.el("div", [W.cls(Bool.pick(String, busy, "drop busy", "drop"))],
    [W.el("h2", [], [W.text(title)]),
     W.el("p", [W.cls("tip")], [W.text(tip)]),
     W.el("div", [W.cls("picks")],
       [picker(slot, True{}, "primary", "Take a photo", "◉"),
        picker(slot, False{}, "", "Choose a picture", "▤")]),
     W.el("p", [W.cls("wait")], [W.text("Reading the picture…")])])

def photo.full(+slot: String, +i: Img, +busy: Bool, +title: String, +next: U32, +next_label: String) -> W.Html:
  W.el("div", [W.cls(Bool.pick(String, busy, "shot busy", "shot"))],
    [W.el("h2", [], [W.text(title)]),
     W.el("div", [W.cls("frame")], [W.el("img", [W.Prop{"src", img.url(i)}, W.Prop{"alt", title}], [])]),
     W.el("p", [W.cls("dims")], [W.text(U32.show(img.w(i)) ++ " × " ++ U32.show(img.h(i)) ++ " px")]),
     W.el("div", [W.cls("picks")],
       [picker(slot, True{}, "", "Retake", "◉"),
        picker(slot, False{}, "", "Choose another", "▤"),
        btn("go:" ++ U32.show(next), "primary", next_label)])])

def photo.step.go(+slot: String, +i: Img, +busy: Bool, +title: String, +tip: String, +next: U32, +next_label: String, has: Bool) -> W.Html:
  match has:
    case False{}:
      photo.empty(slot, busy, title, tip)
    case True{}:
      photo.full(slot, i, busy, title, next, next_label)

def photo.step(+slot: String, +i: Img, +busy: Bool, +title: String, +tip: String, +next: U32, +next_label: String) -> W.Html:
  photo.step.go(slot, i, busy, title, tip, next, next_label, img.has(i))

def cm.field(+cm: String) -> W.Html:
  W.el("label", [W.cls("cm")],
    [W.el("span", [], [W.text("Canvas width (optional)")]),
     W.el("span", [W.cls("cmrow")],
       [W.el("input", [W.Prop{"type", "text"}, W.Prop{"inputmode", "decimal"}, W.Prop{"placeholder", "e.g. 40"}, W.Prop{"value", cm}, W.On{"input", "cm"}], []),
        W.text("cm")]),
     W.el("small", [], [W.text("Photograph the canvas edge to edge. With its width, corrections come in centimetres.")])])

# Step 3: pins
def pane(+slot: String, +i: Img, +on: Bool, +zoom: U32, +marks_svg: String) -> W.Html:
  W.el("div", [W.cls(Bool.pick(String, on, "pane on", "pane")), W.Prop{"data-pane", slot}, W.Prop{"style", "--z:" ++ U32.show(zoom)}],
    [W.el("div", [W.cls("zoomer")],
      [W.el("img", [W.Prop{"id", "photo-" ++ slot}, W.Prop{"src", img.url(i)}, W.Prop{"alt", Bool.pick(String, String.eq(slot, "ref"), "Reference", "Canvas")}, W.Prop{"draggable", "false"}], []),
       W.HRaw{"div", "", [W.cls("marks")], marks_svg}])])

def zbtn(+cur: U32, +k: U32) -> W.Html:
  W.el("button", [W.Prop{"type", "button"}, W.cls(Bool.pick(String, U32.is_eq(cur, k), "tab on", "tab")), W.On{"click", "zoom:" ++ U32.show(k)}, W.Prop{"aria-label", "Zoom " ++ U32.show(k) ++ " times"}], [W.text(U32.show(k) ++ "×")])

def chip(+p: Pn, +sel: U32) -> W.Html:
  match p:
    case Pn{k, hr, r, hw, w}:
      W.el("button", [W.Prop{"type", "button"}, W.cls(Bool.pick(String, U32.is_eq(k, sel), "chip sel", Bool.pick(String, Bool.and(hr, hw), "chip", "chip half"))), W.Prop{"style", "--c:" ++ color(k)}, W.On{"click", "pick:" ++ U32.show(k)}],
        [W.text(U32.show(k) ++ Bool.pick(String, Bool.and(hr, hw), "", Bool.pick(String, hr, " · canvas?", " · reference?")))])

def chips(ps: List<&2, Pn>, +sel: U32) -> List<&2, W.Html>:
  match ps:
    case Nil{}:
      Nil{}
    case Con{+p, t}:
      chip(p, sel) <> chips(t, sel)

def pins.say.go(+side: U32, +sel: U32, +n: U32, waiting: Bool) -> String:
  match waiting:
    case True{}:
      "Tap where pin " ++ U32.show(sel) ++ " goes on the " ++ Bool.pick(String, U32.is_eq(side, 0), "reference", "canvas") ++ "."
    case False{}:
      Bool.pick(String, U32.is_lt(n, 2), "Tap features on the reference (an eye corner, the chin, a knuckle), then switch to the canvas and tap the same ones in the same order. Two pins at least; four or more spread wide work best.",
        "Add more pins, or tap a pin to move it. When they are in place, compare.")

def pins.say(+side: U32, +sel: U32, +n: U32) -> String:
  pins.say.go(side, sel, n, U32.is_ne(sel, 0))

def tab(+side: U32, +k: U32, +label: String) -> W.Html:
  W.el("button", [W.Prop{"type", "button"}, W.cls(Bool.pick(String, U32.is_eq(side, k), "tab on", "tab")), W.On{"click", "side:" ++ U32.show(k)}], [W.text(label)])

def pins.view(+zoom: U32, +rf: Img, +cv: Img, +ps: List<&2, Pn>, +side: U32, +sel: U32, +n: U32) -> W.Html:
  W.el("section", [W.cls("pins")],
    [W.el("p", [W.cls("say")], [W.text(pins.say(side, sel, n))]),
     W.el("div", [W.cls("tools")],
       [W.el("div", [W.cls("tabs sides")], [tab(side, 0, "Reference"), tab(side, 1, "Canvas")]),
        W.el("div", [W.cls("tabs zooms"), W.Prop{"role", "group"}, W.Prop{"aria-label", "Zoom"}], [zbtn(zoom, 1), zbtn(zoom, 2), zbtn(zoom, 4)])]),
     W.el("div", [W.cls("panes")],
       [pane("ref", rf, U32.is_eq(side, 0), zoom, marks(rf, ps, 0, sel)),
        pane("can", cv, U32.is_eq(side, 1), zoom, marks(cv, ps, 1, sel))]),
     W.el("div", [W.cls("chips")], chips(ps, sel)),
     W.el("div", [W.cls("bar")],
       [btn.if(Bool.not(List.is_empty(&2, Pn, ps)), "undo", "", "Undo"),
        btn.if(U32.is_ne(sel, 0), "del", "", "Remove"),
        btn.if(Bool.not(List.is_empty(&2, Pn, ps)), "clear", "", "Clear"),
        btn.if(U32.is_ge(n, 2), "go:4", "primary", "Compare →")])])

# Step 4: compare
def mode.btn(+cur: String, +m: String, +label: String) -> W.Html:
  W.el("button", [W.Prop{"type", "button"}, W.cls(Bool.pick(String, String.eq(cur, m), "tab on", "tab")), W.On{"click", "mode:" ++ m}], [W.text(label)])

def row.li(+u: Units, +r: Row) -> W.Html:
  match r:
    case Row{+k, w, t, d}:
      W.el("li", [W.Prop{"style", "--c:" ++ color(k)}],
        [W.el("b", [], [W.text(U32.show(k))]),
         W.el("span", [], [W.text(row.how(u, r))])])

def row.lis(+u: Units, rs: List<&2, Row>) -> List<&2, W.Html>:
  match rs:
    case Nil{}:
      Nil{}
    case Con{+r, t}:
      row.li(u, r) <> row.lis(u, t)

def spread.sum(ps: List<&2, G.Pin>, +m: G.C, acc: Q.Q) -> Q.Q:
  match ps:
    case Nil{}:
      acc
    case Con{G.Pin{r, w}, t}:
      spread.sum(t, m, Q.q.add(acc, G.c.norm2(G.c.sub(w, m))))

def spread.go(s: G.Sums, ps: List<&2, G.Pin>) -> Q.Q:
  match s:
    case G.Sums{sr, sw, +k}:
      spread.sum(ps, G.c.scale(Q.q.ratio(1, k), sw), Q.q.zero())

# the mean error, against the spread of the canvas's pins: Σ|e|² / Σ|w − w̄|²
def spread(+ps: List<&2, G.Pin>) -> Q.Q:
  spread.go(G.fit.sums(ps, G.Sums{G.c.zero(), G.c.zero(), 0}), ps)

# how good: the error as a % of the figure's size (√(Σ|e|²/Σ|w − w̄|²))
def verdict(+pct2: Q.Q) -> String:
  Bool.pick(String, is_lt(Q.q.cmp(pct2, Q.q.of(9))), "Very close: the proportions hold.",
    Bool.pick(String, is_lt(Q.q.cmp(pct2, Q.q.of(64))), "Close: a few small corrections.", "Some proportions are off: start with the top of the list."))

def compare.view(+rf: Img, +cv: Img, +mode: String, +cm: String, +sim: G.Sim, +rs: List<&2, Row>, +pct2: Q.Q) -> W.Html:
  W.el("section", [W.cls("compare")],
    [W.el("div", [W.cls("score")],
       [W.el("strong", [], [W.text(Q.q.sqrt_fixed(pct2, 1n) ++ "%")]),
        W.el("span", [], [W.text("average distance from the reference's proportions, against the size of the figure. " ++ verdict(pct2))])]),
     W.el("div", [W.cls("tabs")], [mode.btn(mode, "ghost", "Ghost"), mode.btn(mode, "diff", "Difference"), mode.btn(mode, "pins", "Corrections")]),
     W.el("label", [W.cls(Bool.pick(String, String.eq(mode, "pins"), "fade off", "fade"))],
       [W.el("span", [], [W.text("Reference")]),
        W.el("input", [W.Prop{"type", "range"}, W.Prop{"min", "0"}, W.Prop{"max", "1"}, W.Prop{"step", "0.01"}, W.Once{"value", "0.55"}, W.On{"input", "ghost"}], [])]),
     W.el("div", [W.cls("pane on view " ++ mode)],
       [W.el("img", [W.Prop{"src", img.url(cv)}, W.Prop{"alt", "Canvas"}], []),
        W.HRaw{"div", "", [W.cls("marks")], overlay(rf, cv, sim, rs, mode)}]),
     W.el("h3", [], [W.text("Corrections, largest first")]),
     W.el("ol", [W.cls("rows")], row.lis(unit.of(cm, img.w(cv)), rs)),
     cm.field(cm),
     W.el("div", [W.cls("bar")], [btn("go:3", "", "← Adjust pins")])])

def compare.rows(+rf: Img, +cv: Img, +mode: String, +cm: String, +sim: G.Sim, +rs: List<&2, Row>, +done: List<&2, G.Pin>) -> W.Html:
  compare.view(rf, cv, mode, cm, sim, rs, Q.q.mul(Q.q.of(10000), Q.q.div(G.sse(sim, done), spread(done))))

def compare.ok(+rf: Img, +cv: Img, +ps: List<&2, Pn>, +mode: String, +cm: String, +sim: G.Sim) -> W.Html:
  compare.rows(rf, cv, mode, cm, sim, List.sort(~Row, ~row.le, rows(sim, ps)), pins.done(ps))

def compare.go(+rf: Img, +cv: Img, +ps: List<&2, Pn>, +mode: String, +cm: String, m: Maybe<&2, G.Sim>) -> W.Html:
  match m:
    case None{}:
      W.el("section", [W.cls("compare")],
        [W.el("p", [W.cls("say")], [W.text("Place at least two pins, apart from each other, on both pictures.")]),
         btn("go:3", "primary", "← Pins")])
    case Some{+sim}:
      compare.ok(rf, cv, ps, mode, cm, sim)

def compare(+rf: Img, +cv: Img, +ps: List<&2, Pn>, +mode: String, +cm: String) -> W.Html:
  compare.go(rf, cv, ps, mode, cm, G.fit(pins.done(ps)))

def body.go(+zoom: U32, +rf: Img, +cv: Img, +ps: List<&2, Pn>, +side: U32, +sel: U32, +n: U32, +mode: String, +cm: String, +busy: String, a: Bool, b: Bool, c: Bool) -> W.Html:
  match a b c:
    case True{} _ _:
      photo.step("ref", rf, String.eq(busy, "ref"), "The reference", "Photograph your model or the picture you are copying, or choose one from your library.", 2, "Next: the canvas →")
    case False{} True{} _:
      W.el("div", [], [photo.step("can", cv, String.eq(busy, "can"), "Your canvas", "Photograph your canvas straight on, filling the frame, in even light.", 3, "Next: pins →"), cm.field(cm)])
    case False{} False{} True{}:
      pins.view(zoom, rf, cv, ps, side, sel, n)
    case False{} False{} False{}:
      compare(rf, cv, ps, mode, cm)

def body(+zoom: U32, +st: U32, +rf: Img, +cv: Img, +ps: List<&2, Pn>, +side: U32, +sel: U32, +n: U32, +mode: String, +cm: String, +busy: String) -> W.Html:
  body.go(zoom, rf, cv, ps, side, sel, n, mode, cm, busy, U32.is_eq(st, 1), U32.is_eq(st, 2), U32.is_eq(st, 3))

def view(s: S) -> W.Html:
  match s:
    case S{+zm, +st, +rf, +cv, +ps, +side, +sel, ni, +mode, +cm, +busy, +no}:
      W.el("main", [W.cls("app s" ++ U32.show(st))],
        [head(st, img.has(rf), img.has(cv), pins.count(ps)),
         note(no),
         body(zm, st, rf, cv, ps, side, sel, pins.count(ps), mode, cm, busy),
         W.el("footer", [], [W.text("Photos stay on this device. The fit is exact, in Bend.")])])

def step(s: S, i: W.Input) -> S & W.Out:
  W.app.keep.step(~S, ~update, ~view, s, i)

