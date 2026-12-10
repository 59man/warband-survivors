extends RefCounted
## The campaign map screen, the campaign scene around it and the main menu: focus movement, selecting an army by its
## banner pin and moving it, clearing, the march path and reachable places, decoration clear of roads and cities,
## ending the turn, rough enemy strength, text size and screen bounds, saves from the menus.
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
	# one turn's points, enough for the whole cell path to the next place
	c.state.armies[0].points = c.grid.path_cost(c.grid.path(c.node_cell(0), c.node_cell(5)))
	m.node_buttons[5].grab_focus()
	_key(KEY_ENTER)
	T.eq(c.state.armies[0].cell, c.node_cell(5), "army moved to node 5")
	T.near(c.state.armies[0].points, 0.0, 0.01, "the whole march's points used")


func test_left_click_moves_the_selected_army() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	_key(KEY_ENTER)
	c.state.armies[0].points = CampaignData.ARMY_POINTS * 30.0
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = m.node_buttons[4].get_global_rect().get_center()
	_send(e)
	T.eq(c.state.armies[0].cell, c.node_cell(4), "left click moved the army")


## The winner of a field battle on an enemy city's node must be able to send its army to that same node to besiege it.
func test_left_click_on_the_enemy_city_the_army_stands_on_besieges_it() -> void:
	var c := Campaign.create(1)
	c.state.armies[0].cell = c.node_cell(3) # Duskhallow, the Dead's walled town
	var m := _map(c)
	m.selected = c.state.armies[0].id
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = m.node_buttons[3].get_global_rect().get_center()
	_send(e)
	T.eq(c.besieged_city(0), 3, "the siege began")
	var again: float = c.state.armies[0].points
	_send(e)
	T.eq(c.siege_of(3).armies, [0], "a second click changes nothing")
	T.eq(c.state.armies[0].points, again, "and costs nothing")


func test_left_click_on_the_own_city_the_army_stands_on_does_nothing() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	m.selected = c.state.armies[0].id
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = m.node_buttons[0].get_global_rect().get_center()
	_send(e)
	T.eq(c.state.armies[0].points, CampaignData.ARMY_POINTS, "no move spent")
	T.eq(m._msg.text, "", "no message")


func test_b_deselects() -> void:
	var m := _map(Campaign.create(1))
	_key(KEY_ENTER)
	T.ok(m.selected >= 0, "selected")
	_pad(JOY_BUTTON_B)
	T.eq(m.selected, -1, "deselected")


func _click(pos: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = button
		e.pressed = down
		e.position = pos
		e.global_position = pos
		_send(e)


func test_click_on_own_army_pin_selects_it() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	var id: int = c.state.armies[0].id
	var pin := m.army_pin(id)
	T.ok(pin != null and pin.focus_mode == Control.FOCUS_ALL, "own army has a focusable pin")
	T.eq(m.selected, -1, "nothing selected yet")
	_click(pin.get_global_rect().get_center())
	T.eq(m.selected, id, "left click on the banner selects the army")
	T.ok(m.path_points().is_empty(), "no path while focus is on the army's own place")


func test_a_on_army_pin_selects_and_b_clears() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	var id: int = c.state.armies[0].id
	m.army_pin(id).grab_focus()
	_pad(JOY_BUTTON_A)
	T.eq(m.selected, id, "A on the banner selects")
	T.ok("march" in m.next_text(), "the panel says what to do next: " + m.next_text())
	_pad(JOY_BUTTON_B)
	T.eq(m.selected, -1, "B clears")
	T.ok("Select an army" in m.next_text(), "and says how to select: " + m.next_text())


func test_dpad_reaches_the_army_pin() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	_action(&"ui_up") # from Harrowgate: its army's banner stands above the castle
	T.eq(vp.gui_get_focus_owner(), m.army_pin(c.state.armies[0].id), "D-pad up reaches the banner")
	_action(&"ui_down")
	T.eq(_focus_node(m), 0, "and down goes back to the city")


func test_esc_clears_a_selection_before_the_menu() -> void:
	var s := _scene()
	var id: int = s.current.state.armies[0].id
	s.map.army_pin(id).pressed.emit()
	T.eq(s.map.selected, id, "selected")
	_key(KEY_ESCAPE)
	T.eq(s.map.selected, -1, "Esc clears the selection")
	T.ok(not s.menu_open, "and does not open the menu")
	_key(KEY_ESCAPE)
	T.ok(s.menu_open, "Esc with nothing selected opens the menu")


func test_path_only_for_the_selected_army() -> void:
	var c := Campaign.create(1)
	var second := c.add_army(0, 10, { recruit = 20 })
	var dead := c.add_army(1, 12, { swarm = 100 })
	var m := _map(c)
	# a march's points on the cell grid: home's nearest road places, as the old two road steps marked
	c.state.armies[0].points = 15.0
	T.eq(m.army_pin(dead), null, "no pin button for another faction's army")
	m.node_buttons[5].grab_focus()
	T.ok(m.path_points().is_empty(), "no path without a selection")
	T.ok(m.reachable().is_empty(), "nothing marked without a selection")
	m.army_pin(c.state.armies[0].id).pressed.emit()
	m.node_buttons[5].grab_focus()
	var p := m.path_points()
	var home_centre: Vector2 = m.node_pos_at(c.grid.centre(c.state.armies[0].cell))
	T.eq(p[0], home_centre, "the path starts at the selected army")
	T.eq(p[p.size() - 1], m.node_pos_at(c.grid.centre(c.node_cell(5))), "and ends at the focused place")
	var r := m.reachable()
	r.sort()
	T.eq(r, [4, 5, 10] as Array[int], "places within the march's points are marked")
	m.army_pin(second).pressed.emit()
	m.node_buttons[5].grab_focus()
	T.eq(
		m.path_points()[0],
		m.node_pos_at(c.grid.centre(c.state.armies[c.army_index(second)].cell)),
		"selecting the other army moves the path to it",
	)


func test_decoration_clear_of_roads_and_cities() -> void:
	var m := _map(Campaign.create(1))
	var deco := m.decoration()
	T.ok(deco.size() >= 10, "mountains and forests placed: %d" % deco.size())
	var kinds := { }
	var top_keep: int = CampaignData.BUILDINGS.keep.levels.size()
	for d in deco:
		kinds[d.kind] = true
		var ctr: Vector2 = d.centre
		T.ok(MapScreen.MAP_RECT.grow(-d.radius).has_point(ctr), "%s inside the map" % d.kind)
		for road: Array in CampaignData.MAP.roads:
			var q := Geometry2D.get_closest_point_to_segment(
				ctr,
				m.node_pos(road[0]),
				m.node_pos(road[1]),
			)
			T.ok(q.distance_to(ctr) >= d.radius, "%s at %s clear of road %s" % [d.kind, ctr, road])
		for n in CampaignData.MAP.nodes.size():
			if CampaignData.MAP.nodes[n].city == "":
				continue
			var plate := m.city_plate(n, top_keep)
			T.ok(
				ctr.clamp(plate.position, plate.end).distance_to(ctr) >= d.radius,
				"%s clear of city %d" % [d.kind, n],
			)
	T.ok(kinds.has("mountain") and kinds.has("forest"), "both kinds")
	var again := _map(Campaign.create(2)).decoration()
	T.eq(again.size(), deco.size(), "same map, same decoration")
	T.eq(again[0].pos, deco[0].pos, "same places")


func test_panel_frame_inside_the_screen() -> void:
	var m := _map(Campaign.create(1))
	m.node_buttons[1].grab_focus() # the longest city name
	var panels := m.get_children().filter(
		func(ch: Node) -> bool:
			return ch is PanelContainer and ch.visible,
	)
	T.eq(panels.size(), 1, "one side panel")
	var r: Rect2 = panels[0].get_global_rect()
	T.ok(
		r.end.x <= MapScreen.PANEL_RECT.end.x + 0.5,
		"panel frame not pushed past its rect: %s" % r,
	)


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
	T.ok("-%d upkeep" % c.upkeep(0) in m.bar_text(), "and the upkeep: " + m.bar_text())


func test_the_upkeep_label_explains_support_in_its_tooltip() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	var tip: String = m._bar_income.tooltip_text
	T.ok("troops %d / support %d" % [roundi(c.feed(0)), c.support(0)] in tip, "troops over support: " + tip)
	T.ok("x%d" % CampaignData.OVER_SUPPORT_UPKEEP in tip, "says what is above the support costs: " + tip)
	T.eq(m._bar_income.mouse_filter, Control.MOUSE_FILTER_STOP, "the label takes the pointer, or no tooltip shows")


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
	(s.map.find_child("Menu", true, false) as Button).pressed.emit()
	T.ok(s.menu_open, "the Game menu plate in the map's top bar opens it too")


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


func _first(root: Node, type: String) -> Node:
	for ch in root.get_children():
		if ch.is_class(type):
			return ch
		var f := _first(ch, type)
		if f != null:
			return f
	return null


func _button(root: Node, text: String) -> Button:
	for w in _widgets(root):
		if w is Button and (w as Button).text == text:
			return w
	return null


## 20 armies of the faction on turn stand on its home node: the panel keeps its rect with nothing selected, with an
## army selected and on a road, End turn stays on screen, the list scrolls and Help does not touch the panel.
func test_panel_never_changes_size() -> void:
	var c := Campaign.create(1)
	var home: int = c.state.factions[c.state.current].home
	for i in 20:
		c.add_army(c.state.current, home, { spearman = 10 + i })
	var m := _map(c)
	var panel: Control = _first(m, "PanelContainer")
	var end := _button(m, "End turn")
	var scroll: ScrollContainer = _first(m, "ScrollContainer")
	var help := _button(m, "Help")
	var wanted := MapScreen.PANEL_RECT
	var check := func(what: String) -> void:
		T.eq(panel.get_global_rect(), wanted, what + ": panel rect")
		T.ok(SCREEN.encloses(end.get_global_rect()), what + ": End turn on screen")
		T.ok(wanted.encloses(end.get_global_rect()), what + ": End turn inside the panel")
		T.ok(wanted.encloses(scroll.get_global_rect()), what + ": list inside the panel")
		T.ok(not help.get_global_rect().intersects(wanted), what + ": Help clear of the panel")
	await tree.process_frame
	check.call("nothing selected")
	T.ok(
		scroll.get_v_scroll_bar().max_value > scroll.get_v_scroll_bar().page,
		"20 armies need the list to scroll",
	)
	var id: int = c.state.armies[0].id
	m.army_pin(id).pressed.emit()
	await tree.process_frame
	T.eq(m.selected, id, "an army is selected")
	check.call("army selected")
	m.node_buttons[(home + 1) % m.node_buttons.size()].grab_focus()
	await tree.process_frame
	check.call("another place focused")
	T.ok(not (m._next.get_parent() as Control).get_global_rect().intersects(scroll.get_global_rect()), "next line clear of list")
	m.free()


func test_the_river_nodes_draw_a_river_across_the_road() -> void:
	var m := _map(Campaign.create(1))
	var marks: Array[Dictionary] = m.river_marks()
	T.eq(marks.size(), 2, "two river marks")
	var seen: Array[int] = []
	for k in marks:
		seen.append(k.node)
		T.eq(CampaignData.MAP.nodes[k.node].ground, "river", "on a river ground")
		T.eq(k.at, m.node_pos(k.node), "at the node")
		T.ok(k.length >= 50.0, "long enough to read")
	seen.sort()
	T.eq(seen, [6, 11], "nodes 6 and 11")
	# the river runs across the road: its direction is square to the road through the node
	var road: Vector2 = (m.node_pos(7) - m.node_pos(1)).normalized()
	for k in marks:
		if k.node == 6:
			T.ok(absf(k.along.dot(road)) < 0.01, "square to the road")
