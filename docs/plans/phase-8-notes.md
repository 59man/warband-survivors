# Phase 8 notes

## Task 3: Difficulty knobs (decisions only)

`CampaignData.AI_LEVELS[level]` now holds the decision knobs (`name` plus `attack_odds`, `camp_raids`, `flank`, `gather`,
`defend`, `reserve`, `focus`, `fit_skills`, `retreat_hero`); Normal reads every knob from the current `AI` constants, so
its code path is unchanged. `CampaignData.ai_level(state_or_level)` gives a level's knobs. `Campaign._base_setup` hands
the state's level to every battle side (`BattleSetup` side field `ai_level`, carried on `SimSide.ai_level`); `SideAI.knobs`
reads it, an absent level reading as normal. No knob names a resource (gold, income, troops, sight, knowledge).

Scripted campaigns, `tests/scripted_campaign.gd -- --seed=1 --size=medium --difficulty=X` (all ran to the turn cap, no
SCRIPT ERROR):

- easy:   `CAMPAIGN seed=1 difficulty=easy turns=81 result=none battles=0 fought=0 calculated=0 cities=0,1,2,-1,2,1,2,2,1 winner=-1 changes=51 took=humans:0,dead:26,dead:25 recruited=humans:16,dead:3776,dead:1924`
- normal: `CAMPAIGN seed=1 difficulty=normal turns=81 result=none battles=2 fought=0 calculated=2 cities=0,1,2,1,1,1,1,1,1 winner=-1 changes=37 took=humans:0,dead:21,dead:16 recruited=humans:16,dead:5872,dead:1020`
- hard:   `CAMPAIGN seed=1 difficulty=hard turns=81 result=none battles=0 fought=0 calculated=0 cities=0,1,2,-1,1,1,1,1,1 winner=-1 changes=14 took=humans:0,dead:9,dead:5 recruited=humans:16,dead:5836,dead:1020`

Easy changes the most and Hard the least in this run (fewer sieges, fewer cities taken); the numbers are first guesses
for Part 5 to tune. Focused tests: `--only=difficulty`, `--only=ai`, `--only=field_ai`, `--only=flank`, `--only=ai_heroes`,
`--only=campaign` (see the task report for the one pre-existing `--only=ai` failure, in `tests/test_raise_army.gd`).

## Part 2 Task 1: Bones and binding (the Dead's campaign economy)

The rules are data switches, as the plan asks: `CampaignData.ECONOMY.dead = { food = false, upkeep = false, bones = true,
binding = true }`, every Dead troop carries a `bones` price a man (its gold `cost` fell to about a third: Ghoul 8 -> 3,
Charger 30 -> 10, Hexer 20 -> 7, the mages and the Gravedigger with them), and `FACTION_BUILDINGS.dead` holds the Dead's
own graveyard (`bones_income` [0, 20, 40, 70], `binding` [0, 40, 80, 120], three levels, `place = true`) and its keep (the
base block with `binding` [0, 60, 120, 200]). `Campaign` gained `bones`, `bones_income`, `binding`, `bound` and
`bone_price`; `can_recruit` refuses with "Not enough bones" and "Binding full" (bones before gold, so the card names the
real reason); `recruit` takes the bones; `upkeep` is 0 for the troops of a faction whose economy has no upkeep and `_pay`
never deserts it; `feed` weighs nothing without the food rule; `apply_result` pays `BONES_PER_MAN` bones for every fall of
either side to every faction in the battle whose economy runs on bones; `_new_round` adds the graveyards' bones.
`CampaignState.create` / `Campaign.setup` start such a faction with `START_BONES` and `from_dict` fills a missing `bones`
with 0, so SAVE_VERSION stays 10. `support` itself keeps counting a faction's buildings' `support` lists (it is the
Humans' rule and their tests read it): a faction with no food rule has no use for it, and `feed` weighs nothing, so the
city screen shows its binding in place of both. The map and city bars show the ink bone icon (new `InkIcons` kind) with the store and
"binding n / cap" (red at the cap), the recruit cards show the bone price under the coin, `UiTheme.upkeep_tip` explains the
binding instead of the support, `CampaignHelp` gives a bones faction its own paragraph in place of the upkeep one, and the
map's building grid skips a foe's own building it has no cell for (a Dead graveyard seen by a Human). `CampaignAI` hires
within `can_recruit` (its per-batch price check counts the bones), wants a graveyard (`bones_income`) in `_wanted` and
never a farm (the food rule off), and `python tools/blender/buildings.py --only graveyard` made the graveyard's four
pictures.

### Measured: the Dead start far over their binding cap (for Task 4 to tune)

The plan's first-guess numbers leave a Dead faction unable to hire at the start of a real campaign: a Dead home city has
keep 2 (120 men bound, `CampaignData.HOME.dead`) while its garrison and army hold 700, and the fixed campaign's two cities
hold 1400 against 240. Three scripted campaigns with the person playing the Dead, no SCRIPT ERROR in any:
`--seed=1 --size=small --faction=dead` -> `turns=48 result=loss recruited=dead:0,humans:1072`; `--size=medium` ->
`turns=69 result=loss recruited=dead:0,humans:2028,humans:580`; `--size=large` -> `turns=81 result=none
recruited=dead:0,humans:1916,humans:1268,dead:340`. A Dead faction hires again only once it has been beaten down under
its cap (the large run's Dead rival: 340 men). The same cap is why a full Dead city (seven places: the six hiring
buildings, the market and now the graveyard) leaves no place for a smithy, so `_wanted`'s armour step comes to nothing for
them. Task 4 should raise the keep's and graveyard's `binding` numbers (or lower `CampaignData.HOME.dead`'s garrison and
army) so a new Dead campaign starts inside its cap. No other number was tuned here: they are the plan's, untouched.

Humans unchanged: `--seed=1 --size=medium` (the person the Humans) gives `recruited=humans:4,dead:2408,dead:440` where
before this part it was `recruited=humans:16,dead:5872,dead:1020` - the Humans' own economy is the same code path (their
`feed`, `support`, `upkeep`, `_desert`, the AI's building order: `test_bones` and the 17 `--only=upkeep` cases say so), but
the whole campaign plays differently now because the Dead no longer grow; a Humans-only campaign is what Review Focus 5
asks for and needs `--plan=` in the scripted campaign (not added here).

Focused tests, each in its own run, all failed=0: `--only=bones` (new file, 12 cases: the switches, the bones a man and
the reduced gold, 0 bones and one bone short, the cap and a graveyard's place in it, no upkeep and no desertion, a 40-fall
battle giving the Dead 20 bones and the Humans none, a graveyard's 20 a round and 70 at level 3, the Humans' own upkeep
and feed, the pictures, the icon and the help page), `--only=upkeep` 17, `--only=recruit` 10, `--only=city` 89,
`--only=campaign` 189, `--only=ai` 305, `--only=help` 22, `--only=no_key_hints` 7, plus `--only=faction_buildings` 4,
`--only=map_screen` 24, `--only=map_panel` 17, `--only=card` 10, `--only=promotion` 15, `--only=save` 6, `--only=camps` 9,
`--only=auto` 18, `--only=new_campaign` 8, `--only=generated` 12.

Old cases changed for the new economy, each with the reason in place: `test_upkeep` (the desertion cases run on a food
faction, the doubled-army loop skips a faction with no food rule, and the upkeep-per-cost ratio is not asked of a bones
troop), `test_campaign_ai` (the Dead's cases are given bones and, for the file, a lifted cap through the new
`T.wide_binding`; three cases became the Dead's own rule: its graveyard in place of a farm, the graveyard gating keep 3,
and the wall because a full city leaves no place for a smithy), `test_recruit_buildings` (its rich fixture starts the Dead
empty with bones), `test_campaign_regiments` (the Dead's upkeep is 0), `test_raise_army` (bones and the lifted cap;
this also clears the pre-existing `--only=ai` failure Part 1 noted), `test_faction_buildings` (it now saves and restores
the real blocks instead of erasing the Dead's, which would have leaked the graveyard away for every later file).

Screenshots of a Dead town: `build/shots/p8-2t1/dead_town.png` (`tests/render_city_shot.gd -- --city=2 --focus=graveyard
--gold=5000`: the bar reads a bone icon, "Bones 100" and a red "binding 1400 / 240" over a horde that is far over its cap,
and the Graveyard row with its detail reads "20 bones a turn, 40 bound troops" and Build level 1) and, from the campaign
shot (`--campaign-shot=build/shots/p8-2t1/dead --map=small --map-seed=3 --faction=dead`, the `--faction` flag added to
`game/main_menu.gd` and to `tests/scripted_campaign.gd`), `dead_city.png` (a town's own bar: "Bones 100", red
"binding 700 / 120"), `dead_city_panel.png` (every recruit card shows the coin and the gold price with the bone and its
bones under it), `dead_map.png` (the same store in the map bar) and `dead_help4.png` (the town page's bones paragraph).

Not this task, seen on the way: `tests/test_handover.gd` still asserts `CampaignData.SAVE_VERSION == 9` (line 410) where
Part 1 raised it to 10, so `--only=handover` fails that one case on this branch (31 run, 1 failed); left as it is.

## Part 2 Task 2: Fear and raising the fallen (battle)

The battle rules are unit fields, as the plan asks: `undead = true` on every Dead troop (immune to fear), `fear = 1.5` on
the Dead's infantry and its three heroes, `raise = { radius = 15.0, max = 30 }` on the Rot Cantor and the heroes, and
`GameData.FACTIONS.dead.raise_key = "swarm"`. Numbers (`GameData.FEAR_RADIUS := 12.0`, `RAISE_DELAY := 2.0`,
`RAISE_CHANCE := 0.5`, `RAISE_COLOUR`, `CampaignData.AUTO_RAISE_SHARE := 0.3`) are the plan's first guesses (design
Ruling 6). `GameData.fear_immune(d)` is the shared test (undead, called troops and engines, design Ruling 5).

`BattleSim._fear_step` runs on the bands' morale step (`step`, after `_morale_bands`, only when `morale_on`): every band
with `fear` takes that much morale a second from each living foe band with a man within `FEAR_RADIUS` of one of its men,
once a foe band however many men stand near, a hero's aura included. It is cheap: a band-centre broad pass, then the
exact man-to-man check only for the pairs that pass (the 3000-unit step cost in `test_sim_core` stays under its 19 ms
limit). `BattleSim._die` calls `_raise_fallen`: a living raiser of either side with room under its `raise.max` nearest the
spot (a band, or a hero by its own id) rolls `RAISE_CHANCE` through the sim's own rng, and the man rises `RAISE_DELAY` s
later (`_spawn_raises`, at the start of a step) as its side's `raise_key` troop, gathered per raiser into one band like
`_spawn_summons`; a `raise` event carries the spot. A `_raisers` flag (set on any raiser's spawn) keeps `_die` free of the
search in a battle with no raiser. `BattleResult.raised` per side counts the raised still living at the end;
`Campaign.apply_result` adds the winner's as a new regiment of its faction's `raise_key` to its first army (the loser's are
lost); `AutoResolve` estimates them as `min(its raisers' bands x max, fallen_foe x RAISE_CHANCE x AUTO_RAISE_SHARE)`.

The view draws a short green-grey ring where a raise event fired (`BattleView._show_raise`, the `_show_spell` ring path
factored into `_ring_at`, colour from data). The battle help's second field-rules page gained a FEAR and a RAISING
paragraph (numbers from data, the factions that carry the fields named from `FACTIONS`, never the literal "The Dead" that
`test_help_table` forbids). `tests/render_battle_shot.gd` gained `--raise` (a small battle with a Dead hero, the camera on
the first raise ring): `xvfb-run -a -s "-screen 0 1280x800x24" godot --path . -s tests/render_battle_shot.gd --
--out=build/shots/p8-2t2/raise.png --seconds=8 --distance=35 --raise` prints `RAISE at (164.8, 88.3) rings 1 t=9.4` and
writes the ring (green-grey, mid-melee) to `build/shots/p8-2t2/raise.png`.

### Scripted battles, before (f661cea) and after

- roster: `BATTLE preset=roster winner=1 time=189.3 ... step_avg=4.05 step_max=34.36 peak_units=1001` (before:
  `winner=0 time=274.0 step_avg=3.83 step_max=33.56 peak_units=1001`). Fear and raising make the Dead win this seed; the
  step cost is within noise. Task 4 tunes.
- last_stand: `BATTLE preset=last_stand winner=1 time=153.2 ... step_avg=5.75 step_max=29.43 peak_units=1401` (before:
  `step_avg=5.72 step_max=28.41 peak_units=1401`): waves battles have no morale, so no fear, and no raiser is in the
  preset: unchanged.

Seen while making the shot (for Task 4, not tuned here): in a field battle a Rot Cantor stands about 28 m behind the line
(`AI_MAGE_BEHIND`), so its 15 m `raise.radius` almost never reaches a fall (roster seed 1: 0 raises over 40 deaths). The
Dead's heroes are melee and do raise; the Rot Cantor's radius or its post is the number to look at if the owner wants it
to raise in the open.

Focused tests, each in its own run, all failed=0: `--only=dead_battle` (new file, 7 cases: the fields are data and the
immunity helper; a Ghoul band drains a foe band's morale and a Humans band does not, by the exact fear x the ten morale
steps; a Dead band next to a Dead band takes none; a Rot Cantor raises Swarm, count > 0 and <= max, deterministic for a
seed; a campaign win adds the raised Swarm regiment to the winner's army and the loser gains none; the setup carries the
faction's `raise_key`), `--only=morale` 53, `--only=band_morale` 9, `--only=mages` 32, `--only=auto` 18,
`--only=campaign` 189, `--only=help` 22, plus `--only=sim_core` 18, `--only=classes` 7, `--only=armour` 12,
`--only=hero_bonus` 5, `--only=battle_view` 12, `--only=effects` 14, `--only=presets` 4, `--only=bones` 12,
`--only=faction_buildings` 4, `--only=no_key_hints` 7.

Two old cases changed, each with the reason in place: `test_morale.test_crumble_ends` (the Ghoul's fear now breaks its
1-man foe before the crumble test ends, so the foe band's morale is made huge: the test is about crumble), and
`test_sim_core.test_events_report_deaths` (a man that routs off the field has a "fled" event, not a death, so the count
excludes `u.fled`). `test_sim_core`, `test_armour`, `test_hero_bonus` and `test_classes` keep their field/crossing hashes:
the field preset's armies are still out of `FEAR_RADIUS` for the steps those tests run.

`game/presets.gd`'s `_side` now sets `raise_key` from the faction (the interface's "from the faction"), so a quick battle
with a raiser raises too; the campaign sets it in `Campaign._base_setup`.

## Part 2 Task 3: tier 3, second choices and the bone catapult (content)

Every new block is data with first-guess numbers (design Ruling 6), no code names the Dead. `data/game_data.gd` gains six
troops and an engine: `bone_spear` (inf t2, `brace` and `vs cav 1.25`), `deathless_guard` (inf t3, `shield`, regiment 40),
`bone_crossbow` (rng t2, flat, `pierce 2`), `wight_archer` (rng t3, arc, reach 90), `ghoul_hound` (cav t2, speed 22),
`doom_rider` (cav t3, armour 3, charge 3.0) and `bone_catapult` (siege engine: `engine = true`, reach 120, dmg 4200 on a
structure, cost 90 gold and 30 bones, `recruit` workshop level 2). Each carries `bones`, `undead = true` and
`breaks = "crumble"`; the two infantry also carry `fear = 1.5` (as Task 2's Dead infantry). Each line now has two tier 2
choices like the Humans: `swarm.next = [ossuary_guard, bone_spear]`, `charger.next = [barrow_rider, ghoul_hound]`,
`shooter.next = [gravebow, bone_crossbow]`; the first choice of each line promotes to its new tier 3
(`ossuary_guard.next = [deathless_guard]`, `gravebow.next = [wight_archer]`, `barrow_rider.next = [doom_rider]`, `up` 60,
50, 70), the second choice is a leaf, as the Humans' Swordsman, Crossbowman and Outrider. `FACTIONS.dead.recruits` tier 4
is `[gravedigger, bone_catapult]`, so the Dead's siege workshop is now wanted to level 2 (the computer builds it with the
other hiring buildings, as the Humans' Mangonel workshop).

Icons reuse each line's base glyph (`ui/unit_icons.gd`): `skull_spear`, `skull_guard`, `ribbow_cross`, `ribbow_wight`,
`bonehorse_hound`, `bonehorse_doom`, `engine_bone` — a promotion line keeps one base picture (test_icons).

Models (`tools/blender/units.py`, the Dead's parts: bone, rag, barrow-iron/rust): a bone spear and shield; a heavy rust
guard with bone pauldron spikes and a glow slit; a bone-stocked crossbow; a hooded wight with a tall bone longbow; a gaunt
hound with a bone-ribbed spine; a barrow lord on a horned warhorse with a pennoned lance; and a bone-braced catapult with
a skull for its stone and a crew of two. `--variants 3` wrote looks for the five human-sized troops (the hound and the
catapult keep one, like the War-Hound and the Mangonel, `NO_VARIANTS`). `godot --headless --path . --import` then ran.

### Shot

`xvfb-run -a -s "-screen 0 1280x800x24" godot --path . -s tests/render_units_shot.gd --
--out=build/shots/dead_units.png` wrote the whole roster (372 units, err=0); the seven new models also got a close picture
of their own (`--keys=bone_spear,deathless_guard,bone_crossbow,wight_archer,ghoul_hound,doom_rider,bone_catapult` ->
`build/shots/p8-2t3/dead_new.png`, err=0) and a Cycles close render each (`build/preview/<key>_close.png`). Looked at:
every model is complete and readable, the bone palette (pale bone, grey-green rot, rust) shows, no missing parts. The
catapult reads as a stone-thrower with a skull in its cup; the hound as a dog, not a rider.

### Roster battle, before (7d1f3e8) and after

- roster: `BATTLE preset=roster winner=1 time=121.3 ... step_avg=5.16 step_max=29.25 peak_units=1001` (before:
  `winner=1 time=189.3 step_avg=4.05 step_max=34.36 peak_units=1001`). `ROSTER_DEAD` now holds every Dead type: the new
  ones added and `swarm` cut 354 -> 222, so the preset stays 1001 units with the Captain. The Dead win this seed, sooner;
  the step cost rose a little (more types on the field) but stayed inside the test's limit. Task 4 tunes.

Focused tests, each in its own run, all failed=0: `--only=unit_models` 13, `--only=promotion` 16, `--only=siege` 121,
`--only=army_builder` 17, `--only=icons` 4, plus `--only=traits` 9, `--only=recruit_buildings` 10, `--only=dead_battle` 7,
`--only=unit_stats` 26, `--only=mages` 32, `--only=groups` 13, `--only=campaign_ai` 55, `--only=faction_buildings` 4,
`--only=auto` 18, `--only=upkeep` 17, `--only=recruit` 10, `--only=no_key_hints` 7, `--only=save` 6.

Old cases changed for the new content, each with the reason in place: `test_promotion` (the pair count 21 -> 27; the
Dead computer promotes a Ghoul all the way up its line now: 200 men, the Deathless Guard; a new case promotes a Dead t2
to t3 at barracks 3), `test_traits` (the two new traited troops, `bone_spear` and `deathless_guard`), `test_recruit_buildings`
(the Dead's tier 4 list with the bone catapult), `test_unit_models` (`MUST_HAVE` and `VARIED` gain the five human-sized
new troops), `test_campaign_ai` (the Dead's siege workshop is now level 2 for the catapult, so the `builder` fixture and
the sanctum/workshop case read level 2). `test_upkeep` needed no change once `bone_catapult.upkeep` was set to the generic
engine 15 (the Dead pay no upkeep at all; the number is only for the stat panel and the test).

## Part 3 Task 1: the horde camp (the Beasts' campaign economy)

The plan file the task names, `docs/plans/phase-8-part3-beasts.md`, does not exist in the tree (only `phase-8-part1-framework.md`
and `phase-8-part2-dead.md` do); the task text was the spec. Its Global Constraints (Part 1's: no faction-key branch outside
`data/`, numbers in `data/`, one turn loop) and Review Focus 1 were followed.

The rules are data switches, as the plan asks. `CampaignData.ECONOMY.beasts = { food = false, horde = true, meat = true }`
(`horde` = the faction holds no towns and each army carries a camp; `meat` is its second store, read by Part 3's later
tasks; `food = false` means it eats no bread, so nothing starves it). `CampaignData.FACTION_BUILDINGS.beasts` is the camp
set: `den` (the core, `core = true`, a Keep's role, levels 1-3), `pens` (a Barracks' role, `promotes = true`, hires the
brute/war_hound/horn_caller and the colossus, and promotes), `run` (a Stable's role, the centaurs), `stone_pit` (a Siege
workshop's role, the rock thrower of Task 2) and `totem` (a Smithy's role, `armour`); every base building a camp does not
use (keep, barracks, stable, workshop, smithy, market, farm, wall, towers, range, sanctum) is removed, so
`buildings_of("beasts")` is the camp alone. `CampaignData.HOME.beasts` has `town = false` (Campaign.setup gives such a
faction its army and no town), an army (`brute 60, centaur 20, war_hound 20`) and gold 300; `CAPTAIN_NAMES.beasts` names
its leaders. `CAMP_GROWTH := 4` and `CAMP_LEVELS := [0, 20, 60]` (growth for camp level 1, 2, 3;
`CampaignData.camp_level`). The beast troops' own `recruit` buildings moved off the stand-ins to `pens`/`run`
(`data/game_data.gd`), the point the phase-7 comment left for phase 8.

The state: an army's `camp` (`CampaignState._default_camp`) is `{level = 1, buildings = {den = 1}, growth = 0,
encamped = false, building = {}}` for a faction whose economy has `horde`, `{}` for every other army; `from_dict` fills a
missing `camp`, so SAVE_VERSION stays 10 (no new save file). `Campaign` gained `is_horde(faction)`, `camp_of(army)`,
`encamp(army)` (an order: it ends the army's movement, `points = 0`, and sets `camp.encamped`; a march in `_walk` breaks
it), `can_recruit_camp`/`recruit_camp` (a full regiment joins the army, paid in gold as a town recruit; the camp must be
encamped, its building stand, the army have room under `ARMY_LIMIT` and the gold be there), and
`can_build_camp`/`start_build_camp` (one building at a time, turns counted only while encamped: `_new_round` grows every
encamped camp by `CAMP_GROWTH`, recomputes its level, and advances its building; the Den, the `core`, may be raised to the
camp's level, every other building to the Den's level). `_hires` was factored into `_hires_in(kind, buildings, key)` so a
town and a camp share it. `_check_over`: a faction with no town lives while any of its armies stands (Review Focus 1) and
is out only when its last army is; the win is now the last faction alive (a horde wins as the last one standing), so a
horde that owns no town does not hand the Humans an instant win at setup. A person's horde with no home town is out when
its last army is, its winner the largest survivor (`_strongest`).

Files beyond the task's list, each needed so a data change does not break an old case: `tests/test_recruit_buildings.gd`
(`test_every_hired_unit_names_its_building` reads the faction's own set now, not `CampaignData.BUILDINGS`: the camp
buildings are not in the base set), `game/presets.gd` and `game/army_builder.gd` (a quick battle can put the Beasts in the
defender's seat at a siege, and they have no `wall`/`towers` now: the town is dropped to no wall and their price is 0,
rather than a missing-block error).

Not this task, deferred: `FACTIONS.beasts.heroes` stays empty and `campaign = false` stays, so the three hero blocks
(`brood_chief`, `stone_seer`, `howl_mother`) and their models are not added here: adding them would break
`test_unit_models.test_beasts_models_exist` (it counts exactly ten Beasts types and every hero needs its own `_ss.glb`)
and `test_army_builder` ("the Beasts offer no hero type"), both wired in Task 4 with the models. The Beast `meat` store,
raiding and burning are later Part 3 tasks; the `meat` switch is data only for now.

Focused tests, each in its own run, all failed=0: `--only=horde` (new file, 8 cases: the switches and the camp set, a
horde starts with armies only and a camp, `encamp` ends movement and a march breaks it, a camp recruits only encamped and
at a standing building, the camp grows `CAMP_GROWTH` a turn and levels at `CAMP_LEVELS`, a horde lives while an army
lives and is out with none, a Humans campaign gives no army a camp), `--only=campaign` 189, `--only=setup` 5,
`--only=save` 6, plus the files the extra edits touch: `--only=recruit_buildings` 10, `--only=army_builder` 17,
`--only=beasts` 8, `--only=faction_buildings` 4. No scripted campaign was run (the beast AI reads no horde yet: Part 5);
the camps are exercised through the API and the round change.

## Part 3 Task 2: raid, burn, meat and starving (the Beasts' plunder economy)

The plan file named, `docs/plans/phase-8-part3-beasts.md`, is still not in the tree; the task text was the spec. Its
Global Constraints (Part 1's: no faction-key branch outside `data/`, numbers in `data/`, one turn loop, SAVE_VERSION 10
with defaults in `from_dict`) and Review Focus 2 and 3 were followed. Only the task's four files changed.

The numbers are data (`CampaignData`): `RAID_REACH := 3` cells, `RAID_GOLD := 60`, `RAID_MEAT := 40`,
`RAID_INCOME_CUT := 0.5`, `BURN_SHARE := 0.4`, `BURN_MEAT := 120`, `HORDE_EAT := 2.0` (meat per 100 men a turn),
`HORDE_STARVE := 0.1`, `CAMP_MEAT := 60`. First guesses (design Ruling 6): Task 4 tunes them with scripted campaigns.

The state: every faction now carries `meat` (0, like `bones`, for a kind whose economy has no `meat` switch; a save from
before it fills 0 in `from_dict`); every city carries `ruin` (false) and `raided_by` (-1), both filled in `add_city` and
in `from_dict` for an older save, so SAVE_VERSION stays 10.

`Campaign` gained the plunder rules, all keyed off `CampaignData.economy(kind).get("meat")`, never the faction:
`meat(faction)` (the store, like `bones`), `foe_town_near(cell, faction)` (the first town of another faction within
`RAID_REACH`, -1 none) and `in_foe_land(army)` (a horde's foe land, where it raids and eats free). `raid(army)` is an
order: the army must be a meat faction, have movement left (`points > 0`) and stand in foe land; it takes `RAID_GOLD`
gold and `RAID_MEAT` meat, marks the town `raided_by` this turn and spends the army's movement (`points = 0`). The town's
income falls by `RAID_INCOME_CUT` in `income` (per city, floored), and `_new_round` clears every `raided_by` after the
round's income is paid, so the mark lasts the one turn.

Town hand-off is now one function, `_claim(city, faction)`: a horde burns (`_burn`), any other faction takes
(`_take_city`). `_burn` gives `BURN_SHARE` of the town's `city_worth` (the gold cost of every level built, a new helper)
as gold and `BURN_MEAT` meat, then leaves it a neutral ruin: `owner = -1`, `ruin = true`, buildings, slots, gate,
garrison and siege gone. A ruin burnt again (a horde entering it) yields nothing (`first` gate) and stays a ruin, so a
horde never holds a town (Review Focus 3); any other faction entering it through `_claim` takes it, `_take_city` clears
`ruin`, and it can be rebuilt from the keep up. The three former `_take_city` sites (`_walk` on entering an empty town,
`_siege_round` when an undefended town falls, `apply_result` on a won assault) now call `_claim`.

Feeding: `_eat(faction)` runs each round for a meat faction after income, bones and refill. An army in foe land eats
free; every other army costs `HORDE_EAT` meat per 100 men (the faction's hungry armies together). With the meat in store
it is spent; without it the store goes to 0 and every hungry army loses `HORDE_STARVE` of each troop type, rounded up
but clamped to `men - 1`, so a stack of more than one man always keeps at least one and one starve tick can never wipe an
army (Review Focus 2). `_camp_loot` adds `CAMP_MEAT` to a meat faction that beats a camp (the result line "Meat: +n").

Focused tests, each in its own run, all failed=0: `--only=horde` 15 (the eight Part 3 Task 1 cases plus seven of this
task: a raid only in foe land and it ends the army's turn, a raid cuts the foe town's income by `RAID_INCOME_CUT` and the
mark clears with the round, `_burn` makes a ruin (owner -1, buildings, garrison and gate gone, `BURN_SHARE` of the worth
and `BURN_MEAT`), a ruin stays nobody's under a horde but another faction takes and rebuilds it, a horde in foe land eats
free while one at home with no meat starves but is never wiped, and a beaten camp gives `CAMP_MEAT`), `--only=camp` 198
(the campaign, camps and siege files), `--only=campaign` 189, `--only=upkeep` 17, plus `--only=save` 6 (the new faction
and city fields default in `from_dict`), `--only=camps` 9, `--only=bones` 15 and `--only=siege` 121. No scripted campaign
was run: the computer's horde still raids, burns and feeds nothing on its own (Task 4 reads the rules).

Not this task, for Task 4: the map and city screens show no Raid/Encamp button, no meat in the top bar and no ruin look
yet; `CampaignAI` does not encamp, raid or burn; and a fresh horde starts with 0 meat, so at home it starves on turn 1 and
must march to foe land or raid (a start-meat number is the thing to add here if the owner wants a gentler opening).

## Part 3 Task 3: beast sieges (the Colossus on gates, the rock thrower)

The plan file the task names, `docs/plans/phase-8-part3-beasts.md`, is still not in the tree; the task text was the spec.
Its Global Constraints (Part 1's: no faction-key branch outside `data/`, numbers in `data/`, one turn loop) and Review
Focus 4 and 5 were followed.

Numbers (`data/game_data.gd`): the Horned Colossus gained `gate_mult = 52.0`; a new `rock_thrower` (Beasts, `cls = siege`,
`sub = "engine"`, `engine`, `breaks_walls`, `hp` 220, `dmg` 5000 on a structure, `reach` 120 as the Mangonel's, `splash =
{ radius = 6.0, dmg = 180.0 }`, `attack_time` 8, `speed` 3, `cost` 260, `recruit = { building = "stone_pit", level = 1 }`),
added to `FACTIONS.beasts.recruits` with the colossus. The Colossus's charge blow on the gate is a large one-off (charge
2.5, x64.75 with BATTLE_PACE), so `gate_mult` was picked for the total time, not the sustained rate: 52 gives 180.4 s for a
level 1 gate, inside the ram's measured 150 to 210 s (the ram's own 193.6 s in the same run). Matching the ram's dps alone
(78) broke the gate in 90 s, twice as fast.

The sim (`sim/battle_sim.gd`, `sim/sim_unit.gd`): `SimUnit.splash` (`{}` for every troop but the rock thrower) and, at the
end of `_hit`, where a shooting engine's blow lands on its structure mark (`_engine_mark`'s section, tower or gate), a unit
with a non-empty `splash` calls the new `_splash(u, t.pos)`: every living man of either side whose edge is within
`splash.radius` of the landing point, ground, wall-top or ladder alike (`_ids_near`), takes `splash.dmg` through
`Combat.spell_damage` (as an area spell: the ground and the live effects count, never armour; own men near the mark are hit
too, so friendly fire is part of it). One `rock` event `{at, radius, by, side}` per shot for the view. The thrower's own
band stands out of range (its mark is its reach away), which `test_splash_spares_the_thrower` checks (Review Focus 4). The
thrower's `dmg` matches the Mangonel's (5000), so it breaks a level 1 section in the same 176.8 s.

`campaign/auto_resolve.gd`: `_rams` now counts only melee engines that break walls (`reach < RANGED_REACH`), so the
shooting, wall-breaking rock thrower is not double-counted as a ram and a Mangonel; `_mangonels` (engines that shoot)
counts it, so it takes `AUTO_MANGONEL_WALL` of the wall's worth and a computer horde siege does not stall (Review Focus 5).
Both read the fields (`engine`, `breaks_walls`, `reach`), never the key.

The view (`view/battle_view.gd`): the `rock` event draws a one-shot dust burst where the boulder lands, reusing the
Mangonel's shot tracer mesh (the same boulder, drawn as the shot's line) when it exists, else a small sphere made once and
reused; the burst frees itself on its `finished` signal (not `get_tree().create_timer`, which is null when `_show_rock`
runs before the view is in a tree — the dev shot script syncs from `_initialize`).

Files beyond the task's list, each needed so the task's own checks pass: `ui/unit_icons.gd` gained an `engine_rock` icon
(a frame and arm hurling a horned boulder; `InkIcons.has` fails without it and `--only=siege` runs `test_map_siege`, whose
`test_every_unit_has_an_icon` walks every troop), and `tests/render_battle_shot.gd` gained `--rocks=N` (N rock throwers on
the siege attacker, as `--mangonels`) and `--rock` (step on until the first boulder lands and look at its dust burst).

Focused tests, each in its own run: `--only=rock` (new file, 8 cases: the block, a rock thrower breaks a wall section
with `rock` events, the splash hurts the men on the wall-top, it hits both sides, it spares the thrower's own band at
range, the Colossus breaks the gate in a ram's time, auto-resolve counts it like a Mangonel and not a ram, the same seed
gives the same `state_hash`) passed 8; `--only=breach` 17, `--only=towers` 19, `--only=auto` 18, `--only=map_siege` 16,
all failed=0, and `--only=siege` 121. (An earlier `--only=siege` run failed only
`test_siege.gd::test_step_cost_siege_2000`, 16.1 ms against its 16.0 bar; it is load-bound, not this change: with the
`_splash` call disabled by hand the same test measured 16.96 ms under a load average near 9 (other agent runs active), and
the siege preset has no splash unit; a later run under lighter load passed at 15.5 ms.) One scripted siege battle,
`tests/scripted_battle.gd -- --preset=siege` (winner 0 at 133.1 s, no SCRIPT ERROR), ran clean; the preset's armies are
fixed (Humans against the Dead) and the script has no builder flag, so a Beasts attacker is not possible there — the Beasts
attack is exercised in `tests/test_rock_thrower.gd` and in the shot below.

The shot, `build/shots/p8p3_rock_siege.png` (xvfb, `render_battle_shot.gd --preset=siege --rocks=2 --rock --watch
--towers=0 --seconds=15 --distance=55`): two boulders land on the wall at (176, 70.5) with their dust bursts and the two
tracer lines, the camera on the landing point. What could not be finished here: the rock thrower has no model yet
(`assets/models/rock_thrower_ss.glb`), so the two throwers themselves are invisible in the shot and `UnitRenderer` logs
"no model mesh for unit key 'rock_thrower'"; the model is Task 4 (`tools/blender/units.py`). The icon is drawn (above).

Not this task, for Task 4: `tests/test_beasts.gd` still asserts the old roster (exactly ten Beasts types, `f.recruits`
without the rock thrower, no Beasts troop of `cls == "siege"`), so it fails until the Beasts' hero and model work updates
it; the Beasts' `campaign = false` stays, so they are not yet a campaign faction and the computer does not yet build or
use a rock thrower.

## Part 3 Task 4: content, screens and the Beasts made playable

The plan file named, `docs/plans/phase-8-part3-beasts.md`, is still not in the tree; the task text was the spec. Its
Global Constraints (Part 1's: no faction-key branch outside `data/`, numbers in `data/`, one turn loop, SAVE_VERSION 10
with defaults in `from_dict`) held. A previous run had stopped mid-task (commit `wip: Beast heroes and icons`): it had
added the three hero blocks and their ink icons, removed `FACTIONS.beasts.campaign`, and left a parse error in
`ui/unit_icons.gd` (`_giant` called with the new `d` parameter but declared without it) that broke every screen; fixed
here. The rest is this task.

**Heroes and models.** `GameData.UNITS` gains `brood_chief` (cav, war_horn), `stone_seer` (inf, hold_the_line) and
`howl_mother` (inf, war_cry), their `skill_weights` from the existing HERO_SKILLS, and `FACTIONS.beasts.heroes` lists
them with `brood_chief` first. `tools/blender/units.py` gains the four models (a `boulder` helper and a `stone` material
for the Beast palette): a hulking horned rock thrower with a stone overhead and a sling of spares, a centaur Brood Chief
with a boar-hide and a torn banner, a hoof-legged Stone Seer with a stone-crowned staff, and a Howl Mother with a
wolf-hide cloak and a bone cleaver. Built with the documented two runs (`--only ...` then `--single-surface`) and
`godot --headless --path . --import`.

**The screens.** `ui/city_screen.gd` gained a camp mode (`open_camp`/`is_camp`): the town paths are untouched (a camp
builds its own rows from `_building_set()` and hires its own troops), all through one set of dispatch helpers
(`_can_build` / `_do_build` / `_can_recruit` / `_do_recruit`, and `_ct`), so no rule branches on the faction key. `ui/map_screen.gd`
gained Encamp, Raid and Open camp plates for an own horde army and a meat line in the top bar for a meat faction (a new
`meat` ink icon in `ui/ink_icons.gd`); `game/campaign_scene.gd` wires `camp_opened` to `CityScreen.open_camp`.
`view/map_view.gd` draws an encamped army's camp (a ring of tents and a bone-skulled totem) and a burned town as a ruin.
`ui/campaign_help.gd` gives a horde faction its own help page (built from the data: the camp set, RAID_*, BURN_*,
HORDE_EAT, HORDE_STARVE). Numbers and the Encamp / Raid / Open camp buttons are in `docs/decisions.md`.

**The computer horde.** `CampaignAI._horde_turn` runs when `CampaignData.economy(kind).horde` (never the faction key):
each army marches at a known target within `HORDE_NEAR` (2 turns; a town it beats is burned on the way in), else raids
the foe land it knows (`_horde_raid`, gated on a town it has seen: the fog holds), else marches for foe land while its
meat is under `HORDE_MEAT_LOW` (80), else encamps and builds/hires in its camp (`_horde_build` / `_horde_recruit` /
`_camp_wants`). `HORDE_NEAR` is new in `data/campaign_data.gd` (`HORDE_MEAT_LOW` was the previous run's).

**Tests updated for the new content**, each with the reason in place: `test_beasts.gd` (the roster is fourteen types,
`campaign` true, the rock thrower in the hired list, the class check allows the siege engine; the campaign-faction
case names the Beasts now, not the Cult), `test_unit_models.gd` (fourteen Beasts models), `test_army_builder.gd` (the
Beasts offer their three heroes now), `test_horde.gd` (`test_humans_unchanged`: only a horde army carries a camp, since
a generated map may now hold a Beasts rival). New `tests/test_ai_horde.gd`: `test_ai_horde_recruits` (a far cell so
there is nothing to march at: the camp raises the Pens and hires within 20 turns), `test_ai_horde_raids_seen_towns_only`
(no raid on a town it has never seen, a raid on RAID_GOLD/RAID_MEAT once it has), `test_ai_horde_burns_a_town` (an
undefended neutral town becomes a ruin).

Focused tests, each in its own run (see the report for the exact lines). **Not** run here (the task's memory rules: one
suite at a time; another run was active): the full self-check, which Task 5 runs.

What could not be finished in Task 3 and is done here: the rock thrower's model (the Task 3 shot drew it invisible and
`UnitRenderer` logged "no model mesh for unit key 'rock_thrower'").



## Part 4: the Cult (converts), 2026-12-15 / 16

Built by Claude tier-careful agents (OpenRouter credit was out). Task 1 (`2d2f079`, review fix `250aa86`): the converts
economy and the Cult's building set, home, captain names. The review found "own land" meant only "not in foe land", so open
country counted; now an army must stand within `RAID_REACH` of an own town (`own_town_near`). Task 2 (`600eac7`): three heroes
with two new effect kinds (`spell_power`, `summon_max`: summons have no lifetime in the data, so "summons last longer"
became one more kept alive), screens, help, the computer's `place_converts`, a scripted Cult campaign in the self-check, two
Cult rivals so a five-faction map holds every kind. The help's regiment list now names only the viewed faction's hires, so
the page fits at 1280x800. Controller fixes (`de0539a`): the town plan called `CityScreen.picture` without the faction
kind, so the Cult's own buildings crashed it (`levels` on an empty block) and had no pictures; the four now reuse their
role's drawing in `tools/blender/buildings.py` (stand-ins for Part 5), and `test_city_screen` checks every campaign
faction's set. A long hero name in the map panel now ends in "..." before its level.
Full self-check `build/sc_p8p4t2.log`: 1542/0, exit 0. The scripted Cult campaign (small, seed 1) is lost on turn 48 after
the bot recruited 6 men and took no town: the scripted bot does not hire well with the Cult's gold, like the Beasts' bot
(recruited 100). The computer Cult on the large map took 34 towns, so the AI side works; the person bot is for Part 5's
smarter AI. Medium and large Humans runs still fight no battles in 81 turns, as before Part 4.


## Part 5 Task 3: the smarter computer (Hard), 2026-12-16

Part 1 Task 3 had built gather, defend, reserve, focus, fit_skills and retreat_hero, so this task added only what was
missing, in the same `AI_LEVELS` table (easy and normal keep today's values): `weak_bias` (a town's odds count to the power
1 + 0.5, through `known_city` only, so fog is respected), `flank_engaged` (0.1 of the infantry in contact sends the riders),
`clump` (a mage's area spell goes at the foe group covering the most foes and fewest own men, `BattleSim._clump_foe`),
`ability_bands` (the Captain uses a ready ability when 3 foe bands are within `AI_ABILITY_NEAR`), `patient` (see below).
Measured on the mirror preset, Hard on each side in turn, 10 seeds = 20 battles (own throwaway script):
- the Part 1 knobs `reserve` + `focus` LOSE the mirror (Hard wins 8/20, 10/20 with `focus` off): the cause was `focus` also
  sending the ranged bands (`_aim` on the back places) into the melee, so those two calls in `_field` are gone (a Part 1
  behaviour change, Hard only; `focus` still shares one melee target). A sharper focus (weakest band within a reach of the
  nearest) changed nothing and was dropped.
- `patient` (at even odds the attacker holds and shoots until the stall rule closes) is the knob that wins: Hard 14 to 15
  of 20 (the committed test, 10 seeds with Hard on alternate sides: 7/10 at the end; 20 seeds with the ranged-focus lines off 29/40).
Honest note: the mirror is symmetric armies, so it only shows the battle plan, not the campaign knobs (`weak_bias`,
`gather`, `defend`), which `test_hard_ai` / `test_difficulty` check as unit cases.
`test_normal_unchanged` is the script itself: `godot --headless --path . -s tests/scripted_campaign.gd -- --seed=1
--size=medium` at Normal before and after is identical:
`CAMPAIGN seed=1 difficulty=normal turns=81 result=none battles=0 fought=0 calculated=0 cities=0,1,-1,-1,-1,1,1,-1 winner=-1 changes=4 took=humans:0,dead:3,beasts:0 recruited=humans:16,dead:6144,beasts:40`
Easy: `... turns=55 result=loss battles=3 fought=1 calculated=2 cities=1,1,-1,1,1,1,1,1 winner=1 ... recruited=humans:0,dead:7296,beasts:80`
Hard: `... turns=81 result=none battles=0 ... cities=0,1,-1,-1,-1,1,-1,1 winner=-1 changes=4 ... recruited=humans:16,dead:6204,beasts:40`
## Part 5: auto-resolve re-fit, 2026-12-16

See `docs/decisions.md` "Phase 8 Part 5: auto-resolve re-fit". Short: the loser drift (AUTO_LOSER 0.507) was the Dead's fear
making the beaten flee alive (fought loser loss 0.52 -> 0.18), fixed with `AUTO_ROUT_KEEP` 0.85 and a fear term
(`AUTO_FEAR` 16, `AutoResolve._fear_of`); AUTO 23/24, HOLDOUT 29/32, ROSTER 5/8, LOSER 0.122. SIEGE stays 14/24 (target 18
missed: it conflicts with HOLDOUT on the gate and tower weights; battle-pace drift, not Part 2). Raise share unchecked.
