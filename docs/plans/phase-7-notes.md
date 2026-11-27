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
