extends RefCounted
## The campaign map screen (phase D Task 7: the 3D view), the campaign scene around it and the main menu: selecting an
## army and marching it with clicks, clearing, the march path, ending the turn, rough enemy strength, text size and
## screen bounds, saves from the menus. Input goes through the viewport like real input.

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
	CampaignScene.save_dir = "user://test_runner_saves" # never the owner's saves
	Settings.battle_size = _saved_size


func _map(c: Campaign) -> MapScreen:
	var m := MapScreen.new()
	vp.add_child(m)
	m.size = Vector2(SCREEN.size)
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


func _click(pos: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = button
		e.pressed = down
		e.position = pos
		e.global_position = pos
		_send(e)


## One right click: the selected army marches there.
func _march(m: MapScreen, node: int) -> void:
	m.focus_node(node)
	_click(m.node_pos(node), MOUSE_BUTTON_RIGHT)


## The mouse rests over a node: the path shows (what the 0.1 s still-mouse timer calls).
func _hover(m: MapScreen, node: int) -> void:
	m.focus_node(node)
	m.hover_at(m.node_pos(node) - Vector2(0.0, MapScreen.TOP_H))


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


func test_select_army_and_move_it() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	m.select_army(c.state.armies[0].id)
	T.eq(m.selected, c.state.armies[0].id, "army selected")
	# one turn's points, enough for the whole cell path to the next place
	c.state.armies[0].points = c.grid.path_cost(c.grid.path(c.node_cell(0), c.node_cell(5)))
	_march(m, 5)
	T.eq(c.state.armies[0].cell, c.node_cell(5), "army moved to node 5")
	T.near(c.state.armies[0].points, 0.0, 0.01, "the whole march's points used")


func test_right_click_moves_the_selected_army() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	m.select_army(c.state.armies[0].id)
	c.state.armies[0].points = CampaignData.ARMY_POINTS * 30.0
	_march(m, 4)
	T.eq(c.state.armies[0].cell, c.node_cell(4), "one right click moved the army")


## The winner of a field battle on an enemy city's cell must be able to send its army to that same cell to besiege it.
func test_right_click_on_the_enemy_city_the_army_stands_on_besieges_it() -> void:
	var c := Campaign.create(1)
	c.state.armies[0].cell = c.node_cell(3) # Duskhallow, the Dead's walled town
	var m := _map(c)
	m.select_army(c.state.armies[0].id)
	m.focus_node(3)
	var p := m.node_pos(3)
	_click(p, MOUSE_BUTTON_RIGHT)
	T.eq(c.besieged_city(0), 3, "the siege began")
	var again: float = c.state.armies[0].points
	_click(p, MOUSE_BUTTON_RIGHT)
	T.eq(c.siege_of(3).armies, [0], "a second click changes nothing")
	T.eq(c.state.armies[0].points, again, "and costs nothing")


func test_right_click_on_the_own_city_the_army_stands_on_does_nothing() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	m.select_army(c.state.armies[0].id)
	m.focus_node(0)
	_click(m.node_pos(0), MOUSE_BUTTON_RIGHT)
	T.eq(c.state.armies[0].points, CampaignData.ARMY_POINTS, "no move spent")
	T.eq(m._msg.text, "", "no message")


func test_b_deselects() -> void:
	var m := _map(Campaign.create(1))
	m.select_army(m.c.state.armies[0].id)
	T.ok(m.selected >= 0, "selected")
	_pad(JOY_BUTTON_B)
	T.eq(m.selected, -1, "deselected")


func test_click_on_own_army_selects_it() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	var id: int = c.state.armies[0].id
	T.eq(m.selected, -1, "nothing selected yet")
	m.focus_node(0)
	_click(m.node_pos(0))
	T.eq(m.selected, id, "left click on the army selects it")
	T.ok(m.path_points().is_empty(), "no path while the army's own cell is clicked")


func test_select_army_and_pad_b_clears() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	var id: int = c.state.armies[0].id
	m.select_army(id)
	T.eq(m.selected, id, "select_army selects")
	_pad(JOY_BUTTON_B)
	T.eq(m.selected, -1, "B clears")


func test_esc_clears_a_selection_before_the_menu() -> void:
	var s := _scene()
	var id: int = s.current.state.armies[0].id
	s.map.select_army(id)
	T.eq(s.map.selected, id, "selected")
	_key(KEY_ESCAPE)
	T.eq(s.map.selected, -1, "Esc clears the selection")
	T.ok(not s.menu_open, "and does not open the menu")
	_key(KEY_ESCAPE)
	T.ok(s.menu_open, "Esc with nothing selected opens the menu")


func test_path_only_for_the_selected_army() -> void:
	var c := Campaign.create(1)
	var second := c.add_army(0, 10, { recruit = 20 })
	var m := _map(c)
	c.state.armies[0].points = 15.0
	T.ok(m.path_points().is_empty(), "no path without a selection")
	T.ok(m.reachable().is_empty(), "nothing marked without a selection")
	m.select_army(c.state.armies[0].id)
	_hover(m, 5)
	var p := m.path_points()
	var home_centre: Vector2 = m.screen_of(c.state.armies[0].cell)
	T.eq(p[0], home_centre, "the path starts at the selected army")
	T.eq(p[p.size() - 1], m.screen_of(c.node_cell(5)), "and ends at the hovered place")
	T.ok(m.reachable().size() >= 1, "places within the march's points are marked")
	m.select_army(second)
	_hover(m, 5)
	T.eq(
		m.path_points()[0],
		m.screen_of(c.state.armies[c.army_index(second)].cell),
		"selecting the other army moves the path to it",
	)


func test_y_opens_an_own_city_only() -> void:
	var m := _map(Campaign.create(1))
	var opened := []
	m.city_opened.connect(opened.append)
	m.focus_node(0)
	_pad(JOY_BUTTON_Y)
	T.eq(opened, [0], "Y on Harrowgate opens city 0")
	m.focus_node(2) # Vellmoor is the Dead's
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
	T.eq(vp.gui_get_focus_owner(), s.map.map_control(), "focus back on the map")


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
	T.eq([ArmyPanel.rough(60), ArmyPanel.rough(3), ArmyPanel.rough(196), ArmyPanel.rough(260)], [60, 10, 200, 300], "tens for a small troop, hundreds above")


## A new campaign opens with the goal, the rivals and the nearest unclaimed town, known through the fog (playtest choice B).
func test_a_campaign_opens_with_the_goal_and_the_nearest_town() -> void:
	var c := Campaign.from_state(Campaign.generated(5, "medium", "humans", 4))
	c.open_campaign()
	var m := _map(c)
	var rows: Array = m._report._rows.get_children()
	T.eq(m._report._title.text, "Your campaign begins", "the heading")
	T.ok("Goal: " in rows[0].text, "the goal first")
	T.eq(rows.filter(func(b: Button) -> bool: return "Rival: " in b.text).size(), 3, "each rival")
	T.ok("Unclaimed town: " in rows[-1].text, "the town: " + rows[-1].text)
	rows[-1].pressed.emit()
	var town: int = c.state.city_at_cell(m._focus_cell)
	T.ok(town >= 0 and c.state.cities[town].owner == -1, "a click goes there")
	T.ok(c.has_seen(0, m._focus_cell) and not c.known_city(0, town).is_empty(), "and it is known")
	T.ok(c.state.factions[1].get("news", []).is_empty(), "the computer's factions are told nothing")


## A new turn says what was built, who joined and what it cost, once (playtest 2026-12: gold went without a word).
func test_a_new_turn_tells_what_happened() -> void:
	var c := Campaign.create(1)
	var home: Dictionary = c.state.cities[c.state.city_at_cell(c.node_cell(c.state.factions[0].home))]
	home.building = { key = "market", turns_left = 1 }
	home.garrison_regiments[0].men -= 10
	c.state.factions[0].gold = 5000
	var before: int = 5000 + c.income(0) - c.upkeep(0)
	c._new_round()
	var m := _map(c)
	var said := " ".join(m._report._rows.get_children().map(func(b: Button) -> String: return b.text))
	T.ok(m._report.visible and "Market level 2 built." in said, "the market: " + said)
	T.ok("men join your regiments: %d gold." % (before - c.state.factions[0].gold) in said, "the refill and its price: " + said)
	T.eq(c.take_news(0), [], "told once")
	m._focus_cell = Vector2i.ZERO
	m._report._rows.get_children().filter(func(b: Button) -> bool: return "Market" in b.text)[0].pressed.emit()
	T.eq(m._focus_cell, home.cell, "a click goes there")
	c._claim(c.state.cities.find(home), 1)
	m.open(c)
	T.ok("is lost to" in m._report._rows.get_child(0).text, "a lost town is told")
	m.open(c)
	T.ok(not m._report.visible, "nothing new, no list")


## The list of what happened is still there after a save made later in the turn is loaded; the next turn starts a new one.
func test_the_news_come_back_with_a_loaded_campaign() -> void:
	var c := Campaign.create(1)
	c.take_news(0) # the opening
	c.end_turn()
	c.state.current = 0
	c._tell(0, "Market level 2 built.", c.state.cities[0].cell)
	var m := _map(c)
	var lines := func() -> Array: return m._report._rows.get_children().map(func(b: Button) -> String: return b.text)
	var first: Array = lines.call()
	T.eq(first.size(), 1, "only this turn's line: %s" % [first])
	var back := Campaign.from_state(CampaignState.from_dict(bytes_to_var(var_to_bytes(c.state.to_dict()))))
	m.open(back)
	T.ok(m._report.visible, "the list is there again")
	T.eq(lines.call(), first, "with the same line")
	m.open(back)
	T.ok(not m._report.visible, "coming back from a battle does not show it once more")
	back.end_turn()
	T.ok(not back.state.factions[0].has("told"), "the turn is over")


## A foe that came into sight since the last turn ended is told once; one seen before is not.
func test_a_foe_in_sight_is_told() -> void:
	var c := Campaign.create(1)
	var mine: Dictionary = c.state.armies.filter(func(a: Dictionary) -> bool: return a.faction == 0)[0]
	var foe := mine.duplicate(true)
	foe.id = 999
	foe.faction = 1
	foe.cell += Vector2i(-4, 0) # in sight, but not beside the town
	c.take_news(0)
	c.state.factions[0].seen = c._foes_in_sight(0)
	c.state.armies.append(foe)
	T.eq(c.take_news(0).filter(func(n: Dictionary) -> bool: return n.icon == "eye").size(), 1, "it is new")
	c.state.factions[0].seen = c._foes_in_sight(0)
	T.eq(c.take_news(0), [], "seen before")


## Playtest round 3 (2026-12): a foe stood beside a town for turns and only its first sight was told.
func test_a_foe_beside_a_town_is_told_every_turn() -> void:
	var c := Campaign.create(1)
	var home: int = c.state.city_at_cell(c.state.armies[0].cell)
	var foe := c.add_army(1, 0, { swarm = 300 })
	c.state.armies[c.army_index(foe)].cell = c.state.cities[home].cell + Vector2i(-1, 0)
	c.update_sight(0)
	T.eq(c.foe_near(home), foe, "it stands by the town")
	for turn in 2:
		c.state.factions[0].seen = [foe] # as the end of his turn leaves it
		var news := c.take_news(0)
		T.eq(news.size(), 1, "one line, turn %d: %s" % [turn, news])
		T.ok(news[0].text.begins_with("Foe at "), news[0].text)
	T.eq(c.take_news(0), [], "once a turn")
	var r := RealmRibbon.new()
	vp.add_child(r)
	r.show_realm(c, -1)
	T.ok("a foe stands by" in (r.find_child("City%d" % home, true, false) as Button).tooltip_text, "and the list on the left says so")
	c.state.armies[c.army_index(foe)].cell = c.state.cities[home].cell + Vector2i(-4, 0)
	T.eq(c.foe_near(home), -1, "gone")


func test_top_bar_and_income() -> void:
	var c := Campaign.create(1)
	T.eq(c.income(0), 90, "city 50 + market level 1: 40")
	var m := _map(c)
	T.ok("Lantern" in m.bar_text(), "names the faction whose turn it is: " + m.bar_text())
	T.ok(
		"Turn 1" in m.bar_text() and "400" in m.bar_text() and "%+d" % (90 - c.upkeep(0)) in m.bar_text(),
		"turn, gold, income: " + m.bar_text(),
	)
	T.ok("-%d upkeep" % c.upkeep(0) in m._bar_income.tooltip_text, "and the upkeep in its tooltip: " + m._bar_income.tooltip_text)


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
	T.ok(s._ask_dlg.is_open, "Load asks when the turns since the save would be lost")
	T.eq(s.current.state.turn, 5, "and nothing is loaded yet")
	s._ask_dlg.no.pressed.emit()
	T.eq(s.current.state.turn, 5, "No keeps the game")
	s.menu_button("save1").pressed.emit()
	T.ok(s._ask_dlg.is_open, "Save asks over a filled slot")
	s._ask_dlg.no.pressed.emit()
	s.menu_button("load1").pressed.emit()
	s._ask_dlg.yes.pressed.emit()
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


func test_main_menu_options_opens_and_closes() -> void:
	var m := _menu()
	m.button("options").pressed.emit()
	T.ok(not m.button("new").is_visible_in_tree(), "the buttons are hidden under the Options screen")
	var o: OptionsScreen = null
	for c in m.get_children():
		if c is OptionsScreen:
			o = c
	T.ok(o != null, "the Options screen is open")
	o.close()
	T.ok(m.button("new").is_visible_in_tree(), "the menu is back")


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


## With two people on one machine a "Pass to <faction>" plate comes up between their turns (phase D Task 7).
func test_pass_screen_between_people() -> void:
	var c := Campaign.create(1)
	c.state.factions[1].controller = "human" # two people play
	CampaignScene.current = c
	var s: CampaignScene = load("res://game/campaign_scene.tscn").instantiate()
	vp.add_child(s)
	T.ok(not s.pass_open(), "the first person's turn needs no pass")
	s._end_turn()
	T.ok(s.pass_open(), "the second person's turn opens the pass plate")
	T.ok("Pass to" in s.pass_text(), "the plate names who plays next: " + s.pass_text())
	s.pass_ready_button().pressed.emit()
	T.ok(not s.pass_open(), "Ready continues")
	T.eq(s.current.state.current, 1, "the second person's turn is shown")


## A full army (20 regiments) selected, and another place focused after: the army panel stays on screen at its size,
## clear of the hero card, the minimap and End turn; its cards scroll.
func test_panel_never_changes_size() -> void:
	var c := Campaign.create(1)
	var home: int = c.state.factions[c.state.current].home
	var id: int = c.state.armies[0].id
	var counts := { }
	for k: String in ["spearman", "archer", "crossbowman", "halberdier", "knight"]:
		counts[k] = Regiments.size_of(k) * 4
	var a: Dictionary = c.state.armies[c.army_index(id)]
	a.regiments = c.state.new_regiments(counts)
	var m := _map(c)
	var panel := m.find_child("ArmyPanel", true, false) as Control
	var others: Array[Control] = []
	for n: String in ["HeroCard", "Minimap", "EndTurn"]:
		others.append(m.find_child(n, true, false) as Control)
	m.select_army(id)
	await tree.process_frame
	var wanted := panel.get_global_rect()
	var check := func(what: String) -> void:
		T.eq(panel.get_global_rect(), wanted, what + ": panel rect")
		T.ok(SCREEN.encloses(panel.get_global_rect()), what + ": panel on screen")
		for o in others:
			T.ok(not o.visible or not o.get_global_rect().intersects(panel.get_global_rect()), what + ": clear of " + o.name)
	check.call("full army selected")
	T.ok((a.regiments as Array).size() >= 20, "the army is full: %d" % (a.regiments as Array).size())
	m.focus_node((home + 1) % c.map().nodes.size())
	await tree.process_frame
	check.call("another place focused")
	m.free()


## The number on an army is how many armies the viewer sees on that cell, shown only when more than one (never its men).
## The armies-on-cell number labels of an army node (not the men shield's "Men" label).
func _count_labels(n: Node3D) -> Array:
	return n.find_children("*", "Label3D", true, false).filter(func(l: Node) -> bool: return l.name != "Men")


func test_army_number_counts_armies_on_cell() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	var own: Dictionary = c.state.armies[0]
	var lone: Node3D = m._view.army_node(own.id)
	T.ok(lone != null, "the own army is drawn")
	if lone == null:
		return
	T.eq(_count_labels(lone).size(), 0, "one army on its cell: no number")
	var twin: Dictionary = own.duplicate(true)
	twin.id = c.state.next_army_id
	c.state.next_army_id += 1
	c.state.armies.append(twin) # a second army on the same cell
	m.refresh()
	var labels := _count_labels(m._view.army_node(own.id))
	T.eq(labels.size(), 1, "two armies on the cell: a number")
	if labels.size() == 1:
		T.eq((labels[0] as Label3D).text, "2", "the number is the armies there")


## Review fix: the minimap shows no ground the viewer has never seen (the same fog as the 3D map), dims ground seen
## before but out of sight now, and shows ground in sight at full colour.
func test_minimap_ground_keeps_the_fog() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	var v := m.viewer()
	var img: Image = m._minimap_ground()
	var seen: PackedByteArray = c.state.seen[v]
	var sight := c.in_sight(v)
	var unseen := 0
	var lit := 0
	for i in seen.size():
		var cell := Vector2i(i % c.grid.size.x, i / c.grid.size.x)
		var col := img.get_pixelv(cell)
		if seen[i] == 0:
			unseen += 1
			T.ok(col.is_equal_approx(MapScreen.UNKNOWN_GROUND), "never-seen cell %s is unknown" % cell)
		elif sight[i] != 0:
			lit += 1
			T.ok(not col.is_equal_approx(MapScreen.UNKNOWN_GROUND), "a cell in sight shows its ground")
	T.ok(unseen > 0 and lit > 0, "the start has seen and unseen cells: %d unseen, %d in sight" % [unseen, lit])


## Phase 10 Part 3 Task 4: the season and the turn in it in the top bar, and the weather line for a cell.
func test_the_top_bar_shows_the_season_by_turn() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	var per := CampaignData.TURNS_PER_SEASON
	T.eq(m._bar_season.text, "Spring 1/%d" % per, "turn 1 is spring 1")
	c.state.turn = per + 3
	m.refresh()
	T.eq(m._bar_season.text, "Summer 3/%d" % per, "turn %d is summer 3" % (per + 3))
	c.state.turn = 3 * per + per
	m.refresh()
	T.eq(m._bar_season.text, "Winter %d/%d" % [per, per], "the last turn of winter")
	T.ok("Winter" in m.bar_text(), "the single-line bar carries it: " + m.bar_text())
	m.free()


func test_the_weather_line_gives_now_and_next_with_the_march_cost() -> void:
	var c := Campaign.create(1)
	var side := CampaignData.WEATHER_REGION
	var n := c.grid.regions(side)
	var now: Array[String] = []
	now.resize(n.x * n.y)
	now.fill("rain")
	c.grid.set_weather(side, now)
	var next := []
	next.resize(n.x * n.y)
	next.fill("storm")
	c.state.weather.next = next
	var m := _map(c)
	var line := m.weather_text(Vector2i(2, 2))
	T.ok(line.begins_with("Rain now"), line)
	T.ok(line.contains("marching costs %d %% more" % roundi((GameData.weather("rain").map_cost_mult - 1.0) * 100.0)), "the map cost: " + line)
	T.ok(line.ends_with("Storm next turn"), line)
	now.fill("clear")
	c.grid.set_weather(side, now)
	T.ok(m.weather_text(Vector2i(2, 2)).begins_with("Clear now, "), "clear shows no effect: " + m.weather_text(Vector2i(2, 2)))
	m.free()
