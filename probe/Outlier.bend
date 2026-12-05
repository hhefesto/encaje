import Base

# One pin off among four: the fit spreads its error (pin 3, with the most
# leverage, ends up furthest; pin 4, moved 12 px, next). probe/page.mjs
# checks the page against these numbers.
import ../Q.bend as Q
import ../Geom.bend as G

def show.c(c: G.C) -> String:
  match c:
    case G.C{x, y}:
      "(" ++ Q.q.fixed(x, 3n) ++ ", " ++ Q.q.fixed(y, 3n) ++ ")"

def e.line(e: G.C) -> String:
  match e:
    case G.C{+x, +y}:
      "e=(" ++ Q.q.fixed(x, 3n) ++ ", " ++ Q.q.fixed(y, 3n) ++ ") |e|=" ++ Q.q.sqrt_fixed(Q.q.add(Q.q.mul(x, x), Q.q.mul(y, y)), 3n) ++ " n2=" ++ Q.q.fixed(Q.q.add(Q.q.mul(x, x), Q.q.mul(y, y)), 3n)

def lines(es: List<&2, G.C>) -> String:
  match es:
    case Nil{}:
      ""
    case Con{e, t}:
      e.line(e) ++ "\n" ++ lines(t)

# feats → sim: (x,y) ↦ 1.5(x − 0.2y) + 60, 1.5(0.2x + y) + 40, pin 4 + (12, 0)
def ps() -> List<&2, G.Pin>:
  [G.Pin{G.c.of(100, 120), G.C{Q.q.of(174), Q.q.of(250)}},
   G.Pin{G.c.of(300, 140), G.C{Q.q.of(468), Q.q.of(340)}},
   G.Pin{G.c.of(200, 380), G.C{Q.q.of(246), Q.q.of(670)}},
   G.Pin{G.c.of(150, 520), G.C{Q.q.of(141), Q.q.of(865)}}]

def go(m: Maybe<&2, G.Sim>) -> String:
  match m:
    case None{}:
      "none"
    case Some{+s}:
      lines(G.errs(s, ps()))

def main() -> IO(Unit):
  do IO<Unit>:
    IO.print(go(G.fit(ps())))
