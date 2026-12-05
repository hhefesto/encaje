import Base
import ../Q.bend as Q
import ../Geom.bend as G

# The fit run on worked examples (the flake's `fit` check compares the output
# with probe/Fit.expected).

def show.c(c: G.C) -> String:
  match c:
    case G.C{x, y}:
      "(" ++ Q.q.show(x) ++ ", " ++ Q.q.show(y) ++ ")"

def show.sim(m: Maybe<&2, G.Sim>) -> String:
  match m:
    case None{}:
      "none"
    case Some{G.Sim{a, b}}:
      "a=" ++ show.c(a) ++ " b=" ++ show.c(b)

# z ↦ (2 + i)·z + (10 − 3i)
def s1() -> G.Sim:
  G.Sim{G.C{Q.q.of(2), Q.q.of(1)}, G.C{Q.q.of(10), Q.q.neg(Q.q.of(3))}}

def rs() -> List<&2, G.C>:
  [G.c.of(0, 0), G.c.of(100, 0), G.c.of(0, 50), G.c.of(37, 81)]

# one canvas pin off by (3, -1)
def noisy() -> List<&2, G.Pin>:
  [G.Pin{G.c.of(0, 0), G.c.of(0, 0)}, G.Pin{G.c.of(100, 0), G.c.of(200, 0)}, G.Pin{G.c.of(0, 100), G.c.of(3, 199)}]

def main() -> IO(Unit):
  do IO<Unit>:
    IO.print(show.sim(G.fit(G.pairs.by(s1(), rs()))))
    IO.print(Bool.show(G.maybe.sim.is(G.fit(G.pairs.by(s1(), rs())), s1())))
    IO.print(show.sim(G.fit([G.Pin{G.c.of(5, 5), G.c.of(1, 1)}, G.Pin{G.c.of(5, 5), G.c.of(9, 9)}])))
    IO.print(show.sim(G.fit(noisy())))
    IO.print(Q.q.fixed(Q.q.of_dec("-12.375"), 2n) ++ " " ++ Q.q.fixed(Q.q.of_dec("0.005"), 2n) ++ " " ++ Q.q.show(Q.q.of_dec("40.50")) ++ " " ++ Q.q.sqrt_fixed(Q.q.of(2), 3n))
