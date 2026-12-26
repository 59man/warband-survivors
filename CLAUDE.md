# Warband Survivors

Single-player game made for its owner to play, on a CachyOS desktop (dedicated AMD Radeon RX 9060 XT 16 GB since 2026-12-21; no integrated-GPU limits any more). Desktop only: no Steam Deck port, gamepad or 1280x800 rules (owner, 2026-12-21).
Godot 4.7, GDScript, no addons.

**Start here, in this order:** `tasks/todo.md` (handoff and next action), `docs/notes.md` (what the owner asked for and is not built yet, with his answers; new notes from the chat go there), `docs/plan.md` (status table,
how sessions run), the plan of the current work in `docs/plans/` if there is one, `docs/decisions.md` (dated decisions with their numbers),
and `docs/design.md` (the approved design) when a task needs the why.

## Commands

- Play: `tools/play.sh` (imports first, then `godot --path .`; use it after a merge or a branch switch, or new
  fonts/models fail to load). It opens the main menu (new campaign, continue, load, quick battle, battle size). In a battle
  Esc or Start shows all controls (six help pages). Dev: `godot --path . -- --preset=siege [--seed=N]` starts a
  battle at once (presets in `game/presets.gd`: skirmish, last_stand, mirror, field, siege, defence, crossing, roster).
- Self-check, the one command to run before saying anything works: `tools/selfcheck.sh`. About 10 min: it runs the jobs below five at a time (`JOBS=N`) after the step-timing tests, which run alone; one log per job in `build/selfcheck/`, the failures listed at the end. It parse-checks every
  `.gd`, runs the tests (`godot --headless --path . -s tests/run.gd`, last line `TESTS passed=N failed=M`), eight
  scripted battles (the eighth, `roster`, has every troop type and the mages) with every side computer-played (`BATTLE preset=... step_avg=... peak_units=...` lines) and one
  scripted campaign on each map size small, medium and large plus one each with the bot playing the Beasts' horde and the Cult (`CAMPAIGN ...` lines), checks `assets/sounds/SOURCES.txt`, and exits non-zero on any
  failure, a `SCRIPT ERROR`, or `last_stand` peaking under 300 units.
- Self-check for agents and long waits: `tools/selfcheck_logged.sh [log]` (default `build/selfcheck.log`; the log always
  ends with `exit=N`, also on a crash) and `tools/wait_log.sh <log> [timeout_s]` (waits for that line, prints the result
  lines, exits with N). See "Agents" below.
- One scripted battle: `godot --headless --path . -s tests/scripted_battle.gd -- --preset=last_stand --seed=1 [--size=N] [--profile] [--river]`
- Scripted campaign (a bot plays the Humans): `godot --headless --path . -s tests/scripted_campaign.gd -- --seed=1 [--size=small|medium|large]`
  (with `--size` a generated map; `CAMPAIGN_MAP` and `CAMPAIGN_SIEGE` lines with neutral towns, first take, siege lengths)
- Mage balance (phase 7 Ruling 10, about 8 min; `MAGE spell=... wins=N/5` lines, target 3 or 4 each, plus `MATCH` and
  `SPELL` lines, the measured `ai_dps`): `godot --headless --path . -s tests/mage_check.gd [-- --seeds=N] [--only=<spell>]`
- Siege balance measurement (`SIEGE` lines with targets; each battle runs in its own process, `--jobs=6` at once; all cases
  about 15 min, walls_hold runs to the 900 s siege limit): `godot --headless --path . -s tests/siege_balance.gd [-- --ladders=N] [--rams=N] [--mangonels=N] [--cases=..] [--jobs=N]`
- Auto-resolve against fought battles (`AUTO`, `AUTO_HOLDOUT`, `AUTO_SIEGE`, `AUTO_ROSTER`, `AUTO_MANGONEL` lines, targets in
  `docs/decisions.md` "Auto-resolve (phase A)" and "Roster"): fight the shards as parallel processes
  (`godot --headless --path . -s tests/auto_resolve_check.gd -- --fight=I/8` for I = 0..7, about 1 h: the 600-man sieges are
  slow), then the report `godot --headless --path . -s tests/auto_resolve_check.gd`; new siege numbers: `tests/auto_resolve_fit.gd -- --siege`
- Frame rate of the real game at three battle sizes and on a large campaign map (opens a window, owner runs it): `tools/perf_game.sh`
- Screenshots on a virtual display, so the desktop is not touched (look at them for anything visible):
  - whole battle with HUD, real input path: `xvfb-run -a -s "-screen 0 1280x800x24" godot --path . -- --shot=build/shots/battle`
  - battle view only: `xvfb-run -a -s "-screen 0 1280x800x24" godot --path . -s tests/render_battle_shot.gd -- --out=build/shots/b.png [--preset=..] [--seconds=10] [--live=4 (draw frame by frame: missiles, dust, smoke)] [--hold] [--hill] [--ladders=N] [--ground=plain|hills|forest|marsh] [--river]`
    (a siege needs the camera on the town: `--preset=siege [--size=village|town|city] [--towers=N] --watch --focus=200,80 --distance=70`)
  - campaign screens: `xvfb-run -a -s "-screen 0 1280x800x24" godot --path . -- --campaign-shot=build/shots/c [--shot=build/shots/b] [--map=small|medium|large]`
  - the 3D campaign map alone: `xvfb-run -a -s "-screen 0 1280x800x24" godot --path . -s tests/render_map3d_shot.gd -- --out=build/shots/map3d.png --size=large --seed=5 [--fog]` (prints `MAP3D build_ms=.. draw_calls=..`)
  - menus: `xvfb-run -a -s "-screen 0 1280x800x24" godot --path . -s tests/render_menu_shot.gd -- --out=build/shots/menu.png [--scene=quick_battle] [--focus=N]`
  - unit models: `xvfb-run -a -s "-screen 0 1280x800x24" godot --path . -s tests/render_units_shot.gd -- --out=build/shots/units.png [--action]`
  - mouse picking in the real window: see the header of `tests/check_picking.gd`
- Balance of a faction's newest hero against its older ones (`HERO` line, target at most 60 %; one process per faction):
  `godot --headless --path . -s tests/hero_check.gd -- --faction=humans [--seeds=N]`
- Every animation moving, to look at in VSCodium: `tools/anim_page.sh [speed]` (35 s) writes `build/animations/index.md`; open it, Ctrl+Shift+V.
- Film strip of animation clips: see the header of `tests/render_clip_strip.gd`. Loose parts of a model after a change in
  `units.py` or `city.py`: `blender -b -P tools/blender/check_parts.py -- <file.glb> ...`
- Play the real game with a mouse on a hidden screen (agents as playtesters): `tools/playtest.sh start 511 [game args]`,
  `tools/playtest.sh do 511 out.png click 800 475 wait 2`, `tools/playtest.sh stop 511` (steps in its header).
- After raising `CampaignData.SAVE_VERSION`: `godot --headless --path . -s tests/make_save_fixture.gd` writes
  `tests/saves/v<N>.save`; commit it (`tests/test_save_versions.gd` loads one save per kept version).
- After adding or renaming a script with `class_name`: `godot --headless --path . --import`
- Parse check of one file: `godot --headless --path . --check-only -s file.gd`
- City kit (wall, gate, tower, keep, stair door, buildings): `blender -b -P tools/blender/city.py` writes `assets/models/city/*.glb`.
- Main menu pictures and oak buttons: `blender -b -P tools/blender/menu.py -- <humans|dead|beasts|cult> [--only street,new,..] [--percent 60] [--samples 16]`
  writes `assets/ui/menu/<kind>/*.webp` and `places.json` (full size about 6 min, a draft 1 min), `-- oak` writes `assets/ui/oak_*.png`; then `--import`.
- End of a campaign, the scenes behind victory and defeat: `blender -b -P tools/blender/endings.py -- <kind> --look victory|defeat` writes `assets/ui/endings/<kind>/`; then `--import`.
- Town screen (one painted scene for each faction, cut into layers for each building and level, by day and by lamplight):
  `blender -b -P tools/blender/town.py -- humans|dead|cult|beasts [--only keep_3,market_work] [--percent 40] [--samples 48]`
  writes `assets/ui/town/<kind>/*.webp` and `places.json`; `--view 3 --hour day|night --out <file>` draws one whole picture of the town at that level instead;
  `--check` lists what makes no sense as a place, `--look barracks,market --out <prefix>` shows buildings enlarged from four sides. The
  walkers: `blender -b -P tools/blender/folk.py`. Then `--import`. Look at it in the game's own light:
  `xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --resolution 1920x1080 -s tests/render_city_shot.gd -- --out=build/shots/t.png --size=city --built [--kind=dead] [--hour=21] [--weather=rain] [--winter] [--work=market] [--open=keep|list]`
- Unit pictures for the cards (`assets/ui/portraits/<key>.png`, 256 px, from the models): `xvfb-run -a -s "-screen 0 1280x800x24" godot --path . -s tools/make_portraits.gd [-- --only=a,b]`, then `godot --headless --path . --import`.
- Unit models: `tools/build_units.sh key1,key2` after a change in `tools/blender/units.py` (15 s): the plain `<key>.glb`, the single-surface
  `<key>_ss.glb` **the game draws** (`--single-surface`), its variants (`--variants 3`), import, loose-part check and card pictures. `units.py -- --only <key>`
  alone writes only the plain one, and nothing changes in the game. Look at one: `tools/view_model.sh <key>`.
- GDScript language server for Claude Code: `tools/godot-lsp.sh` (headless editor on port 6005, about 0.65 GB RAM),
  started by the project SessionStart hook. If the editor stops mid-session, the LSP tool fails until Claude Code restarts.
- Format: `gdscript-formatter <files>` (0.24.0). Its output can flip between two layouts on a second run; check the
  diff and revert a flipped hunk by hand.
- Sound effects, voices, music and crowd-animation tools (installed outside the repo): `docs/tools.md`. One music track: `tools/make_music.sh <key> <seconds> "<caption>" [--loop]`; `<key>_2`, `<key>_3` ... files make a playlist (`UiSound.tracks`).

Godot is the official binary in `~/.local/bin/godot`, not a pacman package.
Godot 4.5 to 4.7 came out after the models' training data: before writing Godot API code, read
`docs/engine-reference/godot/` (breaking changes, best practices, per-module notes; see its `SOURCE.md`).

## Files

Which document holds what: `docs/README.md`. When a plan is built, move its numbers to `docs/decisions.md`, how it works to `docs/code-map.md`, and delete the plan.

Layers talk downward only: `game/` drives `campaign/`, `sim/` and `view/`; `campaign/` uses `sim/` types only for the
battle hand-over (`BattleSetup` in, `BattleResult` out); `view/` and `ui/` read the sim and never write to it.

The code map, `docs/code-map.md`, says what each file, class and data block does and how the systems work (factions,
heroes, living map, regiments, animation, UI, tests). Search it for the system you are about to change, read that entry
before editing, and update it in the same change. Change balance only in `data/`.

## Agents (subagents building a task)

Speed up the work with OpenCode and subagents (owner, 2026-12-10 and 2026-12-13). Every plan task's code is written
first by `oc-agent` (OpenCode on OpenRouter: `oc-agent -d <worktree> -f <brief>`; one run at a time, parallel runs hang;
**Since 2026-12-22 run it local first: `oc-agent --local` (Qwen3.6-35B-A3B on the desktop GPU, free, 2.5-12 min, passed
3/3 bench tasks; `--local=fast` gpt-oss-20b, check its diff); then the free OpenRouter model;** **free models only since 2026-12-16, the paid credit is spent: never pass a paid `--model`; if the free model fails,
the task goes to a Claude `tier-*` agent**),
from a brief that copies the task text verbatim. The main session plans, reviews the diff, fixes what it left and runs
the selfcheck. Reviews, broad searches and finishing work go to the cheapest fitting `tier-*` agent. While one task
runs, prepare the next brief, review the last diff, or write docs: never sit idle on the critical path.

Agents stalled for hours on 2026-11-20 and 2026-11-22 waiting for test runs that had already ended. Every brief follows this:
- **While working, run only your own tests:** `godot --headless --path . -s tests/run.gd -- --only=<file part>` (minutes, fits
  in one Bash call of 600000 ms). Task agents then commit without a full self-check: it runs
  once on the phase branch after the part's tasks are merged, and on `main` only if that merge had a code conflict (owner,
  2026-12-16: fewer self-checks).
- **The full self-check:** `tools/selfcheck_logged.sh build/sc_<task>.log` with `run_in_background`, then
  `tools/wait_log.sh build/sc_<task>.log` in the foreground (repeat it if it times out). Never wait with
  `until ! pgrep -f "<text>"` (the waiting shell's command line contains the text, so it finds itself and never ends), and
  never go idle "waiting for a notification": keep calling `wait_log.sh` until it prints `exit=`, then commit.
  `tools/selfcheck.sh` runs one at a time across all worktrees (a lock; a second run waits) inside a 12 GB memory cap:
  the test suite peaks near 8 GB, and five at once on 2026-11-29 filled RAM and swap until systemd-oomd killed the
  editor with every agent. A run killed at the cap ends with a non-zero `exit=`. Never start test suites past it in parallel.
- **One worktree per agent** when agents run at the same time: `git worktree add .claude/worktrees/<task> -b <task>
  <phase branch>`, then `godot --headless --path .claude/worktrees/<task> --import`; the main session merges the task branch
  into the phase branch. Two agents in one worktree break each other's runs with their half-done tests.
- Commit only named files (`git add <files>`, never `-A` / `-a`), never `git stash`.

## Rules

- **Notes the owner sends in chat while work runs are queued, never built on arrival** (owner, 2026-12-23, again 2026-12-24 after it was
  broken). Every time, also for a tiny fix, a "change X", a "check X", and while an approval to build all notes is open: (1) write it as
  the next numbered entry in `docs/notes.md` on `main`, with a one-line look-up; (2) add it to the plan of the current work in the part it
  belongs to; (3) commit both; (4) answer in one line, "noted as N"; (5) go on with the task that was running, in the plan's order.
  Build it earlier only if he says "now" or "first", or if it corrects the very thing being built at that moment.
- The view is 3D with the camera above the battlefield (decided 2026-11-13, built in phase 0). The simulation stays
  on a flat 2D plane with `Vector2` positions and no drawing code; the view turns it into 3D.
- More troop types and hero types will be added (decided 2026-11-13). Keep units data-driven: a new type should
  be a new block in `GameData.UNITS`, not new branches in code. Do not hard-code troops, classes or the single
  hero where a loop over `GameData` works. The Captain's war cry is data (`ABILITIES.war_cry`, `EFFECTS.war_cry`, listed in
  the hero block's `abilities`; `BattleSim.use_ability(side, k)`): a new ability or timed effect is a block, not a branch. (Control groups: `Controls.SELECT` / `GROUP_SET` are nine slots, key N
  selects, Ctrl+N saves, `Battle.group_slots`; they start empty every battle (the cards show as "Ungrouped") and Ctrl+N makes or overwrites one.)
- Anything made in Blender goes through the skill `blender-asset-check` (`.claude/skills/`) before it is called good or shown (owner, 2026-12-24); each new correction
  of his becomes a line there at once, in the commit that queues his note.
- Any unit motion goes through the skill `unit-animation` (`.claude/skills/`) before it is called good or shown; each new correction of the owner about motion becomes a line in its
  `mistakes.md` at once (owner, 2026-12-25).
- A change to the generated campaign map or a battlefield goes through the skill `map-check` (`.claude/skills/`): count the faults over many seeds before and after (owner note 61).
- A job that fills the graphics card (music, local models, any new generator) runs through `tools/gpu_guard.sh <need_mb> <command>`, never several takes in one batch: that crashed the owner's desktop
  on 2026-12-26 (`docs/tools.md`, owner's order).
- Music goes through the skill `game-music` (`.claude/skills/`): orders in whole sentences, several takes, scored by `tools/listen_music.py` before the owner hears them (owner note 78).
- Setting is medieval grimdark fantasy with Warhammer Fantasy as the mood reference (decided 2026-11-13, see
  `docs/design.md` "Setting and tone"). Names, models and colours follow it. Mood only: invent our own factions,
  names, symbols and unit designs, never reuse theirs.
- All factions are playable and the player picks one (decided 2026-11-13); the Humans are one faction among them.
  Never write "player" and "enemy" as two different kinds of thing in new code: a faction is controlled by a person
  or by the computer as a setting, and the computer must be able to play every faction. Local multiplayer may come
  later, so never assume exactly one human. See `docs/design.md` sections 9 and 18.
- Desktop only (owner, 2026-12-21): no Steam Deck port, no gamepad rule and no 1280x800 rule. Build for mouse and
  keyboard at the owner's desktop resolution; existing pad bindings may stay but need not be kept working.
- Controls follow Bannerlord and Total War conventions by default, because that is how the owner thinks about them.
- The help screen text (`help_text()` in `ui/battle_hud.gd`) and the terrain `desc` strings in `data/game_data.gd`
  describe the rules to the player. Update them in the same change as the rule.
- Before saying a change works: run `tools/selfcheck.sh` (exit 0). For anything visible, take the screenshots and
  look at them.
- The computer side in a field battle without waves forms a line, shoots first, holds good ground and closes when ahead, when the
  foe is broken or after `GameData.AI_STALL` s of waiting (`SideAI._field`, numbers `GameData.AI_*`); wave battles and sieges charge or
  hold their posts as before. Scripted battle results show that a battle runs to its end
  without errors, not that the balance is right. Balance is judged by the owner playing.
- Not yet tested by anyone: a real gamepad, frame rate with vsync off. Do not describe them as working.
