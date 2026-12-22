# Phase 10 Part 1: battle effects (plan, 2026-12-22)

Design: `docs/plans/phase-10-design.md` section 1. Branch `phase-10` from `main`, worktree `.claude/worktrees/p10`; each
task in its own worktree `p10-tN` from `phase-10`. Task code first by `oc-agent --local` (Qwen), then the free
OpenRouter model, else a `tier-careful` agent.

## Global rules

- The sim never changes for looks: no new events, no changed results. The view reads the events it already gets:
  `hit` (attacker, target, ranged, charged, side, impact; sent when the blow or shot lands in the sim, there are no
  misses), `death` (id), `spell` (spell, at, radius, side, caster, target, amount, harm), `rock` (at, radius, by, side),
  `gate_hit`, `tower_break`, `wall_break`, `raise`.
- Data-driven: what a troop shoots and what a spell looks like are data fields in `data/game_data.gd`, never `if key ==`.
- Everything is pooled (no node made per shot after warm-up); a missile kind is one `MultiMeshInstance3D`.
  60 fps at 400 units on the desktop (RX 9060 XT).
- Layers: `view/` reads the sim, never writes it.
- Tests: `godot --headless --path . -s tests/run.gd -- --only=<part>`; no full self-check in task agents.
- Commit named files only, message ends with the Co-Authored-By line.

## Review focus

1. A frame that runs several sim steps passes `step_events` (BUG-56): every shot of every step must fly, none twice.
2. A shooter that dies before its missile lands: the missile still flies and lands (it holds positions, not ids).
3. A target killed by a missile must not fall before the missile reaches it, and must still fall if the battle ends,
   the view is freed or the unit's slot is reused.
4. Heroes have reach 6 to 6.5 (over `RANGED_REACH` 5), so their melee `hit` events say `ranged = true`: no missile for
   a unit without a `missile` field.
5. 400 archers shooting together: pools capped, the oldest stuck arrow is reused first, frame time stays flat.

### Task 1: missile data and flying missiles

**Files:** `data/game_data.gd`, new `view/missiles.gd`, `view/battle_view.gd`, `tests/test_missiles.gd`,
`tests/test_battle_view.gd`.
- [ ] Data: `GameData.MISSILES` = kind -> `{ speed (m/s), arc (lift as share of length), arc_max (m), length (m),
  radius (m), colour, stick (s a landed one stays, 0 = none), scatter (m round the target a landing spreads) }`, kinds
  `arrow`, `bolt`, `javelin`, `sling_stone`, `stone` (Mangonel), `rock` (Rock Thrower), `bone_load` (bone catapult).
  Each shooting troop block gets `missile = "<kind>"`: every `cls = "rng"` troop, the centaurs (`centaur` javelin,
  `centaur_bow` arrow), `tower` arrow, `mangonel` stone, `rock_thrower` rock, `bone_catapult` bone_load, slinger
  sling_stone, crossbows bolt. Mages, heroes, rams, `horn_caller` get none.
- [ ] Test `test_missiles.gd`: every unit with `cls == "rng"` and every engine with reach >= `RANGED_REACH` has a
  `missile` that is a key of `MISSILES`; no hero or mage has one; `Missiles.flight_time(kind, dist)` = dist / speed;
  `Missiles.arc_point(from, to, lift, k)` is `from` at 0, `to` at 1 and `lift` above the chord at 0.5;
  `launch` then `step` past the flight time leaves `in_flight() == 0` and, for a kind with `stick > 0`, `stuck() == 1`
  until `stick` s later; `MAX_STUCK` stuck missiles at most (the oldest reused); `landed` signal carries
  `{ kind, at: Vector3, target_id }` once per missile.
- [ ] Code `view/missiles.gd` (`class_name Missiles extends Node3D`): one `MultiMeshInstance3D` per kind (a thin
  `CylinderMesh` or `SphereMesh` from the data size and colour, `use_custom_data` off), `launch(kind: String,
  from: Vector3, to: Vector3, target_id: int) -> void`, `step(dt: float) -> void`, `in_flight() -> int`,
  `stuck() -> int`, `static flight_time(kind, dist) -> float`, `static arc_point(from, to, lift, k) -> Vector3`,
  `signal landed(info: Dictionary)`. The missile points along its path; a landed one with `stick > 0` stays tilted
  into the ground at its landing point, offset by up to `scatter` (view-only random).
- [ ] `battle_view.gd`: the ranged `hit` handling calls `missiles.launch(UNITS[key].missile, shot start, target point,
  target id)` when the attacker's block has `missile`, and nothing else; the old Tracer class, `_show_tracer`,
  `TRACER_*`, `visible_tracers`, `tracer_pool_size` go; tests that used them (`test_ranged_hit_shows_a_tracer...`,
  `test_rock_dust_never_uses_the_tracer_box`, `test_arrow_flies_an_arc...`) move to the new API
  (`view.missiles.in_flight()`). The `rock` event's dust moves to the rock's `landed`. Missiles step in `sync`.
- [ ] `--only=missile` and `--only=battle_view` pass. Commit.

### Task 2: a missile's target falls when it lands

**Files:** `view/battle_view.gd`, `tests/test_battle_view.gd`.
- [ ] Test: a step with a ranged `hit` on unit 1 and `death` of 1: the renderer gets the `death` only after the
  missile's flight time (`renderer.played` in the fake renderer); a melee kill plays at once; a frame with two steps
  (`step_events`) delays each; `free()` with a held death leaks nothing; a held death plays at once when
  `flush_deaths()` is called (the battle end calls it).
- [ ] Code: in the event loop, a `death` whose unit took a missile `hit` in the same events list is held in
  `_held_deaths` (id -> missile) and played on that missile's `landed`; `flush_deaths()` plays all held. The banner
  flash and the dust of a hit wait the same way. `--only=battle_view` passes. Commit.

### Task 3: engine shots and towers

**Files:** `view/battle_view.gd`, `view/city_view.gd` if needed, `tests/test_battle_view.gd`.
- [ ] Test: a Mangonel `hit` on a wall section flies a `stone` with a lift of at least 15 m and its `landed` makes a
  debris burst (`debris_bursts()` counts live ones) and dust; on men, dust only; a `tower` hit starts at the tower top
  (`shot_height`); a `tower_break` and a dead gate start a smoke column (`smoke_columns()`), one per broken thing.
- [ ] Code: engine missiles arc high (their `arc`), the landing picks the burst from the target (`structure` ->
  `_debris` pool of stone chunks plus dust, else dust), smoke columns pooled, kept until the battle ends.
  `--only=battle_view` passes. Commit.

### Task 4: spell effects by data

**Files:** `data/game_data.gd`, new `view/spell_fx.gd`, `view/battle_view.gd`, `tests/test_spell_fx.gd`.
- [ ] Data: each `GameData.SPELLS[k]` gets `fx = { look, missile? }`. Looks: `motes` (heal: motes rise on the target),
  `pulse` (buff: a bright ring pulse and motes over the radius), `burst` (area: a missile from the caster, then fire and
  smoke over the radius; the burning patch lasts its effect time), `wisps` (curse: dark wisps fly to the target, a cloud
  on it), `circle` (summon: a ground circle and a smoke burst). Colour from the spell's `colour`.
- [ ] Test: every spell has `fx.look` in `SpellFx.LOOKS`; `play(e, from, to)` for each look starts exactly its pool
  (`active(look)` 1), ends after its time, pools reuse; an `area` spell's fire waits for its missile to land.
- [ ] Code `view/spell_fx.gd` (`class_name SpellFx extends Node3D`, `LOOKS`, `play(e: Dictionary, from: Vector3,
  to: Vector3)`, `step(dt)`, `active(look) -> int`), `CPUParticles3D` pools; `battle_view._show_spell` calls it and
  keeps the banner flash; the flat spell ring goes. `--only=spell_fx` and `--only=battle_view` pass. Commit.

### Task 5: combat feel (dust, blood, fire)

**Files:** `view/battle_view.gd`, `data/game_data.gd` (only if a number is a rule; view numbers stay view consts),
`tests/test_battle_view.gd`.
- [ ] Test: a band moving faster than `DUST_SPEED` m/s gets one dust emitter at its anchor (`dust_emitters()`), riders
  more; a stopped band none; a `charged` hit makes a bigger burst; a melee `hit` makes a small blood spray, at most
  `BLOOD_PER_FRAME` per frame; pools capped.
- [ ] Code: per-band dust from band anchors (`BattleSim.band_banners` gives positions), blood pool, fire from
  `burst` spells (Task 4). `--only=battle_view` passes. Commit.

### Task 6: close-out

- [ ] Screenshots on xvfb (`tests/render_battle_shot.gd`: field with archers, a siege with a Mangonel and towers, the
  roster preset with mages) and look at them; fix what reads wrong.
- [ ] Part self-check on `phase-10` (`tools/selfcheck_logged.sh build/sc_p10a.log`, exit 0), merge to `main`,
  `--import`.
- [ ] Owner task in `docs/owner/user_task.md`: play a field battle and a siege, judge the effects; run
  `tools/perf_game.sh` (frame rate with many archers). Update `CLAUDE.md` file list (`view/missiles.gd`,
  `view/spell_fx.gd`), `docs/plan.md` status, `tasks/todo.md` handoff.
