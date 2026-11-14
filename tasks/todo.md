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
- **NEXT ACTION:** if `docs/plans/phase-1-thin-slice.md` is missing or unfinished, write it (superpowers:writing-plans);
  Owner pre-approved the finished plan 2026-11-14 ("when finished approved and continue"): no extra approval
  stop; run it with superpowers:subagent-driven-development on a branch `phase-1`, OWNER STEPs still stop the work.
  First task is battle size (below); the command UI is in it too.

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
