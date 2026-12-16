# Phase C: the owner's playtest fixes and the UI pass — implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or
> superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** everything the owner asked for on 2026-11-17 (`docs/owner/user_task.md` tasks 17, 18, 19, 20): calmer morale, the
Dead crumble instead of running, longer bows with a close-range melee, ladders that Charge uses and that open the
gate from inside, stair doors to the wall-top, a clear ladder count and a warning before leaving a siege, auto-resolve
for every battle, and the ten UI fixes of `docs/plans/ui-design-pass.md` in its order.

**Architecture:** rules stay in `sim/` and `campaign/` with their numbers in `data/`; the UI work adds one shared
`UnitCard` control and one `CommandBar` in `ui/`, used by the battle HUD, the pre-battle and result panels, the garrison
screen and the map side panel. The view only reads the sim. Gameplay tasks 1-5 come first because they change rules the
UI then shows; UI tasks 6-12 follow the design pass order.

**Tech Stack:** Godot 4.7 GDScript, no addons. Before any new engine API read `docs/engine-reference/godot/` and the
project skills `game-ui-ux` and `godot-ui-control` (`.claude/skills/`).

**Spec:** the owner's comments in `docs/owner/user_task.md` tasks 17, 18, 19 and 20 (verbatim, 2026-11-17) and
`docs/plans/ui-design-pass.md` (style guide and fixes 1-10). Code locations below were mapped on `main` at `d42cc53`.

## Global Constraints

- Layers: `game/` drives `campaign/`, `sim/`, `view/`; `view/` and `ui/` read the sim and never write it. The sim stays on
  a flat 2D plane, deterministic from the seed, fixed 30 Hz step, no drawing code.
- Balance numbers only in `data/` (`GameData`, `CampaignData`). Units are data: no unit key (`archer`, `ghoul`) and no
  faction key (`dead`) in rule code; read a field of the unit block.
- No "player"/"enemy" kinds; the computer must be able to play every faction with the same rules.
- Help pages (`BattleHud.help_pages()`), terrain `desc` and campaign help change in the same commit as their rule.
- New controls are mouse and keyboard only, each listed under "Gamepad deferred to phase 11" in `docs/decisions.md`.
  Existing pad bindings keep working. No key or pad labels in visible text (`tests/test_no_key_hints.gd`); a
  **tooltip** may name the key (owner asked "what are their hotkeys").
- Text 18 px or more at 1280x800; style guide colours and shapes from `docs/plans/ui-design-pass.md` (parchment for
  information, iron plates for actions, gold for focus only, red for danger).
- Frame rate and step cost: before Task 1 record `godot --headless --path . -s tests/scripted_battle.gd -- --preset=field --seed=1 --size=1.99 --profile`
  (`step_avg`) in `docs/plans/phase-c-notes.md`; no task adds more than 10 % to it.
- `tests/auto_resolve_check.gd` stays at `AUTO agree >= 20/24` and `AUTO_HOLDOUT agree >= 28/32`;
  `tests/siege_balance.gd` meets its targets (`docs/decisions.md` "Siege balance"). Tasks 1-4 change fought results:
  each one runs the check it touches and records the numbers in the notes; if a target fails, the task re-fits the
  matching `CampaignData.AUTO_*` / siege numbers before it is done.
- `tools/selfcheck.sh` exit 0 at the end of every task; anything visible gets a 1280x800 screenshot before and after,
  looked at by the main session.
- Branch `phase-c` in worktree `.claude/worktrees/phase-c`; never touch the main checkout. Plan and amendments are also
  committed on `main` (cherry-pick). `docs/plans/phase-c-notes.md` records per task what differs from this plan.

## Rulings (planner)

1. **Morale −35 %** (owner: "at least 30-40 percent"): one knob `GameData.MORALE.loss_scale = 0.65`, applied to every
   loss (in `BattleSim._shake` and to the outnumber drain in `_morale_step`); gains unchanged.
2. **The Dead crumble** (owner 19a): a unit block field `breaks` = `"rout"` (default when missing) or `"crumble"`; every
   Dead troop gets `"crumble"`. At morale 0 a crumbling unit does not run: it keeps its order and fights, but loses
   `GameData.MORALE.crumble_rate = 0.04` of its max hp per second until its morale is back above `waver_at`. The battle's
   end rule counts crumbling units as fighting. Auto-resolve treats them like units with morale (no change needed if it
   reads `morale`; check).
3. **A rallied unit takes its group's current order** (owner 19e), not its old Hold point.
4. **Rivers on the campaign map** (owner 19b "yes"): on today's map the roads already cross only at the two river stops,
   so nothing is built; the rule "armies cross rivers only at bridges and fords" is written into `docs/plan.md` phase 6.
   **No siege morale** (19c "no"): nothing to do.
5. **Bows reach 1.5 x**: hunter 12.5 → 19, archer 15.5 → 23, Hexer 11.5 → 17; towers unchanged. New unit fields
   `min_reach` (4.0 for every unit with `reach >= RANGED_REACH`) and `melee_dmg` (0.4 x its `dmg`, written per unit): a
   ranged unit whose target is within `min_reach + target.radius` hits with `melee_dmg` as a melee hit (flank and rear
   rules apply, no charge). Field arena unchanged.
6. **Charge in a siege uses ladders** (owner 17 "does the infantry automatically use them when pressing charge"): a
   free (charging) attacking inf or hero unit goes to the nearer of the gate and the nearest ladder foot with a free
   place, whoever controls the side; `_ladder_for` no longer waits for the gate to fall.
7. **Climbers open the gate** (owner 18, answer 1): attackers who went down into the town (`_go_down`) and have no
   nearer foe walk to the inner gate point; when `GameData.GATE_OPENERS = 6` of them stand within `GATE_OPEN_R` of it for
   `GameData.GATE_OPEN_TIME = 5.0` s with no defender within the same radius, the gate opens for good (same effect as a
   break: nav unblocked, event `"gate_opened"`, the view shows it open). Defenders standing there stop it.
8. **Stair doors** (owner 17 "below the walls there should be doors where units can go to climb up the wall"): each city
   layout gets stair doors on the town side of the wall (`CityLayouts.stair_spots(size) -> Array[Vector2]`, two per wall
   stretch between towers, at least 2). A defender band ordered to a point on the wall-top during the battle walks to
   the nearest door, climbs in `GameData.STAIR_TIME = 3.0` s, and takes wall spots nearest the point; an order to the
   ground brings it down through the nearest door. Teleporting at deployment stays. Attackers on the wall go down by the
   nearest door instead of the ladder spot. The city kit draws a door arch at each spot.
9. **Auto-resolve for every battle** (owner 19d "auto-resolve should work in sieges"): it already resolves sieges, but
   the button only showed at odds >= 3. The pre-battle panel now always offers Auto-resolve. `AUTO_RESOLVE_ODDS` stays,
   used only by `tests/scripted_campaign.gd`'s bot.
10. **Ladder count** (owner 17 "don't see how long or how to create ladders"): the ladder chip shows `built / needed`
    and its tooltip and the siege line show `+X per turn, next in N turns` from a new `Campaign.ladder_eta(city)`.
11. **Leaving a siege asks first** (owner 17): moving the last besieging army off the node opens "Leave the siege of X?
    The ladders built are lost." with Leave / Stay. One confirm dialog in `MapScreen` takes title and text (the End-turn
    confirm uses it too).

## Review Focus

1. **A crumbling unit that never recovers** must die in finite time and the battle must end: test a lone Dead unit at
   morale 0 under fire ends the battle (`test_crumble_ends`).
2. **Gate opened while the gate is already broken** or by defenders' own climbers: no double event, only attackers open
   it (`test_gate_open_only_attackers`).
3. **Stair door order with every door cut off** (attackers standing on the door): the band waits at the door, no
   teleport through foes (`test_stair_blocked`).
4. **Unit cards with 4-digit counts and 9 control groups**: the command bar fits 1280 px without overlap
   (`test_command_bar_fits`).
5. **Old saves**: no campaign state field changes in this phase; if one is needed, bump `CampaignData.SAVE_VERSION` and
   keep the load test for the old version.

## Task order and routing

| Task | What | Tier |
|---|---|---|
| 0 | Worktree, baseline numbers (main session) | main |
| 1 | Morale: −35 %, Dead crumble, rally takes the current order | tier-careful |
| 2 | Bows: longer reach, minimum reach with a weak melee | tier-careful |
| 3 | Siege: Charge uses ladders, climbers open the gate | tier-deep |
| 4 | Stair doors to the wall-top | tier-deep |
| 5 | Campaign: ladder ETA, leave-siege confirm, auto-resolve always | tier-standard |
| 6 | UnitCard and the battle command bar (UI fix 1) | tier-deep |
| 7 | Battle top bar (UI fix 2) | tier-standard |
| 8 | Banners over bands (UI fix 3) | tier-careful |
| 9 | Pre-battle and result panels with cards (UI fix 4) | tier-careful |
| 10 | Garrison and recruits as card strips (UI fix 5) | tier-careful |
| 11 | Map side panel with words, map top bar (UI fix 6) | tier-careful |
| 12 | Help as a table, menu backdrop, town labels, deploy hint (UI fixes 7-10) | tier-standard |
| 13 | Close: whole-branch review, checks, docs, owner playtest task, merge (main session) | main |

Each task: tests first, `tools/selfcheck.sh` exit 0, screenshots for anything visible, notes section, one commit.

---

### Task 1: Morale −35 %, the Dead crumble, rally takes the current order

**Files:** `data/game_data.gd` (`MORALE` :218-238, Dead unit blocks), `sim/battle_sim.gd` (`_shake` :1108,
`_morale_step` :1139, `_rout` :1169, `_rout_think` :1181, end rule), `sim/sim_unit.gd` (`from_data` :60-65, new
`crumbling: bool`), `ui/battle_hud.gd` (help page on morale), `campaign/auto_resolve.gd` (only if it must read `breaks`).
Test: `tests/test_morale.gd`.

**Interfaces:** Produces `SimUnit.crumbling: bool`, unit field `breaks: String`, `MORALE.loss_scale`,
`MORALE.crumble_rate`. `BattleSim.morale_marks` reports a crumbling unit like a routed one (red) so the view needs no
change.

- [ ] Tests: `test_loss_scale` (a flank hit costs `flank_hit * 0.65`); `test_dead_crumble` (a Dead unit at 0 morale has
  `crumbling` true, `routed` false, keeps its order, loses `crumble_rate * max_hp` per second, stops crumbling above
  `waver_at`); `test_crumble_ends` (Review Focus 1); `test_rally_current_order` (a unit routs, its group gets Charge,
  it rallies: its order is Charge, not the old Hold).
- [ ] Run them: they fail.
- [ ] Implement Rulings 1-3. A rallied unit copies the order of its band's living members; when its band has none
  left, it joins its class band (`_join_class_band`).
- [ ] Help page morale text: the Dead do not run, they crumble; the numbers from `GameData`.
- [ ] `tests/auto_resolve_check.gd`: record AUTO / AUTO_HOLDOUT in notes; re-fit `AUTO_MORALE_POWER` if under target.
- [ ] Selfcheck, notes, commit `feat: calmer morale, the Dead crumble, a rallied unit takes the current order`.

### Task 2: Bows reach further, close foes get a weak melee

**Files:** `data/game_data.gd` (hunter :50-66, archer :67-80, Hexer :142-155; new `min_reach`, `melee_dmg`),
`sim/sim_unit.gd` (`from_data`), `sim/battle_sim.gd` (`_update` :897-962 shoot/melee choice), `sim/combat.gd` (melee hit
for a ranged attacker), `sim/side_ai.gd` (`RANGE_FRACTION` use: still 0.8 of the new reach), `ui/battle_hud.gd` help.
Test: `tests/test_ranged.gd` (new).

- [ ] Tests: `test_reach_values` (19 / 23 / 17 from `GameData`); `test_min_reach_melee` (a foe at 2 m gets `melee_dmg`
  and the flank rule applies); `test_shoot_beyond_min` (a foe at 10 m is shot with `dmg`).
- [ ] Run: fail. Implement Ruling 5. Range rings (Space) show the new reach without change (check the screenshot).
- [ ] `tests/siege_balance.gd` and `tests/auto_resolve_check.gd`: record numbers; re-fit if a target fails.
- [ ] Selfcheck, screenshot `_ranges.png`, notes, commit `feat: longer bow reach, weak melee inside the minimum reach`.

### Task 3: Charge uses ladders; climbers open the gate from inside

**Files:** `sim/battle_sim.gd` (`_ladder_for` :1329-1338, free-mode targeting :1750-1759, `_go_down` :1385, gate break
:1090-1093 factored into one `_open_gate(cause: String)`), `data/game_data.gd` (`GATE_OPENERS`, `GATE_OPEN_TIME`),
`data/city_layouts.gd` (inner gate point `gate_inside(size) -> Vector2`), `view/battle_view.gd` / `view/city_view.gd`
(an opened gate is drawn open), `ui/battle_hud.gd` (siege help page). Test: `tests/test_ladders.gd` (or the existing
siege test file).

**Interfaces:** Produces `BattleSim._open_gate(cause)` (events `"gate_break"` / `"gate_opened"`), `gate_open()` true
for good once opened, `CityLayouts.gate_inside(size)`.

- [ ] Tests: `test_charge_takes_ladder` (an attacking inf unit on Charge nearer a free ladder foot than the gate
  climbs while the gate stands); `test_climbers_open_gate` (6 attackers inside at the gate point, no defender: after
  5 s the gate is open, nav unblocked, one `"gate_opened"` event); `test_defender_stops_opening` (one defender within
  `GATE_OPEN_R`: stays shut); `test_gate_open_only_attackers` (Review Focus 2).
- [ ] Run: fail. Implement Rulings 6-7, for both sides alike (the computer's attack uses it with no `side_ai` change
  unless siege balance needs one).
- [ ] `tests/siege_balance.gd`: record; the targets must hold (re-fit `LADDER_GUARDS` / `CLIMB_*` if not).
  `tests/auto_resolve_check.gd`: record.
- [ ] Siege help page: how ladders work (Charge or a Hold near a ladder foot climbs; climbers in the town open the
  gate). Screenshot a siege with ladders (`render_battle_shot.gd --preset=siege --ladders=2 --watch --focus=200,80 --distance=70 --seconds=60`).
- [ ] Selfcheck, notes, commit `feat: Charge uses ladders, climbers open the gate from inside`.

### Task 4: Stair doors to the wall-top

**Files:** `data/city_layouts.gd` (`stair_spots(size) -> Array[Vector2]`), `data/game_data.gd` (`STAIR_TIME`),
`sim/battle_sim.gd` (orders to a wall-top point for defender inf/rng bands: walk to door, climb, `_put_on_wall` at
the nearest spots; orders to the ground: `_take_off_wall` through the nearest door; `_go_down` uses doors; `group_ids`
lets wall-top bands take orders again), `game/battle.gd` (a right-click or right-drag on the wall-top is a wall order),
`tools/blender/city.py` + `assets/models/city/door.glb` (a door arch), `view/city_view.gd` (place doors),
`ui/battle_hud.gd` (siege help). Test: `tests/test_stairs.gd` (new).

- [ ] Tests: `test_stair_spots` (each layout has >= 2, all on the town side within 3 m of the wall);
  `test_order_up_stairs` (a defender band ordered onto the wall reaches the door, is on the wall after `STAIR_TIME`, at
  spots nearest the point); `test_order_down_stairs`; `test_stair_blocked` (Review Focus 3).
- [ ] Run: fail. Implement Ruling 8. Deployment teleport unchanged.
- [ ] `blender -b -P tools/blender/city.py`; screenshot the town with doors (siege shot as in Task 3).
- [ ] `tests/siege_balance.gd`: record. Selfcheck, notes, commit `feat: stair doors take defenders up and down the wall`.

### Task 5: Campaign: ladder ETA, leave-siege confirm, auto-resolve always

**Files:** `campaign/campaign.gd` (`ladder_eta(city: String) -> Dictionary` {`per_turn`: float, `turns`: int, -1 when
none are built any more}, next to `ladders` :354), `ui/map_screen.gd` (`_siege_chips` :1045-1081 text and tooltip;
`_build_confirm` :461-486 takes `title, text, yes, no`; `_move_selected` :705-722 asks when the move ends the siege),
`game/campaign_scene.gd` (`_show_battle_panel` :168-184: Auto-resolve always), `ui/campaign_help.gd`.
Tests: `tests/test_campaign_siege.gd` (or the existing siege campaign test), `tests/test_handover.gd`.

- [ ] Tests: `test_ladder_eta` (230 besiegers, `LADDER_POINTS 0.02`, `LADDER_COST 10`: per_turn and turns match the
  formula used by `_siege_round`); `test_leave_siege_confirm` (moving the only besieger off asks, Stay keeps the
  siege, Leave clears it; a second army staying keeps the siege without asking); `test_auto_resolve_offered` (odds 1.0
  battle: the button is shown, field and siege).
- [ ] Run: fail. Implement Rulings 9-11. Campaign help: how ladders come, what leaving does.
- [ ] Screenshots `c_siege_waiting.png`, the confirm, the pre-battle panel. Selfcheck, notes, commit
  `feat: ladder count per turn, confirm before leaving a siege, auto-resolve for every battle`.

### Task 6: UnitCard and the battle command bar (UI fix 1)

**Files:** new `ui/unit_card.gd`, new `ui/command_bar.gd`, `ui/ink_icons.gd` (new kinds `hold`, `follow`, `charge`,
`halt`, `shape_line`, `shape_wall`, `shape_loose`, `war_cry`), `ui/battle_hud.gd` (remove the left order list `_menu`
:50-65 and the group chips `_slots` :66-80; keep `menu_commands()` only if tests need it), `game/battle.gd` (connect the
bar to the same handlers as `_unhandled_input` :249-313). Tests: `tests/test_command_bar.gd` (new), existing HUD tests
updated.

**Interfaces:** Produces
`class_name UnitCard extends Button` — `set_troop(icon: String, count: int, strength: float, state: int, colour: Color)`
(state 0 steady, 1 wavering, 2 routed/crumbling; strength 0..1 = living / start), 72 x 96 px, ink icon from
`GameData.UNITS[k].icon`, count 20 px, strength bar, border amber/red by state, gold when selected; and
`class_name CommandBar extends Control` — signals `group_pressed(slot: int, add: bool)`,
`order_pressed(action: StringName)`; `refresh(groups: Array[Dictionary])` where each dict is
`{slot, icon, count, strength, state, selected}`. Order plates are 56 px squares with the ink icon and
`tooltip_text = "<order name> (<key>)"` from `UiTheme.key_name(action)`. Formation plates are disabled unless held
troops are selected (as the F5-F7 rule).

- [ ] Tests: `test_card_states` (colours per state, count text); `test_bar_orders` (pressing each order plate calls the
  same `Battle` path as its action: Hold sets HOLD on the selection, shapes call `set_shape`); `test_bar_groups`
  (click selects, Shift adds); `test_command_bar_fits` (Review Focus 4: 9 groups with "1999" fit in 1280 px).
- [ ] Run: fail. Implement. Bottom centre bar: cards row, order plates row above. War cry plate shows its cooldown.
- [ ] Screenshots `b_15s.png`, `b_groups.png`, a tooltip shot; look at them. Selfcheck, notes, commit
  `feat: battle command bar with unit cards and order icons`.

### Task 7: Battle top bar (UI fix 2)

**Files:** `ui/battle_hud.gd` (`_status` :48-49, `status_text_now` :352-377, `siege_text` :382-400). Test: HUD tests.

- [ ] Top bar on an iron plate: each side's faction name, colour swatch and living count; a strength-balance bar
  between them (living strength share); time; Captain health; war cry state as an icon with cooldown. Siege line moves
  into it. Faction display name, not the key (open item from Task 17 of phase A).
- [ ] Tests: `test_top_bar_text` (both names and counts, balance share = living ratio). Screenshots on bright ground
  (`--ground=plain`) and a siege. Selfcheck, notes, commit `feat: battle top bar`.

### Task 8: Banners over bands (UI fix 3)

**Files:** `view/battle_view.gd` (replace `set_morale_marks` :238 chevrons with band banners; keep
`morale_marker_count` or its test equivalent), `view/unit_renderer.gd` (selection rings :110-131 off for bands that have a
banner; keep them for single units such as the Captain), `game/battle.gd` (feed band list). Test:
`tests/test_battle_scene.gd` additions.

- [ ] One banner per band (sim bands, both sides): a `Sprite3D` billboard above the band centre with the troop ink icon
  on the faction colour (textures drawn once per icon and colour into an `ImageTexture`); amber edge when wavering, red
  when routed or crumbling, gold when selected. Hidden when the band has no living unit.
- [ ] Tests: banner count equals living band count; selected band banner is gold; no rings under banner bands.
- [ ] Perf: the Task 0 `--profile` line plus `tools/perf_game.sh` not runnable here (owner); headless step cost only.
  Screenshots `b_15s.png`, a rout. Selfcheck, notes, commit `feat: band banners replace selection rings`.

### Task 9: Pre-battle and result panels with unit cards (UI fix 4)

**Files:** `game/campaign_scene.gd` (`_battle_info` :131-165, `_show_battle_panel` :168-184, `_show_summary` :210-239,
`_build_flow` :328-353). Test: `tests/test_handover.gd` or a new `tests/test_battle_panel.gd`.

- [ ] Both armies as rows of `UnitCard` (one per troop type, count), a strength-balance bar from `Campaign.odds()`,
  the ground icon (`InkIcons` plain/hills/forest/marsh/river); buttons Fight and Auto-resolve. The result panel shows
  each card with its losses ("-120") and the outcome heading (gold victory, blood defeat).
- [ ] Tests: cards match the troop counts of both sides; the result losses equal start minus end. Screenshots
  `c_battle.png`, a result. Selfcheck, notes, commit `feat: battle preview and result with unit cards`.

### Task 10: Garrison and recruits as card strips (UI fix 5)

**Files:** `ui/city_screen.gd` (`_build_panel` :611-627, `_build_panel_body` :628-682, `_add_troop_row` :683-705,
`_update_panel` :716-742, handlers :743-768). Test: the existing city screen test.

- [ ] Top: recruit cards with price (coin icon); left strip garrison cards, right strip army cards; click a card moves
  10 to the other side, Shift-click moves all; a small Promote plate on a card that can be promoted, price in its
  tooltip. Same handlers as today (no rule change).
- [ ] Tests: click moves 10, Shift moves all, recruit adds 10 and costs the price; layout fits 1280 x 800.
  Screenshot `c_city_panel.png`. Selfcheck, notes, commit `feat: garrison and recruit card strips`.

### Task 11: Map side panel with words, map top bar (UI fix 6)

**Files:** `ui/map_screen.gd` (`_build` :245-252 top bar, `bar_text` :122, `_build_panel` :312-380, `_update_panel`
:932-1007, `_siege_chips`, `_army_block` :1086, `_troop_chips` :1031), `ui/city_screen.gd` top bar :297-302.
Test: the existing map screen tests.

- [ ] Side panel sections with small headings (Army, Garrison, Buildings, Siege); troops as small `UnitCard`s (48 x
  64 variant: `UnitCard.compact = true`); a building shows "level / max" beside its drawing. Top bar on an iron plate:
  faction, turn, gold and income with icons; Help plate in the top bar; the map grows into the freed bottom strip.
  Long names ("Saint Orrin's Ruin") and 4-digit gold fit.
- [ ] Tests: headings present per case (own city, enemy city, army, siege); nothing outside 1280 x 800.
  Screenshots `c_map.png`, `c_siege_ready.png`, `c_city.png`. Selfcheck, notes, commit `feat: map side panel with words and a top bar`.

### Task 12: Help table, menu backdrop, town labels, deploy hint (UI fixes 7-10)

**Files:** `ui/battle_hud.gd` (`help_pages()` :433-491 and the field/siege help: controls as a two-column table, one
page per group Camera / Select / Orders / Formations / Captain, then the rules pages), `game/main_menu.gd` :28-31 and
`game/quick_battle.gd` :64-67 (a `TextureRect` backdrop `assets/ui/backdrop.png`, rendered once with
`tests/render_battle_shot.gd` and darkened, plus a vignette; quick battle shows the focused preset's text in a side
panel), `ui/city_screen.gd` `_add_place` :324-371 (labels never overlap: push a label down when its rect meets an
earlier one; buildings drawn larger to fill the plan), `ui/battle_hud.gd` `show_deploy` :233-247 (one line: "Drag to
place a group; start when ready", gone after the first drag).
Tests: help pages fit 1280 x 800 and list every action in `Controls`; town labels of all three sizes do not
overlap; the backdrop file exists and loads.

- [ ] Implement all four; screenshots of help pages, main menu, quick battle, town of each size, deploy.
- [ ] Selfcheck, notes, commit `feat: help table, menu backdrop, town labels, deploy hint`.

### Task 13: Close (main session)

- [ ] Whole-branch review (fresh reviewer, tier-deep), fix wave.
- [ ] `tests/auto_resolve_check.gd`, `tests/siege_balance.gd`, profile line against Task 0; numbers into
  `docs/decisions.md` ("Phase C").
- [ ] Docs: `CLAUDE.md` (new files `ui/unit_card.gd`, `ui/command_bar.gd`, rules), `docs/design.md` (morale, the Dead,
  bows, ladders, stairs), `docs/plan.md` status row and phase 6 river rule, "Gamepad deferred to phase 11" entries
  (command bar, card clicks, wall orders, confirm dialog).
- [ ] Owner tasks: move 17, 18, 19, 20 with their comments to `docs/owner/user_task_finished.md` (where each went); add one
  playtest task for phase C.
- [ ] Merge `phase-c` into `main`, `godot --headless --path . --import`, selfcheck on `main`, commit, handoff.
