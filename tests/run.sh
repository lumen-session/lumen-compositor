#!/bin/bash
# All of this repository's tests: tests/run.sh PREFIX (where it and what it
# needs are installed; see lumen-session/test.sh).
set -u
PREFIX=$(cd "${1:?usage: tests/run.sh PREFIX}" && pwd)
HERE=$(cd "$(dirname "$0")" && pwd)
export LUMEN_PREFIX=$PREFIX
cd "$HERE/.."
fail=0
t() { echo "== $*"; timeout 900 "$@" || { echo "FAILED: $*"; fail=1; }; }
t tests/compositor/damage.sh "$PREFIX"
t tests/compositor/minimize.sh "$PREFIX"
t tests/compositor/cancel.sh "$PREFIX"
t tests/compositor/glass.sh "$PREFIX"
exit $fail
