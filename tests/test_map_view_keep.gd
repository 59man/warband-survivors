extends RefCounted
## Part 2 review finding 6 and the map-screen nits: the red-ink marks and the pips are worked out once per state change
## (refresh), a reopened map keeps the person's view, a map feature of a ground kind with no picture does not crash, and a
## shared pin shows the pips of the strongest army under it. Medium map, seed 5, three factions.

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


func _made() -> Campaign:
	return Campaign.from_state(Campaign.generated(5, "medium", "humans", 3))


func _open(c: Campaign) -> MapScreen:
	var m := MapScreen.new()
	vp.add_child(m)
	m.open(c)
	return m


func test_marks_and_pips_come_from_refresh() -> void:
	var c := _made()
	var home: int = c.state.factions[0].home
	var m := _open(c)
	T.eq(m.attack_arrows().size(), 0, "no foe marches on turn 1")
	var foe: Dictionary = c.state.armies[c.army_index(c.add_army(1, 0, { spearman = 100 }))]
	for n in c.map().nodes.size(): # a foe on a place with a road home, so it marches on the city
		var cells := c.grid.path(c.node_cell(n), c.node_cell(home))
		if c.node_cell(n) != c.node_cell(home) and not cells.is_empty():
			foe.cell = c.node_cell(n)
			break
	foe.target = c.node_cell(home)
	c.state.add_army({ faction = 0, cell = foe.cell, units = { spearman = 100 } }) # a viewer in range: faction 0 sees the foe
	T.eq(m.attack_arrows().size(), 0, "a drawn mark is the one worked out at the last refresh, not searched again")
	m.refresh()
	T.eq(m.attack_arrows().size(), 1, "refresh works the new one out")
	T.eq(m.pips_of(foe.id), c.strength_pips(foe.id), "and the pips are the campaign's")


func test_reopen_keeps_the_view() -> void:
	var c := _made()
	var m := _open(c)
	var home: int = c.state.factions[0].home
	var first := m.node_pos(home) # the first open centres on the home (as far as the frame's edges allow)
	m.pan_by(Vector2(-90, -40))
	var at := m.node_pos(home)
	T.ok(at != first, "the pan moved the map")
	m.open(c)
	T.eq(m.node_pos(home), at, "opening it again (after a battle) keeps the panned view")
	var m2 := _open(_made())
	T.eq(m2.node_pos(home), first, "another campaign centres again")


func test_unknown_feature_ground_is_skipped() -> void:
	var c := _made()
	c.state.map.features.append({ ground = "swamp", at = Vector2(500, 300), radius = 80.0 })
	var m := _open(c) # a crash here is a script error, which the runner counts as a failure
	T.ok(m.node_buttons.size() > 0, "the map opens")


func test_shared_pin_shows_the_strongest_pips() -> void:
	var c := _made()
	var n := 0
	var ids: Array[int] = []
	for i in MapScreen.RING_MAX + 1:
		ids.append(c.add_army(1, n, { spearman = 10 if i == 0 else 30 }))
	ids.append(c.add_army(1, n, { spearman = 2000 }))
	var m := _open(c)
	var strongest := ids[ids.size() - 1]
	T.ok(m.pips_of(strongest) > m.pips_of(ids[0]), "the armies differ in pips")
	for id in ids:
		T.eq(m.pin_pips(id), m.pips_of(strongest), "every army of the stack shows the strongest's pips")
	T.eq(m.pin_pips(c.state.armies[0].id), m.pips_of(c.state.armies[0].id), "an army with its own pin shows its own")
