# Warband Survivors - todo

Commands, files and rules: `CLAUDE.md`. Where each document is: `docs/README.md`. The handoffs of phases 0 to 10 are in git
(`git show 08fc173:tasks/todo.md`).

## Handoff (updated after every task; owner says just "continue" in a new session)

- **STOPPED by him on 2026-12-24, 17:02 ("continue in the next session").** No agent and no job runs. Nothing of the round is merged to `main` yet, only plans, notes and reference pictures. All unfinished work is
  committed on its own branch. Order and ticks: `docs/plans/notes-round.md`; what each note asks: `docs/notes.md`. No waiting for him on drafts; one push to GitHub when all is done, not before. Only Claude agents in this round.

| Branch (worktree in `.claude/worktrees/`) | Holds | State |
|---|---|---|
| `town-screen` (`menu`) `96c4a08` | the round so far: towns, asset check, menu pictures, first lessons, animation page | good; everything is merged into it |
| `notes-tutorial` (`tutorial`) `a30ed3f` | note 21 complete: box beside the panels, camera left alone, "Try again" after a loss | ready to merge; tests of the agent passed (tutorial 9, battle_scene 105, campaign_flow 19), its last pictures not looked at by the main session |
| `notes-mapcheck` (`models`) `c637d55` | note 61, first part: double roads gone, armies take the cheapest way, `tests/map_check.gd` | ready to merge; 21 map and campaign test files passed before the last formatting, after it only `map_check` (0 faults on 120 maps) |
| `notes-siege` (`siege`) `4b6193d` | 12c, F, 27, O | balance not right yet, see below |
| `notes-endings` (`endings`) `77c21db` | note 31: eight pictures done (`5f14c22`), end screen, banner and cheer begun | half way, scripts parse, nothing tested; open: hook the screen into the end of a campaign, the 3 s ending on the battlefield, two music tracks, tests, pictures of the screens |

- **2026-12-25, only docs and skills changed:** note 70 (the battle map and the campaign map look alike, more detail) is queued for after the merge of this round, step 1 first with before and after pictures. Three skills for it and later work are in `.claude/skills/` (`godot-3d-essentials`, `godot-shaders`, `game-feel`; limits in `docs/tools.md`). Notes 71 to 74 (two new factions, more varied land, dead bodies stay) are written with his answers; order after this round: 72, then 73 with 68 and 70, then 74, then 75 (a test of baked skeletons for animals), then 71, each with a short design first. Our own skill `unit-animation` holds the rules for motion. The next steps below are unchanged.
- **Next steps, in this order:** (1) merge `notes-tutorial` and `notes-mapcheck` into `town-screen`, `--import`, their tests; (2) go on with `endings` and `siege` (new agents: the old ones are gone; the rules for a brief are in
  `build/handoff/brief.md`, not in git); (3) rest of note 61: the skill `map-check` with the list of his corrections, and the battle map part; (4) notes 62, 63, 64, 67; (5) 66 after `siege`; (6) 29 after the siege balance;
  (7) 65, 68 and 69 need his answers first; (8) one full self-check, merge to `main`, one push, finished worktrees and built notes deleted.
- **Questions waiting for him:** 65, what "charge attack bonus damage" means: show the real number (recommended), make it stronger, or show it in the battle. 68, slopes: only the look, or the rules too (recommended: both, the look
  first). 69: he chooses from a list of new units that is still to be written.
- **Siege balance, where it stands:** `GATE_HP_SCALE` 2.75, `LADDER_PUSH_WORK` 13 (committed). Since the computer attacks several sides (`fronts`), old measurements do not count. With 4 ladders there is a sharp edge: at 13
  no besieger stays on the wall in the first 2 minutes, at 15 and more they pour over; at 14 the defender lost 5 of 5 (target: wins 3 of 5), and with 2 ladders 4 of 4. A number on such an edge is a poor rule: look for a softer one. Not measured with 13 to the end:
  `build/siege_measure.sh` in the worktree runs the whole queue (slow, 4 at once). Then the stored hashes in `tests/test_classes.gd` and `tests/test_morale.gd`, and the calculated sieges (O).
- **Not run since notes 35 to 39:** the full self-check. The balance of a campaign was not measured after the better ways of note 61.
- With the merge to `main`: `CLAUDE.md` still names `buildings.py` (deleted) and `menu.py -- street` (now `-- <humans|dead|beasts|cult>`). `docs/tools.md` says how to go on when Blender crashes on the graphics card.
- **Worktrees to remove at the end:** `menupics` (merged), `measure` (frozen copy for the old siege measurements, no longer needed), then the others once merged. His `image.png` in the project folder is saved as
  `docs/refs/2026-12-24_ranks_stand_idle_in_melee.jpg`; the file itself is his.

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
