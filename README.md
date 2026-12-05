# encaje

Check a drawing's proportions against its reference. Photograph the
reference (or choose a picture) and the canvas, from a phone's camera or its
library; tap the same features on both; encaje fits the reference onto the
canvas (scale, turn and move, least squares, in exact rationals) and lists,
largest first, how far each feature is from where the reference puts it, in
centimetres when the canvas's width is given.

- `Z.bend`, `Q.bend`: exact integers (16-bit limbs) and rationals (normal form).
- `Geom.bend`: points as complex rationals, similarities, the fit, the errors.
- `web/`: the page, a bend-frp app (`App.bend`), and `encaje.js`, the thin
  shim that reads a photo (camera or library) and hands its URL to Bend.
- `LAWS.bend`, `PROOF.bend`: the laws, each checked as a derivation of its own.
- `DESIGN.md`: the denotational design.

Photos stay on the device: nothing is uploaded.

    nix build .#www        # the site
    nix run                # serves it on 127.0.0.1:8097
    nix flake check        # modules, worked values, the laws (in parallel)
    probe/page.sh OUT      # the page end to end in WebKit as an iPhone 13
