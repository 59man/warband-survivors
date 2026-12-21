extends RefCounted
## Audit task 8 (PLAY-xx): siege AI, stairs, deployment, reinforcements.


func siege(attackers: Dictionary, defenders: Dictionary, hero := "", ai := false) -> BattleSim:
	var st := BattleSetup.new()
	st.seed = 5
	var c := "ai" if ai else "human"
	st.sides = [
		{ faction = "dead", controller = c, hero = "", units = attackers },
		{ faction = "humans", controller = c, hero = hero, units = defenders },
	]
	st.add_city(CityLayouts.TOWN, 1, 1, 3000.0)
	st.sides[0].at = st.keep.pos + Vector2(-75, 0)
	return BattleSim.new(st)


func tough(u: SimUnit) -> void:
	u.hp = 1.0e9
	u.max_hp = 1.0e9
	u.dmg = 0.0


func test_play01_riders_wait_out_of_tower_reach() -> void:
	T.ok(SideAI.CAV_WAIT >= GameData.UNITS.tower.reach + 10.0, "CAV_WAIT %.0f m clears tower reach" % SideAI.CAV_WAIT)


## PLAY-02: a besieger on the wall-top that finds every door held by foes does not freeze for good.
func test_play02_blocked_doors_do_not_freeze_a_climber() -> void:
	var s := siege({ spearman = 1 }, { spearman = 1 })
	var u := first_of(s, 0)
	for o in s.units:
		if o.side == 1 and not o.structure:
			tough(o)
			s.order_units(1, [o.id] as Array[int], BattleSim.Order.HOLD, s.keep.pos)
	for k in s.doors.size():
		var b := s.spawn("spearman", 1, s.doors[k])
		tough(b)
		s.order_units(1, [b.id] as Array[int], BattleSim.Order.HOLD, s.doors[k])
	s._put_on_wall(u, Vector2(s.gate_rect.get_center().x, s.gate_rect.get_center().y + 20.0))
	while s.time < 5.0:
		s.step()
	T.ok(u.on_wall and not u.dead, "still waiting at the held door at %.1f s" % s.time)
	while s.time < 17.0 and u.on_wall: # 8 s wait + 3 s stairs + slack
		s.step()
	T.ok(not u.on_wall and not u.dead, "fought its way down by %.1f s" % s.time)


## PLAY-02: a besieger on the wall-top turns on a wall-top foe 15 m off instead of walking past to the stairs.
func test_play02_climber_takes_a_wall_top_foe_nearby() -> void:
	var s := siege({ spearman = 1 }, { archer = 1 })
	var u := first_of(s, 0)
	var a := first_of(s, 1)
	var p := Vector2(s.gate_rect.get_center().x, s.gate_rect.get_center().y + 20.0)
	s._put_on_wall(u, p)
	s._put_on_wall(a, p + Vector2(0.0, 15.0))
	for i in 12:
		s.step()
	T.ok(u.target == a, "the climber has the archer 15 m away as its target")


func first_of(s: BattleSim, side: int) -> SimUnit:
	for u in s.units:
		if u.side == side and not u.structure and not u.dead:
			return u
	return null


## PLAY-03: the computer's defender Captain goes up to a wall-top climber while the yard is empty of foes.
func test_play03_ai_captain_meets_wall_climbers() -> void:
	var s := siege({ spearman = 1 }, { archer = 1 }, "hero", true)
	var h: SimUnit = s.sides[1].hero
	T.ok(h != null and not h.on_wall, "the Captain starts on the ground")
	for u in s.units:
		if u.side == 0 and not u.structure:
			tough(u)
			s._put_on_wall(u, Vector2(s.gate_rect.get_center().x, s.gate_rect.get_center().y + 20.0))
	var up := false
	while s.time < 40.0 and not up:
		s.step()
		up = h.on_wall
	T.ok(up, "the Captain climbed to the wall-top by %.1f s" % s.time)
