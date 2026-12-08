# encaje: denotational design

The user (2026-12-05): a tool to correct an oil sketch's proportions against
a reference photo. Two traces, one of the reference and one of the canvas,
scaled and laid over each other. "I want you to use denotational design
using bend laws."

So each type below gets a meaning first (⟦·⟧, a plain mathematical object).
Each operation is then specified by what it does to meanings. LAWS.bend states
those specifications as Bend laws and PROOF.bend proves them. The code is
whatever makes the laws hold.

First pair: reference `2026-12-05_11-48-18.png` (801 × 1397 px, a man in a
suit holding a child) and canvas photo `canvas-wip.jpg` (4284 × 5712 px,
taken from above, slightly off square, the canvas's four corners visible).

## Numbers

⟦Q⟧ = ℚ. Every coordinate, scale and error is an exact rational. Bend has
no Int, no F64, and its Nat stops at 2^48 − 1. So `Z` is a sign and a
magnitude in limbs, and `Q` is a reduced Z / Z. With exact numbers a law
like "fit followed by its inverse is the identity" is an equation, not "close
enough". F32 appears only at the screen, where a Q is drawn.

## The plane, and maps of it

- `Pt` — ⟦Pt⟧ = ℚ², a point.
- `Sim` (a, b, tx, ty) — ⟦Sim⟧ = the map p ↦ [[a, −b], [b, a]] p + t, a
  similarity: it scales by √(a² + b²), rotates by atan2(b, a), and moves.
  - ⟦id⟧ = id
  - ⟦g ∘ f⟧ = ⟦g⟧ ∘ ⟦f⟧, so `Sim` with `∘` is a monoid and ⟦·⟧ is a monoid
    homomorphism.
  - ⟦inv f⟧ = ⟦f⟧⁻¹ when a² + b² ≠ 0.
- `Hom` (a 3 × 3 matrix up to scale) — ⟦Hom⟧ = a projective map of the
  plane. It has the same three laws as `Sim`.
  - `rectify(quad, w, h)` sends a photo's four canvas corners to (0,0), (w,0),
    (w,h), (0,h). Law: ⟦rectify(q, w, h)⟧(qᵢ) = rectᵢ for each corner.
  - Built 12-07 as `Flat.bend`, in F32, not in ℚ: the page needs it per
    pixel. probe/Flat.bend measures it: corners onto the rectangle's to
    0.01 px, the shape of a 40 × 50 canvas photographed tilted found as
    0.8001. Where the tilt is one way only, the focal length cannot be
    read, and a phone's usual one stands in: 0.8153 for a lens 1.5 times
    longer. The law in ℚ is not written yet.

## Drawings

- `Stroke` — ⟦Stroke⟧ = the polyline through its points, a subset of ℚ².
- `Trace` — ⟦Trace⟧ = the union of its strokes, as a set.
- `Pin` (name, Pt) — a landmark: an eye, the chin, the tie's knot, the
  child's eye.
- `map(f, tr)` — ⟦map f tr⟧ = ⟦f⟧[⟦tr⟧], the image. Functor laws:
  map id = id, and map (g ∘ f) = map g ∘ map f.

## Proportion

A drawing's proportions are what a similarity doesn't change: ratios of
distances and angles. So:

- `prop(p, q, r, s)` = |pq|² / |rs|². Law: prop(⟦f⟧p, ⟦f⟧q, ⟦f⟧r, ⟦f⟧s) =
  prop(p, q, r, s) for every `Sim` f.

This is why the tool fits a similarity and nothing looser. Once the best
similarity has laid the reference over the canvas, everything left over is
proportion error and nothing else. Where the sketch sits, how big it is and
how it's turned are not errors.

## The fit

- `fit(pairs)` — the similarity that sends the reference's pins to the
  canvas's pins of the same name with the least squared error (closed form,
  exact in ℚ).
  - Exact data is recovered: if wipᵢ = ⟦S⟧(refᵢ) for all i, with two pins
    apart, then fit = S.
  - Equivariance: fit(map T ref, wip) = fit(ref, wip) ∘ T⁻¹, and
    fit(ref, map T wip) = T ∘ fit(ref, wip). Moving either drawing moves the
    answer, never the errors.
  - Optimality: no other Sim has less squared error. (Checked against the
    exact minimizer's normal equations.)

- The blob fit (`Blob.bend`, 12-07): pins gave way to covers (areas), so
  the fit is of covers. The scale makes the areas equal, the move takes
  centroid onto centroid, and the turn is the one, within 15° either way,
  under which the two covers overlap most (what is left over is the
  error). It is searched (every 5°, then golden section), in F32: a
  measurement, not a law. probe/Turn.bend: covers turned 3.8183° are fit at
  3.8197° (a 300-point loop) and 3.8033° (an L of six corners).

## Traces as epicycles (Fourier)

The user, 12-05: "There is some work on the FFT and epicycles to draw traces
from points (maybe two, one for the x-axis and one for the y-axis). We can
use this to do the trace. Use the best method". That work is slide 16 of
telomare-laws.hhefesto.dev (`~/src/telomare-laws-site/epicycles/`):
`trace.bend` walks a picture's outline (Moore neighbours), picks N points
evenly along it and transforms them; `Epi.bend` turns the coefficients into
circles; three.js draws them.

- One complex transform, not two: a closed trace is z : ℤ_N → ℚ[i],
  zₙ = xₙ + i·yₙ. Its DFT Z carries both axes at once (x's transform is the
  conjugate-even half of Z, y's the odd half), so the "x and y" idea is kept
  at half the work.
- Why it fits encaje: every move the fit cares about is simple on Z.
  - similarity z ↦ a·z + b (a = scale·rotation): Z₀ ↦ a·Z₀ + N·b, Zₖ ↦ a·Zₖ.
  - starting the trace m points later: Zₖ ↦ ωᵏᵐ·Zₖ.
  - walking it the other way: Zₖ ↦ Z₋ₖ.
  - keeping K terms is a smoothing; K = N changes nothing.
- Use, step by step:
  1. align: the start shift m that best matches the two traces is the peak
     of their circular cross-correlation, one FFT each way (N log N); the
     direction is tried both ways.
  2. fit: by Parseval, the best a over the coefficients equals the best a
     over the points, a = Σ conj(rₙ)·wₙ / Σ |rₙ|² (both centred). So the fit
     itself is computed over the points, exact in ℚ, without twiddles.
  3. draw: the overlay is the reference's epicycles, mapped by a and b, over
     the canvas photo.
- Exactness: twiddles (cos, sin) are not in ℚ beyond N = 4, so every Fourier
  step is fixed point (as in `fft.tel`) and carries a stated, measured
  tolerance (slide 16: at most 0.47 at radius 32 for N = 128). Pins, `fit`
  and `err` stay exact. A law never claims more than the tolerance.
- Laws (over example traces): shift, reversal and similarity act on Z as
  above, within tolerance; inverse ∘ forward = id within tolerance; Parseval;
  fit over Z = fit over the points; align recovers a known shift exactly.
- Limits: Moore tracing needs a clean outline. A painting photo is not one:
  the canvas trace starts from a threshold of a marked region, edited by hand.

## The answer

- `err(pairs, S)` — per pin, the vector ⟦S⟧(refᵢ) − wipᵢ: "move this point
  by this much, in cm on the canvas".
  - wipᵢ + errᵢ = ⟦S⟧(refᵢ).
  - If wip is a similar copy of ref, every error is 0.
  - Errors are invariant under moving the reference, and move with the canvas
    (equivariance again).
- `units(w_cm, h_cm, w, h)` — rectified pixels to centimetres and back.
  Round trip law.

## The pipeline (each step a function with its own laws)

1. Canvas photo → mark (or detect) its 4 corners → `rectify` → canvas
   coordinates in cm.
2. Reference → suggested trace (edges → strokes → simplified). Law:
   simplification stays within its tolerance, and a tolerance of 0 changes
   nothing. Closed outlines go through the epicycles above (smoothing =
   keeping K terms; alignment of start and direction).
3. Both traces edited by hand, with pins named the same on both.
4. `fit` → overlay (map S over the reference trace, drawn over the canvas
   photo) → `err` arrows in cm, largest first.

## Where it runs

All of it is Bend. The page is bend-frp, as in elcubodeleo. JS stays a thin
shim for the camera, file input, canvas drawing and pointer events. Photos
stay in the browser by default. Proofs are split into parallel shards from
the start (the rule of 12-05: all Bend code parallel and fast).
