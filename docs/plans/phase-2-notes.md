# Phase 2 notes: what each task changed against the plan

## Task 2 (406455e)
- As planned: `WALL_TOP`, `WALL_SPACING`, `POSTS`, `DEFAULT_POSTS`, `WALL_GROUPS`, `SimUnit.on_wall`,
  `BattleSim.wall_spots`, `sides[i].posts`. Different: `WALL_HEIGHT` is 5.3, the walkway of the kit's 6 m wall (6.0 put
  the archers on top of the merlons). The `WALL_TOP` help line is not in the help yet (Task 1 owns `ui/battle_hud.gd`;
  the main session adds it after the merge).
- Wall units have band -1 (like the hero) and `group_ids` leaves them out, so `order_units`, `give_order`, `halt_units`,
  `order_of`, `anchor_of`, selections and Formations pass them by; `group_count` still counts them. Posts are taken
  once, in `_init` (`_take_posts`), after the gate spawns: gate/keep posts are plain HOLD orders (units walk there
  from `defend_at`). Task 6's `set_posts` can reuse `_take_posts`, but must undo earlier wall places first.
- Melee search: a second layer of the target grid without wall units (`_thead`/`_tnext` doubled, `_layer`), built only
  once someone stands on a wall. Skipping wall units inside `_scan` instead made the siege think 40 % dearer (the
  nearest cell was often wall-only, so the search lost its bound). Field results unchanged (field hash test).
- New rule beyond the spec: a charging (FREE) melee attacker with no target while the gate stands batters the gate (with
  only wall defenders left it would otherwise stand still). After the break, the phase-1 `SideAI._attack` holds
  infantry at the keep; attacking cavalry with no reachable target still stands still (Task 5's plans and time limit).
- `BattleView.ground_height_at` returns `WALL_HEIGHT` inside wall rects; `CityView` gets the land-only `_land_height_at`
  (else the wall pieces would float). Tasks 3-6: the phase-1 `SideAI._defend` still holds ground ranged at
  `gate_inside(16)`; tower blocks (Task 4) sit on the wall line, so wall spots inside a tower rect must be dropped there.
- Perf (2000-unit siege, 240 steps, profile): 11.8 -> 12.5 ms per step (defence at 2.0: 10.1 -> 10.5);
  `test_step_cost_siege_2000` 11.4 -> 12.4 ms. Scripted (selfcheck): siege step_avg 4.09 -> 3.85 ms (9.2 -> 9.9 s),
  defence 4.80 -> 4.35 ms (14.7 -> 15.5 s); both still end, attacker winning.

## Task 1 (290b595, merged)
- `BattleHud.help_pages()` returns 3 pages (Controls, Orders and troops, Terrain and sieges); `help_text()` is the
  pages joined. Siege rules go on page 3 through `_siege_help()`; the wall-top line was added there after Task 2.
- `help_next` = Tab / RB, `help_prev` = Shift+Tab / LB, read only while paused (Battle checks `shift_pressed`,
  because non-exact action matching makes plain Tab match `help_prev` too). Do not reuse them for another paused action.
- A page fits when its panel's `get_combined_minimum_size()` is within 1280x800 (the test's check). `--shot` also
  writes `_help2.png` and `_help3.png`: look at page 3 when the siege rules grow.

## Task 3 (fe1f685)
- As planned: `UNITS.gate.cav_in = 0.3` (copied into `SimUnit.mods` beside `ranged_in`, applied in `Combat.hit_multiplier`
  for cavalry attackers), `gate_hit {attacker}` event after every hit on the gate, `BattleAudio.pick` returns at most
  one `gate_hit` (always heard, after `gate_break`); `gate_hit.ogg` plays for it. Help line in `_siege_help()` names the
  cavalry share from data.
- Changed an existing test: `test_defenders_hold_the_gate` threshold 15 -> 18 m. With cavalry at 0.3x the gate no longer
  breaks within 5 s, so the defenders stay at their post (gate_inside(16), measured 15.6 m) instead of drifting in
  after a break (13.9 m).
- Siege now: gate holds longer; scripted siege still ends, attackers win (10.0 s, step_avg 4.11 ms).

## Task 4 (3dfcf8c)
- As planned: `UNITS.tower`, `CityLayouts.TOWN.towers`, `BUILDINGS.towers` (`count`, `requires`; `can_build` is generic over `requires`), `AUTO_TOWER_WEIGHT`, `add_city(..., tower_count := 0)` + `BattleSetup.towers`, `tower.glb`, presets `siege`/`defence` with 2 towers (the siege preset now has 15 blocks). Additions: `UNITS.tower.top = 10.0` (data for the shot height, read by `BattleView.shot_height(unit)`), `BattleSetup.TOWER_SIZE`, and `ui/city_screen.gd` `_add_place` puts the Towers place at the first tower place (else it sat on the plan's middle).
- Sim: `BattleSim.towers` (the same units are in `units`). `step()` calls `_update_tower` after the unit loop: `_nearest` from the tower's centre, re-aimed every `THINK_EVERY` steps, `_hit` at `reach + target.radius`. Towers are in no grid, so no unit can target them (tested over 600 steps); they are structures, so counts and results skip them. Tower damage uses the normal `Combat` rules (ranged vs the target's terrain mods).
- `_wall_spots` drops spots inside a tower block (Task 2's note). A tower on the west wall takes the 6 m of wall nearest the gate on each side, so fewer wall places there; they are filled nearest the gate first as before.
- Campaign: `Campaign.battle_setup` passes `BUILDINGS.towers.count[buildings.towers]`; the START cities have no `towers` key (read with `.get(..., 0)`), so no save-version change was needed for this task. Task 7 owns `SAVE_VERSION`.
- Scripted (selfcheck, 301 tests): siege 10.3 s (was 10.0), step_avg 3.97 ms; defence 19.1 s, step_avg 4.10 ms; both still end with the attackers winning. The tower's tracer height is covered by a test (`shot_height`) and the model by the `defence` shot at 5 s and 8 s (`build/shots/towers.png`, `towers2.png`); no tracer was caught in the stills.

## Task 6 (fb2350a, merged)
- `BattleSim.set_posts(side, posts)` first takes every wall unit down (back to its ground position, `_wall[id] = 0`,
  back into its class band), then runs `_take_posts` again; false after the first step, in a field battle, or for a
  side that is not the defender. `SimSide.posts` holds the posts as given; `BattleSim.post_of(side, group)` reads
  them with the defaults.
- `Battle.deploying` is set in `start()` and ended by `_deploy_done()`; while true the sim does not step and orders
  are ignored (pause and camera work). Anything that runs a battle without a person at the panel (`--measure`,
  `--shot`) must call `_deploy_done()`. `--shot` writes `<prefix>_deploy.png` first.
- Tree tests: containers are not laid out until a frame passes; `tests/test_deploy.gd` has a `_layout()` helper for
  focus and rect checks — reuse it.
- Open: the left stick moves the camera and the panel focus at once (D-pad is clean); the HUD shows "Ranged 80 -
  Mixed" for a group standing on the walls (wall units are outside `group_ids`); a later task could say "On the walls".

## Task 7 (3f42def, merged)
- As planned: every city has `gate_hp`; `GATE_REPAIR` 500 per turn in `_new_round` (before the build countdown, so a
  finished wall build then sets the new maximum); `SAVE_VERSION` 2; a gate with hp <= 0 starts dead in `BattleSim._init`
  (cells open, no event); `BattleResult.gate_hp` (-1 = no gate, ignored by `apply_result`).
- Beyond the plan: `setup.gate.max_hp` (optional) so the HUD shows `Gate 1200/3000`; `Campaign._base_setup` sets it.
  `BUILDINGS.wall.gate_hp` are floats.
- City screen: the gate line is in `CityScreen.row_text("wall")`, only while below the maximum. Open: the city plan
  still draws a broken gate as whole.

## Task 5 (9b8fd31)
- As planned: `gate_outside`, `SIEGE_TIME_LIMIT` 900 (`over()` true at the limit, `winner()` the defender when two sides
  are still in play), attacker and defender plans, `GATE_PLUG`, `CAV_WAIT`; added `RANGE_FRACTION` 0.8. `GATE_RANGED` is
  gone (overflow archers on the ground follow their post like every ground group). The defender plan reads
  `post_of`, so a person's deploy-panel posts bind the computer too; a "walls" post for a melee group is the gate post.
- Beyond the plan: the defenders also fall back to the keep's yard when `keep_hold > 0` (attackers alone in it).
  With only the spec's "inner outnumber ground" rule the scripted `defence` flipped to the attackers winning at 38 s: the
  plug held the gate while the swarm walked past it and held the yard 10 s. With it: defenders win at 105 s. No hysteresis
  (`ponytail:` in `SideAI._defend`).
- The cut-off rule in `_think` now never sends a ranged attacker to the gate. Changed `test_attackers_go_for_the_gate`
  (40 -> 55 m: the cavalry waits 40 m out). Plug units fight what is within `HOLD_ENGAGE` of their slot, so they stand
  up to 8 m outside `inner` in the gap; the test allows that.
- HUD siege line: `Time left m:ss` (`BattleHud.clock_text`); one help line names the limit. Scripted: siege 10.3 -> 12.0 s,
  defence 19.1 -> 105.0 s (defenders now win), both far under 900 s. The time-limit test uses one archer against one spearman
  in the keep's yard behind a closed gate (nobody can reach anybody).
- Open: at 20 s a siege preset is already over; the attacking archers arrive about when the gate breaks (about 6.7 s),
  so the "archers in a line" is barely visible in the `siege` preset; look at it with a stronger gate (Task 9).

## Task 8 (6e9e86f, merged)
- `CityLayouts.VILLAGE` (inner 48x40, keep 12x12, 2 tower places) and `CITY` (inner 120x92, keep 20x20, 6 tower
  places); START node 1 is a village, node 2 (the Dead's home) a city. Even metres except the 6 m gate (edges +-3).
- `add_city` keeps the east wall at least `CITY_EAST_MARGIN` (20 m) inside the arena: centre at
  `max(60, east wall + 20)` from the east edge. `Presets.make(name, seed, size, city := "town", towers := 2)`.
- City screen: the plan is drawn at `CityScreen.plan_scale(layout)` (at most 10 px/m, about 6.2 for the city); the
  Towers button sits above the gate button.
- A 300-unit garrison already spills out of the village walls (the town above about 400); nobody ends in blocked ground.
- Dev shots: `render_battle_shot.gd --preset=siege --size=village|town|city --towers=N --watch --focus=... --distance=...`;
  focus village (160,70), town (200,80), city west (180,100), city east (260,100) (camera max 70 m).

## Task 9 (99c3d11)
- Different: the defender is about 105 Humans, not 300, so the 2.5 x assault (1861 Dead) stays within
  `MAX_BATTLE_UNITS`. The no_walls target is now "defender wins at least 2 fewer than walls_hold"; the plan's <= 1/5
  needs troop stats (5/15 over 15 seeds). Results: walls_hold 5/5, gate break median 55 s, no_walls 2/5, assault
  0/5 with 5 gate breaks; about 140 s for the whole run.
- Numbers: gate hp x10 (30000 / 60000, `UNITS.gate.hp` 30000), `GATE_REPAIR` 5000, `AUTO_GATE_WEIGHT` 0.2, towers 20
  damage every 0.55 s. Rule fix: a battle's gate hp is the city's times the battle size, and `apply_result` maps it back
  (`Campaign._base_setup`, `Presets.make`). Gate tests read data, not literals.
- Later tasks: unit dictionaries written as `{ swarm = 300 }` have StringName keys, and `BattleSim._expand` sorts them
  by address. So the placement order, and every result, can shift with unrelated code edits. `siege_balance.gd` uses
  String keys; the presets and tests do not (a sim fix would sort the keys as Strings).
- Open: the scripted campaign's 0.25 siege now runs to the 900 s limit (the attacking cavalry waits at `CAV_WAIT` for
  a gate the dead swarm never broke). It was 41 s before. It ends with the defender as winner.

## Fixes after Task 9 (main session)
- `BattleSim._expand` sorted unit keys with `Array.sort()`; StringName keys (`{ spearman = 1 }`) sort by address, so the
  placement order (which types stand in front) could change with unrelated code changes. Now sorted as text. Every
  seed's result changes once: the scripted campaign went from a win on turn 42 to a loss on turn 10 (seeds 1-3, one
  fought battle, the Dead take every city); `defence` 79.6 -> 42.7 s. Balance is the owner's call; `docs/task.md` lists it.
- Attacking cavalry with no infantry left now charges (and batters the gate) instead of waiting `CAV_WAIT` out for
  the whole time limit (a 900 s siege seen in the scripted campaign).
- `siege_balance.gd` lines unchanged by both fixes (it already used String keys).
