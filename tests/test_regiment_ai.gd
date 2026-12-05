extends RefCounted
## Phase E Task 7: the computer commands regiments (SideAI): a line of bands by class place, riders into a flank, spears
## turned to face riders, and reinforcements that march up to the line. Arena 320 x 200, side 0 west, side 1 east.

const A_AT := Vector2(60, 100)
const B_AT := Vector2(260, 100)


func duel(a: Dictionary, b: Dictionary, holder := 0, b_ctrl := "ai", cap := 1 << 30) -> BattleSim:
	var st := BattleSetup.new()
	st.seed = 4
	st.arena = Rect2(0, 0, 320, 200)
	st.cap = cap
	st.sides = [
		{ faction = "humans", controller = "ai", hero = "", units = a, at = A_AT },
		{ faction = "humans", controller = b_ctrl, hero = "", units = b, at = B_AT },
	]
	st.holder = holder
	return BattleSim.new(st)


func run_to(s: BattleSim, t: float) -> void:
	while s.time < t and not s.over():
		s.step()


## The living bands of `side` whose troop class stands at `place`, in id order.
func bands_at(s: BattleSim, side: int, place: String) -> Array[int]:
	var out: Array[int] = []
	var seen := { }
	for u in s.units:
		if (
			u.side == side and not u.dead and u.band >= 0
			and not seen.has(u.band) and GameData.place_of(u.cls) == place
		):
			seen[u.band] = true
			out.append(u.band)
	out.sort()
	return out


func band_centre(s: BattleSim, side: int, b: int) -> Vector2:
	var sum := Vector2.ZERO
	var n := 0
	for u in s.units:
		if u.side == side and u.band == b and not u.dead:
			sum += u.pos
			n += 1
	return sum / maxi(n, 1)


## Two foot regiments, a shooter regiment and a rider regiment hold (side 0 is the holder of an equal pair): the foot bands
## stand side by side in one row across the axis, the shooters behind it, the riders outside its ends.
func test_line_by_place() -> void:
	var army := { spearman = 60, recruit = 60, archer = 60, rider = 30 }
	var s := duel(army, army.duplicate())
	run_to(s, 12.0)
	T.eq(s.sides[0].plan.stance, "hold", "side 0 holds")
	var axis: Vector2 = s.sides[0].plan.axis
	var across := axis.orthogonal()
	var bands := s.sides[0].bands
	var inf := bands_at(s, 0, "front")
	T.eq(inf.size(), 2, "two foot regiments")
	var depth: float = bands[inf[0]].goal.dot(axis)
	var lo := INF
	var hi := -INF
	var xs: Array[float] = []
	for b in inf:
		T.eq(bands[b].order, BattleSim.Order.HOLD, "foot band %d holds" % b)
		T.near(bands[b].goal.dot(axis), depth, 0.5, "foot band %d in the one row" % b)
		T.ok(bands[b].goal_facing.dot(axis) > 0.99, "foot band %d faces the foe" % b)
		var x: float = bands[b].goal.dot(across)
		var half: float = absf(bands[b].offs[0].x) if not bands[b].offs.is_empty() else 0.0
		lo = minf(lo, x - half)
		hi = maxf(hi, x + half)
		xs.append(x)
	T.ok(absf(xs[0] - xs[1]) > 10.0, "side by side, not stacked (%.1f, %.1f)" % [xs[0], xs[1]])
	for b in bands_at(s, 0, "back"):
		T.ok(bands[b].goal.dot(axis) < depth - 5.0, "the shooters behind the row")
	for b in bands_at(s, 0, "flank"):
		var x: float = band_centre(s, 0, b).dot(across)
		T.ok(
			x < lo or x > hi,
			"the riders outside the row's ends (%.1f not in %.1f..%.1f)" % [x, lo, hi],
		)


## The field preset, both sides played by the computer, seeds 1 to 3: the riders of some side land at least one melee blow
## in a foe's flank or rear before 120 s (the `hit` events' side, Combat.FLANK / REAR).
func test_riders_hit_flank() -> void:
	for seed in [1, 2, 3]:
		var st := Presets.make("field", seed)
		for d in st.sides:
			d.controller = "ai"
		var s := BattleSim.new(st)
		var tally := { Combat.FRONT: 0, Combat.FLANK: 0, Combat.REAR: 0 }
		while s.time < 120.0 and not s.over() and tally[Combat.FLANK] + tally[Combat.REAR] == 0:
			s.step()
			for e in s.events:
				if e.kind == "hit" and not e.ranged and s.units[e.attacker].cls == "cav":
					tally[e.side] += 1
		T.ok(
			tally[Combat.FLANK] + tally[Combat.REAR] > 0,
			"seed %d: a rider's flank or rear blow by %.0f s (%s)" % [seed, s.time, tally],
		)


## Side 0 (the computer) holds a spear regiment facing east; foe riders charge it from the north. The spears turn to
## face them before they hit, so the riders' blows land on the front.
func test_spears_face_riders() -> void:
	var s := duel({ spearman = 60 }, { rider = 30, spearman = 60 }, 0, "human")
	var spear: int = bands_at(s, 0, "front")[0]
	var riders: Array[int] = []
	var foot: Array[int] = []
	for u in s.units:
		if u.side == 1:
			if u.cls == "cav":
				riders.append(u.id)
			else:
				foot.append(u.id)
	# the foe's foot stands far east; its riders start north of the spears and charge them
	s.order_units(1, foot, BattleSim.Order.HOLD, Vector2(280, 100), Vector2.LEFT)
	for id in riders:
		s._teleport(s.units[id], s.units[id].pos + Vector2(60, 100) - B_AT + Vector2(0, -75))
	run_to(s, 1.0)
	T.ok(s.attack(1, riders, 0 * 100000 + spear), "the riders attack the spears")
	var front := 0
	var other := 0
	var faced := -2.0
	while s.time < 30.0 and front + other < 20:
		s.step()
		for e in s.events:
			if (
				e.kind == "hit" and s.units[e.attacker].side == 1
				and s.units[e.attacker].cls == "cav"
			):
				if front + other == 0:
					faced = s.sides[0].bands[spear].facing.dot(
						band_centre(s, 0, spear).direction_to(s.units[e.attacker].pos)
					)
				if e.side == Combat.FRONT:
					front += 1
				else:
					other += 1
	T.ok(front + other > 0, "the riders hit the spears")
	T.ok(faced > 0.7, "the spears face the riders at the first blow (%.2f)" % faced)
	T.ok(
		front >= 0.7 * (front + other),
		"most blows land on their front (%d of %d)" % [front, front + other],
	)


## A cap of 120 men a side: side 0 fields two foot regiments and keeps one waiting. A field regiment falls; the waiting
## one marches in from the entry point and takes its place in the line (one row with the other foot band).
func test_reserve_fills_gap() -> void:
	var s := duel({ spearman = 180 }, { spearman = 180 }, 0, "human", 240)
	T.eq(s.waiting(0).size(), 1, "one regiment waits")
	run_to(s, 4.0)
	var inf := bands_at(s, 0, "front")
	T.eq(inf.size(), 2, "two on the field")
	for u in s.units:
		if u.side == 0 and u.band == inf[0]:
			u.hp = 0.0
			s._die(u)
	run_to(s, 6.0)
	T.eq(s.waiting(0).size(), 0, "the reserve came in")
	var now := bands_at(s, 0, "front")
	T.eq(now.size(), 2, "two foot bands again")
	var fresh: int = now[1]
	var at := s.entry_point(0)
	run_to(s, 30.0)
	var axis: Vector2 = s.sides[0].plan.axis
	var bands := s.sides[0].bands
	T.eq(bands[fresh].order, BattleSim.Order.HOLD, "it holds a place")
	T.near(bands[fresh].goal.dot(axis), bands[now[0]].goal.dot(axis), 0.5, "in the line's row")
	var c := band_centre(s, 0, fresh)
	T.ok(c.distance_to(at) > 15.0, "it left the entry point")
	T.ok(
		c.distance_to(bands[fresh].goal) < 4.0,
		"and stands at its place (%.1f m off)" % c.distance_to(bands[fresh].goal),
	)
