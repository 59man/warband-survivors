#!/usr/bin/env bash
# Performance spike (Task 2): six runs, approach A/B/C x renderer gl_compatibility/mobile, in a real 1280x800 window.
# Usage: tools/perf.sh [seconds per run, default 20]   Results: build/perf/<approach>_<renderer>.txt
cd "$(dirname "$0")/.."
secs=${1:-20}
rm -rf build/perf; mkdir -p build/perf
godot --headless --path . --import > build/perf/import.log 2>&1
for r in gl_compatibility mobile; do
	for a in A B C; do
		echo "== approach $a, $r"
		timeout $((secs + 60)) godot --rendering-method $r --resolution 1280x800 --path . res://spikes/perf3d/perf.tscn \
			-- --approach=$a --seconds=$secs --renderer=$r > build/perf/${a}_$r.log 2>&1 || echo "   FAILED (exit $?), see build/perf/${a}_$r.log"
	done
done
printf '\n%-9s %-16s %8s %10s %10s\n' approach renderer avg_fps avg_ms p99_ms
for r in gl_compatibility mobile; do
	for a in A B C; do
		f=build/perf/${a}_$r.txt
		if [ -f $f ] && grep -q '^FAILED' $f; then
			printf '%-9s %-16s %s\n' $a $r "$(grep '^FAILED' $f)"
		elif [ -f $f ]; then
			printf '%-9s %-16s %8s %10s %10s\n' $a $r $(grep -oP '^avg_fps=\K.*' $f) $(grep -oP '^avg_frame_ms=\K.*' $f) $(grep -oP '^p99_frame_ms=\K.*' $f)
		else
			printf '%-9s %-16s %s\n' $a $r "FAILED: $(grep -m1 ERROR build/perf/${a}_$r.log)"
		fi
	done
done
