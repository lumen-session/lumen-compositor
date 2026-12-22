#!/bin/bash
# A window asked to close that stays (it asks whether to save first) is painted
# again once the wait for it is over, even when nothing else makes the compositor
# paint. The log is what is looked at: on Xvfb, Mesa's GLX keeps a window's
# texture as it was first bound, so the pixels say nothing.
#
#   tests/compositor/cancel.sh [PREFIX]
#
# PREFIX is where Lumen is installed (default /usr/local), with lumen-compositor.
# Needs Xvfb (with GLX: Mesa), xterm, xdotool and xprop. No window
# manager: the test marks the window as one would (_LUMEN_CLOSING).
set -u
PREFIX=${1:-/usr/local}
export DISPLAY=${DISP:-:92}
WORK=$(mktemp -d)
trap 'kill $(jobs -p) 2>/dev/null; wait 2>/dev/null; rm -rf "$WORK"' EXIT
mkdir -p "$WORK/home"
export HOME=$WORK/home XDG_CONFIG_HOME=$WORK/home/.config NO_AT_BRIDGE=1

n=0
fails=0
ok() {
    n=$((n + 1))
    if [ "$1" = 0 ]; then echo "ok $n - $2"
    else echo "not ok $n - $2"; fails=$((fails + 1)); fi
}
cat >"$WORK/compositor.conf" <<'END'
backend = "glx";
vsync = false;
fading = false;
use-damage = true;
rules = ({ match = "window_type = 'normal' || window_type = 'unknown'";
           animations = ({ triggers = [ "close" ];
                           dust = { duration = 0.3; start = 0; end = 1; };
                           opacity = 1; }); });
END

Xvfb "$DISPLAY" -screen 0 1000x700x24 -nolisten tcp >/dev/null 2>&1 &
for i in $(seq 50); do xdpyinfo >/dev/null 2>&1 && break; sleep 0.1; done
"$PREFIX/bin/lumen-compositor" --config "$WORK/compositor.conf" --log-level trace --log-file "$WORK/compositor.log" \
    >/dev/null 2>&1 &
sleep 1
xterm -geometry 60x16+100+100 -e sh -c "printf '\033[?25l'; sleep 120" &
for i in $(seq 50); do W=$(xdotool search --onlyvisible --class xterm 2>/dev/null | head -1); [ -n "$W" ] && break; sleep 0.1; done
sleep 1.5
xprop -id "$W" -f _LUMEN_CLOSING 32c -set _LUMEN_CLOSING 1
sleep 1.5

grep -q 'is being closed, drawn from copy' "$WORK/compositor.log"
ok $? "the window marked as closing is held"
# a frame painted after the 400 ms it was given, with the whole window in it
LC_ALL=C awk '{ split($3, t, ":"); now = t[1] * 3600 + t[2] * 60 + t[3] }
     /is being closed, drawn from copy/ { from = now + 0.4 }
     from && now >= from && /Render start/ { late = 1 }
     late && /\(100, 100\) - / { found = 1 }
     END { exit !found }' "$WORK/compositor.log"
ok $? "and painted again when it stays"
echo "1..$n"
[ "$fails" = 0 ]
