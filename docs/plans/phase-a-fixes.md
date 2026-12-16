# Phase A: fixes — implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or
> superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** the owner's playtest list of 2026-11-15, fixed: sieges behave (defenders inside, thicker walls, gate opens
for its own side, no shooting through walls), set-up before every battle, map and town screens cleaned up, a harder
campaign, ambient battle sound and a real arrow sound.

**Architecture:** sim rules change in `sim/` (deterministic, no drawing) with numbers in `data/`; `game/battle.gd` and
`ui/battle_hud.gd` turn mouse input into the new deployment calls; campaign difficulty is `campaign/` rules plus
`data/campaign_data.gd` numbers, measured by headless scripts; building pictures are rendered by a Blender script.

**Tech Stack:** Godot 4.7 GDScript (read `docs/engine-reference/godot/` before new engine API), Blender 4 (headless,
Freestyle), ElevenLabs sound effects (owner allowed all free credits).

**Spec:** `docs/superpowers/specs/2026-11-16-gameplay-phases-design.md` (Phase A, goals 1-12).

## Global Constraints

- Layers: `game/` drives `campaign/`, `sim/`, `view/`; `view/` and `ui/` never write the sim; balance numbers only in
  `data/`. No "player"/"enemy" kinds: a side or faction is person- or computer-controlled.
- New controls are mouse and keyboard only. Each one gets a line under "Gamepad deferred to phase 11" in
  `docs/decisions.md`. Existing pad bindings keep working.
- No key or pad hints next to buttons or in hint lines (owner 2026-11-15); controls are described in help pages only.
- Text readable at 1280x800 (18 px or more). Iron-and-parchment look (`ui/ui_theme.gd`, `ui/ink.gd`).
- Help text (`BattleHud.help_pages()`) and terrain `desc` change in the same commit as their rule.
- 2000 units stay the cap; `tools/selfcheck.sh` exit 0 at the end of every task; anything visible gets a screenshot
  that the main session looks at.
- Work on branch `phase-a` in worktree `.claude/worktrees/phase-a` (each task agent in its own worktree branched from
  it, merged back by the main session). Never touch the main checkout: the owner plays there.
- Commits end with the session's attribution lines.

## Review Focus

1. A garrison far bigger than the town (1000+ in a village) at deployment: everyone stands inside the walls or on
   them, never outside, never in a blocked cell. Pinned in Task 1 and Task 5.
2. A deployment line dragged partly outside the zone, or across a wall: the units are clamped into the zone's free
   ground. Pinned in Task 5.
3. Defenders standing in the open gate while attackers arrive: no attacker gets inside the walls while the gate is
   alive. Pinned in Task 2.
4. Ranged units whose only enemies are behind a wall they cannot shoot over: the battle still ends (win or the siege
   time limit), no unit freezes forever with a target it may not hit. Pinned in Task 3.
5. The map side panel with 20 armies in a 1280x800 window: End turn stays on screen, nothing overlaps. Pinned in
   Task 7.

## Task order and routing

| Task | Depends on | Tier |
|---|---|---|
| 1. Defenders start inside the walls; walls 4 m thick | – | tier-careful |
| 2. The gate lets its own side through | 1 | tier-deep |
| 3. No shooting through walls; arcing fire stat | 2 | tier-careful |
| 4. Hit flash without the shader instance limit | – | tier-standard |
| 5. Deployment in the sim: zones, lines, wall-tops and towers | 3 | tier-deep |
| 6. Deployment before every battle, right-drag lines in battle | 5, 8 | tier-careful |
| 7. Map side panel fixed size, army list scrolls | 8 | tier-standard |
| 8. Key hints removed, campaign help page, faction names | – | tier-standard |
| 9. Building pictures rendered in Blender | – | tier-careful |
| 10. Town building list with icons | 8, 9 | tier-careful |
| 11. Auto-resolve measured against fought battles | – | tier-careful |
| 12. A more active computer faction; difficulty measured | 11 | tier-careful |
| 13. Ambient battle bed and a new arrow sound | – | main session (credits) |
| 15. Field battle arena twice as big (owner note 2026-11-16) | 6 | tier-careful |
| 16. Ghoul without the floating cleaver (owner note 2026-11-16) | – | tier-standard |
| 14. Close: whole-branch review, selfcheck, perf, owner task | all | main session |

Streams that can run side by side in their own worktrees: sim (1, 2, 3, 5, then 6), UI (8, then 7, 9, 10), campaign
(11, 12), and 4 and 13 alone. Tasks 1, 2, 3 and 5 all edit `sim/battle_sim.gd`: strictly one after another.

Progress notes per task (what changed against this plan, measured numbers): `docs/plans/phase-a-notes.md`.

---

### Task 1: Defenders start inside the walls; walls 4 m thick

The owner, attacking a city, saw the defending soldiers outside the walls (`docs/owner/user_task_finished.md` task 1).
Not yet explained. Suspect: `BattleSim._place` lays a side out in ranks of `Formations.rank_width(n)` around
`setup.sides[i].at` with no regard for `inner`, so a big garrison spills past the walls (`data/city_layouts.gd`
`inner` of a village is 48 x 40 m). Use superpowers:systematic-debugging: prove the cause before fixing it.

**Files:** `sim/battle_sim.gd` (`_place` or the siege start), `data/city_layouts.gd`, maybe `view/city_view.gd` (wall
pieces scaled to the new thickness), `tests/test_siege.gd` (create if no siege test file exists; check `tests/` first).

**Interfaces:** Produces `CityLayouts.WALL_T := 4.0` (metres), used by every wall, gate and tower-side rect of all
three layouts; `inner` shrinks to stay inside the walls.

- [ ] **Step 1: Failing test** `test_siege_defenders_start_inside`: for every size in `CityLayouts.BY_SIZE` and a
  garrison of 50, 400 and 1200 units (mixed inf/rng/cav, through `Presets` or `BattleSetup.add_city` the way the
  campaign builds a siege), after `BattleSim.new(setup)` and again after 300 steps with no attackers alive (remove
  them or give the attacker zero units): every living defender unit that is not on a wall has
  `inner.has_point(u.pos)` and `not nav.is_blocked(u.pos)`.
- [ ] **Step 2: Run** `godot --headless --path . -s tests/run.gd` and see it fail; write down which sizes and counts
  fail and where the units stand (the root cause goes into `docs/plans/phase-a-notes.md`).
- [ ] **Step 3: Fix at the root.** If the cause is the start placement: a siege defender's ground units are laid out
  in ranks filling `inner` (from `defend_at` towards the keep, row after row, skipping blocked cells), not a free
  block at `at`. If units walk out later, fix the order or path that sends them.
- [ ] **Step 4: Walls 4 m.** `WALL_T = 4.0`; every wall rect, the gate rect and `inner` of the three layouts use it
  (the wall's outer face stays where it is, it grows inwards). Wall spots stay on the wall's middle line.
- [ ] **Step 5: Test** `test_walls_are_wall_t_thick`: the thin side of every `walls` rect and of `gate` equals
  `WALL_T` in all layouts. Run the test suite: all pass.
- [ ] **Step 6: Look.** `xvfb-run -a -s "-screen 0 1280x800x24" godot --path . -s tests/render_battle_shot.gd --
  --out=build/shots/a1_siege.png --preset=siege --size=town --watch --focus=200,80 --distance=70` and the town plan
  shot (`--campaign-shot`); the walls look thicker and joined, defenders inside.
- [ ] **Step 7:** `tools/selfcheck.sh` exit 0; commit `fix: siege defenders start inside the walls, 4 m walls`.

### Task 2: The gate lets its own side through

While the gate stands, it is open ground to the defender's units and a wall to everyone else (owner: "gate does not
open when I want to sally out"). After it breaks it is open to all, as today.

**Files:** `sim/battle_sim.gd`, `sim/nav_grid.gd` (only if a helper is needed), `view/city_view.gd` (gate drawn open
while a defender unit is within `GameData.GATE_OPEN_R` of its centre), `data/game_data.gd`, `ui/battle_hud.gd`
(help text), `tests/test_siege.gd`.

**Interfaces:**
- Produces `BattleSim.nav_for(side: int) -> NavGrid`: the grid that side moves and paths on. The defender's is a
  second `NavGrid` built from the same blocks without the gate rect, made only when a gate exists; after the gate
  breaks both sides use `nav`. Every movement and path call for a unit (`_update` blocked-cell slide, `_way`) goes
  through `nav_for(u.side)`.
- Produces `BattleSim.gate_open() -> bool`: true while the gate stands and a living defender unit is within
  `GameData.GATE_OPEN_R` (6.0 m) of the gate's centre. View only (the gate model swings open); no rule reads it.

- [ ] **Step 1: Failing tests.** `test_defenders_walk_out_of_the_gate`: siege setup, the defender's infantry ordered
  `Order.HOLD` at `gate_outside(30)`; after 600 steps at least 80 % of them stand outside `inner`.
  `test_attackers_never_pass_a_standing_gate`: siege preset all computer-played with a gate of 10^9 hp; for 1800
  steps no attacker unit is ever inside `inner` (wall-top units excluded) while the defenders fight in the open gate.
- [ ] **Step 2: Run and see both fail.**
- [ ] **Step 3: Implement `nav_for`** and route movement and paths through it. Memory: one more 2 m grid of the
  arena; note its build time and size in the notes.
- [ ] **Step 4: Tests pass; scripted battles still end** (`tools/selfcheck.sh`); the `BATTLE preset=siege` and
  `defence` lines may change: record old and new in the notes.
- [ ] **Step 5: Gate model opens** while `gate_open()`; screenshot of a sally (render shot with a hold order outside
  the gate, or a short test scene) looked at.
- [ ] **Step 6:** help text "Your own troops can pass your gate; the enemy must break it." Commit
  `feat: the gate lets its own side through`.

### Task 3: No shooting through walls; arcing fire stat

A ranged shot may cross wall ground only if the shooter or the target stands on a wall-top or tower, or the shooter
has `arc = true` in `GameData.UNITS` (shoots high over walls) and the target is within its reach. A shot over a wall
by arcing fire does `GameData.ARC_DMG` (0.6) of its damage. Towers always shoot. Melee is unchanged.

**Files:** `data/game_data.gd` (`arc` on archer, hunter and shooter, whichever carry bows: check each unit's
weapon in `tools/blender/units.py`; `ARC_DMG`), `sim/battle_sim.gd` (`_hit` path for ranged units, `_update`),
`sim/combat.gd` if the multiplier belongs there, `ui/battle_hud.gd` help text, `tests/test_siege.gd`.

**Interfaces:** Produces `BattleSim.can_shoot(u: SimUnit, t: SimUnit) -> bool` (line test on `nav_for(u.side)` with
`line_clear`, the wall/tower and `arc` exceptions above) and `BattleSim.over_wall(u: SimUnit, t: SimUnit) -> bool`
(the shot crosses wall ground; used for `ARC_DMG`).

- [ ] **Step 1: Failing tests.** `test_flat_shooter_cannot_hit_through_a_wall`: a unit with `arc = false` and reach
  30 m, 10 m outside a wall, target 10 m inside; 300 steps; the target's hp is unchanged.
  `test_arc_shooter_hits_over_a_wall_for_less`: same with `arc = true`: the target loses hp, each hit
  `ARC_DMG` x the open-ground hit (compare against the same shot with no wall).
  `test_wall_top_shooter_hits_outside`: a defender on a wall spot hits an attacker 15 m outside.
  `test_blocked_shooters_do_not_stall_a_siege`: siege preset, every attacker ranged with `arc = false`; the battle
  ends (winner or `_siege_time_up`) within the siege time limit.
- [ ] **Step 2: Run and see them fail.**
- [ ] **Step 3: Implement.** A ranged unit whose target fails `can_shoot` does not fire; at its next think it picks
  the nearest enemy it can shoot, or, with none, behaves as melee does when cut off (moves along its path). Cost:
  `can_shoot` runs only when a shot is ready; measure `step_avg` of `BATTLE preset=siege` before and after (notes).
- [ ] **Step 4: Tests pass; help text** "Archers shoot over walls for less damage; other shooters need a clear
  line." with the real unit names; selfcheck exit 0; commit `feat: walls block shots, archers arc over them`.

### Task 4: Hit flash without the shader instance limit

At about 2000 units in a siege Godot logs "Too many instances using shader instance variables" (limit 4096): the
`instance uniform float flash` in `view/team_colour.gdshader`. Replace it with one shared white overlay material:
a hit unit's node gets it as `material_overlay` for `FLASH_TIME`, then `null`. No fade: a fixed alpha of 0.5 for the
whole flash is fine.

**Files:** `view/team_colour.gdshader`, `view/unit_renderer.gd`, `tests/test_battle_view.gd`.

- [ ] **Step 1: Failing test** `test_flash_uses_overlay`: after a hit event the target's node has
  `material_overlay != null`, after `FLASH_TIME` it is `null`; the shader source has no `instance uniform`.
- [ ] **Step 2: Implement; tests pass.**
- [ ] **Step 3: Evidence:** a 2000-unit siege render shot (`--preset=siege --size=city` at battle size for 2000)
  prints no "Too many instances"; `tools/perf_game.sh`-style frame numbers not worse (headless measure in notes).
- [ ] **Step 4:** selfcheck exit 0; commit `fix: hit flash as a shared overlay, no instance limit`.

### Task 5: Deployment in the sim: zones, lines, wall-tops and towers

Every side may be placed before the first step. Placement is a line from `a` to `b`: the units stand in ranks along
it, as many per rank as fit the line's length at `SPACING`, facing away from the line towards the nearest enemy side.
A point (`a == b`) uses `Formations.rank_width`. A siege defender's line that starts on a wall or tower block puts
units of `GameData.WALL_GROUPS` on the wall spots and tower spots nearest the line, in order along it; the rest of
the selection goes to the ground just inside the wall behind that stretch.

**Files:** `sim/battle_sim.gd`, `sim/formations.gd` (band `width` and `facing` honoured), `data/game_data.gd`
(`DEPLOY_DEPTH := 60.0`, `TOWER_SPOTS := 6`), `tests/test_deploy.gd` (new).

**Interfaces:**
- `BattleSim.deploy_zone(side: int) -> Rect2`: field: the strip `DEPLOY_DEPTH` deep across the whole arena height,
  centred on that side's start `at`, cut to the arena. Siege attacker: the ground west of the wall line less 20 m;
  siege defender: `inner`.
- `BattleSim.deploy_line(side: int, ids: Array[int], a: Vector2, b: Vector2) -> bool`: false and nothing moves when
  `time > 0.0` or none of `ids` is the side's own living unit. Units teleport (pos, slot) and get a HOLD band with
  that facing and width. Points are clamped into the zone and onto free ground (`nav_for(side).nearest_free`).
- `BattleSim.order_units(side, ids, order, point := Vector2.ZERO, facing := Vector2.ZERO, width := 0)`: the two new
  optional arguments set the band's facing and units per rank (0 = as today). Used by Task 6 for right-drag in battle.
- Tower spots: `TOWER_SPOTS` places on each tower's block; units there count as on a wall (same rules, same bonuses).
- `set_posts` and the post panel go: the computer defender keeps today's default posts through `_take_posts`; a
  person's defender starts with those defaults too and moves them with `deploy_line`.

- [ ] **Step 1: Failing tests** in `tests/test_deploy.gd`: `test_line_sets_width_and_facing` (40 infantry, line 30 m
  long: first rank has 20 units within 0.5 m of the line, all `facing` within 5 degrees of the line's normal towards
  the enemy); `test_point_uses_rank_width`; `test_line_clamped_into_zone` (line half outside: every unit inside
  `deploy_zone` and on free ground); `test_defender_line_on_wall_fills_spots` (archers line along the west wall:
  all on wall spots of that wall, ordered along it; infantry in the same selection inside the wall behind it, never
  outside `inner`); `test_tower_spots` (a line on a tower: up to `TOWER_SPOTS` units there, `on_wall` true);
  `test_huge_garrison_deploys_inside` (1200 in a village: nobody outside `inner` or the walls);
  `test_no_deploy_after_start` (one step, then `deploy_line` returns false); `test_order_units_width_facing`.
- [ ] **Step 2: Run and see them fail.**
- [ ] **Step 3: Implement**, removing `set_posts`, `post_of` and their tests, and `GameData.POSTS` if nothing else
  reads it. Determinism: no new rng draws in `deploy_line` (results of scripted battles must not change unless the
  defender start changed in Task 1).
- [ ] **Step 4:** tests pass; selfcheck exit 0; commit `feat: deployment lines, wall-tops and towers in the sim`.

### Task 6: Deployment before every battle, right-drag lines in battle

Every battle with a person-controlled side starts paused in deployment (today only a person's siege defence does).
The view draws that side's `deploy_zone` on the ground (thin ink-red outline, light wash). Selection works as in
battle (click, shift-click, drag box, group keys). Right-click places the selection at the point; right-drag from
`a` to `b` places it along the line (a ghost line is drawn while dragging). A **Start** button on the HUD (bottom
centre, iron plate, no key hint) begins the battle. Computer sides are placed as today. During the battle a right-drag
gives a HOLD order along the line (`order_units` with facing and width); a plain right-click stays as today.

**Files:** `game/battle.gd`, `ui/battle_hud.gd` (the garrison post panel replaced by the Start button and a one-line
title "Deploy your army"), `view/battle_view.gd` (zone and drag line), `tests/test_battle_scene.gd`,
`docs/decisions.md` ("Gamepad deferred to phase 11": right-drag lines, deployment placement).

- [ ] **Step 1: Failing tests** in `tests/test_battle_scene.gd`: a field preset with a person side starts with
  `deploying == true` and `sim.time == 0.0` after 60 frames; a simulated right-drag (InputEventMouseButton press,
  motion, release through `_input`) in deployment calls `deploy_line` (selected units now stand along the dragged
  line); Start sets `deploying = false` and the sim steps; a right-drag during battle gives the band the dragged
  width; a battle with no person side never deploys.
- [ ] **Step 2: Implement; tests pass.**
- [ ] **Step 3: Help page** gets "Before the battle" (select, right-click or drag a line to place, Start) and the
  right-drag line order. Update the `--shot` dev aid so `_deploy.png` is taken for any deploying battle.
- [ ] **Step 4: Look:** `xvfb-run ... godot --path . -- --shot=build/shots/a6_field` with a field preset and with a
  siege as defender and as attacker; zone, ghost line and Start visible, readable at 1280x800.
- [ ] **Step 5:** selfcheck exit 0; commit `feat: deploy before every battle, right-drag battle lines`.

### Task 7: Map side panel fixed size, army list scrolls

Owner screenshots `docs/screenshots/owner/2026-11-15_map_panel_overflow.png` and `..._map_panel_resizes.png`:
the panel grows with its text, pushing End turn off the screen, and changes size when an army is selected; the
bottom hint line runs into it.

**Files:** `ui/map_screen.gd`, `tests/test_map_screen.gd` (create if missing; else the test file that covers the map).

- [ ] **Step 1: Failing test** `test_panel_never_changes_size`: campaign with 20 armies of the current faction,
  1280x800 viewport; the panel's global rect equals `PANEL_RECT` with nothing selected, with an army selected and
  with a city focused; End turn's rect lies inside the viewport; the body text node has a fixed size and the army
  list sits in a `ScrollContainer`; the bottom line's rect does not intersect the panel.
- [ ] **Step 2: Implement:** fixed `custom_minimum_size` and clip on the panel and its labels, army list in a
  `ScrollContainer` of fixed height, End turn pinned to the panel's bottom, the bottom line limited to `MAP_RECT`'s
  width (it shows messages only; hints are gone after Task 8).
- [ ] **Step 3: Look:** `--campaign-shot` with many armies at 1280x800 and at 1920x1080 window size.
- [ ] **Step 4:** selfcheck exit 0; commit `fix: map side panel keeps its size, army list scrolls`.

### Task 8: Key hints removed, campaign help page, faction names

**Files:** `ui/ui_theme.gd` (`hint()` stays only for help pages, or goes), `ui/map_screen.gd`, `ui/city_screen.gd`,
`ui/battle_hud.gd`, `game/main_menu.gd`, `game/campaign_scene.gd`, `game/quick_battle.gd`, new campaign help in
`ui/` (reuse the battle help page panel), `tests/test_ui_theme.gd` or a new `tests/test_no_key_hints.gd`.

- [ ] **Step 1: Failing test** `test_no_key_hints_on_screens`: open the main menu, quick battle menu, map screen,
  town screen and a battle HUD (not the help pages); walk every `Label`, `Button` and `RichTextLabel`; none of their
  texts contains any key or pad label that `Controls`/`UiTheme.hint` produces (build the forbidden list from
  `Controls` so it follows rebinding).
- [ ] **Step 2: Implement:** remove the hints and hint lines; a Help button (iron plate, "Help") on the map and town
  screens opens a campaign help page describing the map and town controls (from `Controls`, like the battle pages).
- [ ] **Step 3: Faction names:** the battle HUD status line shows `GameData.FACTIONS[key].name`, never the key; test.
- [ ] **Step 4: Look:** shots of the menu, map, town, battle HUD and both help pages.
- [ ] **Step 5:** selfcheck exit 0; commit `feat: key hints only in help pages, campaign help`.

### Task 9: Building pictures rendered in Blender

One picture per building and level so each reads at a glance: keep (levels 1-3: tower, tower with hall, castle),
barracks (1-2: long hall with a training yard and weapon racks; bigger hall with a banner), market (1-2: stalls with
awnings and a well; a covered hall and more stalls), wall (1-2: palisade-and-stone gate; stone wall with a gatehouse),
towers (1-2: one tower; two towers), and `<key>_0` for an empty plot (stakes and rope). Three-quarter view from above,
sepia Freestyle ink lines with a light wash, transparent background, so they sit on the parchment. Reuse the keep,
wall, gate and tower parts of `tools/blender/city.py`; new parts for barracks and market. Mood only, own designs.

**Files:** `tools/blender/buildings.py` (new), `assets/ui/buildings/<key>_<level>.png` (512 x 512),
`docs/decisions.md` (approach: Freestyle render, picked in the design), `CLAUDE.md` Commands (one line).

**Interfaces:** Produces files `res://assets/ui/buildings/<key>_<level>.png` for every key in
`CampaignData.BUILDINGS` and every level from 0 to its last; a test in Task 10 checks they all exist.

- [ ] **Step 1:** `blender -b -P tools/blender/buildings.py` writes all files (17 pictures); add `--only key` and
  `--samples N` like `units.py`.
- [ ] **Step 2: Look** at a contact sheet (`montage` or a small Godot shot) of all pictures; each building is
  recognisable without its name, levels clearly grow. The main session looks before Task 10 starts.
- [ ] **Step 3:** `godot --headless --path . --import`; commit `feat: building pictures rendered in ink`.

### Task 10: Town building list with icons

Owner: "the text UI is terrible, make it like other games, with symbols, easy to read" (reference mood: Total War:
Rome Remastered building browser). The town side panel's building list becomes rows of: picture (64 px, Task 9),
name, level pips (filled = built, outlined = to build), a coin symbol with the cost and an hourglass with the turns
of the next level, one short effect line from data. Under the list, the selected building: bigger picture, what the
next level gives, Build button. On the town plan each building's place shows its picture for its level instead of
the ink box.

**Files:** `ui/city_screen.gd`, `ui/ink.gd` (coin and hourglass symbols) or `tools/make_ui_textures.gd`,
`data/campaign_data.gd` (`effect` per level of each building: short strings, for example "Hire spearmen and
archers", "+40 gold a turn"), `tests/test_city_screen.gd` (or the file that covers the town screen).

- [ ] **Step 1: Failing tests:** every key and level in `CampaignData.BUILDINGS` has its picture file and an
  `effect` string; each building row has a `TextureRect` with that picture, the pips count equals the levels, the
  cost and turns labels show the next level's numbers, a fully built building shows no cost.
- [ ] **Step 2: Implement; tests pass.**
- [ ] **Step 3: Look:** `--campaign-shot` town screen at 1280x800: rows readable, nothing overflows; compare with
  `docs/screenshots/owner/2026-11-15_town_panel_text.png` in the notes.
- [ ] **Step 4:** selfcheck exit 0; commit `feat: town building list with pictures and symbols`.

### Task 11: Auto-resolve measured against fought battles

`AutoResolve.strength` sums count x hp x dmg / attack_time, linear in numbers, so one spearman rates about 29 swarm
units and the owner won a whole campaign by auto-resolve. Measure first, then change the rule.

**Files:** `tests/auto_resolve_check.gd` (new, headless measuring script, not part of the test run),
`campaign/auto_resolve.gd`, `data/campaign_data.gd` (`AUTO_*`), `tests/test_auto_resolve.gd` (or the existing test
file for it), `docs/decisions.md` ("Auto-resolve (phase A)").

- [ ] **Step 1: Measure:** the script builds 24 matchups the campaign produces (field and siege; both factions on
  each side; small 60-unit to big 600-unit armies; even and 1.5:1 and 3:1 by today's strength), fights each with the
  sim (all computer-played, 3 seeds) and auto-resolves each (same 3 seeds); prints per matchup the fought winner
  share and loss shares beside the calculated ones, and an `AUTO agree=N/24 loss_err=X` line.
- [ ] **Step 2: Change the rule** so the calculated result follows the fought one: start from Lanchester's square law
  (a side's strength = (sum of count x dps) x (sum of count x hp), winner's loss share
  `1 - sqrt(1 - weaker / stronger)`), keep the gate and tower terms, and tune `AUTO_*` weights in data.
  Target: `agree >= 20/24` and the winner's loss share within 0.15 of the fought average on average.
- [ ] **Step 3: Tests** for the new formula (equal armies about even; numbers count quadratically; walls add
  strength) replace the old ones; selfcheck exit 0.
- [ ] **Step 4:** numbers before and after in `docs/decisions.md`; commit `fix: auto-resolve follows fought battles`.

### Task 12: A more active computer faction; difficulty measured

Owner: the computer seemed to do nothing; he won with one manual battle and two auto-resolves without recruiting.
The computer gets no cheats: same rules and income. Today `CampaignAI` recruits, sends one sortie every
`AI.attack_every` (4) turns from turn 5 at the nearest city, and never builds.

**Files:** `campaign/campaign_ai.gd`, `data/campaign_data.gd` (`AI`), `tests/test_campaign_ai.gd`,
`tests/scripted_campaign.gd` (prints the new numbers), `docs/decisions.md` ("Campaign difficulty (phase A)").

- [ ] **Step 1: Failing tests:** the computer builds (barracks first, then market, then wall, when it has the gold
  after keeping one recruit batch); it attacks the city with the best odds it can reach, not just the nearest, and
  only at `AI.attack_odds` (1.3, by `AutoResolve.side_strength`) or better; with a hostile army within 2 road steps
  of one of its cities it keeps that city's garrison home; sorties start at `AI.first_attack_turn` 3, every
  `AI.attack_every` 2 turns.
- [ ] **Step 2: Implement; tests pass.**
- [ ] **Step 3: Measure** with `tests/scripted_campaign.gd` seeds 1-5 (the Humans' bot plays as before): print per
  seed the winner, turn, battles fought, cities that changed hands, each faction's recruited units. Before: Humans
  win every seed by turn 42 with 2 fought battles. Target: the computer faction takes at least one city in 3 of 5
  seeds and fights at least 6 battles per campaign; results in `docs/decisions.md`. Balance numbers only in data.
- [ ] **Step 4:** selfcheck exit 0 (its `CAMPAIGN` line may change; note old and new); commit
  `feat: the computer builds, picks its fights and defends`.

### Task 13: Ambient battle bed and a new arrow sound (main session)

- [ ] **Step 1:** `view/battle_audio.gd`: while the battle runs (not in deployment, not paused) the battle loop never
  drops below `LOOP_FLOOR_DB` (-26 dB); it still swells with the hit rate up to `LOOP_FULL_DB`. Test in
  `tests/test_battle_audio.gd`: with zero hits for 5 s, `loop_volume_db()` is `LOOP_FLOOR_DB`; in deployment it is
  silent.
- [ ] **Step 2:** if the current `battle_loop.ogg` is too clashy to sit quietly under everything, generate a distant
  battle bed (ElevenLabs `text_to_sound_effects`: distant army, shouting, metal, no music, loopable, 20 s) and
  loop-trim it with ffmpeg.
- [ ] **Step 3:** new `arrow.ogg`: an arrow's whoosh past, then a thud (ElevenLabs, several takes; pick the one that
  sounds like an arrow and not a laser), trimmed under 1 s, loudness matched to the clashes. `SOURCES.txt` updated.
- [ ] **Step 4:** selfcheck exit 0 (it checks `SOURCES.txt`); owner listens in the Task 14 owner task; commit
  `feat: ambient battle bed, new arrow sound`.

### Task 15: Field battle arena twice as big (owner note 2026-11-16)

Owner after playing `main`: "battlefield map needs to be at least 2x bigger for proper use of tactics and formations".
Ruling (controller): twice the side length (four times the area), field battles only. Sieges keep their arena
(Phase B rebuilds the siege map). One number in `data/`.

**Files:** `data/game_data.gd` (a `FIELD_ARENA_SCALE := 2.0` applied by `BattleSetup.arena_for` for field battles, or
an explicit field/siege argument; the implementer picks the smaller change that keeps sieges as they are),
`sim/battle_setup.gd`, `tests/test_battle_size.gd`, whatever places terrain (hills, forests, marsh) and deploy zones so
they scale with the arena instead of staying in one corner, `view/` only if the ground or camera limits are fixed
numbers.

- [ ] **Step 1: Failing tests:** a field battle's arena at 400 units is 320 x 200; a siege's arena is unchanged;
  deploy zones and terrain features lie inside the bigger arena and spread over it.
- [ ] **Step 2: Implement; tests pass.**
- [ ] **Step 3: Measure:** the six scripted battles before and after (`BATTLE ... step_avg ... peak_units` and battle
  length in seconds); the battle still ends (the computer marches further). Numbers in `docs/plans/phase-a-notes.md`.
- [ ] **Step 4: Look:** `xvfb-run -a -s "-screen 0 1280x800x24" godot --path . -- --shot=build/shots/a15_field` with a
  field preset: ground, terrain and camera cover the bigger field, the edge is not visible as a hole.
- [ ] **Step 5:** selfcheck exit 0; commit `feat: field battles on a twice as big arena`.

### Task 16: Ghoul without the floating cleaver (owner note 2026-11-16)

Owner: the Ghoul (`swarm`) holds a thing in the `rust` material that reads as nothing; it should fight with its fists
(claws) or hold a proper weapon such as a mace or an axe. Ruling (controller): give it a proper weapon with a haft,
a crude mace or the existing `hatchet` helper, held so the haft is in the fist; no floating plate.

**Files:** `tools/blender/units.py` (`ghoul`), then `blender -b -P tools/blender/units.py -- --only swarm`
(writes `assets/models/swarm.glb` and `swarm_ss.glb`).

- [ ] **Step 1:** change the model, rebuild `swarm`.
- [ ] **Step 2: Look:** `tools/view_model.sh swarm` or the unit-models screenshot
  (`tests/render_units_shot.gd`, with and without `--action`): weapon in the hand, haft visible, nothing floating.
- [ ] **Step 3:** selfcheck exit 0; commit `fix: ghoul holds a real weapon`.

### Task 14: Close (main session)

- [ ] Whole-branch review by a fresh reviewer (superpowers:requesting-code-review); fix what it finds.
- [ ] `tools/selfcheck.sh` exit 0 on the merged branch; `BATTLE`/`CAMPAIGN` lines old vs new in the notes.
- [ ] Frame rate check against "Look pass frame rate" in `docs/decisions.md` (headless gamescope or xvfb measure).
- [ ] Screenshots of every changed screen looked at.
- [ ] `CLAUDE.md`, `docs/plan.md` status table, `tasks/todo.md` (tick the fixed items) updated.
- [ ] Merge `phase-a` into `main` (`git merge --no-ff`), `godot --headless --path . --import` in the main checkout,
  check its output for ERROR.
- [ ] Owner task in `docs/owner/user_task.md`: play a campaign on `main` with `tools/play.sh` and say whether it is still
  too easy, whether set-up before battles works, how the town and map screens read, and how the arrow and the battle
  bed sound.
- [ ] Then write the Phase B plan (siege rework) from the design, while the owner plays.
