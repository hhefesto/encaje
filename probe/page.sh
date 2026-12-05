#!/usr/bin/env bash
# The page in a real browser: the flake's www driven in headless WebKit as an
# iPhone 13 (Playwright's, from nixpkgs) by probe/page.mjs. Run from the repo
# root: probe/page.sh OUTDIR [REF CANVAS]. Prints its report (and leaves
# screenshots in OUTDIR); fails if a check did.
set -euo pipefail
root=$(pwd)
out=$(realpath -m "$1"); shift
mkdir -p "$out"
pkgs() { nix build --inputs-from "$root" --no-link --print-out-paths "$@" | tail -1; }
core=$(pkgs nixpkgs#playwright-driver)
node=$(pkgs nixpkgs#nodejs)/bin/node
mesa=$(pkgs nixpkgs#mesa)
browsers=$(nix build --inputs-from "$root" --no-link --print-out-paths --impure --expr \
  '(builtins.getFlake "nixpkgs").legacyPackages.x86_64-linux.playwright-driver.browsers.override { withChromium = false; withChromiumHeadlessShell = false; withFirefox = false; }' | tail -1)
www=$(nix build "$root#www" --no-link --print-out-paths | tail -1)
PLAYWRIGHT_BROWSERS_PATH=$browsers PLAYWRIGHT_SKIP_VALIDATE_HOST_REQUIREMENTS=true \
  __EGL_VENDOR_LIBRARY_FILENAMES=$mesa/share/glvnd/egl_vendor.d/50_mesa.json \
  LIBGL_DRIVERS_PATH=$mesa/lib/dri GBM_BACKENDS_PATH=$mesa/lib/gbm LIBGL_ALWAYS_SOFTWARE=1 \
  "$node" "$root/probe/page.mjs" "$core" "$www" "$out" "$@" 2>&1 | grep -v 'Skipping host requirements\|Fontconfig'
