extends RefCounted
## Phase 4 Task 1 (owner: no misclick marches): on the campaign map a left click selects and never moves anything, a
## right click on a place marches the selected army, a left click on empty map, on a place without the army, or Esc
## deselects. The pad keeps A (march) and B (deselect). Input goes through the viewport like real input.

const SCREEN := Rect2(0, 0, 1280, 800)
const EMPTY := Vector2(900, 700) # inside the map, on no place

var tree: SceneTree
var vp: SubViewport


func needs_tree() -> bool:
	return true


func setup() -> void:
	Controls.ensure()
	vp = SubViewport.new()
	vp.size = Vector2i(1280, 800)
	tree.root.add_child(vp)


func teardown() -> void:
	vp.free()


func _map(c: Campaign) -> MapScreen:
	var m := MapScreen.new()
	vp.add_child(m)
	m.size = Vector2(SCREEN.size) # a map loose in a viewport has no size; in the scene its parent gives it one
	m.open(c)
	return m


func _send(e: InputEvent) -> void:
	vp.push_input(e, true)


func _click(pos: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = button
		e.pressed = down
		e.position = pos
		e.global_position = pos
		_send(e)


func _at(m: MapScreen, n: int) -> Vector2:
	return m.node_buttons[n].get_global_rect().get_center()


func _key(key: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = key
		e.keycode = key
		e.pressed = down
		_send(e)


func test_left_click_on_a_place_does_not_march_the_selected_army() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	m.selected = c.state.armies[0].id
	_click(_at(m, 5))
	T.eq(c.state.armies[0].node, 0, "the army did not move")
	T.eq(c.state.armies[0].moves_left, CampaignData.ARMY_MOVES, "and spent nothing")
	T.eq(m.selected, -1, "a left click on a place without the army deselects")
	T.eq(vp.gui_get_focus_owner(), m.node_buttons[5], "and puts the cursor on that place")


func test_left_click_on_the_place_of_an_own_army_selects_it() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	_click(_at(m, 0))
	T.eq(m.selected, c.state.armies[0].id, "left click on the army's place selects the army")
	T.eq(c.state.armies[0].node, 0, "and moves nothing")


func test_right_click_marches_and_the_path_follows_the_pointer() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	m.selected = c.state.armies[0].id
	m.node_buttons[4].mouse_entered.emit()
	T.ok(not m.path_points().is_empty(), "the path is drawn while the pointer is over a place")
	_click(_at(m, 4), MOUSE_BUTTON_RIGHT)
	T.eq(c.state.armies[0].node, 4, "right click marched the army")


func test_right_click_with_no_moves_left_says_so() -> void:
	var c := Campaign.create(1)
	c.state.armies[0].moves_left = 0
	var m := _map(c)
	m.selected = c.state.armies[0].id
	_click(_at(m, 4), MOUSE_BUTTON_RIGHT)
	T.eq(c.state.armies[0].node, 0, "nothing moved")
	T.ok("no moves" in m._msg.text, "it says why: " + m._msg.text)


func test_right_click_without_a_selection_does_nothing() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	_click(_at(m, 4), MOUSE_BUTTON_RIGHT)
	T.eq(c.state.armies[0].node, 0, "an unselected army stays")


func test_esc_and_a_left_click_on_empty_map_deselect() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	m.selected = c.state.armies[0].id
	_key(KEY_ESCAPE)
	T.eq(m.selected, -1, "Esc deselects")
	m.selected = c.state.armies[0].id
	_click(EMPTY)
	T.eq(m.selected, -1, "a left click on empty map deselects")
	T.eq(c.state.armies[0].node, 0, "and moves nothing")


func test_right_click_march_guards() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	m.selected = c.state.armies[0].id
	_click(_at(m, 4), MOUSE_BUTTON_RIGHT)
	T.eq(c.state.armies[0].node, 4, "marched")
	var left: int = c.state.armies[0].moves_left
	T.ok(not m._glide.is_empty(), "the pin is gliding")
	_click(_at(m, 5), MOUSE_BUTTON_RIGHT)
	T.eq(c.state.armies[0].node, 4, "a right click while the march glides moves nothing")
	T.eq(c.state.armies[0].moves_left, left, "and costs nothing")
	m._glide.clear()
	_click(_at(m, 4), MOUSE_BUTTON_RIGHT)
	T.eq(c.state.armies[0].moves_left, left, "a right click on the army's own place costs nothing")
	c.state.armies[0].moves_left = 0
	_click(_at(m, 5), MOUSE_BUTTON_RIGHT)
	T.eq(c.state.armies[0].node, 4, "no move with 0 moves left")


func test_the_pad_still_marches_with_a_and_b_deselects() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	_key(KEY_ENTER) # A on Harrowgate selects its army
	T.eq(m.selected, c.state.armies[0].id, "A selects")
	m.node_buttons[5].grab_focus()
	_key(KEY_ENTER)
	T.eq(c.state.armies[0].node, 5, "A on a place marches the selected army")
	m.selected = c.state.armies[0].id
	var e := InputEventJoypadButton.new()
	e.button_index = JOY_BUTTON_B
	e.pressed = true
	_send(e)
	T.eq(m.selected, -1, "B deselects")


func test_empty_army_says_why_it_cannot_march() -> void:
	var c := Campaign.create(1)
	c.state.factions[0].gold = 1000
	var id := c.raise_army(0)
	var m := _map(c)
	m.army_pin(id).pressed.emit()
	m._move_selected(4)
	T.eq(c.state.armies[c.army_index(id)].node, 0, "it stays")
	T.ok("nobody" in m._msg.text, "the map says why: " + m._msg.text)
