extends RefCounted
## Wall-tops and posts: the siege defender's ranged troops (and infantry it posts there) stand on the walls, take no
## group orders of the computer, and only ranged attacks (and climbers, test_ladders.gd) reach them. Needs the tree for the view check.

var tree: SceneTree


## Stands in for UnitRenderer (only the ground height is under test).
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


## A siege of the TOWN held by side 1 (`defenders`), attacked by side 0 (`attackers`) standing `a_at` from the keep.
func siege(
	attackers: Dictionary,
	defenders: Dictionary,
	controller := "human",
	walls := 1,
	a_at := Vector2(-75, 0),
) -> BattleSim:
	var st := BattleSetup.new()
	st.seed = 5
	st.sides = [
		{ faction = "humans", controller = controller, hero = "", units = attackers },
		{ faction = "dead", controller = controller, hero = "", units = defenders },
	]
	st.add_city(CityLayouts.TOWN, 1, walls, 3000.0)
	st.sides[0].at = st.keep.pos + a_at
	return BattleSim.new(st)


func on_wall(s: BattleSim) -> Array[SimUnit]:
	var out: Array[SimUnit] = []
	for u in s.units:
		if u.on_wall and not u.dead:
			out.append(u)
	return out


func in_a_wall_rect(s: BattleSim, p: Vector2) -> bool:
	for b in s.blocks:
		if b.piece == "wall" and b.rect.has_point(p):
			return true
	return false


func test_ranged_take_the_walls() -> void:
	var s := siege({ spearman = 10 }, { archer = 100 })
	var w := on_wall(s)
	T.eq(w.size(), 100, "every archer on the wall")
	for u in w:
		T.ok(in_a_wall_rect(s, u.pos), "on a wall rect: %s" % u.pos)
	var close := 0
	for i in w.size():
		for j in range(i + 1, w.size()):
			close += 1 if w[i].pos.distance_to(w[j].pos) < 1.0 else 0
	T.eq(close, 0, "pairs closer than 1 m")


## The wall is WALL_T (8 m) thick: the wall-top holds GameData.WALL_RANKS ranks side by side, all on the walkway.
func test_wall_top_holds_two_ranks() -> void:
	T.eq(CityLayouts.WALL_T, 8.0, "the owner's 8 m wall")
	T.ok(GameData.WALL_RANKS >= 2, "at least two ranks")
	var s := siege({ spearman = 10 }, { archer = 10 })
	var xs := { }
	for p in s.wall_spots:
		if in_a_wall_rect(s, p) and p.x < s.inner.position.x:
			xs[snappedf(p.x, 0.01)] = true
	T.eq(xs.size(), GameData.WALL_RANKS, "one line of spots per rank across the wall")
	var g := s.gate_rect
	for x: float in xs:
		T.ok(x > g.position.x + 0.5 and x < g.end.x - 0.5, "rank at x=%.1f stands on the walkway" % x)
	var lo: float = xs.keys().min()
	var hi: float = xs.keys().max()
	T.ok(hi - lo >= 2.0, "the ranks stand at least 2 m apart: %.1f" % (hi - lo))
	var many := siege({ spearman = 10 }, { archer = 130 })
	var close := 0
	var w := on_wall(many)
	T.eq(w.size(), 130, "130 archers all up")
	for i in w.size():
		for j in range(i + 1, w.size()):
			close += 1 if w[i].pos.distance_to(w[j].pos) < 1.0 else 0
	T.eq(close, 0, "pairs closer than 1 m")


## Playtest choice L (2026-12): the first rank at the outer parapet, the next right behind it, and who has no foe looks out,
## also after a walk along the wall.
func test_wall_men_stand_at_the_outer_parapet_and_look_out() -> void:
	var s := siege({ spearman = 10 }, { archer = 60 })
	var mid := s.gate_rect.get_center().x
	var out := signf(mid - s.keep.pos.x)
	var first := 0
	var here := 0
	for u in on_wall(s):
		if s.inner.position.x < u.slot.x: # on another side than the main gate's
			continue
		var d := (u.slot.x - mid) * out
		T.ok(d > -0.5, "nobody at the town side: %.1f" % d)
		here += 1
		first += 1 if d > 1.5 else 0
	T.ok(here > 10 and first * 2 >= here - 4, "half of them at the outer parapet: %d" % first)
	for u in s.units:
		if u.side == 0:
			u.dead = true
	for u in on_wall(s):
		u.facing = -s.out_at(u.pos)
		s._update_up(u, null)
		T.eq(u.facing, s.out_at(u.pos), "he looks out")


func test_wall_fills_nearest_gate_first() -> void:
	var s := siege({ spearman = 10 }, { archer = 10 })
	var w := on_wall(s)
	T.eq(w.size(), 10, "all ten up")
	for u in w:
		T.ok(s.gate_rects.any(func(g: Rect2) -> bool: return u.pos.distance_to(g.get_center()) < 20.0), "near a gate: %s" % u.pos)


func test_overflow_goes_to_the_gate() -> void:
	var s := siege({ spearman = 10 }, { archer = 700 })
	T.ok(
		s.wall_spots.size() > 100 and s.wall_spots.size() < 700,
		"some spots: %d" % s.wall_spots.size(),
	)
	T.eq(on_wall(s).size(), s.wall_spots.size(), "every spot taken")
	for i in 60:
		s.step()
	var ground := 0
	for u in s.units:
		if u.side == 1 and not u.on_wall and not u.structure:
			ground += 1
			T.ok(not s.nav_for(u.side).is_blocked(u.pos), "ground archer in blocked ground: %s"
				% u.pos)
	T.eq(ground, 700 - s.wall_spots.size(), "the rest stand on the ground")
	T.ok(s.anchor_of(1, "rng").distance_to(s.gate_inside(SideAI.GATE_INFANTRY)) < 0.5, "the rest hold at the gate post")


## Infantry may stand on the walls too (owner, 2026-11-16); cavalry never does.
func test_infantry_takes_the_wall_cavalry_does_not() -> void:
	var s := siege({ spearman = 10 }, { spearman = 20, archer = 5, rider = 4 })
	var all: Array[int] = []
	for u in s.units:
		if u.side == 1 and u.cls in GameData.GROUPS:
			all.append(u.id)
	T.ok(
		s.deploy_line(1, all, s.wall_spots[0], s.wall_spots[10]),
		"everybody on a line along a wall",
	)
	var inf := 0
	for u in on_wall(s):
		T.ok(u.cls != "cav", "cavalry on the wall")
		inf += 1 if u.cls == "inf" else 0
	T.eq(inf, 20, "the infantry goes up")
	T.eq(on_wall(s).size(), 25, "and the archers")


func test_no_wall_no_wall_post() -> void:
	var s := siege({ spearman = 10 }, { archer = 20 }, "human", 0)
	T.eq(s.wall_spots.size(), 0, "no spots")
	T.eq(on_wall(s).size(), 0, "nobody on a wall")


## Men on the attacked wall keep their places; those on a quiet one may go along the wall-top to it (note 12c), never down.
func test_wall_units_never_move() -> void:
	var s := siege(
		{ spearman = 100, archer = 40 },
		{ archer = 60, spearman = 30 },
		"ai",
		1,
		Vector2(-60, 0),
	)
	var at := { }
	for u in on_wall(s):
		at[u.id] = u.pos
	T.eq(at.size(), 60, "on the wall")
	for i in 300:
		s.step()
	var foe := s.units[s.group_ids(0, "inf")[0]].pos
	var west := 0
	for id: int in at:
		if CityLayouts.side_at(s.inner, at[id]) == CityLayouts.side_at(s.inner, foe):
			west += 1
			T.eq(s.units[id].pos, at[id], "wall unit %d stayed" % id)
		else:
			T.ok(s.units[id].on_wall, "wall unit %d is still up there" % id)
	T.ok(west > 0, "some stand on the attacked wall")


## Group orders (give_order: the computer's) skip wall units; a person's order to them followed at once by Halt leaves
## them on the wall where they stand (a ground order alone takes them down the stairs: test_stairs.gd).
func test_orders_skip_wall_units() -> void:
	# the foe stands beyond bow reach (75 m), else a charging archer is already in range and stays put
	var s := siege({ spearman = 10 }, { archer = 700 }, "human", 1, Vector2(-200, 0))
	var wall: Array[int] = []
	var at := { }
	for u in on_wall(s):
		wall.append(u.id)
		at[u.id] = u.pos
	s.give_order(1, "rng", BattleSim.Order.CHARGE)
	# phase E Task 2: no Hold of the wall men to the keep first: it would reach their whole regiments, ground men too
	s.halt_units(1, wall)
	T.eq(s.order_of(1, "rng"), BattleSim.Order.CHARGE, "ground archers charge")
	var ground := s.group_ids(1, "rng")
	T.eq(ground.size(), 700 - wall.size(), "the order went to the ground archers only")
	var start := { }
	for id in ground:
		start[id] = s.units[id].pos
	for i in 90:
		s.step()
	for id in wall:
		T.eq(s.units[id].pos, at[id], "wall unit %d stayed" % id)
	var moved := 0
	for id in ground:
		moved += 1 if s.units[id].pos.distance_to(start[id]) > 3.0 else 0
	T.ok(moved > ground.size() / 2, "ground archers moved: %d of %d" % [moved, ground.size()])


func test_melee_cannot_target_wall_units() -> void:
	var s := siege({ spearman = 200 }, { archer = 100 }, "ai")
	T.eq(on_wall(s).size(), 100, "defenders only on the wall")
	var bad := 0
	for i in 600:
		s.step()
		for u in s.units:
			if u.side == 0 and not u.dead and u.target != null and u.target.on_wall:
				bad += 1
	T.eq(bad, 0, "melee targets on the wall")


func test_wall_top_mods() -> void:
	var s := siege({ archer = 1 }, { archer = 1 })
	var w := on_wall(s)[0]
	T.near(s._reach[w.id], GameData.UNITS.archer.reach * 1.3, 0.001, "reach +30 %")
	T.eq(w.mods, GameData.WALL_TOP, "wall-top mods")
	var a := SimUnit.from_data("archer", 0, Vector2.ZERO, 99)
	T.near(Combat.damage(a, w), GameData.dmg_of(GameData.UNITS.archer) * 0.5, 0.001, "arrows do half")
	for i in 30:
		s.step()
	T.eq(w.mods, GameData.WALL_TOP, "kept after thinking")


func test_only_wall_defenders_left_battle_ends() -> void:
	var s := siege({ spearman = 200 }, { archer = 100 }, "ai")
	var steps := 0
	while not s.over() and steps < 180 * 30:
		s.step()
		steps += 1
	T.ok(s.over(), "over within 180 s (t %.0f s)" % s.time)
	T.ok(s.gate.dead, "the gate was battered down")
	T.eq(s.winner(), 0, "attacker wins")
	T.eq(s.keep_taken_by, 0, "by taking the keep")


func test_wall_units_drawn_on_top() -> void:
	var s := siege({ spearman = 10 }, { archer = 10 })
	var v := BattleView.new()
	v.renderer = StubRenderer.new()
	tree.root.add_child(v)
	v.setup(s, [Color.BLUE, Color.RED] as Array[Color])
	T.eq(v.ground_height_at(s.wall_spots[0]), GameData.WALL_HEIGHT, "on the wall")
	T.eq(v.ground_height_at(s.keep.pos), 0.0, "in the yard")
	T.eq(v.ground_height_at(s.gate_rect.get_center()), 0.0, "in the gate")
	v.free()


## Playtest round 3 (2026-12): a right click on a foe took every archer off the wall, into the yard, where none could shoot.
func test_shooters_on_the_wall_shoot_the_regiment_they_are_sent_at_from_there() -> void:
	var s := siege({ spearman = 40, archer = 40 }, { archer = 20 }, "human", 1, Vector2(-62, 0))
	s.step()
	var up := on_wall(s)
	T.ok(up.size() > 0, "shooters on the wall")
	var ids: Array[int] = []
	for u in up:
		ids.append(u.id)
	for key: String in ["spearman", "archer"]: # the one, then the other: one of them is not the nearest
		var foe := -1
		for u in s.units:
			if u.side == 0 and u.key == key and not u.dead:
				foe = BattleSim.band_key(u)
				break
		T.ok(s.attack(1, ids, foe), "an order: " + key)
		for i in 40:
			s.step()
		var at := 0
		var other := 0
		for u in up:
			T.ok(u.on_wall or u.dead, "he keeps his place")
			if not u.dead and u.target != null:
				var in_reach := s._band_man(foe, u.pos, s._reach[u.id]) != null
				at += 1 if BattleSim.band_key(u.target) == foe else 0
				other += 1 if in_reach and BattleSim.band_key(u.target) != foe else 0
		T.ok(at > 0, "%s: shot at by %d" % [key, at])
		T.eq(other, 0, key + ": nobody who can reach it shoots at another")
	T.ok(s.mark_of(ids[0]) >= 0, "the mark stays")
	s.unmark(ids)
	T.eq(s.mark_of(ids[0]), -1, "until a Halt")
