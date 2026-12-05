extends RefCounted


func u(key: String) -> SimUnit:
	return SimUnit.from_data(key, 0, Vector2.ZERO, 0)


## A `key` unit 10 m to the flank of a `target` facing +x, ready to charge (run at CHARGE_RUN, fresh).
func charging(key: String, target: String) -> Array[SimUnit]:
	var t := u(target)
	t.facing = Vector2.RIGHT
	var a := u(key)
	a.pos = Vector2.DOWN * 10.0 # +y of the target: a flank hit (Combat.FLANK)
	a.run = GameData.CHARGE_RUN
	return [a, t]


func test_impact_scales_with_speed():
	var f := charging("rider", "recruit")
	var a := f[0]
	var t := f[1]
	T.ok(Combat.charge_applies(a, t), "a fresh run into an unbraced flank charges")
	var full: float = a.dmg * GameData.IMPACT_DMG * GameData.CLASSES.cav.impact
	a.speed_now = GameData.IMPACT_MIN
	T.near(Combat.impact(a, t), 0.0, 0.0001, "IMPACT_MIN is no impact")
	a.speed_now = a.speed
	T.near(Combat.impact(a, t), full, 0.01, "top speed is the full impact")
	a.speed_now = (a.speed + GameData.IMPACT_MIN) * 0.5
	T.near(Combat.impact(a, t), full * 0.5, 0.01, "half way is half the impact")


func test_braced_front_no_impact():
	var t := u("recruit") # standing infantry (no brace, run 0): braced from the front
	t.facing = Vector2.RIGHT
	var a := u("rider")
	a.pos = Vector2.RIGHT * 10.0 # in front of the target
	a.run = GameData.CHARGE_RUN
	a.speed_now = a.speed
	T.eq(Combat.hit_side(a, t), Combat.FRONT, "the rider is in front")
	T.near(Combat.impact(a, t), 0.0, 0.0001, "no impact into a braced front")
	var shooter := charging("archer", "recruit") # a ranged unit never charges
	shooter[0].speed_now = shooter[0].speed
	T.near(Combat.impact(shooter[0], shooter[1]), 0.0, 0.0001, "a shooter has no impact")


## A side for a test battle (human: no computer orders interfere).
func side(units: Dictionary, at: Vector2) -> Dictionary:
	return { faction = "humans", controller = "human", hero = "", units = units, at = at }


## A field battle of `a` against `b`, arena wide enough for both lines.
func battle(a: Dictionary, b: Dictionary, seed := 3) -> BattleSim:
	var st := BattleSetup.new()
	st.seed = seed
	st.arena = Rect2(Vector2.ZERO, Vector2(500, 200))
	st.sides = [side(a, Vector2(100, 100)), side(b, Vector2(160, 100))]
	return BattleSim.new(st)


## The last "hit" event of `s` (the one just appended by a _hit call), or an empty dictionary.
func last_hit(s: BattleSim) -> Dictionary:
	var out := { }
	for e in s.events:
		if e.kind == "hit":
			out = e
	return out


## A fresh charge blow carries impact once; the next one, after u.run was reset, carries none (phase E Task 4).
func test_hit_adds_impact_once():
	var s := battle({ rider = 1 }, { recruit = 1 })
	var a := s.units[0]
	var t := s.units[1]
	s._teleport(a, t.pos + Vector2(0.0, 1.0)) # the target's flank
	a.facing = Vector2.DOWN
	a.run = GameData.CHARGE_RUN
	a.speed_now = a.speed
	t.facing = Vector2.RIGHT
	t.rank_face = Vector2.ZERO
	s._build_grids()
	s._hit(a, t)
	T.ok(last_hit(s).impact > 0.0, "the first charging blow has impact: %.3f" % last_hit(s).impact)
	s._hit(a, t)
	T.near(last_hit(s).impact, 0.0, 0.0001, "the next blow, after u.run was reset, has none")


## An impacting blow shakes the whole hit band: a man who was not hit loses morale too (phase E Task 4).
func test_impact_shakes_the_band():
	var s := battle({ rider = 1 }, { recruit = 3 })
	var a := s.units[0]
	var hit := s.units[1]
	var mate := s.units[2]
	s._teleport(a, hit.pos + Vector2(0.0, 1.0))
	a.facing = Vector2.DOWN
	a.run = GameData.CHARGE_RUN
	a.speed_now = a.speed
	for t in [s.units[1], s.units[2], s.units[3]]:
		t.facing = Vector2.RIGHT
		t.rank_face = Vector2.ZERO
	s._build_grids()
	var bd: Dictionary = s.sides[mate.side].bands[mate.band] # phase E Task 5: the impact shakes the band's morale
	var before: float = bd.morale
	s._hit(a, hit)
	T.eq(mate.band, hit.band, "the two recruits share a band")
	T.ok(bd.morale < before, "the band the blow hit loses morale: %.2f -> %.2f" % [before, bd.morale])


## 40 riders against 60 walking recruits, the two starts `gap` m apart, both charging: the recruits walk, so they are
## never braced (a front charge still lands), and the riders' run grows with the gap.
func charge_battle(gap: float, seed: int) -> BattleSim:
	var st := BattleSetup.new()
	st.seed = seed
	st.arena = Rect2(Vector2.ZERO, Vector2(200, 120))
	st.sides = [
		side({ rider = 40 }, Vector2(40, 60)),
		side({ recruit = 60 }, Vector2(40 + gap, 60)),
	]
	var s := BattleSim.new(st)
	s.give_order(0, "all", BattleSim.Order.CHARGE)
	s.give_order(1, "all", BattleSim.Order.CHARGE)
	return s


## Recruit hp lost in the `secs` seconds after the first rider blow (the blow's own step included); -1.0 if none lands.
func recruit_hp_lost_after_first_rider_hit(s: BattleSim, secs: float) -> float:
	var t0 := -1.0
	var before := 0.0
	var steps := 0
	while t0 < 0.0 and steps < 3000:
		var hp_before := 0.0
		for u in s.units:
			if u.key == "recruit":
				hp_before += maxf(u.hp, 0.0)
		s.step()
		steps += 1
		for e in s.events:
			if e.kind == "hit" and s.units[e.attacker].key == "rider":
				t0 = s.time
				before = hp_before
				break
	if t0 < 0.0:
		return -1.0
	while s.time < t0 + secs and steps < 9000:
		s.step()
		steps += 1
	var after := 0.0
	for u in s.units:
		if u.key == "recruit":
			after += maxf(u.hp, 0.0)
	return before - after


## A longer run into the blow (30 m start) costs the recruits more hp than a charge that barely ran (5 m start) (phase E Task 4).
func test_long_charge_hits_harder():
	var long_hp := 0.0
	var short_hp := 0.0
	for seed in [1, 2, 3]:
		var l := recruit_hp_lost_after_first_rider_hit(charge_battle(30.0, seed), 3.0)
		var sh := recruit_hp_lost_after_first_rider_hit(charge_battle(5.0, seed), 3.0)
		T.ok(l >= 0.0 and sh >= 0.0, "seed %d: a rider blow lands (long %.0f, short %.0f)" % [seed, l, sh])
		long_hp += maxf(l, 0.0)
		short_hp += maxf(sh, 0.0)
	print("IMPACT long=%.0f short=%.0f" % [long_hp, short_hp])
	T.ok(long_hp > 0.0, "the long charge does damage: %.0f" % long_hp)
	T.ok(long_hp >= 1.5 * short_hp, "long charges hit harder: long %.0f, short %.0f" % [long_hp, short_hp])
