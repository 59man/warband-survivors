# Your finished tasks (owner)

Tasks you ticked in `docs/user_task.md`, moved here once your comments were clear enough for Claude to act on.
Your comments are kept word for word. "Where it went" says what Claude does with them.

---

## 1. Play a full campaign (phase 1 exit test) — done 2026-11-15

**Your comments:**
ui menu donst show what buttons to use next to the titels
make propre ui memnus for exiting tinw
dont know ho to poprelry contorl army ui of wqorlds map need imporvments
dont know how to siege
soldier in siege when i was attavcker - defengin soldier were outise of the walls
back button should definetly not be enter or B
won in like 5 min ai ooppent did nothin or i saw him doing nothing
we should build more of the game propre assets assets of the mapp campoain map preopret actiong wthen we shoudl go back to tesitng
aslo cehck balance the units were possibly wery weak i almsost not recruietd any new units and still one all battles

**Where it went:** `tasks/todo.md`, "Owner feedback 2026-11-15". Next phase order: proper assets, campaign map and
map actions first, then test again. Two lines were unclear and are asked in `docs/user_task.md`.

## 2. Listen to the sounds — done 2026-11-15

**Your comments:**
arow doe not souns like arrow it osund like lasser
clash1 sound reallyt brouken
clash 2 also sound broken
clash i=3 is also weird
order horn deos not sound like horn
rest of soundds sound okay

**Where it went:** `tasks/todo.md`: replace arrow, clash1, clash2, clash3 and the order horn. Whether Claude may spend
ElevenLabs credits is asked in `docs/user_task.md`.

## 3. Measure the frame rate in a real window — done 2026-11-15

**Your comments:**
tested there should be log now

**Where it went:** your run is the last three lines of `build/perf/game.txt` (19:48):

    PERF size=1.00 units=1001 seconds=6.3 avg_fps=156.4 p99_ms=8.18 low1_fps=114.2 step_avg_ms=6.12
    PERF size=2.00 units=2001 seconds=9.3 avg_fps=98.9 p99_ms=16.67 low1_fps=48.7 step_avg_ms=11.03
    PERF size=3.00 units=3001 seconds=11.9 avg_fps=59.4 p99_ms=33.33 low1_fps=28.6 step_avg_ms=16.87

Close to the hidden-display numbers (161.6 / 101.2 / 61.7). Recorded in `docs/decisions.md`, "Battle size (phase 1)".

## 4. Decide: allow 3000 units? — done 2026-11-15

**Your comments:**
Keep 2000 limit

**Where it went:** `MAX_BATTLE_UNITS` stays 2000; no sim rule change.

## 5. Try a gamepad — skipped 2026-11-15

**Your comments:**
for now we skipepd this this will be solved together when will be implementaing steam deck support

**Where it went:** the pad test is part of the Steam Deck phase (phase 11).

## 6. Read the phase 2 plan — done 2026-11-15

**Your comments:**
THERE SHOULD BE ASLO LIKE TOTAL war warhammer the siege turn that you need siege equpement to initate the siege like battering ram tower or ladder
or need siege uniuts to initiate siege imieedoealtyli so units which shoudl have specieal tri that makes them sige like breaking waslls
the sige equpement need to be created in turn on based amout of sodler zou the more soldire you the quiecker it can be buld
also defenders can decide to sally out and go outside and figh agiuant the attacker
attriton style mechanics could also be imeplemet duitmg siege

**Where it went:** `tasks/todo.md`, "Owner feedback 2026-11-15", siege section: siege equipment built over turns
(faster with more soldiers), siege units that can assault at once, defenders sallying out, attrition during a siege.

## 7. Phase 2 exit test: sieges — done 2026-11-15

**Your comments:**
tested on phase tow
gate does not open when i wna tto sally out
i cannot porperly setup the army on ter and kees - wasll aro not too thin the need to bethicker

**Where it went:** `tasks/todo.md`: gate must open for a sally, walls thicker. What went wrong with placing the army
is asked in `docs/user_task.md`.

## 8. Steam Deck test — removed 2026-11-15

**Your comments:**
on hold remove this task this will be implemented in lon time

**Where it went:** removed from your list. It stays in the roadmap as phase 11 (`docs/plan.md`); Claude adds it back
here when that phase starts.

## 9. Sounds: may Claude spend ElevenLabs credits? — done 2026-11-15

**Your comments:**
yes its an free acount so you can psend all credits

**Where it went:** ElevenLabs may be used (all free-account credits) to replace arrow, clash1-3 and the order horn.

## 10. Three campaign comments Claude was not sure about — done 2026-11-15

**Your comments:**

1. UI menat genereally abiut all ui intefrenece of the campain town and camaping map
2. yes esc keyboard asllo an ui button to go back
3. it was hard/ alsmot imposwsible to setup formation of the amry like putting them on wasl porprley or on towers

**Where it went:** `tasks/todo.md`, "Owner feedback 2026-11-15": (1) rework all campaign map and town UI; (2) Back is
Esc on the keyboard plus an on-screen Back button, never Enter; (3) garrison placement needs a real way to put troops
on the walls and towers.

## 11. Siege balance, towers only — answered 2026-11-15

**Your comments (on the three siege balance questions):**

1. phase 2 only siege was tested not campain
2. i did not testyed the autoresovle have no oppurtuinut on cmapaiuna
3. keep theem as it is we can then rebalance later

**Where it went:** towers stay as they are. Questions 1 and 2 stay open in `docs/user_task.md` for your next campaign.

## 12. Siege balance: campaign difficulty and auto-resolve — done 2026-11-15

**Your comments:**
1.campian issue still cannot propely select army to move
2. the autorelsolve win i just now do campain and did only autoiresolve and win  so it would need rebalance

**Where it went:** `tasks/todo.md`, "Owner feedback 2026-11-15": selecting an army to move on the campaign map is
still hard (he could not judge the difficulty because of it); auto-resolve is too generous for the player (he won a
whole campaign on `phase-2` with auto-resolve only), so it needs a rebalance.

## 13. Look test: the new look on `main` — done 2026-11-15

**Your comments:**
![map panel overflow](reference_screenshots/2026-11-15_map_panel_overflow.png)
there seem to be still some text overflow in ui issue
the gam still too easy - 1 manual battl;e vicotry only comand to charge 2 auto resovle no new additianl troops need tob e recrutieed
the town ui needs cahnge 
![town plan](reference_screenshots/2026-11-15_town_plan.png)

make the buidling which are intereatcie make them unnice asets so the y are recogniyable more proeplery 
also the text ui of 
![town panel text](reference_screenshots/2026-11-15_town_panel_text.png)
is terrible  ake it more like other games have wtih symbols and easi to read menu 
possibly try to chekc menus of total war gammes like rome total war definitive edtion for insporation 
Units are at least looking fine but still waintg for aniamtions 
sound was battle sound there should be any battle sound if it did nto come form the sound of the units fightints againt each other there could be some music in backdorund s but that also later
arrow still does not soundlike arrow
![map panel resizes](reference_screenshots/2026-11-15_map_panel_resizes.png)
there is as you see an ui bug when i click on army the menu changes size 
also remove the gamepad control nad other contreol from the interafiane it should be only in like tutoral part not alwasy shown the hotkes/keybords next to the buttons 
also there should pre baatle strat where you could proeplely setup your army before battle 
also arrhce should not be able to shout through wals only but over walls if the have star for that - range 
there also should be map varitey for the battfleieds 

**Where it went:** `tasks/todo.md`, "Owner feedback after the look test (2026-11-15)". Screenshots kept in
`docs/reference_screenshots/`.

## 14. Next phase: siege equipment, split and order — done 2026-11-16

**Your comments:**
yes it shuold be ladders: infantry can reach the wall-top at these spot lik ey ou saind 
bUt still you can besiege and wait several trun until the defenders army sdtarve out 
attrtion mechanic during siege fro both defenders and attacetes
the dfengers can sallymout duting their tunr to fign on the battlefield 
rwork of the map for siegenin  the town should be bigger and the wasl and should be accros whole map vertcail line

In the conversation the same day, on the playback of the design: "ignore the gamepad and mark that that will be
solved during the implementation of Steam Deck compatibility, else approved".

**Where it went:** design `docs/superpowers/specs/2026-11-16-gameplay-phases-design.md` (Phase A fixes, then Phase B
siege rework: ladders as a campaign counter, starving out, attrition for both sides, sally as a field battle, one wall
across the whole siege map). Gamepad for new features moved to phase 11: `docs/decisions.md` "Gamepad deferred to
phase 11", rule changed in `CLAUDE.md`.

## 15. Notes after more playtesting on `main` — filed 2026-11-16

**Your comments:**
notes after additonal playtesting
  1 battfleird map needs to be at least 2x bigger for propely utyiliziayion of tactios and formation
  2.Ai needs to more proprely utilize tactios and foatiotns not just almost always charge
  3 the prearation of formation stage before the battlfeild in sieges need to be reodne there should be menu to move the troops to keeps
  iy should be possible with mose where you selet troops and you move them to the walls
  4 there should be in the keep/ tower units there could only go on waslls
  5 when you try to hold this possition with units you shoudl also liek totwa war mange with mouse or some hotket like ctr to setup how big /thin the formation should be and also which way they are looking
6 Type: MeshStandardMaterial for swarm_ss please rmoeve this Name: rust - this thign he hold he should only use fist as weapon or have proper tool/ weapon like mace or an axe

**Where it went:** you played `main`, which does not have Phase A yet. Phase A (branch `phase-a`, being built) already
has notes 3 and 5: before every battle you select troops with the mouse and right-click or right-drag them into place,
on the wall-tops and tower decks too, and a right-drag sets the line's width and the way it faces (Total War style),
also as an order during the battle. You get to try it when Phase A is merged.
Note 1 (battlefield twice as big) is Phase A Task 15, note 6 (the Ghoul's rusty thing replaced by a real weapon) is
Phase A Task 16 (`docs/plans/phase-a-fixes.md`). Note 2 (computer tactics) is in `docs/plan.md` phase 3 "Battle
depth". Note 4 is in the Phase B design (`docs/superpowers/specs/2026-11-16-gameplay-phases-design.md`, Phase B item 11)
with a question to you in `docs/user_task.md` task 15.

## 16. Your note 4 (keep / tower units) — done 2026-11-16

**Your comments:**
I meant that the units cannot be insisde towers but they are not actuaclly there so ignoore this

**Where it went:** dropped; Phase B item 11 removed from `docs/superpowers/specs/2026-11-16-gameplay-phases-design.md`.
No answer on moving computer tactics sooner, so it stays in phase 3 "Battle depth" (after Phase B).

## 17a. First notes on Phase A (task 17 stays open for the playtest after Phase B) — answered 2026-11-16

**Your comments:**
cannot muve cammera during the plannig stage of the battle 
make the wall more thicker so it easier ther to place the troops 
there shoudl be also option to create new groups to cammnads like subgroups to then onlyby pressing 4 to quickli chose to command
also by pressing space i want to see the range of archers and other area of influence
![alt text](image.png)  (moved to `docs/reference_screenshots/2026-11-16_map_panel_text.png`)
there should be aslo icons here isntead of text 
when there is no garrison in town there should not be the battfleid start and ampo ebcause ythgere are no trops as garriosn
there is no oprion to recrtuit heroes so i can onlyt have one army for nbow in the playtest

Your answers the same evening: heroes stay in phase 9; control groups and the Space overlay go into Phase B; the
wall becomes 8 m.

**Where it went** (all in `docs/plans/phase-b-siege-rework.md`, branch `phase-b`):
- Camera stuck while placing troops: a bug. A battle with your Captain starts in captain mode, where the camera
  follows him, and he cannot walk before Start. Fixed: placing troops runs in command mode, captain mode starts with
  the battle (branch `phase-b-camfix`, test `test_the_camera_pans_in_deployment_with_a_hero`, merged into Phase B).
- Thicker wall: 8 m (was 4), Phase B Task 9.
- Own control groups (Ctrl + number saves, number selects; 1 to 4 start as today's groups): Phase B Task 11.
- Hold Space to see archer, tower and other ranges: Phase B Task 12.
- Map side panel with icons instead of text (your screenshot): Phase B Task 6.
- No battle against a town with no garrison: the army takes it at once, Phase B Task 3.
- Recruiting heroes / more armies: stays in phase 9 "Hero armies" (`docs/plan.md`), your choice.

## 17. Play Phase A (your playtest fixes) on `main` — done 2026-11-18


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

**Where it went:**
All in phase C (`docs/plans/phase-c-fixes-and-ui.md`, branch `phase-c`, merged into `main`):
- How long a ladder takes / how many per turn: the ladder chip shows `built / needed`, and the tooltip and the siege line
  say `+X per turn, next in N turns` (Task 5).
- Doors under the walls: stair doors on the town side; defenders ordered onto the wall-top walk to the nearest door and
  climb in 3 s; attackers on the wall go down by a door into the town (Task 4).
- Ladders on Charge: charging infantry and the hero go to the nearer of the gate and a ladder with a free place, for
  you and for the computer (Task 3).
- Leaving a siege asks first: "Leave the siege of X? The ladders built are lost." Leave / Stay (Task 5).
- Archers: bow reach x1.5 (hunter 19 m, archer 23 m, Hexer 17 m); inside 4 m a shooter fights in melee at 0.4 x its
  damage (Task 2).
- Formation hotkeys: the new command bar has a plate per order and formation, the key is in its tooltip (F5 line, F6
  shield wall, F7 loose); the help pages are tables now (Tasks 6 and 12).
- Morale: every loss counts 35 % less (Task 1).
Items 1-13 of the list had no separate comment; the phase C playtest (task 21) covers them again.

## 18. Ladders: how should they help the attacker? — done 2026-11-18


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

**Where it went:**
Built as you chose (answer 1), phase C Task 3: 6 climbers who reach the inner gate and stand there 5 s with no defender
near open it for good.

## 19. Play phase 3 (battle depth) on `main` — done 2026-11-18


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

**Where it went:**
Phase C Task 1 and the plan:
- a. The Dead no longer rout: at broken morale they keep fighting and slowly lose health until morale comes back (unit
  field `breaks = "crumble"`, 4 % of max health a second).
- b. Written into phase 6 (`docs/plan.md`): armies cross rivers only at bridges and fords. On today's map the roads
  already cross only at the two river stops, so nothing changed yet.
- c. No siege morale: nothing changed.
- d. Auto-resolve is offered before every battle now, sieges and sallies included (Task 5). Its fit was re-checked with
  the calmer morale (numbers in `docs/decisions.md` "Phase C").
- e. A rallied unit joins its group's current order (Task 1).

## 20. UI design pass: pick the fixes to build — done 2026-11-18


You said the design is a weak point. Every screen was photographed and reviewed; the style guide and a ranked list of
10 fixes are in `docs/plans/ui-design-pass.md` (screenshots: `build/shots/dp/`). Top three: a Total War style battle
command bar (unit cards per group plus icon buttons for orders and formations, key in the tooltip), the battle status
line as a top bar on a plate, and banners over each band instead of a ring under every soldier.

Which fixes do you want built, and in what order relative to your playtest notes above (task 17)? "All, in the
proposed order" is fine. Change anything in the style guide you disagree with.

**Your comments:**

all in propsed order

**Where it went:**
All ten fixes built in the proposed order, phase C Tasks 6-12 (command bar with unit cards, top bar, banners over
bands, pre-battle and result cards, garrison and recruit cards, map panel with words, help tables, menu backdrop, town
labels, deploy hint).
