#!/bin/bash
# Glass windows (_LUMEN_GLASS) are not blurred in the transparent margins GTK
# keeps for its own shadow (_GTK_FRAME_EXTENTS): one-pixel stripes stay sharp
# there and blur inside. Other windows are blurred all over, as before.
#
#   tests/compositor/glass.sh [PREFIX]
#
# PREFIX is where Lumen is installed (default /usr/local), with lumen-compositor.
# Needs Xvfb (with GLX: Mesa), cc with libX11, xprop and ImageMagick.
# KEEP=dir keeps the screenshots.
set -u
PREFIX=${1:-/usr/local}
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
export DISPLAY=${DISP:-:92}
WORK=$(mktemp -d)
trap 'kill $(jobs -p) 2>/dev/null; wait 2>/dev/null; [ -n "${KEEP:-}" ] && cp "$WORK"/*.png "$KEEP"/ 2>/dev/null; rm -rf "$WORK"' EXIT
mkdir -p "$WORK/home"
export HOME=$WORK/home XDG_CONFIG_HOME=$WORK/home/.config NO_AT_BRIDGE=1

n=0
fails=0
ok() {
    n=$((n + 1))
    if [ "$1" = 0 ]; then echo "ok $n - $2"
    else echo "not ok $n - $2"; fails=$((fails + 1)); fi
}
shot() { sleep 0.7; import -window root "$WORK/$1.png"; SHOT=$WORK/$1.png; }
# how much two neighbouring pixels at x y differ, 0 to 255
step() {
    convert "$SHOT" -format "%[fx:int(255*abs(p{$1,$2}.r-p{$(($1 + 1)),$2}.r)+.5)]" info:
}
sharp() { s=$(step "$1" "$2"); [ "$s" -gt 120 ]; ok $? "$3: sharp ($s)"; }
blurred() { s=$(step "$1" "$2"); [ "$s" -lt 40 ]; ok $? "$3: blurred ($s)"; }

cat >"$WORK/compositor.conf" <<'END'
backend = "glx";
vsync = false;
fading = false;
shadow = false;
use-damage = true;
blur: { method = "gaussian"; size = 12; deviation = 4.0; };
rules = ({ match = "_LUMEN_GLASS"; blur-background = true; },
         { match = "name = 'unmarked'"; blur-background = true; });
END

cc -o "$WORK/glass" "$ROOT/tests/compositor/glass.c" -lX11 || exit 1
Xvfb "$DISPLAY" -screen 0 1000x700x24 -nolisten tcp >/dev/null 2>&1 &
for i in $(seq 50); do xdpyinfo >/dev/null 2>&1 && break; sleep 0.1; done
"$WORK/glass" >"$WORK/ids" &
for i in $(seq 50); do [ -s "$WORK/ids" ] && break; sleep 0.1; done
read -r PLAIN FRAME CLIENT <"$WORK/ids"
"$PREFIX/bin/lumen-compositor" --config "$WORK/compositor.conf" >"$WORK/compositor.log" 2>&1 &
sleep 1

# the plain window: 40,40 200x200, margins of 20
shot first
sharp 10 10 "no window"
blurred 140 140 "glass, inside"
sharp 48 140 "glass, left margin"
sharp 228 140 "glass, right margin"
sharp 140 48 "glass, top margin"
sharp 140 228 "glass, bottom margin"
blurred 62 140 "glass, just inside the left margin"
# not marked: 280,40, the same
blurred 380 140 "unmarked, inside"
blurred 288 140 "unmarked, margin"
# framed: frame at 40,300 240x234, client at 44,330 232x200 with margins
# left 40, right 20, top 24, bottom 32: the visible box is 84,354 to 256,498
blurred 140 312 "framed, title bar"
blurred 40 400 "framed, left border"
blurred 160 420 "framed, inside"
sharp 60 420 "framed, left margin"
blurred 90 420 "framed, past the left margin"
sharp 264 420 "framed, right margin"
blurred 248 420 "framed, before the right margin"
sharp 160 340 "framed, top margin"
blurred 160 362 "framed, under the top margin"
sharp 160 514 "framed, bottom margin"
blurred 160 488 "framed, above the bottom margin"

# The properties may change under it
xprop -id "$CLIENT" -f _GTK_FRAME_EXTENTS 32c -set _GTK_FRAME_EXTENTS "0, 0, 0, 0"
shot nomargins
blurred 60 420 "framed, margins gone"
xprop -id "$PLAIN" -remove _LUMEN_GLASS -set WM_NAME unmarked
shot unmarked
blurred 48 140 "no longer glass, margin"

! grep -iE '\b(error|fatal)\b|assert' "$WORK/compositor.log"; ok $? "with nothing to complain about"
echo "1..$n"
[ "$fails" = 0 ]
