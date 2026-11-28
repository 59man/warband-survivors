# Phase 7 notes (Roster)

## Task 0: Worktree and baselines (main session, 2026-11-26)

Branch `phase-7` from `main` (f680c89), worktree `.claude/worktrees/phase-7`; model tasks in `p7-t7` / `p7-t8`.
- Frame time: `tests/scripted_battle.gd -- --preset=field --seed=1 --size=1.99 --profile`, measured alone (no other Godot
  process): step_avg 12.33 and 12.47 ms (peak 1988 units; PROFILE think 8.4, move 2.8, grid 0.8, orders 0.4). **Baseline
  12.4 ms, limit +10 % = 13.6 ms.** (A run beside nine others gave 13.63: measure alone.)
- Durations, size 1, seed 1: mirror 142.8 s, field 69.4 s, siege 151.3 s, defence 900.0 s (time limit, defender holds).
- `tests/auto_resolve_check.gd`: AUTO 23/24 loss_err 0.171; AUTO_HOLDOUT 29/32 loss_err 0.177; AUTO_SIEGE 14/24 loss_err
  0.226 (missed since the battle pace, as before); AUTO_LOSER loser_err 0.134.
- `tests/siege_balance.gd` (ladders 0): walls_hold 5/5, gate_time 5/5 with no gate break in 900 s (missed, as before),
  no_walls 0/5.
- `tests/scripted_campaign.gd -- --seed=1`: turns=7 result=loss winner=1 (the Dead take the bot's home);
  `--size=medium --map-seed=1`: turns=38 result=loss winner=1.
- `BattleSim.state_hash()` after 600 steps, seed 1, size 1 (`Presets.make(name, 1)`), for Task 1's equality test:
  skirmish 1801860059, last_stand 2598739633, mirror 1487702040, field 1497786011, siege 1262627781, defence 154240179,
  crossing 1077944523.


## Task 8: Models: the Dead's new types, building pictures

Built in worktree `p7-t8`; all new code is appended (units.py: one block before `main()`, buildings.py: new parts before
`BUILDINGS`), so it merges beside Task 7's `units.py` additions.

- **Models** (`tools/blender/units.py`, `side` "enemy" as the old Dead): `ossuary_guard` (rusted mail with ribs showing,
  skull under a rust kettle, big shield with the team face and a nailed skull), `gravebow` (rag-wrapped skeleton in a coif,
  tall bone-limbed bow, bone-fletched quiver, team mantle), `barrow_rider` (rotting warhorse in team barding, rust chanfron,
  horns, rider in rust plate with a bone-antlered great helm, pennoned lance, shield; built from `horse`, `seat`, `polearm`,
  `shield_heater`), `corpse_candle` (shrouded corpse, crown of five candles, a tall pole with a brazier of grave-fire),
  `rot_cantor` (stooped robe, tall bone mitre, swinging censer with green reek, a book of curses), `gravedigger` (smock
  with a team yoke, floppy cap, sack of bones, rusted spade). Shared parts everywhere; new parts only `candle`, `censer`,
  `shovel` (Ruling 21 allowed lantern, censer, crossbow, halberd, ram; the candle and the spade stand in for the
  "lantern on a pole" and the sapper's tool). Heights: 1.8 to 2.7 m (spear, bow, pole and sword included), 440 to 1140 triangles.
- **Colour**: from above in the game camera the Dead's armour reads dark (as the Spearman's does); the team colour shows on
  the shield face, mantle, tabard or yoke of every new type, the glow of the candle and the brazier picks out the two
  mages. The kettle of the Ossuary Guard is rust (brown from above) so he is not mistaken for a Spearman's grey.
- **Pictures** (`tools/blender/buildings.py`): `sanctum` levels 0 to 2 (a chapel with a bell tower in a fenced graveyard,
  level 2 a cross-shaped church with a taller spire, candle stands and an ossuary heap), `workshop` levels 0 to 2 (a
  timber hall with a hoist and forge chimney, a ram under a pitched hide roof with its iron head out at the front, logs and
  ladders; level 2 two halls and a mangonel), `barracks` level 3 (a third wing closing the yard, a tower, more racks and
  banners, a palisade). One building for every faction, as Ruling 14. Barracks levels 0 to 2 were rendered again (the frame
  now spans three levels); they come out almost the same as before. `ui/ink.gd` marks: a candle for the sanctum, a cart
  wheel for the workshop (`Ink.building`; the town screen draws the 512 px pictures, the marks are for the ink shot and
  any plain-house use).
- **Tests**: `tests/test_unit_models.gd` (new, shared file with Task 7): `test_dead_models_exist` (the six keys: `_ss.glb`
  loads, one mesh with one surface, 1.4 to 3.2 m high, the plain `.glb` exists) and `test_dead_building_pictures_exist`.
  Task 6 switches the key list to `GameData.UNITS`.
- **Dev tools**: `tests/render_units_shot.gd` gained `--keys=a,b,c` (only those kinds, one row each; a key not yet in
  `GameData.UNITS` is drawn with the Recruit's numbers), `tests/render_ink_shot.gd` shows sanctum and workshop in its
  building row (spacing narrowed to fit seven kinds). Pictures: `build/shots/p7t8_units.png`, `p7t8_units_action.png`,
  `p7t8_new6.png`, `p7t8_buildings_sheet.png`, `p7t8_nw.png`, `p7t8_ink_marks.png`.
- **Build order note**: `units.py` needs two runs per key, `--no-render` (the plain `.glb`) and `--single-surface` (`_ss.glb`,
  the one the game draws), then `godot --headless --path . --import`.

Per task: what was built, what differs from `docs/plans/phase-7-roster.md`, evidence. Each task appends its own section.

## Task 7: Models: the Humans' new types

**Built** (`tools/blender/units.py`, `assets/models/<key>.glb` and `<key>_ss.glb` for swordsman, halberdier, crossbowman,
longbowman, outrider, knight, lamp_sister, chaplain, ram). Built with
`blender -b -P tools/blender/units.py -- --only <keys> --no-render` and the same with `--single-surface`; the ten old
models came out byte-identical (git shows no change to them).

- Shared parts only for the bodies (`legs`, `torso`, `padded_torso`, `skirt`, `tabard`, `arm`, `kettle`, `cap`, `hood`,
  `shield_round`, `shield_heater`, `sword`, `bow`, `quiver`, `horse`, `barrel_cloth`, `seat`, `polearm`). New parts, as
  Ruling 21 allows: `polearm(head="halberd")` (spike, axe blade, beak), `crossbow`, `lantern` + `lantern_pole`, `censer`,
  `wheel`, and a new palette entry `lamp` (warm emissive amber; the Dead's `glow` stays green).
- Swordsman: mail, steel greaves, round team shield, sword raised. Halberdier: steel cuirass, both pauldrons, plume,
  long tabard, two-handed halberd. Crossbowman: leather and mail, crossbow at the shoulder, bolt case. Longbowman: leather
  jerkin, bare cap with a feather, team mantle, a 1.95 m bow, six arrows on the back. Outrider: light horse at the gallop,
  hood, sabre up, buckler, team cloak streaming back. Knight: heavy rider on a horse with steel chest and chanfron, team
  trapper behind, tall plumes, bigger shield, longer lance (model scale 1.05). Lamp Sister: plain wool robe, team hood and
  mantle, lantern on a pole. Chaplain: dark cassock, mail, steel cap, long team surcoat and cape, a censer on chains, a
  book. Ram: roofed shed on four wheels, the roof hide in the team colour, a beam on chains with an iron ram's head, a
  crew of two (padded jack, team tabard) pushing at the rear bar.
- Team colour from above: after the first look the halberdier, crossbowman and chaplain got a short team mantle (their
  tabards alone read too thin from above); every new model now shows team on a shield, hood, mantle, cloak, trapper or roof.

**Differs from the plan**
- `tests/test_unit_models.gd` also has a third test (`test_every_unit_key_has_a_model`, every non-structure `UNITS` key has
  its `_ss.glb`); it is green today because the ten old keys have theirs and `UNITS` has no new keys yet. It already
  reads `UNITS`, so Task 6 only has to drop the `HUMANS_NEW` tests when it adds the keys (the first two then duplicate it).
- `tests/render_units_shot.gd` draws models that `GameData.UNITS` does not know yet (`NEW_MODELS`, each with a stand-in
  `UNITS` key for the stats; the key of the unit is the model key). With more than ten kinds it uses two columns, two
  blue and two red units per kind, and one per side for the ram (6 m long). Once Task 6 adds the keys to `UNITS` the
  stand-ins are ignored for them and `NEW_MODELS` can go.
- The ram is 5.9 m long with its crew, 2.5 m high and 2.3 m wide (a real siege shed is this big). Its size, and the sim
  radius Task 5 gives it, can be traded off later by scaling `m.scale` in `ram()`; the crew scales with it.
- The ram's crew is part of the one mesh (no separate crew units), as the plan says.

**Evidence** (screenshots under `build/shots/`, not committed)
- `build/shots/p7t7_units.png` and `build/shots/p7t7_units_action.png` (1280x800): old ten on the left, the new nine
  (swordsman, halberdier, crossbowman, longbowman, outrider, knight, lamp sister, chaplain, ram top to bottom) on the right.
  Looked at: foot types are the same height as the old ones; the halberd, bow and lance reach past the body as the
  spear does; both riders are readable as horse types and the knight's blue trapper and steel chest set it apart from the
  outrider's streaming cloak; the Lamp Sister's lantern glows; the ram reads as a roofed engine with the team-coloured roof.
- Blender close-ups in `build/preview/` (`<key>_close.png`, `_side.png`, `_top.png`).
- Build output: tris per model (swordsman 604, halberdier 632, crossbowman 690, longbowman 586, outrider 900, knight 1178,
  lamp_sister 438, chaplain 660, ram 2168).
- `godot --headless --path . -s tests/run.gd -- --only=test_unit_models`: `TESTS passed=3 failed=0`.
- `tools/selfcheck_logged.sh build/sc_p7t7.log`: `TESTS passed=1049 failed=0`, seven scripted battles and the campaign
  line as before, last line `exit=0`.

## Task 1: Classes as data

**Built** (worktree `p7-t1`):
- `GameData.CLASSES` (Ruling 3): `inf`, `rng`, `cav`, `mage`, `siege`, each with `name`, `place` (front / back / flank /
  rear), `behind` (mage `AI_MAGE_BEHIND` 4 m, siege `AI_SIEGE_BEHIND` 12 m), follow `offset` (and `flank` for riders),
  default `slot` (1, 2, 3, 5, 6; `GROUP_ALL_SLOT` 4), siege `post`, `walls`, `climbs`. `GROUPS`, `GROUP_NAMES`,
  `DEFAULT_POSTS`, `WALL_GROUPS`, `STAIR_GROUPS`, `CLIMB_GROUPS` are built from it (read-only `static var`s: a GDScript
  `const` cannot call a function). `FORMATION` is gone: `Formations` reads `CLASSES[g].offset` / `flank`. Helpers
  `class_of_place(place)`, `place_of(cls)`, `default_slots()`.
- `BEATS` as lists (Ruling 4): infantry beats cavalry; cavalry beats ranged, mages and siege; ranged beats infantry; mages
  and siege beat nobody. `Combat.hit_multiplier` checks the lists.
- `BattleSim.place_ids(side, place)` (as `group_ids`, over the place's classes). `SideAI` stands classes by place: the line
  is `place_ids("front")`, the riders `place_ids("flank")`, and `_hold_back` holds every "back" and "rear" class at the
  ranged point, each its own band `behind` metres further back (ranged 0, so their call is the old one). Siege
  `_attack` orders the front + flank classes, then the back classes, as it did inf + cav, then rng. Every "inf" / "rng" /
  "cav" literal in `side_ai.gd` is now a place lookup.
- `Battle.group_slots` start as `GameData.default_slots()`: 1 Infantry, 2 Ranged, 3 Cavalry, 4 All, 5 Mages, 6 Siege
  (5 and 6 have no men yet, so they show no card and select nothing).
- `UnitStats.rows`: a "Dmg vs" row per class in the lists, so a rider shows "+ vs Ranged / Mages / Siege" (16 rows, the
  longest troop card now; new test `test_rider_card_fits_above_the_command_bar` checks it fits at 1280x800 above the plates).
- Battle help: the group list comes from `default_slots()` ("5 Mages, 6 Siege" added); the counter line reads
  "Infantry beats Cavalry beats Ranged beats Infantry; Cavalry also beats Mages and Siege".

**Differs from the plan**
- `FORMATION` was removed rather than rebuilt (its two fields live in `CLASSES`).
- Class rules that are not positions keep their literals for the tasks that own them: `combat.gd` "cav" charge mods
  and "inf" braced (Task 3 traits), `battle_sim.gd` `_is_rng` and `CAV_PREFERS_RANGED` (Task 4), "cav_speed"; the help's
  best cavalry charge; the dev shot picks in `battle.gd`. `AI_CLASS_DPS` / `AUTO_*_CLASS_DPS` have no mage/siege weights
  yet (Task 11).
- Tests that looped `GameData.GROUPS` and expected an order for every group now loop only groups with men
  (`test_battle_scene`, `test_field_ai`); `test_stairs` checks membership instead of the exact old list order (the
  derived list is in `CLASSES` order).

**Evidence**
- `tests/test_classes.gd` (red first: the script did not load without `CLASSES`; then `TESTS passed=7 failed=0`): every
  troop's `cls` is a class, the class table, the derived constants hold the old literals for the old classes,
  `class_of_place`, `hit_multiplier` for every class pair (and the hero) against Ruling 4, and every preset's `state_hash`
  after 600 steps at seed 1 equal to Task 0: skirmish 1801860059, last_stand 2598739633, mirror 1487702040, field
  1497786011, siege 1262627781, defence 154240179, crossing 1077944523 (the same numbers re-measured on the unchanged code
  first, so the test reads them the way Task 0 took them).
- Frame time, alone: `tests/scripted_battle.gd -- --preset=field --seed=1 --size=1.99 --profile` step_avg 12.52 and 12.50 ms
  (baseline 12.4, limit 13.6; PROFILE think 8.5, move 2.8, grid 0.8, orders 0.4 as before).
- `tools/selfcheck_logged.sh build/sc_p7t1.log`: `TESTS passed=1059 failed=0`, the seven scripted battles with the same
  winners and times as Task 0 (mirror 142.8 s, field 69.4 s, siege 151.3 s, defence 900.0 s), the campaign line as before
  (turns=7 result=loss winner=1), last line `exit=0`.

## Task 2: Effects and hero abilities as data

**Built** (worktree `p7-t2`):
- `GameData.EFFECTS` (`time`, `attack_speed`, `dmg`, `dmg_taken`, `armour`, `speed`, `reach`, `morale_loss`; `war_cry` = time 5,
  attack_speed 2) and `GameData.ABILITIES` (`war_cry` = name, icon, radius 20, wait 20, effect, `desc`); the hero block has
  `abilities = ["war_cry"]`. `WAR_CRY_TIME / RADIUS / WAIT` are gone. Helpers `effect_product` / `effect_sum` (an optional
  `table` argument lets a test use a made-up table), `abilities_of(key)`, `hero_abilities()`.
- `SimUnit.fx` (key to seconds left, one entry per kind) and the cached multipliers `fx_attack` (1 / attack_speed), `fx_dmg`,
  `fx_taken`, `fx_armour`, `fx_speed`, `fx_reach`, `fx_morale`, recomputed by `refresh_fx()`. `BattleSim.apply_effect(u, key)`
  (new kind added, same kind refreshed, never stacks, `_set_mods` re-run), `_fx_step()` at the start of every step (only
  carriers, kept in id order; an effect ends on the step its time is up; the dead drop out), `use_ability(side, k := 0)`,
  `ability_wait(side, k)`; `SimSide.ability_waits` replaces `ability_wait` (one wait per ability). `_hit` reads `fx_attack`,
  `Combat.damage` reads `fx_dmg`, `fx_taken` and `fx_armour`, `_set_mods` reads `fx_speed` / `fx_reach`, `_shake` and the
  outnumber drain read `fx_morale`. `u.buff_time` is gone.
- UI: the command bar's ability plate (icon, tooltip, cool-down scale) and the top bar's glyph and tooltip come from the
  human Captain's first ability (`BattleHud._ability`; they start from `GameData.hero_abilities()[0]`); the help page lists
  every hero ability as `name: desc` (`ABILITIES[].desc`, the same words as before). `Battle.run_order(&"ability")` still
  calls `use_ability(human)` (ability 0): one plate and one key, as Ruling 11 says (the Captain keeps one ability).
- or-agent (deepseek/deepseek-v4.1-flash, about 0.2 cent) wrote the `EFFECTS` / `ABILITIES` blocks, the hero `abilities` line,
  the two helpers and the first version of `tests/test_effects.gd` (four helper / data tests). Both came out right at the first
  try (checked with `git diff`; the test file only needed the formatter and a `var inside: bool` fix in my later tests). The
  sim code, the UI, the `table` argument and the sim tests are mine.

**Differs from the plan**
- The morale aura radius was `WAR_CRY_RADIUS` (20 m) by coincidence of use; it is now `MORALE.hero_aura_radius` 20.0, so the
  aura no longer depends on an ability. `Battle.range_rings` and two tests read it there.
- A bug of the old code goes: a tower on the Captain's side within the war cry radius got `buff_time = 5` but `_update_tower`
  never counted it down, so that tower shot twice as fast for ever. Towers now carry the effect for 5 s like everyone. Only a
  person's defending Captain can trigger it (the computer never uses the cry), so no preset hash moves.
- Effect times run on the repeated float subtraction of the old `buff_time`: 5 s ends on the 151st step (150 x 1/30 is a hair
  under 5), exactly as before (the test computes it the same way).
- The effect rules for spells (Task 4) are not in this task: only `war_cry` exists as an effect, so "each effect field changes
  exactly its stat" is tested on a made-up table through the helpers, and the sim reads of the multipliers are covered by the
  war cry (`attack_speed`) plus the identity of every hash.

**Evidence**
- War cry hash, recorded on the unchanged code first (side 0 uses the cry at steps 100, 140 (not ready), 800, side 1 at 400,
  1300 steps, preset seed 1 size 1): last_stand 279666267, field 512137972 (mirror has no Captain). After the change the same
  script gives the same two numbers (`tests/test_effects.gd::test_war_cry_hash_equals_before_the_change`, which holds them).
  The seven preset hashes after 600 steps (`tests/test_classes.gd`) are unchanged.
- `tests/test_effects.gd` `TESTS passed=12 failed=0`: effect fields, no stacking on refresh, expiry on the due step, a dead unit
  leaves `_fx_units`, id order, the war cry as before (attack time x0.5, radius, 20 s wait, one wait per ability), same seed
  twice. Also `test_orders`, `test_command_bar`, `test_top_bar_text`, `test_morale`, `test_battle_scene`, `test_classes` green.
- Frame time alone (a headless editor for the LSP was running): `--preset=field --seed=1 --size=1.99 --profile` step_avg 12.32
  and 12.52 ms (baseline 12.4, limit 13.6).
- Screenshot `build/shots/p7t2_15s.png` and `p7t2_tooltip.png` (1280x800): the command bar with the horn plate after the
  formation plates, and the top bar showing "ready" beside the horn.
- `tools/selfcheck_logged.sh build/sc_p7t2.log`: `TESTS passed=1071 failed=0`, the seven scripted battles with the winners and
  times of Task 0 (mirror 142.8 s, field 69.4 s, siege 151.3 s, defence 900.0 s), the campaign line as before (turns=7
  result=loss winner=1), last line `exit=0`. (The first run found `BattleHud._ability` assigning an untyped array to an
  `Array[Dictionary]`, four `test_deploy_shapes` failures; fixed, `test_deploy_shapes` green, the full run restarted.)

## Task 3: Troop traits

**Built** (worktree `p7-t3`):
- Data (`GameData.UNITS`): `sub` and `tier` on every troop (recruit levy 1, spearman spear 2, hunter bow 1, archer bow 2,
  squire horse 1, rider heavy 2; the Dead: swarm swarm 1, charger horse 1, shooter bolt 1; Task 6 may rename the Dead's),
  the Spearman gets `brace = true` and `vs = { cav = 1.25 }`. New `GameData.SHIELD_RANGED_IN` 0.6. The header comment
  explains `sub`, `tier`, `brace`, `shield`, `vs`.
- `SimUnit`: fields `brace`, `shield`, `vs` read from the block in `from_data` (no Dictionary lookup per hit beyond
  `vs.get(t.cls, 1.0)`).
- `Combat`: `charge_applies` treats a `brace` unit as braced against the front also while walking (standing infantry stays
  braced, class rule unchanged); `hit_multiplier` multiplies `a.vs.get(t.cls, 1.0)` on top of the class counters; a target
  with `shield` takes `SHIELD_RANGED_IN` from arrows that arrive in its front. New `Combat.arrival_side(a, t)` (geometry only;
  `hit_side` calls it for melee).
- Per-unit `armour` / `pierce` and `arc = false` needed no sim change: `from_data` already read the block's armour and
  pierce and `BattleSim.spawn` already adds the smithy; `can_shoot` already stops a flat shooter at a wall (tests in
  `test_armour` and `test_siege`, and `test_traits` re-checks both).
- UI: the stat panel's "Dmg vs <class>" rows include `vs` (the Spearman's card: "Dmg vs Cavalry +2.6", was +1.5), plus a
  "Brace" row ("on the move") and a "Shield" row ("arrows x0.6") for a unit with the trait. The battle help's counters page
  gets one "TRAITS" line per troop with a trait, built from `GameData.UNITS` (today: the Spearman's brace and x1.25).

**Differs from the plan**
- Shield and arrows: a shot is always a front hit in `hit_side` (Task 1 and earlier), so "arrows into its front" could not
  use it; `arrival_side` reads the geometry (the target's facing against the shooter's position) so a flank or rear arrow is
  not cut. The shield wall's own arrow guard still counts every arrow as a front hit (unchanged, the help says so).
- A shield does not stack with a shape's arrow guard: the lower of the two applies (shield wall 0.5 stays 0.5, not 0.3).
  Nothing has `shield` yet (the Swordsman comes with Task 6), so this is tested on a made-up unit.
- `vs` multiplies the counter (spear on riders: 1.5 x 1.25 = 1.875); it also applies to a ranged unit's melee hit.
- Tests that used the Spearman as "walking infantry a charge lands on" now use the Recruit (`test_combat`: counter, moving
  infantry, standing braced; `test_shapes`: the wall and the hollow shapes' charge numbers); the Spearman's own case is in
  `test_combat::test_moving_infantry_is_not_braced_unless_it_has_brace` and `test_traits`. The first self-check run found
  these five (`TESTS passed=1075 failed=5`, log `build/sc_p7t3_first.log`), the one below is the second.
- `tests/test_classes.gd::_unit` is built from the Recruit (no traits) instead of the Spearman, so the class-pair test still
  reads the bare counter.

**Hashes moved** (only because of the Spearman's traits; `BattleSim.state_hash()` after 600 steps, seed 1, size 1):
- Presets with Spearmen: last_stand (20), mirror (40), field (160), siege (150), defence (100), crossing (80); skirmish has none
  and kept 1801860059.
- Moved: last_stand 2598739633 to 3239453484, mirror 1487702040 to 3381193736 (the Spearmen meet cavalry inside 20 s).
  Unmoved although they have Spearmen: field 1497786011, siege 1262627781, defence 154240179, crossing 1077944523 (no
  Spearman is in contact with a rider by step 600, so neither trait is used yet).
- War cry hash (`tests/test_effects.gd`, 1300 steps): last_stand 279666267 to 3939083426; field 512137972 unchanged.

**Evidence**
- `godot --headless --path . -s tests/run.gd -- --only=test_traits`: `TESTS passed=9 failed=0` (red first: the
  fields did not exist). Also green: `test_classes`, `test_effects`, `test_unit_stats`, `test_armour`, `test_help`,
  `test_no_key_hints`, `test_battle_scene`.
- Scripted battles, size 1, before / after (winner, seconds, survivors of the human side):

  | Battle | Before | After |
  |---|---|---|
  | mirror seed 1 | winner 1, 142.8 s | winner 1, 139.1 s |
  | mirror seed 2 | winner 1, 92.3 s | winner 1, 74.6 s |
  | mirror seed 3 | winner 0, 110.2 s | winner 0, 118.8 s |
  | field seed 1 | winner 0, 69.4 s, 74 riders left | winner 0, 69.2 s, 73 riders left |
  | field seed 2 | winner 0, 64.5 s, 76 riders left | winner 0, 64.6 s, 77 riders left |
  | field seed 3 | winner 0, 69.3 s, 76 riders left | winner 0, 70.7 s, 75 riders left |

  Every battle has the same winner; the times move by chance of contact (mirror seed 2 lost 18 s, the others a few seconds).
  Field: the Humans lose no Spearman before or after (160 left in all six).
- `tests/auto_resolve_check.gd` (8 shards, then the plain run): AUTO 23/24 loss_err 0.168 (before 23/24, 0.171),
  AUTO_HOLDOUT 29/32 loss_err 0.185 (29/32, 0.177), AUTO_SIEGE 14/24 loss_err 0.226 (14/24, 0.226), AUTO_LOSER loser_err 0.157
  (0.134). Targets (20/24, 28/32) hold: `CampaignData.AUTO_*` not re-fitted.
- Frame time alone (only the LSP editor running): `--preset=field --seed=1 --size=1.99 --profile` step_avg 12.67 and 12.51 ms
  (baseline 12.4, limit 13.6; PROFILE think 8.5, move 2.8, grid 0.8, orders 0.4).
- Screenshot `build/shots/p7t3f_stats_mixed.png` (1280x800, `--preset=field --shot=build/shots/p7t3f`, Space with the whole
  army selected: the largest type, the Spearman): the card shows "Dmg vs Cavalry +2.6" (green up arrow), "Dmg vs Ranged -0.9"
  and a "Brace  on the move" row above "Formation"; 14 rows, the card ends above the plates as the Captain's does.
  `p7t3f_help6.png`: the counters page with the new TRAITS line "Spearman: braced against a charge into its front even while
  walking, x1.25 damage against Cavalry."
- `tools/selfcheck_logged.sh build/sc_p7t3.log` (second run, after the test fixes above): `TESTS passed=1080 failed=0`, the
  seven scripted battles (skirmish 147.3 s, last_stand 65.7 s, mirror 139.1 s, field 69.2 s, siege 151.3 s, defence 900.0 s,
  crossing 174.4 s), `CAMPAIGN seed=1 turns=7 result=loss winner=1` as before, last line `exit=0`.
- For Task 10: the counters help page is now full (one line is left above the Continue button at 1280x800). Each new troop
  with a trait adds a line to "TRAITS"; Task 10 should move that block to its own page before the rosters grow.

## Task 4: Mages in the sim

**Built** (worktree `p7-t4`; a tier-deep agent wrote the code on 2026-11-27 and stopped before the end; the main session
finished it the same day):
- Data: `GameData.SPELLS` mend, steadfast, grave_fire, rot (kind, targets, below, radius, effect, friendly, morale, colour,
  ai_dps, desc), `SPELL_WAIT` 0.5 s, the four mage blocks (Lamp Sister, Lantern Chaplain, Corpse-Candle, Rot Cantor) with
  `spell`, `melee_dmg` 2 and `min_reach` 4, `EFFECTS` steadfast and rot.
- `BattleSim._cast(u)` with `_cast_heal`, `_cast_buff`, `_cast_area`, `_cast_curse`; a mage casts at its `attack_time` when
  its cooldown is up and it is not routed, also from a wall place; it only stabs in melee. Under Charge a healer or
  support mage follows the fight (`_follow_fight`: half its reach from the own troop nearest the foe). `spell` events
  (amount, harm, caster, target). Cavalry hunts mages as it hunts shooters. `Combat.spell_damage`: no counter, no armour,
  never flank or rear, ground and shape guard as an arrow from the front, live effects of both.
- `SideAI._dps` counts a mage's spell `ai_dps`. View: a ring per cast in the spell's colour, the band banner flashes.
  Help page lines per spell. New preset `roster` (every type of both sides, 1001 units at size 1), the eighth scripted
  battle in `tools/selfcheck.sh`. `tests/test_mages.gd` (20 tests), `tests/mage_check.gd`,
  `tests/render_battle_shot.gd --spell=<key>|any`.

**Differs from the plan**
- Spell power tuned up for the balance target: Lamp Sister 40 (plan 20), Corpse-Candle 35 (20), Rot Cantor 80 (25).
- grave_fire lands `radius` beyond the nearest foe, seen from the mage (that foe on its near edge): centred on the foe, a
  blast in a melee mostly found own men and was skipped.
- `ai_dps` measured with `mage_check.gd` (battle units, same scale as a troop's dmg / attack_time): mend 11.8 health/s,
  grave_fire 7.3 against spearmen (9.9 minus the harm to its own side; 43 with the Ghoul-swarm match in the mix), rot 3.3.
  Data: grave_fire 7.0, rot 3.5, **mend 6.0 = half**: counted in full the healers' side closed too early and won 1/5
  (at 6.0 4/5). steadfast 0 (no damage).

**Balance** (`tests/mage_check.gd`, 5 seeds, field, every side computer-played, 120 spearmen + 6 mages against spearmen
of the same gold; final data):
- MAGE mend 4/5, steadfast 3/5, grave_fire 4/5, rot 4/5 (all within the 3 to 4 target).
- MATCH grave_fire, 750 Ghouls + 6 Corpse-Candles against 818 Ghouls: 3/5. Curse against knights waits for Task 6's Knight.

**Frame time** (alone, only the LSP editor running): field `--size=1.99 --profile` step_avg 13.18 and 12.87 ms (baseline
12.4, limit 13.6: within); **roster baseline** `--preset=roster --seed=1 --size=1.99 --profile` step_avg 12.20 ms (peak 1983,
think 7.4, move 3.5).

**Screenshots** looked at: `build/shots/spells_sheet.png` (one ring per spell in the `roster` battle at 40 s): mend's small
gold rings on the healed men, steadfast's pale rings on the line, grave_fire's green ring past the foe's front, rot's small
ring on its target. Real spell effects wait for phase 10.

**Review** (tier-careful, 2026-11-27): no determinism or double-death bugs. Fixed: (Medium) a mage with a foe inside
`min_reach` only stabbed (the stab set its cooldown first, so it never cast); now it casts first and stabs only when it has
nothing to cast. (Low) a blast or a curse passed a standing wall; now both need `can_shoot` (flat, as a Hexer); help says
so. (Low) the curse's tie-break ends on the unit id. Two tests added (`test_mages` 22).
Re-tuned after the fix (mages in melee now cast): steadfast radius 8 -> **9 m** (8: 2/5, 10: 5/5), grave_fire radius
3.5 -> **3.25 m** (3.5: swarm match 5/5, 3.0: 2/5). Final `mage_check.gd`: mend 4/5, steadfast 3/5, grave_fire 4/5, rot
4/5, MATCH grave_fire against the swarm 3/5.

## Task 5: Siege class

**Built** (worktree `p7-t5`):
- Data: `GameData.UNITS.ram` (siege / engine: `engine`, `breaks_walls`, `ranged_in` 0.25 (its roof), hp 400, dmg 9375 on
  the gate only, 3.0 s, reach 2, speed 3.5, armour 3, upkeep 15, food 4, cost 150, batch 1, radius 1.2) and
  `GameData.UNITS.gravedigger` (siege / sapper: `gate_mult` 6, `ladder_work` 3, hp 25, dmg 3, 1.0 s, reach 1, speed 4.75,
  upkeep 0.3, food 0.25, cost 12, morale 30, crumbles). `CLASSES.siege.gate_first`. The header explains the new fields.
- `SimUnit.gate_mult` and `SimUnit.ranged_in` (from the block; the gate's 0.1 moved from its `mods` to the field, same
  numbers). `Combat.hit_multiplier`: x `gate_mult` on a structure, x the target's `ranged_in` on an arrow. An engine has
  no morale (never routs).
- `BattleSim`: an engine is not fighting (`_sides_in_play`, `fighting`): a side with only engines left is beaten, and in
  `result()` the engines of a side that did not win are losses. `_think`: under Charge (or in no band) a besieger's troop
  of a `gate_first` class targets the standing gate before any foe (person and computer alike); an engine otherwise has no
  target: it holds its slot, and under Charge with no gate to batter it stands where it is (a ram at a broken gate stops).
  An engine stops once the gate's edge is in reach, and own troops smaller than it do not push it (`_crowd_push`): they are
  pushed off it, so a ram rolls through its own crowd to the gate; two rams push each other and stand side by side.
- `SideAI._attack` orders the "rear" place (siege) to Charge from the first second; `power` (field odds), `_field`,
  `_nearest_line` and `_wing_point` skip engines (no line, no target of the plan; troops still hit one that is nearest).
  The defender's garrison posts siege at the keep (`CLASSES.siege.post`, Task 1), so its engines stay there.
- Campaign: `Campaign.ladder_men(units)` (each troop its `ladder_work`, else 1) in the siege round and `ladder_eta`;
  `breaks_walls` on the ram lets its army assault on arrival (the old `can_assault` rule). `AutoResolve._totals` skips
  engines until Task 11 gives them their siege worth (`AUTO_RAM_GATE`).
- Help: battle siege page gets a line built from `UNITS` (engines with their arrow share, `gate_mult` troops, gate first
  under Charge, engines hold the keep); the campaign's Sieges page names the troops that break walls and the
  Gravedigger's ladder work.
- `tests/siege_balance.gd --rams=N`: case `rams` (walls_hold's town, wall 2 and 4 towers, 1.5 x attacker plus N Rams; runs
  only with N > 0); every SIEGE line now has `rams=` and `breaks_600=` (gates broken within 600 s).
  `tests/render_battle_shot.gd --rams=N` gives a siege preset's attacker N Rams.

**Differs from the plan**
- Not in this task: `recruit` (the workshop is Task 6), the factions' hire lists, the stat panel rows and own glyphs (Task
  10; the ram shows the `ladder` glyph, the Gravedigger the `skull`). The ram's battle damage (1875 a blow) is what the
  stat panel shows until Task 10 says "gate only".
- Two sim rules the plan does not name, needed for the rams target: own smaller troops make way for an engine (without it
  the 1000-strong storm at the gate kept both rams 12 m out and they never hit it), and an engine stops with the gate's edge
  in reach (else two rams pressed into one spot, drawn as one).
- `tests/test_upkeep.gd`: siege troops checked against Rulings 8 and 9 (engine 15, sapper 0.3 per 10), like the mages;
  `tests/test_morale.gd`: an engine has no morale.

**Measurements**
- One ram alone against a level 1 gate (112500 battle hit points), march included: **193.6 s** (target 150 to 210;
  `tests/test_siege_class.gd` prints `RAM_GATE`). Damage 9375 x 0.2 = 1875 a blow every 3 s (625 a second), set from it.
- `tests/siege_balance.gd -- --rams=2 --cases=rams`: `case=rams wins=0/5 gate_break_s=167.6 time_s=221.6 breaks=5
  breaks_600=5` (target breaks_600 >= 3/5).
- `tests/siege_balance.gd -- --cases=walls_hold,no_walls`: `walls_hold wins=5/5` (gate_break_s -, breaks=1, after 600 s),
  `no_walls wins=0/5`. These battles have no siege troops; every changed rule is a no-op for them (the seven preset hashes
  of `test_classes` are unchanged).
- Frame time alone (only the LSP editor running): field `--size=1.99 --profile` step_avg 13.45, 13.32, 13.26 ms (limit
  13.6; think 9.1 to 9.2); roster 12.07 ms (limit 13.4).
- `tests/test_siege_class.gd` (red first: the blocks did not exist): `TESTS passed=15 failed=0`: data blocks, a ram ignores
  a man beside it and hits the gate, the 150 to 210 s gate, only engines left ends the battle and loses them, a winner keeps
  its ram, the digger's x6, the ram's roof x0.25, a person's Charge sends siege troops to the gate, the computer sends them
  at once, a ram at a broken gate stops and hits nobody, an engine in a garrison stays at the keep, engines have no field
  power, a ram holds behind the line in a field battle, an army with a ram assaults on arrival, diggers' ladder points.
- Screenshots (1280x800): `build/shots/rams_march.png` (`--preset=siege --watch --rams=2 --seconds=10 --focus=152,80
  --distance=18`): the two rams side by side on the way to the gate, blue roofs, the iron heads forward, the crew pushing
  at the rear bar, one band banner (ladder glyph) over them. `build/shots/rams.png` (`--seconds=40 --focus=168,80
  --distance=28`) and `rams_close.png`: the rams at the gate in the shadow of the wall and the tower, under the storming
  infantry: there they are hard to pick out.
- `tools/selfcheck_logged.sh build/sc_t5.log`: `TESTS passed=1118 failed=0`, the eight scripted battles with the winners and
  times of Task 4 (skirmish 147.3 s, last_stand 65.7 s, mirror 139.1 s, field 69.2 s, siege 151.3 s, defence 900.0 s,
  crossing 174.4 s, roster 103.4 s), `CAMPAIGN seed=1 turns=7 result=loss winner=1`, last line `exit=0`. (The first run
  stopped on `test_upkeep`, fixed as above.)

**Review (2026-11-28).** No High findings, no crash or determinism break (all presets with rams and diggers on both
sides, run twice: same `state_hash`). Fixed in one round:
- Medium: engines scaled by count (`maxi(1, floor(n x size))`) while the gate's hp scales by the size, so one ram took
  about 290 s at size 1.5 and was up to 4 x too fast under 1.0. Now `BattleSetup._scaled` keeps an engine's count and
  `BattleSim.spawn` multiplies its `gate_mult` by the size: one ram takes as long at every battle size.
- `Campaign.can_assault`: a ram needs men or a Captain beside it (alone it was lost on step 0). A ram has `ladder_work`
  0. `AutoResolve._pierce` skips engines like `_totals`. `SideAI._defend` no longer counts an engine at the keep as
  ground troops. The gate-first check tests the class before the costlier `_charging`.
- Tests: the roof test compared a value with itself (now against the bare ram in melee); the garrison test now puts a
  foe beside the ram; new: a ram alone may not assault, a ram builds no ladders, engines keep their count and their blow
  scales with the size (0.25 to 3.0). Left: the field-odds test checks `SideAI.power` only (`_field` skips engines too).

## Task 9: Control groups up to eight

**Built** (Ruling 16)
- The default slots already came from `GameData.CLASSES` (1 Infantry, 2 Ranged, 3 Cavalry, 4 All, 5 Mages, 6 Siege), so
  that part needed no change; 7 to 9 start empty. A card shows only for a slot that has men: the class slots already hid a
  class the army never had, and `BattleHud.card_groups` now also hides a saved (id list) slot whose men are all dead.
- `Battle.split_slots(groups, sub_counts) -> Dictionary` (static, pure): `groups` is slot to group for the slots that have
  men, `sub_counts` subclass to men in the group being split; returns subclass to slot for the ones that move. The largest
  subclass keeps the slot (a tie: the first name), the others, largest first, take the next free slot of
  `Battle.SPLIT_SLOTS` = 7, 8, 9, 5, 6 (5 and 6 are free only when their class has no men, so they count as taken
  while they have). Without a free slot a subclass is left out and stays in the kept slot.
- `Battle.split_group()`: acts on the slot last selected (or the slot that follows the selected class group); not on All,
  a box selection or a single subclass. The moved subclasses become id lists (they follow their men, as a Ctrl+N group);
  the kept slot becomes an id list too (the largest plus the men who found no slot) and is selected. If nothing moves the
  slot is untouched and keeps following its class.
- `Controls`: action `split`, F11, keyboard only (listed in `docs/decisions.md` under "Gamepad deferred to phase 11").
  `CommandBar`: the Split plate (`split` glyph in `InkIcons`, a stem forking into three) between the shapes and the war
  cry; `Battle.run_order(&"split")` is its path and the key's. The help table "Select" has the row "Split the selected group
  by troop type".
- Dev shot: `--shot=` now also writes `<prefix>_split_before.png` and `_split_after.png` (`Battle._shot_split`).

**Deviations**
- No separate "Split" for All (it is the one group of every class; splitting it would only duplicate the class slots).
- The Split plate is shown but not greyed when the group has one subclass (it only checks that something is selected).
- The plan said the kept slot is "kept" (still follows its class); it becomes an id list as soon as men move out, since a
  class slot cannot exclude the subclass that moved.

**Tests** `tests/test_groups.gd` (red first: `split_slots` and the `split` action did not exist), 12 tests,
`TESTS passed=12 failed=0`: the slot assignment (7 and 8, ties, order 7 8 9 5 6, taken slots, none free, one subclass),
default cards for an army with every class and for infantry only, the D-pad keeps select 1 to 4 and Split has no pad button,
Split of three infantry subclasses (1 keeps the largest, 7 and 8 filled, selected, cards), the plate, no-op cases, no free
slot (every man stays), a split slot whose men die shows no card, Ctrl+N over a default slot (Review Focus 5). Also green:
`command_bar` 8, `battle_scene` 86, `help` 17, `no_key_hints` 7, `shapes` 38, `deploy` 29, `selection_orders` 10, `unit_stats` 20.

**Screenshots** (`xvfb-run ... godot --path . -- --preset=roster --shot=build/shots/t9`, 1280x800)
- `t9_split_before.png`: plates Hold, Follow, Charge, Halt, six shapes, then the new Split plate (a fork) and the war cry;
  cards 1 infantry 180 (gold), 2 ranged 120, 3 cavalry 80, 4 All 400, 5 mages 20.
- `t9_split_after.png`: after Split on 1 and 3: card 1 spearmen 120, 3 squires 50 (gold), 7 recruits 60, 8 riders 30; 2, 4
  and 5 unchanged; no card for 6 (no siege). Everything readable, nothing over the plates.

**Self-check** `tools/selfcheck_logged.sh build/sc_t9.log` (about 35 min on the loaded machine; the first run was stopped by hand
at 26 min by mistake: `test_siege` alone takes 220 s, `test_river_ai` 60 s, `test_presets` 48 s): `TESTS passed=1133 failed=0`, the eight
scripted battles with the winners and times of Task 5 (skirmish 147.3 s, last_stand 65.7 s, mirror 139.1 s, field 69.2 s, siege
151.3 s, defence 900.0 s, crossing 174.4 s, roster 103.4 s), `CAMPAIGN seed=1 turns=7 result=loss winner=1`, last line `exit=0`.

**Review (main session, 2026-11-28).** One bug: a saved group (Ctrl+N) that holds the Captain crashed Split, since the
`hero` block has no `sub`. `split_group` now takes the class when a block has no subclass, so the Captain splits off into
a slot of his own; test `test_split_of_a_saved_group_with_the_captain` (red first, then 13/13). command_bar 8,
battle_scene 86, help 17, no_key_hints 7 green.

## Task 6: The two rosters, buildings, tiers, promotion choice, the computer's hiring

**Built** (worktree `p7-t6`):
- Data (`GameData.UNITS`): the Humans' Swordsman, Halberdier, Crossbowman, Longbowman, Outrider, Knight and the Dead's Ossuary
  Guard, Gravebow, Barrow Rider (Rulings 8 and 9, numbers as the tables; traits `shield`, `brace`, `vs`, `arc = false` for
  the crossbow). `next` is now a list on every promoted type (Recruit: Spearman / Swordsman, Hunter: Archer / Crossbowman,
  Squire: Rider / Outrider, Spearman: Halberdier, Archer: Longbowman, Rider: Knight, Ghoul: Ossuary Guard, Hexer: Gravebow,
  Charger: Barrow Rider) with `up` on every source (Spearman 50, Archer 50, Rider 60 were missing). `recruit` on the mages
  (sanctum 1 / 2) and on the Ram and the Gravedigger (workshop 1). `FACTIONS.humans.recruits` =
  `[[recruit, hunter], [squire], [lamp_sister, chaplain], [ram]]`, `dead` = `[[swarm, shooter], [charger], [corpse_candle,
  rot_cantor], [gravedigger]]` (the Mangonel is Part 2).
- `CampaignData`: barracks level 3 (500 g, 4 turns, "Promote to veteran troops"), `sanctum` (250 / 3 and 450 / 4), `workshop`
  (200 / 3 and 400 / 3), `AI.mage_share` 0.05, `AI.rams` 2, `AI.promote_keep` 300; `PROMOTE_BARRACKS` is gone. No state
  field changed, so `SAVE_VERSION` stays 6 and no fixture is written (all four kept saves load and play a turn).
- `Campaign`: `batch(key)` (the block's `batch`, else `RECRUIT_BATCH`; `can_recruit`, `recruit`, the computer and the town
  screen use it), `promote(city, key, count, to := "")` (`to` one of the type's `next`, the first when empty; the target's
  `tier` needs barracks level `tier`), `unit_value` finds the parent through the lists.
- `CampaignAI`: `_capped` (mages stop at `mage_share` of the faction's men, siege troops at `rams` batches in the city's
  garrison: 2 rams or 20 sappers), `promote(c, faction, city, keep)` called by `economy` in the muster city after hiring with
  `keep = reserve + saved + promote_keep` (batches of ten into the choice the faction has the fewest men of, among those the
  barracks allows), a sortie takes every siege troop of the garrison (`_sortie_units`). The sanctum and the workshop enter
  `_wanted` through the units' `recruit` field, after the other hiring buildings and before market and farm.
- `ui/city_screen.gd`: one Promote plate per choice (the plain word when there is one choice, the target's name when there
  are several; disabled with "(needs barracks level N)" in its tooltip while the barracks is under the target's tier),
  `promote_plate(key, to := "")`, recruit cards show `+batch` and price x batch, `CELL_W` 106 to 156 (a plate reads
  "Crossbowman"). `ui/campaign_help.gd`: the garrison page names the batch sizes, the choice and the tier rule, all from data.
- `game/presets.gd` `roster` now holds every type of both sides (400 + 600 + the Captain, rams and diggers included); the
  campaign shot script has props for the sanctum, the workshop and a spearman stack (`_city_roster.png`).
- Written by hand (no `or-agent`): the blocks were quicker to type from the tables than to review a model's copy.

**Differs from the plan**
- The Longbowman (90 m) outranges a tower (80 m): `test_tower_outranges_every_bow` now exempts tier 3 (design.md keeps 90 m
  "for a tier-3 shooter"), and checks the Longbowman's edge. Task 14 may lift the towers' reach; owner's call.
- The computer builds no barracks level for promotion: it promotes where the barracks already allows (the Dead start with
  barracks 2: Ossuary Guard, Gravebow, Barrow Rider; a Humans computer on a generated map starts with barracks 1 and gets
  promotion only if it builds barracks 2 by other means, i.e. never today). Open for the owner or Task 11/12: one line in
  `_hired_level` would make it want barracks 2.
- `promote`'s fourth argument has a default (the first choice) so the old callers and tests stay as they were.
- Help text: the siege page's list of arcing shooters is built with plurals ("Hunters, Archers, Longbowmen and Gravebows").
- The pre-battle panel test now gives each side its own faction's types (15 and 9) instead of all 24 on both sides, which is
  not a real army and no longer fit 1280x800.
- `test_campaign_ai`: the tests that expect the market (or the farm) as the first build now start from a muster city that
  already has the sanctum and the workshop; the Dead's town (5 places) holds neither (the AI only wants them in the muster).
  A town of five places can no longer hold every hiring building plus a market; the AI's economy buildings go to other cities.
- `Campaign.promote` ignores `count` beyond the garrison and gold as before; the plate always promotes 10.

**Evidence**
- Red first: `test_promotion` (script did not load: no `Campaign.batch`, `next` was a string), then green. Own tests:
  `test_promotion` 14 (data pairs, every choice at the source's `up`, every pair at barracks 1 to 3, a made-up target
  refused, no `next` no promotion, `unit_value` against an independent walk and four worked sums, batches, the computer's
  100 promotions split 50 / 50 (the test allows 10 % between the two), the floor `promote_keep`, tier rule, the Dead,
  `economy`), `test_recruit_buildings` 10 (sanctum and workshop prices, the lists, a `recruit` field exactly on hired
  types, the sanctum's two levels and batch of 2, the workshop's ram x1 and diggers x10, a mage batch needs 2 x its price),
  `test_unit_models` 6 (now over `GameData.UNITS`), `test_city_screen` 36 (two plates, tier 3 disabled with its reason,
  recruit card batch), `test_campaign_ai` 52 (sanctum and workshop order, mage and ram caps, sortie takes siege whole),
  `test_battle_panel` 9, `test_help` 17, `test_ranged` 9, `test_raise_army` 13, `test_save_versions` 3, `test_upkeep` 17.
- Scripted campaigns (they end without errors): fixed map `CAMPAIGN seed=1 turns=7 result=loss battles=1 fought=1
  calculated=0 cities=1,1,1,1 winner=1 changes=2 took=humans:0,dead:2 recruited=humans:10,dead:0` (as before Task 6);
  medium map seed 1 `CAMPAIGN seed=1 turns=50 result=loss battles=6 fought=4 calculated=2 cities=1,1,1,1,1,1,1,1,0,1,1,1
  winner=1 changes=62 took=humans:8,dead:31,dead:23 recruited=humans:612,dead:2914,dead:838` (`CAMPAIGN_DESERT` all 0).
- Frame time (another agent's tests were running on the machine): field `--size=1.99 --profile` step_avg 13.00 and 13.17
  ms (limit 13.6); roster (now with every type, 1973 units) 12.16 and 12.08 ms (limit 13.4); roster at size 1: winner 0,
  123.3 s (before the new types 103.4 s).
- Screenshots (1280x800, `--campaign-shot=build/shots/t6c`): `t6c_city_panel.png`: the town X panel at barracks 2 with six recruit
  cards (Recruit +10 200 g, Lamp Sister +2 120 g, Ram +1 150 g enabled, Hunter / Squire / Chaplain dimmed), and under the
  garrison cards Recruit and Hunter two stacked plates each ("Spearman" / "Swordsman", "Archer" / "Crossbowman"), the
  Spearman stack a dimmed "Promote" plate (tier 3 needs barracks 3). `t6c_city_roster.png`: the town plan with Barracks level 3,
  the Sanctum (a small chapel with a spire) and the Siege workshop (a long shed with a ladder and a beam) beside Range,
  Market and the Keep; the list on the right shows Sanctum "Hire the second mage" and Siege workshop "Build mangonels".
- `test_traits`: "no other troop has a trait yet" now lists the traited types (Swordsman, Halberdier, Outrider, Ossuary
  Guard); the first self-check run found it (`TESTS passed=1145 failed=1`, log `build/sc_t6.log`), the one below is the second.
- `tools/selfcheck_logged.sh build/sc_t6b.log`: `TESTS passed=1146 failed=0`, the eight scripted battles (skirmish 147.3 s,
  last_stand 65.7 s, mirror 139.1 s, field 69.2 s, siege 151.3 s, defence 900.0 s, crossing 174.4 s, roster 123.3 s: the
  first seven as at Task 5), `CAMPAIGN seed=1 turns=7 result=loss battles=1 fought=1 calculated=0 cities=1,1,1,1 winner=1
  changes=2 took=humans:0,dead:2 recruited=humans:10,dead:0`, last line `exit=0`.

**Review (2026-11-28).** No High findings. Fixed in one round:
- Medium: the sanctum and the workshop had no city kit model, so a besieged town with them drew nothing there (and logged
  `CityView: no model for piece`) while the block still stood in the nav grid. New pieces in `tools/blender/city.py`:
  `sanctum` (12 x 8: a stone chapel with a slate roof and a bell tower) and `workshop` (12 x 8: an open shed over a
  half-built ram, logs, a ladder); new test `test_every_placed_building_has_a_kit_model` (`test_building_places`).
- Medium: the computer never built barracks 2, so a Humans computer never promoted. `CampaignAI._hired_level` now wants
  barracks 2 when a hired troop has a `next` (level 3 is not chased). Test `test_ai_wants_the_barracks_for_the_first_promotion`
  (red first); the AI test fixtures that meant "barracks done" now start at level 2, and one assert checks barracks 1 -> 2.
  Medium map seed 1 after it: `CAMPAIGN seed=1 turns=50 result=loss battles=6 ... took=humans:8,dead:31,dead:24
  recruited=humans:578,dead:2898,dead:770` (before: dead:23, recruited 612/2914/838).
- Low: `campaign_help._batches` keyed on the class and printed "siege 1" though the Gravedigger hires 10; it now lists
  each hired type whose batch differs ("Lamp Sister 2 ... Ram 1").
- Left (Low, noted): promotion gets only the gold left after hiring (`keep` + 300); the Promote plate is enabled by one
  troop's price while its tooltip shows ten; `_tiers()` words stop at tier 3.

## Task 10: Stat panel, icons, help pages

**Built**
- `ui/ink_icons.gd`: seven new glyphs (`crossbow`, `halberd`, `lantern`, `candle`, `roteye`, `ram`, `shovel`; Ruling 19 allowed
  eight, `flame` already existed for the area mage). `data/game_data.gd` `icon`: Halberdier `halberd`, Crossbowman `crossbow`,
  Lamp Sister `lantern`, Lantern Chaplain `candle`, Rot Cantor `roteye`, Ram `ram`, Gravedigger `shovel` (Corpse-Candle keeps `flame`).
- `ui/unit_stats.gd`: rows `Tier` ("2, promoted") and `Kind` (the subclass) after Class; `Brace` ("also while walking") and
  `Shield` ("arrows from the front x0.6") in plain words; `Spell` (name, drawn with the unit's glyph) plus the spell's `desc`
  as a wrapped text under the rows (`UnitStats.spell_text`); siege rows `Engine`, `Walls`, `Roof`, `Gate dmg`, `Ladders` from
  the trait fields; `UnitStats.vs_text` gives "+N dmg vs Cavalry".
- Help: the mages page is now "CLASSES AND MAGES" (a line from `CLASSES` on where each class stands, then the spells);
  the traits moved to their own page (the joined page was 836 px high), so the battle help has 13 pages. The campaign help
  already named the sanctum, workshop, promotion, rams and gravediggers from data (Task 6): only a test was added.
- Dev: `--stats-keys=a,b` on `--shot` (Battle `shot_unit`) photographs the Space card of a type; `render_ink_shot.gd --glyphs`.

**Deviations**
- A troop with a `spell` shows no Pierce, Charge or "Dmg vs" rows (spells pass armour and the class counters; without this the
  Lamp Sister card ran into the top bar). An engine shows no "Dmg vs" rows (it hits gates only; the row said -562.5).
- "Every `InkIcons` kind draws" is checked by running every draw call in a Control (headless has no pixels); the picture is
  `render_ink_shot.gd --glyphs`.

**Tests** `test_unit_stats` 26 (tier and kind for every troop, trait rows iff the block has the trait, `vs` rows read "+N",
spell rows and text, new icons, every kind draws, mage and crossbow cards above the command bar), `test_help_pages` 19
(13 pages, the classes page from data, campaign help names), `test_no_key_hints` 7, `test_map_siege` 16. Red first (the script
did not load: no `spell_text`).

**Screenshots** (`build/shots/t10/`, 1280x800): `b_stats_crossbowman.png` Captain card left and Crossbowman card: Tier "2,
promoted", Kind "Crossbow", pierces 2, Dmg vs Infantry +2.2 green, vs Cavalry -1.3 red, nothing over the command bar.
`b_stats_lamp_sister.png`: lantern glyph, rows down to Spell "Mend" and the four-line Mend words, top below the top bar.
`b_stats_rot_cantor.png`: purple eye glyph, Spell "Rot" and its words. `b_stats_ram.png`: ram glyph, Engine / Walls / Roof x0.2 /
Ladders "counts as 0 men". `b_help7.png`: the Classes and mages page fits. `glyphs.png`: all 47 kinds at 48 and 18 px, the new
ones read at 18 px (the crossbow is the least clear: a bow with a bolt).
- Selfcheck `build/sc_t10.log`: TESTS passed=1169 failed=0, eight scripted battles as at Task 6 (roster 123.3 s, field 69.2 s), CAMPAIGN seed=1 as at Task 6, last line `exit=0`.

**Review (main session, 2026-11-28).** Screenshots looked at (Lamp Sister card under the top bar, help page 7 fits).
One fix: the Ram's Roof row read "arrows x0.2" (one decimal of 0.25); it now prints two decimals, test in
`test_unit_stats` (26/26).

## Task 11: Auto-resolve and the computer's odds

**Built** (worktree `p7-t11`):
- `AutoResolve._totals`: a mage counts its spell's `ai_dps` (not dmg / attack_time) times the class weight; engines still count
  nothing. `side_strength`: each of the attacker's rams (`engine` and `breaks_walls`; the Charger has `breaks_walls` but is no
  ram) takes `AUTO_RAM_GATE` of the counted gate, `AUTO_RAM_GATE_MAX` in all. `side_strength` and `resolve` take an optional
  `tune` (class weights, ram_gate, gate, tower, wall) for the fit only.
- Data: `AUTO_CLASS_DPS` + `mage` 3, `siege` 1; `AUTO_FIELD_CLASS_DPS` + `mage` 1, `siege` 1; `AUTO_RAM_GATE` 0.25,
  `AUTO_RAM_GATE_MAX` 0.75; `GameData.AI_CLASS_DPS.siege` 1 (sappers as infantry). `SideAI.power` already met Ruling 17
  (mage `ai_dps` x 1.0 since Task 4, engines skipped since Task 5): unchanged.
- `tests/auto_resolve_check.gd`: `ROSTER_MIXES`, matchups 80 to 87, line `AUTO_ROSTER` (`AUTO_LOSER` stays over its 28 field
  matchups); `_old_strength` skips engines (a ram's dmg is the gate's). `tests/auto_resolve_fit.gd -- --roster`: the field
  mage scan, a two-stage siege grid (old knobs, then mage / siege / ram_gate) scored through `AutoResolve.resolve` with `tune`,
  `SIEGE_BEST_WITH_CURRENT_OLD_KNOBS`, `SIEGE_BEST_ROSTER`, `ROSTER_CHECK`; the old field grid skips the roster setups.
- `tests/test_auto_resolve.gd` (red first: `AUTO_RAM_GATE_MAX` missing): a mage counts its `ai_dps` (4 mages, field and siege),
  a sapper its siege weight and the computer's infantry weight, an engine counts nothing in the field (own strength and the
  foe's armour), rams lower the counted gate (one ram, the cap, the attacker unchanged), a Charger is no ram. 17 tests.

**Before / after** (all 88 re-fought on this branch; "before" = the Task 0 `auto_resolve.gd` run on the same fights):

| line | before | after | target |
| --- | --- | --- | --- |
| AUTO | 23/24 (0.168) | 23/24 (0.168) | >= 20/24 |
| AUTO_HOLDOUT | 29/32 (0.185) | 29/32 (0.185) | >= 28/32 |
| AUTO_SIEGE | 14/24 (0.226) | 14/24 (0.226) | none |
| AUTO_ROSTER | 4/8 (0.181) | 4/8 (0.182) | >= 6/8, loss_err <= 0.20: **agreement missed** |
| AUTO_LOSER | 0.157 | 0.157 | none |

Why 6/8 is out of reach, and how the values were picked: `docs/decisions.md` "Auto-resolve (phase 7)". In short, the misses are
one field battle with no new class and three sieges the attacker wins that the formula's walls hold (the phase A/B miss); the
whole siege grid gets roster sieges to 3/4 only by dropping AUTO_HOLDOUT's sieges to 6 or 7 of 16.

**Differs from the plan**
- The roster setups' sizes: Humans x3 and Dead x1 by the check's old linear strength (a pilot at Humans x1 / Dead x3 gave Dead
  wins in all 8). The siege attacker brings 2 rams or 20 Gravediggers on top (the sizing ignores them).
- `tune` on `side_strength` / `resolve` (not in the plan): the fit calls the real formula, so `ROSTER_CHECK` equals the report
  by construction (the old field grid's `_raw` still has no armour term; not touched).
- A first version counted every `breaks_walls` troop as a ram, so the Dead's Chargers lowered the gate and AUTO_HOLDOUT fell to
  23/32; the rule is engines only, with a test.

**Frame time**: field `--size=1.99 --profile` step_avg 13.15 ms (limit 13.6; another agent's Godot was running). No sim code
changed (`AI_CLASS_DPS.siege` 1.0 is what `get(cls, 1.0)` gave).

**Self-check** `tools/selfcheck_logged.sh build/sc_t11.log`: `TESTS passed=1166 failed=0`, the eight scripted battles with the
winners and times of Task 6 (skirmish 147.3 s, last_stand 65.7 s, mirror 139.1 s, field 69.2 s, siege 151.3 s, defence 900.0
s, crossing 174.4 s, roster 123.3 s), `CAMPAIGN seed=1 turns=7 result=loss battles=1 fought=1 calculated=0 cities=1,1,1,1
winner=1 changes=2 took=humans:0,dead:2 recruited=humans:10,dead:0`, last line `exit=0`.

## Task 13c: Models: the Cult's 14 types

**Built** (`tools/blender/units.py`, one new block before `def main()` under `# ---------------- The Cult (phase 7 Task 13c)`;
`main()` runs at the end of the file, so the units have to be registered above it). Built with `--no-render` and
`--single-surface` per key, then `godot --headless --path . --import`. All 14 are `enemy` art like the Dead. Nothing above the
block was edited: the emissive "ember" is hooked by a `mat()` wrapper in the block, new palette entries come from
`PALETTE.update(...)` (`sallow`, `sallow_dark`, `ash`, `char`, `ember`, `ember_hot`, `demon`, `horror`). New helpers all start
with `cult_` (`cult_flame`, `cult_chain`, `cult_robe`, `cult_staff`, `cult_brazier`, `cult_torch`, `cult_spikeball`,
`cult_horns`, `cult_ring`); the bodies use `legs`, `torso`, `skirt`, `tabard`, `arm`, `hood`, `head`, `crossbow`, `quiver`,
`sword`, `shield_heater`, `wheel`, `ik`.

- zealot: sallow smock, burlap hood, cleaver, a torch in the left fist, team sash and mantle.
- flagellant: bare scarred chest with crossed chains, spiked iron band, flail overhead, team loincloth and headcloth.
- ashguard: ash-grey plate, bucket helm with bone horns, sallow tabard, tall team shield with a lit sigil, sword.
- pyre_warden: burnt black plate, spiked pauldrons, burning crest, pyre-hook with a burning cage, team mantle (model scale 1.07).
- slinger: team hood and mantle, sling whirling over the head, ash-pot pouch.
- penitent_xbow: tall pointed team hood with eye slit, chains over a padded coat, crossbow, bolt case.
- pyre_priest: charred hem, team mantle, 2.3 m staff with a big brazier, a flame in the free palm.
- veiled_seer: dark robe, long team veil over the face, staff with a staring bone eye, open cursing hand.
- ember_mother: bent, huge team shawl, grey hair, a bowl of embers in both hands, bone charms.
- fiend_caller: black robe with sallow trim, horned skull mask, hooked bone staff, leash chain, on a lit iron ring.
- horror_binder: heavier, spiked iron crown, chains in both fists taut to stakes on a wide lit ring, chained tome.
- ash_fiend: 1.5 m hunched, scorched hide, horns, fire mane along the spine, long claws, team sash and arm wraps.
- bound_horror: 3.9 m, bruise-purple hide, bone horned skull with burning eyes, iron collar and shackles with trailing
  chains, team harness, loincloth and a team mantle over the shoulders.
- martyr_ram: the Humans' ram in size (shed on four wheels), char frame, team hide roof with scorch patches, fire along the
  ridge, a horned skull on the iron head, burning; crew of two hooded zealots.
Heights 1.5 to 3.9 m, 400 to 2450 triangles.

**Looked at** (not committed): `build/shots/cult_contact_sheet.png` (Blender close-ups of all 14, 5 x 3),
`build/shots/cult_a.png`, `cult_b.png`, `cult_c2.png` (game camera, `render_units_shot.gd --keys=...`, side by side with a Recruit).
Fixed after looking: the first Bound Horror was dark and showed almost no team colour from above, so it got a team mantle
over the shoulders and a lighter hide; `cult_ring` first used a lathe that closed the middle with a black disc under the
summoners, now it is 16 boxes round the circle; the Veiled Seer's veil moved forward so it shows on the face.
Known: flames come out bright red in the game's lighting (the previews show orange); the Ash Fiend's team colour is small
(sash and arm wraps) because the body is 1.5 m.

**Tests**: `tests/test_unit_models_cult.gd` (fixed list of the 14 keys: both files exist, one surface, stands on y = 0,
1.3 to 4.2 m). `tests/render_units_shot.gd`: the wide-engine special case also covers `martyr_ram`. `--only=unit_models`
green (8 passed).

**For the merge with 13b**: both blocks sit before `def main()`, so git will show one conflict there; keep both blocks. The
Dead's section also redefines `censer(m, c, r)`, which hides the Humans' `censer(m, top, drop, s)` the Chaplain calls (not
touched here, worth a look in Task 6/16).

## Task 13b: Models: the Beasts' types

Built in worktree `p7-t13b`. All new code is one block at the end of `tools/blender/units.py` under
`# ---------------- The Beasts (phase 7 Task 13b)`, placed just above the final `main()` call (the call must stay last, the
`@unit` functions have to exist before it runs). No existing helper was changed. Build: `blender -b -P tools/blender/units.py --
--only <keys> --no-render`, again with `--single-surface`, then `godot --headless --path . --import`. Side "enemy" (the
Dead's convention for non-Human factions); the team colour is recoloured per side in game anyway.

- New parts: palette entries `pelt`, `fur_pale`, `horn`, `briar` (added with `PALETTE.update`), helpers `horn`, `beast_head`,
  `beast_torso`, `hoof_legs` (digitigrade, cloven hooves), `barm`, `thorns`, `bone_spear`, `spiked_club`, `centaur_body`
  (horse body without neck and head, a chest blob and a ragged dorsal ridge; the horned man-half is placed with `m.at`).
  Reused: `ik`, `legs`-style limbs, `torso`, `arm`, `skirt`, `tabard`, `hood`, `bow`, `quiver`, `barrel_cloth`, `shield_round`,
  `BARREL`, `GALLOP`.
- `brute` (2.5 m with club): tusked boar-man, fur kilt, team mantle and sash, spiked club. `gorehorn` (2.2 m): head down
  between wide horns, humped, big team back cape, bone axe. `bramblehide` (2.3 m): green bark armour with thorn spikes, big
  team shield with a thorn rim, 2.3 m bone spear with a team pennant. `colossus` (6.3 m with the club raised, body about 5 m,
  scale 2.4): hunched, great horns, team cloak and loin hide, spiked trunk of a club, skulls on the belt.
  `horn_caller` (2.3 m): goat-horned, swept-back horns, long team tabard and shoulder cloth, huge war-horn with a bone bell and
  a team pennant.
- `centaur` (2.5 m, gallop): lean, sash and flank cloth in team colour, javelin cocked, three spare javelins on the flank.
  `centaur_lancer` (2.7 m): bone-banded pelt barding, team caparison, skull helm with great horns, team round shield, couched
  lance with a pennant. `centaur_bow` (2.9 m, striding): swept-back horns, hood, team cloak flaps, great bow, quiver.
  `stampede_lord` (4.2 m with banner, scale 1.16): fur mantle, bone chest plate, antler crown, tall team war-banner on a pole,
  spiked maul. `war_hound` (1.2 m long-legged, 1.75 m long): bristled spine, team war-coat, fangs, bounding legs.
- Triangles 370 to 1010 per model (`MODEL` lines of the build).
- Contact sheet (Blender close-ups of all ten): `build/shots/beasts_contact_sheet.png`; game-camera views beside a Recruit and a
  Rider: `build/shots/beasts_inf.png`, `build/shots/beasts_cav.png` (`tests/render_units_shot.gd --keys=...`).
- Fixed after looking: the man-half of the centaurs was tiny and sunk into the horse (raised, bigger torso, head and arms, a
  smaller chest blob); the Colossus was 7.2 m (now scale 2.4) and dark with its team cloak hidden under the fur hump (hump
  lowered, cloak widened); the fur was too dark from the game camera (`pelt` lightened); brute and horn-caller team cloth was
  too small from above (mantle and shoulder cloth enlarged); the war-horn read as a club (flared bone bell).
- Dev tools: `tests/render_units_shot.gd` has a `BEASTS` map of stand-in stats, so `--keys=brute,...` draws the ten models
  before their data exists (one Colossus per side). `tests/test_unit_models.gd`: `test_beasts_models_exist` over a fixed list
  of the ten keys (plain and `_ss` model, one surface, on the ground, 1 to 7 m high). Task 13 switches to `GameData.UNITS`.
- Merge note: Task 13c adds its block in the same spot (above the final `main()`); keep both blocks.


## Part 1 review fixes

Findings of the whole-Part-1 review, fixed on branch `p7-fix`. Each has a test written red first (L1 and L6 excepted, below).

- **H1 Mages pulled the computer's siege archers to the wall.** `SideAI._attack` took `reach` as the shortest reach of every
  "back" class; mages (reach 25) set where every bow stood. Now `reach` is a dictionary class to shortest reach, and each
  class holds at `RANGE_FRACTION * reach[class]`. Test `test_siege_ai.gd::test_mages_do_not_pull_the_archers_to_the_wall`
  (siege preset set-up, attacker computer, 5 s): archers' slots from the gate **61.7 m with no mages / 22.1 m with 4 Lamp Sisters
  before**, equal after (tolerance 3 m).
- **M1 The war cry (and Steadfast, Rot) sped up engines.** `BattleSim.apply_effect` now returns at once for `u.engine` and
  `u.structure`, so every source respects "engines are never buffed". Test `test_effects.gd::test_no_effect_reaches_an_engine_or_a_structure`
  (ram `fx` empty, `fx_attack` 1.0 instead of 0.5; a spearman still gets it).
- **L1 `ability_waits` reset.** `use_ability` appended with `resize(k + 1); fill(0.0)`, which zeroed the other abilities' waits.
  Now `while size <= k: append(0.0)`. The only hero has one ability, so the bug cannot be reached with real data (a test of
  `k` >= size needs a second ability, and `GameData.UNITS` is a const): `test_using_an_ability_keeps_the_other_waits` guards the
  neighbouring case (waits `[0, 9]`, use ability 0, ability 1 keeps 9). It was green before, too.
- **L2 Help sentence.** "Defending a town: a line that starts on a wall or tower puts ..." is built from `GameData.WALL_GROUPS`
  and `GROUP_NAMES` (now "infantry, ranged and mages"). Test `test_help_pages.gd::test_the_wall_sentence_names_every_wall_group`
  (the sentence after "Defending a town:" names every wall group; red: "mage").
- **L3 A healer's spell counted as shooting power** in `_field`'s outshot rule. New `SideAI._shots(u)`: 0 for a mage whose
  spell kind is in `BattleSim.OWN_SPELLS` (heal, buff), else `_dps(u)` (a grave fire or a rot hurts, so it counts). Test
  `test_field_ai.gd::test_a_healers_spell_is_no_shots_in_the_outshot_rule` (30 spearmen + 30 Lamp Sisters against 60
  spearmen + 2 archers: stance "hold" before, "advance" after).
- **L4 Auto-resolve kept engines.** `AutoResolve.keep_of(key, n, field)` is 0 for an engine, as in `BattleSim.result` (a beaten
  side's engines are lost). Test `test_auto_resolve.gd::test_the_loser_of_a_field_battle_loses_its_engines` (8 rams, 2 survived
  before, 0 after, five seeds).
- **L5 Frame time.** `SimUnit.mage` (`spell != ""`, set in `from_data`) replaces the string compares in `_update` (twice per unit
  per step), `_think`, `_update_up`, `_is_rng` and `SideAI._dps`; `_set_mods` uses locals and writes `_speed` once; the engine's
  "only push off smaller own troops" test left the shared `_crowd_push` hot loop for its own copy `_engine_push` (the loop is the
  inner loop of every think). The bool alone changed nothing measurable (the compare was cheap); the crowd loop was worth about
  0.15 ms. `--profile` field, `--size=1.99 --seed=1`, run in turns on a machine with other Godot jobs (noise about 0.2 ms):
  phase-6 code (`9a00148`) 12.5 to 12.8 ms, Part 1 head before the fix 13.0 to 13.3 ms, after 12.85 to 13.15 ms (limit 13.6);
  roster 11.9 to 12.0 ms before and after. Not all of the +0.5 ms drift is recovered: `think` 8.55 to 8.95 ms, `orders` 0.36
  to 0.43 ms, `move` 2.85 to 2.96 ms (class and place lookups per AI think, `fx_*` multiplies, the engine branches). A skip of
  `_set_mods` in `_think` when ground and shape are unchanged was rejected: `_rout` and the rally change `u.shape` without it, so
  the result would not be bit-identical. Bit-identical check: `BATTLE` lines of field and roster (winner, time, survivors)
  are the same before and after.
- **L6 Hard-coded `"siege"` in `CampaignAI`.** `_capped` (twice) and `_sortie_units`
  ask `GameData.place_of(cls) == "rear"` (the siege class's place) instead of `cls == "siege"`. Behaviour unchanged (covered by
  `test_ai_caps_its_mages_and_its_rams`, `test_a_sortie_takes_the_siege_troops_whole`); no extra test. `AutoResolve`'s `tune` stays.

**After the fixes**: `tests/siege_balance.gd -- --rams=2 --cases=rams` (the other cases take over 3 min a battle on this machine, and
have no mages or buffs, so none of the fixes touches them): `SIEGE ladders=0 rams=2 case=rams wins=0/5 gate_break_s=167.6 time_s=221.6
breaks=5 breaks_600=5 lost_whole=0 attackers=1010 ratio=1.50`, the same as at Task 5. Self-check `build/sc_fix.log`: `TESTS passed=1180
failed=0`, the eight scripted battles with the winners and times of Task 11 (skirmish 147.3 s, last_stand 65.7 s, mirror 139.1 s,
field 69.2 s, siege 151.3 s, defence 900.0 s, crossing 174.4 s, roster 123.3 s), the same `CAMPAIGN` line, `exit=0`.

## Task 13: The Beasts

**Built** (worktree `p7-t13`):
- Data (`GameData.UNITS`): the ten Beasts blocks of Ruling 1b (keys of the Task 13b models): Tusk Brute, Gorehorn,
  Bramblehide, Horned Colossus, Centaur Skirmisher, Centaur Lancer, Centaur Bowman, Stampede Lord, War-Hound, Horn-Caller.
  Promotion: brute -> gorehorn / bramblehide (up 35), centaur -> centaur_lancer / centaur_bow (up 60), centaur_lancer ->
  stampede_lord (up 80). `FACTIONS.beasts` "The Briarhorn Kin" (colour #8b6a3e, `campaign = false`, no hero, no rivals,
  recruits `[[brute, war_hound], [centaur], [horn_caller], [colossus]]`). `SPELLS.war_horn` (buff, as steadfast) and
  `EFFECTS.frenzy` (speed x1.2, damage x1.2, 8 s). New field `cleave` (header comment); `GameData.campaign_factions()`.
- Mounted shooter: no new sim rule was needed. A unit with reach >= `RANGED_REACH` is `ranged` already, so a `cav` troop
  with reach 35 / 65 shoots as a shooter (min_reach 4, melee_dmg 0.4 x dmg as the bows) and keeps its class: horse speed,
  the cavalry terrain mods, the class counters of cavalry (its shots do x1.5 to shooters and mages, x0.7 to infantry;
  archers do x0.7 to it). The two places that needed it: `SideAI._dps` counts a mounted shooter with the ranged weight
  (`AI_CLASS_DPS.rng`, as the shooter it is; else 50 centaurs counted like 2 archers in the odds and the outshot rule),
  and `SideAI._flank` -> new `_skirmish`: a side's mounted shooters (ranged troops of the "flank" place) get Charge from
  the first second (a shooter's Charge rides until its target is in reach and shoots from there); the other riders keep
  the wing plan, and `_flank` / `_wings` now order only those riders (an all-cavalry order would have re-banded the
  shooters every second). Not in the river plan (riders wait at `rest` there, as before).
- `cleave` (`BattleSim._hit`, `_cleaved`): a melee blow of a troop with `cleave` N also strikes up to N - 1 more foes:
  living, on the striker's level, their edge within its reach, in front of it (towards the target, inside the front arc
  `FLANK_COS`; never one behind), nearest first then id. Each is a full hit (own event, flank / rear rules, death, morale)
  after the target's, so the charge bonus lands on the target only. `_hit` keeps its old order of writes for every
  other troop (state hashes of all seven presets unchanged, `test_classes`).
- Campaign: `Campaign.faction_kinds` and the new-campaign screen (`_step_kind`, `--faction=`) take only
  `campaign_factions()`, so no generated map, rival or "You play" pick holds the Beasts.
- Preset `starters` (in `Presets.names()` and the quick battle menu, with a description; not in the self-check): every
  Beasts type (person's side, no Captain, 440 troops, 24330 gold) against the Humans' roster without Captain and ram (398,
  23250 gold). Task 13d puts the Cult on side 1.
- Stat panel: a "Cleave" row ("hits up to 3 foes"). Help: the traits page has a line for the Colossus ("each blow hits up
  to 3 foes in front of it") and for each mounted shooter; the classes-and-mages page lists the Horn-Caller's war horn from
  `SPELLS`; the siege page's arcing-shooter sentence now wraps (the Centaur Bowman made it 1355 px wide).
- `tests/render_units_shot.gd`: the Beasts stand-in map is gone (their data exists).

**Differs from the plan**
- Colossus radius 1.2, not 1.6: `BattleSim.CELL` (2.4) must stay twice the largest radius (the crowd push only looks at
  the 3 x 3 cells); a bigger cell changes every preset's hash. 1.2 is the ram's.
- Horn-Caller: `cls` inf with `spell` war_horn as the plan says, so it stands in the infantry line and is no mage
  (`test_mages` now allows a spell troop of sub `horn`). Its `dmg` is 0 (a buff has no power, as the Chaplain), its 8 is
  `melee_dmg` (inside min_reach 4). attack_time 8, not 10 (tuning, below). The table's charge 1.3 on it and the
  centaurs' charge 2.0 / 1.8 are left out: a ranged troop never gets a charge bonus (`Combat.charge_applies`).
- Brute charge 1.5, not 1.8 (tuning, below).
- Hiring buildings are stand-ins until phase 8: brute and war_hound barracks 1, centaur stable 2, horn_caller barracks 2,
  colossus barracks 3 (batch 1). Upkeep 0.4 % of the hire price (brute 1.0, hound 0.5, centaur 1.8, horn 2.8, Colossus 12),
  tier 2 as the source, tier 3 x1.5 (stampede_lord 2.7); Colossus food 4.
- Icons reuse glyphs: brute sword, gorehorn charge, bramblehide spear, Colossus skull, horn_caller war_cry, centaur arrows,
  centaur_lancer lance, centaur_bow bow, stampede_lord banner, war_hound tusks.
- `starters` fights the Humans until 13d (the Cult has no data yet).
- Tests that looped every faction now loop `campaign_factions()` (`test_generated_start`, `test_new_campaign`,
  `test_raise_army` captain names); `test_promotion` counts 17 pairs; `test_traits` lists the Beasts' traited types;
  `test_mages`' roster test checks the spells of the troops in the roster battle (it has no Beasts).

**Tests** `tests/test_beasts.gd` (red first: the script did not load), 8 tests: the roster as data (ten keys, recruits,
`campaign = false`, no mage or siege class), promotion lists resolve (targets exist, one tier up, same faction, `up` on
the source; `Campaign.unit_value`: gorehorn 60, centaur_lancer / centaur_bow 105, stampede_lord 185, Colossus 300), a
centaur shoots while it keeps riding range (Charge at a holding recruit 100 m off: > 27 m in 2 s, only shots, never
closer than 0.8 x reach), cleave hits the target and the two nearest in front, not a fourth, never one behind, never an
own troop; no cleave hits one; the war horn's frenzy on the troops within 12 m of the one nearest the foe; the computer's
centaurs shoot before its brutes strike; `campaign_factions()` and `faction_kinds` never give the Beasts. Plus
`test_generated_start::test_no_generated_campaign_has_a_faction_kept_out_of_the_campaign` (every campaign kind, every map
size at its most factions), `test_unit_models::test_beasts_models_exist` now over `GameData.UNITS` (10 types),
`test_unit_stats` (Cleave row iff `cleave`, plain words), and the blocks pass `test_classes`, `test_unit_stats`,
`test_unit_models`, `test_upkeep`, `test_recruit_buildings`, `test_campaign_state`, `test_promotion`.

**Balance** (every side computer-played, field arena as `Presets.make("field")` lays it out)
- `tests/mage_check.gd -- --only=war_horn` (120 spearmen + 6 Horn-Callers against 128 spearmen): plan numbers (10 m,
  damage x1.15, every 10 s) **0/5**; 12 m, x1.15, every 8 s 2/5; 10 m, x1.3, every 8 s 2/5; 12 m, x1.25, every 8 s 2/5;
  **12 m, x1.2, every 8 s 3/5** (final: `MAGE spell=war_horn ... wins=3/5 (0:266s 0:290s 0:332s 0:336s 0:458s)`). The
  Horn-Callers stand in the line, so 4 of 6 die by 110 s (seed 1); every 8 s keeps frenzy up all the time.
- Brutes against recruits of the same gold (120 against 150, seeds 1 to 4): charge 1.8 (plan) **4/4, the brutes losing
  1 to 20 men**; 1.3: 0/4 (they rout, morale 35); 1.5: **2/4** (final); 1.6: 4/4.
- Same gold, one class each (seeds 1 to 4): gorehorn 60 + bramblehide 60 against swordsman 72 + spearman 72: Beasts 0/4;
  centaur_lancer 30 + stampede_lord 20 against rider 45 + knight 28: 1/4; centaur 50 + centaur_bow 30 against hunter 90 +
  archer 60 + crossbowman 30: draws at the 600 s cap (only shooters on both sides).
- `starters` (seeds 1 to 4, size 1): the Beasts win every time and lose 28 to 70 of 440, the Humans 288 to 359 of 398
  (most of them run). **This is not the Beasts' numbers**: a same-gold Humans army of only swordsmen and spearmen (465)
  beats the same Humans roster just as badly (31 and 34 lost against 285 and 326, seeds 1 and 2), and swordsmen +
  spearmen + riders + knights (360) too (32 and 35 against 366 and 354). The computer's mixed, shooter-heavy roster loses
  to a melee army of the same gold. Open for the owner (or Task 16's exit test, which compares make-ups).
- Scripted `starters` seed 1 at size 1: `winner=0 time=152.7`, step_avg about 4 ms.

**Frame time** (alone; old and new sim files run in turns on the same build):
- field `--size=1.99 --profile`: before 12.91 / 12.95 / 12.99 / 13.08 ms, after 12.96 / 13.05 ms (limit 13.6). A first
  version that split `_hit` into a `_strike` call per hit cost +0.3 ms (13.23 / 13.32); the cleave loop now sits inside
  `_hit` (a `swept` flag), which is within the noise.
- roster `--size=1.99 --profile`: before 11.88 ms, after 11.86 ms. starters at size 1.99: 8.62 ms (1651 units).

**Screenshots** (1280x800, `build/shots/t13/`): `starters_watch_7s.png` (`render_battle_shot.gd --preset=starters --watch
--seconds=7 --distance=50`): the Beasts' infantry block (sword banner) marching, the two Horned Colossi beside it as big
hunched blue figures with clubs, the centaur bands (bow and arrows banners) already ridden out to the Humans' red riders
by the forest. `starters_watch_16s.png`: the centaurs on the left wing shooting (a javelin trace line to the foe), the
Beasts' infantry wheeling onto the Humans' line by the forest (a red-framed, wavering spear banner), the Colossi in the
middle. `b_stats_colossus.png` / `b_stats_centaur.png` / `b_stats_horn_caller.png` (`--preset=starters --shot=...
--stats-keys=...`): the Colossus card (Health 15300, Kind Monster, "Cleave hits up to 3 foes"), the centaur card
(Ranged 2.4, Reach 35 m min 4, Speed 16 m/s, Class Cavalry, "+1.2 vs Ranged / Mages / Siege", "-0.7 vs Infantry"); the top
bar reads "The Briarhorn Kin 440 / The Lantern Holds 398" (the Horn-Caller card: Class Infantry, Kind Horn, Spell War horn
and its words, "Ranged 0" as the Chaplain's card shows), "No Captain", "Command mode"; the command bar after the shot's
Split shows the Beasts' subclasses in slots 1, 3, 5 to 9. `b_help8.png`: the traits page with the Beasts' six lines fits
(11 lines; the Cult will fill it: 13d may need a second traits page). `quick_battle.png`: "Starters" fits as the ninth
plate with its description.

**Self-check** `tools/selfcheck_logged.sh build/sc_t13.log`: `TESTS passed=1192 failed=0`, the eight scripted battles with
the winners and times of Task 11 and the Part 1 fixes (skirmish 147.3 s, last_stand 65.7 s, mirror 139.1 s, field 69.2 s,
siege 151.3 s, defence 900.0 s, crossing 174.4 s, roster 123.3 s: no BATTLE line changed), `CAMPAIGN seed=1 turns=7
result=loss ... winner=1`, last line `exit=0`.

**For the owner / open**
- The Beasts are quick-battle only: Quick battle -> Starters (the person leads the Beasts, no Captain, Command mode).
- The mixed Humans roster losing to any same-gold melee army is a computer-plan matter (it holds its shooters and mages
  back while the melee closes), not this task's; Task 16's exit test should look at it.
- Riders do not hunt mounted shooters as they hunt archers (`_is_rng` stays shooters and mages); a centaur charged by a
  rider stands and shoots (no kiting). Later, if the owner wants horse archers to skirmish away.
- `gdscript-formatter` on a whole existing file re-wraps many untouched lines (1092 lines of diff instead of 393 here); it
  was run and then undone, only the new `tests/test_beasts.gd` is formatted.

## Task 13d: The Cult

**Built** (worktree `p7-t13d`):
- Data (`GameData.UNITS`, after the Beasts' blocks): the fourteen Cult blocks of Ruling 1b with the Task 13c model keys:
  Zealot, Flagellant, Ashguard, Pyre Warden, Ash Slinger, Penitent Crossbow, Pyre Priest, Veiled Seer, Ember Mother,
  Fiend-Caller, Horror-Binder, Ash Fiend, Bound Horror, Martyr Ram. Promotion: zealot -> flagellant / ashguard (up 35),
  flagellant -> pyre_warden (up 60), slinger -> penitent_xbow (up 30). `FACTIONS.cult` "The Sallow Covenant" (colour
  #7a6a9e, `campaign = false`, no hero, no rivals, recruits `[[zealot, slinger], [pyre_priest, veiled_seer, ember_mother],
  [fiend_caller, horror_binder], [martyr_ram]]`). `SPELLS` ash_storm, blind, ember_mend, call_fiends, bind_horror;
  `EFFECTS.blind`. New fields (header comments): `summoned` and `martyr` on units; `kind = "summon"` with `unit`, `count`,
  `max_alive`, `uses` (0 = no limit), `near`; `pick = "shooter"` (a curse) and `sacrifice` (a heal) on spells.
- Summon rule (`BattleSim._cast_summon`, `_spawn_summons`, `_unsummoned`, `_vanish_summons`): a summoner casts with a foe
  within `near` (60 m) and fewer than `max_alive` of its own called troops alive or on their way (`SimUnit.called`), while
  it has uses left (`casts_left`). The troops are queued and spawn at the start of the next step (before the grids, as
  wave units), side by side 1.2 m apart, 2 m in front of the caster towards the foe, in casting (id) order; they join the
  infantry band like any new troop, so the computer's line takes them in ("the Horror goes with the infantry"). Summoned
  troops (`SimUnit.summoned`) count for nothing that ends a battle (`_sides_in_play`, `fighting`), never appear in
  `result()` (no loss, no survivor, so never in the army after), and auto-resolve skips them (`_totals`, `_pierce`). While
  any live, `_vanish_summons` runs each step: a side with nothing else fighting and no waves to come has its summoned
  troops vanish (dead, a `death` event, no death shock). They crumble, never rout (`breaks = "crumble"`).
- Sacrifice heal (`_cast_heal` with `sacrifice`, `_sacrifice`): ember_mend heals as mend; each heal takes half of it from
  the nearest own `martyr` troop (Zealot, Flagellant, Ashguard, Pyre Warden) in the mother's reach other than the one
  healed; the donor keeps at least `SACRIFICE_KEEP` (0.05) health and the heal shrinks to what it could pay; with no donor
  that troop gets no heal.
- blind: a curse with `pick = "shooter"` (`_cursed_before` gains a `shooters` flag): not yet blind first, then a foe
  shooter or mage (not the Captain), then the nearest. ash_storm is a plain area spell with `friendly` 1.0 (no new code).
- Preset `starters`: the Beasts (person's side) against every hired Cult type but the Martyr Ram (534 troops, 24280 gold
  by `Campaign.unit_value`, the Beasts 24330); the quick battle menu's description says so.
- Help: the "Classes and mages" page lost its spell lines to a new page "SPELLS" (one line per spell troop; with five
  more spells the old page needed 1068 px) and gained a sentence on called troops (names from the `summoned` blocks); the
  traits page has lines for the martyrs and the summoned. 14 help pages now. Stat panel: "Called" (never a loss, never
  routs) and "Martyr" (heals cost it health) rows; a summoned troop's Tier row reads "1, called".
- View: no change. A summon is a `spell` event like any other, so the existing ring (spell colour, `radius` 3 m) is drawn
  where the troops arrive and the caster's own banner flashes.

**Differs from the plan**
- Tuned for `mage_check.gd` (below): Ash Fiend hp 30 (plan 45); Pyre Priest power 16 (12) and ash_storm `morale` 3 (none
  in the plan; more power alone made it worse, it burns more of its own); Veiled Seer power 120 (10) and `EFFECTS.blind`
  attack time x2 for 20 s (plan x1.5 for 10 s: 0/5 or 1/5 at every power tried). Ember Mother and Horror-Binder keep the
  plan's numbers.
- ember_mend's MAGE line is not "spearmen + mothers": with no Zealot-line troop the mothers heal nothing. `mage_check.gd`
  has `MIX_OF`: 100 spearmen + 40 zealots + 6 mothers against the same mix with the mothers' gold in 10 more spearmen. A
  pure-Zealot base (240 + 6 against 259) lost 1/5 or 2/5 at every heal power up to 100 every 1.5 s: Zealot fights end in
  a morale cascade in 60 to 250 s, heals do not help there.
- Summoned troops get a `tier` (1, "called" on the card): `test_traits` wants a tier on every troop.
- `ai_dps` of the two summons (8 and 10) are guesses, not measurements: what a summon gives is the troops it keeps alive,
  and those count in the odds themselves once called. mage_check's SPELL line for them prints troops per cast, not dps.
- Summoner on a wall-top (a Cult garrison): the troops spawn at the nearest free ground to their place, which may be
  outside the wall. Not handled (the Cult is quick-battle only; Task 15's built sieges can show it).
- Test adaptations: `test_upkeep` (a summoned troop has no upkeep), `test_promotion` (21 pairs; summoned troops have no
  value), `test_traits` (three Cult traited types), `test_battle_panel` (the foe army is the Dead's types only: an army
  never holds another faction's), `test_help_pages` (14 pages, the spells page, the arcing-fire list wraps now that Ash
  Slingers are in it), `test_unit_stats` (Called / Martyr rows, the Tier word).

**Tests** (`tests/test_mages.gd`, red first: 10 failed, then 32 passed): the roster as data (fourteen keys, recruits,
`campaign = false`, no cavalry, only the demons summoned and never hired, promotions one tier up, `unit_value` of the
hired types, ash_storm burns its own at x1), a Fiend-Caller never has more than 8 of its own alive (4, 8, a third call
gives nothing, one dies, the next call brings it back to 8), a summoner waits for a foe within 60 m, the Horror-Binder
casts once, a side with only demons left is beaten and they vanish, summoned troops are never losses or survivors and
auto-resolve skips them, ember_mend takes its share from the nearest Zealot-line troop (not a nearer spearman, not a
farther flagellant), it never kills its sacrifice and heals nothing with none in reach, blind takes the shooter first and
slows it, the same seed twice gives the same `state_hash` with summons (a 47 + 50 battle, 900 steps). Every spell is
whole (`summon` kind: what it calls exists and is `summoned`, numbers, its desc names its 60 m).

**Balance** (`tests/mage_check.gd`, 5 seeds, field, every side computer-played; final data)
- `MAGE spell=ash_storm army=120xspearman+6xpyre_priest foe=131xspearman wins=3/5` (power 12: 1/5, 20: 0/5, 16 + morale 3: 3/5)
- `MAGE spell=blind ... foe=130xspearman wins=3/5` (power 10 / 60 / 100 with x1.5 for 10 s: 0/5, 0/5, 0/5; x2 for 10 s at
  80: 1/5; x2 for 20 s: power 80 0/5, 100 2/5 (4/5 once with ai_dps 2.0), 120 3/5, 140 1/5. This line is noise-bound:
  the curse hardly matters against spearmen, the seed decides. The Seer's job is shooters.)
- `MAGE spell=ember_mend army={spearman 100, zealot 40, ember_mother 6} foe={spearman 110, zealot 40} wins=3/5`, 4.89
  health/s per mother (ai_dps 5.0).
- `MAGE spell=call_fiends army=120xspearman+6xfiend_caller foe=132xspearman wins=3/5` (fiend hp 45: 5/5; 30: 3/5)
- `MAGE spell=bind_horror army=120xspearman+6xhorror_binder foe=144xspearman wins=4/5` (plan numbers)
- A side bias shows in some lines: ash_storm's five battles were all won by side 0 (the mage side on seeds 1, 3, 5).
- `starters` (seed 1, size 1, all computer-played): the Cult wins at 228 to 288 s; at size 1.99 the Beasts won (343.9 s).
  Summons start at 5.9 s (the centaurs ride within 60 m of the mages at once); 239 troops called in a 229 s battle.

**Frame time** (old and new sim in turns, the base files copied to the scratchpad):
- field `--size=1.99 --profile`: before 13.03 / 12.92 ms, after 13.15 / 13.12 ms (limit 13.6). No summon code runs
  there but two checks per step (`_summons`, `_summoned_alive`) and `not u.summoned` in the end-of-battle loops.
- roster `--size=1.99 --profile`: before 12.15 / 11.94 ms, after 12.12 / 12.11 ms (limit 13.4).
- starters `--size=1.99 --profile`: 6.84 ms (peak 2022 units: called troops come on top of MAX_BATTLE_UNITS; nothing
  caps them but `max_alive` per caster), step_max 124.9 ms (the old Beasts-against-Humans starters: 159.5).

**Screenshots** (1280x800, `build/shots/t13d/`, looked at):
- `starters_bind_horror.png` (`render_battle_shot.gd --preset=starters --watch --seconds=5 --spell=bind_horror
  --distance=30`): the Cult army in its block, the mages behind the shooters with their banners, purple bind_horror rings and
  red call_fiends rings among them at 6 s; the troops arrive the step after.
- `starters_demons_close.png` (`--seconds=9 --focus=302,156 --distance=16`): three Bound Horrors (big hunched purple
  bodies, bone horns, team-red harness) and small burning Ash Fiends pushing forward through their own shooters, the
  summoners standing on their lit rings, the Ember Mothers' heart banner.
- `starters_call_fiends.png` (at 21 s, `--distance=40`): the melee, ash_storm and call_fiends rings in orange and red; a
  stack of summon rings where the callers stand. The rings of ash_storm, ember_mend and call_fiends are all orange-red
  and hard to tell apart; real spell looks are phase 10.
- `b_stats_bound_horror.png`, `b_stats_ember_mother.png`, `b_stats_fiend_caller.png`, `b_stats_zealot.png`,
  `b_stats_ash_fiend.png` (`godot --path . -- --preset=starters --shot=... --stats-keys=...`): the Horror's card (Health
  12750, Kind Demon, "Cleave hits up to 3 foes", "Called never a loss, never routs"), the Ember Mother's card with its
  spell words (fits), the top bar "The Briarhorn Kin 432 / The Sallow Covenant 574". `b_help8.png`: the SPELLS page fits
  (its last line ends just above the buttons).

**For the owner / open**
- The Cult is quick-battle only: Quick battle -> Starters (you lead the Beasts against it).
- Summoned demons walk from behind the shooters to the front (they spawn beside their summoner); they push through their
  own ranks on the way.
- The blind line of `mage_check` is noise: against spearmen the Seer barely matters. If the owner wants it to pay off
  only against shooters, its power can go back down (a MATCH line against an archer army would show it).
- Final numbers for `docs/decisions.md` wait for Task 16's close, as Task 13's did.
- Finished by the main session after the owner's stop (2026-11-28): the self-check found two help faults, fixed. The
  campaign help listed the Cult's troops (Martyr Ram, its batches and tiers; page 2 needed 816 px): `CampaignHelp`
  now skips troops of a faction with `campaign = false` (`_in_campaign`). The battle help said "... and The Sallow
  Covenant do not run": only its called troops crumble, so the crumble sentence leaves `summoned` blocks out (the mages
  page says it). Selfcheck 1202 tests exit 0.


## Task 15: Quick battle builder

**Built** (worktree `p7-t15`):
- `game/army_builder.gd` + `.tscn` (`ArmyBuilder`, a Control; the state and the rules are plain members, the screen follows
  them, so the tests drive it without a window): two sides, each a faction (a plate cycles through all four, `GameData.FACTIONS`
  keys, the Beasts and the Cult too), who plays it (a plate, "Person" / "Computer", a person on one side at most: giving it to a
  side takes it from the other), and its own gold budget (`CampaignData.QUICK_BUDGETS` 5000 / 10000 / 20000 / 40000, default
  20000, one plate cycles it; a new budget empties both armies). Cards are `UnitCard`s with `set_price` (the price of one
  batch, red when it cannot be paid): a click buys a batch (`Campaign.batch`: 10, mages 2, engines 1), a right click or Delete
  on a focused card sells one. An info line under the panels names the card under the pointer or focus (name, class, tier,
  batch, price, price each, bought). Refusals (gold, cap) show in a red line under it.
- What a faction offers (`ArmyBuilder.buyable`): its `recruits` and, down each type's `next`, what they promote to, so every
  type that exists as an army troop; never a summoned type (Ash Fiend, Bound Horror) and never the Captain (comes free with the
  Humans, `FACTIONS.humans.hero`, and counts as one man against the cap). Price = `Campaign.unit_value` (hire plus the
  promotions), `ArmyBuilder.price(units)`; `batch_price(key)`.
- Cap: both sides together at most `GameData.MAX_BATTLE_UNITS` men, the Captain counted; a buy past it is refused.
- Ground plate cycles plain, hills, forest, marsh, river (`CampaignData.GROUND`) and siege. In a siege the left side attacks
  and pays its ladders (`CampaignData.QUICK_LADDER_PRICE` 40 each, up to the town's four ladder spots), the right side holds the
  town and pays its wall and towers: `ArmyBuilder.wall_price(wall, towers)` is every `BUILDINGS.wall` and `BUILDINGS.towers`
  level up to the level chosen (towers need wall 1, `requires`); `siege_price(wall, towers, ladders)` is all three. Steppers
  (-/+) set the wall level (0 to 2), the tower level (0 to 2, 0 / 2 / 4 towers) and the ladders; a siege starts with wall level 1
  and `Presets.SIEGE_LADDERS` ladders as far as the gold goes; no wall takes towers and ladders with it.
- `Presets.built(sides, ground, siege, seed) -> BattleSetup`: the sides' units as given (no battle size, no cap, `size` 1.0),
  the faction's own hero, at most one "human" side (the first; any other becomes "ai"), a field battle on the ground's terrain
  (`BattleSetup.ground_terrain`, the river from `add_river`, the second side the `holder` as in a campaign field battle), a
  siege of the `town` layout with the gate hit points of the wall level (`BUILDINGS.wall.gate_hp`) and `ladders` of
  `siege.ladders`. `ArmyBuilder.make_setup(seed)` is the builder's own call to it.
- The quick battle menu has a "Build armies" plate after Starters (its description in the side panel); Esc or Back return
  to the menu. "New map" rerolls the seed (the terrain). "Fight" refuses a side with no troops.
- `docs/decisions.md`: the builder under the mouse-first list for phase 11.

**Differs from the plan**
- A siege is always the `town` layout, the right side always holds it (to defend with a faction, put it on the right and
  set who plays it). No village or city size, no choice of defender: neither is in Ruling 20.
- An info line instead of tooltips for the card text (a tooltip lags and the pad cannot show one); the cards have no name on
  them, as everywhere in the game.
- Extra API beyond the plan's `price` and `siege_price`: `buyable`, `batch_price`, `wall_price`, `factions` (statics) and
  `buy`, `sell`, `left`, `men`, `set_*`, `step_*`, `make_setup` (instance) so the tests do not need a window.

**Tests** (`tests/test_army_builder.gd`, red first: script did not load, then 14 passed): price of a mix is the sum of
`unit_value` times count; every faction is offered with its hired types and what they promote to, never a called troop or
the Captain; a click buys a batch (10, 2, 1) and a right click sells one; a buy past the gold is refused (knights until the
gold runs out); a buy past `MAX_BATTLE_UNITS` is refused for both sides and a sell makes room; the Captain counts; siege prices
from `BUILDINGS`; the right side pays the right part and the wall takes towers and ladders with it; ladders stop at the spots;
`Presets.built` gives the counts exactly (900 + 1500 with no cap) and one person at most; a river and a siege (tower count,
ladders, gate hit points of the level, no wall no gate); a Beasts against Cult built battle runs 60 s (116 men, every side
computer-played) without errors; the screen builds one card per type, counts follow a buy, a right click and Delete sell.
Also run by hand: a Beasts against Cult siege and river battle loaded into `battle.tscn` for 90 frames, no errors.

**Screenshots** (1280x800, `build/shots/t15/`, looked at; `render_menu_shot.gd --scene=army_builder [--faction0= --faction1=
--ground= --wall= --towers= --ladders= --budget= --spend=<share> --hover=<key>]`):
- `empty.png`: Humans against the Dead, 20000 each, plain: 15 cards in three rows on the left (batch prices 80 to 1300), 9 on
  the right, "Gold left 20000 of 20000, 0 troops, a Captain", ground / gold / map / Fight / Back plates under the panels.
- `half.png`: both about half spent (9600 and 9960 left, 165 and 326 troops), the info line reading "Spearman, infantry tier
  2: 10 for 500 g (50 g each), 20 bought. Right click sells one batch."
- `siege.png`: Beasts attacking, the Cult holding: headings "Attacks the town" / "Holds the town", Ladders 4 (40 g each) under
  the left panel, Wall level 1 and Towers 4 steppers under the right one, 11980 left each.
- `menu.png`: the quick battle menu with the new plate focused; 12 plates still fit at 800 px.

**For the owner / open**
- Balance of a built army is not judged here: Task 16 measures the exit test (Ruling 22) from this builder.
- Not tested: pad use of the screen (cards and plates take focus, selling needs a right click or Delete), the Deck.
- The called troops (Cult summons) come on top of the cap, as in `starters`.

## Task 14: Mangonel and breakable towers

**Built** (worktree `p7-t14`; started by one agent, stopped by the owner, finished by a second from its uncommitted diff):
- Data: `GameData.UNITS.mangonel` (Humans, siege / engine, hp 200, reach 120 m, 5000 on a structure every 8 s, speed 3,
  armour 1, upkeep 20, food 4, radius 1.2, cost 250, workshop level 2, batch 1; `FACTIONS.humans.recruits` last list
  `["ram", "mangonel"]`). `CampaignData.BUILDINGS.towers.tower_hp` [0, 4000, 6000] by the wall level, `BattleSetup.tower_hp`
  (set by `add_city`), `CampaignData.AUTO_MANGONEL_TOWER` 0.5.
- Sim: towers get `tower_hp x GATE_HP_SCALE x size` hit points; a dead tower is skipped in `step` (no shots), its men stay
  where they stand (the block is still wall-top); `_die` of a structure other than the gate sends a `tower_break` event.
  `_engine_mark`: a shooting engine's mark is the foe's nearest standing tower, then the standing gate, never a troop (a
  defending mangonel has none). Under Charge it stands at `STOP_AT` x reach (108 m, out of a tower's 90 m) from its mark,
  side by side `ENGINE_GAP` 3 m apart across the line of fire.
- View: `CityView` draws a `tower_broken` twin for each tower (hidden), `break_tower(i)` swaps them with a dust puff;
  `BattleView.sync` calls it from the sim's state (as the gate). `BattleAudio` plays the gate crash for `tower_break`.
  Models: `tools/blender/city.py` piece `tower_broken` (no crown, stubs and a fallen block), `tools/blender/units.py`
  `mangonel` (`assets/models/mangonel.glb` / `_ss.glb`).
- Auto-resolve: each of the attacker's mangonels takes `AUTO_MANGONEL_TOWER` of the counted tower damage (all of it at
  most), `AutoResolve._mangonels` (engines with reach >= `RANGED_REACH`).
- Help: the siege page says only an engine that shoots breaks a tower (it shoots no more, its men stay, whole again after
  the battle); the siege troops page lists the shooting engines with their reach and their order (towers, then the gate,
  they stand beyond a tower's reach under Charge). Stat panel: "Engine: hits towers, then gates" for the Mangonel.
- `tests/siege_balance.gd`: case `mangonels` (`--mangonels=N`, walls_hold's town, wall 2, 4 towers, 1.5 x attacker plus N
  Mangonels), `towers_down` / `towers_s` on every SIEGE line; each battle in its own process (`--jobs=N`, default 6).
  `tests/auto_resolve_check.gd`: matchups 88 to 91 (`AUTO_MANGONEL`, `AUTO_MANGONEL_FIT`). `tests/render_battle_shot.gd
  --mangonels=N`.

**Differs from the plan**
- The besieger's stand is in `BattleSim._think` (the `u.engine and u.ranged` branch), not `sim/side_ai.gd`: the stand
  is a rule of the unit under Charge, so the person's mangonels get it too, as `_ladder_columns` does for ladders. The
  computer's siege plan already gives its siege class Charge at once; side_ai needed no change.
- The stand is 0.9 x reach from the mark (`STOP_AT`, the stop every shooter uses), the plan's number.

**The siege_balance "no SIEGE line in 21 minutes" bug**: no hang. Lines were printed only after all five seeds of a case,
walls_hold comes first, and its battles run to the 900 s siege limit (the defender holds the gate since phase 6's battle
pace) with 1010 attackers: one battle took 390.8 s alone (`build/t14/sb1_walls_hold.log`), so the first line came after
about 33 min. CLAUDE.md's "about 2.5 min" was from phase 2 (battles of 42 to 72 s); phase 6 already measured 3164 s.
Fix: each battle runs as a child process (`--run=<case>:<seed>`, result in `build/siege_runs/`), six at a time; CLAUDE.md
updated. Measured: all cases with `--rams=2 --mangonels=2` **2219 s** (37 min) with `--jobs=6` while the eight
auto-resolve shards and another worktree's self-check ran beside it (load 17 on 12 threads); alone it should be about
three walls_hold battles' length, 15 to 20 min (not measured alone).

**Tests** `tests/test_towers.gd` (19 tests, 10 new): tower hit points from the wall level (and x the battle size), the
mangonel block, **one mangonel alone breaks a level 1 tower in 120.5 s** (`MANGONEL_TOWER level=1 s=120.5`, target 90 to
150, march included) with the gate standing, towers first then the gate, the computer's mangonel stands at 108 m +- 4
beyond the tower's reach, a mangonel never shoots a troop (siege 200 s with foes in reach, and a field battle: no shot at
all), a broken tower stops shooting and its archers stay on its block, the view draws it broken (piece counts 1 / 1),
mangonels lower the counted tower damage and never below no towers. Also `test_ranged` (engines are not bows),
`test_classes` (siege and defence hashes moved by the towers' hit points only), `test_upkeep`, `test_recruit_buildings`,
`test_unit_stats`, `test_morale` (its siege hash 2063900317 -> 2220296395, only the towers' hit points: with the old
8.5 written back the hash is the old one), `test_campaign_ai` (the farm-before-market setup has workshop 2 now: the
computer builds its hiring buildings up to the level its troops need, and the Mangonel needs workshop 2).

**Balance** (`tests/siege_balance.gd -- --rams=2 --mangonels=2`, 5 seeds):
- walls_hold 5/5 (gate never broken in 900 s), gate_time missed as before, no_walls 0/5, assault 2.5 x 0/5 gate 316.4 s,
  rams breaks_600 5/5 gate 167.6 s: the same as before this task (no case without mangonels changed).
- `case=mangonels wins=1/5 gate_break_s=836.3 time_s=891.1 breaks=4 towers_down=20 towers_s=366.2`: two Mangonels break
  all four level 2 towers in every battle (the last at 366 s median), then the gate in 4 of 5, and the 1.5 x attacker that
  loses walls_hold 5/5 wins 4/5.
- `tests/auto_resolve_check.gd` (8 shards, 2772 s beside the siege run): AUTO 23/24 loss_err 0.168, AUTO_HOLDOUT 29/32
  0.185, AUTO_SIEGE 14/24 0.226, AUTO_ROSTER 4/8 0.171 (Task 11: 0.182), AUTO_MANGONEL 4/4 0.067, AUTO_LOSER 0.157.
  Fit of `AUTO_MANGONEL_TOWER` (all 4/4): 0 -> 0.090, 0.125 -> 0.088, 0.25 -> 0.084, 0.375 -> 0.079, **0.5 -> 0.067**
  (taken; two mangonels then count the towers as gone, which the fights show).

**Frame time** (`scripted_battle.gd --size=1.99 --profile`, seed 1; another worktree's test run beside it): field 13.03 /
13.04 ms (limit 13.6), roster 12.08 / 12.15 ms (limit 13.4; Task 13: 11.86). The roster preset has no mangonel.

**Screenshots** (1280x800, `build/shots/t14/`): `tower_broken.png` (`--preset=siege --mangonels=1 --seconds=118 --watch
--focus=175,75 --distance=60`): the town wall from above, the far tower flat-topped with its crown gone, the near tower
with its full ring of merlons, the gate between them with a spear band on it, the Dead's skull band at the wall, the
mangonel's banner far out on the left. `tower_broken_close.png` (`--focus=175,80 --distance=30`): the broken tower shows
merlon stubs and a fallen block on its top; the whole tower in front keeps every merlon. (The siege preset's first tower
falls at 112.5 s, the second at 233.0 s.)

**Self-check** `tools/selfcheck_logged.sh build/sc_t14.log`: `TESTS passed=1202 failed=0`; BATTLE lines as Task 13's (skirmish
147.3 s, last_stand 65.7 s, mirror 139.1 s, field 69.2 s, siege 151.3 s, defence 900.0 s, crossing 174.4 s) except roster
125.8 s (Task 13: 123.3 s; this branch is on phase-7 at 47d319d); `CAMPAIGN seed=1 turns=7 result=loss ... winner=1`, `exit=0`.

**For the owner / open**
- Towers are whole again after the battle (Ruling 13); lasting damage is later.
- The roster preset and `docs/design.md` 376 ("an engine (the Ram) hits only the gate") do not name the Mangonel yet (Task
  16's docs pass).
- The Dead, Beasts and Cult have no mangonel; the Humans' computer hires it within its siege-class cap (`AI.rams`).

## Task 14b: Mangonels breach walls

**Built** (worktree `p7-t14b`; started by a tier-deep agent that stopped mid-task, finished by the main session from its
uncommitted diff):
- Data: `CampaignData.BUILDINGS.wall.section_hp` [0, 6000, 9000] by the wall level, `GameData.WALL_SECTION` 12 m,
  `GameData.BREACH_FALL` 0.25, `GameData.UNITS.section` (a structure that never shoots), `CampaignData.AUTO_MANGONEL_WALL`
  0.5. `CityLayouts.section_rects(layout, top, bottom, tower_count)` cuts each wall stretch between the arena ends, the
  gate and the tower blocks into sections of about 12 m (cuts on even metres); `BattleSetup.sections` / `section_hp` from
  `add_city`.
- Sim: sections are structure units (in no grid, only a shooting engine aims at one) with `section_hp x GATE_HP_SCALE x
  size` hit points. A dead section is a breach (`_breach`): its rect goes to `BattleSim.breaches`, its cells open on both
  nav grids, its wall-top troops and the climbers of a ladder on it fall (`_fall`: to the nearest free ground spot, in
  their class band, `BREACH_FALL` of their hit points lost, never the last one), that ladder is down for good
  (`ladder_down`), its wall places go, the ladder columns charge (`_columns_charge`, shared with `_open_gate`) and a
  `wall_break` event fires. `town_shut()` (gate standing and no breach) replaces "gate stands" in the ladder columns, the
  climbing, the men in the town opening the gate, the Captain's hold and `SideAI` (the attacker charges through a breach;
  the defender's gate post moves just inside the first breach while the gate stands). A wall-top man who walks onto
  rubble falls; a stair door whose top is in a breach is shut. `_engine_mark`: nearest standing tower, then (while no
  breach is open) the section nearest the engine, then the gate, then any section.
- View: `CityView` draws a `wall_broken` twin of every wall piece (hidden); `break_section(rect)` swaps the pieces in a
  breach and puffs dust; `BattleView` keeps breach ground at land height and hides fallen ladders. `BattleAudio` plays
  the gate crash for `wall_break`. Model: `tools/blender/city.py` piece `wall_broken` (`assets/models/city/wall_broken.glb`).
- Auto-resolve: the attacker's mangonels take `AUTO_MANGONEL_WALL` each of the wall's worth (all of it at most).
- Help: battle siege troops page (order tower, section, gate; a breach, men on it lose 25 %, a ladder on it falls), the
  tower line ("whole again after the battle, as the walls do"), campaign help page 2 ("In battle also Mangonel (a
  breach)"; the ladder work part shortened to "Ladder work in men: Ram 0, Gravedigger 3." so the page still fits 800 px).
  Stat panel: "Engine: hits towers, walls, then gates".
- Tests: new `tests/test_breach.gd` (15: section hp by level, sections cover the wall, lengths, fewer towers longer
  stretches, sections in the battle, one mangonel breaks a level 1 section, a path through the breach only once it
  falls, a wall-top archer drops alive with 25 % lost, a ladder on it falls with its climber, a ram never damages a
  section, the order tower -> section -> gate, the computer storms the breach, same seed same breach, rubble drawn,
  the counted wall drops). `test_towers` order test now expects tower then section. Hashes: `test_classes` siege /
  defence and `test_morale` siege changed on purpose (the sections are extra structure units; the scripted siege and
  defence BATTLE lines are the same as before to the digit). `tests/siege_balance.gd` prints `breaches` / `breach_s`;
  `tests/auto_resolve_check.gd --only=mangonel` re-fights only the mangonel set into the shard files already there;
  `tests/render_battle_shot.gd` prints `BREACHES` and centres on the first one.

**Measured**
- One Mangonel alone breaks a level 1 section in 216.9 s (in range from the start; Task 14: a level 1 tower 120.5 s).
- `siege_balance.gd --cases=mangonels --mangonels=2` (wall 2, 4 towers, 1.5 x attacker): towers_down 20/20 at 366.2 s,
  breaches 5/5, breach_s 634.7 s, defender wins 0/5, gate never broken (they go in through the breach), time 691 s.
  Task 14: wins 1/5, gate broken 4/5 at 836 s.
- `auto_resolve_check.gd` (Task 14's shards, the mangonel set 88-91 re-fought): AUTO 23/24, HOLDOUT 29/32, SIEGE 14/24,
  ROSTER 4/8, AUTO_MANGONEL 4/4 loss_err 0.156 (Task 14: 0.067; the fights changed: breaches make the attacker's win
  cheaper). Fit of `AUTO_MANGONEL_WALL`: 0 -> 0.158, 0.125 -> 0.157, 0.25 -> 0.156, **0.5 -> 0.155** (taken), 1 -> 0.155;
  `AUTO_MANGONEL_TOWER` stays 0.5 (still the lowest, 0.156).
- Frame time (`--size=1.99 --profile`, seed 1): field 13.09 ms (limit 13.6), siege 11.65 ms (phase-7 before: 11.60).
- Self-check `build/sc_t14b.log`: `TESTS passed=1241 failed=0`, BATTLE lines the same as Task 14's, `CAMPAIGN seed=1
  turns=7 result=loss`, `exit=0`.

**Screenshot** `build/shots/t14b/breach.png` (`--preset=siege --towers=0 --mangonels=4 --seconds=140 --watch --distance=50
--yaw=60`): the wall's south end is a heap of rubble, the Humans' file walks along the wall's outer face into the gap,
the first men at it.

**For the owner / open**
- Engines in a line each pick the section nearest themselves, so four mangonels spread over a wide line hit three
  sections at once (first breach at 128 s, not about 55 s with all on one). The owner's rule taken as written; phase E's
  click-to-target fixes it. The south-most section can be the one that falls, at the arena's edge.
- Walls are whole again after the battle, like towers (Ruling 13).

## Task 16: Close

**Exit test** (Ruling 22, `tests/exit_test_p7.gd`, `Presets.built`, every side computer-played, seeds 1 to 3). Humans
"Shield and shot" (200 swordsmen, 125 crossbowmen, 30 lamp sisters, 7 chaplains, 19930 gold, 362 men) and "Horse and
bow" (60 knights, 40 outriders, 55 longbowmen, 66 spearmen, 19950 gold, 221 men), each against 1000 ghouls, 150
chargers, 200 hexers, 20 corpse-candles, 20 rot cantors (19900 gold, 1390 men). Left = troops alive or fled at the end
over troops brought; routed = Humans fled or routing at the end.

| Army | Ground | Humans win | Mean time | Humans left | Dead left | Routed |
|---|---|---|---|---|---|---|
| Shield and shot | plain | 2/3 | 433 s (317, 285, 698) | 0.56 | 0.02 | 0.06 |
| Shield and shot | forest | 3/3 | 311 s | 0.93 | 0.00 | 0.00 |
| Horse and bow | plain | 0/3 | 233 s | 0.04 | 0.76 | 0.04 |
| Horse and bow | forest | 0/3 | 226 s | 0.01 | 0.90 | 0.01 |

The two make-ups play very differently (the Ruling 22 test is met: far more than 10 % apart), but the gap is a balance
question for the owner: at the same gold the elite riders and longbowmen (221 men) are crushed by 1390 Dead, while the
cheaper shield line with healers wins almost whole in forest.

**Whole-Part-2 review** (tier-deep, fresh reviewer, Review Focus 3 and 6; determinism, engines, breaches, summons,
cleave, `campaign = false` factions, builder prices, help text, saves checked clean). Fixed in one round:
1. Mangonels walked along the wall: the section mark was re-picked every think from a stand up to 6 m beside the line of
   fire (half a section), so ties flipped it and the engine moved 12 m, again and again (5 mangonels hit 11 sections).
   Now the marked section is kept until it falls or a breach opens. Test `test_each_mangonel_keeps_its_section` (red
   before: one mangonel hit 5 sections).
2. A summoner on the wall-top called its fiends outside the wall (the point ahead of it lay in the wall block, the
   nearest free cell was outside). Now a wall-top caster calls into the town (`inner`). Test
   `test_a_summoner_on_the_wall_calls_into_the_town` (red before: fiends at x 171, the wall face at 172).
3. Builder: a side with only engines could start (it loses at once); a faction with a Captain picked after the other
   side filled the battle went one over `MAX_BATTLE_UNITS`. Both refused by `ArmyBuilder.start_problem()`, two tests.
4. Owner question, not changed: an army with mangonels but no ram or ladders cannot assault on the map (`can_assault`
   counts `breaks_walls`), though in battle it can breach.

After the fixes: `siege_balance --cases=mangonels --mangonels=2` breaches 5/5 at 631.4 s, defender 0/5; auto-resolve
mangonel set re-fought: AUTO_MANGONEL 4/4 0.163, `AUTO_MANGONEL_TOWER` 0.5 and `AUTO_MANGONEL_WALL` 0.5 still the lowest;
self-check `TESTS passed=1245 failed=0`, BATTLE lines unchanged, `CAMPAIGN seed=1 turns=7 result=loss`, `exit=0`.
