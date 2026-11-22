extends RefCounted
## Phase 6 Task 1 (owner: left click selects and marches, right click unselects): on the campaign map a left click on an
## army selects it, a left click on a place with an army selected marches there, a right click anywhere or Esc deselects
## and a right click never marches. The pad keeps A (march) and B (deselect). Input goes through the viewport like real input.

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


func test_left_click_on_a_place_marches_the_selected_army_and_the_path_follows_the_pointer() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	m.selected = c.state.armies[0].id
	m.node_buttons[4].mouse_entered.emit()
	T.ok(not m.path_points().is_empty(), "the path is drawn while the pointer is over a place")
	_click(_at(m, 4))
	T.eq(c.state.armies[0].node, 4, "left click marched the army")


func test_left_click_on_a_banner_selects_and_on_an_own_army_place_selects() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	_click(_at(m, 0))
	T.eq(m.selected, c.state.armies[0].id, "left click on the army's place selects the army")
	T.eq(c.state.armies[0].node, 0, "and moves nothing")
	m.selected = -1
	m.army_pin(c.state.armies[0].id).pressed.emit()
	T.eq(m.selected, c.state.armies[0].id, "a click on the banner selects it")


func test_left_click_with_nothing_selected_marches_nothing() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	_click(_at(m, 4))
	T.eq(c.state.armies[0].node, 0, "an unselected army stays")
	T.eq(m.selected, -1, "and nothing got selected")


func test_right_click_deselects_and_never_marches() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	m.selected = c.state.armies[0].id
	_click(_at(m, 4), MOUSE_BUTTON_RIGHT)
	T.eq(c.state.armies[0].node, 0, "a right click on a place moves nothing")
	T.eq(m.selected, -1, "it deselects")
	m.selected = c.state.armies[0].id
	_click(EMPTY, MOUSE_BUTTON_RIGHT)
	T.eq(m.selected, -1, "a right click on empty map deselects")
	m.selected = c.state.armies[0].id
	_click(m.army_pin(c.state.armies[0].id).get_global_rect().get_center(), MOUSE_BUTTON_RIGHT)
	T.eq(m.selected, -1, "a right click on the banner deselects")
	T.eq(c.state.armies[0].node, 0, "still home")


func test_esc_deselects_and_a_left_click_on_empty_map_does_nothing() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	m.selected = c.state.armies[0].id
	_click(EMPTY)
	T.eq(m.selected, c.state.armies[0].id, "a left click on empty map keeps the selection")
	_key(KEY_ESCAPE)
	T.eq(m.selected, -1, "Esc deselects")


func test_left_click_march_guards() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	m.selected = c.state.armies[0].id
	_click(_at(m, 4))
	T.eq(c.state.armies[0].node, 4, "marched")
	var left: int = c.state.armies[0].moves_left
	T.ok(not m._glide.is_empty(), "the pin is gliding")
	_click(_at(m, 5))
	T.eq(c.state.armies[0].node, 4, "a left click while the march glides moves nothing")
	T.eq(c.state.armies[0].moves_left, left, "and costs nothing")
	m._glide.clear()
	_click(_at(m, 4))
	T.eq(c.state.armies[0].moves_left, left, "a left click on the army's own place costs nothing")
	m.selected = c.state.armies[0].id
	c.state.armies[0].moves_left = 0
	_click(_at(m, 5))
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
