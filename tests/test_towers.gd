extends RefCounted
## Towers: structure units on the wall line that shoot the nearest enemy in reach; only a Mangonel hits one (phase 7
## Ruling 13: hit points from the wall level, a broken tower stops shooting); built by the city's Towers building (needs a
## wall), counted in a calculated siege, drawn by CityView from their blocks.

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
	T.eq(_tower_blocks(_setup(9)), CityLayouts.TOWN.towers.size(), "capped at the layout's places")
	T.eq(_setup(9).towers.size(), CityLayouts.TOWN.towers.size(), "capped, entries too")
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
	c.state.armies[c.army_index(id)].points = CampaignData.ARMY_POINTS * 30.0
	c.move_to_node(id, 0)
	T.storm(c, 0)
	T.eq(c.battle_setup(1.0).towers.size(), 4, "level 2 is four towers")
	c.state.cities[0].buildings.towers = 1
	T.eq(c.battle_setup(1.0).towers.size(), 2, "level 1 is two towers")
	c.state.cities[0].buildings.towers = 0
	T.eq(c.battle_setup(1.0).towers.size(), 0, "none built, none in the battle")


## _setup with `men` recruits attacking (one man alone is lost under any number of towers).
func _against(men: int, towers: int) -> BattleSetup:
	var st := _setup(towers)
	st.sides[0].units = { recruit = men }
	st.sides[1].units = { swarm = 50 } # towers alone hold no town
	return st


func test_auto_resolve_counts_towers() -> void:
	var base := AutoResolve.side_strength(_against(200, 0), 1)
	T.ok(AutoResolve.side_strength(_against(200, 2), 1) > base, "two towers add strength")
	T.ok(
		AutoResolve.side_strength(_against(200, 4), 1) > AutoResolve.side_strength(_against(200, 2), 1),
		"four add more",
	)
	T.near(
		AutoResolve.side_strength(_against(200, 2), 0),
		AutoResolve.side_strength(_against(200, 0), 0),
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


## A siege of the town (wall `walls`, `towers` towers) by side 0 (`attackers`, computer-played), side 1 holding it with
## `defenders`; both start where the layout puts them.
func _mangonel_siege(attackers: Dictionary, defenders := { }, walls := 1, towers := 2) -> BattleSim:
	var st := BattleSetup.new()
	st.seed = 3
	st.sides = [
		{ faction = "humans", controller = "ai", hero = "", units = attackers, at = Vector2.ZERO },
		{ faction = "dead", controller = "ai", hero = "", units = defenders, at = Vector2.ZERO },
	]
	st.add_city(CityLayouts.TOWN, 1, walls, CampaignData.BUILDINGS.wall.gate_hp[walls], towers)
	return BattleSim.new(st)


func _first(s: BattleSim, key: String) -> SimUnit:
	for u in s.units:
		if u.key == key:
			return u
	return null


func test_tower_hit_points_from_the_wall_level() -> void:
	for walls in [1, 2]:
		var s := _mangonel_siege({ recruit = 1 }, { }, walls)
		var want: float = CampaignData.BUILDINGS.towers.tower_hp[walls] * GameData.GATE_HP_SCALE
		for t in _tower_units(s):
			T.near(t.hp, want, 0.01, "wall %d: a tower's battle hit points" % walls)
			T.near(t.max_hp, want, 0.01, "wall %d: its max" % walls)
	T.ok(
		CampaignData.BUILDINGS.towers.tower_hp[2] > CampaignData.BUILDINGS.towers.tower_hp[1],
		"a level 2 wall's towers are stronger",
	)


func test_tower_hit_points_scale_with_the_battle_size() -> void:
	var st := BattleSetup.new()
	st.sides = [
		{ faction = "humans", controller = "ai", hero = "", units = { recruit = 100 }, at = Vector2.ZERO },
		{ faction = "dead", controller = "ai", hero = "", units = { }, at = Vector2.ZERO },
	]
	st.scale_units(2.0, 1000000)
	st.add_city(CityLayouts.TOWN, 1, 1, 30000.0, 2)
	var s := BattleSim.new(st)
	T.near(
		s.towers[0].hp,
		CampaignData.BUILDINGS.towers.tower_hp[1] * GameData.GATE_HP_SCALE * 2.0,
		0.01,
		"x the size, as the mangonel's blow",
	)


func test_the_mangonel_block() -> void:
	var m: Dictionary = GameData.UNITS.mangonel
	T.eq([m.cls, m.engine], ["siege", true], "a siege engine")
	T.ok(m.reach >= GameData.RANGED_REACH, "it shoots")
	T.ok(m.reach > GameData.UNITS.tower.reach, "out of a tower's reach (it never shoots troops)")
	T.eq(m.recruit, { building = "workshop", level = 2 }, "a level 2 workshop hires it")
	T.ok(m.radius * 2.0 <= BattleSim.CELL, "fits the crowd grid")
	T.ok("mangonel" in GameData.FACTIONS.humans.recruits.back(), "the Humans hire it with the ram")


## Ruling 13's target: one mangonel alone breaks a tower (wall level 1) in 90 to 150 s, its march included.
func test_one_mangonel_alone_breaks_a_tower_in_90_to_150_s() -> void:
	var s := _mangonel_siege({ mangonel = 1 })
	while s.time < 300.0 and _tower_units(s).all(func(t: SimUnit) -> bool: return not t.dead):
		s.step()
	print("MANGONEL_TOWER level=1 s=%.1f" % s.time)
	T.ok(s.time >= 90.0 and s.time <= 150.0, "one tower broken in %.1f s" % s.time)
	T.ok(not s.gate.dead, "the gate still stands")


## Then one wall section and the gate: tests/test_breach.gd (phase 7 Task 14b).
func test_a_mangonel_breaks_the_towers_first() -> void:
	var s := _mangonel_siege({ mangonel = 1 })
	var m := _first(s, "mangonel")
	var order: Array[String] = []
	while s.time < 900.0 and order.size() < 3:
		s.step()
		for e in s.events:
			if e.kind == "hit" and e.attacker == m.id:
				var k: String = s.units[e.target].key
				if order.is_empty() or order.back() != k:
					order.append(k)
	T.eq(order.slice(0, 2), ["tower", "section"] as Array[String], "towers first, then a wall section: %s" % [order])
	for t in _tower_units(s):
		T.ok(t.dead, "both towers broken before anything else is hit")


## The computer's besieger charges its siege troops at once; a mangonel under Charge takes its stand at STOP_AT x its reach
## from its tower, out of the tower's reach, and shoots from there.
func test_the_computers_mangonel_stands_beyond_a_towers_reach() -> void:
	var s := _mangonel_siege({ mangonel = 1, spearman = 10 }, { archer = 5 })
	var m := _first(s, "mangonel")
	for i in 30 * 40:
		s.step()
	T.eq(s.order_of(0, "siege"), BattleSim.Order.CHARGE, "siege charges")
	T.ok(m.target != null and m.target.key == "tower", "aims at a tower")
	var d := m.pos.distance_to(m.target.pos)
	T.ok(absf(d - m.reach * BattleSim.STOP_AT) <= 4.0, "stands at %.1f m (want %.1f)" % [d, m.reach * BattleSim.STOP_AT])
	T.ok(d > GameData.UNITS.tower.reach + m.radius, "beyond the tower's reach")


func test_a_mangonel_never_shoots_troops() -> void:
	var s := _mangonel_siege({ mangonel = 1, spearman = 10 }, { archer = 20, spearman = 20 })
	var m := _first(s, "mangonel")
	var bad := 0
	for i in 30 * 200:
		s.step()
		for e in s.events:
			if e.kind == "hit" and e.attacker == m.id and not s.units[e.target].structure:
				bad += 1
		if s.over():
			break
	T.eq(bad, 0, "no shot at a troop")
	# a field battle: no structure at all, so it never shoots
	var st := BattleSetup.new()
	st.seed = 2
	st.sides = [
		{ faction = "humans", controller = "ai", hero = "", units = { mangonel = 1, spearman = 5 }, at = Vector2(40, 40) },
		{ faction = "dead", controller = "ai", hero = "", units = { swarm = 30 }, at = Vector2(60, 40) },
	]
	st.arena = Rect2(0, 0, 120, 80)
	var f := BattleSim.new(st)
	var fm := _first(f, "mangonel")
	var shots := 0
	for i in 30 * 30:
		f.step()
		for e in f.events:
			shots += 1 if e.kind == "hit" and e.attacker == fm.id else 0
	T.eq(shots, 0, "no shot in a field battle")


func test_a_broken_tower_stops_shooting_and_its_men_stay() -> void:
	var s := _mangonel_siege({ mangonel = 1, spearman = 40 }, { archer = 30 })
	s.sides[1].controller = "human" # holds where it is put
	var tower := _tower_units(s)[0]
	var rect := Rect2()
	for b: Dictionary in s.blocks:
		if b.piece == "tower" and b.rect.has_point(tower.pos):
			rect = b.rect
	var ids: Array[int] = []
	for u in s.alive(1):
		ids.append(u.id)
	T.ok(s.deploy_line(1, ids, tower.pos + Vector2(0, -2), tower.pos + Vector2(0, 2)), "archers put on the tower")
	var men: Array[SimUnit] = []
	for u in s.alive(1):
		if rect.has_point(u.pos):
			men.append(u)
	T.ok(not men.is_empty(), "archers stand on the tower")
	tower.hp = 1.0 # the next boulder breaks it
	var broke := false
	var shots_after := 0
	for i in 30 * 120:
		s.step()
		for e in s.events:
			if e.kind == "tower_break" and e.id == tower.id:
				broke = true
			elif broke and e.kind == "hit" and e.attacker == tower.id:
				shots_after += 1
		if broke and i > 30 * 100:
			break
	T.ok(tower.dead and broke, "broken, with its event")
	T.eq(shots_after, 0, "a broken tower shoots no more")
	for u in men:
		T.ok(u.dead or rect.has_point(u.pos), "its men stay on its block")


func test_a_broken_tower_is_drawn_without_its_crown() -> void:
	T.ok(ResourceLoader.exists("res://assets/models/city/tower_broken.glb"), "the broken piece exists")
	var s := _mangonel_siege({ recruit = 1 })
	var view := BattleView.new()
	view.renderer = StubRenderer.new()
	tree.root.add_child(view)
	view.setup(s, [Color.BLUE, Color.RED] as Array[Color])
	T.eq([view.city.piece_count("tower"), view.city.piece_count("tower_broken")], [2, 0], "both whole")
	s.towers[1].hp = 0.0
	s.towers[1].dead = true
	view.sync(0.0, 0.1)
	T.eq([view.city.piece_count("tower"), view.city.piece_count("tower_broken")], [1, 1], "one broken")
	view.free()


func test_mangonels_lower_the_counted_tower_damage() -> void:
	var st := _against(200, 2)
	var base := AutoResolve.side_strength(st, 1)
	st.sides[0].units = { recruit = 200, mangonel = 1 }
	var one := AutoResolve.side_strength(st, 1)
	st.sides[0].units = { recruit = 200, mangonel = 8 }
	var many := AutoResolve.side_strength(st, 1)
	T.ok(one < base, "one mangonel lowers the defender's strength")
	T.ok(many < one, "more lower it more")
	T.ok(many >= AutoResolve.side_strength(_against(200, 0), 1), "never below no towers at all")


class StubRenderer extends Node3D:
	var struck: Array[Dictionary] = []


	func setup(_colours: Array[Color]) -> void:
		pass


	func sync(_units: Array[SimUnit], _blend: float, _dt: float, _sim_time: float) -> void:
		pass


	func play(_event: Dictionary) -> void:
		pass
