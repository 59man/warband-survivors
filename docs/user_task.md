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

### 29. Your note 2026-11-27: scroll the map with the mouse wheel

Your words: "maps should be scrollable through mouse, you should be able to scroll up and down through mouse".

Now the wheel zooms the war map about the pointer (generated maps only; the fixed map does not move at all), and a drag
on empty map pans it. Planned fix, built after phase 7 Task 4 (no answer means "go on"):
- the wheel scrolls the map up and down, Shift + wheel left and right, Ctrl + wheel zooms about the pointer;
- the fixed map scrolls too when it is bigger than the frame.

- [ ] Tell me if the wheel should keep zooming instead (and scroll some other way), or if you meant another screen.

**Your comments:**

### 28. Phase 7 plan: Roster (being built, your veto)

You asked to give feedback on phases 6 and 7 together, so phase 7 is being built now without stopping:
`docs/plans/phase-7-roster.md`. Read the "Rulings" list when you have time; no answer means "go on". The ones that are my
guesses:

1. **Factions:** the Humans and the Dead get full rosters now. The Beasts (**The Briarhorn Kin**) and the Cult (**The
   Sallow Covenant**) get four troops each and fight in quick battles only; they join the campaign in phase 8 with a hero
   and buildings. Rename them if you like.
2. **Humans:** Recruit becomes Spearman or Swordsman (then Halberdier); Hunter becomes Archer or Crossbowman (then
   Longbowman, 90 m); Squire becomes Rider or Outrider (then Knight). Each promotion asks which.
3. **Dead:** Ghoul -> Ossuary Guard, Hexer -> Gravebow, Charger -> Barrow Rider. The Charger and the Hexer stay the Dead's.
4. **Mages:** the Humans heal (Lamp Sister) and steady (Lantern Chaplain: +1 armour, half morale loss); the Dead burn an
   area (Corpse-Candle) and curse the strongest foe, your Captain first (Rot Cantor); the Beasts drum their charge; the
   Cult burns an area that also hits its own men and blinds shooters. Spells ignore armour and class counters; cavalry
   hunts mages; loose formation and forest blunt area spells. Hired in a new **Sanctum**, 2 at a time, costly.
5. **Siege:** the Humans' **Ram** (one ram breaks a gate in about 3 minutes, an army with one assaults at once) and, later
   in the phase, the **Mangonel** that breaks towers; the Dead's **Gravediggers** batter gates and build ladders three
   times faster. Built in a new **Siege workshop**. Walls themselves stay unbreakable for now.
6. **Groups:** 1 Infantry, 2 Ranged, 3 Cavalry, 4 All (as now), 5 Mages, 6 Siege; a **Split** plate splits a selected
   group by subclass into 7, 8, 9. Eight groups at most, as in Bannerlord.
7. **Tiers:** tier 3 needs barracks level 3 (so keep level 3).
8. **Quick battle builder:** pick both factions and spend a gold budget on troops, walls, towers and ladders.

Write under **Your comments:** what to change.

**Your comments:**


---

### 27. Play phase 6 Part 1 (your task 25 notes)

Run `tools/play.sh` on `main` (it imports first). What changed, one line each, then what to try:

1. **Map clicks:** left click a banner selects an army, left click a place marches there, right click deselects. Into your
   own city: Shift + left click (a plain click would be the first half of the double click that opens the city).
   Is Shift + click fine, or do you want something else?
2. **Ranges:** hold Space with archers selected: the edge of their reach shows as a tinted band with a ring.
3. **Unit stats:** hold Space: the Captain's card and one troop card (the type under the pointer, else the selected type
   with most men), with symbols and "+N dmg vs cavalry" style bonus rows.
4. **Formation keys before the battle:** F5 to F10 work while placing the army; with nothing selected they shape the
   whole army.
5. **Shorter battles, routs spread:** when a unit routs, allies within 8 m lose morale (never below 15 % of full; the
   Dead never run). An even mirror now takes about 90 to 145 s (seeds 1-3; 10-seed mean 134 s), was about 190 s.
   You asked for 20 to 40 % shorter: tell me if it is now too short or too long.
6. **Charge uses the ladders:** in a siege, Charge sends columns of up to 8 men to each ladder, the rest waits in a file
   at the foot; the rest of the infantry goes to the gate.

Measured, open for you: with 2 ladders a 1.5 x attacker takes the walls in all 5 test battles (it did before this phase
too); without ladders the walls hold 5/5. Auto-resolve's loss guess is still off by about 0.17 to 0.22 (target 0.15),
worst in sieges. The bot campaign on seed 2 no longer wins by turn 63; it ends at turn 81 with no winner. Numbers:
`docs/decisions.md` "Battle pace 2 (phase 6, 2026-11-23)".

Meanwhile I build Part 2 (Map depth). Write under **Your comments:** what feels wrong.

**Your comments:**
**Your comment (in the session, 2026-11-24):** "i will give feedback after next phase together so after this phase do one
more and then i will properly test with full feedback".

**Where it went:** after phase 6 (Map depth) is merged, Claude writes and builds phase 7 (Roster) without an approval
stop, its rulings open to your veto as usual; then one play task covers phases 6 and 7 together. This task stays open
until then.

**Status 2026-11-26:** phase 6 Part 2 (Map depth) is built and merged into `main`: a new generated map every campaign (pick
the size and the number of factions), rival factions with their own names and colours, unclaimed cities, computer factions
that expand, defend and fight each other, strength dots and red arrows for armies marching on you. Phase 7 (Roster) is
next; your play task for phases 6 and 7 comes when it is done. One thing already to look at then: in the scripted test
campaigns the computer now wins often (on the old fixed map it takes a passive bot's home by turn 7).


---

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
