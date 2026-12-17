## 36. Approve the UI overhaul design (2026-12-17)

Read `docs/plans/phase-9-ui-design.md` (two pages; pictures in `docs/mockups/ui_overhaul_2026-12-17/`). Items marked
(proposal) are Claude's calls: say which to change. Once you approve it, the plan is written and the build starts.

- [x] Approved

**Your comments:**
"ok approved continue" (chat, 2026-12-17). All (proposal) items stand. Went to: the plan `docs/plans/phase-9-ui.md`.

## 29. Play phases 6 and 7 together (full feedback) — done 2026-12-06 (phase E merged)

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
a - yeah they should have beetter stats the elites
b - yes uts an siege uniuts so yes
c yes
![alt text](../screenshots/owner/2026-11-29_task29_victory_panel.png)
the ui if vicroty should cahnges again use icina table liie format instead of texts
horned colososus should be also an siege unit whihc can faster - have big oinus againt gate destroying
![alt text](../screenshots/owner/2026-11-29_task29_health_menu.png)
this menu shoudl show how much active healtmake it an healthi bar with currnect health as number inside the bar
![alt text](../screenshots/owner/2026-11-29_task29_unit_icons.png)
every unit must have distinct unique icon icon should be simmillar for the units whhci are then being upgraded so user player recognize only formm looking at the icons
icnos hsould also be able to tell what this iunt is and what it does

**Where it went (Claude, 2026-11-29):** all of it is now in phase E (`docs/plans/phase-e-regiments.md`, Amendment 1).
- a) Elites get better stats, not a lower price (Task 11): target, Horse and bow wins at least 2 of 6 in the 20000-gold
  test, and a tier-3 regiment beats the same gold of its own tier-1 line, in every faction.
- b) A Mangonel lets an army assault at once, like a ram (Task 11).
- c) Kept; clicking a target for engines is Task 8.
- Horned Colossus: also a gate breaker; one breaks a level 1 gate in about 90 to 130 s (a ram 150 to 210 s), and an army
  with one may assault at once (Task 11). It still fights men as now.
- Victory panel: unit cards per side (icon, survivors, "-lost") instead of the sentence (Task 9).
- Stat card: Health becomes a bar, the men's current health over full health, the number written inside (Task 9).
- Icons: a new Task 9b gives every troop type its own icon; a promotion line shares one base shape that shows its weapon
  and role (riders get a horse, shield troops a shield), each step adds detail, tier 3 a gold edge. A sheet of all icons
  comes to your phone before they go in.
- Rout (your message in the session): a broken regiment rallies at most once per battle, and only with half its men or
  more and no foe near for 10 s; a second break, or one with under half its men, is shattered and leaves the field (Task 5).

This task stays open for more comments while you play; it moves to the finished list when phase E is merged.




❯ stampede_lord.glb stampede_lord_ss.glb 
![alt text](../screenshots/owner/2026-11-29_task29_note_a.png)
![](../screenshots/owner/2026-11-29_task29_note_b.png)
tey have incorectly done horn on their horse back they are not direclty on their back they are flotting 
als othe wapen of stameped horn has incoretle placed hornos on the weapon instead of this change weapaon to deatilesc big mace or double wielded axe

  (Claude 2026-11-29: taken. Stampede Lord fix in phase E beside Task 10 (`tools/blender/units.py`): the spine spikes sit
  on the horse's back (they float about 0.4 m above it now) and the maul with bone spikes becomes a big flanged iron
  mace; front view and close-up go to your phone before it merges.)
  Owner 2026-11-29: "also zealot.glb have axe backwards so change it". (Claude: taken, same fix branch: the Zealot's
  cleaver edge turns to face the foe, in all three of its looks.)
  Owner 2026-11-29: "outrider.glb outrider has incorrectly placed shield, he has it inside his hand instead of holding it
  normally". (Claude: taken, same fix branch: the shield goes on his forearm like the other shield troops, all three looks.)
  Owner 2026-11-29, on the pictures of all three fixes: "they look better now". (Fixes on branch `e-stampede`, merged with
  Task 10.) 

## 28. Phase 7 plan: Roster (your veto) — done 2026-11-28

You asked to give feedback on phases 6 and 7 together, so phase 7 is being built now without stopping:
`docs/plans/phase-7-roster.md`. Read the "Rulings" list when you have time; no answer means "go on". The ones that are my
guesses:

1. **Factions:** ~~the Beasts and the Cult get four troops each~~ **changed by you 2026-11-27: full rosters for all four
   factions**, each different in its roster: the Beasts (**The Briarhorn Kin**) have no mages and no siege but centaurs,
   war-hounds, a Horned Colossus and a Horn-Caller (you said keep it); the Cult (**The
   Sallow Covenant**) has no cavalry but many priests, among them summoners who call Ash Fiends and a Bound Horror onto
   the field. Both fight in quick battles until phase 8. Their troops: Ruling 1b of the plan. Rename them if you like.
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
9. **New, 2026-11-28:** the Longbowman shoots 90 m and a tower 80 m, so longbowmen can shoot a tower's crew without
   being shot back. Keep it (a reward for tier 3), or give towers 90 m too? No answer means "keep it".

Write under **Your comments:** what to change.

**Your comments:**
no tower should shoot have bigger range than longobanma or at least same so give otewr aslo 90
else is ok

**Where it went (2026-11-28):** towers now reach 90 m, as far as the Longbowman (was 80 m); a test keeps every
shooter at or under a tower's reach. Every other ruling stands as written; Part 2 is built on them.

## 27. Play phase 6 Part 1 (your task 25 notes) — done 2026-11-28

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

this was palyes so also moved into user task finished

**Done:** you played it (your note 2026-11-28). Your play task for phase 7 comes when Part 2 is merged.

