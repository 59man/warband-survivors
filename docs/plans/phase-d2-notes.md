# Phase D Part 2 notes

Plan `docs/plans/phase-d2-heroes-camps.md`, design `docs/plans/phase-d2-heroes-camps-design.md`.

## Task 1: Data and the Heroes helpers

Done. Data blocks and the pure `Heroes` class; no save-format or campaign-behaviour change (that is Task 2).

**What changed**

- `data/game_data.gd`: five new hero-type `UNITS` blocks (`cls = "hero"`) and `start`/`skill_weights` added to the Captain;
  `FACTIONS[k].heroes` (the Humans' Captain is their first, the Hollow Host's three now exist); `GameData.HERO_SKILLS`
  (13 skills), `GameData.ITEMS` (18 items, 3 per slot), two new `ABILITIES` reusing existing `EFFECTS`
  (`hold_the_line` -> `steadfast`, `war_horn` -> `frenzy`), and `GameData.model_of(key)`.
- `data/campaign_data.gd`: `HERO_XP`, `HERO_XP_PER_POWER`, `HERO_HIRE`, `HERO_OFFER`, `HERO_PACK`, `HERO_UPKEEP`,
  `CAMPS` (count / strength [min, max] / gap / loot odds per map size), `CAMP_COLOUR`.
- `campaign/heroes.gd` (new, `class_name Heroes`): `new_record`, `effect`, `level_for`, `offer`, `wear`, `value`,
  plus `EFFECT_KEYS` (the 11 kinds of Global Constraints) and `SLOTS`.
- `view/unit_renderer.gd`, `view/map_view.gd`: the model path resolves through `GameData.model_of(key)`, so a hero type
  can share an existing model until Task 6 builds its own. New hero types carry a `model` key pointing at an existing
  model of the same faction (no new `.glb`): marshal/ranger -> `hero`, cairn_lord -> `charger`, pale_herald ->
  `rot_cantor`, grave_warden -> `gravedigger`.
- Tests: new `tests/test_heroes.gd`. Existing tests that assumed exactly one hero key now ask `cls == "hero"`
  (`tests/test_unit_stats.gd`, `tests/test_promotion.gd`, `tests/test_city_screen.gd`); the model scans resolve
  `GameData.model_of` (`tests/test_unit_models.gd`, `tests/test_unit_renderer.gd`).

**Hero types** (3 per campaign faction)

- Humans: `hero` (Captain, start `hero_dmg`), `marshal` (Marshal, `army_morale`), `ranger` (Ranger, `sight` + `points`).
- Dead: `cairn_lord` (Cairn Lord, `hero_hp`), `pale_herald` (Pale Herald, `army_speed`), `grave_warden` (Grave Warden,
  `army_armour`).

**Skills (13):** blade_master, iron_swing, hardened, shield_drill, iron_resolve, banner_of_war, forced_march, scout_eyes,
field_rations, plunderer, grave_pact, horn_blast, swift_march.

**Items (18), 3 per slot:**
- weapon: rusted_falchion, warden_glaive, oathbreaker_axe
- armour: boiled_leather, mail_brigandine, grave_plate
- helmet: iron_helm, crowned_helm, death_mask
- shield: oaken_targe, iron_wall, tower_shield
- banner: torn_standard, blood_banner, ashen_banner
- trinket: bone_charm, lodestone, raven_eye

**Abilities added:** `hold_the_line` (steadfast), `war_horn` (frenzy).

**Differences from the plan**

- **`FACTIONS.dead.hero` kept `""`.** Setting it to the Dead's first type (`cairn_lord`) changed the campaign AI's
  emergent decisions (the Dead start army gains a hero: `tests/test_campaign_ai_map.gd::test_the_garrison_stays_when_a_strong_foe_stands_two_steps_away`,
  and two `tests/test_army_builder.gd` Captain-counting tests). Task 1 must keep every existing test passing, so the
  Dead's `hero` stays empty; Task 2, which reads `heroes[0]` for "the start army's hero is the faction's first type",
  sets it. The Humans' `hero` stays `"hero"` (the first of their three), so "kept as the first of them" holds there.
- Added `GameData.model_of` and a `model` alias on the new hero types. Without it the model scans in
  `tests/test_unit_models.gd` / `tests/test_unit_renderer.gd` fail, because a new unit key with no `<key>_ss.glb` yet
  (Task 6) is still checked; the plan's note "New hero types need a `model` key that exists today" asks for exactly this.
- Two new `ABILITIES` so the `ability` effect kind is exercised by real skills (`iron_resolve`, `horn_blast`); they reuse
  the existing `EFFECTS` `steadfast` and `frenzy`, so the battle is unchanged.
- 13 skills (plan: "about 12"); `HERO_XP` has 10 rows, so the level cap is 10.
- No `SAVE_VERSION` raise here (Task 2 carries it), as the plan's Task 1 interface lists no save change.

**Test result lines** (`godot --headless --path . -s tests/run.gd -- --only=<part>`)

- `--only=heroes` `TESTS passed=8 failed=0`
- `--only=unit_models` `TESTS passed=12 failed=0`
- `--only=army_builder` `TESTS passed=16 failed=0`
- `--only=classes` `TESTS passed=7 failed=0`
- `--only=campaign` `TESTS passed=179 failed=0`
- `--only=ai` `TESTS passed=289 failed=0`
- `--only=unit_stats` `TESTS passed=26 failed=0`
- `--only=unit_renderer` `TESTS passed=19 failed=0`
- `--only=promotion` `TESTS passed=14 failed=0`
- `--only=city_screen` `TESTS passed=39 failed=0`
- `--only=effects` `TESTS passed=14 failed=0`
- `--only=help_pages` `TESTS passed=12 failed=0`
- `--only=help_table` `TESTS passed=9 failed=0`
- `--only=map_siege` `TESTS passed=16 failed=0`
- `--only=traits` `TESTS passed=9 failed=0`
- `--only=ranged` `TESTS passed=9 failed=0`
- `--only=upkeep` `TESTS passed=17 failed=0`
- `--only=morale` `TESTS passed=53 failed=0`
- `--only=game_data`: `FAIL no tests discovered` (there is no `tests/test_game_data*.gd`; the part matches nothing and
  `tests/run.gd` reports the empty run as a failure). Every other part passed.
- Parse check (`--check-only -s`) of all 11 changed files: no errors.

Not run here (the main session runs the full `tools/selfcheck_logged.sh` once per task): the whole suite, the scripted
campaign and the shot scripts.

## Task 2: The hero record on armies

Done. Every army carries a `champion` (a `Heroes` record) whose type is the army's `hero`; raising an army offers the
faction's hero types; a beaten army's hero escapes home with no troops (or is lost when the faction holds no siege-free
town); a hero-only army lives, marches and pays `HERO_UPKEEP`; the save format went to 9 and every older file is refused.

**What changed**

- `campaign/campaign_state.gd`: army fields `{id, faction, hero (the champion's type), champion (a Heroes record),
  regiments, cell, points, target, target_army}`. `add_army` builds the champion (`_champion_of`: the given record, else
  a new one of `hero`'s type — the faction's first `heroes[0]` when the type is not one of them — named from `name` or
  the next free `CAPTAIN_NAMES` entry). `from_dict` gives an army without one a champion (a load of a hand-cut shape).
  Cities get `hire_offer = { }` (the turn's offer, Campaign.hire_offer).
- `campaign/campaign.gd`:
  - `add_army(faction, node, units, type := "", name := "")` (was `hero := "", leader := ""`); it sets the army's
    `points` to `army_points`.
  - `raise_army(city, type := "")` (empty type: the first of `hire_offer`); an unknown hero type of the faction is
    refused, nothing paid.
  - `hire_offer(city) -> Array[String]`: up to `CampaignData.HERO_HIRE` of the faction's `heroes`, drawn with `rng` once
    per city per turn and kept in `city.hire_offer`, so reopening the screen shows the same offer. `_draw_hire` does the
    draw (`sync_rng`).
  - `dismiss_hero(army) -> bool`: true and the army goes only with no troops.
  - `hero_escape(army) -> Array[String]`: the champion's gear is stripped and returned; the army becomes troop-less on
    the nearest own town that is not under siege (`_nearest_own_town`, Chebyshev), or is removed when the faction holds
    none. Called by `apply_result` where an army is wiped out (a beaten city's defenders included).
  - `army_name(id)` reads `champion.name`; `can_march` is always "" (a lone hero marches).
  - Effect hooks: `army_points` (`points` on the turn's movement), `army_sight` (`sight`, through `Fog.sight`, whose
    `armies` argument is now `{cell, bonus}`), and `hero_upkeep` (`upkeep` off the army's troop upkeep; `HERO_UPKEEP`
    for a hero-only army, through `Campaign.upkeep`). `_new_round` and `plan` use `army_points`.
  - `_disband_empty`, `_siege_round` and `_desert` no longer disband a hero-only army; `_new_round` drops the
    fallen-hero return loop.
- `campaign/fog.gd`: `sight(grid, armies, town_cells)` — each army brings its own sight bonus.
- `data/campaign_data.gd`: `SAVE_VERSION` 8 -> 9; `HERO_OUT_TURNS` removed.
- `ui/map_screen.gd`: the army tooltip and the moves chip read `champion.name` / `Campaign.army_points`.

**Removed fields and every reader**

- `army.hero_back` (turn the fallen hero returns): `campaign_state.gd` (default, `_to_regiments` untouched), `campaign.gd`
  (`_siege_round`, `apply_result`, `_disband_empty`, `_new_round`), `tests/test_handover.gd`.
- `state.heroes_out` (fallen heroes waiting to come back): `campaign_state.gd` (field, `to_dict`/`from_dict` walk it),
  `campaign.gd` (`apply_result`, `_new_round`). Removed with the whole return mechanism.
- `army.leader` (a raised army's captain): `campaign_state.gd` (default, the version-3 `merge`), `campaign.gd`
  (`generated`, `raise_army`, `army_name`), and the readers that now use `champion.name`. Grep touched
  `ui/map_screen.gd` (tooltip) and the tests below; `ui/city_screen.gd` reads only `Campaign.army_name`, so it needed no
  change.
- `CampaignData.HERO_OUT_TURNS`: `campaign.gd`, `tests/test_handover.gd`.

**Test files ported** (each build armies through `add_army` / `raise_army` / `Campaign.create` / `generated`, never a
hand-made record) and the tests whose meaning changed:

- `tests/test_hero_record.gd` (new): `test_every_army_has_a_champion`, `test_hire_offer_is_stable_within_a_turn`,
  `test_raise_army_with_a_chosen_type`, `test_hero_escapes_to_nearest_own_town`,
  `test_hero_lost_without_an_own_town` (Review Focus 5), `test_hero_only_army_survives_turns` (Review Focus 1),
  `test_dismiss_hero_only_when_empty`, `test_points_and_sight_follow_the_effect`, `test_save_v9_round_trip`,
  `test_save_v8_refused`.
- `tests/test_save_versions.gd`: `test_v8_has_a_save_file`/`test_v8_loads_and_plays_a_turn` -> `test_v9_has_a_save_file`/
  `test_v9_loads_and_plays_a_turn` (a champion per army); `test_v8_fixture_is_refused` added (the committed fixture);
  `test_v1_to_v7_are_refused` -> `test_v1_to_v8_are_refused`.
- `tests/test_raise_army.gd` (meaning changed): `test_empty_army_cannot_march` -> `test_hero_only_army_may_march`;
  `test_empty_army_disbands_at_its_turn_end` -> `test_hero_only_army_is_not_disbanded`;
  `test_empty_army_disbands_in_siege` -> `test_hero_only_army_stays_in_siege`;
  `test_old_save_shape_gets_empty_leaders` -> `test_old_save_shape_gets_a_champion`; `test_leader_names` ->
  `test_hero_names`; `test_price_barracks_and_the_new_army` (a hero, not an empty hero field).
- `tests/test_handover.gd` (meaning changed): `test_hero_death_puts_him_out` ->
  `test_a_fallen_hero_keeps_his_army`; `test_hero_of_a_lost_army_comes_home` (home at once, not after 3 turns);
  `test_loser_army_removed` (the beaten hero escapes: two armies); `test_a_loser_with_no_troops_is_removed_not_moved` ->
  `test_a_loser_with_no_troops_keeps_its_hero_home`; `test_river_ground_save_unchanged` (version 9).
- `tests/test_upkeep.gd` (meaning changed): `test_upkeep_rounds_up_per_ten_of_a_type` (a troop-less army pays
  `HERO_UPKEEP`); `test_a_defender_army_emptied_by_desertion_no_longer_defends` ->
  `test_a_defender_army_emptied_by_desertion_keeps_the_city` (the hero alone still defends).
- `tests/test_campaign_flow.gd`: `_field` no longer blanks its hero (`hero = ""` was a hand-cut field); `test_auto_resolve_
  offered` compares the odds ratio (a hero on each side, so not the exact 1 and 16); `test_a_result_is_applied_when_the_
  scene_comes_back` (the beaten attacker's hero escapes).
- `tests/test_campaign_siege.gd`: `test_a_won_sally_ends_the_siege` and
  `test_a_sally_that_wipes_out_the_inside_lets_the_city_fall` (the beaten side's hero escapes instead of the army going).
- `tests/test_campaign_ai_map.gd::test_the_garrison_stays_when_a_strong_foe_stands_two_steps_away` (meaning changed): a
  hero army no longer dissolves into the garrison, so the second half checks the weak foe does not hold the city/army
  rather than the garrison's men (CampaignAI's hero play is Task 5).
- `tests/test_campaign_turns.gd::test_income` (the troop-less army pays `HERO_UPKEEP`).
- `tests/test_map_panel.gd::test_army_tooltip_does_not_repeat_the_faction` ->
  `test_army_tooltip_names_the_hero_and_its_faction` (every army has a name now).
- `tests/test_map_clicks.gd::test_empty_army_says_why_it_cannot_march` -> `test_a_hero_only_army_may_march` (the map no
  longer refuses a troop-less army).
- `tests/test_generated_start.gd::test_each_faction_has_one_home_and_one_army` (the start army's hero is `heroes[0]`).
- `tests/test_attack_marks.gd::test_pips_weak_median_strong` / `test_median_of_two_and_one` (the median strength counts
  the armies' champions).
- `tests/test_armour.gd::test_a_smithy_adds_armour_in_battle` (the Dead's hero is armoured too, so two hero units).
- `tests/test_siege_class.gd::test_a_ram_alone_may_not_assault` -> `test_a_ram_with_its_hero_may_assault` (a ram is never
  alone now: `can_assault` counts the army's hero as "men beside it").
- `tests/test_recruit_buildings.gd::test_old_save_keeps_its_troops` (cuts `champion`, not `leader`).

`GameData.FACTIONS.dead.hero` is left `""`: the campaign start army takes its champion from `heroes[0]` (the data doc's
own rule), so the quick-battle presets and the army builder keep the Dead without a Captain until Task 7 gives them a
hero choice. `CampaignAI._garrison_if_home` keeps its `a.hero != ""` guard, so an army with a hero no longer dissolves
into the garrison; the AI's own hero play is Task 5.

**Test result lines** (`godot --headless --path . -s tests/run.gd -- --only=<part>`)

- `--only=hero` `TESTS passed=18 failed=0`
- `--only=raise` `TESTS passed=13 failed=0`
- `--only=save` `TESTS passed=6 failed=0`
- `--only=campaign` `TESTS passed=179 failed=0`
- `--only=ai` `TESTS passed=289 failed=0`
- `--only=map` `TESTS passed=105 failed=0`
- Ported-away parts: `--only=handover` `TESTS passed=31 failed=0`, `--only=upkeep` `TESTS passed=17 failed=0`,
  `--only=attack_marks` `TESTS passed=16 failed=0`, `--only=generated` `TESTS passed=9 failed=0`,
  `--only=recruit_buildings` `TESTS passed=10 failed=0`, `--only=battle_panel` `TESTS passed=10 failed=0`,
  `--only=army_builder` `TESTS passed=16 failed=0`, `--only=presets` `TESTS passed=4 failed=0`,
  `--only=campaign_state` `TESTS passed=11 failed=0`, `--only=save_regiments` `TESTS passed=2 failed=0`,
  `--only=new_campaign` `TESTS passed=4 failed=0`, `--only=deploy_shapes` `TESTS passed=9 failed=0`,
  `--only=no_key_hints` `TESTS passed=7 failed=0`, `--only=armour` `TESTS passed=12 failed=0`,
  `--only=siege_class` `TESTS passed=18 failed=0`.
- Scripted campaign (`tests/scripted_campaign.gd -- --seed=1 --size=<size>`): small, medium and large each end with
  their `CAMPAIGN_*` lines and no `SCRIPT ERROR`.
- Fixture: `tests/make_save_fixture.gd` -> `SAVED tests/saves/v9.save err=0 turn=6`.
- Parse check (`--check-only -s`) of every changed file: no errors.

The whole suite (`tests/run.gd` with no `--only`) was run once to catch every reader: `TESTS passed=1392 failed=2`,
both in tests ported above (`test_armour.gd::test_a_smithy_adds_armour_in_battle`,
`test_siege_class.gd::test_a_ram_alone_may_not_assault`); after those two ports each part is green
(`--only=armour` 12/0, `--only=siege_class` 18/0). The full `tools/selfcheck_logged.sh` is the main session's (once per
task), as are the shot scripts. The help page for the hero rules is Task 7 (`ui/campaign_help.gd`), not this task.

## Task 3: Bonuses in battle, xp and levels

## Task 4: Neutral camps

## Task 5: The computer

## Task 6: Models and the camp on the 3D map

- `tools/blender/units.py`: five hero builders, `marshal`, `ranger` (Humans), `cairn_lord`, `pale_herald`, `grave_warden`
  (Dead), from the kit's parts (own helm, cloak, weapon; bigger scale), in `NO_VARIANTS`. Models
  `assets/models/<key>.glb` + `_ss.glb`. The five hero blocks' temporary `model = ...` lines in `data/game_data.gd` were
  removed, so `GameData.model_of(key) == key`. (The Beasts and Cult heroes named in the plan are not in this task's five.)
- `view/map_view.gd`: `set_camps(Array[Dictionary])` ({id, cell, strength 0..3}): tents (2 + strength), red strength stakes, a
  grey banner (`CampaignData.CAMP_COLOUR`); two shared fogged materials, replaced on each call.
- `ui/ink_icons.gd`: new kinds `armour`, `trinket`; `SLOT_ICONS` maps each gear slot to a kind.
- Tests: `test_every_hero_type_has_a_model` (unit_models), `test_every_icon_key_draws` (icons), `test_camps_drawn_and_fogged`
  (map_view; camps are hand-made Dictionaries, since Task 4 builds the camp records later). No test changed meaning.
- Shot script `tests/render_map3d_shot.gd --camps` (three camps, zoomed on them). Shots in `build/shots/d2t6_*.png`.
- Results: `--only=unit_models` `TESTS passed=13 failed=0`; `--only=map_view` `TESTS passed=9 failed=0`;
  `--only=icons` `TESTS passed=4 failed=0`.

Review (main session): camps were small beside a town; `CAMP_SCALE` 2.0 draws them twice the size (banner kept).

## Task 7: Screens

## Task 8: Numbers, docs, close

## Task 9: Battle controls

Done: Space only draws the rings (no zoom; `_zoom_to_reach`, `RANGE_ZOOM_FIT` deleted). Double left click on a regiment or its
card centres the camera (zoom kept). `BattleSim.move_route` / `route_of` / `face` (band `route` queue taken in `_march`;
a new order or Halt clears it). Battle: Alt + right click keeps formation, Shift + right click adds a waypoint, Ctrl + right
drag draws a route (`Battle.route_points`, `GameData.ROUTE_STEP`), Ctrl + right click on a foe faces it (`GameData.FACE_GAP`).
Route line in `BattleView.set_route_line`. Groups start empty; card boxes show made groups, the rest "Ungrouped" (slot 0).
Help tables and "Gamepad deferred to phase 11" updated. `GameData.default_slots`, `GROUP_ALL_SLOT` and the CLASSES `slot` field removed.

Tests changed: `test_classes` (slot checks and GROUP_ALL_SLOT removed: the field is gone); `test_groups` (default-slot tests
replaced by empty-start / Ungrouped tests; the others set class groups through a `classes(b)` helper); `test_card_bar`
(heading test now covers Ungrouped and a made group); `test_battle_scene` (deleted `test_default_groups_are_the_class_groups`
and `test_space_backs_the_camera_off_to_the_reach`, both about removed behaviour; `start()` / `start_field()` set the old class
groups so the older key tests still run). New: `tests/test_battle_controls.gd`.

Results (--only=): battle_controls passed=9 failed=0; groups 13/0; card_bar 10/0; regiment_orders 5/0; battle_scene 89/0;
help 21/0; controls 9/0; classes 7/0. Shot: build/shots/battle_15s.png shows one Ungrouped box.

## Task 10: the hero on the walls with WASD

Reproduced through the real path (a siege with a person's Captain on the defender side, `set_hero_move` every step, the sim
stepped, a `BattleView` with the real `UnitRenderer` synced each step, the drawn node height logged). Three faults, all
found with the sim state right and the drawing or the door entry wrong.

1. Swoop over the gate. Sim: not at fault. The Captain stays `on_wall` the whole way along the wall-top (checked from the
   north end to the south end and back). View: `BattleView.ground_height_at` takes a wall block (`WALL_HEIGHT` 5.3) or a
   tower block, but the gate section is a `"gate"` block that is neither, so a unit on the wall-top over it was drawn at 0.0
   (ground level) for the 6 m of the gatehouse, and back up at 5.3 after it: the swoop. The kit's gatehouse deck
   is higher than the wall's walkway (6.42 m deck in `tools/blender/city.py`, 1.1 m above the walkway). Fix: the renderer
   asks `top_height` for a unit that is `on_wall` (`BattleView.wall_top_height_at`: `GameData.GATE_HEIGHT` 6.46 over a gate
   block, else `ground_height_at`); a unit on the ground in the gateway keeps the ground height.
2. Stuck at a door. `BattleSim._enter_door` counted a Captain as standing still only when `hero_move` was about zero. A
   player who walks into the door's spot and keeps the key held (the wall stops him there at x 180.2, he does not move)
   kept the count at 0 and he never took the stairs (400 steps logged, `door_wait` 0). Fix:
   still = he does not move (`speed_now <= STILL_MOVE * speed`); walking past at speed still resets the count, a key
   held against the wall counts as standing.
3. Jumps and floats between heights. (a) The renderer set the node height straight from the ground function every frame, so
   any step in the geometry was a pop of 5.3 m (the same on every wall order for troops, `test_troops_ride_smoothly`
   and a Captain's 3 s ride). (b) A ride on the stairs (`stair > 0`) kept the unit at its start height for 3 s and then
   jumped by `WALL_HEIGHT` when `_end_stair` placed it at the other end: a "float, then pop". Fix: the renderer keeps the
   height it drew (`Slot.y`) and moves it towards the target at most `GameData.HEIGHT_EASE` (8 m/s); the sim gives a unit on
   the stairs `ride_to` (the door's top going up, its spot going down) and the view lifts and carries it there linearly in
   `STAIR_TIME` (no sim change, the sim still keeps him at the door; `ride_to` is not hashed). `snap` clears the ease.

Every hero type (`cls = "hero"`: hero, marshal, ranger, cairn_lord, pale_herald, grave_warden) is covered by the new tests;
troops ride with the same renderer code.

Files: `data/game_data.gd` (`GATE_HEIGHT`, `HEIGHT_EASE`), `sim/battle_sim.gd` (`_enter_door`, `_start_stair`, `_end_stair`
and the other places that clear `stair` set `ride_to`), `sim/sim_unit.gd` (`ride_to`), `view/unit_renderer.gd`
(`top_height`, `_height`, ease, ride), `view/battle_view.gd` (`wall_top_height_at`, gate blocks), `tests/test_hero_walls.gd` (new),
`tests/render_battle_shot.gd` (`--captain-gate`).

Tests (each failed before the fix: gate 12 height failures, held key 6 hero types never up, pops of 5.3 m):
`test_wall_top_holds_him_over_the_gate`, `test_drawn_height_eases_in_steps`, `test_the_ride_is_a_smooth_climb`,
`test_troops_ride_smoothly`, `test_a_held_key_against_the_wall_takes_the_door`.

Shot: `build/shots/t10.png` (`--preset=siege --watch --captain-wall --captain-gate --focus=176,77 --distance=30`): the Captain
stands on top of the gatehouse deck between its merlons, above the gate arch, level with the wall-top either side.

Results (--only=): hero_walls `TESTS passed=5 failed=0`; stairs `TESTS passed=16 failed=0`; ladder `TESTS passed=21 failed=0`;
unit_renderer `TESTS passed=19 failed=0`; battle_view `TESTS passed=12 failed=0`; siege `TESTS passed=120 failed=0`;
battle_controls `TESTS passed=9 failed=0`; wall `TESTS passed=17 failed=0`; battle_scene `TESTS passed=89 failed=0`.
The full self-check was not run (main session).
