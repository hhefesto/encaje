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

## The result: the reference's lines

The user, 12-08, of the result that showed the two covers' outlines: "much
less useful than what you made for me by hand. The blue and pink outline is
just a tool to define what subarea needs the tracing, not something to show
in the last result." What was made by hand (12-05,
`~/Pictures/encaje/outline-2026-12-05-v3.png`) is the reference's own edges
(the outer shell, and inside it the hairline, the elbow and its inner fold,
the shoulder), laid over the canvas, dimmed, in cyan. So:

- `lines(cover, reference)`: the reference's edges inside the cover grown
  by 1% of its longer side (its own edge, where the snap put the loop,
  falls inside), as polylines in the reference's pixels (`Lines.bend`:
  luminance, a Gaussian of σ ≈ 2.4 pixels as six rounds of 1 4 6 4 1,
  Sobel, thinning along the gradient, hysteresis between 1.3 and 3.5 times
  the picture's mean gradient, walked into lines, specks under 6 places
  dropped). The thresholds are the whole picture's, so what is a line where
  the cover is does not hang on how the cover was drawn. A measurement in
  integers and F32, not a law; probe/Lines.bend checks a worked picture.
- The result is `map(fit, lines)` over the canvas: the covers choose where
  the lines are traced and set the fit; they are not drawn (the Outlines
  view still shows them, to check the fit).
- Measured (12-08, the default pair, outlined as the user outlined it,
  `probe/agree.sh`): laid by the hand-made fit (15 landmarks, least
  squares), the page's lines and the hand-made ones agree, 84% of the hand's
  line pixels with one of the page's within 3 pixels, 88% the other way.
  Laid by the blob fit they agree 33% and 36% (63% and 67% within 10
  pixels): the blob fit is 3% larger and 2° turned from the landmarks'.
  Other automatic fits tried (12-08, scratch, not kept) do no better: the
  covers' most overlap (scale within 0.1% of the landmarks' but 33 pixels
  too high, 33% within 3 pixels), their most overlap within both pictures'
  frames (3% larger again), the lines onto the canvas's own edges (a
  chamfer search: 1-3% smaller, 24-36%). The painting's own proportions,
  which it is checking, pull each of them its own way. So the fit stays the covers'
  and the user moves it the rest by hand (four sliders: across, down, size,
  turn; with a mouse, a drag), as the landmarks were put by hand.

## The result, both ways

The user, 12-11: "I want the same thing encaje already does, but inverted. I
want a trace of the canvas over the reference picture. Both outputs should
be the result: a trace of the reference on top of the canvas and a trace of
the canvas on top of the reference."

So the result is a pair of pictures, and one fit f (the reference onto the
canvas) says both:

    result(ref, can, f) = ( map(f,   lines(cover_ref, ref)) over can ,
                            map(f⁻¹, lines(cover_can, can)) over ref )

- `inv(S)`: the similarity z ↦ (z − b)/a, that is a⁻¹·z − a⁻¹·b (exact in ℚ,
  `Geom.bend`'s `sim.inv`; `Blob.bend`'s `fit.inv` is the same in F32, the
  share of area kept).
  - inv(S) ∘ S = id and S ∘ inv(S) = id (`inv_after`, `inv_before`).
  - A similarity that sends everything to one point (a = 0) has none
    (`inv_needs_scale`); the blob fit's scale is never 0 (two covers with
    area).
- Why the inverse and not a second fit (the canvas onto the reference):
  - On a true copy the two are the same: fit(swap(pairs)) = inv(S)
    (`inv_is_fit_back`).
  - On a drawing that is off, which is every drawing this tool is for, they
    are not: least squares the other way minimises the error measured on
    the reference, not on the canvas. Worked by hand on LAWS.bend's noisy
    pins: a = (3975 + 25i)/7901, b = −(3950 + 2000i)/7901
    (`fit_back_noisy`), and 1/a is about 1.98759 − 0.01250i where the fit's
    a is 1.9875 − 0.0125i (`inv_is_not_fit_back_noisy`). Two fits would lay
    the two pictures by two different maps, and a line that is right in one
    could be off in the other. With one fit, a point p of the reference
    and a point q of the canvas are apart by f(p) − q on the canvas and by
    p − f⁻¹(q) = a⁻¹·(f(p) − q) on the reference: the same error, seen
    from the other side, turned and scaled by the fit. The two pictures
    cannot disagree.
- The lines of the second picture are the canvas's own (`lines(cover_can,
  can)`: the same tracing, inside the canvas's cover, on the canvas as
  straightened), in pink (the canvas's colour throughout the page; the
  reference's stay cyan), over the reference dimmed as the canvas is.
- A move by hand moves the one fit, so both pictures: the sliders work on
  f as before, and the second picture follows as f⁻¹. A drag with the
  mouse on the second picture by d (the reference's pixels) is meant as
  "these lines, there": f⁻¹ gets + d, so f's move gets −a·d
  (f'⁻¹(q) = f⁻¹(q) + d ⇔ f'(p) = f(p − d) = f(p) − a·d).
- Both are shown on Lines, and only there (Outlines, Ghost and Difference
  are of the covers, which have no second way: they check the fit). A
  phone shows one picture under the other, a wide screen side by side.
- Export on Lines makes both files: `encaje-lines.png` at the canvas's own
  pixels and `encaje-lines-reference.png` at the reference's; a phone's
  share sheet is offered the two at once.
- The reference's lines are traced first and shown, then the canvas's (the
  tracing is the slow step on a phone: the first picture does not wait for
  the second).
- Checked: the six laws above (exact, in ℚ); `probe/Turn.bend` (`fit.inv`
  on worked fits: z ↦ 2z + (3, 4) gives z/2 − (1.5, 2); there and back is
  the fit again); `probe/page.mjs` in WebKit (the two maps on the page
  undo each other; on the figure it draws, the canvas's lines land on the
  reference's figure; both files exported; the drag).

## The default result

The user, 12-11: "For the encaje app, also include a default result (from
the default canvas and reference)."

    default = result(ref₀, flat(can₀, corners₀), fit(cover_ref₀, cover_can₀))

- ref₀, can₀: the default pictures (`web/default/`); corners₀: the default
  canvas's corners, which the page already knew (`App.bend`'s `corners.of`).
- cover_ref₀, cover_can₀ (`Default.bend`): the user's own outlines of
  12-08, the reference's as the page snapped it (300 points), the canvas's
  as he drew it (68). They are data: the default result draws and snaps
  nothing, so it is the same result on every device. Each is given in the
  pixels of the picture as the page read it.
- Nothing else is special: the fit is made and the lines are traced as for
  any pair, by the same functions, so the default result is a result (it
  can be moved by hand, exported, and its outlines adjusted). Its fit is
  the covers' own, not one put right by hand: what the page gives.
- On the page: one press under the first step. The page goes through its
  own steps (the reference, the canvas and its corners, Compare), each
  picture asking for the next thing as it comes, so the order is one
  whichever picture is read faster.
- Checked: `probe/Default.bend` (the covers' fit, worked: scale 1.5656,
  turn 0.2933°, move (245.59, −24.10), 94.07% of the area shared; the
  same outlines drawn again with the mouse give scale 1.5655, the same
  turn, move (243.19, −26.21)); `probe/page.mjs` (a phone in WebKit: the
  steps passed, both pictures' lines by that fit and its inverse, the
  outlines there to adjust).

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
