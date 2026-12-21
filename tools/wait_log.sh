#!/usr/bin/env bash
# Waits until a log written by tools/selfcheck_logged.sh (or any command that ends its log with "exit=N") is finished,
# then prints its result lines and exits with N. Gives up after the timeout (seconds, default 3000) with exit 124.
# Usage: tools/wait_log.sh <log> [timeout_s]   Example: tools/wait_log.sh build/selfcheck.log
log=$1
limit=${2:-3000}
cd "$(dirname "$0")/.."
for ((t = 0; t < limit; t += 5)); do
	last=$(tail -n 1 "$log" 2>/dev/null)
	if [[ $last == exit=* ]]; then
		grep -E "^(TESTS|BATTLE|CAMPAIGN) |FAIL|SCRIPT ERROR|^ERROR:|leaked|resources still in use" "$log" | head -30
		echo "$last"
		exit "${last#exit=}"
	fi
	sleep 5
done
echo "wait_log: no exit= line in $log after $limit s"
exit 124
