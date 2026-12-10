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
