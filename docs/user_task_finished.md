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

