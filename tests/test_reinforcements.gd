extends RefCounted
## Phase E Task 6: regiments past the battle cap wait off the field and march in, one a second, at their side's entry point
## once the men on the field leave room under the side's share of the cap.


## `n` regiments of `men` spearmen, ids 0 to n - 1.
func regs(n: int, men: int, key := "spearman") -> Dictionary:
	var out := []
	for i in n:
		out.append({ key = key, men = men, id = i })
	return { regiments = out, units = { key: n * men } }


func side(d: Dictionary, at: Vector2) -> Dictionary:
	var out := { faction = "humans", controller = "human", hero = "", at = at }
	out.merge(d)
	return out


## Two sides far apart in a 400 x 200 field, `n` regiments of `men` each, the battle holding `cap` men.
func battle(n: int, men: int, cap: int, extra := { }) -> BattleSim:
	var s := BattleSim.new(setup(n, men, cap, extra))
	s.morale_on = false # a regiment cut down would shake its neighbours off the field, and the room count with them
	return s


func setup(n: int, men: int, cap: int, extra := { }) -> BattleSetup:
	var st := BattleSetup.new()
	st.seed = 5
	st.arena = Rect2(Vector2.ZERO, Vector2(400, 200))
	st.cap = cap
	st.sides = [side(regs(n, men), Vector2(100, 100)), side(regs(n, men, "swarm"), Vector2(300, 100))]
	for k: String in extra:
		st.set(k, extra[k])
	return st


func troops(s: BattleSim, side: int) -> Array[SimUnit]:
	var out: Array[SimUnit] = []
	for u in s.units:
		if u.side == side and not u.dead and u.band >= 0:
			out.append(u)
	return out


func kill(s: BattleSim, u: SimUnit) -> void:
	u.hp = 0.0
	s._die(u)


## Steps for `sec` seconds, collecting the "reinforce" events.
func run(s: BattleSim, sec: float) -> Array[Dictionary]:
	var got: Array[Dictionary] = []
	for i in roundi(sec / BattleSim.STEP):
		s.step()
		for e in s.events:
			if e.kind == "reinforce":
				got.append(e)
	return got


func test_fit_under_cap() -> void:
	var st := setup(15, 100, 2000) # 1500 men a side, no heroes
	T.eq(st.side_cap(0), 1000, "each side's share")
	T.eq(st.field_units(), 2000, "the field holds the cap")
	var s := BattleSim.new(st)
	T.eq(troops(s, 0).size(), 1000, "side 0 fields 1000")
	T.eq(troops(s, 1).size(), 1000, "side 1 fields 1000")
	T.eq(s.waiting(0).size(), 5, "five regiments of side 0 wait")
	T.eq(s.waiting(1).size(), 5, "five regiments of side 1 wait")
	T.eq(s.waiting(0)[0].id, 10, "in setup order, after the ten that start")
	var small := battle(15, 100, 3000)
	T.eq(small.waiting(0).size(), 0, "under the cap nothing waits")
	T.eq(troops(small, 0).size(), 1500, "everyone on the field")


func test_share_follows_the_men() -> void:
	var st := setup(10, 100, 1200)
	st.sides[1] = side(regs(2, 100, "swarm"), Vector2(300, 100)) # 1000 against 200: 1000 of 1200 men
	T.eq(st.side_cap(0), 1000, "no hero here: 1200 x 1000 / 1200")
	T.eq(st.side_cap(1), 200, "the small side keeps its share")
	var hero := setup(15, 100, 2000)
	hero.sides[0].hero = "hero"
	T.eq(hero.side_cap(0) + hero.side_cap(1), 1998, "the Captain's place is out of the cap")
	T.ok(hero.field_units() <= 2000, "still within the cap")
	var tiny := setup(2, 100, 50)
	T.eq(tiny.side_cap(0), 100, "at least its largest regiment")


## BUG-33: no men on any side and heroes taking the room below zero used to divide by zero.
func test_side_cap_with_no_men_and_no_room() -> void:
	var st := BattleSetup.new()
	st.cap = 0
	st.sides = [{ hero = "hero", units = { } }, { hero = "hero", units = { } }]
	T.eq(st.side_cap(0), 0, "no men: nothing to divide, nothing fielded")


func test_enters_when_room() -> void:
	var s := battle(20, 60, 2000) # 1200 a side, 960 start, 4 wait
	T.eq(s.waiting(0).size(), 4, "four wait")
	var all := troops(s, 0)
	T.eq(all.size(), 960, "960 on the field")
	run(s, 2.0)
	T.eq(s.waiting(0).size(), 4, "no room, nobody enters")
	# one whole regiment falls
	for u in all:
		if u.band == all[0].band:
			kill(s, u)
	var before := s.units.size()
	var seen := run(s, 1.1)
	T.eq(seen.size(), 1, "one reinforce event")
	T.eq(seen[0].side, 0, "for side 0")
	T.eq(s.waiting(0).size(), 3, "the next one is out of the queue")
	var at := s.entry_point(0)
	var fresh := s.units.slice(before)
	var mine := 0
	var centre := Vector2.ZERO
	for u in fresh:
		if u.side == 0:
			mine += 1
			centre += u.pos
			T.eq(u.band, seen[0].band, "in the band of the event")
	T.eq(mine, 60, "a band of 60 spawned")
	T.ok((centre / mine).distance_to(at) < 12.0, "at the entry point %s: %s" % [at, centre / mine])
	T.ok(at.x < 100.0 and at.x > 0.0, "side 0's entry is its own back edge")
	T.ok(s.entry_point(1).x > 300.0, "side 1's the far one")
	run(s, 3.0)
	T.eq(s.waiting(0).size(), 3, "full again: no more enter")


func test_entry_blocked() -> void:
	var s := battle(20, 60, 2000)
	var at := s.entry_point(0)
	var men := troops(s, 0)
	for u in men.slice(0, 60):
		kill(s, u)
	var foe: SimUnit = troops(s, 1)[0]
	var held := 0
	for i in 90: # the foe is put back on the point every step (it would walk off to its slot)
		foe.pos = at + Vector2(2, 0)
		s._pos[foe.id] = foe.pos
		s.step()
		held += s.events.filter(func(e: Dictionary) -> bool: return e.kind == "reinforce").size()
	T.eq(held, 0, "a foe at the point holds the regiment back")
	T.eq(s.waiting(0).size(), 4, "still waiting")
	foe.pos = at + Vector2(40, 0)
	s._pos[foe.id] = foe.pos
	T.eq(run(s, 0.5).size(), 1, "it enters once the foe has gone")
	# ground that is blocked: the nearest free cell
	var st := setup(20, 60, 2000)
	var plain := BattleSim.new(st).entry_point(0)
	st.blocks = [{ rect = Rect2(plain - Vector2(10, 20), Vector2(20, 40)), piece = "river" }] # right on the point
	var b := BattleSim.new(st)
	b.morale_on = false
	var p := b.entry_point(0)
	T.ok(p.distance_to(plain) > 5.0, "the point moved: %s -> %s" % [plain, p])
	T.ok(not b.nav.is_blocked(p), "the point moved off the block: %s" % p)
	for u in troops(b, 0).slice(0, 60):
		kill(b, u)
	var before := b.units.size()
	T.eq(run(b, 1.1).size(), 1, "it enters on the free ground")
	for u in b.units.slice(before):
		T.ok(not b.nav.is_blocked(u.pos), "man %d not on blocked ground" % u.id)
	var lone := battle(20, 60, 2000) # nobody left on the field: foes at the point do not hold it
	for u in troops(lone, 0):
		kill(lone, u)
	var f2: SimUnit = troops(lone, 1)[0]
	f2.pos = lone.entry_point(0)
	lone._pos[f2.id] = f2.pos
	T.eq(run(lone, 0.5).size(), 1, "a side with no man left enters anyway")


func test_waiting_side_not_beaten() -> void:
	var s := battle(20, 60, 2000)
	for u in troops(s, 0):
		kill(s, u)
	T.ok(not s.over(), "side 0 has no man on the field but four regiments waiting")
	T.eq(s.winner(), -1, "nobody has won")
	run(s, 0.5)
	T.eq(s.waiting(0).size(), 3, "one came in")
	for side_i in 2:
		s.sides[side_i].waiting.clear()
	for u in troops(s, 0):
		kill(s, u)
	T.ok(s.over(), "nothing waiting, nobody standing: over")
	T.eq(s.winner(), 1, "side 1 won")


func test_small_size_keeps_regiments() -> void:
	var st := BattleSetup.new()
	st.sides = [side({ units = { colossus = 1, lamp_sister = 4, spearman = 61 } }, Vector2(100, 100)), side({ units = { swarm = 240 } }, Vector2(300, 100))]
	var before := [Regiments.from_counts(st.sides[0].units).size(), Regiments.from_counts(st.sides[1].units).size()]
	st.scale_units(0.25, 1 << 30)
	for i in 2:
		var rs := BattleSetup.regiments_of(st.sides[i])
		T.eq(rs.size(), before[i], "side %d keeps its number of regiments" % i)
		for r in rs:
			T.ok(r.men >= 1, "%s keeps a man" % r.key)
	T.eq(st.sides[0].units.colossus, 1, "the colossus stays one")
	T.eq(st.sides[0].units.lamp_sister, 1, "four mages drawn at least one")
	var s := BattleSim.new(st)
	T.eq(s.sides[0].bands.size(), before[0], "a band each")
	# a campaign: the regiments of 4 and 1 come back at full strength
	var c := Campaign.create(1)
	c.state.armies[0].regiments = c.state.new_regiments({ lamp_sister = 4, spearman = 7 })
	c.add_army(1, 4, { swarm = 240 })
	c.state.armies[0].points = CampaignData.ARMY_POINTS * 30.0
	c.move_to_node(0, 4)
	var cs := c.battle_setup(0.25)
	var r := BattleResult.new()
	r.winner = 0
	r.survivors = [{ lamp_sister = 1, spearman = 99 }, { }]
	r.losses = [{ }, { }]
	c.apply_result(cs, r)
	var after := Regiments.counts(c.state.armies[0].regiments)
	T.eq(after.lamp_sister, 4, "the one mage drawn is all four")
	T.ok(after.spearman <= 7, "survivors scaled back never exceed the regiment")


func test_result_counts_waiting() -> void:
	var s := battle(20, 60, 2000)
	var r := s.result()
	T.eq(r.survivors[0].spearman, 1200, "the waiting regiments are survivors")
	T.eq(r.survivors[1].swarm, 1200, "both sides")
	T.eq(r.losses[0].size(), 0, "no losses")
	kill(s, troops(s, 0)[0])
	r = s.result()
	T.eq(r.survivors[0].spearman, 1199, "a dead man is not")
	T.eq(r.losses[0].spearman, 1, "he is a loss")


func test_waiting_order() -> void:
	var s := battle(20, 60, 2000)
	var ids: Array[int] = []
	for w in s.waiting(0):
		ids.append(w.id)
	T.ok(s.set_waiting_order(0, [3, 2, 1, 0]), "a permutation is taken")
	T.eq(s.waiting(0)[0].id, ids[3], "the last is first now")
	T.ok(not s.set_waiting_order(0, [0, 0, 1, 2]), "not a permutation")
	T.ok(not s.set_waiting_order(0, [0, 1]), "wrong size")
	T.eq(s.waiting(0)[0].id, ids[3], "unchanged by the refusals")
	run(s, 0.2)
	T.ok(not s.set_waiting_order(0, [0, 1, 2, 3]), "not after the first step")


func test_campaign_passes_the_cap() -> void:
	var c := Campaign.create(1)
	c.state.armies[0].regiments = c.state.new_regiments({ spearman = 5000 })
	c.add_army(1, 4, { swarm = 5000 })
	c.state.armies[0].points = CampaignData.ARMY_POINTS * 30.0
	c.move_to_node(0, 4)
	var st := c.battle_setup(1.0)
	T.eq(st.size, 1.0, "the size is not lowered for the cap")
	T.eq(st.sides[0].units.spearman, 5000, "no count shrunk")
	T.ok(st.field_units() <= GameData.MAX_BATTLE_UNITS, "the field holds the cap: %d" % st.field_units())
	T.ok(st.field_units() > GameData.MAX_BATTLE_UNITS - 130, "and is nearly full: %d" % st.field_units())
	var s := BattleSim.new(st)
	T.ok(s.waiting(0).size() > 0 and s.waiting(1).size() > 0, "both sides hold regiments back")
	var r := s.result()
	T.eq(r.survivors[0].spearman + r.losses[0].get("spearman", 0), 5000, "all 5000 are counted")
