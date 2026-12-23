extends RefCounted
## Phase 7 Task 14b: a Mangonel breaks wall sections (breaches); see CityLayouts.section_rects and BattleSim._breach.

var tree: SceneTree


func needs_tree() -> bool:
	return true


func test_section_hp_from_the_wall_level() -> void:
	var hp: Array = CampaignData.BUILDINGS.wall.section_hp
	T.eq(hp.size(), 3, "section_hp has 3 entries")
	T.eq(hp[0], 0.0, "no wall, no section hit points")
	T.ok(hp[2] > hp[1] and hp[1] > 0.0, "a higher wall has tougher sections")


func test_sections_cover_the_wall() -> void:
	for l: Dictionary in CityLayouts.BY_SIZE.values():
		var top: float = -l.min_arena.y / 2.0
		var bottom: float = l.min_arena.y / 2.0
		var tower_count: int = l.towers.size()
		var rs := CityLayouts.section_rects(l, top, bottom, tower_count)
		T.ok(not rs.is_empty(), "sections exist")
		var total := 0.0
		for r: Rect2 in rs:
			total += r.size.y
		T.near(total + CityLayouts.GATE_W + tower_count * CityLayouts.TOWER_SIZE, bottom - top, 0.001, "sections, gate and towers fill the wall")
		var g := CityLayouts.gate_rect(l)
		for r: Rect2 in rs:
			T.ok(not r.intersects(g), "no section crosses the gate")
			T.eq(r.size.x, CityLayouts.WALL_T, "a section is as thick as the wall")
			T.eq(r.position.x, g.position.x, "a section starts at the wall's outer face")
			for y: float in l.towers.slice(0, tower_count):
				var t := CityLayouts.tower_rect(l, y)
				T.ok(not (r.position.y < t.end.y and t.position.y < r.end.y), "no section overlaps a tower")
		for i in rs.size() - 1:
			T.ok(rs[i].position.y <= rs[i + 1].position.y, "sections are sorted by y")
			T.ok(rs[i].end.y <= rs[i + 1].position.y, "sections do not overlap")


func test_section_length() -> void:
	var l: Dictionary = CityLayouts.TOWN
	var rs := CityLayouts.section_rects(l, -80.0, 80.0, 4)
	for r: Rect2 in rs:
		T.ok(r.size.y < 2.0 * GameData.WALL_SECTION, "a section is under two section lengths")
	for i in rs.size() - 1:
		if rs[i].end.y == rs[i + 1].position.y:
			T.near(fmod(absf(rs[i].end.y), 2.0), 0.0, 0.001, "an inside cut is on the 2 m grid")


func test_fewer_towers_longer_stretches() -> void:
	var l: Dictionary = CityLayouts.TOWN
	var rs := CityLayouts.section_rects(l, -80.0, 80.0, 0)
	var total := 0.0
	for r: Rect2 in rs:
		total += r.size.y
	T.near(total, 160.0 - CityLayouts.GATE_W, 0.001, "with no towers the sections fill all but the gate")

## A siege of the town (wall `walls`, `towers` towers, `ladders` ladders) by side 0 (`attackers`), side 1 holding it
## with `defenders`; both computer-played unless `person` (then side 1 is the person's and holds where it is put).
func _siege(attackers: Dictionary, defenders := { }, walls := 1, towers := 0, ladders := 0, person := false) -> BattleSim:
	var st := BattleSetup.new()
	st.seed = 3
	st.sides = [
		{ faction = "humans", controller = "ai", hero = "", units = attackers, at = Vector2.ZERO },
		{ faction = "dead", controller = "human" if person else "ai", hero = "", units = defenders, at = Vector2.ZERO },
	]
	st.add_city(CityLayouts.TOWN, 1, walls, CampaignData.BUILDINGS.wall.gate_hp[walls], towers)
	st.ladders = ladders
	return BattleSim.new(st)


func _first(s: BattleSim, key: String) -> SimUnit:
	for u in s.units:
		if u.key == key:
			return u
	return null


## The index of the section whose rect holds `y` on the wall line.
func _section_at(s: BattleSim, y: float) -> int:
	for i in s.section_rects.size():
		if y >= s.section_rects[i].position.y and y <= s.section_rects[i].end.y:
			return i
	return -1


func test_sections_in_the_battle() -> void:
	for walls in [1, 2]:
		var s := _siege({ recruit = 1 }, { }, walls, 2)
		T.ok(s.sections.size() > 4, "wall %d: the wall has sections (%d)" % [walls, s.sections.size()])
		T.eq(s.sections.size(), s.section_rects.size(), "a rect each")
		var want: float = CampaignData.BUILDINGS.wall.section_hp[walls] * GameData.GATE_HP_SCALE
		for w in s.sections:
			T.ok(w.structure and w.side == 1 and not w.ranged, "a structure of the defender that never shoots")
			T.near(w.hp, want, 0.01, "wall %d: a section's battle hit points" % walls)
		for r in s.section_rects:
			T.ok(s.nav.is_blocked(r.get_center()), "a standing section blocks")
	T.eq(_siege({ recruit = 1 }, { }, 0).sections.size(), 0, "no wall, no sections")


## One mangonel alone (no towers) breaks a level 1 section, its march included; the time is in the notes.
func test_one_mangonel_breaks_a_level_1_section() -> void:
	var s := _siege({ mangonel = 1 })
	var t0 := -1.0
	while s.time < 600.0 and s.breaches.is_empty():
		s.step()
		for e in s.events:
			if t0 < 0.0 and e.kind == "hit" and s.units[e.target].key == "section":
				t0 = s.time
	print("MANGONEL_SECTION level=1 s=%.1f first_hit=%.1f" % [s.time, t0])
	T.ok(s.time >= 120.0 and s.time <= 240.0, "one section broken in %.1f s" % s.time)
	T.ok(not s.gate.dead, "the gate still stands")


func test_a_path_through_the_breach_once_it_falls() -> void:
	var s := _siege({ recruit = 1 }, { recruit = 1 })
	var r := s.section_rects[_section_at(s, s.gate_rect.get_center().y - 30.0)]
	var out := r.get_center() + Vector2(-20, 0)
	var inn := r.get_center() + Vector2(20, 0)
	s.nav.begin_step() # the defender's own grid has its gate open: only the besieger's is shut
	T.eq(s.nav.waypoint(out, inn), Vector2.INF, "no way in through the standing wall")
	T.ok(s.nav_for(1).is_blocked(r.get_center()), "the section blocks the defender too")
	var events: Array[String] = []
	s._die(s.sections[s.section_rects.find(r)])
	for e in s.events:
		events.append(e.kind)
	T.ok("wall_break" in events, "a wall_break event")
	T.ok(not s.town_shut(), "the town is open")
	for side in [0, 1]:
		s.nav_for(side).begin_step()
		T.ok(s.nav_for(side).waypoint(out, inn) != Vector2.INF, "side %d: a way through the breach" % side)
		T.ok(not s.nav_for(side).is_blocked(r.get_center()), "side %d: the rubble is open ground" % side)
	T.ok(s.nav.is_blocked(s.gate_rect.get_center()), "the gate still blocks")


func test_a_wall_top_archer_drops_into_the_rubble() -> void:
	var s := _siege({ recruit = 1 }, { archer = 6 }, 1, 0, 0, true)
	var k := _section_at(s, s.gate_rect.get_center().y - 30.0)
	var r := s.section_rects[k]
	var ids: Array[int] = []
	for u in s.alive(1):
		ids.append(u.id)
	var mid := r.get_center()
	T.ok(s.deploy_line(1, ids, mid + Vector2(0, -2), mid + Vector2(0, 2)), "archers put on the section")
	var men: Array[SimUnit] = []
	for u in s.alive(1):
		if u.on_wall and r.has_point(u.pos):
			men.append(u)
	T.ok(not men.is_empty(), "archers stand on the section")
	var hp := men[0].hp
	s._die(s.sections[k])
	for u in men:
		T.ok(not u.dead and not u.on_wall, "on the ground, alive")
		T.ok(r.grow(1.0).has_point(u.pos), "in the rubble")
	T.near(men[0].hp, hp - GameData.BREACH_FALL * men[0].max_hp, 0.01, "BREACH_FALL taken")
	for p in s.wall_spots:
		T.ok(not r.has_point(p), "no wall place left on the rubble")
	var low := s.alive(1)[0]
	low.hp = 1.0
	low.on_wall = true # a man at 1 hp on the next breach falls too and lives
	s._wall[low.id] = 1
	low.pos = s.section_rects[k + 1].get_center()
	s._die(s.sections[k + 1])
	T.ok(not low.dead and low.hp > 0.0, "a fall never kills")
	for i in 30 * 5:
		s.step()
	for u in men:
		T.ok(u.dead or not u.on_wall, "still on the ground after 5 s")


func test_a_ladder_on_the_section_falls_with_its_climber() -> void:
	var s := _siege({ recruit = 4 }, { }, 1, 0, 2, true)
	var k := 0
	var sec := _section_at(s, s.ladder_spots[k].y)
	T.ok(sec >= 0, "the first ladder stands on a section")
	var u := s.alive(0)[0]
	s._start_climb(u, k)
	T.eq(s._wall[u.id], 2, "on the ladder")
	var hp := u.hp
	s._die(s.sections[sec])
	T.eq(s.ladder_down[k], 1, "the ladder is down")
	T.eq(s.ladder_down[1], 0, "the other stands")
	T.ok(not u.dead and s._wall[u.id] == 0, "the climber fell, alive")
	T.near(u.hp, hp - GameData.BREACH_FALL * u.max_hp, 0.01, "BREACH_FALL taken")
	T.eq(s._ladder_load[k], 0, "nobody on it")
	var v := s.alive(0)[1]
	v.pos = s._foot(k)
	for i in 30 * 3:
		s.step()
		T.ok(s._wall[v.id] != 2 or s._ladder_of.get(v.id, -1) != k, "nobody climbs a fallen ladder")


func test_a_ram_never_damages_a_section() -> void:
	var s := _siege({ ram = 2, spearman = 30 }, { spearman = 10 })
	for i in 30 * 240:
		s.step()
		if s.over():
			break
	for w in s.sections:
		T.near(w.hp, w.max_hp, 0.01, "section %d untouched" % w.id)
	T.ok(s.breaches.is_empty(), "no breach")


func test_the_order_tower_section_gate() -> void:
	var s := _siege({ mangonel = 1 }, { }, 1, 2)
	var m := _first(s, "mangonel")
	var order: Array[String] = []
	while s.time < 900.0 and order.size() < 3:
		s.step()
		for e in s.events:
			if e.kind == "hit" and e.attacker == m.id:
				var k: String = s.units[e.target].key
				if order.is_empty() or order.back() != k:
					order.append(k)
	T.eq(order, ["tower", "section", "gate"] as Array[String], "towers, one section, then the gate: %s" % [order])
	T.eq(s.breaches.size(), 1, "one breach, then the gate")
	T.ok(m.target == s.gate, "aims at the gate now")


## The computer's besieger goes in through a breach: its infantry reaches the town with the gate standing.
func test_the_computer_storms_the_breach() -> void:
	var s := _siege({ mangonel = 1, spearman = 40 }, { spearman = 5 })
	var inside := false
	while s.time < 600.0 and not inside:
		s.step()
		for u in s.alive(0):
			if u.key == "spearman" and s.inner.has_point(u.pos) and not u.on_wall:
				inside = true
	T.ok(not s.breaches.is_empty(), "a breach opened")
	T.ok(inside, "a spearman stands in the town (%.1f s)" % s.time)
	T.ok(not s.gate.dead, "with the gate standing")


func test_the_same_seed_gives_the_same_breach() -> void:
	var h: Array[int] = []
	for run in 2:
		# phase E Task 2: 30 defending spearmen, not 10 (with regiments the ladders took the town at 118 s, before a breach)
		var s := _siege({ mangonel = 2, spearman = 30 }, { archer = 10, spearman = 30 }, 1, 0, 2)
		while s.time < 400.0 and not s.over():
			s.step()
		T.ok(not s.breaches.is_empty(), "run %d: a breach" % run)
		h.append(s.state_hash())
	T.eq(h[0], h[1], "the same state_hash")


func test_a_breach_is_drawn_as_rubble() -> void:
	T.ok(ResourceLoader.exists("res://assets/models/city/wall_broken.glb"), "the rubble piece exists")
	var s := _siege({ recruit = 1 })
	var view := BattleView.new()
	view.renderer = StubRenderer.new()
	tree.root.add_child(view)
	view.setup(s, [Color.BLUE, Color.RED] as Array[Color])
	var walls := view.city.piece_count("wall")
	T.eq(view.city.piece_count("wall_broken"), 0, "no rubble yet")
	var k := _section_at(s, s.gate_rect.get_center().y - 30.0)
	s._die(s.sections[k])
	view.sync(0.0, 0.1)
	var gone := walls - view.city.piece_count("wall")
	T.ok(gone >= 2, "wall pieces of the section hidden (%d)" % gone)
	T.eq(view.city.piece_count("wall_broken"), gone, "rubble in their place")
	var mid := s.section_rects[k].get_center()
	T.ok(view.ground_height_at(mid) < 1.0, "troops in the breach stand on the ground")
	view.free()


func test_mangonels_lower_the_counted_wall() -> void:
	var st := BattleSetup.new()
	st.sides = [
		{ faction = "humans", controller = "ai", hero = "", units = { spearman = 100 }, at = Vector2.ZERO },
		{ faction = "dead", controller = "ai", hero = "", units = { shooter = 100 }, at = Vector2.ZERO },
	]
	st.add_city(CityLayouts.TOWN, 1, 1, 30000.0, 0)
	var base := AutoResolve.side_strength(st, 1)
	st.sides[0].units = { spearman = 100, mangonel = 1 }
	var one := AutoResolve.side_strength(st, 1)
	st.sides[0].units = { spearman = 100, mangonel = 9 }
	var many := AutoResolve.side_strength(st, 1)
	st.sides[0].units = { spearman = 100, ram = 1 }
	var ram := AutoResolve.side_strength(st, 1)
	T.ok(one < base, "a mangonel lowers the wall's worth")
	T.ok(many <= one, "more lower it more")
	T.ok(ram < base, "a ram counts against the gate as before")


class StubRenderer extends Node3D:
	var struck: Array[Dictionary] = []


	func setup(_colours: Array[Color]) -> void:
		pass


	func sync(_units: Array[SimUnit], _blend: float, _dt: float, _sim_time: float) -> void:
		pass


	func play(_event: Dictionary) -> void:
		pass


## Part 2 review: each engine keeps the section it marked; a fresh "nearest" from its stand (up to 6 m beside the line
## of fire, half a section) walked engines along the wall and spread their blows over many sections.
func test_each_mangonel_keeps_its_section() -> void:
	var s := _siege({ mangonel = 5 })
	var hit := { } # mangonel id -> { section id: true }
	while s.time < 400.0 and s.breaches.is_empty():
		s.step()
		for e in s.events:
			if e.kind == "hit" and s.units[e.target].key == "section":
				var m: Dictionary = hit.get(e.attacker, { })
				m[e.target] = true
				hit[e.attacker] = m
	T.ok(not s.breaches.is_empty(), "a breach within 400 s (%.1f s)" % s.time)
	T.eq(hit.size(), 5, "all five shot")
	for id: int in hit:
		T.eq(hit[id].size(), 1, "mangonel %d hit one section: %s" % [id, hit[id].keys()])


## Part 2 review: a summoner on the wall-top calls its troops into the town, not outside the wall.
func test_a_summoner_on_the_wall_calls_into_the_town() -> void:
	var s := _siege({ recruit = 30 }, { fiend_caller = 2 })
	var called: Array[SimUnit] = []
	while s.time < 180.0 and called.is_empty():
		s.step()
		for u in s.units:
			if u.summoner >= 0 and not u.dead:
				called.append(u)
	T.ok(not called.is_empty(), "the callers called (%.1f s)" % s.time)
	for f in called:
		T.ok(s.inner.has_point(f.pos), "%s at %s is in the town %s" % [f.key, f.pos, s.inner])
