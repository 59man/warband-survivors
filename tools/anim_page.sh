#!/usr/bin/env bash
# A page with every animation of the game moving, to look at in VSCodium or a browser: build/animations/index.md (in VSCodium
# open it and press Ctrl+Shift+V).  Usage: tools/anim_page.sh [speed]   (1 = as in the game, the default; 0.5 = half speed)
# Run it again after changing GameData.ANIM, view/unit_anim.gdshaderinc or a model. The clips' numbers are in data/game_data.gd.
set -euo pipefail
cd "$(dirname "$0")/.."
speed="${1:-1}"
out="$PWD/build/animations"
tmp="$(mktemp -d)"
trap 'rm -r "$tmp"' EXIT
mkdir -p "$out"
xvfb-run -a -s "-screen 0 1920x1680x24" godot --path . --resolution 1920x1680 -s tools/anim_page.gd -- --out="$tmp" --speed="$speed" 2>/dev/null | grep ANIM_PAGE
# one gif per clip, cut out of the sheets
while IFS=$'\t' read -r clip _ _ _ n x y; do
	printf '%s\0' "$clip" "$n" "$x" "$y"
done <"$tmp/cells.txt" | xargs -0 -n 4 -P 8 sh -c 'ffmpeg -nostdin -v error -y -framerate 20 -i "$0/f_%03d.png" -frames:v "$3" \
	-filter_complex "crop=240:240:$4:$5,split[a][b];[a]palettegen=max_colors=64[p];[b][p]paletteuse=dither=none" -loop 0 "$1/$2.gif"' "$tmp" "$out"
awk -F'\t' -v speed="$speed" '
	BEGIN { print "# Animations\n\nSpeed: " speed " (1 = as in the game). Every clip of `GameData.ANIM`, written by `tools/anim_page.sh`." }
	$2 != rig { if (rig) print cells "|\n" names "|"; rig = $2; k = 0; cells = names = ""; print "\n## " rig "\n\n| | | | |\n|---|---|---|---|" }
	k == 4 { print cells "|\n" names "|"; k = 0; cells = names = "" }
	{ k++; cells = cells "| ![" $1 "](" $1 ".gif) "; names = names "| **" $1 "**, " $4 " s, " $3 " " }
	END { print cells "|\n" names "|" }' <(sort -s -t$'\t' -k2,2 "$tmp/cells.txt") >"$out/index.md"
echo "$out/index.md"
