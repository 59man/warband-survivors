extends RefCounted
## Owner notes 37 to 39 of 2026-12-24: riders in a melee go where they are sent, all of them fight when they meet a foe on a
## move, and once out of a melee their next charge gets its bonus again.

const T = preload("res://tests/t.gd")


func battle(foes: Dictionary) -> BattleSim:
	var st := BattleSetup.new()
	st.seed = 5
	st.arena = Rect2(0, 0, 400, 260)
	st.sides = [
		{ faction = "humans", controller = "human", hero = "", units = { rider = 24 }, at = Vector2(150, 130) },
		{ faction = "humans", controller = "human", hero = "", units = foes, at = Vector2(220, 130) },
	]
	var s := BattleSim.new(st)
	s.morale_on = false # the orders, not who breaks
	return s


func ids(s: BattleSim, side: int, key: String) -> Array[int]:
	var out: Array[int] = []
	for u in s.units:
		if u.side == side and u.key == key and not u.dead:
			out.append(u.id)
	return out


func middle(s: BattleSim, list: Array[int]) -> Vector2:
	var sum := Vector2.ZERO
	for id in list:
		sum += s.units[id].pos
	return sum / list.size()


## Share of the living men of `list` that can strike a foe of band `key`.
func fighting(s: BattleSim, list: Array[int], key: int) -> float:
	var n := 0
	var c := 0
	for id in list:
		var u := s.units[id]
		if u.dead:
			continue
		n += 1
		for o in s.units:
			if not o.dead and s.band_key(o) == key and u.pos.distance_to(o.pos) <= u.reach + o.radius + GameData.SLOT_SLACK:
				c += 1
				break
	return float(c) / maxi(n, 1)


## Steps `seconds` on; how many blows of `list` landed as a charge meanwhile.
func run(s: BattleSim, seconds: float, list: Array[int]) -> int:
	var charges := 0
	for i in roundi(seconds / BattleSim.STEP):
		s.step()
		for e in s.events:
			if e.kind == "hit" and e.attacker in list and e.get("charged", false):
				charges += 1
	return charges


func test_riders_leave_a_melee_and_charge_again() -> void:
	var s := battle({ swordsman = 40 })
	var r := ids(s, 0, "rider")
	var key := s.band_key(s.units[ids(s, 1, "swordsman")[0]])
	s.attack(0, r, key)
	T.ok(run(s, 8.0, r) >= 18, "the first charge lands")
	T.ok(fighting(s, r, key) > 0.9, "in the melee")
	var home := Vector2(150, 130)
	s.order_units(0, r, BattleSim.Order.HOLD, home)
	run(s, 3.0, r)
	T.eq(fighting(s, r, key), 0.0, "out of it 3 s after the order")
	run(s, 8.0, r)
	T.ok(middle(s, r).distance_to(home) < 8.0, "at the place they were sent to: %s" % middle(s, r))
	s.attack(0, r, key)
	T.ok(run(s, 8.0, r) >= 18, "the second charge lands too")


func test_a_short_move_does_not_end_the_melee() -> void:
	var s := battle({ swordsman = 40 })
	var r := ids(s, 0, "rider")
	var key := s.band_key(s.units[ids(s, 1, "swordsman")[0]])
	s.attack(0, r, key)
	run(s, 8.0, r)
	s.order_units(0, r, BattleSim.Order.HOLD, middle(s, r) + Vector2(3, 0))
	run(s, 2.0, r)
	T.ok(fighting(s, r, key) > 0.8, "they fight on")


func test_riders_who_meet_a_foe_on_a_move_all_fight() -> void:
	var s := battle({ swordsman = 40 })
	var r := ids(s, 0, "rider")
	var foes := ids(s, 1, "swordsman")
	s.order_units(0, r, BattleSim.Order.HOLD, middle(s, foes))
	run(s, 11.0, r)
	T.ok(fighting(s, r, s.band_key(s.units[foes[0]])) > 0.8, "no ranks: most strike")


func test_riders_sent_at_the_next_regiment_go_there() -> void:
	var s := battle({ swordsman = 40, spearman = 40 })
	var r := ids(s, 0, "rider")
	var other := s.band_key(s.units[ids(s, 1, "spearman")[0]])
	s.attack(0, r, s.band_key(s.units[ids(s, 1, "swordsman")[0]]))
	run(s, 8.0, r)
	s.attack(0, r, other)
	run(s, 6.0, r)
	T.ok(fighting(s, r, other) > 0.9, "all at the regiment they were sent at")
