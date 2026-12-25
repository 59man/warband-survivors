extends RefCounted
## Guns (note 72, docs/plans/sun-forged-crown.md step 3): volley by ranks, wet powder, and the kneeling reload in the view.

const T = preload("res://tests/t.gd")


func battle(n: int, width: int, weather := "clear", foes := 200) -> BattleSim:
	var st := BattleSetup.new()
	st.seed = 4
	st.weather = weather
	st.arena = Rect2(0, 0, 300, 200)
	st.sides = [
		{ faction = "humans", controller = "human", hero = "", units = { musketeer = n }, at = Vector2(100, 100) },
		{ faction = "dead", controller = "human", hero = "", units = { ossuary_guard = foes }, at = Vector2(140, 100) },
	]
	var s := BattleSim.new(st)
	for u in s.units: # targets that stand and last: only the shooting is measured
		if u.side == 1:
			u.speed = 0.0
			u.hp = 1e9
	for b: int in s.sides[0].bands:
		s.sides[0].bands[b].width = width
		s.sides[0].bands[b].dirty = true
	return s


## Per second of `span` seconds after the first shot: how many shot in it. And the misfires.
func shots(s: BattleSim, span: float) -> Dictionary:
	var out := { per = PackedInt32Array(), ranks = [], misfires = 0 }
	out.per.resize(int(span))
	var first := -1.0
	while s.time < 40.0 + span and (first < 0.0 or s.time < first + span - 0.05):
		s.step()
		for e in s.events:
			if e.kind == "misfire":
				out.misfires += 1
			if e.kind == "hit" and e.ranged and s.units[e.attacker].side == 0:
				if first < 0.0:
					first = s.time
				out.per[mini(int(s.time - first), int(span) - 1)] += 1
				out.ranks.append([s.time, s.units[e.attacker].rank])
	return out


func test_only_one_rank_fires_at_a_time() -> void:
	var s := battle(40, 10)
	var r := shots(s, 27.0)
	T.ok(r.ranks.size() >= 60, "they shoot (%d shots)" % r.ranks.size())
	var mixed := 0
	for i in range(1, r.ranks.size()):
		if r.ranks[i][0] - r.ranks[i - 1][0] < 0.02 and r.ranks[i][1] != r.ranks[i - 1][1]:
			mixed += 1
	T.eq(mixed, 0, "no two ranks in one step")


func test_a_deep_block_fires_all_the_time_and_a_thin_one_in_bursts() -> void:
	var quiet := { }
	for width: int in [10, 40]:
		var r := shots(battle(40, width), 27.0)
		quiet[width] = Array(r.per).count(0)
		T.ok(r.ranks.size() >= 60, "%d files: %d shots" % [width, r.ranks.size()])
	T.ok(quiet[10] < quiet[40], "seconds without a shot: four ranks %d, one rank %d" % [quiet[10], quiet[40]])


func test_wet_powder() -> void:
	T.eq(shots(battle(40, 10), 27.0).misfires, 0, "none in clear weather")
	var s := battle(80, 20, "rain")
	var u: SimUnit = s.units.filter(func(x: SimUnit) -> bool: return x.key == "musketeer")[0]
	var d: Dictionary = GameData.UNITS.musketeer
	var dry: SimUnit = battle(1, 1).units.filter(func(x: SimUnit) -> bool: return x.key == "musketeer")[0]
	T.near(u.reach, dry.reach, 0.01, "as far as in the dry")
	T.near(u.dmg, dry.dmg, 0.01, "as hard as in the dry")
	T.near(u.attack_time, dry.attack_time * 1.15, 0.01, "a little slower to load")
	T.ok(d.powder, "a gun")
	var r := shots(s, 40.0)
	var share: float = r.misfires / float(r.misfires + r.ranks.size())
	T.ok(share > 0.04 and share < 0.17, "about one in ten misfires (%.2f)" % share)


## The shot's event goes through the view and starts the kneeling reload; one regiment's shots make one bank of smoke.
func test_the_view_shows_the_reload() -> void:
	var s := battle(40, 10)
	var view := BattleView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.setup(s, [Color.BLUE, Color.RED] as Array[Color])
	var seen := false
	while s.time < 40.0 and not seen:
		s.step()
		view.noises.clear()
		view.sync(1.0, BattleSim.STEP, s.events)
		for e in s.events:
			if e.kind == "hit" and e.ranged and s.units[e.attacker].side == 0:
				seen = true
				T.eq(view.renderer._slots[e.attacker].once, "musket", "he reloads")
		if seen:
			var guns := view.noises.filter(func(n: Dictionary) -> bool: return n.clip in ["musket", "volley"])
			T.eq(guns.size(), 1, "one sound for the regiment's shots of one step")
	T.ok(seen, "somebody shot")
	view.free()


## One thrower or rider at `at` against dead men who stand still, with `own` swordsmen beside the target.
func duel(key: String, dist: float, own := 0) -> BattleSim:
	var st := BattleSetup.new()
	st.seed = 4
	st.arena = Rect2(0, 0, 300, 200)
	var units := { }
	units[key] = 1
	if own > 0:
		units["swordbearer"] = own
	st.sides = [
		{ faction = "humans", controller = "human", hero = "", units = units, at = Vector2(100, 100) },
		{ faction = "dead", controller = "human", hero = "", units = { ossuary_guard = 5 }, at = Vector2(140, 100) },
	]
	var s := BattleSim.new(st)
	var k := 0
	for u in s.units:
		u.speed = 0.0
		if u.side == 1:
			u.hp = 1e6
			u.pos = Vector2(100.0 + dist, 100.0 + k * 1.1)
			k += 1
		elif u.key == key:
			u.pos = Vector2(100, 100)
	for u in s.units:
		if u.side == 0 and u.key != key:
			u.pos = Vector2(100.0 + dist - 1.6, 100.0)
			u.dmg = 0.0
	return s


func test_a_grenade_bursts_among_them_and_is_held_from_own_men() -> void:
	var s := duel("grenadier", 18.0)
	var bursts := 0
	while s.time < 10.0 and bursts == 0:
		s.step()
		bursts += s.events.filter(func(e: Dictionary) -> bool: return e.kind == "burst").size()
	T.eq(bursts, 1, "it bursts")
	T.ok(s.units.filter(func(u: SimUnit) -> bool: return u.side == 1 and u.hp < 1e6).size() >= 2, "more than the one it was thrown at is hurt")
	s = duel("grenadier", 18.0, 1)
	while s.time < 10.0:
		s.step()
		for e in s.events:
			T.ok(e.kind != "burst", "never thrown onto his own man")


func test_a_pistol_loses_force_with_distance() -> void:
	var lost := []
	for dist: float in [7.0, 24.0]:
		var s := duel("pistoleer", dist)
		var hurt := 0.0
		while s.time < 8.0 and hurt == 0.0:
			s.step()
			for u in s.units:
				if u.side == 1:
					hurt = maxf(hurt, 1e6 - u.hp)
		lost.append(hurt)
	T.ok(lost[1] > 0.0 and lost[1] < lost[0] * 0.8, "close %.1f, far %.1f" % lost)


func test_an_engineer_mends_the_machine_or_throws() -> void:
	var s := duel("engineer", 18.0)
	var got := { }
	while s.time < 12.0:
		s.step()
		for e in s.events:
			if e.kind == "spell":
				got[e.spell] = true
	T.eq(got.keys(), ["hand_grenade"], "nothing to mend: he throws")
	var st := BattleSetup.new()
	st.arena = Rect2(0, 0, 300, 200)
	st.sides = [
		{ faction = "humans", controller = "human", hero = "", units = { engineer = 1, ribauldequin = 1, musketeer = 1 }, at = Vector2(100, 100) },
		{ faction = "dead", controller = "human", hero = "", units = { ossuary_guard = 1 }, at = Vector2(260, 100) },
	]
	s = BattleSim.new(st)
	var by := { }
	for u in s.units:
		by[u.key] = u
		u.speed = 0.0
	by.ribauldequin.pos = by.engineer.pos + Vector2(8, 0)
	by.ribauldequin.hp *= 0.5
	by.musketeer.hp *= 0.5
	var cart_hp: float = by.ribauldequin.hp
	var man_hp: float = by.musketeer.hp
	while s.time < 12.0:
		s.step()
	T.ok(by.ribauldequin.hp > cart_hp, "the cart is mended")
	T.near(by.musketeer.hp, man_hp, 0.001, "no man is")


func test_the_powder_master_hastens_guns_only() -> void:
	var st := BattleSetup.new()
	st.arena = Rect2(0, 0, 300, 200)
	st.sides = [
		{ faction = "humans", controller = "human", hero = "", units = { powder_master = 1, ribauldequin = 1, musketeer = 1, swordbearer = 1 }, at = Vector2(100, 100) },
		{ faction = "dead", controller = "human", hero = "", units = { ossuary_guard = 1 }, at = Vector2(200, 100) },
	]
	var s := BattleSim.new(st)
	for u in s.units:
		u.speed = 0.0
		if u.side == 0:
			u.pos = Vector2(100, 96 + u.id * 3)
	while s.time < 12.0:
		s.step()
		if s.events.any(func(e: Dictionary) -> bool: return e.kind == "spell"):
			break
	for u in s.units:
		if u.side == 0:
			T.eq(u.fx.has("quick_match"), u.powder, "%s" % u.key)


## The Master of Engines: his ability reaches guns and machines and nobody else; the Captain-General's reaches men, no machine.
func test_the_heroes_abilities_reach_their_own() -> void:
	for hero: String in ["engine_master", "captain_general"]:
		var st := Presets.make("crown", 1)
		st.sides[0].hero = hero
		st.sides[0].units = { ribauldequin = 1, musketeer = 10, pikeman = 10 }
		var s := BattleSim.new(st)
		for u in s.units:
			if u.side == 0:
				u.pos = s.sides[0].hero.pos + Vector2(1, 1)
		T.ok(s.use_ability(0), hero + " uses it")
		var effect: String = GameData.ABILITIES[GameData.UNITS[hero].abilities[0]].effect
		var got := { }
		for u in s.units:
			if u.side == 0 and u.fx.has(effect):
				got[u.key] = true
		var want := ["musketeer", "ribauldequin"] if hero == "engine_master" else ["captain_general", "musketeer", "pikeman"]
		var keys := got.keys()
		keys.sort()
		T.eq(keys, want, hero + "'s reaches")
