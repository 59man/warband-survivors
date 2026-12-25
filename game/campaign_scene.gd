class_name CampaignScene
extends Node
## The campaign as a scene: owns the Campaign (static `current`, so it survives a battle scene), shows the map, saves
## slot "auto" at the start of every human turn, and has the in-game menu (Esc / Start): Save, Load, Quit to main menu.
## A battle is handed over from here: the pre-battle panel (both armies as UnitCards, one per troop type, a strength-balance
## bar, the ground; Fight and Auto-resolve, always both) sets Battle.pending and Battle.return_scene and changes scene; when
## the battle scene comes back, _ready applies Battle.last_result with Battle.last_setup and the result panel shows the same
## cards with their losses under a gold (victory) or blood-red (defeat) heading. The same panel shows the end of the campaign.
## Dev aid: `-- --campaign-shot=<prefix> [--battle-panels]` (given to the main menu; the flag adds _battle_field.png and the two
## result panels _result_victory.png and _result_defeat.png) saves <prefix>_map.png, _path.png,
## _city.png, _city_panel.png, _menu.png, _help.png (and _help2.png, _help3.png: the other help pages), _siege_waiting.png, _siege_ready.png, _siege_own.png (the side panel in a
## siege), _battle_sally.png and _battle.png (the pre-battle panel), with `--raise` also _raise_panel.png,
## _raise_picker.png, _raise_map2.png and _raise_map.png, then quits. It saves to
## user://shot_saves, never to the real slots. With `--shot=<prefix2>` as well it then fights that siege and Battle
## takes its pictures.

const MENU_SCENE := "res://game/main_menu.tscn"
const CAMPAIGN_SCENE := "res://game/campaign_scene.tscn"
const BATTLE_SCENE := "res://game/battle.tscn"
const SHOT_SAVES := "user://shot_saves"
const SLOT_ROWS: Array[String] = ["slot1", "slot2", "slot3"]

const ROW_CARDS := 10 # regiments a side shows as full cards (one row); more shrink to compact cards
const MAX_CARDS := 28 # regiments a side shows as cards (two rows of compact ones); more share a card per type
const CARDS_WIDTH := 800.0 # a row of cards wraps at this width
const PERF_FILE := "res://build/perf/game.txt" # same file the battle's --measure appends to
const MAP_PERF_WARMUP := 2.0 # seconds of panning skipped before --map-perf records

static var current: Campaign
static var save_dir := SaveGame.DIR

var map: MapScreen
var city_screen: CityScreen
var story_panel: StoryPanel # a hero's story moment at the start of a turn (phase 9 Part 2 Task 6)
var level_panel: LevelUpPanel # the level-up panel over the summary (phase D Part 2 Task 7)
var flow_a: Button # the panel's first button: Fight, Continue or Main menu
var flow_w: Button # Withdraw: a person's own attack, before the battle
var flow_x: Button # its second button: Auto-resolve before a battle, hidden on the summary
var menu_open := false
var ui_sound: UiSound
var _layer: CanvasLayer
var _flow: Control
var _flow_mode := "" # "battle" or "summary"
var ending: EndingScreen # the end of the campaign over the whole window (owner note 31), null until then
var _flow_title: Label
var _flow_plate: PanelContainer # the heading's plate: bare for a question, iron and gold for a victory, blood red for a defeat
var _flow_tone := ""
var _flow_panel: PanelContainer
var _flow_body: Label
var _flow_ground: HBoxContainer # the ground icon and its name, field battles only
var _ground_icon: GroundIcon
var _flow_weather: HBoxContainer # the battle's weather: glyph, name and its desc (phase 10 Part 3)
var _weather_icon: Ink.Symbol
var _flow_sides: VBoxContainer # per side a heading and a flow of UnitCards; the balance bar sits between them
var _side_heads: Array[Label] = []
var _side_swatches: Array[ColorRect] = []
var _side_cards: Array[HFlowContainer] = []
var _balance_row: HBoxContainer
var _forecast: Label # what calculating the battle would bring (Campaign.forecast)
var _balance: TopBar.Balance
var _menu: Control
var _menu_centre: CenterContainer
var _menu_buttons := { }
var _menu_msg: Label
var _ask_dlg: ConfirmDialog # the yes / no over the game menu and the pre-battle panel (destructive steps)
var _clean_hash := 0 # the state as last saved, loaded or started: a Load or Quit over a different one asks first
var _pass: Control # the "Pass to <faction>" plate between two people's turns (phase D Task 7)
var _pass_label: Label
var _pass_button: Button
var _pass_next := Callable()
var _last_human := -1 # the last person's faction shown: a pass plate goes up when the next differs
var _map_perf := 0.0 # --map-perf seconds (phase D Task 8's frame-rate pass), 0 = off
var _map_perf_t := 0.0 # seconds panning since the scene opened
var _map_perf_total := 0.0 # seconds recorded once past the warm-up
var _map_perf_frames := PackedFloat32Array()


## An ink icon in pen colour on the parchment (the ground of a field battle).
class GroundIcon:
	extends Control
	var kind := ""


	func _init() -> void:
		custom_minimum_size = Vector2(36, 36)


	func _draw() -> void:
		InkIcons.draw(self, Rect2(Vector2.ZERO, size), kind)


## "The Lantern Holds, turn 4, 2026-11-15 12:30" for a loadable save, a short reason for the others. `entry` is a SaveGame.slots() row.
static func describe(entry: Dictionary) -> String:
	if entry.error != "":
		return "cannot be loaded"
	var local: float = entry.saved_at + Time.get_time_zone_from_system().bias * 60.0
	var when := Time.get_datetime_string_from_unix_time(int(local), true).left(16)
	return "%sturn %d, %s" % [entry.side + ", " if entry.side != "" else "", entry.turn, when]


## "Slot 2" / "Autosave" for a SaveGame slot name.
static func slot_name(slot: String) -> String:
	return "Autosave" if slot == "auto" else "Slot " + slot.trim_prefix("slot")


func _ready() -> void:
	Controls.ensure()
	var shot := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--campaign-shot="):
			shot = a.get_slice("=", 1)
		elif a.begins_with("--map-perf="):
			_map_perf = float(a.get_slice("=", 1))
		elif a == "--vsync=off":
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
			Engine.max_fps = 0
	if shot != "":
		save_dir = SHOT_SAVES
	set_process(false) # _process is only the --map-perf dev aid
	if _map_perf > 0.0:
		set_process(true)
	ui_sound = UiSound.ensure(self) # its music starts with the map (show_map)
	if current == null:
		var seed := randi()
		current = Campaign.from_state(Campaign.generated(seed, "small", "humans", CampaignData.MAP_SIZES.small.factions[2]))
	_layer = CanvasLayer.new()
	add_child(_layer)
	map = MapScreen.new()
	_layer.add_child(map)
	map.end_turn_pressed.connect(_end_turn)
	map.city_opened.connect(show_city)
	map.city_opened.connect(func(_city: int) -> void: Tips.done(map, "town"))
	map.camp_opened.connect(show_camp)
	map.camp_opened.connect(func(_army: int) -> void: Tips.done(map, "camp"))
	map.army_moved.connect(_after_move)
	map.menu_pressed.connect(open_menu)
	map.level_up.connect(_open_level_up)
	city_screen = CityScreen.new()
	city_screen.visible = false
	_layer.add_child(city_screen)
	city_screen.closed.connect(_close_city)
	_build_flow()
	_build_menu()
	_build_pass()
	_build_level()
	_build_story()
	_layer.move_child(_menu, -1) # the game menu (and Options) shows over the level-up and story panels, not under them
	_ask_dlg = ConfirmDialog.new()
	_ask_dlg.theme = UiTheme.make()
	_layer.add_child(_ask_dlg) # last: over the menu
	_mark_clean()
	if not _apply_waiting_result():
		_advance()
	Tutorial.attach(self)
	if shot != "":
		_shots.call_deferred(shot)


## Dev aid: `--map-perf=<s>` pans the map camera for <s> seconds (after MAP_PERF_WARMUP) and prints one `PERF map` line,
## then quits. The owner runs it (tools/perf_game.sh); the headless proxy is tests/render_map3d_shot.gd.
func _process(delta: float) -> void:
	if _map_perf <= 0.0:
		return
	_map_perf_t += delta
	_map_perf_pan(_map_perf_t)
	if _map_perf_t < MAP_PERF_WARMUP:
		return
	_map_perf_frames.append(delta)
	_map_perf_total += delta
	if _map_perf_total >= _map_perf:
		_finish_map_perf()


## Pans the camera in a slow circle round the map centre at a radius that keeps land, towns and fog in frame.
func _map_perf_pan(t: float) -> void:
	if map == null or map.c == null or map.c.grid == null:
		return
	var g: MapGrid = map.c.grid
	var centre := g.origin + Vector2(g.size) * CampaignData.MAP_CELL * 0.5
	var span := maxf(float(g.size.x), float(g.size.y)) * CampaignData.MAP_CELL
	map.pan_to(centre + Vector2(cos(t * 0.5), sin(t * 0.5)) * (span * 0.3))


func _finish_map_perf() -> void:
	var sorted := _map_perf_frames.duplicate()
	sorted.sort()
	var n := sorted.size()
	_map_perf = 0.0
	if n == 0:
		get_tree().quit()
		return
	var p99 := sorted[mini(n - 1, floori(n * 0.99))]
	var worst := maxi(1, floori(n * 0.01)) # the slowest 1 % of frames
	var worst_sum := 0.0
	for i in worst:
		worst_sum += sorted[n - 1 - i]
	var draws := RenderingServer.get_rendering_info(
		RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME
	)
	var line := (
		"PERF map size=large seconds=%.1f avg_fps=%.1f p99_ms=%.2f low1_fps=%.1f draw_calls=%d"
		% [
			_map_perf_total,
			n / maxf(_map_perf_total, 0.001),
			p99 * 1000.0,
			worst / maxf(worst_sum, 0.001),
			draws,
		]
	)
	print(line)
	DirAccess.make_dir_recursive_absolute(PERF_FILE.get_base_dir())
	var f := FileAccess.open(
		PERF_FILE,
		FileAccess.READ_WRITE if FileAccess.file_exists(PERF_FILE) else FileAccess.WRITE,
	)
	if f != null:
		f.seek_end()
		f.store_line(line)
	get_tree().quit()


func show_map() -> void:
	map.open(current)
	_play_music()


## The city screen over the map; the map takes no input until it closes.
func show_city(city: int) -> void:
	map.lock(true)
	city_screen.visible = true
	city_screen.open(current, city)


## The horde camp screen over the map (phase 8 Part 3 Task 4); the map takes no input until it closes, as for a city.
func show_camp(army: int) -> void:
	map.lock(true)
	city_screen.visible = true
	city_screen.open_camp(current, army)


func _close_city() -> void:
	city_screen.visible = false
	map.refresh()
	map.lock(false)


## Runs the campaign to the next thing that needs the person.
func _advance() -> void:
	_hide_flow()
	var r := current.advance()
	var moves: Array = current.take_moves() # the walks of the computer's turns: the map plays them back
	match r.kind:
		"turn":
			_autosave()
			_present_turn(r.faction, moves, false)
		"battle":
			_autosave() # a quit or a crash in the battle comes back to this panel
			_present_turn(int(r.get("faction", current.state.current)), moves, true)
		"over":
			show_map()
			_show_ending(r.winner)
		_:
			show_map()
			map.say("The campaign is over.")


## The end of the campaign: the faction's scene over everything, with its own music in place of the map's.
func _show_ending(winner: int) -> void:
	map.lock(true)
	ending = EndingScreen.new(EndingScreen.describe(current, winner))
	ending.closed.connect(_quit_to_menu)
	_layer.add_child(ending)
	UiSound.ensure(self, "victory_music" if ending.info.won else "defeat_music")


## The autosave; a lesson leaves no saves.
func _autosave() -> void:
	if Tutorial.lesson == "":
		SaveGame.save(current.state, "auto", save_dir)


## Shows the turn for `faction`: with two or more people a "Pass to <faction>" plate goes up first, so one person never
## sees the other's fog; then the map opens and the walks of the computer's turns play back.
func _present_turn(faction: int, moves: Array, battle: bool) -> void:
	if _needs_pass(faction):
		_show_pass(faction, func() -> void: _enter_turn(faction, moves, battle))
	else:
		_enter_turn(faction, moves, battle)


func _enter_turn(faction: int, moves: Array, battle: bool) -> void:
	show_map()
	map.play(moves)
	if battle:
		_show_battle_panel()
	elif current.is_human(faction):
		story_panel.open_for(current, faction) # a hero's story moment waits for a choice


## The music of the faction whose map is shown.
func _play_music() -> void:
	var v := map.viewer()
	UiSound.ensure(self, UiSound.faction_music("campaign_music", current.faction_kind(v)))


## Whether the pass plate must go up before `faction`'s turn: with two or more people, whenever the person who plays it is
## not the one whose turn was shown last.
func _needs_pass(faction: int) -> bool:
	var humans := current.state.factions.filter(
		func(f: Dictionary) -> bool:
			return f.controller == "human",
	).size()
	if humans < 2:
		return false
	var need := _last_human != -1 and _last_human != faction
	_last_human = faction
	return need


func _show_pass(faction: int, on_ready: Callable) -> void:
	_pass_next = on_ready
	_pass_label.text = "Pass to %s" % current.faction_name(faction)
	_pass.visible = true
	_pass_button.grab_focus()


func _pass_ready() -> void:
	_pass.visible = false
	var f := _pass_next
	_pass_next = Callable()
	if f.is_valid():
		f.call()


func pass_open() -> bool:
	return _pass.visible


func pass_text() -> String:
	return _pass_label.text


func pass_ready_button() -> Button:
	return _pass_button


## The pending battle as the person sees it: {kind (text), mine (the faction that is the person's side), city (name
## or ""), ground (an InkIcons kind, "" in a siege), roles (the two side names), factions: [attacker, defender],
## troops: [attacker, defender] (counts), units: [{unit key: count}, ..] (what each side brings, Campaign.battle_units),
## regiments: [[{id, key, men}, ..], ..] (the same regiment by regiment, Campaign.battle_regiments)}.
func _battle_info() -> Dictionary:
	var st := current.state
	var pb := st.pending_battle
	var att := { faction = current.attacker_faction() }
	var def: int = pb.defender_faction
	var mine: int = def if current.is_human(def) and not current.is_human(att.faction) else att.faction
	var city: String = current.map().nodes[pb.node].city if pb.kind == "siege" else ""
	var kind := "Field battle"
	var roles: Array[String] = ["Attackers", "Defenders"]
	if pb.kind == "siege":
		kind = ("City defence: " if mine == def else "City assault: ") + city
	elif pb.get("sally", false):
		var from: String = current.map().nodes[pb.node].city
		kind = "Sally from " + from if mine == att.faction else "Sally against you: " + from
		roles = ["Sally", "Besiegers"]
	var units := current.battle_units()
	var ground := ""
	if pb.kind != "siege":
		if pb.get("sally", false):
			ground = String(current.map().nodes[pb.node].ground) # a sally is fought at the city
		else:
			ground = current.battle_ground_key(pb.cell)
	return {
		kind = kind,
		mine = mine,
		city = city,
		ground = ground,
		roles = roles,
		factions = [att.faction, def],
		troops = [_count(units[0]), _count(units[1])],
		units = units,
		regiments = current.battle_regiments(),
	}


func _show_battle_panel() -> void:
	Tips.clear(map)
	var info := _battle_info()
	_show_flow("battle", info.kind, "", "Fight", "Auto-resolve")
	_flow_sides.visible = true
	_fill_sides(info, null)
	if info.ground != "":
		_ground_icon.kind = info.ground
		_ground_icon.queue_redraw()
		(_flow_ground.get_child(1) as Label).text = "Ground: " + CampaignData.GROUND[info.ground].name
		_flow_ground.visible = true
	var w := GameData.weather(current.pending_weather())
	_weather_icon.kind = current.pending_weather()
	_weather_icon.queue_redraw()
	(_flow_weather.get_child(1) as Label).text = "Weather: " + w.name
	_flow_weather.tooltip_text = w.desc
	_flow_weather.visible = true
	var o := current.odds() # the person's side over the other
	var mine_share := 1.0 if is_inf(o) else o / (1.0 + o)
	var left := mine_share if info.mine == info.factions[0] else 1.0 - mine_share
	_balance.shares = [left, 1.0 - left]
	_balance.colours = [_colour(info.factions[0]), _colour(info.factions[1])]
	_balance.tooltip_text = "Strength of the two armies: %s %d%%, %s %d%%" % [
		_faction_name(info.factions[0]),
		roundi(left * 100.0),
		_faction_name(info.factions[1]),
		roundi((1.0 - left) * 100.0),
	]
	_balance.queue_redraw()
	_balance_row.visible = true
	_forecast.text = "If calculated: %s" % ArmyPanel.forecast_text(current.forecast())


## The cards of side `i` (0 attacks), in the order of GameData.UNITS.
func cards(i: int) -> Array[UnitCard]:
	var out: Array[UnitCard] = []
	for c in _side_cards[i].get_children():
		out.append(c)
	return out


## The balance bar's two shares (attacker, defender); the person's side is the odds' numerator.
func balance_shares() -> Array[float]:
	return _balance.shares


## The InkIcons kind of the ground the pre-battle panel shows, "" when it shows none (a siege).
func ground_kind() -> String:
	return _ground_icon.kind if _flow_ground.visible else ""


## "victory", "defeat", "draw" or "" (a question): the heading's tone.
func title_tone() -> String:
	return _flow_tone


func title_plate_colour() -> Color:
	return (_flow_plate.get_theme_stylebox(&"panel") as StyleBoxFlat).bg_color


func flow_panel_rect() -> Rect2:
	return _flow_panel.get_global_rect()


## Fills both sides' heading and cards from `info`; with a result `res` the cards show the survivors and their losses.
func _fill_sides(info: Dictionary, res: Variant) -> void:
	for i in 2:
		var lost := 0
		var row := _side_cards[i]
		for c in row.get_children():
			row.remove_child(c)
			c.queue_free()
		# phase E Task 16: one card per regiment (a result has them from apply_result, with the men lost). Past ROW_CARDS
		# they shrink to the compact card; past MAX_CARDS the regiments of one type share a card (a roster of tens of
		# thousands of men would not fit the panel).
		var regs: Array = res.regiments[i] if res != null else info.regiments[i]
		var merged := regs.size() > MAX_CARDS
		if merged:
			regs = _by_type(regs)
		for g: Dictionary in regs:
			var gone: int = g.get("lost", 0) if res != null else 0
			lost += gone
			var card := UnitCard.new()
			card.compact = not merged and regs.size() > ROW_CARDS
			card.mouse_filter = Control.MOUSE_FILTER_PASS
			card.set_troop(
				g.key,
				g.men - gone,
				(g.men - gone) / float(g.men),
				0,
				_colour(info.factions[i]),
			)
			var nm: String = GameData.UNITS[g.key].name
			if res != null:
				card.set_loss(gone)
				card.tooltip_text = "%s: %d of %d left, %d lost" % [nm, g.men - gone, g.men, gone]
			else:
				card.tooltip_text = "%s: %d" % [nm, g.men]
			row.add_child(card)
		var head := "%s: %s, " % [info.roles[i], _faction_name(info.factions[i])]
		if res == null:
			head += "%d troops" % info.troops[i]
		else:
			head += "lost %s" % ("%d of %d troops" % [lost, info.troops[i]] if lost > 0 else "nobody")
		_side_heads[i].text = head
		_side_swatches[i].color = _colour(info.factions[i])


## `regs` ({key, men, lost?}) with the regiments of one type added up, in the order of GameData.UNITS.
static func _by_type(regs: Array) -> Array:
	var out: Array = []
	for k: String in GameData.UNITS:
		var sum := { key = k, men = 0, lost = 0 }
		for g: Dictionary in regs:
			if g.key == k:
				sum.men += g.men
				sum.lost += g.get("lost", 0)
		if sum.men > 0:
			out.append(sum)
	return out


## What the panel says now, title then body then each side's heading, for tests.
func flow_text() -> String:
	var t := _flow_title.text + "\n" + _flow_body.text
	if _flow_sides.visible:
		for h in _side_heads:
			t += "\n" + h.text
	if _flow_ground.visible:
		t += "\n" + (_flow_ground.get_child(1) as Label).text
	if _flow_weather.visible:
		t += "\n" + (_flow_weather.get_child(1) as Label).text
	return t


func flow_visible() -> bool:
	return _flow.visible


## A battle result waiting in Battle (the scene is back from a battle) goes into the campaign and its summary shows.
## Returns false, with the statics cleared, when there is nothing to apply.
func _apply_waiting_result() -> bool:
	var setup := Battle.last_setup
	var result := Battle.last_result
	Battle.last_setup = null
	Battle.last_result = null
	if setup == null or result == null or current.state.pending_battle.is_empty():
		return false
	var info := _battle_info()
	show_map()
	_show_summary(info, current.apply_result(setup, result))
	return true


func _show_summary(info: Dictionary, res: Dictionary) -> void:
	map.refresh() # the armies and cities behind the panel changed
	var title := "NO VICTOR"
	var tone := "draw"
	if res.winner_side >= 0: # a neutral garrison's win has no faction (winner_faction -1) but is a win
		var won: bool = res.winner_faction == info.mine
		title = "VICTORY" if won else "DEFEAT"
		tone = "victory" if won else "defeat"
	var body := ""
	if info.city != "":
		body = (
			("%s is burnt by %s." if current.is_horde(info.factions[0]) else "%s falls to %s.") % [info.city, _faction_name(info.factions[0])]
			if res.city_taken
			else "%s holds." % info.city
		)
	_show_flow("summary", "%s  -  %s" % [title, info.kind], body, "Continue", "", tone)
	_flow_sides.visible = true
	_fill_sides(info, res)
	var more := PackedStringArray([body] if body != "" else [])
	if res.winner_side >= 0 and res.winner_faction == info.mine:
		if not res.gains.is_empty():
			more.append("  ".join(PackedStringArray(res.gains))) # plunder and experience
	else:
		var men := 0
		var dead := 0
		for g: Dictionary in res.regiments[info.factions.find(info.mine)] if info.mine in info.factions else []:
			men += g.men
			dead += g.lost
		if men > 0:
			more.append("%d of your men are lost, %d got away." % [dead, men - dead])
	more.append_array(PackedStringArray(res.get("loot", []))) # a beaten camp's: gold, experience, item, recruits (phase D Part 2 Task 7)
	_flow_body.text = "\n".join(more)
	_flow_body.visible = not more.is_empty()
	_offer_level_up()


func _count(units: Dictionary) -> int:
	var n := 0
	for k: String in units:
		n += units[k]
	return n


func _faction_name(faction: int) -> String:
	return current.faction_name(faction)


func _colour(faction: int) -> Color:
	return current.faction_colour(faction)


## Fight: the battle scene plays the pending battle and comes back here.
func _fight() -> void:
	Battle.pending = current.battle_setup(Settings.battle_size)
	Battle.return_scene = CAMPAIGN_SCENE
	_goto(BATTLE_SCENE)


## Auto-resolve: the battle is calculated, not played.
## Asks before the numbers settle a battle (the X key and the Auto-resolve plate); nothing can be taken back.
func _withdraw() -> void:
	if current.withdraw():
		_advance()


func _ask_auto_resolve() -> void:
	_ask("Auto-resolve?", "The battle is settled by the numbers and you do not fight it.", "Auto-resolve", _auto_resolve)


## The one yes / no of this scene: focus starts on No, and goes back where it was when the dialog closes.
func _ask(title: String, text: String, yes_text: String, on_yes: Callable) -> void:
	var from := get_viewport().gui_get_focus_owner()
	_ask_dlg.open(title, text, yes_text, "No", on_yes, true)
	_ask_dlg.closed.connect(
		func() -> void:
			if from != null and from.is_visible_in_tree():
				from.grab_focus(),
		CONNECT_ONE_SHOT,
	)


func _mark_clean() -> void:
	_clean_hash = _state_hash()


func _is_dirty() -> bool:
	return _state_hash() != _clean_hash


## The campaign without what its people were told (Campaign.take_news): reading the turn's news is not a turn played.
func _state_hash() -> int:
	var d := current.state.to_dict() # a copy
	for f: Dictionary in d.factions:
		for k in ["news", "told", "seen"]:
			f.erase(k)
	return JSON.stringify(d).hash()


func _auto_resolve() -> void:
	var info := _battle_info()
	_show_summary(info, current.auto_resolve())


## Tests and dev runs that did not make this the current scene stay put.
func _goto(path: String) -> void:
	if get_tree().current_scene == self:
		get_tree().change_scene_to_file(path)


func _end_turn() -> void:
	current.end_turn()
	ui_sound.bell()
	_advance()


func _after_move() -> void:
	if not current.state.pending_battle.is_empty():
		_advance()

# ---- the in-game menu ----


func open_menu() -> void:
	_menu_msg.text = ""
	_refresh_menu()
	menu_open = true
	map.lock(true)
	_menu.visible = true
	_menu_buttons.resume.grab_focus()


func close_menu() -> void:
	menu_open = false
	_menu.visible = false
	if level_panel.is_open():
		level_panel.focus_first() # the panel under the menu still waits for its pick
	elif story_panel.is_open():
		story_panel.focus_first()
	elif _flow.visible:
		flow_a.grab_focus() # the panel under the menu still has the map locked
	elif city_screen.visible:
		pass # the town screen under the menu keeps the map locked
	else:
		map.lock(false)


## The Options screen over the game menu (phase 9 UI Task 1); closing it shows the menu again.
func _open_options() -> void:
	var o := OptionsScreen.new()
	o.closed.connect(
		func() -> void:
			o.queue_free()
			_menu_centre.visible = true
			_menu_buttons.options.grab_focus()
	)
	_menu_centre.visible = false
	_menu.add_child(o)


func menu_button(key: String) -> Button:
	return _menu_buttons.get(key)


func _unhandled_input(e: InputEvent) -> void:
	if ending != null: # no game menu behind the end of the campaign
		return
	if map.confirm_open or _ask_dlg.is_open:
		return
	if (
		_flow.visible and flow_x.visible and not menu_open
		and e.is_action_pressed(&"map_end_turn", false)
	):
		_ask_auto_resolve()
		get_viewport().set_input_as_handled()
		return
	if (
		e.is_action_pressed(&"pause", false)
		or (menu_open and e.is_action_pressed(&"ui_cancel", false))
	):
		if menu_open:
			close_menu()
		else:
			open_menu()
		get_viewport().set_input_as_handled()


## The panel for a pending battle and a battle's summary; the map is locked while it shows.
func _build_flow() -> void:
	_flow = ColorRect.new()
	(_flow as ColorRect).color = Color(0, 0, 0, 0.7)
	_flow.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flow.theme = UiTheme.make()
	_flow.visible = false
	_layer.add_child(_flow)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flow.add_child(centre)
	_flow_panel = PanelContainer.new()
	centre.add_child(_flow_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	var flow_scroll := FitScroll.new() # up to 28 cards a side: the panel scrolls instead of leaving the screen
	_flow_panel.add_child(flow_scroll)
	flow_scroll.add_child(box)
	_flow_plate = PanelContainer.new()
	box.add_child(_flow_plate)
	_flow_title = UiTheme.heading(_flow_plate, "")
	_flow_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_flow_ground = HBoxContainer.new()
	_flow_ground.add_theme_constant_override("separation", 10)
	_flow_ground.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(_flow_ground)
	_ground_icon = GroundIcon.new()
	_flow_ground.add_child(_ground_icon)
	UiTheme.label(_flow_ground, "")
	_flow_weather = HBoxContainer.new()
	_flow_weather.add_theme_constant_override("separation", 10)
	_flow_weather.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(_flow_weather)
	_weather_icon = Ink.Symbol.new("clear", Ink.INK, 30.0)
	_flow_weather.add_child(_weather_icon)
	UiTheme.label(_flow_weather, "")
	_flow_body = UiTheme.label(box, "")
	_flow_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_flow_body.custom_minimum_size.x = 720
	_flow_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_flow_sides = VBoxContainer.new()
	_flow_sides.add_theme_constant_override("separation", 10)
	box.add_child(_flow_sides)
	for i in 2:
		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", 10)
		_flow_sides.add_child(head)
		var sw := ColorRect.new()
		sw.custom_minimum_size = Vector2(20, 20)
		sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(sw)
		_side_swatches.append(sw)
		var l := UiTheme.label(head, "")
		l.add_theme_font_override("font", UiTheme.font("bold"))
		_side_heads.append(l)
		var row := HFlowContainer.new()
		row.custom_minimum_size.x = CARDS_WIDTH
		row.add_theme_constant_override("h_separation", 8)
		row.add_theme_constant_override("v_separation", 8)
		_flow_sides.add_child(row)
		_side_cards.append(row)
		if i == 0: # the balance bar between the two armies
			_balance_row = HBoxContainer.new()
			_balance_row.add_theme_constant_override("separation", 12)
			_flow_sides.add_child(_balance_row)
			UiTheme.label(_balance_row, "Strength")
			_balance = TopBar.Balance.new()
			_balance.custom_minimum_size = Vector2(0, 18)
			_balance.mouse_filter = Control.MOUSE_FILTER_STOP # for its tooltip
			_balance_row.add_child(_balance)
			_forecast = UiTheme.label(_balance_row, "") # beside the bar: a line of its own pushed the buttons off a full panel
			_forecast.name = "Forecast"
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(row)
	flow_a = UiTheme.button(row, "", Vector2(240, 52))
	flow_a.pressed.connect(_flow_a_pressed)
	flow_x = UiTheme.button(row, "", Vector2(240, 52))
	flow_x.pressed.connect(_ask_auto_resolve)
	flow_w = UiTheme.button(row, "Withdraw", Vector2(240, 52))
	flow_w.tooltip_text = "Call the attack off. Your army stays where it is and has no moves left this turn; a siege goes on."
	flow_w.pressed.connect(_withdraw)


## `tone`: "" (a question: bare plate, blood heading), "victory" (iron plate, gold), "defeat" (blood plate, light text) or
## "draw" (iron plate, light text). The sides, the ground and the balance bar stay hidden until the caller shows them.
func _show_flow(
		mode: String,
		title: String,
		body: String,
		a_text: String,
		x_text := "",
		tone := "",
) -> void:
	_flow_mode = mode
	_flow_title.text = title
	_flow_body.text = body
	_flow_body.visible = body != ""
	_flow_tone = tone
	var plate := UiTheme.box(Color.TRANSPARENT, Color.TRANSPARENT, 0, false)
	var ink := UiTheme.BLOOD
	match tone:
		"victory":
			plate = UiTheme.box(TopBar.IRON, UiTheme.GOLD, 3)
			ink = UiTheme.GOLD
		"defeat":
			plate = UiTheme.box(UiTheme.BLOOD, UnitCard.RED, 3)
			ink = UiTheme.TEXT
		"draw":
			plate = UiTheme.box(TopBar.IRON, TopBar.IRON_EDGE, 3)
			ink = UiTheme.TEXT
	plate.set_content_margin_all(8)
	_flow_plate.add_theme_stylebox_override(&"panel", plate)
	_flow_title.add_theme_color_override(&"font_color", ink)
	_flow_sides.visible = false
	_flow_ground.visible = false
	_flow_weather.visible = false
	_balance_row.visible = false
	flow_a.text = a_text
	flow_x.text = x_text
	flow_x.visible = x_text != ""
	flow_w.visible = mode == "battle" and current.can_withdraw()
	map.lock(true)
	_flow.visible = true
	flow_a.grab_focus()


func _hide_flow() -> void:
	if _flow.visible:
		_flow.visible = false
		map.lock(false)


func _flow_a_pressed() -> void:
	match _flow_mode:
		"battle":
			_fight()
		"summary":
			_advance()


func _build_menu() -> void:
	_menu = ColorRect.new()
	(_menu as ColorRect).color = Color(0, 0, 0, 0.7)
	_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu.theme = UiTheme.make()
	_menu.visible = false
	_layer.add_child(_menu)
	_menu_centre = CenterContainer.new()
	_menu_centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu.add_child(_menu_centre)
	var p := PanelContainer.new()
	_menu_centre.add_child(p)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	p.add_child(box)
	UiTheme.heading(box, "Menu")
	_menu_buttons.resume = UiTheme.button(box, "Resume", Vector2(640, 52))
	_menu_buttons.resume.pressed.connect(close_menu)
	for slot in SLOT_ROWS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		box.add_child(row)
		var save := UiTheme.button(row, "", Vector2(355, 52))
		save.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		save.pressed.connect(_ask_save.bind(slot))
		var load_b := UiTheme.button(row, "Load", Vector2(140, 52))
		load_b.pressed.connect(_ask_load.bind(slot))
		_menu_buttons["save" + slot.trim_prefix("slot")] = save
		_menu_buttons["load" + slot.trim_prefix("slot")] = load_b
	_menu_buttons.loadauto = UiTheme.button(box, "", Vector2(640, 52))
	_menu_buttons.loadauto.pressed.connect(_ask_load.bind("auto"))
	_menu_buttons.options = UiTheme.button(box, "Options", Vector2(640, 52))
	_menu_buttons.options.pressed.connect(_open_options)
	_menu_buttons.quit = UiTheme.button(box, "Quit to main menu", Vector2(640, 52))
	_menu_buttons.quit.pressed.connect(
		_ask.bind("Quit to the main menu?", "Turns played since the last save are lost.", "Quit", _quit_to_menu),
	)
	_menu_msg = UiTheme.label(box, "", UiTheme.FONT, UiTheme.WARN)
	_menu_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_menu_msg.custom_minimum_size.x = 640


## The full-screen "Pass to <faction>" plate between two people's turns (phase D Task 7): opaque, so the other person's fog
## and armies are never seen. A Ready plate continues.
func _build_pass() -> void:
	_pass = ColorRect.new()
	(_pass as ColorRect).color = Color(0, 0, 0, 1.0)
	_pass.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pass.theme = UiTheme.make()
	_pass.visible = false
	_layer.add_child(_pass)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pass.add_child(centre)
	var p := PanelContainer.new()
	centre.add_child(p)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 18)
	p.add_child(box)
	_pass_label = UiTheme.heading(box, "")
	_pass_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pass_label.add_theme_font_size_override("font_size", 40)
	_pass_button = UiTheme.button(box, "Ready", Vector2(320, 56))
	_pass_button.pressed.connect(_pass_ready)


## The level-up panel (phase D Part 2 Task 7): 2-3 skill cards for a hero with a pick waiting after a battle, or from the
## map's hero card (the pick survives a save and is offered again, Review Focus 4).
func _build_level() -> void:
	level_panel = LevelUpPanel.new()
	_layer.add_child(level_panel)
	level_panel.done.connect(_level_done)


## The story panel (phase 9 Part 2 Task 6): a due moment of one of the person's heroes, the next one after each pick.
func _build_story() -> void:
	story_panel = StoryPanel.new()
	_layer.add_child(story_panel)
	story_panel.done.connect(_story_done)


## The last moment was picked: the cards and bars show the trait or gold, and the map has the focus again.
func _story_done() -> void:
	map.refresh()
	map.map_control().grab_focus()


## Opens the level-up panel for the person's first hero with a pick waiting.
func _offer_level_up() -> void:
	var army := _pending_hero(current.state.current)
	if army >= 0:
		level_panel.open(current, army)


## The first army of `faction` whose hero has a level pick waiting, -1 when none.
func _pending_hero(faction: int) -> int:
	for a: Dictionary in current.state.armies:
		if a.faction == faction and int(a.get("champion", { }).get("pending", 0)) > 0:
			return a.id
	return -1


func _open_level_up(army: int) -> void:
	level_panel.open(current, army)


## A pick was made: offer the next hero with a pick waiting, or give the focus back to the summary under the panel.
func _level_done() -> void:
	_offer_level_up()
	if not level_panel.is_open() and flow_visible():
		flow_a.grab_focus()


## Slot labels from what is on disk now.
func _refresh_menu() -> void:
	var found := { }
	for e in SaveGame.slots(save_dir):
		found[e.slot] = e
	for slot in SLOT_ROWS:
		var n := slot.trim_prefix("slot")
		var e: Dictionary = found.get(slot, { })
		_menu_buttons["save" + n].text = "Save to %s%s" % [
			slot_name(slot),
			"" if e.is_empty() else " (" + describe(e) + ")",
		]
		_menu_buttons["load" + n].text = "Load"
		_menu_buttons["load" + n].disabled = e.is_empty() or e.error != ""
	var auto: Dictionary = found.get("auto", { })
	_menu_buttons.loadauto.text = "Load autosave" + (
		"" if auto.is_empty() else " (" + describe(auto) + ")"
	)
	_menu_buttons.loadauto.disabled = auto.is_empty() or auto.error != ""
	if Tutorial.lesson != "": # a lesson is neither saved nor swapped for a saved game
		for key: String in _menu_buttons:
			if key.begins_with("save") or key.begins_with("load"):
				_menu_buttons[key].disabled = true


## Save asks first when the slot already holds a game.
func _ask_save(slot: String) -> void:
	if SaveGame.slots(save_dir).any(func(e: Dictionary) -> bool: return e.slot == slot):
		_ask("Overwrite %s?" % slot_name(slot), "The game saved there is replaced.", "Overwrite", _save_to.bind(slot))
	else:
		_save_to(slot)


## Load asks first when the campaign moved on since it was started, saved or loaded.
func _ask_load(slot: String) -> void:
	if _is_dirty():
		_ask("Load this game?", "Turns played since the last save are lost.", "Load", _load_from.bind(slot))
	else:
		_load_from(slot)


func _save_to(slot: String) -> void:
	var err := SaveGame.save(current.state, slot, save_dir)
	_menu_msg.text = (
		"Saved to %s." % slot_name(slot)
		if err == OK
		else "Could not save: %s" % error_string(err)
	)
	if err == OK:
		_mark_clean()
	_refresh_menu()


func _load_from(slot: String) -> void:
	var r := SaveGame.load_slot(slot, save_dir)
	if r.error != "":
		_menu_msg.text = SaveGame.message(r.error)
		return
	current = Campaign.from_state(r.state)
	_mark_clean()
	close_menu()
	_advance()


func _quit_to_menu() -> void:
	Tutorial.stop()
	current = null
	_goto(MENU_SCENE)

# ---- dev aid: --campaign-shot ----


## The shots for a horde person (phase 8 Part 3 Task 4): a horde holds no town, so instead of the town and menu shots below,
## the map with the horde's own bar and its Encamp / Raid / Open camp plates, and the camp screen (its buildings and
## recruits). Then it quits: a horde has no city for the rest of `_shots`.
func _horde_shots(prefix: String) -> void:
	var army: Dictionary = { }
	for a: Dictionary in current.state.armies:
		if a.faction == current.state.current:
			army = a
			break
	if army.is_empty():
		get_tree().quit()
		return
	current.state.factions[current.state.current].gold = 4000 # a prop: the camp can build and hire in the picture
	current.state.factions[current.state.current].meat = 120
	current.encamp(army.id) # a prop: an encamped camp (its rows are buildable and its hires affordable)
	map.select_army(army.id)
	map.focus_on_cell(army.cell)
	await _shot(prefix + "_horde.png") # the map: the bar's meat line, the plates and the camp's tents
	show_camp(army.id)
	await _shot(prefix + "_camp.png") # the camp screen
	_close_city()
	get_tree().quit()


## The shots for a converts person (phase 8 Part 4 Task 2): the map with the Converts line in the bar and the Place
## converts plate on the selected own army, then the town's garrison panel with its own plate.
func _converts_shots(prefix: String) -> void:
	var me: int = current.state.current
	current.state.factions[me].converts = 130 # a prop: a pool of men waiting to be placed
	for a: Dictionary in current.state.armies:
		if a.faction == me:
			map.select_army(a.id)
			map.focus_on_cell(a.cell)
			break
	await _shot(prefix + "_converts.png")
	map.selected = -1
	show_city(0)
	city_screen.open_panel()
	await _shot(prefix + "_converts_panel.png")
	_close_city()


## A prop for the picture only (`--weather`): mid autumn, the regions cycling rain, fog, storm and clear, the forecast one step on.
func _weather_prop() -> void:
	current.state.turn = 2 * CampaignData.TURNS_PER_SEASON + 3
	var n := current.grid.regions(CampaignData.WEATHER_REGION)
	var now: Array[String] = []
	var next := []
	for i in n.x * n.y:
		now.append(["rain", "fog", "storm", "clear"][i % 4])
		next.append(["fog", "storm", "clear", "rain"][i % 4])
	current.state.weather = { now = now, next = next }
	current.grid.set_weather(CampaignData.WEATHER_REGION, now)


func _shots(prefix: String) -> void:
	DirAccess.make_dir_recursive_absolute(prefix.get_base_dir())
	var nodes: int = current.map().nodes.size()
	# A prop for the picture only: a Dead army on a far place, to see a rough-strength marker.
	current.add_army(1, clampi(12, 0, nodes - 1), { swarm = 663 })
	if "--weather" in OS.get_cmdline_user_args():
		_weather_prop()
	map.refresh()
	await _shot(prefix + "_map.png")
	if "--weather" in OS.get_cmdline_user_args():
		map._show_weather_tip(Vector2(640.0, 330.0)) # the plate the mouse's rest on the land brings up
		await _shot(prefix + "_weather_tip.png")
	await map.scroll_panel_to_end() # the bottom of an own city's list: its buildings
	await _shot(prefix + "_map_bottom.png")
	await map.scroll_panel_to_end(false)
	if current.is_horde(current.state.current):
		# A horde holds no town: shoot its camp screen instead of the town shots (phase 8 Part 3 Task 4).
		await _horde_shots(prefix)
		return
	if CampaignData.economy(current.faction_kind(current.state.current)).get("converts", false):
		await _converts_shots(prefix)
	if "--many-armies" in OS.get_cmdline_user_args():
		# A prop for the picture only: 20 armies on the home node, to see the side panel scroll.
		var own: int = current.state.current
		for i in 20:
			current.add_army(own, current.state.factions[own].home, { spearman = 10 + i })
		map.refresh()
		await _shot(prefix + "_many.png")
		map.select_army(current.state.armies[-1].id)
		await _shot(prefix + "_many_selected.png")
		map.selected = -1
	if "--raise" in OS.get_cmdline_user_args():
		await _raise_shots(prefix)
	map.select_army(current.state.armies[0].id) # select the army, as a click on it does
	map.focus_node(clampi(5, 0, nodes - 1))
	map.preview_to_node(clampi(5, 0, nodes - 1)) # the first click: the march shows, the second would march
	await _shot(prefix + "_path.png")
	map.selected = -1
	var home: Dictionary = current.state.cities[0]
	show_city(0)
	home.gate_hp = 1200.0 # a prop for the picture only: a damaged gate shows its line in the wall row
	city_screen.refresh()
	city_screen.build_button(CampaignData.promotes_key(current.faction_kind(current.state.current))).grab_focus() # a disabled place: its reason shows
	await _shot(prefix + "_city.png")
	city_screen.build_button("keep").pressed.emit() # the build confirm (Task 1 of phase 4)
	await _shot(prefix + "_build_confirm.png")
	city_screen._confirm.no.pressed.emit()
	home.buildings.sanctum = 1 # props for the picture only (phase 7): the sanctum and the workshop on the plan, barracks level 3
	home.buildings.workshop = 1
	home.buildings.barracks = 3
	current.assign_places()
	show_city(0)
	await _shot(prefix + "_city_roster.png")
	home.buildings.range = 0
	home.buildings.barracks = 2 # a prop for the picture only: promote buttons, the infantry open and (no range) the hunter dimmed
	home.garrison_regiments.append_array(current.state.new_regiments({ spearman = 20 })) # a prop: its Promote plate waits for barracks 3 (tier 3)
	home.garrison_regiments.append_array(current.state.new_regiments({ recruit = 25 })) # a prop: a half-empty mate, its Merge plate shows
	city_screen.refresh()
	city_screen.open_panel()
	await _shot(prefix + "_city_panel.png")
	_close_city()
	open_menu()
	await _shot(prefix + "_menu.png")
	close_menu()
	map._help.open()
	await _shot(prefix + "_help.png")
	for i in range(1, CampaignHelp.pages().size()): # the other help pages: _help2.png, _help3.png
		map._help.show_page(i)
		await _shot("%s_help%d.png" % [prefix, i + 1])
	map._help.close()
	await _hero_shots(prefix)
	var army: Dictionary = current.state.armies[0]
	# Props for the pictures only: a siege running on a foe city (one ladder built, then two), and one on the Humans'
	# own city (starving), which they sally out of. A generated map's nodes and cities differ from the hand-made map's,
	# so the target is picked from the campaign.
	var target := _foe_city()
	var target_cell: Vector2i = current.state.cities[target].cell if target >= 0 else current.node_cell(0)
	army.cell = target_cell
	army.points = 0.0
	if target >= 0:
		_prop_siege(target, current.state.current, army.id, CampaignData.LADDER_COST)
		current.state.cities[target].food = 3
	map.select_army(army.id)
	map.focus_on_cell(target_cell)
	await _shot(prefix + "_siege_waiting.png")
	army.points = CampaignData.ARMY_POINTS # a prop: the lone besieger tries to march off, the confirm opens
	map._activate(_other_node(target_cell))
	await _shot(prefix + "_leave_siege.png")
	map._no.pressed.emit()
	if target >= 0:
		current.state.cities[target].siege.ladder_points = CampaignData.LADDER_COST * CampaignData.LADDERS_TO_ASSAULT
	map.refresh()
	await _shot(prefix + "_siege_ready.png")
	var home_cell: Vector2i = current.state.cities[0].cell
	var raiders := current.add_army(1, 0, { swarm = 300 })
	current.state.armies[current.army_index(raiders)].cell = home_cell
	_prop_siege(0, 1, raiders, 0)
	current.state.cities[0].food = 0
	map.selected = -1
	map.refresh()
	map.focus_on_cell(home_cell)
	await _shot(prefix + "_siege_own.png")
	map.sally_button().pressed.emit()
	await _shot(prefix + "_battle_sally.png")
	current.state.pending_battle = { } # the prop goes away: the assault below is the one fought
	_hide_flow()
	if "--battle-panels" in OS.get_cmdline_user_args():
		# Props for the pictures only: two field battles, a victory and a defeat, with their results.
		for won in [true, false]:
			var ours := current.add_army(0, clampi(5, 0, nodes - 1), { recruit = 130, hunter = 18, squire = 8 })
			current.add_army(1, clampi(4, 0, nodes - 1), { swarm = 120, shooter = 24, charger = 10 })
			current.state.armies[current.army_index(ours)].points = CampaignData.ARMY_POINTS * 30.0 # a prop: far enough on any map
			current.move_to_node(ours, clampi(4, 0, nodes - 1))
			_advance()
			if won:
				await _shot(prefix + "_battle_field.png")
			var setup := current.battle_setup(1.0)
			var r := BattleResult.new()
			r.winner = 0 if won else 1
			r.losses = [{ }, { }]
			for i in 2:
				var left := { }
				for k: String in setup.sides[i].units:
					left[k] = floori(setup.sides[i].units[k] * (0.7 if (i == 0) == won else 0.25))
				r.survivors.append(left)
			_show_summary(_battle_info(), current.apply_result(setup, r))
			await _shot(prefix + ("_result_victory.png" if won else "_result_defeat.png"))
			_hide_flow()
	if target >= 0:
		current.state.cities[target].siege.ladder_points = CampaignData.LADDER_COST * CampaignData.LADDERS_TO_ASSAULT
		current.assault(target) # the prop: the besiegers storm at once
	_advance()
	await _shot(prefix + "_battle.png")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			_fight() # Battle reads --shot itself
			return
	get_tree().quit()


## Phase D Part 2 Task 7 props: the hire panel, a hero card on the map, the level-up panel and a camp's panel.
func _hero_shots(prefix: String) -> void:
	var own: int = current.state.current
	current.state.factions[own].gold = maxi(current.state.factions[own].gold, 2000)
	show_city(0)
	city_screen.open_panel()
	city_screen.raise_plate().pressed.emit()
	await _shot(prefix + "_hire.png")
	city_screen.close_hire()
	_close_city()
	var cell: Vector2i = current.state.cities[0].cell + Vector2i(1, 1) # a prop for the picture only: the army on open land,
	if not current.grid.inside(cell): # so the panel lists the Army section (with the hero card) without a town's buildings
		cell = current.state.cities[0].cell
	current.state.armies[0].cell = cell
	map.select_army(current.state.armies[0].id)
	map.focus_on_cell(cell)
	await _shot(prefix + "_hero.png")
	var rec: Dictionary = current.state.armies[0].champion
	rec.pending = 1 # a prop for the picture only: a pick waiting draws the level-up panel
	rec.offer = []
	_open_level_up(current.state.armies[0].id)
	await _shot(prefix + "_level.png")
	level_panel.visible = false
	rec.pending = 0
	var camp := -1
	for i in current.state.camps.size():
		if not current.state.camps[i].get("beaten", false):
			camp = i
			break
	if camp >= 0:
		var v: int = map.viewer()
		current.state.known_camps[v][camp] = current.camp_seen(current.state.camps[camp]) # a prop for the picture only
		map.selected = -1
		map.refresh()
		map.focus_on_cell(current.state.camps[camp].cell)
		await _shot(prefix + "_camp.png")


## A city of another faction (or nobody's) for the shot props, -1 when there is none.
func _foe_city() -> int:
	for i in current.state.cities.size():
		if current.state.cities[i].owner != current.state.current:
			return i
	return -1


## A map node whose cell is not `cell`, for a march in the shot props.
func _other_node(cell: Vector2i) -> int:
	for n in current.map().nodes.size():
		if current.node_cell(n) != cell:
			return n
	return 0


## A prop for the pictures only: `city` appears besieged by `faction` with `army` and `ladders` built.
func _prop_siege(city: int, faction: int, army: int, ladders: int) -> void:
	current.state.cities[city].siege = {
		faction = faction,
		armies = [army],
		turns = 0,
		ladder_points = ladders,
		men = Regiments.men(current.state.armies[current.army_index(army)].regiments),
	}


## `--raise` (phase 4 Task 2): the town panel after raising an army (_raise_panel.png) and its army picker open
## (_raise_picker.png), the map with two own armies in Harrowgate (_raise_map2.png), then with three and one in the
## field (_raise_map.png). Props for the pictures only: gold, the ruin held (room for a third army), the army in the
## field.
func _raise_shots(prefix: String) -> void:
	var own: int = current.state.current
	current.state.factions[own].gold = 2000
	current.state.cities[1].owner = own
	show_city(0)
	city_screen.open_panel()
	city_screen.raise_plate().pressed.emit()
	var offer := city_screen.hire_offer()
	if not offer.is_empty():
		city_screen.hire_card(offer[0]).pressed.emit()
	city_screen.garrison_card("recruit").pressed.emit()
	city_screen.garrison_card("hunter").pressed.emit()
	await _shot(prefix + "_raise_panel.png")
	city_screen.army_picker().show_popup()
	await _shot(prefix + "_raise_picker.png")
	city_screen.army_picker().get_popup().hide()
	_close_city()
	map.refresh()
	await _shot(prefix + "_raise_map2.png")
	show_city(0)
	city_screen.open_panel()
	city_screen.raise_plate().pressed.emit()
	var offer2 := city_screen.hire_offer()
	if not offer2.is_empty():
		city_screen.hire_card(offer2[0]).pressed.emit()
	city_screen.garrison_card("recruit").pressed.emit()
	_close_city()
	current.add_army(own, 5, { spearman = 30, archer = 20 })
	map.refresh()
	await _shot(prefix + "_raise_map.png")


func _shot(path: String) -> void:
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	print("SHOT ", path, " err=", get_viewport().get_texture().get_image().save_png(path))
