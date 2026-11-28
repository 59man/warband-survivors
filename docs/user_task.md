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

## 29. Play phases 6 and 7 together (full feedback)

- [ ] Played

Run `tools/play.sh` on `main` (it imports first). Phase 6 and phase 7 are both merged. Play as much as you like, then write
what feels wrong, too strong, too weak or confusing.

**Phase 6 (Map depth), try:**
1. New campaign: a generated map (small, medium or large, 2 to 6 factions), rivals with their own names and colours,
   grey unclaimed cities to take.
2. Computer factions expand, defend, fight each other and gather in a muster city.
3. Strength dots under each banner; a red arrow and the "Marching on you" panel when an army comes for one of your cities.

**Phase 7 (Roster), try:**
4. Promotion with a choice (Recruit to Spearman or Swordsman, then Halberdier; Hunter to Archer or Crossbowman, then
   Longbowman; Squire to Rider or Outrider, then Knight). Tier 3 needs barracks level 3.
5. Mages from the Sanctum (Lamp Sister heals, Lantern Chaplain steadies; the Dead burn and curse) and siege troops from
   the Workshop (Ram, Mangonel; the Dead's Gravedigger).
6. Groups 5 Mages and 6 Siege, and the Split plate (splits a group by type into 7, 8, 9). Hold Space for the stat cards.
7. **Mangonel:** it breaks the towers first, then the wall section nearest it (a **breach**: a gap both sides walk
   through, men on it drop and lose a quarter of their health, a ladder on it falls), then the gate.
8. **Quick battle -> Build armies:** spend gold on two armies of any factions, including the **Beasts** (centaurs,
   war-hounds, the Horned Colossus, the Horn-Caller) and the **Cult** (zealots, slingers, five kinds of priest, among them Fiend-Callers
   who call Ash Fiends, a Horror-Binder). Those two are quick battle only until phase 8.

**Questions (no answer = keep as is):**
- a) Measured: two Humans armies of 20000 gold against the same Dead army. Shield and shot (swordsmen, crossbowmen,
  sisters, a chaplain) won 5 of 6; Horse and bow (knights, outriders, longbowmen, spearmen) lost 6 of 6, almost wiped out.
  They play very differently, as wanted. Are the elite riders and longbowmen too expensive for what they do?
- b) An army with mangonels but no ladders and no ram cannot assault on the map (in battle it could breach the wall).
  Should a mangonel let an army assault at once, like a ram?
- c) Mangonels in a wide line each aim at the section nearest themselves, so several mangonels may break different
  sections. Clicking a target for them comes in phase E. Fine until then?

Open, not changed: the computer often wins the scripted test campaigns; balance is judged by your playing.

**Your comments:**


