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


## Phase 10 Part 3 Task 2: the look (WeatherFx), built on a bare sun and environment (in the tree: the rain reads the camera).
func _dressed(kind: String) -> Array:
	var tree: SceneTree = Engine.get_main_loop()
	var env := Environment.new()
	env.sky = Sky.new()
	env.sky.sky_material = ProceduralSkyMaterial.new()
	var sun := DirectionalLight3D.new()
	var cam := Camera3D.new()
	cam.look_at_from_position(Vector3(0, 30, 30), Vector3.ZERO)
	var fx := WeatherFx.new()
	for n: Node in [fx, sun, cam]:
		tree.root.add_child(n)
	fx.setup(kind, env, sun, cam)
	return [fx, env, sun, cam]


func test_clear_adds_nothing_and_changes_nothing() -> void:
	var fresh_env := Environment.new()
	var fresh_sun := DirectionalLight3D.new()
	var fresh_energy := fresh_sun.light_energy
	fresh_sun.free()
	var d := _dressed("clear")
	T.eq(d[0].get_child_count(), 0, "no node")
	T.eq(d[1].fog_density, fresh_env.fog_density, "fog density unchanged")
	T.ok(not d[1].fog_enabled, "no fog")
	T.eq(d[1].ambient_light_energy, fresh_env.ambient_light_energy, "ambient unchanged")
	T.eq(d[2].light_energy, fresh_energy, "sun unchanged")
	T.ok(d[0].rain == null and d[0].until_flash < 0.0, "no rain, no lightning")
	for n: Node in [d[0], d[2], d[3]]:
		n.free()


func test_each_weather_builds_its_look_from_data() -> void:
	for k: String in ["rain", "fog", "storm"]:
		var look: Dictionary = GameData.WEATHER[k].look
		var d := _dressed(k)
		var fx: WeatherFx = d[0]
		T.eq(fx.rain != null, look.rain > 0, "%s: rain node iff the data has rain" % k)
		T.eq(fx.until_flash >= 0.0, look.lightning, "%s: lightning iff the data says so" % k)
		T.near(d[1].fog_density, look.fog_density, 0.00001, "%s: fog density" % k)
		T.ok(d[1].fog_enabled, "%s: depth fog on" % k)
		T.ok(d[2].light_energy < 1.0, "%s: darker sun" % k)
		for n: Node in [fx, d[2], d[3]]:
			n.free()
	var foggy := _dressed("fog") # playtest round 3: the camera's own height put half the fog over the men it looked at
	T.eq(foggy[1].fog_mode, Environment.FOG_MODE_DEPTH, "fog begins at a distance")
	for n: Node in [foggy[0], foggy[2], foggy[3]]:
		n.free()
	var storm := _dressed("storm")
	T.ok(storm[0].until_flash >= WeatherFx.FLASH_MIN and storm[0].until_flash <= WeatherFx.FLASH_MAX, "first flash in 8 to 20 s")
	T.ok(storm[0].rain.amount > _rain_amount("rain"), "a storm rains harder")
	for n: Node in [storm[0], storm[2], storm[3]]:
		n.free()


func _rain_amount(kind: String) -> int:
	var d := _dressed(kind)
	var n: int = d[0].rain.amount
	for x: Node in [d[0], d[2], d[3]]:
		x.free()
	return n


func test_a_flash_lights_up_then_thunders_then_fades() -> void:
	var d := _dressed("storm")
	var fx: WeatherFx = d[0]
	var calm: float = d[2].light_energy
	var heard: Array[int] = [0]
	fx.thunder.connect(func() -> void: heard[0] += 1)
	fx.flash()
	T.ok(fx.flashing() and d[2].light_energy > calm + 1.0, "the sun blazes")
	fx.tick(WeatherFx.FLASH_TIME + 0.01)
	T.ok(not fx.flashing(), "the flash ends")
	T.near(d[2].light_energy, calm, 0.0001, "the light is back")
	T.eq(heard[0], 0, "no thunder yet")
	fx.tick(WeatherFx.THUNDER_MAX + 0.1)
	T.eq(heard[0], 1, "thunder follows within THUNDER_MAX")
	fx.until_flash = 0.01
	fx.tick(0.02)
	T.eq(fx.flashes, 2, "the timer flashes on its own")
	for n: Node in [fx, d[2], d[3]]:
		n.free()


func test_the_rain_follows_the_camera() -> void:
	var d := _dressed("rain")
	var fx: WeatherFx = d[0]
	fx.tick(0.01)
	T.near(fx.rain.global_position.y, WeatherFx.RAIN_TOP, 0.01, "the box rides above the ground")
	T.ok(absf(fx.rain.global_position.z) < 1.0, "over the ground the camera looks at (the origin)")
	T.ok(fx.rain.local_coords == false, "drops stay in the world")
	T.ok(fx.rain.emission_shape == CPUParticles3D.EMISSION_SHAPE_BOX, "a box of rain")
	for n: Node in [fx, d[2], d[3]]:
		n.free()


func test_the_sim_knows_its_weather_key() -> void:
	T.eq(BattleSim.new(_setup(["spearman"], "fog")).weather_key, "fog", "key kept")
	T.eq(BattleSim.new(_setup(["spearman"])).weather_key, "clear", "clear by default")
