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
2000-unit siege (preset siege, battle size 2.63, 2001 units, every side computer-played): ladders 0 ends at 27.0 s,
attacker wins, gate broken, step_avg 13.0 ms, step_max 84.2 ms; ladders 4 ends at 31.3 s, attacker wins, step_avg
11.8 ms, step_max 80.6 ms.

Screenshots: `build/shots/b2_ladder_close.png` (a ladder at the wall, attackers at its foot, climbers fighting a
defender on the wall-top), `build/shots/b2_siege_12s.png` / `_30s.png` (whole wall, climbers going down into the town).
The ladder is a thin pole pair, readable close up, hard to see at 75 m.

(A first measurement left the preset's person-controlled side without orders and ran to 900 s; that was the test
script, not a bug: with every side computer-played the battle ends as above.)

## Task 3: the siege on the campaign map

What changed against the plan:
- Data: `CampaignData.FOOD`, `STARVE_SHARE`, `SIEGE_ATTRITION`, `LADDER_POINTS`, `LADDER_COST`, `LADDERS_TO_ASSAULT`,
  `SAVE_VERSION` 3; `breaks_walls = true` on the Charger (read by `Campaign.can_assault` straight from `GameData.UNITS`;
  the sim does not read it yet). City state: `food`, `siege` ({} or `{faction, armies, turns, ladder_points}`).
- `Campaign.move_army` onto an enemy city: no garrison and no armies on the node = taken on arrival (walled or not);
  walled with defenders = the army stops on the node and `siege_started` (`siege_joined` for a second army of the
  same faction, an addition to the plan); unwalled with defenders = a battle at once from outside, as before. Armies on
  the node that are not the city owner's (a third faction, besiegers meeting a relief army) meet the arriving army in a
  field battle first; the owner's own armies on the node defend and do not stop a siege.
- `pending_battle` has a new key `attacker_armies` (ids) so every besieging army fights the assault; `attacker` stays
  the first. `_battle_sides` builds both sides the same way (hero of the first army that has one). `_battle` became
  `_start_battle` (several attackers, used by `assault` and the field battle).
- `_sync_sieges()` (called by `siege_of`, `besieged_city`, `ladders`, the round, `move_army`, `apply_result`) drops
  armies that are gone, moved or of another faction, and a siege with none left or whose city changed hands: marching
  away or losing the army ends it and its ladder points at once (Review Focus 1). Food refills +1 per round in a city
  without a siege.
- `_siege_round` (from `_new_round`): a city with no garrison and no defending army falls first; else turns +1, ladder
  points += men * `LADDER_POINTS` (men counted before the round's losses), each besieging army loses
  `roundi(n * SIEGE_ATTRITION)` per type (groups under 17 lose none: a known ceiling), food -1 or, at 0, the garrison
  loses `max(1, roundi(n * STARVE_SHARE))` per type. A besieging army wiped out is removed.
- A won assault clears the siege and moves every attacking army onto the node. Setup: `ladders` and the defender's
  `hungry` (food 0 during a siege) are set in `_base_setup`; nothing in the sim reads `hungry` yet (Task 5).
- `CampaignAI.take_turn`: an army that besieges storms when `can_assault`, else waits (and never marches off); a
  city is assaulted once per turn. Placeholder for Task 7. `game/campaign_scene.gd` counts every attacking army in the
  battle panel and its screenshot prop (`--shot`) storms the city at once.
- Tests: `tests/test_campaign_siege.gd` (25 tests, written first and seen failing on the missing constants);
  `T.storm(c, city)` (tests/t.gd) gives the besiegers the minimum ladders and assaults; the old tests that made a
  siege battle by marching now call it (campaign_flow, city_damage, handover, towers); `test_enemy_city_starts_a_siege`
  expects `siege_started`. The old-save test in test_city_damage still passes (version - 1 = 2).
- Not done / left: gate repair (`GATE_REPAIR`) still runs during a siege; a lost assault keeps its ladders; no UI yet
  (Task 6: the map still sends `move_army` and refreshes, a siege shows nothing but the army standing on the city).

Scripted campaign, before (HEAD 575fc61) and after, `--seed=N`, bot marches every 6 turns and now assaults when it can:

| seed | before | after |
|---|---|---|
| 1 | turns=42 result=win battles=5 cities=0,0,0,0 took=humans:4,dead:2 | turns=81 result=none battles=7 cities=0,1,1,1 took=humans:3,dead:4 |
| 2 | turns=42 result=win battles=5 cities=0,0,0,0 | turns=81 result=none battles=5 cities=0,1,0,0 took=humans:3,dead:2 |
| 3 | turns=42 result=win battles=5 cities=0,0,0,0 | turns=81 result=none battles=8 cities=0,1,0,1 took=humans:4,dead:4 |
| 4 | turns=42 result=win battles=5 cities=0,0,0,0 | turns=81 result=none battles=7 cities=0,1,1,1 took=humans:3,dead:4 |
| 5 | turns=42 result=win battles=5 cities=0,0,0,0 | turns=81 result=none battles=8 cities=0,1,0,1 took=humans:4,dead:4 |

Every run ends (at the 80-turn limit now, no winner). Why: the bot's 230 men need 4 to 7 rounds for two ladders
(0.02 per man per round), lose 3 % a round meanwhile and the Dead (whose chargers assault at once) retake cities.
That is the new pace of a siege, not a hang; the bot never reinforces. Balance is the owner's playtest; the knobs are
`LADDER_POINTS`, `LADDER_COST`, `SIEGE_ATTRITION`, `FOOD`.

### Task 3 fix after review

- An army that won a field battle on an enemy city's node kept that node as its target; the next `move_army` got a
  one-node path, skipped it and cleared the target, so the army stood there for good (the computer's faction then never
  sortied again). Now an army sent to the node it stands on arrives there again: it besieges or takes the city.
  Standing still costs no move. Marching away from the node stays free.
- Only the city owner's armies defend it: a third faction's army on the node no longer stops an empty garrison from
  falling and is not put on the defender's side of an assault.
- Deferred to Task 7 (the computer's siege play): a computer besieger assaults on the turn after it arrives, never on
  the arrival turn. Deferred to Task 4: gate repair still runs while the city is besieged.

## Task 4: sally

What changed against the plan:
- `Campaign.can_sally(city)`: the city is besieged, `state.current` is its owner, no battle is pending, and there are men
  inside (garrison or an army of the owner on the node). `Campaign.sally(city)` queues a pending battle
  `{kind = "field", sally = true, city, node, attacker = -1, attacker_faction = owner, attacker_armies = owner's armies on
  the node, defender_faction = besieger, defender_armies = the besiegers}` and, with no person in it, calculates it at
  once. Side 0 = the owner's armies plus the garrison (last pool), side 1 = the besiegers; no walls, the doubled field
  arena (`battle_setup` already did that for `kind == "field"`). Only the owner's armies go out (`_owner_armies`, now
  shared with `assault`).
- New pending-battle key `attacker_faction` (every battle gets it), because a sally can have no attacking army. Read through
  `Campaign.attacker_faction()` (falls back to the army's faction for a hand-made pending battle); `odds()`,
  `_battle_sides()` and `game/campaign_scene.gd::_battle_info` use it (the scene also counts the garrison for a sally; no
  other UI change, that is Task 6). `_start_battle` got its tail split off as `_queue_battle(pb)`.
- `apply_result` needed no change: `_battle_sides` adds the garrison as side 0's last pool for a sally, so losses map back
  to the garrison and armies, fought or calculated. A won sally ends the siege only when the besiegers are all destroyed
  (`_sync_sieges`, as in Review Focus 1); survivors from a time-out keep it. A lost sally keeps the siege and the losses; a
  wiped-out inside leaves the city to fall at the next round. The sallying armies lose their moves like any attacker.
- Gate repair (carried from Task 3): `_new_round` skips the repair for a city with a siege; it resumes when the siege ends.
  `test_repair_per_round_and_stop_at_maximum` (test_city_damage) now lifts the siege first.
- No limit on sallies per turn (a person could sally twice in one turn if the first leaves men inside); Task 7 decides when
  the computer sallies.
- Tests: 9 new in `tests/test_campaign_siege.gd` (written first; the file did not even parse without `can_sally`/`sally`).

## Task 5: auto-resolve knows walls, ladders and hunger

What changed against the plan:
- `GameData.HUNGRY_DMG` 0.75. The sim cuts `SimUnit.dmg` of every unit (towers included) of a side with `hungry` at setup;
  `AutoResolve.side_strength` cuts the whole dps of such a side, so both agree.
- `CampaignData.AUTO_WALL_WEIGHT` 1.5, `LADDER_WALL_SHARE` 0.3. The wall term multiplies the walled defender's troop hit points
  by `1 + AUTO_WALL_WEIGHT x wall_factor` (`AutoResolve.wall_factor(setup)`: `1 - LADDER_WALL_SHARE x ladders / ladder spots`);
  the gate's hit points are added after. `AUTO_GATE_WEIGHT` 0.5 -> 0.25 and `AUTO_TOWER_WEIGHT` 50 -> 25 (re-fitted).
- `Campaign.apply_result`: a siege is taken only when `r.survivors[0]` is not empty; otherwise both sides' losses stand (the
  garrison is wiped, the besiegers' army is gone, the siege ends through `_sync_sieges`, the city stays with its owner).
- `CampaignAI.sortie_odds` fills `ladder_spots` (layout size), `ladders` (when that faction already besieges) and `hungry`
  (food 0 during a siege), so it equals `Campaign.odds()` for the same siege (test in test_campaign_siege).
- `tests/auto_resolve_check.gd`: 24 siege matchups with ladders 0 / all / all + hungry (56 to 79), `AUTO_SIEGE` line.
- Tests (new, written first, seen failing): test_auto_resolve (ladders monotonic, hungry dps, fought battle's `dmg`),
  test_handover (win with no survivors), test_campaign_siege (`sortie_odds` = `odds`; this one also passes without the code
  because both ignored ladders and hunger before: it pins the agreement).

Numbers (`tests/auto_resolve_check.gd`, 12 shards in parallel):

| | before (base) | after |
|---|---|---|
| AUTO (24 fitted) | agree 20/24, loss_err 0.137 | 21/24, 0.118 |
| AUTO_HOLDOUT (32) | 27/32, 0.161 | 28/32, 0.132 |
| AUTO_SIEGE (24 new) | 19/24 (old weights) | 20/24, 0.152 |

Finding: in the fought battles ladders do not help the attacker (they hurt: 169 Humans against 599 Dead in a town lose 68 %
with four ladders, 33 % with none; 599 Dead against 41 Humans win 3 of 3 without ladders and lose 3 of 3 with four), hunger
helps clearly. `LADDER_WALL_SHARE` therefore only has a small, flat-optimum value; ladder tuning in the sim (Task 2's
`LADDER_SHARE`) is the owner's playtest call. The fit used all 80 setups (nothing held out).

### Ladder fix (after Task 5)

Bug: with ladders the computer's siege attacker did worse in fought battles (599 Dead against 41 Humans in a town: win 3/3
with no ladders, loss 3/3 with four; 169 Humans against 599 Dead lost 68 % with four ladders, 33 % with none; the 2.5:1
assault broke the gate at 28.5 s against 24.1 s).

Root cause (traced per 8 s with unit counts by side, class and place): `_ladder_for` sent 30 % of the infantry (by id) to the
ladders while the gate stood. A ladder takes two at a time, so about 90 of 514 men queued idle at the four feet, and the
rest of the gate's battering was missing: gate hit points fell 600/s instead of 900/s and the gate was still at 8000 when
the last infantryman died. The climbers themselves are no gain either: in a fought 169-against-599 siege with a queue-limited variant they took
about 284 hits (guards 139, wall archers 145) for 58 hits dealt, and in the 599-against-41 case the 16 guards on the wall
were never touched. So every man sent up before the gate is down is lost and is missing at the gate.
Tried and rejected: a queue limit per ladder (claims, 2 + 2 men, even with 1 or 2 guards instead of 4: 169 Humans lost
the siege, 79 infantry were enough to batter the gate but not to also feed the ladders), "climb only when within 10, 20 or
32 m of a foot" (10 and 20 m: nobody within reach; 32 m: everyone, worse).

Fix: `BattleSim._ladder_for` returns no ladder while the gate stands (the computer's infantry batters it), and the nearest
ladder once it is down. `GameData.LADDER_SHARE` is gone (no new number). A person's units still climb whenever they
stand at a foot (the auto-climb in `_think` is unchanged). `SideAI._attack` was tried with wall-top defenders counted as
targets after the breach (so the infantry climbs at once): no better (169 Humans lost .40 -> .40, 599 Dead against 41
Humans .63 -> .68), so it stays as it was.
Tests (`tests/test_ladders.gd`): new `test_ladders_do_not_cost_the_attacker_the_siege` (514 swarm, 51 chargers, 34 shooters
against 41 Humans, ladders 0 and 4, must win both and lose no more than 15 % + 5 men; failed before the fix, the attacker
lost all 599 in both runs of the 4-ladder case), `test_computer_leaves_the_ladders_while_the_gate_stands`; `test_wall_top_melee`
now orders six men to the ladder by hand (the computer no longer climbs with the gate standing); `test_computer_climbs_within_60_s`
is replaced (it required the computer to climb while the gate stood).

Numbers (fought, 3 seeds, `tests/auto_resolve_check.gd` matchups, attacker loss share / time):

| matchup | before | after |
|---|---|---|
| 599 Dead against 41 Humans, no ladders (77) | win 3/3, 0.64, 67 s | same |
| the same with four ladders (78) | loss 3/3, 103 s | win 3/3, 0.68, 66 s |
| 169 Humans against 599 Dead, no ladders (65) | win 3/3, 0.33, 41 s | same |
| the same with four ladders (66) | win 3/3, 0.68, 58 s | win 3/3, 0.40, 52 s |
| the same, hungry (67) | 0.44 | 0.23 |
| 599 Dead against 169 Humans, ladders 4, hungry (76) | loss 3/3, 107 s | win 3/3, 0.63, 64 s |
| `siege_balance` assault 2.5:1, ladders 4: gate break, battle | 28.5 s, 49.5 s | 24.1 s, 45.1 s (= ladders 0) |
| `siege_balance` walls_hold 1.5:1, ladders 4 | gate not broken, 89.5 s | 91.7 s, 93.2 s (= ladders 0) |
| AUTO / AUTO_HOLDOUT / AUTO_SIEGE | 21/24 .118, 28/32 .132, 20/24 .152 | 21/24 .118, 28/32 .132, 20/24 .115 |

`siege_balance` at ladders 0 is unchanged (walls_hold 5/5, gate 91.7 s, no_walls 0/5, assault 0/5 at 24.1 s). The auto-resolve
weights were not re-fitted.

Open: the AI's ladders are now idle while the gate stands, so with ladders the attacker is no stronger than without in these
battles (a ladder only helps the campaign by allowing an assault, Task 3). The cost that remains (169 Humans .40 against .33) is
the defender's guards: they are posted on the wall only when the attacker has ladders, melee on the ground cannot reach them, and
the battle runs on until the shooters have killed them while the towers keep firing. Making ladders a real advantage needs a
rule change that is the owner's call: climbers arrive two at a time into archers and guards; for example stronger climbing
(more at once, a shield bonus while climbing), fewer guards, or letting a ladder's top only be taken in a group. The old
`LADDER_GUARDS` number (4) was not changed.

## Task 6: siege status and actions on the campaign map

What changed against the plan:
- Carried in (controller ruling): a city sallies at most once per round. `city.sally_turn` (round of its last sally, -1 =
  never; saved with the city) is set by `Campaign.sally`; `can_sally` is false while it equals `state.turn`, so the next round
  resets it with no extra code. `CampaignState.create` sets it; `can_sally` reads it with `.get(..., -1)`, so a save
  without the key (none exist outside this branch) still loads. Test `test_a_city_sallies_at_most_once_per_round`
  (same round refused, survives save/load, new round resets it).
- Map panel (owner 2026-11-16, icons instead of text): `MapScreen._update_panel` builds rows, in this order under the city
  name: siege chips (besieger banner, hourglass = turns of siege, food, ladders built / needed), garrison, armies on the node,
  the buildings, a construction line (picture + hourglass + turns). A chip is a `HBoxContainer` named by what it is, holding an
  `Ink.Symbol` "Icon" and a Label "Count"; the words are only in the tooltip (mouse filter PASS, so the wheel still scrolls
  the list). Buildings are a 3-column grid of their pictures (`assets/ui/buildings`, via the now static
  `CityScreen.picture` / `picture_rect`) over `Ink.Pips` (new `step` and `radius`). Own garrison and own armies show every troop
  type as an icon with its count (hero icon without a count) and the moves left as an arrow with n/2; another faction's
  garrison and armies stay rough text ("about 700") next to an icon, as before.
- New `ui/ink_icons.gd` (`InkIcons`): ink glyphs for the troop types, drawn through `Ink.symbol` (it hands unknown kinds
  over) plus food, ladder, banner (tinted), march. `GameData.UNITS[key].icon` names each unit's glyph (hero crown, recruit
  sword, spearman spear, hunter bow, archer arrows, squire helm, rider lance, swarm skull, charger tusks, shooter eye); a test
  fails for a new unit without a drawn icon. The gate and tower (structures) have none.
- Siege mark: `Ink.siege_mark` draws the besiegers' tents (in their faction colour) on both sides of the besieged city's
  plate, from `_draw_ground`; `MapScreen.sieged_nodes()` lists the marked nodes for tests.
- Buttons: Assault (shown on a city the current faction besieges, disabled while `can_assault` is false, tooltip says why) and
  Sally out (shown on the current faction's besieged city, disabled while `can_sally` is false). They call `Campaign.assault` /
  `Campaign.sally` and emit `army_moved`, which the scene already turns into the battle panel. Mouse-only panel buttons, no key
  (listed under "Gamepad deferred to phase 11"). They act for whichever faction's turn it is and a person plays; nothing says
  "player" or "enemy".
- The next-step box: "Besieging X: build ladders or starve it out, then assault." (selected besieging army), "X: the siege is
  ready. Assault now, or wait.", "X is besieged: sally out, or hold." (no army selected and an own city is besieged).
- Battle panel (`CampaignScene._battle_info`): "City assault: X" / "City defence: X" (as before), "Sally from X" for the sallying
  side's person, "Sally against you: X" for the besieger's; the sides are named "Sally" and "Besiegers" in a sally.
- Campaign help: a SIEGES section.
- Dev shots (`--campaign-shot`): `_siege_waiting`, `_siege_ready`, `_siege_own`, `_battle_sally`, `_help` added (props written
  straight into the state, dev only).
- Tests: `tests/test_map_siege.gd` (11: mark, food/ladders/turns chips, Assault disabled then enabled, charger, starving tooltip,
  Sally out, next-step box, icon rows not text, every unit has an icon, font >= 18 and inside the panel), three in
  `test_campaign_flow` (assault panel from the map, sally panel from the map, "Sally against you"), one in
  `test_no_key_hints` (the siege panel), one in `test_campaign_siege`. 512 tests, selfcheck exit 0.

Look (1280x800, `build/shots/b6_c_*.png`): the panel keeps its fixed rect; the list scrolls when a city, siege chips, an
army and the five buildings do not fit (the siege chips are on top, the buildings at the bottom, so the part that matters is
visible without scrolling). Pips use a 22 px step: a smaller step made the rings run together.

Open: the buildings' pictures are 56 px and light-washed; they read as pictures, not as detail. No keyboard shortcut for Assault
and Sally out (a keyboard-only player cannot reach them: the panel buttons take no focus, like Open city and End turn, which do
have keys). The computer's use of sally limits and sieges is Task 7.

## Task 7: the computer plays sieges

What changed against the plan:
- `CampaignAI.take_turn`: sally first (after build and recruit), then each army: an army marching on a city moves, and then
  (also when it has just arrived, controller ruling 1) `_besiege` decides: lift when below `give_up_share` of what the siege
  started with (only with moves left; it marches to its nearest own city), else storm when `can_assault` and `sortie_odds`
  with every besieging army's men and the ladders is at least `assault_odds`, else wait. One assault per city per turn.
  `_sally`: a city of the faction that `can_sally` and whose men inside (garrison and own armies) against the besiegers in
  the open (`AutoResolve.side_strength`, no walls) have `sally_odds` or better sallies. Nothing about the city's hunger is
  special-cased: `sortie_odds` already counts it, so a besieger waits "longer" simply because the odds rise as food runs out.
- `CampaignData.AI`: `assault_odds` 1.69, `sally_odds` 2.25, `give_up_share` 0.5 (first guesses; not tuned).
- `Campaign`: `siege.men` (strength at the start, joins add), `Campaign.men(units)`, `stats` {sieges, assaults, sallies,
  starved} for the scripted campaign (not saved), `siege.men` documented in `campaign_state.gd`.
- `tests/scripted_campaign.gd` prints a `CAMPAIGN_SIEGE` line. 13 new tests in `tests/test_campaign_ai.gd` (written first, 13
  of 27 failed on the missing `stats`/data; faction 0 as computer besieges, assaults and sallies in them).
- Scripted campaign seeds 1 to 5 (bot unchanged): still turns=81, no winner on every seed, cities 0,1,1,1, battles 9 9 9 10 9
  (before 8 8 8 9 8), assaults 6 6 6 10 6 (before 8 8 8 9 8), sallies 3 3 3 0 3 (before 0). Reason: see `docs/decisions.md`
  "Campaign sieges (phase B)": the bot's single unreinforced army takes cities it cannot hold and the Dead retake them
  with sorties of 450; no city starves out. Not tuned to make the bot win (controller ruling).
- Open: the sally and assault thresholds were not played by the owner; a computer besieger with no Charger and few men
  (groups under 17 lose nothing to attrition) never gives up while the odds stay below the bar and the food lasts.

## Task 8: battlefield variety from the map node

What changed against the plan:
- `CampaignData.MAP.nodes[].ground` (`plain | hills | forest | marsh`) and `CampaignData.GROUND` (name, `cover` = share of the
  arena the features cover: plain 0.08, hills 0.20, forest 0.25, marsh 0.20; `weights` per `GameData.TERRAIN` kind, the
  ground's own kind 6, the others 2/1). Grounds chosen against `build/shots/b6_c_map.png` (nearest drawn mountains / woods):
  plain 0 Harrowgate, 2 Vellmoor, 3 Duskhallow, 6, 10, 11; hills 5, 7, 9 (mountains within about 100 px); forest 4, 8, 12 (woods
  beside them); marsh 1 Saint Orrin's Ruin (no marsh is drawn: it sits in the pale water stains, the only marsh on the map).
  The map has no drawn marsh, so a marsh node is unmatched by a symbol; the panel glyph names it.
- `BattleSetup.random_terrain(rng, arena, count, keep_clear, weights := {}, share := 1.0)`: stops at `count` features or when they
  cover `share` of the arena; with `weights` each kind is drawn by weight, without them the kinds cycle as before (sieges, the
  presets and `siege_balance` produce the same terrain as before). Tries cap 300 -> 3000 (a 25 % forest needs about 100 features).
  `field_terrain_count` stays (the quick-battle `field` preset keeps its own mix, 12 x 4 features); the campaign no longer uses it.
- `Campaign.battle_setup`: a siege keeps `BATTLE_TERRAIN` (12, around the city); a field battle, a sally included (its `node` is the
  city's), takes `GROUND[node.ground]` and the battle seed, so the same seed gives the same field and two battles differ.
- Real density: the old field terrain was a fixed 48 features whatever the army; at 1000 units (arena about 506 x 316 m) that is
  about 8 % cover, which is what plain is now. Forest is about three times denser than before at that size (148 features).
- Map panel (Task 6 style): `GroundRow` / chip `Ground` under the node's name: an ink glyph (`InkIcons` plain = grass tufts, hills,
  forest = pine, marsh = reeds), the ground's name only as tooltip, no label. Shown for every node, road stops included. The
  panel is now one row taller, so the buildings scroll slightly sooner.
- Campaign help: one line about the ground picture.
- Dev: `render_battle_shot.gd --preset=field --ground=<g>` builds the ground's terrain on the field preset.
- Tests: `test_battle_size` (every node has a known ground, the grounds' weights name real terrain kinds, plain < 12 % and forest
  > 18 % over five seeds, forest/hills/marsh grounds hold most of their own kind, seeded), `test_handover` (field battle on a plain
  and on a forest node, two battles on one node differ), `test_campaign_siege` (a sally on the city node's ground), `test_map_siege`
  (the glyph for each node, name in the tooltip, no label). 532 tests, selfcheck exit 0.
- `tests/auto_resolve_check.gd` fights field matchups on a ground chosen by seed (seeds 1, 2, 3 take hills, forest, marsh... in
  `GROUND` key order: `seed % 4`), sieges unchanged. Stale `build/auto_fought_*.json` must be re-fought (10 parallel shards,
  about 2 min); the first report after the change used old fights and read SIEGE .152, which was an artefact.
  AUTO 21/24 loss_err 0.116 (before 21/24 .118), AUTO_HOLDOUT 28/32 .130 (28/32 .132), AUTO_SIEGE 20/24 .115 (20/24 .115). No retune.

Look (1280x800 on a virtual display): `build/shots/b8_field_plain.png` (1001 units, max zoom-out, distance 140): about 43 scattered
features, wide bare ground between them, both lines (blue left, red right) in open grass. `build/shots/b8_field_forest.png`:
148 features, pine discs everywhere with dark marsh pools and yellow hills in between; lines still fit but have to thread the
woods. `build/shots/b8_c_map.png` / `b8_c_path.png`: the ground glyph (grass tufts at Harrowgate, two humps at the hills stop)
sits in a row under the name. The long streaky shadows across the ground at this distance are the existing light, not new.

Open: no marsh on the drawn map; the glyph is 24 px, small but readable. A field battle near the arena's deploy zones can still
start inside a wood (only side 0's start is kept clear, as before).

## Task 9: phase A leftovers, the 8 m wall, fewer and bigger field features

What changed:
- **Gate cells**: `BattleSim.order_units`: a HOLD ordered by the defender into a standing gate's rect is moved to
  `nav.nearest_free(gate_inside(GATE_HOLD_OFF))` (3 m inside the town; 0 m left one or two men shoved back into the gate cells
  by their neighbours). Test `test_siege.gd::test_nobody_holds_in_the_gate_cells` (400 archers, three points in the gate, ends
  with none in the gate rect, seen failing with the fix off: 13 to 41 archers in the gate cells).
- **Battle bed fade**: `BattleAudio.LOOP_FADE` 0.4 s; `tick` moves the volume toward the target at (full - silent) / 0.4 dB per
  second (130 dB/s). One 0.1 s tick after `running = false` leaves -39 dB (was -60 at once). The bed also fades in at the start.
  `test_battle_scene` waits 5 ticks for the floor.
- **Arena test**: `test_handover::test_field_arena_is_twice_a_sieges` (600 swarm, arena grows): field arena = 2 x `arena_for(n)`.
- **Wall 8 m** (`CityLayouts.WALL_T` 4 -> 8, owner): wall centre lines are unchanged, so each face moves 2 m; `TOWER_SIZE` 6 -> 10 (a 6 m
  block would not reach past an 8 m wall; 10 juts 2 m, odd centres keep it on the 2 m grid; the tower's centre stays where it was).
  Things the thickness broke and that now follow it:
  - the gate unit's `radius` was 3 m, so melee at the outer face could not reach it (a 15:1 assault with no ladders did nothing to
    the gate: 600 attackers died, gate hp 30000 -> 24000): now `CityLayouts.WALL_T / 2`;
  - `gate_inside`/`gate_outside` took the gate's shorter side as its depth (6 m, wrong once the wall is 8): the wall always runs
    north-south, so the depth is `gate_rect.size.x` (the horizontal-wall branch was dead code and is gone); `CityView` likewise
    (gate yaw and thickness from x, towers stretched sideways by block/6);
  - `GameData.WALL_RANKS` 2: wall places are laid in 2 lines across the thickness (at +-2 m), 1.2 m apart along it (a town wall
    now has about 250 places, was 125). Test `test_wall_top_holds_two_ranks`.
  - the kit: `tools/blender/city.py` wall, gate, gate_open, gate_broken rebuilt 8 m thick (thin merlon rows, walkway between,
    8 m deep gatehouse; was 2 m stretched 4x, which drew huge merlon blocks); `KIT_THICKNESS` 8.
- **Field terrain** (items A, B): `BattleSetup.ground_terrain(rng, arena, ground, clear)` replaces the weights/share mode of
  `random_terrain` (which is back to the original cycle-of-kinds and draws the same numbers: sieges, presets, siege_balance unchanged).
  A ground (`CampaignData.GROUND`) now has `clumps` (large features; the first is the ground's own kind, the rest drawn by weight),
  `main_share` (their share of the cover), `copses` + `copse_reach` (smaller features of the same kind beside each large one), and
  `GROUND_MAX_FEATURES` 30. Nothing touches either deploy strip (`BattleSetup.field_zone`, shared with `BattleSim.deploy_zone`;
  `start_zones()`), so the strips are open lanes; `Presets` field keeps both strips clear too (field hash changed on purpose:
  613130864 -> 3875844776). Measured (seeds 1 to 3):

  | units | plain | forest | hills / marsh |
  |---|---|---|---|
  | 100 | 10-12 features, cover .081-.084, largest r 16 | 17-18, .19-.22, r 27-30 | 18-23, .18-.19, r 24-27 |
  | 1000 | 9-11, .081-.082, r 26-29 | 19-22, .21-.25, r 44-52 | 15-18, .20, r 39-51 |
  | 2000 | 9-11, .081-.083, r 37-41 | 16-19, .25, r 62-81 | 16-17, .20, r 56-72 |

  (was 148 discs of r 6.5 to 12 for a 1000-unit forest, 43 for plain.) Tests in `test_battle_size`: at most 30 features, cover within
  0.7 to 1.15 of the share at 100/1000/2000 units, a forest ground has a wood of r >= 20, every feature has a neighbour of its kind
  (at most 2 loners), both deploy zones clear (ground, campaign nodes, the field preset).
- **Shadow streaks** (item C): not reproduced in the committed Task 8 code (`4f44b75`, three identical renders of
  `--preset=field --ground=forest --distance=140`, 148 features, no streaks) nor at Task 7's field preset; Task 8 did not touch `view/`,
  so they were not new. `build/shots/b8_field_forest.png` was taken at 23:40, before the commit at 23:47, so it came from an uncommitted
  state I cannot rebuild. What I did find at max zoom-out (`--yaw=90 --battle-size=2.0`): long horizontal stripes along the far arena
  edge. They stay with shadows switched off, so they are not shadows: the outer ground plane (y -0.05) z-fights the arena ground in the
  depth buffer (24 bits, near 0.05: 0.1 m resolution at 300 m). `OUTER_DROP` 0.5 m removes them (`b9_forest_yaw90_fix.png` against
  `b9_forest_yaw90.png`). Light angle, shadow distance and bias left as they are (shadow distance 60 changed no pixel).

Measured, before (HEAD 4f44b75) and after (siege_balance town, 5 seeds; scripted battles seed 1):

| | before | after |
|---|---|---|
| walls_hold (1.5:1, target defender >= 3/5) | 5/5, gate broke 3/5 at 91.7 s, ended 93.2 s | 5/5, gate never broke, ended 95.2 s |
| gate_time (target gate_break_s 30 to 120) | 91.7 s | **missed: no break in 5 seeds** (WALL_RANKS 1 does the same: ended 97.0 s, no break) |
| no_walls (target >= 2 fewer than walls_hold) | 0/5 | 0/5 |
| assault (2.5:1, target <= 1/5, lost_whole 0) | 0/5, gate 24.1 s, ended 45.4 s | 0/5, gate 29.5 s, ended 51.0 s |
| skirmish / last_stand / mirror | 68.5 s, 39.3 s, 14.0 s | the same |
| field | winner 0, 17.5 s, step_avg 5.37 | winner 0, 17.5 s, step_avg 5.38 (new terrain) |
| siege | winner 0, 19.1 s, step_avg 4.24 | winner 0, 20.2 s, step_avg 4.55 |
| defence | winner 0, 52.4 s, step_avg 2.86 | winner 0, 38.2 s, step_avg 3.17 |

`gate_time` was already marginal (the gate broke just before the attackers died); with an 8 m wall the 1.5:1 attackers die slightly
earlier at the gate (a deeper approach under the two jutting 10 m towers). Not tuned, balance is for the owner's playtest; the
knob is the level-1 gate hp (`CampaignData.BUILDINGS.wall.gate_hp[1]`).

Look (1280x800, virtual display): `build/shots/b9_siege_wall.png` (town siege, both armies, 8 m wall with two 10 m towers jutting out
and the gate between, defenders on the wall-top as two rows); `b9_wall_close.png` (tower and wall close up: two ranks of archers
standing behind the merlons on a 5 m walkway); `b9_field_forest.png` (1000 units, max zoom-out: about 20 features, big woods
with open ground between, both armies' strips bare); `b9_field_plain.png` (11 features, wide open ground); `c9_city.png` (the city
screen's wall band is twice as wide).

## Task 11: own control groups

Ctrl+1..9 saves the selection as group N, 1..9 selects group N (owner 2026-11-16, Total War convention).

- **Keys and clashes.** `Controls.SELECT` is now nine actions (`select_1..9`, keys 1..9; the D-pad still takes 1..4) and
  `Controls.GROUP_SET` nine more (`group_set_1..9`, the same keys with Ctrl, keyboard only). Nothing else used 5..9 or Ctrl+digit
  (checked in `game/`, `ui/`, `view/`, and a test walks every action for a digit key). The one real clash is inside Godot: an action
  without a modifier also matches the key with Ctrl held, so `Battle._unhandled_input` tests `group_set_N` first (`elif` select),
  and Ctrl+1 does not also select infantry. Test `test_ctrl_number_does_not_also_select_the_class_group`.
- **Model.** `Battle.group_slots` maps slot to a class-group name (slots 1..4 at start: Infantry, Ranged, Cavalry, All, the
  order the keys always had, so nothing is lost and "All" still follows units that join later) or to the saved unit ids.
  Ctrl+N overwrites; Ctrl+N with nothing selected empties the slot; an unsaved slot does nothing; dead ids drop out when read, so a
  group whose units all died selects nothing. A second press of the same key within 400 ms (`Battle.DOUBLE_PRESS_MS`) centres the
  camera on the group (clamped to the arena by `CameraRig.focus`). Works in deployment and is ignored while paused. The sim is untouched.
- **HUD.** A small iron plate bottom right with one chip per filled slot, `5 - 3` (slot, living units), gold for the slot the
  selection last came from, hidden while paused. No key text (`tests/test_no_key_hints.gd` passes); the keys are in help page 1.
- **Deviation.** The plan said slots 1..4 start as all, infantry, ranged, cavalry; the existing keys (and tests) are 1 Infantry,
  2 Ranged, 3 Cavalry, 4 All, so that order is kept.
- **Gamepad.** Deferred to phase 11 (line in `docs/decisions.md`).
- **Look.** `build/shots/b11_groups.png` (`--preset=skirmish --shot=build/shots/b11`, the `_groups.png` step: groups 1..4 at
  start, 5 = three ranged, 7 = ten; slot 5 gold, the other chips dim), `b11_deploy.png` (chips already shown in deployment),
  `b11_help.png` (page 1 with the new lines, still fits above the buttons).
- **Test side effect.** `tests/test_no_key_hints.gd` flagged a siege-panel count label "6" once `select_6` existed (a label equal to a
  key name). A bare digit is a count, so the equals check now skips integer key names; bracketed or colon digits are still flagged.
- **Verified.** `tools/selfcheck.sh` exit 0, `TESTS passed=552 failed=0` (66 in test_battle_scene, 11 of them new); `BATTLE` and `CAMPAIGN`
  lines unchanged from before (the sim is untouched).


## Task 12: hold Space to see ranges

Hold Space (deployment and battle) and the ground shows reach circles (owner 2026-11-16).

- **Binding.** Space was the war cry (`ability`). It is now `show_range` (key only); the war cry moved to **G** (pad A unchanged), a free
  letter with no Total War / Bannerlord meaning of its own. Updated: `game/controls.gd`, help page 1, `docs/design.md` controls table,
  the old `test_ability_key`. Gamepad line in `docs/decisions.md`.
- **What is drawn.** `Battle.range_rings()` (game layer, reads the sim) returns `{pos, r, kind, unit}`: `own` = one ring per ranged band of
  the selection (all own units when nothing is selected) at the longest reach of its members, `foe` = the same for every other side
  (darker side colour), `aura` = the war cry radius round a living Captain (gold). Towers are structure units with `ranged` and a
  `reach`, so they fall out of the same loop (own for the defender, foe for the besieger, regardless of the selection). Ranged = the
  unit's own `ranged` flag (`reach >= RANGED_REACH`), radius = `reach * mods.range` (hill and wall-top lengthen it); no unit keys in code.
  The hero is melee in spirit (6.5 reach) and is skipped by class. Wall troops are in no band: grouped by 20 m cell.
- **Draw.** `BattleView.show_rings` builds ONE ArrayMesh (indexed triangles, vertex colours, unshaded alpha) for all rings, lifted 0.15 m
  over the land height (hill-following; wall-tops are ignored on purpose, rings stay on the ground). Rebuilt on press, release, pause,
  end, and on the 0.2 s slow tick while held; hidden (node freed) otherwise.
- **Input.** Handled in `Battle._input` and marked handled, because the deployment panel's focused Start button would otherwise take
  Space (ui_accept) and start the battle. Paused or over: not handled, the panels keep Space. Window focus loss clears the hold.
- **Cost** (headless, 2.2x size, 30 s in, `/tmp` script, mean of 50): field 2080 units 3 rings: range_rings 0.66 ms + mesh 0.70 ms;
  siege 1676 units 9 rings: 0.57 ms + 1.0 ms. About 1.4 ms per rebuild, 5 per second, so under 0.4 ms per frame on average; the
  mesh cost is roughly linear in ring circumference (a 45 m tower ring is about 140 segments).
- **Look.** `build/shots/b12field_ranges.png`, `b12siege_ranges.png`, `b12siege_ranges_towers.png`, `b12defence_ranges.png`,
  `b12defence_ranges_towers.png` (`--preset=X --shot=build/shots/b12X`, the new `_ranges` step; towers shot only in a siege). Field: the gold war
  cry circle and a pale blue circle for the 120 archers, the enemy shooters' dark red circle far off. Siege: dark red tower circles
  overlap across the wall; defence: the towers' circles in pale blue. Help page 1 with the two new lines still fits above the buttons.
- **Deviations.** The plan names `range`; the data keys are `reach` (and `mods.range` for terrain). No selection filter for the foe's
  rings or towers.
- **Gamepad.** Deferred to phase 11.

### Whole-branch review fixes

- **Campaign end after a round (important).** `Campaign.advance` now runs `_check_over()` right after `_new_round()` and returns its result, so a city that falls in the round change (starved out, garrison 0 with no defending army) ends the campaign or marks the faction dead before anyone gets a turn or an autosave. Tests in `test_campaign_siege.gd`.
- **Siege rejoin.** `_approach_city` returns `{ }` for an army already in `siege.armies`; it was appended twice (men, ladders, attrition and the assault's units doubled).
- **Besiege from where you stand.** `MapScreen._move_selected` accepts the army's own node when the city there is not its faction's and not already besieged by it (`_can_take_here`), so the winner of a field battle on a city node can besiege it without leaving.
- **Help text.** Campaign help SIEGES: empty city taken on arrival, no men and no army falls next round, unwalled city attacked at once, marching away loses the ladders. Battle siege help: the computer's infantry climbs only once the gate is down, your own units when you send them.
- **Steered Captain on a ladder.** A person's Captain (`steered` in `BattleSim._think`, Mode.HERO) is never pulled up a ladder at its foot; a computer side's hero still climbs. Test in `test_ladders.gd`.

## Close (Task 10)

Whole-branch review (Sonnet, high effort; Opus was at its weekly limit): no critical finding; one important (campaign end
not checked after a round's start) and four minor ones, all fixed in b47d703 (see above).
Selfcheck on `phase-b` before the merge: 570 tests, exit 0. Scripted battles and campaign, `main` before Phase B
(Phase A) against `phase-b`:

| | main (Phase A) | phase-b |
|---|---|---|
| skirmish | winner 0, 68.5 s | winner 0, 68.5 s |
| last_stand | winner 1, 39.3 s, peak 328 | same |
| mirror | winner 1, 14.0 s | same |
| field | winner 0, 17.5 s, step_avg 5.01 | winner 0, 17.5 s, step_avg 5.62 (both starts clear: different field) |
| siege | winner 0, 19.1 s, step_avg 3.97 | winner 0, 20.2 s, step_avg 4.54 (8 m wall, straight wall) |
| defence | winner 0, 51.2 s, step_avg 2.84 | winner 0, 38.2 s, step_avg 3.19 |
| campaign seed 1 | Humans win at turn 42, 5 battles | no winner at turn 81, 9 battles (sieges last turns; the bot keeps one army) |

Left for the owner's playtest: siege_balance `gate_time` missed since the 8 m wall (1.5:1 attackers no longer break the
gate before they lose); ladders help the computer only after the gate falls (question in `docs/owner/user_task.md` task 18);
enemy range rings are faint on dark ground; the campaign help page is full to the screen edge.
