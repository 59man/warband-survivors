extends RefCounted
## The computer's siege plans (SideAI._attack, _defend) and the siege time limit.


## A siege of the TOWN held by side 1 (`defenders`, at their default posts), attacked by side 0 (`attackers`) standing `a_at`
## from the keep. Both sides are computer-played. `gate_hp` 0 starts it with the gate broken.
func siege(
	attackers: Dictionary,
	defenders: Dictionary,
	walls := 1,
	a_at := Vector2(-75, 0),
	gate_hp := 3000.0,
	ladders := 0,
) -> BattleSim:
	var st := BattleSetup.new()
	st.seed = 5
	st.sides = [
		{ faction = "humans", controller = "ai", hero = "", units = attackers },
		{ faction = "dead", controller = "ai", hero = "", units = defenders },
	]
	st.add_city(CityLayouts.TOWN, 1, walls, gate_hp)
	st.ladders = ladders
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
		if i % 30 == 29 and i >= 89: # phase E Task 2: they start 20 m from the gate and walk to the post, 3 s, not 1
			for u in living(s, 0, "cav"):
				T.ok(
					u.pos.distance_to(c) >= 30.0 and not s.inner.has_point(u.pos),
					"rider %.0f m out" % u.pos.distance_to(c),
				)
				break
	T.eq(living(s, 0, "cav").size(), 10, "none lost")
	var post := s.gate_outside(SideAI.CAV_WAIT).clamp(s.arena.position + Vector2(9, 9), s.arena.end - Vector2(9, 9)) # HOLD_MARGIN
	T.near(s.anchor_of(0, "cav").distance_to(post), 0.0, 0.5, "the cavalry post")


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
	var s := siege({ rider = 10 }, { archer = 3 }, 1, Vector2(-75, 0), 0.0)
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
	var s := siege({ spearman = 3 }, { spearman = 20 }, 1, Vector2(-100, 0))
	iron_gate(s)
	run(s, 40)
	T.near(s.anchor_of(1, "inf").distance_to(s.gate_inside(SideAI.GATE_INFANTRY)), 0.0, 0.5, "holds the gate while it stands")
	s.gate.hp = 1.0
	s._hit(living(s, 0, "inf")[0], s.gate)
	run(s, 40)
	T.near(s.anchor_of(1, "inf").distance_to(s.gate_inside(SideAI.GATE_PLUG)), 0.0, 0.5, "plugs the gap once broken")


func test_overflow_archers_follow_the_gate_post() -> void:
	var s := siege({ spearman = 3 }, { archer = 700 })
	run(s, 40)
	T.ok(s.group_ids(1, "rng").size() > 0, "some stand on the ground")
	T.near(s.anchor_of(1, "rng").distance_to(s.gate_inside(SideAI.GATE_INFANTRY)), 0.0, 0.5, "the gate post, not gate_inside(16)")


func test_defenders_fall_back_to_the_keep_when_outnumbered_inside() -> void:
	var s := siege({ spearman = 30 }, { spearman = 5 }, 1, Vector2(-30, 25))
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


## One spearman against one spearman in the keep's yard behind a closed gate: nobody can reach anybody (an archer's arc
## shot would clear the wall).
func test_the_time_limit_ends_a_stalemate() -> void:
	var s := siege({ spearman = 1 }, { spearman = 1 })
	s.sides[1].controller = "human" # stays in the keep's yard, where it was placed
	T.ok(
		s.deploy_line(1, s.group_ids(1, "inf"), s.keep.pos, s.keep.pos),
		"placed in the keep's yard",
	)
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
	var s := siege({ rider = 20 }, { spearman = 5 })
	run(s, 30 * 30)
	T.ok(
		s.gate.hp < s.gate.max_hp,
		"the gate took damage (%.0f / %.0f)" % [s.gate.hp, s.gate.max_hp],
	)


## Ruling 7 and 8 of phase 4: the defence preset brings two ladders, and the computer attacker sends column_men of its
## infantry to them from the start (split evenly), so a man is on a ladder within 60 s.
func test_defence_attacker_climbs_within_60_s() -> void:
	var st := Presets.make("defence", 1, 0.25)
	T.eq(st.ladders, 2, "the defence preset brings two ladders")
	T.eq(Presets.make("siege", 1, 0.25).ladders, 2, "the siege preset too")
	for d in st.sides:
		d.controller = "ai"
	var s := BattleSim.new(st)
	var att := 1 - s.defender
	var inf := s.group_ids(att, "inf").size()
	s.step()
	var at_foot: Array[int] = [0, 0]
	for u in s.units: # the dead too: the wall's first volley falls in the same step
		if u.side != att or u.cls != "inf" or u.band == -1:
			continue
		if u.column >= 0: # phase E Task 2: a column is per man (he stays in his regiment)
			at_foot[u.column] += 1
	T.eq(
		at_foot[0] + at_foot[1],
		SideAI.column_men(2, inf),
		"the ladder columns of %d infantry" % inf,
	)
	T.ok(
		SideAI.column_men(2, inf) < roundi(GameData.AI_LADDER_SHARE * inf),
		"capped by AI_LADDER_COLUMN",
	)
	T.ok(absi(at_foot[0] - at_foot[1]) <= 1, "split evenly: %s" % [at_foot])
	var climbed := false
	while s.time < 60.0 and not climbed:
		s.step()
		for u in s.units:
			if u.side == att and not u.dead and (u.climb > 0.0 or u.on_wall or u.went_down):
				climbed = true
				break
	T.ok(climbed, "an attacker climbed by %.1f s" % s.time)


## Ruling 8: attackers at the foot of ladder 0 (a person's, holding there): the computer defender sends infantry from the
## ground up the stairs to that ladder's top, and none to ladder 1, where nobody stands.
func test_defender_sends_wall_infantry_to_a_threatened_ladder() -> void:
	var s := siege({ spearman = 10 }, { spearman = 30 }, 1, Vector2(-75, 0), 3000.0, 2)
	s.sides[0].controller = "human"
	iron_gate(s)
	var ids := s.group_ids(0, "inf")
	var at := s._foot(0) + s.out_at(s.ladder_spots[0]) * 6.0 # outside LADDER_R: they wait at the foot, nobody climbs
	for id in ids:
		s.units[id].pos = at
	s.order_units(0, ids, BattleSim.Order.HOLD, at)
	var near := func(k: int) -> int:
		var n := 0
		for u in living(s, 1, "inf"):
			var p := u.up_to if u.up_to != Vector2.INF else u.slot
			if (
				(u.on_wall or u.up_to != Vector2.INF)
				and p.distance_to(s._top(k)) <= GameData.WALL_FIGHT_R
			):
				n += 1
		return n
	var guards: int = GameData.LADDER_GUARDS.inf
	T.eq(near.call(0), guards, "only the guards at the start")
	run(s, 15 * 30)
	T.ok(near.call(0) > guards, "infantry sent to the threatened ladder: %d" % near.call(0))
	var up := 0
	for u in living(s, 1, "inf"):
		up += 1 if u.on_wall and u.pos.distance_to(s._top(0)) <= GameData.WALL_FIGHT_R else 0
	T.ok(up > guards, "and up there by the stairs: %d" % up)
	T.eq(near.call(1), guards, "none to the quiet ladder")


## Climbers in the town too few to open the gate are no batterers: with no attacking infantry left outside the walls,
## the waiting riders batter the gate (the campaign siege that stood 900 s in phase 4 Task 5).
func test_riders_batter_when_the_only_infantry_is_in_the_town() -> void:
	var s := siege({ rider = 10, spearman = 2 }, { rider = 3 })
	for u in living(s, 0, "inf"):
		u.hp = 1.0e9
		s._go_down(u, s.gate_inside(2.0))
	run(s, 30 * 30)
	T.eq(living(s, 0, "inf").size(), 2, "the two stay in the town")
	T.ok(
		s.gate.hp < s.gate.max_hp,
		"the riders battered it (%.0f / %.0f)" % [s.gate.hp, s.gate.max_hp],
	)


## Review fix H1: mages stand in the "back" place, but one Lamp Sister's short reach must not pull every bow to the wall:
## each class holds at RANGE_FRACTION of its own reach.
func test_mages_do_not_pull_the_archers_to_the_wall() -> void:
	var dist := []
	for mages in [0, 4]:
		var army := { archer = 40, spearman = 10 }
		if mages > 0:
			army["lamp_sister"] = mages
		var s := siege(army, { archer = 8, spearman = 10 })
		iron_gate(s)
		run(s, 150)
		var c := s.gate_rect.get_center()
		var sum := 0.0
		var archers := living(s, 0, "rng")
		for u in archers:
			sum += u.slot.distance_to(c)
		dist.append(sum / maxf(archers.size(), 1))
	T.near(dist[0], dist[1], 3.0, "archers' slots with / without mages: %.1f / %.1f m from the gate" % [dist[0], dist[1]])


## Audit BUG-25: a computer hero on Hard uses its abilities in a siege, as the field plan does.
func test_a_hard_hero_uses_its_abilities_in_a_siege() -> void:
	var st := BattleSetup.new()
	st.seed = 5
	st.sides = [
		{ faction = "humans", controller = "ai", hero = GameData.FACTIONS.humans.heroes[0], units = { spearman = 20 }, ai_level = CampaignData.ai_level("hard") },
		{ faction = "dead", controller = "ai", hero = "", units = { spearman = 200 } },
	]
	st.add_city(CityLayouts.TOWN, 1, 1, 1.0e9)
	st.sides[0].at = st.keep.pos + Vector2(-30, 0)
	var s := BattleSim.new(st)
	T.ok(s.sides[0].hero != null, "setup: the attacker has a hero")
	T.eq(s.ability_wait(0, 0), 0.0, "setup: ready")
	for u in s.units:
		if u.side == 1 and u.band >= 0:
			s.sides[0].hero.pos = u.pos # the hero stands among the defenders: three bands of them within reach
			break
	run(s, 8 * 30)
	T.ok(s.ability_wait(0, 0) > 0.0, "an ability was used: wait %.1f" % s.ability_wait(0, 0))


## Audit BUG-25: a short-range class stays outside the wall: its post is never nearer the keep than the gate.
func test_short_reach_ranged_stays_outside_the_wall() -> void:
	var s := siege({ spearman = 10, archer = 10 }, { spearman = 10 }, 1, Vector2(-75, 0), 1.0e9)
	var out := s.gate_outside(0.0)
	T.ok(out.distance_to(s.keep.pos) >= s.gate_inside(0.0).distance_to(s.keep.pos), "a zero-reach post is no deeper than the gate")


## A computer-played siege with `st.fronts` of a town of `size`: side 0 attacks at `level`, side 1 holds it behind a wall.
func fronts_siege(size: String, level: String) -> BattleSim:
	var st := BattleSetup.new()
	st.seed = 5
	st.sides = [
		{ faction = "humans", controller = "ai", hero = "", units = { spearman = 480, archer = 60 }, ai_level = CampaignData.AI_LEVELS[level] },
		{ faction = "dead", controller = "ai", hero = "", units = { spearman = 120, archer = 80 } },
	]
	st.arena = BattleSetup.arena_for(st.total_units())
	st.add_city(CityLayouts.BY_SIZE[size], 1, 1, 3000.0)
	st.fronts = true
	return BattleSim.new(st)


## Per side of the town: the men of side `side` on the ground outside the walls (inside them too with `inside`).
func per_side(s: BattleSim, side: int, cls: String, inside := false) -> PackedInt32Array:
	var out := PackedInt32Array([0, 0, 0, 0])
	for u in living(s, side, cls):
		if not u.on_wall and (inside or not s.inner.has_point(u.pos)):
			out[CityLayouts.side_at(s.inner, u.pos)] += 1
	return out


## Owner note 12 (12c): the computer attacks one side for each AI_FRONT_MEN infantry, at most its level's siege_fronts,
## the main front the strongest; each front goes for its own gate.
func test_the_computer_attacks_several_sides() -> void:
	for c: Array in [["easy", 1], ["normal", 2], ["hard", 3]]:
		var s := fronts_siege("city", c[0])
		var men := per_side(s, 0, "inf")
		var fronts := Array(men).filter(func(n: int) -> bool: return n > 0)
		T.eq(fronts.size(), c[1], "%s: fronts %s" % [c[0], men])
		var main := CityLayouts.side_at(s.inner, s.gates[0].pos)
		T.eq(men[main], Array(men).max(), "%s: the main front is the strongest %s" % [c[0], men])
	var s := fronts_siege("city", "hard")
	for g in s.gates:
		g.hp = 1.0e9
		g.max_hp = 1.0e9
	run(s, 1800) # 60 s: the march round and to the gates
	for k in s.gates.size():
		var at := 0
		for u in living(s, 0, "inf"):
			at += 1 if u.pos.distance_to(s.gate_outside(0.0, k)) < 8.0 else 0
		T.ok(at >= 10, "gate %d is attacked (%d men before it)" % [k, at])


## The garrison shares its ground regiments among the gates that are attacked, and shooters leave a quiet wall for an attacked one.
func test_the_computer_defends_several_sides() -> void:
	for level: String in ["normal", "easy"]:
		var s := fronts_siege("town", level)
		for g in s.gates:
			g.hp = 1.0e9
			g.max_hp = 1.0e9
		run(s, 1800)
		if level == "normal": # both gates attacked: both held
			var inside := per_side(s, 1, "inf", true)
			for g in s.gates:
				var side := CityLayouts.side_at(s.inner, g.pos)
				T.ok(inside[side] >= 30, "the gate on side %d is held %s" % [side, inside])
		else: # one side attacked: the shooters of the quiet gate's wall go there
			T.ok(not s.sides[1].plan.get("moved", { }).is_empty(), "shooters left the quiet wall")
