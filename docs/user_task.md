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

## 30. Play regiments (phase E)

- [ ] Played

Run `tools/play.sh` on `main` (it imports first). Field a battle and try: select regiments by their cards or on the field,
right-drag a line, right-click a foe regiment to attack, send riders round a flank and into a rear, charge from a distance
and from close, and watch a line break. In a campaign: recruit whole regiments, let a mauled one refill in a town, merge
two, move regiments between garrison and army by clicking their cards. Write what feels wrong, too strong, too weak or
confusing.

Things measured that you should judge by playing (Claude, 2026-12-06):
- More regiments win: with the same men, an army in 3 regiments beats one in 2 almost every time (two regiments take one,
  the spare hits its flank or rear). You accepted this as manoeuvre (keep reserves); say if it feels wrong in play.
- The phase 7 exit armies changed: "Shield and shot" now loses to the 20000-gold Dead army on plain and in forest, routing
  with about three quarters of its men alive (before phase E it won 2 of 3 and 3 of 3).
- The two summon spells (Call fiends, Bind horror) are too strong in the mage balance check (5 of 5); the cause is being
  looked into.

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
a - yeah they should have beetter stats the elites
b - yes uts an siege uniuts so yes
c yes
![alt text](image.png)
the ui if vicroty should cahnges again use icina table liie format instead of texts
horned colososus should be also an siege unit whihc can faster - have big oinus againt gate destroying
![alt text](image-1.png)
this menu shoudl show how much active healtmake it an healthi bar with currnect health as number inside the bar
![alt text](image-2.png)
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
![alt text](image-3.png)
![](image-4.png)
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