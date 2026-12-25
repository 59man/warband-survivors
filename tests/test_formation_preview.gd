extends RefCounted
## Owner note 67: while the right button is held the ground shows a mark for every man where the order would put him.
## The marks must equal the places the sim then gives the men. Real mouse events (Viewport.push_input). Needs the tree.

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


## Nobody is computer-played, so no foe moves while the men walk to their places.
func _start(preset: String, deploy := false) -> Battle:
	var st := Presets.make(preset, 1)
	for d in st.sides:
		d.controller = "human"
	var b: Battle = load("res://game/battle.tscn").instantiate()
	vp.add_child(b)
	b.start(st)
	if not deploy:
		b._deploy_done()
	b.camera.camera.force_update_transform()
	return b


func _button(at: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_RIGHT
	e.position = at
	e.pressed = down
	vp.push_input(e, true)


func _move(at: Vector2, paced := false) -> void:
	for b in vp.get_children():
		if b is Battle and not paced:
			b._marks_next = 0 # as if enough time had passed (Battle.MARK_PACE)
	var e := InputEventMouseMotion.new()
	e.position = at
	e.button_mask = MOUSE_BUTTON_MASK_RIGHT
	vp.push_input(e, true)


## The living, unrouted infantry of the person's side.
func _pick(b: Battle, classes := ["inf"]) -> void:
	var ids: Array[int] = []
	for u in b.sim.units:
		if u.side == b.human and not u.dead and u.band != -1 and u.cls in classes:
			ids.append(u.id)
	b.select_units(ids)


func _walk(b: Battle) -> void:
	for i in 4000:
		b.sim.step()
		var there := true
		for band: Dictionary in b.sim.sides[b.human].bands.values():
			there = there and band.anchor == band.goal and band.facing == band.goal_facing
		if there and i > 20:
			return


## Every mark is the place of one selected man and the other way round (`at`: a man's place).
func _same(b: Battle, marks: PackedVector2Array, at: Callable, what: String) -> void:
	T.eq(marks.size(), b.selection.size(), what + ": one mark per man")
	var left := { }
	for p in marks:
		left.get_or_add(Vector2i(p.floor()), []).append(p)
	var lost := 0
	for id in b.selection:
		var p: Vector2 = at.call(b.sim.units[id])
		var found := false
		for x in range(-1, 2):
			for y in range(-1, 2):
				var list: Array = left.get(Vector2i(p.floor()) + Vector2i(x, y), [])
				for i in list.size():
					if not found and list[i].distance_to(p) < 0.05:
						list.remove_at(i)
						found = true
		lost += 0 if found else 1
	T.eq(lost, 0, what + ": men with no mark at their place")


func _state(b: Battle) -> Array:
	var out := []
	for u in b.sim.units:
		out.append([u.pos, u.slot, u.slot_face, u.rank_face, u.rank, u.file, u.column, u.up_to, b.sim._wall[u.id], b.sim._lo[u.id]])
	for s in b.sim.sides:
		out.append(s.bands.duplicate(true))
	return out


func test_drag_marks_are_the_places_of_every_shape() -> void:
	for shape: String in GameData.SHAPES:
		var b := _start("field")
		_pick(b)
		b.set_shape(shape)
		var before := _state(b)
		_button(Vector2(420, 560), true)
		_move(Vector2(860, 540))
		var marks := b.view.mark_places
		T.ok(b.view.marks_visible() and marks.size() > 20, shape + ": marks while dragging (%d)" % marks.size())
		T.ok(_state(b) == before, shape + ": the preview changes nothing in the battle")
		_button(Vector2(860, 540), false)
		T.ok(b.view.mark_places == marks, shape + ": the marks stay after the order")
		_walk(b)
		_same(b, marks, func(u: SimUnit) -> Vector2: return u.slot, shape)
		b.free()


func test_drag_with_two_classes_of_regiments() -> void:
	var b := _start("field")
	_pick(b, ["inf", "rng"])
	_button(Vector2(300, 540), true)
	_move(Vector2(980, 500))
	var marks := b.view.mark_places
	_button(Vector2(980, 500), false)
	_walk(b)
	_same(b, marks, func(u: SimUnit) -> Vector2: return u.slot, "several regiments")


func test_costly_marks_wait_their_turn_but_end_where_the_pointer_rests() -> void:
	var b := _start("field")
	_pick(b)
	_button(Vector2(300, 540), true)
	_move(Vector2(980, 500))
	var first := b.view.mark_places
	b._marks_next = Time.get_ticks_msec() + 100000
	_move(Vector2(980, 300), true)
	T.ok(b.view.mark_places == first, "not yet computed again")
	b._marks_next = 0
	b._process(0.0) # the pointer rests: no further mouse event
	var last := b.view.mark_places
	T.ok(last != first, "the marks follow without another movement")
	_button(Vector2(980, 300), false)
	_walk(b)
	_same(b, last, func(u: SimUnit) -> Vector2: return u.slot, "after the wait")


func test_plain_click_held_shows_the_marks() -> void:
	var b := _start("field")
	_pick(b)
	_button(Vector2(640, 560), true)
	var marks := b.view.mark_places
	T.ok(b.view.marks_visible(), "marks while the button is held")
	_button(Vector2(640, 560), false)
	T.ok(b.view.mark_places == marks, "they stay after the click")
	_walk(b)
	_same(b, marks, func(u: SimUnit) -> Vector2: return u.slot, "plain click")


func test_deploying_marks_are_where_the_men_are_put() -> void:
	# the second drag runs along the screen's bottom, out of the zone: the order moves it in, and so must the marks
	for drag: Array in [[Vector2(420, 520), Vector2(860, 500)], [Vector2(100, 790), Vector2(1200, 780)], [Vector2(700, 430), Vector2(700, 430)]]:
		for shape: String in ["line", "square"]:
			var b := _start("field", true)
			_pick(b)
			b.set_shape(shape)
			var before := _state(b)
			_button(drag[0], true)
			if drag[0] != drag[1]:
				_move(drag[1])
			var marks := b.view.mark_places
			T.ok(b.view.marks_visible(), "marks in deployment")
			T.ok(_state(b) == before, "the preview changes nothing")
			_button(drag[1], false)
			_same(b, marks, func(u: SimUnit) -> Vector2: return u.pos, "deploy %s %s" % [shape, drag[0]])
			b.free()


func test_attack_click_shows_no_marks() -> void:
	var b := _start("field")
	_pick(b)
	var foe: SimUnit = null
	for u in b.sim.units:
		if u.side != b.human and u.band != -1:
			foe = u
			break
	b.camera.focus = foe.pos
	b.camera._process(1.0)
	b.camera.camera.force_update_transform()
	var at := b.camera.camera.unproject_position(Vector3(foe.pos.x, b.view.ground_height_at(foe.pos) + 1.0, foe.pos.y))
	T.ok(b.foe_band_at(at, Battle.PICK_PX) >= 0, "the pointer is on a foe")
	_button(at, true)
	T.ok(not b.view.marks_visible(), "held on a foe: no marks")
	_button(at, false)
	T.ok(not b.view.marks_visible(), "nor after the attack")


func test_marks_go_with_a_new_selection_or_order() -> void:
	var b := _start("field")
	_pick(b)
	_button(Vector2(640, 560), true)
	_button(Vector2(640, 560), false)
	T.ok(b.view.marks_visible(), "shown")
	b.order(BattleSim.Order.FOLLOW)
	T.ok(not b.view.marks_visible(), "another order clears them")
	_button(Vector2(640, 560), true)
	_button(Vector2(640, 560), false)
	_pick(b, ["rng"])
	b._process(BattleSim.STEP)
	T.ok(not b.view.marks_visible(), "another selection clears them")


func test_drag_along_the_wall_marks_the_places_on_top() -> void:
	var b := _start("defence")
	_pick(b, GameData.STAIR_GROUPS)
	var wall := Rect2()
	for block: Dictionary in b.sim.blocks:
		if block.piece == "wall" and block.rect.get_area() > wall.get_area():
			wall = block.rect
	var c := wall.get_center()
	var half := Vector2(wall.size.x * 0.4, 0) if wall.size.x > wall.size.y else Vector2(0, wall.size.y * 0.4)
	var marks := b.preview_order(c - half, c + half)
	var top: PackedVector2Array = marks.top
	T.ok(b.sim.kind == "siege" and b.human == b.sim.defender and top.size() > 0, "wall places are marked (%d)" % top.size())
	b.line_order(c - half, c + half)
	T.eq(b.view.mark_places.size(), marks.places.size() + top.size(), "shown after the order")
	var missed := 0
	for p in top:
		var taken := false
		for u in b.sim.units:
			taken = taken or (u.side == b.human and (u.up_to == p or (u.on_wall and u.slot == p)))
		missed += 0 if taken else 1
	T.eq(missed, 0, "every marked wall place is one a man is sent to")
