extends RefCounted
## Phase 9 UI Task 4: an army is drawn as its hero's model (else its faction's base troop) with a men shield; the figure
## never shows smaller than MapView.FIGURE_MIN_PX on screen; each seen town has a plate with its name, garrison, wall and
## towers; the right-click hint shows on the plate of a hovered foe town.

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


func _map(c: Campaign) -> MapScreen:
	var m := MapScreen.new()
	vp.add_child(m)
	m.size = Vector2(1280, 800)
	m.open(c)
	return m


func _foe_town(c: Campaign) -> int:
	for i in c.state.cities.size():
		if c.state.cities[i].owner != c.state.current:
			return i
	return -1


func test_army_model_is_the_hero_else_the_base_troop() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	var a: Dictionary = c.state.armies[0]
	if a.hero != "":
		T.eq(m._army_model(a), a.hero, "the hero's own model")
	var kind := c.faction_kind(a.faction)
	var heroless := a.duplicate()
	heroless.hero = ""
	T.eq(m._army_model(heroless), String(GameData.FACTIONS[kind].recruits[0][0]), "no hero: the faction's base troop")


func test_men_text_exact_for_own_rounded_for_foes() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	var a: Dictionary = c.state.armies[0]
	var n := Regiments.men(a.regiments)
	T.eq(m._men_text(a, a.faction), str(n), "own army: the exact number")
	T.eq(m._men_text(a, a.faction + 1), "~%d" % m._rough(n), "a foe's: rounded as in the army panel, with a tilde")


func test_figure_never_below_min_px() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	var id: int = c.state.armies[0].id
	for d in [60.0, 300.0, 1200.0]:
		m._rig.distance = d
		m._view.update_figures()
		T.ok(m._view.figure_px(id) >= MapView.FIGURE_MIN_PX - 1.0, "distance %s: figure %s px" % [d, m._view.figure_px(id)])


func test_every_seen_town_has_a_plate() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	var own := -1
	for i in c.state.cities.size():
		if c.state.cities[i].owner == c.state.current:
			own = i
			break
	var p := m.town_plate(own)
	T.ok(p != null, "own town has a plate")
	if p != null:
		T.eq(p._name.text, c.map().nodes[c.state.cities[own].node].city, "named for the town")


func test_plate_shows_the_siege_hint_on_a_hovered_foe_town() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	var foe := _foe_town(c)
	var fc: Vector2i = c.state.cities[foe].cell
	c.state.armies[0].cell = fc + Vector2i(1, 0) # beside the town, so its fog lifts
	c.update_sight(c.state.current)
	m.select_army(c.state.armies[0].id)
	m.focus_on_cell(fc)
	var p := m.town_plate(foe)
	T.ok(p != null, "the foe town is seen")
	if p == null:
		return
	T.ok(p.hint_kind == "", "no hint before hovering")
	m.hover_at(m.screen_of(c.state.cities[foe].cell) - Vector2(0.0, MapScreen.TOP_H))
	T.ok(p.hint_kind == "siege", "hint on the hovered foe town")
	m.hover_at(Vector2(-50, -50))
	T.ok(p.hint_kind == "", "gone when the mouse leaves")


## Review fix: a refresh rebuilds the plates; the hovered town keeps its siege hint on the new plate.
func test_siege_hint_survives_a_refresh() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	var foe := _foe_town(c)
	var fc: Vector2i = c.state.cities[foe].cell
	c.state.armies[0].cell = fc + Vector2i(1, 0)
	c.update_sight(c.state.current)
	m.select_army(c.state.armies[0].id)
	m.focus_on_cell(fc)
	m.hover_at(m.screen_of(fc) - Vector2(0.0, MapScreen.TOP_H))
	T.ok(m.town_plate(foe) != null and m.town_plate(foe).hint_kind == "siege", "hint before the refresh")
	m.refresh()
	var p := m.town_plate(foe)
	T.ok(p != null and p.hint_kind == "siege", "hint still on the rebuilt plate")
