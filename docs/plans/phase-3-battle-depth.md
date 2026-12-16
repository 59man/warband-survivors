# Phase 3: battle depth — implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or
> superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** a field battle has the Total War feel: units have a facing and are hurt more from the side and behind, armies
break and run instead of dying to the last man, groups take a line, shield-wall or loose shape, rivers split the field
into bridges and fords, and the computer forms a line, shoots before it closes, flanks with its riders, holds good
ground and crossings, and chases a broken enemy.

**Architecture:** all rules stay in `sim/` on the flat 2D plane (new `SimUnit` state `morale`, `routed`, `fled`; `Combat`
gets the facing rules; `BattleSim` gets morale, routing, shapes and a river that is blocked ground with gaps) and are
numbers in `data/` (`GameData.MORALE`, `SHAPES`, `RIVER`, `AI_*`, a `morale` field per unit). `SideAI` gets a field plan
(stances chosen each second from the odds, held in `SimSide.plan`, no per-unit state). The view draws the river and the
morale markers from sim state; the HUD and help pages describe each rule in the commit that adds it. Rivers reach the
campaign only as a battle ground (`CampaignData.GROUND`), not as a rule on movement (ruled out below).

**Tech Stack:** Godot 4.7 GDScript (read `docs/engine-reference/godot/` before new engine API), no Blender work.

**Spec:** `docs/design.md` section 10.5 "Mechanics to be added" (morale and routing, flank and rear attacks, formation
shapes; River, Bridge, Ford in the terrain table), `docs/plan.md` "Phase 3. Battle depth" including the owner's
2026-11-16 note on computer tactics, and section 11 (Total War / Bannerlord conventions). Owner 2026-11-16 night:
"work on auto-approve": no approval stop; the design choices below are the planner's, each marked **Ruling (planner)**.

## Global Constraints

- Layers: `game/` drives `campaign/`, `sim/`, `view/`; `campaign/` uses `sim/` only for the hand-over (`BattleSetup` in,
  `BattleResult` out); `view/` and `ui/` read the sim and never write it. The sim is on a flat 2D plane (`Vector2`),
  deterministic from the seed (randomness only from `BattleSim.rng`, fixed 30 Hz step), and has no drawing code.
- Balance numbers only in `data/` (`GameData`, `CampaignData`). Units are data: morale, shape rules and the AI read
  `GameData` and unit classes, never a unit key (`spearman`, `swarm`) in code.
- No "player"/"enemy" kinds: a side is person- or computer-controlled, and the computer plays every faction with the
  same rules. Never assume exactly one person.
- Help text (`BattleHud.help_pages()`) and the terrain `desc` strings change in the same commit as their rule. The help is
  built from `GameData`, so numbers are not typed twice.
- New controls are mouse and keyboard only, each with a line under "Gamepad deferred to phase 11" in
  `docs/decisions.md`. Existing pad bindings keep working. No key or pad hints next to buttons or in hint lines
  (`tests/test_no_key_hints.gd`); keys go in the help pages.
- Text readable at 1280x800 (18 px or more); the HUD stays the iron-and-parchment look.
- 2000 units stay the cap (`GameData.MAX_BATTLE_UNITS`). Step cost must not regress much: **before Task 1** record the
  baseline on `phase-3` with `godot --headless --path . -s tests/scripted_battle.gd -- --preset=field --seed=1 --size=1.99 --profile`
  (about 2000 units; `step_avg`, `step_max`, `PROFILE` line) into `docs/plans/phase-3-notes.md`, and measure the same
  line at the end of every task. A task may add at most 10 % to `step_avg` over the task before it, the phase at most 30 %
  over the baseline; more is fixed in that task (or the cause is named in the notes and the main session rules on it).
- Auto-resolve must stay in agreement with fought battles: `tests/auto_resolve_check.gd` targets `AUTO agree >= 20/24` and
  `AUTO_HOLDOUT agree >= 28/32` (`docs/decisions.md` "Auto-resolve"). Morale, routing and the new computer plan change
  fought outcomes; Task 11 re-fits, and each task that moves outcomes says so in the notes.
- `tools/selfcheck.sh` exit 0 at the end of every task; anything visible gets a screenshot the main session looks at.
- Work on branch `phase-3` in worktree `.claude/worktrees/phase-3`. Never touch the main checkout: the owner plays
  there. Commits end with the session's attribution lines. `docs/plans/phase-3-notes.md` records, per task, what changed
  against this plan and the measured numbers.

## Rulings (planner)

Each is a design choice made without the owner; the reason is one line. They are also repeated where they bite.

1. **Morale and routing in field battles without waves only** (`BattleSim.morale_on`): sieges were just balanced
   (`siege_balance`), a routing defender has no ground to run to, and wave presets (`skirmish`, `last_stand`) are load
   tests that must fight to the last. Sieges and wave battles behave exactly as before.
2. **Every unit has a finite `morale` in its `GameData.UNITS` block, the Dead too.** The design says the Dead never rout and
   crumble when their leader falls; the Dead have no leader until phase 8, and the owner's exit test (rout a larger force)
   is fought against them. The Dead get a morale number of their own; "never rout" returns with their hero in phase 8.
   (Asked as a question to the owner, work continues.)
3. **The hero never routs**; his death is a morale shock to his whole side (`MORALE.hero_fall`). A person steers him.
4. **A routed unit that reaches the arena edge has `fled`**: it leaves the field (flagged `dead` for every loop, so grids
   skip it) but counts as a **survivor** in `BattleResult`, not a loss. A routed unit still on the field when the battle
   ends is a survivor too. Reason: design 10.5 "survives the battle if its side wins" and "armies are beaten, not killed".
5. **A battle ends when one side has no unit that is still fighting** (not dead, not routed, not a structure).
6. **Facing bonuses apply to melee hits only** (x1.25 from the side, x1.5 from behind); arrows do not. A routed unit
   runs with its back to the foe, so it takes rear hits. Braced infantry only brace against what charges its front.
7. **Shield wall and loose are orders on bands**, applied to HOLD bands (a Charge or Follow order returns the band to
   line). Shield wall is infantry only (a unit of another class in the selection stays in line), slow, tight, and its
   protection works only against hits from the front arc. Keys **F5 / F6 / F7** (line / shield wall / loose), beside
   F1 to F4 (Bannerlord keeps formation commands on the F-keys); keyboard only.
8. **The river is a north-south strip across the whole field**, blocked ground like the siege wall (the same `NavGrid`),
   with a bridge (8 m, one) and a ford (30 m, one, on a flank), so units find a crossing by the existing path finding.
   **Shots are not blocked by the river** (arrows fly over water; a bank archer reaches the far bank). Field battles only.
9. **Rivers on the campaign map are a battle ground, not a movement rule.** A node whose `ground` is `"river"` fights its
   field battles across a river. Restricting marches to bridges needs a path rule in `Campaign.move_army`,
   `CampaignAI` and the map generator (phase 6, random maps); doing it on a hand-made map now would be thrown away.
10. **A beaten army retreats to its rally city after a field battle** (`Campaign._rally_node`): routing makes surviving
    losers common, and two hostile armies left on one node would fight again at once.
11. **The computer's numbers live in `GameData.AI_*`**, and its odds use the auto-resolve class weights
    (`CampaignData.AUTO_FIELD_CLASS_DPS`), so what it thinks is "stronger" matches what auto-resolve says.
    (Task 11: auto-resolve's field weights had to move to fit the fought battles; the computer's odds now keep their own
    `GameData.AI_CLASS_DPS` with the weights Tasks 7 to 9 were tuned with. See `docs/decisions.md` "Auto-resolve (phase 3)".)
12. **Gamepad: nothing new** (all new controls are keyboard).

## Review Focus

1. A side whose every unit is routed ends the battle at once; routed or fled units are survivors, not losses; a side with
   only its hero left keeps fighting. Pinned in Task 2.
2. A routed unit with nowhere to run (river bank, corner, a wall of foes, the arena edge behind a river) must not freeze,
   loop or keep the battle from ending: it is cut down or flees. Pinned in Task 2 and Task 5.
3. Wave battles and sieges are untouched: no morale, no rout, `siege_balance` and the old BATTLE lines unchanged. Pinned in Task 2.
4. Two computer sides that both hold good ground facing each other must not stand to the time cap; the stall rule makes
   them close. A computer side with one unit, no infantry, or no enemy in sight does not crash or idle. Pinned in Task 7.
5. A hold or deployment ordered into the water, onto the river line or into a ford; shape orders with mixed classes, an
   empty selection, or a band split in two; a flank charge when the wing point is blocked. Pinned in Tasks 4, 5, 8.

## Task order and routing

| Task | Depends on | Tier |
|---|---|---|
| 1. Facing: flank and rear hits, braced from the front only | – | tier-careful |
| 2. Morale, routing, rally, the end of a battle | 1 | tier-careful (tier-deep from 2026-11-20 22:00 if the main session re-routes it) |
| 3. Wavering and routing markers, HUD counts | 2 | tier-standard |
| 4. Formation shapes: line, shield wall, loose | 1 | tier-careful |
| 5. Rivers in the sim: bridges, fords, the `crossing` preset | 2 | tier-careful |
| 6. Rivers drawn on the battlefield | 5 | tier-standard |
| 7. The computer's field plan: line, shoot first, good ground | 1, 2, 4 | tier-careful |
| 8. The computer flanks and chases | 7 | tier-careful |
| 9. The computer holds and forces crossings | 5, 8 | tier-careful |
| 10. Rivers on the campaign map (battle ground only) | 5, 6 | tier-standard |
| 11. Beaten armies retreat, auto-resolve re-fit | 2, 7, 8, 9 | tier-careful |
| 12. Close (main session) | all | main session |

Order: 1 to 12 one after another in the worktree. tier-deep (Opus) is unavailable until 2026-11-20 22:00: the hard sim
tasks (2, 5, 7, 8, 9) run at tier-careful, and the main session reviews them with extra care.
Progress notes per task (what changed against this plan, measured numbers): `docs/plans/phase-3-notes.md`.

---

### Task 1: Facing: flank and rear hits, braced from the front only

Design 10.5 "Flank and rear attacks". `SimUnit.facing` already exists and is only a picture; it becomes a rule. Where a
melee hit lands, measured as `d = (target.facing . direction from the target to the attacker)`: `d > GameData.FLANK_COS`
(0.5, within 60 degrees of its front) is a **front** hit, `d < GameData.REAR_COS` (-0.5) a **rear** hit, else a **flank**
hit. A flank hit does `GameData.FLANK_DMG` (x1.25), a rear hit `GameData.REAR_DMG` (x1.5). Ranged attackers and structures'
targets are always front. **Braced** (`Combat.charge_applies`): standing infantry still refuses a charge bonus, but only
to a front hit; a flank or rear charge gets its bonus (this is what makes a flank charge worth it). A unit that holds in
formation and has nothing to fight faces its band's facing (today it keeps whatever it last walked in), so "units in
formation face the way the formation faces". The `hit` event gets `side: int` (0 front, 1 flank, 2 rear) for the morale
task.

**Files:** `data/game_data.gd` (`FLANK_COS`, `REAR_COS`, `FLANK_DMG`, `REAR_DMG`), `sim/combat.gd` (`FRONT`, `FLANK`, `REAR`,
`hit_side`, `damage`, `charge_applies`), `sim/battle_sim.gd` (`_hit` event field; `_think` FORMATION branch sets
`u.facing = band.facing` when the unit has no target and stands at its slot), `ui/battle_hud.gd` (`help_pages()` grows to
**four pages**: page 3 stays terrain and siege, new page 4 `_field_help()` = "FIELD RULES", this task writes its
FACING paragraph; fix the charge line "No bonus against infantry that stands still (braced)" to "...that stands still and is
hit from the front"), `game/battle.gd` (`_shots`: the loop over help pages already follows `help_pages().size()`),
`tests/test_combat.gd`, `tests/test_help_pages.gd` (three pages -> four; fits the screen), `tests/test_orders.gd`.

**Interfaces:**
- Produces: `Combat.FRONT := 0`, `Combat.FLANK := 1`, `Combat.REAR := 2`; `Combat.hit_side(a: SimUnit, t: SimUnit) -> int`
  (always `FRONT` for a ranged `a` or a structure `t`); `Combat.damage` multiplies by the side's factor for melee;
  `BattleHud._field_help() -> String` (later tasks append their paragraphs); the `hit` event key `side`.

- [ ] **Step 0:** record the 2000-unit baseline (Global Constraints) in `docs/plans/phase-3-notes.md`; also the six
  scripted battle lines of `tools/selfcheck.sh` and `CAMPAIGN seed=1`, as the "before" for the whole phase.
- [ ] **Step 1: Failing tests** in `tests/test_combat.gd`: a target facing +x with an attacker at +x of it is `FRONT`, at +y
  `FLANK`, at -x `REAR`; the 60 and 120 degree edges fall on the stated side; `Combat.damage` of a spearman on a spearman
  is x1.0 front, x1.25 flank, x1.5 rear; an archer's damage is x1.0 from every direction; a rider with `run >= CHARGE_RUN`
  on a standing spearman gets no charge bonus from the front and gets it from the flank and rear; a moving spearman is
  never braced. In `tests/test_orders.gd`: a HOLD band's idle units face `band.facing` after one think; a hit event
  carries `side`. In `tests/test_help_pages.gd`: four pages, the join is the help text, every page fits.
- [ ] **Step 2: Implement; tests pass.** Keep the sim deterministic (the state-hash tests).
- [ ] **Step 3: Help:** `_field_help()` page with the FACING paragraph (numbers from `GameData`), the changed charge line.
- [ ] **Step 4: Measure** the 2000-unit field line and the six scripted battles (the field and mirror results will move: say
  so in the notes). **Look:** `--shot=build/shots/t1` help page 4 (`_help4.png`) is readable.
- [ ] **Step 5:** selfcheck exit 0; commit `feat: facing: flank and rear hits, braced from the front only`.

### Task 2: Morale, routing, rally, the end of a battle

Design 10.5 "Morale and routing". **Ruling (planner) 1, 2, 3, 4, 5.** Every non-hero unit has `morale` up to
`max_morale` (`GameData.UNITS[key].morale`, default `GameData.MORALE.default`; first values: recruit 45, spearman 65,
hunter 35, archer 45, squire 45, rider 60, swarm 40, charger 50, shooter 30, tuned in step 4). Morale **falls** by:
`MORALE.ally_death` for every own unit that dies within `MORALE.ally_death_r` of it; `MORALE.flank_hit` / `rear_hit` per
melee hit taken from that side; `MORALE.charged` when a charge bonus lands on it; `MORALE.outnumber_rate` per second while
at least `outnumber_min` foes stand in its 3x3 crowd-grid cells and they are `outnumber_ratio` times its friends there;
`MORALE.hero_fall` for every unit of a side whose hero dies. It **recovers** `MORALE.recover_rate` per second when no foe is
within `calm_r`, plus `hero_aura_rate` within `WAR_CRY_RADIUS` of its living hero. At morale <= 0 the unit **routs**
(`routed`, event `rout`): it drops its target, ignores orders and runs at `MORALE.rout_speed` x its speed away from the
nearest foe within `rout_look` (else towards the arena edge nearest its side's start), facing the way it runs, so it takes rear
hits and can be cut down. At the arena edge (`radius + 1` m) it has `fled` (event `fled`, `dead = true` for every loop,
counted as a survivor). A routed unit with no foe within `rally_safe` regains `rally_rate` per second and **rallies** at
`rally_at` x max (event `rally`, back in its band's order). `BattleSim.morale_on` is true only for
`kind == "field"` with no waves; otherwise nothing here runs. `over()` and `winner()` count only fighting units (ruling 5);
`result()` counts fled units and routed survivors as survivors.

**Files:** `data/game_data.gd` (`MORALE` dict, `morale` in every `UNITS` troop block), `sim/sim_unit.gd` (`morale`,
`max_morale`, `routed`, `fled`), `sim/battle_sim.gd` (`morale_on`; `_crowd_push` also counts `_near_foes` and
`_near_friends`; `_hit` morale effects and `last_death`; the morale step in `_think`; `_update_rout`; `_sides_in_play`;
`result`; `routed_share(side) -> float`; `fighting(side) -> int`), `sim/formations.gd` (`assign` skips routed units),
`view/unit_renderer.gd` (a `fled` unit is released at once, no tipping over), `tests/test_morale.gd` (new),
`tests/test_sim_core.gd`, `tests/test_presets.gd`.

**Interfaces:**
- Consumes: the `hit` event `side` and `Combat.hit_side` (Task 1).
- Produces: `SimUnit.morale/max_morale: float`, `routed/fled: bool`; `BattleSim.morale_on: bool`; `routed_share(side: int) ->
  float` (routed share of the side's living troops, 0 with none); `fighting(side: int) -> int`; `last_death: float` (sim time
  of the latest death, for Task 7); events `{kind="rout", id}`, `{kind="rally", id}`, `{kind="fled", id}`;
  `GameData.MORALE` keys as named above plus `waver_at := 0.5` (Task 3).

- [ ] **Step 1: Failing tests** in `tests/test_morale.gd`: a unit loses `ally_death` per death within the radius and none
  beyond it; a rear hit costs `rear_hit`; a charged hit costs `charged`; an outnumbered unit (6 foes, 2 friends) loses
  `outnumber_rate` per second and a calm one recovers; the hero's death costs every own unit `hero_fall`; the hero never
  routs; a unit at morale 0 routs, takes no order (a CHARGE order leaves it running), moves away from the foe, and an
  attacker that catches it hits it from the rear (x1.5); it rallies after `rally_safe` calm seconds and not while a foe
  is near; it `fled`s at the edge, is `dead`, and shows as a survivor in `result()`. End of battle: a side whose every unit
  is routed makes `over()` true with the other side the winner, its routed units survivors; a side with only its hero left
  is still in play. Untouched modes: a `skirmish` and a `siege` sim never set `routed` on anyone and their
  `state_hash` after 300 steps equals the hash from before this task (record it in the test as a constant from `main`).
  Edge: a routed unit boxed in by blocked ground (no path) neither loops nor blocks `over()`: the battle ends.
- [ ] **Step 2: Implement; tests pass.** Morale runs in `_think` (every 0.2 s, dt = `THINK_EVERY * STEP`) except the death
  and hit effects, which run where the event happens. No random numbers. Mind `_dead[]`, the grids and `_wall[]` when a
  unit flees.
- [ ] **Step 3: Measure** the six scripted battles and the 2000-unit field line: step cost against the notes' baseline, and
  per field preset (seeds 1 to 3) the loser's routed share when the battle ends and the battle length against before.
  **Tune** `MORALE` and the unit values until, in `field` and `mirror`, the loser routes at least 30 % of its troops
  before the winner has lost half of its own, and a side rarely routes in the first 10 seconds. Record the final values.
- [ ] **Step 4: Help:** the MORALE paragraph in `_field_help()` (what lowers it, rout, rally, the hero, "armies are beaten, not
  killed"); the Dead and Humans differ only by unit numbers.
- [ ] **Step 5:** selfcheck exit 0 (`last_stand` peak and `field` peak checks included); commit
  `feat: morale and routing in field battles`.

### Task 3: Wavering and routing markers, HUD counts

Design: "Shown to the player with a simple marker on wavering and routing groups." A band is **wavering** when the mean
morale share of its living troops is under `MORALE.waver_at` (0.5) with none routed, **routing** when at least a third
of it is routed. Total War convention: you see your own wavering and routing bands, and the enemy's routing ones only.

**Files:** `sim/battle_sim.gd` (`morale_marks`), `view/battle_view.gd` (`set_morale_marks`, pooled flat markers like the
hold arrows), `game/battle.gd` (`_slow_tick` sets them), `ui/battle_hud.gd` (the order menu rows show the counts),
`tests/test_morale.gd`, `tests/test_battle_view.gd`, `tests/test_battle_scene.gd`, `tests/test_no_key_hints.gd` (still passes).

**Interfaces:**
- Consumes: `SimUnit.morale/routed` (Task 2).
- Produces: `BattleSim.morale_marks(viewer: int) -> Array[Dictionary]`, each `{pos: Vector2, state: String ("waver"|"rout"),
  side: int, n: int}`, one per band and state (the band's units in that state, centre); only the viewer's own bands in either
  state and other sides' `rout`; `BattleView.set_morale_marks(marks: Array[Dictionary])`, `morale_marker_count() -> int`.

- [ ] **Step 1: Failing tests:** a band with a third of its units routed gives one `rout` mark at their centre and one `waver`
  mark is not added for it; a calm band gives none; the viewer sees no mark for an enemy band that only wavers but sees
  its rout; marks follow the units on the next `_slow_tick`; the HUD row of a group with 14 wavering and 6 routing troops
  reads `... - Hold (14 wavering, 6 routing)` and has no key text; `BattleView.morale_marker_count()` equals the marks.
- [ ] **Step 2: Implement.** Amber chevron for wavering, red double chevron for routing, flat above the band's centre
  (a `MeshInstance3D` pool as for `set_hold_marks`, side colour not used: the state is the message).
- [ ] **Step 3: Look:** `render_battle_shot.gd --preset=field --watch --seconds=40 --distance=70` (add `--hold`-style flag
  `--morale` only if the markers do not show on their own): markers over a wavering and a routing band, read at 1280x800;
  the HUD order menu with counts.
- [ ] **Step 4:** selfcheck exit 0; frame cost note; commit `feat: wavering and routing markers`.

### Task 4: Formation shapes: line, shield wall, loose

Design 10.5 "Formation shapes". **Ruling (planner) 7.** `GameData.SHAPES = { line = {name, file, row}, wall = {name,
classes = ["inf"], file, row, speed, ranged_in, charge_taken, front_only = true}, loose = {name, file, row, ranged_in, dmg_out} }`
(first values: line = today's `FORMATION_FILE` 1.5 and `FORMATION_ROW` 1.4; wall file 1.0, row 1.0, speed x0.6,
ranged_in x0.5, charge_taken x0.5 (a charge multiplier `c` becomes `max(1, c * 0.5)`), front_only; loose file 3.0, row 2.4,
ranged_in x0.6, dmg_out x0.8, tuned in step 4). A shape is a property of a HOLD band (`band.shape`, default `"line"`); a unit's
effective shape is its band's if its class is in `classes` (absent = all) else `"line"`. Spacing in `Formations._block` uses the
shape's `file` and `row`; `_set_mods` applies `speed`; `Combat` applies `ranged_in` to arrows, `charge_taken` to the charge
bonus and `dmg_out` to the shape's own melee damage, and a `front_only` shape only against `FRONT` hits (Task 1), so a shield
wall hit in the flank loses its protection. A Charge, Follow or Halt order returns the band to line. The order menu shows
the shape beside the order; keys F5 / F6 / F7 set line / wall / loose on the selection (keyboard only; listed under
"Gamepad deferred to phase 11"; data-driven: one `shape_<key>` action per `SHAPES` key, `KEY_F5 + index`).

**Files:** `data/game_data.gd` (`SHAPES`), `sim/battle_sim.gd` (`set_shape`, band dictionaries get `shape`, `_think` copies
the effective shape to `SimUnit.shape`, `_set_mods`), `sim/formations.gd` (spacing by shape), `sim/combat.gd`,
`sim/sim_unit.gd` (`shape: String`), `sim/sim_side.gd` (band doc), `game/controls.gd` (`shape_*` actions), `game/battle.gd`
(input to `sim.set_shape`), `ui/battle_hud.gd` (row text, `_field_help()` SHAPES paragraph, command list), `tests/test_shapes.gd`
(new), `tests/test_combat.gd`, `tests/test_no_key_hints.gd`, `docs/decisions.md` ("Gamepad deferred to phase 11").

**Interfaces:**
- Consumes: `Combat.hit_side` (Task 1).
- Produces: `BattleSim.set_shape(side: int, ids: Array[int], shape: String) -> void` (no-op for an unknown shape, an empty or
  all-dead selection; a band only partly selected is split into a new band that keeps order, anchor, facing and width);
  `BattleSim.shape_of(side: int, group: String) -> String` ("" when the group's units differ or there are none);
  `SimUnit.shape: String`; `GameData.SHAPES`.

- [ ] **Step 1: Failing tests** in `tests/test_shapes.gd`: 40 spearmen held in `wall` stand in a block narrower and shallower
  than in `line` for the same `width`; walking speed x0.6; an archer in a selection set to `wall` stays `line` and the
  spearmen change; a shield wall takes x0.5 of an arrow's damage and a charge multiplier of 2.6 becomes 1.3 from the front
  but is 2.6 from the flank and the rear; `loose` takes x0.6 arrows, deals x0.8 in melee, stands 3.0 m apart; a CHARGE order
  after `wall` puts the band back to `line`; `set_shape` on half a band splits it and keeps its anchor and facing; an unknown
  shape, an empty selection and a dead selection do nothing; F5 / F6 / F7 are bound with no gamepad event; the HUD row shows
  `Hold, Shield wall`; the help names the three shapes with numbers from `SHAPES`.
- [ ] **Step 2: Implement; tests pass.** **Step 3: Measure** the six scripted battles (the computer never sets a shape yet:
  results must equal Task 3's) and the 2000-unit line. **Step 4: Look:** a `--hold` shot of 80 spearmen in each shape
  (`render_battle_shot.gd`, add `--shape=line|wall|loose` for the first band): the three blocks read as different.
- [ ] **Step 5:** selfcheck exit 0; commit `feat: formation shapes: line, shield wall, loose`.

### Task 5: Rivers in the sim: bridges, fords, the `crossing` preset

Design terrain table (River, Bridge, Ford) and "Units find their way to a crossing on their own when ordered across".
**Ruling (planner) 8.** `GameData.RIVER = {name = "River", at = 0.5, width = 14.0, bridges = 1, bridge_w = 8.0, fords = 1,
ford_w = 30.0, terrain_gap = 6.0, desc = "..."}`; `GameData.TERRAIN` gets `"ford"` (`name = "Ford"`, `speed = 0.5`,
`no_charge = true`, `dmg_out = 0.8`, `placed = "river"`, desc) and `BattleSetup.random_terrain` skips entries with a `placed`
key (the help lists every TERRAIN entry, so the ford appears with its numbers). The river is the vertical strip of width
`RIVER.width` at `arena.position.x + arena.size.x * RIVER.at`, blocked ground (`blocks`, piece `"river"`) except the
crossings; crossing gaps are whole `NavGrid.CELL` multiples. A bridge is at the arena's middle (seeded jitter of 10 % of its
height); a ford at 20 % or 80 % of the height, the side drawn from the seed. The sim makes the ford's terrain circles itself
(radius `RIVER.width / 2 + 1`, spaced 1.2 radii along the gap) from `setup.crossings`, so a later `st.terrain = ...` cannot
drop them. **Arrows are not blocked by a river:** `over_wall` returns false when `defender < 0` (walls exist only in sieges).
A hold ordered into water or a blocked cell ends on the nearest free ground, as the gate rule does. Field battles only; the
siege is unchanged.

**Files:** `data/game_data.gd` (`RIVER`, `TERRAIN.ford`), `sim/battle_setup.gd` (`rivers: Array[Rect2]`, `crossings`,
`add_river(rng)`, `river_clear() -> Array[Rect2]`, `random_terrain` skips `placed`), `sim/battle_sim.gd` (`river: Rect2`,
`crossings`, ford terrain in `_init`, `over_wall`, hold-order clamp, `bank_of`, `crossing_mouth`), `game/presets.gd` (preset
`crossing`: `Presets.names()` grows to seven; Humans `{spearman = 80, recruit = 40, archer = 60, rider = 20}` hold, Dead
`{swarm = 360, charger = 30, shooter = 30}` attack, more than twice as many; `BattleSetup.holder = 0`, see Task 7), `tools/selfcheck.sh` (loop adds
`crossing`; it must end with a winner), `tests/test_river.gd` (new), `tests/test_presets.gd`, `tests/scripted_battle.gd`
(nothing if it takes `Presets.names()`), `tests/render_battle_shot.gd` (`--river` adds a river to any field preset).

**Interfaces:**
- Produces: `BattleSetup.rivers: Array[Rect2]`, `crossings: Array[Dictionary]` (`{kind: "bridge"|"ford", rect: Rect2}`, the gap,
  as wide as the river), `add_river(rng: RandomNumberGenerator) -> void` (after `arena` is set, before terrain),
  `river_clear() -> Array[Rect2]` (the strip grown by `RIVER.terrain_gap`, passed as `clear` to `ground_terrain` /
  `random_terrain`); `BattleSim.river: Rect2` (zero-size without one), `crossings`, `bank_of(p: Vector2) -> int` (-1 west, +1
  east of the river's middle), `crossing_mouth(k: int, bank: int, d: float) -> Vector2` (the point `d` m from crossing `k`'s
  edge on `bank`'s side, middle of the gap in y), `BattleSetup.holder := -1` (declared here, used by Task 7).

- [ ] **Step 1: Failing tests** in `tests/test_river.gd`: after `add_river` every y of the arena at the river's x is blocked
  except inside a crossing (walk y in 1 m steps) and crossings are 8 and 30 m, on whole cells; a unit ordered across ends on
  the far bank having walked through a crossing, never through water; with the bridge the only crossing (`fords = 0`) 40
  spearmen cross in a column and 400 take longer than 40 (the bridge is the choke); a rider in the ford gets no charge bonus
  and moves at half speed; an archer on one bank hits a target on the other across 12 m of river; a HOLD ordered at the river's
  middle ends on a bank; ground terrain never lands within `terrain_gap` of the river; the `crossing` preset with every
  side computer-played ends with a winner (seeds 1 to 3) and no unit ever stands in water; 20 units and 2000 units both work.
  A routed unit with the river behind it and no crossing near neither loops nor blocks the end of the battle.
- [ ] **Step 2: Implement; tests pass** (state-hash tests unchanged for battles without a river).
- [ ] **Step 3: Measure** `crossing` (humans vs 2.1x Dead, scripted, seeds 1 to 3: winner, time, `step_avg`) and the 2000-unit
  field line with `--river` (path finding through one bridge: `PATHS_PER_STEP` is 24, check no unit waits long for a path).
- [ ] **Step 4:** selfcheck exit 0; commit `feat: rivers in the sim: bridges, fords and a crossing preset`.

### Task 6: Rivers drawn on the battlefield

The river, the bridge and the ford are drawn from sim state in `BattleView`, in the same ink-and-mud look as the ground.

**Files:** `view/battle_view.gd` (`_build_river`: water strips between crossings, a bridge deck with rails, a ford of pale
gravel under shallow water; the `_build_feature` match gets `"ford"` so a ford terrain feature never hits the `push_error`),
`view/city_view.gd` call site in `setup` (`CityView` only when `sim.kind == "siege"`, a river's blocks are not a town),
`ui/battle_hud.gd` (`_field_help()` gets a RIVER paragraph from `GameData.RIVER` and the ford terrain line),
`game/battle.gd` (the deployment camera and `_start_focus` unchanged: check they frame a river battle), `tests/test_battle_view.gd`.

**Interfaces:** Consumes `BattleSim.river`, `crossings` (Task 5). Produces: `BattleView.river_nodes: Array[Node3D]` (water,
bridge, ford), `ground_height_at` returns the bridge deck's height on a bridge (`BRIDGE_LIFT`, a few centimetres).

- [ ] **Step 1: Failing tests:** a view of the `crossing` preset has one water node per gap-separated strip and one node per
  crossing; no `CityView` node; the view of a siege is unchanged; a unit standing on the bridge is drawn at the deck's height.
- [ ] **Step 2: Implement.** Water: a flat darker-than-ground surface slightly above it with a faint lighter flow stripe
  (unlit or lightly lit, `MARSH_TINT` family); bridge: planks and two rails, width = the gap; ford: lighter ground strip
  with a few stones, water tinted thin.
- [ ] **Step 3: Look:** `render_battle_shot.gd --preset=crossing --watch --seconds=20 --focus=<river middle> --distance=90`, and a
  close one on the bridge (`--distance=30`), and `--preset=field --river` at `--distance=140`: water, bridge and ford read
  as three different things, units on the bridge stand on the deck, the HUD help page 4 shows the river paragraph.
- [ ] **Step 4:** selfcheck exit 0; frame cost note; commit `feat: rivers, bridges and fords drawn on the battlefield`.

### Task 7: The computer's field plan: line, shoot first, good ground

Owner 2026-11-16: "AI needs to properly use tactics and formations, not just almost always charge." **Ruling (planner) 11.**
`SideAI.think` for a field battle with no waves (`not sim.morale_on` keeps today's "all charge" for wave presets) calls
`_field(sim, side)` once a second. It measures `odds = power(side) / power(foes)` where `power` is Lanchester's
(sum of `dmg / attack_time` x `CampaignData.AUTO_FIELD_CLASS_DPS[cls]`) x (sum of hit points) over fighting units, finds the
foes' centre and its own, `axis` = own to foe, and picks a **stance**, stored in `SimSide.plan` (`{stance, anchor, since}`):

- **charge** when the foe is broken (`routed_share(foe) >= GameData.AI_BROKEN` 0.35, or it has nobody fighting), or
  nothing has died for `AI_STALL` (30 s, `sim.last_death`, so two sides that both wait still close), or `odds >= AI_CHARGE_ODDS`
  (1.5) and `sim.time >= AI_FORM_TIME` (6 s): every group `CHARGE` (as today).
- **hold** otherwise: infantry `HOLD` at the anchor facing the foe, in `wall` shape while `odds < 1` and the foe has
  ranged troops; ranged `HOLD` `AI_RANGED_BEHIND` (6 m) behind the infantry's anchor on the axis (they shoot whatever comes
  within reach); cavalry `HOLD` on the wings 10 m behind the line (Task 8 sends them round). The anchor is the side's start
  at first.
- **Good ground:** when the side is the **holder** (`BattleSim.holder`, `BattleSetup.holder`, set to 1 for every campaign field
  battle in `Campaign._base_setup`, the army that stood on the node) or `odds < AI_HILL_ODDS` (1.0), and a hill feature
  (`sim.terrain`, kind `hill`) lies within `AI_HILL_REACH` (90 m) of its centre and nearer to it than to the foe, the anchor
  is that hill's front edge (centre + toward-foe x 0.5 x radius), the ranged group on the hill behind it. Never a forest or
  marsh. Walking to the anchor in a hold is by the HOLD order itself.
- **Advance:** when `odds >= AI_CHARGE_ODDS` but still forming, or when strong and the foe has ranged troops outranging
  ours: the infantry anchor steps `AI_ADVANCE_STEP` (8 m) towards the foe each second until its nearest foe is within
  `AI_CHARGE_RANGE` (30 m), then the infantry charges (the run-up earns the charge bonus) while the ranged keep holding
  `AI_RANGED_BEHIND` behind it and shooting; ranged charge only when no melee is left on their side or the foe is broken.

Never a repeated HOLD to the same point (`_hold` already guards it: a repeat makes a new band and everybody re-thinks).

**Files:** `data/game_data.gd` (`AI_FORM_TIME`, `AI_CHARGE_ODDS`, `AI_BROKEN`, `AI_STALL`, `AI_RANGED_BEHIND`, `AI_ADVANCE_STEP`,
`AI_CHARGE_RANGE`, `AI_HILL_REACH`, `AI_HILL_ODDS`), `sim/side_ai.gd` (`_field`, `power`, `_stance`), `sim/sim_side.gd` (`plan`),
`sim/battle_setup.gd` (`holder`; the field of Task 5), `sim/battle_sim.gd` (`holder`), `campaign/campaign.gd` (`_base_setup`
sets `st.holder = 1` for a field battle), `ui/battle_hud.gd` (nothing: the plan is not a player rule), `tests/test_field_ai.gd`
(new), `tests/test_presets.gd`, `tests/test_sim_core.gd` (any test that relied on a field AI charging at once).

**Interfaces:**
- Consumes: `routed_share`, `last_death` (Task 2), shapes (Task 4), `BattleSetup.holder` (declared in Task 5).
- Produces: `SideAI.power(sim: BattleSim, side: int) -> float` (fighting units only; 0 with none), `SideAI.odds(sim, side) -> float`,
  `SimSide.plan: Dictionary`, `BattleSim.holder: int`.

- [ ] **Step 1: Failing tests** in `tests/test_field_ai.gd` (two computer sides, `Presets`-like setups on an open 320 x 200
  arena, no waves): after 8 s the AI's infantry stand in a line in front, its archers behind it on the axis, its riders on the
  wings; a side with 3x the power charges after `AI_FORM_TIME` and one with 0.5x does not charge for 20 s; a weaker holder
  with a hill 60 m away stands on it within 25 s and an attacker never does; no hill within `AI_HILL_REACH`, or a forest, and
  it holds in place; the advancing side's infantry charge once within `AI_CHARGE_RANGE` while its archers keep their
  distance and shoot (archers' first `hit` events are before the infantry's first melee `hit`); an equal pair that both hold
  closes after about `AI_STALL` seconds without a death and the battle ends (never the 1200 s cap); a broken foe makes every
  group charge; a wave battle (`skirmish`) still charges at once; a side with only archers, only cavalry, or one unit, and a
  side with no foe in sight, do not error.
- [ ] **Step 2: Implement; tests pass.**
- [ ] **Step 3: Measure** the six scripted battles + `crossing`, seeds 1 to 3: battle length, winner, `step_avg`. The `field`
  preset must still deploy 1000+ units and end before the cap; note how the outcome moved. 2000-unit line.
- [ ] **Step 4: Look:** `--preset=field --watch --seconds=8 --distance=110` and `--seconds=30`: a line, archers behind, riders on
  the wings, then the charge (`_1s`, `_15s` shots: `-- --shot=build/shots/t7` with a person-less watch if needed).
- [ ] **Step 5:** selfcheck exit 0; commit `feat: the computer forms a line, shoots first and holds good ground`.

### Task 8: The computer flanks and chases

Owner exit test: win by a flank charge. The computer uses its cavalry the same way. In the **hold** and **advance** stances of
Task 7 the cavalry group goes to a **wing point** `W`: the foes' front centre moved sideways (perpendicular to the axis) by half
the foes' infantry width plus `AI_FLANK_MARGIN` (25 m), kept `HOLD_MARGIN` inside the arena, at least the foes' longest ranged
reach from any foe archer. It picks the side whose `W` is free ground (not blocked, not forest, marsh or hill) and with fewer
foe cavalry within 40 m, ties to the lower y, and `HOLD`s there facing the foe. It **charges** when its infantry is engaged
(at least `AI_FLANK_ENGAGED` 0.2 of its infantry has a foe within 3 m) or the stance turns to charge; from the wing the nearest
foes are the line's end and rear, and cavalry already prefers ranged targets. When the foe is broken (stance charge by
`AI_BROKEN`) cavalry and everything else chases routed units (rally prevention). If `W` is blocked on both sides, the cavalry
holds behind the line as in Task 7. A side with no cavalry does nothing more.

**Files:** `data/game_data.gd` (`AI_FLANK_MARGIN`, `AI_FLANK_ENGAGED`), `sim/side_ai.gd` (`_wing_point`, the cavalry branch of
`_field`), `tests/test_field_ai.gd`, `docs/plans/phase-3-notes.md` (the flank-charge measurement).

**Interfaces:** Consumes Task 7's `_field`, `power`, `SimSide.plan`. Produces: `SideAI._wing_point(sim, side) -> Vector2`
(`Vector2.INF` when both wings are blocked).

- [ ] **Step 1: Failing tests:** with 60 spearmen a side and 12 riders on one side, the riders stand at `W` (out of the foes'
  reach) after 10 s and none stands inside the foe line; they charge when 20 % of the infantry is engaged and then at least
  half of their first ten `hit` events have `side >= FLANK` (the flank or rear); `W` blocked on one side (a river strip or a
  forest) picks the other, blocked on both holds behind the line; a foe with cavalry on one wing sends ours to the other; a
  smaller computer army (e.g. 100 against 160) with the flank charge routs the larger one: `routed_share(foe) >= 0.35`
  before the computer side has lost half of its own (seed 1 to 3; pick the numbers that hold and write them in the test);
  a broken foe is chased: riders' hits on routed units are rear hits; no cavalry: no error.
- [ ] **Step 2: Implement; tests pass.** **Step 3: Measure** all scripted battles + 2000-unit line; the notes get the flank
  numbers (riders' flank and rear share of hits, how often the weaker side wins with and without the flank plan).
- [ ] **Step 4: Look:** a `--watch` shot at 12 s and 22 s of a `field` battle (`--distance=120`): riders on the wing, then in the
  flank; look at it.
- [ ] **Step 5:** selfcheck exit 0; commit `feat: the computer flanks with its cavalry and chases a broken foe`.

### Task 9: The computer holds and forces crossings

"The computer using flanks and holding crossings." On a map with a river (`sim.river` has an area), `_field` has a
**river plan** with the same stance choice as Task 7 (odds, stall, broken). **Holding** (the side is the holder or `odds <
AI_HILL_ODDS`): for every crossing its infantry `HOLD`s a block on its own bank `AI_BRIDGE_STANDOFF` (5 m) from the
crossing's edge, as wide as the crossing (`width = floor(gap / SPACING)`, bridge about 5 abreast, deeper behind), ranged
`HOLD` behind it within `0.8 x reach` of the far mouth (so they shoot whatever comes out), cavalry stays back (the shape of
Task 7). Infantry is shared over the crossings by width. **Forcing** (stronger): ranged troops go to the bank at
`0.8 x reach` from the foe's nearest crossing-holder and shoot; after `AI_COVER_TIME` (10 s) the infantry charges over the
bridge while cavalry and a quarter of the infantry (`AI_FORD_SHARE`) charge over the ford, the flank of Task 8 by water; the
rest as in a normal charge. The ford's slow and no-charge-bonus rules are taken as they are, and the computer does not
fight in it on purpose: it crosses and forms on the far bank when it has time, else charges.

**Files:** `data/game_data.gd` (`AI_BRIDGE_STANDOFF`, `AI_COVER_TIME`, `AI_FORD_SHARE`), `sim/side_ai.gd` (`_river_hold`,
`_river_force`), `tests/test_river_ai.gd` (new), `tests/test_field_ai.gd`.

**Interfaces:** Consumes `BattleSim.river`, `crossings`, `bank_of`, `crossing_mouth` (Task 5), Task 7 and 8. Produces nothing new.

- [ ] **Step 1: Failing tests** in `tests/test_river_ai.gd`: the `crossing` preset, humans (holder, 200) against 2.1x Dead, both
  computer: at 60 s fewer than 15 % of the Dead's infantry stands on the humans' bank and the bridge mouth is held (a Human
  line at its mouth); the same armies with the Dead holding and the Humans attacking: Humans' archers shoot across before any
  Human crosses, then infantry takes the bridge and cavalry the ford; an equal pair with both holding closes after the stall
  time and the battle ends; no crossing used by a unit is ever left standing in water at the end; a river with the bridge
  only (`fords = 0`) and one with no crossing at all (a degenerate setup) do not error and end (cap). Determinism: the same
  seed twice gives the same `state_hash`.
- [ ] **Step 2: Implement; tests pass.** **Step 3: Measure** `crossing` seeds 1 to 3 (who wins, time, losses, how many crossed) and
  the same with the sizes swapped; and the 2000-unit line with `--river` for step cost.
- [ ] **Step 4: Look:** `render_battle_shot.gd --preset=crossing --watch --seconds=25 --focus=<bridge> --distance=70`: the line at the
  bridge mouth, archers behind it, the crush on the bridge.
- [ ] **Step 5:** selfcheck exit 0; commit `feat: the computer holds bridges and forces crossings`.

### Task 10: Rivers on the campaign map (battle ground only)

Design 8 and plan.md: "a road that crosses a river means a battle there is fought over the crossing". **Ruling (planner) 9:**
this task is the whole of it in phase 3; the march rule (only over a bridge or ford) is left to phase 6 with the map
generator (listed in the notes and `docs/plan.md`). `CampaignData.GROUND` gets `"river"` (the plain's cover and weights, plus
`river = true`); the nodes on the roads 1-6-7 and 10-11-9 (nodes 6 and 11) get `ground = "river"`. `Campaign.battle_setup`
adds the river (`add_river`) for a field battle on such a ground, before the terrain, and passes `river_clear()` with the
deploy strips. The war map draws a short wavering ink river across the road at such a node, and the ground chip names it.
Auto-resolve ignores rivers (a calculated battle has no ground; stated in the notes). A save needs no change (`MAP` is code).

**Files:** `data/campaign_data.gd` (`GROUND.river`, nodes 6 and 11), `campaign/campaign.gd` (`battle_setup`), `ui/ink.gd`
(`Ink.river(ci, at, along, length, seed)`: two wobble lines and ripples), `ui/map_screen.gd` (`_draw_ground`, the terrain
chip), `tests/test_handover.gd`, `tests/test_map_screen.gd`, `tests/test_ink.gd`, `tests/scripted_campaign.gd` (only if a bot
breaks).

**Interfaces:** Consumes `BattleSetup.add_river`, `river_clear` (Task 5). Produces `CampaignData.GROUND.river` (`river = true`).

- [ ] **Step 1: Failing tests:** a pending field battle at node 6 gives a setup with `rivers` and `crossings`, at node 4 (forest)
  none; the deploy strips and the river are free of terrain; the same seed gives the same setup; `sally` and siege battles
  never get a river; the map screen draws a river mark at nodes 6 and 11 and the focused node's ground chip reads River; a
  campaign save and load is unchanged; `SAVE_VERSION` unchanged.
- [ ] **Step 2: Implement; tests pass.** **Step 3: Look:** `-- --campaign-shot=build/shots/t10` (the war map with the two river
  marks, readable at 1280x800) and a campaign field battle at node 6 (`render_battle_shot.gd --preset=field --river`).
- [ ] **Step 4: Measure** `scripted_campaign --seed=1` before and after (`CAMPAIGN` line in the notes; the ground of two nodes changed).
- [ ] **Step 5:** selfcheck exit 0; commit `feat: river grounds on the campaign map`.

### Task 11: Beaten armies retreat, auto-resolve re-fit

Routing leaves survivors on the losing side, so two things follow. **(a) Ruling (planner) 10:** after a fought or calculated
*field* battle (`pb.kind == "field"`), each army of the losing side that still has troops moves to `_rally_node(faction)` and
has no moves left that round (nothing changes in sieges, the garrison, or when it is already on its own city's node); an
army with no troops is removed as today. **(b)** Auto-resolve is re-fitted against fought battles that now include morale,
routing, facing and the computer's field plan: `AutoResolve.resolve` lets the loser of a field battle keep
`CampaignData.AUTO_ROUT_KEEP` of its troops (fitted: the fought loser's surviving share), and `AUTO_FIELD_CLASS_DPS`,
`AUTO_FIELD_LOSS` and `AUTO_JITTER` are re-fitted by the search the earlier phases used (`docs/decisions.md` "Auto-resolve").

**Files:** `campaign/campaign.gd` (`apply_result` retreat), `campaign/auto_resolve.gd` (`resolve`: loser keeps), `data/campaign_data.gd`
(`AUTO_ROUT_KEEP`, re-fitted weights), `tests/auto_resolve_check.gd` (prints `AUTO_LOSER loser_err=` beside the others; the
fought data is re-made), `tests/test_handover.gd`, `tests/test_campaign_turns.gd`, `tests/test_auto_resolve.gd`,
`docs/decisions.md` ("Auto-resolve (phase 3)" with before and after).

**Interfaces:** Consumes Tasks 2 to 9 as built. Produces `CampaignData.AUTO_ROUT_KEEP: float`.

- [ ] **Step 1: Failing tests:** a field battle won by side 0 with survivors on side 1 moves side 1's armies to its rally city and
  sets their `moves_left` to 0, the winner stays on the node; the loser already on its own city's node stays; a siege result
  does not move anyone; a calculated field battle keeps `AUTO_ROUT_KEEP` of the loser (rounded down, none for a 1-man army);
  `scripted_campaign` still ends without errors and no two hostile armies share a node at the start of a round.
- [ ] **Step 2: Implement (a) and the loser rule; tests pass.**
- [ ] **Step 3: Measure and fit:** run `godot --headless --path . -s tests/auto_resolve_check.gd -- --fight=I/12` for I = 0..11 in
  parallel (about 75 s), then the report; first the numbers **before** any refit (`AUTO agree`, `AUTO_HOLDOUT agree`,
  `loss_err`, `AUTO_LOSER`), then refit `AUTO_FIELD_CLASS_DPS`, `AUTO_FIELD_LOSS`, `AUTO_ROUT_KEEP` by the same grid search; round
  values next to the optimum. **Targets: `AUTO agree >= 20/24`, `AUTO_HOLDOUT agree >= 28/32`**; if a target cannot be met,
  say so in `docs/decisions.md` with the best found and the cause (stop and tell the main session, do not loosen a target).
- [ ] **Step 4:** selfcheck exit 0, `CAMPAIGN seed=1` line old vs new in the notes; commit
  `feat: beaten armies retreat, auto-resolve re-fitted to morale and the computer's plan`.

### Task 12: Close (main session)

- [ ] Whole-branch review by a fresh reviewer on the most capable model available (tier-deep if it is past 2026-11-20 22:00,
  else tier-careful); one fix wave; scoped re-review. Review Focus items 1 to 5 each checked by a named test.
- [ ] `tools/selfcheck.sh` exit 0; the seven `BATTLE` lines and the `CAMPAIGN` line old (the baseline in the notes) against
  new; the 2000-unit field line against its baseline (at most +30 % `step_avg`); `tests/siege_balance.gd` results unchanged
  (sieges have no morale: if they moved, find why before merging).
- [ ] Screenshots of every changed screen looked at: the four help pages, order menu with shapes and counts, morale markers, the
  river and bridge and ford, the computer's line and flank, the campaign map with its river marks.
- [ ] `CLAUDE.md` (files: `sim/` morale and shapes, `SideAI` plan, new tests; commands: the `crossing` preset, `--river`,
  F5 to F7; the "known hard-coded spots" note), `docs/design.md` (10.5: morale, facing, shapes and river are now built; the
  rulings), `docs/plan.md` status table (phase 3 built, the river march rule moved to phase 6), `docs/decisions.md` (all rulings
  with numbers, "Gamepad deferred to phase 11": F5 to F7), `tasks/todo.md` handoff.
- [ ] Merge `phase-3` into `main` (`git merge --no-ff`), `godot --headless --path . --import` in the main checkout, check its
  output for ERROR, selfcheck on `main`.
- [ ] Owner playtest in `docs/owner/user_task.md` (a new task 19 beside 17 and 18, never ticked by Claude). Exit test: (1) `field`
  as the Humans: **win by a flank charge that routs a larger force**, send the riders round a wing with a Hold, then Charge
  when the lines meet; look for the amber and red markers and the broken Dead running; (2) `crossing` as the Humans (200
  against 420): **hold the bridge**, shield wall at the mouth (F6), archers behind; and once as the Dead forcing it; (3) does
  the computer still "just charge"? (a field battle at normal size, and a campaign battle at node 6 on the river); (4) is
  the rout too quick or too slow; the Dead running away: right or should they never rout (question below); (5) beaten
  armies now retreat to their city after a field battle.
- [ ] Owner questions in `docs/owner/user_task.md`: should the Dead rout like everybody (phase 3) or never rout and crumble when a
  leader falls (design, needs their hero: phase 8)? Should marches be limited to bridges and fords (phase 6 with the random
  map)? Siege morale (defenders on a wall breaking) is left out: wanted?
