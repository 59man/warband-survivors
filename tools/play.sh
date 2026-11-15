#!/usr/bin/env bash
# Start the game. Imports first, so new fonts, textures, models and scripts from another branch or a merge load
# (godot --path . alone does not import, which gives "Failed loading resource" errors). Extra args go to the game.
set -euo pipefail
cd "$(dirname "$0")/.."
godot --headless --path . --import >/dev/null 2>&1 || { echo "import failed: run godot --headless --path . --import"; exit 1; }
exec godot --path . "$@"
