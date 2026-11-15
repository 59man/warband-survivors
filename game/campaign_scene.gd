class_name CampaignScene
extends Node
## The campaign as a scene: owns the Campaign (static `current`, so it survives a battle scene), shows the map, saves
## slot "auto" at the start of every human turn, and has the in-game menu (Esc / Start): Save, Load, Quit to main menu.
## Dev aid: `-- --campaign-shot=<prefix>` (given to the main menu) saves <prefix>_map.png, _path.png,
## _city.png, _city_panel.png and _menu.png, then quits. It saves to user://shot_saves, never to the real slots.

const MENU_SCENE := "res://game/main_menu.tscn"
const SHOT_SAVES := "user://shot_saves"
const SLOT_ROWS: Array[String] = ["slot1", "slot2", "slot3"]

static var current: Campaign
static var save_dir := SaveGame.DIR

var map: MapScreen
var city_screen: CityScreen
var menu_open := false
var ui_sound: UiSound
var _layer: CanvasLayer
var _menu: Control
var _menu_buttons := { }
var _menu_msg: Label


## "turn 4, 2026-11-15 12:30" for a loadable save, a short reason for the others. `entry` is a SaveGame.slots() row.
static func describe(entry: Dictionary) -> String:
	if entry.error != "":
		return "cannot be loaded"
	var local: float = entry.saved_at + Time.get_time_zone_from_system().bias * 60.0
	return "turn %d, %s" % [entry.turn, Time.get_datetime_string_from_unix_time(int(local), true).left(
			16
		)]


## "Slot 2" / "Autosave" for a SaveGame slot name.
static func slot_name(slot: String) -> String:
	return "Autosave" if slot == "auto" else "Slot " + slot.trim_prefix("slot")


func _ready() -> void:
	Controls.ensure()
	var shot := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--campaign-shot="):
			shot = a.get_slice("=", 1)
	if shot != "":
		save_dir = SHOT_SAVES
	ui_sound = UiSound.new()
	add_child(ui_sound)
	if current == null:
		current = Campaign.create(randi())
	_layer = CanvasLayer.new()
	add_child(_layer)
	map = MapScreen.new()
	_layer.add_child(map)
	map.end_turn_pressed.connect(_end_turn)
	map.city_opened.connect(show_city)
	map.army_moved.connect(_after_move)
	city_screen = CityScreen.new()
	city_screen.visible = false
	_layer.add_child(city_screen)
	city_screen.closed.connect(_close_city)
	_build_menu()
	_advance()
	if shot != "":
		_shots.call_deferred(shot)


func show_map() -> void:
	map.open(current)


## The city screen over the map; the map takes no input until it closes.
func show_city(city: int) -> void:
	map.lock(true)
	city_screen.visible = true
	city_screen.open(current, city)


func _close_city() -> void:
	city_screen.visible = false
	map.refresh()
	map.lock(false)


## Runs the campaign to the next thing that needs the person.
func _advance() -> void:
	var r := current.advance()
	match r.kind:
		"turn":
			SaveGame.save(current.state, "auto", save_dir)
			show_map()
		"battle":
			show_map()
			map.say("A battle is waiting here. Battles are not handed over yet.")
		_:
			show_map()
			map.say("The campaign is over.")


func _end_turn() -> void:
	current.end_turn()
	ui_sound.bell()
	_advance()


func _after_move() -> void:
	if not current.state.pending_battle.is_empty():
		_advance()

# ---- the in-game menu ----


func open_menu() -> void:
	_refresh_menu()
	menu_open = true
	map.lock(true)
	_menu.visible = true
	_menu_buttons.resume.grab_focus()


func close_menu() -> void:
	menu_open = false
	_menu.visible = false
	map.lock(false)


func menu_button(key: String) -> Button:
	return _menu_buttons.get(key)


func _unhandled_input(e: InputEvent) -> void:
	if map.confirm_open:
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


func _build_menu() -> void:
	_menu = ColorRect.new()
	(_menu as ColorRect).color = Color(0, 0, 0, 0.7)
	_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu.theme = UiTheme.make()
	_menu.visible = false
	_layer.add_child(_menu)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu.add_child(centre)
	var p := PanelContainer.new()
	centre.add_child(p)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	p.add_child(box)
	UiTheme.label(box, "Menu", UiTheme.TITLE, UiTheme.GOLD)
	_menu_buttons.resume = UiTheme.button(box, "Resume", Vector2(640, 52))
	_menu_buttons.resume.pressed.connect(close_menu)
	for slot in SLOT_ROWS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		box.add_child(row)
		var save := UiTheme.button(row, "", Vector2(355, 52))
		save.pressed.connect(_save_to.bind(slot))
		var load_b := UiTheme.button(row, "Load", Vector2(275, 52))
		load_b.pressed.connect(_load_from.bind(slot))
		_menu_buttons["save" + slot.trim_prefix("slot")] = save
		_menu_buttons["load" + slot.trim_prefix("slot")] = load_b
	_menu_buttons.loadauto = UiTheme.button(box, "", Vector2(640, 52))
	_menu_buttons.loadauto.pressed.connect(_load_from.bind("auto"))
	_menu_buttons.quit = UiTheme.button(box, "Quit to main menu", Vector2(640, 52))
	_menu_buttons.quit.pressed.connect(_quit_to_menu)
	_menu_msg = UiTheme.label(box, "", UiTheme.FONT, Color("#e08a6a"))
	_menu_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_menu_msg.custom_minimum_size.x = 640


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


func _save_to(slot: String) -> void:
	var err := SaveGame.save(current.state, slot, save_dir)
	_menu_msg.text = "Saved to %s." % slot_name(slot) if err == OK else "Could not save: %s" % error_string(
		err
	)
	_refresh_menu()


func _load_from(slot: String) -> void:
	var r := SaveGame.load_slot(slot, save_dir)
	if r.error != "":
		_menu_msg.text = SaveGame.message(r.error)
		return
	current = Campaign.from_state(r.state)
	close_menu()
	_advance()


func _quit_to_menu() -> void:
	current = null
	get_tree().change_scene_to_file(MENU_SCENE)

# ---- dev aid: --campaign-shot ----


func _shots(prefix: String) -> void:
	DirAccess.make_dir_recursive_absolute(prefix.get_base_dir())
	# A prop for the picture only: a Dead army on the road, to see a rough-strength marker.
	current.add_army(1, 12, { swarm = 663 })
	map.refresh()
	await _shot(prefix + "_map.png")
	map.node_buttons[0].pressed.emit() # select the army, as A does
	map.node_buttons[5].grab_focus()
	await _shot(prefix + "_path.png")
	map.selected = -1
	var home: Dictionary = current.state.cities[0]
	show_city(0)
	city_screen.build_button("barracks").grab_focus() # a disabled place: its reason shows
	await _shot(prefix + "_city.png")
	home.buildings.barracks = 2 # a prop for the picture only: promote buttons and every recruit available
	city_screen.refresh()
	city_screen.open_panel()
	await _shot(prefix + "_city_panel.png")
	_close_city()
	open_menu()
	await _shot(prefix + "_menu.png")
	get_tree().quit()


func _shot(path: String) -> void:
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	print("SHOT ", path, " err=", get_viewport().get_texture().get_image().save_png(path))
