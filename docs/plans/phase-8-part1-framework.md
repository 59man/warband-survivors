# Phase 8 Part 1: faction framework — implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or
> superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** the frame every new faction plugs into: buildings per faction, an economy block per faction, the new
campaign screen (person / computer / absent per faction, difficulty, starting hero), difficulty levels that change
only decisions, save version 10. After this part the game plays exactly as before with the Humans and the Dead.

**Architecture:** approach 1 of the design: economy rules are data switches (`CampaignData.ECONOMY[kind]`) read by
shared code; buildings come from `CampaignData.buildings_of(kind)`, the faction's own set laid over the shared base
set. Difficulty is `state.difficulty`, a key of `CampaignData.AI_LEVELS` (decision knobs only), passed to battles as a
`BattleSetup` side field.

**Tech Stack:** Godot 4.7, GDScript, no addons.

**Spec:** `docs/plans/phase-8-factions-design.md` (auto-approved by the owner 2026-12-15) and the owner's answers
`docs/plans/phase-8-owner-answers.md`. Read both before any task. Notes per task: `docs/plans/phase-8-notes.md`.

## Global Constraints

- Layers (`CLAUDE.md`): rules in `campaign/`, numbers only in `data/`, `ui/` and `view/` read and call `Campaign`.
- No branch on a faction key anywhere outside `data/` (grep `"humans"`, `"dead"`, `"beasts"`, `"cult"` in `campaign/`,
  `sim/`, `ui/`, `view/` must find nothing new). A faction's difference is a data field.
- Difficulty never changes gold, income, troops, sight or knowledge (owner). `AI_LEVELS` holds only decision knobs.
- Fog rule: the computer reads foes only through the existing `Campaign` fog functions.
- Readable at 1280 x 800; no key labels beside buttons; mouse and keyboard only (new controls listed under "Gamepad
  deferred to phase 11" in `docs/decisions.md`).
- Agents: OpenCode writes each task first (`oc-agent`, brief = this task's text verbatim); focused tests only
  (`--only=<part>`), one full selfcheck at a time by the main session; commit named files only.

## Review Focus

1. A Dead (or any non-Humans) city screen, help page and AI building choice read the Dead's building set, not the
   Humans' (a test builds a Dead city and checks the names and the recruit list).
2. An absent faction gets no home, no armies, no turn, and the map still generates (2 present factions at least).
3. Two person-controlled factions: the pass screen still appears between them (existing test keeps passing).
4. Old saves (v9) are refused cleanly with the old-version message, not a crash.
5. Difficulty Normal gives the exact same scripted campaign as before (same seed, same `CAMPAIGN` line).

---

### Task 0: Setup (main session)

- [ ] `git worktree add .claude/worktrees/phase-8 -b phase-8 main` after phase D2 is merged to main; `--import`.
- [ ] Create `docs/plans/phase-8-notes.md` with a heading per task.

### Task 1: Buildings per faction and the economy block

**Files:** `data/campaign_data.gd`, `campaign/campaign.gd`, `campaign/campaign_ai.gd`, `ui/city_screen.gd`,
`ui/map_screen.gd`, `ui/campaign_help.gd`, `ui/battle_hud.gd`, `game/army_builder.gd`, `game/presets.gd`,
`view/city_view.gd`, `data/game_data.gd`, `data/city_layouts.gd`, the tests that read `CampaignData.BUILDINGS`.
Test: `tests/test_faction_buildings.gd` (new).

**Interfaces (produces):**
- `CampaignData.FACTION_BUILDINGS := { kind: { key: block } }` (empty for every faction in this part; a block here
  replaces the base block of the same key, a new key adds a building, a block `{ removed = true }` takes one away).
- `static func CampaignData.buildings_of(kind: String) -> Dictionary` (key -> block; cached per kind).
- `static func CampaignData.building(kind: String, key: String) -> Dictionary`.
- `CampaignData.ECONOMY := { kind: { food = bool } }`, `static func CampaignData.economy(kind) -> Dictionary`
  (missing kind -> `{ food = true }`). Later parts add `bones`, `horde`, `converts` keys.
- A building block field `promotes = true` marks the building whose level is the tier a promotion needs (today the
  barracks); `Campaign.promote` reads it instead of the key `"barracks"`.
- `Campaign.kind_of(city: int) -> String`: the owner's faction kind (`""` for a neutral town: base set).

- [ ] **Step 1: Failing test** `tests/test_faction_buildings.gd`:
  - `test_base_set_for_every_faction`: `CampaignData.buildings_of("dead").keys()` equals
    `CampaignData.BUILDINGS.keys()` while `FACTION_BUILDINGS` is empty.
  - `test_override_replaces_and_removes`: with a temporary `FACTION_BUILDINGS.dead = { market = { removed = true },
    farm = { name = "Ossuary", ... } }` (set in the test, restored after, cache cleared via
    `CampaignData.clear_building_cache()`), `buildings_of("dead")` has no `market` and `farm.name == "Ossuary"`, and
    the Humans set is unchanged.
  - `test_city_screen_reads_owner_set`: a Dead-owned city with the override above: `Campaign.free_places` /
    the city screen's build list does not offer `market`.
  - `test_promote_reads_promotes_field`: promotion still needs barracks level t (existing `test_promotion` cases
    keep passing) and the code has no literal `"barracks"` (`FileAccess` read of `campaign/campaign.gd`).
- [ ] **Step 2:** run `--only=faction_buildings`, expect failures.
- [ ] **Step 3:** add the data and accessors; replace every `CampaignData.BUILDINGS[...]` read in code (not tests that
  check the base set) with `CampaignData.building(kind, key)` / `buildings_of(kind)`, the kind from the city's owner
  (`Campaign.kind_of`), the army's faction, or the battle side's faction. `CityLayouts` and the battle (wall, towers,
  gate numbers) read the owner's set too. Quick battle (`army_builder`, `presets`) uses the defender's faction.
- [ ] **Step 4:** run `--only=faction_buildings`, `--only=city`, `--only=promotion`, `--only=recruit`, `--only=upkeep`,
  `--only=armour`, `--only=towers`, `--only=breach`, `--only=army_builder`, `--only=help`, `--only=campaign_ai`,
  `--only=map_panel`: all failed=0.
- [ ] **Step 5:** commit.

### Task 2: Campaign setup: who plays, difficulty, starting hero, save 10

**Files:** `campaign/campaign.gd` (`generated`, `faction_kinds`), `campaign/campaign_state.gd`,
`data/campaign_data.gd`, `game/new_campaign.gd`, `game/main_menu.gd` (`_dev_campaign`), `game/campaign_scene.gd`
(fallback), `tests/scripted_campaign.gd`, `tests/make_save_fixture.gd`, `tests/test_save_versions.gd`.
Test: `tests/test_campaign_setup.gd` (new), `tests/test_new_campaign.gd` (extend if it exists, else new).

**Interfaces (produces):**
- `static func Campaign.setup(seed: int, size: String, plan: Array[Dictionary], difficulty: String) -> CampaignState`
  where `plan` lists `{ key, controller: "human"|"ai", hero: String }` per present faction, in home order (absent
  ones are simply left out). `generated(seed, size, kind, count)` stays as a wrapper: the person's kind first as
  "human", the others as `faction_kinds` gives them, "ai", difficulty `"normal"`.
- `CampaignState.difficulty: String` (saved; default `"normal"`).
- `CampaignData.AI_LEVELS := { easy = {...}, normal = {...}, hard = {...} }`; this task adds the keys with the knob
  `name` only (`"Easy"`, `"Normal"`, `"Hard"`); Task 3 adds the knobs.
- The first army's champion of each faction uses the plan's `hero` type when given (must be in
  `FACTIONS[key].heroes`), else today's choice.
- `CampaignData.SAVE_VERSION := 10`; `tests/saves/v10.save` written by `make_save_fixture.gd`; v9 refused like v8.

- [ ] **Step 1: Failing tests** `tests/test_campaign_setup.gd`:
  - `test_absent_faction_left_out`: plan with humans (human) and dead (ai) on a map made for 3: two factions in
    `state.factions`, no army or city owned by a third, `Campaign.end_turn` runs two turns without error.
  - `test_two_people`: plan with two "human" controllers: both have `controller == "human"`.
  - `test_starting_hero`: plan hero `"ranger"` for the Humans: the first Humans army's champion type is `ranger`.
  - `test_difficulty_saved`: `difficulty = "hard"` survives `to_dict` / `from_dict`.
  - `test_normal_is_unchanged`: `Campaign.generated(7, "small", "humans", 3)` and
    `Campaign.setup(7, "small", <the same plan>, "normal")` give equal `to_dict()`.
- [ ] **Step 2:** run, expect failures.
- [ ] **Step 3:** implement `setup`; the New Campaign screen gets one row per campaign faction (button stepping
  Person / Computer / Absent; the person's rows also step through the faction's hero types), a Difficulty button
  (Easy / Normal / Hard), Start disabled unless at least two factions are present and at least one is a person (the
  map size's faction range still caps the count: rows past it are Absent and cannot be switched on). The preview and
  legend show only present factions. Dev args: `--plan=humans:human:hero,dead:ai:` and `--difficulty=hard`.
  `scripted_campaign.gd` gains `--difficulty=` (default normal) and prints it in the `CAMPAIGN` line.
- [ ] **Step 4:** run `--only=campaign_setup`, `--only=new_campaign`, `--only=save`, `--only=campaign`,
  `--only=campaign_flow`, `--only=pass`: all failed=0. Take the shot
  `xvfb-run -a -s "-screen 0 1280x800x24" godot --path . -s tests/render_menu_shot.gd -- --out=build/shots/new_campaign.png --scene=new_campaign`
  (add the scene key to the shot script if missing) and check the rows fit at 1280 x 800.
- [ ] **Step 5:** commit (with `tests/saves/v10.save`).

### Task 3: Difficulty knobs (decisions only)

**Files:** `data/campaign_data.gd` (`AI_LEVELS`), `campaign/campaign_ai.gd`, `sim/battle_setup.gd`,
`sim/side_ai.gd`, `campaign/campaign.gd` (hand-over), `data/game_data.gd` if a battle knob needs a default.
Test: `tests/test_difficulty.gd` (new).

**Interfaces (produces):**
- `AI_LEVELS[level]` knobs (normal = today's values, read from the current constants so Normal is unchanged):
  `attack_odds` (the odds the campaign AI needs to attack; easy lower bar means it attacks at worse odds: easy 0.8 x
  normal), `camp_raids` (bool, easy false), `flank` (bool, the battle AI's flank plan; easy false), `gather`
  (hard true: wait for a second army before a target stronger than one army), `defend` (hard true: send the nearest
  army home when a seen foe army can reach an own town next turn), `reserve` (hard: share of bands held back in a
  field battle, 0.15; others 0), `focus` (hard true: ranged bands share one target), `fit_skills` (hard true: skill
  and item picks weighted by the army's class mix), `retreat_hero` (hard: a hero of level 3+ avoids attacks under
  odds 1.2).
- `static func CampaignData.ai_level(state_or_level) -> Dictionary`.
- `BattleSetup` side field `ai_level: Dictionary` (default normal knobs); `SideAI` reads `flank`, `reserve`, `focus`.
- Every knob that is false/0 at normal keeps today's code path untouched.

- [ ] **Step 1: Failing tests** `tests/test_difficulty.gd`:
  - `test_levels_have_no_resource_keys`: no `AI_LEVELS` block has a key containing `gold`, `income`, `troop`,
    `sight`, `recruit`, `upkeep`.
  - `test_normal_matches_today`: a scripted 10-turn small campaign seed 3 at normal gives the same `to_dict()` as with
    no difficulty set.
  - `test_easy_no_flank`: a field `BattleSetup` with easy for side 1: after 20 s the computer's rider bands have no
    flank plan (`SimSide.plan` has no wing point).
  - `test_hard_defends`: a hard AI with a seen foe army 1 turn from its town and an army nearby moves that army toward
    the town.
  - `test_hard_gathers`: a hard AI facing a seen target stronger than each of its armies but weaker than two does not
    attack with one alone that turn.
- [ ] **Step 2:** run, expect failures.
- [ ] **Step 3:** implement the knobs at the decision points of `CampaignAI` (`best_target`, attack choice, camp
  targets, `pick_skill`, `equip`) and `SideAI` (`_field`, `_aim`), each behind its knob.
- [ ] **Step 4:** run `--only=difficulty`, `--only=ai`, `--only=field_ai`, `--only=flank`, `--only=ai_heroes`,
  `--only=campaign`: all failed=0. Run `tests/scripted_campaign.gd -- --seed=1 --size=medium --difficulty=X` for each
  level: no SCRIPT ERROR; note turns and outcome in the notes.
- [ ] **Step 5:** commit.

### Task 4: Docs and close (main session)

- [ ] `CLAUDE.md` Files: `buildings_of`, `ECONOMY`, `AI_LEVELS`, `Campaign.setup`, the New Campaign rows.
- [ ] `docs/decisions.md`: section "Phase 8 Part 1 (2026-12-15)" with the rulings and the numbers.
- [ ] Full selfcheck on `phase-8` (exit 0); tier-careful review of the branch; fix round; Part 2 plan next.
