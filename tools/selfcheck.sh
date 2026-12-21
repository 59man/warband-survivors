#!/usr/bin/env bash
# Parse-check every .gd (except .godot/), then run the tests and nine scripted battles. Stops at the first failure.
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
while IFS= read -r f; do
	out=$(godot --headless --path . --check-only -s "$f" 2>&1) || { echo "$out"; echo "PARSE FAIL: $f"; exit 1; }
	if grep -qE "SCRIPT ERROR|Parse Error" <<<"$out"; then echo "$out"; echo "PARSE FAIL: $f"; exit 1; fi
done < <(find . -name '*.gd' -not -path './.godot/*' -not -path './.claude/*' | sort)
# every sound clip has a SOURCES.txt line (source and licence) and every line names an existing file
for f in assets/sounds/*.ogg; do
	grep -q "^$(basename "$f") |" assets/sounds/SOURCES.txt || { echo "SOURCES FAIL: $f not listed in assets/sounds/SOURCES.txt"; exit 1; }
done
while IFS='|' read -r name _; do
	name=$(xargs <<<"$name")
	[ -z "$name" ] || [ -f "assets/sounds/$name" ] || { echo "SOURCES FAIL: $name listed but missing"; exit 1; }
done < assets/sounds/SOURCES.txt
# QA-02: engine errors and leak warnings fail a run too, not only SCRIPT ERROR (BUG-06 leaked audio streams at exit)
BAD='SCRIPT ERROR|^ERROR:|WARNING:.*leaked|ObjectDB instances leaked|resources still in use'
out=$(godot --headless --path . -s tests/run.gd 2>&1) && rc=0 || rc=$?
echo "$out"
[ "$rc" -eq 0 ] || exit "$rc"
if grep -qE "$BAD" <<<"$out"; then echo "TESTS FAIL: engine error or leak warning in the test run"; exit 1; fi
for p in skirmish last_stand mirror field siege defence crossing roster starters; do
	out=$(godot --headless --path . -s tests/scripted_battle.gd -- --preset=$p --seed=1 2>&1) || { echo "$out"; echo "BATTLE FAIL: $p"; exit 1; }
	if grep -qE "$BAD" <<<"$out"; then echo "$out"; echo "BATTLE FAIL: engine error or leak warning in $p"; exit 1; fi
	line=$(grep "^BATTLE preset=$p " <<<"$out") && echo "$line" || { echo "$out"; echo "BATTLE FAIL: no line for $p"; exit 1; }
	[ "$p" = last_stand ] && last_stand_line=$line
	[ "$p" = field ] && field_line=$line
	# a siege, the river crossing and the skirmish must end with a winner, not at the time cap (nobody idle at a closed gate)
	if [ "$p" = siege ] || [ "$p" = defence ] || [ "$p" = crossing ] || [ "$p" = skirmish ]; then
		grep -q 'winner=-1' <<<"$line" && { echo "$line"; echo "BATTLE FAIL: $p ended without a winner"; exit 1; }
	fi
done
# last_stand must really reach the intended scale (the owner reads the frame rate at its peak)
peak=$(grep -o 'peak_units=[0-9]*' <<<"$last_stand_line" | cut -d= -f2)
[ "${peak:-0}" -ge 300 ] || { echo "BATTLE FAIL: last_stand peak_units=$peak < 300"; exit 1; }
# field must deploy both armies in full (battle size 1 = 1001 units at t = 0)
peak=$(grep -o 'peak_units=[0-9]*' <<<"$field_line" | cut -d= -f2)
[ "${peak:-0}" -ge 1000 ] || { echo "BATTLE FAIL: field peak_units=$peak < 1000"; exit 1; }
# a whole scripted campaign (a bot for the person, the computer for the rest) must end without a script error, on every
# map size (phase D Task 8), and once with the bot playing the Beasts' horde (phase 8 Part 3), and once as the Cult (phase 8 Part 4)
for run in small:humans medium:humans large:humans small:beasts small:cult small:dead; do
	size="${run%%:*}"
	out=$(godot --headless --path . -s tests/scripted_campaign.gd -- --seed=1 --size="$size" --faction="${run##*:}" 2>&1) || { echo "$out"; echo "CAMPAIGN FAIL: $run"; exit 1; }
	if grep -qE "$BAD" <<<"$out"; then echo "$out"; echo "CAMPAIGN FAIL: engine error or leak warning ($run)"; exit 1; fi
	grep "^CAMPAIGN seed=1 " <<<"$out" || { echo "$out"; echo "CAMPAIGN FAIL: no line ($run)"; exit 1; }
	if ! grep -q "^CAMPAIGN_NODES seed=1 hostile_shared=0 field=[0-9]*$" <<<"$out"; then echo "$out"; echo "CAMPAIGN FAIL: hostile armies shared a cell ($run)"; exit 1; fi
done
