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
