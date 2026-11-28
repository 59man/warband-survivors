extends RefCounted
## Towers: structure units on the wall line that shoot the nearest enemy in reach and cannot be hit; built by the city's
## Towers building (needs a wall), counted in a calculated siege, drawn by CityView from their blocks.

var tree: SceneTree


func needs_tree() -> bool:
	return true


func _setup(towers: int, walls := 1) -> BattleSetup:
	var st := BattleSetup.new()
	st.seed = 3
	st.sides = [
		{
			faction = "humans",
			controller = "human",
			hero = "",
			units = { recruit = 1 },
			at = Vector2.ZERO,
		},
		{ faction = "dead", controller = "human", hero = "", units = { }, at = Vector2.ZERO },
	]
	st.add_city(CityLayouts.TOWN, 1, walls, 3000.0, towers)
	st.sides[0].at = st.keep.pos + Vector2(-80, 0)
	return st


func _tower_units(s: BattleSim) -> Array[SimUnit]:
	var out: Array[SimUnit] = []
	for u in s.units:
		if u.key == "tower":
			out.append(u)
	return out


func _tower_blocks(st: BattleSetup) -> int:
	return st.blocks.filter(
		func(b: Dictionary) -> bool:
			return b.piece == "tower",
	).size()


func test_towers_follow_the_setup() -> void:
	var st := _setup(2)
	T.eq(_tower_blocks(st), 2, "two tower blocks")
	T.eq(st.towers.size(), 2, "two tower places")
	var s := BattleSim.new(st)
	var ts := _tower_units(s)
	T.eq(ts.size(), 2, "two tower units")
	for u in ts:
		T.eq(u.side, 1, "on the defender's side")
		T.ok(u.structure and u.ranged, "a ranged structure")
	T.eq(
		st.towers[0],
		st.keep.pos - CityLayouts.TOWN.keep.zone
		+ CityLayouts.tower_rect(CityLayouts.TOWN, CityLayouts.TOWN.towers[0]).get_center(),
		"the first place, nearest the gate",
	)
	T.eq(_tower_blocks(_setup(2, 0)), 0, "no wall, no tower blocks")
	T.eq(_setup(2, 0).towers.size(), 0, "no wall, no towers")
	T.eq(_tower_blocks(_setup(9)), 4, "capped at the layout's places")
	T.eq(_setup(9).towers.size(), 4, "capped, entries too")
	T.eq(_tower_blocks(_setup(0)), 0, "none asked, none built")


func test_tower_range() -> void:
	for dist in [70.0, 100.0]:
		var st := _setup(2)
		var s := BattleSim.new(st)
		var tower := _tower_units(s)[0]
		var a := s.alive(0)[0]
		a.pos = tower.pos + Vector2(-dist, 0)
		var hit := false
		for i in 90:
			s.step()
			for e in s.events:
				hit = hit or (e.kind == "hit" and e.attacker == tower.id and e.target == a.id)
		T.eq(hit, dist < GameData.UNITS.tower.reach, "the tower shoots at %d m: %s" % [dist, hit])


func test_wall_spots_leave_the_towers() -> void:
	var s := BattleSim.new(_setup(2))
	for p in s.wall_spots:
		for b: Dictionary in s.blocks:
			if b.piece == "tower":
				T.ok(not b.rect.has_point(p), "no wall place inside a tower: %s" % p)
	var plain := BattleSim.new(_setup(0))
	T.ok(s.wall_spots.size() < plain.wall_spots.size(), "the tower blocks took some places")


func test_nobody_targets_a_tower_and_results_ignore_it() -> void:
	var st := _setup(2)
	st.sides[0].controller = "ai"
	st.sides[1].controller = "ai"
	st.sides[0].units = { recruit = 30 }
	st.sides[1].units = { recruit = 30 }
	var s := BattleSim.new(st)
	for i in 600:
		s.step()
		for u in s.units:
			if not u.dead and u.target != null:
				T.ok(u.target.key != "tower", "unit %d targets a tower" % u.id)
	for t in _tower_units(s):
		T.ok(not t.dead, "towers cannot die")
	var r := s.result()
	for d: Dictionary in r.survivors + r.losses:
		T.ok(not d.has("tower"), "no tower in the result")


func test_can_build_needs_a_wall() -> void:
	var c := Campaign.create(1)
	T.eq(c.can_build(0, "towers"), "", "Harrowgate has a wall")
	c.state.cities[0].buildings.wall = 0
	T.eq(c.can_build(0, "towers"), "Needs Wall and gate level 1", "no wall, no towers")


func test_campaign_siege_gets_the_built_towers() -> void:
	var c := Campaign.create(1)
	c.state.cities[0].buildings.towers = 2
	var id := c.add_army(1, 4, { swarm = 300 })
	c.move_army(id, 0)
	T.storm(c, 0)
	T.eq(c.battle_setup(1.0).towers.size(), 4, "level 2 is four towers")
	c.state.cities[0].buildings.towers = 1
	T.eq(c.battle_setup(1.0).towers.size(), 2, "level 1 is two towers")
	c.state.cities[0].buildings.towers = 0
	T.eq(c.battle_setup(1.0).towers.size(), 0, "none built, none in the battle")


func test_auto_resolve_counts_towers() -> void:
	var base := AutoResolve.side_strength(_setup(0), 1)
	T.ok(AutoResolve.side_strength(_setup(2), 1) > base, "two towers add strength")
	T.ok(
		AutoResolve.side_strength(_setup(4), 1) > AutoResolve.side_strength(_setup(2), 1),
		"four add more",
	)
	T.near(
		AutoResolve.side_strength(_setup(2), 0),
		AutoResolve.side_strength(_setup(0), 0),
		0.001,
		"the attacker gets none",
	)


func test_the_piece_exists_and_is_drawn() -> void:
	var path := "res://assets/models/city/tower.glb"
	T.ok(ResourceLoader.exists(path), path + " exists")
	var scene := load(path) as PackedScene
	T.ok(scene != null, "it loads")
	var view := BattleView.new()
	view.renderer = StubRenderer.new()
	tree.root.add_child(view)
	view.setup(BattleSim.new(Presets.make("siege", 1)), [Color.BLUE, Color.RED] as Array[Color])
	T.eq(view.city.piece_count("tower"), 2, "two towers drawn in the siege preset")
	view.free()


func test_a_tower_shot_starts_at_the_tower_top() -> void:
	var s := BattleSim.new(_setup(2))
	var view := BattleView.new()
	view.renderer = StubRenderer.new()
	tree.root.add_child(view)
	view.setup(s, [Color.BLUE, Color.RED] as Array[Color])
	T.near(
		view.shot_height(_tower_units(s)[0]),
		GameData.UNITS.tower.top,
		0.01,
		"from the tower top",
	)
	T.ok(view.shot_height(s.alive(0)[0]) < 3.0, "a soldier's shot leaves near the ground")
	view.free()


class StubRenderer extends Node3D:
	func setup(_colours: Array[Color]) -> void:
		pass


	func sync(_units: Array[SimUnit], _blend: float, _dt: float, _sim_time: float) -> void:
		pass


	func play(_event: Dictionary) -> void:
		pass
