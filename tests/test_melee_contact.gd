extends RefCounted
## Melee at contact, Total War style (owner 2026-12-22, docs/decisions.md): two foot regiments that meet stop at each
## other's front instead of walking through, the men near the foe leave their slots and fight man to man (rear ranks come
## up), and once the foe is gone they walk back to their slots. Under a Move (HOLD) order, a Charge and the computer's
## engage.

const T = preload("res://tests/t.gd")
const MAX_DEPTH := 5.0 # m behind the foe's front: the melee mixes the first ranks (MELEE_ENGAGE_R), never the whole block
const MAX_DEEP := 0.2 # share of a side that may be deeper later on: men with no foe go round the ends of the fight (owner note 66)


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


## Share of the living men of `side` deeper than MAX_DEPTH in the other side's block, counted as in `depth`.
func deep_share(s: BattleSim, side: int) -> float:
	var other: SimSide = s.sides[1 - side]
	var band: Dictionary = other.bands[other.bands.keys()[0]]
	var half: float = band.width * GameData.FORMATION_FILE * 0.5
	var n := 0
	var deep := 0
	for u in s.units:
		if u.dead or u.band < 0 or u.side != side:
			continue
		var rel: Vector2 = u.pos - band.anchor
		n += 1
		deep += 1 if absf(rel.dot(band.facing.orthogonal())) <= half and rel.dot(-band.facing) > MAX_DEPTH else 0
	return deep / float(maxi(n, 1))


## The checks (a), (b) and (c) of one meeting: nobody deeper than MAX_DEPTH into the foe's block in the first 6 s and few after, at least 60 % of both front
## ranks in contact within 6 s of the first touch, and rear-rank men (rank 2 and deeper) that fight within 15 s.
func meeting(s: BattleSim, what: String) -> void:
	var front := ranked(s, 0, 0, 1)
	front.append_array(ranked(s, 1, 0, 1))
	var rear := ranked(s, 0, 2, 99)
	rear.append_array(ranked(s, 1, 2, 99))
	T.ok(to_contact(s), "%s: the blocks meet" % what)
	var t0 := s.time
	var deep := -INF
	var share := 0.0
	var best := 0.0
	var rear_best := 0.0
	while s.time < t0 + 15.0:
		s.step()
		if s._step_index % 6 != 0:
			continue
		share = maxf(share, maxf(deep_share(s, 0), deep_share(s, 1)))
		if s.time <= t0 + 6.0:
			deep = maxf(deep, maxf(depth(s, 0), depth(s, 1)))
			best = maxf(best, in_contact(s, front))
		rear_best = maxf(rear_best, in_contact(s, rear))
	print("MELEE %s deep=%.1f deep_share=%.2f front_contact=%.2f rear_contact=%.2f" % [what, deep, share, best, rear_best])
	T.ok(deep <= MAX_DEPTH, "%s: no man walks deeper than %.1f m into the foe's block (%.1f)" % [what, MAX_DEPTH, deep])
	T.ok(share <= MAX_DEEP, "%s: the blocks do not walk through each other (%.2f of a side deep in the other)" % [what, share])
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


## Owner note 66: a regiment in a shape that keeps ranks breaks out when it attacks, whatever the shape; one that holds keeps them.
func test_a_shape_breaks_out_when_it_attacks() -> void:
	for shape in ["line", "wall"]:
		var st := BattleSetup.new()
		st.seed = 5
		st.arena = Rect2(0, 0, 320, 200)
		st.sides = [
			{ faction = "humans", controller = "human", hero = "", units = { swordsman = 60 }, at = Vector2(130, 100) },
			{ faction = "humans", controller = "human", hero = "", units = { halberdier = 30 }, at = Vector2(170, 100) },
		]
		var s := BattleSim.new(st)
		s.morale_on = false
		var a := ids(s, 0)
		var b := ids(s, 1)
		s.set_shape(0, a, shape)
		s.set_shape(1, b, "wall") # the attacked regiment holds its place: it keeps its ranks
		s.attack(0, a, BattleSim.BAND_KEY + s.units[b[0]].band)
		T.ok(to_contact(s), shape + ": they meet")
		var until := s.time + 8.0
		while s.time < until:
			s.step()
		var with := 0
		var alive := 0
		for id in a:
			alive += 0 if s.units[id].dead else 1
			with += 1 if not s.units[id].dead and s.units[id].target != null else 0
		T.ok(with >= 0.9 * alive, "%s: the attackers all go for a foe (%d of %d)" % [shape, with, alive])
		T.ok(b.all(func(id: int) -> bool: return s.units[id].dead or not s.units[id].brawl), shape + ": the shield wall that holds keeps its ranks")


## Owner note 66: the whole regiment fights. Two computer armies: of the foot in regiments that are in a melee, the share
## without a foe (before, 33 % of Cult against Dead stood in neat ranks behind the fight, in the worst regiment 90 %).
func test_no_ranks_stand_idle_behind_a_melee() -> void:
	var st := BattleSetup.new()
	st.seed = 1
	st.arena = Rect2(0, 0, 400, 260)
	st.sides = [
		{ faction = "cult", controller = "ai", hero = "", units = { zealot = 180, flagellant = 120 }, at = Vector2(140, 130) },
		{ faction = "dead", controller = "ai", hero = "", units = { swarm = 180, ossuary_guard = 80, bone_spear = 80 }, at = Vector2(250, 130) },
	]
	var s := BattleSim.new(st)
	var men := 0
	var idle := 0
	while s.time < 45.0:
		s.step()
		if s._step_index % 30 != 0:
			continue
		var bands := { } # band_key -> [men, men without a foe, men in contact]
		for u in s.units:
			if u.dead or u.routed or u.band < 0 or u.ranged or u.cls != "inf":
				continue
			var n: Array = bands.get_or_add(BattleSim.band_key(u), [0, 0, 0])
			n[0] += 1
			n[1] += 1 if u.target == null else 0
			n[2] += 1 if u.target != null and s._in_contact(u, u.target) else 0
		for k: int in bands:
			if bands[k][2] >= 5:
				men += bands[k][0]
				idle += bands[k][1]
	print("MELEE idle=%.2f of %d men looked at" % [idle / float(maxi(men, 1)), men])
	T.ok(men > 500, "they fought")
	T.ok(idle <= 0.1 * men, "hardly anyone in a fighting regiment is without a foe (%d of %d)" % [idle, men])
