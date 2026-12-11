extends RefCounted
## The siege on the campaign map's side panel: the siege mark on the map, food / ladders / turns as icon chips, the
## Assault and Sally out buttons (shown for whichever faction a person controls and whose turn it is), and the owner's
## 2026-11-16 ask: the panel's buildings and troops are pictures, not text (Task 11: building drawings with "level / max"
## beside them, troops as compact unit cards, words and headings over the parts).

const SCREEN := Rect2(0, 0, 1280, 800)
const TOWN := 3 # Duskhallow: the Dead's walled town; the Humans' army (id 0) starts three steps away at node 9
const HOME := 0 # Harrowgate, the Humans' walled city; the Dead's army can be put on node 4 to besiege it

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
	m.open(c)
	return m


## The Humans' army besieges Duskhallow.
func _besieging() -> Campaign:
	var c := Campaign.create(1)
	c.state.armies[0].cell = c.node_cell(9)
	c.move_to_node(0, TOWN)
	return c


## A Dead army of 300 besieges Harrowgate (the Humans' own city), the Humans' turn.
func _besieged() -> Campaign:
	var c := Campaign.create(1)
	var id := c.add_army(1, 4, { swarm = 300 })
	c.state.armies[c.army_index(id)].points = CampaignData.ARMY_POINTS * 10.0
	c.move_to_node(id, HOME)
	return c


func _focus(m: MapScreen, node: int) -> void:
	m.focus_node(node)
	await tree.process_frame


func _chip_text(m: MapScreen, chip: String) -> String:
	var n := m.find_child(chip, true, false)
	return "" if n == null else (n.find_child("Count", true, false) as Label).text


func _widgets(root: Node, out: Array[Control] = []) -> Array[Control]:
	for ch in root.get_children():
		if (ch is Label or ch is Button) and (ch as Control).is_visible_in_tree():
			out.append(ch)
		_widgets(ch, out)
	return out


func test_a_besieged_city_shows_the_siege_mark() -> void:
	var c := _besieging()
	var m := _map(c)
	T.eq(m.sieged_nodes(), [TOWN], "only the besieged city carries the mark")
	var quiet := _map(Campaign.create(1))
	T.eq(quiet.sieged_nodes(), [] as Array[int], "no mark without a siege")


func test_the_besieger_sees_food_ladders_and_assault() -> void:
	var c := _besieging()
	var m := _map(c)
	await _focus(m, TOWN)
	T.eq(_chip_text(m, "Food"), str(CampaignData.FOOD.town), "food left, as a number")
	T.eq(
		_chip_text(m, "Ladders"),
		"0 / %d" % CampaignData.LADDERS_TO_ASSAULT,
		"ladders built and needed",
	)
	T.eq(_chip_text(m, "Turns"), "0", "turns of siege")
	var b := m.assault_button()
	T.ok(b.is_visible_in_tree(), "Assault shows for the besieger")
	T.ok(b.disabled, "disabled below the ladders needed")
	T.ok(not m.sally_button().is_visible_in_tree(), "no Sally out for the besieger")
	c.state.cities[TOWN].siege.ladder_points = CampaignData.LADDER_COST * CampaignData.LADDERS_TO_ASSAULT
	m.refresh()
	T.ok(not b.disabled, "enabled at the ladders needed")
	T.eq(_chip_text(m, "Ladders"), "2 / 2", "two built")
	b.pressed.emit()
	T.eq(c.state.pending_battle.get("kind"), "siege", "Assault storms the city")


func test_a_charger_lets_the_besieger_assault_at_once() -> void:
	var c := _besieging()
	c.state.armies[0].regiments = c.state.new_regiments({ charger = 5 })
	var m := _map(c)
	await _focus(m, TOWN)
	T.ok(not m.assault_button().disabled, "an army that breaks walls may assault with no ladders")


func test_starving_shows_zero_food() -> void:
	var c := _besieging()
	c.state.cities[TOWN].food = 0
	var m := _map(c)
	await _focus(m, TOWN)
	T.eq(_chip_text(m, "Food"), "0", "no food")
	T.ok(
		(m.find_child("Food", true, false) as Control).tooltip_text.contains("Starving"),
		"the tooltip says so",
	)


func test_the_besieged_owner_sees_sally_out_not_assault() -> void:
	var c := _besieged()
	var m := _map(c)
	await _focus(m, HOME)
	var b := m.sally_button()
	T.ok(b.is_visible_in_tree() and not b.disabled, "Sally out for the city's owner")
	T.ok(not m.assault_button().is_visible_in_tree(), "no Assault for the defender")
	T.eq(
		_chip_text(m, "Food"),
		str(CampaignData.FOOD[c.state.cities[HOME].size]),
		"its food shows too",
	)
	b.pressed.emit()
	T.ok(c.state.pending_battle.get("sally", false), "Sally out starts a sally")
	T.ok(not b.is_visible_in_tree() or b.disabled, "no second sally")


func test_no_siege_buttons_without_a_siege() -> void:
	var m := _map(Campaign.create(1))
	await _focus(m, HOME)
	T.ok(not m.assault_button().is_visible_in_tree(), "no Assault")
	T.ok(not m.sally_button().is_visible_in_tree(), "no Sally out")


func test_the_next_step_box_explains_the_siege() -> void:
	var c := _besieging()
	var m := _map(c)
	m.select_army(0)
	T.ok(m.next_text().contains("Besieging Duskhallow"), "besieger: " + m.next_text())
	var d := _besieged()
	var n := _map(d)
	T.ok(n.next_text().contains("Harrowgate"), "defender is told: " + n.next_text())


func test_buildings_and_troops_are_pictures_not_text() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	await _focus(m, HOME)
	var buildings := m.find_child("Buildings", true, false)
	T.ok(buildings != null, "a row of buildings")
	T.eq(buildings.get_child_count(), CampaignData.BUILDINGS.size(), "one cell per building")
	for cell in buildings.get_children():
		T.ok(cell.find_child("Picture", true, false) is TextureRect, "a building picture")
		T.ok((cell.find_child("Level", true, false) as Label).text.contains(" / "), "level of max")
		T.ok(cell.tooltip_text != "", "the words are in the tooltip")
	var garrison := m.find_child("Garrison", true, false)
	T.ok(garrison != null and garrison.get_child_count() > 0, "a row of troops")
	for card in garrison.get_children():
		T.ok(card is UnitCard, "a unit card")
		T.ok(int((card.find_child("Count", true, false) as Label).text) > 0, "with a count")
	for w in _widgets(m):
		if w is Label:
			var t: String = (w as Label).text
			T.ok(not t.contains("Buildings:") and not t.contains("Garrison:"), "no text list: " + t)


func test_the_army_on_the_node_shows_its_troops_as_icons() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	await _focus(m, HOME)
	var army := m.find_child("Army%d" % c.state.armies[0].id, true, false)
	T.ok(army != null, "the own army has a row")
	var chips := army.find_children("Count", "Label", true, false)
	T.ok(chips.size() >= 2, "its troop types are chips")


func test_the_panel_shows_the_nodes_ground_as_a_glyph_and_a_word() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	for n in CampaignData.MAP.nodes.size():
		await _focus(m, n)
		var ground: Dictionary = CampaignData.GROUND[m.ground_key(c.node_cell(n))]
		var chip := m.find_child("Ground", true, false)
		T.ok(chip != null and chip.visible, "node %d shows its ground" % n)
		T.eq(chip.tooltip_text, ground.name, "the name is the tooltip")
		T.ok(chip.find_child("Icon", true, false) is Ink.Symbol, "a glyph")
		var words := chip.find_children("*", "Label", true, false)
		T.eq(words.size(), 1, "one word: the ground")
		T.eq((words[0] as Label).text, "Ground: " + ground.name, "the ground is named")
	for k in ["plain", "hills", "forest", "marsh", "river"]:
		T.ok(InkIcons.has(k), "glyph " + k)


func test_every_unit_has_an_icon() -> void:
	for key: String in GameData.UNITS:
		var u: Dictionary = GameData.UNITS[key]
		if u.cls == "structure":
			continue
		T.ok(InkIcons.has(u.get("icon", "")), "unit '%s' has a drawn icon" % key)
	for k in ["food", "ladder", "banner", "march"]:
		T.ok(InkIcons.has(k), "symbol " + k)


func test_the_siege_panel_is_readable_and_on_screen() -> void:
	for case: Array in [[_besieging(), TOWN], [_besieged(), HOME]]:
		var m := _map(case[0])
		await _focus(m, case[1])
		var seen := 0
		var panel: Control = m.find_child("Panel", true, false)
		var scroll := _first_scroll(panel)
		for w in _widgets(m):
			seen += 1
			T.ok(w.get_theme_font_size(&"font_size") >= 18, "font size of '%s'" % w.get("text"))
			if not scroll.is_ancestor_of(w): # what is in the list scrolls and may lie below the screen
				T.ok(SCREEN.encloses(w.get_global_rect()), "'%s' on screen" % w.get("text"))
		T.ok(seen > 0, "has text")
		for w in _widgets(panel):
			var r := w.get_global_rect()
			T.ok(
				r.position.x >= MapScreen.PANEL_RECT.position.x
				and r.end.x <= MapScreen.PANEL_RECT.end.x,
				"'%s' inside the panel's width: %s" % [w.get("text"), r],
			)
			if not scroll.is_ancestor_of(w): # what is in the list scrolls; the rest stays in the panel
				T.ok(
					MapScreen.PANEL_RECT.encloses(r),
					"'%s' inside the panel: %s" % [w.get("text"), r],
				)
		T.ok(MapScreen.PANEL_RECT.encloses(scroll.get_global_rect()), "the list is inside the panel")


func _first_scroll(root: Node) -> Control:
	for ch in root.get_children():
		if ch is ScrollContainer:
			return ch
		var f := _first_scroll(ch)
		if f != null:
			return f
	return null


func test_a_river_cell_names_its_ground_in_the_panel() -> void:
	var c := Campaign.from_state(Campaign.generated(5, "medium", "humans", 3))
	var m := _map(c)
	var cell := Vector2i.ZERO
	var found := false
	for y in c.grid.size.y:
		for x in c.grid.size.x:
			if c.grid.has(Vector2i(x, y), MapGrid.RIVER):
				cell = Vector2i(x, y)
				found = true
				break
		if found:
			break
	T.ok(found, "the generated map has a river cell")
	m.focus_on_cell(cell)
	var chip := m.find_child("Ground", true, false)
	T.eq(chip.tooltip_text, "River", "the chip reads River")
	T.ok(InkIcons.has("river"), "a river glyph")


func test_leave_siege_confirm() -> void:
	var c := _besieging()
	c.state.armies[0].points = CampaignData.ARMY_POINTS * 10.0
	c.siege_of(TOWN).ladder_points = CampaignData.LADDER_COST
	var m := _map(c)
	m.selected = 0
	m._activate(9)
	T.ok(m.confirm_open, "moving the only besieger off asks")
	T.eq(c.state.armies[0].cell, c.node_cell(TOWN), "nothing moved yet")
	m._no.pressed.emit()
	T.ok(not m.confirm_open, "Stay closes it")
	T.eq(c.state.armies[0].cell, c.node_cell(TOWN), "the army stays")
	T.ok(not c.siege_of(TOWN).is_empty(), "the siege goes on")
	m.selected = 0
	m._activate(9)
	m._yes.pressed.emit()
	T.eq(c.state.armies[0].cell, c.node_cell(9), "Leave marches")
	T.ok(c.siege_of(TOWN).is_empty(), "the siege and its ladders are gone")


func test_a_second_besieger_staying_asks_nothing() -> void:
	var c := _besieging()
	var id := c.add_army(0, 9, { swarm = 20 })
	c.move_to_node(id, TOWN)
	T.eq(c.siege_of(TOWN).armies.size(), 2, "setup: two besiegers")
	c.state.armies[0].points = CampaignData.ARMY_POINTS * 10.0
	var m := _map(c)
	m.selected = 0
	m._activate(9)
	T.ok(not m.confirm_open, "no confirm")
	T.eq(c.state.armies[0].cell, c.node_cell(9), "it left")
	T.ok(not c.siege_of(TOWN).is_empty(), "the siege goes on")


func test_ladder_chip_tooltip_and_eta_text() -> void:
	var c := _besieging()
	var m := _map(c)
	await _focus(m, TOWN)
	var tip := (m.find_child("Ladders", true, false) as Control).tooltip_text
	T.ok(tip.contains("per turn") and tip.contains("next in"), "the tooltip says how fast: " + tip)
	T.ok(m.ladder_eta_text(TOWN).contains("per turn"), "the siege line text")
