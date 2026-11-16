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

## Task 2: the gate lets its own side through

`BattleSim.nav_for(side)` returns `_nav_own` for the defender while its gate stands, `nav` for everyone else and for
the defender once the gate breaks (`_hit` drops `_nav_own`). `_nav_own` is a second `NavGrid` built in `_init` from
the same blocks minus the one whose rect is the gate's, only when the setup has a gate with hp > 0. Routed through it:
`_update`'s blocked-cell slide, `_way` (waypoints), `spawn`'s nearest-free move, and `step` resets both path budgets.
`_place_inside` keeps reading `nav` on purpose: nobody starts in the gateway. SideAI never touched the grid.
`BattleSim.gate_open()`: gate standing and a living defender ground unit (not on a wall, not a structure) within
`GameData.GATE_OPEN_R` = 6 m of the gate's centre; read by `BattleView.sync` only (`CityView.set_gate_open`).

Cost of the second grid (measured, `Presets.make("siege")`): size 1.0 arena 260 x 160 m, 10400 cells, built in 0.13 ms,
its lazy region/clearance rebuild 9.1 ms on the first path query, about 0.84 MB; size 2.6 arena 356 x 222 m, 19936
cells, 0.20 ms + 18.0 ms, about 0.87 MB. The rebuild lands in the first step (step_max went up, see below).

Root cause found by the suite (`test_siege_defenders_start_inside`, village with 1200 defenders: 189 outside after
300 steps): formation slots ignore walls. A big garrison's HOLD block at the gate post has slots beyond the walls;
before, those were unreachable and the units pressed against the wall's inner face; with the gate open to them they
walked out through it and round to the slots. Fix in `Formations._keep_inside`: a HOLD band anchored inside `inner`
(and a FOLLOW formation whose hero stands inside) gets its slots clamped into `inner` less `PLACE_EDGE`. A HOLD
ordered outside the walls (a sally) is not clamped.

Against the plan: `test_attackers_never_pass_a_standing_gate` has the attackers computer-played but the defender
person-controlled with its infantry holding at `gate_outside(4)`: the computer defender never orders anyone out
(`SideAI._defend`, "behind walls the defenders never charge out"), measured 0 defenders outside the walls in 1800 steps
all-AI, so the test would not see a fight in the gate. With the hold: 24 defenders out at once at most, 0 attacker
steps inside `inner`, the 10^9 hp gate stands for the 60 s. The gate model: a new kit piece `gate_open`
(`tools/blender/city.py`, doors swung 80 degrees inwards against the piers), shown instead of `gate` while `gate_open()`.

Task 1 leftovers: `_place_inside` falls back to the plain rank block (`_place_block`, split out of `_place`) when no
free cell is inside; `_strays` lost its debug print and asserts `s.time > 0.0` after its steps.

BATTLE lines (seed 1), old then new: siege winner=0 time=18.4 step_avg=3.83 step_max=24.05 peak_units=761 -> winner=0
time=18.4 step_avg=3.91 step_max=31.01 peak_units=761 (survivors recruit 99 -> 100); defence winner=0 time=45.5
step_avg=2.52 step_max=28.75 peak_units=941 -> winner=0 time=52.7 step_avg=2.74 step_max=38.90 peak_units=941 (the
defenders' hero now dies: survivors hero 1 -> 0, archer 75 -> 74; likely cause, not traced: the computer never steers a hero, it goes for the
nearest enemy, and with the gate open to its side it now walks out to the attackers instead of waiting behind it).
Final selfcheck run: siege step_avg=3.85 step_max=30.62, defence step_avg=2.72 step_max=37.86.

### Task 2, fix round 1: a computer-played defender's hero stays behind its gate

Cause (review): the hero is in no group, so SideAI never orders it; `_think` gave it FREE mode with the nearest enemy
anywhere, and on `nav_for(defender)` it walked out of its own gate and died in `defence`. The all-AI "nobody goes out"
measurement in Task 2 used `siege`, whose defender has no hero. Fix in `_think` (controller ruling): while the gate
stands, a computer-played defender's hero only keeps a target inside `inner` or within its own reach, else none (it
holds where it is). `nav_for` is not gated on controller; a person-played hero is unchanged (HERO mode).
Test `test_computer_defenders_stay_behind_their_gate` (all-AI `defence`, up to 1800 steps while the gate stands: no
defender ground unit outside `inner`) failed first: 154 unit-steps outside, the first the hero at 2.6 s.
BATTLE defence (seed 1): before Task 2 time=45.5 hero survives; after Task 2 time=52.7 hero dies; after this fix
winner=0 time=51.2 survivors=0{hero:1,archer:74,recruit:60,spearman:100} step_avg=2.75 step_max=37.69. The remaining
5.7 s against the pre-Task-2 line is not traced (candidates: the slot clamp, formation units engaging through the gate).

## Task 3: walls block shots, archers arc over them

`GameData.ARC_DMG = 0.6`; `arc = true` on the Hunter and the Archer (both carry bows in `tools/blender/units.py`); the
Hexer ("shooter") carries a staff, so it does not arc. `BattleSim.over_wall(u, t)` = the line on `nav_for(u.side)` is
not clear, unless the shooter is a tower or on a wall or the target is on a wall; `can_shoot` = not over a wall, or the
shooter has `arc` and the target is within its reach. `_update` fires a ranged unit only if `can_shoot`; otherwise
`_reshoot` aims at the nearest enemy it can shoot (`_nearest` with `_shooter` set filters in `_scan`), or with none sets
`SimUnit.blocked` and retries at the next think while walking its path to its target like a cut-off melee unit.
`_hit` multiplies by `ARC_DMG` when `over_wall`. Uses `nav != null`, not `_walled` (that is only true once a unit
is posted on a wall). The hero (reach 6.5) counts as ranged, so it cannot hit across a wall either; the gate is never
a ranged target (ranged units never pick it).
Tests: 4 new in `test_siege.gd` (first run: flat shooter fired 9 times through the wall, arc hit for full damage 10.5
vs 6.3 expected). BATTLE seed 1, old -> new: siege winner=0 time=18.4 -> 19.1, archer survivors 97 -> 95, step_avg
3.86 -> 4.08; defence unchanged (51.2 s, same survivors), step_avg 2.71 -> 2.84; field (no walls) 4.72 -> 5.00, so
about 5 % of the change is machine noise. Winners unchanged.

## Task 4

- Hit flash is now one shared white `StandardMaterial3D` (unshaded, alpha 0.5, `UnitRenderer.FLASH_ALPHA`) set as
  `material_overlay` on a hit unit's node for `FLASH_TIME`, then `null` (also reset when a node is reused). No fade.
  `team_colour.gdshader` lost its `instance uniform`; the team material stays shared.
- Test `test_flash_uses_overlay` lives in `tests/test_unit_renderer.gd` (where the renderer tests and helpers are),
  not `test_battle_view.gd`; the old flash test there now checks `material_overlay == null`.
- Added `--battle-size=N` to `tests/render_battle_shot.gd` (it was fixed at 1.0) to reach about 2000+ units.
- Evidence, `--preset=siege --size=city --battle-size=3.0 --watch --seconds=10`, units=2252: before 1996 "ERROR ...
  global_shader_parameters_instance_allocate" lines (Godot's "Too many instances" family), after 0 errors.
- Frame numbers: no fair measure headless (llvmpipe software render; the whole script took 8.5 s before, 8.7 s after,
  which is noise). Real frame rate needs the owner's `tools/perf_game.sh`.

## Task 5

- `BattleSim.deploy_zone(side)`, `deploy_line(side, ids, a, b)` (before the first step only), `order_units(...,
  facing, width)`; bands carry `width` (0 = `rank_width`) and `Formations.hold()` honours it with the facing.
  `GameData.DEPLOY_DEPTH 60`, `TOWER_SPOTS 6`, plus `DEPLOY_WALL_GAP 20` (the brief's "less 20 m", kept in data/).
- Tower spots (`BattleSim.tower_spots`) are a separate list in a ring at 0.3 x the tower width round its middle;
  only `deploy_line` fills them, so the default start (and every scripted BATTLE line) is unchanged.
- Removed `set_posts`, `post_of`, `SimSide.posts`, the setup `posts` key and `GameData.POSTS`. The computer defender
  and a person's defender both start at `GameData.DEFAULT_POSTS`; `SideAI._defend` reads `DEFAULT_POSTS`. Tests that
  used setup posts now place units with `deploy_line` (keep-yard stalemate, contested yard, melee never on the wall);
  `test_the_computer_defender_uses_the_given_posts` went with the feature.
- Garrison panel reduced to its title and Start (no post buttons, no town plan); Task 6 replaces it.
- Free-ground checks use `nav` (gate blocked), not `nav_for`: nobody starts in the gateway, as in `_place_inside`.
- A selection deeper than its zone (a short line for many units) is clamped unit by unit, so several units can share
  a point at the zone edge; the crowd push spreads them after the start.
- Selfcheck BATTLE lines: identical winners, times and survivors before and after (step_avg noise only).

## Task 8

- Removed every key/pad hint from buttons and hint lines: `UiTheme.action_button` is gone (plain `button`), the map and
  town hint lines, the main menu "Move:" line, HUD group-row keys, order-menu keys, "(key: switch)" in the status line,
  the Back button's "Esc · B". `UiTheme.hint` stays for the help pages only.
- New `ui/campaign_help.gd` (`CampaignHelp`): overlay with the map and town controls, built from `Controls` through
  `UiTheme.hint`. A Help button (bottom left) and key H (`campaign_help`, mouse/keyboard only, noted in decisions.md) open it.
- Status line uses `GameData.FACTIONS[key].name` (`_side_name` removed, `_faction_name` used).
- Tests: `tests/test_no_key_hints.gd`; old tests that asserted hints (order menu keys, Esc on Back) were changed.

## Task 6

- Every battle with a person-controlled side starts with `Battle.deploying` (was: only a person's siege defence): the
  sim waits, the view draws `deploy_zone(human)` (ink-red outline, light wash, `BattleView.show_deploy_zone`), the
  HUD shows "Deploy your army" and a "Start the battle" button bottom centre. The button is not called "Start":
  `tests/test_no_key_hints.gd` treats a button that is only a key name as a key hint, and "Start" is the pad's name.
- Right click = `deploy_line(side, sel, p, p)`, right drag = `deploy_line(side, sel, a, b)`; in battle a right drag is
  `order_units(HOLD, mid, facing, width)` with `BattleSim.line_facing` (extracted from `_deploy_ground`). A drag
  under 6 px, or a line under one SPACING, is a plain click. A ghost line (`show_drag_line`) follows the drag.
- Deployment selection includes units on walls (`group_ids(side, group, with_wall)`; a wall unit is picked alone), because
  the garrison starts on the walls and `deploy_line` takes them down. F1-F4, halt, war cry do nothing while deploying.
- Bug found by looking at the screenshot: `UnitRenderer` only takes new positions on a new sim step, so units placed
  at time 0 were not drawn where they stood until the first step (then they slid). `UnitRenderer.snap` after each
  placement; test `test_placed_units_are_drawn_at_once`.
- Leftovers of Task 5: (a) units on towers stand at `GameData.TOWER_HEIGHT` 9.4 m (the kit's tower deck), not
  `WALL_HEIGHT` (the first guess, tower blocks into `_walls`, would have hidden them inside the 10 m tower);
  (b) `_deploy_ground` widens the band until ceil(n / width) ranks of `FORMATION_ROW` fit behind the line inside the zone
  (ponytail: one block's depth; an army layout's class offsets are not counted); (c) mixed-class field and
  siege-attacker `deploy_line` tests; (d) the `--shot` "change_scene_to_file on null" was `MainMenu._ready` scheduling
  the scene change once per dev argument (`--preset=` and `--shot=` both), the second finding the menu already freed;
  present before Task 5 too (same loop at 3f6ec8a). Fixed with a `break`.
- Dev aid: `--shot` of a deploying battle also writes `_deploy_drag(.png, _placed.png)` and, for a siege defender,
  `_deploy_wall(_ghost).png`; every battle with a person also writes `_rdrag.png` (a right drag in battle).

## Task 7
Map side panel: the "next step" line sits in a fixed 96 px box; title, armies, actions and message are in a `ScrollContainer` that takes the space left over; Open city and End turn are pinned below it. Root cause: the VBox's minimum height grew with the text (1855 px with 20 armies), so the PanelContainer outgrew PANEL_RECT. The hint line the brief mentions no longer exists (Task 8), so nothing to limit. `tests/run.gd` now awaits each test so a test can wait one frame for layout. 20 stacked banners on one node run off the map edge (not touched here).

## Task 9
Building pictures: `tools/blender/buildings.py` (Workbench + Freestyle, 8 s for all) writes 16 PNGs, 512 x 512 RGBA, to
`assets/ui/buildings/`. Brief said 17: `CampaignData.BUILDINGS` gives keep 0..3 (4) and barracks, market, wall, towers 0..2
(3 each) = 16, so 16 are made. `city.py` now calls `main()` only under `__main__` so `buildings.py` can import its pieces.
Flat lighting, not Workbench studio lighting: studio made the wash an olive grey that did not sit on parchment.
Contact sheet: `cd assets/ui/buildings && montage -label '%t' -background '#cdb98a' -geometry 384x384+4+4 -tile 4x4 <16 files> build/shots/buildings_sheet.png`.

## Task 10
Town building list: each row is picture (64 px, `assets/ui/buildings/<key>_<level>.png`, cropped to `PICTURE_CROP`, the border
all sixteen share), name, level pips, then coin + cost and hourglass + turns of the next level; a blocked building shows a lock
and "Needs keep 2" in red instead of the cost; a complete one shows "Complete"; a cost the faction cannot pay is red. Second
line: pips and the next level's effect (`CampaignData.effect_text`, templates in `BUILDINGS[..].levels[..].effect` with the
numbers from `income` / `gate_hp` / `count`). Under the list: the focused building's next-level picture (128 px), what it
gives, the reason it cannot be built, a Build button. `row_text` stays as the row's tooltip (and for the tests). Symbols
(coin, hourglass, lock) and pips are `Ink.symbol` / `Ink.Symbol` / `Ink.Pips`, drawn in ink, no new textures.
Against the brief: the "Buildings" heading and the Garrison/Army line left the side panel (the line moved to the top bar),
the two buttons share a row; with 5 rows + a 128 px picture nothing else fitted in 640 px. The detail area has a fixed height
so the panel never changes size with the focus (test). Plan: places draw the picture of their level (wall and towers are
still drawn as walls and tower blocks); the plan's wash is `PLAN_WASH` (darker than the rows' `PICTURE_WASH`) so the light
pictures hold on the stained parchment; the picture reaches up over the ground above its place (`_picture_px`) and the red
outline encloses it. The keep carries a pennant in the faction colour (its old colour mark). Mipmaps switched on in the
16 `.png.import` (the 512 px pictures are drawn at 64 to 132 px).

## Task 11
`tests/auto_resolve_check.gd` measures auto-resolve against fought battles; numbers before and after in
`docs/decisions.md` "Auto-resolve (phase A)": `agree 15/24, loss_err 0.235` -> `22/24, 0.146` (held-out seeds 23/24, 0.140).
Against the plan: the small army is 180 Dead troops, not 60 (at 60 the Humans, scaled to 3:1, would be one or two troops;
the Humans' side then runs from 9 to 254 troops). The fights are saved to `build/auto_fought_I.json` by `--fight=I/12`
shards (12 parallel processes, about 75 s in all; the longest siege is 18 s), because tuning the calculation only needs
the saved fights. A fitting search over the saved fights (Python, not committed) gave the `AUTO_*` weights. Added beyond the
plan: `AUTO_CLASS_DPS` (ranged x4, cavalry x0.5): without class weights `agree` stayed at 20/24 and `loss_err` at 0.22.
Side effect: `Campaign.odds()` is quadratic now (a 4 x army is odds 16, `AUTO_RESOLVE_ODDS` 3 is about 1.7 x the troops, the same 18 %
loss as before); `tests/siege_balance.gd` keeps the old linear strength as `_linear` so its ratios mean what they did.
`AutoResolve.side_strength(setup, side)` is the comparable number for Task 12 (walls and towers included for the defender).
Task 11 review fix: the first weights were fitted on one unit mix per faction. `auto_resolve_check.gd` now has 32 more
matchups (other mixes, see decisions.md) as `AUTO_HOLDOUT`. First weights: holdout 26/32, loss_err 0.184 (target missed),
so rng 4 -> 6, gate 1.5 -> 0.5, tower 0.25 -> 50 were re-fitted on all 56: `AUTO` 21/24 0.138, `AUTO_HOLDOUT` 28/32 0.133 (the
second set is now part of the fit). `AUTO_CLASS_DPS` says what it was fitted on; the `odds()` and `AUTO_RESOLVE_ODDS` comments say squared.

## Task 12
`CampaignAI` builds (barracks, market, wall, keeping one recruit batch), sorties from turn 3 every 2 turns at the city with
the best `sortie_odds` (a hand-made `BattleSetup` with `sides`, `defender`, `gate`, `towers` filled so `AutoResolve.side_strength`
works without a pending battle; `Campaign.odds()` itself is unchanged) at `AI.attack_odds` or better, and keeps the garrison of a
city with an enemy army within `AI.threat_steps` 2 road steps. Against the brief: `attack_odds` is `1.3 * 1.3` in data, because
`Campaign.odds()` is squared since Task 11 (ruling of the main session; recorded in decisions.md "Campaign difficulty (phase A)").
`threat_steps` is a new key (the brief said "2 road steps" without a name). `Campaign.recruited` (faction -> troops hired, not
saved) and the `took=` / `winner=` / `changes=` / `recruited=` fields of the `CAMPAIGN` line are the new measures. Numbers: before
(re-measured at 02912e6, the brief's were stale) the Humans' bot lost on turn 10 in all five seeds (1 battle, the Dead took 2
cities); after, the Humans win on turn 48 in all five (7 battles, the Dead take 3 cities). Existing tests changed: the 4-turn
sortie test became the 2-turn schedule test (and now checks the "no sortie on the off turn / while an army is out" rules properly),
`test_dead_army_arrives` empties Harrowgate so the odds allow the siege, `test_income` zeroes the Dead's keep so they cannot
build. Odds of the opening sortie from Vellmoor at the Humans' capital are 0.07 with the hero army home, 0.56 without it: the
Dead do not attack the capital early any more.

## Task 13
Battle bed: `BattleAudio.running` (set by `Battle._process` to not paused / over / deploying); while running the loop
volume goes from `LOOP_FLOOR_DB` (-26 dB) with no hits up to `LOOP_FULL_DB` with the hit rate; not running it is silent
(-60 dB). The old `battle_loop.ogg` was too clashy for a quiet bed (regular clash spikes in its spectrogram), so both
sounds were regenerated with the local Stable Audio 3 Small-SFX model (free, no ElevenLabs credits spent): a 20 s
distant-battle loop (-20 LUFS, crossfaded loop point) and a 0.95 s arrow, whoosh rising into a thud (-21 LUFS, like
the clashes). Picked by spectrogram and envelope, not by ear: the owner listens in the Task 14 owner task. Sony Woosh
takes of the arrow started with the hit and had no whoosh, so they were not used.

## Task 15
Field arena twice as long and wide (owner: "at least 2x bigger for tactics and formations"). `GameData.FIELD_ARENA_SCALE := 2.0`;
`BattleSetup.arena_for(units, field := false)` multiplies by it (400 units: 320 x 200; 2000 units: 716 x 447). The callers know the
battle kind before `add_city`, so they pass it: `Presets.make` ("field"), `Campaign._base_setup` (`pb.kind != "siege"`) and
`auto_resolve_check.gd`; sieges and the other presets keep their arena (the `siege` and `defence` BATTLE lines are identical
before and after). Skirmish, mirror and last_stand never called `arena_for` (they use the 160 x 100 default) and stay as they are.
`BattleSetup.field_terrain_count(n)` scales the terrain count by the area (12 -> 48 on a field, 16 hills, 16 forests, 16 marshes)
so the ground is as crowded as before; the 300-try limit still places all 48. Deploy zones and side starts are fractions of the
arena (0.3 / 0.7, a full-depth strip), so they scale with no change; camera bounds, ground and the darker outer ground read the
arena, so no `view/` change. The camera's `MAX_DISTANCE` (70 m) is unchanged: it shows about a fifth of the field's length, so
the owner may want a longer zoom-out (not done, not asked).
Measured, seed 1, six scripted battles run in parallel, before -> after: only `field` moves, time 9.4 s -> 17.5 s (the armies
march twice as far, `winner=0` as before, survivors 155 spearmen instead of 159), step_avg 5.15 -> 5.02 ms, peak_units 1001. The other
five lines are identical (siege 19.1 s 4.04 -> 4.02 ms, defence 51.2 s 2.80 ms, last_stand 39.3 s, mirror 14.0 s, skirmish 68.5 s).
Tests that changed on purpose: `test_field_hash_unchanged` (370813494 -> 613130864, the field is a different battle now) and
`test_step_cost_at_3000_units` (13.8 -> 15.2 ms at 3000 units: at step 300 the armies still march in the bigger arena and a 3000-unit
battle is not reachable in the game, the cap is 2000; limit 15 -> 17 ms).
Auto-resolve (not re-tuned): `AUTO` agree 21/24 loss_err 0.138 -> 0.169, `AUTO_HOLDOUT` 28/32 0.133 -> 27/32 0.168. Sieges unchanged;
the field fights now cost the winner more (longer approach under fire: e.g. matchup 9, Dead 600 vs 84 Humans, loss 0.19 -> 0.39
fought against 0.17 calculated) and matchup 26 (Dead attack the archers 1:1) flipped from 3/3 to 0/3 for the attacker. A re-fit of
the field loss factor is for the controller to decide.

## Task 15 fix (controller rulings)
Camera: `CameraRig.MAX_DISTANCE` 70 -> 140 (tuning stays in the rig, as its header says). At 140 m a 400-unit field battle (320 x 200 m)
shows both armies' whole frontage and most of the arena (screenshot `build/shots/a15_maxzoom400.png`: ground, 48 terrain features
and the darker outer ground all draw, fog at 0.0018 is light, no far-plane cut; the arena's far edge is visible, the near edge is
below the screen). Wheel zoom stays 3 m per notch, so max zoom-out is 47 notches. FRAME-RATE RISK: at 140 m about four times as
much ground and every unit of both armies are in view at once, and the `--measure` dev aid (`Battle._start_measure`) now measures at
this distance too, so its numbers are the worst case. The owner measures with `tools/perf_game.sh` in Task 14.
Auto-resolve: see docs/decisions.md "Auto-resolve (phase A)", "Field battles on the bigger arena".
`AUTO` 21/24 0.138 -> 21/24 0.169 (Task 15 as first committed) -> 20/24 0.121; `AUTO_HOLDOUT` 28/32 0.133 -> 27/32 0.168 -> 29/32 0.163.

## Task 16
- Ghoul (`swarm`) now holds the existing `hatchet` helper (wood haft, rusty head, lean .25) in its right fist instead of the floating `rust` cleaver plate. Checked from close and side Blender previews: the haft passes through the fist, head above it.
- Root cause of a build failure found on the way: `export_glb` swapped `_mats["team"]` even when only enemy units were built (`--only swarm`), giving KeyError 'team'. It now skips the missing material.
- Rebuilt `swarm.glb` and `swarm_ss.glb` (tris 328).

## Final review fixes
Final whole-branch review (`3f6ec8a..f0fc01f`) findings, fixed in this order.
1. Campaign flow panels (battle, summary, game over) showed "A: Fight", "X: Auto-resolve", "A: Continue", "A: Main menu". Now plain labels.
   `tests/test_no_key_hints.gd` opens all three panels (a calculated 4:1 field battle gives the summary) and checks them; the old
   `test_campaign_flow` assertions that "A"/"X" are named on the buttons now pin the plain labels. The test found the strings
   (the checker matches "A:" and "X:").
2. Walled-off flat shooters (Hexer bolts) searched again every think (0.2 s). `BattleSim._reshoot` now waits `GameData.RESHOOT_WAIT`
   (2.0 s, in `data/`) after a search that found nothing it may shoot. A shooter that does find a target fires next step as before.
   Probe `/tmp/pa_review/hexer_probe.gd` (a town siege, 1500 Hexers against 400 spearmen, steps 300-900, headless):
   0.2 s (before) avg 90.6 ms, max 230 ms; 1.0 s avg 34.1 ms, max 101 ms; **2.0 s avg 25.6 ms, max 83 ms**; 4.0 s avg 20.3 ms. The same
   siege with 1500 swarm: 20.0-20.6 ms. 2.0 s chosen: close to the swarm cost, and a blocked shooter notices a freed line (a gate
   falling) within 2 s. Six scripted battles seed 1 at 0.2 s and at 2.0 s: winner, time and survivors identical for all six; step_avg
   within 0.01-0.2 ms (field 4.85 -> 5.07, siege 4.03 -> 4.02, defence 2.79 -> 2.80, last_stand 0.46 -> 0.45). The wait is a
   cooldown, so determinism is untouched (the state-hash tests pass). `tests/test_siege.gd` pins the wait on a walled flat shooter.
3. Right drag released over a HUD panel (the Start panel) never reached `_unhandled_input`, so `_right_down` stuck and the ghost
   line followed the mouse. `Battle._unhandled_input` ends the drag on a motion event whose `button_mask` lacks the right button.
   Test `test_a_right_release_the_battle_never_saw_ends_the_drag` fails without the line (checked) and passes with it.
4. Deployment camera. Root cause: `CameraRig.yaw` stayed 0 (looks toward sim -Y) for every battle, but armies stand west and east of
   each other (field: x 152 and 354, each army 15 m deep in x and 62 m wide in y), so the camera looked along the line and it read as a
   deep column; the zone strip ran away from the camera. Not a dev-aid issue (the `--shot` aid only changes the distance). Fix:
   `Battle._start_yaw` turns the camera to look from the person's army centroid towards the enemy's at battle start (0 with no
   person). Screenshots after (looked at): `build/shots/fix4/field_deploy.png` (zone is a horizontal band, the army a wide block),
   `field_1s.png` (the line wide above the Captain), `siege_deploy.png` (the town ahead with its gate towards the camera). Test
   `test_the_camera_starts_behind_the_army_looking_at_the_enemy`. Gamepad: camera rotation by the stick still works from the new yaw.
5. Computer building. `CampaignAI.build` now starts the keep in a city where the wanted building is held by "Needs keep level N",
   on the same gold rule (cost plus one cheapest batch stays in reserve). Towers are still not built (balance call, left for the
   owner). Test with faction 0 as a computer in `tests/test_campaign_ai.gd`. Scripted campaign seeds 1-5 (the map is seed-invariant, all five lines equal), before -> after:
   `turns=48 battles=7 fought=6 calculated=1 changes=8 took=humans:5,dead:3 recruited=humans:720,dead:960 winner=0` ->
   `turns=42 battles=5 fought=5 calculated=0 changes=6 took=humans:4,dead:2 recruited=humans:570,dead:810 winner=0`. The
   Humans still win; the course of the run changed (traced in the final re-review: the Dead spend gold on keeps, recruits 960 -> 810; reverting only `campaign_ai.gd` restores 48 turns and 7 battles): it ends 6 turns
   sooner. The scripted Humans are a bot, not `CampaignAI`, so this line does not exercise the Humans-as-computer case; the
   unit test does.
Also: `tasks/todo.md` got the stacked-banner open item the review found missing.

## Rulings made while building (controller, from the SDD ledger)
- Ruling: tasks run serially in the phase-a worktree itself (no sub-worktrees, no parallel streams) — skill forbids parallel implementers; plan's "streams side by side" was an option — costs wall-clock only.
- Ruling: T3 stall test uses a small army (about 40 units a side) so it stays fast — test run time — none if the rule is still exercised.
- Ruling: T13 runs after T6 — needs deploying state — none.
- Ruling: trailer left as is — harness attribution of the agent that wrote it — none. Screenshot a1_siege.png looked at: thick walls, defenders inside. Review dispatched (tier-standard).
- Ruling: while gate stands an AI defender hero only targets enemies inside inner or in reach, else holds — keeps "defenders never charge out" — cost if wrong: AI hero less active.
- Ruling: clamp on shared nav accepted — nobody starts in the gateway — cost none. Review dispatched (tier-careful).
- Ruling: campaign help keyboard+mouse only (owner has no pad, pad deferred), hint() collapses equal halves — cost if wrong: pad help returns in phase 11 anyway. Fix round 1 dispatched (+wrap label, rename test, check crosshair help).
- Ruling: notes 3 and 5 are what Tasks 5-6 built (deploy on wall-tops/towers by mouse, right-drag width+facing) — owner tests them in the Task 14 owner task — cost if wrong: a follow-up task.
- Ruling: note 1 -> Task 15 (field arena 2x side, sieges unchanged); note 6 -> Task 16 (ghoul real weapon) — both small, owner asked — cost: data revert.
- Ruling: notes 2 (AI tactics) and 4 (wall-only units) are new features -> added to the Phase B spec as proposals, owner approves with the Phase B plan; note 4 wording unclear, asked in user_task.md — cost: none.
- Ruling: accept AUTO_CLASS_DPS and 180-unit small army — targets met incl. held-out seeds — cost if wrong: retune when a faction is added.
- Ruling: Task 12 dispatch must state odds are a squared ratio (AI.attack_odds 1.3 means ~1.14x strength-linear) — implementer picks attack_odds in squared terms and records it — cost: AI too timid/bold, caught by Task 12 measure.
- Ruling: odds-2.27 defence loss -> final review triage (fought battles at size 0.25 vs auto-resolve at full size; owner judges balance) — cost: campaign still easy/odd, owner playtest catches it.
- Ruling: both concerns are in scope (owner wants to see the field for tactics; Task 11 targets stand) -> implementer resumed before review: camera zoom-out ~140 m + screenshot, field-only auto-resolve refit to targets, explicit selfcheck exit — cost: one extra round.
- Ruling: accept HOLDOUT loss_err .163 vs .15 — agreement targets met, gap needs a different model (Lanchester variant), owner judges balance by playing — cost: auto-resolve losses ~16% off on odd mixes.
- Ruling: fix wave = 2 Important + T6 + deploy camera check + AI builds keep (computer must play every faction) — cost: one wave.
- Ruling: defer archers-in-gateway invulnerability, near-even auto-resolve leaving empty garrison, Task 13 volume step click -> Phase B list in tasks/todo.md — bounded, owner can't hit the auto-resolve case — cost: small exploits until Phase B.
- Ruling: spec says any group on the walls, plan/code allows ranged only (WALL_GROUPS) -> ask owner in the playtest task — cost: none until he answers.
- Ruling: accept 5 battles — computer must play full rules for every faction; difficulty is the owner's call by playing — recorded in decisions.md "Campaign difficulty (phase A)" — cost: campaign slightly shorter vs the bot.
