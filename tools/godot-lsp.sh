#!/usr/bin/env bash
# Start a headless Godot editor for this project so Claude Code's GDScript LSP (port 6005) works.
# Runs as the systemd user unit godot-lsp-game (about 0.65 GB RAM). Stop: systemctl --user stop godot-lsp-game
cd "$(dirname "$0")/.."
nc -z localhost 6005 2>/dev/null && exit 0
godot_bin=$(command -v godot) || { echo "godot-lsp: godot is not on PATH" >&2; exit 1; }
systemctl --user reset-failed godot-lsp-game 2>/dev/null
systemd-run --user --quiet --unit=godot-lsp-game --working-directory="$PWD" \
	"$godot_bin" --headless --editor --path . --lsp-port 6005
for _ in $(seq 1 15); do nc -z localhost 6005 2>/dev/null && exit 0; sleep 1; done
echo "godot-lsp: port 6005 did not open, see journalctl --user -u godot-lsp-game" >&2
