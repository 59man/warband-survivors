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

## Task 3: Unit stats on Space

**Built.** `ui/unit_stats.gd` (`UnitStats`, a `PanelContainer`): `static rows(key, side, sim)` gives [label, value] pairs and
the panel draws one column per troop type (icon in the side colour, name, rows). Values are what applies in battle: a
`SimUnit.from_data` (so `GameData.hp_of` / `dmg_of` scales apply) plus the side's smithy in the armour ("2 (smithy +2)").
Rows: Men (alive / ever on that side), Health, Damage (a shooter: "2.6, melee 1.0"; "shot" only for class rng, the Captain's
reach is over RANGED_REACH but he is no shooter), Attacks every, Reach (", min 4.0"), Speed, Armour, Morale ("50, crumbles"
for `breaks = "crumble"`; none for the Captain and structures), Charge, Class, Strong / Weak against (from `GameData.BEATS`,
none for the Captain) and Formation (the most common shape among the type's living banded units). `BattleHud.show_stats(keys,
side := -1)`, `hide_stats()`, `stats_visible()`, `stats_keys()`, `stats_panel()`. `Battle._refresh_stats()` runs from
`_refresh_rings()` (so Space press / release, the 0.2 s slow tick, pause and the end all update it): columns = the types
of the selection, the four with most men; with nothing selected the type of the unit nearest the pointer within `HOVER_PX`
(36 px, either side, the Captain too). The pointer comes from the last mouse-motion event (`_pointer`), not
`get_mouse_position()`, which a pushed event does not move in the root window.

**Differs from the plan.** `show_stats` takes an optional `side` (a hovered foe is not the person's side). The Captain is never
in a selection, so his column shows only when the pointer is on him. Help: the Camera page note says Space also lists the
stats (the table row label is unchanged, so the older help test still holds). `docs/decisions.md` mouse list: the pointer part
is mouse only. Panel: parchment with the iron frame, 18 px labels and bold values, ends 190 px above the screen bottom (clear
of the plates); four columns of 292 px are 1252 px wide at 1280x800, which is the limit (a fifth would not fit, hence the cap).

**Evidence.** `tests/test_unit_stats.gd`, 12 tests, red first for the panel part (stub off: 5 failures; a 5-column cap: 2
failures), green after: rows for every `GameData.UNITS` key (no empty or "null" text), scaled health / damage, smithy, crumble,
hero, formation after `set_shape`, `test_space_panel_*` (follows Space and the selection; a six-type army gives 4 columns,
the four with most men; the hero by hover; nothing selected with the pointer on a foe, off it hidden; hidden on pause and at
the end; wall troops of a defence by type; on screen at 1280x800, above the plates, every label 18 px or more). Screenshots in
`build/shots/t3/` (`--preset=field --shot=build/shots/t3/b`, new `_stats_archers.png`, `_stats_mixed.png`, `_stats_foe.png`
in `Battle._shot_stats`): archers selected (one column), the whole army (four columns, nothing over the command bar), nothing
selected with the pointer on a foe cavalry band (Charger, "50, crumbles").

## Task 1: Map clicks

Rule (mouse): left click on an army banner selects that army (crowded pins still step). Left click on a place: if an own
army other than the selected one stands there, select it; else with an army selected, march there (all `_move_selected`
guards: glide, pending battle, 0 moves, no road, siege-leave confirm; on the selected army's own node only a besiegeable
enemy city does anything); with nothing selected, nothing happens (the cursor/side panel still follows). Double click
opens the city as before. Right click anywhere (place, banner, empty map) and Esc deselect; right click never marches.
Left click on empty map no longer deselects (plan: right click unclicks). Pad unchanged (A selects/marches, B deselects).
Differs from plan: none beyond the rule above. Old `test_map_screen` right-click march tests became left-click tests.
Evidence: `tools/selfcheck.sh` exit 0, `TESTS passed=937 failed=0`; screenshot `build/shots/t1/c_map.png` (map, side panel
"Select an army: click its banner").

## Task 4: Formation keys before the battle

Owner: "shortcut for formation should be usable in prebattle phase". Reproduced through `Viewport.push_input` (F5 to F10,
pressed then released) with the new `tests/test_deploy_shapes.gd`, in a quick battle (`field`) and in a campaign battle (the
setup of `Campaign.battle_setup`, Humans on a Dead army), each with a band selected, nothing selected, the Start button
focused, after a left click on empty ground (selection cleared) and after a card click (`_bar_group`).

**Root cause.** The keys reach `Battle._unhandled_input` -> `run_order` -> `set_shape` in every case (the focused Start
button and the plates do not eat F-keys; the campaign battle is the same scene and path as a quick one). What failed was
the selection: `set_shape` shaped `selection`, and a deployment starts with "all" selected but an empty selection is one
click away (a left click on bare ground clears it), and then `deploy_shape` returned false and the key did nothing; the
plates were disabled too (`set_orders` got `shapes = false` when nothing was selected). Red before the fix: 15 failures,
all in the nothing-selected cases (campaign, quick, quick after a ground click); the band-selected, Start-focused and
card-click cases were already green. So the earlier "works" (task 23) was true for a selected band only.

**Fix.** `Battle.set_shape`: in deployment with an empty selection the shape goes to the whole army (`sim.group_ids(human,
"all")`; the hero is in no group and is never shaped, as before). `BattleHud.refresh_bar`: the formation plates stay on in
deployment whatever is selected. Help page 6 ("BEFORE THE BATTLE") says "with nothing selected they shape the whole army"
(still 5 lines, fits the page, `build/shots/t4/help_before_battle.png`). A class a shape does not take stays in line (wall:
infantry only), so "the whole army" means every band that can take it; the tests compare against `GameData.SHAPES[k].classes`.

Not fixable here: on a laptop keyboard F5 to F10 usually need Fn (or the Fn lock); the plates in the command bar do the
same and are one click. Not a pad change (pad bindings untouched, the shape keys stay keyboard only).

Tests (`test_deploy_shapes.gd`, 9): the six keys with inf selected (only inf changes, the others stay line) / nothing
selected (every band) / Start focused / after a ground click / after a card click, quick and campaign; the plate on with
nothing selected. Screenshot `build/shots/t4/deploy_wedge_key_nothing_selected.png` (F10 pushed with nothing selected, the
whole army stands in the wedge, Start panel and enabled plates beneath).

## Fix round (Tasks 1-3 review)

1. **Range zones by their edge.** `BattleView.show_rings` no longer draws a full disc per zone. Each own / foe zone is a
   gradient band 12 m wide just inside its ring (alpha 0 at r - 12 m, 0.3 at r), the ring line drawn over it; the middle of
   the ground stays bare, so a siege or defence with many overlapping zones keeps its terrain readable
   (`build/shots/fix1/d_ranges*.png`, field: `f_ranges*.png`). Still one mesh, two surfaces (bands, then lines, fixed by
   `render_priority`), rebuilt on the same slow tick. **Stacking:** a stencil (`stencil_mode` CUSTOM, read+write, NOT_EQUAL)
   was tried first and measured with a two-quad test on 4.7.2: it has no effect in the Compatibility renderer this project
   uses (overlap stacked exactly as without it), so it is not in the code. Stacking is capped by the shape instead: only
   the 12 m bands can overlap, each at most 0.3. At the play distance (40 m) an archer's 75 m edge is off screen, as it
   should be: the band shows when the reach edge is within view.
2. **Compact stat panel.** `UnitStats` is one shared label column and a 84 px value column per type (at most four) in a
   grid, icon over name in the header, anchored at the left edge (8 px) with its bottom 190 px above the screen's bottom
   (clear of the plates and cards), parchment alpha 0.88, text 18 px and up. Four types are 525 px wide; the centre of
   the screen is clear (`f_stats_mixed.png`). Values drop a trailing ".0" for width (display only; `rows` is unchanged).
3. **Men row.** `UnitStats.rows(key, side, sim, selected := -1)`: with `selected >= 0` the row is "Selected / army" = "3 / 120"
   (selected of the men alive); without it "Alive / start" as before. `show_columns(..., picked := {})` and
   `BattleHud.show_stats(keys, side := -1, picked := {})` carry the selection's men per type. `Battle._refresh_stats` must
   pass them (a one-line change in `game/battle.gd`, see the commit report).
4. `docs/decisions.md`: the stale "A left click on the map only selects or deselects" removed, the amendment kept.
5. `tests/test_map_clicks.gd`: real clicks (`push_input`) for the banner, a pending battle, a crowded pin (steps through every
   army), switching to another own army's place and leaving a siege (the dialog opens first; No keeps, Leave marches).
6. `tests/test_battle_scene.gd::test_rings_follow` keeps the archers selected and compares the ring mesh centre before and
   after five seconds, so it fails if the 0.2 s refresh breaks.

## Task 3b: stat panel (owner's notes)

Owner (2026-11-22, on the 4-column screenshot): one unit not all, a Captain card, symbols for the damages and damage
types, bonus numbers instead of "strong / weak against".

- `UnitStats` is now an HBox of two compact parchment cards (300 px each, 6 px apart, left edge, 190 px above the bottom,
  alpha 0.88, text 18 px and up): the Captain's first, then one troop card. `rows(key, side, sim, selected)` returns
  `[label, value, symbol]`; the symbol is an `InkIcons` kind. Rows: men (not for the Captain), health, ranged damage (bow,
  ranged units only), melee damage (sword), pierce ("0" / "pierces N"), armour (+ smithy), reach, speed, "every" (attack
  time), morale, charge, class, then the bonus rows, then the formation (its own `shape_<key>` symbol).
- **Bonus rows** come from `GameData.BEATS` / `ADV` / `DISADV` and `GROUP_NAMES`: "Dmg vs <class>" with `+dmg x (ADV - 1)`
  for the class this one beats (green up arrow) and `-dmg x (1 - DISADV)` for the class that beats it (red down arrow,
  value in the theme's red), on the damage it deals in battle (the shot for a ranged unit, melee otherwise). A new class
  or multiplier shows without code. The Captain (class "hero") has none.
- **Which cards** (`Battle._refresh_stats`): the troop card is the type under the pointer (either side); else the selected
  type with most men (the Captain is never the troop card). The Captain card is the pointed-at side's hero, else the
  person's own, only while that hero lives and exists (the Dead have none: hovering them shows the troop card only).
  Nothing selected and nothing hovered: the own Captain alone, so Space shows something while he lives. The men row of a
  troop card is "selected / army" when the person's own type is shown with a selection, else "alive / start". The hover now
  wins over the selection (before: the selection did).
- New symbols in `ink_icons.gd`: heart, shield, boots, reach, clock, flame, pierce, up, down (same pen: Ink.line / poly,
  wobble, steel / blood / faded fills). The existing sword, bow, charge, crown, helm and the shape icons are reused.
- API: `BattleHud.show_stats(troop, side, picked, captain_side)`, `stats_keys()` (Captain "hero" first),
  `UnitStats.captain_side()`. The help text (Camera page) says "one troop type and the Captain".
- Tests (`tests/test_unit_stats.gd`, 18): one troop card for a mixed selection (spearmen, 160), hover over selection,
  Captain card present / absent when dead / the foe's when hovering a foe side that has a hero (test sets `hero = "hero"`
  on side 1) / none for the Dead, spearman "+1.5 vs Cavalry" and "-0.9 vs Ranged" against the formula, no "Strong
  against" left, every row has a symbol `InkIcons.has` knows.
- Screenshots: `build/shots/t3b/f_stats_archers.png` (Captain + Archer), `f_stats_mixed.png` (Captain + Spearman),
  `f_stats_foe.png` (pointer on a Charger: the Dead have no Captain). Two cards end at x = 614, above the plates, the
  centre of the screen is clear.

## Task 5: Shorter battles, stronger morale

**Root causes.** (1) At `TROOP_HP_SCALE` 9 an even mirror took 160 to 187 s and the loser ran in only 18 to 42 % of its lost men:
a rout cost the neighbours nothing, so a beaten line was ground down man by man (killed 47 of 60 in mirror seed 1). (2) The first
spreading rout (6 morale to every ally within 8 m) collapsed a size-4 mirror in a chain in 15 to 60 s: in a dense line each unit
has about ten allies inside 8 m, so one rout took 60 morale off the line in one step. Fixed with a floor, not a smaller number:
`ally_rout_floor` 0.15 stops the shock at 15 % of a unit's max morale, so only fighting can break a unit.

**Built.** `BattleSim._shake_near(side, at, r, by, rout)` is the old grid walk of `_death_shock`, shared; `_rout` spreads
through it and queues a rout the spread causes (`_spread`, `_spreading`) so a chain is one loop, not recursion. Units with
`breaks = "crumble"` are skipped (they neither take nor, since they never `_rout`, spread). Data: `MORALE.ally_rout` 6,
`ally_rout_r` 8, `ally_rout_floor` 0.15, `loss_scale` 0.95, `TROOP_HP_SCALE` 8.5, `GATE_HP_SCALE` 3.75, `AUTO_ROUT_KEEP` 0.25.
Help (Field page) says a rout spreads and the floor.

**Differs from the plan.** `loss_scale` 0.95, not 0.8 (0.8 left the mirror at 150 to 170 s). The floor is new. The plan's
"mirror 130 to 150 s" holds as a 10-seed mean (134 s); seeds 1 to 3 are 143 / 92 / 110 s. The morale targets (>= 40 % of the
loser ran, battle ends before the last 20 % are killed) hold in mirror; field, crossing, siege and defence have the Dead as the
loser, who crumble and never rout, so they are not a morale case. Auto-resolve: only the field rout keep moved (0.2 -> 0.25);
320 siege and 36 field weight sets found no better one; `loss_err <= 0.15` stays missed (0.171 / 0.177 / 0.224).

**Tests.** `tests/test_morale.gd`: a rout costs allies within `ally_rout_r` `ally_rout` and nobody beyond it or on the other
side, the runner is not shaken again; a crumbling ghoul neither spreads nor takes a rout; no one is shaken below the floor and
a 200-man crowd at the floor does not chain. Re-timed: `test_presets` (mirror's loser ran: a rout that spreads empties the
field before the end, so "survivors that ran" counts fled units too), the hashes of `test_sim_core` / `test_armour` /
`test_morale` (rules changed on purpose, comments say so), `test_help_pages`. The two step-cost tests failed once only while 12
shards and two other agents' runs shared the CPU (24.6 ms against the limit) and pass alone.

**Evidence.** Full suite 972 tests; before / after table, siege_balance, AUTO and campaign lines in `docs/decisions.md` "Battle
pace 2 (phase 6)". `siege_balance` 3164 s runtime: walls_hold 5/5, no_walls 0/5, assault 2.5 x 0/5 with the gate at 316 s.
Baseline numbers came from a detached worktree at HEAD `5d94169` with the same measuring script.

## Task 6: Ladders on Charge

- **One function for both:** `BattleSim._ladder_columns(side, ids)`, called by `order_units` for every `CHARGE` of the
  besieger while the gate and ladders stand. The computer's `SideAI._attack` now just charges all its infantry each second
  (the old `SideAI._columns` and `plan.ladder` are gone). `SideAI.column_men` still sets the size: `AI_LADDER_SHARE` (0.4)
  of the charging infantry, at most `AI_LADDER_COLUMN` (8) a ladder, evenly, the first ladders one more.
- **The share counts** the men of the order, the side's men already in a column and its other men already charging on the
  ground. Column men from any earlier Charge stay in their column (one column a ladder, even when a person charges two
  groups one after the other); a column too long sends its men farthest from the foot to charge; a column too short
  takes the free men of the order nearest the foot. A column that grew is one new HOLD band with `ladder = k`.
- **The file** (`Formations.hold`, band with `ladder`): slot i at `_foot(k) + _out x LADDER_QUEUE_GAP x i`
  (`LADDER_QUEUE_GAP` 1.2 m, the first at the foot, `LADDER_FOOT` 2 m out from the wall face), men in the order they
  stand from the foot, so nobody walks back past another. The front man climbs (`_think`), the rest step up.
- **Places:** a column man holds a place at his foot (`_ladder_want`), so `_ladder_for` sends no charging man to a
  ladder that has a column; a man who routs, dies, climbs or gets another order frees it at his next think.
- **Gate falls** (`_open_gate`): every column band loses `ladder` and becomes a CHARGE band, the places are freed, and a
  man still standing at a foot does not climb any more (only one that `_ladder_for` sent there, `was == k` in `_think`).
- **Help:** siege page 2 says what Charge does with ladders (share, column size, the file, the gate) and that the
  computer charges so too.
- **Tests** (`tests/test_ladder_queue.gd`, 6): the split and the rest at the gate, nobody of the rest climbs; the file
  (gaps > 0.96 m, none within 1 m of the wall face, at least 5 climbed a ladder in 50 s); two Charges of different men
  keep one column a ladder (red before the fix in this task: two bands, two files on one foot); gate falls: no column
  left, no waiting man climbs, 80 % are inside the town; a routed column man frees his place and never climbs; a foot
  under 20 wall archers: columns hurt, empty by the end, none within 1 m of the wall (Review Focus 3).
- **siege_balance `--ladders=2`** (5 seeds each; walls_hold was 0/5 before this task too, not chased here):

| case | before | after |
|------|--------|-------|
| walls_hold | 0/5, gate 207.1 s, 255.1 s | 0/5, gate 208.5 s, 257.3 s |
| no_walls | 0/5, 58.9 s, lost_whole 5 | 0/5, 58.9 s, lost_whole 5 |
| assault | 0/5, gate 191.3 s, breaks 5 | 0/5, gate 191.0 s, breaks 5 |

  The computer already used ladder columns, so the numbers barely move; the file only changes where the column men
  stand (out in a line instead of a block at the foot).
- **Screenshots:** `build/shots/t6_ladders_both_22s.png` (siege, `--ladders=2 --watch`, 22 s: a sword banner and a
  file at each foot), `build/shots/t6_ladder0_25s.png` (closer on ladder 0: the file straight out from the foot, the
  first men up on the wall).


## Part 1 review fixes

One fix round after the whole-Part-1 review (branch `p6-fix`). Reviewer probes: `build/probe.gd` (finding 1),
`build/perf.gd` (finding 2).

1. **Charge of other men pulled men out of the ladder columns** (`BattleSim._ladder_columns`). Now: with no free climber
   in the order it returns at once (`rest`, the columns are left as they are); a column too long only gives up men that
   are in `ids` themselves (and the nearest of those stay), never the men of an earlier Charge; a long column is left
   alone otherwise. The computer passes all its infantry, so every column man is in `ids` and, while any free man exists,
   the old trim runs as before. Evidence: probe before `columns after cav charge: 3 3 ... infantry in the riders' charge
   band: 10`, after `8 8 ... 0`. Test `test_charge_of_other_men_leaves_the_columns_alone` (red: sizes `[3, 3]` want
   `[8, 8]`, 10 infantry in the riders' band; green now). Computer siege unchanged: `--preset=siege --seed=1` before and
   after both `winner=0 time=151.3 survivors=0{hero:1,archer:100,recruit:100,rider:50,spearman:150};1{}`.
2. **Refill cost.** Per ladder the free men's distance to the foot is computed once (one `PackedFloat32Array`) and each
   missing man is the first minimum of one linear scan (`free` is sorted by id, so ties take the lowest id: the same
   men as the sort picked). `perf.gd` (800 spearmen, 6 ladders, each column one short): first Charge 12.1 ms -> 3.8 ms,
   refill Charge 11.0 ms -> 2.4 ms (same machine state, two runs before agreed to 0.1 ms). What is left is `_new_band`
   (it walks every unit to drop empty bands, once a column that grew) plus laying out the 6 new bands; 2.4 ms once a
   second is below the step budget, so not changed.
3. **Double click on a place marched the army first.** Rule chosen: a plain left click on an own city that the selected
   army is not standing on does not march; it only says "Shift + click marches into your own city; double click opens
   it." (`MapScreen._node_input`, `_is_own_city`). Shift + left click marches into it; every other place still marches on
   a plain left click, Ruling 1 unchanged there. Help text in `campaign_help.gd` says so. Test
   `test_double_click_on_an_own_city_opens_it_without_marching` (red: the army marched to node 0; green: opened `[0]`,
   army still on node 4, no move spent, Shift + click marches). The pad is untouched (A marches).
4. **Dead rout queue** (`_rout`): `_shake_near` never takes a man below `ally_rout_floor` of his max, so nobody breaks
   from it and no chain starts. `_spread` / `_spreading` removed, `_shake_near` called directly with the comment fixed.
   Behaviour identical (test hashes and scripted battles did not move).
5. **Help line back** (`_siege_help2`): "A charging man cut off from his foe goes to the nearer of the gate and a ladder
   with a free place; once the gate is down only such a man climbs." `test_help_pages` still passes (page size).
6. **`docs/decisions.md`** Gamepad deferred, Unit stats on Space: reworded for the Task 3 panel (pointer picks the troop
   card and, on a foe, that side's Captain, mouse only; pad gets the most numerous selected type).
7. **Hard-coded hero**: `game/battle.gd` (`_refresh_stats`) and `ui/unit_stats.gd` use `cls == "hero"` instead of
   `key == "hero"`.
8. **"Selected / army 0 / N"**: `_refresh_stats` passes `men.get(troop, -1) if side == human else -1`; test
   `test_hovered_own_type_outside_the_selection_shows_alive_over_start` (red with the old line: "Selected / army", "0 / 160";
   green).
9. **`_mouse_seen`** is now cleared when a pad event arrives (one line in `Battle._input`); the next pointer motion sets
   it again. It also stops edge pan while the pad is in use.

## Task 8: The map in the campaign state

- `CampaignState.map` (a Dictionary, default `CampaignData.MAP.duplicate(true)`) is saved and loaded with the other
  script variables. A START campaign therefore has the fixed map; a save from before it existed has no `map` key, and
  `from_dict` keeps the default, so it loads with the fixed map (no migrate chain; Task 14 builds that).
  `SAVE_VERSION` 5 -> 6 (`SAVE_OLDEST` stays 3).
- `Campaign.map()` returns `state.map`. Readers changed: `campaign/campaign.gd` (`_neighbours`, ground in
  `battle_setup`: `state.map`), `game/campaign_scene.gd` (3 places), `ui/city_screen.gd` (2), `ui/map_screen.gd` (all
  the rest): 30 uses in all. Only `campaign/campaign_state.gd` and `data/` name `CampaignData.MAP` now; tests still
  read the fixed map for their expectations.
- Tests `tests/test_campaign_map.gd` (4, red first: no `map` on the state): START map equals `CampaignData.MAP` and is a
  deep copy; a moved node and an extra road survive a save, and `_neighbours` reads the state's road; a version 5 save
  without `map` loads the fixed map; a grep test that no `.gd` in `campaign game ui view sim data` outside
  `campaign_state.gd` and `campaign_data.gd` contains `CampaignData.MAP.`.
- Test fixes: `SAVE_VERSION` expected 6 (`test_handover`, `test_raise_army`); `test_river_ground_save_unchanged` erases
  `map` before checking the save names no river (the map's node grounds are called "river").
- Scripted campaign before and after, identical (all six `CAMPAIGN*` lines):
  `CAMPAIGN seed=1 turns=81 result=none battles=15 fought=14 calculated=1 cities=0,0,1,1 winner=-1 changes=10 took=humans:5,dead:5 recruited=humans:590,dead:1630`;
  `CAMPAIGN seed=2 turns=81 result=none battles=9 fought=8 calculated=1 cities=0,0,0,1 winner=-1 changes=9 took=humans:5,dead:4 recruited=humans:810,dead:1040`.
- Self-check (`build/sc_t8.log`): `TESTS passed=985 failed=0`, seven battles as before, exit=0.

## Task 9: The generator

`campaign/map_gen.gd` (`MapGen.make(seed, size, factions)`), data in `CampaignData` (one block after `MAP`): `MAP_SIZES`,
`MAP_MIN_GAP` 55, `MAP_STOP_LEN` 120, `MAP_HOME_GAP` 4 / 5 / 6, `MAP_CITY_NAMES`, `NEUTRAL_GARRISON`. Not wired into the
campaign (Task 11).

**How it works** (one attempt; an attempt that breaks a guarantee is dropped and the next draws on from the same
`RandomNumberGenerator`, seeded by `hash("map <seed> <size>")`, never the global one):
1. Rivers first: a drifting line plus two sine swings (at most 40 px sideways), running off both map edges. Two rivers
   run top to bottom in their own thirds, so they never meet; a single river (small) runs either way by seed.
2. Cities by best-candidate sampling (60 random points per city, the one farthest from the cities so far: a Poisson-disc
   approximation), 70 px inside the edge and `MAP_MIN_GAP` from a river; the attempt fails if a city comes closer than
   the size's `city_gap` (170 / 140 / 160).
3. Roads: the cities' Delaunay triangulation (`Geometry2D.triangulate_delaunay`) kept as a relative neighbourhood graph
   (contains the minimum spanning tree, so connected; a subgraph of Delaunay, so no crossings), then the shortest other
   Delaunay edges for a city with fewer than 2 roads (not past 4, not passing another city closer than the gap).
4. Each road crossing a river gets a stop on the crossing, ground `river`; each piece of road (between its ends and
   crossings) longer than `MAP_STOP_LEN` gets one stop halfway. Stops sit exactly on the straight road, so the pieces
   never cross either.
5. Ground: drawn features per size (`MAP_SIZES[size].features`, e.g. large hills 6, forest 6, marsh 3; circles 80-140 px);
   a node inside one takes its ground (the one it lies deepest in), else plain; river stops stay river.
6. Homes: from every city with another city within 2 steps, farthest-point choice on road steps; the set with the
   largest closest pair (then the largest sum) wins; ordered with the farthest pair first. Fails if the closest pair is
   under `MAP_HOME_GAP`.

**What differs from the plan**
- One stop per road longer than `MAP_STOP_LEN` became one per piece between river crossings (a crossing near the middle
  is the road's only stop; a long road with a crossing gets the crossing plus a stop on each long piece).
- "2-4 roads a city": every city has at least 2; the neighbourhood graph itself gave 5 roads to 2 of 2400 medium cities
  and 4 of 4000 large ones (200 seeds); left alone (cutting one could break connection). Not a tested guarantee.
- Bridge or ford is not stored: the river stop's ground is `river`, as on the fixed map; Task 10 can pick the mark by
  `(seed + node) % 2` like `MapScreen.river_marks` seeds its marks. The drawn feature circles are not returned either
  (the plan's return keys); Task 10 draws from the grounds, or `MapGen` can return them if the drawing wants the same
  shapes.
- New in data: `MAP_CITY_NAMES` (24 names, the owner's four placeholders first, shuffled by seed), and `MAP_SIZES` carries
  `name`, `rect`, `city_gap`, `rivers`, `features` besides `cities` and `factions` [min, max, default].
  `NEUTRAL_GARRISON` is a garrison per city size (village / town / city, human troops); Task 11 picks the size by
  distance from the homes.
- `factions` is clamped to the size's range. The map does not depend on the faction count unless the home gap rejects
  an attempt, so the preview (Task 11) usually keeps its map when the count changes.
- "No other faction's city within 3 steps" follows from the home gap (4 or more); the test checks it anyway.

**Evidence**
- `tests/test_map_gen.gd` (6 tests, 4.7 s for the file): 200 seeds per size at the size's most factions (3 / 4 / 6):
  city count, nodes inside the rect, known grounds, distinct names, node gap, valid roads, connected, no two roads
  crossing (`segment_intersects_segment` on every pair not sharing a node), river count, every road / river meeting is a
  river stop at the road's end, every river stop on a river, homes distinct cities, the first two the farthest apart,
  home gap, a neutral city within 2 steps, no other home within 3; every faction count of every size on 5 seeds; same
  seed same Dictionary, other seed other nodes. Red first (no `MapGen`), then green. The checks were shown to bite on
  broken maps (two nodes 10 px apart, three added cross-roads, a doubled home: each fails).
- Timing (`MAPGEN` lines, 20 seeds at the most factions): small 0.7 ms avg / 1.6 max, medium 2.9 / 10.1, large
  16.3 / 51.9 (limit 200).
- Attempts per map over the 200 test seeds: small avg 1.05 max 2, medium 1.83 max 8, large 3.69 max 17 (`TRIES` 100).
  What rejects an attempt (2000 large attempts, 6 factions): city spacing 423, node gap 35 (mostly two crossings of
  roads from one city), home gap 979, kept 563. With 30 candidates a city instead of 60, large needed avg 7.2 max 31.
- One map per size drawn from the output (seed 7, most factions; `build/map_{small,medium,large}.png`, not committed):
  rivers cut the map, every crossing has its stop, homes at the far ends.

## Task 10: Drawing a generated map

`ui/map_screen.gd` draws a map with a `rect` (every `MapGen` map) as a generated one; the fixed hand-made map
(`CampaignData.MAP`, no `rect`) keeps its fixed view. New glyphs in `ui/ink.gd`: `river_line`, `bridge`, `ford`, `marsh`.
`MapGen.make` also returns `features` ({ground, at, radius}, the circles `_grounds` drew from) so the screen draws the
same shapes the grounds came from (the Task 9 notes left that choice open).

**What it does**
- Rivers: each `rivers` line is an ink river (pale wash `RIVER_WIDTH` wide between two wobbled banks, ripple strokes),
  drawn under the roads. `river_lines()` gives them as screen polylines.
- Crossings: `crossings()` gives one mark per river stop: bridge (planked rails) when `(seed + node) % 2 == 0`, else a
  ford (stepping stones), along the road through the stop, across the river. `river_marks()` (the fixed map's short
  river pieces) returns nothing on a generated map, which has whole rivers instead.
- Features: mountains in hills circles, woods in forest circles, reed tufts on a pale wash in marsh circles, scattered
  by the map's seed, clear of roads, rivers, stops, castles (at keep level 2, with room for a banner) and each other.
  Smaller drawings than the fixed map's (11-20 against 16-30): generated roads are dense.
- View: `_origin` and `_zoom` (px per map unit) replace the fixed `MAP_SCALE` offset in `node_pos`; `node_pos_at(p)`
  maps a point. Zoom runs from `ZOOM_MIN` 1.0 (or the zoom at which the map covers the frame, if larger) to `ZOOM_MAX` 1.8,
  and the origin is clamped so the map always covers the frame: the backdrop never shows. Small and medium (1000 x 600)
  open at 1.19, large (1400 x 840) at 1.0. The first view is centred on the home city. Wheel: zoom about the pointer
  (also over a place). A drag on empty map, left or middle button: pan. Focus moving to a place by key (not by the
  pointer) brings it at least `REVEAL_MARGIN` 80 px inside the frame. Mouse and keyboard only (listed in `decisions.md`).
- Everything that moves with the map (the two ink layers, the place buttons, the pins) sits in a plane under a Control
  that clips to the frame (only on a generated map), so a river, a name or a pin never paints over the bar or the panel.
  Decoration is laid out once at the first view and kept in map units; positions follow the map, sizes the zoom.

**What differs from the plan**
- ZOOM_MIN 1.0 (not "fit the whole map"): at the large map's covering zoom 0.85 the labels of two cities 160 units apart
  ran together (5 of 8 seeds failed the label test); at 1.0 and above none does. The whole map is therefore never on
  one screen; the home city is the first view.
- A generated map's pins are not pushed back onto the frame (the fixed map's are): an army in a place that is off the
  frame is off the frame, instead of a banner stuck at the edge covering another place.
- Known limit, not fixed here: `MapGen` keeps cities 70 units from the map edge; at the pan limit a long name
  ("Saint Orrin's Ruin", about 190 px) at the edge loses 5 to 15 px of its end to the frame. A bigger `EDGE` in `MapGen`
  would cure it; left to the main session (it changes Task 9's numbers).
- The parchment stains and the burnt edge are the frame's, they do not move with a pan.

**Evidence**
- `tests/test_map_draw.gd` (8 tests, 8 of 8 green; red first: no `river_lines`, `crossings`, `view_zoom` ...): the
  screen builds for the fixed map and every size on 3 seeds (a button per node, every node inside the map rect); city
  plates do not overlap (3 sizes x 8 seeds); the fixed map's nodes are where they were and it has its two river marks and
  no crossing marks; river lines and crossing marks (one per river stop, bridge or ford by `(seed + node) % 2`, unit
  directions); all three kinds drawn per size, only where the map has such a feature, clear of every node; pan and zoom
  of a large map keep the frame covered (huge pans, zoom out to the floor, zoom in to `ZOOM_MAX`); wheel zooms and a
  middle drag pans through the viewport; focusing every node of a large map leaves it in the frame.
- Fixed map unchanged: `fixed.png` (this branch) and `fixed_before.png` (`phase-6` code, same script) are byte
  identical (`cmp`).
- `--only=map` (all the map screen tests): `TESTS passed=92 failed=0`.
- Timing (headless, large, 4 factions): `open()` 58 ms, one pan step 1.2 ms of layout (drawing is the GPU's).
- Screenshots (`build/shots/t10/`, not committed; each looked at): `small_{1,2,3}`, `medium_{1,2,3}`, `large_{1,2,3}`,
  `fixed`, `fixed_before`, `large_2_zoom_select` (zoom 1.6 with an army selected: the march path, the clip at the frame,
  glyphs scaled). Rivers, bridges, fords and the three kinds read well; the marsh tufts look like dark grass clumps at
  a glance (the pale wash is faint); a city beside a river puts its name over the water (legible, outlined).

## Task 11: Factions and neutral cities; new campaign screen

**What was built.** `Campaign.generated(seed, size, kind, count) -> CampaignState` (`campaign/campaign.gd`): `MapGen.make`,
one faction per home (`faction_kinds(kind, count)`: the person's kind, every other kind once, then rivals from each kind's
`GameData.FACTIONS[k].rivals`, other kinds first), each with its home town (`CampaignData.HOME`: gold, buildings, garrison,
one army with the kind's hero or a captain), every other city neutral: size in thirds by road steps from the nearest home
(village / town / city), garrison from `NEUTRAL_GARRISON`, buildings `NEUTRAL_BUILDINGS`. `CampaignState.add_city` /
`add_army` build the records for both `create` and `generated`. Rival names and colours reach the screens through
`Campaign.faction_name` / `faction_colour` (map screen, town screen, campaign scene); `Campaign.is_human(f)` replaces the
`controller == "human"` reads. A neutral garrison fights as side key `neutral` (the computer plays it, `winner_faction` -1,
`apply_result` returns `winner_side`, the result panel reads it); an empty neutral city is taken on entering.
New screen `game/new_campaign.tscn` (`NewCampaign`): buttons for map size, factions (the size's range), "You play", "New map"
(seed), Start, Back; a `MapPreview` (`ui/map_preview.gd`: rivers, roads, cities, homes in the faction colours) and a legend
of who starts. The main menu's New campaign opens it. Dev: `tests/render_menu_shot.gd --scene=new_campaign [--size= --factions=
--seed= --faction=]`; `tests/render_generated_start_shot.gd` (first turn); `--campaign-shot` with `--map=<size>
[--map-seed=N]` starts a generated map.

**What differs from the plan**
- The preview is a small own drawing, not the map screen's drawing scaled down (Task 10 is rewriting that drawing at the same
  time and it carries names and grounds a preview does not need). It shows what matters for choosing: rivers, roads, homes.
- Ruling 10's seed is shown as "New map (now N)" on the plate that rerolls it; there is no number entry.
- `generated` takes the faction count as a fourth argument (the plan had three); the screen's default is the size's.
- The scripted campaign and `Campaign.create` stay on the fixed map; the faction colours of the fixed map are unchanged.
- Help page "Sieges": one line on unclaimed cities (their garrison fights like an enemy's, stronger the farther from the homes).

**Evidence**
- `tests/test_generated_start.gd` (8 tests): one home and one army a faction, every count of every size (2 to 6 on large) with
  distinct names and colours and the home gap, rivals from the other kinds first, neutral garrisons by size and growing with
  distance, either kind playable, same seed same campaign, a neutral garrison fights (auto-resolve both ways) and an empty
  city is taken, 10 turns with every faction computer-played on small / medium / large with a save round trip.
- `tests/test_new_campaign.gd` (4 tests): defaults, stepping within range and wrapping, left / right keys, preview and Start follow the
  choices, every label and button inside 1280x800 at 18 px or more.
- Screenshots (`build/shots/t11/`, not committed): `new_medium.png` (medium, 3 factions, seed 11), `new_large.png` (large, 6
  factions, seed 4: six legend rows, panels still inside the screen), `first_medium.png` (turn 1 of a generated medium map,
  the army selected: own banner, two computer homes with "about 400" strength flags, grey neutral cities).


## Task 12: The computer on the map

**What was built.** `CampaignAI` (`campaign/campaign_ai.gd`), the same code for every faction; numbers in
`CampaignData.AI` (`threat_odds`, `odds_cap`, `city_value`, `step_power`, `pressure_turn`, `pressure_rate`, `pressure_cap`).
- Every army that is not besieging plans afresh each turn (`_plan`): first `_defend` (an own city threatened, that it reaches
  no later than the foe: ceil(steps / ARMY_MOVES) turns each, it moves first), else `best_target`, else back to its nearest own
  city (where an army with no hero joins the garrison, as before). The plan is written to `army.target` (move_army keeps it
  until arrival), so `target` is the real destination for Task 13; -1 means it holds. It is saved with the army (it already was).
- `best_target(c, faction, from_node, units, hero)`: every city the faction does not own (neutral or any other faction's; the
  person is not preferred, so two computer factions attack each other), only at `attack_odds` or better (`sortie_odds`, which
  now counts the attacker's hero too), score `city_value[size] x min(odds, odds_cap) / (1 + steps) ^ step_power`, and not
  behind a defended foe or neutral city on the road (`_in_the_way`: move_army would stop and fight that one first, and it is
  scored as a target itself). The scheduled sortie (`_sortie`) picks its target with it too.
- A threat (`_threat_steps`) is a foe army within `threat_steps` (2) whose odds against the city as it stands (garrison and
  armies in it, walls) are `threat_odds` (0.5 x 0.5) or better. A threatened city sends no sortie; an army with no hero that
  stands in it stays an army instead of joining the garrison.
- Income pressure: `Campaign.pressure(faction)`, 1 for a person's faction and before turn 15, then `1 + 0.03 x (turn - 14)`
  (linear, not compounded), at most 2; `Campaign.income` multiplies by it (the map's income line shows it for the computer too).
- Help page "The town" (upkeep part): one line on the pressure.
- `tests/scripted_campaign.gd`: `--size=small|medium|large` plays `Campaign.generated(--map-seed (default --seed), size, "humans",
  the size's default factions)` with the campaign generator reseeded from `--seed`; a new `CAMPAIGN_MAP` line (size, map seed,
  factions, turn, winner, cities per faction at turn 30 and at the end, `-1` unclaimed). The troops line's label now says "men
  of each faction".

**What differs from the plan**
- Foe armies near own cities are not targets of their own (Ruling 11 lists them under "defend"): defending is bringing the army
  home (`_defend`) and keeping the garrison; an army is never sent at a moving army. `target` stays a map node of a city.
- "Cost by garrison and distance": the garrison enters through the odds (capped), the distance through `step_power`; there is
  no separate garrison cost.
- New, not in the plan: `_in_the_way` (without it an army planned a far city and died on a neutral town on its road), and
  armies re-plan every turn (an army no longer marches on at a target whose odds fell below `attack_odds`).
- Old tests changed with the rule (`tests/test_campaign_ai.gd`, `tests/test_handover.gd`: the winning Dead army now storms a weak Harrowgate before the hero is back, so Harrowgate gets a strong garrison there): the threatened-garrison test uses the Humans' start army (a
  threat by odds) and adds a weak army at the gate (no threat); the three-steps case stands on node 9; the walled-siege test
  gives Duskhallow a garrison the army may attack; the best-odds test sends from Duskhallow (Vellmoor's road to Harrowgate runs
  through the ruin); the second-army test gives the first army 300 swarm and the ruin to the Dead so it keeps a target; the
  limit test counts raised ids (an idle army now goes home and joins the garrison).
- Tried and dropped: hiring before building up to half the allowed upkeep (a probe at turn 40 of an all-computer medium map showed
  computer factions building keep, wall and stable in every taken village while their garrisons stayed at 0 to 700 men). One
  probe only, the stall below remained, so it was reverted; not measured on the 9 campaigns.

**Evidence**
- `tests/test_campaign_ai_map.gd` (6 tests, medium map seed 5, three factions; red first: no `best_target`, `sortie_odds` took 4
  arguments): a weak near neutral before a far stronger one the army could also take; the garrison and the army stay home under a
  strong foe 2 steps away, a quarter-strength foe does not hold the sortie; the army 2 steps out marches home when a strong foe
  stands 2 steps from home on another road, not for a weak one; faction 1 marches on faction 2's weak home (the person's home is
  no target); `target` survives a save round trip; pressure none at turn 14, 3 % at 15, 30 % at 24, x2 cap, none for a person.
- `--only=campaign`: 149 passed; `upkeep`, `armour`, `generated_start`, `map_panel`, `map_screen`, `campaign_flow`, `help`,
  `no_key_hints`: all passed.
- Self-check (`build/sc_t12.log`): `TESTS passed=1009 failed=0`, seven battles, the campaign line below, exit=0.
- Fixed map, `--seed=1`, before / after (all `CAMPAIGN` lines from `build/t12/r1/fixed.txt`):
  before `CAMPAIGN seed=1 turns=81 result=none battles=15 fought=14 calculated=1 cities=0,0,1,1 winner=-1 changes=10 took=humans:5,dead:5 recruited=humans:590,dead:1630`;
  after `CAMPAIGN seed=1 turns=81 result=none battles=14 fought=13 calculated=1 cities=0,1,1,1 winner=-1 changes=9 took=humans:4,dead:5 recruited=humans:500,dead:3390`.
  Why: the Dead's income pressure from turn 15 (twice the troops hired), armies re-plan and go only at `attack_odds`, and a threat
  is now by odds (a small army at the gate no longer keeps a garrison home). The ruin ends with the Dead.
- Generated maps, `--seed=1 --size=S --map-seed=M` (`CAMPAIGN_MAP` lines; every run exit 0, no SCRIPT ERROR; f0 is the bot's Humans):

| size | map seed | factions | turn | winner | cities at turn 30 (-1 unclaimed) | cities at the end |
|---|---|---|---|---|---|---|
| small | 1 | 2 | 81 | none | -1:2 f0:3 f1:3 | -1:1 f0:4 f1:3 |
| small | 2 | 2 | 81 | none | -1:4 f0:2 f1:2 | -1:2 f0:2 f1:4 |
| small | 3 | 2 | 81 | none | -1:2 f0:3 f1:3 | -1:1 f0:1 f1:6 |
| medium | 1 | 3 | 81 | none | -1:3 f0:2 f1:3 f2:4 | -1:3 f0:2 f1:3 f2:4 |
| medium | 2 | 3 | 81 | none | -1:4 f0:2 f1:3 f2:3 | -1:3 f0:2 f1:3 f2:4 |
| medium | 3 | 3 | 81 | none | -1:5 f0:2 f1:2 f2:3 | -1:3 f0:3 f1:3 f2:3 |
| large | 1 | 4 | 81 | none | -1:6 f0:2 f1:3 f2:3 f3:6 | -1:2 f0:1 f1:5 f2:3 f3:9 |
| large | 2 | 4 | 81 | none | -1:9 f0:2 f1:3 f2:3 f3:3 | -1:8 f0:1 f1:3 f2:3 f3:5 |
| large | 3 | 4 | 17 | f3 (bot lost its home) | - | -1:5 f0:2 f1:3 f2:3 f3:7 |

**Open (for Task 15 and the owner):** 8 of 9 generated campaigns reach the turn limit with no winner and unclaimed cities left;
no faction wins by turn 20 except large map 3, where a computer rival took the bot's home at turn 17 (the bot is not the computer:
it marches every 6 turns at the nearest city). Every size "never ends" in 80 turns. Cause seen in a turn-40 probe: a sortie is
60 % of one garrison, and against neutral towns and cities (160-210 men) or another faction's walled home it stays under
`attack_odds` (odds 0.3 to 0.6), while computer factions of one strength grow at the same pace under pressure; taken villages
stay empty and gather buildings. No `AI` number within reason changes that (the odds are short by a factor of 3 to 5); it needs
an economy or army-gathering rule (armies that join up, building fewer things in villages), which is past Ruling 11. Balance is
the owner's call.


## Task 12b: generated campaigns keep moving

Task 12 left 8 of 9 generated campaigns at turn 81 with no winner and unclaimed cities (see its "Open"). This task is the
army-gathering rule that note asked for.

**What was built.** In `campaign/campaign_ai.gd` and `data/campaign_data.gd`:
- `CampaignAI.muster(c, faction)`: of the faction's cities with barracks >= 1 the one with the largest garrison (the lower index
  on a tie), -1 when none. Buildings that hire troops (barracks, range, stable) and the wall are built only in the muster city
  (`_needed`); `recruit` hires in the muster city first, then in the others (`_recruit_in`). Taken villages no longer fill up
  with buildings while they stay empty.
- An idle army (target -1, no better plan) marches to the muster city (`_plan`); an army with no hero joins the garrison when it
  is home. `_defend` ignores a threatened city with no garrison (the troops gather at the muster instead of standing guard in an
  empty village).
- A sortie (`_sortie`) fills an idle army standing in the chosen city (`_idle_army`) instead of raising a new one, and
  `_sortie_due` no longer requires `_may_raise` (raising is checked where it happens: `can_raise_army`).
- `CampaignData.AI.keep_home` 0.4 -> 0.25: a sortie takes 1 - keep_home of the garrison. Neutral town and city garrisons are
  smaller (`NEUTRAL_GARRISON`: town 100 men, city 100 men, was 160 and 210).
- `Campaign.stats.attacks` ({turn, by, on}) and new fields on the `CAMPAIGN_MAP` line (`neutral_t40`, `neutral_t60`,
  `first_attack`, `changes_after30`, `first_out`) in `tests/scripted_campaign.gd`.

**What differs from the plan**
- (a) Bug found and fixed while building it: `_needed` refused the hiring buildings in every city when the faction had no muster
  (no barracks at all), so a faction that lost its last barracks could never build one again. The guard is now
  `m >= 0 and ci != m`: with no muster any city may build a barracks. Regression test
  `test_ai_wants_a_barracks_when_it_has_no_muster` (generated medium map, faction 1 with the barracks erased; red with the guard
  without `m >= 0`, green with it).
- (b) `tests/scripted_campaign.gd`'s no-troops check fails a faction only when it is alive and empty at two 10-turn samples in a
  row (from turn 20): one sample is a faction rebuilding after its barracks were razed (seen on large map 2, a Dead rival at turn
  20). At the end it skips the person's faction that just lost its home (result loss; seen on medium map 2): it holds a city with
  no troops, that is how it lost.
- Six tests of `tests/test_campaign_ai.gd` encoded the old rules and changed (recruit with the gold, the build order, range and
  stable, the army limit, saving never deadlocks, the first sortie); the builder helper gives city 3 the smaller garrison so
  city 2 is the muster. The army-limit test now counts the faction's armies against `army_limit` (idle armies go home and a new
  one may be raised in their place, so `next_army_id` grows). (c) The update was tried first with two cheap OpenRouter models
  (particle-1, free: token limit; deepseek-v4.1-flash: no edit made), then done by hand.

**Evidence**
- `--only=campaign`: 150 passed, 0 failed (`test_campaign_ai.gd` 42).
- Generated maps, `--seed=1 --size=S --map-seed=M` (`CAMPAIGN_MAP`; f0 is the bot's Humans), against Task 12 (8 of 9 at turn 81
  with no winner):

| size | map seed | winner | turn |
|---|---|---|---|
| small | 1 | f1 | 49 |
| small | 2 | f0 (the bot) | 30 |
| small | 3 | f1 | 49 |
| medium | 1 | f2 | 61 |
| medium | 2 | f1 | 56 |
| medium | 3 | f1 | 64 |
| large | 1 | f3 | 61 |
| large | 2 | f3 | 69 |
| large | 3 | none | 81 (f3 15 cities, f2 4) |

- Unclaimed cities: 0 by turn 40 in 8 of 9 campaigns (large map 1: 1 at turn 40, 0 at turn 60).
- 8 of 9 campaigns now end with a winner before turn 81; the one that does not is a two-faction end game (f3 against f2).

## Task 13: Seeing an attack coming

**What was built.**
- `Campaign.median_strength()`, `Campaign.pips_for(ratio)` (static) and `Campaign.strength_pips(army_id) -> int` (`campaign/campaign.gd`).
  Strength is `AutoResolve.strength(units, hero)` (Lanchester, no field or morale weights). The **median army** is the median of
  the strength of every army on the map now, of every faction (the mean of the middle two when the count is even); a lone
  army is its own median. Pips: the army's strength over the median's, one pip under `CampaignData.PIP_EDGES[0]` and one more at
  each edge reached, edges `[0.35, 0.7, 1.4, 2.8]`: the median army has 3, over 2.8 is 5 (strength is squared in the men: 0.35 is
  0.59 of the median's men, 2.8 is 1.67 times). No army to compare (all empty): ratio 1, 3 pips.
- `Campaign.attack_marks(viewer) -> Array[Dictionary]`: every army of another faction (computer or person: the viewer is any
  faction, never "the" human) with a `target` >= 0 that is not on its own node, whose target is at most
  `CampaignData.ATTACK_WARN_STEPS` (3) road steps from one of the viewer's cities (a target that is the city itself is 0
  steps). Each: `{army, faction, target, city (the target's name, "the road" for a node with none), path, pips, turns}`;
  `path` is `Campaign.path(army node, target)`, the road `move_army` walks; `turns` is `ceil(steps / ARMY_MOVES)`. Sorted by
  turns, then army id. It only reads `target`; the AI is untouched.
- `Campaign.turn_report(viewer) -> Array[String]`: one line per mark, `"<faction> (<pips>) marches on <city>, about N turns"`
  ("about 1 turn" for one).
- `ui/map_screen.gd`: every banner pin (own and foe) gets a small parchment tag under the flag with 1 to 5 ink dots
  (`_draw_pips`); each mark is a red ink arrow along its path (`attack_arrows()`, screen points of the path nodes; the same
  wobble line and arrowhead as the selected army's march, now `_arrow_head`), drawn under the pins. The report is a dismissable
  parchment panel "Marching on you" in the top left of the map frame (`_build_report`, `_show_report`): `open()` shows it
  once for each campaign and turn (`"turn/faction"` key), so a return from a battle or a town does not open it again; Close
  or Esc dismisses it (Esc closes it before it clears a selection). No panel when no army marches on you.
- `ui/campaign_help.gd`: a paragraph on the dots, the arrow and the panel, on the second page, renamed "SIEGES AND MARCHES".
  Dev: `tests/render_map_shot.gd --attack` sends every other faction's first army at the viewer's home from 4 or 5 steps off
  (the first twice the men, the second half), for the shots.

**What differs from the plan**
- The help paragraph is on the sieges page, not the map page: the map page was 16 px too tall for 1280x800 with it
  (`test_the_campaign_help_has_pages_that_fit`).
- `strength_pips` takes an army id (like `army_name` and `can_march`), not the Dictionary.
- A target that is not a city (a person's foe in hot seat may march anywhere) reads "marches on the road"; the computer's
  targets are always cities.
- The report is not repeated on a return to the map within the same turn, and is not saved (it is recomputed on the next `open`).
- `tests/render_map_shot.gd` builds generated maps with `Campaign.generated` (the real generator) instead of the old
  `tests/gen_campaign.gd` helper: that helper repeats the START factions (Humans, Dead, Humans), so a third faction showed as a
  second "Lantern Holds" in the viewer's colour in the attack shot. Edit made by `or-agent` (OpenRouter, particle-1, free),
  checked by the main session; the shot was re-taken and looked at (the rival is now the purple Ashen Choir).

**Evidence**
- `tests/test_attack_marks.gd` (15 tests, red first: no `strength_pips`, `attack_marks`, `PIP_EDGES`; green): pip edges
  (just under and at each), weak (20 men) / median (100) / strong (500) armies give 1 / 3 / 5, median of one and of two armies,
  a hero never lowers the pips; arrow only for a foe army whose target is 3 steps from a viewer city (not 4), none for the
  viewer's own army, an army with no target, or one standing on its target; a third faction counts; the arrow's nodes equal
  `Campaign.path` and the screen's points equal `node_pos` of them; the report line text and its "turn" / "turns", soonest
  first; the panel opens at the turn start, Close shuts it, it stays shut for that turn and opens on the next; none without
  an attack; inside the frame and at 18 px or more. States are `Campaign.generated(5, "medium", "humans", 3)` with armies
  added by `add_army` and `target` set to a city node, as the AI stores it.
- `--only=attack_marks`: `TESTS passed=15 failed=0`; `--only=map`: `passed=98 failed=0`; `--only=help`: `passed=17 failed=0`.
- Screenshots (`build/shots/t13/`, not committed, each looked at): `attack_medium.png` (medium map seed 5, three factions, the
  viewer's Gallowmere with two foe armies marching on it: the Hollow Host with 5 dots (twice the men) from the north, a
  1-dot army from Lanternfall; red arrows along the roads, arrowheads at Gallowmere, the report panel with both lines, "about 2
  turns" and "about 3 turns", the own 160-man army with 3 dots), `fixed.png` (fixed map, turn 1: unchanged but for the 3-dot tag
  under the Humans' banner; no report). Seen: dots and tags read at 1280x800; the report panel covers the top left of the map
  (it can be closed) and may hide a pin there.

## Task 14: Saves across versions

**What was built.**
- `tests/saves/v3.save` to `v6.save`: real save files, one per kept version (`CampaignData.SAVE_OLDEST` 3 to `SAVE_VERSION` 6), each
  written by the game at that version (a detached checkout of the last commit before the next version bump, running the same
  script): a new campaign `Campaign.create(1)` after five rounds, on the person's turn 6.
- `tests/test_save_versions.gd` (3 tests): every version from `SAVE_OLDEST` to `SAVE_VERSION` has its file (so raising the version
  without a new file fails the self-check); each file loads with no error, at turn 6, with cities, armies and a map; each plays
  one turn (turn 7, the person's turn again) and has the fields added since (`leader` on armies, `slots` on cities).
- `tests/make_save_fixture.gd`: dev script that writes `tests/saves/v<SAVE_VERSION>.save`; run it after raising the version.

**What differs from the plan**
- No `SaveGame.migrate(data, from_version)`: every kept version already loads and plays through `CampaignState.from_dict`, which
  gives each field missing in an older save its default (versions 4 `leader`, 5 `slots`, 6 `map`: an old save gets the fixed map).
  A migration step is added when a change cannot be expressed as a default.
- The saves are the binary files the game writes (what a player has on disk), not JSON of the Dictionary: the test loads them
  through the same `SaveGame.load_slot` path as the load menu, with no conversion step that could hide a difference.
- "Too old gives the message, no crash" was already tested (`tests/test_campaign_state.gd::test_old_version_refused`, the load
  menu shows `SaveGame.message("old_version")`); not duplicated.
- `tests/test_save_versions.gd` was written by `or-agent` (OpenRouter, deepseek-v4.1-flash, about $0.002, 33 s; the free model was
  rate-limited upstream) from a brief by the main session, which reviewed it and checked it fails with a save file missing (v4)
  and with a damaged file present.

**Evidence**
- Before the test: a probe on `phase-6` loaded each of v3 to v6 and played a turn (turn 6 to 7) with no error.
- `--only=save_versions`: `TESTS passed=3 failed=0`; with v4.save moved away and a garbage v9.save added: 2 failed, as meant.

## Fix round (Part 2 review): findings 1, 2, 4, 5

Whole-Part-2 review by a fresh `tier-deep` reviewer (2026-11-26): 3 confirmed bugs, 3 smaller findings, nits. Findings 3 and 6
and the map-screen nits: next section. These four were written by `or-agent` (OpenRouter: deepseek-v4.1-flash for 1 and 2,
particle-1 free for 4 and 5; about $0.01 in all) from briefs by the main session, which reviewed every diff and checked that
each new regression test fails without its fix.
- **1. A conquering army stranded in a village** (`CampaignAI._garrison_if_home`): an army with no hero that took an empty
  village merged into its garrison at once, and a garrison without barracks never sends a sortie, so the men stayed there for
  good (large map 3 at turn 81: about 3500 of one faction's men in villages with barracks 0, its muster 505). Now an army joins
  a garrison only in its faction's muster city (any own city while it has none); elsewhere it stays an army and `_plan` sends it
  to the muster. Test `test_a_conquering_army_does_not_stay_in_a_village_without_barracks` (red without the fix: 3 failures).
- **2. Attack warning for a march home** (`Campaign.attack_marks`): `target` is also the muster or an own city, so a foe army
  walking home near your border got a red arrow and "marches on <its own city>". Such a march is skipped now. Test
  `test_no_arrow_for_a_march_to_its_own_city` (red without the fix; it also checks that the same march on an unclaimed city
  still warns).
- **4.** The campaign help's map page names the wheel zoom and drag pan of a generated map.
- **5.** The victory panel said "<faction> now holds every city", false on a generated map where unclaimed cities may remain
  (`_check_over`); now "<faction> has beaten every other faction".
- Nit: `test_pips_follow_the_hero` also asserts that the hero adds strength (its `>=` alone passed with the hero ignored).
- Not fixed, listed for later: `sortie_odds` counts a third faction's besiegers on the node as defenders; `Campaign.generated`
  crashes if `MapGen.make` fails 100 tries (never seen, at most 17); two factions of one kind may share captain names;
  `UNOWNED` is defined three times. Dropped: "a negative map seed always gives fords" (wrong: `-2 % 2 == 0` in GDScript).

**Evidence (scripted campaigns, `--seed=1`, after fix 1)**: every run exit 0, no SCRIPT ERROR.

| map | winner, turn | before fix 1 (Task 12b) |
|---|---|---|
| fixed | f1 (the Dead), 7 | f1, 8 |
| small 1 / 2 / 3 | f1 46 / f0 30 / f1 39 | f1 49 / f0 30 / f1 49 |
| medium 1 / 2 / 3 | f1 38 / f1 26 / f1 35 | f2 61 / f1 56 / f1 64 |
| large 1 / 2 / 3 | f3 61 / f3 60 / f2 50 | f3 61 / f3 69 / none, 81 |

9 of 9 generated campaigns end with a winner (was 8). Campaigns are shorter: the freed men fight. The computer beats the
scripted bot (f0) in 8 of 9 and on the fixed map at turn 7; the bot hoards gold and marches every 6 turns, so this says the
computer is hard on a passive player, not how a person fares. Balance is the owner's call (his play task).

## Fix round (Part 2 review): findings 3 and 6

**Finding 3, rival factions in battle.** `Campaign._base_setup` now puts `name` and `colour` on each `BattleSetup` side from
`faction_name(f)` / `faction_colour(f)` (a rival's own; "Unclaimed" and `CampaignData.UNOWNED` for an unclaimed city, as on the
map). `BattleSim` copies them to `SimSide.title` / `colour` (data only). `Battle.start` uses a side's colour when it has one,
`BattleHud._faction_name` its name (top bar, result head, result lines); a side without them (presets, quick battles) is named
and coloured by its kind exactly as before, including "<name> 1 / 2" for two sides of one kind. Test `tests/test_rival_names.gd`
(generated campaign seed 5, three factions: 1 the Dead, 2 the Ashen Choir, both Dead-kind): setup, HUD names, view colours, top
bar, result text, an unclaimed siege garrison, and the skirmish preset keeping its kind's names. Red first (4 of 5 checks failed),
green after. Picture: a scripted Hollow Host against Ashen Choir battle shows "The Hollow Host 40 | The Ashen Choir 30" with the
Choir's purple, where by the code it read "The Hollow Host 1 / 2" in the side colours blue and red.

**Finding 6, map redraw.** `MapScreen._sync_marks` (called from `refresh()`) works out `Campaign.attack_marks` and every army's
pips (one median for all) once; `_draw_top` and `attack_arrows()` read `_marks` and `pips_of`. Pan and zoom still map the cached
node paths to the screen at draw time. Measured with a scratch script (large map, seed 5, 7 factions, 9 armies, 8 marks, headless
debug build, mean of 20): what one top-layer redraw computed, `attack_arrows()` plus a `strength_pips` per army, took 1.18 ms
before and 0.021 ms after (about 56 times less); `refresh()`, which now pays it once, takes 3.8 ms (2.8 ms before). The review's
9 to 11 ms was not reproduced on this machine; the saving is in proportion either way.

**Map-screen nits.** (a) `open()` centres a generated map on the home only the first time it opens a given campaign
(`_centred_on`), so a view panned or zoomed before a battle or a town visit is kept. (b) `_place_feature_decoration` skips a
feature whose ground kind has no picture instead of indexing a fixed dictionary. (c) A shared pin (more than `RING_MAX` armies of
a faction on a place) draws the pips of the strongest army under it (`pin_pips`). Tests: `tests/test_map_view_keep.gd` (the
reopen test fails without the `_centred_on` check); `tests/test_attack_marks.gd` unchanged and green.

Picture: `render_map_shot.gd --size=medium --seed=5 --factions=3 --attack` at 1280x800: red arrows along the roads into
Gallowmere, the "Marching on you" report, the blue banner with its pips, the purple Ashen Choir banner with one pip.
