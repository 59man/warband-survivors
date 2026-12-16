# Phase 4: owner's playtest notes and City depth

> **For agentic workers:** REQUIRED SUB-SKILL: superpowers:subagent-driven-development (owner's choice since 2026-11-13:
> a subagent per task at the tier in "Task order and routing", a fresh reviewer per task, the main session checks the
> evidence). Steps use checkbox (`- [ ]`) syntax.

**Goal:** fix what the owner found in the phase C playtest (task 21), give every faction more armies by one shared rule,
then make the city worth thinking about every turn (`docs/plan.md` phase 4).

**Architecture:** same layers as before (`game/` drives `campaign/`, `sim/`, `view/`; `ui/` and `view/` read only).
Part 1 is fixes and rules the owner asked for; Part 2 adds buildings, upkeep, the smithy's armour rule and building
places. Balance numbers live in `data/` only.

**Tech stack:** Godot 4.7, GDScript, no addons. Blender scripts for models and building pictures.

**Spec:** the owner's comments under task 21 in `docs/owner/user_task_finished.md` (moved there with this plan), his three
answers of 2026-11-19 (below), `docs/plan.md` phase 4, `docs/design.md` 7.1-7.3 and 10.3.

Owner's answers (2026-11-19):
- More armies: **hire captains now**: a plain army captain is hired in a city with barracks; hero types and stories
  stay in phase 9.
- Bow range: **"more like between 50 and 90 metres depending on unit tier"**, with a slower rate of fire.
- Order: **his notes first, City depth after, in one phase**; he may play after Part 1.

## Global Constraints

- Layers as in `CLAUDE.md`; the sim stays on a flat 2D plane, deterministic from the seed, fixed 30 Hz step.
- Balance only in `data/` (`GameData`, `CampaignData`, `CityLayouts`). No unit, faction or building key in rule code
  where a field of a data block works.
- No "player"/"enemy" kinds: every new campaign rule (raising an army, upkeep, farms, smithy) applies to every faction,
  and the computer uses the same actions at the same prices.
- Help pages (`BattleHud.help_pages()`, `ui/campaign_help.gd`), terrain `desc` and building `effect` text change in the
  same commit as their rule.
- New controls are mouse and keyboard only, each listed under "Gamepad deferred to phase 11" in `docs/decisions.md`;
  existing pad bindings keep working. No key labels in visible text (`tests/test_no_key_hints.gd`); tooltips may.
- Text 18 px or more at 1280x800; style guide `docs/plans/ui-design-pass.md`.
- Campaign state shape changes bump `CampaignData.SAVE_VERSION` and keep a load test for the old version.
- Before Task 1 record in `docs/plans/phase-4-notes.md`: `tests/scripted_battle.gd -- --preset=field --seed=1
  --size=1.99 --profile` step_avg, `tests/auto_resolve_check.gd`, `tests/siege_balance.gd`, `tests/scripted_campaign.gd
  -- --seed=1`. No task adds more than 10 % to step_avg.
- `tests/auto_resolve_check.gd` stays at AUTO >= 20/24 and HOLDOUT >= 28/32; `tests/siege_balance.gd` meets its targets
  except `gate_time`, which misses since phase 3 (a task that fixes it says so). A task that changes fought results runs
  both and re-fits `CampaignData.AUTO_*` / siege numbers when a target fails.
- `tools/selfcheck.sh` exit 0 at the end of every task; anything visible gets a 1280x800 screenshot, looked at by the
  main session.
- Branch `phase-4`, worktree `.claude/worktrees/phase-4`; never touch the main checkout. Plan and amendments also on
  `main`. `docs/plans/phase-4-notes.md` records per task what differs from this plan.

## Rulings (planner; the owner approves them with the plan)

1. **Map clicks** (owner: "proper unselection of army to prevent misclick of army travelling"): Total War style. Left
   click selects an army pin or a node and never moves anything; **right click on a node marches the selected army**
   there (path drawn while the pointer is over a node); left click on empty map, a node without the army, or Esc
   deselects. The pad keeps its path (A on a node with an army selected marches, B deselects).
2. **Build confirm** (owner: "misclick protection for upgrading building"): the Build button and a click on a place
   open a confirm, "Build <name> level <n>? <cost> gold, <turns> turns." with Build / Cancel (Cancel focused). One
   confirm dialog for the map and the town: `MapScreen.ask` moves to `ui/confirm_dialog.gd` (`ConfirmDialog`) and both
   screens use it.
3. **Raise an army** (owner: hire captains): city action `Campaign.raise_army(city) -> int` (army id, -1 when not
   allowed; `can_raise_army(city) -> String` gives the reason). Needs barracks >= 1 in the city, costs
   `CampaignData.CAPTAIN_COST = 200` gold, and a faction may have at most `1 + cities owned` armies in the field. The
   new army stands on the city's node, has no hero and no troops, and a leader name from
   `CampaignData.CAPTAIN_NAMES[faction key]` (army field `leader`; SAVE_VERSION bump, old armies load with `""`).
   Troops move into it with the existing garrison/army card strips. An army with no hero and no troops disbands at the
   end of its faction's turn (the gold is spent). The computer raises its field armies by this same action and price
   (`CampaignAI`, replacing its free garrison armies). A heroless army fights without a Captain (already supported).
4. **Many armies on one node**: pins fan out in a ring round the node (up to 6), more show one pin with a count badge
   (the open item from phase A).
5. **Bows 50-90 m by tier** (owner): hunter (tier 1) 50 m, Hexer 60 m, archer (tier 2) 75 m; 90 m is kept for a tier-3
   shooter in phase 7. Rate of fire halves (`attack_time` hunter 1.1 -> 2.2, archer 1.0 -> 2.0, Hexer 1.5 -> 3.0) so
   damage per minute drops by half while they shoot for longer. Towers 45 -> 80 m so a wall still outranges the field.
   `min_reach` stays 4 m. Field deployment distance and `AI_*` ranges are checked so that armies do not start inside
   bow range; if they do, the deployment zones move apart in `GameData` (arena unchanged).
6. **The Captain on the stairs** (owner): the hero may use stair doors like infantry: a wall order with the Captain
   selected takes him up; in captain mode, walking into a door's spot (within `STAIR_R`) for `GameData.STAIR_ENTER =
   0.5` s climbs, and on the wall-top walking onto a door's top spot climbs down. `GameData.STAIR_GROUPS = ["rng",
   "inf", "hero"]` (new, used by stairs and wall orders; `WALL_GROUPS` keeps the deployment posts).
7. **Siege quick battles get ladders** (owner: "siege in quick battle: no siege equipment available"): presets
   `siege` and `defence` set `BattleSetup.ladders = 2`; the quick battle side panel says so. The owner's idea of a quick
   battle builder (choose both armies by gold, siege equipment, towers) goes into `docs/plan.md` phase 7 as a note,
   not this phase.
8. **Siege attack AI** (owner: "AI not properly using ladders in defence quick battle"): with ladders, the computer
   attacker sends `GameData.AI_LADDER_SHARE = 0.4` of its infantry to the ladders from the start (split evenly over
   them) and the rest at the gate; ranged troops cover the ladder nearest them. The computer defender sends wall
   infantry by the stairs to a ladder whose foot has attackers (`SideAI` siege plan). Measured by
   `tests/siege_balance.gd -- --ladders=2`: attackers at 2.5 : 1 win at least 4/5 and the gate is opened from inside or
   broken in at least 2/5.
9. **Three new formations** (owner: hollow square, hollow circle, triangle): new `GameData.SHAPES` entries, laid out by
   `sim/formations.gd`:
   - `square` "Hollow square": infantry and ranged, units on the four sides of a square facing out, no flank or rear
     hits on it (every side is a front), speed 0.4, charge_taken 0.6, ranged_in 1.0.
   - `circle` "Ring": the same on a circle, speed 0.5, charge_taken 0.7.
   - `wedge` "Wedge": infantry and cavalry, a triangle point first, speed 1.0, its charge bonus x1.25 (`charge_out`),
     flank hits on it x1.2 (`flank_taken`).
   Keys F8, F9, F10 (`Controls.shape_action` already maps by index); the command bar shows a plate per shape from the
   data; help reads the numbers.
10. **Group number on the card** (owner's screenshot): each command bar card shows its control-group number (1-9) in
    its top-left corner, 18 px, light on a dark tab.
11. **Recruit buildings** (Part 2, design 7.2): barracks recruits infantry, a new **Range** recruits ranged troops, a new
    **Stable** cavalry. Each unit block gets `recruit = { building = "<key>", level = n }` replacing the barracks tier
    loop in `Campaign.can_recruit`; promotion keeps needing barracks level 2.
12. **Building places** (Part 2, design 7.1): `CityLayouts` village 3, town 5, city 7 places for buildings other than
    the keep, the wall and the towers. A place holds one building; starting a new one needs a free place. The town plan
    shows free places as empty plots.
13. **Upkeep and farms** (Part 2, design 7.3): every troop costs `upkeep` gold a turn (unit field, about 4 % of its
    cost, rounded up per 10 troops). A faction's cities support `SUPPORT_BASE = 150` troops each plus `farm.support[n]`
    (100, 250, 400); troops above the total pay x3 upkeep. When gold would go below 0 it stays 0 and every army and
    garrison of that faction loses `DESERT_SHARE = 0.05` of each troop type. The top bar shows gold and "-upkeep".
14. **Smithy and armour** (Part 2, `docs/plan.md` phase 4): unit fields `armour` (0-3) and `pierce` (0-3). A hit's
    damage is multiplied by `1 - ARMOUR_STEP x max(0, armour - pierce)`, `ARMOUR_STEP = 0.12`, after the existing
    factors (`Combat`). The smithy (levels 1-2) adds its level to the armour of every troop of its faction in battle
    (faction-wide: the highest smithy level among its cities, passed as a side field `smithy` in `BattleSetup`).
    Faction-wide rather than "troops recruited here" so the army state needs no per-troop gear; per-city gear can
    come with phase 7. Auto-resolve counts it through the same strength sum.
15. **The 3D city and the drawings**: new kit parts (range, stable, smithy, farm) in `tools/blender/city.py`, placed by
    `CityLayouts` places, drawn by `view/city_view.gd` when built; building pictures for the town screen by
    `tools/blender/buildings.py`. The town screen stays the inked plan (owner's look-pass choice A), so `docs/plan.md`
    "city screen showing the real 3D city" is dropped.
16. **Captured cities** keep their buildings and gate damage (already the rule: Task 13 adds the test and the help line).

## Review Focus

1. **A right click while a march is gliding** or on the army's own node: no double move, no move with 0 moves left
   (`test_right_click_march_guards`).
2. **Raising an army at the limit** or with no gold, and an empty army at turn end in a besieged city (it must
   disband, not lift or join the siege): `test_raise_army_limits`, `test_empty_army_disbands_in_siege`.
3. **Upkeep that empties gold mid-siege**: desertion never removes a hero, never leaves an army with negative counts,
   and the computer faction does not end with no troops anywhere in the scripted campaign (`test_desertion_floor`).
4. **Hollow shapes with few units** (1-7) and a band of mixed classes: no slot on top of another, no NaN facing
   (`test_hollow_small_bands`).
5. **Old saves** (SAVE_VERSION before this phase) load: armies get `leader = ""`, cities keep their buildings, no place
   count check fails on a city that already has more buildings than its places (it keeps them, just cannot start more).

## Task order and routing

| Task | What | Tier |
|---|---|---|
| 0 | Worktree, baseline numbers (main session) | main |
| 1 | Map clicks and the build confirm (Rulings 1, 2) | tier-standard |
| 2 | Raise an army, pins fan out, the computer uses it (Rulings 3, 4) | tier-deep |
| 3 | Bows 50-90 m, slower fire, towers, re-fit (Ruling 5) | tier-careful |
| 4 | The Captain on the stairs (Ruling 6) | tier-careful |
| 5 | Siege quick battles with ladders, siege attack AI (Rulings 7, 8) | tier-deep |
| 6 | Hollow square, ring, wedge (Ruling 9) | tier-deep |
| 7 | Group number on the cards (Ruling 10) | tier-quick |
| 8 | Part 1 close: review, docs, owner playtest task (main session; merge to `main` so he can play) | main |
| 9 | Range and Stable, recruiting by building (Ruling 11) | tier-standard |
| 10 | Building places (Ruling 12) | tier-careful |
| 11 | Upkeep, farms, desertion (Ruling 13) | tier-careful |
| 12 | Armour, pierce and the smithy (Ruling 14) | tier-deep |
| 13 | City kit, drawings, captured cities (Rulings 15, 16) | tier-standard |
| 14 | The computer builds and recruits with the new buildings; campaign balance | tier-careful |
| 15 | Close (main session) | main |

Each task: tests first (red, then green), `tools/selfcheck.sh` exit 0, screenshots for anything visible, notes
section, one commit (plus review fix commits).

---

## Part 1: the owner's notes

### Task 1: Map clicks and the build confirm

**Files:** `ui/map_screen.gd` (pin and node input, `_march`, `ask` -> `ConfirmDialog`), new `ui/confirm_dialog.gd`,
`ui/city_screen.gd` (`_build_pressed`, place clicks), `ui/campaign_help.gd`, `docs/decisions.md` (gamepad list: right
click march is mouse only; the pad keeps A).
Tests: `tests/test_map_clicks.gd`: left click on a node with an army selected does not move it and selects the node;
right click marches; right click with 0 moves says so and moves nothing; Esc and a left click on empty map deselect;
`test_right_click_march_guards`. `tests/test_city_screen.gd`: Build opens the confirm, Cancel builds nothing, Build
builds; the leave-siege confirm still works through `ConfirmDialog`.

- [ ] Tests red, implement, green; screenshots: map with a selected army and the path, the build confirm.
- [ ] Selfcheck, notes, commit `feat: right click marches, build asks first`.

### Task 2: Raise an army

**Files:** `data/campaign_data.gd` (`CAPTAIN_COST`, `CAPTAIN_NAMES`, `SAVE_VERSION`), `campaign/campaign.gd`
(`can_raise_army`, `raise_army`, end-of-turn disband, `army_limit(faction) -> int`), `campaign/campaign_state.gd` (load
default `leader`), `campaign/campaign_ai.gd` (raise instead of free garrison armies), `ui/city_screen.gd` (a "Raise an
army" plate in the X panel with price and reason tooltip; with several armies here, the army strip has a picker),
`ui/map_screen.gd` (pins fan out / count badge; panel lists each army by leader), `tests/scripted_campaign.gd` (the
bot raises armies), help.
Interfaces: `Campaign.raise_army(city: int) -> int`, `can_raise_army(city: int) -> String`, `army_limit(faction: int)
-> int`; army dictionaries gain `leader: String`.
Tests: `tests/test_raise_army.gd`: price, barracks, limit (`1 + cities`), name, empty disband,
`test_raise_army_limits`, `test_empty_army_disbands_in_siege`, old-save load (Review Focus 5); `test_map_pins`: 1, 6
and 9 armies on one node stay on the map.

- [ ] Tests red, implement, green; scripted campaign line before/after in the notes (the computer now pays for armies:
  record its army count and the winner per seed 1-3).
- [ ] Screenshots: town panel with Raise, map with three own armies on one node and in the field.
- [ ] Selfcheck, notes, commit `feat: raise an army in a city, one rule for every faction`.

### Task 3: Bows 50-90 m

**Files:** `data/game_data.gd` (Ruling 5 numbers; deployment zones if needed), `data/campaign_data.gd` (`AUTO_*`
re-fit), help (reads data).
Tests: `tests/test_ranged.gd`: the reach and attack_time numbers; a field preset at t=0 has no shooter within its reach
of a foe; a tower outranges an archer on the ground.
- [ ] Tests red, numbers, green; `auto_resolve_check.gd`, `siege_balance.gd`, profile; re-fit if a target fails.
- [ ] Screenshot of Space ranges in `field`. Selfcheck, notes, commit `balance: bows reach 50-90 m, fire half as fast`.

### Task 4: The Captain on the stairs

**Files:** `data/game_data.gd` (`STAIR_GROUPS`, `STAIR_ENTER`), `sim/battle_sim.gd` (stairs and wall orders read
`STAIR_GROUPS`; captain-mode door entry), `game/battle.gd` (captain mode steering on the wall-top), help.
Tests: `tests/test_stairs.gd`: a wall order with the Captain takes him up by a door in `STAIR_TIME`; in captain mode,
steering him into a door's spot climbs after `STAIR_ENTER`, steering onto the top spot climbs down; a door with a foe
on it stops him.
- [ ] Tests red, implement, green; screenshot of the Captain on the wall. Selfcheck, notes, commit `feat: the Captain
  uses the stair doors`.

### Task 5: Siege quick battles with ladders, the siege attack AI

**Files:** `game/presets.gd` (`siege`, `defence`: `ladders = 2`; preset text), `data/game_data.gd`
(`AI_LADDER_SHARE`), `sim/side_ai.gd` (siege attack and defence plans), `tests/siege_balance.gd` (a ladders=2 assault
target).
Tests: `tests/test_siege_ai.gd`: in `defence` (computer attacks) at least one attacker climbs within 60 s; the computer
defender sends wall infantry to a ladder with attackers at its foot; `scripted_battle --preset=defence` ends.
- [ ] Tests red, implement, green; `siege_balance.gd -- --ladders=2` meets Ruling 8; screenshots of a ladder fight in
  `defence`. Selfcheck, notes, commit `feat: siege quick battles bring ladders, the computer uses them`.

### Task 6: Hollow square, ring, wedge

**Files:** `data/game_data.gd` (`SHAPES`: Ruling 9), `sim/formations.gd` (hollow and wedge layouts), `sim/combat.gd`
(`all_round` shapes take no flank or rear hits; `charge_out`, `flank_taken`), `game/controls.gd` (F8-F10 by index),
help (reads SHAPES), `docs/decisions.md` (gamepad list: the new shapes).
Tests: `tests/test_shapes.gd`: slots of each shape (count, no overlap, facing out for hollow ones), the combat factors,
`test_hollow_small_bands` (Review Focus 4), the command bar has a plate per shape and fits 1280 px.
- [ ] Tests red, implement, green; screenshots of each shape from above. Profile line within 10 %.
- [ ] Selfcheck, notes, commit `feat: hollow square, ring and wedge formations`.

### Task 7: Group number on the cards

**Files:** `ui/unit_card.gd` (optional `group_number`), `ui/command_bar.gd` (passes the slot).
Tests: `tests/test_command_bar.gd`: each card shows its slot number; 9 groups still fit.
- [ ] Tests red, implement, green; screenshot. Selfcheck, notes, commit `feat: group number on the command bar cards`.

### Task 8: Part 1 close (main session)

- [ ] Whole-Part-1 review (fresh reviewer), fix wave.
- [ ] Checks (auto-resolve, siege, profile, scripted campaign) into `docs/decisions.md` "Phase 4 part 1".
- [ ] Docs: `CLAUDE.md` (new files, rules), `docs/design.md`, gamepad list. Owner task: play Part 1.
- [ ] Merge `phase-4` into `main` (import, selfcheck on `main`) so the owner can play while Part 2 is built; Part 2
  continues on `phase-4`.

## Part 2: City depth

### Task 9: Range and Stable

**Files:** `data/campaign_data.gd` (`range`, `stable` blocks with levels, costs, effect text), `data/game_data.gd`
(`recruit` field per unit), `campaign/campaign.gd` (`can_recruit` reads `recruit`), `ui/city_screen.gd` (recruit card
reasons), help; building pictures by Task 13.
Tests: `tests/test_recruit_buildings.gd`: each unit needs its building and level; promotion still needs barracks 2;
an old save with barracks 2 and no range keeps its troops.
- [ ] Red, implement, green. Selfcheck, notes, commit `feat: range and stable recruit their classes`.

### Task 10: Building places

**Files:** `data/city_layouts.gd` (`places` per size), `campaign/campaign.gd` (`can_build` checks free places),
`ui/city_screen.gd` (empty plots on the plan), help.
Tests: `tests/test_building_places.gd`: a village with 3 buildings cannot start a fourth; upgrading a built one is
allowed; an old save over the limit keeps everything (Review Focus 5).
- [ ] Red, implement, green; screenshots of all three sizes. Selfcheck, notes, commit `feat: building places by city size`.

### Task 11: Upkeep, farms, desertion

**Files:** `data/game_data.gd` (`upkeep` per unit), `data/campaign_data.gd` (`farm` block with `support`,
`SUPPORT_BASE`, `DESERT_SHARE`), `campaign/campaign.gd` (`upkeep(faction) -> int`, `support(faction) -> int`, turn
step), `ui/map_screen.gd` + `ui/city_screen.gd` top bars (gold and "-upkeep"), help.
Tests: `tests/test_upkeep.gd`: the sums; over-support x3; desertion at 0 gold, `test_desertion_floor`; the scripted
campaign still ends with both factions fielding troops past turn 20.
- [ ] Red, implement, green; scripted campaign seeds 1-3 recorded. Selfcheck, notes, commit `feat: upkeep and farms`.

### Task 12: Armour, pierce and the smithy

**Files:** `data/game_data.gd` (`armour`, `pierce` per unit, `ARMOUR_STEP`), `data/campaign_data.gd` (`smithy` block),
`sim/combat.gd` (the factor), `sim/battle_setup.gd` (side `smithy`), `campaign/campaign.gd` (hand-over),
`campaign/auto_resolve.gd`, help (field rules page: armour line).
Tests: `tests/test_armour.gd`: the factor at armour - pierce 0..3; smithy level adds armour in battle; the same seed
without a smithy is unchanged (state hash); auto-resolve odds rise with a smithy.
- [ ] Red, implement, green; auto-resolve and siege re-fit if needed; profile within 10 %.
- [ ] Selfcheck, notes, commit `feat: armour and the smithy`.

### Task 13: City kit, drawings, captured cities

**Files:** `tools/blender/city.py` and `tools/blender/buildings.py` (range, stable, smithy, farm), `assets/models/city/`,
`assets/ui/buildings/`, `view/city_view.gd` (draws built ones at their places), `ui/campaign_help.gd` (captured cities
line).
Tests: `tests/test_city_view.gd`: a built range appears in the siege map, an unbuilt one does not;
`tests/test_campaign_siege.gd`: a taken city keeps its buildings and gate damage.
- [ ] Red, implement, green; screenshots: siege view of a city with all buildings, town plan of each size.
- [ ] Selfcheck, notes, commit `feat: new buildings in the city kit and the town plan`.

### Task 14: The computer builds and recruits with the new buildings

**Files:** `campaign/campaign_ai.gd` (build order, recruit by building, farms when over support, raise armies),
`data/campaign_data.gd` (its numbers), `tests/scripted_campaign.gd`.
Tests: `tests/test_campaign_ai.gd`: the computer builds a range or stable before it recruits that class; keeps upkeep
under income; raises a second army when allowed.
- [ ] Red, implement, green; scripted campaign seeds 1-3: no faction bankrupt, both field at least two armies by turn
  30, a winner or turn limit recorded. Selfcheck, notes, commit `feat: the computer uses the new city`.

### Task 15: Close (main session)

- [ ] Whole-branch review (fresh reviewer, tier-deep), fix wave.
- [ ] Checks into `docs/decisions.md` "Phase 4".
- [ ] Docs: `CLAUDE.md`, `docs/design.md` (7.1-7.3, 10.5 shapes, bows), `docs/plan.md` status and phase 7 note
  (quick battle builder), gamepad list.
- [ ] Owner tasks: move the Part 1 playtest when answered; add the phase 4 playtest (exit test: two campaigns end with
  visibly different cities).
- [ ] Merge `phase-4` into `main`, import, selfcheck on `main`, handoff.
