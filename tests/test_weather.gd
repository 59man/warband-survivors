extends RefCounted
## Phase 10 Part 3 Task 1: the battle rules of weather (GameData.WEATHER, BattleSim.apply_weather, AutoResolve, the stall time).


func _setup(units: Array, weather := "clear") -> BattleSetup:
	var st := BattleSetup.new()
	st.seed = 5
	var a := { }
	var b := { }
	for k: String in units:
		a[k] = 1
	st.sides = [
		{ faction = "humans", controller = "ai", hero = "", units = a, at = Vector2(-60, 0) },
		{ faction = "dead", controller = "ai", hero = "", units = b, at = Vector2(60, 0) },
	]
	if weather != "clear":
		st.weather = weather
	return st


func _unit(s: BattleSim, key: String) -> SimUnit:
	for u in s.units:
		if u.key == key:
			return u
	return null


func _clear_of(key: String) -> SimUnit:
	return _unit(BattleSim.new(_setup([key])), key)


func test_rain_cuts_shooters() -> void:
	var c := _clear_of("archer")
	var u := _unit(BattleSim.new(_setup(["archer"], "rain")), "archer")
	T.near(u.reach, c.reach * 0.88, 0.001, "reach x0.88")
	T.near(u.dmg, c.dmg * 0.88, 0.001, "damage x0.88")
	T.near(u.speed, c.speed, 0.001, "speed unchanged")


func test_rain_cuts_fire_spells_not_other_spells() -> void:
	for k: String in GameData.UNITS:
		var d: Dictionary = GameData.UNITS[k]
		if not d.has("spell"):
			continue
		var c := _clear_of(k)
		var u := _unit(BattleSim.new(_setup([k], "rain")), k)
		var want: float = 0.85 if GameData.SPELLS[d.spell].kind == "area" else 1.0
		T.near(u.dmg, c.dmg * want, 0.001, "%s's spell power x%.2f" % [k, want])


func test_fog_caps_shooters_and_towers_but_not_engines() -> void:
	var lb := _unit(BattleSim.new(_setup(["longbowman"], "fog")), "longbowman")
	T.ok(_clear_of("longbowman").reach > 55.0, "a longbowman outranges the cap in clear weather")
	T.near(lb.reach, 55.0, 0.001, "longbowman capped at 55")
	var a := _clear_of("archer")
	var af := _unit(BattleSim.new(_setup(["archer"], "fog")), "archer")
	T.near(af.reach, minf(a.reach, 55.0), 0.001, "an archer under the cap keeps it")
	T.near(af.dmg, a.dmg, 0.001, "fog does not soften shots")
	var m := _unit(BattleSim.new(_setup(["mangonel"], "fog")), "mangonel")
	T.near(m.reach, _clear_of("mangonel").reach, 0.001, "a Mangonel keeps its reach")
	var st := _setup([], "fog")
	st.add_city(CityLayouts.TOWN, 1, 1, 3000.0, 2)
	var s := BattleSim.new(st)
	var t := _unit(s, "tower")
	T.ok(t != null and t.reach <= 55.0, "a tower is capped")


func test_storm_slows_riders_and_engines_and_charges() -> void:
	var c := _clear_of("rider")
	var u := _unit(BattleSim.new(_setup(["rider"], "storm")), "rider")
	T.near(u.speed, c.speed * 0.85, 0.001, "rider speed x0.85")
	T.near(u.impact_k, 0.85, 0.001, "impact x0.85")
	T.near(u.dmg, c.dmg, 0.001, "melee damage unchanged")
	var r := _unit(BattleSim.new(_setup(["ram"], "storm")), "ram")
	T.near(r.speed, _clear_of("ram").speed * 0.85, 0.001, "engine speed x0.85")
	var f := _unit(BattleSim.new(_setup(["spearman"], "storm")), "spearman")
	T.near(f.speed, _clear_of("spearman").speed, 0.001, "foot speed unchanged")


func test_unknown_weather_is_clear() -> void:
	T.eq(GameData.weather("nonsense"), GameData.WEATHER.clear, "unknown = clear")
	var c := _clear_of("archer")
	var u := _unit(BattleSim.new(_setup(["archer"], "nonsense")), "archer")
	T.near(u.reach, c.reach, 0.0001, "reach")
	T.near(u.dmg, c.dmg, 0.0001, "dmg")


## Clear weather changes nothing: a seeded battle ends the same with the weather set to "clear" as without touching it.
func test_clear_leaves_a_seeded_battle_unchanged() -> void:
	var out: Array = []
	for explicit in [false, true]:
		var st := Presets.make("mirror", 3, 0.3, "town", 2, false)
		if explicit:
			st.weather = "clear"
		for d in st.sides:
			d.controller = "ai"
		var s := BattleSim.new(st)
		while not s.over() and s.time < 90.0:
			s.step()
		var alive := 0
		var hp := 0.0
		for u in s.units:
			if not u.dead:
				alive += 1
				hp += u.hp
		out.append([alive, snappedf(hp, 0.0001), s.time, s.result().winner])
	T.eq(out[0], out[1], "same battle with weather = clear")


func test_the_computer_waits_longer_in_fog() -> void:
	T.near(GameData.weather("fog").ai_stall_mult, 1.25, 0.0001, "fog x1.25")
	var s := BattleSim.new(_setup(["archer"], "fog"))
	T.near(s.weather.ai_stall_mult, 1.25, 0.0001, "the sim carries the block")


func test_auto_resolve_follows_the_weather() -> void:
	var units := { archer = 30, hunter = 10, spearman = 10 }
	var clear := _auto(units, "clear")
	T.near(_auto(units, "clear"), clear, 0.0001, "clear is the base")
	T.ok(_auto(units, "rain") < clear, "rain lowers an archer army's strength")
	T.ok(_auto(units, "fog") < clear, "fog lowers it too")
	var foot := { spearman = 40 }
	T.near(_auto(foot, "rain"), _auto(foot, "clear"), 0.0001, "rain does not touch spearmen")
	var riders := { rider = 20, spearman = 10 }
	T.ok(_auto(riders, "storm") < _auto(riders, "clear"), "storm lowers riders")
	T.near(_auto(riders, "rain"), _auto(riders, "clear"), 0.0001, "rain does not touch riders")


func _auto(units: Dictionary, weather: String) -> float:
	var st := BattleSetup.new()
	st.sides = [
		{ faction = "humans", hero = "", units = units },
		{ faction = "dead", hero = "", units = { spearman = 10 } },
	]
	st.weather = weather
	return AutoResolve.side_strength(st, 0)


func test_help_lists_the_weathers_from_data() -> void:
	var text := BattleHud.help_text()
	for k: String in GameData.WEATHER:
		if k != "clear":
			T.ok(text.replace("\n", " ").contains(GameData.WEATHER[k].desc), "help names %s" % k)
