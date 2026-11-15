# Warband Survivors - todo

Commands, files and rules: `CLAUDE.md`. Design: `docs/design.md`. Roadmap: `docs/plan.md`. Decisions with numbers:
`docs/decisions.md`. The 2D prototype's history (v1 to v3) is in git before the `phase-0` merge.

## Handoff (updated after every task; owner says just "continue" in a new session)
- Design and 12-phase roadmap APPROVED by the owner 2026-11-13 (`docs/design.md`, `docs/plan.md`).
- How work runs, owner's choice: subagent per task (superpowers:subagent-driven-development) with model-router tiers;
  main session plans, briefs, checks evidence. Owner said 2026-11-13: work on without asking until the session limit;
  only owner steps and destructive actions stop the work. A new phase plan is approved by the owner before building.
- **Phase 0 DONE 2026-11-14**, merged to `main`. Plan: `docs/plans/phase-0-foundations.md`. Final whole-branch review
  and its fix wave are in git (battle ends when one side is left, units stand on hills, legacy 2D game and `spikes/`
  deleted, `last_stand` wave gap 6 s so it still loads 340-490 units).
- Owner 2026-11-14: "phase 1 plan approved, continue" (approved the phase 1 scope in `docs/plan.md`; the detailed
  task plan is being written to `docs/plans/phase-1-thin-slice.md`).
- Phase 1 plan written (`docs/plans/phase-1-thin-slice.md`, routing table in "Task order and routing"). Task 10
  (names, screens) DONE: owner's picks in `docs/decisions.md` "Names and screens (phase 1)".
- **Task 1 DONE 2026-11-15** (`b379ceb`, selfcheck exit 0, 115 tests). Headless profile, `field` seed 1:
  size 1 step_avg 6.0 ms, size 2 14.3, size 3 24.6 (step_max 141); `think` is about 80 %. Task 2 trigger met.
  Note for Task 3: `field` battles end after 9 to 15 s, so `--measure` records only about 6 to 12 s.
- **NEXT ACTION:** Task 2 (tier-deep, main tree) and Task 11 (tier-deep, git worktree, merge into `phase-1` after)
  running. Then: Task 3 owner measurement (`tools/perf_game.sh`), Tasks 5 and 7.

## Open, owner-requested (2026-11-14, after the phase 0 playtest)
- [ ] Battle size: 500 to 3000 units per battle on the desktop at 60 fps, fallback about 1000. Battle size setting
      (one multiplier in the game data), measure `last_stand` at about 1000 / 2000 / 3000 with vsync off; approach C
      (`MultiMesh`) and lighter distant units if B falls short. Phase 1, first task.
- [ ] Command UI: in command mode select specific troops with the mouse (click, shift-click, drag a box) and order
      them, Total War style, beside the four group keys; gamepad way included. Phase 1.
- [ ] Graphics settings menu (resolution, window mode, vsync and frame cap, quality, render scale, presets). Phase 10.
- [ ] Steam Deck test: LAST, phase 11, after version one is complete (owner decision). Never earlier.

## Owner playtest of phase 0 (2026-11-14)
- Nothing broken. WASD and the camera in captain (follow) mode are fine. FPS 60 at the `last_stand` peak (vsync cap).
- Map and unit detail come later (art phase, plan phase 10), as planned.
- Not tested by anyone: real gamepad, Steam Deck, edge-pan, Q/E turn direction, frame rate with vsync off.

## Model fixes noted by the owner (do in the art phase, not before)
- [ ] Archer: quiver is in the wrong place (on the hip). It should be on his back. Noted 2026-11-13, owner said not to fix now.
      Where: `tools/blender/units.py`, the archer builder and the shared `quiver` part. Check the Hunter's quiver at the same time.
