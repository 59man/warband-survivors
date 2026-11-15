extends RefCounted
## The campaign map screen, the campaign scene around it and the main menu: focus movement, selecting and moving an
## army, ending the turn, rough enemy strength, text size and screen bounds, saves from the menus.
## Input goes through the viewport like real input.

const DIR := "user://test_map_saves"
const SCREEN := Rect2(0, 0, 1280, 800)

var tree: SceneTree
var vp: SubViewport
var _saved_size := 1.0


func needs_tree() -> bool:
	return true


func setup() -> void:
	Controls.ensure()
	vp = SubViewport.new()
	vp.size = Vector2i(1280, 800)
	tree.root.add_child(vp)
	DirAccess.make_dir_recursive_absolute(DIR)
	for f in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR.path_join(f))
	CampaignScene.save_dir = DIR
	_saved_size = Settings.battle_size


func teardown() -> void:
	vp.free()
	CampaignScene.current = null
	CampaignScene.save_dir = SaveGame.DIR
	Settings.battle_size = _saved_size


func _map(c: Campaign) -> MapScreen:
	var m := MapScreen.new()
	vp.add_child(m)
	m.open(c)
	return m


func _scene() -> CampaignScene:
	CampaignScene.current = Campaign.create(1)
	var s: CampaignScene = load("res://game/campaign_scene.tscn").instantiate()
	vp.add_child(s)
	return s


func _menu() -> MainMenu:
	var m: MainMenu = load("res://game/main_menu.tscn").instantiate()
	m.save_dir = DIR
	m.settings_path = DIR.path_join("settings.cfg")
	vp.add_child(m)
	return m


func _send(e: InputEvent) -> void:
	vp.push_input(e, true)


func _key(key: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = key
		e.keycode = key
		e.pressed = down
		_send(e)


func _pad(button: JoyButton) -> void:
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = button
		e.pressed = down
		_send(e)


func _action(name: StringName) -> void:
	for down in [true, false]:
		var e := InputEventAction.new()
		e.action = name
		e.pressed = down
		_send(e)


func _focus_node(m: MapScreen) -> int:
	return m.node_buttons.find(vp.gui_get_focus_owner())


func _widgets(root: Node, out: Array[Control] = []) -> Array[Control]:
	for ch in root.get_children():
		if (ch is Label or ch is Button) and (ch as Control).is_visible_in_tree():
			out.append(ch)
		_widgets(ch, out)
	return out


func _check_text_and_bounds(root: Node, what: String) -> void:
	var seen := 0
	for w in _widgets(root):
		seen += 1
		T.ok(
			w.get_theme_font_size(&"font_size") >= 18,
			"%s: font size of '%s'" % [what, w.get("text")],
		)
		T.ok(
			SCREEN.encloses(w.get_global_rect()),
			"%s: '%s' inside 1280x800: %s" % [what, w.get("text"), w.get_global_rect()],
		)
	T.ok(seen > 0, what + ": has text")


func test_a_button_per_node() -> void:
	var m := _map(Campaign.create(1))
	var nodes: Array = CampaignData.MAP.nodes
	T.eq(m.node_buttons.size(), nodes.size(), "a button per map node")
	for i in nodes.size():
		T.eq(
			m.node_buttons[i].text,
			nodes[i].city,
			"button %d carries the city name or is blank" % i,
		)
	T.eq(vp.gui_get_focus_owner(), m.node_buttons[0], "focus starts on the home city")


func test_dpad_moves_focus_to_a_node_on_the_right() -> void:
	var m := _map(Campaign.create(1))
	_action(&"ui_right")
	var n := _focus_node(m)
	T.ok(n > 0, "focus moved off Harrowgate")
	T.ok(
		CampaignData.MAP.nodes[n].pos.x > CampaignData.MAP.nodes[0].pos.x,
		"to a node further right",
	)


func test_select_army_and_move_it() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	_key(KEY_ENTER) # A on Harrowgate: the army stands there
	T.eq(m.selected, c.state.armies[0].id, "army selected")
	m.node_buttons[5].grab_focus()
	_key(KEY_ENTER)
	T.eq(c.state.armies[0].node, 5, "army moved to node 5")
	T.eq(c.state.armies[0].moves_left, 0, "both steps used")


func test_right_click_moves_the_selected_army() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	_key(KEY_ENTER)
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_RIGHT
	e.pressed = true
	e.position = m.node_buttons[4].get_global_rect().get_center()
	_send(e)
	T.eq(c.state.armies[0].node, 4, "right click moved the army")


func test_b_deselects() -> void:
	var m := _map(Campaign.create(1))
	_key(KEY_ENTER)
	T.ok(m.selected >= 0, "selected")
	_pad(JOY_BUTTON_B)
	T.eq(m.selected, -1, "deselected")


func test_y_opens_an_own_city_only() -> void:
	var m := _map(Campaign.create(1))
	var opened := []
	m.city_opened.connect(opened.append)
	_pad(JOY_BUTTON_Y)
	T.eq(opened, [0], "Y on Harrowgate opens city 0")
	m.node_buttons[2].grab_focus() # Vellmoor is the Dead's
	_pad(JOY_BUTTON_Y)
	T.eq(opened, [0], "not a city of the faction whose turn it is")


func test_end_turn_with_confirm() -> void:
	var s := _scene()
	T.eq(s.current.state.turn, 1, "turn 1")
	_pad(JOY_BUTTON_X)
	T.ok(s.map.confirm_open, "X asks first")
	T.eq(s.current.state.turn, 1, "nothing happened yet")
	_pad(JOY_BUTTON_B)
	T.ok(not s.map.confirm_open, "B says no")
	_key(KEY_X)
	_pad(JOY_BUTTON_A)
	T.eq(s.current.state.turn, 2, "A says yes: a new round")
	T.eq(vp.gui_get_focus_owner(), s.map.node_buttons[0], "focus back on the home city")


func test_autosave_each_turn() -> void:
	var s := _scene()
	var slots := SaveGame.slots(DIR)
	T.eq(slots.size(), 1, "one save after the first turn starts")
	T.eq(slots[0].slot, "auto", "the autosave")
	T.eq(s.current.state.turn, 1, "turn 1")


func test_rough_strength_of_other_factions() -> void:
	var c := Campaign.create(1)
	var dead := c.add_army(1, 12, { swarm = 663 })
	var m := _map(c)
	T.eq(m.marker_text(dead), "about 700", "a Dead army of 663 reads about 700")
	T.eq(m.marker_text(c.state.armies[0].id), "230", "own army is exact")


func test_top_bar_and_income() -> void:
	var c := Campaign.create(1)
	T.eq(c.income(0), 90, "city 50 + market level 1: 40")
	var m := _map(c)
	T.ok("Lantern" in m.bar_text(), "names the faction whose turn it is: " + m.bar_text())
	T.ok(
		"Turn 1" in m.bar_text() and "400" in m.bar_text() and "+90" in m.bar_text(),
		"turn, gold, income: " + m.bar_text(),
	)


func test_text_size_and_bounds() -> void:
	var s := _scene()
	_check_text_and_bounds(s, "map")
	_pad(JOY_BUTTON_X)
	_check_text_and_bounds(s, "map with the confirm")
	_pad(JOY_BUTTON_B)
	s.open_menu()
	_check_text_and_bounds(s, "in-game menu")
	var m := _menu()
	_check_text_and_bounds(m, "main menu")


func test_ingame_menu_saves_and_loads() -> void:
	var s := _scene()
	_key(KEY_ESCAPE)
	T.ok(s.menu_open, "Esc opens the menu")
	s.menu_button("save1").pressed.emit()
	var found := SaveGame.slots(DIR).filter(
		func(e):
			return e.slot == "slot1",
	)
	T.eq(found.size(), 1, "slot 1 written")
	T.eq(found[0].error, "", "and readable")
	s.current.state.turn = 5
	s.menu_button("load1").pressed.emit()
	T.eq(s.current.state.turn, 1, "loaded the saved turn")
	T.ok(not s.menu_open, "menu closed after loading")
	_key(KEY_ESCAPE)
	_key(KEY_ESCAPE)
	T.ok(not s.menu_open, "Esc again closes it")


func test_main_menu_buttons_and_continue() -> void:
	var m := _menu()
	T.ok(not m.button("continue").visible, "no Continue without a save")
	T.eq(vp.gui_get_focus_owner(), m.button("new"), "focus on New campaign")
	T.ok("Ashen Banners" in m.title_text(), "title from data")
	var c := Campaign.create(1)
	SaveGame.save(c.state, "slot2", DIR)
	var m2 := _menu()
	T.ok(m2.button("continue").visible, "Continue with a save")


func test_main_menu_battle_size_steps() -> void:
	var m := _menu()
	Settings.battle_size = 1.0
	var b := m.button("size")
	T.eq(b.text, "Battle size x1.0", "shows the size")
	b.grab_focus()
	_action(&"ui_right")
	T.eq(Settings.battle_size, 1.5, "right steps up")
	T.eq(b.text, "Battle size x1.5", "label follows")
	_action(&"ui_left")
	_action(&"ui_left")
	T.eq(Settings.battle_size, 0.75, "left steps down")
	T.eq(vp.gui_get_focus_owner(), b, "focus stays on the row")
	var cf := ConfigFile.new()
	cf.load(m.settings_path)
	T.near(float(cf.get_value("game", "battle_size", 0.0)), 0.75, 0.001, "saved")


func test_load_shows_the_message_for_an_old_save() -> void:
	SaveGame.write_file(
		DIR.path_join("slot1.save"),
		0,
		{ version = 0, saved_at = 1.0, turn = 3, state = { } },
	)
	var m := _menu()
	m.button("load").pressed.emit()
	var slot := m.slot_button("slot1")
	T.ok(slot != null, "the old save is listed")
	slot.grab_focus()
	slot.pressed.emit()
	T.eq(m.message_text(), SaveGame.message("old_version"), "the plain message")
	T.ok(m.is_ancestor_of(vp.gui_get_focus_owner()), "focus stays in the menu")
	T.eq(CampaignScene.current, null, "no campaign started")
