# Phase 2: Sieges — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or
> superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Defending and assaulting a city feels different from a field battle: archers on the walls, towers that
shoot, a gate that has to be battered, a garrison placed before the fight, two simple plans for the computer, damage
that stays on the city, and a layout per city size.

**Architecture:** Everything builds on the phase 1 siege (Task 8: `BattleSetup.add_city`, blocks, `sim.gate` as a
structure unit, the keep clock, `SideAI._defend/_attack`; Task 9: `CityView` and the Blender city kit). A wall-top is
a *place* with its own modifiers, like a hill: units posted there stand on the wall rect, never move, and only ranged
attacks reach them. Towers are structure units (like the gate) that shoot and cannot be hit. Posts (walls, gate,
keep) are a per-group setting of the defending side in `BattleSetup`, chosen by the person on a deploy panel or by
`DEFAULT_POSTS` for the computer. The campaign keeps the gate's current hit points on the city.

**Tech Stack:** Godot 4.7.2, GDScript, no addons. Blender 5.2.3 (`tools/blender/city.py`). Tests: `tests/run.gd`,
`T.ok/T.eq/T.near`, `tools/selfcheck.sh`.

**Spec:** `docs/plan.md` "Phase 2. Sieges"; `docs/design.md` 7.1 (fixed layout), 7.2 (keep, walls, gate, towers),
10.3 (siege rules, enemy behaviour, the kit), 13 (wall-tops use the terrain system). Phase 1 as built:
`docs/plans/phase-1-notes.md` (Tasks 7, 8, 9, 13, 14, 17).

## Global Constraints

- All of phase 1's Global Constraints hold (`docs/plans/phase-1-thin-slice.md`): flat 2D sim in metres,
  deterministic, no "player"/"enemy" kinds, every number in `data/`, data-driven loops over `GameData.GROUPS`,
  `CampaignData.BUILDINGS`, `CityLayouts.BY_SIZE`; gamepad binding for every action; text >= 18 px inside
  1280x800; help text and terrain `desc` change in the same task as the rule; never a window on the desktop
  (`xvfb-run -a -s "-screen 0 1280x800x24"` or `--headless`); `--import` after a new `class_name`.
- Attacker and defender are roles of a siege, never kinds of side: the computer plays either; the person can be
  either; two human sides must work (a deploy panel only for a human defender, one at a time).
- Ladders, rams, breaches, siege engines, fire and wall fighting are **later** (design 10.3). Nobody climbs a wall
  in this phase: units on a wall stay there, and only ranged attacks reach them.
- Branch `phase-2`, created from `phase-1` (phase 1 merges into `main` after the owner's playtest). Every task ends
  with `tools/selfcheck.sh` exit 0, one commit, and a short section in `docs/plans/phase-2-notes.md` (what differs
  from this plan, what later tasks must know).
- Balance is judged by the owner. The scripted measurements in Task 9 only show that walls matter at all.

## Review Focus

1. **More archers than wall places** (a big garrison in a village). Expected: the wall fills nearest the gate first,
   the rest stand at the gate post; nobody inside blocked ground. Test in Task 2.
2. **Only wall defenders left alive** (all ground defenders dead, the gate whole or broken). Expected: the battle
   still ends: attackers batter the gate, walk to the keep and take it. Test in Task 2.
3. **An attacker with only ranged troops left, out of reach of the wall** (nobody can reach anybody). Expected: the
   siege time limit ends it with the defender as winner; never a battle that runs forever. Test in Task 5.
4. **A gate at 0 hp or part-damaged from an earlier battle, or a just-captured city.** Expected: the battle starts
   with the gate open or at that strength; repair never goes above the wall level's maximum; a wall upgrade resets
   it; a save from before this phase gives the older-version message. Tests in Task 7.
5. **The deploy panel with a gamepad only, a side without ranged troops, and a computer defender.** Expected: every
   button reachable with the D-pad; "Walls" not offered to a group that is not ranged; no panel when the defender
   is the computer. Test in Task 6.

## File Structure

| Path | Change |
|---|---|
| `data/game_data.gd` | + `WALL_TOP`, `WALL_HEIGHT`, `WALL_SPACING`, `POSTS`, `DEFAULT_POSTS`, `WALL_GROUPS`, `UNITS.tower`, gate `cav_in`, `SIEGE_TIME_LIMIT` |
| `data/campaign_data.gd` | + `BUILDINGS.towers`, `GATE_REPAIR`, `AUTO_TOWER_WEIGHT`, `SAVE_VERSION` + 1, START city sizes and `gate_hp` |
| `data/city_layouts.gd` | + `towers` per layout; + `VILLAGE`, `CITY` |
| `sim/battle_setup.gd` | `add_city(..., towers)`, `towers`, sides' `posts` |
| `sim/battle_sim.gd` | wall spots and posts, rooted wall units, melee-cannot-reach rule, towers, gate at 0 hp, `gate_hit`, `gate_outside`, time limit, `set_posts` |
| `sim/sim_unit.gd`, `sim/combat.gd`, `sim/battle_result.gd` | `on_wall`; `cav_in`; `gate_hp` |
| `sim/side_ai.gd` | attacker and defender siege plans |
| `campaign/campaign.gd`, `campaign/auto_resolve.gd` | towers and gate hp into the setup, gate damage back, repair |
| `view/battle_view.gd`, `view/city_view.gd`, `view/battle_audio.gd`, `tools/blender/city.py` | wall-top height, `tower` piece, tower shots, `gate_hit` sound |
| `ui/battle_hud.gd` | help pages, deploy panel, siege clock |
| `ui/city_screen.gd` | gate state line |
| `game/battle.gd`, `game/presets.gd` | deploy phase; presets with towers |
| `tests/siege_balance.gd` | the Task 9 measurement, `SIEGE` lines |

## Task order and routing

| Task | Depends on | Tier |
|---|---|---|
| 1. Help panel pages | – | tier-standard |
| 2. Wall-tops and posts | phase 1 merged into `phase-2` (Task 9 city kit in) | tier-deep |
| 3. Gate battering and its sound | 2 | tier-standard |
| 4. Towers | 2 | tier-careful |
| 5. The computer's siege plans and the time limit | 3, 4 | tier-careful |
| 6. Garrison placement before the fight | 2, 1 | tier-careful |
| 7. Damage that stays on the city | 3 | tier-careful |
| 8. A layout per city size | 4 | tier-careful |
| 9. Siege balance: measure and tune | 5, 6, 7, 8 | tier-deep |
| 10. Phase close (main session, OWNER STEP) | all | main session |

`sim/battle_sim.gd` changes in Tasks 2, 3, 4 and 5: run them one after another. Task 1 can run beside Task 2;
Tasks 6 and 7 beside Tasks 4 and 5 in their own worktrees (they touch `game/`, `ui/`, `campaign/`).

---

### Task 1: Help panel pages

The help panel was full at 1280x800 after phase 1 (notes, Task 8); this phase adds siege rules to it.

**Files:** Modify `ui/battle_hud.gd`, `game/controls.gd`. Test: `tests/test_help_pages.gd`.

**Interfaces:**
- `static func help_pages() -> Array[String]` replaces `help_text()` (keep `help_text()` as
  `"\n".join(help_pages())` if other code or tests call it). Pages: 1 "Controls", 2 "Orders and troops",
  3 "Terrain and sieges". Each page fits the panel at 1280x800 with the 18 px font.
- `func show_help_page(i: int) -> void`, `func help_page() -> int`. Next / previous page: Q / E is taken by the
  camera, so use Tab / Shift+Tab and gamepad LB / RB (`Controls` actions `help_next`, `help_prev`; check
  `game/controls.gd` for clashes while paused and pick free ones if these are taken). The page title line shows
  `Page 1 / 3   LB / RB or Tab: more`.

- [ ] **Step 1:** Write tests: three pages; every page's label fits inside the 1280x800 viewport (rect check as in
  `tests/test_map_screen.gd`); `help_next` on the last page wraps to the first; every terrain `desc` from
  `GameData.TERRAIN` appears on the terrain page.
- [ ] **Step 2:** Run. Expected: failures. **Step 3:** Implement. **Step 4:** Tests and selfcheck; screenshot the
  pause panel on each page under `xvfb-run` and look at them.
- [ ] **Step 5:** Commit: `feat: help panel in pages`.

---

### Task 2: Wall-tops and posts

**Files:** Modify `data/game_data.gd`, `sim/battle_setup.gd`, `sim/battle_sim.gd`, `sim/sim_unit.gd`,
`view/battle_view.gd`, `ui/battle_hud.gd` (help). Test: `tests/test_wall_tops.gd`.

**Interfaces:**
- `GameData.WALL_TOP := { name = "Wall-top", range = 1.3, ranged_in = 0.5, desc = "ranged +30 % range, half damage
  from arrows; nobody can climb up (ladders come later), troops posted here stay on the wall" }` — a place, kept out
  of `TERRAIN` because `random_terrain` cycles through `TERRAIN`'s keys. `GameData.WALL_HEIGHT := 6.0` (metres, the
  kit's wall), `WALL_SPACING := 1.2` (metres between wall places).
- `GameData.POSTS := ["walls", "gate", "keep"]`, `DEFAULT_POSTS := { rng = "walls", inf = "gate", cav = "keep" }`,
  `WALL_GROUPS := ["rng"]` (the groups that may take the walls post).
- `BattleSetup.sides[i].posts: Dictionary` (group -> post), optional; missing groups use `DEFAULT_POSTS`. Only the
  siege defender's posts are read.
- `SimUnit.on_wall := false`.
- `BattleSim.wall_spots: PackedVector2Array` — wall places along the middle line of every `piece == "wall"` block,
  `WALL_SPACING` apart, sorted by distance to the gate's centre (keep's position without a gate). Empty without walls.
- Placement of the defender at spawn: groups posted `walls` (and in `WALL_GROUPS`) fill `wall_spots` in order,
  `on_wall = true`; the rest of such a group, and any group whose post is `walls` but not in `WALL_GROUPS` or with
  no walls, take the `gate` post. `gate` post: a HOLD band at `gate_inside(SideAI.GATE_INFANTRY)`; `keep` post:
  a HOLD band at `keep.pos`. (Without a gate, `gate_inside` already falls back to the keep.)
- Rules: an `on_wall` unit gets `WALL_TOP` as its mods (not `terrain_at`), never moves (no slot walk, no push, no
  blocked-ground slide), is skipped by `order_units`/`give_order`/`halt_units`, and is never chosen as the target of
  a melee unit (`_nearest` for a non-ranged seeker skips it). It still counts as alive for `over()`/`winner()` and
  appears in the result like any troop.
- `BattleView.ground_height_at(p)` returns `GameData.WALL_HEIGHT` inside a wall block's rect, so the renderer draws
  wall units on top (check that `UnitRenderer` places units with `ground_height_at`; if not, route it through it).

- [ ] **Step 1: Write the failing tests** (`tests/test_wall_tops.gd`, build setups with `BattleSetup` +
  `add_city(CityLayouts.TOWN, 1, 1, 3000.0)` as `tests/test_siege.gd` does):

```gdscript
func test_ranged_take_the_walls():        # 100 archers defending: all on_wall, each inside a wall rect, pairwise >= 1.0 m apart
func test_wall_fills_nearest_gate_first(): # 10 archers: every one within 20 m of the gate centre
func test_overflow_goes_to_the_gate():    # 400 archers: on_wall count == sim.wall_spots.size(); none of the rest in blocked ground
func test_melee_never_on_the_wall():      # posts {inf = "walls"}: no inf unit on_wall
func test_no_wall_no_wall_post():         # wall level 0: wall_spots empty, nobody on_wall
func test_wall_units_never_move():        # 300 steps with attackers about: every on_wall pos unchanged
func test_orders_skip_wall_units():       # give_order(defender, "rng", CHARGE): on_wall units stay; ground archers move
func test_melee_cannot_target_wall_units(): # 200 attacking spearmen, defenders only wall archers: no attacker's target is ever an on_wall unit over 600 steps
func test_wall_top_mods():                # wall archer reach == UNITS.archer.reach * 1.3; an arrow hit on it does half damage
func test_only_wall_defenders_left_battle_ends(): # same as above: over() within 180 s of sim time, winner() == attacker (keep taken)
func test_wall_units_drawn_on_top():      # BattleView.ground_height_at(a wall spot) == WALL_HEIGHT; off the wall unchanged
```

- [ ] **Step 2:** Run. Expected: failures.
- [ ] **Step 3:** Implement. Keep the hot loops cheap: one packed byte array `_wall` by unit id, checked in
  `_nearest` and the movement code, instead of reading the `SimUnit`.
- [ ] **Step 4:** Tests (`failed=0`), selfcheck (the `defence` and `siege` battles still end). Render
  `render_battle_shot.gd -- --preset=defence --seconds=5` and look: archers standing along the wall-tops, at wall
  height. Help text (terrain page) gains the `WALL_TOP` desc.
- [ ] **Step 5:** Commit: `feat: archers on the walls`.

---

### Task 3: Gate battering and its sound

**Files:** Modify `data/game_data.gd`, `sim/combat.gd`, `sim/battle_sim.gd`, `view/battle_audio.gd`.
Test: `tests/test_gate.gd`.

**Interfaces:**
- `GameData.UNITS.gate.cav_in := 0.3` — cavalry do this share of their damage to the gate, applied where the gate's
  `ranged_in` is applied today.
- The sim emits `{kind = "gate_hit", attacker = id}` on every hit on the gate, beside the normal `hit` event.
- `BattleAudio.pick` returns at most one `gate_hit` per call, always picked (like `gate_break`); `gate_hit.ogg`
  (already in `assets/sounds/`) plays for it.

- [ ] **Step 1:** Tests: a rider's hit on the gate does `0.3 x` its normal damage; a spearman's full; an arrow's
  `ranged_in` share (unchanged); every hit on the gate adds one `gate_hit` event; `pick` on 20 `gate_hit` events
  returns exactly one.
- [ ] **Step 2:** Run (failures). **Step 3:** Implement. **Step 4:** Tests and selfcheck.
- [ ] **Step 5:** Commit: `feat: gate battering by infantry, and its sound`.

---

### Task 4: Towers

**Files:** Modify `data/game_data.gd`, `data/campaign_data.gd`, `data/city_layouts.gd`, `sim/battle_setup.gd`,
`sim/battle_sim.gd`, `campaign/campaign.gd`, `campaign/auto_resolve.gd`, `game/presets.gd`, `tools/blender/city.py`,
`view/city_view.gd`, `view/battle_view.gd`, `ui/battle_hud.gd` (help), `tests/test_city_screen.gd` (row count from
`BUILDINGS.size()`). Create `assets/models/city/tower.glb`. Test: `tests/test_towers.gd`.

**Interfaces:**
- `CityLayouts.TOWN.towers := [Vector2(-39, -9), Vector2(-39, 9), Vector2(39, -31), Vector2(39, 31)]` — tower
  centres on the wall line, nearest the gate first. Each tower is a 6 x 6 m block, `piece = "tower"`.
- `CampaignData.BUILDINGS.towers := { name = "Towers", count = [0, 2, 4], requires = { wall = 1 },
  levels = [{ cost = 250, turns = 3 }, { cost = 400, turns = 3 }] }`. `Campaign.can_build` refuses with
  `Needs Wall and gate level 1` while `requires` is not met (generic over `requires`, not a towers branch).
  `CampaignData.AUTO_TOWER_WEIGHT := 400.0` (strength per tower in a calculated siege).
- `BattleSetup.add_city(layout, defender_side, wall_level, gate_hp, towers := 0)`: with `wall_level >= 1`, the first
  `mini(towers, layout.towers.size())` places get a block and an entry in `BattleSetup.towers: Array[Vector2]`.
  `Campaign.battle_setup` passes `CampaignData.BUILDINGS.towers.count[level]`; presets `siege` and `defence` pass 2.
- `GameData.UNITS.tower`: a structure like the gate (`structure = true`, `cls = "structure"`, no faction, no cost)
  with `ranged = true`, `reach = 45.0`, `dmg = 12.0`, `attack_time = 1.5`, `radius = 3.0`. The sim spawns one per
  `setup.towers` entry on the defender's side. A tower thinks and shoots (nearest enemy within reach of its centre)
  but is in no grid, so nobody targets it; it never moves; it is in no count, group or result.
- `AutoResolve.side_strength` adds `setup.towers.size() x AUTO_TOWER_WEIGHT` for the defender.
- `city.py` writes `tower` (6 x 6 m, 10 m high, crenellated top); `CityView` places it from its block; a tower's shot
  tracer starts at the tower top (10 m), not at ground height.

- [ ] **Step 1:** Tests: `add_city(TOWN, 1, 1, 3000, 2)` gives two tower blocks and two tower units; wall level 0 gives
  none; `towers = 9` is capped at 4; a tower shoots an attacker 40 m away and not one 50 m away (step until the first
  `hit` with the tower as attacker, or 90 steps); no attacker ever targets a tower; the result has no `tower` key;
  `can_build(towers)` in a city with wall 0 returns `Needs Wall and gate level 1`; `AutoResolve.side_strength` of the
  defender grows by 800 with two towers; `assets/models/city/tower.glb` loads; `CityView.piece_count("tower") == 2`.
- [ ] **Step 2:** Run (failures). **Step 3:** Build the piece, implement. **Step 4:** Tests and selfcheck. Render
  the `defence` preset at 5 s and look: two towers flanking the gate, readable from above.
- [ ] **Step 5:** Commit: `feat: towers that shoot, built in the city`.

---

### Task 5: The computer's siege plans and the time limit

**Files:** Modify `sim/side_ai.gd`, `sim/battle_sim.gd`, `data/game_data.gd`, `ui/battle_hud.gd` (siege line and
help). Test: `tests/test_siege_ai.gd`.

**Interfaces:**
- `BattleSim.gate_outside(d: float) -> Vector2` — mirror of `gate_inside`, `d` metres outside the gate.
- `GameData.SIEGE_TIME_LIMIT := 900.0` (seconds). In a siege `over()` is true at `time >= SIEGE_TIME_LIMIT` and
  `winner()` is the defender then. The HUD's siege line shows the time left as `m:ss`. Help text: one line.
- Attacker plan (`SideAI._attack`), while the gate stands: `inf` CHARGE (cut off, it batters the gate as today);
  `rng` HOLD at `gate_outside(0.8 x` the group's shortest `reach`) — it shoots defenders on the walls from there;
  `cav` HOLD at `gate_outside(SideAI.CAV_WAIT)` with `CAV_WAIT := 40.0`. Once the gate is broken or there is none:
  `inf` and `cav` HOLD the keep's yard (walking through the gap), `rng` CHARGE. With no `inf` and no `cav` left, `rng`
  CHARGE. Ranged attackers are never retargeted onto the gate by the cut-off rule.
- Defender plan (`SideAI._defend`): wall units are left alone (they take no orders). Ground groups follow their post
  (Task 2): the `gate` post HOLDs at `gate_inside(GATE_INFANTRY)` while the gate stands and at
  `gate_inside(GATE_PLUG)` (`GATE_PLUG := 3.0`) once it is broken; once attackers inside the walls (`inner`)
  outnumber the defender's ground units, every ground group HOLDs the keep's yard. The `keep` post always HOLDs the
  keep's yard. Defenders no longer charge out when the gate breaks. Without walls (`sim.gate == null` and no wall
  spots) the old behaviour stays: everyone charges.

- [ ] **Step 1:** Tests: attacking archers end up within `reach` of at least one wall spot and outside the walls;
  attacking riders stay at least 30 m outside the gate while it stands and are inside the walls 60 s after it
  breaks (break it by setting its hp to 0 through a hit); no defender ground unit leaves `inner` in 600 steps of an
  assault; after the break the gate post's anchor is `gate_inside(3)`; an attacker of only archers out of reach and
  defenders on the walls: `over()` at `SIEGE_TIME_LIMIT`, `winner() == defender`; a town without walls: defenders
  charge (old behaviour).
- [ ] **Step 2:** Run (failures). **Step 3:** Implement. **Step 4:** Tests and selfcheck; the `siege` and `defence`
  BATTLE lines still end well under the time limit. Render `--preset=siege --seconds=20` and look: archers in a line
  outside the wall, infantry at the gate, riders waiting behind.
- [ ] **Step 5:** Commit: `feat: siege plans for the computer and a siege time limit`.

---

### Task 6: Garrison placement before the fight

**Files:** Modify `game/battle.gd`, `ui/battle_hud.gd`, `sim/battle_sim.gd`, `game/controls.gd` if a new action is
needed. Test: `tests/test_deploy.gd` (needs the tree).

**Interfaces:**
- `BattleSim.set_posts(side: int, posts: Dictionary) -> bool` — re-places that side's units by Task 2's rules;
  only before the first step (`time == 0.0`), returns false after.
- `Battle.deploying: bool` — true when a siege's defender side is `"human"`; the sim does not step while it is true
  (the camera works). The first human defender is the one deploying; with two human sides only the defender deploys.
- `BattleHud.show_deploy(rows: Array[Dictionary])` / `hide_deploy()`, signal `deploy_changed(group: String,
  post: String)`, signal `deploy_done`. One row per group in `GameData.GROUPS` that the side has units of: group
  name (from data), count, then one `Button` per post in `GameData.POSTS` (`Walls`, `Gate`, `Keep`; the current one
  pressed); `Walls` is left out for groups not in `WALL_GROUPS` and when the city has no walls. A last button
  `Start the battle`. Buttons only, so the D-pad and A work through Godot's focus; the first row's current post has
  focus. Title: `Place your garrison`.
- Presets: the `defence` quick battle shows the panel.

- [ ] **Step 1:** Tests: `defence` preset with side 0 human: `deploying`, and `sim.time` stays 0 over 30 frames;
  pressing `Gate` on the ranged row leaves no unit `on_wall`; the infantry row has no `Walls` button; `Start the
  battle` ends deploying and the sim steps; `siege` preset (human attacker): no panel; both sides `"ai"`: no panel;
  `ui_down` from the first row's focus reaches the start button; every Label and Button >= 18 px and inside
  1280x800.
- [ ] **Step 2:** Run (failures). **Step 3:** Implement. **Step 4:** Tests and selfcheck. Screenshot the panel with
  `--shot` on the `defence` preset under `xvfb-run` and look at it.
- [ ] **Step 5:** Commit: `feat: place the garrison before a siege`.

---

### Task 7: Damage that stays on the city

**Files:** Modify `data/campaign_data.gd`, `sim/battle_result.gd`, `sim/battle_sim.gd`, `campaign/campaign.gd`,
`campaign/campaign_state.gd`, `campaign/auto_resolve.gd`, `ui/city_screen.gd`. Test: `tests/test_city_damage.gd`.

**Interfaces:**
- Every city dict gains `gate_hp: float` (current hit points). `CampaignState.create` sets it to
  `BUILDINGS.wall.gate_hp[wall]`; a finished wall build sets it to the new level's maximum.
  `CampaignData.GATE_REPAIR := 500.0` per turn, in `_new_round`, never above the maximum. `SAVE_VERSION` + 1.
- `BattleResult.gate_hp := -1.0` (-1 = the battle had no gate); `BattleSim.result()` sets it (0 when broken).
  `AutoResolve.resolve` sets it to the setup's gate hp when the defender wins, 0 when it loses.
- `Campaign.battle_setup` passes `city.gate_hp`; `BattleSetup.add_city` keeps a gate with `hp <= 0` in `gate`, and
  the sim starts such a gate dead: its cells open, no `gate_break` event, `CityView` shows the broken gate.
- `Campaign.apply_result` sets `city.gate_hp = r.gate_hp` for a siege (both outcomes) when `r.gate_hp >= 0`.
- City screen, wall row: `Gate 1200 / 3000, repairs 500 per turn` while below the maximum.

- [ ] **Step 1:** Tests: a new campaign's cities have the maximum gate hp for their wall level; a siege result with
  `gate_hp = 1200` leaves the defender's city at 1200; one `advance()` round later 1700; repair stops at 3000; a
  taken city keeps the 0 and its next battle setup has a dead gate with open cells; a finished wall level 2 sets
  6000; auto-resolve won by the defender keeps the gate hp, lost sets 0; a save written with the old version loads
  as the older-version error; the city screen's wall row shows the line.
- [ ] **Step 2:** Run (failures). **Step 3:** Implement. **Step 4:** Tests and selfcheck (the scripted campaign
  still prints its line).
- [ ] **Step 5:** Commit: `feat: gate damage stays on the city and is repaired`.

---

### Task 8: A layout per city size

**Files:** Modify `data/city_layouts.gd`, `data/campaign_data.gd` (START sizes), `ui/city_screen.gd` if the plan
does not fit. Test: `tests/test_city_layouts.gd`.

**Interfaces:**
- `CityLayouts.VILLAGE` (about 50 x 40 m inside the walls, a 10 x 10 m keep, 2 tower places, barracks, market,
  2 houses) and `CityLayouts.CITY` (about 120 x 90 m, a 20 x 20 m keep, 6 tower places, barracks, market,
  8 houses), with the same keys as `TOWN`; `BY_SIZE = { "village": VILLAGE, "town": TOWN, "city": CITY }`.
  The gate faces west in all three; `defend_at` / `attack_at` / `min_arena` sized to fit.
- `CampaignData.START`: city at node 1 (unowned) becomes `"village"`, node 2 (the Dead's home) `"city"`.

- [ ] **Step 1:** Tests, for every layout in `BY_SIZE`, built with `add_city(layout, 1, 1, 3000, 9)`:
  a `NavGrid` path from `attack_at` to the keep's zone exists only with the gate's cells open (the walls close the
  ring); every building and the keep's rect lie inside `inner`; the keep's zone is free of blocks; every tower
  centre lies on a wall rect's line; 1000 defenders and 1000 attackers spawned: nobody in blocked ground; a battle
  with every side `"ai"` ends within the time limit; the city screen draws the plan inside its panel (no rect
  outside 1280x800).
- [ ] **Step 2:** Run (failures). **Step 3:** Write the layouts. **Step 4:** Tests and selfcheck; render a siege of
  each size (add `--size=` to `render_battle_shot.gd` or a preset argument) and look at all three.
- [ ] **Step 5:** Commit: `feat: village and city layouts`.

---

### Task 9: Siege balance: measure and tune

**Files:** Create `tests/siege_balance.gd`. Modify only numbers in `data/game_data.gd` / `data/campaign_data.gd`.
Record in `docs/decisions.md` "Siege balance (phase 2)".

**Interfaces:**
- `godot --headless --path . -s tests/siege_balance.gd -- [--seeds=5]` runs the cases below at battle size 1 with
  every side `"ai"` and prints one line per case:
  `SIEGE case=<name> wins=<defender wins>/<seeds> gate_break_s=<median or -> time_s=<median>`.
- Cases (the Humans defend a town with their phase 1 troop mix; the Dead attack with theirs; "strength" is
  `AutoResolve.strength` of the troops alone):
  - `walls_hold`: wall level 2, 4 towers, attacker 1.5 x the defender's strength. Target: defender wins >= 3 / 5.
  - `no_walls`: the same armies, wall level 0. Target: defender wins <= 1 / 5.
  - `assault`: wall level 1, 2 towers, attacker 2.5 x. Target: attacker wins >= 4 / 5, each win with a gate break.
  - `gate_time`: the `walls_hold` armies: the gate breaks after 30 to 120 s (median).

- [ ] **Step 1:** Write the script; run it; record the first numbers.
- [ ] **Step 2:** Tune only data (gate hp per wall level, `WALL_TOP`, tower stats, `cav_in`, `CAV_WAIT` /
  `GATE_PLUG` if moved to data) until all four targets hold; run selfcheck after each change.
- [ ] **Step 3:** Record the before and after numbers and every changed value in `docs/decisions.md`.
- [ ] **Step 4:** Commit: `balance: sieges where walls matter`.

---

### Task 10: Phase close (main session)

- [ ] **Step 1: OWNER STEP (exit test).** The owner defends his city against a larger army and wins because of the
  walls, and takes an enemy city by breaking its gate. He reports what felt wrong.
- [ ] **Step 2:** Fix what is broken (each fix with a test); taste goes to `tasks/todo.md`.
- [ ] **Step 3:** Update `CLAUDE.md` (files, the siege rules' places), `docs/design.md` 10.3 and 16,
  `docs/plan.md` status, `tasks/todo.md`.
- [ ] **Step 4:** `tools/selfcheck.sh` exit 0; commit `chore: phase 2 complete`; merge `phase-2` into `main` after
  the owner's playtest (with `phase-1`, if that has not been merged yet).

## Not in this phase

Ladders, rams, siege towers and other engines; breaches in walls; wall fighting and stairs; fire; defensive works
(stakes, ditches); building places per city size (phase 4, city depth); the computer building walls and towers in
the campaign (phase 4); a look per faction for cities (phase 10).
