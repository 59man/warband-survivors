# Warband Survivors - todo

Commands, files and rules: `CLAUDE.md`. Where each document is: `docs/README.md`. The handoffs of phases 0 to 10 are in git
(`git show 08fc173:tasks/todo.md`).

## Handoff (updated after every task; owner says just "continue" in a new session)

- **2026-12-26: the Sun-Forged Crown (note 72) is finished and on `main`** together with the sieges (12c, F), 66, 80 and 81; his yes for the push to GitHub was for exactly this. Numbers: `docs/decisions.md`; what each open note asks: `docs/notes.md`;
  order and ticks: `docs/plans/notes-round.md`.
- **Next, in this order:** 82 (unit models in folders by faction) and 79 (Rock Thrower's spikes), both small; then 73 with 68 and 70 (more varied land, hills as part of the land, both maps alike): a short design first; then 74, 75, 71.
  Between them when they fit: 27 and O (sieges: gate time, calculated sieges), 29 (prices: `tests/price_check.gd` is built, the table for him is not), 69 (a list of new units for him to choose from), 76 (a layout picture for him first). 78 only when he says so.
- **Rules of the round:** only Claude agents; new notes from the chat are written down, not built; every further push to GitHub needs his yes; one full self-check on the merged branch.
- **The desktop crashed at 01:43 on 2026-12-26** because the music tool filled the graphics card (no restart of the computer). Such jobs run through `tools/gpu_guard.sh` now (`docs/tools.md`).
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
