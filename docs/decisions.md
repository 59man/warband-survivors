# Decisions

## Unit drawing

Status: decided 2026-11-14. **Approach B, renderer `gl_compatibility`.**

Measured by the owner with `tools/perf.sh` (a throwaway spike, deleted with `spikes/` at the end of phase 0) on 2026-11-14, CachyOS desktop, Ryzen 5 7600X integrated GPU (Raphael,
radeonsi / RADV), window 1280 x 800, 400 units, 20 s each. No run failed or fell back to another renderer.

| Approach | Renderer | avg fps | avg ms | p99 ms | slowest 1 % fps |
|---|---|---|---|---|---|
| A | gl_compatibility | 344.6 | 2.90 | 6.36 | 157.3 |
| B | gl_compatibility | 358.1 | 2.79 | 6.26 | 159.7 |
| C | gl_compatibility | 330.8 | 3.02 | 6.43 | 155.4 |
| A | mobile | 408.1 | 2.45 | 5.95 | 168.1 |
| B | mobile | 452.4 | 2.21 | 5.51 | 181.5 |
| C | mobile | 418.5 | 2.39 | 4.63 | 216.0 |

Every run holds 60 fps with room to spare (slowest 1 % of frames at 155 fps or more), so `gl_compatibility` stays.

Why B and not A, although the rule below names A first: the spike's A drew the models as they are, with no side
colour (every unit wore the colour baked into its `team` material). A real A needs one copy of each model's team
material per side, set per instance, which is more code than B's one shader, and B is already built, reviewed and
tested (`view/unit_renderer.gd`, `view/team_colour.gdshader`, Task 7). B was also the fastest in both renderers.
So B is both the simplest code in practice and the fastest; C gains nothing that is needed at 400 units.

Not measured: Steam Deck, and the full game (terrain, effects, HUD, sim) rather than the spike scene. The real
frame rate at the peak of `last_stand` is read in Task 11 step 2.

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

## Frame rate in the real game (phase 0)

2026-11-14, owner on the CachyOS desktop (Ryzen 5 7600X integrated GPU), quick battle `last_stand`: the HUD showed
60 fps at the peak. The project leaves vsync on (Godot's default), so 60 is the monitor's refresh cap, not the limit
of the machine: the game holds the refresh rate at the peak of about 390 units. Not measured: frame rate with vsync
off, and the Steam Deck.

## Names and screens (phase 1)

2026-11-14, owner's picks (phase 1 plan Task 10):

- Game title: **Ashen Banners**.
- Factions: the Humans are **The Lantern Holds**, the Dead are **The Hollow Host**.
- City names stay the placeholders until the owner changes them: Harrowgate, Saint Orrin's Ruin, Vellmoor, Duskhallow.
- Map screen: **B**, a flat map with a side panel (Total War style) showing the selected city or army and its actions.
- City screen: **B**, the town plan: the fixed layout drawn as a plan, the D-pad moves between places, recruiting and
  the garrison in a panel opened with X.

Names live in data (`GameData.TITLE`, `GameData.FACTIONS[*].name`, `CampaignData.MAP`), one place each.
