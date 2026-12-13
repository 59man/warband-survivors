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
