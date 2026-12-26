#!/usr/bin/env bash
# Parse-check every .gd (except .godot/), run every test file, nine scripted battles and six scripted campaigns.
# The step-timing tests run first and alone (load makes them fail); the rest runs JOBS at a time (default 5), each job
# with its own user:// folder, so tests cannot touch each other's saves or the owner's. Every job runs even after a
# failure; the end lists the failures. One log per job in build/selfcheck/.
set -euo pipefail
# One run at a time across all worktrees, each in its own memory-capped scope: the test suite peaks near 8 GB, and five
# runs at once (agents, 2026-11-29) filled RAM and swap until systemd-oomd killed the editor with every agent in it.
# Over the cap only this run dies (non-zero exit). A second run waits here for the lock.
if [ -z "${SELFCHECK_GUARDED:-}" ] && command -v systemd-run >/dev/null && command -v flock >/dev/null; then
	export SELFCHECK_GUARDED=1
	echo "selfcheck: one run at a time (lock ${XDG_RUNTIME_DIR:-/tmp}/warband_selfcheck.lock), memory cap 12G"
	exec flock "${XDG_RUNTIME_DIR:-/tmp}/warband_selfcheck.lock" \
		systemd-run --user --scope --quiet -p MemoryMax=12G -p MemorySwapMax=2G "$(realpath "$0")" "$@"
fi
cd "$(dirname "$0")/.."
# every sound clip has a SOURCES.txt line (source and licence) and every line names an existing file
for f in assets/sounds/*.ogg; do
	grep -q "^$(basename "$f") |" assets/sounds/SOURCES.txt || { echo "SOURCES FAIL: $f not listed in assets/sounds/SOURCES.txt"; exit 1; }
done
while IFS='|' read -r name _; do
	name=$(xargs <<<"$name")
	[ -z "$name" ] || [ -f "assets/sounds/$name" ] || { echo "SOURCES FAIL: $name listed but missing"; exit 1; }
done < assets/sounds/SOURCES.txt
# QA-02: engine errors and leak warnings fail a run too, not only SCRIPT ERROR (BUG-06 leaked audio streams at exit)
export BAD='SCRIPT ERROR|Parse Error|^ERROR:|WARNING:.*leaked|ObjectDB instances leaked|resources still in use'
export OUT=build/selfcheck
mkdir -p "$OUT"
find "$OUT" -maxdepth 1 -type f -delete

# job <name> <command...>: its output in $OUT/<name>.log, its verdict as a line of $OUT/result
job() {
	local name=$1 rc=0 t=$SECONDS data verdict=ok
	shift
	data=$(mktemp -d)
	XDG_DATA_HOME=$data "$@" > "$OUT/$name.log" 2>&1 || rc=$?
	rm -rf "$data"
	if [ "$rc" -ne 0 ] || grep -qE "$BAD" "$OUT/$name.log"; then verdict=FAILED; fi
	echo "$verdict $name rc=$rc $((SECONDS - t))s" >> "$OUT/result"
}
parse() { # the files on stdin
	local f bad=0
	while IFS= read -r f; do
		godot --headless --path . --check-only -s "$f" 2>&1 || { echo "PARSE FAIL: $f"; bad=1; }
	done
	return $bad
}
parse_part() { parse < "$1"; }
export -f job parse parse_part

G='godot --headless --path . -s'
job timing_sim $G tests/run.gd -- --only=test_sim_core.gd --test=step_cost
job timing_siege $G tests/run.gd -- --only=test_siege.gd --test=step_cost
find . -name '*.gd' -not -path './.godot/*' -not -path './.claude/*' -not -path './build/*' | sort | split -n l/4 - "$OUT/parse_files."
{
	# the longest first, so none of them is left running alone at the end
	for s in village town city; do echo "job city_$s $G tests/run.gd -- --only=test_city_layouts.gd --test=battle_ends_$s"; done
	echo "job test_city_layouts $G tests/run.gd -- --only=test_city_layouts.gd --no-test=battle_ends_"
	for s in 1 2; do echo "job ladders_$s $G tests/run.gd -- --only=test_ladders.gd --test=cost_no_siege_seed_$s"; done
	echo "job test_ladders $G tests/run.gd -- --only=test_ladders.gd --no-test=cost_no_siege_"
	LONG='test_siege test_presets test_battle_scene test_river test_river_ai'
	for f in $LONG $(basename -s .gd tests/test_*.gd | grep -vxF "$(tr ' ' '\n' <<<"$LONG test_city_layouts test_ladders")"); do
		echo "job $f $G tests/run.gd -- --only=$f.gd --no-test=step_cost"
	done
	for p in defence siege crossing last_stand field skirmish mirror roster starters; do
		echo "job battle_$p $G tests/scripted_battle.gd -- --preset=$p --seed=1"
	done
	# a bot plays a whole campaign: every map size, and the Beasts' horde, the Cult, the Dead and the Crown
	for r in large:humans medium:humans small:humans small:beasts small:cult small:dead small:crown; do
		echo "job campaign_${r/:/_} $G tests/scripted_campaign.gd -- --seed=1 --size=${r%%:*} --faction=${r##*:}"
	done
	echo "job campaign_rival_crown $G tests/scripted_campaign.gd -- --seed=1 --size=small --rival=crown" # the computer plays the Crown
	for l in "$OUT"/parse_files.*; do echo "job parse_${l##*.} parse_part $l"; done
} | tr '\n' '\0' | xargs -0 -P "${JOBS:-5}" -I{} bash -c '{}'

fail=0
flunk() { echo "FAIL: $*"; fail=1; }
grep -hE '^(FAIL|PARSE FAIL|SCRIPT ERROR)' "$OUT"/*.log | cut -c1-300 || true
while read -r line; do flunk "${line#FAILED } (log $OUT/$(cut -d' ' -f2 <<<"$line").log)"; done < <(grep '^FAILED' "$OUT/result" || true)
# a test file that ran nothing would pass unseen
for l in "$OUT"/test_*.log "$OUT"/city_*.log "$OUT"/timing_*.log; do grep -q '^TESTS passed=[1-9]' "$l" || flunk "no passed test in $l"; done
for p in skirmish last_stand mirror field siege defence crossing roster starters; do
	line=$(grep "^BATTLE preset=$p " "$OUT/battle_$p.log") && echo "$line" || { flunk "no BATTLE line for $p"; continue; }
	peak=$(grep -o 'peak_units=[0-9]*' <<<"$line" | cut -d= -f2)
	case $p in
		# these must end with a winner, not at the time cap (nobody idle at a closed gate)
		siege | defence | crossing | skirmish) ! grep -q 'winner=-1' <<<"$line" || flunk "$p ended without a winner" ;;
		last_stand) [ "${peak:-0}" -ge 300 ] || flunk "last_stand peak_units=$peak < 300" ;;
		field) [ "${peak:-0}" -ge 1000 ] || flunk "field peak_units=$peak < 1000" ;; # both armies in full at t = 0
	esac
done
for r in large_humans medium_humans small_humans small_beasts small_cult small_dead; do
	grep '^CAMPAIGN seed=1 ' "$OUT/campaign_$r.log" || flunk "no CAMPAIGN line ($r)"
	grep -q '^CAMPAIGN_NODES seed=1 hostile_shared=0 field=[0-9]*$' "$OUT/campaign_$r.log" || flunk "hostile armies shared a cell ($r)"
done
awk -F'[= ]' '/^TESTS /{p += $3; f += $5} END {printf "TESTS passed=%d failed=%d\n", p, f}' "$OUT"/*.log
echo "selfcheck: $(wc -l < "$OUT/result") jobs, $((SECONDS / 60)) min"
exit $fail
