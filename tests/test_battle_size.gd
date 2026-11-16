extends RefCounted


func test_size_multiplies_counts_not_heroes() -> void:
	var st := Presets.make("field", 1, 2.0)
	T.eq(st.sides[1].units.swarm, 920, "460 x 2")
	T.eq(st.sides[0].hero, "hero", "one hero")
	T.near(st.size, 2.0, 0.001, "size kept")


func test_size_is_capped() -> void:
	var st := Presets.make("field", 1)
	var s := st.scale_units(10.0, 3000)
	T.ok(s < 3.0, "multiplier lowered")
	T.ok(st.total_units() <= 3000 and st.total_units() > 2950, "at the cap")


func test_small_count_never_vanishes() -> void:
	var st := BattleSetup.new()
	st.sides = [{ units = { rider = 1, swarm = 400 } }]
	st.scale_units(0.25, 3000)
	T.eq(st.sides[0].units.rider, 1, "still one")
	T.eq(st.sides[0].units.swarm, 100, "quartered")


func test_arena_grows_with_units() -> void:
	T.eq(BattleSetup.arena_for(400).size, Vector2(160, 100), "base")
	T.near(BattleSetup.arena_for(3000).size.x, 438.2, 0.5, "x sqrt(7.5)")


func test_field_arena_is_twice_as_big() -> void:
	T.eq(BattleSetup.arena_for(400, true).size, Vector2(320, 200), "field at 400 units")
	T.near(BattleSetup.arena_for(3000, true).size.x, 876.4, 1.0, "scale applies on top of the growth")
	var st := Presets.make("field", 1)
	T.eq(st.arena.size, BattleSetup.arena_for(st.total_units(), true).size, "the field preset")


func test_siege_arena_keeps_its_size() -> void:
	for name in ["siege", "defence"]:
		var st := Presets.make(name, 1)
		var old := BattleSetup.arena_for(st.total_units()).size.max(CityLayouts.TOWN.min_arena)
		T.eq(st.arena.size, old, name + " arena as before")


func test_field_terrain_fills_the_bigger_arena() -> void:
	var st := Presets.make("field", 1)
	T.eq(st.terrain.size(), BattleSetup.field_terrain_count(12), "as crowded as before")
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for f in st.terrain:
		T.ok(st.arena.grow(-f.r + 0.01).has_point(f.pos), "feature inside")
		lo = lo.min(f.pos)
		hi = hi.max(f.pos)
	T.ok(lo.x < st.arena.size.x * 0.25 and hi.x > st.arena.size.x * 0.75, "spread east-west")
	T.ok(lo.y < st.arena.size.y * 0.25 and hi.y > st.arena.size.y * 0.75, "spread north-south")


func test_field_deploy_zones_lie_in_the_bigger_arena() -> void:
	var s := BattleSim.new(Presets.make("field", 1))
	for i in 2:
		var z := s.deploy_zone(i)
		T.ok(s.arena.encloses(z), "zone %d inside" % i)
		T.near(z.size.y, s.arena.size.y, 0.01, "zone %d spans the arena's depth" % i)
	T.ok(s.deploy_zone(0).end.x <= s.deploy_zone(1).position.x, "zones do not overlap")


func test_rank_width() -> void:
	T.eq(Formations.rank_width(20), 12, "small groups as in phase 0")
	T.eq(Formations.rank_width(400), 40, "sqrt(1600)")
	T.eq(Formations.rank_width(3000), 60, "widest")


func test_field_deploys_both_armies_in_full() -> void:
	var st := Presets.make("field", 1)
	T.eq(st.waves.size(), 0, "no waves")
	var s := BattleSim.new(st)
	T.eq(s.units.size(), 1001, "all on the field at t = 0")
	for u in s.units:
		T.ok(s.arena.has_point(u.pos), "inside")


func test_armies_start_apart() -> void:
	var s := BattleSim.new(Presets.make("field", 1))
	var best := INF
	for a in s.units:
		if a.side != 0:
			continue
		for b in s.units:
			if b.side == 1:
				best = minf(best, a.pos.distance_squared_to(b.pos))
	T.ok(best > 400.0, "nearest opposing pair %.1f m" % sqrt(best))


func test_settings_round_trip() -> void:
	var path := "user://test_settings.cfg"
	Settings.battle_size = 2.0
	Settings.save_settings(path)
	Settings.battle_size = GameData.BATTLE_SIZE_DEFAULT
	Settings.load_settings(path)
	T.near(Settings.battle_size, 2.0, 0.001, "loaded")
	DirAccess.remove_absolute(path)
	Settings.battle_size = GameData.BATTLE_SIZE_DEFAULT
	Settings.load_settings(path) # no file: the default stays
	T.near(
		Settings.battle_size,
		GameData.BATTLE_SIZE_DEFAULT,
		0.001,
		"missing file keeps the default",
	)
