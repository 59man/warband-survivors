# Phase 0: Foundations — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or
> superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The battle rules run as a tested rules engine with no drawing in it, shown in 3D with a free camera and
the new models, at a measured frame rate.

**Architecture:** Three layers that only talk downward. `sim/` holds the rules as plain objects on a flat plane,
stepped at a fixed rate, equal for every side, deterministic from a seed. `view/` draws a `BattleSim` in 3D and
never changes it. `game/` and `ui/` turn input into calls on the sim and show its state. A battle starts from a
`BattleSetup` and ends in a `BattleResult`; in phase 1 the campaign produces the first and consumes the second.

**Tech Stack:** Godot 4.7.2 (`~/.local/bin/godot`), GDScript, no addons. Blender 5.2.3 (`/usr/bin/blender`) for
models via `tools/blender/units.py`. Tests are plain GDScript run headless by a small runner in this repo.

**Spec:** `docs/design.md` (sections 10, 12, 13). Roadmap: `docs/plan.md`.

## Global Constraints

- Godot 4.7, GDScript only, no addons, no network downloads of assets.
- Rules run on a flat plane with `Vector2` positions. Height is a property of a place, never a third coordinate.
- New code never has "player" and "enemy" as different kinds of thing. A unit has a `side` (integer); a side is
  controlled by a person or by the computer as a setting. Never assume exactly one human, or that a side has a hero.
- Units of length in new code are **metres**. Legacy values in `data.gd`, `main.gd`, `unit.gd` are pixels:
  metres = pixels / 20.
- The sim is deterministic: fixed step of 1/30 s, its own seeded `RandomNumberGenerator`, no use of global
  `randf()`, no dependence on frame rate, stable iteration order.
- Every unit, building and number is data in `data/`; no stat is written in code.
- Performance bar: 60 fps on the desktop (integrated GPU) with 400 units; Steam Deck 30 fps (measured later).
- Never open a window on the owner's desktop. Rendering runs use `xvfb-run -a -s "-screen 0 1280x800x24"`;
  everything else uses `--headless`. Steps marked **OWNER STEP** are run by the owner himself.
- Readable at 1280x800; every action has a gamepad binding.
- The legacy 2D game (`main.gd`, `unit.gd`, `data.gd`, `main.tscn`) stays untouched and runnable until Task 11
  deletes it. New code does not import from it.
- After adding or renaming a `class_name` script: `godot --headless --path . --import`.
- Work happens on branch `phase-0`; each task ends with a commit.

## Review Focus

1. **A side with no hero** (garrison battles later): Follow has nobody to follow. Expected: the group holds
   where it stands. Test in Task 5.
2. **An order to an empty group, or a group whose last unit just died.** Expected: nothing happens, no error.
   Test in Task 5.
3. **A long frame hitch or a paused window** delivering a huge time step. Expected: the sim catches up by at most
   a few fixed steps and never takes one giant step. Test in Task 10.
4. **Window sizes other than 1280x800** (desktop 1920x1080, Deck 1280x800): a click must hit the ground point
   under the pointer at any size and camera angle. Test in Task 9.
5. **Hold ordered at a point outside the arena.** Expected: the point is moved to the nearest place inside.
   Test in Task 5.

## File Structure

| Path | Responsibility |
|---|---|
| `data/game_data.gd` | `GameData`: unit stats (metres), counters, charge, terrain, formation numbers |
| `sim/combat.gd` | `Combat`: pure functions for hit multipliers and charge |
| `sim/sim_unit.gd` | `SimUnit`: one unit's stats and state |
| `sim/sim_side.gd` | `SimSide`: one side's controller setting, hero, orders per group |
| `sim/battle_setup.gd` | `BattleSetup`, `BattleResult`: what goes into a battle and what comes out |
| `sim/battle_sim.gd` | `BattleSim`: the step loop, spawning, targeting, movement, events |
| `sim/formations.gd` | `Formations`: slot positions for groups |
| `sim/side_ai.gd` | `SideAI`: the computer giving orders for a side |
| `view/unit_renderer.gd` | Draws all units in the form Task 2 chooses |
| `view/battle_view.gd` | Ground, terrain, effects; turns sim state and events into pictures |
| `view/camera_rig.gd` | Free camera, follow mode, screen point to ground point |
| `ui/battle_hud.gd` | Status line, order menu, help and pause panel |
| `game/battle.gd`, `game/battle.tscn` | Owns sim, view, HUD; fixed stepping; input to orders |
| `game/quick_battle.gd`, `game/quick_battle.tscn` | Start menu with battle presets; main scene of phase 0 |
| `game/presets.gd` | `Presets`: ready-made `BattleSetup`s |
| `tests/t.gd`, `tests/run.gd`, `tests/test_*.gd` | Assertions, runner, tests |
| `tools/selfcheck.sh` | Parse check, tests, scripted battle, in one command |
| `spikes/perf3d/` | Throwaway performance measurement (Task 2), deleted in Task 11 |
| `docs/decisions.md` | Dated decisions with their numbers, starting with the drawing approach |

## Task order and routing

| Task | Depends on | Tier |
|---|---|---|
| 1. Baseline and test runner | – | tier-standard |
| 2. Performance measurement | 1 | tier-careful |
| 3. Game data and combat rules | 1 | tier-standard |
| 4. Battle sim core | 3 | tier-deep |
| 5. Orders, formations, hero, computer side | 4 | tier-careful |
| 6. Scripted battle and self-check | 5 | tier-standard |
| 7. Models and unit renderer | 2 | tier-careful |
| 8. Battle view | 4, 7 | tier-careful |
| 9. Camera rig | 1 | tier-standard |
| 10. Battle scene, input, HUD | 5, 8, 9 | tier-careful |
| 11. Playtest, numbers, clean-up | all | main session |

Tasks 2, 3 and 9 can run in parallel after Task 1; Task 7 can run beside 4 to 6.

---

### Task 1: Baseline and test runner

**Files:**
- Create: `tests/t.gd`, `tests/run.gd`, `tests/test_runner_works.gd`, `tools/selfcheck.sh`, `docs/decisions.md`

**Interfaces:**
- Produces: `class_name T` with `static func ok(cond: bool, msg: String) -> void`,
  `static func eq(a: Variant, b: Variant, msg: String) -> void`,
  `static func near(a: float, b: float, eps: float, msg: String) -> void`, and `static var failures: int`.
  A test file is `tests/test_<name>.gd`, `extends RefCounted`, with methods named `test_*` taking no arguments.
- Produces: `godot --headless --path . -s tests/run.gd` prints one line per failing assertion and a last line
  `TESTS passed=<n> failed=<m>`, and exits 1 if `m > 0`.
- Produces: `tools/selfcheck.sh` exits non-zero on the first failure of: parse check of every `.gd` outside
  `legacy` and `spikes`, then the test run. Task 6 adds the scripted battle to it.

- [ ] **Step 1:** Commit everything currently uncommitted as the baseline, then `git checkout -b phase-0`.
- [ ] **Step 2:** Write `tests/test_runner_works.gd` with `test_eq_passes` (`T.eq(2 + 2, 4, "sum")`) and a
  temporary `test_fails_on_purpose` (`T.eq(1, 2, "must fail")`).
- [ ] **Step 3:** Write `tests/t.gd` and `tests/run.gd` (a `SceneTree` script that loads every `tests/test_*.gd`,
  calls each `test_*` method on a fresh instance, and reports as above). Run `godot --headless --path . --import`.
- [ ] **Step 4:** Run the tests. Expected: `TESTS passed=1 failed=1`, exit code 1.
- [ ] **Step 5:** Delete `test_fails_on_purpose`. Run again. Expected: `TESTS passed=1 failed=0`, exit code 0.
- [ ] **Step 6:** Write `tools/selfcheck.sh`; run it. Expected: exit 0. Create `docs/decisions.md` with a title only.
- [ ] **Step 7:** Commit: `test: add headless test runner and selfcheck`.

---

### Task 2: Performance measurement (throwaway code)

Decides how units are drawn. Nothing in `spikes/` is kept.

**Files:**
- Create: `spikes/perf3d/perf.tscn`, `spikes/perf3d/perf.gd`, `tools/perf.sh`
- Modify: `tools/blender/units.py` (add an export option, see approach B), `docs/decisions.md`

**Interfaces:**
- Produces: a decision in `docs/decisions.md`, section "Unit drawing", naming one approach (A, B or C) and one
  renderer, with the measured numbers. Tasks 7 and 8 follow it.

The scene places 400 units (300 `swarm`, 40 `spearman`, 30 `archer`, 20 `rider`, 10 `charger`) on a 160 x 100 m
ground with one sun, moves each along a small circle and bobs it (stand-in for animation by code), for 20
seconds, then writes `build/perf/<approach>_<renderer>.txt` with average fps and the slowest 1 % of frames.

| Approach | What it is |
|---|---|
| A | One `MeshInstance3D` per unit, models as they are (7 to 10 materials each) |
| B | One `MeshInstance3D` per unit, each model as a single surface: colours baked into vertex colours, with the team area marked in the vertex alpha, drawn by one small shader that mixes in the side's colour |
| C | The single-surface models of B drawn through one `MultiMesh` per unit type, side colour per instance |

Renderers: `gl_compatibility` and `mobile`. Six runs in all.

- [ ] **Step 1:** Add `--single-surface` to `tools/blender/units.py`: write `<key>_ss.glb` with one material,
  material colours baked to a vertex colour attribute and alpha 1 on faces that used `team`. Confirm in Godot
  (`--headless` script) that the imported mesh has 1 surface and a colour array.
- [ ] **Step 2:** Write the scene with `--approach=A|B|C` and `--seconds=N` user arguments, and `tools/perf.sh`,
  which runs all six combinations one after another in a real window and prints a table at the end.
- [ ] **Step 3:** Smoke-test under `xvfb-run` with `--seconds=2` for all six. Expected: six result files, no
  errors. (These numbers are software rendering and mean nothing.)
- [ ] **Step 4: OWNER STEP.** The owner runs `tools/perf.sh` on the desktop (about three minutes, the window
  closes itself) and the result table is read from `build/perf/`.
- [ ] **Step 5:** Record in `docs/decisions.md`: the table, and the choice by this rule: the simplest approach
  (A before B before C) that holds 60 fps at 400 units; `gl_compatibility` unless only `mobile` reaches it. If
  nothing reaches 60, record the best and stop: the choice between fewer units and simpler looks is the owner's.
- [ ] **Step 6:** Commit: `spike: measure 3D unit drawing approaches`.

---

### Task 3: Game data and combat rules

**Files:**
- Create: `data/game_data.gd`, `sim/sim_unit.gd`, `sim/combat.gd`
- Test: `tests/test_combat.gd`

**Interfaces:**
- Produces `class_name GameData`:
  - `const UNITS: Dictionary`, key to `{name, faction, cls, hp, dmg, reach, attack_time, speed, radius}` plus
    optional `charge, cost, up, next`. `faction` is `"humans"` or `"dead"`; `cls` is `"hero"|"inf"|"rng"|"cav"`.
    Values are the legacy `Data.UNITS` values with `range`, `speed`, `r` divided by 20 and renamed
    (`range` to `reach`, `cd` to `attack_time`, `r` to `radius`); `foe` becomes `faction`; `col` and `gold` are dropped.
  - `const BEATS := {"inf": "cav", "cav": "rng", "rng": "inf"}`, `const ADV := 1.5`, `const DISADV := 0.7`
  - `const CHARGE_RUN := 6.0`, `const RANGED_REACH := 5.0` (a unit with `reach >= RANGED_REACH` is ranged)
  - `const TERRAIN: Dictionary` with the legacy keys and values for `hill`, `forest`, `marsh` (no `col`)
- Produces `class_name SimUnit extends RefCounted` with fields: `id: int`, `key: String`, `side: int`,
  `cls: String`, `pos: Vector2`, `facing: Vector2`, `hp: float`, `max_hp: float`, `dmg: float`, `reach: float`,
  `attack_time: float`, `speed: float`, `radius: float`, `charge: float` (1.0 if the data has none),
  `ranged: bool`, `cooldown: float`, `run: float`, `dead: bool`, `target: SimUnit`, `slot: Vector2`,
  `terrain: String`, `mods: Dictionary`, `buff_time: float`, `survived: int`, and
  `static func from_data(key: String, side: int, pos: Vector2, id: int) -> SimUnit`.
- Produces `class_name Combat`:
  - `static func hit_multiplier(a: SimUnit, t: SimUnit) -> float` — class counter and terrain, not charge
  - `static func charge_applies(a: SimUnit, t: SimUnit) -> bool`
  - `static func damage(a: SimUnit, t: SimUnit) -> float` — `a.dmg * hit_multiplier`, times `a.charge` if it applies

- [ ] **Step 1: Write the failing tests** in `tests/test_combat.gd`, each building units with
  `SimUnit.from_data` and setting `mods`/`run` directly:

```gdscript
func test_counter_advantage():      # spearman hits charger
	T.near(Combat.hit_multiplier(u("spearman"), u("charger")), 1.5, 0.001, "inf beats cav")
func test_counter_disadvantage():   # charger hits spearman
	T.near(Combat.hit_multiplier(u("charger"), u("spearman")), 0.7, 0.001, "cav into inf")
func test_same_class_and_hero_neutral():
	T.near(Combat.hit_multiplier(u("recruit"), u("swarm")), 1.0, 0.001, "inf vs inf")
	T.near(Combat.hit_multiplier(u("hero"), u("swarm")), 1.0, 0.001, "hero")
func test_hill_bonus_only_downhill():  # archer on hill vs swarm on open ground: 1.5 * 1.25
	T.near(Combat.hit_multiplier(on("archer", "hill"), u("swarm")), 1.875, 0.001, "downhill")
	T.near(Combat.hit_multiplier(on("archer", "hill"), on("swarm", "hill")), 1.5, 0.001, "both on hill")
func test_forest_halves_ranged_only():
	T.near(Combat.hit_multiplier(u("archer"), on("swarm", "forest")), 0.75, 0.001, "arrow into forest")
	T.near(Combat.hit_multiplier(u("recruit"), on("swarm", "forest")), 1.0, 0.001, "melee into forest")
func test_cavalry_weaker_in_forest():  # rider in forest vs shooter: 1.5 * 0.75
	T.near(Combat.hit_multiplier(on("rider", "forest"), u("shooter")), 1.125, 0.001, "cav in forest")
func test_charge_needs_run():
	var r := u("rider"); r.run = 5.9
	T.ok(not Combat.charge_applies(r, u("shooter")), "short run")
	r.run = 6.0
	T.ok(Combat.charge_applies(r, u("shooter")), "full run")
func test_braced_infantry_ignores_charge():
	var r := u("rider"); r.run = 10.0
	var s := u("spearman"); s.run = 0.0
	T.ok(not Combat.charge_applies(r, s), "standing infantry")
	s.run = 1.0
	T.ok(Combat.charge_applies(r, s), "moving infantry")
func test_no_charge_from_forest_or_marsh():
	var r := on("rider", "marsh"); r.run = 10.0
	T.ok(not Combat.charge_applies(r, u("shooter")), "marsh")
func test_ranged_never_charges():
	var a := u("archer"); a.run = 10.0
	T.ok(not Combat.charge_applies(a, u("swarm")), "no charge stat")
func test_damage_with_charge():        # rider 17 dmg * 1.5 (cav beats rng) * 2.6
	var r := u("rider"); r.run = 10.0
	T.near(Combat.damage(r, u("shooter")), 66.3, 0.01, "charged hit")
```

  with helpers `u(key)` = `SimUnit.from_data(key, 0, Vector2.ZERO, 0)` and `on(key, terrain)` setting
  `terrain` and `mods = GameData.TERRAIN[terrain]`.
- [ ] **Step 2:** Run the tests. Expected: failures, `GameData` not found.
- [ ] **Step 3:** Write `data/game_data.gd`, `sim/sim_unit.gd`, `sim/combat.gd`; run `--import`.
  Rules: hill bonus applies when the attacker's `mods` has `high_dmg` and the target's does not; `cav_dmg`
  applies to attackers of class `cav`; `ranged_in` applies when the attacker is ranged.
- [ ] **Step 4:** Run the tests. Expected: `failed=0`.
- [ ] **Step 5:** Commit: `feat: game data in metres and pure combat rules`.

---

### Task 4: Battle sim core

**Files:**
- Create: `sim/battle_setup.gd`, `sim/sim_side.gd`, `sim/battle_sim.gd`
- Test: `tests/test_sim_core.gd`

**Interfaces:**
- Consumes: `GameData`, `SimUnit`, `Combat` (Task 3).
- Produces `class_name BattleSetup extends RefCounted`:
  `seed: int`, `arena: Rect2` (default `Rect2(0, 0, 160, 100)`), `terrain: Array[Dictionary]` of
  `{kind: String, pos: Vector2, r: float}`, `sides: Array[Dictionary]` of
  `{faction: String, controller: String ("human"|"ai"), hero: String (unit key or ""), units: Dictionary (key to count), at: Vector2}`,
  `waves: Array[Dictionary]` of `{side: int, at_time: float, units: Dictionary, from_angle: float}`,
  and `static func random_terrain(rng: RandomNumberGenerator, arena: Rect2, count: int, keep_clear: Vector2) -> Array[Dictionary]`.
- Produces `class_name BattleResult extends RefCounted`: `winner: int` (-1 = none), `duration: float`,
  `survivors: Array[Dictionary]` (per side, key to count), `losses: Array[Dictionary]` (per side, key to count).
- Produces `class_name SimSide extends RefCounted`: `index: int`, `faction: String`, `controller: String`,
  `hero: SimUnit` (may be null), and the order fields Task 5 adds.
- Produces `class_name BattleSim extends RefCounted`:
  - `const STEP := 1.0 / 30.0`; `enum Order { FOLLOW, HOLD, CHARGE }`
  - `func _init(setup: BattleSetup) -> void`
  - `var units: Array[SimUnit]`, `var sides: Array[SimSide]`, `var arena: Rect2`,
    `var terrain: Array[Dictionary]`, `var time: float`, `var rng: RandomNumberGenerator`
  - `var events: Array[Dictionary]` — filled during a step, emptied at the start of the next. Kinds:
    `{kind = "spawn", id}`, `{kind = "hit", attacker, target, ranged: bool, charged: bool}`, `{kind = "death", id}`
  - `func step() -> void` — advances exactly `STEP`
  - `func spawn(key: String, side: int, pos: Vector2) -> SimUnit`
  - `func terrain_at(p: Vector2) -> String` ("" for open ground)
  - `func alive(side: int) -> Array[SimUnit]`
  - `func winner() -> int` — the only side with living units once no waves remain, else -1
  - `func result() -> BattleResult`
  - `func state_hash() -> int` — from every unit's id, position, hp and dead flag

Behaviour to port from legacy `unit.gd` (`_process`, `_think`, `nearest`, `hurt`) and `main.gd` (`_build_grid`,
`near`, spawn block in `_process`), with lengths divided by 20:
- A unit re-thinks every 0.2 s, staggered by unit id: terrain under it, target, crowd push.
- Enemies of a unit are all living units whose `side` differs. Default behaviour, used until Task 5 adds
  orders: every unit attacks the nearest enemy; cavalry prefers ranged targets (squared distance x 0.2).
- Movement speed is `speed` times the terrain's `speed`, times `cav_speed` for cavalry. A unit stops at
  `reach x 0.9` from its target. `run` grows with distance moved and is zero while standing.
- A hit happens when `cooldown <= 0` and the distance is within `reach + target.radius`; it deals
  `Combat.damage`, resets `run`, and sets `cooldown = attack_time` (halved while `buff_time > 0`).
- Ranged reach is multiplied by the terrain's `range` for ranged units.
- Same-side units push apart when closer than the sum of their radii, found through a grid with 2.4 m cells.
- Positions are kept inside `arena`. `facing` follows movement, or points at the target while fighting.
- A wave spawns at its `at_time` in groups of 8 over the next 25 s, 42.5 m from the centre of side 0's living
  units in direction `from_angle` (spread 0.35 rad), clamped to the arena.
- All randomness comes from `rng`, seeded from `setup.seed`.

- [ ] **Step 1: Write the failing tests** in `tests/test_sim_core.gd`:

```gdscript
func test_same_seed_same_result():
	var a := run_battle(7, 600); var b := run_battle(7, 600)
	T.eq(a.state_hash(), b.state_hash(), "deterministic")
func test_different_seed_differs():
	T.ok(run_battle(7, 600).state_hash() != run_battle(8, 600).state_hash(), "seed matters")
func test_battle_ends_with_winner():       # 20 spearmen vs 10 swarm, no waves
	var s := run_battle(1, 3000)
	T.eq(s.winner(), 0, "spearmen win")
	T.eq(s.alive(1).size(), 0, "no dead left")
func test_result_counts_add_up():
	var r := run_battle(1, 3000).result()
	T.eq(r.survivors[0].get("spearman", 0) + r.losses[0].get("spearman", 0), 20, "20 in, 20 accounted")
func test_marsh_slows():                    # one recruit walking 2 s on open ground vs in marsh
	T.near(distance_walked("recruit", ""), 17.5, 0.6, "8.75 m/s open")
	T.near(distance_walked("recruit", "marsh"), 9.6, 0.6, "x0.55 in marsh")
func test_units_stay_in_arena():
	for u in run_battle(3, 900).units:
		T.ok(BattleSetup.new().arena.has_point(u.pos) or u.dead, "inside")
func test_wave_arrives():                   # wave of 16 swarm at t=1
	var s := battle_with_wave(); for i in 900: s.step()
	T.ok(s.units.filter(func(u): return u.key == "swarm").size() == 16, "all 16 spawned")
func test_events_report_deaths():
	var s := small_fight(); var deaths := 0
	for i in 3000:
		s.step()
		deaths += s.events.filter(func(e): return e.kind == "death").size()
	T.eq(deaths, s.units.filter(func(u): return u.dead).size(), "one event per death")
func test_step_cost_at_400_units():
	var s := big_fight_400(); var t0 := Time.get_ticks_usec()
	for i in 300: s.step()
	var ms := (Time.get_ticks_usec() - t0) / 300000.0
	print("SIM step at 400 units: %.2f ms" % ms)
	T.ok(ms < 4.0, "step under 4 ms")
```

  `run_battle(seed, steps)` builds 20 `spearman` at (60, 50) against 10 `swarm` at (100, 50), both sides with
  controller `"ai"`, and steps; the other helpers are named for what they build. Sides with controller `"ai"`
  keep attacking after Task 5 adds orders, so these tests must still pass then.
- [ ] **Step 2:** Run. Expected: failures, `BattleSim` not found.
- [ ] **Step 3:** Write the three files; run `--import`.
- [ ] **Step 4:** Run. Expected: `failed=0`, and a printed step cost.
- [ ] **Step 5:** Commit: `feat: deterministic battle sim core`.

---

### Task 5: Orders, formations, hero, computer side

**Files:**
- Create: `sim/formations.gd`, `sim/side_ai.gd`
- Modify: `sim/battle_sim.gd`, `sim/sim_side.gd`
- Test: `tests/test_orders.gd`

**Interfaces:**
- Consumes: `BattleSim`, `SimSide`, `SimUnit` (Task 4).
- Adds to `SimSide`: `orders: Dictionary` (`"inf"|"rng"|"cav"` to `BattleSim.Order`, all `FOLLOW` at start),
  `anchors: Dictionary`, `facings: Dictionary`, `cav_flank: bool`, `facing: Vector2`, `hero_move: Vector2`,
  `ability_wait: float`.
- Adds to `BattleSim`:
  - `func give_order(side: int, group: String, order: int, point := Vector2.ZERO) -> void` — `group` is
    `"inf"|"rng"|"cav"|"all"`; `point` is used by `HOLD` and is moved inside the arena
  - `func halt(side: int, group: String) -> void` — the group holds at the centre of its living units
  - `func set_hero_move(side: int, dir: Vector2) -> void` — `dir` length 0 to 1
  - `func use_ability(side: int) -> bool` — war cry: `buff_time = 5.0` for own units within 20 m of the hero,
    then 20 s wait; false if there is no living hero or it is not ready
  - `func group_count(side: int, group: String) -> int`
- Produces `class_name Formations`: `static func assign(sim: BattleSim, side: SimSide) -> void` — writes every
  unit's `slot`. Numbers from legacy `main.gd` `_slots()` and `FOLLOW_OFFSET`, divided by 20: ranks of 12,
  1.5 m between files, 1.4 m between ranks, follow offsets inf +3.5 m, rng -3.0 m, cavalry on the flanks.
- Produces `class_name SideAI`: `static func think(sim: BattleSim, side: int) -> void` — first version orders
  every group to `CHARGE`. **`BattleSim.step()` itself calls it once per second of sim time for each side whose
  controller is `"ai"`**, so a battle behaves the same with or without a scene around it.

Behaviour (legacy `unit.gd` formation branch, `main.gd` `give`, `halt`, `war_cry`, threat facing):
- `FOLLOW`: slots around the hero, the formation turned towards the nearest enemy of the hero.
  **If the side has no living hero, `FOLLOW` acts as `halt`.**
- `HOLD`: slots at the anchor, facing the enemy nearest the anchor at the moment of the order. A unit in
  formation fights only enemies within 8 m of its slot (or its reach if longer), then returns.
- `CHARGE`: the default behaviour of Task 4.
- The hero moves by `hero_move`, attacks the nearest enemy in reach, and belongs to no group.
- An order to a group with no living units does nothing.

- [ ] **Step 1: Write the failing tests** in `tests/test_orders.gd`:

```gdscript
func test_hold_keeps_units_at_point():      # 12 spearmen, hold at (40, 30), no enemies, 10 s
	var s := army_only(); s.give_order(0, "inf", BattleSim.Order.HOLD, Vector2(40, 30)); run(s, 300)
	for u in s.alive(0):
		if u.cls == "inf": T.ok(u.pos.distance_to(Vector2(40, 30)) < 10.0, "near anchor")
func test_hold_point_outside_arena_is_clamped():
	var s := army_only(); s.give_order(0, "inf", BattleSim.Order.HOLD, Vector2(-500, 9999)); run(s, 600)
	for u in s.alive(0): T.ok(s.arena.has_point(u.pos), "inside")
func test_orders_are_per_group():
	var s := mixed_army_vs_far_enemy()
	s.give_order(0, "inf", BattleSim.Order.HOLD, Vector2(30, 50)); s.give_order(0, "cav", BattleSim.Order.CHARGE)
	run(s, 150)
	T.ok(avg_x(s, "cav") > avg_x(s, "inf") + 15.0, "cavalry went, infantry stayed")
func test_all_targets_every_group():
	var s := mixed_army_vs_far_enemy(); s.give_order(0, "all", BattleSim.Order.CHARGE)
	for g in ["inf", "rng", "cav"]: T.eq(s.sides[0].orders[g], BattleSim.Order.CHARGE, g)
func test_follow_moves_with_hero():
	var s := army_with_hero(); s.set_hero_move(0, Vector2.RIGHT); run(s, 150)   # 5 s
	T.ok(avg_x(s, "inf") > 40.0 + 25.0, "infantry kept up")
func test_follow_without_hero_holds():      # side has hero = ""
	var s := army_only(); var before := avg_x(s, "inf")
	s.give_order(0, "inf", BattleSim.Order.FOLLOW); run(s, 150)
	T.near(avg_x(s, "inf"), before, 3.0, "stayed put")
func test_order_to_empty_group_is_harmless():
	var s := army_only()                        # no cavalry in it
	s.give_order(0, "cav", BattleSim.Order.CHARGE); s.halt(0, "cav"); run(s, 30)
	T.eq(s.group_count(0, "cav"), 0, "still empty, no error")
func test_infantry_in_front_of_ranged_when_following():
	var s := army_with_hero_facing_enemy_at_right(); run(s, 90)
	T.ok(avg_x(s, "inf") > avg_x(s, "rng"), "infantry between enemy and archers")
func test_war_cry():
	var s := army_with_hero(); T.ok(s.use_ability(0), "first use")
	T.ok(not s.use_ability(0), "not ready again"); T.ok(s.alive(0)[1].buff_time > 4.9, "buffed")
func test_war_cry_without_hero():
	T.ok(not army_only().use_ability(0), "no hero, no cry")
func test_ai_side_attacks():
	var s := mixed_army_vs_far_enemy()          # side 1 controller "ai"
	run(s, 60); T.eq(s.sides[1].orders["inf"], BattleSim.Order.CHARGE, "ai ordered charge")
```

- [ ] **Step 2:** Run. Expected: failures on the missing methods.
- [ ] **Step 3:** Implement; run `--import`.
- [ ] **Step 4:** Run all tests. Expected: `failed=0`, Task 4's determinism tests still passing.
- [ ] **Step 5:** Commit: `feat: group orders, formations, hero and computer side`.

---

### Task 6: Scripted battle and self-check

**Files:**
- Create: `game/presets.gd`, `tests/scripted_battle.gd`
- Modify: `tools/selfcheck.sh`
- Test: `tests/test_presets.gd`

**Interfaces:**
- Consumes: `BattleSetup`, `BattleSim`, `SideAI`.
- Produces `class_name Presets`: `static func names() -> Array[String]` and
  `static func make(name: String, seed: int) -> BattleSetup`, with at least:
  `"skirmish"` (hero + 10 recruit, 5 hunter, 5 squire against 3 waves of 40, 60, 80 swarm),
  `"last_stand"` (hero + 20 spearman, 20 archer, 20 rider against 6 waves reaching the legacy wave-10 mix of
  230 swarm, 48 charger, 36 shooter), `"mirror"` (the same human army on both sides, both computer-played, no hero).
  Side 0 is `"human"` in the first two. Terrain from `BattleSetup.random_terrain` with 12 features.
- Produces: `godot --headless --path . -s tests/scripted_battle.gd -- --preset=<name> --seed=<n>` plays the
  battle with every side forced to `"ai"`, prints
  `BATTLE preset=<name> winner=<side> time=<s> survivors=<...> step_avg=<ms> step_max=<ms> peak_units=<n>`, exit 0.

- [ ] **Step 1:** Write `tests/test_presets.gd`: every name in `Presets.names()` makes a setup whose sides have
  units; `"last_stand"` peaks above 300 living units when stepped; `"mirror"` with the same seed gives the same
  `state_hash` twice.
- [ ] **Step 2:** Run. Expected: failure, `Presets` not found.
- [ ] **Step 3:** Write `game/presets.gd` and `tests/scripted_battle.gd`.
- [ ] **Step 4:** Run tests (`failed=0`), then the scripted battle for each preset. Expected: one `BATTLE` line
  each, `step_avg` under 2 ms for `last_stand`.
- [ ] **Step 5:** Add the three scripted battles to `tools/selfcheck.sh`; run it. Expected: exit 0.
- [ ] **Step 6:** Commit: `feat: battle presets and scripted battle in selfcheck`.

---

### Task 7: Models and unit renderer

Follows the "Unit drawing" decision in `docs/decisions.md`. Read it first.

**Files:**
- Create: `view/unit_renderer.gd`, `view/team_colour.gdshader` (only for approaches B and C)
- Modify: `tools/blender/units.py` (only if the decision needs a different export), `assets/models/`
- Test: `tests/test_unit_renderer.gd`

**Interfaces:**
- Consumes: `SimUnit`, `GameData`.
- Produces `class_name UnitRenderer extends Node3D`:
  - `func setup(side_colours: Array[Color]) -> void`
  - `func sync(units: Array[SimUnit], blend: float) -> void` — places every living unit at
    `Vector3(pos.x, 0, pos.y)`, turned so the model's front (+Z after import) points along `facing`, moving
    smoothly between the previous and the current step by `blend` (0 to 1)
  - `func play(event: Dictionary) -> void` — reacts to sim events: a short lunge on `hit` by the attacker, a
    flash on the target, a fall and fade on `death`
  - `func set_selected(ids: Array[int]) -> void` — a ring under those units
  - Idle and walk are movement by code: bob while moving, small sway while standing.
- The side's colour is applied through the model's `team` area in whichever way the decision names.

- [ ] **Step 1:** Write `tests/test_unit_renderer.gd` (headless, no drawing needed): after `sync` with three
  units there are three visible unit instances at the expected `Vector3` positions; after a `death` event and
  40 more syncs that unit is no longer drawn; a unit with `facing = Vector2.RIGHT` has its forward axis along +X.
- [ ] **Step 2:** Run. Expected: failure, `UnitRenderer` not found.
- [ ] **Step 3:** Implement the renderer in the decided approach; export models in the decided form.
- [ ] **Step 4:** Run tests (`failed=0`). Render a picture under `xvfb-run` of 60 units of all ten kinds in two
  side colours and look at it: every kind visible, colours per side, nothing facing backwards.
- [ ] **Step 5:** Commit: `feat: unit renderer and models in the measured drawing form`.

---

### Task 8: Battle view

**Files:**
- Create: `view/battle_view.gd`
- Test: `tests/test_battle_view.gd`

**Interfaces:**
- Consumes: `BattleSim`, `UnitRenderer`.
- Produces `class_name BattleView extends Node3D`:
  - `func setup(sim: BattleSim, side_colours: Array[Color]) -> void` — builds ground sized to `sim.arena`,
    one visual per terrain feature, light, sky and fog
  - `func sync(blend: float) -> void` — forwards to `UnitRenderer.sync`, plays the sim's new events once each
  - `func show_hold_marker(side: int, group: String, point: Vector2, facing: Vector2) -> void` and
    `func clear_hold_marker(side: int, group: String) -> void`
- Terrain visuals read at a glance from above: hill as a low mound, forest as a patch of simple trees, marsh as
  dark wet ground. The rules still treat each as a flat circle.
- Mood: overcast light, cold fog in the distance, muted ground. Ranged hits show a short tracer.

- [ ] **Step 1:** Write `tests/test_battle_view.gd`: after `setup` there is one terrain node per feature at
  `Vector3(pos.x, _, pos.y)`; calling `sync` twice in one step plays each event only once (count the calls
  reaching a stub renderer).
- [ ] **Step 2:** Run. Expected: failure.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run tests (`failed=0`). Render a picture of the `skirmish` preset 10 s in, under `xvfb-run`,
  and look at it: ground, all three terrain kinds recognisable, both armies visible.
- [ ] **Step 5:** Commit: `feat: 3D battle view with terrain and atmosphere`.

---

### Task 9: Camera rig

**Files:**
- Create: `view/camera_rig.gd`
- Test: `tests/test_camera_rig.gd`

**Interfaces:**
- Produces `class_name CameraRig extends Node3D` (owns a `Camera3D`):
  - `var focus: Vector2` (ground point looked at, sim coordinates), `var yaw: float`, `var distance: float`
    (10 to 70 m), `var pitch_deg: float` (fixed 55), `var bounds: Rect2`
  - `func pan(dir: Vector2, dt: float) -> void` — relative to the view direction, speed grows with `distance`
  - `func rotate_by(amount: float) -> void`, `func zoom_by(amount: float) -> void`
  - `func follow(point: Vector2, dt: float) -> void` — eases `focus` to `point`
  - `func ground_point(screen_pos: Vector2) -> Vector2` — where the ray through that screen point meets the
    ground plane, in sim coordinates
  - `func centre_point() -> Vector2` — `ground_point` of the screen centre
- `focus` is kept inside `bounds`.

- [ ] **Step 1:** Write `tests/test_camera_rig.gd` (run with the tree, so the camera has a viewport):

```gdscript
func test_centre_point_is_focus():
	rig.focus = Vector2(80, 50); settle()
	T.ok(rig.centre_point().distance_to(Vector2(80, 50)) < 0.2, "centre ray hits focus")
func test_centre_point_at_other_window_sizes():
	for size in [Vector2i(1280, 800), Vector2i(1920, 1080), Vector2i(800, 600)]:
		set_viewport_size(size); rig.focus = Vector2(30, 70); rig.yaw = 1.1; settle()
		T.ok(rig.centre_point().distance_to(Vector2(30, 70)) < 0.2, str(size))
func test_ground_point_round_trip():       # project a known ground point to the screen and back
	var p := Vector2(90, 40)
	T.ok(rig.ground_point(screen_of(p)).distance_to(p) < 0.2, "round trip")
func test_pan_is_view_relative():
	rig.yaw = PI / 2; var before := rig.focus; rig.pan(Vector2.UP, 1.0)
	T.ok(absf((rig.focus - before).angle_to(Vector2.UP.rotated(-rig.yaw))) < 0.05, "forward follows yaw")
func test_focus_stays_in_bounds():
	for i in 200: rig.pan(Vector2.LEFT, 0.5)
	T.ok(rig.bounds.has_point(rig.focus), "clamped")
func test_zoom_limits():
	rig.zoom_by(-1000); T.near(rig.distance, 10.0, 0.01, "min")
	rig.zoom_by(1000); T.near(rig.distance, 70.0, 0.01, "max")
```

- [ ] **Step 2:** Run. Expected: failure. Extend `tests/run.gd` only if a test needs the scene tree: tests that
  define `needs_tree() -> bool` returning true get `tree: SceneTree` set before they run.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run tests. Expected: `failed=0`.
- [ ] **Step 5:** Commit: `feat: free battle camera with ground picking`.

---

### Task 10: Battle scene, input, HUD

**Files:**
- Create: `game/battle.gd`, `game/battle.tscn`, `game/quick_battle.gd`, `game/quick_battle.tscn`,
  `ui/battle_hud.gd`
- Modify: `project.godot` (main scene becomes `game/quick_battle.tscn`; physics ticks stay 60)
- Test: `tests/test_battle_scene.gd`

**Interfaces:**
- Consumes: `Presets`, `BattleSim`, `BattleView`, `CameraRig`.
- Produces `game/battle.gd` with `func start(setup: BattleSetup) -> void` and signal
  `finished(result: BattleResult)`. It steps the sim at `BattleSim.STEP` from accumulated frame time, **at most 5
  steps per frame**, dropping any backlog beyond that, and calls `view.sync(blend)` every frame. It exposes
  `var sim: BattleSim`, `var camera: CameraRig`, `var mode: String` (`"command"` or `"captain"`) and
  `var paused: bool`.
- Produces `ui/battle_hud.gd` (`BattleHud extends CanvasLayer`): status line (time, units per side, hero health,
  ability), the order menu bottom left (groups with size and order, selected in gold, then the orders with keys,
  switching to gamepad labels), a help and pause panel. Texts ported from legacy `main.gd` `_hud` and
  `help_text`, with distances restated in metres.
- The human side is the first side whose controller is `"human"`; if none, the battle is watched.

Controls:

| Action | Keyboard and mouse | Gamepad |
|---|---|---|
| Select Infantry / Ranged / Cavalry / All | 1 / 2 / 3 / 4 | D-pad left / up / right / down |
| Hold position at the pointer | F1 at the mouse, or left click | R1, at the screen centre crosshair |
| Follow me / Charge / Halt | F2 / F3 / F4 | L1 / R2 / L2 |
| Hero ability | Space | A |
| Switch Command and Captain mode | Tab | Right stick click |
| Command mode: move camera | WASD or screen edge | Left stick |
| Captain mode: move the hero, camera follows | WASD | Left stick |
| Rotate / zoom camera | Q, E or middle-mouse drag / wheel | Right stick left-right / up-down |
| Pause and help | Esc | Start |

The battle starts in Command mode if the human side has no hero, otherwise in Captain mode.

- [ ] **Step 1:** Write `tests/test_battle_scene.gd` (needs the tree):

```gdscript
func test_runs_to_a_result():
	var b := start("skirmish", true); var got := [null]    # second argument: every side computer-played
	b.finished.connect(func(r): got[0] = r); advance_seconds(b, 400.0)
	T.ok(got[0] != null, "finished was emitted")
func test_hitch_does_not_explode():          # one frame reporting 3 seconds
	var b := start("skirmish"); var t := b.sim.time
	b._process(3.0)
	T.ok(b.sim.time - t <= 5 * BattleSim.STEP + 0.001, "at most 5 steps")
func test_key_selects_and_orders():
	var b := start("skirmish"); press(KEY_3); press(KEY_F3)
	T.eq(b.sim.sides[0].orders["cav"], BattleSim.Order.CHARGE, "cavalry charges")
	T.eq(b.sim.sides[0].orders["inf"], BattleSim.Order.FOLLOW, "infantry untouched")
func test_click_holds_at_ground_point():
	var b := start("skirmish"); press(KEY_1); click(Vector2(900, 250))
	T.eq(b.sim.sides[0].orders["inf"], BattleSim.Order.HOLD, "holding")
	T.ok(b.sim.sides[0].anchors["inf"].distance_to(b.camera.ground_point(Vector2(900, 250))) < 0.5, "at the click")
func test_no_hero_starts_in_command_mode():
	T.eq(start("mirror").mode, "command", "no hero to steer")
func test_pause_stops_the_sim():
	var b := start("skirmish"); press(KEY_ESCAPE); var t := b.sim.time; b._process(0.5)
	T.eq(b.sim.time, t, "paused")
```

- [ ] **Step 2:** Run. Expected: failure.
- [ ] **Step 3:** Implement the scenes and the HUD.
- [ ] **Step 4:** Run tests (`failed=0`) and `tools/selfcheck.sh` (exit 0).
- [ ] **Step 5:** Add `--shot=<prefix>` to `game/battle.gd` (dev aid): saves pictures at 1 s, 15 s and with the
  help panel open, then quits. Run under `xvfb-run` and look at all three: units, terrain, HUD and order menu
  readable at 1280x800.
- [ ] **Step 6:** Commit: `feat: playable 3D quick battle`.

---

### Task 11: Playtest, numbers, clean-up (main session)

- [ ] **Step 1: OWNER STEP.** The owner plays quick battles (`godot --path .`) and reports: controls, camera,
  readability, anything broken. Fix what is broken; list what is taste for later phases.
- [ ] **Step 2: OWNER STEP.** With `last_stand` running, the frame rate shown in the HUD at its peak is read off
  on the desktop and written into `docs/decisions.md`. If it is under 60, stop and bring the choice to the owner.
- [ ] **Step 3:** Delete the legacy game (`main.gd`, `unit.gd`, `data.gd`, `main.tscn` and their `.uid` files)
  and `spikes/`. Run `tools/selfcheck.sh`. Expected: exit 0.
- [ ] **Step 4:** Update `CLAUDE.md` (commands, file list, remove camp-shop notes), `docs/design.md` section 16
  and the distances in section 10.5 (metres), `docs/plan.md` status, `tasks/todo.md`.
- [ ] **Step 5:** Commit: `chore: remove 2D prototype, phase 0 complete`. Merge `phase-0` into the main branch.

## Not in this phase

Camp shop, gold pickups and the ten-wave run (replaced by the campaign in phase 1); sieges, walls and blocked
ground; morale, flanking, formation shapes; skeleton animation; sound; Steam Deck build.
