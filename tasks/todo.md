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

## Handoff 2026-11-13
- Design APPROVED by the owner: `docs/design.md` (city-building campaign on a turn map, sieges, playable factions).
- Roadmap of 12 phases: `docs/plan.md`. Task-level plan for phase 0: `docs/plans/phase-0-foundations.md`.
  Both APPROVED by the owner 2026-11-13, including the commits in the plan (branch `phase-0`, one commit per task).
  How to run it, his choice: subagent per task (superpowers:subagent-driven-development), main session Opus high.
  Nothing of phase 0 is built yet. NEXT ACTION: phase 0, Task 1.
- Start of next session: read `CLAUDE.md`, `docs/plan.md` status table, then the phase 0 plan.
- Models: `blender -b -P tools/blender/units.py -- [--only key1,key2] [--samples N] [--no-render]` builds all ten
  unit models into `assets/models/<key>.glb`, previews into `build/preview/`. Look at one: `tools/view_model.sh <key>`.
  Models face +Z in Godot. Static poses. Grim low-poly, not finished grimdark.
- The 2D prototype (`main.gd`, `unit.gd`, `data.gd`) still runs and is the reference for phase 0; it is deleted at the end of phase 0.
- Everything since commit `1` is uncommitted. Phase 0 Task 1 starts by committing it as the baseline.

## Model fixes noted by the owner (do in the art phase, not before)
- [ ] Archer: quiver is in the wrong place (on the hip). It should be on his back. Noted 2026-11-13, owner said not to fix now.
      Where: `tools/blender/units.py`, the archer builder and the shared `quiver` part. Check the Hunter's quiver at the same time.
