extends RefCounted
## Phase 9 UI Task 2 (Total War rules): on the 3D campaign map the left button selects (one of your armies, a town, or
## nothing) and the right button orders (march, attack, siege) with one click; hovering with an army selected shows the
## march. Esc deselects. Input goes through the viewport like real input; the click tests project a map cell to the
## screen with the camera (MapScreen.screen_of). Hover is driven through MapScreen.hover_at (the 0.1 s still-mouse timer
## calls it), so the tests need no real time.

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


func teardown() -> void:
	vp.free()


func _map(c: Campaign) -> MapScreen:
	var m := MapScreen.new()
	vp.add_child(m)
	m.size = Vector2(SCREEN.size) # a map loose in a viewport has no size; in the scene its parent gives it one
	m.open(c)
	# The tests click to march: a whole turn's points and more, so a march reaches its place.
	for a: Dictionary in c.state.armies:
		if a.faction == c.state.current:
			a.points = CampaignData.ARMY_POINTS * 30.0
	return m


func _send(e: InputEvent) -> void:
	vp.push_input(e, true)


func _click(pos: Vector2, button := MOUSE_BUTTON_LEFT, shift := false) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = button
		e.pressed = down
		e.shift_pressed = shift
		e.position = pos
		e.global_position = pos
		_send(e)


## Brings map node `n` into the frame and returns its screen point.
func _at(m: MapScreen, n: int) -> Vector2:
	m.focus_node(n)
	return m.node_pos(n)


## A double click: a press and release twice, the second press carrying double_click.
func _double_click(pos: Vector2) -> void:
	for double in [false, true]:
		for down in [true, false]:
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
			e.pressed = down
			e.double_click = double
			e.position = pos
			e.global_position = pos
			_send(e)


func _key(key: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = key
		e.keycode = key
		e.pressed = down
		_send(e)


## A cell `dist` cells from `from` (Chebyshev), inside the grid, with no city on it.
func _cell_near(c: Campaign, from: Vector2i, dist: int) -> Vector2i:
	for cell: Vector2i in c.grid.circle(from, float(dist) + 0.5):
		if c.grid.inside(cell) and maxi(absi(cell.x - from.x), absi(cell.y - from.y)) == dist:
			if c.state.city_at_cell(cell) < 0:
				return cell
	return from


const R := MOUSE_BUTTON_RIGHT


func _local(m: MapScreen, cell: Vector2i) -> Vector2:
	return m.screen_of(cell) - Vector2(0.0, MapScreen.TOP_H)


func test_right_click_marches_in_one_click() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	m.selected = c.state.armies[0].id
	_click(_at(m, 4), R)
	T.eq(c.state.armies[0].cell, c.node_cell(4), "one right click marches")


func test_left_click_on_an_own_army_selects_it() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	_click(_at(m, 0))
	T.eq(m.selected, c.state.armies[0].id, "left click on the army's cell selects it")
	T.eq(c.state.armies[0].cell, c.node_cell(0), "and moves nothing")


func test_left_click_on_ground_deselects_and_never_marches() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	m.selected = c.state.armies[0].id
	var p := _at(m, 4)
	_click(p)
	_click(p)
	T.eq(c.state.armies[0].cell, c.node_cell(0), "a left click never marches")
	T.eq(m.selected, -1, "it selects nothing")


func test_right_click_with_nothing_selected_does_nothing() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	var p := _at(m, 4)
	_click(p, R)
	T.eq(c.state.armies[0].cell, c.node_cell(0), "an unselected army stays")
	T.eq(m.selected, -1, "and nothing got selected")


func test_right_click_keeps_the_selection_and_esc_deselects() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	m.selected = c.state.armies[0].id
	_click(_at(m, 4), R)
	T.eq(m.selected, c.state.armies[0].id, "a right click orders, it does not deselect")
	_key(KEY_ESCAPE)
	T.eq(m.selected, -1, "Esc deselects")


func test_right_click_march_guards() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	m.selected = c.state.armies[0].id
	_click(_at(m, 4), R)
	T.eq(c.state.armies[0].cell, c.node_cell(4), "marched")
	var left: float = c.state.armies[0].points
	T.ok(m.playing(), "the walk is playing")
	_click(_at(m, 5), R)
	T.eq(c.state.armies[0].cell, c.node_cell(4), "a click during the walk moves nothing")
	T.eq(c.state.armies[0].points, left, "and costs nothing")
	_click(_at(m, 4), R)
	T.eq(c.state.armies[0].points, left, "a right click on the army's own cell costs nothing")


## Review focus 2: no moves left, a right click on own ground plans nothing, shows the reason and never marches.
func test_right_click_with_no_moves_left_shows_the_reason() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	m.selected = c.state.armies[0].id
	c.state.armies[0].points = 0.0
	_click(_at(m, 5), R)
	T.eq(c.state.armies[0].cell, c.node_cell(0), "no move with 0 moves left")
	T.ok(m._msg.text != "", "the reason is shown")
	T.ok(m.path_points().is_empty(), "no path is drawn")


## Hover: with an army selected the still mouse plans and shows the path, cached per cell.
func test_hover_shows_the_path_and_caches_it() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	m.hover_at(_local(m, c.node_cell(4)))
	T.ok(m.path_points().is_empty(), "nothing selected, no path")
	m.selected = c.state.armies[0].id
	var cell := c.node_cell(4)
	m.focus_node(4)
	m.hover_at(_local(m, cell))
	T.ok(not m.path_points().is_empty(), "the path is drawn")
	T.eq(c.state.armies[0].cell, c.node_cell(0), "hovering moves nothing")
	m._plan["marker"] = true
	m.hover_at(_local(m, cell))
	T.ok(m._plan.has("marker"), "the same cell is not planned again")
	m.hover_at(_local(m, c.node_cell(0)))
	T.ok(m.path_points().is_empty(), "hovering the army's own cell shows no path")
	m.hover_at(_local(m, cell))
	_click(m.screen_of(cell), R)
	T.eq(c.state.armies[0].cell, cell, "the right click marches the hovered way")
	T.ok(m.path_points().is_empty(), "and the path is gone")


func test_hover_action() -> void:
	var c := Campaign.create(1)
	var a0: Dictionary = c.state.armies[0]
	var foe_cell := _cell_near(c, a0.cell, 5)
	c.state.add_army({ faction = 1, cell = foe_cell, units = { spearman = 100 }, hero = "" })
	var far := _cell_near(c, a0.cell, 14)
	c.state.add_army({ faction = 1, cell = far, units = { spearman = 100 }, hero = "" })
	var land := _cell_near(c, a0.cell, 3)
	var m := _map(c)
	m.focus_on_cell(foe_cell)
	T.eq(m.hover_action(_local(m, a0.cell)), "select", "an own army selects")
	T.eq(m.hover_action(_local(m, foe_cell)), "", "nothing selected: a foe army is not an action")
	T.eq(m.hover_action(_local(m, land)), "", "nothing selected: land is not an action")
	T.eq(m.hover_action(Vector2(-50, -50)), "", "off the map nothing")
	m.select_army(a0.id)
	T.eq(m.hover_action(_local(m, foe_cell)), "attack", "a seen foe army: attack")
	m.hover_at(_local(m, foe_cell)) # PLAY-16: hovering a foe army keeps the path and cost preview
	T.ok(not m.path_points().is_empty(), "the way to a foe army is drawn")
	T.eq(m.hover_action(_local(m, land)), "march", "land: march")
	T.eq(m.hover_action(_local(m, a0.cell)), "select", "the selected army's own cell: select")
	var foe_city := -1
	for i in c.state.cities.size():
		if c.state.cities[i].owner != c.state.current:
			foe_city = i
			break
	m.focus_on_cell(c.state.cities[foe_city].cell)
	T.eq(m.hover_action(_local(m, c.state.cities[foe_city].cell)), "siege", "a foe town: siege")


func test_double_left_on_empty_ground_centres_the_camera() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	var cell := _cell_near(c, c.node_cell(0), 4)
	m.focus_node(0)
	var before: Vector2 = m._rig.focus
	_double_click(m.screen_of(cell))
	T.ok(m._rig.focus.distance_to(c.grid.centre(cell)) < before.distance_to(c.grid.centre(cell)), "the camera moved to the cell")
	T.eq(m._focus_cell, cell, "and the panel describes it")


## Phase D Part 2 Task 2: every army has a hero, so a raised army (a lone hero) may march at once; the map moves it.
func test_a_hero_only_army_may_march() -> void:
	var c := Campaign.create(1)
	c.state.factions[0].gold = 1000
	var id := c.raise_army(0)
	var m := _map(c)
	m.select_army(id)
	m._move_selected(4)
	T.ok(c.state.armies[c.army_index(id)].cell != c.node_cell(0), "the lone hero marches")
	T.ok(not m._msg.text.contains("nobody"), "no 'nobody in it' reason any more: " + m._msg.text)


func test_a_pending_battle_blocks_a_right_click_march() -> void:
	var c := Campaign.create(1)
	c.state.armies[0].cell = c.node_cell(5)
	c.add_army(1, 6, { swarm = 100 })
	c.state.armies[0].points = CampaignData.ARMY_POINTS * 30.0
	c.move_to_node(c.state.armies[0].id, 6) # the way a battle comes about: the march meets a hostile army
	T.ok(not c.state.pending_battle.is_empty(), "a battle is pending")
	var m := _map(c)
	m.selected = c.state.armies[0].id
	var cell: Vector2i = c.state.armies[0].cell
	var left: float = c.state.armies[0].points
	_click(_at(m, 4), R)
	T.eq(c.state.armies[0].cell, cell, "a right click marches nothing while a battle is pending")
	T.eq(c.state.armies[0].points, left, "and costs nothing")


## Again on the same cell: the next army there.
func test_click_cycles_armies_on_cell() -> void:
	var c := Campaign.create(1)
	c.state.armies[0].cell = c.node_cell(5)
	var other: int = c.add_army(0, 5, { recruit = 20 })
	var m := _map(c)
	var p := _at(m, 5)
	_click(p)
	var first := m.selected
	T.ok(first == c.state.armies[0].id or first == other, "the first click selects one army there")
	_click(p)
	T.ok(m.selected != first, "the second click steps to the next")
	T.ok(m.selected == c.state.armies[0].id or m.selected == other, "it is one of the two")


## A foe army the viewer can see: a right click on it orders an attack; a left click only describes it.
func test_click_foe_attacks() -> void:
	var c := Campaign.create(1)
	var a0: Dictionary = c.state.armies[0]
	var cell := _cell_near(c, a0.cell, 5)
	var foe: int = c.state.next_army_id
	c.state.add_army({ faction = 1, cell = cell, units = { spearman = 100 }, hero = "" })
	T.ok(c.sees_army(0, foe), "the viewer sees the foe")
	var m := _map(c)
	a0.points = 2.0 # not enough to reach: the attack order is kept
	m.select_army(a0.id)
	m.focus_on_cell(cell)
	_click(m.screen_of(cell))
	T.eq(c.state.armies[c.army_index(a0.id)].target_army, -1, "a left click orders nothing")
	m.select_army(a0.id)
	_click(m.screen_of(cell), R)
	T.eq(c.state.armies[c.army_index(a0.id)].target_army, foe, "the right click ordered an attack on the foe")


## A foe army outside the viewer's sight is not drawn and not clickable.
func test_unseen_army_not_clickable() -> void:
	var c := Campaign.create(1)
	var a0: Dictionary = c.state.armies[0]
	var cell := _cell_near(c, a0.cell, 14)
	var foe: int = c.state.next_army_id
	c.state.add_army({ faction = 1, cell = cell, units = { spearman = 100 }, hero = "" })
	T.ok(not c.sees_army(0, foe), "the viewer does not see the foe")
	var m := _map(c)
	m.select_army(a0.id)
	m.focus_on_cell(cell)
	_click(m.screen_of(cell), R)
	T.eq(c.state.armies[c.army_index(a0.id)].target_army, -1, "the right click ordered no attack on an unseen army")


func test_a_left_click_on_another_own_armys_place_switches_the_selection() -> void:
	var c := Campaign.create(1)
	var other: int = c.add_army(0, 5, { recruit = 20 })
	var m := _map(c)
	m.selected = c.state.armies[0].id
	_click(_at(m, 5))
	T.eq(m.selected, other, "the click selected the army standing there")
	T.eq(c.state.armies[0].cell, c.node_cell(0), "the first army did not march")
	T.eq(c.state.armies[c.army_index(other)].cell, c.node_cell(5), "nor the second")


func test_leaving_a_siege_by_right_click_asks_first() -> void:
	var c := Campaign.create(1)
	c.state.armies[0].cell = c.node_cell(9)
	c.state.armies[0].points = CampaignData.ARMY_POINTS * 30.0
	c.move_to_node(0, 3) # Duskhallow: the army besieges it
	T.eq(c.besieged_city(0), 3, "the army besieges the town")
	var m := _map(c) # the march used the turn up; a new turn gives the points back
	m.selected = 0
	var p := _at(m, 9)
	_click(p, R)
	T.ok(m._confirm.is_open, "a right click on another place asks before leaving the siege")
	T.eq(c.state.armies[0].cell, c.node_cell(3), "nothing moved yet")
	m._confirm.no.pressed.emit()
	T.eq(c.state.armies[0].cell, c.node_cell(3), "No keeps the siege")
	_click(p, R)
	m._confirm.yes.pressed.emit()
	T.eq(c.state.armies[0].cell, c.node_cell(9), "Leave marches")


## A left click on an own city selects the town (the army is deselected) and a double click opens it; neither marches
## the army. A right click on it marches the selected army in.
func test_double_click_on_an_own_city_opens_it_without_marching() -> void:
	var c := Campaign.create(1)
	c.state.armies[0].cell = c.node_cell(4)
	var m := _map(c)
	var opened := []
	m.city_opened.connect(opened.append)
	m.selected = c.state.armies[0].id
	var left: float = c.state.armies[0].points
	var p := _at(m, 0) # Harrowgate, the human's own city
	_double_click(p)
	T.eq(opened, [0], "the double click opened the city")
	T.eq(c.state.armies[0].cell, c.node_cell(4), "and the army did not march")
	T.eq(c.state.armies[0].points, left, "no move spent")
	T.eq(m.selected, -1, "the town is selected, not the army")
	T.eq(m._focus_cell, c.node_cell(0), "the panel describes the town")
	m.selected = c.state.armies[0].id
	_click(p, R)
	T.eq(c.state.armies[0].cell, c.node_cell(0), "a right click marches into an own city")


## A click during a playback skips to the end.
func test_playback_skip() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	var a0: Dictionary = c.state.armies[0]
	var to := _cell_near(c, a0.cell, 3)
	m.play([{ army = a0.id, faction = 0, cells = [a0.cell, to], end = "" }])
	T.ok(m.playing(), "the playback runs")
	m.skip_playback()
	T.ok(not m.playing(), "skip ends it")


## BUG-17: a stale army id (a foe that was destroyed) is no foe and never wraps to armies[-1].
func test_a_stale_army_id_is_no_foe() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	T.ok(not m._is_foe_army(-1), "no army")
	T.ok(not m._is_foe_army(987654), "an id that no longer exists")
	var foe: int = c.state.next_army_id
	c.state.add_army({ faction = 1, cell = _cell_near(c, c.state.armies[0].cell, 5), units = { spearman = 10 }, hero = "" })
	T.ok(m._is_foe_army(foe), "a living foe army")


## BUG-18: an attack order is refused by the same guards as a march (no moves left says so, nothing selected is quiet).
func test_attack_order_has_the_march_guards() -> void:
	var c := Campaign.create(1)
	var a0: Dictionary = c.state.armies[0]
	var cell := _cell_near(c, a0.cell, 5)
	var foe: int = c.state.next_army_id
	c.state.add_army({ faction = 1, cell = cell, units = { spearman = 100 }, hero = "" })
	var m := _map(c)
	m._order_attack(foe) # nothing selected
	T.eq(a0.get("target_army", -1), -1, "nothing selected: no order")
	m.select_army(a0.id)
	a0.points = 0.0
	m._order_attack(foe)
	T.eq(c.state.armies[c.army_index(a0.id)].target_army, -1, "no moves left: no order")
	T.eq(m._msg.text, "This army has no moves left this turn.", "and it says why")


## BUG-16: a drag pans by vertical field of view (the same ground per pixel at any window shape), and a button released
## outside the window (a motion event with the button up) ends the drag.
func test_drag_ground_scale_and_stuck_button() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	var want := 2.0 * m._rig.distance * tan(deg_to_rad(m._rig.camera.fov * 0.5)) / m._container.size.y
	T.near(m._ground_per_px(), want, 0.0001, "the scale divides by the height (the fov is the vertical one)")
	m._left_down = true
	var e := InputEventMouseMotion.new()
	e.position = Vector2(100, 100)
	e.button_mask = 0
	m._gui_input(e)
	T.ok(not m._left_down, "a motion with the left button up ends the drag")


## BUG-19: the pre-battle hand-over (`army_moved`) waits for the end of the walk it came with.
func test_army_moved_waits_for_the_walk() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	var n := [0]
	m.army_moved.connect(func() -> void: n[0] += 1)
	m._playing = true
	m._moved()
	T.eq(n[0], 0, "not while the walk plays")
	m._finish_play()
	T.eq(n[0], 1, "at the end of the walk")
	m._moved()
	T.eq(n[0], 2, "at once when nothing plays")


## BUG-51: the march tip shows only for a march that is valid.
func test_march_tip_only_after_validation() -> void:
	var c := Campaign.create(1)
	var a0: Dictionary = c.state.armies[0]
	var m := _map(c)
	Settings.tips = true
	Settings.seen_tips = PackedStringArray()
	var cell := _cell_near(c, a0.cell, 3)
	m._order_move(cell) # nothing selected
	T.ok(m.get_node_or_null("Tip") == null, "no army selected: no tip")
	m.select_army(a0.id)
	a0.points = 0.0
	if m.get_node_or_null("Tip") != null: # the select tip, not ours
		m.get_node("Tip").free()
	m._order_move(cell)
	T.ok(m.get_node_or_null("Tip") == null, "no moves left: no tip")
	a0.points = CampaignData.ARMY_POINTS * 30.0
	m._order_move(cell)
	T.ok(m.get_node_or_null("Tip") != null, "a valid march shows the tip")
	Settings.tips = false


## BUG-51: on a cell with stacked armies a click takes the selected army, then the viewer's own.
func test_pick_prefers_selected_then_own() -> void:
	var c := Campaign.create(1)
	var a0: Dictionary = c.state.armies[0]
	var foe: int = c.state.next_army_id
	c.state.add_army({ faction = 1, cell = a0.cell, units = { spearman = 10 }, hero = "" })
	var own2: int = c.state.next_army_id
	c.state.add_army({ faction = 0, cell = a0.cell, units = { spearman = 10 }, hero = "" })
	var m := _map(c)
	m.focus_on_cell(a0.cell)
	var at := m.screen_of(a0.cell) - Vector2(0.0, MapScreen.TOP_H)
	m.select_army(own2)
	T.eq(m._view.pick(at, m._pick_order()).army, own2, "the selected army")
	m.select_army(-1)
	var got: int = m._view.pick(at, m._pick_order()).army
	T.ok(got != foe and got >= 0, "else one of the viewer's own, never the foe (got %d)" % got)


## Owner 2026-12-22: the drawn figure and the town's walls pick, not only the ground cell under them.
func test_figure_and_town_are_easy_to_click() -> void:
	var c := Campaign.create(1)
	var a0: Dictionary = c.state.armies[0]
	a0.cell = _cell_near(c, a0.cell, 4)
	var m := _map(c)
	m.focus_on_cell(a0.cell)
	m._view.update_figures()
	var px := m._view.figure_px(a0.id)
	var at := m.screen_of(a0.cell) - Vector2(0.0, MapScreen.TOP_H)
	T.eq(m._view.pick(at - Vector2(0.0, px * 0.8), []).army, a0.id, "a click on the figure's head picks the hero")
	T.ok(m._view.pick(at - Vector2(0.0, px * 0.8), [], a0.id).army != a0.id, "not while he is the one ordered")
	var home: int = c.state.city_at_cell(c.node_cell(c.state.factions[0].home))
	m.focus_on_cell(c.node_cell(c.state.factions[0].home))
	var town := m.screen_of(c.node_cell(c.state.factions[0].home)) - Vector2(0.0, MapScreen.TOP_H)
	T.eq(m._view.pick(town - Vector2(0.0, 20.0), []).city, home, "a click on the keep picks the town")


func test_ribbon_lists_and_picks() -> void:
	var c := Campaign.create(1)
	var a0: Dictionary = c.state.armies[0]
	var m := _map(c)
	var row := m._ribbon.find_child("Army%d" % a0.id, true, false) as Button
	T.ok(row != null, "the hero has a row")
	row.pressed.emit()
	T.eq(m.selected, a0.id, "a click selects him")
	var opened := [-1]
	m.city_opened.connect(func(i: int) -> void: opened[0] = i)
	m._ribbon.city_picked.emit(0, false)
	T.eq(m.selected, -1, "a town click lets the army go")
	T.eq(opened[0], -1, "and only shows the town")
	m._ribbon.city_picked.emit(0, true)
	T.eq(opened[0], 0, "a double click opens it")


func test_keys_move_the_camera_and_march_on_confirms() -> void:
	var c := Campaign.create(1)
	var a0: Dictionary = c.state.armies[0]
	var m := _map(c)
	var from: Vector2 = m._rig.focus
	Input.action_press(&"move_right")
	m._process(0.2)
	Input.action_release(&"move_right")
	T.ok(m._rig.focus.distance_to(from) > 0.5, "D moves the camera")
	var at: Vector2i = a0.cell
	a0.target = _cell_near(c, a0.cell, 3)
	m.select_army(a0.id)
	T.ok(m._army_panel._march_on.visible, "March on shows for a standing order")
	T.eq(a0.cell, at, "he waits")
	m._army_action("march_on")
	T.ok(a0.cell != at, "and goes when told")


## Phase 9 Part 3 Task 2: a battle in reach has a row on the strip; a click asks, yes sends the attack out.
func test_ribbon_lists_the_battles_in_reach() -> void:
	var c := Campaign.create(1)
	var a0: Dictionary = c.state.armies[0]
	var spot := Campaign.NO_CELL
	for o in c.grid.circle(a0.cell, 3.0):
		if c.grid.cost(o) < INF and maxi(absi(o.x - a0.cell.x), absi(o.y - a0.cell.y)) == 2 and c.state.city_at_cell(o) < 0:
			spot = o
			break
	var foe := c.state.next_army_id
	c.state.add_army({ faction = 1, cell = spot, units = { swarm = 30 } })
	T.ok(spot != Campaign.NO_CELL and c.army_index(foe) >= 0, "a foe near him")
	c.update_sight(0)
	var m := _map(c)
	var row := m._ribbon.find_child("Battle0", true, false) as Button
	T.ok(row != null, "the battle has a row")
	row.pressed.emit()
	T.ok(c.state.pending_battle.is_empty(), "a click only asks")
	m._yes.pressed.emit()
	T.ok(not c.state.pending_battle.is_empty(), "yes starts the battle")
	T.eq(c.state.armies[c.army_index(a0.id)].points, 0.0, "and ends his day")


## Playtest round 2 (2026-12): the march flag stayed as the pointer on the town screen.
func test_the_pointer_goes_back_to_plain_when_the_map_is_left() -> void:
	var m := _map(Campaign.create(1))
	Cursors.use("march")
	m.visible = false
	T.ok(Cursors.now.begins_with("point"), "plain on the town screen: " + Cursors.now)
	m._show_cursor()
	T.ok(Cursors.now.begins_with("point"), "and the late timer does not change it")


## Playtest round 3 (2026-12): an army stopped with moves left when a foe came into sight, and nothing said why.
func test_a_march_stopped_by_a_foe_in_sight_says_so() -> void:
	var c := Campaign.create(1)
	var a0: Dictionary = c.state.armies[0]
	var m := _map(c)
	m.select_army(a0.id)
	var walk := { army = a0.id, faction = 0, cells = [a0.cell, a0.cell + Vector2i(1, 0)], end = "sighted" }
	m.play([walk])
	m.skip_playback()
	T.ok("came into sight" in m._msg.text and m._msg.visible, "it says why: " + m._msg.text)
	walk.end = ""
	m.play([walk])
	m.skip_playback()
	m.select_army(a0.id)
	T.eq(m._say_after_play, "", "once")


## Playtest round 3 (2026-12): a click on a foe with one move left did nothing one could see.
func test_an_order_without_the_moves_for_a_step_says_so() -> void:
	var c := Campaign.create(1)
	var a0: Dictionary = c.state.armies[0]
	var m := _map(c)
	m.select_army(a0.id)
	a0.points = 0.01
	var from: Vector2i = a0.cell
	var foe := c.add_army(1, 0, { swarm = 50 })
	c.state.armies[c.army_index(foe)].cell = _cell_near(c, from, 4)
	c.update_sight(0)
	m._do_attack(a0.id, foe)
	m.skip_playback()
	T.eq(a0.cell, from, "no step")
	T.ok("next turn" in m._msg.text, "it says so: " + m._msg.text)
	m.say("")
	a0.points = CampaignData.ARMY_POINTS
	m._do_move(a0.id, _cell_near(c, from, 3))
	m.skip_playback()
	T.ok(a0.cell != from and not ("next turn" in m._msg.text), "with moves it goes, without a word: " + m._msg.text)
