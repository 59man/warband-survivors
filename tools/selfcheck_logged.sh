#!/usr/bin/env bash
# tools/selfcheck.sh with its output in a log that ALWAYS ends with "exit=N" (also on a crash), so a waiter only has to
# watch the log's last line (tools/wait_log.sh). For agents: start this with run_in_background, or run it and, if the tool
# moves it to the background, wait with tools/wait_log.sh. Never wait with `until ! pgrep -f "<text>"`: the waiting shell's
# own command line contains <text>, so it finds itself and never ends.
# Usage: tools/selfcheck_logged.sh [log]   (default build/selfcheck.log, relative to the project folder)
cd "$(dirname "$0")/.."
log=${1:-build/selfcheck.log}
mkdir -p "$(dirname "$log")"
code=1
trap 'echo "exit=$code" >> "$log"' EXIT
tools/selfcheck.sh > "$log" 2>&1
code=$?
exit "$code"
