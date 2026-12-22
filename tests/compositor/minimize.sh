#!/bin/bash
# A window minimized with the window manager's animation (animateIconify, the frame
# stays while the client is already unmapped) is not taken for one being closed.
#
#   tests/compositor/minimize.sh [PREFIX]
#
# PREFIX is where Lumen is installed (default /usr/local), with lumen-compositor.
# Needs Xvfb (with GLX: Mesa), xterm and xdotool.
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
# windows the compositor took as closing
closes() { grep -c 'Lumen dust: client of' "$WORK/compositor.log"; }

cat >"$WORK/compositor.conf" <<'END'
backend = "glx";
vsync = false;
fading = false;
rules = ({ match = "window_type = 'normal'";
           animations = ({ triggers = [ "close" ];
                           dust = { duration = 0.3; start = 0; end = 1; };
                           opacity = 1; }); });
END

Xvfb "$DISPLAY" -screen 0 1000x700x24 -nolisten tcp >/dev/null 2>&1 &
for i in $(seq 50); do xdpyinfo >/dev/null 2>&1 && break; sleep 0.1; done
"$PREFIX/bin/lumen-compositor" --config "$WORK/compositor.conf" --log-level debug \
    >"$WORK/compositor.log" 2>&1 &
sleep 1
"$PREFIX/bin/lumen-wm" --sm-disable --config-file "${RCDIR:-$PREFIX/etc/xdg/openbox}/rc.xml" \
    >/dev/null 2>&1 &
sleep 1
xterm -geometry 60x16+120+120 -e sleep 120 &
XTERM=$!
for i in $(seq 50); do W=$(xdotool search --onlyvisible --class xterm 2>/dev/null | head -1); [ -n "$W" ] && break; sleep 0.1; done
sleep 1
xdotool windowminimize "$W"
sleep 1
xwininfo -id "$W" | grep -q IsUnMapped; ok $? "the window is minimized"
[ "$(closes)" = 0 ]; ok $? "and not drawn as closed"
xdotool windowmap "$W"
sleep 1
kill "$XTERM"
sleep 1
[ "$(closes)" = 1 ]; ok $? "one that goes away is"
echo "1..$n"
[ "$fails" = 0 ]
