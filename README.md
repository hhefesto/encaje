# encaje

Check a drawing's proportions against its reference. Photograph the
reference (or choose a picture) and the canvas, from a phone's camera or its
library. Drag four dots onto the canvas's corners: the photo is straightened
through them, so the canvas is a true rectangle however the photo was taken
(its shape from the size you type, or from the photo). On each picture, draw
closed loops (blobs) that cover the subject: one round
the whole of it will do, and parts that stick out (an arm) can get loops of
their own, which join where they overlap. A loop goes onto the picture's
edges near it as the finger lifts (snap, which can be turned off), and a
brush adds to the cover or takes from it. A phone shows one picture at a
time: once one is outlined, Next (and its tab) goes on to the other. encaje
scales the reference's
cover to the canvas's area, centres it on the canvas's, turns it to where
the two overlap most, and shows the reference's own lines over the canvas,
dimmed: its edges inside its cover (the outer shell and the lines within:
hairline, folds, elbow), traced, in cyan. The covers only say where to
trace; the result does not show them. Where your painting's lines part
from the cyan ones, the proportions differ. The result is both ways: with
it, the canvas's own lines (traced the same way, inside the canvas's
cover), in pink, over the reference, laid by the same fit backwards (its
inverse, so the two pictures say one thing). If the lines do not sit where
you want them (eyes on eyes), the sliders under the pictures move, size and
turn them (with a mouse, drag either picture): both move as one. The other
views: the reference
itself cut to its cover (Ghost, Difference), and the two covers' outlines
with the share of area they have in common (Outlines). Export makes what
Compare shows a PNG file at the canvas's own pixels (on Lines two files:
that one, and the canvas's lines on the reference at the reference's own
pixels): a desktop saves them,
a phone offers its share sheet (Save Image puts them in the photos), and
Save is there too.

Under the first step, "See the default result" shows all of it at one
press: the default reference and canvas, outlined already (the outlines
kept in `Default.bend`), compared both ways.

- `Z.bend`, `Q.bend`: exact integers (16-bit limbs) and rationals (normal form).
- `Blob.bend`: covers (loops and brush strokes, in order), their area and
  centroid on scanlines, the fit of one cover onto the other (scale from
  the areas, move from the centroids, turn searched within 15° for the most
  overlap), and the snap
  of a loop onto the edges (colour change along its normals, offsets chosen
  by dynamic programming round the loop).
- `Lines.bend`: a picture's lines (the reference's, and the canvas's): its
  luminance smoothed, Sobel,
  thinned and kept as Canny does (thresholds from the picture's mean
  gradient), only inside the picture's cover grown by 1% of its longer
  side, walked into SVG path data.
- `Default.bend`: the default pair's outlines (the default result's
  covers), as data.
- `Flat.bend`: the canvas's photo straightened: its four corners onto a
  rectangle's (a projective map, Heckbert's square to quad), the
  rectangle's shape as typed or as the photo shows it (Zhang & He); the
  page's shim draws the photo again through the map.
- `Geom.bend`: points as complex rationals, similarities and their
  inverses, the pin fit (the page's earlier way, kept with its laws).
- `web/`: the page, a bend-frp app (`App.bend`), and `encaje.js`, the thin
  shim that reads a photo (camera or library) and hands its URL to Bend,
  reads a picture's colours where Bend asks (for the snap), and draws
  Bend's SVGs of the result into PNG files (Export).
- `LAWS.bend`, `PROOF.bend`: the laws, each checked as a derivation of its own.
- `DESIGN.md`: the denotational design.

Photos stay on the device: nothing is uploaded. Each step also has a
default picture ("Use the default"): `web/default/ref.jpg` and `can.jpg`, the
reference and the canvas the page was built against.

    nix build .#www        # the site
    nix run                # serves it on 127.0.0.1:8097
    nix flake check        # modules, worked values, the laws (in parallel)
    probe/page.sh OUT      # the page end to end in WebKit as an iPhone 13
                           # (with touch) and on a desktop; PAGE_URL=... for
                           # the live site
    probe/agree.sh LINES HAND OUT  # the result's lines against the ones
                           # drawn by hand on 12-05 (ImageMagick)
