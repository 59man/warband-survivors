# Your tasks (owner)

Things only you can do: play, listen, decide. Claude keeps this list up to date and never ticks a box here.
When you finish a task, tick it (`- [x]`) and write under **Your comments:** what you found. Claude reads this file
at the start of every session, acts on your comments, and moves finished tasks to `docs/user_task_finished.md`.

All commands run from the project folder:

```bash
cd ~/Desktop/SCRIPTS_coding/game_create
```

---

## Now

### 26. Phase 6 plan: your notes, then Map depth (being built)

Your task 25 notes and the next roadmap phase (Map depth: a new generated map every campaign, computer factions that
expand, defend and attack, attacks you can see coming) are one plan: `docs/plans/phase-6-notes-and-map.md`. I am building
it now without stopping, your notes first (Part 1); you get a play task when Part 1 is merged.

Read the "Rulings" list when you have time. The ones that are my guesses: battles 130-150 s for even armies (your 20-40 %
shorter) and routs that spread to nearby allies; the stat panel's contents; ladder columns waiting in a file; map sizes
8 / 12 / 20 cities; on medium and large maps a second, rival faction of the computer's kind (only the Humans and the Dead
have full rosters, so there is no third kind yet); computer income growing 3 % a turn from turn 15 (capped at x2); red
arrows for a foe army marching on your land. Write under **Your comments:** what to change; no answer means "go on".

**Your comments:**
**Your comment (in the session, 2026-11-22):** "there should be option to choose the size of the map and how many
factions are there; also there could be additional things like Dota or LoL has where on some tiles there would be
neutral army and if you defeated them you could get better gear for heroes; this part probably should be done when the
heroes will be created".

**Where it went:** map size was already in the plan; the number of factions is now a setting too (Ruling 9: small 2-3,
medium 2-4, large 2-6, extra factions are rivals with their own names and colours). Neutral camps with hero gear are
noted for phase 9 (Hero armies) in `docs/plan.md` and in the plan's "Later" note.

**Your comment (in the session, 2026-11-22):** "also the next phase we will create roster for all factions and there
should be other classes which will be siege and mages; mages could have subclasses like healer which would heal units and
then support which would boost stats of units, then the normal damage mage which could be different in that some are
creating aoe attacks or individual attacks with debuffs, also dependable on factions".

**Where it went:** `docs/plan.md` phase 7 (Roster, the phase after this one) now covers rosters for all factions and the
two new classes, siege and mages (healer, support, area and single-target damage with debuffs, per faction);
`docs/design.md` 10.4 says the same. The details (what beats what, numbers) get decided with you when phase 7 is planned.
