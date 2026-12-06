import Base
import ../bend-frp/Web.bend as W
import ../Blob.bend as B

# encaje: the page. A bend-frp app: every state is a fold of the page's
# inputs, and the view a function of the state.
#
#   1 Reference   a photo of the model, or a picture chosen
#   2 Canvas      a photo of the painting, straight on, filling the frame
#   3 Outline     on each picture, the subject covered: closed loops drawn
#                 with a finger (or the mouse), each moved onto the picture's
#                 edges near it as the finger lifts (Blob.bend's snap; it can
#                 be turned off); a brush then adds to the cover or takes
#                 from it. One loop round the whole subject will do; more
#                 loops add parts that stick out (an arm, a hand), and where
#                 they overlap they join
#   4 Compare     the reference's cover, scaled to the canvas's area and
#                 centred on it (Blob.bend's fit), over the canvas: its
#                 outline, or the reference itself cut to it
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

# step: 1..4; ref, can: the pictures; br, bc: their covers (what was done on
# each, in order); side: the picture shown for drawing on a phone (0
# reference, 1 canvas), and the one Undo and Clear act on; pen: the picture a
# loop or stroke is being drawn on (0 none, 1 reference, 2 canvas), live: its
# points so far, last first; mode: what Compare shows ("outline", "ghost",
# "diff"); busy: the slot a picture is being read for ("": none); note: a
# passing message; tl: the tools
type S is Data:
  S{+step: U32, +ref: Img, +can: Img, +br: List<&2, B.Op>, +bc: List<&2, B.Op>, +side: U32, +pen: U32, +live: List<&2, B.P>, +mode: String, +busy: String, +note: String, +tl: T}

def img.none() -> Img:
  Img{"", 0, 0}

def init() -> S:
  S{1, img.none(), img.none(), [], [], 0, 0, [], "outline", "", "", T{0, 20, True{}}}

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
    case S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl}:
      S{st, rf, cv, br, bc, sd, pn, lv, md, bz, n, tl}

def s.go(s: S, +k: U32) -> S:
  match s:
    case S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl}:
      S{k, rf, cv, br, bc, sd, 0, [], md, bz, "", tl}

def s.side(s: S, +k: U32) -> S:
  match s:
    case S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl}:
      S{st, rf, cv, br, bc, k, 0, [], md, bz, no, tl}

def s.mode(s: S, +m: String) -> S:
  match s:
    case S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl}:
      S{st, rf, cv, br, bc, sd, pn, lv, m, bz, no, tl}

def s.busy(s: S, +b: String) -> S:
  match s:
    case S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl}:
      S{st, rf, cv, br, bc, sd, pn, lv, md, b, "", tl}

def s.tool(s: S, +k: U32) -> S:
  match s:
    case S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, T{tk, z, sn}}:
      S{st, rf, cv, br, bc, sd, 0, [], md, bz, "", T{k, z, sn}}

def s.size(s: S, +k: U32) -> S:
  match s:
    case S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, T{tk, z, sn}}:
      S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, T{tk, U32.clamp(k, 4, 120), sn}}

def s.snap(s: S) -> S:
  match s:
    case S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, T{tk, z, sn}}:
      S{st, rf, cv, br, bc, sd, pn, lv, md, bz, Bool.pick(String, sn, "New loops stay as drawn.", "New loops go onto the picture's edges near them."), T{tk, z, Bool.not(sn)}}

# a new picture in a slot: its cover goes (it was drawn on the old one)
def s.img(s: S, is_r: Bool, +i: Img) -> S:
  match s is_r:
    case S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl} True{}:
      S{st, i, cv, [], bc, sd, 0, [], md, "", "", tl}
    case S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl} False{}:
      S{st, rf, i, br, [], sd, 0, [], md, "", "", tl}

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

# a loop or a stroke starts (on the outline step, on a picture)
def down.go(ok: Bool, s: S, +side: U32, +p: B.P) -> S & W.Next:
  match ok s:
    case False{} t:
      (t, W.Keep{[]})
    case True{} S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl}:
      (S{st, rf, cv, br, bc, side, (side + 1 : U32), [p], md, bz, no, tl}, W.Draw{[W.Prevent{}]})

def on.down.at(s: S, +q: Ptr) -> S & W.Next:
  match s q:
    case S{+st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl} Ptr{ok, +side, p}:
      down.go(Bool.and(ok, U32.is_eq(st, 3)), S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl}, side, p)

def on.down(s: S, +v: String) -> S & W.Next:
  match s:
    case S{st, +rf, +cv, br, bc, sd, pn, lv, md, bz, no, tl}:
      on.down.at(S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl}, ptr.of(rf, cv, W.fields(v)))

def u32.dist(+a: U32, +b: U32) -> U32:
  Bool.pick(U32, U32.is_lt(a, b), U32.sub(b, a), U32.sub(a, b))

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
    case True{} S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl}:
      (S{st, rf, cv, br, bc, sd, pn, p <> lv, md, bz, no, tl}, W.Draw{[]})

# a loop: a point every 1/150 of the picture's width (at least 2 pixels); a
# stroke: every third of the brush's radius (Blob.bend fills between)
def move.gap(+t: T, +i: Img) -> U32:
  Bool.pick(U32, U32.is_eq(t.tool(t), 0), U32.max(U32.div(img.w(i), 150), 2), U32.max(U32.div(rad(t, i), 3), 1))

def on.move.at(s: S, +q: Ptr) -> S & W.Next:
  match s q:
    case S{st, +rf, +cv, br, bc, sd, +pn, +lv, md, bz, no, +tl} Ptr{ok, +side, +p}:
      move.go(Bool.and(Bool.and(ok, U32.is_eq(pn, (side + 1 : U32))), far(p, lv, move.gap(tl, Bool.pick(Img, is_ref(side), rf, cv)))), S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl}, p)

def on.move.if(idle: Bool, s: S, +v: String) -> S & W.Next:
  match idle s:
    case True{} t:
      (t, W.Keep{[]})
    case False{} S{st, +rf, +cv, br, bc, sd, pn, lv, md, bz, no, tl}:
      on.move.at(S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl}, ptr.of(rf, cv, W.fields(v)))

# (no loop being drawn: nothing to read)
def on.move(s: S, +v: String) -> S & W.Next:
  match s:
    case S{st, rf, cv, br, bc, sd, +pn, lv, md, bz, no, tl}:
      on.move.if(U32.is_eq(pn, 0), S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl}, v)

# a loop with area under 1/400 of the picture's is a slip, not a loop
def big(+lv: List<&2, B.P>, +i: Img) -> Bool:
  Bool.and(Nat.is_ge(List.length(&2, B.P, lv), 3n), F32.is_ge(F32.mul(400.0, B.cov.area(B.cover([B.Loop{lv}]))), F32.mul(U32.to_f32(img.w(i)), U32.to_f32(img.h(i)))))

def up.say(+side: U32, +n: U32) -> String:
  Bool.pick(String, U32.is_eq(n, 1),
    "The " ++ side.name(side) ++ " has its outline. Touch it up with the brush, or add loops for parts that stick out: they join.",
    "The " ++ side.name(side) ++ " has " ++ U32.show(n) ++ " loops and strokes.")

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
    case False{} S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl}:
      (S{st, rf, cv, br, bc, sd, 0, [], md, bz, "That loop was too small. Draw round the whole subject and lift your finger to close it.", tl}, W.Draw{[]})
    case True{} S{st, +rf, +cv, +br, +bc, +sd, pn, +lv, md, bz, no, +tl}:
      (S{st, rf, cv, side.put(sd, B.Loop{lv}, br, is_ref(sd)), side.put(sd, B.Loop{lv}, bc, Bool.not(is_ref(sd))), sd, 0, [], md, bz, up.say(sd, (ops.n(Bool.pick(List<&2, B.Op>, is_ref(sd), br, bc)) + 1 : U32)), tl}, W.Draw{snap.fx(t.snap(tl), sd, Bool.pick(Img, is_ref(sd), rf, cv), lv)})

# a stroke ends: kept as it is
def up.brush(s: S) -> S & W.Next:
  match s:
    case S{st, +rf, +cv, +br, +bc, +sd, pn, +lv, md, bz, no, +tl}:
      (S{st, rf, cv, side.put(sd, B.Brush{U32.is_eq(t.tool(tl), 1), rad(tl, Bool.pick(Img, is_ref(sd), rf, cv)), lv}, br, is_ref(sd)), side.put(sd, B.Brush{U32.is_eq(t.tool(tl), 1), rad(tl, Bool.pick(Img, is_ref(sd), rf, cv)), lv}, bc, Bool.not(is_ref(sd))), sd, 0, [], md, bz, "", tl}, W.Draw{[]})

def up.kind(loop: Bool, s: S) -> S & W.Next:
  match loop s:
    case True{} S{st, +rf, +cv, br, bc, +sd, pn, +lv, md, bz, no, tl}:
      up.loop(big(lv, Bool.pick(Img, is_ref(sd), rf, cv)), S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl})
    case False{} t:
      up.brush(t)

def on.up.if(idle: Bool, s: S) -> S & W.Next:
  match idle s:
    case True{} t:
      (t, W.Keep{[]})
    case False{} S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, +tl}:
      up.kind(U32.is_eq(t.tool(tl), 0), S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl})

def on.up(s: S) -> S & W.Next:
  match s:
    case S{st, rf, cv, br, bc, sd, +pn, lv, md, bz, no, tl}:
      on.up.if(U32.is_eq(pn, 0), S{st, rf, cv, br, bc, sd, pn, lv, md, bz, no, tl})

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
    case True{} S{st, +rf, cv, br, bc, sd, pn, lv, md, bz, no, tl}:
      S{st, rf, cv, snap.last(List.reverse(&2, B.Op, br), rf, d), bc, sd, pn, lv, md, bz, no, tl}
    case False{} S{st, rf, +cv, br, bc, sd, pn, lv, md, bz, no, tl}:
      S{st, rf, cv, br, snap.last(List.reverse(&2, B.Op, bc), cv, d), sd, pn, lv, md, bz, no, tl}

def on.snap(s: S, +v: String) -> S:
  on.snap.side(String.eq(String.take(v, 3n), "ref"), s, String.drop(v, 4n))

def drop.last(os: List<&2, B.Op>) -> List<&2, B.Op>:
  List.reverse(&2, B.Op, List.drop(&2, B.Op, List.reverse(&2, B.Op, os), 1n))

# Undo: the side's last loop or stroke; Clear: all of the side's
def on.undo(s: S) -> S:
  match s:
    case S{st, rf, cv, br, bc, +sd, pn, lv, md, bz, no, tl}:
      S{st, rf, cv, Bool.pick(List<&2, B.Op>, is_ref(sd), drop.last(br), br), Bool.pick(List<&2, B.Op>, is_ref(sd), bc, drop.last(bc)), sd, 0, [], md, bz, "", tl}

def on.clear(s: S) -> S:
  match s:
    case S{st, rf, cv, br, bc, +sd, pn, lv, md, bz, no, tl}:
      S{st, rf, cv, Bool.pick(List<&2, B.Op>, is_ref(sd), [], br), Bool.pick(List<&2, B.Op>, is_ref(sd), bc, []), sd, 0, [], md, bz, "The " ++ side.name(sd) ++ "'s outline is cleared.", tl}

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
  MTool{+k: U32}
  MSize{+v: String}
  MSnapOn{}
  MSnap{+v: String}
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
  msg.if(String.starts_with(tag, "go:"), MGo{u32.of(String.drop(tag, 3n))}, u =>
  msg.if(String.starts_with(tag, "side:"), MSide{u32.of(String.drop(tag, 5n))}, u =>
  msg.if(String.starts_with(tag, "tool:"), MTool{u32.of(String.drop(tag, 5n))}, u =>
  msg.if(String.eq(tag, "size"), MSize{v}, u =>
  msg.if(String.eq(tag, "snapon"), MSnapOn{}, u =>
  msg.if(String.eq(tag, "undo"), MUndo{}, u =>
  msg.if(String.eq(tag, "clear"), MClear{}, u =>
  msg.if(String.eq(tag, "ghost"), MGhost{v}, u =>
  msg.if(String.starts_with(tag, "mode:"), MMode{String.drop(tag, 5n)}, u => MOther{})))))))))))))))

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
    case MTool{k}:
      draw(s.tool(s, k))
    case MSize{v}:
      draw(s.size(s, u32.of(v)))
    case MSnapOn{}:
      draw(s.snap(s))
    case MSnap{v}:
      draw(on.snap(s, v))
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
def overlay(+ref: Img, +can: Img, +br: List<&2, B.Op>, +bc: List<&2, B.Op>, +f: B.Fit, +mode: String) -> String:
  svg.open(img.w(can), img.h(can)) ++ "<image href='" ++ img.url(can) ++ "' width='" ++ U32.show(img.w(can)) ++ "' height='" ++ U32.show(img.h(can)) ++ "'/>" ++
  Bool.pick(String, String.eq(mode, "outline"),
    "<rect width='" ++ U32.show(img.w(can)) ++ "' height='" ++ U32.show(img.h(can)) ++ "' fill='#000' opacity='0.45'/>",
    "<g transform='" ++ matrix(f) ++ "'>" ++ svg.mask("cut", br) ++ "<image class='ghost' mask='url(#cut)' href='" ++ img.url(ref) ++ "' width='" ++ U32.show(img.w(ref)) ++ "' height='" ++ U32.show(img.h(ref)) ++ "'/></g>") ++
  svg.cover("o-can", bc, CAN(), sw.of(can), img.w(can), img.h(can), False{}) ++
  "<g class='fitted' transform='" ++ matrix(f) ++ "'>" ++ svg.cover("o-ref", br, REF(), F32.div(sw.of(can), fit.s(f)), img.w(ref), img.h(ref), False{}) ++ "</g></svg>"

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
def preset(+slot: String, +label: String) -> W.Html:
  W.el("button", [W.Prop{"type", "button"}, W.cls("pick preset"), W.Prop{"data-slot", slot}, W.Prop{"data-src", "default/" ++ slot ++ ".jpg"}],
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

# Steps 1 and 2: a picture, taken or chosen
def photo.empty(+slot: String, +busy: Bool, +title: String, +tip: String) -> W.Html:
  W.el("div", [W.cls(Bool.pick(String, busy, "drop busy", "drop"))],
    [W.el("h2", [], [W.text(title)]),
     W.el("p", [W.cls("tip")], [W.text(tip)]),
     W.el("div", [W.cls("picks")],
       [picker(slot, True{}, "primary", "Take a photo", "◉"),
        picker(slot, False{}, "", "Choose a picture", "▤"),
        preset(slot, "Use the default")]),
     W.el("p", [W.cls("wait")], [W.text("Reading the picture…")])])

def photo.full(+slot: String, +i: Img, +busy: Bool, +title: String, +next: U32, +next_label: String) -> W.Html:
  W.el("div", [W.cls(Bool.pick(String, busy, "shot busy", "shot"))],
    [W.el("h2", [], [W.text(title)]),
     W.el("div", [W.cls("frame")], [W.el("img", [W.Prop{"src", img.url(i)}, W.Prop{"alt", title}], [])]),
     W.el("p", [W.cls("dims")], [W.text(U32.show(img.w(i)) ++ " × " ++ U32.show(img.h(i)) ++ " px")]),
     W.el("div", [W.cls("picks")],
       [picker(slot, True{}, "", "Retake", "◉"),
        picker(slot, False{}, "", "Choose another", "▤"),
        preset(slot, "Default"),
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

# (nothing above the pictures changes while a loop is drawn: the page would
# move under the finger)
def outline.say(+side: U32, +nr: U32, +nc: U32) -> String:
  Bool.pick(String, U32.is_eq(Bool.pick(U32, is_ref(side), nr, nc), 0),
    "Draw one closed loop round the whole subject on the " ++ side.name(side) ++ ". It goes onto the picture's edges as you lift your finger; then touch it up with the brush.",
  Bool.pick(String, U32.is_eq(Bool.pick(U32, is_ref(side), nc, nr), 0),
    "Now the same subject on the " ++ side.name(Bool.pick(U32, is_ref(side), 1, 0)) ++ ".",
    "Touch up with the brush (+ adds, − takes away), add loops, or compare. Undo takes the last loop or stroke away."))

def outline.view(+rf: Img, +cv: Img, +br: List<&2, B.Op>, +bc: List<&2, B.Op>, +side: U32, +pen: U32, +lv: List<&2, B.P>, +t: T) -> W.Html:
  W.el("section", [W.cls("pins blobs")],
    [W.el("p", [W.cls("say")], [W.text(outline.say(side, ops.n(br), ops.n(bc)))]),
     W.el("div", [W.cls("tools")],
       [W.el("div", [W.cls("tabs sides")], [tab(side, 0, "Reference", ops.n(br)), tab(side, 1, "Canvas", ops.n(bc))]),
        tools.view(t),
        size.view(t),
        snap.view(t)]),
     W.el("div", [W.cls("panes")],
       [pane("ref", rf, is_ref(side), marks("m-ref", rf, br, REF(), t, lv, U32.is_eq(pen, 1))),
        pane("can", cv, Bool.not(is_ref(side)), marks("m-can", cv, bc, CAN(), t, lv, U32.is_eq(pen, 2)))]),
     W.el("div", [W.cls("bar")],
       [btn.if(U32.is_ne(ops.n(Bool.pick(List<&2, B.Op>, is_ref(side), br, bc)), 0), "undo", "", "Undo"),
        btn.if(U32.is_ne(ops.n(Bool.pick(List<&2, B.Op>, is_ref(side), br, bc)), 0), "clear", "", "Clear"),
        btn.if(Bool.and(U32.is_ne(ops.n(br), 0), U32.is_ne(ops.n(bc), 0)), "go:4", "primary", "Compare →")])])

# Step 4: compare
def mode.btn(+cur: String, +m: String, +label: String) -> W.Html:
  W.el("button", [W.Prop{"type", "button"}, W.cls(Bool.pick(String, String.eq(cur, m), "tab on", "tab")), W.On{"click", "mode:" ++ m}], [W.text(label)])

def legend(+color: String, +label: String) -> W.Html:
  W.el("span", [W.cls("key"), W.Prop{"style", "--c:" ++ color}], [W.text(label)])

def compare.view(+rf: Img, +cv: Img, +br: List<&2, B.Op>, +bc: List<&2, B.Op>, +f: B.Fit, +mode: String) -> W.Html:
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

def compare.go(+rf: Img, +cv: Img, +br: List<&2, B.Op>, +bc: List<&2, B.Op>, +mode: String, m: Maybe<&2, B.Fit>) -> W.Html:
  match m:
    case None{}:
      W.el("section", [W.cls("compare")],
        [W.el("p", [W.cls("say")], [W.text("Outline the subject on both pictures first.")]),
         btn("go:3", "primary", "← Outline")])
    case Some{+f}:
      compare.view(rf, cv, br, bc, f, mode)

def compare(+rf: Img, +cv: Img, +br: List<&2, B.Op>, +bc: List<&2, B.Op>, +mode: String) -> W.Html:
  compare.go(rf, cv, br, bc, mode, B.fit(br, bc))

def body.go(+rf: Img, +cv: Img, +br: List<&2, B.Op>, +bc: List<&2, B.Op>, +side: U32, +pen: U32, +lv: List<&2, B.P>, +mode: String, +busy: String, +t: T, a: Bool, b: Bool, c: Bool) -> W.Html:
  match a b c:
    case True{} _ _:
      photo.step("ref", rf, String.eq(busy, "ref"), "The reference", "Photograph your model or the picture you are copying, or choose one from your library.", 2, "Next: the canvas →")
    case False{} True{} _:
      photo.step("can", cv, String.eq(busy, "can"), "Your canvas", "Photograph your canvas straight on, filling the frame, in even light.", 3, "Next: outline →")
    case False{} False{} True{}:
      outline.view(rf, cv, br, bc, side, pen, lv, t)
    case False{} False{} False{}:
      compare(rf, cv, br, bc, mode)

def view(s: S) -> W.Html:
  match s:
    case S{+st, +rf, +cv, +br, +bc, +side, +pen, +lv, +mode, +busy, +no, +tl}:
      W.el("main", [W.cls("app s" ++ U32.show(st))],
        [head(st, img.has(rf), img.has(cv), Bool.and(U32.is_ne(ops.n(br), 0), U32.is_ne(ops.n(bc), 0))),
         note(no),
         body.go(rf, cv, br, bc, side, pen, lv, mode, busy, tl, U32.is_eq(st, 1), U32.is_eq(st, 2), U32.is_eq(st, 3)),
         W.el("footer", [], [W.text("Photos stay on this device. The fit and the snapping run in Bend, here.")])])

def step(s: S, i: W.Input) -> S & W.Out:
  W.app.keep.step(~S, ~update, ~view, s, i)
