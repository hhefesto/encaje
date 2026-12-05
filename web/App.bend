import Base
import ../bend-frp/Web.bend as W
import ../Blob.bend as B

# encaje: the page. A bend-frp app: every state is a fold of the page's
# inputs, and the view a function of the state.
#
#   1 Reference   a photo of the model, or a picture chosen
#   2 Canvas      a photo of the painting, straight on, filling the frame
#   3 Outline     on each picture, the subject covered with blobs: closed
#                 loops drawn with a finger (or the mouse). One loop round
#                 the whole subject will do; more loops add parts that stick
#                 out (an arm, a hand), and where they overlap they join
#   4 Compare     the reference's cover, scaled to the canvas's area and
#                 centred on it (Blob.bend's fit), over the canvas: its
#                 outline, or the reference itself cut to it
#
# Pictures come from web/encaje.js (the host's "images"): "slot w h url".
# Drawing is three Listens on the document: pointerdown starts a loop on the
# picture under it (data-pane), pointermove adds the points (the offset in
# the picture, times its pixels over its width on the page: its own pixels),
# pointerup (or pointercancel) closes it.

# A picture: its object URL ("": none yet) and its size in pixels
type Img is Data:
  Img{+url: String, +w: U32, +h: U32}

# step: 1..4; ref, can: the pictures; br, bc: their blobs; side: the picture
# shown for drawing on a phone (0 reference, 1 canvas), and the one Undo and
# Clear act on; pen: the picture a loop is being drawn on (0 none, 1
# reference, 2 canvas), live: its points so far, last first; mode: what
# Compare shows ("outline", "ghost", "diff"); busy: the slot a picture is
# being read for ("": none); note: a passing message
type S is Data:
  S{+step: U32, +ref: Img, +can: Img, +br: List<&2, List<&2, B.P>>, +bc: List<&2, List<&2, B.P>>, +side: U32, +pen: U32, +live: List<&2, B.P>, +mode: String, +busy: String, +note: String}

def img.none() -> Img:
  Img{"", 0, 0}

def init() -> S:
  S{1, img.none(), img.none(), [], [], 0, 0, [], "outline", "", ""}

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

def blobs.n(bs: List<&2, List<&2, B.P>>) -> U32:
  U32.from_nat(List.length(&2, List<&2, B.P>, bs))

def is_ref(+side: U32) -> Bool:
  U32.is_eq(side, 0)

def side.name(+side: U32) -> String:
  Bool.pick(String, is_ref(side), "reference", "canvas")

# Updating
# --------

def s.note(s: S, +n: String) -> S:
  match s:
    case S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no}:
      S{st, rf, cv, br, bc, sd, pn, lv, md, bz, n}

def s.go(s: S, +k: U32) -> S:
  match s:
    case S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no}:
      S{k, rf, cv, br, bc, sd, 0, [], md, bz, ""}

def s.side(s: S, +k: U32) -> S:
  match s:
    case S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no}:
      S{st, rf, cv, br, bc, k, 0, [], md, bz, no}

def s.mode(s: S, +m: String) -> S:
  match s:
    case S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no}:
      S{st, rf, cv, br, bc, sd, pn, lv, m, bz, no}

def s.busy(s: S, +b: String) -> S:
  match s:
    case S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no}:
      S{st, rf, cv, br, bc, sd, pn, lv, md, b, ""}

# a new picture in a slot: its blobs go (they were drawn on the old one)
def s.img(s: S, is_r: Bool, +i: Img) -> S:
  match s is_r:
    case S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no} True{}:
      S{st, i, cv, [], bc, sd, 0, [], md, "", ""}
    case S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no} False{}:
      S{st, rf, i, br, [], sd, 0, [], md, "", ""}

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
# height, width, hidden): the reference's, the canvas's
def ptr.of(+rf: Img, +cv: Img, +fs: List<&2, String>) -> Ptr:
  ptr.side(Bool.and(String.eq(nth(fs, 0n), "1"), String.eq(nth(fs, 2n), "IMG")), Bool.pick(U32, String.eq(nth(fs, 1n), "ref"), 0, 1), f32.of(nth(fs, 4n)), f32.of(nth(fs, 5n)), Bool.pick(F32, String.eq(nth(fs, 1n), "ref"), f32.of(nth(fs, 10n)), f32.of(nth(fs, 16n))), Bool.pick(Img, String.eq(nth(fs, 1n), "ref"), rf, cv))

def ptr.qs() -> List<&2, W.Query>:
  [W.QTarget{"[data-pane]", "data-pane"}, W.QEvent{"offsetX"}, W.QEvent{"offsetY"}, W.QBox{"#photo-ref"}, W.QBox{"#photo-can"}]

# a loop starts (on the outline step, on a picture)
def down.go(ok: Bool, s: S, +side: U32, +p: B.P) -> S & W.Next:
  match ok s:
    case False{} t:
      (t, W.Keep{[]})
    case True{} S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no}:
      (S{st, rf, cv, br, bc, side, (side + 1 : U32), [p], md, bz, no}, W.Draw{[W.Prevent{}]})

def on.down.at(s: S, +q: Ptr) -> S & W.Next:
  match s q:
    case S{+st, rf, cv, br, bc, sd, pn, lv, md, bz, no} Ptr{ok, +side, p}:
      down.go(Bool.and(ok, U32.is_eq(st, 3)), S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no}, side, p)

def on.down(s: S, +v: String) -> S & W.Next:
  match s:
    case S{st, +rf, +cv, br, bc, sd, pn, lv, md, bz, no}:
      on.down.at(S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no}, ptr.of(rf, cv, W.fields(v)))

def u32.dist(+a: U32, +b: U32) -> U32:
  Bool.pick(U32, U32.is_lt(a, b), U32.sub(b, a), U32.sub(a, b))

# a point is kept when it is far enough from the last: |dx| + |dy| ≥ 1/150 of
# the picture's width (at least 2 pixels)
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
    case True{} S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no}:
      (S{st, rf, cv, br, bc, sd, pn, p <> lv, md, bz, no}, W.Draw{[]})

def move.gap(+i: Img) -> U32:
  U32.max(U32.div(img.w(i), 150), 2)

def on.move.at(s: S, +q: Ptr) -> S & W.Next:
  match s q:
    case S{st, +rf, +cv, br, bc, sd, +pn, +lv, md, bz, no} Ptr{ok, +side, +p}:
      move.go(Bool.and(Bool.and(ok, U32.is_eq(pn, (side + 1 : U32))), far(p, lv, move.gap(Bool.pick(Img, is_ref(side), rf, cv)))), S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no}, p)

def on.move.if(idle: Bool, s: S, +v: String) -> S & W.Next:
  match idle s:
    case True{} t:
      (t, W.Keep{[]})
    case False{} S{st, +rf, +cv, br, bc, sd, pn, lv, md, bz, no}:
      on.move.at(S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no}, ptr.of(rf, cv, W.fields(v)))

# (no loop being drawn: nothing to read)
def on.move(s: S, +v: String) -> S & W.Next:
  match s:
    case S{st, rf, cv, br, bc, sd, +pn, lv, md, bz, no}:
      on.move.if(U32.is_eq(pn, 0), S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no}, v)

# a loop with area under 1/400 of the picture's is a slip, not a blob
def big(+lv: List<&2, B.P>, +i: Img) -> Bool:
  Bool.and(Nat.is_ge(List.length(&2, B.P, lv), 3n), F32.is_ge(F32.mul(400.0, B.cov.area(B.cover([lv]))), F32.mul(U32.to_f32(img.w(i)), U32.to_f32(img.h(i)))))

def up.say(+side: U32, +n: U32) -> String:
  Bool.pick(String, U32.is_eq(n, 1),
    "The " ++ side.name(side) ++ " has its outline. Loops for parts that stick out (an arm, a hand) can overlap it: they join.",
    "The " ++ side.name(side) ++ " has " ++ U32.show(n) ++ " loops, joined where they overlap.")

def up.keep(+side: U32, +lv: List<&2, B.P>, bs: List<&2, List<&2, B.P>>, keep: Bool) -> List<&2, List<&2, B.P>>:
  match keep:
    case True{}:
      List.append(&2, List<&2, B.P>, bs, [lv])
    case False{}:
      bs

def up.note(s: S, +keep: Bool) -> S:
  match s:
    case S{st, rf, cv, +br, +bc, +sd, pn, lv, md, bz, no}:
      S{st, rf, cv, br, bc, sd, pn, lv, md, bz, Bool.pick(String, keep, up.say(sd, blobs.n(Bool.pick(List<&2, List<&2, B.P>>, is_ref(sd), br, bc))), "That loop was too small. Draw round the whole subject and lift your finger to close it.")}

def up.done(s: S, +keep: Bool) -> S:
  match s:
    case S{st, rf, cv, +br, +bc, +sd, pn, +lv, md, bz, no}:
      up.note(S{st, rf, cv, up.keep(sd, lv, br, Bool.and(keep, is_ref(sd))), up.keep(sd, lv, bc, Bool.and(keep, Bool.not(is_ref(sd)))), sd, 0, [], md, bz, ""}, keep)

def on.up.if(idle: Bool, s: S) -> S & W.Next:
  match idle s:
    case True{} t:
      (t, W.Keep{[]})
    case False{} S{st, +rf, +cv, br, bc, +sd, pn, +lv, md, bz, no}:
      (up.done(S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no}, big(lv, Bool.pick(Img, is_ref(sd), rf, cv))), W.Draw{[]})

def on.up(s: S) -> S & W.Next:
  match s:
    case S{st, rf, cv, br, bc, sd, +pn, lv, md, bz, no}:
      on.up.if(U32.is_eq(pn, 0), S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no})

def drop.last(bs: List<&2, List<&2, B.P>>) -> List<&2, List<&2, B.P>>:
  List.reverse(&2, List<&2, B.P>, List.drop(&2, List<&2, B.P>, List.reverse(&2, List<&2, B.P>, bs), 1n))

# Undo: the side's last loop; Clear: all of the side's
def on.undo(s: S) -> S:
  match s:
    case S{st, rf, cv, br, bc, +sd, pn, lv, md, bz, no}:
      S{st, rf, cv, Bool.pick(List<&2, List<&2, B.P>>, is_ref(sd), drop.last(br), br), Bool.pick(List<&2, List<&2, B.P>>, is_ref(sd), bc, drop.last(bc)), sd, 0, [], md, bz, ""}

def on.clear(s: S) -> S:
  match s:
    case S{st, rf, cv, br, bc, +sd, pn, lv, md, bz, no}:
      S{st, rf, cv, Bool.pick(List<&2, List<&2, B.P>>, is_ref(sd), [], br), Bool.pick(List<&2, List<&2, B.P>>, is_ref(sd), bc, []), sd, 0, [], md, bz, "The " ++ side.name(sd) ++ "'s loops are cleared."}

# Inputs
# ------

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
  msg.if(String.starts_with(tag, "go:"), MGo{u32.of(String.drop(tag, 3n))}, u =>
  msg.if(String.starts_with(tag, "side:"), MSide{u32.of(String.drop(tag, 5n))}, u =>
  msg.if(String.eq(tag, "undo"), MUndo{}, u =>
  msg.if(String.eq(tag, "clear"), MClear{}, u =>
  msg.if(String.eq(tag, "ghost"), MGhost{v}, u =>
  msg.if(String.starts_with(tag, "mode:"), MMode{String.drop(tag, 5n)}, u => MOther{})))))))))))

def apply(s: S, m: Msg) -> S & W.Next:
  match m:
    case MStart{}:
      on.start(s)
    case MImg{v}:
      draw(on.img(s, v))
    case MGo{k}:
      (s.go(s, k), W.Draw{[W.ScrollTo{0.0, False{}}]})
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
      (s, W.Keep{[W.SetVar{"--ghost", v}]})
    case MMode{m}:
      draw(s.mode(s, m))
    case MOther{}:
      (s, W.Keep{[]})

def update(s: S, i: W.Input) -> S & W.Next:
  match i:
    case W.Input{at, +tag, +v}:
      apply(s, msg.of(tag, v))

# Drawing (SVG, as text, in a picture's own pixels)
# -------------------------------------------------

def REF() -> String:
  "#00e5ff"

def CAN() -> String:
  "#ff3da5"

def svg.open(+w: U32, +h: U32) -> String:
  "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 " ++ U32.show(w) ++ " " ++ U32.show(h) ++ "' preserveAspectRatio='none'>"

# each blob a path of its own (so overlaps join, whichever way each was
# drawn), even-odd inside (as Blob.bend's cover)
def svg.blobs(bs: List<&2, List<&2, B.P>>, +attrs: String) -> String:
  match bs:
    case Nil{}:
      ""
    case Con{ps, t}:
      "<path d='" ++ B.path(ps) ++ "' fill-rule='evenodd' clip-rule='evenodd' " ++ attrs ++ "/>" ++ svg.blobs(t, attrs)

# the cover's outline: every blob's edge, masked off inside every blob, so
# only the union's edge shows (the outer half of a stroke 2·sw wide)
def svg.outline(+id: String, +bs: List<&2, List<&2, B.P>>, +color: String, +sw: F32) -> String:
  "<mask id='" ++ id ++ "' maskUnits='userSpaceOnUse' x='-100000' y='-100000' width='200000' height='200000'><rect x='-100000' y='-100000' width='200000' height='200000' fill='#fff'/>" ++ svg.blobs(bs, "fill='#000'") ++ "</mask><g mask='url(#" ++ id ++ ")'>" ++ svg.blobs(bs, "fill='none' stroke='" ++ color ++ "' stroke-width='" ++ F32.show(F32.mul(2.0, sw)) ++ "' stroke-linejoin='round'") ++ "</g>"

# the stroke's width: 1/250 of the picture's longer side
def sw.of(+i: Img) -> F32:
  F32.div(U32.to_f32(U32.max(img.w(i), img.h(i))), 250.0)

# a picture's loops while drawing: the cover tinted, its outline, and the loop
# being drawn
def marks(+id: String, +i: Img, +bs: List<&2, List<&2, B.P>>, +color: String, +lv: List<&2, B.P>, live: Bool) -> String:
  svg.open(img.w(i), img.h(i)) ++ "<g opacity='0.22'>" ++ svg.blobs(bs, "fill='" ++ color ++ "'") ++ "</g>" ++ svg.outline(id, bs, color, sw.of(i)) ++ Bool.pick(String, live, "<path d='" ++ B.path.open(lv) ++ "' fill='none' stroke='#ffd23f' stroke-width='" ++ F32.show(sw.of(i)) ++ "' stroke-linecap='round' stroke-linejoin='round'/>", "") ++ "</svg>"

def matrix(+f: B.Fit) -> String:
  match f:
    case B.Fit{+s, bx, by}:
      "matrix(" ++ F32.show(s) ++ " 0 0 " ++ F32.show(s) ++ " " ++ F32.show(bx) ++ " " ++ F32.show(by) ++ ")"

def fit.s(+f: B.Fit) -> F32:
  match f:
    case B.Fit{s, bx, by}:
      s

# Compare: over the canvas, the reference's cover fitted (scaled, moved):
# "outline", both outlines on the canvas, dimmed; "ghost" and "diff", the
# reference cut to its cover (its opacity the page's --ghost), and the
# outlines
def overlay(+ref: Img, +can: Img, +br: List<&2, List<&2, B.P>>, +bc: List<&2, List<&2, B.P>>, +f: B.Fit, +mode: String) -> String:
  svg.open(img.w(can), img.h(can)) ++ "<image href='" ++ img.url(can) ++ "' width='" ++ U32.show(img.w(can)) ++ "' height='" ++ U32.show(img.h(can)) ++ "'/>" ++
  Bool.pick(String, String.eq(mode, "outline"),
    "<rect width='" ++ U32.show(img.w(can)) ++ "' height='" ++ U32.show(img.h(can)) ++ "' fill='#000' opacity='0.45'/>",
    "<g transform='" ++ matrix(f) ++ "'><clipPath id='cut'>" ++ svg.blobs(br, "") ++ "</clipPath><image class='ghost' clip-path='url(#cut)' href='" ++ img.url(ref) ++ "' width='" ++ U32.show(img.w(ref)) ++ "' height='" ++ U32.show(img.h(ref)) ++ "'/></g>") ++
  svg.outline("o-can", bc, CAN(), sw.of(can)) ++
  "<g class='fitted' transform='" ++ matrix(f) ++ "'>" ++ svg.outline("o-ref", br, REF(), F32.div(sw.of(can), fit.s(f))) ++ "</g></svg>"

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

def tab(+side: U32, +k: U32, +label: String, +n: U32) -> W.Html:
  W.el("button", [W.Prop{"type", "button"}, W.cls(Bool.pick(String, U32.is_eq(side, k), "tab on", "tab")), W.On{"click", "side:" ++ U32.show(k)}], [W.text(label ++ Bool.pick(String, U32.is_eq(n, 0), "", " ✓"))])

# (nothing above the pictures changes while a loop is drawn: the page would
# move under the finger)
def outline.say(+side: U32, +nr: U32, +nc: U32) -> String:
  Bool.pick(String, U32.is_eq(Bool.pick(U32, is_ref(side), nr, nc), 0),
    "Draw one closed loop round the whole subject on the " ++ side.name(side) ++ ". Parts that stick out (an arm, a hand) can get loops of their own: overlaps join.",
  Bool.pick(String, U32.is_eq(Bool.pick(U32, is_ref(side), nc, nr), 0),
    "Now the same subject on the " ++ side.name(Bool.pick(U32, is_ref(side), 1, 0)) ++ ".",
    "Add loops, or compare. Drawing again adds to the outline; Undo takes the last loop away."))

def outline.view(+rf: Img, +cv: Img, +br: List<&2, List<&2, B.P>>, +bc: List<&2, List<&2, B.P>>, +side: U32, +pen: U32, +lv: List<&2, B.P>) -> W.Html:
  W.el("section", [W.cls("pins blobs")],
    [W.el("p", [W.cls("say")], [W.text(outline.say(side, blobs.n(br), blobs.n(bc)))]),
     W.el("div", [W.cls("tools")],
       [W.el("div", [W.cls("tabs sides")], [tab(side, 0, "Reference", blobs.n(br)), tab(side, 1, "Canvas", blobs.n(bc))])]),
     W.el("div", [W.cls("panes")],
       [pane("ref", rf, is_ref(side), marks("m-ref", rf, br, REF(), lv, U32.is_eq(pen, 1))),
        pane("can", cv, Bool.not(is_ref(side)), marks("m-can", cv, bc, CAN(), lv, U32.is_eq(pen, 2)))]),
     W.el("div", [W.cls("bar")],
       [btn.if(U32.is_ne(blobs.n(Bool.pick(List<&2, List<&2, B.P>>, is_ref(side), br, bc)), 0), "undo", "", "Undo"),
        btn.if(U32.is_ne(blobs.n(Bool.pick(List<&2, List<&2, B.P>>, is_ref(side), br, bc)), 0), "clear", "", "Clear"),
        btn.if(Bool.and(U32.is_ne(blobs.n(br), 0), U32.is_ne(blobs.n(bc), 0)), "go:4", "primary", "Compare →")])])

# Step 4: compare
def mode.btn(+cur: String, +m: String, +label: String) -> W.Html:
  W.el("button", [W.Prop{"type", "button"}, W.cls(Bool.pick(String, String.eq(cur, m), "tab on", "tab")), W.On{"click", "mode:" ++ m}], [W.text(label)])

def legend(+color: String, +label: String) -> W.Html:
  W.el("span", [W.cls("key"), W.Prop{"style", "--c:" ++ color}], [W.text(label)])

def compare.view(+rf: Img, +cv: Img, +br: List<&2, List<&2, B.P>>, +bc: List<&2, List<&2, B.P>>, +f: B.Fit, +mode: String) -> W.Html:
  W.el("section", [W.cls("compare")],
    [W.el("p", [W.cls("say")], [W.text("The reference's outline, scaled to the same area as yours and centred on it. Where the two part, the proportions differ.")]),
     W.el("div", [W.cls("keys")], [legend(REF(), "reference"), legend(CAN(), "your canvas")]),
     W.el("div", [W.cls("tabs")], [mode.btn(mode, "outline", "Outlines"), mode.btn(mode, "ghost", "Ghost"), mode.btn(mode, "diff", "Difference")]),
     W.el("label", [W.cls(Bool.pick(String, String.eq(mode, "outline"), "fade off", "fade"))],
       [W.el("span", [], [W.text("Reference")]),
        W.el("input", [W.Prop{"type", "range"}, W.Prop{"min", "0"}, W.Prop{"max", "1"}, W.Prop{"step", "0.01"}, W.Once{"value", "0.55"}, W.On{"input", "ghost"}], [])]),
     W.el("div", [W.cls("pane on view " ++ mode)],
       [W.el("img", [W.Prop{"src", img.url(cv)}, W.Prop{"alt", "Canvas"}], []),
        W.HRaw{"div", "", [W.cls("marks")], overlay(rf, cv, br, bc, f, mode)}]),
     W.el("div", [W.cls("bar")], [btn("go:3", "", "← Adjust the outlines")])])

def compare.go(+rf: Img, +cv: Img, +br: List<&2, List<&2, B.P>>, +bc: List<&2, List<&2, B.P>>, +mode: String, m: Maybe<&2, B.Fit>) -> W.Html:
  match m:
    case None{}:
      W.el("section", [W.cls("compare")],
        [W.el("p", [W.cls("say")], [W.text("Outline the subject on both pictures first.")]),
         btn("go:3", "primary", "← Outline")])
    case Some{+f}:
      compare.view(rf, cv, br, bc, f, mode)

def compare(+rf: Img, +cv: Img, +br: List<&2, List<&2, B.P>>, +bc: List<&2, List<&2, B.P>>, +mode: String) -> W.Html:
  compare.go(rf, cv, br, bc, mode, B.fit(br, bc))

def body.go(+rf: Img, +cv: Img, +br: List<&2, List<&2, B.P>>, +bc: List<&2, List<&2, B.P>>, +side: U32, +pen: U32, +lv: List<&2, B.P>, +mode: String, +busy: String, a: Bool, b: Bool, c: Bool) -> W.Html:
  match a b c:
    case True{} _ _:
      photo.step("ref", rf, String.eq(busy, "ref"), "The reference", "Photograph your model or the picture you are copying, or choose one from your library.", 2, "Next: the canvas →")
    case False{} True{} _:
      photo.step("can", cv, String.eq(busy, "can"), "Your canvas", "Photograph your canvas straight on, filling the frame, in even light.", 3, "Next: outline →")
    case False{} False{} True{}:
      outline.view(rf, cv, br, bc, side, pen, lv)
    case False{} False{} False{}:
      compare(rf, cv, br, bc, mode)

def view(s: S) -> W.Html:
  match s:
    case S{+st, +rf, +cv, +br, +bc, +side, +pen, +lv, +mode, +busy, +no}:
      W.el("main", [W.cls("app s" ++ U32.show(st))],
        [head(st, img.has(rf), img.has(cv), Bool.and(U32.is_ne(blobs.n(br), 0), U32.is_ne(blobs.n(bc), 0))),
         note(no),
         body.go(rf, cv, br, bc, side, pen, lv, mode, busy, U32.is_eq(st, 1), U32.is_eq(st, 2), U32.is_eq(st, 3)),
         W.el("footer", [], [W.text("Photos stay on this device. The fit runs in Bend, here.")])])

def step(s: S, i: W.Input) -> S & W.Out:
  W.app.keep.step(~S, ~update, ~view, s, i)
