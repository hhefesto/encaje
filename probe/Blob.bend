import Base
import ../Blob.bend as B

# Blob.bend's covers and fit on worked examples (the flake's `fit` check
# compares the output with probe/Blob.expected).

def show.cov(+c: B.Cov) -> String:
  match c:
    case B.Cov{a, x, y}:
      "area " ++ F32.show(a) ++ " centroid (" ++ F32.show(x) ++ ", " ++ F32.show(y) ++ ")"

def show.fit(m: Maybe<&2, B.Fit>) -> String:
  match m:
    case None{}:
      "none"
    case Some{B.Fit{s, x, y}}:
      "s=" ++ F32.show(s) ++ " b=(" ++ F32.show(x) ++ ", " ++ F32.show(y) ++ ")"

def sq(+x: U32, +y: U32, +n: U32) -> List<&2, B.P>:
  [B.P{x, y}, B.P{(x + n : U32), y}, B.P{(x + n : U32), (y + n : U32)}, B.P{x, (y + n : U32)}]

# a 10 x 10 square, and its image under z ↦ 2z + (3, 4), drawn the other way
def sq2() -> List<&2, B.P>:
  [B.P{3, 4}, B.P{3, 24}, B.P{23, 24}, B.P{23, 4}]

# an L: the 20 x 20 square without its top-right 10 x 10; area 300, centroid
# (25/3, 35/3)
def ell() -> List<&2, B.P>:
  [B.P{0, 0}, B.P{10, 0}, B.P{10, 10}, B.P{20, 10}, B.P{20, 20}, B.P{0, 20}]

# a triangle of area 200: centroid (20/3, 40/3)
def tri() -> List<&2, B.P>:
  [B.P{0, 0}, B.P{20, 20}, B.P{0, 20}]

# a figure eight (crosses itself): two triangles of area 25 each
def eight() -> List<&2, B.P>:
  [B.P{0, 0}, B.P{10, 0}, B.P{0, 10}, B.P{10, 10}]

def main() -> IO(Unit):
  do IO<Unit>:
    IO.print("square " ++ show.cov(B.cover([sq(0, 0, 10)])))
    IO.print("L " ++ show.cov(B.cover([ell()])))
    IO.print("triangle " ++ show.cov(B.cover([tri()])))
    IO.print("eight " ++ show.cov(B.cover([eight()])))
    # two squares overlapping by half: the union, 150, centroid (7.5, 5)
    IO.print("overlap " ++ show.cov(B.cover([sq(0, 0, 10), sq(5, 0, 10)])))
    # an arm drawn inside the figure adds nothing
    IO.print("inside " ++ show.cov(B.cover([sq(0, 0, 10), sq(2, 2, 3)])))
    # two apart: 200, centroid (15, 5)
    IO.print("apart " ++ show.cov(B.cover([sq(0, 0, 10), sq(20, 0, 10)])))
    IO.print(show.fit(B.fit([sq(0, 0, 10)], [sq2()])))
    IO.print(show.fit(B.fit([[B.P{0, 0}, B.P{5, 5}, B.P{10, 10}]], [sq(0, 0, 10)])))
    IO.print(B.paths([sq(0, 0, 1), sq(5, 5, 1)]))
