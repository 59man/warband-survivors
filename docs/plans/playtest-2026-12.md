# Playtest, December 2026: three testers, one list

Three agents played the real game with a mouse on a hidden screen on 2026-12-22 (build `a933834`): the campaign (Humans,
small map, 8 turns), battles and sieges, and a newcomer who read nothing beforehand. They wrote 70 notes; the same
trouble is one line here. C, B and N say who met it. Their own words and pictures: `build/playtest/2026-12-22/` in the
main checkout (not in git). The usage limit stopped the campaign and battle testers early: not played yet are the later
campaign turns, the Beasts, the river crossing, the Beasts and the Cult in battle, and mages.

## Clear faults: fixed without asking

Most harmful first.

- [x] 1. A selected regiment that breaks stops the flags, cards and selection, with a script error on every tick (B, N)
- [x] 2. The deploy tip covers the Start box's text (C, B, N)
- [x] 3. Marching infantry seem to lie on the ground (B). Not the animation: the camera looked down 55 degrees through a wide
  lens even close up. It now comes down to 30 degrees and narrows as one zooms in; the far view is unchanged
- [x] 4. Tips open over a question and hide its buttons, and come after the step they explain (C, N)
- [x] 5. The movement range on the campaign map sinks into the ground: saw-tooth triangles (C)
- [x] 6. The selected army on the map is a white glowing blob; its number is wider than its plate (C, N)
- [x] 7. Gold vanishes: refilling regiments costs gold, no word says so, and the bar shows +90 without the upkeep (C, N)
- [x] 8. Unclaimed troops wear the player's blue, on the cards and in the melee (C, N)
- [x] 9. A click on the list of battles puts the camera inside the banner pole (C)
- [x] 10. Archers sent at a wall or gate stand still for a minute with a red line (B)
  *Checked: no fault in the rules. The archers shot the wall's archers from where they stood (60 m, reach 75 m): in the same
  battle 2400 arrows and 18 kills in 75 s. What misled is the red line, which runs to the regiment they were sent at.*
- [x] 11. Foot sent up a ladder is split: a part hacks at the gate by hand (B)
- [x] 12. One town, three numbers: "~100", "about 100" and 60 (C, N)
- [x] 13. Help and the pause menu change their height per page, so the next tab moves away from the mouse (C, B, N)
- [x] 14. The assault panel cuts off its buttons at the lower edge (C, N)
- [x] 15. A finished building and the plunder of a town pass without a word (C, N)
- [x] 16. The formation buttons have no tooltip during deployment (N)
- [x] 17. The card marks have no words: "fighting, losing", "fleeing", "shooting" belong in the tooltip (B, N)
- [x] 18. The Captain's death is one small word in the top bar (N)
- [x] 19. The upkeep paragraph in Help is a list of brackets nobody can read (C)
- [x] 20. The town screen leaves a black strip on the right at 1600x900 (C, N)
- [x] 21. Small ones: "1 turns"; "RB at the crosshair" in the help; group numbers lost on the cream cards (C, B, N)

## Bigger or a matter of taste: the owner's choice

The recommendation comes first in each line.

- [x] A. **Something to do on turns 1 to 3.** The cheapest regiment costs 1200, the treasury holds 400 and earns 90 a turn, so
  the first hire comes on about turn 9. Recommended: hire part of a regiment (10 men at a time). (C, N)
  *Built 2026-12-23 (standing approval): a click hires as many tens of men as the gold pays for, 20 levies for 400 on turn 1.*
- [x] B. **An opening panel** with the goal, the rivals and the nearest unclaimed town, that town visible through the fog. (C, N)
  Built 2026-12-23 as the first turn report.
- [x] C. **A way back from an assault**: "Withdraw" and "Lay siege" beside Fight and Auto-resolve. (C)
  *Built 2026-12-23 (standing approval): a Withdraw button on the panel of your own attack. "Lay siege" there is
  not built: a walled town is besieged before the panel opens, an unwalled one is stormed at once.*
- [x] D. **A turn report**: built, refilled, lost, seen, plundered; a click goes there. (C, N) Built 2026-12-23.
- [x] E. **Expected losses before a battle** instead of "51 % of the strength is yours". (C, N) Built 2026-12-23.
- [ ] F. **More than one man on a ladder**, and more ladders for a big army: 250 men wait under the wall. (B)
  Measured 2026-12-23, NOT built: town siege, 1.5 times the defenders, two ladders, 4 battles each. Defender wins 2 of 4 with two men on
  a ladder (today), 0 of 4 with three, 0 of 4 with four (target at least 3 of 5). With four ladders he loses 4 of 4 already today. So
  either change needs stronger defenders with it (dearer ladders, or ladders pushed off the wall): the owner's choice.
- [x] G. **Pointers and a light for ladders, gate and stairs**, as foes already have. (B) Built 2026-12-23.
- [x] H. **Start battles in command mode**; today Start switches to the Captain. (B) Built 2026-12-23.
- [x] I. **One result screen** with plunder, income and experience, not two; on a defeat, who fled and who died. (C, N) Built 2026-12-23
  (income stays in the top bar).
- [x] J. **Names under the unit cards** when hiring and in quick battle, and "Levy" instead of "Recruit". (C, N) Built 2026-12-23.
- [x] K. **Lighter walls on the shaded side** in a siege: men at the gate vanish in black. (B) Built 2026-12-23.
- [x] L. **Wall defenders in one rank at the outer parapet**, a second behind it; now half of them face the town. (B) Built 2026-12-23.
- [x] M. "Auto" under the Captain sounds like "play for me"; better "Fights by himself". (N) Built 2026-12-23.
- [x] N. "Your first turns" as page 1 of Help, with pictures. (N) Built 2026-12-23.
- [ ] O. **Auto-resolve: a narrow defeat costs the winner more than you.** Round 2: 230 against 240, calculated: "DEFEAT", 58 of
  yours lost and 218 of theirs. The winner's losses match fought battles; the loser keeps 75 % since your choice of
  2026-12-20 (fewer chases), in a fought battle far less. Recommended: the loser keeps 50 %, and the result says where the
  army fled to.

## What worked

Save and load, also from the question before a battle; the ribbon's "Attack Saint Vey's Hold, 230 against 60"; the march
preview; the pointers; the tiles of the pause menu; the town's drawings with price and turns; auto-resolve's losses.

## Round 2

2026-12-23, on `main` at `fd227c2`: the campaign tester played the Humans to turn 19 and the Beasts, the battle tester a crossing,
a siege, the roster battle and quick battles as Beasts and Cult. The round 1 fixes they looked at hold, except four, which are in
the list below (range shading, moves bar, rounded numbers in the battle list, the ladder order's lines).

Fixed on `playtest-fixes`, high ones first:

- [x] New campaign: every row's button stepped the second faction, so Beasts, Cult and a computer-played Humans could not be picked.
- [x] The horde could not build with the mouse (a script error on each click on a building row).
- [x] Both minimaps were mirror images; a click on the campaign's went to the wrong end of the map.
- [x] After a ladder order the red lines still pointed at the gate.
- [x] Mages cast by themselves and nothing said so: card and hiring name the spell and its time.
- [x] The refill took the whole income: a town can hold it back ("Refill: on / off").
- [x] Fog and rain on the campaign map were squares with straight edges; now round banks.
- [x] The hero's card in battle called everyone "Captain" with the Captain's health.
- [x] The river ended in a square cut and glared white.
- [x] A foe's regiment had no name: it shows beside the pointer, with its men.
- [x] Quick battle and hiring say what a troop does; the third card row is no longer cut off.
- [x] One card per creature called: now one regiment per calling regiment.
- [x] The horde: a tip on camps, meat eaten each turn, "Encamped", prices, pictures, what a larger camp needs, what burning a town gave.
- [x] Order lines ran through deep water; they go over the crossing.
- [x] Range shading with holes, green rest at 0 / 8, the march pointer on the town screen, tips over bars and the hero panel, a tip lost
  after "No", a town's plate over the army's number, "-29 upkeep" in town against "+111" on the map, names running out of their
  row, silent symbols on the hero panel, grey formation buttons that did not say why, "march x1.1".
- [x] In a forest the trees hid the Captain one steers and the fight round them: they thin out in a circle of 10 m.
- [x] Zoomed out, the campaign map lay in an empty grey sky: dark land runs on, and the zoom ends at the whole map.

Left for the owner: line O above, and P:

- [x] P. (Built 2026-12-23.) **Larger spells, and flags that do not cover a melee.** Each spell has its own colour and shape, but at play distance they
  are a few small puffs, and a dozen flags hide the men. Recommended: spell effects twice as large, flags of regiments in a melee
  half as large. (B)

## Round 3

2026-12-23, on `main` at `ac39a73`: one tester defends a siege and plays the Beasts and the mages, one plays the Cult's campaign and
fights its battles himself. Fixed on branch `playtest-3-fixes`:

- [x] The Cult could not be played on a small map: the cap counted rows, not factions. Any three may be present now.
- [x] A recruit card did not show how many men a click hires ("+20" was written, but hidden).
- [x] The town's income stood behind the converts and read as converts a turn.
- [x] The ribbon said 95 % (share of strength) where the question said "win 100%"; both tell the forecast now.
- [x] The siege hint stayed on a town's plate with no army picked; a look at a foe town took the first tip away.
- [x] Defending, the pointer on one's own wall or tower lit nothing.
- [x] The deployment box kept an empty strip where its hint had been.
- [x] The battle bar called every hero "Captain".
- [x] Battle fog veiled the men under the camera; it begins behind them now and grows with the distance.
- [x] Defending from inside the town, one's own wall hid the ladders and the men at the gate: red marks show both.
- [x] The pale arrows on the ground were explained nowhere; the help names them.
- [x] Wall archers sent at a foe with a right click all left the wall for the yard, where none could shoot. They stay and shoot that
  regiment first (`BattleSim.mark_of`); another order or Halt ends it.
- [x] The result of a battle did not name the converts (or the bones) it brought.
- [x] An army stopped by a foe in sight, or too short of moves for its order, said nothing.
- [x] The hero's name was cut in his panel; the round buttons at the right named a town and not what goes on there; Place converts
  did not say how many are missing ("Converts 49 / 60" now); the ribbon cut its lines and did not warn of a battle likely lost.
- [x] A building said "Hire basic infantry" and not which troop. The line names them now, from the troops' own `recruit` blocks
  (`CampaignData.effect_text`, `{troops}`).
- [x] Found by that: the Beasts' Stone Pit had a second level for 400 gold that gave nothing, the Rock Thrower comes with the first.
  The level is gone; a save that holds it still loads.
- [x] March on was offered with 0 of 8 moves, when less than a step was left (`Campaign.can_march_on`).
- [x] A save said only its turn and date. It names the faction played.
- [x] Nothing told a new Cult player what converts are for. A tip comes with the first ones, and page 1 of the help has the step.
- [x] A town's plate covered the number of the foe behind the town (`MapView.shield_rects`), and its hint said "siege" with a ladder over
  a village without a wall.
- [x] A foe camped beside a town was told once, when it came into sight. The turn list says it every turn it stands there, and the
  town's row on the left says "a foe stands by" or "under siege" in the warning colour (`Campaign.foe_near`).
- [x] In a fought town the Cult's own buildings and the Dead's graveyard were missing: a bare plot nobody could walk on. The Cult's use
  the models of their role (`piece` in `FACTION_BUILDINGS`), the graveyard has its own (`tools/blender/city.py --style dead`).
- [x] The cards of an army without a hero said "Follows the Captain". They say "Holds its place", and "Follows the hero" with one.
- [x] A defender's pointer on his own wall was a ladder, which reads as the besieger's. It shows steps now (`Cursors.ART.stairs`).
- [x] A giant's card said "1 of 1 men": it tells his health, and what he is for, as the hiring cards do (`UnitStats.role_words`).
- [x] Nothing told what a spell does or did. A mage's card says both ("Heals the worst wounded near it", "Healed 340 health so far",
  `Battle.spell_sums`), and a regiment under a spell or a hero's call says which and its numbers (`UnitStats.effect_words`).

Not built (small, taste): cards move when a regiment dies and two rows become one; the turn list is gone after loading a save. Not
reached by a tester: a quick battle against a town, and the Rock Thrower. Three computer-played sieges tried the thrower instead (200
Beasts and 2 ladders against 130 Humans, 2 towers): two throwers break both towers in each run; 188 and 179 Beasts are left, 177
without throwers. No wall section fell before the gate did.

Played last by the main session (quick battle, Beasts with two Rock Throwers against a town of the Dead):
- [x] An engine could hardly be aimed: 236 of 311 points on the front of a wall in view picked nothing, and the right click then
  sent the engine walking to the wall. `Battle.structure_at` takes what is seen under the pointer (`BattleView.block_box`, the box
  that lights up); 0 of 311 miss.
- [x] The same for a defender: 116 of 275 points on the inner side of his own wall in view meant the ground, so men sent up stayed
  below. `Battle._point_at` takes the wall that is seen.
