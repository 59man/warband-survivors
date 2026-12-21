#!/usr/bin/env bash
# The real game at three battle sizes plus one large campaign map in a 1280x800 window (vsync off), one PERF line each:
#   tools/perf_game.sh [--seconds=N]    (default 30 for the battles; the map pans for 10 s; the lines are also appended
#                                        to build/perf/game.txt)
# Opens a window: run it on the desktop for real numbers, under xvfb-run only as a smoke test.
set -euo pipefail
cd "$(dirname "$0")/.."
# QA-10: the screenshot and perf scripts need a display; xvfb-run is the headless one (Arch: pacman -S xorg-server-xvfb)
if [ -z "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ] && ! command -v xvfb-run >/dev/null; then
	echo "perf_game: no display and no xvfb-run; install xorg-server-xvfb (Arch) or run it on the desktop" >&2
	exit 1
fi
secs=30
for a in "$@"; do
	case $a in --seconds=*) secs=${a#--seconds=} ;; *) echo "usage: $0 [--seconds=N]" >&2; exit 2 ;; esac
done
for size in 1 2 3; do
	out=$(godot --path . --resolution 1280x800 -- --preset=field --seed=1 --watch --vsync=off --measure="$secs" --size=$size 2>&1) || { echo "$out"; echo "PERF FAIL: size $size"; exit 1; }
	grep -q "SCRIPT ERROR" <<<"$out" && { echo "$out"; echo "PERF FAIL: SCRIPT ERROR at size $size"; exit 1; }
	grep "^PERF " <<<"$out" || { echo "$out"; echo "PERF FAIL: no PERF line at size $size"; exit 1; }
done
# The campaign map: a large generated map, fog on, the camera panning for 10 s (phase D Task 8, target 60 fps).
out=$(godot --path . --resolution 1280x800 -- --map-perf=10 --vsync=off --map=large 2>&1) || { echo "$out"; echo "PERF FAIL: map"; exit 1; }
grep -q "SCRIPT ERROR" <<<"$out" && { echo "$out"; echo "PERF FAIL: SCRIPT ERROR on the map"; exit 1; }
grep "^PERF map " <<<"$out" || { echo "$out"; echo "PERF FAIL: no PERF map line"; exit 1; }
