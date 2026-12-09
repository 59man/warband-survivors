extends RefCounted
## Phase E Task 5: morale lives on the band (the regiment). A band routs as one, its rout spreads to the bands beside it,
## the Captain's aura steadies it, the Dead crumble as a band; a routing band rallies at most once, a band that breaks
## again or with under half its men is shattered and leaves the field (Amendment 1).


func side(units: Dictionary, at: Vector2, hero := "") -> Dictionary:
	return { faction = "humans", controller = "human", hero = hero, units = units, at = at }


## Side 0 as given at `at`; side 1 `foes` (none by default) far off in the corner.
func battle(units: Dictionary, at := Vector2(200, 200), foes := { }, hero := "") -> BattleSim:
	var st := BattleSetup.new()
	st.seed = 3
	st.arena = Rect2(0, 0, 400, 400)
	st.sides = [side(units, at, hero), side(foes, Vector2(390, 390))]
	var s := BattleSim.new(st)
	T.ok(s.morale_on, "a field battle without waves has morale")
	s._build_grids()
	return s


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


func band(s: BattleSim, b: int) -> Dictionary:
	return s.sides[0].bands[b]


func centre(s: BattleSim, b: int) -> Vector2:
	var c := Vector2.ZERO
	var ms := members(s, b)
	for u in ms:
		c += u.pos
	return c / ms.size()


func count(s: BattleSim, kind: String) -> int:
	var n := 0
	for e in s.events:
		n += 1 if e.kind == kind else 0
	return n


func kill(s: BattleSim, u: SimUnit) -> void:
	u.hp = 0.0
	s._die(u)


## One think of `u` on its own schedule (its morale step runs only then).
func think_now(s: BattleSim, u: SimUnit) -> void:
	s._build_grids()
	s._step_index = (BattleSim.THINK_EVERY - u.id % BattleSim.THINK_EVERY) % BattleSim.THINK_EVERY
	s._think(u)


func test_band_routs_as_one() -> void:
	var s := battle({ spearman = 60 })
	var b := live_bands(s)[0]
	T.eq(band(s, b).men0, 60, "the band counts the men it started with")
	T.eq(band(s, b).morale, GameData.UNITS.spearman.morale, "its morale is its troop's")
	s.events.clear()
	s._shake_band(0, b, 1000000.0)
	T.eq(s.band_state(0, b), BattleSim.Morale.ROUTING, "the band routs")
	var routed := 0
	for u in members(s, b):
		routed += 1 if u.routed and u.rank < 0 else 0
	T.eq(routed, 60, "every man routed in the same step, out of the ranks")
	T.eq(count(s, "rout"), 60, "a rout event per man")
	T.eq(band(s, b).ranks.size(), 0, "no ranks left")


## Three bands side by side; weak ones (15 % of their morale, under one rout's shake) go down one after the other when the outer one breaks,
## steady ones hold.
func test_rout_spreads() -> void:
	for weak in [true, false]:
		var s := battle({ spearman = 180 })
		var bs := live_bands(s)
		T.eq(bs.size(), 3, "three regiments")
		var axis := centre(s, bs[0]).direction_to(centre(s, bs[2]))
		bs.sort_custom(func(a: int, c: int) -> bool: return centre(s, a).dot(axis) < centre(s, c).dot(axis))
		T.ok(centre(s, bs[0]).distance_to(centre(s, bs[1])) < centre(s, bs[0]).distance_to(centre(s, bs[2])), "the middle one is between")
		if weak:
			for b in bs:
				s._set_morale(0, b, band(s, b).max_morale * 0.15)
		s._shake_band(0, bs[0], 1000000.0)
		var went := { } # bands that broke within the 20 s (a routing band may rally inside them)
		for i in 20 * 30:
			for b in bs:
				if s.band_state(0, b) >= BattleSim.Morale.ROUTING:
					went[b] = true
			s.step()
		var broken := went.size()
		if weak:
			T.ok(broken >= 2, "weak bands: at least two rout within 20 s (%d)" % broken)
			T.ok(went.has(bs[1]), "the middle band went with it")
			T.ok(went.has(bs[2]), "and passed it on to the far one")
		else:
			T.eq(broken, 1, "steady bands: only the one that was broken")
			T.ok(band(s, bs[1]).morale > 0.5 * band(s, bs[1]).max_morale, "its neighbour is shaken, not broken")


## The Captain within hero_aura_radius of a band raises its morale even with a foe near (no calm recovery); far off
## he does not.
func test_hero_aura_steadies_band() -> void:
	var s := battle({ spearman = 6 }, Vector2(200, 200), { swarm = 1 }, "hero")
	var b := live_bands(s)[0]
	var foe: SimUnit = null
	for u in s.units:
		if u.side == 1:
			foe = u
	foe.dmg = 0.0
	foe.speed = 0.0
	s._teleport(foe, centre(s, b) + Vector2(0, GameData.MORALE.calm_r - 6.0))
	var hero := s.sides[0].hero
	var gains: Array[float] = []
	for at: Vector2 in [centre(s, b) + Vector2(0, -6), Vector2(20, 20)]:
		s._teleport(hero, at)
		s._set_morale(0, b, 20.0)
		for u in members(s, b):
			think_now(s, u)
		T.ok(band(s, b).hot, "a foe within calm_r of the band: no calm")
		s._morale_bands()
		gains.append(band(s, b).morale - 20.0)
	var step := BattleSim.THINK_EVERY * BattleSim.STEP
	T.near(gains[0], GameData.MORALE.hero_aura_rate / GameData.BATTLE_PACE * step, 0.0001, "by the Captain: hero_aura_rate")
	T.eq(gains[1], 0.0, "far from the Captain: nothing")


func test_dead_crumble_as_band() -> void:
	var s := battle({ swarm = 10 })
	var b := live_bands(s)[0]
	T.eq(band(s, b).breaks, "crumble", "a Dead band crumbles")
	s.events.clear()
	s._shake_band(0, b, 1000000.0)
	T.eq(s.band_state(0, b), BattleSim.Morale.CRUMBLING, "crumbling")
	var n := 0
	for u in members(s, b):
		n += 1 if u.crumbling and not u.routed else 0
	T.eq(n, 10, "every man crumbles at once, none runs")
	T.eq(count(s, "crumble"), 10, "a crumble event per man")
	T.eq(count(s, "rout"), 0, "no rout")
	var u := members(s, b)[0]
	var hp := u.hp
	think_now(s, u)
	T.ok(u.hp < hp, "a crumbling man loses hit points on his think")
	s._set_morale(0, b, GameData.MORALE.waver_at * band(s, b).max_morale + 1.0)
	T.eq(s.band_state(0, b), BattleSim.Morale.STEADY, "above waver_at it holds again")
	n = 0
	for m in members(s, b):
		n += 1 if m.crumbling else 0
	T.eq(n, 0, "nobody crumbles")


## Far from any foe a routing band rallies after rally_time; broken again it is shattered and never rallies.
func test_rally_once() -> void:
	var s := battle({ spearman = 20 })
	var b := live_bands(s)[0]
	s._shake_band(0, b, 1000000.0)
	var steps := 0
	while s.band_state(0, b) == BattleSim.Morale.ROUTING and steps < 20 * 30:
		s.step()
		steps += 1
	T.near(steps / 30.0, GameData.MORALE.rally_time, 0.25, "rallied after rally_time")
	T.ok(band(s, b).rallied, "it has rallied once")
	T.near(band(s, b).morale, GameData.MORALE.rally_at * band(s, b).max_morale, 0.01, "at rally_at of its max")
	var routed := 0
	for u in members(s, b):
		routed += 1 if u.routed else 0
	T.eq(routed, 0, "every man stopped running")
	T.eq(members(s, b).size(), 20, "nobody left the field")
	s._shake_band(0, b, 1000000.0)
	T.eq(s.band_state(0, b), BattleSim.Morale.SHATTERED, "broken a second time: shattered")
	var rallies := 0
	for i in 20 * 30:
		s.step()
		rallies += count(s, "rally")
	T.eq(rallies, 0, "no rally, far from any foe for 20 s")
	T.eq(s.band_state(0, b), BattleSim.Morale.SHATTERED, "still shattered")


## No rally while a foe stands within rally_safe of one of its men.
func test_no_rally_with_a_foe_within_rally_safe() -> void:
	var s := battle({ spearman = 10 }, Vector2(200, 200), { swarm = 1 })
	var b := live_bands(s)[0]
	var foe: SimUnit = s.units[s.units.size() - 1]
	foe.dmg = 0.0
	foe.speed = 0.0
	s._shake_band(0, b, 1000000.0)
	for i in 15 * 30: # the foe follows the runners at a distance inside rally_safe
		s._teleport(foe, centre(s, b) + Vector2(0, GameData.MORALE.rally_safe - 8.0))
		s.step()
	T.eq(s.band_state(0, b), BattleSim.Morale.ROUTING, "no rally with a foe near")


## A shattered band runs off the field: its men flee at the edge (survivors), and none ever rallies.
func test_shattered_never_returns() -> void:
	var s := battle({ spearman = 20 }, Vector2(30, 200))
	var b := live_bands(s)[0]
	s._shake_band(0, b, 1000000.0)
	s._rally_band(0, b)
	T.eq(s.band_state(0, b), BattleSim.Morale.WAVERING, "rallied (at rally_at, wavering)")
	s._shake_band(0, b, 1000000.0)
	T.eq(s.band_state(0, b), BattleSim.Morale.SHATTERED, "shattered")
	var fled := 0
	var rallies := 0
	for i in 30 * 30:
		s.step()
		fled += count(s, "fled")
		rallies += count(s, "rally")
	T.eq(fled, 20, "every man ran off the field")
	T.eq(rallies, 0, "none came back")
	T.eq(s.result().survivors[0].get("spearman", 0), 20, "fled men survive")


## A band that breaks with under half the men it started with is shattered at once; with half it only routs.
func test_weak_band_shatters() -> void:
	for lost in [11, 10]:
		var s := battle({ spearman = 20 })
		var b := live_bands(s)[0]
		var ms := members(s, b)
		for i in lost:
			kill(s, ms[i])
		T.ok(s.band_state(0, b) < BattleSim.Morale.ROUTING, "its losses alone did not break it (%d lost)" % lost)
		s._shake_band(0, b, 1000000.0)
		var want := BattleSim.Morale.SHATTERED if lost > 10 else BattleSim.Morale.ROUTING
		T.eq(s.band_state(0, b), want, "%d of 20 lost: %s" % [lost, "shattered" if lost > 10 else "routing"])


## Phase E Task 11: a called troop's blow from behind shakes no regiment (called troops come back every cast); a hired
## troop's same blow does.
func test_a_called_troops_rear_hit_shakes_no_regiment() -> void:
	for key: String in ["ash_fiend", "spearman"]:
		var s := battle({ spearman = 60 }, Vector2(200, 200), { key: 1 })
		var t: SimUnit = members(s, live_bands(s)[0])[0]
		var foe: SimUnit = null
		for u in s.units:
			foe = u if u.side == 1 and u.key == key else foe
		var face := t.rank_face if t.rank_face != Vector2.ZERO else t.facing
		foe.pos = t.pos - face * 1.0
		foe.run = 0.0
		t.hp = t.max_hp * 100.0 # the blow never kills: only its morale cost counts
		T.eq(Combat.hit_side(foe, t, true), Combat.REAR, "%s strikes from behind" % key)
		var before: float = band(s, t.band).morale
		s._hit(foe, t)
		if key == "ash_fiend":
			T.eq(band(s, t.band).morale, before, "a called troop's rear hit costs no morale")
		else:
			T.ok(band(s, t.band).morale < before, "a hired troop's rear hit costs morale")
