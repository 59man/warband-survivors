#!/bin/bash
# Runs a job that fills the graphics card without taking the desktop down: tools/gpu_guard.sh <need_mb> <command...>
# On 2026-12-26 ace-lm with six takes at once used up the card's memory; Xorg died and the whole session with it.
# 1. One such job at a time (a lock; a second one waits). 2. It does not start unless <need_mb> plus the reserve is free (exit 75).
# 3. While it runs, free memory is read five times a second and the job is killed when less than the reserve is left (exit 76), or
#    when it spills more than SPILL_MB into main memory. GPU_RESERVE_MB (default 2500) stays free for the desktop, the browser and the editor.
# Prints the peak on stderr: `GPU peak=..`.
set -uo pipefail
need=$1; shift
reserve=${GPU_RESERVE_MB:-2500}
spill=${SPILL_MB:-3000}
dev= ; most=0
for d in /sys/class/drm/card[0-9]*/device; do # the card with the most memory of its own, not the one in the processor
	[ -r "$d/mem_info_vram_total" ] || continue
	t=$(<"$d/mem_info_vram_total")
	[ "$t" -gt "$most" ] && { most=$t; dev=$d; }
done
[ -n "$dev" ] || { echo "GPU no amdgpu card found, not started" >&2; exit 75; }
used() { echo $(($(<"$dev/mem_info_$1_used") >> 20)); }
exec 9> "${XDG_RUNTIME_DIR:-/tmp}/gpu_guard.lock"
flock 9
total=$((most >> 20)); start=$(used vram); gtt0=$(used gtt)
if [ $((total - start)) -lt $((need + reserve)) ]; then
	echo "GPU only $((total - start)) of $total MB free, $need + $reserve needed: not started (is a model loaded in llama-server, or a game open?)" >&2
	exit 75
fi
setsid "$@" 9>&- &
pid=$!
trap 'kill -KILL -- -$pid 2>/dev/null' EXIT
trap 'exit 130' INT TERM HUP
peak=$start; over=
while kill -0 $pid 2>/dev/null; do
	now=$(used vram)
	[ "$now" -gt "$peak" ] && peak=$now
	if [ $((total - now)) -lt "$reserve" ] || [ $(($(used gtt) - gtt0)) -gt "$spill" ]; then
		kill -KILL -- -$pid 2>/dev/null
		over=1
		break
	fi
	sleep 0.2
done
wait $pid; code=$?
echo "GPU peak=$peak of $total MB, at the start $start" >&2
[ -z "$over" ] || { echo "GPU killed: less than $reserve MB left for the desktop, or over $spill MB in main memory" >&2; exit 76; }
exit $code
