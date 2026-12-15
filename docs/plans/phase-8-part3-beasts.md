# Phase 8 Part 3: the Beasts, a horde — implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or
> superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** the Beasts are playable as a horde (Total War Attila style, owner 2026-12-15): no towns, every army carries
its own camp that grows, towns are raided and burned, armies feed in foe land and starve at home, and big beasts break
gates and walls (the Colossus batters gates, a new rock thrower breaks walls and hurts the men on them).

**Architecture:** an army record gains `camp` (`{level, buildings, growth}`); `Campaign.encamp(army)` makes it a
recruiting place for the turn. The horde rules read `CampaignData.ECONOMY.beasts` (`horde = true`, `meat = true`), never
the faction key. Town taking checks `economy(kind).horde`: raid and burn instead of holding. The rock thrower is a
troop block with `engine`, `breaks_walls` and a new `splash` field; the sim's existing engine path shoots it, and
`_engine_hit` gains the splash on men near the mark.

**Tech Stack:** Godot 4.7, GDScript; Blender for the models (`tools/blender/units.py`).

**Spec:** `docs/plans/phase-8-factions-design.md` section D, owner answers `docs/plans/phase-8-owner-answers.md`
(rounds 2 and 3). Part 1 (`phase-8-part1-framework.md`) and Part 2 (`phase-8-part2-dead.md`) are built first.

## Global Constraints

- Everything from Part 1's Global Constraints.
- No branch on `"beasts"` in `campaign/`, `sim/`, `ui/`, `view/`: rules read `CampaignData.economy(kind)` keys
  (`horde`, `meat`) and troop fields (`splash`).
- A horde faction is alive while it has an army; it has no home city, so "a person's home is taken" does not apply to
  it: it loses when its last army is gone (`_check_over`).
- Fog rules unchanged: the computer raids and targets only what it has seen.
- Save: new fields (`army.camp`, `faction.meat`, `city.ruin`) default in `from_dict`; SAVE_VERSION 10 stays unless a
  shape change forces it (then 11 and a fixture via `tests/make_save_fixture.gd`).

## Review Focus

1. A horde army that is beaten to its last man: the faction is out only when it has no army left; a person playing
   the Beasts sees the loss, the computer's turn loop skips a dead horde. Test in Task 1.
2. Starving: a horde at home (not in foe land) with 0 meat loses men each turn but never below 1 regiment per round
   from one starve tick (no wipe in one turn). Test in Task 2.
3. A burned town becomes a ruin any faction (not a horde) can take and rebuild; a horde never holds it. Test in Task 2.
4. The rock thrower's splash hurts men of both sides near the mark (friendly fire is part of it) and never hits the
   thrower's own band at range. Test in Task 3.
5. Auto-resolve counts the rock thrower like the Mangonel for walls (`AUTO_MANGONEL_WALL`), so a computer horde
   siege does not stall. Test in Task 3.

---

### Task 1: the horde camp (army camp record, encamp, recruit in camp, horde faction life)

**Files:**
- Modify: `data/campaign_data.gd` (ECONOMY.beasts `{ horde = true, meat = true, food = false }`;
  `FACTION_BUILDINGS.beasts`: camp buildings `den` (keep role, levels 1-3), `pens` (barracks role for brute,
  war_hound, horn_caller, colossus), `run` (stable role, centaurs), `stone_pit` (workshop role, rock thrower),
  `totem` (armour role); removed: market, farm, wall, towers, range, sanctum; `HOME.beasts` an army only, no town
  (`HOME.beasts.town = false`), `CAPTAIN_NAMES.beasts`, `CAMP_GROWTH` per turn encamped, `CAMP_LEVELS` growth needed)
- Modify: `data/game_data.gd` (`FACTIONS.beasts`: remove `campaign = false` only in Task 4; hero types added here as
  blocks: `brood_chief` (cav), `stone_seer` (inf, +rock thrower reach), `howl_mother` (inf, war_hound buff))
- Modify: `campaign/campaign.gd` (`encamp(army) -> bool`, `can_recruit_camp(army, key) -> String`,
  `recruit_camp(army, key) -> bool`, `start_build_camp(army, key) -> bool`; `_check_over` horde rule; `generated` /
  `setup`: a horde faction starts with armies only)
- Modify: `campaign/campaign_state.gd` (army `camp`, default `{level = 1, buildings = {den = 1}, growth = 0, encamped = false}` for a
  horde army, `{}` otherwise)
- Create: `tests/test_horde.gd`

**Interfaces:**
- Consumes: `CampaignData.buildings_of(kind)`, `economy(kind)`, `Campaign.setup`.
- Produces: `Campaign.encamp(army: int) -> bool` (ends its movement this turn, sets `camp.encamped`);
  `Campaign.is_horde(faction: int) -> bool` (= `economy(kind).horde`); the camp record above. The city screen in Task
  4 reads the camp through `Campaign.camp_of(army) -> Dictionary`.

- [ ] **Step 1: tests** in `tests/test_horde.gd`: `test_horde_starts_with_armies_only`,
  `test_encamp_ends_movement` (points 0 after), `test_recruit_in_camp_needs_encamped_and_building`,
  `test_camp_grows_while_encamped` (growth += CAMP_GROWTH; level up at CAMP_LEVELS[level]),
  `test_horde_alive_while_an_army_lives`, `test_horde_out_with_no_army` (Review Focus 1),
  `test_humans_unchanged` (a Humans campaign: no army has a camp record).
- [ ] **Step 2: run** `--only=horde`, expect fails.
- [ ] **Step 3: implement.** Recruiting in a camp makes a full regiment into that army (`Regiments`), paid in gold
  as a town recruit. Building in a camp: one at a time like a town, turns count only while encamped.
- [ ] **Step 4: run** `--only=horde`, `--only=campaign`, `--only=setup`, `--only=save`; all pass.
- [ ] **Step 5: commit** `feat: the horde camp (phase 8 Part 3 Task 1)`.

### Task 2: raid, burn, meat and starving

**Files:**
- Modify: `data/campaign_data.gd` (`RAID_REACH` cells, `RAID_GOLD` / `RAID_MEAT` per turn, `RAID_INCOME_CUT` share,
  `BURN_SHARE` of the town's building worth as gold, `BURN_MEAT`, `HORDE_EAT` meat per 100 men per turn,
  `HORDE_STARVE` share of men lost per turn with no meat, `CAMP_MEAT` from a beaten camp)
- Modify: `campaign/campaign.gd` (`raid(army) -> Dictionary` an order: in foe land, gives gold and meat, marks the town
  `raided_by` this turn (its income cut); siege win by a horde: `_burn(city, faction)`: gold + meat, buildings to 0,
  garrison gone, `owner = -1`, `ruin = true`; `_new_round`: horde eating and starving; `_camp_loot` adds meat for a horde)
- Modify: `campaign/campaign_state.gd` (faction `meat`, city `ruin`, `raided_by`)
- Modify: `tests/test_horde.gd`

- [ ] **Step 1: tests:** `test_raid_only_in_foe_land`, `test_raid_cuts_the_town_income`, `test_burn_makes_a_ruin`,
  `test_ruin_can_be_taken_by_others` (Review Focus 3), `test_horde_eats_free_in_foe_land`,
  `test_starve_takes_men_not_all` (Review Focus 2), `test_camp_gives_meat`.
- [ ] **Step 2: run, fail. Step 3: implement. Step 4: run** `--only=horde`, `--only=camp`, `--only=campaign`,
  `--only=upkeep`; pass.
- [ ] **Step 5: commit** `feat: raid, burn, meat (phase 8 Part 3 Task 2)`.

### Task 3: beast sieges (Colossus on gates, the rock thrower)

**Files:**
- Modify: `data/game_data.gd` (`colossus.gate_mult` up so a Colossus breaks a level-1 gate in about the time a ram
  does; new unit `rock_thrower`: Beasts, cls `siege`, `engine = true`, `breaks_walls = true`, reach like the
  Mangonel, `splash = { radius, dmg }`, recruit `stone_pit` 1; add to `FACTIONS.beasts.recruits`)
- Modify: `sim/battle_sim.gd` (where an engine's shot lands on its mark (`_engine_mark` path), a unit with `splash`
  hurts every man, either side, within `splash.radius` of the landing point, wall-top men included; one `rock` event
  for the view)
- Modify: `campaign/auto_resolve.gd` (a `breaks_walls` engine with reach counts like the Mangonel for walls; read the
  fields, not the key)
- Modify: `view/battle_view.gd` (the `rock` event: a dust burst where it lands; reuse the Mangonel stone if one exists)
- Create: `tests/test_rock_thrower.gd`

- [ ] **Step 1: tests:** `test_rock_breaks_a_wall_section`, `test_splash_hurts_men_on_the_wall`,
  `test_splash_hits_both_sides`, `test_splash_spares_the_thrower` (Review Focus 4), `test_colossus_breaks_the_gate`,
  `test_auto_resolve_counts_the_rock_thrower` (Review Focus 5), `test_sim_deterministic_with_rocks`.
- [ ] **Step 2: run, fail. Step 3: implement. Step 4: run** `--only=rock`, `--only=siege`, `--only=breach`,
  `--only=towers`, `--only=auto`; pass. One scripted siege battle with Beasts attacking:
  `tests/scripted_battle.gd -- --preset=siege` with a Beasts builder army if the preset allows, else note it.
- [ ] **Step 5: commit** `feat: beast sieges, the rock thrower (phase 8 Part 3 Task 3)`.

### Task 4: content, screens and the Beasts made playable

**Files:**
- Modify: `tools/blender/units.py` (rock_thrower, brood_chief, stone_seer, howl_mother; run
  `blender -b -P tools/blender/units.py -- --only rock_thrower,brood_chief,stone_seer,howl_mother`)
- Modify: `ui/city_screen.gd` (opens on a horde army's camp: its buildings and recruits from `camp_of`; title the
  army's name; no wall or towers rows) and `ui/map_screen.gd` (army panel: Encamp and Raid buttons for a horde army;
  meat in the top bar for a meat faction)
- Modify: `view/map_view.gd` (an encamped horde army draws tents and a totem round it; a ruin draws as a burned town)
- Modify: `campaign/campaign_ai.gd` (a horde: encamp when it has recruits to buy or growth to gain and no target near;
  raid when in foe land; burn towns it beats; feed: go to foe land when meat runs low; reads `economy(kind)`)
- Modify: `data/game_data.gd` (remove `campaign = false` from `FACTIONS.beasts`), `ui/campaign_help.gd` (a horde
  page), `docs/decisions.md` (numbers; Encamp / Raid buttons under "Gamepad deferred to phase 11")
- Test: `tests/test_ai_horde.gd` (the computer horde encamps, raids, recruits within 20 turns on a small map; the fog
  holds: it raids only towns it has seen), screens via the campaign-shot command with a Beasts person.

- [ ] **Step 1: tests** `test_ai_horde.gd`: `test_ai_horde_recruits`, `test_ai_horde_raids_seen_towns_only`,
  `test_ai_horde_burns_a_town` (seeded small map, 40 turns).
- [ ] **Step 2: models, screens, AI. Step 3: run** `--only=horde`, `--only=ai`, `--only=city`, `--only=map_screen`,
  `--only=help`, `--only=no_key_hints`, `--only=unit_models`; scripted campaigns small/medium/large with a Beasts
  computer (`--factions=humans,beasts` if the script has it, else add the flag) with no SCRIPT ERROR.
- [ ] **Step 4: shots:** a horde camp screen, the map with an encamped army and a ruin, a siege with the rock thrower
  (`render_battle_shot.gd --preset=siege --watch`), the four models (`render_units_shot.gd`). Look at each.
- [ ] **Step 5: commit** `feat: the Beasts playable as a horde (phase 8 Part 3 Task 4)`.

### Task 5: docs and the full self-check

- [x] CLAUDE.md (horde files paragraph), `docs/design.md` §9, `docs/decisions.md` numbers, `phase-8-notes.md`.
- [x] `tools/selfcheck_logged.sh build/sc_p8p3.log` (background, then `tools/wait_log.sh`), exit 0. Done 2026-12-15 `build/sc_p8p3b.log`: 1530/0, exit 0 (five tests updated for a playable Beasts: a horde has no home town).
- [x] Commit `docs: phase 8 Part 3 (the Beasts)`.
