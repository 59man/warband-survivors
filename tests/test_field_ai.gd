extends RefCounted
## The computer's field plan (phase 3 Task 7, SideAI._field): it forms a line, shoots first and holds good ground.
## Two computer sides on an open 320 x 200 arena, no waves (so morale is on and the plan runs).

const A_AT := Vector2(40, 100)
const B_AT := Vector2(280, 100)


func side(faction: String, units: Dictionary, at: Vector2) -> Dictionary:
	return { faction = faction, controller = "ai", hero = "", units = units, at = at }


## Side 0 at the west, side 1 at the east, 240 m apart; `terrain` is the setup's; `holder` the side that waits (-1 none).
func duel(
	a: Dictionary,
	b: Dictionary,
	terrain: Array[Dictionary] = [],
	holder := -1,
	a_at := A_AT,
	b_at := B_AT,
) -> BattleSim:
	var st := BattleSetup.new()
	st.seed = 4
	st.arena = Rect2(0, 0, 320, 200)
	st.sides = [side("humans", a, a_at), side("humans", b, b_at)]
	st.terrain = terrain
	st.holder = holder
	return BattleSim.new(st)


func run_to(s: BattleSim, t: float) -> void:
	while s.time < t and not s.over():
		s.step()


func living(s: BattleSim, who: int, cls: String) -> Array[SimUnit]:
	var out: Array[SimUnit] = []
	for u in s.units:
		if u.side == who and not u.dead and not u.structure and u.cls == cls:
			out.append(u)
	return out


func mean_pos(list: Array[SimUnit]) -> Vector2:
	var sum := Vector2.ZERO
	for u in list:
		sum += u.pos
	return sum / maxf(list.size(), 1)


func hill(at: Vector2, r := 12.0) -> Array[Dictionary]:
	return [{ kind = "hill", pos = at, r = r }]


func test_power_counts_fighting_units_only() -> void:
	var s := duel({ spearman = 20 }, { spearman = 10, archer = 4 })
	var d: Dictionary = GameData.UNITS.spearman
	var one: float = GameData.dmg_of(d) / d.attack_time * GameData.AI_CLASS_DPS.inf
	var hp := GameData.hp_of(d)
	T.near(
		SideAI.power(s, 0),
		20.0 * one * 20.0 * hp,
		1.0,
		"Lanchester: summed dps x summed hit points",
	)
	T.near(SideAI.odds(s, 0), SideAI.power(s, 0) / SideAI.power(s, 1), 0.0001, "odds is the ratio")
	var before := SideAI.power(s, 0)
	for i in 10:
		s.units[i].routed = true
	T.ok(SideAI.power(s, 0) < before, "routed units do not count")
	for i in 10:
		s.units[i].routed = false
		s.units[i].dead = true
	T.near(SideAI.power(s, 0), 10.0 * one * 10.0 * hp, 1.0, "dead units do not count")
	var gone := duel({ spearman = 1 }, { })
	T.eq(SideAI.power(gone, 1), 0.0, "no units, no power")
	T.ok(SideAI.odds(gone, 0) > 1000.0, "against nobody the odds are huge")
	T.eq(SideAI.odds(gone, 1), 0.0, "nobody against somebody: none")


func test_power_leaves_out_structures() -> void:
	var st := Presets.make("siege", 1, 0.1)
	var s := BattleSim.new(st)
	var sum := 0.0
	for u in s.units:
		if u.side == s.defender and not u.structure and not u.dead:
			sum += 1.0
	T.ok(s.gate != null and sum > 0.0, "a siege with a gate")
	var with_gate := SideAI.power(s, s.defender)
	s.gate.dead = true
	T.eq(SideAI.power(s, s.defender), with_gate, "the gate adds nothing")


func test_infantry_line_in_front_archers_behind_riders_off_to_the_wing() -> void:
	var army := { spearman = 40, archer = 20, rider = 10 }
	var s := duel(army, army.duplicate(), [], 0) # side 0 holds (an equal non-holder would advance)
	run_to(s, 8.0)
	var inf := living(s, 0, "inf")
	var arch := living(s, 0, "rng")
	var cav := living(s, 0, "cav")
	var c := mean_pos(inf)
	T.ok(
		c.x > mean_pos(arch).x + 8.0,
		"the infantry stand in front of the archers (%.1f, %.1f)" % [c.x, mean_pos(arch).x],
	)
	var lo := INF
	var hi := -INF
	var left := INF
	var right := -INF
	var lat := 0.0
	for u in inf:
		lo = minf(lo, u.pos.y)
		hi = maxf(hi, u.pos.y)
		left = minf(left, u.pos.x)
		right = maxf(right, u.pos.x)
		lat = maxf(lat, absf(u.pos.y - 100.0))
	T.ok(
		hi - lo > 1.5 * (right - left),
		"a line: wider than deep (%.1f by %.1f)" % [hi - lo, right - left],
	)
	var wing := 0.0
	for u in cav:
		wing += absf(u.pos.y - 100.0)
	T.ok(
		wing / cav.size() > lat,
		"the riders stand outside the line's ends (%.1f > %.1f)" % [wing / cav.size(), lat],
	)
	T.ok(
		mean_pos(cav).x > c.x,
		"and on their way to the foe's wing, past its front (Task 8: tests/test_flank_ai.gd)",
	)
	T.eq(s.sides[0].plan.stance, "hold", "the holder of an equal pair holds")
	T.eq(s.order_of(0, "inf"), BattleSim.Order.HOLD, "the infantry hold")


func test_the_hero_is_not_steered() -> void:
	var st := BattleSetup.new()
	st.seed = 4
	st.arena = Rect2(0, 0, 320, 200)
	st.sides = [
		{
			faction = "humans",
			controller = "ai",
			hero = "hero",
			units = { spearman = 20 },
			at = A_AT,
		},
		side("humans", { spearman = 20 }, B_AT),
	]
	var s := BattleSim.new(st)
	run_to(s, 3.0)
	T.eq(s.units[0].band, -1, "the hero is in no band")


func test_three_times_the_power_charges_after_the_form_time() -> void:
	var s := duel({ spearman = 60, archer = 10, rider = 10 }, { spearman = 20 })
	T.ok(SideAI.odds(s, 0) >= GameData.AI_CHARGE_ODDS * 3.0, "a lot stronger")
	run_to(s, GameData.AI_FORM_TIME - 1.0)
	T.ok(s.order_of(0, "inf") != BattleSim.Order.CHARGE, "still forming before the form time")
	T.ok(s.sides[0].plan.stance != "charge", "stance before")
	run_to(s, GameData.AI_FORM_TIME + 2.0)
	T.eq(s.sides[0].plan.stance, "charge", "stance after")
	for g: String in ["inf", "rng", "cav"]: # the classes in these armies
		T.eq(s.order_of(0, g), BattleSim.Order.CHARGE, g + " charges")


func test_half_the_power_does_not_charge_for_twenty_seconds() -> void:
	var s := duel({ spearman = 28 }, { spearman = 40 })
	T.ok(SideAI.odds(s, 0) < 0.6, "the weak side")
	for t in [7.0, 13.0, 20.0]:
		run_to(s, t)
		T.eq(s.order_of(0, "inf"), BattleSim.Order.HOLD, "holds at %d s" % t)
		T.eq(s.sides[0].plan.stance, "hold", "stance at %d s" % t)


func test_a_weak_holder_stands_on_a_hill_and_the_attacker_never_does() -> void:
	var hills: Array[Dictionary] = [
		{ kind = "hill", pos = Vector2(230, 100), r = 12.0 }, # 50 m from the holder
		{ kind = "hill", pos = Vector2(90, 100), r = 12.0 }, # 50 m from the stronger side, which does not hold
	]
	var s := duel({ spearman = 40 }, { spearman = 36 }, hills, 1)
	T.ok(
		SideAI.odds(s, 1) < GameData.AI_HILL_ODDS and SideAI.odds(s, 0) < GameData.AI_CHARGE_ODDS,
		"weaker holder, no charge",
	)
	run_to(s, 25.0)
	var on := mean_pos(living(s, 1, "inf"))
	T.ok(
		on.distance_to(Vector2(230, 100)) <= 12.0,
		"the holder's infantry stand on the hill at 25 s (at %s)" % str(on),
	)
	var off := mean_pos(living(s, 0, "inf"))
	T.ok(
		off.distance_to(Vector2(90, 100)) > 12.0,
		"the stronger side does not take its hill (at %s)" % str(off),
	)
	T.ok(s.sides[1].plan.hill, "the holder chose its hill")
	T.ok(not s.sides[0].plan.hill, "the attacker chose none")


func test_a_weak_side_that_is_not_the_holder_also_wants_a_hill() -> void:
	var s := duel({ spearman = 36 }, { spearman = 40 }, hill(Vector2(90, 100)))
	run_to(s, 25.0)
	T.ok(mean_pos(living(s, 0, "inf")).distance_to(Vector2(90, 100)) <= 12.0, "weak: on the hill")


func test_a_far_hill_or_a_forest_is_not_good_ground() -> void:
	var far: Array[Dictionary] = [
		{ kind = "hill", pos = Vector2(280 - GameData.AI_HILL_REACH - 20.0, 100), r = 12.0 }
	]
	var s := duel({ spearman = 40 }, { spearman = 36 }, far, 1)
	run_to(s, 15.0)
	T.ok(mean_pos(living(s, 1, "inf")).distance_to(B_AT) < 14.0, "no hill in reach: holds in place")
	var trees: Array[Dictionary] = [{ kind = "forest", pos = Vector2(230, 100), r = 12.0 }]
	var f := duel({ spearman = 40 }, { spearman = 36 }, trees, 1)
	run_to(f, 15.0)
	T.ok(
		mean_pos(living(f, 1, "inf")).distance_to(B_AT) < 14.0,
		"a forest is not good ground: holds in place",
	)
	var behind: Array[Dictionary] = [{ kind = "hill", pos = Vector2(60, 100), r = 12.0 }] # nearer to the foe than to the holder
	var g := duel({ spearman = 40 }, { spearman = 36 }, behind, 1, A_AT, Vector2(100, 100))
	run_to(g, 10.0)
	T.ok(
		mean_pos(living(g, 1, "inf")).distance_to(Vector2(60, 100)) > 12.0,
		"a hill nearer the foe is not taken",
	)


func test_a_weak_side_that_is_not_outshot_forms_a_shield_wall_against_archers() -> void:
	var s := duel({ spearman = 20, archer = 20 }, { spearman = 40, archer = 20 })
	T.ok(SideAI.odds(s, 0) < 1.0, "weak")
	run_to(s, 5.0)
	T.eq(s.sides[0].plan.stance, "hold", "not outshot: it holds")
	T.eq(s.shape_of(0, "inf"), "wall", "weak against ranged: shield wall")
	var t := duel({ spearman = 36 }, { spearman = 40 })
	run_to(t, 5.0)
	T.eq(t.shape_of(0, "inf"), "line", "weak against infantry only: a line")


func test_a_weak_side_outshot_advances_and_engages() -> void:
	var s := duel(
		{ spearman = 60 },
		{ spearman = 20, archer = 28 }, # 28, not 20, since the owner's slower bows (2026-11-21): odds 0.83 / 1.21
		[],
		-1,
		Vector2(100, 100),
		Vector2(220, 100),
	)
	T.ok(SideAI.odds(s, 0) < GameData.AI_HILL_ODDS, "weak")
	T.ok(SideAI.odds(s, 1) < GameData.AI_CHARGE_ODDS, "the foe is not decisive")
	run_to(s, 4.0)
	T.eq(s.sides[0].plan.stance, "advance", "no archers against archers: it advances at 4 s")
	T.ok(mean_pos(living(s, 0, "inf")).x > 100.0 + 15.0, "and moved towards the foe")
	var engaged := false
	while s.time < 20.0 and not s.over():
		s.step()
		engaged = engaged or s.sides[0].plan.stance == "engage"
	T.ok(engaged, "it engaged within 20 s")
	T.eq(s.shape_of(0, "inf") != "wall", true, "never in a shield wall while advancing")


func test_the_advancing_side_charges_in_range_while_its_ranged_hold_back() -> void:
	# side 0's hunters (19) are outranged by side 1's archers (23); it is strong enough (not weak) but under the charge odds
	var s := duel(
		{ spearman = 40, hunter = 20 },
		{ spearman = 30, archer = 14 },
		[],
		-1,
		Vector2(100, 100),
		Vector2(220, 100),
	)
	var odds := SideAI.odds(s, 0)
	T.ok(
		odds >= GameData.AI_HILL_ODDS and odds < GameData.AI_CHARGE_ODDS,
		"strong, not decisive (%.2f)" % odds,
	)
	var charged_at := -1.0
	var hunters_charged := false
	var closest := INF
	var shot := false
	var engaged := false
	while s.time < 28.0 and not s.over() and s.sides[0].plan.get("stance", "") != "charge":
		s.step()
		var inf := living(s, 0, "inf")
		if charged_at < 0.0 and s.order_of(0, "inf") == BattleSim.Order.CHARGE:
			charged_at = s.time
			closest = s.nearest_enemy(0, mean_pos(inf)).pos.distance_to(mean_pos(inf))
		engaged = engaged or s.sides[0].plan.stance == "engage"
		if s.sides[0].plan.stance != "charge": # the foe breaking later sends everybody in
			hunters_charged = hunters_charged or s.order_of(0, "rng") == BattleSim.Order.CHARGE
		for e in s.events:
			shot = shot or (e.kind == "hit" and e.ranged and s.units[e.attacker].side == 0)
	T.ok(engaged, "the plan went from advance to engage")
	T.ok(charged_at > 0.0, "the infantry charged")
	T.ok(
		closest <= GameData.AI_CHARGE_RANGE + 12.0,
		"within the run-up range when it did (%.1f m)" % closest,
	)
	T.ok(closest > 8.0, "not from afar and not in contact (%.1f m)" % closest)
	T.ok(not hunters_charged, "the hunters held while the line engaged")
	T.ok(shot, "and shot")


func test_a_holding_side_shoots_the_charge_before_it_lands() -> void:
	var s := duel({ spearman = 100 }, { spearman = 20, archer = 20 })
	T.ok(SideAI.odds(s, 0) >= GameData.AI_CHARGE_ODDS, "side 0 is decisive")
	var first_arrow := -1.0
	var first_melee := -1.0
	while s.time < 40.0 and first_melee < 0.0 and not s.over():
		s.step()
		for e in s.events:
			if e.kind != "hit":
				continue
			if e.ranged and s.units[e.attacker].side == 1 and first_arrow < 0.0:
				first_arrow = s.time
			elif not e.ranged and first_melee < 0.0:
				first_melee = s.time
	T.ok(first_melee > 0.0, "the charge landed (%.2f)" % first_melee)
	T.ok(
		first_arrow > 0.0 and first_arrow < first_melee,
		"the archers shot first (%.2f < %.2f)" % [first_arrow, first_melee],
	)


func first_melee(s: BattleSim, until: float) -> float:
	while s.time < until and not s.over():
		s.step()
		for e in s.events:
			if e.kind == "hit" and not e.ranged:
				return s.time
	return -1.0


func test_two_equal_attackers_meet_long_before_the_stall_rule() -> void:
	var s := duel({ spearman = 30 }, { spearman = 30 })
	var t := first_melee(s, GameData.AI_STALL)
	T.ok(t > 0.0 and t < GameData.AI_STALL - 5.0, "first melee hit at %.1f s" % t)
	T.eq(
		s.sides[0].plan.stance != "hold" and s.sides[1].plan.stance != "hold",
		true,
		"neither waited",
	)


func test_the_holder_of_an_equal_pair_holds_while_the_attacker_advances() -> void:
	var s := duel({ spearman = 30 }, { spearman = 30 }, [], 1)
	run_to(s, 8.0)
	T.eq(s.sides[1].plan.stance, "hold", "the holder holds")
	T.eq(s.order_of(1, "inf"), BattleSim.Order.HOLD, "its infantry hold")
	T.eq(s.sides[0].plan.stance, "advance", "the attacker advances")
	T.ok(mean_pos(living(s, 0, "inf")).x > A_AT.x + 30.0, "and has come on")
	var bands := {}
	for u in living(s, 1, "inf"):
		bands[u.id] = u.band
	run_to(s, 20.0)
	T.eq(s.sides[1].plan.stance, "hold", "still holding at 20 s")
	var moved := 0
	for u in living(s, 1, "inf"):
		if bands.get(u.id, u.band) != u.band:
			moved += 1
	T.eq(moved, 0, "a held line is not re-banded every second")


func test_two_sides_that_both_wait_close_by_the_stall_rule() -> void:
	# a holder of odds 1.23 holds and its weak foe (no hill, not outshot) holds too
	var s := duel({ spearman = 40 }, { spearman = 36 }, [], 0)
	run_to(s, GameData.AI_STALL - 5.0)
	T.eq(s.sides[0].plan.stance, "hold", "waiting")
	T.eq(s.sides[1].plan.stance, "hold", "waiting too")
	run_to(s, GameData.AI_STALL + 2.0)
	T.eq(s.sides[0].plan.stance, "charge", "closes after the stall")
	T.eq(s.sides[1].plan.stance, "charge", "both close")
	run_to(s, 1500.0) # 349 s at the battle pace
	T.ok(s.over(), "the battle ends")
	T.ok(s.time < 900.0, "long before the cap (%.0f s)" % s.time)


func test_a_broken_foe_makes_every_group_charge() -> void:
	var s := duel({ spearman = 28, archer = 6, rider = 6 }, { spearman = 40 })
	run_to(s, 2.0)
	T.ok(s.order_of(0, "inf") == BattleSim.Order.HOLD, "holding first")
	var n := 0
	for u in s.units:
		if u.side == 1 and n < 20:
			u.routed = true
			n += 1
	T.ok(s.routed_share(1) >= GameData.AI_BROKEN, "the foe is broken")
	SideAI.think(s, 0)
	for g: String in ["inf", "rng", "cav"]: # the classes in these armies
		T.eq(s.order_of(0, g), BattleSim.Order.CHARGE, g + " charges at a broken foe")


func test_a_wave_battle_still_charges_at_once() -> void:
	var s := BattleSim.new(Presets.make("skirmish", 1))
	for i in 300:
		s.step()
	T.eq(s.order_of(1, "inf"), BattleSim.Order.CHARGE, "the wave charges")
	T.eq(s.sides[1].plan.size(), 0, "no plan")


func test_odd_armies_do_not_error() -> void:
	var cases := [
		[{ archer = 12 }, { archer = 12 }],
		[{ rider = 10 }, { rider = 10 }],
		[{ spearman = 1 }, { spearman = 1 }],
		[{ spearman = 5, rider = 4 }, { archer = 6 }],
		[{ archer = 8, rider = 4 }, { spearman = 20 }],
		[{ spearman = 10 }, { }],
	]
	for c: Array in cases:
		var s := duel(c[0], c[1])
		for i in 30 * 1500: # at the battle pace the longest (12 archers a side, out of arrows by 100 s, then weak blows) ends at 1139 s
			if s.over():
				break
			s.step()
		T.ok(s.over(), "ends: %s against %s" % [str(c[0]), str(c[1])])
		T.ok(s.time < 1500.0, "and not at the cap (%.0f s): %s" % [s.time, str(c[0])])


func test_a_side_with_no_foe_in_sight_does_nothing_odd() -> void:
	var s := duel({ spearman = 10, archer = 4 }, { })
	SideAI.think(s, 0)
	s.step()
	SideAI.think(s, 1)
	T.eq(s.sides[0].plan.stance, "charge", "nobody to wait for")
	T.eq(s.sides[1].plan.size(), 0, "a side with nobody makes no plan")


func test_riders_alone_against_archers_charge() -> void: # review: riders with no infantry stood in "advance" and were shot
	var s := duel({ rider = 20 }, { spearman = 20, archer = 20 })
	run_to(s, GameData.AI_FORM_TIME + 2.0)
	T.eq(s.sides[0].plan.stance, "charge", "no infantry: the riders charge")
	T.eq(s.order_of(0, "cav"), BattleSim.Order.CHARGE, "riders charge")


func test_the_riders_charge_once_the_infantry_is_gone() -> void:
	var s := duel({ spearman = 20, rider = 10 }, { spearman = 20, archer = 20 })
	run_to(s, 3.0)
	T.ok(s.sides[0].plan.stance != "charge", "a line with infantry forms first")
	for u in living(s, 0, "inf"):
		u.dead = true
	SideAI.think(s, 0)
	T.eq(s.sides[0].plan.stance, "charge", "infantry gone: the riders charge")


func test_holder_is_carried_from_the_setup_and_the_campaign() -> void:
	T.eq(duel({ spearman = 1 }, { spearman = 1 }, [], 1).holder, 1, "the sim reads it")
	T.eq(duel({ spearman = 1 }, { spearman = 1 }).holder, -1, "none by default")
	T.eq(BattleSim.new(Presets.make("crossing", 1, 0.1)).holder, 0, "crossing: the humans hold")
	var c := Campaign.create(1)
	c.add_army(1, 4, { swarm = 100 })
	c.state.armies[0].points = CampaignData.ARMY_POINTS * 30.0
	c.move_to_node(0, 4)
	T.eq(c.battle_setup(1.0).holder, 1, "a field battle: the army that stood on the cell holds")


## Review fix L3: a healer's spell is no shooting power: a side of healers against archers is outshot and advances.
func test_a_healers_spell_is_no_shots_in_the_outshot_rule() -> void:
	var s := duel({ spearman = 30, lamp_sister = 30 }, { spearman = 60, archer = 2 })
	T.ok(SideAI.odds(s, 0) < GameData.AI_HILL_ODDS, "weak: %.2f" % SideAI.odds(s, 0))
	run_to(s, 4.0)
	T.eq(s.sides[0].plan.stance, "advance", "outshot by the archers: it advances")


## While his army holds or advances, the computer's hero keeps with its foot (SideAI._field, plan.hero_at): he used to walk alone at the
## nearest foe and was shot before the lines met.
func test_the_computers_hero_stays_with_his_waiting_army() -> void:
	var st := BattleSetup.new()
	st.seed = 1
	st.arena = Rect2(0, 0, 400, 240)
	for x: float in [140.0, 260.0]:
		st.sides.append({ faction = "crown", controller = "ai", hero = "captain_general", units = { pikeman = 40, musketeer = 40 }, at = Vector2(x, 120) })
	var s := BattleSim.new(st)
	while s.time < 40.0:
		s.step()
		for side in s.sides:
			if side.plan.get("stance", "") == "hold" and s.time > 10.0:
				T.ok(not side.hero.dead, "the hero lives while his army waits")
				T.ok(side.hero.pos.distance_to(side.plan.hero_at) < 20.0, "and stands with its foot")
	T.eq(s.sides[0].plan.stance, "hold", "the armies still wait")
