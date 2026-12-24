extends RefCounted
## Phase 6 Ruling 6: a besieger's Charge while the gate and ladders stand splits its infantry into a column per ladder
## (BattleSim._ladder_columns, the same function the computer's siege plan uses) and the rest batters the gate. A column
## waits in a file straight out from the ladder's foot, steps up as the ladder frees and never presses against the wall.


## A siege of the TOWN held by side 1, attacked by side 0 with two ladders; both sides played by a person (no computer
## orders), the gate cannot be battered down.
func siege(attackers: Dictionary, defenders: Dictionary) -> BattleSim:
	var st := BattleSetup.new()
	st.seed = 5
	st.sides = [
		{ faction = "humans", controller = "human", hero = "", units = attackers },
		{ faction = "dead", controller = "human", hero = "", units = defenders },
	]
	st.add_city(CityLayouts.TOWN, 1, 1, 3000.0)
	st.ladders = 2
	var s := BattleSim.new(st)
	s.gate.hp = 1.0e9
	s.gate.max_hp = 1.0e9
	for u in s.units:
		if u.side == 1 and u.cls == "cav":
			u.hp = 1.0e9 # a defender nobody kills, so the battle never ends
	return s


func charge(s: BattleSim) -> void:
	s.order_units(0, s.group_ids(0, "inf"), BattleSim.Order.CHARGE)


## Ladder of the column `u` waits in (-1: none).
func column(s: BattleSim, u: SimUnit) -> int:
	if u.dead or u.band == -1:
		return -1
	return u.column # phase E Task 2: a column is per man, the man stays in his regiment


func columns(s: BattleSim) -> Array:
	var out := [[], []]
	for u in s.units:
		var k := column(s, u)
		if k >= 0:
			out[k].append(u)
	return out


## Metres `p` stands out from the wall's outer face.
func off_wall(s: BattleSim, p: Vector2) -> float:
	return (p - s.ladder_spots[0]).dot(s.out_at(s.ladder_spots[0]))


func test_charge_splits_into_columns_and_the_rest_goes_to_the_gate() -> void:
	var s := siege({ spearman = 40 }, { rider = 1 })
	charge(s)
	var c := columns(s)
	T.eq(c[0].size() + c[1].size(), SideAI.column_men(2, 40), "column men of 40")
	for k in 2:
		T.ok(c[k].size() <= GameData.AI_LADDER_COLUMN, "column %d at most AI_LADDER_COLUMN: %d" % [k, c[k].size()])
	T.ok(absi(c[0].size() - c[1].size()) <= 1, "evenly: %d %d" % [c[0].size(), c[1].size()])
	var rest: Array[SimUnit] = []
	for u in s.units:
		if u.side == 0 and u.cls == "inf" and column(s, u) < 0:
			rest.append(u)
			T.eq(s.sides[0].bands[u.band].order, BattleSim.Order.CHARGE, "the rest charges")
	T.eq(rest.size(), 40 - c[0].size() - c[1].size(), "the rest")
	charge(s) # a second Charge keeps the columns
	var again := columns(s)
	T.eq(again[0].size() + again[1].size(), c[0].size() + c[1].size(), "a repeated Charge keeps the columns")
	for i in 12 * 30:
		s.step()
	var at_gate := 0
	var climbed := 0
	for u in rest:
		at_gate += 1 if u.target == s.gate else 0
		climbed += 1 if u.climb > 0.0 or u.on_wall else 0
	T.eq(at_gate, rest.size(), "every one of the rest batters the gate")
	T.eq(climbed, 0, "none of the rest climbs while the columns wait")


## Two Charges of different men (a person charges one group, then another): one column a ladder, never two files on
## one foot, still at most AI_LADDER_COLUMN a ladder.
func test_two_charges_share_one_column_a_ladder() -> void:
	var s := siege({ spearman = 40 }, { rider = 1 })
	var inf := s.group_ids(0, "inf")
	s.order_units(0, inf.slice(0, 20), BattleSim.Order.CHARGE)
	s.order_units(0, inf.slice(20), BattleSim.Order.CHARGE)
	var c := columns(s)
	for k in 2:
		var bands := { }
		for u: SimUnit in c[k]:
			bands[u.band] = true
		T.eq(bands.size(), 1, "ladder %d: bands in its column" % k)
		T.ok(c[k].size() <= GameData.AI_LADDER_COLUMN, "ladder %d at most AI_LADDER_COLUMN: %d" % [k, c[k].size()])
	T.eq(c[0].size() + c[1].size(), SideAI.column_men(2, 40), "column men of all 40")


func test_columns_wait_in_a_file_and_step_up() -> void:
	var s := siege({ spearman = 40 }, { rider = 1 })
	charge(s)
	var men := columns(s)
	var settled_most := 0
	var too_close := 0
	var bad_gap := 0
	var up := [0, 0] # climbers per ladder
	var seen := { }
	var last := { } # id to its place a step ago
	for i in 50 * 30:
		s.step()
		var c := columns(s)
		for k in 2:
			var still: Array[SimUnit] = [] # standing at their place in the file (not stepping up this moment)
			for u: SimUnit in c[k]:
				if off_wall(s, u.pos) < 1.0:
					too_close += 1
				if u.pos.distance_to(u.slot) <= GameData.SLOT_TOLERANCE and u.pos.distance_to(last.get(u.id, Vector2.INF)) < 0.01:
					still.append(u)
				last[u.id] = u.pos
			still.sort_custom(func(a: SimUnit, b: SimUnit) -> bool: return off_wall(s, a.pos) < off_wall(s, b.pos))
			for j in range(1, still.size()):
				# phase E Task 2: each man stops within SLOT_TOLERANCE of his slot, so two neighbours can stand GAP - 2 x that
				# apart (a man 0.298 m short of his slot was seen after the regiments changed the march)
				if still[j].pos.distance_to(still[j - 1].pos) < GameData.LADDER_QUEUE_GAP - 2.0 * GameData.SLOT_TOLERANCE:
					bad_gap += 1
			settled_most = maxi(settled_most, still.size())
		for k in 2:
			for u: SimUnit in men[k]:
				if not seen.has(u.id) and (u.climb > 0.0 or u.on_wall):
					seen[u.id] = true
					up[k] += 1
	T.ok(settled_most >= 4, "a file of at least 4 stood waiting: %d" % settled_most)
	T.eq(too_close, 0, "column sightings within 1 m of the wall face")
	T.eq(bad_gap, 0, "neighbours in a file closer than LADDER_QUEUE_GAP - 2 x SLOT_TOLERANCE")
	for k in 2:
		T.ok(up[k] >= 5, "ladder %d: the file stepped up, %d climbed" % [k, up[k]])


## Runs `s` until each column has at least 4 men waiting at their places in the file (or 40 s).
func until_waiting(s: BattleSim) -> void:
	while s.time < 40.0:
		s.step()
		var c := columns(s)
		var ready := true
		for k in 2:
			var n := 0
			for u: SimUnit in c[k]:
				n += 1 if u.pos.distance_to(u.slot) < 0.3 else 0
			ready = ready and n >= 4
		if ready:
			return


## Review Focus 3: the gate falls while the columns wait: the men who have not started climbing go through the gate.
func test_gate_falls_columns_go_through_it() -> void:
	var s := siege({ spearman = 40 }, { rider = 1 })
	charge(s)
	until_waiting(s)
	var waiting: Array[SimUnit] = []
	var c := columns(s)
	for k in 2:
		for u: SimUnit in c[k]:
			waiting.append(u)
	T.ok(waiting.size() >= 8, "men waiting at the ladders: %d" % waiting.size())
	s._die(s.gate)
	var climbed := 0
	for i in 40 * 30:
		s.step()
		for u in waiting:
			climbed += 1 if u.climb > 0.0 or u.on_wall else 0
	var c2 := columns(s)
	T.eq(c2[0].size() + c2[1].size(), 0, "no column left once the gate is down")
	T.eq(climbed, 0, "sightings of a waiting man on a ladder after the gate fell")
	var inside := 0
	var alive := 0
	for u in waiting:
		if not u.dead:
			alive += 1
			inside += 1 if s.inner.has_point(u.pos) else 0
	T.ok(inside >= alive * 0.8 and alive > 0, "through the gate into the town: %d of %d" % [inside, alive])


## Review Focus 3: a column man who routs frees his place at the foot (the file closes up) and does not climb.
func test_a_column_man_who_routs_frees_his_place() -> void:
	var s := siege({ spearman = 40 }, { rider = 1 })
	charge(s)
	until_waiting(s)
	var c := columns(s)
	var u: SimUnit = null
	for o: SimUnit in c[0]:
		if u == null or off_wall(s, o.pos) < off_wall(s, u.pos):
			u = o # the front man
	T.ok(u != null, "a man waits at ladder 0")
	if u == null:
		return
	s._rout(u)
	var climbed := false
	for i in 2 * BattleSim.THINK_EVERY:
		s.step()
	T.eq(u.ladder, -1, "his place is free")
	var waiting := 0
	for o: SimUnit in columns(s)[0]:
		waiting += 0 if o.routed else 1
	T.eq(s._ladder_want[0], waiting, "the places held are the men still waiting")
	while s.time < 60.0 and u.routed:
		s.step()
		climbed = climbed or u.climb > 0.0
	T.ok(not climbed, "a routed man never climbs")


## Review Focus 3: a foot under the wall's archers: the column is shot at, but no man waits there for ever (each
## climbs or dies), and none presses against the wall.
func test_columns_under_the_wall_archers_empty() -> void:
	var s := siege({ spearman = 40 }, { archer = 20, rider = 1 })
	charge(s)
	var men := columns(s)
	var hurt := 0
	var too_close := 0
	var left := 99
	while s.time < 120.0 and left > 0:
		s.step()
		var c := columns(s)
		left = c[0].size() + c[1].size()
		for k in 2:
			for u: SimUnit in c[k]:
				too_close += 1 if off_wall(s, u.pos) < 1.0 else 0
	for k in 2:
		for u: SimUnit in men[k]:
			hurt += 1 if u.dead or u.hp < u.max_hp else 0
	T.ok(hurt > 0, "the wall's archers shot the columns: %d hurt" % hurt)
	T.eq(left, 0, "nobody waits at a foot by %.0f s" % s.time)
	T.eq(too_close, 0, "column sightings within 1 m of the wall face")


## Part 1 review: a Charge of other men (the riders) leaves the columns and the gate men alone: no column man is pulled
## into the riders' band, and the columns keep their size.
func test_charge_of_other_men_leaves_the_columns_alone() -> void:
	var s := siege({ spearman = 40, rider = 4, archer = 4 }, { rider = 1 })
	charge(s)
	var before := columns(s)
	var sizes := [before[0].size(), before[1].size()]
	T.ok(sizes[0] > 0 and sizes[1] > 0, "columns exist: %s" % [sizes])
	# phase E Task 2: no HOLD of the gate men first: they are of the column men's regiment, and an order reaches it whole
	var cav := s.group_ids(0, "cav")
	s.order_units(0, cav, BattleSim.Order.CHARGE)
	var after := columns(s)
	T.eq([after[0].size(), after[1].size()], sizes, "column sizes unchanged by the riders' Charge")
	var cav_band: int = s.units[cav[0]].band
	var inf_in_cav := 0
	for u in s.units:
		if u.side == 0 and u.cls == "inf" and u.band == cav_band:
			inf_in_cav += 1
	T.eq(inf_in_cav, 0, "no infantry in the riders' band")


## Playtest 2026-12: foot sent at a ladder all go to it, none to hack at the gate, and keep going up in turn.
func test_an_order_on_a_ladder_sends_them_all_up_it() -> void:
	var s := siege({ spearman = 40 }, { rider = 1 })
	var inf := s.group_ids(0, "inf")
	T.ok(not s.climb(0, inf, 9), "no such ladder")
	T.ok(not s.climb(1, s.group_ids(1, "inf"), 0), "not the defender")
	var band: int = s.units[inf[0]].band
	T.eq(s.ladder_of(0, band), -1, "not climbing yet")
	T.ok(s.climb(0, inf, 1), "taken")
	T.eq(s.ladder_of(0, band), 1, "its line goes to that ladder")
	T.eq(inf.filter(func(id: int) -> bool: return s.units[id].column == 1).size(), inf.size(), "all wait at the second ladder")
	var at_gate := 0
	var up := { }
	for i in roundi(40.0 / BattleSim.STEP):
		s.step()
		for id in inf:
			if s.units[id].on_wall or s.units[id].went_down:
				up[id] = true
			if s.gate != null and s.units[id].target == s.gate and not s.units[id].went_down:
				at_gate += 1
	T.ok(up.size() > GameData.AI_LADDER_COLUMN, "more than one file's worth got up in 40 s: %d" % up.size())
	T.eq(at_gate, 0, "nobody hacks at the gate")
