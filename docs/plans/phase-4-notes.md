# Phase 4 notes: what differs from the plan, per task

## Task 0: baseline

Numbers in the ledger (`.superpowers/sdd/phase-4-notes-and-city/`): field `step_avg` 10.25 ms at size 1.99; siege with
ladders 0 and 2 the same as phase C; scripted campaign seeds 1 to 3 end at turn 81 with no winner.

## Task 1: map clicks and the build confirm

- Left click on a place or pin never marches: `MapScreen._node_input` swallows the button's own press (so `pressed`
  and `_activate` only come from A / Enter) and selects the army on that place or clears the selection. A left click
  on empty map (`MapScreen._gui_input`) clears it. Right click marches (it did before); new guards: no march while a
  pin still glides (`_glide`), and the pointer over a place moves the cursor there while an army is selected, so the
  path shows.
- `ui/confirm_dialog.gd` (`ConfirmDialog`) is the one dialog; `MapScreen.ask` delegates to it (`confirm_open`,
  `_yes`, `_no` are kept for the scene and tests). The town asks "Build <name> level <n>?" with "<cost> gold,
  <turns>." and Build / Cancel (Cancel focused, Esc closes the dialog before the town).
- A building that cannot be started still says why under the effect text and opens no dialog.
