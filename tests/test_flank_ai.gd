extends RefCounted
## The computer's flank charge (phase 3 Task 8, SideAI._wing_point and the cavalry branch of _field): in hold and advance
## the riders stand at the wing point W beside the foe's line, charge once the infantry is engaged, and chase a broken foe.
## Same arena as tests/test_field_ai.gd: 320 x 200, side 0 at the west, side 1 at the east.

const A_AT := Vector2(40, 100)
const B_AT := Vector2(280, 100)


func duel(
	a: Dictionary,
	b: Dictionary,
	terrain: Array[Dictionary] = [],
	holder := 0,
	seed := 4,
	b_at := B_AT,
) -> BattleSim:
	var st := BattleSetup.new()
	st.seed = seed
	st.arena = Rect2(0, 0, 320, 200)
	st.sides = [
		{ faction = "humans", controller = "ai", hero = "", units = a, at = A_AT },
		{ faction = "humans", controller = "ai", hero = "", units = b, at = b_at },
	]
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


func forest(at: Vector2) -> Array[Dictionary]:
	return [{ kind = "forest", pos = at, r = 10.0 }]


## Side 0 holds with spearmen and riders, side 1 only spearmen: both wait (side 0 holds, side 1 is weak and not outshot).
func waiting() -> BattleSim:
	return duel({ spearman = 60, rider = 12 }, { spearman = 60 })


func test_the_riders_stand_at_the_wing_point_out_of_the_foes_reach() -> void:
	var s := waiting()
	T.ok(
		SideAI.odds(s, 0) >= GameData.AI_HILL_ODDS and SideAI.odds(s, 0) < GameData.AI_CHARGE_ODDS,
		"side 0 holds",
	)
	run_to(s, 20.0) # 240 m apart: the riders need about 17 s to get round; nobody closes before the stall rule at 30 s
	T.eq(s.sides[0].plan.stance, "hold", "side 0 holds at 20 s")
	T.eq(s.sides[1].plan.stance, "hold", "and so does the foe")
	var w := SideAI._wing_point(s, 0)
	T.ok(w != Vector2.INF, "a wing point")
	var cav := living(s, 0, "cav")
	T.eq(cav.size(), 12, "all twelve riders live")
	var c := mean_pos(cav)
	T.ok(c.distance_to(w) < 12.0, "the riders stand at W (%s, W %s)" % [str(c), str(w)])
	var foes := living(s, 1, "inf")
	var near := INF
	for u in cav:
		for f in foes:
			near = minf(near, u.pos.distance_to(f.pos))
	T.ok(near > 15.0, "none stands in the foe's line or reach (%.1f m)" % near)
	T.eq(s.order_of(0, "cav"), BattleSim.Order.HOLD, "holding")


func test_the_wing_point_does_not_make_a_new_band_every_second() -> void:
	var s := waiting()
	run_to(s, 20.0)
	var bands := { }
	for u in living(s, 0, "cav"):
		bands[u.id] = u.band
	run_to(s, 28.0)
	var moved := 0
	for u in living(s, 0, "cav"):
		if bands[u.id] != u.band:
			moved += 1
	T.eq(moved, 0, "a held wing is not re-banded")


## Side 1 holds (weak, not outshot); side 0 is the attacker (odds 1.35) and advances. Its riders wait at W until a fifth of
## the infantry is in contact, then charge. Returns [first charge, first engaged, first ten riders' hit side codes].
func flank_run(seed: int) -> Array:
	var s := duel({ spearman = 60, rider = 12 }, { spearman = 60 }, [], 1, seed)
	var charged_at := -1.0
	var engaged_at := -1.0
	var hits: Array[int] = []
	var early := false
	while s.time < GameData.AI_STALL + 15.0 and not s.over() and hits.size() < 10: # both hold until the stall time, then close (45 s when AI_STALL was 30)
		s.step()
		var inf := living(s, 0, "inf")
		var touching := 0
		for u in inf:
			if (
				u.target != null and not u.target.dead
				and u.pos.distance_to(u.target.pos) - u.radius - u.target.radius <= GameData.AI_ENGAGED_GAP
			):
				touching += 1
		if engaged_at < 0.0 and touching >= GameData.AI_FLANK_ENGAGED * inf.size():
			engaged_at = s.time
		if charged_at < 0.0 and s.order_of(0, "cav") == BattleSim.Order.CHARGE:
			charged_at = s.time
			early = engaged_at < 0.0 and s.sides[0].plan.stance != "charge"
		for e in s.events:
			if (
				e.kind == "hit" and not e.ranged and s.units[e.attacker].side == 0
				and s.units[e.attacker].cls == "cav"
			):
				hits.append(e.side)
	return [charged_at, early, hits]


func test_the_riders_charge_when_the_infantry_is_engaged_and_hit_the_flank() -> void:
	var behind := 0
	var all := 0
	for seed in [1, 2, 3]:
		var r := flank_run(seed)
		T.ok(r[0] > 0.0, "seed %d: the riders charged (at %.1f s)" % [seed, r[0]])
		T.ok(not r[1], "seed %d: not before the infantry was engaged" % seed)
		T.ok(r[2].size() >= 10, "seed %d: ten hits (%d)" % [seed, r[2].size()])
		for h: int in r[2]:
			behind += 1 if h >= Combat.FLANK else 0
			all += 1
	# which unit the riders strike first decides it (an end unit already turned to them is a front hit); a man fighting our
	# infantry keeps that foe and does not turn (BattleSim._think), so at the battle pace nearly all of them land behind
	T.ok(
		behind * 2 >= all,
		"at least half of their first ten hits are flank or rear (%d of %d)" % [behind, all],
	)


func test_a_blocked_wing_sends_the_riders_to_the_other() -> void:
	var probe := waiting()
	var w := SideAI._wing_point(probe, 0)
	T.ok(w != Vector2.INF, "free ground: a wing")
	var s := duel({ spearman = 60, rider = 12 }, { spearman = 60 }, forest(w))
	var w2 := SideAI._wing_point(s, 0)
	T.ok(w2 != Vector2.INF, "one wing left")
	T.ok(
		(w2.y - B_AT.y) * (w.y - B_AT.y) < 0.0,
		"on the other side of the foe's line (%s, was %s)" % [str(w2), str(w)],
	)
	run_to(s, 20.0)
	T.ok(mean_pos(living(s, 0, "cav")).distance_to(w2) < 12.0, "and the riders stand there")
	for dx in [0.0, -100.0]: # a river strip on the wing itself, and one between us and it
		var river := waiting()
		river.nav = NavGrid.new(river.arena)
		river.nav.set_blocked(Rect2(w.x + dx - 6.0, 0.0, 12.0, B_AT.y), true)
		var w3 := SideAI._wing_point(river, 0)
		T.ok(
			w3 != Vector2.INF and (w3.y - B_AT.y) * (w.y - B_AT.y) < 0.0,
			"blocked ground (a river, dx %d) counts too: %s" % [dx, str(w3)],
		)


func test_both_wings_blocked_the_riders_hold_behind_the_line() -> void:
	var probe := waiting()
	var w := SideAI._wing_point(probe, 0)
	var mirror := Vector2(w.x, 2.0 * B_AT.y - w.y)
	var both: Array[Dictionary] = [
		{ kind = "forest", pos = w, r = 10.0 },
		{ kind = "marsh", pos = mirror, r = 10.0 },
	]
	var s := duel({ spearman = 60, rider = 12 }, { spearman = 60 }, both)
	T.eq(SideAI._wing_point(s, 0), Vector2.INF, "no wing point")
	run_to(s, 10.0)
	T.eq(s.sides[0].plan.stance, "hold", "still holding")
	T.ok(
		mean_pos(living(s, 0, "cav")).x < mean_pos(living(s, 0, "inf")).x,
		"the riders hold behind the line",
	)
	T.eq(s.order_of(0, "cav"), BattleSim.Order.HOLD, "not charging")


func test_a_hill_is_not_a_wing_either() -> void:
	var probe := waiting()
	var w := SideAI._wing_point(probe, 0)
	var s := duel(
		{ spearman = 60, rider = 12 },
		{ spearman = 60 },
		[{ kind = "hill", pos = w, r = 10.0 }],
	)
	var w2 := SideAI._wing_point(s, 0)
	T.ok((w2.y - B_AT.y) * (w.y - B_AT.y) < 0.0, "a hill is not free ground")


func test_foe_cavalry_on_one_wing_sends_ours_to_the_other() -> void:
	var s := duel({ spearman = 60, rider = 12 }, { spearman = 60, rider = 8 })
	var foe_riders: Array[SimUnit] = []
	for u in s.units:
		if u.side == 1 and u.cls == "cav":
			foe_riders.append(u)
			s._teleport(u, B_AT + Vector2(30.0, 0.0)) # behind their line, near neither wing
	var lo := SideAI._wing_point(s, 0)
	T.ok(
		lo != Vector2.INF and lo.y < B_AT.y,
		"no foe riders near: a tie goes to the lower y (%s)" % str(lo),
	)
	for i in foe_riders.size():
		s._teleport(foe_riders[i], lo + Vector2(-3.0 * (i % 4), 3.0 * (i / 4)))
	var hi := SideAI._wing_point(s, 0)
	T.ok(
		hi != Vector2.INF and hi.y > B_AT.y,
		"foe riders on the low wing: ours go to the high one (%s)" % str(hi),
	)


func test_a_broken_foe_is_chased_and_hit_from_behind() -> void:
	var s := duel({ spearman = 30, rider = 10 }, { spearman = 40 })
	var n := 0
	for u in s.units: # half the foe has broken and runs just ahead of the riders, far from the rest (as it would after a flank charge)
		if u.side == 1 and n < 20:
			u.routed = true # phase E Task 5: a band that is not ROUTING never rallies its runners
			s._teleport(u, Vector2(62.0 + 2.0 * (n % 5), 90.0 + 2.0 * (n / 5)))
			n += 1
	run_to(s, 1.0)
	T.eq(s.sides[0].plan.stance, "charge", "a broken foe: everybody charges")
	var rear := 0
	var all := 0
	for i in 30 * 14:
		if s.over():
			break
		s.step()
		for e in s.events:
			if (
				e.kind == "hit" and not e.ranged and s.units[e.attacker].cls == "cav"
				and s.units[e.attacker].side == 0
			):
				if s.units[e.target].routed:
					all += 1
					rear += 1 if e.side == Combat.REAR else 0
	T.ok(all >= 5, "the riders hit routed units (%d)" % all)
	# phase E Task 3: 0.8 -> 0.5. The riders charge in ranks at the foe's regiment, which still stands (half of it routed), and
	# strike the runners they pass from their slots, some in the flank (seed 4: 6 of 9 from behind); a Charge re-chooses only
	# when its target band routs as a whole. Chasing runners while others stand is the computer's call (Task 7, `attack`).
	T.ok(rear >= 0.5 * all, "and hit them in the rear (%d of %d)" % [rear, all])


func test_no_cavalry_no_error() -> void:
	var s := duel({ spearman = 30, archer = 6 }, { spearman = 30, rider = 6 })
	for i in 30 * 25:
		s.step()
	T.ok(s.time > 20.0, "ran")
	var t := duel({ spearman = 30 }, { spearman = 30, rider = 6 })
	for i in 30 * 25:
		t.step()
	T.ok(t.time > 20.0, "ran")


## The owner's exit test as a number: a smaller army (100 against 104 men, but with more power: odds 1.6) with the flank charge
## routs the larger one. The numbers are the ones that hold on seeds 1 to 3 (routed at 19, 18 and 32 s with 18, 18 and 33 of its
## own lost); 100 against 160 does not (the notes have the grid). Phase C Task 2 (bows reach 1.5 x, weak melee inside 4 m) made
## the archers worth less in the scrum: against 110 it took 30 s and 51 lost on seed 1, so the foe was 104 (41 to 43 lost on seeds 1 to 5). Phase 4 Task 3 (bows 50 to 90 m, half the fire rate) cost the archers
## again (seed 2: 53 lost of 100 against 104), so the foe is 96 (rout at 32 to 40 s, 27 to 33 lost on seeds 1 to 5). The same armies lose with the Task 7 plan.
## Owner 2026-11-21 (battle pace): in a 3 to 5 minute battle the larger army has time to wrap round the smaller, so one
## flank charge no longer routs it (it did when battles took 15 s); a fresh charge still does real damage. The riders land
## charged hits, and a fresh charge's flank hit takes 0.19 of a spearman (0.24 before the pace: the plain hit inside it is
## tiny now, the charge's extra keeps its share).
func test_a_flank_charge_does_real_damage() -> void:
	for seed in [1, 2, 3]: # swordsmen: computer spears turn to face riders (phase E Task 7, SideAI._brace) and blunt the charge
		var s := duel({ spearman = 40, archer = 30, rider = 30 }, { swordsman = 96 }, [], 0, seed)
		var charged := 0
		while s.time < 120.0 and not s.over():
			s.step()
			for e in s.events:
				if e.kind == "hit" and e.charged and s.units[e.attacker].side == 0 and s.units[e.attacker].cls == "cav":
					charged += 1
		T.ok(charged >= 5, "seed %d: the riders land charged hits (%d)" % [seed, charged])
	var probe := duel({ rider = 1 }, { spearman = 1 })
	var r: SimUnit = probe.group_ids(0, "cav").map(func(id: int) -> SimUnit: return probe.units[id])[0]
	var sp: SimUnit = probe.group_ids(1, "inf").map(func(id: int) -> SimUnit: return probe.units[id])[0]
	r.run = GameData.CHARGE_RUN
	r.rest = 0.0
	sp.facing = sp.pos.direction_to(r.pos).rotated(PI / 2.0) # hit in the flank, not braced
	T.ok(Combat.damage(r, sp) / sp.max_hp >= 0.15, "a fresh flank charge takes a big share of a spearman (%.2f)" % [Combat.damage(r, sp) / sp.max_hp])


## A large foe that charges early reaches the riders at W first: they must charge as it comes, not stand to be ridden down.
## (the riders are in contact with it before the line is: they charge before they have taken five hits)
func test_riders_at_the_wing_charge_a_foe_that_reaches_them() -> void:
	for seed in [1, 2, 3]:
		var s := duel(
			{ spearman = 50, rider = 50 },
			{ spearman = 140 },
			[],
			0,
			seed,
			Vector2(200, 100),
		)
		var taken := 0
		var at := -1.0
		while s.time < 40.0 and not s.over() and at < 0.0:
			s.step()
			for e in s.events:
				if (
					e.kind == "hit" and s.units[e.target].side == 0
					and s.units[e.target].cls == "cav"
				):
					taken += 1
			if s.sides[0].plan.get("flank", false) or s.sides[0].plan.get("stance", "") == "charge":
				at = s.time
		T.ok(at > 0.0, "seed %d: the riders charged (at %.1f s)" % [seed, at])
		T.ok(taken <= 5, "seed %d: before they were ridden down (%d hits taken)" % [seed, taken])
