extends RefCounted
## Phase C Task 7: the battle top bar (ui/top_bar.gd): both faction names (display names, not keys) with their living
## counts, a balance bar whose share is the living ratio, time, Captain, war cry, selection count and the siege line.

var tree: SceneTree
var vp: SubViewport


func needs_tree() -> bool:
	return true


func setup() -> void:
	Controls.ensure()
	vp = SubViewport.new()
	vp.size = Vector2i(1280, 800)
	tree.root.add_child(vp)


func teardown() -> void:
	vp.free()


func start(preset: String) -> Battle:
	var b: Battle = load("res://game/battle.tscn").instantiate()
	vp.add_child(b)
	b.start(Presets.make(preset, 1))
	b._deploy_done()
	b.hud.refresh(1.0)
	return b


func living(b: Battle, side: int) -> int:
	var n := 0
	for u in b.sim.units:
		if u.side == side and not u.dead and not u.structure:
			n += 1
	return n


func test_names_and_counts() -> void:
	var b := start("skirmish")
	var s: String = b.hud.status_text()
	for i in b.sim.sides.size():
		var f: String = b.sim.sides[i].faction
		T.ok(s.contains(GameData.FACTIONS[f].name), "shows the name of " + f)
		T.ok(not s.contains(f.capitalize() + " "), "not the key " + f)
		T.eq(b.hud.top_bar.count_text(i), str(living(b, i)), "living count of side %d" % i)
	for want in ["Captain", "ready"]:
		T.ok(s.contains(want), "bar has " + want)
	b.sim.sides[b.human].hero.key = "veil_mother" # playtest round 3: every hero was "Captain" here
	b.hud.refresh(1.0)
	T.ok(b.hud.status_text().contains(GameData.UNITS.veil_mother.name), "another hero by its own name")


func test_balance_share_is_the_living_ratio() -> void:
	var b := start("skirmish")
	var a := living(b, 0)
	var c := living(b, 1)
	T.ok(is_equal_approx(b.hud.top_bar.share(0), float(a) / (a + c)), "share = living ratio")
	var killed := 0
	for u in b.sim.units:
		if u.side == 1 and not u.dead and not u.structure and killed < c / 2:
			u.dead = true
			killed += 1
	b.hud.refresh(1.0)
	var a2 := living(b, 0)
	var c2 := living(b, 1)
	T.eq(c2, c - killed, "units fell")
	T.ok(is_equal_approx(b.hud.top_bar.share(0), float(a2) / (a2 + c2)), "share follows the fallen")


func test_selection_count_and_war_cry() -> void:
	var b := start("skirmish")
	b.select_units([] as Array[int])
	b.hud.refresh(1.0)
	T.ok(not b.hud.top_bar.selection_visible(), "nothing selected: no count")
	b.select_group("all")
	b.hud.refresh(1.0)
	T.ok(b.hud.top_bar.selection_visible(), "selection count shown")
	T.eq(b.hud.top_bar.selection_text(), str(b.selection.size()), "count = selection")
	b.sim.sides[b.human].ability_waits = [12.0]
	b.hud.refresh(1.0)
	T.ok(b.hud.status_text().contains("12 s"), "war cry seconds shown")


func test_siege_line_in_the_bar() -> void:
	var b := start("siege")
	T.ok(b.hud.status_text().contains("Time left 15:00"), "siege line: " + b.hud.status_text())
	var f := start("skirmish")
	T.ok(not f.hud.status_text().contains("Time left"), "no siege line in a field battle")


func test_the_weather_shows_when_not_clear() -> void:
	var b := start("skirmish")
	T.ok(not b.hud.top_bar.text().contains("Rain"), "clear: no weather word")
	b.free()
	var st := Presets.make("skirmish", 1)
	st.weather = "rain"
	var r: Battle = load("res://game/battle.tscn").instantiate()
	vp.add_child(r)
	r.start(st)
	r._deploy_done()
	r.hud.refresh(1.0)
	T.ok(r.hud.top_bar.text().contains("Rain"), "rain: its name in the bar")
	T.ok(r.view.weather_fx.rain != null, "the battle dressed itself in rain")
	T.eq(r.audio.weather_loops(), ["rain_loop"], "and plays the rain")
