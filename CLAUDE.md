# Warband Survivors

Single-player game made for its owner to play, on a CachyOS desktop (integrated GPU only) and a Steam Deck.
Godot 4.7, GDScript, no addons.

**Start here, in this order:** `docs/task.md` (the owner's own tasks; read his comments there and act on them), `tasks/todo.md` (handoff and next action), `docs/plan.md` (12 phases, status table,
how sessions run), the current phase plan in `docs/plans/`, `docs/decisions.md` (dated decisions with their numbers),
and `docs/design.md` (the approved design) when a task needs the why.

## Commands

- Play: `godot --path .` opens the quick battle menu (pick a preset; Esc or Start shows all controls).
  Dev: `godot --path . -- --preset=last_stand [--seed=N]` starts a battle at once.
- Self-check, the one command to run before saying anything works: `tools/selfcheck.sh`. It parse-checks every
  `.gd`, runs the tests (`godot --headless --path . -s tests/run.gd`, last line `TESTS passed=N failed=M`) and three
  scripted battles with every side computer-played (`BATTLE preset=... step_avg=... peak_units=...` lines), and
  exits non-zero on the first failure, a `SCRIPT ERROR`, or `last_stand` peaking under 300 units.
- One scripted battle: `godot --headless --path . -s tests/scripted_battle.gd -- --preset=last_stand --seed=1`
- Screenshots on a virtual display, so the desktop is not touched (look at them for anything visible):
  - whole battle with HUD, real input path: `xvfb-run -a -s "-screen 0 1280x800x24" godot --path . -- --shot=build/shots/battle`
  - battle view only: `xvfb-run -a -s "-screen 0 1280x800x24" godot --path . -s tests/render_battle_shot.gd -- --out=build/shots/b.png [--preset=..] [--seconds=10] [--hold] [--hill]`
  - unit models: `xvfb-run -a -s "-screen 0 1280x800x24" godot --path . -s tests/render_units_shot.gd -- --out=build/shots/units.png [--action]`
  - mouse picking in the real window: see the header of `tests/check_picking.gd`
- After adding or renaming a script with `class_name`: `godot --headless --path . --import`
- Parse check of one file: `godot --headless --path . --check-only -s file.gd`
- Unit models: `blender -b -P tools/blender/units.py -- [--only key1,key2] [--samples N] [--no-render]` writes
  `assets/models/<key>.glb` and the single-surface `<key>_ss.glb` the game draws. Look at one: `tools/view_model.sh <key>`.
- GDScript language server for Claude Code: `tools/godot-lsp.sh` (headless editor on port 6005, about 0.65 GB RAM),
  started by the project SessionStart hook. If the editor stops mid-session, the LSP tool fails until Claude Code restarts.
- Format: `gdscript-formatter <files>` (0.24.0). Its output can flip between two layouts on a second run; check the
  diff and revert a flipped hunk by hand.
- Sound effects, voices, music and crowd-animation tools (installed outside the repo): `docs/tools.md`.

Godot is the official binary in `~/.local/bin/godot`, not a pacman package.
Godot 4.5 to 4.7 came out after the models' training data: before writing Godot API code, read
`docs/engine-reference/godot/` (breaking changes, best practices, per-module notes; see its `SOURCE.md`).

## Files

Layers talk downward only: `game/` drives `sim/` and `view/`; `view/` and `ui/` read the sim and never write to it.

- `data/game_data.gd` (`GameData`): every balance number (unit stats, class counters, charge, terrain with its help
  `desc`, groups). Change balance only here.
- `sim/`: the battle rules on a flat 2D plane, no drawing. `battle_sim.gd` (fixed 30 Hz step, deterministic from
  the seed), `sim_unit.gd`, `sim_side.gd`, `combat.gd` (damage rules), `formations.gd`, `side_ai.gd` (the computer
  side), `battle_setup.gd` / `battle_result.gd` (what goes into and comes out of a battle).
- `view/`: 3D pictures of the sim. `unit_renderer.gd` + `team_colour.gdshader` (approach B, `docs/decisions.md`),
  `battle_view.gd` (ground, hill/forest/marsh, light, effects, ground height), `camera_rig.gd`.
- `ui/battle_hud.gd`: status line, order menu, help and pause panel (`help_text()`).
- `game/`: `quick_battle.tscn` (main scene, preset menu), `battle.gd` / `battle.tscn` (owns sim, view, HUD; input
  to orders), `controls.gd` (every input action with its key and gamepad binding), `presets.gd` (ready battles).
- `tests/`: `run.gd` runner, `t.gd` assertions, `test_*.gd`, `scripted_battle.gd`, and the dev shot scripts.
- `assets/models/`: unit models built by `tools/blender/units.py`.

## Rules

- The view is 3D with the camera above the battlefield (decided 2026-11-13, built in phase 0). The simulation stays
  on a flat 2D plane with `Vector2` positions and no drawing code; the view turns it into 3D.
- More troop types and hero types will be added (decided 2026-11-13). Keep units data-driven: a new type should
  be a new block in `GameData.UNITS`, not new branches in code. Do not hard-code troops, classes or the single
  hero where a loop over `GameData` works. Known hard-coded spots to fix when the roster grows: the war cry in
  `BattleSim.use_ability`, the group name and select-key lists in `ui/battle_hud.gd` (`GROUP_NAMES`, `KEY_SELECT`,
  `PAD_SELECT`) and `Controls.SELECT` (four select keys).
- Setting is medieval grimdark fantasy with Warhammer Fantasy as the mood reference (decided 2026-11-13, see
  `docs/design.md` "Setting and tone"). Names, models and colours follow it. Mood only: invent our own factions,
  names, symbols and unit designs, never reuse theirs.
- All factions are playable and the player picks one (decided 2026-11-13); the Humans are one faction among them.
  Never write "player" and "enemy" as two different kinds of thing in new code: a faction is controlled by a person
  or by the computer as a setting, and the computer must be able to play every faction. Local multiplayer may come
  later, so never assume exactly one human. See `docs/design.md` sections 9 and 18.
- A Steam Deck must be able to play it: every action needs a gamepad binding, text must be readable at 1280x800,
  and no feature may depend on a mouse alone. Testing on the Deck itself is the last phase (owner, 2026-11-14).
- Controls follow Bannerlord and Total War conventions by default, because that is how the owner thinks about them.
- The help screen text (`help_text()` in `ui/battle_hud.gd`) and the terrain `desc` strings in `data/game_data.gd`
  describe the rules to the player. Update them in the same change as the rule.
- Before saying a change works: run `tools/selfcheck.sh` (exit 0). For anything visible, take the screenshots and
  look at them.
- The computer side plays simply (it always charges). Scripted battle results show that a battle runs to its end
  without errors, not that the balance is right. Balance is judged by the owner playing.
- Not yet tested by anyone: a real gamepad, the Steam Deck, frame rate with vsync off. Do not describe them as working.
