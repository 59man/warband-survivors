# Phase A notes

## Task 1: defenders inside the walls, walls 4 m

Root cause (measured with `test_siege_defenders_start_inside` before the fix): `BattleSim._place` laid every side out
as a block of `Formations.rank_width(n)` ranks at 1.5 m round `at` (the layout's `defend_at`), with no regard for
`inner`. `spawn` then moved each unit that landed in blocked ground (wall, building, keep) to `nav.nearest_free`, which
for a unit in a wall is as often the outside as the inside. Garrison of 50: fine in all sizes. Outside the walls at step 0:
village 400 units 84 (e.g. charger 19 m west, 29 m north of the middle), village 1200 591, town 1200 290; city fine
(120 x 92 m is room enough). Units did not walk out later (the defender's posts are all inside); only the start was wrong.

Fix: a siege defender's ground units go through `BattleSim._place_inside`: a grid over `inner` (0.7 m off the walls,
1.5 m apart, closer down to 0.9 m when the garrison is bigger than the room, shared cells beyond that), blocked
cells skipped, the cells nearest `defend_at` filled first (a blob, not rank by rank). `kind`, `defender` and `inner`
are now set before the sides are laid out. 1200 units in a village (about 1270 m2 free) is packed at 0.9 m and shares cells;
the crowd push spreads them, and the test shows all 1200 still inside after 300 steps.

Walls: `CityLayouts.WALL_T = 4.0`; every wall, the gate and `inner` of the three layouts use it, the outer face stays
and the wall grows inwards. Tower centres are unchanged: they must stay odd on the 2 m grid (a 6 m block), so a tower's
inner face lines up with the wall's inner face and it juts 2 m out. `CityView` stretches the 2 m wall and gate models
across to the rect's thickness (`KIT_THICKNESS`). The town now has 68 wall pieces (was 72, shorter side walls).

Side effect found by the suite: attacking archers hold at `RANGE_FRACTION * reach` from the gate's outer face and shoot
the wall-top units on the wall's middle line, now 2 m in instead of 1; `SideAI._attack` subtracts `WALL_T / 2` so they
stand where they did before relative to the wall-top.

BATTLE lines (seed 1), old then new: siege winner=0 time=17.5 step_avg=3.81 peak_units=761 -> time=18.4 step_avg=3.72
peak_units=761; defence winner=0 time=42.7 step_avg=2.46 peak_units=941 -> time=45.5 step_avg=2.46 peak_units=941.
