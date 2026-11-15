# Phase 1: notes between tasks

What finished tasks changed against the plan, for the briefs of later tasks. Newest last.

## Task 1 (b379ceb)
- `Presets.play` has a fifth parameter `profile := false` and returns `prof_ms`.
- `BattleSetup.scale_units` builds new count dictionaries (preset constants are read-only).
- `BattleSim.RANK` removed; `_place` uses `Formations.rank_width`. `last_stand` places its humans 16 wide.
- `quick_battle.gd` uses `battle_size` (not `size`, which clashes with `Control.size`). `Settings` is not read yet.
- Only `field` uses `arena_for(total)`; the other presets keep 160x100.
- `--measure` stops when the battle ends; `field` ends after 9 to 15 s of sim time.
- Real-GPU measurement without a desktop window works:
  `gamescope --backend headless -W 1280 -H 800 -w 1280 -h 800 -- godot --path . -- --preset=field --seed=1 --watch --vsync=off --measure=N --size=S`.

## Task 11 (6927d88)
- Saves: header (magic "ASHB", version, SHA-256 of the body) + `var_to_bytes`; written to `.tmp` then renamed.
  A newer version than the game reads as "damaged".
- `SaveGame.write_file(path, version, data)` is public. `slots()` entries are `{slot, turn, saved_at, error}`;
  unloadable slots sort last. Continue skips slots with an `error`; Load shows `SaveGame.message(error)`.
- `armies_at()` returns army ids. `to_dict/from_dict` walk every script var, so new state vars save automatically.

## Task 12 (0faff58)
- Armies are addressed by id everywhere; cities and factions by index. Helpers: `army_index(id)`,
  `add_army(faction, node, units, hero := "") -> id`, `next_seed()`, `sync_rng()` after direct `rng` use.
- `move_army` sets `army.target`, clears it on arrival; returns `{}` while a battle is pending. Field battle moves the
  attacker onto the hostile node, a siege leaves it. Both set `moves_left = 0`. Unowned cities are taken on pass.
  Task 13's "resolve at once when no human is involved" goes inside `move_army`.
- `advance()` returns the pending battle first and does not clear it: `apply_result` must set
  `state.pending_battle = {}`. With no alive human faction it returns `{kind = "round", turn}` after each round
  (Task 14's bot must expect it). AI turns run inside `advance()` via the stub `_ai_turn(faction)`, which Task 14
  replaces with `CampaignAI.take_turn(self, faction)`.
- Market test in the plan needed `buildings.keep = 2` (keep-level rule). Zero counts are erased from unit dicts.

## Task 15 (05e89c4)
- New `ui/ui_theme.gd` (`UiTheme`: text 20 px, titles 26 px, gold focus border); every new screen reuses it.
- `Controls.ensure()` adds gamepad A/B to `ui_accept`/`ui_cancel` (Godot's defaults had none here).
  New actions: `map_city` (Y, key C), `map_end_turn` (X, key X). Enter is accept, not end turn. Esc = `pause` (menu),
  which wins over `ui_cancel`: screens closing on `ui_cancel` must handle that.
- `CampaignScene`: static `current`, static `save_dir`; `map`, `show_map()`, `show_city(city)` (placeholder line until
  Task 16), `open_menu()/close_menu()`, `_advance()` (Task 17 replaces its "battle" and "over" branches),
  `_after_move()`, static `describe(entry)`, `slot_name(slot)`.
- `MapScreen`: `open(c)`, `refresh()` after any state change, `lock(bool)` (the city screen locks the map while
  open), signals `end_turn_pressed`, `city_opened(city)`, `army_moved`. "Own" = faction in `state.current`.
- `Campaign.income(faction)` added. `Battle.MENU_SCENE` is still `quick_battle.tscn` (Task 17).
- `--campaign-shot=<prefix>` saves under `user://shot_saves`. `project.godot` name "Ashen Banners" moves `user://`.
- Armies do not keep walking to `target` on later turns; the person re-issues the move.

## Task 16 (72c0562)
- `data/city_layouts.gd` already exists (made here, matches the plan's `CityLayouts.TOWN`; houses are
  `{piece = "house", rect}` in `buildings`; plus `BY_SIZE := {"town": TOWN}`). Task 9 extends it, not re-creates it.
- New action `city_panel` (X, key X). The city screen consumes `ui_cancel` and `pause` itself.
- `CampaignScene.city_screen`; `show_city` locks the map, `closed` runs `_close_city()` (hide, `map.refresh()`,
  unlock). Keep lock/refresh paired if Task 17 changes these. `CityScreen.refresh()`, `open_panel()` are public.
- A full-rect Control directly under a `CanvasLayer` gets size 0: use `set_anchors_and_offsets_preset` on new
  full-screen screens.

## Task 2 (ff13b28)
- Sim step at 3000 units 25 -> 15.4 ms (scripted), results identical (field hash 370813494 in
  `test_field_hash_unchanged`). 5 ms not reachable without changing results: rear ranks re-think every 0.2 s and must
  scan whole 8 m front cells (about 6 ms at 3000). Step 0 spikes to about 100 ms (first CHARGE: all units re-think).
  Options, all rule changes: far units re-think less often, a finer search grid, spread step 0. `ponytail:` on
  `_nearest`. Cost test asserts < 15 ms.
- Worktrees live in `.claude/worktrees/` (gitignored); `.claude/.gdignore` keeps Godot out, selfcheck skips `./.claude`.

## Task 3 (38d8a89)
- Ceiling `MAX_BATTLE_UNITS = 2000`, default size 1.0; Task 4 skipped. `docs/decisions.md` "Battle size (phase 1)".
- The main menu forwards `--preset`/`--shot` to the quick battle (it had swallowed them since Task 15).

## Task 5 (69c0e94)
- API as planned: `order_units`, `give_order`, `group_ids`, `halt_units`, `halt`, `order_of`, `anchor_of`, `band_ids`,
  `hold_marks`. Ids are filtered (dead, other side, hero, out of range), de-duplicated and sorted: pass a selection as is.
- Hero has band -1. Every class in a new band points `class_band` at it (partial orders too).
- `battle.gd` `_slow_tick` already calls `view.set_hold_marks`; orders still go through `give_order(human, selected, ...)`,
  Task 6 swaps that for `order_units(human, selection, ...)`. Test hook `BattleView.hold_markers(side)`.
- HUD shows "Mixed" for a group with different orders, "-" for an empty group.
- Changed edge cases (none in scripted battles): follow width from following units only; hold "all" with one class
  left is a plain block; halt with "all" makes one army formation.

## Task 7 (3e884c4, merged 9ed366b)
- `BattleSim.nav` is null without blocks (old code path, field hash unchanged). With blocks, each unit's waypoint is
  set when it re-thinks (every 0.2 s) into `_via` (INF = go straight). Moves into blocked cells try x, then y, then
  stay; crowd push obeys the same rule. `spawn` uses `nearest_free`. Only a unit's centre is kept out of blocked
  cells (its body may overlap a wall by up to 1.2 m).
- NavGrid: jump-point search; connected areas labelled up front (unreachable goal = INF at once, no search); per-cell
  distance to blocked ground for fast `line_clear`; a goal inside blocked ground becomes the first free cell walking
  back towards the unit (gate targets work); blocking counted per cell (`set_blocked(gate, false)` leaves shared wall
  cells blocked); path cache cleared whole past 4096 entries.
- Task 8: unblock the gate with `nav.set_blocked(gate_rect, false)` (empties the cache, about 8 ms rebuild once on a
  260x160 arena: one hitch). "No path" = `nav.waypoint(u.pos, t.pos) == Vector2.INF`; test it in `_think` before
  `_way`. No path at all: the unit goes straight and slides along the wall. Ranged units in formation only steer
  to their slot. `blocks` entries are `{rect, piece}`; the sim reads `rect`.
- Cost: 2000 units with one long wall about 12.6 ms per step vs 9.6 without; a 6 ms siege target at 2000 units is
  at risk regardless of nav.

## Task 6 (92e75b7)
- `Battle.selected` is gone: `selection: Array[int]`, `selected_group`; helpers `select_group(g)`, `select_units(ids)`.
  `select_group("all")` runs at the end of `Battle.start`. No human side: `selection` stays empty.
- Right click and F1 are the only Hold input. Pad: X tap picks, Y adds, B clears (only while a selection exists and
  the battle runs), hold X 0.3 s for a box. HUD `show_box/hide_box/box_visible/selection_text`.
- The `Selected:` line shows the committed selection while a box is being dragged (rings preview the box).

## Task 18 (merged, 75bd6dc)
- `BattleAudio` (`view/battle_audio.gd`) + `UiSound` (`ui/ui_sound.gd`, clicks every Button via `node_added`, hooked
  from `campaign_scene.gd`). 12 clips in `assets/sounds/` (Stable Audio 3, Sonniss, own MIDI stings); nobody listened.
  The sim emits no `gate_hit` yet, so `gate_hit.ogg` is unused. Selfcheck checks `SOURCES.txt`.

## Task 8 (51c3ed9, merged)
- `add_city(CityLayouts.TOWN, defender, wall_level, gate_hp)` sets `kind`, `gate {rect, hp}`, `keep {pos, r}`, `blocks`,
  `inner`, the sides' `at`, grows the arena; call `drop_terrain_near_city()` after adding terrain. City centre is
  `arena.end.x - 60` snapped to even metres. `CityLayouts.TOWN.inner` added (ground inside the walls).
- `sim.gate` is a structure `SimUnit` (in `sim.units`, skipped by renderer, `result()` and `winner()`); its death emits
  `gate_break`. `sim.winner()` is the keep taker when `keep_taken_by >= 0`. Defender = the side passed to `add_city`;
  side order is free.
- Defenders charge once the gate breaks (not only once an attacker is inside). Ranged units keep shooting a target
  within reach over the wall. Hold facing is the normal "nearest foe".
- Garrisons above about 400 units spill out of the town interior (nearest free cell can be outside the wall).
- 2 m nav cells: the broken gate opens 4 m, narrower than its 6 m rect; draw the doors to suit.
- Cost: about 11 ms per step at 2000 units in an assault (spec's 6 ms not reachable), about 4 ms at 760.
  Balance: the 3000 hp gate falls in about 4 s; the scripted siege and defence are one-sided (owner's call).
- The help panel is full at 1280x800 after Tasks 6 and 8: phase 2 must page or scroll it.

## Task 13 (f37439f)
- `Campaign.battle_setup(size, cap := MAX_BATTLE_UNITS)`, `apply_result(setup, r)`, `odds()`, `auto_resolve()` as
  planned. `NO_CAP` for an uncapped setup. `Campaign.unit_value(key)` (promoted types: value below + promotion).
- A fallen hero whose army is gone goes into `state.heroes_out` ({faction, hero, back}) and returns in a new empty
  army at his home city (or the faction's first city). Saved like every state field.
- `AutoResolve.side_strength(setup, side)` adds `gate.hp x AUTO_GATE_WEIGHT` for the defender. `_battle` resolves a
  battle with no human faction at once, so `pending_battle` stays empty for AI vs AI.
- `Battle` colours sides by `GameData.FACTIONS[faction].colour`, by index only when two sides share a faction.

## Task 14 (435010b)
- `CampaignAI` (`campaign/campaign_ai.gd`): `take_turn`, `recruit(c, faction)` and `target_city(c, faction, from_node)` are public; `Campaign.advance()` calls `take_turn` (stub removed). Numbers are the existing `CampaignData.AI` block.
- Recruiting is round-robin (one batch per city per pass) instead of one city spending everything, so every city's garrison grows; each city cycles its unlocked troops (first entry x3, then the rest). With the data: Dead gold 300 buys swarm batches of 80 in both cities and ends at 60.
- Added beyond the spec: an idle army without a hero standing in a city of its faction joins the garrison (else the sortie that took the ruin sat there forever and "no army in the field" blocked all later sorties). "In the field" = has a target or stands outside its faction's cities.
- A sortie splits a garrison with `roundi(count * keep_home)` kept (float-safe). The Dead take the ruin on turn 6, then send a sortie against Harrowgate (test_dead_army_arrives); a pending battle stops the rest of that faction's turn.
- `test_income` now sets the Dead's barracks to 0, because the computer spends the Dead's gold in its turn.
- `tests/scripted_campaign.gd`: the bot calculates a battle at `AUTO_RESOLVE_ODDS` or better, else fights at size 0.25. Seeds 1 to 3 give the same result (win, 42 turns, 2 fought, 10 calculated) in under 1 s each: battle seeds only change terrain and jitter. Selfcheck runs seed 1.

## Task 9 (c2fda9e)
- `sim.blocks` (the setup's `{rect, piece}`) is new so the view can draw the town; `BattleView.city` is a `CityView`
  when `sim.nav != null`. Pieces of one kind share one `MultiMeshInstance3D`; wall rects are tiled with `ceili(len / 4)`
  stretched pieces, buildings stand centred on their rect at the highest ground under their corners.
- `BattleView.sync` breaks the gate from `sim.gate.dead` (state), not from the `gate_break` event, because a frame of
  several steps keeps only the last step's events. `CityView.break_gate()` is idempotent.
- The headless renderer is a dummy: `MultiMesh.get_instance_transform` reads back zeros there, so tests use
  `CityView.piece_transforms(piece)`. Tests that drive a siege to the gate must set the sides to `"ai"` (a human side stands still).
- `city.py` must make "Col" the active colour attribute (`color_attributes.active_color`) or the glTF exporter writes
  white; the first build of the kit was all white. Colours are linear in the palette; the kit reads dark and cool under
  the battle light (art phase can lighten it).
- Siege shots only show the town with `--watch --focus=195,80 --distance=85` (default focus is side 0's centre, far
  outside the walls). The unit renderer logs "Too many instances using shader instance variables" (4096 limit) at about
  2000 units; not from the city (StandardMaterial3D, no instance uniforms) but a limit to fix before big sieges.

## Task 17 (27ec357)
- `Battle` gained `static var return_scene` (default `MENU_SCENE`, reset by `leave()`), `last_setup` (set in `start`), `last_result` (set when the battle ends), `static in_campaign()`. A menu battle's `leave()` clears `last_setup/last_result`, so a stale quick-battle result is never applied to a campaign.
- `CampaignScene`: one overlay (`flow_a`, `flow_x`, `flow_text()`, `flow_visible()`) serves the pre-battle panel, the battle summary and the end of the campaign. `_advance()` hides it first, autosaves slot "auto" on `battle` too, and `_ready` applies a waiting result before calling `_advance()`. Scene changes go through `_goto` (does nothing unless the scene is the current one, so tests stay put).
- Leaving a campaign battle unfought (pause, then Enter / B) returns to the same pre-battle panel; the pause title says "leave unfought". A battle's "next seed" advances, so a retry is a different battle.
- Dev: `--campaign-shot=<p> --shot=<q>` together takes the campaign pictures (now also `<p>_battle.png`, the pre-battle panel) then fights a siege before Vellmoor and `Battle` takes its `--shot` pictures; the main menu no longer forwards `--shot` to the quick battle when `--campaign-shot` is present.
- `BattleHud` result text and the end-of-battle line use faction names (`GameData.FACTIONS[..].name`), "<name> 1/2" when both sides share a faction. The top status line still shows the capitalised faction key.
- The town is invisible in the siege pictures until Task 9 (no walls drawn); at the start of the campaign siege the odds are about 3.2, so Auto-resolve is already offered (the hero counts for 38500 of 301000 strength). In a test, a wrapped body label has no height until a frame passes: bounds checks skip it.
