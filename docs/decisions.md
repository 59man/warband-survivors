# Decisions

## Unit drawing

Status: pending: owner runs `tools/perf.sh` (three minutes, a real window that closes itself), then the table from
`build/perf/` goes here and the choice is made.

Three ways to draw 400 units (300 swarm, 40 spearman, 30 archer, 20 rider, 10 charger) on a 160 x 100 m ground:

- **A**: one `MeshInstance3D` per unit, the models as they are (7 to 10 materials each).
- **B**: one `MeshInstance3D` per unit, each model as a single surface (`<key>_ss.glb`): colours baked into vertex
  colours, the team area marked by vertex alpha 1, one small shader mixing in the side's colour.
- **C**: the single-surface models of B through one `MultiMesh` per unit type, side colour per instance.

Each runs with both renderers, `gl_compatibility` and `mobile`: six runs. The scene has one sun with shadows on (the
real game will have them), a camera at pitch 55 degrees over the whole army, and every unit walks a small circle with a
bob (stand-in for animation by code).

Choice rule: the simplest approach (A before B before C) that holds 60 fps at 400 units; `gl_compatibility` unless
only `mobile` reaches it. If nothing reaches 60, record the best and stop: fewer units or simpler looks is the owner's
decision.

Measurement details: frame time is the difference between `Time.get_ticks_usec()` readings of successive frames;
vsync off, `Engine.max_fps` 0, first 2 s skipped. Mesh LOD is off (`mesh_lod_threshold` 0) for all three approaches,
because it was not confirmed that LOD applies to a `MultiMesh` the same way. A run whose actual renderer differs
from the requested one (for example `mobile` silently falling back) is marked FAILED, never recorded as a result.
Approach C feeds each `MultiMesh` through its `buffer` once per frame (transform, white instance colour, side colour in
custom data); the instance colour must be set, or it reads 0 and turns every vertex colour black.
