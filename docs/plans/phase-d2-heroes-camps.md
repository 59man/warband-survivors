# Phase D Part 2: heroes and neutral camps — implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or
> superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** every army has a hero who levels (pick 1 of 2-3 skills) and wears 6 slots of gear; neutral camps guard
spots on the map and give loot (item, gold, xp, recruits of any faction); a beaten hero escapes home; the computer
plays all of it on what it has seen.

**Architecture:** approach 1 of the design: the army keeps `hero` as the hero's unit key (sim, hand-over and views keep
reading a key) and gains `champion`, the hero's record; camps are `state.camps`. A pure static `Heroes` class
(`campaign/heroes.gd`) turns a record into battle and campaign bonuses; battles get them through a new side `bonus`
in `BattleSetup` applied once at spawn. Hero types, skills and items are data blocks.

**Tech Stack:** Godot 4.7, GDScript, no addons.

**Spec:** `docs/plans/phase-d2-heroes-camps-design.md` (approved by the owner 2026-12-13). Read it before any task.
Notes per task: `docs/plans/phase-d2-notes.md`.

## Global Constraints

- Layers (`CLAUDE.md`): rules in `campaign/`, numbers only in `data/`, `ui/` and `view/` read and call `Campaign`.
- Data-driven: a hero type is a `GameData.UNITS` block with `cls = "hero"`; a skill a `GameData.HERO_SKILLS` block; an
  item a `GameData.ITEMS` block. No branch per key.
- Effect kinds of skills and items (one Dictionary `effect`, keys summed): `hero_hp`, `hero_dmg` (fractions on the
  hero's own stats), `army_dmg`, `army_armour` (int, added like the smithy), `army_speed`, `army_morale` (fractions on
  his troops in battle), `points` (movement points per turn), `sight` (cells), `upkeep` (fraction off his army's
  upkeep), `loot` (fraction more gold from camps), `ability` (an `ABILITIES` key the hero gains).
- Slots: `weapon`, `armour`, `helmet`, `shield`, `banner`, `trinket`; pack of `CampaignData.HERO_PACK := 4`.
- Fog (owner): the computer and the person's screens read a camp only through `Campaign.known_camp`; the item a camp
  guards is never shown or used before it is beaten.
- Deterministic from the campaign seed (`campaign.rng`); everything saved; `CampaignData.SAVE_VERSION` 8 -> 9, older
  saves refused with a plain message (as phase D Part 1), fixture `tests/saves/v9.save`.
- Quick battle and presets: level-1 heroes, no skills, no gear.
- Readable at 1280 x 800; no key labels beside buttons; mouse and keyboard only (each new control listed under
  "Gamepad deferred to phase 11" in `docs/decisions.md`).
- Help (`ui/campaign_help.gd`) describes every new rule in the same change, with numbers read from data.
- While working run only your own tests (`godot --headless --path . -s tests/run.gd -- --only=<part>`); the full
  `tools/selfcheck_logged.sh` once per task by the main session, one at a time.

## Review Focus

1. A hero-only army (0 men) moved, besieged, attacked, starving or deserting: never disbanded, never a crash on an
   empty regiment list. Test in Task 2: `test_hero_only_army_survives_turns`.
2. A camp beaten by an army that has no room (regiment limit) or a winner with a full pack: recruits beyond the limit
   and the lowest item are dropped, nothing duplicated. Test in Task 4: `test_loot_overflow_drops`.
3. Two armies of different factions ordered onto one camp on the same turn: one fight at a time, the second finds the
   camp gone. Test in Task 4: `test_second_army_finds_camp_gone`.
4. A level-up pending when the save is made, or when the person's turn ends without a pick: the pick survives the save
   and is offered again; the computer always picks at once. Test in Task 3: `test_pending_level_saved_and_offered`.
5. A hero who falls when every own town is besieged or foe-held: lost, no troop-less army appears in a foe town. Test in
   Task 2: `test_hero_lost_without_an_own_town`.

## Task order and routing

| Task | What | Reviewer tier | After |
|------|------|---------------|-------|
| 0 | Branch, worktree, notes file | main session | – |
| 1 | Data (hero types, skills, items, xp, camps) + `Heroes` pure helpers | tier-standard | 0 |
| 2 | The hero record on armies, hiring, escape home, dismiss, save v9 | tier-deep | 1 |
| 3 | Bonuses in battle and auto-resolve, xp, levels, gear from beaten heroes | tier-deep | 2 |
| 4 | Camps: placement, record, fog, fighting, loot, mixed armies | tier-deep | 3 |
| 5 | The computer: hiring, skills, items, camps as targets | tier-careful | 4 |
| 6 | Hero and camp models, camp on the 3D map | tier-standard | 1 (beside 2-5) |
| 7 | Screens: hire panel, hero card and gear, level-up panel, camp panel, loot | tier-careful | 5, 6 |
| 8 | Numbers, help, docs, close, merge to `main` | main session | 7 |

**OpenCode first (owner 2026-12-10, `CLAUDE.md` "Agents").** Each task's code is written by `oc-agent`
(`oc-agent -d <worktree> -f <brief>`, one run at a time) from a brief that copies the task text verbatim; the tier in
the table reviews and finishes. A task goes to the tier directly only after OpenCode failed it twice. Task 6 runs in
its own worktree beside 2-5. While a task runs, the main session reviews the last one or writes the next brief.

---

### Task 0: Setup (main session)

- [ ] `git worktree add .claude/worktrees/phase-d2 -b phase-d2 main`, then `godot --headless --path .claude/worktrees/phase-d2 --import`.
- [ ] Create `docs/plans/phase-d2-notes.md` with a heading per task; commit on `phase-d2`.

### Task 1: Data and the `Heroes` helpers

**Files:** Modify `data/game_data.gd`, `data/campaign_data.gd`; create `campaign/heroes.gd`; test create
`tests/test_heroes.gd`.

**Interfaces:**
- Produces (data): per campaign faction 3 hero types (`FACTIONS[k].heroes: Array[String]`, the old `hero` field kept as
  the first of them, the Humans' `"hero"` Captain one of the three; the Hollow Host gets its first three). A hero
  type block adds `start: Dictionary` (an effect, the type's strength) and `skill_weights: Dictionary` (skill key ->
  weight). `GameData.HERO_SKILLS` (about 12: name, icon, desc, effect, `max` picks). `GameData.ITEMS` (about 18, 3 per
  slot: name, icon, slot, value (int), desc, effect). `CampaignData`: `HERO_XP := [0, 100, 250, 450, 700, 1000, ...]`
  (xp to reach level i+1; level cap = size), `HERO_XP_PER_POWER` (xp per unit of beaten strength), `HERO_OFFER := 3`
  (skills offered), `HERO_HIRE := 3` (types offered), `HERO_PACK := 4`, `HERO_UPKEEP` (gold a turn for a hero with no
  troops), `CAMPS` (per map size: count, strength budget min and max, loot odds), `CAMP_COLOUR`.
- Produces (code, all `static`, in `class_name Heroes`):
  - `new_record(type: String, name: String) -> Dictionary` `{type, name, level: 1, xp: 0, skills: [], gear: {}, pack: [], pending: 0}`
  - `effect(rec: Dictionary) -> Dictionary` the summed effect of the type's `start`, every skill and every worn item
  - `level_for(xp: int) -> int`
  - `offer(rec: Dictionary, rng: RandomNumberGenerator) -> Array[String]` up to `HERO_OFFER` skill keys, weighted by
    the type's `skill_weights`, never a skill at its `max`
  - `wear(rec: Dictionary, item: String) -> String` puts an item on (empty slot), else in the pack; returns the item
    dropped ("" if none: a full pack drops the lowest `value`, possibly the new one)
  - `value(rec: Dictionary) -> float` a rough worth of the record (level, items) for the computer

- [ ] **Step 1: Failing tests** `test_effect_sums_start_skills_gear`, `test_level_for_follows_the_table` (0 -> 1,
  `HERO_XP[1]` -> 2, beyond the table -> the cap), `test_offer_skips_maxed_and_is_seeded` (same rng seed, same offer),
  `test_wear_fills_slot_then_pack_then_drops_lowest`, `test_every_faction_has_three_hero_types`,
  `test_every_skill_and_item_effect_key_is_known` (only the keys of Global Constraints).
- [ ] **Step 2:** fail. **Step 3:** implement. **Step 4:** `--only=heroes` passes; parse checks.
- [ ] **Step 5:** commit.

### Task 2: The hero record on armies

**Files:** `campaign/campaign_state.gd`, `campaign/campaign.gd`, `campaign/save_game.gd`, `data/campaign_data.gd`;
every reader of `hero_back` / `heroes_out` / `leader` (grep); tests `tests/test_hero_record.gd` (new),
`tests/test_raise_army.gd`, `tests/test_save_versions.gd`, `tests/saves/v9.save`.

**Interfaces:**
- Consumes: `Heroes.new_record`, `Heroes.effect`, `CampaignData.HERO_HIRE`, `HERO_UPKEEP`.
- Produces: army field `champion: Dictionary` (a `Heroes` record; `hero` stays the record's `type`). Removed:
  `hero_back`, `state.heroes_out`, `leader` (its name moves to `champion.name`), `HERO_OUT_TURNS`.
  - `Campaign.hire_offer(city: int) -> Array[String]` the faction's `HERO_HIRE` types (all of them when it has no more),
    drawn with `rng` once per city per turn (stored, so reopening the screen shows the same offer)
  - `Campaign.raise_army(city: int, type := "") -> int` (empty type: the first of the offer)
  - `Campaign.dismiss_hero(army: int) -> bool` (the army must have no troops: a hero-only army goes; else false. Plan
    call: every army keeps a hero, so a hero with troops is not dismissed; the design's confirm dialog is Task 7's)
  - `Campaign.hero_escape(army: int) -> void` called where a hero's army is wiped out: the hero becomes a troop-less army
    on the nearest own town not under siege (`plan` turns), gear stripped (returned to the caller as
    `Array[String]`, `hero_escape(army) -> Array[String]`); no such town: the army is removed
  - `Campaign.army_name(id)` reads `champion.name`
  - effect hooks: `points` adds to the army's turn points; `sight` to its sight radius; `upkeep` lowers its upkeep;
    a hero-only army pays `HERO_UPKEEP`
- Every new army (start armies, `raise_army`, `add_army`) gets a `champion`; the start army's hero is the faction's
  first type.

- [ ] **Step 1: Failing tests** `test_every_army_has_a_champion`, `test_hire_offer_is_stable_within_a_turn`,
  `test_raise_army_with_a_chosen_type`, `test_hero_escapes_to_nearest_own_town` (keeps level and skills, gear returned
  by `hero_escape`, army has no regiments), `test_hero_lost_without_an_own_town` (Review Focus 5),
  `test_hero_only_army_survives_turns` (Review Focus 1: 10 turns of `end_turn` with sieges, hunger, desertion: the army
  stays, pays `HERO_UPKEEP`), `test_dismiss_hero_only_when_empty`, `test_points_and_sight_follow_the_effect`,
  `test_save_v9_round_trip`, `test_save_v8_refused`.
- [ ] **Step 2:** fail. **Step 3:** implement; port every test that set `hero`, `leader` or `hero_back` to build armies
  the way production does (`add_army` / `raise_army`), never a hand-made record. **Step 4:** `--only=hero`,
  `--only=raise`, `--only=save`, `--only=campaign`, `--only=ai`, `--only=map` pass; scripted campaign seed 1 on each
  size ends with `CAMPAIGN`. Write `tests/saves/v9.save` (`tests/make_save_fixture.gd`).
- [ ] **Step 5:** commit.

### Task 3: Bonuses in battle, xp and levels

**Files:** `sim/battle_setup.gd`, `sim/battle_sim.gd`, `campaign/campaign.gd` (`_battle_sides`, `apply_result`),
`campaign/auto_resolve.gd`, `data/campaign_data.gd`; tests `tests/test_hero_bonus.gd` (new),
`tests/test_hero_levels.gd` (new); `docs/decisions.md` (AUTO re-baseline).

**Interfaces:**
- Consumes: `Heroes.effect`, `Heroes.level_for`, `Heroes.offer`, `Heroes.wear`, `Campaign.hero_escape`.
- Produces:
  - `BattleSetup` side keys `bonus: Dictionary` (the `army_*` and `hero_*` effect keys) and `abilities: Array[String]`
    (the type's plus skill `ability` keys). Both optional; absent = today's battle.
  - `BattleSim` applies `bonus` once at spawn: `hero_hp` / `hero_dmg` on the hero's stats, `army_dmg` / `army_speed`
    on each troop's stats, `army_armour` added like `smithy`, `army_morale` on the band's morale loss (fraction less).
    `use_ability(side, k)` reads the side's `abilities` (the hero block's list when absent).
  - `AutoResolve.side_strength` multiplies by `(1 + army_dmg) * (1 + army_morale * 0.5)` and counts `army_armour`
    like the smithy (constants in `CampaignData`, tuned in Task 8).
  - `Campaign.apply_result`: each winning army's hero gains `HERO_XP_PER_POWER` x the beaten side's strength (split by
    the winners' men); a level reached adds to `champion.pending`; a beaten army with no men left calls `hero_escape`
    and its gear goes to the winning hero (`Heroes.wear`; no winning hero: lost).
  - `Campaign.level_offer(army: int) -> Array[String]` the current offer while `pending > 0` (stored on the record,
    `champion.offer`, so it survives saves); `Campaign.choose_skill(army: int, key: String) -> bool`.
  - The computer's heroes pick at once in `apply_result` (`CampaignAI.pick_skill(c, army)` stub: first of the offer;
    Task 5 makes it weighted).

- [ ] **Step 1: Failing tests** `test_bonus_absent_is_todays_battle` (same seed, same result as before the change),
  `test_army_dmg_raises_damage`, `test_army_armour_adds_like_smithy`, `test_skill_ability_usable_in_battle`,
  `test_auto_resolve_counts_bonus`, `test_win_gives_xp_and_level_pending`, `test_choose_skill_applies_and_clears`,
  `test_pending_level_saved_and_offered` (Review Focus 4), `test_beaten_hero_gear_goes_to_winner`,
  `test_beaten_by_garrison_gear_lost`.
- [ ] **Step 2:** fail. **Step 3:** implement. **Step 4:** `--only=hero`, `--only=battle`, `--only=auto`,
  `--only=campaign`, `--only=armour`, `--only=effects` pass; the auto-resolve check
  (`tests/auto_resolve_check.gd`, shards in parallel, then the report) with heroes at level 1 and no gear must keep
  today's `AUTO` lines; record them in the notes.
- [ ] **Step 5:** commit.

### Task 4: Neutral camps

**Files:** `campaign/map_gen.gd`, `campaign/campaign_state.gd`, `campaign/campaign.gd`, `campaign/map_grid.gd` (a
`CAMP` cell flag), `data/campaign_data.gd`; tests `tests/test_camps.gd` (new), `tests/test_generated_map.gd`.

**Interfaces:**
- Consumes: Task 3's battle path, `Heroes.wear`, fog (`sees_cell`, `has_seen`).
- Produces:
  - map Dictionary key `camps: Array` of `{cell, units (key -> men), loot: {gold, xp, item ("" or key), recruits
    ({key, men} or {})}}` made by `MapGen.make` (deterministic; guards and recruits from any faction's troops, even
    `campaign = false` ones; at least `CampaignData.CAMPS[size].gap` cells from any town; stronger farther from homes).
  - `state.camps: Array[Dictionary]` `{id, cell, regiments, loot, beaten: bool}` filled from the map on a new campaign.
  - `Campaign.camp_at(cell: Vector2i) -> int` (-1 none), `Campaign.known_camp(faction: int, camp: int) -> Dictionary`
    (`{}` never seen; else `{cell, guards (key -> men) as last seen, loot_kinds: Array[String]}`; never the item key),
    stored in `state.known_camps[faction]` by `update_sight` (as `known_cities`).
  - An army ordered onto a camp's cell (`move_army` / `attack_army` path ending there) starts a field battle: side 1
    the camp (controller "ai", `CampaignData.CAMP_COLOUR`, no hero, the field plan held), ground from the cell.
  - After a win: `beaten = true`, gold to the faction (x `1 + loot` effect), xp to the hero, item via `Heroes.wear`,
    recruits as regiments while the army has room (`CampaignData.ARMY_LIMIT` or the existing regiment limit; the rest
    are lost). The pending-battle panels show it (Task 7 draws it).
  - Mixed armies: `Campaign.refill` and `promote` skip a regiment whose troop's `faction` is not the town owner's.

- [ ] **Step 1: Failing tests** `test_camps_placed_away_from_towns` (each size, seeds 1-3), `test_camps_deterministic`,
  `test_camp_unseen_unknown` (`known_camp` empty, item never in it), `test_attack_camp_starts_battle`,
  `test_win_takes_loot`, `test_loot_overflow_drops` (Review Focus 2), `test_second_army_finds_camp_gone` (Review
  Focus 3), `test_foreign_regiment_not_refilled_at_home`, `test_camp_never_joins_other_battles`.
- [ ] **Step 2:** fail. **Step 3:** implement. **Step 4:** `--only=camp`, `--only=generated`, `--only=map`,
  `--only=campaign`, `--only=fog`, `--only=save` pass; scripted campaign seeds 1-3 on each size end with `CAMPAIGN`.
- [ ] **Step 5:** commit.

### Task 5: The computer

**Files:** `campaign/campaign_ai.gd`, `data/campaign_data.gd`; tests `tests/test_ai_heroes.gd` (new),
`tests/test_ai_fog.gd`.

**Interfaces:**
- Consumes: `hire_offer`, `raise_army(city, type)`, `level_offer`, `choose_skill`, `Heroes.value`, `known_camp`.
- Produces: `CampaignAI.pick_hire(c, city) -> String` (the type whose `start` fits its plan: weighted data
  `CampaignData.AI.hire_weights`), `CampaignAI.pick_skill(c, army) -> String` (by the type's `skill_weights`),
  `CampaignAI.equip(c, army)` (swap pack items in when their `value` is higher). `best_target` also scores seen camps:
  odds from `known_camp` guards (as `sortie_odds` for a field battle) and loot worth (`CampaignData.AI.camp_worth`
  per loot kind); never an unseen camp.

- [ ] **Step 1: Failing tests** `test_ai_never_targets_unseen_camp` (10 turns, every target checked against
  `known_camp`), `test_ai_takes_a_weak_seen_camp`, `test_ai_skips_a_strong_camp`, `test_ai_picks_skill_by_weights`,
  `test_ai_wears_the_better_item`, `test_ai_hires_from_the_offer`.
- [ ] **Step 2:** fail. **Step 3:** implement. **Step 4:** `--only=ai`, `--only=campaign`, `--only=camp` pass;
  scripted campaign seeds 1-3 on each size end with `CAMPAIGN` and a new `CAMPAIGN_HEROES` line (levels reached per
  faction, camps beaten by each).
- [ ] **Step 5:** commit.

### Task 6: Models and the camp on the 3D map (own worktree)

**Files:** `tools/blender/units.py` (new hero types), `assets/models/<key>.glb` / `_ss.glb`, `view/map_view.gd`
(`set_camps`), `ui/ink_icons.gd` (icons for new hero types, skills, items, slots); tests `tests/test_unit_models.gd`,
`tests/test_map_view.gd`.

**Interfaces:**
- Consumes: Task 1's data keys (hero types, skill and item `icon` keys).
- Produces: a model for every new hero type (from the kit's existing parts: distinct helmet, cloak, weapon; faction
  colours); `MapView.set_camps(camps: Array[Dictionary])` with `{id, cell, strength: int (0 none shown, 1-3 marks)}`
  drawing a small group of guard models round a plain grey banner, fogged like props; an ink icon per new `icon` key.

- [ ] **Step 1: Failing tests** `test_every_hero_type_has_a_model`, `test_every_icon_key_draws`,
  `test_camps_drawn_and_fogged`.
- [ ] **Step 2:** fail. **Step 3:** build (`blender -b -P tools/blender/units.py -- --only <keys>`). **Step 4:** tests
  pass; shots `tests/render_units_shot.gd` and `tests/render_map3d_shot.gd` (add `--camps`), looked at.
- [ ] **Step 5:** commit.

### Task 7: Screens

**Files:** `ui/city_screen.gd` (hire panel), `ui/map_screen.gd` (hero card, gear row, pack, dismiss, camp panel, level
dot), new `ui/hero_panel.gd` (`class_name HeroPanel`: the hero card with level, xp bar, skill icons, 6 slots, pack;
drag an item between slot and pack, or click to swap), new `ui/level_up_panel.gd` (2-3 skill cards, pick one),
`game/campaign_scene.gd` (level-up after a result; loot lines in the result panel), `game/army_builder.gd` (a hero
type choice per side from the faction's `heroes`, level 1, no gear), `ui/campaign_help.gd` (a "Heroes
and camps" page), `docs/decisions.md` (gamepad deferred lines); tests `tests/test_hero_panel.gd`,
`tests/test_level_up_panel.gd`, `tests/test_map_panel.gd`, `tests/test_city_screen.gd`, `tests/test_help_table.gd`.

**Interfaces:**
- Consumes: `hire_offer`, `raise_army(city, type)`, `dismiss_hero`, `level_offer`, `choose_skill`, `known_camp`,
  `Heroes.effect` (numbers on the card: "+10% damage", never strong / weak words), Task 6 icons, `MapView.set_camps`.
- Produces: the screens; `Campaign.equip(army: int, from_pack: int, slot: String) -> bool` and
  `Campaign.unequip(army: int, slot: String) -> bool` (rules, in `campaign.gd`, called by the panel).

- [ ] **Step 1: Failing tests** `test_hire_panel_shows_the_offer`, `test_hero_card_numbers_from_effect`,
  `test_equip_and_unequip`, `test_level_up_panel_picks`, `test_camp_panel_hides_item`, `test_army_builder_hero_type`, `test_help_names_hero_rules`,
  `test_no_key_hints` (kept passing).
- [ ] **Step 2:** fail. **Step 3:** implement. **Step 4:** tests pass; `--campaign-shot` shots of the hire panel, hero
  card, level-up panel and a camp panel, looked at, readable at 1280 x 800.
- [ ] **Step 5:** commit.

### Task 9: Battle controls (owner notes 2026-12-13, `docs/owner/user_task.md` task 32)

**Files:** `game/battle.gd`, `game/controls.gd`, `view/camera_rig.gd`, `sim/battle_sim.gd` (orders only),
`ui/battle_hud.gd` (help tables), `ui/command_bar.gd` (group headings), `data/game_data.gd` (`default_slots` goes),
`docs/decisions.md` ("Gamepad deferred to phase 11" lines for the new mouse controls); tests create
`tests/test_battle_controls.gd`, port `tests/test_groups.gd`, `tests/test_card_bar.gd`.

**Interfaces:**
- Produces: `BattleSim.move_route(side: int, ids: Array[int], points: PackedVector2Array, keep: bool) -> bool` (the
  regiments walk the points in order; `keep` holds their places relative to each other instead of one new line);
  `BattleSim.face(side: int, ids: Array[int], foe_band_key: int) -> bool` (move up to the foe band and stand in line
  facing it at `GameData.FACE_GAP` metres, no charge); `Battle.group_slots` starts empty.
- Consumes: today's `move` / `attack` / `line_slots` order path (`Battle.run_order`).

Rules: Space (show_range) draws the range rings only and never moves or zooms the camera. A double left click on an
own regiment (card or on the field) selects it and centres the camera on it (distance kept). Alt + right click moves
keeping formation; Shift + right click appends a waypoint to the selected regiments' route (a plain right click
replaces it); Ctrl + right drag draws a route (points every `GameData.ROUTE_STEP` metres, smoothed) the regiments
follow; Ctrl + right click on a foe regiment is `face`. Waypoints and the drawn route show as a line on the ground
while the regiments are selected. Control groups start empty every battle; Ctrl + N saves the selection as group N,
N selects it; the card bar headings show only groups the person made, the rest under "Ungrouped". Help pages updated in
the same change. Mouse and keyboard only.

- [ ] **Step 1: Failing tests** (`tests/test_battle_controls.gd`): `test_space_keeps_camera` (distance and focus equal
  before and after a Space press and release), `test_double_click_centres_camera`, `test_alt_keeps_formation`
  (relative offsets of two regiments kept within 2 m at arrival), `test_shift_queues_waypoints` (passes each point in
  order), `test_ctrl_drag_route_followed`, `test_ctrl_click_faces_foe` (stands within `FACE_GAP` + 3 m, facing within
  15 degrees, no melee hit in 5 s), `test_groups_start_empty`, `test_ctrl_number_saves_group`.
- [ ] **Step 2:** fail. **Step 3:** implement. **Step 4:** `--only=battle_controls`, `--only=groups`, `--only=card_bar`,
  `--only=battle`, `--only=help` pass; the battle shot `--shot=build/shots/battle` shows the route line (look at it).
- [ ] **Step 5:** notes, commit.

### Task 10: Bug, the hero steered with WASD on the walls and stairs (owner 2026-12-13, task 33)

**Files:** found by the investigation (likely the wall-top / gate block test in `sim/battle_sim.gd` (`on_wall`,
`_on_wall_block`, the wall-top height of the gate section) or the height the view gives him in `view/battle_view.gd`
(`ground height incl. wall-tops`)); test in `tests/test_stairs.gd`.

Runs after Task 9 (same files). Use superpowers:systematic-debugging. The hero gets on the wall (owner: "it works"),
but steering him by hand with the WASD keys works badly (owner): (1) walking the wall-top across the gate he swoops
down onto the gate and back up; (2) he is slow or stuck at the stair doors going up and down; (3) he jumps or floats
between heights. Drive him through the real WASD input path (the person's hero steering in `game/battle.gd`, step by
step in the sim) along the wall-top, across the gate, into a door, up, down and off again; log each step's position,
`on_wall`, `stair` and the view height. Each fault gets its own failing test and a fix at its cause: the door entry
should start once he stands in the door's spot and the ride take `STAIR_TIME`, the height must change only during a
ride (a smooth climb, never a pop), and the wall-top must hold him over the gate section. Reproduce: a siege
defender's hero on the wall-top on one side of the gate, ordered to a wall place on the other side; record his
`on_wall` state and the height the view gives him each step. Check the same for troops on the wall and for every
Task 1 hero type (`cls = "hero"`). Find whether the sim takes him off the wall (the gate section not counted as
wall-top) or only the view draws him low; fix at the source.

- [ ] **Step 1:** reproduce, record what fails and why in the notes. **Step 2:** failing test (`on_wall` and the view
  height stay at the wall-top all the way across the gate). **Step 3:** fix. **Step 4:** `--only=stairs`,
  `--only=siege`, `--only=battle_view`, `--only=battle_controls` pass; a siege shot with the hero on the wall over the
  gate (`tests/render_battle_shot.gd -- --preset=siege --watch --focus=200,80 --distance=70`), looked at.
  **Step 5:** notes, commit.

### Task 8: Numbers, docs, close (main session)

- [ ] Tune with the scripted campaign (seeds 1-3, each size): heroes reach level 3-5 by turn 60; each map's camps
  mostly beaten by turn 60; no faction snowballs from camps before turn 20. Record before and after in
  `docs/decisions.md` "Heroes and camps (phase D Part 2)".
- [ ] Auto-resolve re-baseline with bonuses on (design call 5): the shards, the report, before and after recorded.
- [ ] Docs: `CLAUDE.md` (files: `Heroes`, `HeroPanel`, `LevelUpPanel`, camps; data blocks), `docs/design.md` sections
  8 and the hero section, `docs/plan.md` row D, `tasks/todo.md`.
- [ ] Whole-branch review (tier-careful), all confirmed findings fixed in one round; full selfcheck on `phase-d2`;
  merge to `main`; `--import`; selfcheck on `main`; owner task 32 (play heroes and camps) in `docs/owner/user_task.md`.
