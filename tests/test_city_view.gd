extends RefCounted
## CityView: the kit pieces placed from a siege's blocks, the gate swapping to its broken twin. Needs the tree.

var tree: SceneTree
var sim: BattleSim
var view: BattleView


## Stands in for UnitRenderer (a siege has over a thousand units; the city is what is under test).
class StubRenderer extends Node3D:
	func setup(_colours: Array[Color]) -> void:
		pass


	func sync(_units: Array[SimUnit], _blend: float, _dt: float, _sim_time: float) -> void:
		pass


	func play(_event: Dictionary) -> void:
		pass


func needs_tree() -> bool:
	return true


func setup() -> void:
	sim = BattleSim.new(Presets.make("siege", 1))
	view = BattleView.new()
	view.renderer = StubRenderer.new()
	tree.root.add_child(view)
	view.setup(sim, [Color.BLUE, Color.RED] as Array[Color])


func teardown() -> void:
	view.free()


func wall_pieces_wanted() -> int:
	var n := 0
	for b: Dictionary in sim.blocks:
		if b.piece == "wall":
			n += ceili(maxf(b.rect.size.x, b.rect.size.y) / 4.0)
	return n


func test_siege_view_has_a_city() -> void:
	T.ok(view.city != null, "BattleView builds a CityView when the sim has blocks")
	T.eq(view.city.piece_count("wall"), wall_pieces_wanted(), "ceili(length / 4) per wall rect")
	T.eq(view.city.piece_count("wall"), 40, "the town's wall: two 77 m stretches round the gate, 20 pieces each")
	T.eq(view.city.piece_count("keep"), 1, "one keep")
	T.eq(view.city.piece_count("gate"), 1, "one gate, shut")
	T.eq(view.city.piece_count("gate_broken"), 0, "the broken gate waits hidden")
	T.eq(view.city.piece_count("house"), 4, "four houses")
	T.eq(view.city.piece_count("barracks"), 1, "barracks")
	T.eq(view.city.piece_count("market"), 1, "market")
	T.eq(view.city.piece_count("door"), sim.doors.size(), "a door arch at every stair door")
	T.ok(sim.doors.size() >= 2, "the town has stair doors")
	for t: Transform3D in view.city.piece_transforms("door"):
		var face := Vector2(t.origin.x, t.origin.z)
		T.ok(absf(face.x - sim.gate_rect.end.x) < 0.01, "a door stands in the wall's inner face: %s" % face)
		T.ok((t.basis * Vector3(-1, 0, 0)).x > 0.99, "its front looks into the town")


func test_field_battle_has_no_city() -> void:
	var f := BattleView.new()
	f.renderer = StubRenderer.new()
	tree.root.add_child(f)
	f.setup(BattleSim.new(Presets.make("skirmish", 1)), [Color.BLUE, Color.RED] as Array[Color])
	T.ok(f.city == null, "no blocks, no city")
	f.free()


func test_gate_break_swaps_the_doors() -> void:
	for s in sim.sides:
		s.controller = "ai" # a human side stands still, nobody would hit the gate
	sim.gate.hp = 1.0
	for i in 900:
		if sim.gate.dead:
			break
		sim.step()
	T.ok(sim.gate.dead, "the gate fell")
	view.sync(1.0, 0.016) # plays the gate_break event of the last step
	T.eq(view.city.piece_count("gate"), 0, "shut gate hidden")
	T.eq(view.city.piece_count("gate_broken"), 1, "broken gate shown")
	view.city.break_gate() # a second call changes nothing
	T.eq(view.city.piece_count("gate_broken"), 1, "still one")


## The attacker's climbers opened the gate (BattleSim._open_gate): it is dead to the sim but drawn open, not broken.
func test_opened_gate_drawn_open() -> void:
	sim.gate_opened = true
	sim._open_gate("gate_opened")
	view.sync(1.0, 0.016)
	T.eq(view.city.piece_count("gate_open"), 1, "drawn open")
	T.eq(view.city.piece_count("gate_broken"), 0, "not broken")
	T.eq(view.city.piece_count("gate"), 0, "shut gate hidden")


func test_gate_opens_for_its_own_side() -> void:
	var near := sim.gate_rect.get_center()
	var d: SimUnit = sim.alive(sim.defender).filter(
		func(u: SimUnit) -> bool:
			return not u.on_wall,
	)[0]
	for u in sim.units: # only `d` may be near the gate
		if u.side == sim.defender and not u.structure:
			u.pos = sim.keep.pos
	d.pos = near
	T.ok(sim.gate_open(), "a defender in the gateway")
	view.sync(1.0, 0.016)
	T.eq(view.city.piece_count("gate_open"), 1, "drawn open")
	T.eq(view.city.piece_count("gate"), 0, "shut gate hidden")
	d.pos = near + Vector2(GameData.GATE_OPEN_R + 1.0, 0.0)
	T.ok(not sim.gate_open(), "the defender has walked on")
	view.sync(1.0, 0.016)
	T.eq(view.city.piece_count("gate"), 1, "shut again")
	T.eq(view.city.piece_count("gate_open"), 0, "open gate hidden")
	sim.units[0].pos = near # an attacker at the gate opens nothing
	T.ok(not sim.gate_open(), "not for the other side")


func test_pieces_stand_on_the_ground() -> void:
	var c := CityView.new()
	c.ground_height = func(_p: Vector2) -> float:
		return 2.0
	var blocks: Array[Dictionary] = [{ rect = Rect2(10, 20, 16, 16), piece = "keep" }]
	c.setup(blocks, { })
	var t: Transform3D = c.piece_transforms("keep")[0]
	T.near(t.origin.y, 2.0, 0.001, "lifted by the ground height")
	T.near(t.origin.x, 18.0, 0.001, "centred on the rect")
	T.near(t.origin.z, 28.0, 0.001, "centred on the rect (sim y is 3D z)")
	c.free()


func test_wall_pieces_tile_a_rect_end_to_end() -> void:
	var c := CityView.new()
	var blocks: Array[Dictionary] = [{ rect = Rect2(0, 0, 29, 2), piece = "wall" }] # 8 pieces of 3.625 m
	c.setup(blocks, { })
	var ts := c.piece_transforms("wall")
	T.eq(ts.size(), 8, "ceili(29 / 4)")
	var seg := 29.0 / 8.0
	for i in 8:
		var t: Transform3D = ts[i]
		T.near(t.origin.x, (i + 0.5) * seg, 0.001, "segment %d centre" % i)
		T.near(t.origin.z, 1.0, 0.001, "segment %d on the rect's middle line" % i)
		T.near(
			(t.basis * Vector3(0, 0, 1)).length(),
			seg / 4.0,
			0.001,
			"segment %d fitted to its share" % i,
		)
	c.free()


func test_every_kit_piece_loads() -> void:
	for p in ["wall", "gate", "gate_open", "gate_broken", "keep", "house", "barracks", "market", "door"]:
		var path := "res://assets/models/city/%s.glb" % p
		T.ok(ResourceLoader.exists(path), "%s exists" % path)
		var scene := load(path) as PackedScene
		T.ok(scene != null, "%s loads" % path)
		if scene != null:
			var root := scene.instantiate()
			var found := false
			for n in root.find_children("*", "MeshInstance3D", true, false):
				found = found or (n as MeshInstance3D).mesh != null
			T.ok(found, "%s has a mesh" % p)
			root.free()
