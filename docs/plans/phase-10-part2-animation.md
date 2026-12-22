# Phase 10 Part 2: animation (plan, 2026-12-22)

Design: `docs/plans/phase-10-design.md` section 2. Branch `phase-10b` from `main` after Part 1 is merged, worktree
`.claude/worktrees/p10b`; tasks in `p10b-tN`. Code first by `oc-agent --local` when the owner's GPU is free, else the free
OpenRouter model, else a `tier-careful` agent.

## Decision (2026-12-22): rigid parts swung in the shader, not baked VAT

The design named vertex-animation textures. The models have no skeleton: `tools/blender/units.py` builds each one from
primitives with helpers (`legs`, `arm`, `torso`, `head`, `sword`, `polearm`, `bow`, ...). So each vertex gets a part tag at
build time and `view/team_colour_mm.gdshader` turns parts round their joint per clip. Same result for a grimdark crowd seen
from above (legs stride, arms swing, weapons strike, bows draw), no rigging, no textures per model, one draw call per
model as now. Baking real VAT clips stays the upgrade path if the owner wants richer motion after playing.

## Global rules

- The sim does not change. The view picks a clip from what it already reads: movement (speed of the slot), the `hit`
  event (attacker strikes, shoots, throws; the target flinches), `spell` (caster casts), `death`, `climb`, `stair`.
- Data-driven: a troop block may name `rig` (`man` default for cls inf/rng/mage/hero, `rider` for cav, `beast`,
  `giant`, `engine`, `none` for structures) and `attack_clip` (`strike`, `thrust`, `shoot`, `throw`, `cast`; default from
  its weapon: `missile` arrow or bolt = shoot, javelin or sling_stone = throw, `spell` = cast, polearm builders =
  thrust, else strike). Never `if key ==`.
- One draw call per model kind stays: clip and phase go in the instance data. `INSTANCE_CUSTOM` is full today (side
  colour rgb + tint/flash): pack the side colour into one float (8 bits each), freeing two floats: clip id and clip time.
- Men of one band never move in step: each slot keeps its random phase (UnitRenderer `s.phase`) and speed jitter.
- 60 fps at 400 units on the desktop; `tools/perf_game.sh` before and after (owner runs it).
- Tests with `--only=<part>`; no full self-check in task agents. Commit named files only.

## Review focus

1. A model built before tagging (an old `_ss.glb`) must still draw standing still, never explode or vanish.
2. Climbing a ladder, riding the stairs, routing, a held death (Part 1 `_held_deaths`): the clip must match what the
   body does (climb, run, still standing until the missile lands).
3. Engines and structures never get a man's clips.
4. Variants (`<key>_v<i>_ss.glb`) carry the same tags as their base.
5. The flash, tint and side colour still look the same after the packing.

### Task 1: part tags in the models

**Files:** `tools/blender/units.py`, `assets/models/*_ss.glb` (rebuilt), new `tests/test_unit_parts.gd`.
- [ ] Parts: `BODY` 0 (torso, head, everything not listed), `LEG_L` 1, `LEG_R` 2, `ARM_L` 3 (and what the left hand
  holds: shield, bow), `ARM_R` 4 (and what the right hand holds: sword, spear, axe, staff), `MOUNT_LEG_FL` 5,
  `MOUNT_LEG_FR` 6, `MOUNT_LEG_BL` 7, `MOUNT_LEG_BR` 8, `MOUNT_NECK` 9, `ENGINE_ARM` 10, `WHEEL` 11. A module global
  `PART` set by the helpers (`legs` per leg, `arm` per side, the weapon helpers take the hand's side), reset to `BODY`
  after each; `with part(ARM_R):` for builder code that places held items by hand.
- [ ] Export: in `export_single_surface` write UV0 = (part id, 0) and UV1 = (pivot height, pivot depth) in Godot axes
  (hip, shoulder, mount shoulder/hip, engine axle: each helper knows its joint point). Rebuild every model and variant
  (`blender -b -P tools/blender/units.py -- --single-surface --variants N`, as documented in the script).
- [ ] Test `test_unit_parts.gd`: every `assets/models/<key>_ss.glb` of a unit with rig `man` has vertices of parts 1-4;
  every `rider` has parts 5-8; every engine with a missile has part 10; all part ids are 0..11; a model's vertex count is
  unchanged from before (same mesh, more attributes).
- [ ] `--only=unit_parts` and `--only=unit_models` pass; the battle shot looks as before (no clip yet). Commit.

### Task 2: clips in the shader, men first

**Files:** `view/team_colour_mm.gdshader`, `view/unit_renderer.gd`, `data/game_data.gd` (`rig`, `attack_clip`,
`ANIM` clip table: per clip its length in s, loop or once, swing angles per part), `tests/test_unit_anim.gd`.
- [ ] Clips for `man`: `idle` (breath, weight shift), `walk`, `run` (stride by slot speed), `strike`, `thrust`,
  `shoot` (draw and loose), `throw`, `cast` (arms up), `flinch`, `climb`. The vertex shader rotates a vertex of part p
  round the axis through its pivot (UV1) by the clip's angle at the clip time; body parts lean with the clip.
- [ ] Renderer: `Slot` gets `clip` and `clip_t`; `clip_of(slot) -> int` from motion and the last event; a one-shot clip
  (strike, flinch) plays once then falls back to motion; the pack of side colour into one float and unpack in the shader.
  The old bob, sway and lunge go (the walk and strike replace them); the death tip and sink stays.
- [ ] Test: `clip_of` for a standing, walking, running man, an attacker after `hit` (strike for a swordsman, shoot for
  an archer, cast for a mage via `spell`), a target after `hit` (flinch), a climber; a one-shot clip ends after its
  length; packed colour round-trips within 1/255; two men of one band have different phases.
- [ ] Screenshot (`render_battle_shot.gd --live=2`) of a field fight: legs apart, weapons raised. Commit.

### Task 3: riders and mounts, beasts and giants

**Files:** `tools/blender/units.py` (tags only if Task 1 missed any), `data/game_data.gd` (`ANIM` for `rider`, `beast`,
`giant`), `view/team_colour_mm.gdshader`, `tests/test_unit_anim.gd`.
- [ ] `rider`: mount legs in walk / trot / gallop by speed (diagonal pairs), neck nods, the rider's body rises and falls
  with the gait, his arm strikes or thrusts (lance). `beast` (wolves, boars, centaur lower body): the same four-leg gait.
  `giant`: a slow heavy walk and a two-handed overhead strike.
- [ ] Tests: each rider and beast troop has a rig with mount legs; gait picks by slot speed. Screenshot. Commit.

### Task 4: engines

**Files:** `data/game_data.gd`, `view/team_colour_mm.gdshader`, `view/unit_renderer.gd`, `tests/test_unit_anim.gd`.
- [ ] `engine`: wheels turn with movement, the throwing arm (part 10) swings up on a shot `hit` and winds back over the
  attack time; a ram's head swings on `gate_hit`. Tests: arm clip on an engine's hit, wheels only while moving. Commit.

### Task 5: close-out

- [ ] Screenshots: field fight, cavalry charge, siege with ladders and engines (`--live`); look at them, fix what reads
  wrong. Part self-check on `phase-10b`, merge to `main`, `--import`. Owner task: play, judge the motion, run
  `tools/perf_game.sh`. Update `CLAUDE.md` (`rig`, `attack_clip`, `ANIM`, part tags), `docs/plan.md`, `tasks/todo.md`.
