extends RefCounted
## Melee at contact, Total War style (owner 2026-12-22, docs/decisions.md): two foot regiments that meet stop at each
## other's front instead of walking through, the men near the foe leave their slots and fight man to man (rear ranks come
## up), and once the foe is gone they walk back to their slots. Under a Move (HOLD) order, a Charge and the computer's
## engage.

const T = preload("res://tests/t.gd")
const MAX_DEPTH := 5.0 # m behind the foe's front: the melee mixes the first ranks (MELEE_ENGAGE_R), never the whole block


func battle(controller := "human") -> BattleSim:
	var st := BattleSetup.new()
	st.seed = 5
	st.arena = Rect2(0, 0, 320, 200)
	st.sides = [
		{ faction = "humans", controller = controller, hero = "", units = { swordsman = 40 }, at = Vector2(130, 100) },
		{ faction = "humans", controller = controller, hero = "", units = { swordsman = 40 }, at = Vector2(190, 100) },
	]
	var s := BattleSim.new(st)
	s.morale_on = false # the meeting, not who breaks
	return s


func ids(s: BattleSim, side: int) -> Array[int]:
	var out: Array[int] = []
	for u in s.units:
		if u.side == side and not u.dead and u.band >= 0:
			out.append(u.id)
	return out


## Metres the deepest living man of `side` stands behind the front of the other side's block: past its anchor (the
## middle of its front rank) along its facing, counting only men within its width (a man round its flank is not in it).
func depth(s: BattleSim, side: int) -> float:
	var other: SimSide = s.sides[1 - side]
	var band: Dictionary = other.bands[other.bands.keys()[0]]
	var half: float = band.width * GameData.FORMATION_FILE * 0.5
	var deep := -INF
	for u in s.units:
		if u.dead or u.band < 0 or u.side != side:
			continue
		var rel: Vector2 = u.pos - band.anchor
		if absf(rel.dot(band.facing.orthogonal())) <= half:
			deep = maxf(deep, rel.dot(-band.facing))
	return deep


## Share of the men `list` (ids) still alive that stand within reach of a living foe.
func in_contact(s: BattleSim, list: Array[int]) -> float:
	var n := 0
	var c := 0
	for id in list:
		var u := s.units[id]
		if u.dead:
			continue
		n += 1
		for o in s.units:
			if o.side != u.side and not o.dead and u.pos.distance_to(o.pos) <= u.reach + o.radius + GameData.SLOT_SLACK:
				c += 1
				break
	return float(c) / maxf(n, 1)


## Ids of the men of `side` in ranks `lo`..`hi` now.
func ranked(s: BattleSim, side: int, lo: int, hi: int) -> Array[int]:
	var out: Array[int] = []
	for u in s.units:
		if u.side == side and not u.dead and u.rank >= lo and u.rank <= hi:
			out.append(u.id)
	return out


## Runs `s` until the two blocks touch (a man of each side within reach of a foe), at most 30 s; true when they did.
func to_contact(s: BattleSim) -> bool:
	var all := ids(s, 0)
	all.append_array(ids(s, 1))
	while s.time < 30.0:
		s.step()
		if s._step_index % 6 == 0 and in_contact(s, all) > 0.0:
			return true
	return false


## The checks (a), (b) and (c) of one meeting: never deeper than MAX_DEPTH into the foe's block, at least 60 % of both front
## ranks in contact within 6 s of the first touch, and rear-rank men (rank 2 and deeper) that fight within 15 s.
func meeting(s: BattleSim, what: String) -> void:
	var front := ranked(s, 0, 0, 1)
	front.append_array(ranked(s, 1, 0, 1))
	var rear := ranked(s, 0, 2, 99)
	rear.append_array(ranked(s, 1, 2, 99))
	T.ok(to_contact(s), "%s: the blocks meet" % what)
	var t0 := s.time
	var deep := -INF
	var best := 0.0
	var rear_best := 0.0
	while s.time < t0 + 15.0:
		s.step()
		if s._step_index % 6 != 0:
			continue
		deep = maxf(deep, maxf(depth(s, 0), depth(s, 1)))
		if s.time <= t0 + 6.0:
			best = maxf(best, in_contact(s, front))
		rear_best = maxf(rear_best, in_contact(s, rear))
	print("MELEE %s deep=%.1f front_contact=%.2f rear_contact=%.2f" % [what, deep, best, rear_best])
	T.ok(deep <= MAX_DEPTH, "%s: no man walks deeper than %.1f m into the foe's block (%.1f)" % [what, MAX_DEPTH, deep])
	T.ok(best >= 0.6, "%s: most of both front two ranks fight within 6 s (%.2f)" % [what, best])
	T.ok(rear_best >= 0.2, "%s: rear-rank men come up and fight (%.2f)" % [what, rear_best])


func test_meet_under_move() -> void:
	var s := battle()
	s.order_units(1, ids(s, 1), BattleSim.Order.HOLD, Vector2(190, 100), Vector2.LEFT)
	s.order_units(0, ids(s, 0), BattleSim.Order.HOLD, Vector2(200, 100), Vector2.RIGHT) # its goal is past the foe
	meeting(s, "move")


func test_meet_under_charge() -> void:
	var s := battle()
	var a := ids(s, 0)
	var b := ids(s, 1)
	s.attack(0, a, BattleSim.BAND_KEY + s.units[b[0]].band)
	s.attack(1, b, s.units[a[0]].band)
	meeting(s, "charge")


func test_meet_under_computer_engage() -> void:
	meeting(battle("ai"), "computer")


## (d): a holding block breaks into melee; once its foe is gone its men walk back to their slots within 8 s.
func test_ranks_reform_after_the_fight() -> void:
	var s := battle()
	var a := ids(s, 0)
	s.order_units(0, a, BattleSim.Order.HOLD, Vector2(200, 100), Vector2.RIGHT)
	s.order_units(1, ids(s, 1), BattleSim.Order.HOLD, Vector2(190, 100), Vector2.LEFT)
	T.ok(to_contact(s), "the blocks meet")
	for i in 90: # 3 s of melee: men leave their slots
		s.step()
	var off := 0
	for id in a:
		var u := s.units[id]
		if not u.dead and u.pos.distance_to(u.slot) > 1.0:
			off += 1
	T.ok(off >= 5, "in melee men stand off their slots (%d)" % off)
	for u in s.units:
		if u.side == 1 and not u.dead:
			u.hp = 0.0
			s._die(u)
	var t0 := s.time
	var home := 0
	var alive := 0
	while s.time < t0 + 8.0:
		s.step()
	for id in a:
		var u := s.units[id]
		if u.dead:
			continue
		alive += 1
		if u.rank >= 0 and u.pos.distance_to(u.slot) <= GameData.SLOT_TOLERANCE + 0.05:
			home += 1
	T.ok(home >= alive * 0.9, "the ranks re-form: %d of %d men back at their slots" % [home, alive])


## Owner 2026-12-23: a regiment closes round a giant; before, two or three men struck and thirty stood in their ranks.
func test_a_regiment_closes_round_a_giant() -> void:
	var st := BattleSetup.new()
	st.seed = 1
	st.arena = Rect2(0, 0, 160, 100)
	st.sides = [
		{ faction = "humans", controller = "ai", hero = "", units = { halberdier = 40 }, at = Vector2(60, 50) },
		{ faction = "beasts", controller = "ai", hero = "", units = { colossus = 1 }, at = Vector2(100, 50) },
	]
	var s := BattleSim.new(st)
	T.ok(to_contact(s), "they meet")
	var t0 := s.time
	var sum := 0.0
	var n := 0
	while s.time < t0 + 20.0:
		s.step()
		if s.time > t0 + 5.0 and s._step_index % 6 == 0:
			sum += in_contact(s, ids(s, 0))
			n += 1
	T.ok(sum / n > 0.5, "more than half of the regiment strikes at the giant (%.2f)" % (sum / n))


## Owner 2026-12-23: a cavalry charge that lands on the end of a line does not leave its rear ranks parked.
func test_a_landed_cavalry_charge_breaks_ranks() -> void:
	var st := BattleSetup.new()
	st.seed = 3
	st.arena = Rect2(0, 0, 320, 200)
	st.sides = [
		{ faction = "humans", controller = "human", hero = "", units = { rider = 40 }, at = Vector2(110, 100) },
		{ faction = "cult", controller = "human", hero = "", units = { penitent_xbow = 58 }, at = Vector2(170, 100) },
	]
	var s := BattleSim.new(st)
	s.morale_on = false
	var foes := ids(s, 1)
	s.order_units(1, foes, BattleSim.Order.HOLD, Vector2(180, 100), Vector2.UP) # its end towards the riders
	while s.time < 25.0:
		s.step()
	T.ok(s.attack(0, ids(s, 0), BattleSim.band_key(s.units[foes[0]])), "the charge is ordered")
	T.ok(to_contact(s) or s.time >= 30.0, "it runs")
	while in_contact(s, ids(s, 0)) == 0.0 and s.time < 45.0:
		s.step()
	var t0 := s.time
	var struck := { }
	while s.time < t0 + 6.0:
		s.step()
		for e in s.events:
			if e.kind == "hit" and s.units[e.attacker].side == 0:
				struck[e.attacker] = true
	T.ok(struck.size() >= 34, "nearly every rider has struck within 6 s (%d of 40)" % struck.size())
	s.order_units(0, ids(s, 0), BattleSim.Order.HOLD, Vector2(60, 100), Vector2.LEFT)
	T.eq(s.sides[0].bands[s.sides[0].bands.keys()[0]].burst, -1, "a new order ends it")
