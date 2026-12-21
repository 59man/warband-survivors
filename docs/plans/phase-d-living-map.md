# Phase D Part 1: the living map — implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or
> superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.
> One worktree per agent, briefs as in `CLAUDE.md` "Agents".

**Goal:** the campaign is played on a generated 3D landscape: armies walk freely over a cost grid, a full fog of war
hides what a faction cannot see, the computer factions explore and fight under the same rules, and a field battle is
fought on the ground where the armies meet.

**Architecture:** a new pure class `MapGrid` (`campaign/map_grid.gd`) holds the land as cells (ground, height, river /
bridge / ford / road / town flags) built deterministically from `state.map` (seed + size, or a hand-made node map
rasterised), plus cost-weighted paths and sight circles. `Campaign` keeps the rules: armies stand on a `cell`, spend
movement `points`, march to a cell or after a foe army, and every faction keeps what it has seen (`state.seen`,
`state.known_cities`). `CampaignAI` decides from that known picture only and explores. `view/map_view.gd` draws the
grid in 3D (one terrain mesh, a fog texture, the city kit, unit models); `ui/map_screen.gd` keeps its panels and puts
the 3D view where the ink map was.

**Tech Stack:** Godot 4.7, GDScript, no addons. `AStarGrid2D` (weights) for paths, `FastNoiseLite` for land,
`ArrayMesh` / `MultiMeshInstance3D` / `ShaderMaterial` for the view, `SubViewport` inside the map screen.

**Spec:** `docs/plans/phase-d-living-map-design.md` (approved by the owner 2026-12-10; this plan approved in advance by the owner 2026-12-10), with his words in
`docs/plans/living-map-brainstorm.md`. Read both before any task. Notes per task: `docs/plans/phase-d-notes.md`.

## Global Constraints

- Godot 4.7, GDScript, no addons; read `docs/engine-reference/godot/` (breaking changes, `modules/`) before engine API code.
- Layers as in `CLAUDE.md`: `campaign/` has no drawing and is deterministic from the seed (no unordered iteration, no
  `randi()` without the campaign's generator); `view/` and `ui/` read the campaign and never change it except through
  `Campaign` calls.
- Every number lives in `data/campaign_data.gd`; the starting values below are guesses for Task 8 to tune.
- Never "player" and "enemy" as kinds of thing: a faction is a person's or the computer's; every rule takes a faction.
- A computer faction knows only what it has seen (owner 2026-12-10, memory `feedback_game_ai_same_rules`): no code in
  `campaign/campaign_ai.gd` may read a foe army, a town or a cell the faction has not seen; it explores.
- Battles do not change: `BattleSetup` in, `BattleResult` out; `sim/` is not touched.
- Saves: `CampaignData.SAVE_VERSION` 7 -> 8. Version 7 and older are refused with a plain message, never converted.
- Mouse and keyboard only on the map; each mouse-only map control is listed under "Gamepad deferred to phase 11" in
  `docs/decisions.md`.
- Anti-goals: no tiled board look; 60 fps on a large map at 1280 x 800 on the owner's desktop; one computer faction's turn
  under 1 s; no more clicks per turn than today.
- Help text (`ui/campaign_help.gd`) changes in the same task as the rule it describes.
- While working run only your own tests (`godot --headless --path . -s tests/run.gd -- --only=<file part>`); the full
  `tools/selfcheck_logged.sh build/sc_<task>.log` + `tools/wait_log.sh` once at the end of the task, never two at once.
- Commit only named files; never `git add -A`, never `git stash`.

## Review Focus

1. **An order to a place it cannot reach** (across a river with no crossing known, the map edge, a cell held round by
   a foe army, deep in unexplored land): no move, a plain reason in the panel, no error. Tests in Task 2
   (`test_unreachable_order_moves_nothing`) and Task 3 (`test_held_bridge_blocks_the_way`).
2. **A target army that dies, routs into a town or leaves sight mid-order**: the march goes to the last cell it was
   seen on and stops; nothing crashes on a missing id. Task 3 `test_target_lost_from_sight_stops_at_last_seen`,
   `test_target_gone_clears_order`.
3. **A version-7 save**: the load screen says it is from before the new map and returns to the menu. Task 2
   `test_old_save_refused_plainly`.
4. **Several armies on one town cell** (besiegers of two factions, a relief army, the owner's own army inside): sieges,
   sallies and assaults pick the same sides as today. Task 2 `test_two_factions_at_one_town_fight_first`.
5. **A computer faction that has seen nothing worth taking** (no foe town known, its armies at home): it explores and
   its turn still ends under 1 s. Task 5 `test_blind_faction_explores`, `test_ai_turn_time`.

---

## Task order and routing

| Task | What | Tier | After |
|------|------|------|-------|
| 0 | Branch, worktree, notes file | main session | – |
| 1 | `MapGrid`: land, rivers, roads, towns, paths, sight | tier-careful; pure pieces (`MapGrid.path`, sight circle) or-agent | 0 |
| 2 | Armies on cells: state, save v8, `move_army` / sieges on the grid, tests ported | tier-deep | 1 |
| 3 | Contact, attack orders, who joins, battle ground from cells, move log | tier-deep | 2 |
| 4 | Fog: seen, in sight, known towns, panels filtered | tier-careful | 3 |
| 5 | Computer factions on the fog: known targets, path turns, exploring | tier-deep | 4 |
| 6 | 3D map view (terrain, fog shader, towns, armies, path, reach) | tier-careful | 1 (beside 2-5) |
| 7 | Map screen on the 3D view: picking, clicks, walking, playback, pass screen | tier-careful | 4, 6 |
| 8 | Numbers: town gaps, neutral towns, points, sight; scripted campaign on every size; fps | tier-careful + main | 5, 7 |
| 9 | Help, new-campaign preview, docs, close, merge | main session | 8 |

**OpenCode first (owner 2026-12-10: "don't forget to utilise OpenCode").** Each task's code is written by `oc-agent`
(OpenCode on OpenRouter, `oc-agent -d <worktree> -f <brief>`) from a brief that copies the task's Interfaces and tests
verbatim; the tier in the table is the reviewer and finisher (reads the diff, runs the tests, fixes what OpenCode left).
oc-agent runs one at a time (parallel runs hang at start). A task goes to the tier directly only after OpenCode failed
it twice.

Task 6 runs in its own worktree (it reads only `MapGrid`). Branch `phase-d` from `main`.

---

### Task 0: Setup (main session)

- [ ] `git worktree add .claude/worktrees/phase-d -b phase-d main`, then `godot --headless --path .claude/worktrees/phase-d --import`.
- [ ] Create `docs/plans/phase-d-notes.md` with a heading per task; commit on `phase-d`.
- [ ] `docs/plan.md` row D: "planned 2026-12-10, Part 1 building" with links to the design and this plan; commit on `main`.

---

### Task 1: `MapGrid`

**Files:**
- Create: `campaign/map_grid.gd` (`class_name MapGrid`)
- Modify: `campaign/map_gen.gd` (towns placed on land, roads by grid path, bridges / fords), `data/campaign_data.gd`
  (`MAP_CELL`, `MAP_TERRAIN`, `MAP_SIZES` new keys, `MAP_FORDS`)
- Test: create `tests/test_map_grid.gd`; update `tests/test_map_gen.gd`

**Interfaces:**
- Produces (`MapGrid`, all deterministic, no randomness outside `map.seed`):
  - `const ROAD := 1, RIVER := 2, BRIDGE := 4, FORD := 8, TOWN := 16` (bits of `flags`)
  - `var size: Vector2i`, `var origin: Vector2` (map units of cell (0,0)'s corner), `var ground: PackedByteArray`
    (index into `CampaignData.MAP_TERRAIN.keys()`), `var height: PackedFloat32Array` (metres, 0 = low ground),
    `var flags: PackedByteArray`
  - `static func of(map: Dictionary) -> MapGrid` — a generated map (has `size`) gets noise land; a hand-made node map
    (`CampaignData.MAP`, no `size`) is rasterised: its rect is the nodes' bounds + `MAP_CELL * 8`, ground plain, each
    node's `ground` painted in a radius of 3 cells round it, its roads as road cells, its `river` roads cross at a
    ford. Rebuilt from the map Dictionary every time; never saved.
  - `func cell_of(p: Vector2) -> Vector2i`, `func centre(c: Vector2i) -> Vector2`, `func inside(c: Vector2i) -> bool`,
    `func idx(c: Vector2i) -> int`
  - `func ground_at(c: Vector2i) -> String` (a `MAP_TERRAIN` key), `func has(c: Vector2i, bit: int) -> bool`
  - `func cost(c: Vector2i) -> float` — road cost if `ROAD`, else the ground's; `FORD` costs `MAP_TERRAIN.ford.cost`;
    a `RIVER` cell without `BRIDGE` or `FORD` is `INF`
  - `func path(from: Vector2i, to: Vector2i, avoid: Dictionary = {}) -> Array[Vector2i]` — cheapest path, both ends
    included, 8 directions (no corner cutting past an impassable cell), cells in `avoid` (cell -> true) impassable
    except `to`; `[]` if none. `AStarGrid2D` with `weight_scale` per cell; ties broken the same way every run.
  - `func path_cost(cells: Array[Vector2i]) -> float` — sum of `cost` over every cell but the first (a diagonal step
    costs x 1.41)
  - `func circle(c: Vector2i, radius: float) -> Array[Vector2i]` — cells whose centre is within `radius` cells, row order
  - `func town_cell(map: Dictionary, node: int) -> Vector2i` — the cell of a map node
- Data (`CampaignData`, starting values, Task 8 tunes):
  - `MAP_CELL := 10.0` (map units per cell)
  - `MAP_TERRAIN := { plain = {cost = 1.0, battle = "plain"}, hills = {cost = 1.6, battle = "hills", sight = 2},
    forest = {cost = 1.8, battle = "forest", sight = -1}, marsh = {cost = 2.5, battle = "marsh"}, road = {cost = 0.6},
    ford = {cost = 3.0} }` (`battle` is a `CampaignData.GROUND` key; `sight` adds cells to sight from that cell)
  - `MAP_SIZES[*].cities`: small 6, medium 9, large 14 (was 8 / 12 / 20: "fewer neutral towns"); `city_gap` in map
    units so towns are about 2 turns apart (start: small 200, medium 180, large 210)
  - `MAP_FORDS := { small = 1, medium = 2, large = 3 }` per river besides the bridges

- [ ] **Step 1: Write the failing tests** in `tests/test_map_grid.gd`:
  - `test_same_map_same_grid` — `MapGrid.of(m)` twice for `MapGen.make(7, "medium", 3)`: `ground`, `height`, `flags` equal.
  - `test_every_town_reaches_every_home` — 20 seeds per size: `path(town_cell(m, n), town_cell(m, h))` non-empty for
    every town `n` and home `h`.
  - `test_river_crossed_only_at_bridge_or_ford` — every path above: each cell with `RIVER` also has `BRIDGE` or `FORD`.
  - `test_roads_join_linked_towns` — for every pair in `m.roads`, the cells of `path(a, b)` are all `ROAD` (or town /
    bridge cells).
  - `test_unreachable_is_empty` — a hand-made map with a node cut off by a river with no crossing: `path` returns `[]`.
  - `test_avoid_blocks_but_target_allowed` — on a plain rasterised map, `path(a, b, {mid: true})` does not contain
    `mid`; `path(a, mid, {mid: true})` ends at `mid`.
  - `test_circle` — `circle(Vector2i(5,5), 1.5).size() == 9`; `circle(c, 0)` is `[c]`.
  - `test_fixed_map_rasterises` — `MapGrid.of(CampaignData.MAP)`: every node's cell is inside, and the two ends of
    every road are joined by a path.
  - `test_grid_build_time` — `MapGrid.of` for a large map under 300 ms; 100 `path` calls corner to corner under 500 ms.
- [ ] **Step 2:** `godot --headless --path . -s tests/run.gd -- --only=map_grid` — fails (no `MapGrid`).
- [ ] **Step 3:** Implement `MapGrid` and the `MapGen` changes. Land: two `FastNoiseLite` fields seeded from `map.seed`
  (height, and a second for forest / marsh); hills where height is high, marsh in low wet ground, forest in patches;
  ground under a town and its road is never marsh. Rivers: today's polylines, rasterised. Roads: `path` on the land
  between the towns `MapGen._links` joins (so they bend round hills and marsh), each road cell marked; a road cell on a
  river becomes `BRIDGE`; `MAP_FORDS` more `FORD` cells per river where no road crosses. `m.roads` and `m.rivers` stay
  in the map Dictionary for the new-campaign ink preview. `m.nodes` become the towns only (no road stops).
- [ ] **Step 4:** Update `tests/test_map_gen.gd` guarantees to towns only (no stop nodes), keep same-seed and time.
- [ ] **Step 5:** Run `--only=map_grid` and `--only=map_gen`: all pass.
- [ ] **Step 6:** Commit `campaign/map_grid.gd campaign/map_gen.gd data/campaign_data.gd tests/test_map_grid.gd tests/test_map_gen.gd docs/plans/phase-d-notes.md`.

---

### Task 2: Armies on cells

**Files:**
- Modify: `campaign/campaign_state.gd`, `campaign/campaign.gd`, `campaign/save_game.gd`, `data/campaign_data.gd`,
  `game/main_menu.gd` / `game/campaign_scene.gd` (only the refused-save message and `Campaign.create` callers),
  `tests/make_save_fixture.gd`, every campaign test that moves armies (`test_campaign_*.gd`, `test_attack_marks.gd`,
  `test_map_siege.gd`, `test_save_*.gd`, `test_reinforcements.gd`, `scripted_campaign.gd`, `gen_campaign.gd`)
- Create: `tests/saves/v8.save` (by `tests/make_save_fixture.gd`)

**Interfaces:**
- Consumes: `MapGrid.of`, `path`, `path_cost`, `town_cell`, `cell_of`.
- Produces:
  - Army Dictionary: `cell: Vector2i` (replaces `node`), `points: float` (replaces `moves_left`), `target: Vector2i`
    (`NO_CELL := Vector2i(-1, -1)` when none), `target_army: int` (-1 none; Task 3 uses it).
  - City Dictionary keeps `node` (index in `map.nodes`) and gains `cell: Vector2i`.
  - `CampaignState`: `func armies_on(cell: Vector2i) -> Array[int]`, `func city_at_cell(cell: Vector2i) -> int`;
    `armies_at(node)` is removed (callers use `armies_on(city.cell)`), `city_at(node)` stays.
  - `Campaign`: `var grid: MapGrid` (built in `from_state`, `create`, `generated`); `func node_cell(node: int) -> Vector2i`;
    `func plan(army: int, to: Vector2i) -> Dictionary` = `{cells: Array[Vector2i], ends: Array[int] (index in cells where
    each turn's march ends, first = this turn), reason: String ("" or why not)}`;
    `func move_army(army: int, to: Vector2i) -> Dictionary` (same return as today: `{}`, a siege dict or the battle);
    `func move_to_node(army: int, node: int) -> Dictionary` (= `move_army(army, node_cell(node))`, used by the AI and
    tests); `path(from_node, to_node)` is removed; `attack_marks` and `_threat_steps` count turns by `plan`.
  - `CampaignData.ARMY_POINTS := 8.0` per turn (replaces `ARMY_MOVES`); `ATTACK_WARN_TURNS := 2` (replaces
    `ATTACK_WARN_STEPS`); `SAVE_VERSION := 8` with its comment ("8: the living map, armies on cells").
  - `SaveGame.load` of version < 8 returns the error `"This save is from before the new map and cannot be loaded."`
- Rules: an army walks its plan cell by cell while `points >= cost(next)`; leftover points are lost at turn end
  (`_new_round` sets `points = ARMY_POINTS`). Entering a foe or neutral town's cell does what arriving at its node does
  today (`_approach_city`, take an empty one); besiegers stand on the town cell. Two factions' armies on one cell:
  today's rule for one node. `Campaign.create` (the fixed map, rasterised) stays for tests only; the main menu no
  longer starts it (it starts `generated`).

- [ ] **Step 1: Write the failing tests** (new file `tests/test_campaign_cells.gd`):
  - `test_army_walks_its_points` — small generated seed 3: an army ordered 30 plain cells away has, after `move_army`,
    `path_cost(walked) <= ARMY_POINTS` and `points < cost(next cell)`; next round it goes on by itself to `target`.
  - `test_plan_ends_per_turn` — `plan(a, far).ends.size() == ceil(path_cost / ARMY_POINTS)` within one.
  - `test_unreachable_order_moves_nothing` — order into a river cell with no crossing: `plan().reason != ""`,
    `move_army` returns `{}`, the army's `cell` unchanged.
  - `test_enter_empty_neutral_town_takes_it` — owner becomes the mover.
  - `test_walled_foe_town_starts_siege_on_its_cell` — `siege.armies` has the army; army `cell == city.cell`.
  - `test_two_factions_at_one_town_fight_first` — a third faction's army on a besieged town's cell meets the
    arriving army in a field battle first (today's rule, now on the cell).
  - `test_old_save_refused_plainly` — loading `tests/saves/v7.save` returns the error string above.
- [ ] **Step 2:** `--only=campaign_cells` fails.
- [ ] **Step 3:** Implement the state, `plan`, `move_army`, `move_to_node`, save version and refusal.
- [ ] **Step 4:** Port every campaign test listed above: `move_army(id, node)` -> `move_to_node(id, node)`, `a.node` ->
  `a.cell` (compare with `c.node_cell(n)`), turn counts re-measured (write the measured value with a comment, never
  loosen a guarantee). `tests/test_save_versions.gd` keeps loading v8 and checks that v1 to v7 are refused; retire the
  old fixtures' load checks. Record in the notes every test whose meaning changed.
- [ ] **Step 5:** `godot --headless --path . -s tests/make_save_fixture.gd` writes `tests/saves/v8.save`.
- [ ] **Step 6:** `--only=campaign`, `--only=save`, `--only=attack_marks`, `--only=map_siege` pass; scripted campaign
  `godot --headless --path . -s tests/scripted_campaign.gd -- --seed=1` ends with a `CAMPAIGN` line, no `SCRIPT ERROR`.
- [ ] **Step 7:** Full selfcheck (logged), then commit the named files.

---

### Task 3: Contact, attack orders, who joins, battle ground, move log

**Files:** Modify `campaign/campaign.gd`, `campaign/campaign_state.gd`, `data/campaign_data.gd`; test create
`tests/test_campaign_contact.gd`.

**Interfaces:**
- Consumes: Task 2's army fields, `plan`, `move_army`.
- Produces:
  - `func attack_army(army: int, foe: int) -> Dictionary` — sets `target_army`, re-plans to a cell next to the foe
    every step and at the start of each of its turns; a battle starts when it stands next to (Chebyshev 1) the foe.
  - Holding ground: a plan never enters a cell within Chebyshev 1 of a foe army the mover's faction sees, except the
    cells next to its `target_army`. (Until Task 4, "sees" = every army; Task 4 swaps in `sees_army`.)
  - A march stops (target kept) when a foe army comes into sight that was not in sight when the step began.
  - Target lost: if `target_army` is not in sight, the order turns into a march to the last cell it was seen on, then
    clears; if the army is gone, the order clears.
  - Who joins: on a field battle, every army of the two factions within `CampaignData.JOIN_REACH := 2` cells
    (Chebyshev) of either fighter joins its side; `pending_battle` gets `cell: Vector2i` (replaces `node`).
  - `func battle_ground(cell: Vector2i) -> Dictionary` — the `CampaignData.GROUND` entry of the most common
    `MAP_TERRAIN[..].battle` in `grid.circle(cell, 3)` (ties: plain, hills, forest, marsh order), plus `river = true`
    when a `RIVER` cell lies in the circle; `battle_setup` uses it instead of `map.nodes[..].ground`. A sally and a
    siege keep today's rule.
  - `state.move_log: Array[Dictionary]` — each walk appends `{army: int, faction: int, cells: Array[Vector2i], end:
    String ("" | "battle" | "siege" | "taken" | "sighted")}`; `func take_moves() -> Array[Dictionary]` returns and
    clears it. Rules never wait for it.
- [ ] **Step 1: Failing tests:** `test_attack_order_follows_moving_foe`, `test_held_ground_not_entered`,
  `test_held_bridge_blocks_the_way` (a foe army next to the only bridge: `plan` reason non-empty), `test_new_foe_in_sight_stops_march`,
  `test_target_lost_from_sight_stops_at_last_seen` (after Task 4 only; until then marked pending in the notes and added
  in Task 4), `test_target_gone_clears_order`, `test_nearby_armies_join` (one at 2 cells joins, one at 3 does not),
  `test_forest_battle_on_forest_ground` (`battle_setup` terrain kind from a forest circle is forest),
  `test_river_between_gives_river_battle`, `test_move_log_records_walk`.
- [ ] **Step 2:** `--only=campaign_contact` fails. **Step 3:** implement. **Step 4:** own tests + `--only=campaign` pass.
- [ ] **Step 5:** Full selfcheck (logged); commit named files.

---

### Task 4: Fog

**Files:** Create `campaign/fog.gd` (`class_name Fog`, static helpers over the state); modify `campaign/campaign.gd`,
`campaign/campaign_state.gd`, `data/campaign_data.gd`; test create `tests/test_fog.gd`.

**Interfaces:**
- Produces:
  - `state.seen: Array[PackedByteArray]` (per faction, one byte per cell: 1 seen before), `state.known_cities:
    Array[Dictionary]` (per faction: city index -> `{owner, size, turn}` as last in sight), `state.last_seen: Array[Dictionary]`
    (per faction: army id -> `{cell, turn}`).
  - `CampaignData.SIGHT := { army = 6.0, town = 8.0 }` (cells; `MAP_TERRAIN[..].sight` adds from that cell).
  - `Campaign`: `func in_sight(faction: int) -> PackedByteArray` (cached, dropped on any move or turn change),
    `func sees_cell(faction: int, c: Vector2i) -> bool`, `func has_seen(faction: int, c: Vector2i) -> bool`,
    `func sees_army(faction: int, id: int) -> bool` (own armies always), `func known_city(faction: int, city: int) ->
    Dictionary` (own cities live; `{}` if never seen), `func update_sight(faction: int)` (called after every step of
    a walk and at each faction's turn start; fills `seen`, `known_cities`, `last_seen`).
  - Task 3's "sees" and the march-stop rule use `sees_army`; `attack_marks(viewer)` and `turn_report(viewer)` list only
    armies `viewer` sees.
- [ ] **Step 1: Failing tests:** `test_start_sees_only_home` (a new generated campaign: `has_seen` true round each
  faction's home, false at the other homes), `test_walk_reveals_and_remembers`, `test_army_out_of_sight_not_seen`,
  `test_hills_see_farther`, `test_known_city_is_last_seen` (owner changes out of sight: known still the old owner),
  `test_attack_marks_hide_unseen_armies`, plus Task 3's `test_target_lost_from_sight_stops_at_last_seen`.
- [ ] **Step 2-4:** fail, implement, pass (`--only=fog`, `--only=campaign_contact`, `--only=attack_marks`).
- [ ] **Step 5:** Full selfcheck (logged); commit.

---

### Task 5: Computer factions on the fog

**Files:** Modify `campaign/campaign_ai.gd`, `data/campaign_data.gd`; tests `tests/test_campaign_ai.gd`,
`tests/test_campaign_ai_map.gd`, create `tests/test_ai_fog.gd`.

**Interfaces:**
- Consumes: Task 4's `known_city`, `sees_army`, `has_seen`, `state.last_seen`; Task 2's `plan`, `move_to_node`;
  Task 3's `attack_army`.
- Produces / rules:
  - Every AI choice (`_plan`, `best_target`, `target_city`, `_defend`, `_threat_steps`, `sortie_odds`, `_in_the_way`,
    `_nearest_own_city`, `muster`) reads foe towns through `known_city` and foe armies through `sees_army` or
    `last_seen` younger than `CampaignData.AI_MEMORY := 2` turns; distances are turns of `plan` over seen land
    (unseen cells cost `MAP_TERRAIN.plain.cost`: add a `MapGrid.path` option `unknown: PackedByteArray` that prices
    cells not set in it as plain and lets them be passed).
  - `static func explore(c: Campaign, a: Dictionary) -> Vector2i` — for an army with no target worth taking and no
    threat to answer: the seen cell with the best score `unseen cells in circle(cell, SIGHT.army) - AI_EXPLORE_COST x
    turns to reach it` (`AI_EXPLORE_COST := 4.0`), ties by lower index; `NO_CELL` when nothing unseen is left. A faction
    keeps one army home while it has two or more.
- [ ] **Step 1: Failing tests** (`tests/test_ai_fog.gd`): `test_ai_never_targets_unseen_town` (a foe town never in sight
  is never `target` of any AI army over 10 turns; checked against `known_city` each turn),
  `test_ai_never_walks_at_unseen_army` (an AI army's `target_army` is always one it sees or saw within `AI_MEMORY`),
  `test_blind_faction_explores` (a generated small campaign, 2 computer factions: by turn 6 each has seen at least
  30 % more cells than at turn 1), `test_ai_turn_time` (large map, 4 factions, turns 1-10: each `take_turn` under 1000 ms),
  `test_ai_finds_and_takes_a_town` (small map, 2 computer factions, 30 turns: at least one town changes owner).
- [ ] **Step 2:** fail. **Step 3:** implement; port `test_campaign_ai*.gd` cases to the new distances (keep each
  guarantee's meaning; give every AI test faction sight of what the case needs through `update_sight` or by setting
  `seen`, never by turning fog off). **Step 4:** `--only=ai`, `--only=campaign` pass; scripted campaign seeds 1-3 on
  each size (`--size=` option: add it to `tests/scripted_campaign.gd`, default small) end with `CAMPAIGN` lines.
- [ ] **Step 5:** Full selfcheck (logged); commit.

---

### Task 6: The 3D map view

**Files:** Create `view/map_view.gd` (`class_name MapView extends Node3D`), `view/map_terrain.gdshader`,
`tests/render_map3d_shot.gd`; test create `tests/test_map_view.gd`. Reuse `view/camera_rig.gd`, `view/water.gdshader`,
`assets/models/city/*.glb`, unit `_ss.glb` models.

**Interfaces:**
- Consumes: `MapGrid` (Task 1) only, plus plain Dictionaries from the screen.
- Produces:
  - `func build(grid: MapGrid) -> void` — one `ArrayMesh` from cell-corner heights (vertex height = mean of the four
    cells, so it is smooth), ground kind as a vertex colour blend; trees in forest cells as one `MultiMeshInstance3D`;
    rivers as a strip with `water.gdshader`; roads as a darker track in the shader; bridge and ford models on their cells.
  - `func set_fog(seen: PackedByteArray, in_sight: PackedByteArray) -> void` — one `ImageTexture` (R8, a texel per
    cell: 0 dark, 0.5 greyed, 1 clear) read by `map_terrain.gdshader`.
  - `func set_towns(towns: Array[Dictionary]) -> void` — `{city: int, cell: Vector2i, size: String, colour: Color,
    name: String}`; city kit pieces scaled by size, a banner in `colour`.
  - `func set_armies(armies: Array[Dictionary]) -> void` — `{id: int, cell: Vector2i, model: String, colour: Color,
    count: int, selected: bool}`; one unit model + banner pin each, a count label when `count > 1`.
  - `func show_path(cells: Array[Vector2i], ends: Array[int]) -> void` (green to `ends[0]`, red after, a mark at each
    end) and `func show_reach(cells: Array[Vector2i]) -> void` (faint shade).
  - `func pick(screen_pos: Vector2) -> Dictionary` — `{cell: Vector2i, army: int (-1), city: int (-1)}` from the
    camera ray onto the terrain.
  - `func walk(id: int, cells: Array[Vector2i], seconds: float) -> void` and `signal walked(id: int)`.
  - `func ground_height(c: Vector2i) -> float`.
- [ ] **Step 1: Failing tests:** `test_build_large_under_time` (`build` of a large grid under 1500 ms headless),
  `test_pick_returns_cell_under_point` (headless: camera fixed, `pick` of the projected centre of cell (20, 15) is
  (20, 15)), `test_fog_texture_matches` (texel of a seen cell 0.5, in-sight 1, never 0), `test_walk_ends_on_last_cell`.
- [ ] **Step 2-4:** fail, implement, pass (`--only=map_view`).
- [ ] **Step 5:** Shot: `xvfb-run -a -s "-screen 0 1280x800x24" godot --path . -s tests/render_map3d_shot.gd --
  --out=build/shots/map3d.png --size=large --seed=5 [--fog]`; look at it: no tile look, hills read, rivers and
  bridges visible, colours muted. Send the PNG to the owner's phone (memory `feedback_mockups_to_phone`).
- [ ] **Step 6:** Commit named files (selfcheck in Task 7, the view is not wired before it).

---

### Task 7: The map screen on the 3D view

**Files:** Modify `ui/map_screen.gd` (drawn map, pins, decoration and their painters removed; panels kept),
`game/campaign_scene.gd` (playback, pass screen), `game/controls.gd` if a key is added, `docs/decisions.md`
(gamepad deferred lines); tests: port `test_map_clicks.gd`, `test_map_panel.gd`, `test_map_screen.gd`,
`test_map_siege.gd`, `test_attack_marks.gd` (screen parts); delete `test_map_draw.gd`, `test_map_pins.gd`,
`test_map_view_keep.gd` (ink-only) and say so in the notes.

**Interfaces:**
- Consumes: `MapView` (Task 6), `Campaign.plan / move_army / attack_army / take_moves / in_sight / sees_army /
  known_city` (Tasks 2-4).
- Produces:
  - `MapScreen` keeps `open`, `refresh`, `headings`, `say`, `lock`, the panel, report and confirm API; the map area is a
    `SubViewportContainer` (stretch) holding a `SubViewport` with the `MapView` and a `CameraRig`.
  - Clicks: left on own army selects (again on the same cell: the next army there); left on land with an army
    selected shows `plan` and marches on a second left click on the same cell (one click when the target is already
    shown); left on a seen foe army attacks it (`attack_army`); left on a town marches there, Shift + left into an
    own town; double click on an own town opens it; right click deselects. Wheel zooms, middle or empty-land drag pans.
  - `func viewer() -> int` — the faction whose fog is shown: the current faction if a person plays it, else the
    last person's.
  - Playback: after `advance()` returns, `campaign_scene` calls `MapScreen.play(moves: Array[Dictionary])`: own walks
    0.8 s per turn-length, computer walks inside the viewer's sight 0.4 s, one after another; any click skips to the end.
  - Pass screen: with two or more `controller == "human"` factions, a plain full-screen "Pass to <faction name>" plate
    between their turns, so one person never sees the other's fog.
- [ ] **Step 1:** Port the click tests to `MapView.pick` positions (a test helper projects a cell to the screen);
  new `test_second_click_marches`, `test_click_foe_attacks`, `test_click_cycles_armies_on_cell`,
  `test_unseen_army_not_clickable`, `test_playback_skip`, `test_pass_screen_between_people`.
- [ ] **Step 2-4:** fail, implement, pass (`--only=map`).
- [ ] **Step 5:** Shots: `xvfb-run ... godot --path . -- --campaign-shot=build/shots/c` (update `_shots` in
  `campaign_scene.gd` to the new view); look at the map, path, reach, siege panel, attack marks; send to the phone.
- [ ] **Step 6:** Full selfcheck (logged); commit named files.

---

### Task 8: Numbers and the whole campaign on every size

**Files:** `data/campaign_data.gd`, `tests/scripted_campaign.gd`, `tools/selfcheck.sh` (scripted campaign on small,
medium and large: three `CAMPAIGN` lines), `docs/decisions.md` ("Living map numbers (phase D)").

- [ ] Measure and tune against: median turns from a town to its nearest town 1.6 to 2.4, none under 1.0 (new test
  `test_towns_about_two_turns_apart` in `tests/test_map_grid.gd`, 50 seeds per size); neutral towns fewer than
  today's on every size; the computer takes at least one town by turn 30 on every size and 3 seeds; no war stalls
  (a siege lasts no longer than today's median + 2 turns; if it does, re-tune siege numbers and record it).
- [ ] fps: add the map to `tools/perf_game.sh` (a large map, fog on, 10 s of panning); the owner runs it; target 60.
  Headless proxy: `MapView.build` time and draw calls (`RenderingServer.get_rendering_info`) logged in the notes.
- [ ] Full selfcheck (logged); commit.

---

### Task 9: Close (main session)

- [ ] `ui/campaign_help.gd`: movement points and costs per ground, rivers and crossings, held ground round armies,
  attack orders, fog (three states), where battles are fought; `game/new_campaign.gd` preview draws the new map's
  towns, roads and rivers (ink); help shot looked at.
- [ ] Whole-branch review (one fix round; mechanical fixes through or-agent), selfcheck.
- [ ] Docs: `CLAUDE.md` (files: `MapGrid`, `Fog`, `MapView`; commands: map shot), `docs/design.md` campaign map
  section, `docs/decisions.md`, `docs/plan.md` row D, `tasks/todo.md` handoff.
- [ ] Merge `phase-d` to `main`, `--import`, selfcheck on `main`; owner task 31 into `docs/owner/user_task.md`:
  "Play a new campaign on each map size: walk armies, watch the fog, fight a battle in a forest and at a river, see
  whether the computer factions explore and take towns. Write what feels slow, unclear, ugly or unfair."
