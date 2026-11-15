extends RefCounted
## The city screen: the town plan with a Button per building, the X panel with recruiting, garrison, army transfer and
## promotion, and its place in the campaign scene. Input goes through the viewport like real input.

const DIR := "user://test_city_saves"
const SCREEN := Rect2(0, 0, 1280, 800)

var tree: SceneTree
var vp: SubViewport


func needs_tree() -> bool:
	return true


func setup() -> void:
	Controls.ensure()
	vp = SubViewport.new()
	vp.size = Vector2i(1280, 800)
	tree.root.add_child(vp)
	DirAccess.make_dir_recursive_absolute(DIR)
	CampaignScene.save_dir = DIR


func teardown() -> void:
	vp.free()
	CampaignScene.current = null
	CampaignScene.save_dir = SaveGame.DIR


func _screen(c: Campaign, city := 0) -> CityScreen:
	var s := CityScreen.new()
	vp.add_child(s)
	s.open(c, city)
	return s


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


func test_a_row_and_a_place_per_building() -> void:
	var s := _screen(Campaign.create(1))
	for key: String in CampaignData.BUILDINGS:
		var name: String = CampaignData.BUILDINGS[key].name
		T.ok(s.row_text(key).begins_with(name), "row for " + key + ": " + s.row_text(key))
		T.ok(s.build_button(key) != null, "a place for " + key)
		T.ok(s.build_button(key).text.begins_with(name), "the place says " + name)
	T.eq(vp.gui_get_focus_owner(), s.build_button("keep"), "focus starts on the keep")


func test_dpad_moves_between_places() -> void:
	var s := _screen(Campaign.create(1))
	_action(&"ui_left")
	var first := vp.gui_get_focus_owner()
	T.ok(first != s.build_button("keep"), "left leaves the keep")
	T.ok(s.focused_key() != "keep", "the screen knows which place is focused: " + s.focused_key())
	_action(&"ui_right")
	T.eq(vp.gui_get_focus_owner(), s.build_button("keep"), "right comes back to the keep")


func test_focused_place_gets_the_red_ink_outline() -> void:
	var s := _screen(Campaign.create(1))
	var keep := s.build_button("keep")
	var rects := s.focus_outlines()
	T.eq(rects.size(), 1, "one outline on the keep")
	T.ok(
		rects[0].encloses(Rect2(keep.position, keep.size)),
		"round the keep's place: %s" % rects[0],
	)
	_action(&"ui_left")
	var moved := s.focus_outlines()
	T.ok(moved[0] != rects[0], "the outline follows the cursor")
	s.build_button("wall").grab_focus()
	T.eq(s.focus_outlines().size(), 2, "the wall's place also outlines the gate")
	s.build_button("towers").grab_focus()
	var layout: Dictionary = CityLayouts.BY_SIZE[s.c.state.cities[0].size]
	T.eq(
		s.focus_outlines().size(),
		1 + layout.towers.size(),
		"the towers' place outlines every tower block",
	)
	s.open_panel()
	s.close_panel()
	T.ok(not s.focus_outlines().is_empty(), "still outlined after the panel closes")


func test_actions_show_their_keys_and_back_leaves() -> void:
	var s := _screen(Campaign.create(1))
	var closed := []
	s.closed.connect(
		func():
			closed.append(1),
	)
	T.ok("Esc" in _hint_text(s.back_button()), "Back shows Esc: " + _hint_text(s.back_button()))
	T.ok(s.back_button().text == "Back to the map", "Back says where it goes")
	T.ok("Enter" in s.row_text("keep"), "the build row names the key: " + s.row_text("keep"))
	s.back_button().pressed.emit()
	T.eq(closed.size(), 1, "the Back button leaves the screen")
	s.open_panel()
	T.ok("Esc" in _hint_text(s._panel_box.get_node("Close")), "the panel's Close shows Esc")


func _hint_text(b: Button) -> String:
	for ch in b.get_children():
		if ch is Label:
			return (ch as Label).text
	return ""


func test_market_build_costs_gold_and_shows_turns() -> void:
	var c := Campaign.create(1)
	c.state.cities[0].buildings.keep = 2 # the keep-level rule
	var s := _screen(c)
	T.ok(
		"250 g" in s.row_text("market") and "3 turns" in s.row_text("market"),
		"next level: " + s.row_text("market"),
	)
	T.ok(not s.build_button("market").disabled, "market may be built")
	s.build_button("market").pressed.emit()
	T.eq(c.state.factions[0].gold, 150, "gold 400 - 250")
	T.ok(
		"Building: 3 turns" in s.row_text("market"),
		"row shows the build: " + s.row_text("market"),
	)
	T.ok(s.build_button("keep").disabled, "only one build at a time")
	T.ok("Already building" in s.row_text("keep"), "and says why")


func test_barracks_disabled_with_reason() -> void:
	var c := Campaign.create(1)
	var s := _screen(c)
	T.ok(s.build_button("barracks").disabled, "barracks level 2 needs keep level 2")
	T.ok(
		"Needs keep level 2" in s.row_text("barracks"),
		"reason readable: " + s.row_text("barracks"),
	)
	s.build_button("barracks").pressed.emit()
	T.eq(c.state.factions[0].gold, 400, "a disabled place builds nothing")
	s.build_button("barracks").grab_focus()
	T.eq(
		s.focused_key(),
		"barracks",
		"a disabled place still takes the cursor, so its reason can be read",
	)


func test_x_opens_the_panel_and_recruit_adds_ten() -> void:
	var c := Campaign.create(1)
	var s := _screen(c)
	T.ok(not s.panel_open, "plan first")
	_pad(JOY_BUTTON_X)
	T.ok(s.panel_open, "X opens the panel")
	T.ok(s.is_ancestor_of(vp.gui_get_focus_owner()), "focus inside")
	T.ok(not s.recruit_button("recruit").disabled, "recruit may be hired")
	T.ok(s.recruit_button("squire").disabled, "squire needs barracks level 2")
	T.ok("Needs barracks level 2" in s.recruit_button("squire").text, "reason on the button")
	s.recruit_button("recruit").pressed.emit()
	T.eq(c.state.cities[0].garrison.recruit, 70, "10 recruits joined the garrison")
	T.eq(c.state.factions[0].gold, 200, "for 200 g")
	T.eq(s.garrison_count("recruit"), 70, "and the panel shows it")


func test_recruit_list_follows_the_faction() -> void:
	var c := Campaign.create(1)
	c.state.cities[0].owner = 1 # the Hollow Host holds Harrowgate for this test
	var s := _screen(c)
	s.open_panel()
	T.ok(s.recruit_button("swarm") != null, "that faction's troops")
	T.ok(s.recruit_button("recruit") == null, "and only those")


func test_transfer_moves_ten_each_way() -> void:
	var c := Campaign.create(1)
	var s := _screen(c)
	s.open_panel()
	var army: Dictionary = c.state.armies[0]
	var before: int = army.units.spearman
	s.transfer_button("spearman", false).pressed.emit() # army to garrison
	T.eq(army.units.spearman, before - 10, "10 left the army")
	T.eq(c.state.cities[0].garrison.spearman, 10, "10 joined the garrison")
	T.eq(s.army_count("spearman"), before - 10, "the panel shows it")
	s.transfer_button("spearman", true).pressed.emit()
	T.eq(army.units.spearman, before, "and back")
	T.ok(not c.state.cities[0].garrison.has("spearman"), "garrison key gone at zero")
	s.transfer_button("recruit", true).pressed.emit() # garrison to army
	T.eq(c.state.cities[0].garrison.recruit, 50, "ten at a time")
	T.eq(s.garrison_count("recruit"), 50, "the panel follows")


func test_no_army_no_transfer() -> void:
	var c := Campaign.create(1)
	c.state.armies[0].node = 4
	var s := _screen(c)
	s.open_panel()
	T.ok(s.transfer_button("recruit", true).disabled, "no army here, nothing to move")
	T.ok(s.transfer_button("recruit", false).disabled, "either way")


func test_promote_needs_barracks_two() -> void:
	var c := Campaign.create(1)
	var s := _screen(c)
	s.open_panel()
	T.ok(s.promote_button("recruit") == null, "no promote button at barracks level 1")
	s.close_panel()
	c.state.cities[0].buildings.barracks = 2
	s.open_panel()
	var b := s.promote_button("recruit")
	T.ok(b != null and not b.disabled, "promote offered at barracks level 2")
	b.pressed.emit()
	T.eq(c.state.cities[0].garrison.recruit, 50, "10 recruits promoted")
	T.eq(c.state.cities[0].garrison.spearman, 10, "to spearmen")
	T.eq(c.state.factions[0].gold, 100, "at 30 g each")
	T.ok(s.promote_button("spearman") == null, "spearmen go no further")


func test_b_and_esc_close_the_panel_then_the_screen() -> void:
	var s := _screen(Campaign.create(1))
	var closed := []
	s.closed.connect(
		func():
			closed.append(1),
	)
	_pad(JOY_BUTTON_X)
	_pad(JOY_BUTTON_B)
	T.ok(not s.panel_open, "B closes the panel")
	T.eq(closed.size(), 0, "not the screen")
	T.eq(vp.gui_get_focus_owner(), s.build_button("keep"), "focus back on the place")
	_action(&"ui_cancel")
	T.eq(closed.size(), 1, "ui_cancel closes the screen")
	_key(KEY_X)
	_key(KEY_ESCAPE)
	_key(KEY_ESCAPE)
	T.eq(closed.size(), 2, "Esc closes the panel, then the screen")


func test_text_size_and_bounds() -> void:
	var c := Campaign.create(1)
	c.state.cities[0].buildings.keep = 2
	c.state.cities[0].buildings.barracks = 2
	var s := _screen(c)
	_check_text_and_bounds(s, "plan")
	s.open_panel()
	_check_text_and_bounds(s, "panel")
	s.close_panel()
	s.build_button("market").pressed.emit()
	_check_text_and_bounds(s, "plan while building")


func test_in_the_campaign_scene() -> void:
	CampaignScene.current = Campaign.create(1)
	var scene: CampaignScene = load("res://game/campaign_scene.tscn").instantiate()
	vp.add_child(scene)
	_pad(JOY_BUTTON_Y)
	T.ok(scene.city_screen.visible, "Y opens the city screen")
	_action(&"ui_right")
	T.ok(scene.city_screen.is_ancestor_of(vp.gui_get_focus_owner()), "the D-pad moves in the city, not the map")
	_pad(JOY_BUTTON_X)
	scene.city_screen.recruit_button("recruit").pressed.emit()
	_pad(JOY_BUTTON_B)
	_key(KEY_ESCAPE)
	T.ok(not scene.city_screen.visible, "Esc closes it")
	T.ok(not scene.menu_open, "and does not also open the menu")
	T.eq(vp.gui_get_focus_owner(), scene.map.node_buttons[0], "map focus back")
	T.ok(
		"Gold 200" in scene.map.bar_text(),
		"the map shows the gold spent: " + scene.map.bar_text(),
	)


## A building key without a layout piece would be placed in the middle of the plan, over the keep: every key needs a
## place in every city size (keep, gate and towers have their own; the rest a piece named after the key).
func test_every_building_has_a_place_in_every_layout():
	for size: String in CityLayouts.BY_SIZE:
		var layout: Dictionary = CityLayouts.BY_SIZE[size]
		var pieces: Array = layout.buildings.map(
			func(b: Dictionary) -> String:
				return b.piece,
		)
		for key: String in CampaignData.BUILDINGS:
			T.ok(
				key in ["keep", "wall", "towers"] or key in pieces,
				"%s has a place in a %s" % [key, size],
			)
