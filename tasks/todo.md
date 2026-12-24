# Warband Survivors - todo

Commands, files and rules: `CLAUDE.md`. Where each document is: `docs/README.md`. The handoffs of phases 0 to 10 are in git
(`git show 08fc173:tasks/todo.md`).

## Handoff (updated after every task; owner says just "continue" in a new session)

- **NOW (2026-12-24, evening):** all open notes are being built on the branch `town-screen` (worktree `.claude/worktrees/menu`), order and ticks in `docs/plans/notes-round.md`. Nothing of it is
  merged to `main` yet, only plans and notes. No waiting for him on drafts; one push to GitHub when all is done, not before.
- **Done on `town-screen`: notes 59 (towns) and 60 (check of every Blender asset).** New town pictures in `docs/refs/`. Blender draws on the graphics card (`hip-runtime-amd`); long runs can crash, see `docs/tools.md`.
- **Also merged into `town-screen`:** the menu pictures and the gate (20, 32) and the two lessons (21; a lesson box that covers a panel's edge is still being corrected on `notes-tutorial`).
- **Agents at work, each in its own worktree:** `siege` (12c, F, 27, O; branch `notes-siege`), `endings` (31; `notes-endings`), `tutorial` (the box). Only Claude agents in this round. Then note 29 (after the siege
  balance), one full self-check, the merge to `main`, one push. `CLAUDE.md` still names `buildings.py` (deleted) and `menu.py -- street` (now `-- <humans|dead|beasts|cult>`): correct it with the merge.
- **Then the siege balance (12c, F, 27, O):** `GATE_HP_SCALE` is 2.75; both main targets are met without ladders. Still to measure in the frozen worktree `.claude/worktrees/measure`: assault with 4 ladders, 1 ram,
  2 Mangonels (`tests/siege_balance.gd -- --gate-scale=2.75`). After that the stored hashes in `tests/test_classes.gd` and `tests/test_morale.gd`, and the calculated sieges. Remove that worktree at the end.
- **Not run since notes 35 to 39:** the full self-check. The code map and decisions are complete up to note 33 (`adf9968` on `town-screen`); 25, F, 27 and O come with the `siege` agent.
- **New from him while he played `main` (2026-12-24), not begun, all in the plan:** 61 (skill `map-check`, wide roads), 62 (Ctrl + A), 63 (portrait brings the camera), 64 (Clear in the quick battle), 65 (charge damage: ask him), 66 (in a melee the whole regiment fights: idle men of a line come up, formations break out when they attack; his picture is in `docs/refs`), 67 (every man's place shown under the right button), 68 (height map and slopes: design first). 62, 63 and 67 after `tutorial` and `endings` are merged, 66 after `siege`: the same files.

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
