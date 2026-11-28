## 26. Phase 6 plan: your notes, then Map depth — done 2026-11-28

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

**Done:** phase 6 (both parts) was built and merged into `main` on 2026-11-26; your notes above went into
phase 6 and phase 7 as written. Playing it is task 27.

## 29. Your notes 2026-11-27: the campaign map — moved 2026-11-27

**Your notes (verbatim):**

> Notes coments 
> The map shoudl be more varied there could / shoul be distance only 2 between each towns there should be less neutral towns
> we should create another things on map like netreal armises which could be deafefet for for qeupment for hero - this part will be when will create that the hero could have qeimentp whihc would boost him and his army the equeimeot would work like herouse of mihg and magic 3 find it no and map 
> better contorul for moving units betwen garriosn and amry

Also in the session: "maps should be scrollable through mouse, you should be able to scroll up and down through mouse"
(task 29 about the wheel was removed by you).

**Where it went:** `docs/plans/living-map-brainstorm.md` (brainstorm with you, 2026-11-27: lifeless map, dull
movement, no neutral armies or loot for hero levels; a new "Living map" phase is proposed after phase 7).

## 23. Play phase 4 Part 1 (your notes of task 21) on `main` — done 2026-11-21

Part 1 is merged into `main`; Part 2 (City depth) is being built meanwhile. Start with `tools/play.sh`, play a
campaign and a few quick battles (a siege and the defence), and say under **Your comments:** what feels wrong.
New since your last playtest:

1. Map: a left click only selects; a right click on a place marches the selected army (its path shows under the
   pointer). Building in the town asks first ("Build ... ?").
2. Raise an army: a town with barracks has a "Raise an army" plate (200 gold), at most 1 + cities held armies. A new
   army is empty; move troops in with the cards; an empty army with no Captain is gone at the end of the turn. Many
   armies on one place spread round it.
3. Bows: hunter 50 m, Hexer 60 m, archer 75 m, and they shoot half as fast; towers 80 m. Auto-resolve was re-fitted to
   it. Your start army now beats the Dead town next to you, and archers count for much more in sieges.
4. The Captain on the stairs: in captain mode stop him in a stair door's spot (on the wall-top: at the door's top) for
   half a second and he climbs up or down; a right click on the wall-top also takes him up with the selection. My
   choice, because he cannot be selected: tell me if that is wrong.
5. Siege and defence quick battles bring 2 ladders. The computer sends ladder columns (at most 8 men each, refilled)
   and the rest at the gate; its archers stay at the gate. A computer defender sends wall infantry to a ladder that is
   attacked. **Known:** in the defence quick battle at normal size your 80 wall archers kill all the Dead before any
   reaches a ladder, so you will not see much climbing there (at a small battle size you do). Fewer archers or another
   Dead mix would change that: your call.
6. New formations on F8, F9, F10 and their plates: hollow square and ring (no flank or rear hits, slow, steady against a
   charge) and wedge (charge hits x1.25, takes x1.2 flank hits; it keeps its shape when you order Charge).
7. Each card on the battle command bar shows its group number.

**Your comments:**
buttin for menu in campain map 
archer should take longer betwen shoots
formation avaiblilay in pre battle stage

**Later the same day (in the session):** "aslo add note that the bettles are over way to fast so we should somewhat
extend the duration of battle possibly by increase health of each units  current battle are almsot alwasy under 1 min we
should at elast for naormily siyed battle rach cca 3 to 5 minus simmliaryy like otatl war or bannelord" and "the 3-5 min
is when the the balance of borh army is simmilar to identaicl so of courcenot when there is overhelming advatnage".

**Where it went:** the three notes were built on `phase-4` before its merge (`docs/plans/phase-4-notes.md` "Owner notes of
task 23"): the Game menu plate, bows x1.5 slower (hunter 3.3 s, archer 3.0 s), formations while placing the army.
Battle length: the next task (handoff in `tasks/todo.md`), measured on even armies.



## 22. Approve the phase 4 plan — done 2026-11-19


Your notes from task 21 and City depth are one plan: `docs/plans/phase-4-notes-and-city.md`. Part 1 (Tasks 1-7) is
your notes; after it you can play while Part 2 (City depth, Tasks 9-14) is built. Read the "Rulings" list (16 short
decisions; the ones that are my guesses: right click to march, the army limit `1 + cities`, 200 gold per captain, the
bow numbers per unit, what the three formations do, the smithy counting for the whole faction, upkeep numbers) and say
"approved" or what to change.

**Your comments:**

**Your answer (in the session):** "approved, continue with auto approve".

**Where it went:** phase 4 is being built without approval stops (`tasks/todo.md` handoff).


## 24. Play phase 4 (City depth and your task 23 notes) on `main` — done 2026-11-22

Phase 4 is finished and merged into `main`. Start with `tools/play.sh`. The phase's own test: **play two campaigns and
build differently in each; at the end the cities should look clearly different.** Then say under **Your comments:** what
feels wrong. New since task 23:

1. Your notes: a **Game menu** plate in the campaign map's top bar (same menu as Esc); hunters shoot every 3.3 s and
   archers every 3.0 s (was 2.2 / 2.0); while placing your army before a battle the formation plates (above the cards)
   and F5 to F10 work, and the band stands in that shape at once.
2. Building places: a village has 3, a town 5, a city 7. Every building but the keep, walls, gate and towers takes a free
   place; with none free you cannot start a new one.
3. Range hires ranged troops, the stable (level 2) hires cavalry, barracks level 2 promotes. **Old saves have no range:
   build one before hiring more archers.**
4. Upkeep and farms: you support 400 troops plus what farms add (100 / 250 / 400); troops above that cost 3 x upkeep.
   If gold would go below 0, every army loses 5 % of each troop type (desertion). Tooltips on the upkeep number explain it.
5. Smithy: +1 / +2 armour for all your troops and the Captain. Units have no armour of their own yet, so armour comes only
   from the smithy (your call whether troops should have their own).
6. Captured cities keep their buildings; a siege shows each building in its place (still plain grey blocks until the art
   phase).

**Known, your call:** auto-resolve fits a little worse after the slower bows (it is re-fitted after the battle-length
change); the computer's bot campaign ends with no winner by turn 81; the computer never has two armies out at once by
turn 30; the smithy's label touches the edge of the city plan.

**Also on `main` now:** longer battles (task 25 below); play task 24 with them.

**Your comments:**
comments under 25

**Where it went:** your comments are under task 25.


## 25. Play the longer battles on `main` — done 2026-11-22

Your note: battles 3 to 5 minutes when the armies are about even. Built with your picks (more health, less damage; fresh
charges; gate x4 for 5-7 min storms). Start with `tools/play.sh`, play a quick battle "mirror" and "field", one siege
and one defence, and say under **Your comments:** how long they felt and what feels wrong.

1. Troops have 9 x health and do 0.2 x damage. Computer-played: even armies (mirror) 3.1 to 3.3 min, a lopsided field 73 s,
   a 2.5 x siege storm about 6 min.
2. A charge counts after a run of 6 m and 3 s without fighting: pull riders out, then charge again. A fresh flank charge
   takes about a fifth of a spearman. One flank charge no longer routs a bigger army on its own.
3. A man fighting in the line keeps his foe (riders hitting a busy line now strike its flank and rear).
4. The gate is 4 x tougher in battle (the screens still show the campaign's numbers). Against a garrison behind walls a
   1.5 x attacker no longer gets in within the 15 minute limit.
5. Known, your call: the defence quick battle now runs to the 15 minute limit (you win on time); a shield wall now cuts a
   charge to about a fifth, not half, and the wedge charges about 1.4 x; the war cry counts for less in a long fight;
   auto-resolve matches fought sieges worse (14 of 24) because it cannot read ladders and hunger.

**Your comments:**

campain left click to clic krmy left click to move richt clicik to unclick 
when we click on unit there shoudl be list which shown his stat like when you clkick in unit in otatlal war it shiuld happen when you press psace
dont see the range of archers when pressing space
make the battle shorter the battle by 20 -40  percent and increase the effectines of routing/morale meahnics
shorcutct for foramtion should be usable in prebattle phase
Ai infrantry when tellinmg to charge shoudl porperly utiliye the ladders not just blantatly attack the gate
and the should waiut next to the ladder not just ram to the wall 

**Where it went:** all six notes are Part 1 of the phase 6 plan, `docs/plans/phase-6-notes-and-map.md` (Rulings 1-6):
left click marches and right click deselects on the map; ranges as zones you can see at the play distance; a unit stat
panel while Space is held; formation keys in deployment; battles 25-30 % shorter with routs that spread; Charge uses the
ladders with columns that wait in file at the foot. Part 2 of the same plan is Map depth (roadmap phase 6).
