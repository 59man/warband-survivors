extends RefCounted
## Phase 4 Task 2, Ruling 4: many armies on one place. Up to RING_MAX pins fan out in a ring round the place, each its
## own click; more share one pin with a count badge, and a click on it steps through the own armies under it. Every pin
## stays on the map.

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


## The Humans' army 0 stays at Harrowgate; `n` own armies more on node `at`.
func _map(n: int, at: int) -> Array:
	var c := Campaign.create(1)
	var ids: Array[int] = []
	for i in n:
		ids.append(c.add_army(0, at, { recruit = 10 * (i + 1) }))
	var m := MapScreen.new()
	vp.add_child(m)
	m.size = Vector2(1280, 800)
	m.open(c)
	return [c, m, ids]


func _on_map(m: MapScreen, ids: Array[int], what: String) -> void:
	for id in ids:
		T.ok(MapScreen.MAP_RECT.encloses(m.pin_rect(id)), "%s: pin %d on the map %s" % [what, id, m.pin_rect(id)])


func test_one_army_one_pin() -> void:
	for at in [1, 2, 3, 5]:
		var r := _map(1, at)
		_on_map(r[1], r[2], "one at node %d" % at)
		r[1].queue_free()


func test_six_fan_out_and_each_is_its_own_click() -> void:
	for at in [1, 2, 3, 12]:
		var r := _map(MapScreen.RING_MAX, at)
		var c: Campaign = r[0]
		var m: MapScreen = r[1]
		var ids: Array[int] = r[2]
		_on_map(m, ids, "six at node %d" % at)
		for i in ids.size():
			for j in range(i + 1, ids.size()):
				T.ok(
					not m.pin_rect(ids[i]).intersects(m.pin_rect(ids[j])),
					"node %d: pins %d and %d apart" % [at, ids[i], ids[j]],
				)
		for id in ids:
			m.army_pin(id).pressed.emit()
			T.eq(m.selected, id, "its pin selects army %d" % id)
		T.eq(m.stack_count(ids[0]), 0, "no badge up to six")
		m.queue_free()
		c = null


func test_nine_share_one_pin_with_a_badge() -> void:
	for at in [1, 2]:
		var r := _map(9, at)
		var m: MapScreen = r[1]
		var ids: Array[int] = r[2]
		_on_map(m, ids, "nine at node %d" % at)
		for id in ids:
			T.eq(m.pin_rect(id).position, m.pin_rect(ids[0]).position, "one spot")
			T.eq(m.stack_count(id), 9, "the badge counts nine")
		var seen := { }
		for i in ids.size():
			m.army_pin(ids[-1]).pressed.emit() # the top pin takes every click
			seen[m.selected] = true
		T.eq(seen.size(), 9, "clicks step through all nine")
		m.queue_free()


func test_crowded_place_one_pin_per_faction() -> void:
	var c := Campaign.create(1)
	c.state.armies.clear()
	var dead: Array[int] = [c.add_army(1, 1, { swarm = 50 }), c.add_army(1, 1, { swarm = 60 })]
	var own: Array[int] = []
	for i in 9:
		own.append(c.add_army(0, 1, { recruit = 10 + i }))
	var m := MapScreen.new()
	vp.add_child(m)
	m.size = Vector2(1280, 800)
	m.open(c)
	_on_map(m, own + dead, "nine and two")
	T.eq(m.stack_count(own[0]), 9, "the own pin counts the own nine")
	T.eq(m.stack_count(dead[0]), 2, "the Dead pin counts its two")
	T.eq(m.pin_rect(own[8]), m.pin_rect(own[0]), "own armies share a pin")
	T.ok(not m.pin_rect(own[0]).intersects(m.pin_rect(dead[0])), "the Dead pin stands apart")
	T.ok(m.pin_shown(own[0]) and m.pin_shown(dead[0]), "each pin shows its faction's first army")
	T.ok(not m.pin_shown(own[1]) and not m.pin_shown(dead[1]), "the others hide under it")
	m.army_pin(own[8]).pressed.emit()
	T.ok(m.pin_shown(m.selected), "the selected army is the one shown")
	m.queue_free()


func test_two_pins_stand_side_by_side() -> void:
	var r := _map(2, 1)
	var m: MapScreen = r[1]
	var ids: Array[int] = r[2]
	var a := m.pin_rect(ids[0])
	var b := m.pin_rect(ids[1])
	T.ok(absf(a.get_center().y - b.get_center().y) < 1.0, "same height")
	T.ok(not a.intersects(b), "apart")
	T.ok(a.end.y <= m.node_pos(1).y + 4.0 and b.end.y <= m.node_pos(1).y + 4.0, "clear of the name under the castle")
	m.queue_free()
