extends RefCounted
## Phase E Task 3: rigid melee. A band attacks a band (BattleSim.attack; CHARGE attacks the nearest), stops at contact and
## strikes from its front ranks only (rank 2 with a long weapon); flank and rear are judged by the band's facing
## (SimUnit.rank_face); a shooting band shoots its target band in reach, else the nearest foe in reach.


func side(units: Dictionary, at: Vector2) -> Dictionary:
	return { faction = "humans", controller = "human", hero = "", units = units, at = at }


func battle(a: Dictionary, b: Dictionary, seed := 3) -> BattleSim:
	var st := BattleSetup.new()
	st.seed = seed
	st.arena = Rect2(Vector2.ZERO, Vector2(300, 200))
	st.sides = [side(a, Vector2(100, 100)), side(b, Vector2(140, 100))]
	return BattleSim.new(st)


func run(s: BattleSim, steps: int) -> void:
	for i in steps:
		s.step()


## Living men of band `b` of side `si`, in id order.
func members(s: BattleSim, si: int, b: int) -> Array[int]:
	var out: Array[int] = []
	for u in s.units:
		if u.side == si and not u.dead and u.band == b:
			out.append(u.id)
	return out


## Band ids of side `si` with living men, in id order.
func live_bands(s: BattleSim, si: int) -> Array[int]:
	var out: Array[int] = []
	for b: int in s.sides[si].bands:
		if not members(s, si, b).is_empty():
			out.append(b)
	return out


func centre(s: BattleSim, si: int, b: int) -> Vector2:
	var ids := members(s, si, b)
	var c := Vector2.ZERO
	for id in ids:
		c += s.units[id].pos / ids.size()
	return c


func test_flank_by_band() -> void:
	var s := battle({ swordsman = 30 }, { swordsman = 1 })
	run(s, 30)
	var band: Dictionary = s.sides[0].bands[live_bands(s, 0)[0]]
	var man := s.units[band.ranks[0]]
	var att := s.units[members(s, 1, live_bands(s, 1)[0])[0]]
	att.run = 0.0 # no charge
	s._teleport(att, man.pos + band.facing.orthogonal() * 1.2) # at his side as his band faces
	man.facing = man.pos.direction_to(att.pos) # he turned to face the attacker
	T.ok(man.rank_face != Vector2.ZERO, "in ranks, he has his band's facing")
	T.eq(Combat.hit_side(att, man), Combat.FLANK, "a flank hit by the band's facing, not his own")
	T.near(
		Combat.damage(att, man),
		Combat.damage(att, man, Combat.FRONT) * GameData.FLANK_DMG,
		0.001,
		"flank damage = front x FLANK_DMG",
	)
	Formations._loose(man) # out of ranks his own facing counts again
	T.eq(Combat.hit_side(att, man), Combat.FRONT, "a loose man facing his attacker takes it in front")


## True when `u` stands in an outer file of his band and `t` is on that side of it (or was when he chose him, up to 0.2 s ago).
func outer(s: BattleSim, u: SimUnit, t: SimUnit) -> bool:
	var b: Dictionary = s.sides[u.side].bands[u.band]
	var n: int = b.ranks.size()
	var w: int = b.width
	var count := w if u.rank < (n - 1) / w else n - (n - 1) / w * w
	var across: Vector2 = b.facing.orthogonal()
	var d := (t.pos - u.slot).dot(across)
	return (u.file == 0 and d < 0.3) or (u.file == count - 1 and d > -0.3)


## In a shape that holds its ranks and is attacked (the halberdiers attack, so they fight man to man: owner note 66, test_melee_contact.gd): only the wall is judged.
func test_only_front_ranks_strike() -> void:
	var s := battle({ swordsman = 40 }, { halberdier = 40 })
	for side in 2:
		s.set_shape(side, members(s, side, live_bands(s, side)[0]), "wall")
	run(s, 30)
	var foe := BattleSim.band_key(s.units[members(s, 0, live_bands(s, 0)[0])[0]])
	T.ok(s.attack(1, members(s, 1, live_bands(s, 1)[0]), foe), "the halberdiers attack")
	var hits := 0
	var second := 0
	var bad := []
	for i in 450: # 15 s: about 5 to close, 10 in contact
		s.step()
		for e in s.events:
			if e.kind != "hit":
				continue
			var u := s.units[e.attacker]
			hits += 1
			if u.rank == 1 and u.reach >= GameData.SECOND_RANK_REACH:
				second += 1
			elif u.rank != 0 and GameData.SHAPES[u.shape].get("holds_ranks", false) and not outer(s, u, s.units[e.target]): # Ruling 6: an outer file turns to his own side
				bad.append("%s %d rank %d file %d at %.1f s" % [u.key, u.id, u.rank, u.file, s.time])
	T.ok(hits > 20, "they fought: %d hits" % hits)
	T.ok(second > 0, "the halberdiers' second rank struck over the first: %d" % second)
	T.eq(bad, [], "nobody behind the front ranks struck")


func test_attack_stops_at_contact() -> void:
	var s := battle({ swordsman = 40 }, { swordsman = 40 })
	run(s, 30)
	var b0 := live_bands(s, 0)[0]
	var b1 := live_bands(s, 1)[0]
	T.ok(s.attack(1, members(s, 1, b1), b0), "side 1 attacks band %d of side 0" % b0)
	var first := -1.0
	for i in 600:
		s.step()
		if first < 0.0:
			for e in s.events:
				if e.kind == "hit":
					first = s.time
		elif s.time > first + 3.0:
			break
	T.ok(first > 0.0, "they met")
	var att: Dictionary = s.sides[1].bands[b1]
	var f: Vector2 = att.facing
	var a: Vector2 = att.anchor
	var front: Vector2 = s.sides[0].bands[b0].anchor
	var gap := (front - a).dot(f)
	# the men step out of the ranks to fight (owner 2026-12-22), so the blocks stop up to MELEE_ENGAGE_R apart
	T.ok(gap <= GameData.MELEE_ENGAGE_R and gap > -1.0, "front to front %.2f m" % gap)
	var row: float = GameData.SHAPES.line.row
	var deep := 0
	for id in members(s, 0, b0):
		if (s.units[id].pos - a).dot(f) < -row:
			deep += 1
	T.eq(deep, 0, "no foe behind the attacker's second rank")


func test_charge_picks_regiments() -> void:
	var s := battle({ swordsman = 120, archer = 60 }, { swordsman = 120, archer = 60 })
	run(s, 30)
	s.give_order(0, "all", BattleSim.Order.CHARGE)
	s.step()
	var mine := live_bands(s, 0)
	T.eq(mine.size(), 3, "three regiments charge")
	for b in mine:
		var t: int = s.sides[0].bands[b].target
		T.ok(t >= 0 and t / 100000 == 1, "band %d has a foe band: %d" % [b, t])
		var c := centre(s, 0, b)
		var best := -1
		for fb in live_bands(s, 1):
			if best < 0 or c.distance_squared_to(centre(s, 1, fb)) < c.distance_squared_to(centre(s, 1, best)):
				best = fb
		T.eq(t, 100000 + best, "band %d takes the foe band nearest its centre" % b)
	run(s, 6)
	for b in mine:
		for id in members(s, 0, b):
			T.ok(s.units[id].rank >= 0, "a charging man stands in ranks (%d)" % id)
	var b0 := mine[0]
	var gone: int = s.sides[0].bands[b0].target
	for id in members(s, 1, gone % 100000):
		s.units[id].hp = 0.0
		s._die(s.units[id])
	run(s, 7)
	var now: int = s.sides[0].bands[b0].target
	T.ok(now >= 0 and now != gone, "its target died: it takes another (%d -> %d)" % [gone, now])


func test_shooters_take_target_band() -> void:
	var s := battle({ archer = 20 }, { recruit = 40, archer = 40 })
	run(s, 30)
	var arch := live_bands(s, 0)[0]
	var near := -1
	var far := -1
	for b in live_bands(s, 1):
		if s.sides[1].bands[b].key == "recruit":
			near = b
		else:
			far = b
	T.ok(centre(s, 0, arch).distance_to(centre(s, 1, near)) < centre(s, 0, arch).distance_to(centre(s, 1, far)), "the recruits are nearer")
	var shot := { }
	for id in members(s, 0, arch):
		var t := s.units[id].target
		if t != null:
			shot[t.band] = true
	T.ok(shot.has(near), "holding, they shoot the nearest foe")
	T.ok(s.attack(0, members(s, 0, arch), 100000 + far), "attack the far archers")
	run(s, 7)
	var n := 0
	for id in members(s, 0, arch):
		var t := s.units[id].target
		if t != null:
			n += 1
			T.eq(t.band, far, "archer %d shoots the target band" % id)
	T.ok(n > 0, "they shoot: %d" % n)
	for id in members(s, 1, far):
		s.units[id].hp = 0.0
		s._die(s.units[id])
	T.ok(not s.attack(0, members(s, 0, arch), 100000 + far), "a band that is gone cannot be attacked")
