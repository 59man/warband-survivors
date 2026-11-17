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

### 17. Play Phase A (your playtest fixes) on `main`

**Owner 2026-11-16: playtest after Phase B (or the phase after), not now.** The list stays for that playtest.

Phase A is merged into `main`. Start the game with `tools/play.sh` (it imports first), play a campaign and a few quick
battles, and say under **Your comments:** how each of these feels:

1. Set-up before every battle: the camera now starts behind your army. Select troops (click, Shift-click, drag a box),
   right-click to place them, or right-drag to draw a line: the drag sets how wide the line is and which way it faces
   (Total War style). Start the battle with the button at the bottom. The same right-drag also works as an order during
   the battle.
2. Sieges: defenders start inside the walls (now 4 m thick); your own gate opens for your troops (sally out and back);
   archers no longer shoot through walls, only hunters and archers arc over them; as a defender you can put your ranged
   troops on the wall-tops and tower decks. (Answered 2026-11-16: infantry may stand on the walls too, built in Phase B.)
3. The field battle map is twice as big and the camera zooms out to 140 m. Is it big enough for tactics now? Hills,
   forests and marshes cover about a fifth of it (same share as before): too cluttered?
4. Campaign: the computer now builds, picks the city it has the best odds against, keeps a garrison home when you come
   near, and auto-resolve follows real fought battles (bigger armies count much more than before). Still too easy?
5. The town screen's building list (pictures, pips, coin and hourglass) and the map side panel with many armies.
6. Sound: the quiet battle background under every battle, and the new arrow (whoosh, then thud). Picked by Claude
   without listening, so tell what is wrong.
7. The Ghoul now carries an axe.
8. Frame rate: run `tools/perf_game.sh` once (the camera zooms out further now, so more units are on screen).

**Phase B (siege rework) is merged into `main` too (2026-11-17)**, so the same playtest covers it:

9. Sieges on the map: march onto a walled enemy city and you stop and besiege it (tents round it). Each turn your
   men build ladders (2 needed, shown as a ladder with "built / 2"), the city eats its food (then the garrison
   starves) and both sides lose a few men. Assault when the button lights up; a Charger army can assault at once.
   Your own besieged city can Sally out once a turn (a field battle). An empty enemy city is taken on arrival.
10. The siege battle: one 8 m wall across the whole map, the town behind it, the keep at the back. Infantry can stand
    on the wall (two ranks). Send infantry to a ladder and they climb, fight on the wall-top and go down into the
    town. Is it fun? Too hard or too easy to take a town?
11. Field battles take their ground from the map node (plain, hills, forest, marsh): fewer, bigger woods.
12. Battle controls: Ctrl + 1..9 saves the selected troops as a group, 1..9 selects it (twice: the camera jumps
    there); 1-4 start as infantry, ranged, cavalry, all. Hold Space to see ranges (yours pale, the enemy's red, the
    war cry gold). **The war cry moved from Space to G.** The camera now moves while you place troops.
13. The map side panel is icons now (troops, buildings, food, ladders); words only when you point at them.

**Your comments:**
(Your first notes of 2026-11-16 are answered in `docs/user_task_finished.md` task 17a. Add the rest here when you
play after Phase B.)
This is even after [phase 3 also these are abnswer are ewven for pahse A 17 
dont see how long or hwo tocreate and ladders duirng siege there shoudlbe next to the ladder button to create or shown how many are we creationgper turn ]
bellow the walls ther should be doors where unit can go to climb up the wall 
dont know how propperly the laldders wor kdoes the infrantry autamatically use them when we are preesing cherge
there should be an pop windfiws when we are trying on campaing map p leave the siege so we odnt loose the progres 
archewrs need higher biigetr range so they can shoot from longe rdsitance also there should be set mininal shooting distance where archer will use meelle wich will be weakre
buttons for foramtions what are they hotkeys
morale should have lower effect so lower it effect by at least 30 - 40 percent 



### 19. Play phase 3 (battle depth) on `main`, with task 17

Phase 3 is merged into `main` (2026-11-17). Start with `tools/play.sh`. New in battles: morale and routing (amber marks
over a group that wavers, red over one that runs; the group list shows the counts), flank and rear hits, formation
shapes on F5 / F6 / F7 (line, shield wall, loose; select held troops first), rivers with a bridge and a ford, and a
computer that forms up, shoots first, flanks with its riders and holds a bridge. The help pages (Esc) explain the rules.

1. Quick battle `field` as the Humans: **win by a flank charge that routs a larger force**: send your riders round a
   wing with a Hold, then Charge when the lines meet. Do the broken Dead run, and does it feel right?
2. Quick battle `crossing` as the Humans (200 against 420): **hold the bridge**: shield wall (F6) at the bridge mouth,
   archers behind. Forcing a crossing yourself: in the campaign, attack an enemy army standing on a river node (the
   army already on the node holds the crossing).
3. Does the computer still "just charge"? A field battle at normal size, and a campaign battle at a river node (the two
   short ink rivers on the war map).
4. Rout speed: do armies break too soon, too late? Do routed troops rally too often?
5. Campaign: an army that loses a field battle now retreats to its home city and cannot move that turn; winning a
   sally lifts the siege.

Questions (answer any you have an opinion on):
- a. Should the Dead rout like everyone (now), or never rout and crumble when their leader falls (needs their hero,
  phase 8)?
- b. Should armies on the campaign map only cross rivers at bridges and fords (with the random map, phase 6)?
- c. Defenders on a wall never rout (sieges have no morale). Want siege morale?
- d. Auto-resolve now counts morale steeply (cheap troops count for less). It matches fought battles better on the
  test set but not on other army mixes. Does auto-resolve feel fair?
- e. A unit that rallies goes back to its group's last Hold point, also after you ordered Charge; you must order it
  again. Fine, or should a rallied unit rejoin the group's current order?

**Your comments:**
dead should not rout crumebl yes slowsly lsoing healt
b. yes then cannot swim over the rivver sho onyl trhough crossings
c no 
d. not tested autoresolve campin ios to small to testing autoresolve laso autoresovle shoudl work in sieges 
e.join current order


### 18. Ladders: how should they help the attacker? (question, answer any time)

Phase B gives the besieger ladders (built over turns on the map). Measured in fought battles: men climbing two at a
time onto a wall-top held by defenders die on the way up, so ladders used while the gate stands made the attack
weaker. Today's rule: the computer's infantry batters the gate while it stands and uses the ladders only after it
falls; your own troops climb whenever you send them to a ladder. So ladders open the assault on the map, but in the
battle they barely matter yet. Which change do you want (or your own idea)?

1. Climbers who get over the wall and down into the town open the gate from inside (Total War style).
2. More men at once per ladder and shields while climbing, so a ladder can take a stretch of wall.
3. Fewer defenders posted at each ladder (today 4 infantry).
4. Leave it: ladders are mainly what lets you assault at all.

**Your comments:**
1. Climbers who get over the wall and down into the town open the gate from inside (Total War style).

### 20. UI design pass: pick the fixes to build (question, answer any time)

You said the design is a weak point. Every screen was photographed and reviewed; the style guide and a ranked list of
10 fixes are in `docs/plans/ui-design-pass.md` (screenshots: `build/shots/dp/`). Top three: a Total War style battle
command bar (unit cards per group plus icon buttons for orders and formations, key in the tooltip), the battle status
line as a top bar on a plate, and banners over each band instead of a ring under every soldier.

Which fixes do you want built, and in what order relative to your playtest notes above (task 17)? "All, in the
proposed order" is fine. Change anything in the style guide you disagree with.

**Your comments:**

all in propsed order 