import Base
import ../Blob.bend as B
import ../Default.bend as D

# The default result's covers and their fit, worked (the flake's `fit` check
# compares the output with probe/Default.expected): the user's outlines of
# 12-08 on the default pair (Default.bend), the reference's on 801 × 1397,
# the canvas's on 1682 × 2097. The page's own fit of the same outlines,
# drawn again with the mouse (probe/page.mjs, 12-11), was scale 1.5655,
# turn 0.2933°, move (243.19, −26.21): this is that fit to 2.4 pixels of
# the canvas's 1682 (there the canvas's loop was these corners joined by
# the mouse's steps, 509 points).

def fit.bx(+f: B.Fit) -> F32:
  match f:
    case B.Fit{ax, ay, bx, by, o}:
      bx

def fit.by(+f: B.Fit) -> F32:
  match f:
    case B.Fit{ax, ay, bx, by, o}:
      by

def show.fit(m: Maybe<&2, B.Fit>) -> String:
  match m:
    case None{}:
      "none"
    case Some{+f}:
      "s=" ++ F32.show(B.fit.s(f)) ++ " turn=" ++ F32.show(B.fit.deg(f)) ++ "° b=(" ++ F32.show(fit.bx(f)) ++ ", " ++ F32.show(fit.by(f)) ++ ") share=" ++ F32.show(B.fit.o(f))

def inv.of(m: Maybe<&2, B.Fit>) -> Maybe<&2, B.Fit>:
  match m:
    case None{}:
      None{}
    case Some{+f}:
      Some{B.fit.inv(f)}

def n.of(ps: List<&2, B.P>) -> String:
  Nat.show(List.length(&2, B.P, ps))

def main() -> IO(Unit):
  do IO<Unit>:
    IO.print("points " ++ n.of(D.ref.loop()) ++ " on the reference, " ++ n.of(D.can.loop()) ++ " on the canvas")
    IO.print("fit " ++ show.fit(B.fit(D.ref(801, 1397), D.can(1682, 2097))))
    # the other way (the canvas's lines over the reference go by it)
    IO.print("inv " ++ show.fit(inv.of(B.fit(D.ref(801, 1397), D.can(1682, 2097)))))
