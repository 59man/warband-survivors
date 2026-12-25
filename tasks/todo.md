# Warband Survivors - todo

Commands, files and rules: `CLAUDE.md`. Where each document is: `docs/README.md`. The handoffs of phases 0 to 10 are in git
(`git show 08fc173:tasks/todo.md`).

## Handoff (updated after every task; owner says just "continue" in a new session)

- **2026-12-25: the notes round without the sieges goes to `main` and to GitHub** (his yes of today, after the full self-check). In it: towns, menu pictures, lessons, better campaign maps and the skill `map-check`, selecting troops,
  the Captain's click, charges, every man's place on the right button, end scenes, skulls, music tools. Order and ticks: `docs/plans/notes-round.md`; what each open note asks: `docs/notes.md`.
- **Next, in this order:** (1) sieges on `notes-siege` (worktree `siege`; 12c, F, 27, O; an agent works on it); (2) 66, idle men in a fight; (3) 29, prices; (4) 69, new units, chosen by him; (5) 72, the conquistadors
  "The Sun-Forged Crown": a short design first, which he approves; then 73 with 68 and 70, 74, 75, 71. 76 needs a layout picture for him first. 78 (remaking the music) only when he says so.
- **Rules of the round:** only Claude agents; new notes from the chat are written down, not built; every push to GitHub needs his yes; one full self-check on the merged branch.
- **The ladder, gate and engine rules of F and 27 are NOT on `main`** (commit `52e7ff3` taken out on 2026-12-25: with four ladders 599 men lost to 41, `test_ladders_cost_no_siege`). They live on `notes-siege`. A plain merge
  of `main` into that branch would take them out there too: after it, first revert the commit "revert: the unfinished ladder and gate rules" on `notes-siege`, then go on.
- **Siege balance, where it stands:** `GATE_HP_SCALE` 2.75, `LADDER_PUSH_WORK` 13 (committed). Since the computer attacks several sides (`fronts`), old measurements do not count. With 4 ladders there is a sharp edge: at 13
  no besieger stays on the wall in the first 2 minutes, at 15 and more they pour over. A number on such an edge is a poor rule: the agent looks for a softer one. Then the stored hashes in `tests/test_classes.gd` and
  `tests/test_morale.gd`, and the calculated sieges (O).
- **Note 66, first measurement** (armies of 300 to 360 a side, 150 s, share of the foot in regiments that fight): Cult against Cult 8 % without a foe, Cult against Dead 30 %, Humans against Dead 25 %; most of them have a foe within
  6 to 10 m, just past `MELEE_ENGAGE_R` 6. In the worst regiment only 10 % fight.
- **Not measured again:** the balance of a campaign since the better ways and battlefields of note 61.
- `docs/tools.md` says how to go on when Blender crashes on the graphics card. `image.png` in the project folder is the owner's (saved as `docs/refs/2026-12-24_ranks_stand_idle_in_melee.jpg`): leave it.

## Small things still open

- `tests/siege_balance.gd`: `gate_time` misses its target (30 to 120 s), the gate never falls without engines or ladders. Do it with note 27.
- Calculated battles: the losses they predict are further off since heroes count (`docs/decisions.md`, "Heroes and camps"); cause not found.
- From the audit of 2026-12-20, not done: OPT-03 (changes results), OPT-08 (a snapshot for `SideAI`, big rebuild), a click on a foe's banner.
- Seen in November, not checked since: Hexers and other flat shooters can stand in the gate's cells.

## Not judged by anyone yet

Built and tested by Claude, but the owner has not said if it is right. Ask about one when it comes up; he does not work through lists.

- Battle: reserves too strong, fights too short, the 30 % higher bonus, riders getting out of a melee too easily.
- Look: ground and light, sizes of the effects, weather strength, the new shooting animations.
- Sound by ear: the music of the Dead, the Beasts and the Cult, battle noise, rain and thunder, the hex.
- Campaign: the computer under fog, length of sieges, camps, wounds, death and stories of heroes, each faction, Hard.
- Frame rate on his card (`tools/perf_game.sh`), with vsync off too; a real gamepad.
