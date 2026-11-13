#!/usr/bin/env bash
# Parse-check every .gd (except spikes/ and .godot/), then run the tests. Stops at the first failure.
set -euo pipefail
cd "$(dirname "$0")/.."
while IFS= read -r f; do
	out=$(godot --headless --path . --check-only -s "$f" 2>&1) || { echo "$out"; echo "PARSE FAIL: $f"; exit 1; }
	if grep -qE "SCRIPT ERROR|Parse Error" <<<"$out"; then echo "$out"; echo "PARSE FAIL: $f"; exit 1; fi
done < <(find . -name '*.gd' -not -path './spikes/*' -not -path './.godot/*' | sort)
godot --headless --path . -s tests/run.gd
