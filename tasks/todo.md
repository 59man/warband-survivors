# Warband Survivors - todo

Rules and roadmap: `docs/design.md`. Working rules for Claude: `CLAUDE.md`.

Run: `godot --path .`
Self-check (bot plays all waves, prints result + frame times): `godot --headless --fixed-fps 30 --path . -- --autotest`
Stress (wave 10 spawned at once, 60 promoted troops): add `--wave=10 --stress` to the self-check
Screenshots + input-path check without touching the desktop: `xvfb-run -a godot --path . -- --shot=/tmp/prefix`

All balance numbers: `data.gd`. Help screen text is built in `main.gd` `help_text()`.

## Done
- [x] v1 first playable: hero, 3 troop lines to tier 2, 3 enemy kinds, 10 waves, camp, orders, war cry
- [x] v2 (user playtest notes 2026-11-13): 5x unit counts with squad hiring, per-group orders
      (select Infantry/Ranged/Cavalry/All, Follow/Hold/Charge, hold at clicked point or right-stick cursor),
      terrain (hill, forest, marsh), class counters (Infantry > Cavalry > Ranged > Infantry) for both sides,
      spatial grid + staggered thinking for performance, help screen

- [x] v3 (user notes 2026-11-13, second round): camp bug fixed (fresh recruits walked to map corner 0,0
      because formation slots were not computed while the shop was open), Bannerlord-style order keys
      (1-4 select group, F1 hold at pointer, F2 follow, F3 charge, F4 halt) with an on-screen order menu
      that switches to gamepad labels, charge bonus (run 120+ px, first hit multiplied; braced infantry
      and forest / marsh cancel it)

## Measured
- Script time, headless, Ryzen 7600X: 385 units = 1.13 ms/frame avg, 3.77 ms max. Rendering cost NOT measured.
- Bot (weak, no real tactics) over 4 runs, v3: defeat wave 9, 8, 8, 9. Charge hits per run 238-378, absorbed by braced infantry 86-155.

## Next
- [ ] User playtest of v3: do group orders, terrain, counters and charge feel right? difficulty?
- [ ] Port the view to 3D, camera above the battlefield (decided 2026-11-13, see docs/design.md "View"):
      placeholder shapes first, measure frame rate on desktop and Deck before any art
- [ ] Real gamepad test and Steam Deck test (never done; R2 trigger mapping and right-stick cursor unproven)
- [ ] More tactics, if wanted: formation shapes (line / square / loose), facing control by drag, enemy formations
- [ ] Bigger roster (decided 2026-11-13): more troop types and more hero types, see docs/design.md "Roster growth".
      Needs hero abilities as data first (war cry is hard-coded)
- [ ] Hero level-ups (pick 1 of 3), relics, heavy enemy, bosses
- [ ] Sound, real art (CC0 pack)
- [ ] Deck build: export templates + Linux export preset

## Later (campaign layer, user asked 2026-11-13)
- [ ] Node map with towns, siege battles using the same arena code, town buildings, rival lord, save game
- Wave list comes from Data.wave_mix, terrain from main._make_terrain: both ready to be fed by a map node later

## Handoff (updated after every task; owner says just "continue" in a new session)
- Design APPROVED by the owner: `docs/design.md` (city-building campaign on a turn map, sieges, playable factions).
- Roadmap of 12 phases: `docs/plan.md`. Task-level plan for phase 0: `docs/plans/phase-0-foundations.md`.
  Both APPROVED by the owner 2026-11-13, including the commits in the plan (branch `phase-0`, one commit per task).
- How to run it, owner's choice: subagent per task (superpowers:subagent-driven-development) with model-router
  tiers from the plan's routing table; main session plans, briefs, checks evidence. Owner said 2026-11-13: work on
  without asking until the session limit (auto approve); only owner steps and destructive actions stop the work.
- **To continue:** be on branch `phase-0`, invoke superpowers:subagent-driven-development for
  `docs/plans/phase-0-foundations.md`. Its ledger `.superpowers/sdd/phase-0-foundations/progress.md` (git-ignored,
  on the CachyOS disk) holds the pre-flight rulings, deferred minors and which tasks are done. `git log` on
  `phase-0` is the truth if the ledger is missing.
- Phase 0 progress:
  - [x] Task 1 test runner (`godot --headless --path . -s tests/run.gd`, `tools/selfcheck.sh`)
  - [ ] Task 2 perf spike: steps 1-3 DONE and reviewed (scene `spikes/perf3d/`, `tools/perf.sh`).
        **OWNER STEP NOW:** run `tools/perf.sh` on the desktop (about 3 min, six runs, the window closes itself,
        nothing else open). Then the next session reads `build/perf/*.txt` and writes the decision in `docs/decisions.md`.
        Reading notes for the decision: C's GDScript buffer fill costs up to ~1 ms extra CPU (treat C within ~1 ms of B
        as a tie in C's favour); `mobile` never ran here (no Vulkan in xvfb) and its C colours may look lighter than B.
        Tasks 7, 8, 10 were built on approach B meanwhile; only the renderer internals change if the decision differs.
  - [x] Task 3 game data + combat rules (`data/game_data.gd`, `sim/combat.gd`)
  - [x] Task 4 battle sim core (`sim/battle_sim.gd`, deterministic, ~2 ms per fight step at 400 units)
  - [x] Task 9 camera rig (`view/camera_rig.gd`)
  - [x] Task 5 orders, formations, hero, computer side (`sim/formations.gd`, `sim/side_ai.gd`)
  - [x] Task 6 presets + scripted battle (`game/presets.gd`, `tests/scripted_battle.gd`; selfcheck runs 3 battles,
        fails if last_stand peaks under 300 units; last_stand peaks 387-614 over seeds 1-5, step_avg ~0.4-0.7 ms)
  - [x] Task 7 unit renderer (`view/unit_renderer.gd`), PROVISIONAL approach B (owner OK 2026-11-14 to go on before
        the perf run). API: setup / sync(units, blend, dt, sim_time) / play / set_selected. If the perf decision is A or
        C, only the internals of `view/unit_renderer.gd` and `view/team_colour.gdshader` change.
  - [x] Task 8 battle view (`view/battle_view.gd`: ground, hill/forest/marsh, light, sky, fog, tracers, hold markers)
  - [x] Task 10 battle scene, input, HUD (`game/battle.gd`, `game/quick_battle.tscn` is the main scene, `ui/battle_hud.gd`,
        `game/controls.gd`). `godot --path .` opens the quick battle menu. 103 tests, selfcheck exit 0.
  - [ ] Task 11 (owner steps), see NEXT ACTION.
- NEXT ACTION (owner, on the desktop, nothing else open):
  1. `tools/perf.sh` (about 3 min, the window closes itself). A session then writes the "Unit drawing" decision in
     `docs/decisions.md` (Task 2 step 5). If it is not B, `view/unit_renderer.gd` internals are redone (A or C).
  2. Play: `godot --path .` (pick a preset; Esc / Start shows all controls). Report controls, camera, readability,
     anything broken, and the FPS in the top line at the peak of `last_stand`.
  Then a session does Task 11 steps 3-5 (delete the 2D prototype and `spikes/`, update docs, merge) after a final
  whole-branch review. Never tested: real gamepad, Steam Deck, edge-pan, Q/E turn direction, real frame rate.
- Models: `blender -b -P tools/blender/units.py -- [--only key1,key2] [--samples N] [--no-render]` builds all ten
  unit models into `assets/models/<key>.glb`, previews into `build/preview/`. Look at one: `tools/view_model.sh <key>`.
  Models face +Z in Godot. Static poses. Grim low-poly, not finished grimdark.
- The 2D prototype (`main.gd`, `unit.gd`, `data.gd`) still runs and is the reference for phase 0; it is deleted at the end of phase 0.

## Model fixes noted by the owner (do in the art phase, not before)
- [ ] Archer: quiver is in the wrong place (on the hip). It should be on his back. Noted 2026-11-13, owner said not to fix now.
      Where: `tools/blender/units.py`, the archer builder and the shared `quiver` part. Check the Hunter's quiver at the same time.
