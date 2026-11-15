# Phase 1: Thin slice — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or
> superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The smallest complete game: a campaign as the Humans against the computer-played Dead on a fixed map of
four cities, from new game to a win or a loss in about an hour, with battles of the measured size and Total War
style troop selection.

**Architecture:** A new layer `campaign/` holds the campaign rules as plain objects with no drawing (state, turn
loop, city actions, the computer's turn, save and load). It talks to the battle only through the one hand-over that
phase 0 prepared: the campaign builds a `BattleSetup`, the battle gives back a `BattleResult`. `sim/` learns three
things: orders addressed to a selection of units, blocked ground with path finding, and the siege rules (gate, keep).
`view/` gets a city built from a kit of model pieces; `ui/` gets the map and city screens; `game/` glues the scenes.
Layers talk downward only: `game/` drives `campaign/`, `sim/` and `view/`; `campaign/` uses `sim/` types for the
hand-over; `sim/` never knows the campaign exists.

**Tech Stack:** Godot 4.7.2 (`~/.local/bin/godot`), GDScript, no addons. Blender 5.2.3 for models
(`tools/blender/`). `AStarGrid2D` (built in) for path finding. Tests: the phase 0 runner (`tests/run.gd`,
`T.ok/T.eq/T.near`), `tools/selfcheck.sh`. Sound tools: `docs/tools.md`.

**Spec:** `docs/plan.md` "Phase 1. Thin slice" (the scope), `docs/design.md` sections 6, 7, 8, 9, 10.2, 10.3, 10.5,
11, 12.6, 13 and 15 "Phase 1 in detail". Decisions with numbers: `docs/decisions.md`.

## Global Constraints

- Godot 4.7, GDScript only, no addons. Before writing Godot API code read `docs/engine-reference/godot/` (4.5 to 4.7
  changed focus handling, `FileAccess.store_*` return values, gamepad events).
- Rules run on a flat plane with `Vector2` positions in **metres**. Height is a property of a place. Walls, the gate
  and buildings are zones on that plane: blocked cells nobody can enter.
- The sim is deterministic: fixed step 1/30 s, its own seeded `RandomNumberGenerator`, stable iteration order.
  The campaign is deterministic from its seed too: its own generator, whose state is saved.
- Never "player" and "enemy" as two kinds of thing. A faction's controller is a setting (`"human"` or `"ai"`); the
  computer can play every faction, attacker or defender; never assume exactly one human (the turn loop hands the
  turn to each human faction in order).
- **(owner, 2026-11-14)** A battle is army against army: both armies on the field in full at the start, no waves.
  Waves stay only in the `last_stand` test preset.
- **(owner, 2026-11-14)** Battle size 500 to 3000 units on the desktop at 60 fps, fallback about 1000. The measured
  ceiling goes into `GameData.MAX_BATTLE_UNITS`; no battle ever spawns more.
- Every number is data: `data/game_data.gd` (battle, factions, names, battle size), `data/campaign_data.gd`
  (buildings, economy, map, computer turn), `data/city_layouts.gd` (city layouts). Names of the game, factions and
  cities live in data, one place each, so the owner's picks are a one-line change.
- Units, buildings and factions stay data-driven: loop over `GameData.GROUPS`, `GameData.FACTIONS`,
  `CampaignData.BUILDINGS`; no new hard-coded class, troop or building lists.
- Every action has a gamepad binding, no feature needs the mouse alone, text is at least 18 px (titles 26 px) and
  fits a 1280x800 window. No Steam Deck tests in this phase (phase 11). No graphics settings menu (phase 10).
- Controls follow Total War and Bannerlord conventions.
- The help text (`BattleHud.help_text()`) and terrain `desc` strings change in the same task as the rule.
- Never open a window on the owner's desktop: rendering runs use `xvfb-run -a -s "-screen 0 1280x800x24"`, the
  rest `--headless`. **OWNER STEP** marks a step the owner runs himself.
- After adding a `class_name` script: `godot --headless --path . --import`. After editing a data file, parse-check
  it before running the tests.
- Work on branch `phase-1` (Task 1 creates it). Every task ends with `tools/selfcheck.sh` exit 0 and one commit.

## Review Focus

1. **Units deployed in, or crowd-pushed into, a wall or building** (big garrisons in a small town). Expected: no
   unit is ever inside blocked ground; a unit placed there starts in the nearest free cell. Tests in Task 7.
2. **A closed gate and nothing reachable** (defenders all behind intact walls). Expected: attackers walk to the
   gate and batter it; nobody stands idle or walks into the wall. Test in Task 8.
3. **A save from an older version, a damaged file, or no file.** Expected: a plain message ("This save is from an
   older version of the game and cannot be loaded. Start a new campaign.", or damaged / missing), and the menu
   stays usable; never a crash. Tests in Task 11.
4. **A selection holding dead units, the hero, the other side's units, or a drag of zero size.** Expected: dead,
   foreign and hero ids are ignored, a drag under 6 px is a click, an order to an empty selection does nothing.
   Tests in Tasks 5 and 6.
5. **Big campaign armies times the battle size setting above the ceiling.** Expected: the battle's effective
   multiplier drops so it stays at or under `MAX_BATTLE_UNITS`, and mapping the result back never creates troops
   (survivors never exceed what went in). Tests in Tasks 1 and 13.

## File Structure

| Path | Responsibility |
|---|---|
| `data/game_data.gd` | + battle size numbers, `FACTIONS` (names, colours, hero, recruit lists), `TITLE`, `GROUP_NAMES`, gate, keep, Dead unit costs |
| `data/campaign_data.gd` | `CampaignData`: buildings with levels, economy, fixed map (nodes, roads, city names), start state, computer turn numbers, save version |
| `data/city_layouts.gd` | `CityLayouts`: where walls, gate, keep and buildings stand, per city size (first: `TOWN`) |
| `sim/battle_setup.gd` | + `size`, scaling, `arena_for`, siege fields (`blocks`, `gate`, `keep`, `defender`), `add_city` |
| `sim/battle_sim.gd` | + bands (orders to selections), blocked movement, gate and keep, profiling |
| `sim/sim_side.gd`, `sim/sim_unit.gd` | + `bands`; + `band`, `structure` |
| `sim/formations.gd` | slots per band; `rank_width` |
| `sim/nav_grid.gd` | `NavGrid`: blocked cells, line test, cached paths through `AStarGrid2D` |
| `sim/side_ai.gd` | + siege behaviour for defender and attacker |
| `campaign/campaign_state.gd` | `CampaignState`: everything a campaign is, to and from a Dictionary |
| `campaign/campaign.gd` | `Campaign`: city actions, map movement, turn loop, battle hand-over |
| `campaign/auto_resolve.gd` | `AutoResolve`: army strength and calculated battles |
| `campaign/campaign_ai.gd` | `CampaignAI`: a computer faction's turn |
| `campaign/save_game.gd` | `SaveGame`: slots, version check |
| `view/unit_renderer.gd` | skips structures; approach C only if Task 4 runs |
| `view/city_view.gd` | `CityView`: kit pieces placed from the setup's blocks; gate breaks |
| `view/battle_audio.gd` | `BattleAudio`: a few pooled battle sounds from sim events |
| `ui/battle_hud.gd` | selection line, drag box, siege line, group names from data, help text |
| `ui/map_screen.gd`, `ui/city_screen.gd` | the two campaign screens, gamepad first |
| `game/settings.gd` | `Settings`: battle size, kept in `user://settings.cfg` |
| `game/main_menu.gd/.tscn` | new main scene: campaign, continue, load, quick battle, battle size, quit |
| `game/campaign_scene.gd/.tscn` | owns the `Campaign`, shows the screens, hands battles over and back |
| `game/battle.gd` | selection input, return to the campaign, `--measure` and `--vsync=off` |
| `game/presets.gd` | + `field`, `siege`, `defence`; size argument |
| `tools/blender/city.py` | the city kit: wall, gate, broken gate, keep, house, barracks, market |
| `tools/perf_game.sh` | the real game at three battle sizes in a window, one table |
| `tests/scripted_campaign.gd` | a bot plays a campaign headless, one `CAMPAIGN` line |
| `assets/models/city/`, `assets/sounds/` (+ `SOURCES.txt`) | kit models; picked sounds with source and licence |

## Task order and routing

| Task | Depends on | Tier |
|---|---|---|
| 1. Battle size setting, field preset, measuring tools | – | tier-careful |
| 2. Sim hot spots at 3000 units (**only if Task 1's numbers miss the budget**) | 1 | tier-deep |
| 3. Frame rate in the real game, ceiling and default (OWNER STEP) | 1, 2 | main session |
| 4. Approach C and light distant units (**only if Task 3 misses 3000**) | 3 | tier-careful |
| 5. Orders addressed to a selection (sim) | 1 | tier-deep |
| 6. Selecting troops with mouse and gamepad | 5 | tier-careful |
| 7. Blocked ground and path finding | 1 | tier-deep |
| 8. Siege rules: gate, keep, siege sides, presets | 5, 7 | tier-careful |
| 9. City kit and the city on the battlefield | 8 | tier-careful |
| 10. Names and screen look (OWNER STEP) | – | main session |
| 11. Campaign data, state, save and load | 1 | tier-deep |
| 12. Turn loop, map movement, city actions | 11 | tier-careful |
| 13. Battle hand-over and calculated battles | 8, 12, 3 | tier-deep |
| 14. The Dead's turn and the scripted campaign | 13 | tier-careful |
| 15. Main menu, campaign scene, map screen | 12, 10 | tier-careful |
| 16. City screen | 15 | tier-standard |
| 17. Campaign and battle flow | 13, 15, 16, 6 | tier-careful |
| 18. A handful of sounds | 9, 17 | tier-standard |
| 19. Playtest and phase close (OWNER STEP) | all | main session |

Tasks 5, 7 and 11 can start in parallel once Task 1 is in. Ask the owner Task 3's measurement and Task 10's
choices in one message, so both answers come back while Tasks 5 to 9 are built. Rough sessions: Tasks 1 to 6 one
and a half, 7 to 9 one and a half, 11 to 14 one and a half, 15 to 19 one and a half.

---

### Task 1: Battle size setting, field preset, measuring tools

**Files:**
- Modify: `data/game_data.gd`, `sim/battle_setup.gd`, `sim/formations.gd`, `sim/battle_sim.gd` (`_place`, profiling),
  `game/presets.gd`, `game/battle.gd`, `game/quick_battle.gd`, `tests/scripted_battle.gd`, `tools/selfcheck.sh`
- Create: `game/settings.gd`, `tools/perf_game.sh`
- Test: `tests/test_battle_size.gd`

**Interfaces:**
- Produces in `GameData`: `const BATTLE_SIZES: Array[float] = [0.25, 0.5, 0.75, 1.0, 1.5, 2.0, 3.0]`,
  `const BATTLE_SIZE_DEFAULT := 1.0`, `const MAX_BATTLE_UNITS := 3000` (Task 3 writes the measured value),
  `const ARENA_BASE := Vector2(160, 100)`, `const ARENA_BASE_UNITS := 400`, `const FORMATION_ASPECT := 4.0`,
  `const FORMATION_RANK_MAX := 60`.
- Produces in `BattleSetup`: `var size := 1.0`; `func total_units() -> int` (side units, heroes and waves);
  `func scale_units(want: float, cap: int) -> float` — every count `c > 0` in `sides` and `waves` becomes
  `maxi(1, floori(c * s))` with `s = minf(want, cap / float(total_units()))`; heroes are never scaled; stores and
  returns `s` in `size`; `static func arena_for(units: int) -> Rect2` =
  `Rect2(Vector2.ZERO, ARENA_BASE * maxf(1.0, sqrt(units / float(ARENA_BASE_UNITS))))`.
- Produces in `Formations`: `static func rank_width(n: int) -> int` =
  `clampi(ceili(sqrt(n * FORMATION_ASPECT)), FORMATION_RANK, FORMATION_RANK_MAX)`. Blocks (non-flank groups in
  `assign`) and `BattleSim._place` use it instead of a fixed 12, so 1500 men stand 60 wide, not 125 deep.
- Produces in `Presets`: `static func make(name: String, seed: int, size := 1.0) -> BattleSetup` (calls
  `scale_units(size, 1000000)`: presets take the size exactly, the measurement needs that) and
  `static func play(name: String, seed: int, cap := 1200.0, size := 1.0) -> Dictionary`. New preset `"field"`:
  side 0 humans, controller `"human"`, hero, `{spearman = 160, recruit = 80, archer = 120, rider = 80}`; side 1 dead,
  `"ai"`, `{swarm = 460, charger = 60, shooter = 40}` (1001 units at size 1); no waves; arena `arena_for(total)`
  after scaling; side 0 at `(0.3 * w, h / 2)`, side 1 at `(0.7 * w, h / 2)`; 12 terrain features.
- Produces `class_name Settings`: `static var battle_size := GameData.BATTLE_SIZE_DEFAULT`,
  `static func load_settings(path := "user://settings.cfg") -> void`, `static func save_settings(path := "user://settings.cfg") -> void`
  (`ConfigFile`, section `game`, key `battle_size`).
- Produces in `BattleSim`: `var profile := false` and `var prof_us := {grid = 0, orders = 0, think = 0, move = 0}`
  (microseconds summed over steps, only while `profile`).
- Produces dev arguments. `quick_battle`: `--size=<f>` and `--watch` (every side `"ai"`). `battle.gd`:
  `--vsync=off` (`DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)`, `Engine.max_fps = 0`) and
  `--measure=<s>`: command mode, camera at `CameraRig.MAX_DISTANCE` over the midpoint of the two sides' starting
  points, skips 3 s, records frame times for `s` seconds (or to the end of the battle), then prints and appends to
  `build/perf/game.txt` one line
  `PERF size=%.2f units=%d seconds=%.1f avg_fps=%.1f p99_ms=%.2f low1_fps=%.1f step_avg_ms=%.2f` and quits.
  `scripted_battle.gd`: `--size=<f>`, and `--profile` adds `PROFILE grid=%.2f orders=%.2f think=%.2f move=%.2f`
  (ms per step).
- Produces `tools/perf_game.sh [--seconds=N]` (default 30): runs `godot --path . -- --preset=field --seed=1 --watch
  --vsync=off --measure=N --size=S` for S in 1, 2, 3 in a real 1280x800 window, then prints the three `PERF` lines.

- [ ] **Step 1:** Commit anything uncommitted, then `git checkout -b phase-1`.
- [ ] **Step 2: Write the failing tests** in `tests/test_battle_size.gd`:

```gdscript
func test_size_multiplies_counts_not_heroes():
	var st := Presets.make("field", 1, 2.0)
	T.eq(st.sides[1].units.swarm, 920, "460 x 2"); T.eq(st.sides[0].hero, "hero", "one hero")
	T.near(st.size, 2.0, 0.001, "size kept")
func test_size_is_capped():
	var st := Presets.make("field", 1); var s := st.scale_units(10.0, 3000)
	T.ok(s < 3.0, "multiplier lowered"); T.ok(st.total_units() <= 3000 and st.total_units() > 2950, "at the cap")
func test_small_count_never_vanishes():
	var st := BattleSetup.new(); st.sides = [{units = {rider = 1, swarm = 400}}]; st.scale_units(0.25, 3000)
	T.eq(st.sides[0].units.rider, 1, "still one"); T.eq(st.sides[0].units.swarm, 100, "quartered")
func test_arena_grows_with_units():
	T.eq(BattleSetup.arena_for(400).size, Vector2(160, 100), "base")
	T.near(BattleSetup.arena_for(3000).size.x, 438.2, 0.5, "x sqrt(7.5)")
func test_rank_width():
	T.eq(Formations.rank_width(20), 12, "small groups as in phase 0")
	T.eq(Formations.rank_width(400), 40, "sqrt(1600)"); T.eq(Formations.rank_width(3000), 60, "widest")
func test_field_deploys_both_armies_in_full():
	var st := Presets.make("field", 1); T.eq(st.waves.size(), 0, "no waves")
	var s := BattleSim.new(st); T.eq(s.units.size(), 1001, "all on the field at t = 0")
	for u in s.units: T.ok(s.arena.has_point(u.pos), "inside")
func test_armies_start_apart():   # nearest pair of opposing units at t = 0 is more than 20 m apart
func test_settings_round_trip():  # battle_size 2.0 saved to user://test_settings.cfg, reset, loaded: 2.0
```

- [ ] **Step 3:** Run the tests. Expected: failures (`scale_units`, `rank_width`, `"field"` unknown).
- [ ] **Step 4:** Implement the interfaces above; `--import`.
- [ ] **Step 5:** Run the tests. Expected: `failed=0`, phase 0 tests unchanged.
- [ ] **Step 6:** Headless numbers, kept for Task 3: for S in 1, 2, 3 run
  `godot --headless --path . -s tests/scripted_battle.gd -- --preset=field --seed=1 --size=S --profile`.
  Expected: a `BATTLE` and a `PROFILE` line each. Write the six lines into the task report.
- [ ] **Step 7:** Smoke-test the window tool: `xvfb-run -a -s "-screen 0 1280x800x24" tools/perf_game.sh --seconds=3`.
  Expected: three `PERF` lines (software rendering, the numbers mean nothing).
- [ ] **Step 8:** Add `field` (size 1) to the scripted battles in `tools/selfcheck.sh`, failing if its
  `peak_units` is under 1000. Run it. Expected: exit 0.
- [ ] **Step 9:** Commit: `feat: battle size setting, army-against-army preset, frame-rate tools`.

---

### Task 2: Sim hot spots at 3000 units (conditional)

**Trigger:** Task 1 step 6 shows, at size 3, `step_avg` over 5.0 ms or `step_max` over 15 ms. Otherwise skip this
task and say so in Task 3's record. Budget reason: at 60 fps the sim steps every second frame; 5 ms leaves the
rest of a 16.7 ms frame to drawing.

**Files:**
- Modify: `sim/battle_sim.gd` (and `sim/formations.gd` only if the profile names it)
- Test: `tests/test_sim_core.gd`

**Interfaces:**
- Consumes: `Presets.make("field", seed, size)`, `BattleSim.profile` (Task 1).
- Produces: no API change. `BattleSim.step()` meets the budget at 3000 units with the same results.

- [ ] **Step 1: Write the failing test** in `tests/test_sim_core.gd`:

```gdscript
func test_step_cost_at_3000_units():   # field x3, armies engaged: measure steps 300 to 600
	var s := BattleSim.new(Presets.make("field", 1, 3.0))
	for i in 300: s.step()
	var t0 := Time.get_ticks_usec(); for i in 300: s.step()
	var ms := (Time.get_ticks_usec() - t0) / 300000.0
	print("SIM step at 3000 units: %.2f ms" % ms); T.ok(ms < 5.0, "step under 5 ms")
```

  and, before changing any sim code, record `field_hash` = `state_hash()` of `field` seed 1 size 1 after 900 steps,
  as `test_field_hash_unchanged` asserting that exact value.
- [ ] **Step 2:** Run. Expected: `test_step_cost_at_3000_units` fails, the hash test passes.
- [ ] **Step 3:** Fix what the `PROFILE` line shows, largest first, re-running the profile after each change.
  Likely spots, in the order to check:
  - `think` large: `_nearest` loops over every occupied enemy cell for every thinking unit (units x cells). Replace
    it with a ring search outward from the unit's cell over a dense per-side array grid (index `cy * w + cx`),
    stopping once a ring's nearest edge, times `CAV_PREFERS_RANGED` for cavalry, is farther than the best found.
    Inside a cell keep `units` order and strict `<`, so ties break as before.
  - `grid` large: `_cells` and `_grid` are Dictionaries keyed by `Vector2i`, rebuilt every step. Use flat arrays
    with a head index per cell and a next index per unit (`PackedInt32Array`).
  - `orders` large: `Formations.assign` and `_group_counts` walk all units per side every 0.2 s; build the
    per-side lists once per step and pass them in.
  - Mark any O(n²) left in place with a `ponytail:` comment naming its ceiling.
- [ ] **Step 4:** Run all tests. Expected: `failed=0`, including `test_field_hash_unchanged` and the phase 0
  determinism tests. If a change cannot keep the hash, it is not a pure speed-up: undo it.
- [ ] **Step 5:** Commit: `perf: battle sim within 5 ms per step at 3000 units`.

---

### Task 3: Frame rate in the real game, ceiling and default (main session)

- [ ] **Step 1: OWNER STEP.** The owner runs, on the desktop, with nothing else heavy open:
  `cd ~/Desktop/SCRIPTS_coding/game_create && tools/perf_game.sh`
  About two minutes; three battles of about 1000, 2000 and 3000 units open one after another, vsync off, and close
  themselves. Mouse and keyboard stay untouched. He pastes the table it prints.
- [ ] **Step 2:** A size **passes** when `avg_fps >= 60` and `low1_fps >= 50`. Ceiling = the most units that
  passed, rounded down to 500. Default battle size = the largest `BATTLE_SIZES` value `s` with `1500 * s <= ceiling`
  (a big campaign battle is about 1500 units at size 1; the cap handles the rest).
- [ ] **Step 3:** Write `docs/decisions.md` section "Battle size (phase 1)": the three `PERF` lines, Task 1's
  `BATTLE`/`PROFILE` lines (and Task 2's after-numbers if it ran), the pass rule, the ceiling, the default. Set
  `GameData.MAX_BATTLE_UNITS` and `GameData.BATTLE_SIZE_DEFAULT` to match.
- [ ] **Step 4:** If 3000 did not pass, Task 4 runs next. If even 1000 fails, stop: fewer units or simpler looks is
  the owner's choice.
- [ ] **Step 5:** Commit: `docs: battle size measured, ceiling and default`.

---

### Task 4: Approach C and light distant units (conditional)

**Trigger:** Task 3 records that 3000 units do not pass. Approach C was measured in phase 0 (`docs/decisions.md`,
"Unit drawing"): one `MultiMesh` per unit type, side colour per instance; the spike was deleted, so it is rebuilt here.

**Files:**
- Modify: `view/unit_renderer.gd`, `view/team_colour.gdshader`, `tools/blender/units.py` (`--far`: writes
  `<key>_far.glb`, a box body and head in vertex colours, at most 60 triangles), `tools/perf_game.sh`
- Test: `tests/test_unit_renderer.gd`

**Interfaces:**
- Consumes: the `UnitRenderer` API of phase 0 (`setup`, `sync`, `play`, `set_selected`, `visible_count`, `ring_of`).
- Produces: the same API, drawn through one near and one far `MultiMesh` per unit key. `node_of(id)` is replaced by
  `func transform_of(id: int) -> Transform3D` and `func is_far(id: int) -> bool`. `const FAR_DISTANCE := 45.0`
  (metres from the camera; beyond it the far mesh). `var far_enabled := true` (dev argument `--far=off`).
  Instance colour white, side colour and hit flash in the instance custom data (phase 0 note: an unset instance
  colour reads 0 and turns every vertex colour black). Selection rings stay separate nodes.

- [ ] **Step 1:** Change the renderer tests to `transform_of` and add: a unit 80 m from the camera `is_far`, one at
  10 m is not; with `far_enabled = false` nothing is far; two sides' units of one key share one near `MultiMesh`.
- [ ] **Step 2:** Run. Expected: failures.
- [ ] **Step 3:** Implement; export the far models; `perf_game.sh` also runs every size with `--far=off`.
- [ ] **Step 4:** Run tests (`failed=0`). Render `xvfb-run ... godot --path . -s tests/render_units_shot.gd -- --out=build/shots/units_c.png`
  and a `field` battle shot; look: every kind visible, side colours right, far units readable as troops.
- [ ] **Step 5: OWNER STEP.** The owner runs `tools/perf_game.sh` again (about four minutes now). Update the
  decision record, ceiling and default as in Task 3; keep far units only if they made a measured difference.
- [ ] **Step 6:** Commit: `perf: units drawn per type with MultiMesh, light distant units`.

---

### Task 5: Orders addressed to a selection (sim)

**(owner, 2026-11-14)** The player orders a selection of specific troops, not only a class group. In the sim a
**band** is the set of units that were last ordered together; every unit except the hero and structures is in
exactly one band. At the start each class group is one band, so phase 0 behaviour is unchanged.

**Files:**
- Modify: `sim/sim_unit.gd`, `sim/sim_side.gd`, `sim/battle_sim.gd`, `sim/formations.gd`, `sim/side_ai.gd`,
  `game/battle.gd` and `ui/battle_hud.gd` (readers of the removed fields), `view/battle_view.gd` (markers),
  `tests/test_orders.gd`, `tests/test_battle_scene.gd`, `tests/test_battle_view.gd`, `tests/check_picking.gd`,
  `tests/render_battle_shot.gd`
- Test: `tests/test_selection_orders.gd`

**Interfaces:**
- Consumes: `Formations.rank_width` (Task 1).
- `SimUnit`: `var band := -1`. `SimSide`: removes `orders`, `anchors`, `facings`, `cav_flank`; adds
  `var bands := {}` (band id to `{order: int, anchor: Vector2, facing: Vector2, layout: String}`; `layout` is
  `"army"` when the band holds more than one class, else `"block"`), `var next_band := 0`,
  `var class_band := {}` (class to the band new units of that class join; recreated with `FOLLOW` if gone).
- `BattleSim` produces:
  - `func order_units(side: int, ids: Array[int], order: int, point := Vector2.ZERO) -> void` — ignores ids that are
    dead, of another side, the hero or a structure; no id left: no-op. If the remaining ids are exactly one existing
    band whose order already equals `order` and `order != HOLD`: no-op (the computer repeats CHARGE every second).
    Otherwise they become one new band. `HOLD`: `point` is clamped as in phase 0 and the facing points at the
    nearest enemy. Bands left with no living unit are removed.
  - `func give_order(side: int, group: String, order: int, point := Vector2.ZERO) -> void` = `order_units(side, group_ids(side, group), order, point)`
  - `func group_ids(side: int, group: String) -> Array[int]` — living members of class `group`, or of every class in
    `GameData.GROUPS` for `"all"`, in id order
  - `func halt_units(side: int, ids: Array[int]) -> void` — HOLD at the centre of the living ids, facing as their
    band did; `halt(side, group)` wraps it
  - `func order_of(side: int, group: String) -> int` — the order all living units of the group share; -1 if mixed or empty
  - `func anchor_of(side: int, group: String) -> Vector2` — the HOLD anchor of the band of the group's lowest living
    id; `Vector2.INF` if that band does not hold
  - `func band_ids(side: int, unit_id: int) -> Array[int]` — living units in that unit's band (empty for the hero)
  - `func hold_marks(side: int) -> Array[Dictionary]` — `{anchor, facing}` per holding band with living units, by band id
- `Formations.assign(sim, side)`: every unit whose band follows forms the one follow formation around the hero, laid
  out by class as in phase 0; each holding band forms at its anchor: `"army"` with the class offsets and flank split
  of phase 0's hold-all, `"block"` as one block of `rank_width(n)`.
- `BattleView`: `show_hold_marker`/`clear_hold_marker` become `func set_hold_marks(side: int, marks: Array[Dictionary]) -> void`
  (replaces that side's markers).
- Phase 0 tests are updated mechanically: `sides[i].orders[g]` becomes `order_of(i, g)`, `sides[i].anchors[g]`
  becomes `anchor_of(i, g)`. Every phase 0 assertion keeps its meaning.

- [ ] **Step 1: Write the failing tests** in `tests/test_selection_orders.gd` (helpers as in `tests/test_orders.gd`):

```gdscript
func test_order_units_moves_only_those():      # army_only: 12 spearmen at (40, 50)
	var s := army_only(); var ids := s.group_ids(0, "inf").slice(0, 6)
	s.order_units(0, ids, BattleSim.Order.HOLD, Vector2(40, 20)); run(s, 300)
	for u in s.alive(0):
		var home := Vector2(40, 20) if u.id in ids else Vector2(40, 50)
		T.ok(u.pos.distance_to(home) < 8.0, "unit %d" % u.id)
func test_group_order_reported_per_group():
	var s := mixed_army_vs_far_enemy(); s.give_order(0, "inf", BattleSim.Order.HOLD, Vector2(30, 50))
	T.eq(s.order_of(0, "inf"), BattleSim.Order.HOLD, "inf"); T.eq(s.order_of(0, "rng"), BattleSim.Order.FOLLOW, "rng")
func test_split_group_reports_mixed():
	var s := army_only(); s.order_units(0, s.group_ids(0, "inf").slice(0, 4), BattleSim.Order.CHARGE)
	T.eq(s.order_of(0, "inf"), -1, "mixed")
func test_band_is_what_was_ordered_together():
	var s := army_only(); var ids := s.group_ids(0, "inf").slice(0, 5)
	s.order_units(0, ids, BattleSim.Order.HOLD, Vector2(40, 30))
	T.eq(s.band_ids(0, ids[2]), ids, "one clicked, five back"); T.eq(s.band_ids(0, 11).size(), 7, "the rest")
func test_mixed_selection_holds_as_army():     # enemy to the east: infantry stands east of the archers
	var s := mixed_army_vs_far_enemy(); s.order_units(0, s.group_ids(0, "all"), BattleSim.Order.HOLD, Vector2(60, 50))
	run(s, 300); T.ok(avg_x(s, "inf") > avg_x(s, "rng"), "infantry in front")
func test_foreign_dead_and_hero_ids_ignored():
	var s := army_with_hero(); s.units[1].dead = true
	s.order_units(0, [0, 1, s.alive(1)[0].id], BattleSim.Order.HOLD, Vector2(20, 20))
	T.eq(s.hold_marks(0).size(), 0, "nothing ordered"); T.eq(s.order_of(0, "inf"), BattleSim.Order.FOLLOW, "untouched")
func test_repeated_same_order_keeps_bands():
	var s := mixed_army_vs_far_enemy(); run(s, 120)
	T.eq(s.sides[1].bands.size(), 1, "one band after four computer decisions")
func test_hold_marks_one_per_holding_band():
	var s := army_only(); var ids := s.group_ids(0, "inf")
	s.order_units(0, ids.slice(0, 6), BattleSim.Order.HOLD, Vector2(30, 30))
	s.order_units(0, ids.slice(6), BattleSim.Order.HOLD, Vector2(60, 70))
	T.eq(s.hold_marks(0).size(), 2, "two markers")
func test_order_to_empty_selection_is_harmless():
	var s := army_only(); s.order_units(0, [], BattleSim.Order.CHARGE); run(s, 30)
	T.eq(s.order_of(0, "inf"), BattleSim.Order.FOLLOW, "unchanged, no error")
```
- [ ] **Step 2:** Run. Expected: failures on the missing methods.
- [ ] **Step 3:** Implement; update the readers and the phase 0 tests as listed; `--import`.
- [ ] **Step 4:** Run all tests and `tools/selfcheck.sh`. Expected: `failed=0`, exit 0, determinism tests passing.
- [ ] **Step 5:** Commit: `feat: orders address a selection of units (bands)`.

---

### Task 6: Selecting troops with mouse and gamepad

**(owner, 2026-11-14)** Total War style: in command mode click, shift-click or drag a box, then order the selection;
the group keys stay. Total War's left click selects and right click moves, so **left click no longer gives Hold**:
right click (and F1) does.

| Action | Keyboard and mouse | Gamepad |
|---|---|---|
| Select the band under the pointer / crosshair | Left click | X (tap) |
| Add it to the selection | Shift + left click | Y |
| Select every own unit in a box | Left drag | Hold X and move the camera, release |
| Clear the selection | Left click on empty ground | B |
| Hold at the pointer / crosshair (selection) | Right click or F1 | R1 |
| Select a group (unchanged) | 1 to 4 | D-pad |

B clears the selection only while one exists and the battle is running; in the pause and result panels B still
leaves (phase 0 lock rules unchanged).

**Files:**
- Modify: `game/battle.gd`, `game/controls.gd` (`pick` X, `pick_add` Y, `clear_pick` B), `ui/battle_hud.gd`,
  `data/game_data.gd` (`GROUP_NAMES`), `tests/test_battle_scene.gd`, `docs/design.md` section 10.5 controls table
- Test: `tests/test_battle_scene.gd`

**Interfaces:**
- Consumes: `order_units`, `group_ids`, `band_ids`, `hold_marks` (Task 5).
- `GameData.GROUP_NAMES := {inf = "Infantry", rng = "Ranged", cav = "Cavalry", all = "All groups"}`; the HUD's
  `GROUP_NAMES` goes (one known hard-coded spot fixed). The order menu lists `GameData.GROUPS` plus `"all"`.
- `Battle` replaces `selected` with `var selection: Array[int]` and `var selected_group: String` (`""` after a
  pick). Produces `func pick_band(screen_pos: Vector2, radius_px: float) -> Array[int]` (own living non-hero unit
  whose screen point is nearest within `radius_px`, then its band; empty if none) and
  `func units_in_box(a: Vector2, b: Vector2) -> Array[int]` (own living non-hero units whose screen point,
  `camera.camera.unproject_position(Vector3(x, ground + 1.0, y))`, lies in the box). Every order goes to
  `selection` through `order_units`. Constants: `DRAG_PX := 6.0`, `PICK_PX := 18.0`, `PAD_PICK_PX := 60.0`,
  `PAD_BOX_HOLD := 0.3` (seconds X is held before it draws a box).
- `BattleHud`: `func show_box(rect: Rect2) -> void`, `func hide_box() -> void`; the order menu gets a line
  `Selected: <n> (<Name> <count>, ...)`; help text gains the table above.

- [ ] **Step 1: Write the failing tests** (needs the tree; `screen_of(b, u)` unprojects a unit; `drag(a, b)` and
  `right_click(p)`, `shift_click(p)` push mouse events like `click`; `first_of(b, cls)` is the lowest-id living unit
  of a class; `pad_hold(button, seconds)` holds a button across `_process` calls):

```gdscript
func test_click_selects_the_band_under_the_pointer():
	var b := start("skirmish"); var u: SimUnit = b.sim.alive(0)[1]
	click(screen_of(b, u)); T.eq(b.selection, b.sim.band_ids(0, u.id), "its band")
func test_shift_click_adds():
	var b := start("skirmish"); press(KEY_1); var a := first_of(b, "rng")
	shift_click(screen_of(b, a))
	T.eq(b.selection.size(), b.sim.group_count(0, "inf") + b.sim.band_ids(0, a.id).size(), "both")
func test_drag_box_selects_own_units_only():
	var b := start_field(0.25)       # helper: Presets.make("field", 1, 0.25), side 0 human
	drag(Vector2(2, 2), Vector2(1278, 798))
	T.ok(b.selection.size() > 0, "some"); for id in b.selection: T.eq(b.sim.units[id].side, 0, "own only")
	T.ok(not b.selection.has(b.sim.sides[0].hero.id), "never the hero")
func test_tiny_drag_is_a_click():
	var b := start("skirmish"); var u: SimUnit = b.sim.alive(0)[1]; var p := screen_of(b, u)
	drag(p, p + Vector2(3, 2)); T.eq(b.selection, b.sim.band_ids(0, u.id), "treated as a click")
func test_right_click_holds_the_selection_only():
	var b := start("skirmish"); press(KEY_1); right_click(Vector2(900, 250))
	T.eq(b.sim.order_of(0, "inf"), BattleSim.Order.HOLD, "infantry holds")
	T.eq(b.sim.order_of(0, "rng"), BattleSim.Order.FOLLOW, "ranged untouched")
	T.ok(b.sim.anchor_of(0, "inf").distance_to(b.camera.ground_point(Vector2(900, 250))) < 0.5, "at the click")
func test_orders_go_to_a_box_selection():
	# box around part of the infantry, F3: those charge, order_of(0, "inf") == -1
func test_click_on_empty_ground_clears():
	# select with 1, click a corner far from any unit: selection empty; F3 then changes nothing
func test_pad_x_selects_at_the_crosshair():
	# camera.focus onto an archer; pad(JOY_BUTTON_X): selection == band_ids of that archer
func test_pad_y_adds_and_b_clears():
func test_pad_hold_x_draws_a_box():
	# press X, 0.4 s, pan the camera 20 m, release: selection non-empty, own units only, hud box hidden again
func test_group_names_come_from_data():
	var b := start("skirmish"); T.ok(b.hud.menu_text().contains(GameData.GROUP_NAMES.cav), "from data")
```

  Rewrite phase 0's `test_click_holds_at_ground_point` as the right-click test above.
- [ ] **Step 2:** Run. Expected: failures.
- [ ] **Step 3:** Implement. Selection rings show `selection`; hold markers come from `hold_marks`.
- [ ] **Step 4:** Run tests (`failed=0`) and `tools/selfcheck.sh` (exit 0).
- [ ] **Step 5:** `--shot` gains a picture mid-drag (`_drag.png`): run it under `xvfb-run` and look: box drawn,
  rings on the boxed units only, `Selected:` line readable at 1280x800. Run `tests/check_picking.gd` as its header says.
- [ ] **Step 6:** Commit: `feat: Total War style troop selection with mouse and gamepad`.

---

### Task 7: Blocked ground and path finding

**Files:**
- Create: `sim/nav_grid.gd`
- Modify: `sim/battle_setup.gd` (`blocks`), `sim/battle_sim.gd` (movement, spawn, push)
- Test: `tests/test_nav.gd`

**Interfaces:**
- Produces in `BattleSetup`: `var blocks: Array[Dictionary] = []`, each `{rect: Rect2, piece: String}` (ground
  nobody enters; `piece` names a kit model for the view).
- Produces `class_name NavGrid extends RefCounted`:
  - `const CELL := 2.0`, `const PATH_CELL := 8.0` (paths are shared by units in the same 8 m cell going to the same
    8 m cell), `const PATHS_PER_STEP := 24`
  - `func _init(arena: Rect2) -> void`; `func set_blocked(rect: Rect2, on: bool) -> void` (clears the path cache)
  - `func is_blocked(p: Vector2) -> bool`; `func line_clear(a: Vector2, b: Vector2) -> bool` (samples every `CELL / 2`)
  - `func nearest_free(p: Vector2) -> Vector2` (centre of the nearest free cell, searched in rings)
  - `func waypoint(from: Vector2, to: Vector2) -> Vector2` — `to` if the line is clear; else the farthest of the next
    four points of the cached path that `from` can see; `Vector2.INF` if no path exists; `to` when this step's
    budget of new paths is spent (the unit slides along the wall and asks again next think)
  - `func begin_step() -> void` (resets the budget), `func paths_made() -> int` (this step)
  - Built on `AStarGrid2D` (`DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES`), region = arena in cells.
- Produces in `BattleSim`: `var nav: NavGrid` — null when `setup.blocks` is empty, so field battles cost nothing
  extra and keep their results. With a nav: a unit steers to `nav.waypoint(pos, destination)`; a move that would end
  in a blocked cell tries x only, then y only, else stays; crowd push obeys the same rule; `spawn` uses `nearest_free`.

- [ ] **Step 1: Write the failing tests** in `tests/test_nav.gd`:

```gdscript
func test_cells_and_lines():
	var n := NavGrid.new(Rect2(0, 0, 160, 100)); n.set_blocked(Rect2(50, 30, 4, 40), true)
	T.ok(n.is_blocked(Vector2(52, 50)), "in"); T.ok(not n.is_blocked(Vector2(45, 50)), "out")
	T.ok(not n.line_clear(Vector2(40, 50), Vector2(64, 50)), "through"); T.ok(n.line_clear(Vector2(40, 20), Vector2(64, 20)), "past")
func test_waypoint_goes_round():
	var w := n.waypoint(Vector2(40, 50), Vector2(64, 50))   # same wall
	T.ok(w != Vector2(64, 50) and n.line_clear(Vector2(40, 50), w), "a visible corner")
func test_enclosed_goal_is_unreachable():   # goal inside a closed box of four rects: waypoint == Vector2.INF
func test_unit_walks_round_a_wall():         # one recruit at (30, 50), HOLD at (70, 50), wall as above, 20 s
	# every step: not nav.is_blocked(u.pos); at the end within 2 m of (70, 50)
func test_spawn_in_a_wall_is_moved_out():    # side "at" inside a block: every unit outside every block
func test_push_never_into_a_wall():          # 60 spearmen holding against the wall for 10 s: never inside
func test_field_battle_has_no_nav():         # Presets "field": sim.nav == null
func test_path_budget():                     # 500 units behind a wall, one step: nav.paths_made() <= 24
```

- [ ] **Step 2:** Run. Expected: failure, `NavGrid` not found.
- [ ] **Step 3:** Implement; `--import`.
- [ ] **Step 4:** Run all tests (`failed=0`, Task 2's field hash unchanged if it exists) and `tools/selfcheck.sh`.
- [ ] **Step 5:** Commit: `feat: blocked ground and path finding on a grid`.

---

### Task 8: Siege rules: gate, keep, siege sides, presets

Design 10.3, first version: the wall blocks, the gate has strength and breaks, the city falls when the attackers
hold the keep or the defenders are all dead. Attackers go for the gate, then the keep; defenders hold the gate. No
towers, no troops on walls, no shooting rule for walls (arrows fly over them) in this phase.

**Files:**
- Create: `data/city_layouts.gd`
- Modify: `data/game_data.gd`, `sim/sim_unit.gd`, `sim/battle_setup.gd`, `sim/battle_sim.gd`, `sim/combat.gd`,
  `sim/side_ai.gd`, `view/unit_renderer.gd` (skip structures), `ui/battle_hud.gd` (siege line, help text),
  `game/presets.gd`, `game/quick_battle.gd` (descriptions), `tools/selfcheck.sh`
- Test: `tests/test_siege.gd`

**Interfaces:**
- `GameData.UNITS.gate = {name = "Gate", faction = "", cls = "structure", hp = 3000.0, dmg = 0.0, reach = 0.0,
  attack_time = 1.0, speed = 0.0, radius = 3.0, structure = true, ranged_in = 0.1}`; `GameData.KEEP_TAKE_TIME := 10.0`.
  `SimUnit`: `var structure := false` (from data). Structures never move, think or join bands, and are left out of
  `alive`, `group_ids`, `_sides_in_play`, `result()` and the renderer. `Combat.hit_multiplier` applies the target's
  `ranged_in` for structures as for terrain.
- `CityLayouts.TOWN` (metres, relative to the city centre; the gate faces west, -x):
  `walls`: `Rect2(-40, -32, 80, 2)`, `Rect2(-40, 30, 80, 2)`, `Rect2(38, -32, 2, 64)`, `Rect2(-40, -32, 2, 29)`,
  `Rect2(-40, 3, 2, 29)`; `gate`: `Rect2(-40, -3, 2, 6)`; `keep`: `{rect = Rect2(14, -8, 16, 16), zone = Vector2(8, 0), r = 6.0}`;
  `buildings`: `{piece = "barracks", rect = Rect2(-20, -26, 14, 8)}`, `{piece = "market", rect = Rect2(-20, 16, 12, 8)}`,
  houses `Rect2(0, -24, 6, 5)`, `Rect2(0, 18, 6, 5)`, `Rect2(20, -26, 6, 5)`, `Rect2(20, 20, 6, 5)`;
  `min_arena := Vector2(260, 160)`; `defend_at := Vector2(-10, 0)`; `attack_at := Vector2(-95, 0)`.
- `BattleSetup` produces: `var kind := "field"`, `var gate := {}` (`{rect, hp}`), `var keep := {}` (`{pos, r}`),
  `var defender := -1`, and `func add_city(layout: Dictionary, defender: int, wall_level: int, gate_hp: float) -> void`
  — sets `kind = "siege"`, grows the arena to at least `layout.min_arena`, puts the city centre at
  `(arena.end.x - 60, arena centre y)`, adds the buildings and the keep to `blocks` always, and walls and gate only
  when `wall_level >= 1`; moves the defender's and the other sides' `at`; drops terrain features within 10 m of the walls.
- `BattleSim` produces: `var gate: SimUnit` (null without one; its cells are blocked until it dies, then unblocked
  and an event `{kind = "gate_break"}`), `var keep_hold := 0.0`, `var keep_taken_by := -1`. Each step: if units of
  exactly one non-defender side stand within the keep zone and no defender does, `keep_hold += STEP`, else 0; at
  `KEEP_TAKE_TIME` that side takes the keep. `over()` and `winner()` count it. Targeting: a unit whose target has no
  path (`waypoint` is `INF`) targets the nearest enemy structure instead.
- `SideAI.think` in a siege: defender infantry holds 8 m inside the gate, ranged 16 m inside, cavalry at the keep
  zone, all facing the gate; once an attacker is inside the walls, every defender group charges. Attacker: ranged and
  cavalry charge; infantry charges until the gate is broken, then holds at the keep zone (walking there through the gate).
- `Presets`: `"siege"` — humans (human, hero) `{spearman = 150, recruit = 100, archer = 100, rider = 50}` assault a
  dead town (wall level 1, gate 3000) held by `{swarm = 300, shooter = 40, charger = 20}`; `"defence"` — the same town
  held by humans (human, hero) `{spearman = 100, recruit = 60, archer = 80}` against `{swarm = 600, charger = 60, shooter = 40}`.
- HUD status line in a siege: `Gate 2400/3000` (or `Gate broken`) and `Keep: <side> taking it 4/10 s` while the clock runs.
  Help text: the four siege rules above in one short block.

- [ ] **Step 1: Write the failing tests** in `tests/test_siege.gd`:

```gdscript
func test_gate_blocks_until_broken():
	var s := siege_sim(); T.ok(s.nav.is_blocked(s.gate.pos), "closed")
	s.gate.hp = 1.0; run_until(s, func(): return s.gate.dead, 900)
	T.ok(not s.nav.is_blocked(s.gate.pos), "open"); T.ok(saw_event(s, "gate_break"), "event")
func test_attackers_go_for_the_gate():        # siege, every side ai, 30 s
	T.ok(s.gate.hp < s.gate.max_hp, "battered"); T.eq(attackers_inside_walls(s), 0, "nobody through the wall")
func test_arrows_barely_hurt_the_gate():
	T.near(Combat.damage(SimUnit.from_data("archer", 0, Vector2.ZERO, 0), gate_unit()), 13.0 * 0.1, 0.001, "x0.1")
func test_city_falls_when_the_keep_is_held(): # 6 attackers placed in the zone, no defender near, 10.1 s
	T.ok(s.over(), "over"); T.eq(s.winner(), 0, "attacker took it")
func test_keep_clock_resets():                # attackers in the zone 5 s, then all dead: keep_hold == 0.0
func test_structures_do_not_count():          # every defender dead, gate standing: over, attacker wins,
	T.ok(not r.survivors[1].has("gate"), "no gate in the result")
func test_defenders_hold_the_gate():          # siege preset all ai, 5 s: defender infantry centre within 15 m of the inner gate point
func test_open_city_has_no_walls():           # add_city with wall_level 0: no gate, blocks are the 6 buildings and the keep only
func test_siege_presets_end():                # Presets.play("siege", 1).result.winner >= 0, same for "defence"
func test_step_cost_siege_2000():             # siege at size 4 (about 2000), steps 300-600 average under 6 ms
```

- [ ] **Step 2:** Run. Expected: failures.
- [ ] **Step 3:** Implement; `--import`.
- [ ] **Step 4:** Run all tests (`failed=0`). Add `siege` and `defence` to the selfcheck's scripted battles; run it.
  Expected: exit 0, both end with a winner.
- [ ] **Step 5:** Commit: `feat: simplest siege, gate breaks and the keep decides`.

---

### Task 9: City kit and the city on the battlefield

**Files:**
- Create: `tools/blender/city.py`, `assets/models/city/*.glb`, `view/city_view.gd`
- Modify: `view/battle_view.gd`, `tests/render_battle_shot.gd`, `tools/view_model.sh` (accept `city/<piece>`)
- Test: `tests/test_city_view.gd`

**Interfaces:**
- `blender -b -P tools/blender/city.py` writes `assets/models/city/<piece>.glb` for `wall` (4 m long, 2 m thick,
  6 m high, crenellated; tiled along a wall rect), `gate` (6 x 2 x 7 m, two timber doors), `gate_broken` (doors
  smashed and hanging), `keep` (16 x 16 m, 14 m high, one faction banner area), `house` (6 x 5 m), `barracks`
  (14 x 8 m), `market` (12 x 8 m, stalls). Low-poly, vertex colours, palette from design section 5 (stone grey,
  dark timber, mud, rust). Model front faces -x (the gate side).
- Produces `class_name CityView extends Node3D`: `func setup(blocks: Array[Dictionary], gate: Dictionary) -> void`
  (one node per building block, `ceili(length / 4)` wall pieces per wall rect, the gate at its rect),
  `func break_gate() -> void`, `func piece_count(piece: String) -> int`. `BattleView.setup` adds it when
  `sim.nav != null`; `BattleView.sync` calls `break_gate` on a `gate_break` event.
- Movement by code: on `break_gate` the doors swap to `gate_broken` with a short drop (0.3 s, 0.4 m) and a dust puff.

- [ ] **Step 1:** Write `tests/test_city_view.gd`: setup from the `siege` preset gives `piece_count("wall")` equal to the
  sum of `ceili(length / 4)` over the five wall rects, one `keep`, one `gate` visible; after a `gate_break` event
  synced through `BattleView`, `gate` hidden and `gate_broken` visible; every `assets/models/city/<piece>.glb` loads.
- [ ] **Step 2:** Run. Expected: failure.
- [ ] **Step 3:** Write the Blender script, build the pieces, write `CityView`.
- [ ] **Step 4:** Run tests (`failed=0`). Render `render_battle_shot.gd -- --preset=siege --seconds=1` and
  `--seconds=60` under `xvfb-run` and look: walls, gate, keep and houses read clearly from above at 1280x800;
  attackers at the gate, nobody standing inside a wall or building.
- [ ] **Step 5:** Commit: `feat: city kit and the town on the battlefield`.

---

### Task 10: Names and screen look (main session, OWNER STEP)

Ask together with Task 3's measurement. Until answered, placeholders stand in data: title `"Warband Survivors"`,
factions `"The Humans"` / `"The Dead"`, cities `"Harrowgate"`, `"Saint Orrin's Ruin"`, `"Vellmoor"`,
`"Duskhallow"`. All names are our own; none come from Warhammer.

- [ ] **Step 1: OWNER STEP: names.** The owner picks (or writes his own):
  - Game: **A** Ashen Banners, **B** The Last Keep, **C** Mudcrown, **D** keep Warband Survivors.
  - Humans: **A** The Free Marches, **B** The Ashmark, **C** The Lantern Holds.
  - Dead: **A** The Hollow Host, **B** The Unburied, **C** The Pale Tide.
- [ ] **Step 2: OWNER STEP: map screen.** One of:

```
A. Flat map, bar below (cheapest)          B. Map with a side panel (Total War)
+--------------------------------------+   +---------------------------+----------+
| Turn 7   Gold 420 (+130)    Start: menu|  | Turn 7  Gold 420 (+130)   | VELLMOOR |
|   [Harrowgate]--o--o--[Ruin]--o--o--[V]|  |  [Harrow]--o--[Ruin]--o--[V]|Dead city |
|      330 ^          \        ! ~600   |  |    ^          \      !    |Garrison  |
|                      o--o--[Dusk]     |  |               o--[Dusk]   | about 700|
|--------------------------------------|  |                           | Y: city  |
| Captain's army 230, 2 moves  A select |  |                           | X: end   |
| X end turn   Y city                   |  +---------------------------+----------+
+--------------------------------------+

C. 3D table map: the same flat map as low-poly ground with small city models from the kit, the battle camera
   (tilt, zoom, turn), bar below as in A. About one session more than A or B.
```

- [ ] **Step 3: OWNER STEP: city screen.** One of:

```
A. Two lists                               B. Town plan (fixed layout made visible)
+------------------+-------------------+   +--------------------------------------+
| HARROWGATE  town | RECRUIT (10 each) |   |  ##########################          |
| Keep       2  ^  | Recruit  200 g  A |   |  #  [Barracks 1]  [house] #          |
| Barracks   1  ^  | Hunter   250 g  A |   |  =gate        [KEEP 2]     #          |
| Market     0  ^  | GARRISON   ARMY   |   |  #  [Market 0]    [house] #          |
| Wall+gate  1  ^  | Recruit 60 <> 120 |   |  ##########################          |
| Building: -      | Hunter  40 <>  80 |   |  Market 0 -> 1: 100 g, 2 turns   A   |
+------------------+-------------------+   +--------------------------------------+
                                            D-pad moves between places; recruit and
                                            garrison in a panel opened with X.
C. The 3D town from the battle kit with an orbit camera and panel B's actions. Pulls phase 4 work
   forward, about one session more.
```

- [ ] **Step 4:** Write the picks into `GameData.TITLE`, `GameData.FACTIONS[*].name`, `CampaignData.MAP` city
  names (Task 11 creates them), and a section "Screens (phase 1)" in `docs/decisions.md`. Commit:
  `docs: owner's names and screen choices`.

---

### Task 11: Campaign data, state, save and load

**Files:**
- Create: `data/campaign_data.gd`, `campaign/campaign_state.gd`, `campaign/save_game.gd`
- Modify: `data/game_data.gd`
- Test: `tests/test_campaign_state.gd`

**Interfaces:**
- `GameData.TITLE := "Warband Survivors"`; `GameData.FACTIONS := {humans = {name = "The Humans", colour = Color("#3f5f9e"),
  hero = "hero", recruits = [["recruit", "hunter"], ["squire"]]}, dead = {name = "The Dead", colour = Color("#a63a34"),
  hero = "", recruits = [["swarm", "shooter"], ["charger"]]}}` (`recruits[i]`: unlocked at barracks level `i + 1`).
  Dead costs: `swarm.cost = 8`, `shooter.cost = 20`, `charger.cost = 30`.
- `CampaignData` (all **(proposal)** numbers, tuned by playing):
  - `const SAVE_VERSION := 1`; `const RECRUIT_BATCH := 10`; `const CITY_INCOME := 50`; `const ARMY_MOVES := 2`
    (road steps per turn); `const HERO_OUT_TURNS := 3`; `const LOOT_SHARE := 0.25`; `const AUTO_RESOLVE_ODDS := 3.0`;
    `const AUTO_JITTER := 0.2`; `const PROMOTE_BARRACKS := 2`
  - `const BUILDINGS := {keep = {name = "Keep", levels = [{cost = 0, turns = 0}, {cost = 300, turns = 3},
    {cost = 600, turns = 4}]}, barracks = {name = "Barracks", levels = [{cost = 150, turns = 2}, {cost = 300, turns = 3}]},
    market = {name = "Market", income = [0, 40, 80], levels = [{cost = 100, turns = 2}, {cost = 250, turns = 3}]},
    wall = {name = "Wall and gate", gate_hp = [0, 3000, 6000], levels = [{cost = 200, turns = 3}, {cost = 400, turns = 4}]}}`
    — `levels[n - 1]` is the price of reaching level `n`, so `levels.size()` is the highest level; no building other
    than the keep may stand above the keep's level
  - `const MAP := {nodes = [...], roads = [...]}`, nodes as `{pos: Vector2 (map units, 1000 x 600), city: String}`
    (`""` for a road stop): 0 Harrowgate (150, 420), 1 Saint Orrin's Ruin (480, 300), 2 Vellmoor (860, 140),
    3 Duskhallow (840, 470), road stops 4 (280, 380), 5 (370, 320), 6 (600, 230), 7 (730, 170), 8 (610, 400),
    9 (720, 460), 10 (330, 520), 11 (560, 540), 12 (900, 300); roads `[0,4],[4,5],[5,1],[1,6],[6,7],[7,2],[1,8],[8,9],
    [9,3],[0,10],[10,11],[11,9],[2,12],[12,3]`
  - `const START := {factions = [{key = "humans", controller = "human", gold = 400, home = 0},
    {key = "dead", controller = "ai", gold = 300, home = 2}], cities = [{node = 0, owner = 0, size = "town",
    buildings = {keep = 1, barracks = 1, market = 1, wall = 1}, garrison = {recruit = 60, hunter = 40}},
    {node = 1, owner = -1, size = "town", buildings = {keep = 1, barracks = 0, market = 0, wall = 0}, garrison = {}},
    {node = 2, owner = 1, size = "town", buildings = {keep = 2, barracks = 2, market = 1, wall = 1},
    garrison = {swarm = 600, shooter = 60, charger = 40}}, {node = 3, the same as node 2}], armies = [{faction = 0, hero = "hero", node = 0, units = {spearman = 60, recruit = 60,
    archer = 40, hunter = 40, squire = 30}}]}` (a battle is about 1000 units at size 1)
  - `const AI := {first_attack_turn = 5, attack_every = 4, keep_home = 0.4}`
- Produces `class_name CampaignState extends RefCounted`: `var turn := 1`, `var seed := 0`, `var rng_state := 0`,
  `var current := 0` (faction whose turn it is), `var factions: Array[Dictionary]` (`{key, controller, gold, home,
  alive}`), `var cities: Array[Dictionary]` (`{node, owner, size, buildings, building ({key, turns_left} or {}),
  garrison}`), `var armies: Array[Dictionary]` (`{id, faction, hero, hero_back, units, node, moves_left, target}`),
  `var next_army_id := 0`, `var pending_battle := {}`; `static func create(seed: int) -> CampaignState` (from
  `START`); `func to_dict() -> Dictionary`; `static func from_dict(d: Dictionary) -> CampaignState`;
  `func city_at(node: int) -> int` (-1 if none); `func armies_at(node: int) -> Array[int]`.
- Produces `class_name SaveGame`: `const DIR := "user://saves"`;
  `static func save(state: CampaignState, slot: String, dir := DIR) -> Error` (`FileAccess.store_var` of
  `{version, saved_at, turn, state}`); `static func load_slot(slot: String, dir := DIR) -> Dictionary`
  (`{state: CampaignState or null, error: String}`, read with `get_var(false)`; `error` is `""`, `"missing"`,
  `"damaged"` or `"old_version"`); `static func message(error: String) -> String` (the player-facing text, for
  `"old_version"` exactly: "This save is from an older version of the game and cannot be loaded. Start a new
  campaign."); `static func slots(dir := DIR) -> Array[Dictionary]` (`{slot, turn, saved_at}`, newest first).
  Slots: `"auto"` and `"slot1"` to `"slot3"`.

- [ ] **Step 1: Write the failing tests** in `tests/test_campaign_state.gd` (saves go to `user://test_saves`, emptied first):

```gdscript
func test_new_campaign_matches_data():
	var s := CampaignState.create(1)
	T.eq(s.cities.size(), 4, "four cities"); T.eq(s.cities.map(func(c): return c.owner), [0, -1, 1, 1], "owners")
	T.eq(s.factions[0].controller, "human", "humans played"); T.eq(s.armies[0].hero, "hero", "Captain's army")
func test_round_trip():
	var s := CampaignState.create(1); s.turn = 7; s.cities[0].building = {key = "market", turns_left = 2}
	SaveGame.save(s, "slot1", DIR); var back: CampaignState = SaveGame.load_slot("slot1", DIR).state
	T.eq(back.to_dict(), s.to_dict(), "identical")
func test_types_survive():
	T.eq(typeof(back.cities[0].node), TYPE_INT, "int stays int"); T.eq(typeof(back.factions[0].gold), TYPE_INT, "gold")
func test_old_version_refused():   # file with version 0: state null, error "old_version"
func test_damaged_file_refused():  # file of 40 random bytes: state null, error "damaged", no script error
func test_missing_slot():          # error "missing"
func test_slots_newest_first():
func test_message_for_old_version():
	T.eq(SaveGame.message("old_version"), "This save is from an older version of the game and cannot be loaded. Start a new campaign.", "copy")
func test_names_live_in_data():    # every FACTIONS entry has name and colour; every MAP city node has a name
```

- [ ] **Step 2:** Run. Expected: failure, `CampaignState` not found.
- [ ] **Step 3:** Implement; parse-check the data files; `--import`.
- [ ] **Step 4:** Run tests (`failed=0`) and `tools/selfcheck.sh` (it parse-checks `campaign/` too).
- [ ] **Step 5:** Commit: `feat: campaign state, data and versioned saves`.

---

### Task 12: Turn loop, map movement, city actions

**Files:**
- Create: `campaign/campaign.gd`
- Test: `tests/test_campaign_turns.gd`

**Interfaces:**
- Consumes: `CampaignState`, `CampaignData`, `GameData.FACTIONS` (Task 11).
- Produces `class_name Campaign extends RefCounted`, `var state: CampaignState`, `var rng: RandomNumberGenerator`
  (state kept in `state.rng_state`), `static func create(seed: int) -> Campaign`, `static func from_state(s: CampaignState) -> Campaign`:
  - City: `func can_build(city: int, key: String) -> String` ("" when allowed, else the reason shown in the UI:
    `"Already building"`, `"Needs keep level N"`, `"Highest level"`, `"Not enough gold"`);
    `func start_build(city: int, key: String) -> bool` (pays at once; done after `turns` turn ends);
    `func can_recruit(city: int, key: String) -> String`, `func recruit(city: int, key: String) -> bool` (one batch of
    `RECRUIT_BATCH` straight into the garrison, `cost x batch` gold; needs `key` in the owner faction's `recruits` up
    to the barracks level); `func promote(city: int, key: String, count: int) -> int` (garrison troops of `key` to
    `UNITS[key].next`, `up` gold each, barracks level `PROMOTE_BARRACKS`; returns how many);
    `func transfer(army: int, key: String, count: int, to_army: bool) -> int` (only while the army stands in a city of
    its own faction; returns how many moved)
  - Map: `func path(from_node: int, to_node: int) -> Array[int]` (fewest road steps, ties by lower node index);
    `func move_army(army: int, to_node: int) -> Dictionary` — walks up to `moves_left` steps along `path`; stops on a
    node with a hostile army (field battle) or before a hostile city (siege); entering an empty unowned city takes it.
    Returns `{}` or the battle `{kind ("field"|"siege"), node, city (-1 for field), attacker (army id),
    defender_faction, defender_armies (ids)}`, which is also put in `state.pending_battle`.
  - Turn: `func end_turn() -> void` (the current faction is done); `func advance() -> Dictionary` runs until a person
    is needed and returns `{kind = "battle", battle}`, `{kind = "turn", faction}` or `{kind = "over", winner}`:
    pending battle first; then the win/lose check; past the last faction a new round (`turn += 1`, income
    `CITY_INCOME` per city plus market income, build countdowns, heroes back, moves reset); a dead faction is
    skipped; a `"human"` faction returns `"turn"`; an `"ai"` faction calls `CampaignAI.take_turn` (Task 14; until then
    a stub that does nothing) and the loop goes on.
  - Win: every other faction has no city; lose: a human faction's home city is owned by someone else. A faction with
    no city is `alive = false` and its armies are removed.

- [ ] **Step 1: Write the failing tests** in `tests/test_campaign_turns.gd` (`fresh()` = `Campaign.create(1)`;
  `next_turn(c)` = `c.end_turn(); c.advance()`):

```gdscript
func test_build_takes_turns_and_gold():
	var c := fresh(); T.ok(c.start_build(0, "market"), "started"); T.eq(c.state.factions[0].gold, 150, "400 - 250")
	for i in 3: next_turn(c)
	T.eq(c.state.cities[0].buildings.market, 2, "done after 3 turns")
func test_one_build_at_a_time():   T.eq(c.can_build(0, "keep"), "Already building", ...) after a start
func test_building_capped_by_keep(): T.eq(fresh().can_build(0, "barracks"), "Needs keep level 2", "keep 1")
func test_recruit_batch():
	var c := fresh(); T.ok(c.recruit(0, "recruit"), "ok")
	T.eq(c.state.cities[0].garrison.recruit, 70, "+10"); T.eq(c.state.factions[0].gold, 200, "400 - 200")
func test_recruit_needs_barracks_level(): T.ok(c.can_recruit(0, "squire") != "", "squire needs barracks 2")
func test_recruit_without_gold_changes_nothing():
func test_promote():                # barracks 2 set directly: 10 recruits -> 10 spearmen, 300 gold
func test_transfer_only_in_own_city(): # 20 recruits army -> garrison at node 0: 20; army moved off: 0
func test_path_and_move():
	var c := fresh(); T.eq(c.path(0, 1), [0, 4, 5, 1], "road")
	c.move_army(0, 1); T.eq(c.state.armies[0].node, 5, "two steps a turn"); T.eq(c.state.armies[0].moves_left, 0, "spent")
func test_take_the_empty_ruin():    # army reaches node 1 next turn: city 1 owner 0, no battle
func test_income():                 # one turn: gold + 50 + 40 (one city, market 1)
func test_enemy_city_starts_a_siege(): # army at node 9, move to 3: {kind = "siege", city = 3}, army still at 9
func test_enemy_army_starts_a_field_battle(): # dead army at node 4, move 0 -> 1: stops at 4, kind "field"
func test_lose_when_home_falls():   # city 0 owner = 1: advance() == {kind = "over", winner = 1}
func test_win_when_no_enemy_city(): # cities 2 and 3 owner = 0: over, winner 0
func test_two_human_factions_each_get_a_turn(): # dead set to "human": advance() returns turn 0, then turn 1
```

- [ ] **Step 2:** Run. Expected: failure, `Campaign` not found.
- [ ] **Step 3:** Implement; `--import`.
- [ ] **Step 4:** Run tests (`failed=0`) and `tools/selfcheck.sh`.
- [ ] **Step 5:** Commit: `feat: campaign turn loop, roads and city actions`.

---

### Task 13: Battle hand-over and calculated battles

The three kinds of battle go through one hand-over: the campaign turns its pending battle into a `BattleSetup`, the
battle gives back a `BattleResult`, the campaign applies it. Battle size is a pure scale: the campaign's counts are
the real troops; a battle shows `count x size` of them and maps the result back.

**Files:**
- Create: `campaign/auto_resolve.gd`
- Modify: `campaign/campaign.gd`, `game/battle.gd` (side colour from `GameData.FACTIONS`, by index only when two
  sides share a faction)
- Test: `tests/test_handover.gd`

**Interfaces:**
- Consumes: `BattleSetup.scale_units`, `arena_for`, `add_city`, `CityLayouts.TOWN`, `GameData.MAX_BATTLE_UNITS`
  (Tasks 1, 3, 8); `Campaign.state.pending_battle` (Task 12).
- Produces in `Campaign`:
  - `func battle_setup(size: float) -> BattleSetup` — from `pending_battle`: side 0 the attacker (army units, its
    hero unless out), side 1 the defender (field: its armies on that node; siege: the city's garrison plus its armies
    there, the hero of a defending army); `faction` keys and controllers from the factions; seed from the campaign
    rng; field: `arena_for`, sides at 0.3 and 0.7 of the width, 12 terrain features; siege: `add_city(TOWN, 1,
    wall level, gate_hp[wall level])`; then `scale_units(size, GameData.MAX_BATTLE_UNITS)`.
  - `func apply_result(setup: BattleSetup, r: BattleResult) -> Dictionary` — per side and key, survivors back as
    `clampi(roundi(r.survivors[i][key] / setup.size), 0, went_in)`; a defender's survivors split between garrison and
    armies in proportion to what each brought (garrison takes the remainder); an army with nobody left is removed;
    a dead hero (in `r.losses`) is out: `hero = ""`, `hero_back = turn + HERO_OUT_TURNS` (he rejoins his army, or a new
    empty army at his home city if it is gone); siege won by the attacker: city owner changes, garrison emptied,
    defending armies removed, the attacker's army moves onto the city node; winner gets `LOOT_SHARE` of the gold value
    (`cost`) of the loser's losses; clears `pending_battle`. Returns a summary `{winner_faction, lost: [{key: n}, {key: n}],
    city_taken: bool}` for the result panel.
  - `func odds() -> float` — the person's side strength over the other's (`AutoResolve.strength`); the UI offers
    auto-resolve when this is at least `AUTO_RESOLVE_ODDS`.
  - `func auto_resolve() -> Dictionary` = `apply_result` of `AutoResolve.resolve` on the pending battle at size 1.
  - Battles where no side's faction is `"human"` are resolved this way at once inside `move_army`, never pending.
- Produces `class_name AutoResolve`: `static func strength(units: Dictionary, hero: String) -> float` (sum of
  `count x hp x dmg / attack_time` from `GameData.UNITS`); `static func resolve(setup: BattleSetup, rng: RandomNumberGenerator) -> BattleResult`
  — each side's strength times `1 + rng.randf_range(-AUTO_JITTER, AUTO_JITTER)`; the stronger wins; the loser loses
  everything; the winner loses `0.5 x weaker / stronger` of each key, rounded down; a siege defender's gate adds
  `gate hp x 2` to its strength.

- [ ] **Step 1: Write the failing tests** in `tests/test_handover.gd`:

```gdscript
func test_field_setup_has_both_armies():
	var c := with_field_battle(); var st := c.battle_setup(1.0)
	T.eq(st.kind, "field", "kind"); T.eq(st.sides[0].units, c.state.armies[0].units, "attacker as is")
	T.eq(st.sides[0].hero, "hero", "Captain"); T.eq(st.sides[1].faction, "dead", "faction key")
func test_siege_pools_garrison_and_army():  # defender units = garrison + army in the city; gate.hp == 3000
func test_open_city_without_wall():         # wall 0: st.gate empty, st.blocks only buildings and keep
func test_size_scales_and_maps_back():      # size 0.5: counts halved; a result with every unit alive leaves the campaign counts unchanged
func test_survivors_never_exceed_what_went_in(): # survivors reported above went_in x size: clamped to went_in
func test_cap_lowers_the_size():            # armies of 5000 at size 3: st.total_units() <= MAX_BATTLE_UNITS, mapping back still exact for all-alive
func test_loser_army_removed():
func test_assault_win_takes_the_city():     # owner 0, garrison {}, army on the city node, gold + loot
func test_hero_death_puts_him_out():
	# losses[0] has "hero": army.hero == "", hero_back == turn + 3; three turns later hero == "hero"
func test_auto_resolve_stronger_wins_mostly(): # 200 spearmen vs 100 swarm, seeds 1-100: side 0 wins at least 95
func test_auto_resolve_is_deterministic():
func test_auto_resolve_losses_bounded():    # winner keeps at least half of every key, loser keeps nothing
func test_real_battle_round_trip():
	# pending siege -> battle_setup(0.25) -> BattleSim headless, every side "ai", to the end -> apply_result:
	# total troops after <= before, no negative counts, pending_battle empty
func test_ai_vs_ai_is_resolved_at_once():   # both factions "ai": move_army into the other returns {} and pending stays empty
```

- [ ] **Step 2:** Run. Expected: failures.
- [ ] **Step 3:** Implement; `--import`.
- [ ] **Step 4:** Run tests (`failed=0`) and `tools/selfcheck.sh`.
- [ ] **Step 5:** Commit: `feat: battle hand-over and calculated battles`.

---

### Task 14: The Dead's turn and the scripted campaign

**Files:**
- Create: `campaign/campaign_ai.gd`, `tests/scripted_campaign.gd`
- Modify: `campaign/campaign.gd` (stub removed), `tools/selfcheck.sh`
- Test: `tests/test_campaign_ai.gd`

**Interfaces:**
- Produces `class_name CampaignAI`: `static func take_turn(c: Campaign, faction: int) -> void`, in this order:
  1. Recruit: in each owned city, buy batches while gold allows, cycling through the faction's unlocked recruits
     (first entry three times, then each other entry once); no building in phase 1.
  2. Existing armies move on towards their `target` node.
  3. From turn `AI.first_attack_turn`, every `AI.attack_every` turns, if the faction has no army in the field: the
     owned city with the largest garrison sends `1 - AI.keep_home` of every key as a new army; its target is the
     nearest city (road steps) not owned by this faction, a human faction's city winning ties over others; it moves
     at once. Only the last move of a turn may start a battle, so the turn never needs resuming.
  Works for any faction, the Humans included.
- Produces `godot --headless --path . -s tests/scripted_campaign.gd -- --seed=<n> [--turns=80]`: a bot plays every
  `"human"` faction (recruits with all its gold; from turn 6 every 6 turns marches its army at the nearest enemy
  city); every battle with a person is fought by `BattleSim` headless at size 0.25 with every side `"ai"` and handed
  back through `apply_result`; prints
  `CAMPAIGN seed=<n> turns=<t> result=<win|loss|none> battles=<n> fought=<n> calculated=<n> cities=<owners>`, exit 0.

- [ ] **Step 1: Write the failing tests** in `tests/test_campaign_ai.gd`:

```gdscript
func test_ai_recruits_with_its_gold():  # dead gold 300: garrisons grew, gold below the cheapest batch (80)
func test_no_attack_before_turn_5():     # turns 1-4: no dead army exists
func test_attack_every_four_turns():     # turn 5: one dead army, target a city not owned by the dead, garrison dropped by 60 %
func test_dead_army_arrives():           # advancing turns: a pending siege of city 0, or the ruin owned by the dead
func test_computer_plays_the_humans_too(): # humans set "ai": 40 advance() calls, no "turn" returned, no script error
```

- [ ] **Step 2:** Run. Expected: failures.
- [ ] **Step 3:** Implement `CampaignAI` and the scripted campaign.
- [ ] **Step 4:** Run tests (`failed=0`). Run the scripted campaign for seeds 1 to 3. Expected: one `CAMPAIGN` line
  each, no `SCRIPT ERROR`, at least one fought battle per seed. Add seed 1 to `tools/selfcheck.sh` (fails on a
  missing line or a script error); run it. Expected: exit 0.
- [ ] **Step 5:** Commit: `feat: the Dead's computer turn and a scripted campaign in the self-check`.

---

### Task 15: Main menu, campaign scene, map screen

Follows the map choice of Task 10. With choice C, add a task-sized step for the 3D ground and city models before
step 3 and tell the owner the extra session.

**Files:**
- Create: `game/main_menu.gd`, `game/main_menu.tscn`, `game/campaign_scene.gd`, `game/campaign_scene.tscn`,
  `ui/map_screen.gd`
- Modify: `project.godot` (main scene `game/main_menu.tscn`), `game/quick_battle.gd` (a Back button to the main
  menu; it reads `Settings.battle_size`)
- Test: `tests/test_map_screen.gd`

**Interfaces:**
- Consumes: `Campaign`, `SaveGame`, `Settings` (Tasks 1, 11, 12).
- Main menu (buttons, focus with D-pad and A, mouse): `GameData.TITLE`; New campaign; Continue (newest save, hidden
  without one); Load (lists `SaveGame.slots()`; an unloadable slot shows `SaveGame.message(error)` and stays in the
  menu); Quick battle; `Battle size x1.0` (left / right steps through `BATTLE_SIZES`, saved with `Settings`); Quit.
- `CampaignScene` (`class_name CampaignScene extends Node`): `static var current: Campaign` (survives the battle
  scene change); `func show_map()`, `func show_city(city: int)`; on every `{kind = "turn"}` from `advance()` it saves
  slot `"auto"`; menu on Start / Esc: Save (slot 1 to 3), Load, Quit to main menu.
- `class_name MapScreen extends Control`: every map node is a `Button` placed at its scaled position, so the D-pad
  moves focus to the nearest node in that direction with Godot's own focus rules; roads drawn in `_draw`; armies as
  markers on their node with a rough strength (rounded to 100: "about 700") for other factions and exact counts for
  the person's own; markers glide between nodes over 0.4 s when an army moves (movement by code).
  Input: A / left click on the person's army selects it; A / right click on another node moves it there (the path
  is drawn while focus moves); B deselects; Y / double click on an own city opens the city screen; X / Enter ends the
  turn after a confirm (A yes, B no). Top bar: turn, gold, income per turn. Signals `end_turn_pressed`,
  `city_opened(city: int)`.

- [ ] **Step 1:** Write `tests/test_map_screen.gd` (needs the tree): a `Button` per node, city buttons carry the city
  name; a `ui_right` action event from Harrowgate moves focus to a node with larger `pos.x`; select the army with A,
  focus node 5, A: army on node 5; X then A: `state.turn == 2` and focus back on the home city; a Dead army of 663
  shows `about 700`; every `Label` and `Button` in the screen has a font size of at least 18 and lies inside the
  1280x800 rect; the main menu's Load with an old-version file shows the message and keeps focus in the menu.
- [ ] **Step 2:** Run. Expected: failures.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run tests (`failed=0`) and `tools/selfcheck.sh`. Add `--campaign-shot=<prefix>` (map at turn 1,
  map with an army selected and its path, the in-game menu); run under `xvfb-run`; look at all three at 1280x800.
- [ ] **Step 5:** Commit: `feat: main menu, campaign scene and map screen`.

---

### Task 16: City screen

Follows the city screen choice of Task 10 (same note for choice C as in Task 15).

**Files:**
- Create: `ui/city_screen.gd`
- Modify: `game/campaign_scene.gd`
- Test: `tests/test_city_screen.gd`

**Interfaces:**
- Consumes: `Campaign.can_build/start_build/can_recruit/recruit/promote/transfer` (Task 12).
- Produces `class_name CityScreen extends Control`: `func open(c: Campaign, city: int) -> void`, signal `closed`.
  One row per `CampaignData.BUILDINGS` key: name, level, next level's cost and turns, or the `can_build` reason
  (the button disabled, the reason readable); the build in progress with turns left. Recruit: one button per unit the
  faction may recruit here, with the batch price, disabled with the `can_recruit` reason. Garrison and (when an own
  army stands here) army counts per key, with transfer buttons moving one batch of 10 (or the rest) either way;
  promote buttons when barracks allows. Buttons only, so D-pad and A work through Godot's focus; B / Esc closes.

- [ ] **Step 1:** Write `tests/test_city_screen.gd` (needs the tree): Harrowgate shows a row for each of the four
  buildings; pressing Market's build button lowers gold by 250 and the row shows `Building: 3 turns`; Barracks' button
  is disabled and shows `Needs keep level 2`; Recruit adds 10 to the garrison; transfer moves 10 from the army to the
  garrison; `ui_cancel` emits `closed`; fonts at least 18 and everything inside 1280x800.
- [ ] **Step 2:** Run. Expected: failures.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run tests (`failed=0`) and `tools/selfcheck.sh`. Add the city screen to `--campaign-shot`; look at it.
- [ ] **Step 5:** Commit: `feat: city screen`.

---

### Task 17: Campaign and battle flow

**Files:**
- Modify: `game/campaign_scene.gd`, `game/battle.gd`, `ui/battle_hud.gd` (result text names the factions and says
  "Enter / B: back to the campaign" in a campaign battle)
- Test: `tests/test_campaign_flow.gd`

**Interfaces:**
- Consumes: `Campaign.battle_setup/apply_result/odds/auto_resolve` (Task 13), `Settings.battle_size`.
- `Battle`: `static var return_scene := MENU_SCENE`; `static var last_setup: BattleSetup`;
  `static var last_result: BattleResult` (set on `finished`); `leave()` goes to `return_scene`.
- `CampaignScene` on `{kind = "battle"}`: saves slot `"auto"`, shows a pre-battle panel — kind as the person sees it
  (`City defence: <city>`, `City assault: <city>`, `Field battle`), both sides' troop counts and faction names,
  `A: Fight`, and `X: Auto-resolve` only when `odds() >= AUTO_RESOLVE_ODDS`. Fight sets `Battle.pending =
  c.battle_setup(Settings.battle_size)`, `Battle.return_scene = "res://game/campaign_scene.tscn"` and changes scene. In
  `_ready`, a waiting `Battle.last_result` is applied with `Battle.last_setup`, the summary shown (losses per side,
  city taken or lost), both statics cleared, then `advance()` goes on. Loading a save with a pending battle shows the
  pre-battle panel again. `{kind = "over"}` shows Victory or Defeat with `A: main menu`.

- [ ] **Step 1:** Write `tests/test_campaign_flow.gd` (needs the tree): with a pending siege the panel reads
  `City defence: Harrowgate`; Fight leaves `Battle.pending.kind == "siege"` and `Battle.return_scene` the campaign
  scene; slot `"auto"` holds that pending battle; a fake `last_result` (attacker wiped out) applied on `_ready` empties
  `pending_battle` and shows the summary; auto-resolve is not offered at odds 1 and is at odds 4; loading slot `"auto"`
  shows the pre-battle panel; a lost home city shows `DEFEAT`.
- [ ] **Step 2:** Run. Expected: failures.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run tests (`failed=0`) and `tools/selfcheck.sh`. Under `xvfb-run`, `--campaign-shot` adds the
  pre-battle panel; then start a campaign siege with `--shot` and look at the 1 s and 15 s pictures: the town, both
  armies in faction colours, readable HUD.
- [ ] **Step 5:** Commit: `feat: campaign battles handed over and back`.

---

### Task 18: A handful of sounds

**Files:**
- Create: `view/battle_audio.gd`, `assets/sounds/*.ogg`, `assets/sounds/SOURCES.txt`
- Modify: `game/battle.gd`, `ui/map_screen.gd`, `ui/city_screen.gd`, `game/campaign_scene.gd`, `tools/selfcheck.sh`
- Test: `tests/test_battle_audio.gd`

**Interfaces:**
- Ten clips, mono Ogg Vorbis, trimmed, peaks at -3 dB: `clash_1`, `clash_2`, `clash_3` (melee hits), `arrow`,
  `gate_hit`, `gate_break`, `order_horn` (order taken), `battle_loop` (distant melee, loops), `ui_click`, `turn_bell`,
  plus `victory` and `defeat` stings. Sources, in this order of preference: the Sonniss GDC 2026 bundle (local,
  royalty-free, Historical Weapons Vol. 2, Melee Weapons 2, crowds; trimmed clips only, never raw files); generated
  with Woosh or Stable Audio 3 (`docs/tools.md`); Freesound CC0 or CC-BY only. ElevenLabs only after the owner says
  yes (it spends credits). `SOURCES.txt`: one line per file: `file | source | original name or prompt | licence`.
- Produces `class_name BattleAudio extends Node`: `const MAX_VOICES := 8`, `const HEAR_RADIUS := 60.0` (metres from
  the camera focus); `func setup(camera: CameraRig) -> void`; `static func pick(events: Array[Dictionary], sim: BattleSim, focus: Vector2) -> Array[Dictionary]`
  (hits within `HEAR_RADIUS`, nearest first, at most `MAX_VOICES`); `func play_events(events: Array[Dictionary], sim: BattleSim) -> void`;
  `func order_given() -> void`. `battle_loop` volume follows the hits per second within `HEAR_RADIUS`
  (silent at 0, full at 30). Players are pooled, never created per sound.

- [ ] **Step 1:** Write `tests/test_battle_audio.gd`: 500 hit events at the focus: `pick` returns 8, nearest first;
  hits 100 m away: none; a `gate_break` event is always picked; every `.ogg` in `assets/sounds/` is named in
  `SOURCES.txt` and every file named there exists.
- [ ] **Step 2:** Run. Expected: failures.
- [ ] **Step 3:** Pick and process the clips; implement `BattleAudio` and the UI sounds (click on buttons, bell on a
  new turn, horn on an order).
- [ ] **Step 4:** Run tests (`failed=0`). Add the `SOURCES.txt` check to `tools/selfcheck.sh`; run it (exit 0).
- [ ] **Step 5:** Commit: `feat: first battle and interface sounds`.

---

### Task 19: Playtest and phase close (main session)

- [ ] **Step 1: OWNER STEP.** The owner plays a campaign from the main menu (`godot --path .`) to a win or a loss,
  saving and loading along the way, with at least one siege from each side and one field battle. He reports what is
  broken, how big battles felt at his battle size, and which part to deepen first.
- [ ] **Step 2:** Fix what is broken (each fix with a test). Taste goes into `tasks/todo.md` for later phases.
- [ ] **Step 3:** Update `CLAUDE.md` (commands: main menu, scripted campaign, `perf_game.sh`; files: `campaign/`,
  new data files; rules: balance in `data/`, left click selects), `docs/design.md` section 16, `docs/plan.md` status
  and the phase 2 to 9 order the owner chose, `tasks/todo.md`.
- [ ] **Step 4:** `tools/selfcheck.sh` (exit 0). Commit: `chore: phase 1 complete`. Merge `phase-1` into `main`.

## Not in this phase

Towers, troops on walls, wall bonuses, gate damage that lasts (phase 2); morale, flanks, formation shapes, rivers
(phase 3); upkeep, farms, more buildings, Range and Stable, armour (phase 4); experience before promotion, research
(phases 5 and 7); random maps, factions fighting each other on the map (phase 6); a playable Dead, more factions
(phase 8); army split and merge, several heroes (phase 9); right-drag to set a line's width and facing; graphics
settings (phase 10); Steam Deck (phase 11).
