extends RefCounted
## Audit task 8 (PLAY-xx): siege AI, stairs, deployment, reinforcements.


func siege(attackers: Dictionary, defenders: Dictionary, hero := "", ai := false, layout := CityLayouts.TOWN) -> BattleSim:
	var st := BattleSetup.new()
	st.seed = 5
	var c := "ai" if ai else "human"
	st.sides = [
		{ faction = "dead", controller = c, hero = "", units = attackers },
		{ faction = "humans", controller = c, hero = hero, units = defenders },
	]
	st.add_city(layout, 1, 1, 3000.0)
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


## PLAY-06: door_progress climbs from 0 to 1 while the Captain waits at a stair door, and is 0 on the stairs.
func test_play06_door_progress() -> void:
	var st := BattleSetup.new()
	st.seed = 5
	st.sides = [
		{ faction = "dead", controller = "human", hero = "", units = { spearman = 4 } },
		{ faction = "humans", controller = "human", hero = "hero", units = { archer = 2 } },
	]
	st.add_city(CityLayouts.TOWN, 1, 1, 3000.0)
	st.sides[0].at = st.keep.pos + Vector2(-75, 0)
	var s := BattleSim.new(st)
	var h: SimUnit = s.sides[1].hero
	T.near(s.door_progress(h), 0.0, 0.001, "none before he goes to a door")
	s._teleport(h, s.doors[0] + Vector2(8.0, 0.0))
	s.set_hero_move(1, Vector2.LEFT)
	var peak := 0.0
	while s.time < 20.0 and h.stair <= 0.0:
		s.step()
		peak = maxf(peak, s.door_progress(h))
	T.ok(peak > 0.0 and peak <= 1.0, "progress showed while waiting: %.2f" % peak)
	T.near(s.door_progress(h), 0.0, 0.001, "none on the stairs")


func field(a: Dictionary, b: Dictionary) -> BattleSim:
	var st := BattleSetup.new()
	st.seed = 3
	st.arena = Rect2(Vector2.ZERO, Vector2(500, 200))
	st.sides = [
		{ faction = "humans", controller = "human", hero = "", units = a, at = Vector2(100, 100) },
		{ faction = "humans", controller = "human", hero = "", units = b, at = Vector2(160, 100) },
	]
	return BattleSim.new(st)


## PLAY-08: a riders' band stops CAV_CONTACT_GAP short of its mark, a foot band CONTACT_GAP.
func test_play08_riders_stop_wider() -> void:
	T.ok(GameData.CAV_CONTACT_GAP > GameData.CONTACT_GAP, "the riders' gap is wider")
	for key in ["rider", "spearman"]:
		var s := field({ rider = 10 } if key == "rider" else { spearman = 10 }, { spearman = 10 })
		var band: Dictionary = s.sides[0].bands[0]
		var m := first_of(s, 1)
		band.mark = m.id
		band.goal_facing = Vector2.RIGHT
		var a := m.pos - Vector2(20.0, 0.0)
		s._close_in(band, a, [])
		var want := GameData.CAV_CONTACT_GAP if key == "rider" else GameData.CONTACT_GAP
		T.near(band.goal.x, a.x + 20.0 - want, 0.001, key + " goal stops %.1f m short" % want)


## PLAY-07: a charging archer band stops at bow range while it has arrows, and closes to the contact gap once all are spent
## (two archer armies out of arrows stood apart until the time limit).
func test_play07_archers_out_of_arrows_close_in() -> void:
	var s := field({ archer = 10 }, { spearman = 10 })
	var band: Dictionary = s.sides[0].bands[0]
	var m := first_of(s, 1)
	band.mark = m.id
	band.goal_facing = Vector2.RIGHT
	var a := m.pos - Vector2(100.0, 0.0)
	var men: Array = s.units.filter(func(u: SimUnit) -> bool: return u.side == 0).map(func(u: SimUnit) -> int: return u.id)
	s._close_in(band, a, men)
	T.near(band.goal.x, a.x + 100.0 - GameData.UNITS.archer.reach * BattleSim.STOP_AT, 0.001, "with arrows: bow range")
	for id: int in men:
		s.units[id].ammo = 0
	s._close_in(band, a, men)
	T.near(band.goal.x, a.x + 100.0 - GameData.CONTACT_GAP, 0.001, "out of arrows: the contact gap")


## PLAY-09: with no Captain, a reinforcing regiment joins a charging line instead of holding at the map edge.
func test_play09_reinforcements_take_the_sides_order() -> void:
	var st := BattleSetup.new()
	st.seed = 5
	st.arena = Rect2(Vector2.ZERO, Vector2(400, 200))
	st.cap = 2000
	var r := []
	for i in 20:
		r.append({ key = "spearman", men = 60, id = i })
	st.sides = [
		{ faction = "humans", controller = "human", hero = "", at = Vector2(100, 100), regiments = r, units = { spearman = 1200 } },
		{ faction = "humans", controller = "human", hero = "", at = Vector2(300, 100), regiments = r.duplicate(true), units = { spearman = 1200 } },
	]
	var s := BattleSim.new(st)
	s.morale_on = false
	var ids: Array[int] = []
	for u in s.units:
		if u.side == 0 and not u.dead and u.band >= 0:
			ids.append(u.id)
	s.order_units(0, ids, BattleSim.Order.CHARGE)
	for u in s.units:
		if u.id in ids.slice(0, 60):
			u.hp = 0.0
			s._die(u)
	var band := -1
	for i in 120:
		s.step()
		for e in s.events:
			if e.kind == "reinforce" and e.side == 0:
				band = e.band
		if band >= 0:
			break
	T.ok(band >= 0, "a regiment came in")
	T.eq(s.sides[0].bands[band].order, BattleSim.Order.CHARGE, "it charges with the line")


## PLAY-10: a multi-rank line dragged past the back of a village zone keeps distinct, non-overlapping men.
func test_play10_back_edge_drag_does_not_stack() -> void:
	var s := siege({ spearman = 5 }, { spearman = 60 }, "", false, CityLayouts.VILLAGE)
	var ids: Array[int] = []
	for u in s.units:
		if u.side == 1 and not u.dead and not u.structure:
			ids.append(u.id)
	var z := s.deploy_zone(1)
	T.ok(s.deploy_line(1, ids, Vector2(z.end.x + 5.0, 12.0), Vector2(z.end.x + 5.0, 32.0)), "accepted")
	var best := INF
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			best = minf(best, s.units[ids[i]].pos.distance_to(s.units[ids[j]].pos))
	T.ok(best >= 0.9, "closest pair %.2f m apart" % best)


## PLAY-11: a routed man whose straight run ends at the river is led to a crossing and over it, instead of pressing against it.
func test_play11_routed_man_runs_round_blocked_ground() -> void:
	var st := BattleSetup.new()
	st.seed = 2
	st.arena = Rect2(0, 0, 320, 200)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2
	st.add_river(rng, 1)
	st.sides = [
		{ faction = "humans", controller = "human", hero = "", units = { spearman = 1 }, at = Vector2(40, 100) },
		{ faction = "dead", controller = "human", hero = "", units = { spearman = 1 }, at = Vector2(260, 100) },
	]
	var s := BattleSim.new(st)
	var u := first_of(s, 0)
	var foe := first_of(s, 1)
	var y := 100.0
	for c: Dictionary in s.crossings: # a spot on the bank that is not level with a crossing
		if absf(c.rect.get_center().y - y) < 40.0:
			y = 20.0 if y > 60.0 else 180.0
	s._teleport(u, Vector2(s.river.position.x - 6.0, y))
	s._teleport(foe, Vector2(s.river.position.x - 12.0, y))
	tough(foe)
	u.routed = true
	var far := 0.0
	for i in 600:
		s.step()
		far = maxf(far, u.pos.x)
	T.ok(far > s.river.end.x, "crossed the river: furthest x %.1f" % far)


## PLAY-11: slots off the field are clamped to it, so a band at the edge does not wait on them for ever.
func test_play11_slots_stay_on_the_field() -> void:
	var s := field({ spearman = 40 }, { spearman = 10 })
	var band: Dictionary = s.sides[0].bands[0]
	band.anchor = Vector2(100.0, 99.0)
	band.goal = band.anchor
	band.facing = Vector2.UP
	band.dirty = true
	Formations.rank_slots(s, s.sides[0], 0)
	var low := s.arena.end.y
	for id in band.ranks:
		low = minf(low, s.arena.end.y - s.units[id].slot.y)
	T.ok(low >= 0.0, "every slot is on the field")


## PLAY-13: a near camp (t = 0) never gives the dearest items or level-2 recruits; a far one (t = 1) never the cheapest half.
func test_play13_camp_loot_scales_with_tier() -> void:
	var camps := { loot = { item = 1.0, gold = 0.0, xp = 0.0, recruits = 1.0 } }
	var pool := MapGen._troop_pool()
	var worth := func(k: String) -> int: return int(GameData.ITEMS[k].value)
	var values: Array[int] = []
	for k: String in GameData.ITEMS:
		values.append(GameData.ITEMS[k].value)
	values.sort()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 80:
		var near := MapGen._camp_loot(rng, camps, 60, pool, 0.0)
		var far := MapGen._camp_loot(rng, camps, 60, pool, 1.0)
		T.ok(worth.call(near.item) <= values[roundi(values.size() * 0.4) - 1], "near item %s is cheap" % near.item)
		T.ok(worth.call(far.item) >= values[roundi(values.size() * 0.5)], "far item %s is dear" % far.item)
		T.ok(MapGen._guard_pool(pool, false).has(near.recruits.key), "near recruit %s is a level-1 troop" % near.recruits.key)


## PLAY-12: the Dead start with a graveyard and under twice the Humans' men; a horde or a besieger beside an own town waits longer.
func test_play12_dead_start_and_supplied_sieges() -> void:
	var dead: Dictionary = CampaignData.HOME.dead
	T.ok(dead.buildings.get("graveyard", 0) >= 1, "a starting graveyard")
	var men := func(h: Dictionary) -> int:
		var n := 0
		for part in [h.get("garrison", { }), h.army]:
			for k in part:
				n += int(part[k])
		return n
	T.ok(men.call(dead) < 2 * men.call(CampaignData.HOME.humans), "the Dead start under twice the Humans' men: %d" % men.call(dead))
	T.ok(CampaignData.AI.siege_max_turns_supplied > CampaignData.AI.siege_max_turns, "a supplied siege lasts longer")
	T.ok(CampaignData.AUTO_ROUT_KEEP < 0.85, "the beaten keep less in a calculated field battle")
