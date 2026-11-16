# Phase B notes

What each task changed against `docs/plans/phase-b-siege-rework.md`, and measured numbers.

## Task 1: siege map with one wall across the field

What changed against the plan:
- `CityLayouts` layouts are now `wall_x`, `gate_y`, `depth`, `towers` (y along the wall), `ladders` (y on the outer
  face), `keep`, `buildings`, `min_arena`, `defend_at`, `attack_at`. The old `walls`, `gate` and `inner` keys are gone;
  three static helpers build the rects from the numbers, so the battle and the city screen share them:
  `gate_rect(l)`, `wall_rects(l, top, bottom)` (north and south stretch round the gate) and `tower_rect(l, y)`.
  `TOWER_SIZE` moved to `CityLayouts` (`BattleSetup.TOWER_SIZE` points at it) and `GATE_W := 6.0` is new.
- `depth` is the ground from the wall's inner face to the arena's east edge (rounded up to the 2 m nav grid). The
  town (`BattleSetup.inner`) is all of it, the whole arena height. The keep stands 4 m in front of the east edge.
- Wall centre lines: village -26 (not -27, so every block stays on the 2 m grid; the town is 1 m off centre), town
  -42, city -62. Towers and ladder spots take turns along each stretch, evenly spaced from the gate to the edge of
  min_arena, a tower first (fix after review, see below): village towers +-17, ladders +-45; town towers +-13, +-51,
  ladders +-32, +-70; city towers +-13, +-43, +-75, ladders +-27, +-60, +-92 (2/4/6 each; odd tower centres keep the
  6 m block on the grid; every spot at least 7 m clear of the gate and 11 m of every tower block).
  The town's and city's barracks and market moved 14 m further from the gate's line (town y -40 / 32, city -52 / 42)
  so the plan's tower and wall places beside the gate do not overlap them at the smaller plan scale.
  `attack_at` stays about 55 m west of the wall's outer face, `defend_at` 12 to 28 m inside, as before.
- One gate for every size (controller ruling): several gates touch the gate unit, both nav grids, the view and the AI.
- `BattleSetup.CITY_FROM_EDGE` and `CITY_EAST_MARGIN` are gone (the wall's place follows `depth`).
- No change was needed in `sim/battle_sim.gd`, `sim/side_ai.gd`, `sim/formations.gd` or `view/city_view.gd`: they
  read `inner`, the gate and the blocks, never the ring. `_wall_spots` now fills the two long stretches (about 125 spots
  for the town at 160 m height), nearest the gate first; the long wall rects tile with 4 m pieces (screenshots).
- The city screen draws the wall as a band across the whole plan height on the west, the gate, the tower places, the
  town behind; `plan_scale` fits the gate, towers, keep and buildings (with the spread towers: city 3.7 px/m, was
  6.0; town 5.4, was 9.1; village 10, as before).
- `tests/test_city_view.gd`: the town's wall is now 40 kit pieces (two 77 m stretches), was 68 (five ring rects).
- `tests/test_siege.gd`: the shoot-over-a-wall pair stands across the west wall 30 m north of the gate (was the
  ring's north wall); the town setup has 12 blocks (was 15).
- `tests/run.gd` takes `-- --only=<part of a file name>` to run some test files.
- Test cost: "a battle ends" at 2000 troops runs for the village only. Measured (seed 5, 1000 recruits a side, all
  computer): village ends at 81 s of battle (16 s wall clock), town and city at the 900 s time limit (131 s and 188 s
  wall clock). On the old ring the same runs ended at 58 s (village), 404 s (town) and 900 s (city), so the town/city
  stall at 2000 is older than this task: after the gate breaks, a third of the attackers hold the keep's yard in
  formation next to defenders holding there too and kill about one a second (diagnosed: 336 attackers alive from 50 s
  on, 852 defenders, gate down at 10 s). Controller ruling: this stall is Task 2's (siege AI), not fixed here.

Measured, before (HEAD ad981af, ring) and after (seed 1 scripted battles; siege_balance all cases, town):

| | before | after |
|---|---|---|
| skirmish | winner 0, 68.5 s, step_avg 0.08 | winner 0, 68.5 s, step_avg 0.07 |
| last_stand | winner 1, 39.3 s, peak 328 | winner 1, 39.3 s, peak 328 |
| mirror | winner 1, 14.0 s | winner 1, 14.0 s |
| field | winner 0, 17.5 s, step_avg 5.01 | winner 0, 17.5 s, step_avg 4.94 |
| siege | winner 0, 19.1 s, step_avg 3.97, peak 761 | winner 0, 19.0 s, step_avg 4.02, peak 761 |
| defence | winner 0, 51.2 s, step_avg 2.84, peak 941 | winner 0, 48.7 s, step_avg 2.80, peak 941 |
| walls_hold (wall 2, 4 towers, 1.5:1) | defender 5/5, gate broke 5/5 at 78.3 s, 90.0 s | defender 5/5, gate never broke, 76.2 s |
| gate_time (target gate_break_s 30 to 120) | 78.3 s | - (no break: target missed) |
| no_walls (target >= 2 fewer than walls_hold) | defender 0/5, 24.1 s | defender 1/5, 25.9 s |
| assault (wall 1, 2 towers, 2.5:1; target <= 1/5) | defender 0/5, gate 23.4 s, 48.9 s | defender 0/5, gate 23.4 s, 50.2 s |

Every siege still ends. The one balance change: at wall level 2 the town's four towers now all stand near the gate
(+-9 and +-33 m on the one wall); on the ring the third and fourth stood at the east corners and never shot. With
four towers on the attacked wall the 1.5:1 attackers die before the gate breaks, so `gate_time` misses its 30 to 120 s
target. Left for the owner's playtest (balance is judged by playing); spreading the towers further apart or a weaker
level-2 tower are the knobs.

### Task 1 fix after review: towers cover the wall, not the gate

Controller ruling on the first measurement: on a straight wall the towers are spread along each stretch,
interleaved with the ladder spots (numbers above), at most one pair near the gate. Re-measured (siege_balance all
cases, town; scripted battles seed 1):

| case | before (ring) | first straight wall (4 towers at +-9, +-33) | towers spread (+-13, +-51) |
|---|---|---|---|
| walls_hold (target defender >= 3/5) | 5/5, 90.0 s | 5/5, 76.2 s | 5/5, 96.6 s |
| gate_time (target 30 to 120 s) | 78.3 s, 5 breaks | - (0 breaks) | 91.7 s, 3 breaks |
| no_walls (target >= 2 fewer than walls_hold) | 0/5, 24.1 s | 1/5, 25.9 s | 2/5, 25.5 s |
| assault (target <= 1/5, lost_whole 0) | 0/5, gate 23.4 s, 48.9 s | 0/5, gate 23.4 s, 50.2 s | 0/5, gate 24.1 s, 50.2 s |

Every target is met again. Scripted battles: siege winner 0 at 19.1 s (step_avg 3.88), defence winner 0 at 52.4 s
(step_avg 2.62); the four field presets unchanged.

## Task 2: ladders in battle, infantry on the walls

Built by an agent that stopped at the usage limit before its checks; the main session finished the checks, fixed the
ladder share and wrote these notes.

What changed against the plan:
- `GameData`: `WALL_GROUPS = ["rng", "inf"]`; ladder rules `CLIMB_TIME` 4 s, `CLIMB_EXPOSED` 1 s (wall-top melee
  reaches a climber only in its last second), `CLIMB_GROUPS = ["inf", "hero"]`, `LADDER_FOOT` 2 m, `LADDER_R` 2.5 m,
  `LADDER_CLIMBERS` 2 at once per ladder, `WALL_FIGHT_R` 10 m (wall-top melee reach along the wall),
  `LADDER_GUARDS = {inf = 4}` (defender infantry posted on the wall beside each ladder at the start) and
  `LADDER_SHARE` 0.3 (new, see below). `WALL_TOP.desc` and the siege help page name ladders, who climbs, infantry on
  the walls.
- Climbers leave their band while on the ladder, stand on the wall-top at the top, fight wall-top enemies, then go
  down into the town. Shooters can hit a climber all the way up.
- `LADDER_SHARE` (main session): the agent's rule sent 4 of every 5 infantry to 4 ladders while the gate stood, so the
  gate was hardly battered and the 2.5:1 assault lost 5/5 at 494 s (ladders 4). Now 30 % of the climbers go to the
  ladders (by unit id), the rest batter the gate. 10 % was tried: no better at 1.5:1 (gate still not broken).
- Siege AI (`SideAI._attack`): once the gate is down, attacker infantry and cavalry charge while defenders stand on the
  ground, and hold the keep's yard only when none are left (holding beside the defenders' own hold was the Task 1
  stall). The "a battle ends" test runs every size at 20 and 2000 troops again.
- `tests/siege_balance.gd` and `tests/render_battle_shot.gd` take `--ladders=N`.

Measured (town; siege_balance 5 seeds):

| case | ladders 0 | ladders 4 (share 0.3) |
|---|---|---|
| walls_hold (1.5:1, target defender >= 3/5) | 5/5, gate broke 3/5 at 91.7 s, 93.2 s | 5/5, gate not broken, 89.5 s |
| gate_time (target 30 to 120 s) | 91.7 s | - (no break; the 0-ladder case is the target) |
| no_walls | 0/5, 9.7 s | 0/5, 9.7 s |
| assault (2.5:1, target <= 1/5) | 0/5, gate 24.1 s, 45.4 s | 0/5, gate 28.5 s, 49.5 s |

At 1.5:1 the gate breaks only just before the attackers die, with or without ladders; the outcome is the same. Ladders
do not make the assault faster with the computer's simple plan; their value on the campaign is that they allow an
assault (Task 3). Balance is the owner's call.
Scripted battles (seed 1) unchanged against Task 1: siege winner 0 at 19.1 s (step_avg 4.09), defence winner 0 at
52.4 s (step_avg 2.94), the four field presets the same.
2000-unit siege (preset siege, battle size 2.63, 2001 units): ladders 0 step_avg 3.60 ms, step_max 62.9 ms; ladders 4
step_avg 3.88 ms, step_max 58.0 ms.

Screenshots: `build/shots/b2_ladder_close.png` (a ladder at the wall, attackers at its foot, climbers fighting a
defender on the wall-top), `build/shots/b2_siege_12s.png` / `_30s.png` (whole wall, climbers going down into the town).
The ladder is a thin pole pair, readable close up, hard to see at 75 m.

**Open bug found here (older than Task 2, same numbers at b014909):** the 2000-unit siege preset (battle size 2.63)
runs to the 900 s limit. The gate (78,900 hp, scaled with the battle size) is battered to 39,510 by 300 s; then the
attackers stop hitting it although 320 of their infantry are alive outside, and only 52 riders inside and 19 archers
on the wall are left. To fix before Task 3 (the campaign sends big armies into sieges).
