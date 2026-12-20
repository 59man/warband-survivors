# Phase 9 Part 1: UI overhaul — implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or
> superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** the campaign is playable with Total War clicks and a full-screen map, the battle HUD is one card bar with
model pictures and a minimap, and the game fits any resolution without setup.

**Architecture:** `Settings` grows display fields and `apply(window)`; a new Options screen edits them. The map
screen loses its fixed rects and side panel: the map SubViewport fills the window, panels anchor to edges and
corners. A shared `Minimap` Control draws from data (no second camera). Unit pictures are PNGs rendered from the
models by a tool and read by `UnitCard`. Tips are data in one table, seen keys saved in the settings file.

**Tech Stack:** Godot 4.7, GDScript, no addons. Window API: `DisplayServer.window_set_mode` (`WINDOW_MODE_FULLSCREEN`
is borderless, `WINDOW_MODE_EXCLUSIVE_FULLSCREEN` exclusive, `WINDOW_MODE_WINDOWED`), `window_set_current_screen`,
`screen_get_size`, `Engine.max_fps`, `Window.content_scale_factor`, `Viewport.scaling_3d_scale`,
`DisplayServer.window_set_vsync_mode` (checked against the 4.7 docs, 2026-12-17).

**Spec:** `docs/plans/phase-9-ui-design.md` (approved 2026-12-17, all proposals stand); pictures
`docs/mockups/ui_overhaul_2026-12-17/`; owner answers `docs/plans/phase-9-owner-answers.md` "UI round 3".

## Global Constraints

- Base layout 1280x800, `canvas_items` / `expand` (unchanged in `project.godot`); text readable at 1280x800.
- Panels anchor to edges and corners; on wide screens only the map / battlefield widens.
- `view/` and `ui/` read the sim and campaign, never write them; orders go through the existing paths
  (`Campaign.plan` / `move_army` / `attack_army`, `Battle.run_order`).
- Data-driven: no code per troop, hero or faction (pictures by key, faction resources from `CampaignData.economy`).
- Mouse and keyboard only for new controls; each one listed under "Gamepad deferred to phase 11" in
  `docs/decisions.md`; existing pad bindings keep working.
- No key or pad labels beside buttons (memory "Game UI: no key hints"); names and one line of use on hover.
- Help text (`battle_hud.gd` `help_tables`, `campaign_help.gd` `pages`) changes in the same task as the rule it describes.
- Agents: `oc-agent` (free model) writes each task first from this task's text verbatim, in its own worktree off
  `phase-9`; fallback a Claude `tier-careful` agent. Only `--only=<file part>` tests while working; one full
  `tools/selfcheck_logged.sh` on `phase-9` after all tasks merge.

## Review Focus

1. A saved resolution or monitor that no longer exists (Steam Deck, unplugged screen) falls back to the native size of
   screen 0, never a window off screen. Test in Task 1.
2. Right click with nothing selected does nothing; right click on own ground with an army that has no moves left plans
   nothing and shows the reason, never marches. Tests in Task 2.
3. An army whose `hero` is "" draws the faction's base troop model, no error. Test in Task 4.
4. The horde and the Cult: the army panel shows Encamp / Raid / Open camp for a horde army and Place converts where it
   applies, from the same checks the old side panel used (`Campaign.is_horde`, `can_build_camp`, `converts_of`).
   Test in Task 3.
5. A battle with 20 regiments plus waiting ones fits the one card bar at 1280 wide (cards shrink, then wrap to a
   second row) and never covers the minimap or the Captain card. Test in Task 6.

---

### Task 1: display settings and the Options screen

**Files:**
- Modify: `game/settings.gd` (display fields, `apply`, first-start defaults)
- Create: `game/options_screen.gd` (`class_name OptionsScreen extends Control`, built in code like `MainMenu`)
- Modify: `game/main_menu.gd` (an "Options" button opens it; the battle size button moves into it as a row)
- Modify: `game/campaign_scene.gd`, `game/battle.gd` (the game menu gets "Options"; remove the vsync-off dev line at
  `battle.gd:116` unless a `--perf` flag is given)
- Test: `tests/test_display_settings.gd`

**Interfaces:**
- Produces: `Settings` static vars `window_mode: int` (DisplayServer mode), `resolution: Vector2i` ((0,0) = native),
  `monitor: int`, `max_fps: int` (0 = monitor rate), `ui_scale: float` (0.0 = auto), `render_scale: float` (1.0),
  `vsync: bool`, `tips: bool`, `hover_names: bool`, `seen_tips: PackedStringArray`; `static func apply(w: Window)`;
  `static func auto_ui_scale(screen: Vector2i) -> float` (= screen.y / 800.0 clamped to 1.0..2.5);
  `static func effective_resolution() -> Vector2i` (falls back to `DisplayServer.screen_get_size(0)` when
  `resolution` is (0,0) or larger than the chosen screen, or `monitor >= screen_get_count()`).
  ConfigFile sections "game" (battle_size, tips, hover_names, seen_tips) and "display" (the rest).
- Produces: `OptionsScreen` signal `closed`; rows Screen, Resolution, Monitor, Frame limit, Interface size,
  3D sharpness, V-sync, Show first-time tips, Hover names on buttons, Battle size; the text sample box; Apply, Back.

- [ ] **Step 1: write `test_display_settings.gd`:** `test_defaults_on_first_start` (no file: window_mode =
  `WINDOW_MODE_FULLSCREEN`, resolution (0,0), ui_scale 0.0, tips true); `test_round_trip` (set every field, save to
  `user://test_settings.cfg`, reset, load, all equal); `test_auto_ui_scale` (800 → 1.0, 1080 → 1.35, 1440 → 1.8,
  600 → 1.0); `test_missing_monitor_falls_back` (monitor 7, resolution (9999,9999) → effective = screen 0 size);
  `test_battle_size_still_loads` (an old file with only `[game] battle_size` loads it, display fields default).
- [ ] **Step 2:** run `godot --headless --path . -s tests/run.gd -- --only=display_settings`; expect FAIL.
- [ ] **Step 3: implement** the fields, `load_settings` / `save_settings` for both sections, `apply(w)` (mode,
  screen, size centred when windowed, `content_scale_factor` = ui_scale or auto, the root viewport's
  `scaling_3d_scale`, vsync, `Engine.max_fps`), called once in `MainMenu._ready` after `load_settings`.
- [ ] **Step 4: Options screen.** Layout as `docs/mockups/ui_overhaul_2026-12-17/settings.jpg` (left menu Display /
  Sound / Controls / Game: only Display has rows now, the others are greyed). Apply saves and applies; when mode,
  resolution or monitor changed, a "Keep this resolution? Going back in 12 s" bar with Keep / Back; no answer in
  12 s restores the previous values and applies them. Back closes without applying.
- [ ] **Step 5:** run the test; PASS. Screenshots of the options screen at 1280x800 and 1920x1080
  (`tests/render_menu_shot.gd -- --scene=options`, add the scene name there); look.
- [ ] **Step 6: commit** `feat: display settings and options screen (phase 9 UI Task 1)`.

### Task 2: campaign clicks (Total War rules)

**Files:**
- Modify: `ui/map_screen.gd` (`_gui_input`, `_click_map`, `_land_click`, hover path, header comment :8-12)
- Modify: `ui/campaign_help.gd` ("THE MAP" page), `docs/decisions.md` (the click rules, dated; gamepad-deferred list)
- Test: `tests/test_map_clicks.gd` (rewritten)

**Interfaces:**
- Consumes: `Campaign.plan(army, to) -> {cells, ends, reason}`, `move_army`, `attack_army`, `MapView.pick(pos) ->
  {cell, army, city}`, `MapView.show_path(cells, ends)`.
- Produces: `MapScreen.hover_action(local: Vector2) -> String` ("", "march", "attack", "siege", "select") used by the
  hover icons in Task 3; `MapScreen.selected: int` unchanged.

- [ ] **Step 1: rewrite `test_map_clicks.gd`** keeping its `_click` / `_double_click` helpers: left on own army
  selects; left on ground with an army selected deselects and never marches; right on ground marches (one click);
  right on a seen foe army attacks; right on a foe town marches on it (siege on arrival as today); right with nothing
  selected does nothing; right on ground when the army has no moves shows `reason` and does not march; left on own
  town selects the town (army deselected), double left opens it; left on an own army stack cycles as today; Esc
  deselects; leaving a siege by right click asks first; unseen foe army not clickable; playback skip unchanged.
- [ ] **Step 2:** run `--only=map_clicks`; FAIL.
- [ ] **Step 3: implement.** Left = select (army, town, or nothing); right = order. Hover with an army selected and
  the mouse still for 0.1 s plans and shows the path (`c.plan` + `show_path`); the plan is cached per cell so hover
  does not replan every frame. Double left on empty ground centres the camera (`focus_on_cell`). Remove the
  second-click march and `_shown_cell`.
- [ ] **Step 4:** run; PASS. Update help "THE MAP" and `docs/decisions.md`.
- [ ] **Step 5: commit** `feat: campaign clicks, left selects, right orders (phase 9 UI Task 2)`.

### Task 3: campaign screen layout

**Files:**
- Modify: `ui/map_screen.gd` (drop `MAP_RECT` / `PANEL_RECT` / `TOP_RECT` for anchors; remove `_build_panel` and the
  "Next step" text; new builders below), `ui/ui_theme.gd` (`stat_slot`)
- Create: `ui/minimap.gd` (`class_name Minimap extends Control`), `ui/army_panel.gd` (`class_name ArmyPanel extends
  PanelContainer`), `ui/hero_card.gd` (`class_name HeroCard extends PanelContainer`)
- Test: `tests/test_campaign_layout.gd`; update `tests/test_attack_marks.gd` (report lines now behind the event
  buttons) and any test using `assault_button()` / `sally_button()` / `report_*`

**Interfaces:**
- Produces: `UiTheme.stat_slot(parent: Control, symbol: String, tip: String) -> Label` (sunken slot, icon square,
  returns the number label); `Minimap.set_world(rect: Rect2)`, `set_ground(img: Image)`, `set_marks(marks:
  Array[Dictionary])` (`{pos: Vector2, colour: Color, size: float}`), `set_view(poly: PackedVector2Array)`, signal
  `jump(world: Vector2)`; `ArmyPanel.show_army(c: Campaign, id: int)`, `show_town(c: Campaign, city: int)`, signals
  `action(name: String)` with names "split", "merge", "encamp", "raid", "open_camp", "place_converts", "open_town",
  "assault", "sally"; `HeroCard.show_hero(c: Campaign, id: int)`, signal `open_hero`.
  Split and merge emit but the screen shows "Comes later in phase 9" until those rules exist.

- [ ] **Step 1: write `test_campaign_layout.gd`:** at 1280x800 and 1920x1080 the map viewport covers the whole window
  below the top bar; hero card, army panel, minimap and End turn do not overlap each other (rects); top bar shows one
  slot per resource of `CampaignData.economy(kind)` (Humans gold + food; Dead gold + bones; Beasts meat; Cult converts
  as today); a horde army's panel has encamp / raid / open_camp and no open_town (Review Focus 4); a Cult army near an
  own town has place_converts; End turn asks as today; event buttons appear for `attack_marks` and a pending skill.
- [ ] **Step 2:** run `--only=campaign_layout`; FAIL.
- [ ] **Step 3: implement** per `campaign.jpg`: top bar with `stat_slot`s (name on hover, income green); hero card
  bottom left (face picture from Task 5 when present, else ink icon); army panel bottom centre (regiment `UnitCard`s,
  "n / 20 regiments, men, upkeep", action buttons from the same checks the old panel used; a selected town shows its
  garrison, Assault / Sally out when besieging / besieged, Open town); round minimap and round End turn bottom right
  (ground image from `MapGrid` kinds, fog dimmed, towns and seen armies as marks, view box from the four
  `_rig.ground_point` corners; `jump` sets `_rig.focus`); event buttons on the right edge (marching foes, skill point,
  finished building; click centres on it; the old report panel goes).
- [ ] **Step 4:** run; PASS. `--campaign-shot` at 1280x800, 1920x1080 (`-screen 0 1920x1080x24`) and 3440x1440;
  look; compare with the mockup.
- [ ] **Step 5: commit** `feat: full-screen campaign map with bottom panels and minimap (phase 9 UI Task 3)`.

### Task 4: hero figures and town plates on the map

**Files:**
- Modify: `view/map_view.gd` (`set_armies`, `set_towns`), `ui/map_screen.gd` (`_refresh_view`, `_army_model`, a
  plates layer, the hover icons)
- Create: `ui/town_plate.gd` (`class_name TownPlate extends Control`)
- Test: `tests/test_map_figures.gd`

**Interfaces:**
- Consumes: `MapScreen.hover_action` (Task 2), `UiTheme` icons, `InkIcons`.
- Produces: army entries gain `hero: String`, `men: int`; `MapView.FIGURE_SCALE` (= 0.75 x today's `UNIT_SCALE` look,
  tuned so the figure stands a bit under a keep), `MapView.FIGURE_MIN_PX := 40.0` (the figure is scaled up so its
  height on screen never drops below it); `TownPlate.show(name: String, colour: Color, garrison: String, wall: bool,
  towers: int)`.

- [ ] **Step 1: write `test_map_figures.gd`:** an army with hero "marshal" loads `marshal`'s model; hero "" loads the
  faction's base troop (`GameData.FACTIONS[k].recruits[0][0]`: recruit, swarm, brute, zealot) with no error (Review Focus 3); at the farthest zoom the
  figure's projected height >= `FIGURE_MIN_PX`; every town has one plate, a foe town shows "~" + the last-seen
  garrison from `known_city`, an unseen town shows no garrison; hovering a foe town with an army selected shows the
  siege icon set.
- [ ] **Step 2:** run `--only=map_figures`; FAIL.
- [ ] **Step 3: implement.** `_army_model(a)` returns `a.hero` (else the base troop). The figure keeps the banner pin
  and gets the men shield (Label3D on a shield quad, readable). Town plates and hover icons are Controls in a layer
  over the map, placed each frame by `camera.unproject_position`, hidden when behind the camera or outside the view.
- [ ] **Step 4:** run; PASS. `render_map3d_shot.gd` near a town and zoomed out, and `--campaign-shot`; look.
- [ ] **Step 5: commit** `feat: hero figures and town plates on the map (phase 9 UI Task 4)`.

### Task 5: unit pictures

**Files:**
- Create: `tools/make_portraits.gd` (from `tools/mockups/model_portraits.gd`: every `GameData.UNITS` key whose cls is
  not "structure", the model of `GameData.model_of(key)`, head-and-chest crop, 256x256 transparent, writes
  `res://assets/ui/portraits/<key>.png`), `assets/ui/portraits/*.png`
- Modify: `ui/unit_card.gd` (draw the picture when it exists, else the ink icon), `CLAUDE.md` (the command)
- Test: `tests/test_portraits.gd`

**Interfaces:**
- Produces: `UnitCard.portrait_of(key: String) -> Texture2D` (static, cached, null when missing); cards take `key`
  where they take `icon` today (callers pass the unit key; `icon` stays for the fallback).

- [ ] **Step 1: write `test_portraits.gd`:** every non-structure `UNITS` key has `assets/ui/portraits/<key>.png`; a
  card for a key with a picture draws it, for a structure falls back to the ink icon.
- [ ] **Step 2:** run `--only=portraits`; FAIL.
- [ ] **Step 3:** write the tool; run `xvfb-run -a -s "-screen 0 1280x800x24" godot --path . -s
  tools/make_portraits.gd` then `godot --headless --path . --import`; contact sheet with `montage`; look at all 67.
- [ ] **Step 4:** wire `UnitCard`; run; PASS. Screenshots of the army panel, town screen and army builder; look.
- [ ] **Step 5: commit** `feat: unit pictures from the models on every card (phase 9 UI Task 5)`.

### Task 6: battle HUD

**Files:**
- Modify: `ui/battle_hud.gd` (`card_groups` → `cards()`), `ui/command_bar.gd` (one bar, group badges, waiting box
  kept, layout), `ui/top_bar.gd` (slim balance bar, clock, speed buttons), `game/battle.gd` (signals, minimap jump)
- Create: the Captain card in `ui/hero_card.gd` (a `battle` mode: face, health bar, ability buttons)
- Reuse: `ui/minimap.gd` (Task 3) for the field
- Test: `tests/test_card_bar.gd` (rewritten box tests), `tests/test_battle_minimap.gd`

**Interfaces:**
- Produces: `BattleHud.cards() -> Array[Dictionary]` (`{band, key, icon, men, full, morale, state, selected, name,
  group: int}`, army order; group 0 = none); `CommandBar.refresh(cards, waiting, can_move)`;
  `CommandBar.layout(cards, width) -> Array[Rect2]` (cards shrink to 70 % then wrap to a second row); signals
  `regiment_pressed(band, add)`, `waiting_moved`, `order_pressed` unchanged; `group_pressed` removed (number keys and
  Ctrl+N still work in `battle.gd`).

- [ ] **Step 1: tests.** `test_card_bar.gd`: no box headings; a card in group 3 shows badge "3"; 20 regiments + 4
  waiting at 1280 fit without overlapping the Captain card or minimap rects (Review Focus 5); click selects as today.
  `test_battle_minimap.gd`: marks for both sides' bands, view polygon from the camera, `jump` moves `camera.focus`.
- [ ] **Step 2:** run `--only=card_bar` and `--only=battle_minimap`; FAIL.
- [ ] **Step 3: implement** per `battle.jpg`: Captain card bottom left, one card bar bottom centre with the order row
  above, minimap bottom right, slim top bar. Update `help_tables` ("REGIMENTS" page: no boxes, badges).
- [ ] **Step 4:** run; PASS. `--shot=build/shots/battle` at 1280x800 and 1920x1080, `--preset=roster`; look.
- [ ] **Step 5: commit** `feat: battle HUD with one card bar, Captain card and minimap (phase 9 UI Task 6)`.

### Task 7: first-time tips and hover names

**Files:**
- Create: `ui/tips.gd` (`class_name Tips`: `const TIPS := {key: {title, lines}}`, `static func show(parent: Control,
  key: String, near: Rect2)`, uses `Settings.tips` / `seen_tips`), `tests/test_tips.gd`
- Modify: `ui/map_screen.gd`, `game/battle.gd`, `ui/battle_hud.gd`, `ui/city_screen.gd` (call `Tips.show` at the
  first chance for each key), every button builder (a `tooltip_text` "Name" + one line), `ui/ui_theme.gd` (tooltip
  delay from `Settings.hover_names`: `ProjectSettings` `gui/timers/tooltip_delay_sec` 0.5, or tooltips off)

**Interfaces:**
- Consumes: `Settings.tips`, `Settings.seen_tips`, `Settings.save_settings`.
- Produces: tip keys `select_army`, `march`, `attack`, `town`, `end_turn`, `army_panel`, `battle_camera`,
  `battle_select`, `battle_orders`, `deploy`, `siege`; texts at most three lines, from the mockup's "Moving an army".

- [ ] **Step 1: write `test_tips.gd`:** a tip shows once, then never again after "Got it" (key in `seen_tips`, saved);
  "No more tips" sets `Settings.tips` false; with tips off nothing shows; no tip text over three lines; every
  `Button` in a built `MapScreen` and `BattleHud` has a non-empty `tooltip_text`.
- [ ] **Step 2:** run `--only=tips`; FAIL.
- [ ] **Step 3:** implement; add the hover names.
- [ ] **Step 4:** run; PASS. Screenshots of the first campaign turn and the first battle; look.
- [ ] **Step 5: commit** `feat: first-time tips and hover names (phase 9 UI Task 7)`.

### Close-out

- [x] Merge the task branches into `phase-9`; `tools/selfcheck_logged.sh build/sc_p9ui.log` in the background,
  `tools/wait_log.sh` until `exit=0`.
- [x] Screenshots of every screen at 1280x800, 1920x1080 and 3440x1440; look; fix what is off.
- [x] Update `CLAUDE.md` (files, commands), `docs/plan.md` status, `docs/decisions.md`; owner task: play the campaign
  and a battle with the new UI and run `tools/perf_game.sh` (frame rate with the hero figures and minimap).
- [x] tier-careful review of the branch; one fix round (89e61c4 and the plates hint);
- [x] merge `phase-9` into `main` (7ee8f96, 2026-12-20; owner: merges to main need no approval).
