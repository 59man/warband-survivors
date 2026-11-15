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
