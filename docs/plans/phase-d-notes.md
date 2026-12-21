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

## Task 3: Contact, attack orders, who joins, battle ground, move log

Done as written, with these differences from the plan:

- **`sees_army` is the `SIGHT` rule now, not "every army".** The plan's line said "until Task 4, sees = every army";
  the brief overrides it. `Campaign.sees_army` gives a faction its own armies always and a foe army within
  `CampaignData.SIGHT.army` (6) cells of one of its armies or `SIGHT.town` (8) of one of its cities. Every rule that
  "sees" a foe calls it. Task 4 replaces the body with the saved fog.
- **`battle_ground_key` returns "river" when a `MapGrid.RIVER` cell lies in the circle, else the most common
  `MAP_TERRAIN[..].battle` (ties plain, hills, forest, marsh); `battle_ground` returns `GROUND[key]` duplicated.**
  So a riverside field battle uses `GROUND.river` (its plain cover plus the river), which is what the scene's ground
  icon and name read. The plan's literal "take the most common entry and set river = true" would keep e.g. forest cover
  under the river and would have no key to show "River".
- **A march does not stop for the order's targets.** Rule 5's "a foe seen that was not seen when the step began" skips a
  foe standing on the destination cell and the attack order's `target_army`. Without this a march to besiege a city (or
  to attack a foe on its cell) stops six cells out the moment the defender comes into sight, so no siege or assault
  could ever start; every `with_siege` / `with_field_battle` case depends on it. That is the plan item 3's "the order's
  targets" exception read into the stop rule.
- **A field battle is fought on the mover's cell.** The mover holds off a seen foe's Chebyshev-1 cells and stops as soon
  as it is within Chebyshev 1 of its target, so the winner of an attack stands next to the foe (not on its cell). A
  destination that is a city is entered to besiege it: the mover does not meet a defender in the field adjacent to the
  town (today's third-faction-at-the-town rule keeps working, fought at the town cell).
- **Orders.** `move_army` drops any `target_army` (an order to a place is not an attack). `attack_army` sets
  `target_army` and follows it; the walk clears `target` and `target_army` only when a battle is queued. `_continue_marches`
  follows a seen foe, marches to the last cell it was seen on (kept in `target`) and clears `target_army` on arrival, and
  clears the order at once when the id is gone. Until Task 4, `attack_army` on a foe that has never been seen still walks
  to its current cell (the map only lets a person click a foe it sees; Task 4's fog body fixes the rest).
- **`state.move_log` is view-only.** It is written by every walk but kept out of `to_dict` / `from_dict` (with `map` it
  would be the only save key that changes for nothing). `take_moves` returns it and clears it.
- **Help.** `ui/campaign_help.gd`'s map page now describes holding ground, the attack order that follows a foe and the
  nearby armies that join a field battle, and the ground the battle is fought on (a circle round the spot, river included).

Tests whose meaning changed:

- `test_campaign_turns.test_enemy_army_starts_a_field_battle`: a plain march onto an unseen foe now stops when it comes
  into sight, so the case is an attack order (`attack_army`) and the mover stops next to the foe, not on its cell.
- `test_campaign_siege.test_the_winner_of_a_field_battle_on_a_city_node_besieges_it_next`: arriving next to the foe
  cleared the order (the new rule), so the winner orders again with `move_army(id, node_cell(TOWN))`.
- `test_handover.test_a_beaten_army_retreats_to_its_rally_city`: the attacker winner stays next to the foe's cell
  (Chebyshev 1), not on it; `test_the_rule_is_the_same_for_every_faction`: the defender winner stays where it stood.

New tests: `tests/test_campaign_contact.gd` (9): attack order follows a moving foe, held ground not entered, held bridge
blocks the way, a new foe in sight stops the march, a gone target clears the order, nearby armies join, a forest battle
is fought on forest ground, a river in the circle gives a river battle, the move log records a walk.

Pending for Task 4: `sees_army`'s fog body, `in_sight` / `seen` / `last_seen`, `known_city`, `update_sight` after each
step and at each turn start, `attack_marks` / `turn_report` listing only what the viewer sees, and
`test_target_lost_from_sight_stops_at_last_seen`. The Task 3 machinery for the lost-from-sight march is in place
(`_continue_marches`) but is not exercised until the sight body is real fog. `attack_marks` still reads an attack order's
`target` as if it were a town march.

Verification: `--only=campaign_contact` 9 passed; `--only=campaign` 178 passed; `--only=map` 112 passed;
`--only=handover` 31 passed; `--only=raise` 13 passed; `--only=attack` 16 passed; `--only=save` 5 passed;
`--only=generated` 9 passed; `--only=siege` files: `test_campaign_siege` 46, `test_siege` 23, `test_siege_ai` 17,
`test_siege_class` 18, `test_map_siege` 16 passed; `--only=reinforce` 9 passed; `--only=battle` files:
`test_battle_panel` 10, `test_battle_scene` 91, `test_battle_size` 20, `test_battle_view` 12, `test_battle_audio` 6
passed; `--only=city` files: `test_city_damage` 17, `test_city_layouts` 18, `test_city_screen` 39, `test_city_view` 14
passed. No old test outside the ones above changed meaning.

## Task 4: Fog

Done as written, with these differences from the plan:

- **The sight cache is keyed by the faction's own viewers, not by a manual drop list.** `Campaign.in_sight` builds a
  `PackedInt32Array` of the faction's army and city cells and reuses the cached bytes only while that signature is
  unchanged. So the cache drops exactly when sight can change (an army moves, a city changes hands, an army or city is
  added or removed) and also when a test sets a cell directly, which a hand-written drop list would miss (the campaign
  tests clear `state.armies` and add their own). `_drop_sight` (called on every walk step, a city changing hands and a
  new round) still clears the cache, as the plan asks; the signature is what makes it correct. `sees_army` never
  recomputes the bytes: `_seen_foes` and `_avoid` in `_walk` call it every step and it stays a cache hit.
- **`Fog` holds three pure helpers** (`radius`, `circle`, `sight`); the union of the faction's viewers' circles lives
  there so `Campaign.in_sight` only gathers the cells. The file earns its place.
- **`update_sight` is called in `advance` for the faction whose turn it is** (both a person's and a computer's), not in
  `_new_round` for every faction at once, so a faction sees what its armies see after the marches of the factions before
  it. `from_state` calls it once for every faction (campaign creation), and `_walk` calls `_sight_step` after each step
  (and after a city is taken) so `seen` marks the whole route, not only the last cell.
- **`known_city` reads an own city live** (`{owner, size, turn}` with this turn's number); another faction's city comes
  from `state.known_cities`, and `{ }` means never seen. `update_sight` refreshes a city's remembered entry only while
  its cell is in sight.
- **No v8 fixture rewrite.** `CampaignState.from_dict` keeps the new fields' defaults when a save lacks them, and
  `Campaign.from_state` fills them with `update_sight`; `tests/saves/v8.save` still loads and plays a turn unchanged.
- **Help.** The map page gains one fog sentence (dark, seen, in sight; foe armies show only in sight; hills see farther,
  forests less). Three verbose sentences were trimmed so the page still fits 1280 x 800 (`test_help_table`).

Tests whose meaning changed (each now puts a viewer in range, the fog rule):

- `test_attack_marks.gd`: a new `_spy` helper places a faction 0 army beside a foe's cell, so the viewer sees it. Used
  in `test_arrow_only_for_a_foe_army_near_a_viewer_city`, `test_no_arrow_for_a_march_to_its_own_city`,
  `test_arrow_follows_the_real_path`, `test_arrow_when_a_third_faction_is_the_foe`, `test_report_line_text` (the foe
  is now the median of four armies, not three), `test_report_line_one_turn`, `test_report_nearest_first`,
  `test_screen_draws_arrows_along_the_path`, `test_screen_report_opens_and_closes` and
  `test_report_panel_inside_the_frame_and_text_readable`. `test_screen_no_report_without_an_attack` is unchanged.
- `test_map_view_keep.test_marks_and_pips_come_from_refresh`: a viewer army is put on the foe's cell before the
  refreshed arrow is expected.
- `test_campaign_contact.gd`: the existing cases already placed the foe in range (the town's own sight covers them, and
  the held-bridge case works because the cache follows the mover's cell), so only
  `test_target_lost_from_sight_stops_at_last_seen` is new: an attack order follows a foe, the foe leaves sight, and
  `_continue_marches` walks the mover to the last cell the foe was seen on and clears the order there.

New tests: `tests/test_fog.gd` (6): a new generated campaign has seen only round each home; a walk reveals and
remembers the land; a foe out of sight is not seen (its own faction always is); hills see seven cells where plain does
not; a town that changes hands out of sight is still known by its last seen owner; an unseen march is not in
`attack_marks` until a viewer comes into range. Plus `test_campaign_contact.test_target_lost_from_sight_stops_at_last_seen`.

Performance: `godot --headless --path . -s tests/scripted_campaign.gd -- --seed=1` takes 25.93 s at the base commit and
25.37 s with the fog, with the same `CAMPAIGN seed=1 turns=10 result=loss battles=1 ...` line (the run is dominated by
the one fought battle, not the rules). `sees_army` stays a cache hit inside `_walk`: `in_sight` is worked out once per
step, not per `sees_army` call, and a step only rebuilds it when the mover's cell changed.

Verification: `--only=fog` 6 passed; `--only=campaign_contact` 10 passed; `--only=attack` 16 passed; `--only=campaign`
179 passed; `--only=map` 112 passed; `--only=save` 5 passed; `--only=generated` 9 passed; `--only=handover` 31 passed;
`--only=raise` 13 passed; `--only=siege` 120 passed; `--only=reinforce` 9 passed; `--only=battle` 139 passed;
`--only=city` 88 passed; `--only=help` 20 passed; `--only=no_key_hints` 7 passed. Full selfcheck on d-t4
(2026-12-11, `build/sc_t4b.log`): TESTS passed=1373 failed=0, 8 BATTLE lines, CAMPAIGN line, exit=0. (The first run, 2026-12-11
00:18, ended exit=1 with no result line: cut off when the session ended, not a failure.)

## Task 6: The 3D map view

Done as written, with these differences from the plan:

- **The terrain's winding and lighting.** The first build drew the ground faces back-to-front under `cull_disabled`, so
  Godot flipped their normals and the sun lit nothing (the land was only sky ambient, about 0.4 of its colour). The cell
  triangles now wind `(a, b, c), (b, d, c)` with corner normals from the height field's gradient, so hills shade and the
  sun reads. The map's light is a `DirectionalLight3D` (`SUN_ENERGY` 1.6) plus a **colour** ambient (`AMBIENT_COLOUR`,
  energy 1.1), not sky ambient: in the Compatibility renderer `ambient_light_energy` does not scale the sky's ambient, so
  the map stayed dark whatever the energy. The sun casts no shadow (a map this wide wants no shadow pass; decided on the old iGPU, the Deck is the floor now).
- **`build` also builds the light, sky and distance fog** (as `BattleView._build_atmosphere` does), so a standalone
  `MapView` renders; the fog density is 0.00003 (a battle's 0.0018 saturates a 1 km view to a flat grey).
- **The shot uses a plain `Camera3D` at the battle camera's 55 degree tilt.** `CameraRig`'s `MAX_DISTANCE` is 140 m (a
  battle's arena); a large map is 1400 m across, so `CameraRig` cannot frame it. `pick` reads whatever the viewport's
  current camera is, so Task 7 can hand it either a `Camera3D` or an extended `CameraRig`.
- **The fog image is exposed as `fog_image`** (one R8 texel per cell) and `army_node(id)` is a test hook, both read-only.
- **`walk` emits `walked` deferred** (`walked.emit.call_deferred`): emitting inside the tween's finished callback held the
  node locked, and a listener that frees the view then errored.
- **The road track is the vertex colour's alpha**, read by `map_terrain.gdshader` (`COLOR.a`, `road_darken`); the fog is
  sampled by world position with `filter_nearest` at one texel per cell. Rivers are one quad per river cell, lifted over
  the cell's highest corner, with `UV.x` across the flow so the water shader's banks fall at the river's two sides.
  Bridges are a plank deck and rails across the flow; fords are shallow water (`shallow = 1`) and stones.

Shot: `tests/render_map3d_shot.gd -- --size=large --seed=5` and `--fog` (a fake sight circle round the first town) write
`build/shots/map3d.png` and `build/shots/map3d_fog.png` (both 1280 x 800, mean brightness 0.45 and 0.40, no black).

Verification: `--only=map_view` 8 passed (large build **113 ms** headless, under the 1500 ms budget); `--only=map` 116
passed; `--only=unit_models` 12 passed. Parse check clean on `view/map_view.gd`, `tests/test_map_view.gd` and
`tests/render_map3d_shot.gd`. The view is not wired into any screen yet (Task 7 does that); selfcheck is Task 7's.


Review fix (2026-12-11, main session + oc-agent): the first shot drew each river as one quad per RIVER cell (a stair-step
of dark squares) and left bridges, ford stones and trees bright under the fog. Now `MapGrid.rivers` keeps each river's
cells in order; `MapView` draws one smooth ribbon per river (two Chaikin rounds, `RIVER_WIDTH` 1.1 cells), fords as a
short shallow piece of the same line, bridges along the river's tangent. The fog moved into
`view/map_fog.gdshaderinc`, included by the terrain, the water (`hint_default_white`: the battle's water, which never
gets a fog texture, is untouched) and the new `view/map_prop.gdshader` (trees, bridges, stones). The ribbon first wound
the wrong way and was culled (invisible); `test_river_ribbon_faces_up` now checks the winding and fails on the old one.
Towns are still drawn under the fog: Task 7 shows a town only where `known_city` knows it. Tests `--only=map_view`
12 passed, `--only=map` 120 passed, `--only=battle_view` 12, `--only=river` 25, `--only=battle_scene` 91 passed.

## Task 5: Computer factions on the fog

Done as written, with these differences from the plan:

- **`_plan` is only defend + best target now; a new `_order` makes the whole choice.** The plan lists `_plan` among the
  choices; here `_plan` returns the node of `_defend`/`best_target` (a city index choice), and `_order` adds the rest:
  answer a foe on an own city (`_relief`), else `_plan`, else explore (a free army), else the home guard goes to its
  muster. So `muster`/`_nearest_own_city` are no longer a fallback every idle army takes (that would make an exploring
  army turn home every other turn); only the home guard uses them.
- **The home guard is the army nearest its home city** (ties: the lower id); every other idle army explores. The plan's
  "keeps one army home while it has two or more" needed a rule for which one.
- **`sortie_odds` keeps reading the real city; its callers gate it through the fog.** It is a pure combat calculation
  (`c.odds()` agrees with it, `test_campaign_siege`), so it is not the place for a knowledge check: `best_target` only
  calls it for a city `known_city` knows. Its one fog change: a defending army the attacker does not see is left out of
  the defender's sums (`c.sees_army(faction, id)`), so an unseen army on a town's cell is not counted.
- **`_in_the_way` keeps its existing shape: only a cell that is a city is checked.** The old body `continue`d for a
  non-city cell before the army loop, so a foe army on a plain cell was never "in the way"; that quirk is preserved
  (changing it broke `test_ai_keeps_a_threatened_garrison_home`, where the foe stands on the Vellmoor–Harrowgate road).
  It now reads the city through `known_city` (a city never seen is skipped) and the army through `_known_cell`.
- **`attack_army` is used for one thing: a free army attacks a foe it sees now standing on one of its own cities**
  (`_relief`; a besieger or raider). The plan lists Task 3's `attack_army` as consumed but no Task 5 rule asks for an
  attack choice; this is the defensive one, and it is what makes `test_ai_never_walks_at_unseen_army` non-vacuous.
- **A remembered foe is placed at its `last_seen` cell, not its true cell.** `_known_cell` returns `a.cell` only while
  `sees_army`, else `last_seen[id].cell` while `state.turn - turn <= AI_MEMORY`, else NO_CELL. `_threat_steps` and
  `_in_the_way` use it, so a foe the faction cannot see is never read at where it really is.
- **Distances are the AI's own `_turns`/`_known_cost` over `MapGrid.path(..., unknown)`.** `MapGrid.path_cost` is
  unchanged (it prices the real ground); the AI sums the path itself, pricing a cell it has not seen as plain. So a
  path into unexplored land is priced as if it were plain.
- **`explore` scores the frontier cells with a cheap Chebyshev estimate, then runs a real path only for the best 8**
  (the plan's note). It returns a seen cell (the frontier), not an unseen one: the army walks to the edge of what it
  knows. Ties go to the lower index (row order).
- **`tests/scripted_campaign.gd` now defaults to `--size=small`** (was the fixed map); `--size=fixed` keeps the old
  fixed hand-made map. The plan asks for "default small".
- **Help is unchanged.** Task 4 already added the fog sentence; no rule the person reads changed (the computer exploring
  is not a rule a person operates). `ui/campaign_help.gd` was not touched.

Tests whose meaning changed (each only grants its AI faction knowledge; no guarantee was loosened):

- `test_campaign_ai.gd`: every case builds its campaign through a new `_made(seed)` and `_reveal(faction)` (the faction
  has seen the whole map, knows every town and remembers every foe army where it stands), so each keeps the guarantee
  it tested before the fog. `test_human_city_wins_a_tie` re-reveals after it changes city 2's owner;
  `sortie_turn` re-reveals (the threatened-garrison cases move the foe first). `test_attack_schedule_and_first_sortie`
  keeps its measured cell (67, 11).
- `test_campaign_ai_map.gd`: `_made()` reveals all three factions; `_threat_turn`, `_away_from_home` and `_rival_weak`
  re-reveal after they move armies or change owners.
- `test_raise_army.gd`: `test_computer_pays_for_its_sortie` (second campaign) and
  `test_computer_at_its_limit_raises_nothing` reveal faction 1 (a sortie needs a town to go at).
- New `tests/test_ai_fog.gd` (5): a foe town never seen is never an AI target (checked each turn over 12 turns, plus a
  direct `target_city`/`best_target` check); a foe army is never attacked unseen (plus a direct `_relief`/`attack_army`
  check); a blind faction explores (30 % more cells by turn 6); a large-map turn stays under 1000 ms; a town changes
  hands within 30 turns.

Timings: `test_ai_turn_time` (large map, 4 computer factions, turns 1-10): **worst `take_turn` 74 ms**, 2142 ms over
the 40 turns (budget 1000 ms). `MapGrid` build large 48.0 ms, 100 paths 2.4 ms (`--only=map_grid`).

Verification (every result line):

- parse checks clean: `campaign/campaign_ai.gd`, `campaign/map_grid.gd`, `data/campaign_data.gd`,
  `tests/test_ai_fog.gd`, `tests/scripted_campaign.gd`.
- `--only=ai_fog`: `TESTS passed=5 failed=0`.
- `--only=ai`: `TESTS passed=287 failed=0`.
- `--only=campaign`: `TESTS passed=179 failed=0`.
- `--only=map_grid`: `MAPGRID build large ms=48.0`, `MAPGRID 100 paths ms=2.4`, `TESTS passed=9 failed=0`.
- `--only=fog`: `TESTS passed=12 failed=0`.
- scripted campaign (each ends with a `CAMPAIGN` line, no `SCRIPT ERROR`):
  - small seed=1: `CAMPAIGN seed=1 turns=76 result=loss battles=1 fought=1 calculated=0 cities=1,1,1,1,1,1 winner=1 changes=5 took=humans:0,dead:5 recruited=humans:12,dead:3240`
  - small seed=2: `CAMPAIGN seed=2 turns=67 result=loss battles=1 fought=1 calculated=0 cities=1,1,1,1,1,1 winner=1 changes=5 took=humans:0,dead:5 recruited=humans:8,dead:3348`
  - small seed=3: `CAMPAIGN seed=3 turns=78 result=loss battles=1 fought=1 calculated=0 cities=1,1,1,-1,1,1 winner=1 changes=4 took=humans:0,dead:4 recruited=humans:16,dead:2364`
  - medium seed=1: `CAMPAIGN seed=1 turns=81 result=none battles=0 fought=0 calculated=0 cities=0,1,2,2,2,1,2,2,2 winner=-1 changes=34 took=humans:0,dead:16,dead:18 recruited=humans:16,dead:1656,dead:4824`
  - medium seed=2: `CAMPAIGN seed=2 turns=72 result=loss battles=1 fought=1 calculated=0 cities=1,1,1,1,1,1,1,1,1 winner=1 changes=11 took=humans:0,dead:9,dead:2 recruited=humans:8,dead:5272,dead:0`
  - medium seed=3: `CAMPAIGN seed=3 turns=59 result=loss battles=1 fought=1 calculated=0 cities=2,1,2,1,1,1,2,1,2 winner=2 changes=11 took=humans:0,dead:6,dead:5 recruited=humans:8,dead:1296,dead:792`
  - large seed=1: `CAMPAIGN seed=1 turns=81 result=none battles=0 fought=0 calculated=0 cities=0,1,2,3,3,1,1,3,1,3,-1,1,1,-1 winner=-1 changes=35 took=humans:0,dead:12,dead:10,humans:13 recruited=humans:16,dead:4472,dead:904,humans:1456`
  - large seed=2: `CAMPAIGN seed=2 turns=81 result=none battles=0 fought=0 calculated=0 cities=0,1,2,3,3,2,3,2,2,3,1,2,2,1 winner=-1 changes=31 took=humans:0,dead:8,dead:11,humans:12 recruited=humans:20,dead:1540,dead:3416,humans:2080`
  - large seed=3: `CAMPAIGN seed=3 turns=81 result=none battles=0 fought=0 calculated=0 cities=0,1,2,3,3,2,-1,2,1,3,-1,1,-1,-1 winner=-1 changes=49 took=humans:0,dead:10,dead:18,humans:21 recruited=humans:0,dead:2404,dead:3608,humans:1212`

The full `tools/selfcheck.sh` was not run (the owner asked not to). Changes are left in the working tree, not committed.


Review fix (2026-12-11, main session): `sortie_odds` and `_in_the_way` read a foe town's live garrison, walls, towers
and gate even when no army of the faction saw it, a shortcut the owner's rule forbids. Now `Campaign.city_seen(ct)` is
what a faction in sight of a town learns ({owner, size, turn, garrison (troop -> men), wall, towers, gate_hp});
`update_sight` stores it in `known_cities`, `known_city` returns it (own towns live), and the AI weighs a town only by
it. `sortie_odds` gets `viewer` (whose knowledge counts, default the attacker): `_threat_steps` passes the defender, who
knows its own town. A besieged town's hunger counts only for its own besieger. `take_turn` opens with
`update_sight(faction)` (advance does it too; cached), so a turn played straight from a test sees what is in sight.
Tests: the hand-made known towns in `test_campaign_ai*.gd`, `test_raise_army.gd`, `test_ai_fog.gd` now come from
`city_seen`; three `test_campaign_ai` cases that set a garrison after `_reveal` reveal again (the faction sees what it
weighs): `test_ai_odds_use_the_attack_odds_of_the_data`, `test_computer_army_besieges_a_walled_city_without_a_battle`,
`test_a_conquering_army_does_not_stay_in_a_village_without_barracks`. New `test_ai_weighs_town_as_last_seen` (fails on
the live-garrison code: odds 0.07 against 1.84). `--only=ai` 288, `--only=campaign` 179, `--only=ai_fog` 6,
`--only=fog` 13, `--only=raise` 13, `--only=save` 5, `--only=attack` 16, `--only=map` 120 passed, 0 failed. Scripted
campaign seeds 1-3 on small, medium and large: nine `CAMPAIGN` lines, no `SCRIPT ERROR`.

Second review fix (2026-12-11): the first full selfcheck failed `test_armour::test_auto_resolve_odds_rise_with_a_smithy`
(faction 1 had never seen town 0, so its odds were INF both times). It showed two more live reads: the defender's
smithy armour, and a remembered foe army's men in `_threat_steps`. Now `city_seen` also keeps `armour` (the owner's
smithy armour), `Campaign.army_seen(a)` is what `last_seen` stores ({cell, turn, units, hero, armour}), and
`CampaignAI._known_army` returns it (live when in sight); `sortie_odds` gets `armour` for an attacker the viewer only
remembers. `test_armour` now checks that a smithy built out of sight is not known and counts once seen; new
`test_ai_weighs_army_as_last_seen` (fails when `_known_army` reads the live regiments). `--only=armour` 12,
`--only=ai_fog` 7, `--only=ai` 288, `--only=campaign` 179, `--only=fog` 13, `--only=save` 5 passed, 0 failed.

## Task 7: The map screen on the 3D view

Done as written, with these differences from the plan:

- **The map area is a `SubViewportContainer` (stretch) with a `SubViewport`** holding the `MapView` (Task 6) and a
  `CameraRig`, plus a small overlay `Control` that draws the attack arrows over the 3D view. `CameraRig` gained two
  fields (`min_distance`, `max_distance`) so the map camera can frame hundreds of metres; the battle keeps its 10 / 140 m.
  `MapView` itself is unchanged (it has no arrow API, so the screen draws the marks).
- **A click on land shows the march; a second click on the same cell marches.** The 3D view has no hover path, so a
  click is needed to show `plan`; the second click on the shown cell marches. A click on a town marches at once; Shift +
  left marches into an own town, a double click opens it. `_shown_cell` keeps the shown target between refreshes.
- **The map's pad controls are gone** (the D-pad over places, A on a place, the shared-pin stepping). The map keeps a
  focusable `SubViewportContainer` (`map_control()`) so `lock(false)` and the pad's B / X / Y / Start still work. Listed
  under "Gamepad deferred to phase 11" in `docs/decisions.md`.
- **The side panel reads the land grid, not the map node.** `_focus_cell` (a `Vector2i`) is what the panel describes;
  `ground_key(cell)` returns the cell's `CampaignData.GROUND` key (a `RIVER` cell reads River). The panel, the report
  and the confirm are otherwise unchanged.
- **Attack arrows are drawn over the 3D view** by `MapScreen` (a `Control` that projects `attack_marks`' cells through
  the camera), since `MapView` draws only the terrain, towns, armies and the selected path.
- **Playback lives in `MapScreen`** (`play(moves)`), not a `MapView.walk` chain: the screen moves the army node itself
  (`MapView.army_node(id)`) so a click can stop the walk and skip to the end. A person's walk 0.8 s, a computer's inside
  the viewer's sight 0.4 s, one after another.
- **`CampaignScene` shows the pass plate** ("Pass to <faction>", Ready) between two people's turns (two or more
  `controller == "human"` factions) and calls `map.play(current.take_moves())` after `advance()`. The shot script
  `_shots` uses `select_army` / `focus_node` / `preview_to_node`, picks a foe city from the campaign for its siege props
  (a generated map's nodes and cities differ from the hand-made map's) and no longer names node 12 or 7.
- **Help.** `ui/campaign_help.gd`'s map page describes the new clicks (second click marches, click a foe army attacks,
  Shift into an own town, the pass screen).

Deleted tests (ink-only; their subject is gone):

- `tests/test_map_draw.gd` — the ink map's drawing: nodes inside the map rect, city labels not overlapping, river and
  crossing marks, decoration from the land grid, the affine pan/zoom view. The 3D view has none of this.
- `tests/test_map_pins.gd` — the 2D banner pins: the ring of up to six, the shared pin with a count badge, per-faction
  pins. The 3D view draws one model and banner per army, so there are no pins to place.
- `tests/test_map_view_keep.gd` — the ink map's own helpers: `pips_of` / `pin_pips` on a shared pin, the reopened view,
  a feature ground with no picture. `pips_of` stays on the screen but the pin-specific cases are gone.

Tests whose meaning changed:

- `test_map_clicks`: the click tests now click the projected cell (`MapScreen.screen_of` / `node_pos`); a march needs two
  clicks (`test_second_click_marches`); the pad tests (A on a place, B deselect) are dropped except B / Esc; the
  shared-pin stepping is replaced by `test_click_cycles_armies_on_cell`.
- `test_map_screen`: `test_a_button_per_node`, `test_dpad_moves_focus_to_a_node_on_the_right`,
  `test_dpad_reaches_the_army_pin`, `test_decoration_clear_of_roads_and_cities` and
  `test_the_river_nodes_draw_a_river_across_the_road` are dropped (no buttons, pad or ink decoration). `_focus` uses
  `focus_node`, `army_pin(...).pressed` uses `select_army`, and the map-focus checks use `map_control()`.
- `test_map_panel` / `test_map_siege`: `_focus` uses `focus_node`; the banner click uses `select_army`; the ground chip
  is the land grid's cell ground (`m.ground_key`), and `test_a_river_node_names_its_ground_in_the_panel` is
  `test_a_river_cell_names_its_ground_in_the_panel` on a generated map (the fixed map's river nodes rasterise to plain).
- `test_attack_marks` (screen parts): unchanged; `attack_arrows()` still returns the marks' cells projected to the
  screen.
- `test_no_key_hints`, `test_campaign_flow`, `test_city_screen`: the map focus / place uses `focus_node` and
  `map_control()`.

New tests: `test_map_clicks.test_second_click_marches`, `test_click_foe_attacks`, `test_click_cycles_armies_on_cell`,
`test_unseen_army_not_clickable`, `test_playback_skip`; `test_map_screen.test_pass_screen_between_people`.

Verification: `--only=map` 101 passed; `--only=attack` 16 passed; `--only=no_key_hints` 7 passed; `--only=help` 20
passed; `--only=save` 5 passed; `--only=campaign` 179 passed; `--only=city` 88 passed. Shot
`xvfb-run ... godot --path . -- --campaign-shot=build/shots/c`: 18 PNGs (`_map`, `_path` with the green/red march and
its marks, `_siege_waiting` / `_siege_ready` / `_siege_own`, `_battle_sally`, `_battle`), no `SCRIPT ERROR`. Full
selfcheck not run (the owner asked not to here).


Review fixes (2026-12-11, main session): the start camera was the whole map (armies and towns specks), now
`CAMERA_START` 200 m, the wheel zooms out; the fog texture is linear filtered (soft edge of sight) and trees, bridges and
ford stones are not drawn on land never seen (`map_fog_at` < 0.25 discards in `view/map_prop.gdshader`); the number
on an army is how many armies the viewer sees on its cell (it was the men, "230"), new
`test_army_number_counts_armies_on_cell` (fails on the old count). The side panel read foe towns and armies live:
now another faction's town shows owner and garrison as `known_city` last saw them ("(seen on turn N)"), never its
buildings; a town never seen reads "Unexplored land"; an army out of sight is not listed and makes no "Attack" line
(`_hostile_cell`). Panel tests: `test_headings_of_an_enemy_city` (Garrison only), `test_headings_of_a_siege` (no
Buildings), `test_headings_of_an_army_and_of_a_road` and `test_army_tooltip_does_not_repeat_the_faction` put the place
in the Humans' sight first (`_watch`); new `test_the_panel_shows_only_what_the_viewer_knows`. Task 5 merged in first
(d63d681) for `city_seen`. `--only=map` 103, `--only=map_panel` 15, `--only=map_screen` 24, `--only=attack` 16,
`--only=help` 20, `--only=no_key_hints` 7, `--only=save` 5, `--only=campaign_flow` 15 passed, 0 failed.

Full selfcheck on d-t7 (2026-12-11, `build/sc_t7.log`): TESTS passed=1370 failed=1, exit=1. The one failure is the
timing test `test_siege::test_step_cost_siege_2000` (17.24 ms against < 16), run while three Task 8 scripted
campaigns and a game were using the CPU. Task 7 changes no sim code; under the same load the `phase-d` base failed it too
(16.35 ms), and d-t7 then passed it (23/23). Merged on that evidence; the selfcheck on `main` at the close reruns it.

## Task 8: Numbers and the whole campaign on every size

Done as written, with these differences from the plan:

- **`MAP_SIZES.small.cities` 6 -> 7.** The new `test_towns_about_two_turns_apart` measures the median turns
  (`path cost / ARMY_POINTS`) from a town to its nearest town over 50 seeds per size; Task 1's 6 small towns gave a
  median of 2.71 turns, over the 2.4 ceiling. Seven gives 2.30. medium 1.93 and large 2.17 were already in range.
- **`SIGHT` 6/8 -> 8/10.** The computer's exploring army was too slow to find a town: on small seed 1 it first took one
  on turn 39. The sight rule is the same for a person and the computer, so the fog rule holds. Now every size and seed
  takes a town before turn 30.
- **`AI.siege_max_turns := 4` (new) and a `_besiege` rule.** Phase D makes a siege the normal way to take a walled home,
  and untuned one ran 20-27 rounds: a besieger that could not win waited, and its give-up could not march it home (a foe
  army beside the city held the ground, so `move_to_node` did not move it). `_besiege` now lifts a siege after four
  rounds, and a besieger that gives up but cannot march off storms the city. `AI.give_up_share` stays 0.5.
- **`tests/scripted_campaign.gd` prints the siege lengths.** `CAMPAIGN_MAP` gains `neutral_t30`, `first_take`,
  `siege_median`, `siege_max` and `sieges` (from the siege's own `turns`; a lift-and-return counts as separate sieges).
  The pre-phase-D numbers came from `build/main_campaign_probe.gd` (a copy of the script) run against the main checkout
  with `--path`.
- **`tools/perf_game.sh` map pass; `tests/render_map3d_shot.gd` `MAP3D` line.** A dev aid `-- --map-perf=<s>` starts a
  large generated campaign and pans the map camera for `<s>` seconds, then prints one `PERF map ...` line and quits
  (`game/main_menu.gd`, `game/campaign_scene.gd`, `ui/map_screen.gd` `pan_to`).

**Town spacing** (`test_towns_about_two_turns_apart`, 50 seeds per size): medians small 2.30, medium 1.93, large 2.17;
minima small 1.79, medium 1.42, large 1.72. All in [1.6, 2.4], none under 1.0.

**Neutral towns at the start of a map:** before (main) small 6, medium 9, large 16; after small 5, medium 6, large 10
(fewer on every size).

**First turn a computer faction took a town** (before -> after), seeds 1-3:

| size | before | after |
|---|---|---|
| small | 2, 2, 2 | 27, 6, 7 |
| medium | 2, 2, 2 | 5, 5, 4 |
| large | 2, 2, 2 | 7, 5, 5 |

**Neutral towns at turns 30/40/60** ("-" = the campaign ended before that turn):

| size | seed | before t30/t40/t60 | after t30/t40/t60 |
|---|---|---|---|
| small | 1 | 0/0/- | 3/3/1 |
| small | 2 | 3/-/- | 4/3/0 |
| small | 3 | 1/0/- | 4/2/0 |
| medium | 1 | 1/0/- | 3/1/0 |
| medium | 2 | 1/0/- | 3/2/1 |
| medium | 3 | 1/0/- | 2/1/0 |
| large | 1 | 2/2/- | 5/3/2 |
| large | 2 | 3/0/- | 4/3/2 |
| large | 3 | -/-/- | 3/3/0 |

**Siege length** (median / longest siege rounds per size, from the runs' `siege_median`/`siege_max`):

| size | before median (longest) | after median (longest) | before + 2 |
|---|---|---|---|
| small | 6 (6) | 4 (4) | 8 |
| medium | 0 (0) | 1 (4) | 2 |
| large | 2 (11) | 5 (7) | 4 |

small and medium meet "no war stalls"; large is 5 against 4 (one computer siege ran 7 rounds, its turn cut short by a
battle before the cap could lift it). The longest siege fell from 27 (phase D untuned) and 11 (main) to 7.

**Every result line.**

- parse checks clean: `campaign/campaign_ai.gd`, `data/campaign_data.gd`, `game/campaign_scene.gd`,
  `game/main_menu.gd`, `ui/map_screen.gd`, `tests/render_map3d_shot.gd`, `tests/scripted_campaign.gd`,
  `tests/test_campaign_contact.gd`, `tests/test_fog.gd`, `tests/test_map_grid.gd`.
- `--only=map_grid`: `MAPGRID small nearest-town turns median=2.30 min=1.79`,
  `MAPGRID medium nearest-town turns median=1.93 min=1.42`, `MAPGRID large nearest-town turns median=2.17 min=1.72`,
  `TESTS passed=10 failed=0`.
- `--only=fog`: `TESTS passed=14 failed=0`.
- `--only=generated`: `TESTS passed=9 failed=0`.
- `--only=campaign`: `TESTS passed=179 failed=0`.
- `--only=ai`: `TESTS passed=289 failed=0`.
- scripted campaign, seeds 1-3 on small, medium and large (after). Each ends with a `CAMPAIGN` line, no `SCRIPT ERROR`:
  - small seed=1: `CAMPAIGN seed=1 turns=76 result=loss battles=2 fought=1 calculated=1 cities=1,1,1,1,1,1,1 winner=1 changes=6 took=humans:0,dead:6 recruited=humans:16,dead:3848`
  - small seed=2: `CAMPAIGN seed=2 turns=81 result=none battles=0 fought=0 calculated=0 cities=0,1,1,1,1,1,1 winner=-1 changes=5 took=humans:0,dead:5 recruited=humans:16,dead:3900`
  - small seed=3: `CAMPAIGN seed=3 turns=76 result=loss battles=2 fought=1 calculated=1 cities=1,1,1,1,1,1,1 winner=1 changes=6 took=humans:0,dead:6 recruited=humans:12,dead:3260`
  - medium seed=1: `CAMPAIGN seed=1 turns=81 result=none battles=0 fought=0 calculated=0 cities=0,1,2,2,2,1,1,1,1 winner=-1 changes=39 took=humans:0,dead:20,dead:19 recruited=humans:16,dead:3120,dead:3636`
  - medium seed=2: `CAMPAIGN seed=2 turns=81 result=none battles=0 fought=0 calculated=0 cities=0,1,2,1,-1,1,1,1,1 winner=-1 changes=38 took=humans:0,dead:21,dead:17 recruited=humans:16,dead:4608,dead:1164`
  - medium seed=3: `CAMPAIGN seed=3 turns=81 result=none battles=0 fought=0 calculated=0 cities=0,1,2,2,1,1,1,1,1 winner=-1 changes=47 took=humans:0,dead:24,dead:23 recruited=humans:16,dead:4136,dead:2432`
  - large seed=1: `CAMPAIGN seed=1 turns=81 result=none battles=0 fought=0 calculated=0 cities=0,1,2,3,2,2,-1,1,1,1,3,1,1,2 winner=-1 changes=74 took=humans:0,dead:30,dead:22,humans:22 recruited=humans:16,dead:4380,dead:2644,humans:1204`
  - large seed=2: `CAMPAIGN seed=2 turns=81 result=none battles=0 fought=0 calculated=0 cities=0,1,2,3,-1,3,3,-1,2,3,1,1,2,2 winner=-1 changes=57 took=humans:0,dead:17,dead:18,humans:22 recruited=humans:16,dead:1656,dead:4328,humans:2276`
  - large seed=3: `CAMPAIGN seed=3 turns=81 result=none battles=0 fought=0 calculated=0 cities=0,1,2,3,3,2,2,2,3,3,2,1,2,1 winner=-1 changes=69 took=humans:0,dead:24,dead:20,humans:25 recruited=humans:16,dead:2336,dead:5580,humans:1472`
- 3D map shot (`tests/render_map3d_shot.gd -- --size=large --seed=5 --fog` under xvfb):
  `MAP3D build_ms=125.4 draw_calls=232`, `SHOT build/shots/map3d.png err=0 mean=0.396`.
- `--map-perf=3 --map=large` under xvfb (smoke test only):
  `PERF map size=large seconds=3.0 avg_fps=43.7 p99_ms=32.80 low1_fps=29.8 draw_calls=390`.
- The full `tools/selfcheck.sh` was not run (the owner asked not to). Changes are left in the working tree, not
  committed.

**Raw `CAMPAIGN_MAP` / `CAMPAIGN_SIEGE` lines** (before = main, after = the tuned worktree):

before:
```
CAMPAIGN_MAP seed=1 size=small map_seed=1 factions=2 turn=40 winner=1 cities_turn30=-1:0,f0:1,f1:7 cities_end=-1:0,f0:0,f1:8 neutral_t30=0 neutral_t40=0 neutral_t60=- first_take=2 first_attack=25 siege_median=0 siege_max=0 sieges=1 changes_after30=5 first_out=40
CAMPAIGN_MAP seed=2 size=small map_seed=2 factions=2 turn=30 winner=0 cities_turn30=-1:3,f0:4,f1:1 cities_end=-1:3,f0:5,f1:0 neutral_t30=3 neutral_t40=- neutral_t60=- first_take=2 first_attack=-1 siege_median=6 siege_max=6 sieges=1 changes_after30=0 first_out=30
CAMPAIGN_MAP seed=3 size=small map_seed=3 factions=2 turn=55 winner=1 cities_turn30=-1:1,f0:3,f1:4 cities_end=-1:0,f0:2,f1:6 neutral_t30=1 neutral_t40=0 neutral_t60=- first_take=2 first_attack=43 siege_median=6 siege_max=6 sieges=2 changes_after30=9 first_out=-1
CAMPAIGN_MAP seed=1 size=medium map_seed=1 factions=3 turn=41 winner=2 cities_turn30=-1:1,f0:2,f1:1,f2:8 cities_end=-1:0,f0:0,f1:2,f2:10 neutral_t30=1 neutral_t40=0 neutral_t60=- first_take=2 first_attack=3 siege_median=0 siege_max=0 sieges=1 changes_after30=8 first_out=41
CAMPAIGN_MAP seed=2 size=medium map_seed=2 factions=3 turn=45 winner=2 cities_turn30=-1:1,f0:4,f1:1,f2:6 cities_end=-1:0,f0:0,f1:1,f2:11 neutral_t30=1 neutral_t40=0 neutral_t60=- first_take=2 first_attack=3 siege_median=0 siege_max=0 sieges=2 changes_after30=13 first_out=45
CAMPAIGN_MAP seed=3 size=medium map_seed=3 factions=3 turn=50 winner=2 cities_turn30=-1:1,f0:3,f1:1,f2:7 cities_end=-1:0,f0:0,f1:0,f2:12 neutral_t30=1 neutral_t40=0 neutral_t60=- first_take=2 first_attack=3 siege_median=0 siege_max=0 sieges=1 changes_after30=23 first_out=44
CAMPAIGN_MAP seed=1 size=large map_seed=1 factions=4 turn=51 winner=3 cities_turn30=-1:2,f0:4,f1:2,f2:2,f3:10 cities_end=-1:0,f0:1,f1:0,f2:0,f3:19 neutral_t30=2 neutral_t40=2 neutral_t60=- first_take=2 first_attack=15 siege_median=2 siege_max=11 sieges=3 changes_after30=31 first_out=44
CAMPAIGN_MAP seed=2 size=large map_seed=2 factions=4 turn=53 winner=3 cities_turn30=-1:3,f0:2,f1:4,f2:0,f3:11 cities_end=-1:0,f0:0,f1:0,f2:0,f3:20 neutral_t30=3 neutral_t40=0 neutral_t60=- first_take=2 first_attack=5 siege_median=2 siege_max=5 sieges=3 changes_after30=25 first_out=23
CAMPAIGN_MAP seed=3 size=large map_seed=3 factions=4 turn=28 winner=3 cities_turn30=- cities_end=-1:0,f0:0,f1:3,f2:1,f3:16 neutral_t30=- neutral_t40=- neutral_t60=- first_take=2 first_attack=7 siege_median=3 siege_max=3 sieges=1 changes_after30=0 first_out=28
CAMPAIGN_SIEGE sieges/assaults/sallies/starved: small 1/1/0/0, 1/1/0/0, 2/2/0/0; medium 1/1/0/0, 3/1/1/0, 2/2/0/0; large 3/3/0/0, 3/3/0/0, 1/1/0/0
```

after:
```
CAMPAIGN_MAP seed=1 size=small map_seed=1 factions=2 turn=76 winner=1 cities_turn30=-1:3,f0:1,f1:3 cities_end=-1:0,f0:0,f1:7 neutral_t30=3 neutral_t40=3 neutral_t60=1 first_take=27 first_attack=57 siege_median=4 siege_max=4 sieges=2 changes_after30=4 first_out=76
CAMPAIGN_MAP seed=2 size=small map_seed=2 factions=2 turn=81 winner=-1 cities_turn30=-1:4,f0:1,f1:2 cities_end=-1:0,f0:1,f1:6 neutral_t30=4 neutral_t40=3 neutral_t60=0 first_take=6 first_attack=81 siege_median=-1 siege_max=-1 sieges=0 changes_after30=4 first_out=-1
CAMPAIGN_MAP seed=3 size=small map_seed=3 factions=2 turn=76 winner=1 cities_turn30=-1:4,f0:1,f1:2 cities_end=-1:0,f0:0,f1:7 neutral_t30=4 neutral_t40=2 neutral_t60=0 first_take=7 first_attack=54 siege_median=4 siege_max=4 sieges=2 changes_after30=5 first_out=76
CAMPAIGN_MAP seed=1 size=medium map_seed=1 factions=3 turn=81 winner=-1 cities_turn30=-1:3,f0:1,f1:2,f2:3 cities_end=-1:0,f0:1,f1:5,f2:3 neutral_t30=3 neutral_t40=1 neutral_t60=0 first_take=5 first_attack=27 siege_median=-1 siege_max=-1 sieges=0 changes_after30=35 first_out=-1
CAMPAIGN_MAP seed=2 size=medium map_seed=2 factions=3 turn=81 winner=-1 cities_turn30=-1:3,f0:1,f1:4,f2:1 cities_end=-1:1,f0:1,f1:6,f2:1 neutral_t30=3 neutral_t40=2 neutral_t60=1 first_take=5 first_attack=10 siege_median=1 siege_max=4 sieges=3 changes_after30=26 first_out=-1
CAMPAIGN_MAP seed=3 size=medium map_seed=3 factions=3 turn=81 winner=-1 cities_turn30=-1:2,f0:1,f1:3,f2:3 cities_end=-1:0,f0:1,f1:6,f2:2 neutral_t30=2 neutral_t40=1 neutral_t60=0 first_take=4 first_attack=26 siege_median=-1 siege_max=-1 sieges=0 changes_after30=42 first_out=-1
CAMPAIGN_MAP seed=1 size=large map_seed=1 factions=4 turn=81 winner=-1 cities_turn30=-1:5,f0:1,f1:4,f2:2,f3:2 cities_end=-1:1,f0:1,f1:6,f2:4,f3:2 neutral_t30=5 neutral_t40=3 neutral_t60=2 first_take=7 first_attack=19 siege_median=5 siege_max=7 sieges=3 changes_after30=64 first_out=-1
CAMPAIGN_MAP seed=2 size=large map_seed=2 factions=4 turn=81 winner=-1 cities_turn30=-1:4,f0:1,f1:2,f2:3,f3:4 cities_end=-1:2,f0:1,f1:3,f2:4,f3:4 neutral_t30=4 neutral_t40=3 neutral_t60=2 first_take=5 first_attack=13 siege_median=-1 siege_max=-1 sieges=0 changes_after30=43 first_out=-1
CAMPAIGN_MAP seed=3 size=large map_seed=3 factions=4 turn=81 winner=-1 cities_turn30=-1:3,f0:1,f1:5,f2:3,f3:2 cities_end=-1:0,f0:1,f1:3,f2:6,f3:4 neutral_t30=3 neutral_t40=3 neutral_t60=0 first_take=5 first_attack=13 siege_median=-1 siege_max=-1 sieges=0 changes_after30=53 first_out=-1
CAMPAIGN_SIEGE sieges/assaults/sallies/starved: small 2/2/0/0, 1/0/0/0, 2/2/0/0; medium 1/0/0/0, 3/2/1/0, 0/0/0/0; large 3/2/1/0, 0/0/0/0, 0/0/0/0
```

The untuned phase-D run (before Task 8's siege tuning) had siege medians small 0, medium 5, large 10 with maxima 0, 20
and 27 (`build/measure_after.txt`); the tuned run is above.

## Task 9 (help and preview)

Done as written, with these differences from the plan:

- **The help's map page became two pages.** With movement points, the ground costs, rivers / crossings, held ground and
  the three fog states added, page 1 needed `(1152, 940)` at 1280x800 (over the 800 ceiling). It is split into "THE MAP"
  (the landscape, the clicks, the attack order, movement points and the ground costs, rivers and crossings, held ground
  and who joins, the battle ground) and "THE MAP: FOG AND THE PANEL" (the three fog states, the keys, the side panel, the
  retreat, the pass screen, Auto-resolve). The panel, page line, buttons and footer are unchanged; the help is now five
  pages (was four). `ui/campaign_help.gd`'s header comment says five.
- **Every number in the new help lines comes from `CampaignData`.** A small static `CampaignHelp._cost(v)` writes a number
  with one decimal and no trailing ".0"; the movement line reads `ARMY_POINTS` and the ground line reads each
  `MAP_TERRAIN[key].cost` (road, plain, hills, forest, marsh, ford), and "within %d cells" reads `JOIN_REACH`. Nothing is
  hard-coded.
- **The preview's drawing is in `ui/map_preview.gd`, not `game/new_campaign.gd`.** `new_campaign.gd` only wires it
  (`_preview.show_map(MapGen.make(...), colours)`), so the ink change is there. It now draws with the ink kit (ui/ink.gd)
  like the old drawn map did: each river as `Ink.river_line` (a pale wash between two wavering banks), each road as
  `Ink.dotted`, each town as a small ink circle (paper disc, ink ring, centre dot) at its node's position, and each home
  town as the faction-coloured disc over it. Rivers come from `map.rivers`, roads from `map.roads` (node index pairs) and
  towns from `map.nodes[i].pos`, scaled to fit the box with the same `min(...)` fit and centred. `Ink.river_line` gained
  an optional `width` (default `RIVER_WIDTH` 17), so the preview uses 6 px; every old caller is unchanged.
- **No change to `game/new_campaign.gd`.** The screen already builds the generated map and passes it, with the legend and
  the home colours; only the preview's painter needed the ink.

New test: `tests/test_help_table.gd::test_the_campaign_help_names_the_ground_costs_and_the_three_fog_states` — the help
text contains "8 movement points" (from `ARMY_POINTS`) and, for road / plain / hills / forest / marsh / ford, the ground
name next to its `MAP_TERRAIN[key].cost`, and the three fog words dark / grey / in sight. Fails on the old text.

Verification (every result line):

- parse checks clean: `ui/campaign_help.gd`, `ui/map_preview.gd`, `ui/ink.gd`, `tests/test_help_table.gd`.
- `--only=help`: `TESTS passed=21 failed=0` (page 1 fitted after the split; the old single page failed with `(1152.0, 940.0)`).
- `--only=new_campaign`: `TESTS passed=4 failed=0`.
- `--only=no_key_hints`: `TESTS passed=7 failed=0`.
- `--only=campaign_flow`: `TESTS passed=15 failed=0`.
- `--only=ink`: `TESTS passed=5 failed=0`.
- `--only=city_screen`: `TESTS passed=39 failed=0`.
- `--only=map_grid`: `TESTS passed=10 failed=0`.
- `--only=map_view`: `MAPVIEW build large ms=118.1`, `TESTS passed=8 failed=0`.
- Shots: `xvfb-run ... godot --path . -- --campaign-shot=build/shots/c`: 19 PNGs, no `SCRIPT ERROR`; the help pages are
  `build/shots/c_help.png` (page 1 / 5), `c_help2.png` (page 2 / 5), `c_help3.png`, `c_help4.png`, `c_help5.png`. Both
  map pages read clearly at 1280x800. `tests/render_menu_shot.gd --scene=new_campaign`: `build/shots/new.png` (medium, 3
  factions) and `build/shots/new_large.png` (`--size=large --factions=6 --seed=5`): ink rivers with banks, dotted roads,
  ink town marks, coloured homes, all inside the preview box, no overlaps.

The full `tools/selfcheck.sh` was not run (the owner asked not to). Changes are left in the working tree, not committed.

## Close: whole-branch review (2026-12-11)

A tier-careful reviewer read `main...phase-d`. It confirmed one bug, and checking its open item found one more:
- `Campaign.known_city`: a town the faction lost out of sight kept the snapshot from when it was its own (owner == the
  faction), so the map panel treated the foe town as own and showed its live garrison, buildings and the Open city
  plate. Now a lost town reads its new owner and nothing newer than the last look. Test
  `test_fog::test_a_lost_town_is_known_as_lost` (failed before: owner 0 against 1).
- `MapScreen._siege_section` showed a siege between two other factions at a town out of sight. Now only the
  besieger, the town's owner or a faction that sees the town is shown it. Test
  `test_map_panel::test_an_unseen_siege_is_not_shown` (fails without the guard).
Checked with no bug found: the AI reads foes only through `sees_army` / `_known_army` / `known_city`; `MapGrid.path`
restores its temporary weights; save version 8 is enforced; there is no rng outside `campaign.rng` and no drawing in
`campaign/`. The reviewer did not finish its sweep of `view/map_view.gd`. It stopped early: its tool output was being compacted.
