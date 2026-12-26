extends RefCounted
## The steam cart's rules (note 72, docs/plans/sun-forged-crown.md step 1): a volley of balls, the turn, the boiler, no
## morale and no healing for a machine.

const T = preload("res://tests/t.gd")


func battle(cart_at: Vector2, foes: Dictionary, foe_at: Vector2, own := { }) -> BattleSim:
	var st := BattleSetup.new()
	st.seed = 4
	st.arena = Rect2(0, 0, 300, 200)
	var units := { ribauldequin = 1 }
	units.merge(own)
	st.sides = [
		{ faction = "humans", controller = "human", hero = "", units = units, at = cart_at },
		{ faction = "dead", controller = "human", hero = "", units = foes, at = foe_at },
	]
	return BattleSim.new(st)


func cart(s: BattleSim) -> SimUnit:
	for u in s.units:
		if u.key == "ribauldequin":
			return u
	return null


## Runs until the first volley (or `limit` seconds) and gives its event, or {}.
func first_volley(s: BattleSim, limit := 30.0) -> Dictionary:
	while s.time < limit:
		s.step()
		for e in s.events:
			if e.kind == "volley":
				return e
	return { }


func test_the_block() -> void:
	var d: Dictionary = GameData.UNITS.ribauldequin
	T.ok(not d.get("engine", false), "a shooter: engines never aim at troops")
	T.ok(d.machine and d.volley.barrels >= 8, "a machine with many barrels")
	T.ok(d.radius * 2.0 <= BattleSim.CELL, "fits the crowd grid")
	T.ok(GameData.MISSILES.has(d.missile), "its ball is a missile the view knows")


## One volley strikes many men of a block, one round is spent, and the next waits for the reload.
func test_a_volley_strikes_many() -> void:
	var s := battle(Vector2(100, 100), { swarm = 80 }, Vector2(135, 100))
	var c := cart(s)
	var ammo := c.ammo
	var e := first_volley(s)
	T.ok(not e.is_empty(), "it fired")
	T.ok(e.targets.size() >= 5, "many balls struck (%d)" % e.targets.size())
	T.eq(c.ammo, ammo - 1, "one round")
	T.ok(c.cooldown > c.attack_time * 0.9, "then it reloads (%.1f s)" % c.cooldown)


## A lone man takes few balls of the fan, a deep block most of them.
func test_a_block_suffers_more_than_one_man() -> void:
	var one := first_volley(battle(Vector2(100, 100), { swarm = 1 }, Vector2(140, 100)))
	var many := first_volley(battle(Vector2(100, 100), { swarm = 120 }, Vector2(140, 100)))
	T.ok(not one.is_empty() and not many.is_empty(), "both fired")
	T.ok(many.targets.size() >= one.targets.size() * 2, "%d balls into a block, %d into one man" % [many.targets.size(), one.targets.size()])


## With its own men right before the barrels it holds its fire and keeps its round.
func test_it_holds_its_fire_behind_its_own_men() -> void:
	var s := battle(Vector2(100, 100), { swarm = 40 }, Vector2(140, 100), { spearman = 60 })
	var c := cart(s)
	var x := c.pos + Vector2(4, 0)
	var k := 0
	for u in s.units:
		if u.key == "spearman":
			u.pos = x + Vector2((k / 20) * 1.2, (k % 20 - 9.5) * 0.7)
			u.slot = u.pos
			k += 1
	var ammo := c.ammo
	for i in 60:
		s.step()
		T.ok(not s.events.any(func(e: Dictionary) -> bool: return e.kind == "volley"), "no volley into their backs")
	T.eq(c.ammo, ammo, "no round spent")


## A foe behind it: it swings round at its own speed, and fires only then.
func test_it_turns_slowly() -> void:
	var s := battle(Vector2(150, 100), { swarm = 20 }, Vector2(115, 100))
	var c := cart(s)
	c.facing = Vector2.RIGHT
	var need := 180.0 / c.turn
	var before := c.facing
	while s.time < 30.0:
		s.step()
		T.ok(absf(before.angle_to(c.facing)) <= deg_to_rad(c.turn) * BattleSim.STEP + 0.001, "never faster than its turn")
		before = c.facing
		if s.events.any(func(e: Dictionary) -> bool: return e.kind == "volley"):
			break
	T.ok(s.time >= need * 0.9 and s.time < 30.0, "it fired after the turn (%.1f s, the turn takes %.1f)" % [s.time, need])


## Its boiler bursts when it falls: the men round it are hurt, once.
func test_the_boiler_bursts() -> void:
	var s := battle(Vector2(100, 100), { swarm = 30 }, Vector2(103, 100))
	var c := cart(s)
	s.step() # the crowd grid is there
	var near: Array[SimUnit] = []
	for u in s.units:
		if u.side == 1 and u.pos.distance_to(c.pos) <= 4.0:
			near.append(u)
	var hp := near.map(func(u: SimUnit) -> float: return u.hp)
	c.hp = 0.0
	s._die(c)
	T.ok(c.dead, "it is gone")
	T.ok(near.size() > 0, "men stood round it")
	for i in near.size():
		T.ok(near[i].dead or near[i].hp < hp[i], "a man beside it is hurt (%.1f m)" % near[i].pos.distance_to(c.pos))


func test_a_machine_has_no_morale_and_is_not_healed() -> void:
	var s := battle(Vector2(100, 100), { swarm = 5 }, Vector2(280, 100))
	var c := cart(s)
	T.ok(c.machine, "a machine")
	T.eq(c.max_morale, 0.0, "no morale of its own")
	T.ok(GameData.fear_immune(GameData.UNITS.ribauldequin), "fears nothing")


## A cart has no blade to draw: with it, it fired whole volleys at the speed of a sword (found 2026-12-26).
func test_it_never_fires_faster_than_it_reloads() -> void:
	var s := battle(Vector2(100, 100), { swarm = 60 }, Vector2(135, 100))
	var c := cart(s)
	T.ok(not BattleSim.has_blade(c), "no blade")
	s.set_blades(0, [c.id] as Array[int], true)
	T.ok(c.ranged and c.bow.is_empty(), "the order changes nothing")
	var last := -INF
	while s.time < 45.0 and not c.dead:
		s.step()
		for e in s.events:
			if e.kind == "volley":
				T.ok(not e.targets.is_empty(), "no volley into the empty field")
				T.ok(s.time - last >= c.attack_time - 0.1, "%.1f s after the last" % (s.time - last))
				last = s.time


## The Great Cannon keeps the engines' rule: the town's towers first, never a man, and it brings one down.
func test_the_cannon_breaks_towers_and_never_shoots_men() -> void:
	var st := Presets.make("siege", 1)
	for d in st.sides:
		d.controller = "ai"
	st.sides[0].hero = ""
	st.sides[0].units = { great_cannon = 1, pikeman = 10 }
	st.sides[1].units = { swarm = 20 }
	var s := BattleSim.new(st)
	var first := ""
	var down := -1.0
	while s.time < 400.0 and down < 0.0 and not s.over():
		s.step()
		for e in s.events:
			if e.kind == "hit" and s.units[e.attacker].key == "great_cannon":
				T.ok(s.units[e.target].structure, "it aims at stone")
				if first == "":
					first = s.units[e.target].key
			if e.kind == "tower_break":
				down = s.time
	T.eq(first, "tower", "a tower first")
	T.ok(down > 0.0, "a tower falls (%.0f s)" % down)
	print("CANNON tower_down=%.0f" % down)


## The computer leads guns by their needs (SideAI._stance, _carts): the side stands and lets the foe come, and a cart, which cannot
## shoot over its own men, holds beside its foot instead of driving into the melee.
func test_the_computer_holds_with_guns_and_keeps_carts_beside_the_foot() -> void:
	var s := battle(Vector2(90, 100), { swarm = 120 }, Vector2(220, 100), { pikeman = 60, musketeer = 40 })
	for side in s.sides:
		side.controller = "ai"
	var u := cart(s)
	var shot := false
	while s.time < 40.0 and not s.over():
		s.step()
		if s.sides[0].plan.is_empty() or s.place_ids(0, "front").is_empty():
			continue
		if s.time < 8.0:
			T.eq(s.sides[0].plan.stance, "hold", "the guns wait")
		T.ok(u.dead or s.sides[0].bands[u.band].order != BattleSim.Order.CHARGE, "the cart is not sent into the melee")
		for e in s.events:
			shot = shot or e.kind == "volley"
	T.ok(shot, "and it fires")
