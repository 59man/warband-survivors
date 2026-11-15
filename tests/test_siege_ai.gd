extends RefCounted
## The computer's siege plans (SideAI._attack, _defend) and the siege time limit.


## A siege of the TOWN held by side 1 (`defenders`, groups at `posts`), attacked by side 0 (`attackers`) standing `a_at`
## from the keep. Both sides are computer-played. `gate_hp` 0 starts it with the gate broken.
func siege(
	attackers: Dictionary,
	defenders: Dictionary,
	walls := 1,
	posts := { },
	a_at := Vector2(-75, 0),
	gate_hp := 3000.0,
) -> BattleSim:
	var st := BattleSetup.new()
	st.seed = 5
	st.sides = [
		{ faction = "humans", controller = "ai", hero = "", units = attackers },
		{ faction = "dead", controller = "ai", hero = "", units = defenders, posts = posts },
	]
	st.add_city(CityLayouts.TOWN, 1, walls, gate_hp)
	st.sides[0].at = st.keep.pos + a_at
	return BattleSim.new(st)


## The gate stands whatever the attackers do.
func iron_gate(s: BattleSim) -> void:
	s.gate.hp = 1.0e9
	s.gate.max_hp = 1.0e9


func run(s: BattleSim, steps: int) -> void:
	for i in steps:
		s.step()


func living(s: BattleSim, side: int, cls: String) -> Array[SimUnit]:
	var out: Array[SimUnit] = []
	for u in s.units:
		if u.side == side and not u.dead and not u.structure and u.cls == cls:
			out.append(u)
	return out


func test_gate_outside_mirrors_gate_inside() -> void:
	var s := siege({ spearman = 1 }, { spearman = 1 })
	var c := s.gate_rect.get_center()
	var a := s.gate_outside(10.0)
	var b := s.gate_inside(10.0)
	T.near(a.distance_to(c), b.distance_to(c), 0.001, "same distance")
	T.near((a - c).dot(b - c), -a.distance_to(c) * b.distance_to(c), 0.001, "the other side")
	T.ok(not s.inner.has_point(a) and s.inner.has_point(b), "outside and inside the walls")


func test_attacking_archers_shoot_the_walls_from_outside() -> void:
	var s := siege({ archer = 40, spearman = 10 }, { archer = 8, spearman = 10 })
	iron_gate(s)
	var wall_hits := 0
	for i in 240:
		s.step()
		for e in s.events:
			if (
				e.kind == "hit" and e.ranged and s.units[e.attacker].side == 0
				and s.units[e.target].on_wall
			):
				wall_hits += 1
	T.ok(wall_hits > 0, "attacking archers hit the wall archers: %d" % wall_hits)
	var archers := living(s, 0, "rng")
	T.ok(archers.size() > 20, "archers alive: %d" % archers.size())
	var near := 0
	for u in archers:
		T.ok(not s.inner.has_point(u.pos), "outside the walls")
		for p in s.wall_spots:
			if u.pos.distance_to(p) <= u.reach:
				near += 1
				break
	T.ok(near >= archers.size() * 0.5, "in reach of the wall: %d of %d" % [near, archers.size()])


func test_riders_wait_outside_while_the_gate_stands() -> void:
	var s := siege({ rider = 10, spearman = 10 }, { spearman = 10 })
	iron_gate(s)
	var c := s.gate_rect.get_center()
	for i in 900:
		s.step()
		if i % 30 == 29:
			for u in living(s, 0, "cav"):
				T.ok(
					u.pos.distance_to(c) >= 30.0 and not s.inner.has_point(u.pos),
					"rider %.0f m out" % u.pos.distance_to(c),
				)
				break
	T.eq(living(s, 0, "cav").size(), 10, "none lost")
	T.near(s.anchor_of(0, "cav").distance_to(s.gate_outside(SideAI.CAV_WAIT)), 0.0, 0.5, "the cavalry post")


func test_riders_ride_in_when_the_gate_breaks() -> void:
	var s := siege({ rider = 10, spearman = 10 }, { spearman = 10 })
	iron_gate(s)
	run(s, 300)
	s.gate.hp = 1.0
	s._hit(living(s, 0, "inf")[0], s.gate)
	T.ok(s.gate.dead, "broken")
	run(s, 1800) # 60 s
	var in_n := 0
	for u in living(s, 0, "cav"):
		in_n += 1 if s.inner.has_point(u.pos) else 0
	T.ok(in_n >= 5, "riders inside the walls: %d of %d" % [in_n, living(s, 0, "cav").size()])


## Attacking cavalry with nothing it can reach (the only defenders stand on the walls) used to stand still after the
## gate broke; now it holds the keep's yard.
func test_riders_do_not_stand_idle_after_the_break() -> void:
	var s := siege({ rider = 10 }, { archer = 3 }, 1, { }, Vector2(-75, 0), 0.0)
	T.ok(s.gate.dead, "gate starts broken")
	run(s, 1200)
	var riders := living(s, 0, "cav")
	var at_keep := 0
	for u in riders:
		at_keep += 1 if u.pos.distance_to(s.keep.pos) <= s.keep.r + 6.0 else 0
	T.ok(
		riders.size() >= 5 and at_keep >= riders.size() * 0.8,
		"riders at the keep: %d of %d" % [at_keep, riders.size()],
	)


func test_defenders_stay_at_their_posts_during_an_assault() -> void:
	var s := siege(
		{ archer = 40, spearman = 60, rider = 20 },
		{ archer = 40, spearman = 40, rider = 10 },
	)
	var grown := s.inner.grow(GameData.HOLD_ENGAGE) # a plug at the gap fights what comes within HOLD_ENGAGE of its slot
	var out := 0
	for i in 600:
		s.step()
		if i % 15 == 0:
			for u in s.units:
				if (
					u.side == 1 and not u.dead and not u.structure
					and not u.on_wall and not grown.has_point(u.pos)
				):
					out += 1
	T.eq(out, 0, "defender sightings outside the walls")


func test_gate_post_plugs_the_gap_after_the_break() -> void:
	var s := siege({ spearman = 3 }, { spearman = 20 }, 1, { }, Vector2(-100, 0))
	iron_gate(s)
	run(s, 40)
	T.near(s.anchor_of(1, "inf").distance_to(s.gate_inside(SideAI.GATE_INFANTRY)), 0.0, 0.5, "holds the gate while it stands")
	s.gate.hp = 1.0
	s._hit(living(s, 0, "inf")[0], s.gate)
	run(s, 40)
	T.near(s.anchor_of(1, "inf").distance_to(s.gate_inside(SideAI.GATE_PLUG)), 0.0, 0.5, "plugs the gap once broken")


func test_overflow_archers_follow_the_gate_post() -> void:
	var s := siege({ spearman = 3 }, { archer = 400 })
	run(s, 40)
	T.ok(s.group_ids(1, "rng").size() > 0, "some stand on the ground")
	T.near(s.anchor_of(1, "rng").distance_to(s.gate_inside(SideAI.GATE_INFANTRY)), 0.0, 0.5, "the gate post, not gate_inside(16)")


func test_the_computer_defender_uses_the_given_posts() -> void:
	var s := siege(
		{ spearman = 3 },
		{ archer = 400, spearman = 20 },
		1,
		{ rng = "keep", inf = "keep" },
	)
	run(s, 40)
	T.near(s.anchor_of(1, "rng").distance_to(s.keep.pos), 0.0, 0.5, "archers at the keep")
	T.near(s.anchor_of(1, "inf").distance_to(s.keep.pos), 0.0, 0.5, "infantry at the keep")
	var t := siege(
		{ spearman = 3 },
		{ archer = 400, spearman = 20 },
		1,
		{ cav = "gate", inf = "walls" },
	)
	run(t, 40)
	T.near(t.anchor_of(1, "inf").distance_to(t.gate_inside(SideAI.GATE_INFANTRY)), 0.0, 0.5, "walls for a melee group = the gate")


func test_defenders_fall_back_to_the_keep_when_outnumbered_inside() -> void:
	var s := siege({ spearman = 30 }, { spearman = 5 }, 1, { }, Vector2(-30, 25))
	iron_gate(s)
	T.ok(s.inner.has_point(s.units[0].pos), "the attackers start inside")
	run(s, 40)
	T.near(s.anchor_of(1, "inf").distance_to(s.keep.pos), 0.0, 0.5, "every ground group holds the keep's yard")


func test_a_town_without_walls_charges() -> void:
	var s := siege({ spearman = 10 }, { spearman = 10, archer = 10 }, 0)
	T.ok(s.gate == null and s.wall_spots.is_empty(), "no walls")
	run(s, 40)
	T.eq(s.order_of(1, "inf"), BattleSim.Order.CHARGE, "infantry charges")
	T.eq(s.order_of(1, "rng"), BattleSim.Order.CHARGE, "archers charge")


## One archer against one spearman in the keep's yard behind a closed gate: nobody can reach anybody.
func test_the_time_limit_ends_a_stalemate() -> void:
	var s := siege({ archer = 1 }, { spearman = 1 }, 1, { inf = "keep" })
	iron_gate(s)
	var limit := int(GameData.SIEGE_TIME_LIMIT / BattleSim.STEP) + 2
	for i in limit - 60:
		s.step()
	T.ok(not s.over() and s.winner() == -1, "going on at %.0f s" % s.time)
	for i in 60:
		s.step()
	T.ok(s.time >= GameData.SIEGE_TIME_LIMIT, "reached the limit: %.1f s" % s.time)
	T.ok(s.over(), "over at the time limit")
	T.eq(s.winner(), s.defender, "the defender wins")


func test_no_time_limit_in_a_field_battle() -> void:
	var st := BattleSetup.new()
	st.sides = [
		{
			faction = "humans",
			controller = "ai",
			hero = "",
			units = { spearman = 1 },
			at = Vector2(-10, 0),
		},
		{
			faction = "dead",
			controller = "ai",
			hero = "",
			units = { spearman = 1 },
			at = Vector2(10, 0),
		},
	]
	var s := BattleSim.new(st)
	s.time = GameData.SIEGE_TIME_LIMIT + 1.0
	T.ok(not s.over(), "a field battle has none")


## With no infantry left to batter the gate, the waiting riders do it instead of waiting forever.
func test_riders_batter_the_gate_when_no_infantry_is_left() -> void:
	var s := siege({ rider = 20 }, { spearman = 5 }, 1, { inf = "keep" })
	run(s, 30 * 30)
	T.ok(
		s.gate.hp < s.gate.max_hp,
		"the gate took damage (%.0f / %.0f)" % [s.gate.hp, s.gate.max_hp],
	)
