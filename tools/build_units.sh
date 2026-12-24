#!/bin/sh
# Builds everything of some unit models after a change in tools/blender/units.py: the plain model, the one the game draws
# (<key>_ss.glb), its variants, then the import, the check for loose parts and the card pictures.
# Usage: tools/build_units.sh key1,key2
cd "$(dirname "$0")/.." || exit 1
[ -n "$1" ] || { echo "Usage: tools/build_units.sh key1,key2"; exit 1; }
for f in "--no-render" "--single-surface" "--variants 3"; do
	# shellcheck disable=SC2086
	blender -b -P tools/blender/units.py -- --only "$1" $f 2>&1 | grep -E '^[A-Za-z]*Error|Traceback' &
done
wait
godot --headless --path . --import 2>&1 | grep -E 'SCRIPT ERROR|Parse'
# shellcheck disable=SC2046
blender -b -P tools/blender/check_parts.py -- $(echo "$1" | tr , '\n' | sed 's/.*/assets\/models\/&.glb/') 2>&1 | grep PART
xvfb-run -a -s "-screen 0 1280x800x24" godot --path . -s tools/make_portraits.gd -- --only="$1" 2>&1 | grep -E 'SCRIPT ERROR'
godot --headless --path . --import 2>&1 | grep -E 'SCRIPT ERROR|Parse'
exit 0
