# Phase 6 notes

## Task 2: Ranges you can see

**Root cause (verified by screenshot).** `build/shots/t2/before_ranges_near.png` (`--preset=field`, archers selected, Space
held, camera distance 40 = the play distance): only the gold war cry ring (30 m) is on screen. The archers' reach is 75 m, so
its thin ring line lies outside the 40 m view; every pixel on screen is inside the reach and nothing marks that. At distance 80
(`before_ranges.png`, the old `--shot`) the ring is on screen, which is why the shot always looked fine. The main session's
second suspicion, rings built once and not following the bands, was wrong: `_slow_tick` already calls `_refresh_rings()` every
`TICK` (0.2 s) and `test_rings_follow_the_units_on_the_slow_tick` covers the data; it only lacked a check of the drawn mesh.

**Built.** `BattleView.show_rings`: each own/foe reach ring gets a filled zone under it, a triangle fan in the same single mesh
(same segment count as the ring, drawn first by index order, no depth write, lifted 0.10 m on `_land_height_at`; the war cry
stays a ring). New helpers `ring_fill_triangles()` and `rings_centre()` (mesh AABB centre) for the tests. Help note in
`ui/battle_hud.gd` says Space tints the zone and rings its edge. `--shot` now also takes `<prefix>_ranges_near.png` (archers
selected, distance 40) before the old distance-80 `_ranges.png`.

**Differs from the plan.** Alpha 0.2, not 0.12: at 0.12 the whole-screen wash was barely distinguishable from no overlay at
distance 40 (`after_ranges_near.png`); at 0.2 it reads (`after2_ranges_near.png`). Refresh stays on the existing 0.2 s slow
tick (the plan said 0.25 s; same mechanism, nothing new to add). Limit: the fan has one centre height, so a hill inside a zone
shows through it (`ponytail:` comment in `show_rings`).

**What the owner will see at distance 40.** A uniform tint over the whole screen (blue-grey for own archers) and the ring's edge
in a corner or on zoom-out; the tint says "everything you see is in reach".

**Evidence.** Screenshots in `build/shots/t2/`: `before_ranges_near.png`, `before_ranges.png`, `after_ranges_near.png` (alpha
0.12), `after2_ranges_near.png` (alpha 0.2, final), `after_ranges.png`. Tests: `test_rings_have_a_filled_zone_under_them`,
`test_rings_follow` in `tests/test_battle_scene.gd`.
