#!/usr/bin/env zsh
# How well the page's result agrees with the outline the user liked, made by
# hand on 12-05 (~/Pictures/encaje/outline-2026-12-05-v3.png: the
# reference's edges in cyan over the canvas, dimmed).
#
#   probe/agree.sh LINES.png HAND.png OUTDIR [R ...]
#
# LINES.png: the page's lines alone, white on black, at the straightened
# canvas's size (probe/page.sh writes desk-lines.png and phone-lines.png).
# HAND.png: the hand-made outline, 1600 x 2000. The two are on different
# straightenings of the same photo of the canvas (web/default/can.jpg is
# canvas-wip.jpg at 1800 x 2400): the page's through the corners App.bend
# knows (92,104 1752,101 1757,2210 50,2185 on can.jpg), the hand's through
# 226,254 4141,250 4177,5248 128,5191 on canvas-wip.jpg (4284 x 5712). Both
# are drawn back onto can.jpg's pixels (a projective map through the four
# corners, as each was made), the hand's cyan picked out, and for each R
# (pixels of can.jpg; default 3 6 10): the share of the hand's line pixels
# with a page line within R, and the share of the page's within R of the
# hand's. OUTDIR gets both in can.jpg's frame, and an overlay (hand cyan,
# page magenta, both white). ImageMagick (magick) on PATH.
set -euo pipefail
lines=$1 hand=$2 out=$3; shift 3
rs=(${@:-3 6 10})
mkdir -p $out
read W H < <(magick identify -format '%w %h\n' $lines)
k=$(( 1800.0 / 4284 ))
c() { print -f '%.2f,%.2f' $(( $1 * k )) $(( $2 * k )); }
magick $lines -alpha off -colorspace gray -virtual-pixel black -define distort:viewport=1800x2400+0+0 \
  -distort Perspective "0,0 92,104  $W,0 1752,101  $W,$H 1757,2210  0,$H 50,2185" +repage -threshold 30% -type bilevel $out/page.png
magick $hand -alpha off -fuzz 12% -fill white -opaque '#00e5ff' -fill black +opaque white -colorspace gray -virtual-pixel black \
  -define distort:viewport=1800x2400+0+0 \
  -distort Perspective "0,0 $(c 226 254)  1600,0 $(c 4141 250)  1600,2000 $(c 4177 5248)  0,2000 $(c 128 5191)" +repage -threshold 30% -type bilevel $out/hand.png
np=$(magick $out/page.png -format '%[fx:mean*w*h]' info:)
nh=$(magick $out/hand.png -format '%[fx:mean*w*h]' info:)
print "page line pixels $np, hand line pixels $nh (on can.jpg, 1800 x 2400)"
for r in $rs; do
  magick $out/page.png -morphology Dilate Disk:$r $out/pd.png
  magick $out/hand.png -morphology Dilate Disk:$r $out/hd.png
  hin=$(magick $out/hand.png $out/pd.png -compose multiply -composite -format '%[fx:mean*w*h]' info:)
  pin=$(magick $out/page.png $out/hd.png -compose multiply -composite -format '%[fx:mean*w*h]' info:)
  print -f 'within %2d px: hand lines with a page line near %5.1f%%, page lines near a hand line %5.1f%%\n' $r $(( 100.0 * hin / nh )) $(( 100.0 * pin / np ))
done
rm -f $out/pd.png $out/hd.png
magick ~+/web/default/can.jpg -modulate 45 \
  \( -size 1800x2400 xc:'#00e5ff' $out/hand.png -alpha off -compose copy-opacity -composite \) -compose over -composite \
  \( -size 1800x2400 xc:'#ff3df0' $out/page.png -alpha off -compose copy-opacity -composite \) -compose over -composite \
  \( -size 1800x2400 xc:white \( $out/page.png $out/hand.png -compose multiply -composite \) -alpha off -compose copy-opacity -composite \) -compose over -composite \
  $out/overlay.png
