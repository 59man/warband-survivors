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

Not done in this task: the full `tools/selfcheck.sh` (the owner asked not to run it here). The campaign/UI test files
outside this task's named set still used the old node API (`test_armour`, `test_handover`, `test_raise_army`,
`test_towers`, `test_battle_*`, `test_city_*`, `test_map_clicks`, `test_map_panel`, `test_map_screen`,
`test_deploy_shapes`, `test_field_ai`, `test_generated_start`, `test_map_view_keep`, `test_no_key_hints`,
`test_upkeep`, `test_siege_class`, `test_city_damage`); the follow-up below puts them on cells.

Verification: `--only=campaign_cells` 7 passed; `--only=campaign` 169 passed; `--only=save` 5 passed;
`--only=attack_marks` 16 passed; `--only=map_siege` 16 passed; scripted campaign seed 1 printed its `CAMPAIGN` lines
with no `SCRIPT ERROR`.

### Port of the remaining tests

Every test file still on the old node API is on cells: an army has `cell` / `points` / `target` (Vector2i), a march is
`move_to_node(id, node)` or `move_army(id, cell)`, distance is `grid.path(...).size()` or `grid.path_cost(...)`, and a
march that used to assume the old two road steps now gets a whole turn's points and more (a `_send` helper,
`ARMY_POINTS x 30`). Ported: `test_armour`, `test_handover`, `test_raise_army`, `test_towers`, `test_battle_panel`,
`test_battle_size`, `test_city_damage`, `test_city_screen`, `test_city_view`, `test_deploy_shapes`, `test_field_ai`,
`test_generated_start`, `test_map_clicks`, `test_map_panel`, `test_map_screen`, `test_map_view_keep`, `test_no_key_hints`,
`test_siege_class`, `test_upkeep`, and the dev shot `tests/render_map_shot.gd` (foe armies stand on cells; "4 or 5 road
steps" is the roads' graph hops).

Game-code bugs, found while porting and fixed minimally (no rule change):

- `ui/city_screen.gd` `_armies_here` read `a.node` on an army Dictionary: now `a.cell == ct.cell`. The town panel's
  army strip and the garrison transfer were dead without it.
- `ui/map_screen.gd` `_node_input` read `a.node` on the selected army: now `a.cell != c.node_cell(n)` (the guard that
  keeps the first press of a double click on an own city from marching).
- `ui/map_screen.gd` `_place_feature_decoration` read the removed `map.features` (always `[]` since Task 1), so a
  generated map drew no mountains, woods or marsh. A new `_ground_features()` samples the land grid's own grounds and
  scatters the same drawings there; each item keeps the feature circle's radius in map units. Task 7 replaces the view.

Rewritten tests (the rule changed with the cells; every other test keeps its meaning):

- `test_handover.test_river_ground_field_battle_gets_a_river` -> `test_river_ground_field_battle_gets_no_river`: a field
  battle's ground is its cell's `MAP_TERRAIN` battle key now, and a former river node's cell is plain, so no river until
  Task 3's `battle_ground` (a circle round the cell) brings it back.
- `test_raise_army.test_old_save_loads_with_empty_leaders` -> `test_old_save_shape_gets_empty_leaders`: SaveGame refuses
  every file from before the living map, so the old-shape defaults are checked through `CampaignState.from_dict`, and a
  written older file is checked to be refused.
- `test_upkeep.test_old_save_without_farm`: an old-shape (no `farm`, no `slots`) state loads through
  `CampaignState.from_dict`; the written SAVE_OLDEST file is refused.
- `test_map_screen.test_path_only_for_the_selected_army`: the marked set on cells at a march's points is `[4, 5, 10]`
  (home's nearest road places; node 11 is past them now); a path's ends are cell centres, so they are compared to the
  cells' centres.
- `test_generated_start`: `_steps` is road graph hops (the unit `MAP_HOME_GAP` is measured in), and the neutral-garrison
  growth test measures cells (`_cells`, the unit `Campaign.generated` sizes by), with a separate hops check for "a
  neutral city within 2 road steps of a home".
- `test_map_screen.test_select_army_and_move_it`: the army is given exactly the path's own cost, so "the whole march's
  points used" still holds.
- Save version assertions in `test_handover` and `test_raise_army` moved 7 -> 8.
- `test_reinforcements.test_small_size_keeps_regiments` / `test_campaign_passes_the_cap` still set a campaign army's
  old `units` and marched with too few points: they set `regiments` and a whole turn's points now.
- `test_building_places.test_old_save_over_the_limit_keeps_everything` and `test_recruit_buildings.test_old_save_keeps_its_troops`
  wrote a version 4 / 3 file and loaded it through SaveGame: they check it is refused now and load the old shape through
  `CampaignState.from_dict` instead.
- `test_map_draw.test_features_are_drawn_from_the_maps_grounds`: the drawings come from the land grid's grounds, not
  from the empty `map.features`, so each drawing is checked against the grid cells within its feature circle.

Verification: `--only=test_building_places` 12 passed; `--only=test_recruit_buildings` 10 passed; `--only=test_map_draw`
8 passed. Whole suite: `TESTS passed=1356 failed=0`.
