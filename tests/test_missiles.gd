extends RefCounted
## Missiles (phase 10 Part 1): the data covers every shooter, a shot flies and lands once, sticks and goes, reuses its slots.

var tree: SceneTree


func needs_tree() -> bool:
	return true


func _make() -> Missiles:
	var m := Missiles.new()
	tree.root.add_child(m)
	return m


func test_every_shooter_has_a_valid_missile() -> void:
	for key in GameData.UNITS:
		var u: Dictionary = GameData.UNITS[key]
		var shoots: bool = u.get("cls", "") == "rng" or key == "tower" or key in ["centaur", "centaur_bow"] \
			or (u.get("engine", false) and u.get("reach", 0.0) >= GameData.RANGED_REACH)
		if shoots:
			T.ok(u.has("missile"), "%s has a missile" % key)
		if u.has("missile"):
			T.ok(GameData.MISSILES.has(u.missile), "%s names a known missile (%s)" % [key, u.get("missile")])
	for k in GameData.MISSILES:
		var s: Dictionary = GameData.MISSILES[k]
		for f in ["speed", "arc", "arc_max", "length", "radius", "colour", "stick", "scatter"]:
			T.ok(s.has(f), "missile %s has %s" % [k, f])
	for key in ["hero", "ram", "battering_ram"]:
		if GameData.UNITS.has(key):
			T.ok(not GameData.UNITS[key].has("missile"), "%s has no missile" % key)


func test_a_shot_lands_once_where_aimed() -> void:
	var m := _make()
	var hits: Array = []
	m.landed.connect(func(info: Dictionary) -> void: hits.append(info))
	m.launch("stone", Vector3.ZERO, Vector3(35, 0, 0), 7)
	T.eq(m.in_flight(), 1, "in flight")
	m.step(0.1)
	T.eq(hits.size(), 0, "not landed yet")
	m.step(2.0)
	T.eq(hits.size(), 1, "landed once")
	T.eq(hits[0].target_id, 7, "the target id")
	T.near(hits[0].at.x, 35.0, 0.001, "at the aim point")
	T.eq(m.in_flight(), 0, "none flying")
	T.eq(m.stuck(), 0, "a stone does not stick")
	m.step(2.0)
	T.eq(hits.size(), 1, "never twice")
	m.free()


func test_an_arrow_sticks_then_goes_and_slots_are_reused() -> void:
	var m := _make()
	for i in 5:
		m.launch("arrow", Vector3(0, 1, 0), Vector3(30 + i, 0, 0), i)
	m.step(5.0)
	T.eq(m.in_flight(), 0, "all landed")
	T.eq(m.stuck(), 5, "all stuck")
	m.step(GameData.MISSILES.arrow.stick + 0.1)
	T.eq(m.stuck(), 0, "all gone after the stay")
	m.launch("arrow", Vector3(0, 1, 0), Vector3(30, 0, 0), 1)
	T.eq(m.in_flight(), 1, "a new one flies")
	T.eq(m.get_child_count(), 1, "one node for the kind, none per shot")
	m.free()


func test_stuck_missiles_are_capped() -> void:
	var m := _make()
	for i in Missiles.MAX_STUCK + 50:
		m.launch("bolt", Vector3(0, 1, 0), Vector3(10, 0, 0), 0)
		if i % 100 == 99:
			m.step(1.0)
	m.step(1.0)
	T.ok(m.stuck() <= Missiles.MAX_STUCK, "stuck %d within the cap" % m.stuck())
	m.free()


func test_a_missile_lands_after_its_shooter_is_gone() -> void:
	var m := _make()
	var n := [0]
	m.landed.connect(func(_i: Dictionary) -> void: n[0] += 1)
	m.launch("arrow", Vector3(0, 1, 0), Vector3(20, 0, 0), 3) # holds positions only: nothing to look up
	m.step(3.0)
	T.eq(n[0], 1, "landed")
	m.free()


## Owner 2026-12-22: arrows did not look like arrows (a plain stick). Shaft, iron head and feathers; a javelin has none, but a bone head and a hide binding (note 24).
func test_an_arrow_has_a_shaft_a_head_and_feathers() -> void:
	for k: String in ["arrow", "bolt", "javelin"]:
		var spec: Dictionary = GameData.MISSILES[k]
		var m := Missiles._shaft_mesh(spec)
		T.eq(m.get_surface_count(), 3 if spec.has("vanes") or spec.has("binding") else 2, k + ": its parts")
		T.near(m.get_aabb().size.y, spec.length, 0.01, k + ": as long as its block says")


## Owner 2026-12-24 (note 36): the Hexers shot arrows. A hex is a glowing ball from the head of the staff, with its own move and sound.
func test_a_hexer_shoots_no_arrow() -> void:
	var kind: String = GameData.UNITS.shooter.missile
	var spec: Dictionary = GameData.MISSILES[kind]
	T.ok(not spec.has("vanes") and spec.stick == 0.0, "no feathers, nothing left in the ground")
	T.ok(not spec.loose in ["bow", "crossbow"], "no string to hear")
	T.eq(GameData.attack_clip_of("shooter"), "hex", "a move of the staff")
	var m := _make()
	m.launch(kind, Vector3.ZERO, Vector3(20, 0, 0), 0)
	var mat: StandardMaterial3D = m._kinds[kind].mm.mesh.surface_get_material(0)
	T.eq(mat.shading_mode, BaseMaterial3D.SHADING_MODE_UNSHADED, "it glows")
	T.eq(m._kinds[kind].mm.mesh.get_class(), "SphereMesh", "a ball")
	m.free()
