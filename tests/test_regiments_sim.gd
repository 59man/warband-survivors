extends RefCounted
## Phase E Task 2: regiments in the sim. A band per regiment made at spawn, never split or merged by an order; men in
## ranks and files that march with the band's anchor and wheel with its facing; the man behind steps up; loose men
## (wall-top, ladder, stairs, routed, a charging band) keep today's code.


func side(units: Dictionary, at: Vector2, extra := { }) -> Dictionary:
	var d := { faction = "humans", controller = "human", hero = "", units = units, at = at }
	d.merge(extra)
	return d


## Side 0 as given, side 1 an empty side far east (so nothing fights).
func battle(units: Dictionary, extra := { }, seed := 3) -> BattleSim:
	var st := BattleSetup.new()
	st.seed = seed
	st.arena = Rect2(Vector2.ZERO, Vector2(300, 200))
	st.sides = [side(units, Vector2(60, 100), extra), side({ }, Vector2(280, 100))]
	return BattleSim.new(st)


func run(s: BattleSim, steps: int) -> void:
	for i in steps:
		s.step()


## Living units of band `b` of side 0.
func members(s: BattleSim, b: int) -> Array[SimUnit]:
	var out: Array[SimUnit] = []
	for u in s.units:
		if u.side == 0 and not u.dead and u.band == b:
			out.append(u)
	return out


## Band ids of side 0 with living men, in id order.
func live_bands(s: BattleSim) -> Array[int]:
	var out: Array[int] = []
	for b: int in s.sides[0].bands:
		if not members(s, b).is_empty():
			out.append(b)
	return out


func ids_of(list: Array[SimUnit]) -> Array[int]:
	var out: Array[int] = []
	for u in list:
		out.append(u.id)
	return out


## Holds band `b` where it stands, facing `f`, `width` files, and lets it settle.
func settle(s: BattleSim, b: int, f := Vector2.RIGHT, width := 0, steps := 90) -> void:
	var band: Dictionary = s.sides[0].bands[b]
	s.order_units(0, ids_of(members(s, b)), BattleSim.Order.HOLD, band.anchor, f, width)
	band.facing = f # start the test from a band already turned
	run(s, steps)


func kill(s: BattleSim, u: SimUnit) -> void:
	u.hp = 0.0
	s._die(u)


func test_spawn_by_regiment() -> void:
	var s := battle({ spearman = 75 })
	var bs := live_bands(s)
	T.eq(bs.size(), 2, "75 spearmen are two regiments")
	T.eq(members(s, bs[0]).size(), 38, "the first holds 38")
	T.eq(members(s, bs[1]).size(), 37, "the second 37")
	for b in bs:
		var band: Dictionary = s.sides[0].bands[b]
		T.eq(band.key, "spearman", "band %d key" % b)
		T.eq(band.rid, -1, "no campaign id")
		T.ok(band.width >= 1, "band %d has files" % b)


func test_spawn_from_setup_regiments() -> void:
	var regs := [{ key = "spearman", men = 20, id = 7 }, { key = "archer", men = 12, id = 9 }]
	var s := battle({ spearman = 20, archer = 12 }, { regiments = regs })
	var b7 := s.band_of_regiment(0, 7)
	var b9 := s.band_of_regiment(0, 9)
	T.ok(b7 >= 0 and b9 >= 0 and b7 != b9, "each campaign regiment has its band")
	T.eq(members(s, b7).size(), 20, "regiment 7 has its 20 men")
	T.eq(members(s, b9)[0].key, "archer", "regiment 9 are the archers")
	T.eq(s.band_of_regiment(0, 8), -1, "no such regiment")


func test_units_edited_after_scaling_win() -> void:
	var st := BattleSetup.new()
	st.sides = [side({ spearman = 75 }, Vector2(60, 100)), side({ archer = 4 }, Vector2(280, 100))]
	st.scale_units(1.0, 100000)
	st.sides[0].units = { archer = 7 } # as tests and tools do after Presets.make
	T.eq(BattleSetup.regiments_of(st.sides[0]), [{ key = "archer", men = 7, id = -1 }] as Array[Dictionary], "cut afresh")


func test_scale_units_scales_each_regiment() -> void:
	var st := BattleSetup.new()
	st.sides = [side({ spearman = 75 }, Vector2(60, 100)), side({ archer = 4 }, Vector2(280, 100))]
	st.scale_units(0.1, 100000)
	var regs: Array = st.sides[0].regiments
	T.eq(regs.size(), 2, "the battle size never changes the number of regiments")
	T.eq([regs[0].men, regs[1].men], [3, 3], "38 and 37 men at 0.1 are 3 and 3")
	T.eq(st.sides[0].units, { spearman = 6 }, "units follows the regiments")
	T.eq(st.sides[1].regiments[0].men, 1, "at least one man")


func test_order_moves_whole_regiment() -> void:
	var s := battle({ spearman = 120 })
	var bs := live_bands(s)
	T.eq(bs.size(), 2, "two regiments of 60")
	var other_at: Array[Vector2] = []
	for u in members(s, bs[1]):
		other_at.append(u.pos)
	var one: Array[int] = [members(s, bs[0])[5].id]
	s.order_units(0, one, BattleSim.Order.HOLD, Vector2(60, 30), Vector2.RIGHT)
	T.eq(members(s, bs[0]).size(), 60, "the band keeps all its men")
	T.eq(live_bands(s), bs, "no band made or lost")
	T.eq(s.sides[0].bands[bs[0]].order, BattleSim.Order.HOLD, "the named man's band holds")
	T.eq(s.sides[0].bands[bs[0]].goal, Vector2(60, 30), "its goal is the point")
	run(s, 600) # 70 m at a walk: about 13 s
	for u in members(s, bs[0]):
		T.ok(u.pos.distance_to(Vector2(60, 30)) < 25.0, "man %d went with his band" % u.id)
	var moved := 0.0
	var i := 0
	for u in members(s, bs[1]):
		moved = maxf(moved, u.pos.distance_to(other_at[i]))
		i += 1
	T.ok(moved < 12.0, "the other band stayed (moved at most %.1f m)" % moved)


func test_ranks_and_files() -> void:
	var s := battle({ spearman = 50 })
	var b: int = live_bands(s)[0]
	settle(s, b, Vector2.RIGHT, 10)
	var band: Dictionary = s.sides[0].bands[b]
	T.eq(band.width, 10, "ten files")
	var seen := { }
	for u in members(s, b):
		T.ok(u.rank >= 0 and u.rank < 5 and u.file >= 0 and u.file < 10, "man %d in rank %d file %d" % [u.id, u.rank, u.file])
		seen[Vector2i(u.rank, u.file)] = true
		T.eq(u.rank_face, band.facing, "rank_face is the band's facing")
	T.eq(seen.size(), 50, "every slot once")
	var front := 0
	for u in members(s, b):
		if u.rank == 0:
			front += 1
			T.ok(absf((u.slot - band.anchor).dot(band.facing)) < 0.01, "rank 1 stands on the anchor's line")
	T.eq(front, 10, "the first rank is full")


func test_step_up() -> void:
	var s := battle({ spearman = 60 })
	var b: int = live_bands(s)[0]
	settle(s, b, Vector2.RIGHT, 12)
	var front: SimUnit = null
	var behind: SimUnit = null
	for u in members(s, b):
		if u.rank == 0 and u.file == 4:
			front = u
	for u in members(s, b):
		if u.rank == 1 and u.file == 4:
			behind = u
	T.ok(front != null and behind != null, "a front man and the man behind him")
	var slot := front.slot
	kill(s, front)
	T.eq([behind.rank, behind.file], [0, 4], "the man behind takes the dead man's place at once")
	var ok := false
	for i in 30:
		s.step()
		ok = ok or behind.pos.distance_to(slot) <= GameData.SLOT_TOLERANCE
	T.ok(ok, "within 1 s he stands within SLOT_TOLERANCE of the dead man's slot")
	var ranks := { }
	for u in members(s, b):
		ranks[u.rank] = ranks.get(u.rank, 0) + 1
	T.eq([ranks.get(0, 0), ranks.get(1, 0), ranks.get(2, 0), ranks.get(3, 0), ranks.get(4, 0)], [12, 12, 12, 12, 11],
		"the regiment loses depth before width")


func test_march_keeps_ranks() -> void:
	var s := battle({ spearman = 60 })
	var b: int = live_bands(s)[0]
	settle(s, b)
	var band: Dictionary = s.sides[0].bands[b]
	var goal: Vector2 = band.anchor + Vector2(40, 0)
	s.order_units(0, ids_of(members(s, b)), BattleSim.Order.HOLD, goal, Vector2.RIGHT)
	var start: Vector2 = band.anchor
	var worst := 0.0
	for i in 360:
		s.step()
		for u in members(s, b):
			worst = maxf(worst, u.pos.distance_to(u.slot))
		if i == 29:
			var pace: float = GameData.UNITS.spearman.speed * GameData.WALK_MULT
			T.near(band.anchor.distance_to(start), pace, pace * 0.15, "the anchor walks at the slowest man's speed x WALK_MULT")
	T.ok(worst <= GameData.RANK_SLACK_MAX, "every man within RANK_SLACK_MAX of his slot (worst %.2f m)" % worst)
	T.ok(band.anchor.distance_to(goal) < 0.01, "the band reached its goal")
	for u in members(s, b):
		T.ok(u.pos.distance_to(u.slot) < 1.0, "man %d stands in his slot" % u.id)


func test_run_is_faster() -> void:
	var s := battle({ spearman = 30 })
	var b: int = live_bands(s)[0]
	settle(s, b)
	var band: Dictionary = s.sides[0].bands[b]
	s.order_units(0, ids_of(members(s, b)), BattleSim.Order.HOLD, band.anchor + Vector2(60, 0), Vector2.RIGHT)
	band.run = true
	var start: Vector2 = band.anchor
	run(s, 30)
	T.near(band.anchor.distance_to(start), GameData.UNITS.spearman.speed, 1.5, "a running band walks at full speed")


func test_wheel_takes_time() -> void:
	var s := battle({ spearman = 60 })
	var b: int = live_bands(s)[0]
	settle(s, b, Vector2.RIGHT, 20)
	var band: Dictionary = s.sides[0].bands[b]
	T.eq(band.width, 20, "twenty files")
	s.order_units(0, ids_of(members(s, b)), BattleSim.Order.HOLD, band.anchor, Vector2.DOWN, 20)
	var t := -1.0
	var t0 := s.time
	for i in 150:
		s.step()
		if band.facing.dot(Vector2.DOWN) > 0.9999:
			t = s.time - t0
			break
	T.ok(t >= 1.8 and t <= 3.0, "a 20-wide band turns 90 degrees in 1.8 to 3 s (took %.2f s)" % t)


func test_tiny_regiments() -> void:
	var regs := [
		{ key = "spearman", men = 1, id = 1 },
		{ key = "spearman", men = 4, id = 2 },
		{ key = "spearman", men = 13, id = 3 },
	]
	var s := battle({ spearman = 18 }, { regiments = regs })
	var bs := live_bands(s)
	T.eq(bs.size(), 3, "the setup's regiments, as they hold its units")
	for b in bs:
		settle(s, b, Vector2.RIGHT, 0, 10)
		s.order_units(0, ids_of(members(s, b)), BattleSim.Order.HOLD, s.sides[0].bands[b].anchor + Vector2(10, 5), Vector2.DOWN)
	run(s, 150)
	for b in bs:
		var band: Dictionary = s.sides[0].bands[b]
		T.ok(band.facing.dot(Vector2.DOWN) > 0.999, "band %d wheeled" % b)
		T.ok(band.anchor.distance_to(band.goal) < 0.01, "band %d marched" % b)
		for u in members(s, b):
			T.ok(u.pos.distance_to(u.slot) < 1.0, "man %d in his slot" % u.id)
	var four: Array[SimUnit] = members(s, s.band_of_regiment(0, 2))
	kill(s, four[0]) # step up in a band of 4: one rank
	kill(s, members(s, s.band_of_regiment(0, 1))[0]) # the band of one is empty now
	var last: Array[SimUnit] = members(s, s.band_of_regiment(0, 3))
	kill(s, last[last.size() - 1]) # the one man of a 13-man band's last rank
	run(s, 60)
	T.eq(members(s, s.band_of_regiment(0, 2)).size(), 3, "three left")
	for u in members(s, s.band_of_regiment(0, 2)):
		T.eq(u.rank, 0, "one rank")
	var mono := BattleSetup.new()
	mono.sides = [side({ colossus = 1, lamp_sister = 4 }, Vector2(60, 100)), side({ }, Vector2(280, 100))]
	mono.arena = Rect2(Vector2.ZERO, Vector2(300, 200))
	var m := BattleSim.new(mono)
	run(m, 60)
	T.eq(m.sides[0].bands.size(), 2, "a monster and a mage regiment, a band each")


## Review Focus 2: a regiment cut in two by a siege. An attacking regiment, some of it up the ladders, holds outside: the
## order reaches every man, the men below keep ranks, the men above stay loose, the banner sits over the larger part.
func test_split_by_wall() -> void:
	var st := BattleSetup.new()
	st.seed = 5
	st.sides = [
		{ faction = "humans", controller = "human", hero = "", units = { spearman = 40 } },
		{ faction = "dead", controller = "human", hero = "", units = { rider = 1 } },
	]
	st.add_city(CityLayouts.TOWN, 1, 1, 3000.0)
	st.ladders = 2
	st.sides[0].at = st.keep.pos + Vector2(-75, 0)
	var s := BattleSim.new(st)
	s.gate.hp = 1.0e9
	var all: Array[int] = s.group_ids(0, "inf")
	T.eq(s.band_ids(0, all[0]).size(), 40, "one regiment")
	s.order_units(0, all, BattleSim.Order.CHARGE) # the ladder columns climb
	var up := 0
	while s.time < 60.0 and up < 6:
		s.step()
		up = 0
		for id in all:
			up += 1 if s._wall[id] != 0 else 0
	T.ok(up >= 6, "men went up the ladders (%d)" % up)
	T.eq(s.band_ids(0, all[0]).size(), 40, "still one regiment: climbing splits nothing")
	s.order_units(0, [all[39]] as Array[int], BattleSim.Order.HOLD, s.gate_outside(30.0))
	T.eq(s.sides[0].bands[s.units[all[0]].band].order, BattleSim.Order.HOLD, "the order reaches the whole regiment")
	for i in BattleSim.THINK_EVERY:
		s.step()
	Formations.assign(s, s.sides[0]) # one who stepped onto a ladder in the last step is still in the ranks
	var low := 0
	var low_c := Vector2.ZERO
	for id in all:
		var u := s.units[id]
		if u.dead:
			continue
		if s._wall[id] != 0:
			T.eq(u.rank, -1, "a man on the wall or a ladder stands loose (man %d)" % id)
		elif not s.in_town(u.pos):
			T.ok(u.rank >= 0, "a man below outside the walls stands in ranks (man %d)" % id)
			low += 1
			low_c += u.pos
	var banner := { }
	for bn in s.band_banners(0):
		if bn.side == 0:
			banner = bn
	T.ok(low > 20 and banner.pos.distance_to(low_c / low) < 1.0, "the banner sits over the larger part, below (%d below)" % low)


## Review Focus 2, the defender's side: a wall order sends part of a regiment up; it stays one band, its men below in the
## town stand loose (a block at the goal, as before phase E), the banner sits over the larger part, a ground order brings
## every man down.
func test_split_by_wall_defender() -> void:
	var st := BattleSetup.new()
	st.seed = 5
	st.sides = [
		{ faction = "humans", controller = "human", hero = "", units = { spearman = 10 } },
		{ faction = "dead", controller = "human", hero = "", units = { spearman = 40 } },
	]
	st.add_city(CityLayouts.TOWN, 1, 1, 3000.0)
	st.sides[0].at = st.keep.pos + Vector2(-75, 0)
	var s := BattleSim.new(st)
	var all: Array[int] = []
	for u in s.units:
		if u.side == 1 and u.cls == "inf":
			all.append(u.id)
	T.eq(s.band_ids(1, all[0]).size(), 40, "one regiment")
	var up: Array[int] = all.slice(0, 15)
	T.ok(s.wall_order(1, up, s.wall_spots[0], s.wall_spots[s.wall_spots.size() - 1]), "a wall order for 15 of them")
	T.eq(s.band_ids(1, all[0]).size(), 40, "still one regiment: a wall order splits nothing")
	for i in 900:
		s.step()
	var top := 0
	var low_c := Vector2.ZERO
	for id in all:
		var u := s.units[id]
		T.eq(u.rank, -1, "in the town and on its wall men stand loose (man %d)" % id)
		if u.on_wall:
			top += 1
		else:
			low_c += u.pos
	T.ok(top >= 10, "the wall order took men up (%d)" % top)
	low_c /= all.size() - top
	var banner := { }
	for bn in s.band_banners(1):
		if bn.side == 1:
			banner = bn
	T.ok(banner.pos.distance_to(low_c) < 1.0, "the banner sits over the larger part, below")
	s.order_units(1, s.band_ids(1, all[0]), BattleSim.Order.HOLD, s.keep.pos)
	for id in all:
		T.ok(not s._wants_wall(s.units[id]), "the order reaches man %d on the wall too" % id)
	for i in 900:
		s.step()
	for id in all:
		T.ok(not s.units[id].on_wall, "man %d came down" % id)


func test_charge_is_loose() -> void:
	var s := battle({ spearman = 30 })
	var b: int = live_bands(s)[0]
	settle(s, b)
	s.order_units(0, ids_of(members(s, b)), BattleSim.Order.CHARGE)
	run(s, 10)
	for u in members(s, b):
		T.eq(u.rank, -1, "a charging band stands loose until Task 3")
		T.eq(u.rank_face, Vector2.ZERO, "no rank_face when loose")


func test_summon_makes_one_band() -> void:
	var s := battle({ spearman = 4 })
	var before := s.sides[0].bands.size()
	var at := Vector2(80, 100)
	for i in 3:
		s._summons.append({ key = "spearman", side = 0, pos = at + Vector2(0, i), by = -1, cast = 0 })
	s._spawn_summons()
	T.eq(s.sides[0].bands.size(), before + 1, "one cast, one new band")


## Playtest round 2 (2026-12): a band per caster put eight cards of one or two creatures on the bar.
func test_one_regiment_of_casters_calls_one_band() -> void:
	var s := battle({ spearman = 4 })
	var casters := members(s, 0)
	var before := s.sides[0].bands.size()
	for i in casters.size():
		s._summons.append({ key = "ash_fiend", side = 0, pos = casters[i].pos + Vector2(3, 0), by = casters[i].id, cast = i })
	s._spawn_summons()
	T.eq(s.sides[0].bands.size(), before + 1, "four casters of one regiment, four casts, one band")


func test_same_seed_same_hash() -> void:
	var a := BattleSim.new(Presets.make("field", 4, 0.3))
	var b := BattleSim.new(Presets.make("field", 4, 0.3))
	for i in 600:
		a.step()
		b.step()
	T.eq(a.state_hash(), b.state_hash(), "same seed, same battle")
