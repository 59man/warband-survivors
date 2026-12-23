#!/usr/bin/env bash
# Plays the real game with a real mouse on its own hidden screen (1600x900, own saves), for playtesting by an agent.
#   tools/playtest.sh start N [game args]      start on screen number N (511, 512, ...; one per tester)
#   tools/playtest.sh do N OUT.png [steps]     do the steps, then take a picture with the pointer in it
#   tools/playtest.sh stop N                   end that game
# Steps: click X Y | rclick X Y | altrclick X Y | dclick X Y | move X Y | drag X1 Y1 X2 Y2 | rdrag X1 Y1 X2 Y2 | key NAME |
#   hold NAME SECONDS | wheel up|down N | wait SECONDS (coordinates are the picture's pixels, key names xdotool's)
# The processor draws it, so it says nothing about the frame rate. Data and log: build/playtest/N/.
set -e
cd "$(dirname "$0")/.."
cmd=$1 n=$2
[[ $n =~ ^[0-9]+$ ]] || { sed -n '2,8p' "$0"; exit 2; }
shift 2
data=$PWD/build/playtest/$n
case $cmd in
start)
	mkdir -p "$data"
	export LP_NUM_THREADS=4 XDG_DATA_HOME=$data XDG_CONFIG_HOME=$data/config
	# Xvfb 26.1 calls every screen 1280x1024 and keeps the pointer inside that, whatever the real size: set the true mode
	setsid xvfb-run -n "$n" -s "-screen 0 1600x900x24 -noreset" sh -c '
		xrandr --newmode g 118.25 1600 1696 1856 2112 900 903 908 934
		xrandr --addmode screen g && xrandr --output screen --mode g
		exec godot --path . --resolution 1600x900 --audio-driver Dummy -- "$@"' sh "$@" > "$data/game.log" 2>&1 &
	echo $! > "$data/pid"
	for _ in $(seq 40); do [ -e "/tmp/.X11-unix/X$n" ] && break; sleep 0.5; done
	sleep 6
	echo "started on :$n, log $data/game.log" ;;
do)
	out=$1; shift
	for f in $(ls -t /tmp/xvfb-run.*/Xauthority 2> /dev/null); do
		if xauth -f "$f" list 2> /dev/null | grep -q ":$n "; then export XAUTHORITY=$f; break; fi
	done
	export DISPLAY=:$n
	while [ $# -gt 0 ]; do
		case $1 in
		click) xdotool mousemove "$2" "$3" sleep 0.25 click 1; shift 3 ;;
		rclick) xdotool mousemove "$2" "$3" sleep 0.25 click 3; shift 3 ;;
		altrclick) xdotool mousemove "$2" "$3" keydown alt sleep 5 click 3 sleep 1 keyup alt; shift 3 ;;
		dclick) xdotool mousemove "$2" "$3" sleep 0.25 click --repeat 2 --delay 90 1; shift 3 ;;
		move) xdotool mousemove "$2" "$3"; shift 3 ;;
		drag | rdrag)
			b=1; [ "$1" = rdrag ] && b=3
			xdotool mousemove "$2" "$3" sleep 0.2 mousedown $b sleep 0.15
			for k in 1 2 3 4 5; do xdotool mousemove $(($2 + ($4 - $2) * k / 5)) $(($3 + ($5 - $3) * k / 5)) sleep 0.08; done
			xdotool mouseup $b; shift 5 ;;
		key) xdotool key "$2"; shift 2 ;;
		hold) xdotool keydown "$2" sleep "$3" keyup "$2"; shift 3 ;;
		wheel) b=4; [ "$2" = down ] && b=5; xdotool click --repeat "$3" --delay 60 $b; shift 3 ;;
		wait) sleep "$2"; shift 2 ;;
		*) echo "unknown step $1"; exit 2 ;;
		esac
		sleep 0.3
	done
	ffmpeg -y -loglevel error -f x11grab -draw_mouse 1 -video_size 1600x900 -i ":$n" -frames:v 1 "$out"
	echo "$out"
	grep -E 'SCRIPT ERROR|^ERROR' "$data/game.log" | sort | uniq -c | tail -3 || true ;;
stop) kill -TERM -- "-$(cat "$data/pid")" && echo stopped ;;
*) sed -n '2,8p' "$0"; exit 2 ;;
esac
