# Warband Survivors - todo

Commands, files and rules: `CLAUDE.md`. Where each document is: `docs/README.md`. The handoffs of phases 0 to 10 are in git
(`git show 08fc173:tasks/todo.md`).

## Handoff (updated after every task; owner says just "continue" in a new session)

- **NOW (2026-12-24, afternoon):** two things are merged to main. (1) Owner notes 35 to 39: shooting animations, the Hexers' shot, cavalry orders
  (numbers in `docs/decisions.md`); full self-check exit 0, 1969 tests passed. (2) The cleanup he asked for: old plans, 148 merged worktrees and test output deleted,
  the owner's task lists, mockups and older references too, the rest shortened. Commits after `ac66b45` are not pushed; GitHub needs his OK.
- **NEXT:** the town screen (note 12 in `docs/notes.md`, his answers are at the top of that file): a plan first, with drafts for him to look at.
  Then the other notes. Only the newest handoff stays here; delete the old one when you write a new one.

## Small things still open

- `tests/siege_balance.gd`: `gate_time` misses its target (30 to 120 s), the gate never falls without engines or ladders. Do it with note 27.
- Calculated battles: the losses they predict are further off since heroes count (`docs/decisions.md`, "Heroes and camps"); cause not found.
- From the audit of 2026-12-20, not done: OPT-03 (changes results), OPT-08 (a snapshot for `SideAI`, big rebuild), a click on a foe's banner.
- Seen in November, not checked since: Hexers and other flat shooters can stand in the gate's cells.
- Worktrees with work main does not have were kept: `p8-4t1`, `lf`, `lf-a1`, `p7-t14`, `e-t11s`, `e-bench`, `e-bench-oc`, `e-bench-or`. The owner decides.

## Not judged by anyone yet

Built and tested by Claude, but the owner has not said if it is right. Ask about one when it comes up; he does not work through lists.

- Battle: reserves too strong, fights too short, the 30 % higher bonus, riders getting out of a melee too easily.
- Look: ground and light, sizes of the effects, weather strength, the new shooting animations.
- Sound by ear: the music of the Dead, the Beasts and the Cult, battle noise, rain and thunder, the hex.
- Campaign: the computer under fog, length of sieges, camps, wounds, death and stories of heroes, each faction, Hard.
- Frame rate on his card (`tools/perf_game.sh`), with vsync off too; a real gamepad.
