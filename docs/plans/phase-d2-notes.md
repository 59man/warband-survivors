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

Done. A hero's skill and gear effects reach a battle (`BattleSetup` side `bonus` / `abilities`, applied once at spawn);
a won battle's hero gains experience from the beaten side's strength, a level offers skills (the person picks in a panel,
the computer picks at once); a beaten hero's gear goes to the winning hero.

**What changed**

- `sim/battle_setup.gd`: side keys `bonus` (a Dictionary of the `army_*` / `hero_*` effect keys) and `abilities`
  (`Array[String]`, the hero type's plus its skills' `ABILITIES` keys). Both optional; absent = today's battle (the doc
  comment names them).
- `sim/sim_side.gd`: fields `bonus`, `morale_keep` (1 - `army_morale`) and `abilities`.
- `sim/battle_sim.gd`: `_init` copies `bonus` / `abilities` onto the side and sets `morale_keep`; `spawn` applies `bonus`
  once (like the smithy): `army_armour` added to every troop's and the hero's armour, `hero_hp` / `hero_dmg` on the hero's
  stats, `army_dmg` / `army_speed` on each troop's; `use_ability` reads the side's `abilities` (the hero block's own list
  when absent); `_shake_band` multiplies a band's morale loss by `morale_keep`.
- `campaign/auto_resolve.gd`: `side_strength` adds `bonus.army_armour` to the smithy and multiplies the strength by
  `(1 + AUTO_HERO_DMG x army_dmg) * (1 + AUTO_HERO_MORALE x army_morale)`.
- `data/campaign_data.gd`: `AUTO_HERO_DMG` 1.0, `AUTO_HERO_MORALE` 0.5 (Task 8 tunes them).
- `campaign/campaign.gd`: `_battle_sides` carries the hero's `champion`; `_base_setup` fills the side's `bonus`
  (`_hero_bonus`) and `abilities` (`_hero_abilities`). `apply_result`: the beaten side's strength is taken at campaign
  scale before the losses land (`_base_setup(1.0, NO_CAP)`); `_award_heroes` gives each winning army's hero
  `HERO_XP_PER_POWER x power` split by the winners' men, adds each level reached to `champion.pending`, keeps a human
  hero's offer (drawn once and stored) and makes a computer hero pick at once (`CampaignAI.pick_skill`); the gear of a
  beaten hero (`hero_escape` returns it) goes to the winning hero through `Heroes.wear`. New `level_offer(army)` and
  `choose_skill(army, key)`, plus `_hero_xp`.
- `campaign/campaign_ai.gd`: `pick_skill(c, army)` stub (the first of the offer; Task 5 makes it weighted).

**Differences from the plan**

- The beaten side's strength is computed from a campaign-scale setup (`_base_setup(1.0, NO_CAP)`) rather than the battle's
  own (scaled) setup, so experience does not depend on the battle size the person chose. The setup the result came from is
  unchanged for the losses.
- `level_offer` stores the offer on the record as `champion.offer` and `choose_skill` clears it, so a second pending pick
  draws a fresh offer; `_award_heroes` draws and keeps the offer for a human hero at once, so it is stable even if the
  level-up panel is never opened before a save (Review Focus 4).
- No help or UI change: Task 7 owns the "Heroes and camps" page and the level-up panel (the plan's Task 3 Files list has
  neither `ui/campaign_help.gd` nor a screen).

**Tests whose meaning changed:** none. The existing parts were ported by Task 2; Task 3 adds two files.

**Test result lines** (`godot --headless --path . -s tests/run.gd -- --only=<part>`)

- `--only=hero` `TESTS passed=28 failed=0` (new `tests/test_hero_bonus.gd` 5, `tests/test_hero_levels.gd` 5)
- `--only=battle` `TESTS passed=139 failed=0`
- `--only=auto` `TESTS passed=18 failed=0`
- `--only=campaign` `TESTS passed=179 failed=0`
- `--only=armour` `TESTS passed=12 failed=0`
- `--only=effects` `TESTS passed=14 failed=0`
- Parse check (`--check-only -s`) of every changed file and both new tests: no errors.

The auto-resolve check (`tests/auto_resolve_check.gd`, 8 shards in parallel, then the report) with heroes at level 1 and no
gear (the check's setups carry no hero at all, so no `bonus`): the `AUTO` lines are unchanged from the phase E Task 11
re-fit (recorded in `docs/decisions.md` "Heroes and camps (phase D Part 2)"). Not run here (the main session runs the full
`tools/selfcheck_logged.sh` once per task): the whole suite and the scripted campaign.

## Task 4: Neutral camps

Done. A generated map carries neutral camps (`MapGen.make`); a new campaign turns them into `state.camps`; an army
ordered onto a camp's cell fights the camp as side 1 of a field battle; a win takes the camp's rolled loot (gold, xp, an
item, recruits within the army's regiment room); a camp is read only through `Campaign.known_camp` and its prize never
before it is beaten; a foreign regiment neither refills nor promotes at home.

**What changed**

- `data/campaign_data.gd`: `ARMY_LIMIT := 8` (most regiments one army holds; a camp's recruits over it are lost),
  `CAMP_GOLD_PER_MEN := 1.5`, `CAMP_XP_PER_MEN := 1.0` (what a camp's rolled gold/xp are worth per guard). No
  `SAVE_VERSION` change (Task 2 already made 9; the new state fields default in).
- `campaign/map_gen.gd`: `_camps` places `CAMPS[size].count` camp cells at least `CAMPS[size].gap` cells (Chebyshev) from
  every town and from each other and off the rivers, and rolls each camp's guards (1 to 3 troop keys of any faction's
  roster) and loot (gold, xp, an item, a recruit regiment, from `CAMPS[size].loot` odds). Deterministic from the map's
  rng (drawn after the towns, homes and names, so the existing draws are unchanged). Guards are `stronger farther from
  homes`: the men interpolate between `strength[0]` and `strength[1]` by the camp's Chebyshev distance to the nearest
  home. The map Dictionary gains the `camps` key.
- `campaign/map_grid.gd`: a `CAMP` cell flag (32), set from `map.camps` by `_camps` (a view reads it).
- `campaign/campaign_state.gd`: state fields `camps: Array[Dictionary]` (`{id, cell, regiments, loot, beaten}`) and
  `known_camps: Array[Dictionary]`; `add_camps(map)` cuts the map's guards into new regiments. `Campaign.generated`
  fills them; `from_dict` / `Campaign.from_state` fill them for a state built without them (an old save, a hand-made map).
- `campaign/campaign.gd`:
  - `camp_at(cell) -> int` (a beaten camp is gone), `known_camp(faction, camp)` ({} never seen or beaten, else
    `{cell, guards, loot_kinds}`; never the item's key), `camp_seen(ct)`, `_loot_kinds(loot)`. `update_sight` snapshots
    the camps in sight in `state.known_camps[faction]` (and forgets a beaten one), like `known_cities`.
  - `_walk`: an order whose path ends on a camp's cell (a plain `move_army`, not a followed foe) moves onto it and calls
    `_camp_battle` — a field battle at the camp's cell with a `camp` key in `pending_battle`, `defender_faction = -1`,
    the camp's guards as side 1's pool, no hero, `CampaignData.CAMP_COLOUR`, controller "ai", the field plan held
    (`st.holder = 1`). Nearby friendly armies join the attacker as in any field battle; a camp never joins another battle.
  - `apply_result`: a camp win calls `_camp_loot` — `beaten = true`, gold to the winning faction (x `1 + loot`), xp and
    the item to the winning army's hero (`Heroes.wear`), the recruit regiment as new regiments while the army has room
    (`CampaignData.ARMY_LIMIT`; the rest are lost). A camp win does **not** also take the generic `LOOT_SHARE` of the
    loser's losses (the rolled loot is the reward).
  - `_level_up` extracted from `_award_heroes` (a person's hero keeps its stored offer, a computer's picks at once),
    shared with `_camp_loot`.
  - `_own_troop(faction, key)`: `refill` and `promote` skip a regiment whose troop's `faction` is not the town owner's
    (mixed armies).
- Tests: `tests/test_camps.gd` (new) and `tests/test_generated_map.gd` (new).

**Differences from the plan**

- `tests/test_generated_map.gd` did not exist (the plan named it). It is created with the map-level camp tests
  (`test_camps_placed_away_from_towns`, `test_camps_deterministic`, and `test_camps_stronger_farther_from_homes`);
  `tests/test_camps.gd` holds the campaign-level tests (fog, fighting, loot, overflow, second army, mixed armies, and the
  camp-never-joins rule).
- `CampaignData.ARMY_LIMIT` (`ARM_LIMIT` was not an existing constant): 8.
- A camp battle is represented by a `camp` key in `state.pending_battle` (there is no army record for a camp); the camp
  side's `name` is `"Camp"` (the `_battle_info` panel still shows "Unclaimed" for faction -1 until Task 7 draws it).
- Camp gold is the rolled `loot.gold`, not `LOOT_SHARE` of the camp's losses (keeps the reward to the plan's numbers).
- `from_state` / `from_dict` fill camps from the map when a state has none, so a v9 save made before this task gains its
  map's camps on load. No `SAVE_VERSION` bump (new fields default).
- No `ui/campaign_help.gd` (or any UI) change: Task 7 owns the "Heroes and camps" help page and the camp panel, as Task 3
  did for the hero page. Noted against the Global Constraints line that asks for help in the same change.

**Tests whose meaning changed** (name each)

- `tests/test_promotion.gd::test_every_choice_promotes_into_its_target_at_the_sources_price` and
  `tests/test_promotion.gd::test_tier_three_needs_barracks_three`: they used to promote a Beasts or Cult troop in a Dead
  town. Under the mixed-armies rule such a regiment has no town of its own, so those pairs are skipped; a new
  `test_a_foreign_regiment_is_not_promoted_at_home` covers the refusal (a Beasts regiment in a Dead town).

**Test result lines** (`godot --headless --path . -s tests/run.gd -- --only=<part>`)

- `--only=camps` `TESTS passed=7 failed=0`
- `--only=generated` `TESTS passed=12 failed=0`
- `--only=map` `TESTS passed=109 failed=0`
- `--only=campaign` `TESTS passed=179 failed=0`
- `--only=fog` `TESTS passed=15 failed=0`
- `--only=save` `TESTS passed=6 failed=0`
- `--only=camp` `TESTS passed=186 failed=0`
- Ported/affected parts: `--only=promotion` `TESTS passed=15 failed=0`, `--only=refill` `TESTS passed=6 failed=0`,
  `--only=hero` `TESTS passed=28 failed=0`.
- Scripted campaign (`tests/scripted_campaign.gd -- --seed=N --size=S`), seeds 1-3 on each of small, medium and large:
  every run reached the turn limit and printed its `CAMPAIGN` line, with no `SCRIPT ERROR` and no `FAIL scripted`:
  - small: turns 73/81/81 (seeds 1/2/3)
  - medium: turns 81/81/81
  - large: turns 81/81/81
- Parse check (`--check-only -s`) of every changed file and both new tests: no errors.

Not run here (the main session runs the full `tools/selfcheck_logged.sh` once per task): the whole suite, the shot
scripts and the main session's merge.

## Task 5: The computer

Done. The computer hires the hero type its plan wants (`pick_hire`), picks its level-up skills by the type's weights
(`pick_skill`), wears its better gear (`equip`) and treats a seen camp as a target (`best_camp`, `camp_odds`) while never
one it has not seen.

**What changed**

- `data/campaign_data.gd`: `AI.camp_worth` (per loot kind: gold 0.5, xp 0.6, item 1.5, recruits 1.0; the scale of
  `city_value`) and `AI.hire_weights` (per `start` effect kind).
- `campaign/campaign_ai.gd`:
  - `pick_skill(c, army)`: the offered skill with the highest weight in the type's `skill_weights` (an equal weight keeps
    the offer's order); it was the Task 3 stub (the first of the offer).
  - `pick_hire(c, city) -> String`: the offered type whose `start` effect `AI.hire_weights` values most (weight x the
    effect's size; the offer's order breaks a tie; "" for an empty offer).
  - `equip(c, army)`: swaps every pack item into its slot when the slot is empty or the item's `value` is higher (the worn
    item drops back into the pack). Called for each of its armies at the start of `take_turn`.
  - `best_camp(c, faction, from, units, hero) -> int` with `_camp_target`: the best seen camp it can beat, scored like a
    city: the `AI.camp_worth` of the loot kinds it is known to guard (never the item's key) x the odds (up to
    `AI.odds_cap`) / (1 + turns over known land) ^ `AI.step_power`. A camp `known_camp` does not hold is never a target.
  - `camp_odds(c, faction, units, hero, known) -> float`: the army's strength over the camp's guards (a field battle
    through `AutoResolve.side_strength`, as `sortie_odds` is for a town), INF when the camp has no guards.
  - `best_target` refactored onto `_city_target` (the same score, so an unchanged chooser); `_best_dest` takes the higher
    of the best city and the best camp; `_plan` returns the chosen cell (was a node) and `_order` / `_sortie` use it.
  - `_sortie` raises `c.raise_army(from, pick_hire(c, from))`, so a new army's hero is the type the plan wants.

**Differences from the plan**

- The plan says "`best_target` also scores seen camps". `best_target` stays the town chooser (its tests, `target_city`
  and `_sortie` read it as a city index); `best_camp` is the camp half and `_best_dest` is what compares the two by
  score. The behaviour the plan asks for is there (a camp is a target, its odds from the seen guards, its worth from
  `AI.camp_worth` per loot kind, never an unseen camp); only the function names differ.
- The camps are off the roads, so the computer only sees one when an army passes near it. In the scripted campaign the
  bot's faction (a person) marches at towns, so the computer beat no camp in those runs; the `CAMPAIGN_HEROES` line
  reports it, for Task 8 to tune. The `tests/test_ai_heroes.gd` and `tests/test_ai_fog.gd` cases show the choice works
  when a camp is seen.

**Tests whose meaning changed** (name each)

- `tests/test_campaign_ai_map.gd::_made`: a seen camp can now outbid a weak town in `_best_dest`, so the file's campaigns
  are made camp-free (`camps[i].beaten = true`) and the tests keep their meaning ("the computer attacks a town"). The one
  that changed outcome with camps in it was `test_two_computer_factions_attack_each_other` (faction 1 marched at a camp
  instead of faction 2's home).
- `tests/test_campaign_ai.gd::test_a_conquering_army_does_not_stay_in_a_village_without_barracks`: the same; the camps
  are marked beaten so the army goes at the village, not at a camp.

**New and changed tests**

- `tests/test_ai_heroes.gd` (new): `test_ai_takes_a_weak_seen_camp`, `test_ai_skips_a_strong_camp`,
  `test_ai_picks_skill_by_weights`, `test_ai_wears_the_better_item`, `test_ai_hires_from_the_offer`.
- `tests/test_ai_fog.gd`: `test_ai_never_targets_unseen_camp` (10 turns, every camp target checked against `known_camp`,
  plus a direct unseen/seen camp pair).
- `tests/scripted_campaign.gd`: a `CAMPAIGN_HEROES` line (hero_levels and camps_beaten per faction).

**Test result lines** (`godot --headless --path . -s tests/run.gd -- --only=<part>`)

- `--only=ai_heroes` `TESTS passed=5 failed=0`
- `--only=ai_fog` `TESTS passed=8 failed=0`
- `--only=ai` `TESTS passed=295 failed=0`
- `--only=campaign` `TESTS passed=179 failed=0`
- `--only=camp` `TESTS passed=186 failed=0`
- Parse check (`--check-only -s`) of every changed file and the new test: no errors.

**Scripted campaign** (`tests/scripted_campaign.gd -- --seed=N --size=S`), seeds 1-3 on each of small, medium and large.
Every run reached the turn limit (or a winner) and printed its `CAMPAIGN` and new `CAMPAIGN_HEROES` lines, with no
`SCRIPT ERROR` and no `FAIL scripted`:

- small seed=1: `CAMPAIGN seed=1 turns=81 result=none battles=1 fought=0 calculated=1 cities=0,1,1,1,1,1,1 winner=-1 changes=5` /
  `CAMPAIGN_HEROES seed=1 hero_levels=humans:1,dead:3 camps_beaten=humans:0,dead:0`
- small seed=2: `CAMPAIGN seed=2 turns=81 result=none battles=1 fought=0 calculated=1 cities=0,1,1,1,1,1,1 winner=-1 changes=5` /
  `CAMPAIGN_HEROES seed=2 hero_levels=humans:1,dead:1 camps_beaten=humans:0,dead:0`
- small seed=3: `CAMPAIGN seed=3 turns=75 result=loss battles=2 fought=1 calculated=1 cities=1,1,1,1,1,1,1 winner=1 changes=6` /
  `CAMPAIGN_HEROES seed=3 hero_levels=humans:1,dead:3 camps_beaten=humans:0,dead:0`
- medium seed=1: `CAMPAIGN seed=1 turns=71 result=loss battles=3 fought=1 calculated=2 cities=1,1,2,1,1,2,1,2,1 winner=1 changes=20` /
  `CAMPAIGN_HEROES seed=1 hero_levels=humans:2,dead:3,dead:2 camps_beaten=humans:0,dead:0,dead:0`
- medium seed=2: `CAMPAIGN seed=2 turns=80 result=loss battles=3 fought=2 calculated=1 cities=2,1,2,2,1,1,2,1,2 winner=2 changes=47` /
  `CAMPAIGN_HEROES seed=2 hero_levels=humans:2,dead:1,dead:3 camps_beaten=humans:0,dead:0,dead:0`
- medium seed=3: `CAMPAIGN seed=3 turns=81 result=none battles=0 fought=0 calculated=0 cities=0,1,2,2,1,2,2,1,2 winner=-1 changes=47` /
  `CAMPAIGN_HEROES seed=3 hero_levels=humans:1,dead:1,dead:2 camps_beaten=humans:0,dead:0,dead:0`
- large seed=1: `CAMPAIGN seed=1 turns=81 result=none battles=2 fought=0 calculated=2 cities=0,1,2,3,3,2,-1,1,1,2,1,1,1,2 winner=-1 changes=76` /
  `CAMPAIGN_HEROES seed=1 hero_levels=humans:1,dead:3,dead:1,humans:1 camps_beaten=humans:0,dead:0,dead:0,humans:0`
- large seed=2: `CAMPAIGN seed=2 turns=81 result=none battles=0 fought=0 calculated=0 cities=0,1,2,3,3,3,3,3,-1,3,3,2,2,3 winner=-1 changes=79` /
  `CAMPAIGN_HEROES seed=2 hero_levels=humans:1,dead:1,dead:1,humans:3 camps_beaten=humans:0,dead:0,dead:0,humans:0`
- large seed=3: `CAMPAIGN seed=3 turns=81 result=none battles=0 fought=0 calculated=0 cities=0,1,2,3,3,2,2,2,2,1,2,3,2,3 winner=-1 changes=75` /
  `CAMPAIGN_HEROES seed=3 hero_levels=humans:1,dead:2,dead:4,humans:2 camps_beaten=humans:0,dead:0,dead:0,humans:0`

No camp was beaten in these runs: the bot's faction (a person) marches at towns, and the computer's own armies nearly
always have a town target worth more than the camp they know (a spot check at turn 60 of small seed 1 had a known camp
at 0.63 against a town at 0.30, i.e. the choice works, but it was the home guard that turn). The line reports the camps
so Task 8 can tune `AI.camp_worth` / the camp placement to reach "each map's camps mostly beaten by turn 60".

Not run here (the main session runs the full `tools/selfcheck_logged.sh` once per task): the whole suite, the shot
scripts and the merge.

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

Done. The hire panel in the town screen, the hero card and the camp panel on the map, the level-up panel after a battle,
the army builder's hero choice, the loot lines in the result panel and the "Heroes and camps" help page. `Campaign.equip`
and `Campaign.unequip` hold the gear rules.

**What changed**

- `campaign/campaign.gd`: `equip(army, from_pack, slot)` (a pack item into its slot, the worn item swapped back into the
  pack) and `unequip(army, slot)` (a worn item into the pack while it has room). `_camp_loot` now returns the loot lines
  (gold, experience, item, recruits) and `_camp_recruits` returns the men taken; `apply_result` puts them in its result as
  `loot` (a camp win only).
- `ui/hero_panel.gd` (new, `class_name HeroPanel`): the hero card. Name, type and icon, level, an xp bar, `Heroes.effect`
  as plain numbers (`HeroPanel.effect_words`, never strong / weak), skill and ability icons, the six gear slots and the
  pack. A click on a pack item wears it (swapping with the worn one), a click on a worn item takes it off, and either can
  be dragged (the press remembers the item, the release finds the control under the pointer). A gold dot and a "Level up"
  plate show while a pick waits; a "Dismiss hero" plate shows for a hero-only army. It changes the campaign only through
  `Campaign.equip` / `unequip` (gear) and emits `level_up_pressed` / `dismiss_pressed` for the screen to act on.
- `ui/level_up_panel.gd` (new, `class_name LevelUpPanel`): 2-3 skill cards from `Campaign.level_offer` (name, desc with the
  numbers); a pick calls `Campaign.choose_skill` and offers the next while picks remain, then fires `done`.
- `ui/city_screen.gd`: the "Raise an army" plate opens a hire panel (`open_hire` / `close_hire` / `hire_offer` /
  `hire_card`) of 2-3 hero cards (the type's icon, name and `HeroPanel.start_text`); a click calls `Campaign.raise_army`
  with that type. Esc closes it first.
- `ui/map_screen.gd`: the Army section shows a `HeroPanel` for each own army (`hero_panel(id)`), the Camp section
  (`_camp_section`) shows the guards as last seen and the loot kinds, never the item; `_refresh_view` calls
  `MapView.set_camps` with the camps the viewer knows (`_camp_strength` from `Campaign.pips_for`); the hero card's
  `dismiss_pressed` opens the confirm (Campaign.dismiss_hero), its `level_up_pressed` re-emits `level_up(army)`.
- `game/campaign_scene.gd`: `level_panel` (built once); after a result `_show_summary` adds the loot lines to the body and
  `_offer_level_up` opens the panel for the person's first hero with a pick; `map.level_up` opens it too. `_shots` gains
  `_hero_shots` (the hire panel, the hero card, the level-up panel, a camp panel); `_raise_shots` picks a hero first.
- `game/army_builder.gd`: each side picks a hero type from its faction's `heroes` (buttons in a "Hero:" row,
  `set_hero` / `hero_button`); the side's `hero` defaults to the faction's `hero` field, counts against the cap (`men`), and
  goes into the setup. `game/presets.gd`: `Presets.built` uses the side's `hero` when it has one.
- `ui/campaign_help.gd`: a sixth page, "Heroes and camps", with the numbers from `CampaignData` and `Heroes.SLOTS`.
- `docs/decisions.md`: a "Gamepad deferred to phase 11" line for the new mouse-only controls.

**Differences from the plan**

- The builder's default hero is the faction's existing `hero` field, not always `heroes[0]`: the Dead still starts a quick
  battle with no hero unless the person picks one. This keeps `tests/test_army_builder.gd::test_the_captain_counts_against_the_cap`
  and `test_a_captain_past_the_cap_cannot_start` unchanged (a Dead hero would have added a man each). The plan's "a hero
  type choice per side" is there; only the default differs.
- `Campaign.equip` / `unequip` take the pack **index** (not an item key), because a pack can hold two items of one slot;
  the plan's signature is `equip(army, from_pack: int, slot: String)`.
- The plan's "drag an item between slot and pack, or click to swap" is implemented as: a click swaps (pack item into its
  slot, worn item into the pack), a drag between a slot and the pack does the same. Both go through `equip` / `unequip`.
- `MapView.set_camps` is called from `ui/map_screen.gd` (the plan's Task 7 Files list does not name `view/map_view.gd`;
  Task 6 already added the method). A camp's strength mark is `Campaign.pips_for(guards / median)` less one, kept to 1-3.
- The loot lines live on the campaign result (`apply_result`'s `loot`), so both a fought battle and an auto-resolved one
  show them; the item's name is written only here, after the camp is beaten.
- The plan's test file list names `tests/test_map_panel.gd` and `tests/test_city_screen.gd`; the new test methods are added
  there. `test_army_builder_hero_type` went into `tests/test_army_builder.gd` (the file the builder already has), and the
  level-up integration test into `tests/test_campaign_flow.gd` (neither is in the plan's list of new files).

**Tests whose meaning changed** (name each)

- `tests/test_raise_army.gd::test_town_panel_raises_an_army`: the Raise plate now opens the hire panel; the test picks the
  first offered hero before the army exists. The rest (the picker, the gold, the strip) is unchanged.

**Test result lines** (`godot --headless --path . -s tests/run.gd -- --only=<part>`)

- `--only=hero_panel` `TESTS passed=6 failed=0` (new `tests/test_hero_panel.gd`)
- `--only=level_up` `TESTS passed=2 failed=0` (new `tests/test_level_up_panel.gd`)
- `--only=map_panel` `TESTS passed=17 failed=0` (new `test_camp_panel_hides_item`)
- `--only=map_screen` `TESTS passed=24 failed=0`
- `--only=city_screen` `TESTS passed=40 failed=0` (new `test_hire_panel_shows_the_offer`)
- `--only=help` `TESTS passed=22 failed=0` (new `test_help_names_hero_rules`)
- `--only=no_key_hints` `TESTS passed=7 failed=0` (kept passing)
- `--only=army_builder` `TESTS passed=17 failed=0` (new `test_army_builder_hero_type`)
- `--only=campaign_flow` `TESTS passed=16 failed=0` (new `test_a_pending_level_opens_the_panel_and_the_map_offers_it`)
- `--only=raise` `TESTS passed=13 failed=0` (the ported `test_town_panel_raises_an_army`)
- Parse check (`--check-only -s`) of every changed file and every new test: no errors. `godot --headless --path . --import`
  after the two new `class_name` scripts.

**Shots** (`--campaign-shot=build/shots/d2t7`, looked at): `d2t7_hire.png` (three hero cards side by side, each with its
icon, name and starting numbers), `d2t7_hero.png` (the map's hero card: level, xp bar, `+15% hero damage`, the ability
icon, the six slots and the pack), `d2t7_level.png` (three skill cards with their numbers), `d2t7_camp.png` (the camp
panel: "Camp", "Neutral", two guard cards and "Loot: item, gold, xp", no item key). All readable at 1280x800.

Not run here (the main session runs the full `tools/selfcheck_logged.sh` once per task, one at a time): the whole suite,
`--only=camp` / `--only=campaign` (not in this task's allowed list) and the scripted campaign. The `campaign.gd` loot change
is behaviour-preserving for the camp tests: `_camp_recruits` only gained a return value, and `apply_result` only gained a
`loot` key.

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

### Task 3 auto-resolve check (main session, 2026-12-14)

Heroes at level 1, no gear, on d2-t3 (phase-d2 with Tasks 1, 2, 6, 9 merged in):
`AUTO agree=22/24 loss_err=0.220`, `AUTO_HOLDOUT agree=29/32 loss_err=0.201`, `AUTO_SIEGE agree=14/24 loss_err=0.230`,
`AUTO_ROSTER agree=5/8 loss_err=0.304`, `AUTO_MANGONEL agree=3/4 loss_err=0.218`, `AUTO_LOSER loser_err=0.267`.
Phase E baseline (`phase-e-notes.md`): AUTO 23/24 (0.168), HOLDOUT 29/32 (0.185), SIEGE 14/24 (0.226), ROSTER 4/8
(0.171). Agreement kept; loss_err up for AUTO (+0.05) and ROSTER (+0.13). Not yet traced to a task (2, 3 or 9 all
touch the sim or the setups): Task 8's re-baseline runs the check on main and on each merge to find which.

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
