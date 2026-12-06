# encaje

Check a drawing's proportions against its reference. Photograph the
reference (or choose a picture) and the canvas, from a phone's camera or its
library; on each, draw closed loops (blobs) that cover the subject: one round
the whole of it will do, and parts that stick out (an arm) can get loops of
their own, which join where they overlap. A loop goes onto the picture's
edges near it as the finger lifts (snap, which can be turned off), and a
brush adds to the cover or takes from it. encaje scales the reference's
cover to the canvas's area, centres it on the canvas's, and shows the two
outlines over the canvas (or the reference itself, cut to its cover): where
they part, the proportions differ.

- `Z.bend`, `Q.bend`: exact integers (16-bit limbs) and rationals (normal form).
- `Blob.bend`: covers (loops and brush strokes, in order), their area and
  centroid on scanlines, the fit of one cover onto the other, and the snap
  of a loop onto the edges (colour change along its normals, offsets chosen
  by dynamic programming round the loop).
- `Geom.bend`: points as complex rationals, similarities, the pin fit (the
  page's earlier way, kept with its laws).
- `web/`: the page, a bend-frp app (`App.bend`), and `encaje.js`, the thin
  shim that reads a photo (camera or library) and hands its URL to Bend,
  and reads a picture's colours where Bend asks (for the snap).
- `LAWS.bend`, `PROOF.bend`: the laws, each checked as a derivation of its own.
- `DESIGN.md`: the denotational design.

Photos stay on the device: nothing is uploaded. Each step also has a
default picture ("Use the default"): `web/default/ref.jpg` and `can.jpg`, the
reference and the canvas the page was built against.

    nix build .#www        # the site
    nix run                # serves it on 127.0.0.1:8097
    nix flake check        # modules, worked values, the laws (in parallel)
    probe/page.sh OUT      # the page end to end in WebKit as an iPhone 13
