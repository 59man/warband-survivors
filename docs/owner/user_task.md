# Your tasks (owner)

Things only you can do: play, listen, decide. Claude keeps this list up to date and never ticks a box here.
When you finish a task, tick it (`- [x]`) and write under **Your comments:** what you found. Claude reads this file
at the start of every session, acts on your comments, and moves finished tasks to `docs/owner/user_task_finished.md`.

All commands run from the project folder:

```bash
cd ~/Desktop/SCRIPTS_coding/game_create
```

---

## Now

## 50. Look at the shooters and the cavalry (2026-12-24)

- [ ] Played

Run `tools/play.sh`. All animations moving: open `build/animations/index.md` and press Ctrl+Shift+V.

- **Bows and crossbows** show their string: it is drawn with the hand and snaps forward. The archer draws before the shot.
- **Centaur Skirmishers** let the javelin go and take the next from the quiver. **Slingers** whirl the sling round the head. **The Mangonel's**
  cup is empty after the throw until the crew load it again.
- **Hexers** throw a green glowing hex from the staff, no arrows. Nobody has listened to its two new sounds.
- **Cavalry** goes where you send it, also out of a melee, and charges again with the full bonus. All riders fight, whatever the order was.
  Say if riders now get away too easily.

**Your comments:**

## 49. Look at the corrected animations (2026-12-23)

- [ ] Looked at them

**All 50 animations moving, in VSCodium:** open `build/animations/index.md` and press Ctrl+Shift+V. `tools/anim_page.sh` draws the page
again after a change (35 seconds); `tools/anim_page.sh 0.5` draws it at half speed. Or play a battle: `tools/play.sh`.

- **Lance riders** (Rider, Squire, Barrow Rider, Doom Rider, Brood Chief) thrust with the lance instead of chopping with it.
- **Crossbowmen** bend down, put a foot in the stirrup, pull the string twice, lay a bolt in and aim. It takes 3 of the 4.5 seconds between shots.
- **Walking and running:** men and giants take equal steps. Horses walk with four separate steps.
- **Horses, centaurs and hounds** stand on their legs when they stand still; many were always stretched out as in a gallop.
- **A dying knight's horse** keeps its face plate on.
- **Not fixed yet**, needs the bigger weapon rebuild: spears and halberds on foot, flails, two-handed weapons, the javelin that stays in the hand.

**Your comments:**

## 48. Look at the new main menu and the oak buttons (2026-12-23)

- [ ] Looked at it

Run `tools/play.sh`. The menu is now a street with a sign for each choice, and every button in the game is an oak board (your picks A and 2).

- **Menu:** identical houses, sign arms bolted to the posts, an open road as wide as the gate. Say if anything still looks wrong or bland.
- **Buttons:** campaign map, town, hiring, battle, options. Say if one is hard to read or does not fit.
- **Pointing at a regiment in battle:** the panel beside it now has one item to a line.
- **Your autosave:** the game's own tests wrote over it each time they ran, so "Continue" may open a turn 1 campaign you never started. The
  tests now use their own folder. Your three save slots were never touched. An autosave that was already lost cannot be brought back.

**Your comments:**

## 47. Play your notes of 2026-12-23

- [ ] Played

Run `tools/play.sh` on `main` (it imports first). All eleven notes are built; the town (note 12) waits for your answers.

- **Melee:** most of a regiment now fights, and a cavalry charge that lands spreads over the whole foe regiment. Fights end sooner,
  some in half the time: say if they are now too short.
- **Shooters** put the bow away and draw a sword or an axe when a foe reaches them, and take the bow again after.
- **Sounds:** swords, axes, clubs, spears, claws, shields, bows, crossbows, slings, engines, each with the stroke you see. Nobody has
  listened to them in a battle yet. Say which sound wrong, too loud or too many.
- **Fields:** a few large woods, marshes and ridges with uneven edges instead of small round ones.
- **Selecting:** a box over a part of a regiment takes all of it. The panel over a card has icons and says what a troop counts as.
- **Alt + right click** keeps the formation. Your desktop took Alt + click to move windows; since 2026-12-23 it uses the
  Super (Windows) key for that, so Alt is free for games. Please try it.
- **Options, Controls:** click a key, press the new one. A key that is taken swaps with the other action.
- **Campaign map:** real ground for hills, woods and marshes, soft edges, thin roads, thicker woods.

## 46. Three testers played: choose what comes next (2026-12-23)

- [ ] Looked at the choices

Three agents played the campaign, battles and sieges and left 70 notes. The clear faults are fixed: a broken regiment no
longer stops the flags and cards, men no longer seem to lie down when the camera is close, the first turn's tips name the
next step, a new turn says where the gold went, formation buttons and card marks have words, and a right click on a ladder
sends all the picked foot up it.

What is a matter of taste is yours: the lines A to P in `docs/plans/playtest-2026-12.md`, the recommendation first in each.
A second round (2026-12-23) found faults that hid whole factions: in a new campaign only the Dead could be switched, so nobody
could play the Beasts or the Cult, and the horde could not build with the mouse. Both work now. The list is under "Round 2" there.

Fourteen are built already, because you said not to wait. The first six: D (a list at the top right tells what happened since your last turn, a click
goes there), E ("If calculated: win 97 %, lose 10 to 20 men" before a battle), H (battles start in Command mode, Tab takes the
Captain), M (the Captain's button says "Fights by himself"), A (a small purse hires part of a regiment: 20 levies for 400 gold on
turn 1) and C (Withdraw beside Fight and Auto-resolve when the attack is yours). Then B (a new campaign opens with the goal, your
rivals and the nearest free town), G (the ladder, gate, tower or wall you point at glows gold), I (one result panel, with plunder
and experience), J (names on the cards you buy), K (light on the shaded side of a wall), L (men on a wall stand at the outer
parapet and look out), N (help page 1, "Your first turns", with pictures) and P (larger spells, small flags in a melee). Say so if
you want any of them undone.

A third round (2026-12-23) defended a siege and played the Beasts and the Cult. About 25 faults are fixed, the list is under
"Round 3" there. The ones you will notice: the Cult can be played on a small map; wall archers sent at a foe stay on the wall;
red marks show ladders and gate under attack when you defend; the battle fog no longer hides your own men; a foe beside your
town is told every turn; buildings name the troops they give; and the Cult's own buildings stand in a fought town (they were invisible);
a mage's card says what its spell does and has done; a regiment's card names the spells on it; a giant's card shows his health.
Two faults of the mouse at a wall are gone: a catapult or Rock Thrower can be aimed at the front of a wall, tower or gate (it used to
walk there instead), and a click on the side of your own wall sends men up it.

Two are yours to decide:
- **F, more men on a ladder.** I measured it: with three or four men on a ladder the defender loses every siege (0 of 4 instead of
  2 of 4). Leave it at two (recommended), or make climbing faster and give the defenders something for it, such as pushing ladders off?
- **O, a lost auto-resolve.** You chose that the loser keeps 75 % of his men. The testers found a narrow defeat then costs the winner
  more than the loser. Keep 75 %, or 50 % (recommended)?

Your answer:
(Given in chat, 2026-12-23) F: more men on a ladder, and the defenders can push ladders off. O: 50 %.

## 45. Play the evening's notes and the new heroes (2026-12-22)

- [ ] Played a battle and a siege
- [ ] Played some campaign turns

Your notes of the evening are built. Look at these first:
- **Battle:** each side's troops show their colour again (a drawing error had left them black). Horses keep apart. Men strike,
  block, flinch and fall in several ways. Bonuses count 30 % more.
- **Battle screen:** the regiment under the mouse lights up (red a foe, gold yours), the pointer becomes a sword or a bow over
  a foe, a red line runs to the foe a regiment was sent at, bars under the flags show men and morale, a mark on each card
  shows fighting (green winning, red losing), shooting or marching. Pointing at a card shows its name at once.
- **Pause menu:** pictures instead of text; the words of a rule appear when you point at its tile.
- **Heroes:** each faction has a fourth one: Castellan, Bone Reeve, Sky Reader, Chain Warden.
- **Campaign:** a list of the battles you can start this turn, and pointers that show what a click does.

Say above all: is the 30 % right, do the men lit red help or distract, and is any melee still a clump?
Not judged by anyone yet: the sound of the war cry on the effects volume, and the frame rate on your card.

**Your comments:**

## 44. Look at the towns and men, listen to the battle (phase 10 Parts 4b to 7, 2026-12-22)

- [ ] Played
- [ ] Listened to the music of the Dead, the Beasts and the Cult (nobody has heard these tracks yet)

Towns: a siege now has streets, earth yards, barrels and hay along the walls and more houses behind the field; on the
campaign map small houses stand round each keep. Men have faces, hands, straps and rivets. Battle noise swells with
the men fighting and the horses riding near the camera. The Dead, the Beasts and the Cult have three campaign and three
battle tracks each. Options has a Graphics tab (Low to Ultra, also changes a running battle); if the game is slow, try
Medium. Say which tracks to replace, if the battle noise is too loud, and what still looks wrong about the towns.
This closes phase 10 once you say a battle and your city look and sound right.

**Your comments:**

## 43. Look at the new ground and light (phase 10 Part 4, 2026-12-22)

- [ ] Played
- [ ] Ran `tools/perf_game.sh` (the new light and grass cost frame rate; it has not been measured on your card)

Forests, hills and marshes have uneven edges instead of circles, and the rule follows the edge you see. Woods mix pines,
leafy and dead trees; hills have stones; grass grows on open ground. The light is clearer and less blue, with finer
shadows. Fight on forest, marsh and hill ground and in a siege. Say if it is too bright, too dark, or if the grass
gets in the way of seeing the men.

**Your comments:**

## 42. Play your fix round and the new melee (2026-12-22)

- [ ] Played

Battle: the Auto button on the Captain's card (key J) lets him fight by himself; archers strike by hand when a foe is
too close to shoot; pause, play and fast are icons; men step out of the ranks to fight when the lines meet. Campaign
map: an army with an old march order waits for you (March on / Cancel march); the ribbon on the left lists your heroes
and towns (click selects, double click opens the town); heroes and towns are easier to click; WASD moves the map; the
Range button (key R) shows how far the hero can go. Say what still feels wrong, and what bothers you most about the
look of the towns: that is the next part to plan.

**Your comments:**

## 41. Play the weather (phase 10 Part 3, 2026-12-22)

- [ ] Played

Quick battle: the builder's "Weather" button (Clear, Rain, Fog, Storm); fight once in rain and once in fog. Rain:
shooters -12 % reach and damage, fire spells -15 %; fog: shooting only to 55 m; storm: rain plus riders and engines
-15 % speed and charge. Light on purpose (your answer). Campaign: seasons of 6 turns (summer clear, autumn rain and
storm, winter storm, spring fog), weather by region with tomorrow's forecast (hover the map), rain and storm make
marching cost more; play past a season change. Siege engines ignore rain and fog (storm still slows them): say if
they should not. Listen to the rain, wind and thunder. Say if any weather is too strong, too weak or too frequent.

**Your comments:**

## 40. Look at the animation (phase 10 Part 2, 2026-12-22)

- [ ] Played

Run `tools/play.sh` and play a field battle with infantry, archers and cavalry, and a siege with a Mangonel and a ram.
New: men walk and run, swing, thrust, draw bows, throw, cast and flinch, out of step with each other; horses walk, trot
and gallop and their riders strike or lower lances; beasts, centaurs and giants move; engines roll on turning wheels,
the throwing arm flings and winds back, the ram swings at the gate. The "Draw units in batches" option is gone: units
always draw that way now (it is faster and the motion lives there). Motion numbers are first guesses: say what looks
stiff, too fast, too slow or silly. Run `tools/perf_game.sh` and write the frame rates.

**Your comments:**

## 39. Look at the battle effects (phase 10 Part 1, 2026-12-22)

- [ ] Played

Run `tools/play.sh`, play a field battle with archers and a siege with Mangonels (quick battle builder). New: arrows,
bolts, javelins and stones fly and stick in the ground; a man hit by a missile falls when it lands; each spell has its own
look (rising motes, a pulse, a fire burst, dark wisps, a summoning circle); dust under marching bands, bigger when riders
charge; a little blood in melee; stones throw wall debris; a broken tower or gate smokes. Sizes, colours and amounts are
first guesses: say what reads too small, too big or wrong (arrows are thin from far away). Also run `tools/perf_game.sh`
and write the frame rates.

**Your comments:**

## 38. Play the audit fixes (merged to `main` 2026-12-21)

- [ ] Played

Run `tools/play.sh` and play one battle and a few campaign turns. New: archers have limited arrows (the card shows
"Shots") and close in as melee when out; P is a tactical pause, T is 2x speed; three volume sliders in Options; new
sound clips (first takes, say which sound bad). Write anything that broke or feels off.

## 37. Play hero armies (phase 9 Part 2, 2026-12-20)

- [ ] Played

Start a new campaign (saves from before this load, but the new hero fields start empty). Raise a second hero, march him
beside your first army, select one and press Exchange: click regiment cards to move them. Lose a battle with the second
hero: he comes home wounded for 3 turns, or dies (1 in 10; never your starting hero, never with the skill Hard to kill).
Level a hero to 2 for his first story moment at the start of a turn. Write what feels wrong, too harsh or too cheap.

## 36. Play the new UI (phase 9 Part 1, merged to `main` 2026-12-20)

- [ ] Played
- [ ] Ran `tools/perf_game.sh`

The UI overhaul is built: Options (screen mode, resolution, interface size, sharpness, frame limit), Total War clicks on
the campaign map (left selects, right marches or attacks, hover shows the path), the new campaign layout (hero card
bottom left, army panel bottom centre, round minimap and End turn bottom right), hero figures on the map, unit pictures
on every card, the battle HUD (Captain card, one card bar, minimap) and first-time tips (switch them off in a tip with
"No more tips", or in Options). Play it on `main` with `tools/play.sh`. Start a new campaign and fight one battle yourself. Write what is hard to find, too small at your
screen size, or still confusing. Then run `tools/perf_game.sh` and say if the frame rate dropped.
Also in Options, switch "Hover names" off and back on: say if button names still appear after you switched it off
(Claude could not test that without a real mouse).

## 35. Play each faction, try Hard (phase 8, merging to `main` 2026-12-16)

- [ ] Played

Run `tools/play.sh` on `main` and start NEW campaigns: one as the Dead, one as the Beasts, one as the Cult, each against
computer Humans; then one on Hard. Look at the towns on the map, in a siege and on the town screen: each faction has its
own kit now (Dead black stone and bone spikes, Beasts log palisade, totems and hide tents, Cult dark brick and braziers).
Write what feels wrong, too strong, too weak or confusing.

Things measured that you should judge by playing (Claude, 2026-12-16):
- Hard beats Normal 7 of 10 in mirror battles, mostly by holding and shooting at even odds until the stall rule makes
  someone close. On Hard, archers and crossbows no longer join the shared melee target (it lost more). Say if Hard feels
  passive or unfair.
- Auto-resolve now counts the Dead's fear, and a beaten army keeps far more of its men (85 % instead of 35 %), because in
  fought battles the beaten side mostly flees alive. Calculated sieges still disagree with fought ones about as often as
  before (14 of 24): if a calculated siege result looks wrong, fight it and say so.
- The Dead and Cult towns keep the Humans' shapes in their own colours; only the Beasts' are new shapes. Say if they
  should look more different.

## 34. Play heroes and neutral camps (phase D Part 2, merged 2026-12-15)

- [ ] Run `tools/play.sh` on `main` and start a NEW campaign (saves from before 2026-12-15 no longer load: the save
  format changed). Try:
  - Raise an army in a town: pick its hero from the offer; open the hero panel (gear slots, skills, level).
  - Beat a neutral camp (strength shown on the map once seen): loot gold, xp, an item or recruits.
  - Level up a hero and pick a skill; a skill that gives an ability adds a second ability button in battle (key H).
  - In battle: double click a regiment centres the camera; Space no longer zooms; Ctrl + right drag draws a route,
    Ctrl + right click on a foe faces it, Shift + right click adds a waypoint, Alt + right click keeps formation;
    Ctrl + number saves your own group (groups start empty each battle).
  - Walk the hero (WASD) up the stairs, along the wall and over the gate deck (task 33's bug).
- Things measured that you should judge by playing: the computer beats 1 to 4 camps per map and its heroes reach
  levels 2 to 4 in 80 turns; camp strength small 30-90, medium 40-120, large 50-160 men.

**Your comments:**

## 33. Bug: the hero steered with WASD moves badly on the walls and the stairs (owner, 2026-12-13): phase D2 Task 10

His words: "also note that hero still cannot get on the walls which is incorrect, so as a bug", then corrected: "sorry
it works but there is error / bug when moving on the gate wall the hero swoops down on the gate and then back up".
So the hero gets on the wall; walking along the wall-top across the gate he drops down to the gate and climbs back.
Then: "it works pretty badly, the movement on the walls and down with the hero", when he steers the hero himself with
the WASD keys: slow or stuck at the stair doors (up and down), and the hero jumps or floats between heights.

## 32. Battle controls notes (owner, 2026-12-13): being built as phase D2 Task 9

His words: "when pressing space it should not change the camera view / how far is it from battlefield; when double
clicking on unit the camera should move to the clicked unit; when clicking ctrl you should be able to customise the
movement of unit like in total war attila - how should unit move to the selected area / to the selected target; no
longer necessary 1,2,3 key categories, now the player can create their own custom keys by pressing ctrl plus the key,
then the selected units will create a group."
Answers: Ctrl orders: all four (draw the route, face the target, keep formation, waypoints); groups per battle only.
Keys (Claude, Total War convention): Alt + right click keeps formation; Shift + right click adds a waypoint; Ctrl +
right drag draws the route; Ctrl + right click on a foe moves up and stands facing it without charging.

## 31. Play the living map (phase D Part 1)

- [ ] Played

Run `tools/play.sh` on `main` (it imports first) and start a new campaign (try small, then large). Try: click an army,
click the land to see the march (green this turn, red after) and click again to go; cross a river at a bridge or a
ford; click a foe army you can see to attack it; watch the fog (dark never seen, grey seen before, clear in sight) and
how the computer factions explore; fight a battle and check its ground matches the cell (forest, hills, marsh, river).
Write what feels slow, unclear, too far or too close, or ugly on the 3D map.

Things measured that you should judge by playing (Claude, 2026-12-11):
- The computer knows only what it has seen: it weighs a town by what it last saw and forgets an army after 2 turns out
  of sight. Say if it feels blind or still too clever.
- Sieges lift after 4 rounds without a result; small maps carry 7 towns. Say if campaigns now drag or rush.
- The 3D map frame rate on a large map is not measured on your machine yet: `tools/perf_game.sh` adds a map pass.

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
- Summons changed (2026-12-09): an Ash Fiend's or a Bound Horror's blows no longer shake a regiment's morale (only a
  charge's impact does), and a Fiend-Caller calls 2 fiends at a time, at most 3 alive. Watch whether the Cult's summoners
  now feel too weak.
