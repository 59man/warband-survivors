# Phase D notes

Per task: what differs from `docs/plans/phase-d-living-map.md`.

## Task 1: MapGrid

Done as written, with these differences from the plan:

- **Roads and crossings are laid by `MapGrid.of`, not `MapGen`.** `MapGen.make` now only places rivers, towns, the town
  road graph (`m.roads`: the same `_links` pairs, no stop nodes) and the homes. `MapGrid.of` rasterises the river lines,
  routes each road over the land, marks bridges and places `MAP_FORDS` fords per river. `m.nodes` are towns only;
  `m.features` is now always `[]` (old ink previews and ink tests still read the key).
- **Home gap lowered to `{ small = 2, medium = 2, large = 2 }`** (was 4 / 5 / 6). The gap is in road steps between
  towns; with the old stop nodes removed an edge is now a whole town-to-town road, so 4-6 steps was impossible on the
  new 6 / 9 / 14 town maps (the generator failed on seeds 1, 5 and 7). `test_map_gen`'s "no other faction's city within
  3 steps" became "no other faction's home next to this one" for the same reason. Task 8 may tune this again.
- **`CANDIDATES` 60 -> 300 and `TRIES` 100 -> 200** in `MapGen`: the new, larger `city_gap` values need more candidates
  per town to place the full count reliably. Generation still stays well inside the time test (large: 9.8 ms worst).
- **`MAP_STOP_LEN`, `FEATURE_RADIUS` and the `MAP_SIZES[*].features` block are gone** (no stop nodes, no drawn features).
- **Road laying detail:** a probe route treats unbridged river cells as crossable to find where a road meets a river;
  bridges are marked there (widened over a river corner), then the road itself is routed with only bridges / fords
  crossable. A settlement pass then marks the cheapest path between every linked pair as road, so `path(a, b)` for a
  road pair stays on road cells after later roads change the costs. Marsh under a town or a road is made plain.
- **`test_map_gen`** keeps the rect, town count, names, node gap, road graph and home guarantees, and its same-seed and
  time tests. Its old river-stop and road-crossing-at-stop checks are replaced by "one line per river"; the crossing
  guarantee now lives in `test_map_grid.test_river_crossed_only_at_bridge_or_ford`.

Verification: `--only=map_grid` 9 passed, `--only=map_gen` 6 passed, `--only=new_campaign` 4 passed,
`--only=campaign_map` 4 passed. Large grid build 47.6 ms, 100 corner-to-corner paths 2.4 ms.

## Task 2: Armies on cells

Done as written, with these differences from the plan:

- **A kept target marches at the start of the next round by itself.** The plan says only that `_new_round` gives the
  points back; `test_army_walks_its_points` says the order goes on by itself. `Campaign._continue_marches` (called at
  the end of `_new_round`) walks every army with a `target` until a battle is pending, so an unfinished order needs no
  new click and no new AI choice.
- **The pending battle keeps `node` beside the new `cell`.** `cell` is where the battle is fought; `node` is the city's
  map node for a siege/sally and `-1` for a field battle off a node, so `campaign_scene` and the old city readers keep
  working until Task 3 replaces them. A field battle's ground comes from the cell's `MAP_TERRAIN` battle key.
- **`ui/map_screen.gd` was ported to cells too** (path/reach, pins, moves label, march and confirm), although the plan
  assigns it to Task 7: `--only=map_siege` and `--only=attack_marks` are named in this task and drive the map screen.
  It still draws the ink node map; Task 7 replaces the view itself.
- **`CampaignState.create` builds one `MapGrid`** to give the fixed map's cities and armies their cells; `add_city` /
  `add_army` take an optional grid and fall back to `MapGrid.of(map)` when called directly.
- **`Campaign.generated` sizes neutral towns by cell steps to the nearest home**, not by the old road-node steps.

Tests whose meaning changed:

- `test_save_versions.gd` loads only `v8.save` and refuses version 1 to 7 (written to a temp dir) with the new message.
  The old per-version load checks are retired. `test_save_regiments.gd` builds the old unit-count shape from a current
  state in memory, because the old files can no longer be read through `SaveGame`.
- `test_campaign_map.gd`'s "save without a map" now writes version 8 (the previous version is refused).
- `test_campaign_turns.gd`: `test_path_and_move` no longer asserts a fixed two-step node; it records that the old
  33-cell road costs more than one turn. `test_take_the_empty_ruin` and `test_enemy_army_starts_a_field_battle` walk
  over several rounds because a town is now several cells away.
- `test_campaign_ai.gd`: the first sortie's end is measured on the grid (cell (67, 11), was node 6); the threatened
  garrison cases place the foe by turns of `plan`, not by road nodes.
- `test_campaign_ai_map.gd`: the best weak neutral is 3 turns away (nearest 2) on seed 5; the weak-foe case lets the
  idle army join the home garrison instead of standing outside it. Both keep the guarantee they test.
- `test_attack_marks.gd` works in cells: arrows are cell paths, and "steps" for the warning are turns
  (`ATTACK_WARN_TURNS`). `test_campaign_siege`, `test_map_siege`, `test_campaign_flow` and
  `test_reinforcements` order with `move_to_node` and set enough points where they used to assume two road steps.

Not done in this task: the full `tools/selfcheck.sh` (the owner asked not to run it here), and the campaign/UI test
files outside this task's named set still use the old node API (`test_armour`, `test_handover`, `test_raise_army`,
`test_towers`, `test_battle_*`, `test_city_*`, `test_map_clicks`, `test_map_panel`, `test_map_screen`,
`test_deploy_shapes`, `test_field_ai`, `test_generated_start`, `test_map_view_keep`, `test_no_key_hints`,
`test_upkeep`, `test_siege_class`, `test_city_damage`); they are for the later tasks that touch those screens/AI.

Verification: `--only=campaign_cells` 7 passed; `--only=campaign` 169 passed; `--only=save` 5 passed;
`--only=attack_marks` 16 passed; `--only=map_siege` 16 passed; scripted campaign seed 1 printed its `CAMPAIGN` lines
with no `SCRIPT ERROR`.
