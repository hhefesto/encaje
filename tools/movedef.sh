#!/usr/bin/env bash
# movedef.sh FILE NAME TARGET: move the paragraph (blank-line separated) that
# defines NAME to just before the one that defines TARGET (Bend wants a def
# above its callers). A dev convenience, not part of the build.
set -euo pipefail
f=$1 name=$2 target=$3
awk -v name="$name" -v target="$target" '
BEGIN { RS = ""; ORS = "\n\n" }
{ p[NR] = $0 }
END {
  for (i = 1; i <= NR; i++) {
    if (index(p[i], "def " name "(") ) m = i
    if (index(p[i], "def " target "(") ) t = i
  }
  if (!m || !t) { print "movedef: not found" > "/dev/stderr"; exit 1 }
  for (i = 1; i <= NR; i++) {
    if (i == t) printf "%s", p[m] ORS
    if (i != m) printf "%s", p[i] ORS
  }
}' "$f" > "$f.tmp" && mv "$f.tmp" "$f"
