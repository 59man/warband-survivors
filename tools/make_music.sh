#!/bin/bash
# One music track with ACE-Step 1.5 (docs/tools.md): tools/make_music.sh <out key> <seconds> "<caption>" [--loop]
# Writes assets/sounds/<key>.ogg: the take with every silence over 0.6 s cut out (ACE-Step writes songs with breaks),
# -20 LUFS, and with --loop a 3 s crossfade of the tail onto the head so a single track loops. Prints the length, the
# gaps left (silencedetect -45 dB, 0.7 s) and the loudness; look at a spectrogram before keeping it.
# Makes TAKES takes (default 4) and keeps the one tools/listen_music.py finds most fitting (`fits` + `worst`): the same order gave 0.38
# to 0.91. Write the caption in whole sentences, as the skill `game-music` says. OUT=<folder> writes elsewhere, to compare first.
set -euo pipefail
key=$1; secs=$2; caption=$3; loop=${4:-}
A=~/.local/share/warband-tools/acestep.cpp
cd "$(dirname "$0")/.."
mkdir -p "${OUT:-assets/sounds}"
out=$(realpath "${OUT:-assets/sounds}")/$key.ogg
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
# One take after the other, each under tools/gpu_guard.sh: six takes in one go need about 19 GB of the card's 16 and took the whole desktop
# down on 2026-12-26. One take peaks at 7.4 GB (ace-lm) and 3.8 GB (ace-synth, --vae-chunk 256: the default tile loses the Vulkan device past 60 s).
for t in $(seq 0 $((${TAKES:-4} - 1))); do
	python3 -c 'import json,sys; json.dump({"caption": sys.argv[1], "lyrics": "[Instrumental]", "duration": int(sys.argv[2]), "lm_batch_size": 1, "output_format": "wav16"}, open(sys.argv[3], "w"))' "$caption" "$secs" "$tmp/t$t.json"
	tools/gpu_guard.sh 7000 "$A/build/ace-lm" --models "$A/models" --request "$tmp/t$t.json" > "$tmp/lm.log" 2>&1 || { tail -4 "$tmp/lm.log" >&2; exit 1; }
	tools/gpu_guard.sh 4000 "$A/build/ace-synth" --models "$A/models" --vae-chunk 256 --request "$tmp/t${t}0.json" > "$tmp/synth.log" 2>&1 || { tail -4 "$tmp/synth.log" >&2; exit 1; }
	mv "$tmp/t${t}00.wav" "$tmp/r$t.wav"
done
~/.local/share/warband-tools/stable-audio-3/.venv/bin/python tools/listen_music.py "$tmp"/r*.wav 2> "$tmp/listen.log" | tee "$tmp/scores"
best=$(sed -E 's/^LISTEN (\S+) fits=(\S+) worst=(\S+) .*/\1 \2 \3/' "$tmp/scores" | awk '{ if ($2 + $3 > m || !n) { m = $2 + $3; n = $1 } } END { print n }')
echo "KEPT $best"
ffmpeg -v error -y -i "$tmp/$best" -af "silenceremove=start_periods=1:start_threshold=-45dB:stop_periods=-1:stop_duration=0.6:stop_threshold=-45dB:stop_silence=0.3" "$tmp/t.wav"
L=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$tmp/t.wav" | cut -d. -f1)
if [ "$loop" = "--loop" ]; then
	X=3
	f="[0]atrim=0:${X},asetpts=PTS-STARTPTS,afade=t=in:d=${X}:curve=qsin[h];[0]atrim=$((L - X)):${L},asetpts=PTS-STARTPTS,afade=t=out:d=${X}:curve=qsin[t];[h][t]amix=inputs=2:normalize=0[x];[0]atrim=${X}:$((L - X)),asetpts=PTS-STARTPTS[b];[x][b]concat=n=2:v=0:a=1,"
else
	f="[0]afade=t=in:d=1,afade=t=out:st=$((L - 3)):d=3,"
fi
ffmpeg -v error -y -i "$tmp/t.wav" -filter_complex "${f}loudnorm=I=-20:TP=-1.5:LRA=11,aresample=44100[o]" -map "[o]" -c:a libvorbis -q:a 4 "$out"
len=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$out")
gaps=$(ffmpeg -v info -i "$out" -af silencedetect=n=-45dB:d=0.7 -f null - 2>&1 | grep -c silence_start || true)
lufs=$(ffmpeg -nostats -i "$out" -af ebur128 -f null - 2>&1 | grep -A1 Integrated | tail -1 | awk '{print $2}')
echo "MUSIC key=$key seconds=$len gaps=$gaps lufs=$lufs"
