extends RefCounted
## CityView: the kit pieces placed from a siege's blocks, the gate swapping to its broken twin. Needs the tree.

var tree: SceneTree
var sim: BattleSim
var view: BattleView


## Stands in for UnitRenderer (a siege has over a thousand units; the city is what is under test).
class StubRenderer extends Node3D:
	var struck: Array[Dictionary] = []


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
	T.eq(view.city.piece_count("corner"), 4, "four corners")
	T.eq(view.city.piece_count("keep"), 1, "one keep")
	T.eq(view.city.piece_count("gate"), 2, "two gates, shut")
	T.eq(view.city.piece_count("gate_broken"), 0, "the broken gate waits hidden")
	T.eq(view.city.piece_count("house"), CityLayouts.TOWN.buildings.size(), "every house")
	T.eq(view.city.piece_count("barracks"), 1, "barracks")
	T.eq(view.city.piece_count("market"), 1, "market")
	T.eq(view.city.piece_count("door"), sim.doors.size(), "a door arch at every stair door")
	T.ok(sim.doors.size() >= 2, "the town has stair doors")
	for t: Transform3D in view.city.piece_transforms("door"):
		var face := Vector2(t.origin.x, t.origin.z)
		T.ok(not sim.inner.grow(-0.01).has_point(face) and sim.inner.grow(0.01).has_point(face), "a door stands in the wall's inner face: %s" % face)
		var front := t.basis * Vector3(-1, 0, 0)
		T.ok(sim.inner.has_point(face + Vector2(front.x, front.z)), "its front looks into the town")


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
	T.eq(view.city.piece_count("gate"), 1, "shut gate hidden, the other stands")
	T.eq(view.city.piece_count("gate_broken"), 1, "broken gate shown")
	view.city.break_gate() # a second call changes nothing
	T.eq(view.city.piece_count("gate_broken"), 1, "still one")


## The attacker's climbers opened the gate (BattleSim._open_gate): it is dead to the sim but drawn open, not broken.
func test_opened_gate_drawn_open() -> void:
	sim.gate_opened[0] = 1
	sim._open_gate(0, "gate_opened")
	view.sync(1.0, 0.016)
	T.eq(view.city.piece_count("gate_open"), 1, "drawn open")
	T.eq(view.city.piece_count("gate_broken"), 0, "not broken")
	T.eq(view.city.piece_count("gate"), 1, "shut gate hidden, the other stands")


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
	T.eq(view.city.piece_count("gate"), 1, "shut gate hidden, the other stands")
	d.pos = near + Vector2(GameData.GATE_OPEN_R + 1.0, 0.0)
	T.ok(not sim.gate_open(), "the defender has walked on")
	view.sync(1.0, 0.016)
	T.eq(view.city.piece_count("gate"), 2, "shut again")
	T.eq(view.city.piece_count("gate_open"), 0, "open gate hidden")
	sim.units[0].pos = near # an attacker at the gate opens nothing
	T.ok(not sim.gate_open(), "not for the other side")


func test_pieces_stand_on_the_ground() -> void:
	var c := CityView.new()
	c.ground_height = func(_p: Vector2) -> float:
		return 2.0
	var blocks: Array[Dictionary] = [{ rect = Rect2(10, 20, 16, 16), piece = "keep" }]
	c.setup(blocks, Rect2(-50, -50, 100, 100))
	var t: Transform3D = c.piece_transforms("keep")[0]
	T.near(t.origin.y, 2.0, 0.001, "lifted by the ground height")
	T.near(t.origin.x, 18.0, 0.001, "centred on the rect")
	T.near(t.origin.z, 28.0, 0.001, "centred on the rect (sim y is 3D z)")
	c.free()


func test_wall_pieces_tile_a_rect_end_to_end() -> void:
	var c := CityView.new()
	var blocks: Array[Dictionary] = [{ rect = Rect2(0, 0, 29, 2), piece = "wall" }] # 8 pieces of 3.625 m
	c.setup(blocks, Rect2(-50, -50, 100, 100))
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
	for p in ["wall", "gate", "gate_open", "gate_broken", "keep", "house", "barracks", "market", "range", "stable", "smithy", "farm", "door", "corner"]:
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


## A siege of `city` where only the buildings in `standing` (key to place index) stand, drawn by a CityView of its own.
func city_of(city: String, standing: Dictionary) -> Array:
	var sm := BattleSim.new(Presets.make("siege", 1, 1.0, city, 2, false, standing))
	var cv := CityView.new()
	var blocks: Array[Dictionary] = []
	blocks.assign(sm.blocks)
	cv.setup(blocks, sm.inner)
	return [sm, cv]


func test_a_built_range_is_drawn_and_an_unbuilt_one_is_not() -> void:
	var with := city_of("town", { barracks = 0, range = 2 })
	T.eq(with[1].piece_count("range"), 1, "a built range appears in the siege map")
	var t: Transform3D = with[1].piece_transforms("range")[0]
	var spot := Vector2(t.origin.x, t.origin.z)
	T.ok(with[0].nav.is_blocked(spot), "and it blocks the ground like the old blocks")
	var rect := Rect2()
	for b: Dictionary in with[0].blocks:
		if b.piece == "range":
			rect = b.rect
	var foot: Vector3 = with[1]._mesh_of("range").get_aabb().size # no table of footprints: the model says
	T.near(t.basis.get_scale().x * foot.x, rect.size.x, 0.001, "the model is stretched to its place, along x")
	T.near(t.basis.get_scale().z * foot.z, rect.size.y, 0.001, "and along z")
	var without := city_of("town", { barracks = 0 })
	T.eq(without[1].piece_count("range"), 0, "an unbuilt range is not drawn")
	T.ok(not without[0].nav.is_blocked(spot), "and its place is open ground")
	T.eq(without[1].piece_count("market"), 0, "no market where none is built")
	for pair in [with, without]:
		pair[1].free()


func test_every_new_building_stands_on_its_place_in_every_city() -> void:
	var keys := ["barracks", "market", "range", "stable", "smithy", "farm"]
	for size: String in CityLayouts.BY_SIZE:
		var standing := { }
		for i in mini(keys.size(), CityLayouts.BY_SIZE[size].places.size()):
			standing[keys[i]] = i
		var pair := city_of(size, standing)
		for key: String in standing:
			T.eq(pair[1].piece_count(key), 1, "%s: %s drawn once" % [size, key])
		var houses: Array = CityLayouts.BY_SIZE[size].buildings.filter(func(b: Dictionary) -> bool: return b.piece == "house")
		T.eq(pair[1].piece_count("house"), houses.size(), "%s: the houses stay" % size)
		pair[1].free()


func test_a_campaign_siege_draws_what_the_city_has_built() -> void:
	var c := Campaign.create(1)
	for f: Dictionary in c.state.factions:
		f.gold = 1000000
	var town := 3
	c.state.cities[town].buildings = { keep = 1, wall = 1, barracks = 1, stable = 2 }
	c.assign_places()
	c.state.armies[0].cell = c.node_cell(9)
	c.state.armies[0].points = CampaignData.ARMY_POINTS * 30.0
	c.move_to_node(0, town)
	c.state.cities[town].siege.ladder_points = 1000.0
	c.assault(town)
	var st := c.battle_setup(0.25)
	var pieces: Array[String] = []
	for b: Dictionary in st.blocks:
		pieces.append(b.piece)
	T.ok("stable" in pieces and "barracks" in pieces, "the built ones are blocks")
	T.ok(not ("range" in pieces) and not ("market" in pieces) and not ("smithy" in pieces), "the unbuilt ones are not")


func test_the_default_standing_is_the_barracks_and_market_rects() -> void:
	var st := Presets.make("siege", 1)
	var rects := { }
	for b: Dictionary in st.blocks:
		rects[b.piece] = b.rect
	var c: Vector2 = st.keep.pos - CityLayouts.TOWN.keep.zone # the town's centre
	T.eq(rects.barracks, Rect2(CityLayouts.TOWN.places[0].position + c, CityLayouts.TOWN.places[0].size), "barracks on place 0")
	T.eq(rects.market, Rect2(CityLayouts.TOWN.places[1].position + c, CityLayouts.TOWN.places[1].size), "market on place 1")


func test_standing_in_skips_level_0_and_a_build_in_progress() -> void:
	var c := Campaign.create(1)
	c.state.factions[0].gold = 100000
	c.state.cities[0].buildings = { keep = 3, barracks = 1, stable = 0 }
	c.assign_places()
	T.ok(c.start_build(0, "range"), "a range is started (the way production starts it)")
	T.eq(c.standing_in(0).keys(), ["barracks"], "only the standing one: not the level 0 stable, not the range still being built")


func test_an_old_save_with_more_buildings_than_places_blocks_only_the_placed_ones() -> void:
	var c := Campaign.create(1)
	c.state.cities[0].size = "village"
	c.state.cities[0].buildings = { keep = 3, barracks = 1, range = 1, stable = 1, market = 1, wall = 1 }
	c.state.cities[0].erase("slots") # a version 4 save has none
	c.assign_places() # as from_state does on load
	var standing := c.standing_in(0)
	T.eq(standing.size(), 3, "three places, three buildings")
	var pair := city_of("village", standing)
	var drawn := 0
	for key in ["barracks", "range", "stable", "market"]:
		drawn += pair[1].piece_count(key)
	T.eq(drawn, 3, "the fourth has no place and is neither blocked nor drawn")
	pair[1].free()


## The town's dressing (phase 10 Part 4b) is there in a siege, stands clear of every block and of the way in, and the
## far houses stand outside the field.
func test_the_town_dressing_keeps_out_of_the_way() -> void:
	var s := BattleSim.new(Presets.make("siege", 1))
	var v := BattleView.new()
	tree.root.add_child(v)
	v.setup(s, [Color.BLUE, Color.RED] as Array[Color])
	var dress := v.get_node_or_null("TownDress")
	T.ok(dress != null and dress.has_node("Yard") and dress.has_node("Streets"), "a yard and streets")
	var before := s.state_hash()
	var spots := TownDress.clutter_spots(s)
	T.ok(spots.size() > 10, "%d pieces of clutter" % spots.size())
	for p in spots:
		T.ok(s.arena.has_point(p), "%s in the field" % p)
		T.ok(not s.blocks.any(func(b: Dictionary) -> bool: return b.rect.has_point(p)), "%s in no wall or building" % p)
		T.ok(not s.gate_rects.any(func(g: Rect2) -> bool: return g.grow(2.0).has_point(p)), "%s not in a gateway" % p)
	T.eq(s.state_hash(), before, "looks only")
	v.free()


## Owner 2026-12-22: slingers' stones flew through the wall. A shot that crosses the wall flies over it.
func test_a_shot_over_the_wall_clears_it() -> void:
	var s := BattleSim.new(Presets.make("siege", 1))
	var v := BattleView.new()
	v._sim = s
	var out: SimUnit = s.alive(0)[0]
	var within: SimUnit = s.alive(1).filter(func(u: SimUnit) -> bool: return not u.structure and not u.on_wall)[0]
	var y := s.inner.get_center().y + 14.0 # beside the gate
	out.pos = Vector2(s.inner.position.x - 20.0, y)
	within.pos = Vector2(s.inner.position.x + 12.0, y)
	var a := Vector3(out.pos.x, 1.3, y)
	var b := Vector3(within.pos.x, 1.0, y)
	var lift := v._wall_lift(out, within, a, b)
	T.ok(lift > GameData.WALL_HEIGHT, "it needs a high arc (%.1f m)" % lift)
	var nav := s.nav_for(0)
	var crossed := 0
	for i in range(1, 100):
		var p := Missiles.arc_point(a, b, lift, i / 100.0)
		if p.x < s.inner.position.x and nav.is_blocked(Vector2(p.x, p.z)): # houses are lower
			crossed += 1
			T.ok(p.y > GameData.WALL_HEIGHT + 0.5, "above the merlons at %d %% of its way (%.1f m)" % [i, p.y])
	T.ok(crossed > 0, "the wall is in its way")
	within.pos = out.pos + Vector2(-15.0, 0.0)
	T.eq(v._wall_lift(out, within, a, Vector3(within.pos.x, 1.0, y)), 0.0, "in the open it keeps its own arc")
	v.free()
