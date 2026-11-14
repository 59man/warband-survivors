# Warband Survivors

Single-player game made for its owner to play, on a CachyOS desktop (integrated GPU only) and a Steam Deck.
Godot 4.7, GDScript, no addons.

**Start here, in this order:** `tasks/todo.md` (handoff and next action), `docs/plan.md` (12 phases, status table,
how sessions run), the current phase plan in `docs/plans/`, and `docs/design.md` (the approved design) when a
task needs the why. The game described below under Commands and Files is the 2D prototype; phase 0 replaces it.

## Commands

- Play: `godot --path .`
- Self-check, a bot plays the whole run and prints the result and frame times:
  `godot --headless --fixed-fps 30 --path . -- --autotest`
- Stress, wave 10 spawned at once against 60 promoted troops: add `--wave=10 --stress` to the self-check.
- Screenshots plus a check of the real key and mouse input path, on a virtual display so the desktop is not touched:
  `xvfb-run -a -s "-screen 0 1280x800x24" godot --path . -- --shot=/tmp/prefix`
- After adding or renaming a script with `class_name`: `godot --headless --path . --import`
- Parse check of one file: `godot --headless --path . --check-only -s file.gd`
- GDScript language server for Claude Code: `tools/godot-lsp.sh` (headless editor on port 6005, about 0.65 GB RAM),
  started by the project SessionStart hook. If the editor stops mid-session, the LSP tool fails until Claude Code restarts.
- Format: `gdscript-formatter <files>` (0.24.0). Its output can flip between two layouts on a second run; leave `main.gd` as is (its check rejects the output).
- Sound effects, voices, music and crowd-animation tools (installed outside the repo): `docs/tools.md`.

Godot is the official binary in `~/.local/bin/godot`, not a pacman package.
Godot 4.5 to 4.7 came out after the models' training data: before writing Godot API code, read
`docs/engine-reference/godot/` (breaking changes, best practices, per-module notes; see its `SOURCE.md`).

## Files

- `data.gd`: every balance number (unit stats, counters, charge, terrain, wave sizes, economy). Change balance only here.
- `unit.gd`: one script for the Captain, troops and enemies. Movement, targeting, attack, drawing.
- `main.gd`: everything else. Waves, camp shop, group orders, formation slots, terrain, HUD, order menu, help text, bot.
- `main.tscn`: one node. The whole scene tree is built in code in `main.gd`.

## Rules

- The target view is 3D with the camera above the battlefield (decided 2026-11-13). The game is still 2D today.
  Keep game logic free of drawing code so the port only replaces rendering: the simulation stays on a flat 2D
  plane with `Vector2` positions, and new visual work should not go deeper into 2D-only drawing.
- More troop types and hero types will be added (decided 2026-11-13). Keep units data-driven: a new type should
  be a new block in `data.gd`, not new branches in code. Do not hard-code the current six troops, the three
  classes or the single hero where a loop over `Data` works. Known hard-coded spots to fix when the roster grows:
  the war cry ability in `main.gd`, the three-class lists (`GROUPS`, formation offsets, select keys 1 to 3).
- Setting is medieval grimdark fantasy with Warhammer Fantasy as the mood reference (decided 2026-11-13, see
  `docs/design.md` "Setting and tone"). Names, models and colours follow it. Mood only: invent our own factions,
  names, symbols and unit designs, never reuse theirs.
- All factions are playable and the player picks one (decided 2026-11-13); the Humans are one faction among them.
  Never write "player" and "enemy" as two different kinds of thing in new code: a faction is controlled by a person
  or by the computer as a setting, and the computer must be able to play every faction. Local multiplayer may come
  later, so never assume exactly one human. See `docs/design.md` sections 9 and 18.
- A Steam Deck must be able to play it: every action needs a gamepad binding, text must be readable at 1280x800,
  and no feature may depend on a mouse alone.
- Controls follow Bannerlord and Total War conventions by default, because that is how the owner thinks about them.
- Troops keep processing while the camp shop is open. Anything they depend on (formation slots, the neighbour grid)
  must be updated in camp too. Forgetting this sent fresh recruits walking to the map corner.
- The help screen text (`help_text()` in `main.gd`) and the terrain `desc` strings in `data.gd` describe the rules
  to the player. Update them in the same change as the rule.
- Before saying a change works: run the self-check and look for `SCRIPT ERROR`, `CAMP DRIFT` and the `AUTOTEST result` line.
  For anything visible, take the screenshots and look at them.
- A failed parse of `data.gd` makes the self-check hang instead of failing. Run the parse check first after editing it.
- The bot plays badly on purpose (it never braces infantry and uses terrain by accident). Its win rate shows that a
  run completes without errors, not that the balance is right. Balance is judged by the owner playing.
- Not yet tested by anyone: a real gamepad, the Steam Deck, rendering frame rate. Do not describe them as working.
