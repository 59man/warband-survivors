extends RefCounted
## Task 11 (UI fix 6), redone for the phase 9 bottom army panel: the panel names the place, shows siege chips and the
## garrison as last seen (fog), troops are compact unit cards, a camp hides its item; the top bar is an iron plate with
## faction, turn, gold and income (and Help); nothing leaves the screen.

const SCREEN := Rect2(0, 0, 1280, 800)
const HOME := 0 # Harrowgate, the Humans' city
const RUIN := 1 # Saint Orrin's Ruin: the longest city name, nobody's
const VELLMOOR := 2 # the Dead's city
const TOWN := 3 # Duskhallow, the Dead's walled town, three steps from the Humans' army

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


func _focus(m: MapScreen, node: int) -> void:
	m.focus_node(node)
	await tree.process_frame


## Sends an army to a map node's cell with a whole turn's points and more (the tests are about what happens on arrival).
func _send(c: Campaign, id: int, node: int) -> Dictionary:
	c.state.armies[c.army_index(id)].points = CampaignData.ARMY_POINTS * 30.0
	return c.move_to_node(id, node)


## Puts the Humans' (faction 0) home city next to `node`'s cell, so the place is in its sight (phase D fog), and tells
## it what it sees there: the panel shows only what the viewer knows.
func _watch(c: Campaign, node: int) -> void:
	c.state.cities[HOME].cell = c.node_cell(node) + Vector2i(1, 0)
	c.update_sight(0)


func _besieging() -> Campaign:
	var c := Campaign.create(1)
	c.state.armies[0].cell = c.node_cell(9)
	_send(c, 0, TOWN)
	return c


func _widgets(root: Node, out: Array[Control] = []) -> Array[Control]:
	for ch in root.get_children():
		if (ch is Label or ch is Button) and (ch as Control).is_visible_in_tree():
			out.append(ch)
		_widgets(ch, out)
	return out


func _words(root: Node) -> String:
	var out: Array[String] = []
	for w in _widgets(root):
		if w is Label:
			out.append((w as Label).text)
	return " ".join(out)


## The army panel (phase 9 UI Task 3) shows a siege's chips (turns, food, ladders) to the besieger and to the
## besieged owner.
func test_the_siege_chips_show_to_both_sides() -> void:
	var m := _map(_besieging())
	await _focus(m, TOWN)
	T.ok(_words(_panel(m)).contains("Duskhallow"), "the town's name: " + _words(_panel(m)))
	for w in ["Turns", "Food", "Ladders"]:
		T.ok(_panel(m)._chips.visible and _panel(m)._chips.find_child(w, false, false) != null, "besieger: the %s chip" % w)
	var d := Campaign.create(1)
	var id := d.add_army(1, 4, { swarm = 300 })
	_send(d, id, HOME)
	var n := _map(d)
	await _focus(n, HOME)
	T.ok(_panel(n)._chips.visible and _panel(n)._chips.find_child("Turns", false, false) != null, "the besieged owner sees it too")


func _panel(m: MapScreen) -> ArmyPanel:
	return m.find_child("ArmyPanel", true, false) as ArmyPanel


## phase E Task 16: the garrison shows a compact card per regiment (two recruit regiments are two cards, men over full on the bar).
func test_the_garrison_has_a_card_per_regiment() -> void:
	var c := Campaign.create(1)
	c.state.cities[0].garrison_regiments = c.state.new_regiments({ recruit = 90 }) # 45 + 45
	var m := _map(c)
	await _focus(m, HOME)
	var cards := _panel(m)._cards.find_children("*", "UnitCard", true, false)
	T.eq(cards.size(), 2, "a card per regiment")
	for card: UnitCard in cards:
		T.eq(card.count, 45, "its own men")
		T.near(card.strength, 45.0 / 60.0, 0.001, "the bar is men over a full regiment")


func test_troops_are_compact_cards() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	m.select_army(c.state.armies[0].id)
	await tree.process_frame
	var cards := _panel(m)._cards.find_children("*", "UnitCard", true, false)
	T.eq(cards.size(), (c.state.armies[0].regiments as Array).size(), "a card per regiment")
	for card: UnitCard in cards:
		T.ok(card.compact, "compact card")
		T.ok(not card.hover_light, "it does nothing on a click, so it does not brighten on hover")
		T.eq(card.size, UnitCard.COMPACT_SIZE, "48 x 64")
		T.ok(card.tooltip_text != "", "with the troop's name in the tooltip")


func test_the_compact_card_fits_four_digits() -> void:
	var card := UnitCard.new()
	card.compact = true
	card.set_troop(GameData.UNITS.spearman.icon, 9999, 1.0, 0, Color.RED)
	vp.add_child(card)
	await tree.process_frame
	T.eq(card.size, UnitCard.COMPACT_SIZE, "still 48 x 64")
	var width := UiTheme.font("bold").get_string_size("9999", HORIZONTAL_ALIGNMENT_LEFT, -1, UnitCard.COUNT_FONT).x
	T.ok(width <= 44.0, "four digits fit the card: %f" % width)
	var plain := UnitCard.new()
	T.eq(plain.custom_minimum_size, UnitCard.SIZE, "the plain card is as before")
	T.ok(plain.hover_light, "other screens' cards still brighten on hover")
	plain.free() # never in the tree: an unfreed card kept unit_card.gd and its caches alive to the exit leak report


func test_top_bar_is_an_iron_plate_with_words_and_help() -> void:
	var c := Campaign.create(1)
	c.state.factions[0].gold = 9999
	var m := _map(c)
	await tree.process_frame
	var bar := m.find_child("TopBar", true, false) as Control
	T.ok(bar != null and bar.find_child("Plate", true, false) is Panel, "an iron plate")
	T.ok(SCREEN.encloses(bar.get_global_rect()), "inside the screen: %s" % bar.get_global_rect())
	var text := m.bar_text()
	for w in ["Lantern", "Turn 1", "9999", "+%d" % (c.income(0) - c.upkeep(0))]:
		T.ok(text.contains(w), "'%s' in '%s'" % [w, text])
	var help := bar.find_child("Help", true, false) as Button
	T.ok(help != null and help.text == "Help", "Help is a plate in the bar")
	for w in _widgets(bar):
		T.ok(bar.get_global_rect().encloses(w.get_global_rect()), "'%s' inside the bar: %s" % [w.get("text"), w.get_global_rect()])
		T.ok(w.get_theme_font_size(&"font_size") >= 18, "text 18 px or more: '%s'" % w.get("text"))
	var helps := _widgets(m).filter(func(w: Control) -> bool: return w is Button and w.text == "Help")
	T.eq(helps.size(), 1, "one Help only")
	help.pressed.emit()
	await tree.process_frame
	T.ok(m._help.visible, "it opens the help")


## Own city, enemy city, army, siege, with 4-digit gold: nothing past the screen edge (what sits in a scrolling list
## only keeps the army panel's width) and End turn stays on screen.
func test_nothing_outside_the_screen() -> void:
	var c := _besieging()
	c.state.factions[0].gold = 9999
	c.add_army(1, 12, { swarm = 663 })
	var m := _map(c)
	var end := m.find_child("EndTurn", true, false) as Control
	var panel := m.find_child("ArmyPanel", true, false) as Control
	var ribbon := m.find_child("Ribbon", true, false) as Control
	for node in [HOME, RUIN, VELLMOOR, TOWN, 12, 5]:
		await _focus(m, node)
		var box := panel.get_global_rect()
		var side := ribbon.get_global_rect()
		T.ok(SCREEN.encloses(end.get_global_rect()), "node %d: End turn on screen" % node)
		T.ok(SCREEN.encloses(box), "node %d: army panel on screen: %s" % [node, box])
		for w in _widgets(m):
			var r := w.get_global_rect()
			if ribbon.is_ancestor_of(w):
				T.ok(r.position.x >= side.position.x and r.end.x <= side.end.x and SCREEN.encloses(side), "node %d: '%s' inside the ribbon's width: %s" % [node, w.get("text"), r])
			elif _in_scroll(w): # the list scrolls: only its width is held
				T.ok(r.position.x >= box.position.x and r.end.x <= box.end.x, "node %d: '%s' inside the panel's width: %s" % [node, w.get("text"), r])
			else:
				T.ok(SCREEN.encloses(r), "node %d: '%s' on screen: %s" % [node, w.get("text"), r])
			T.ok(w.get_theme_font_size(&"font_size") >= 18, "node %d: text 18 px: '%s'" % [node, w.get("text")])


func _in_scroll(w: Node) -> bool:
	var p := w.get_parent()
	while p != null:
		if p is ScrollContainer:
			return true
		p = p.get_parent()
	return false


func test_the_panel_shows_only_what_the_viewer_knows() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	c.state.known_cities[0][VELLMOOR] = c.city_seen(c.state.cities[VELLMOOR])
	var seen := 0
	for n: int in (c.state.known_cities[0][VELLMOOR].garrison as Dictionary).values():
		seen += n
	c.state.cities[VELLMOOR].garrison_regiments.append_array(c.state.new_regiments({ swarm = 2000 }))
	await _focus(m, VELLMOOR)
	var words := _words(_panel(m))
	T.ok(words.contains("about %d" % m._rough(seen)), "another faction's town: its garrison as last seen: " + words)
	T.eq(_panel(m)._cards.find_children("*", "UnitCard", true, false).size(), 0, "never its regiments")
	var live := Regiments.men(c.state.cities[VELLMOOR].garrison_regiments)
	T.ok(not words.contains("about %d" % m._rough(live)), "a garrison grown out of sight is not shown")
	c.state.known_cities[0].erase(VELLMOOR)
	await _focus(m, HOME)
	await _focus(m, VELLMOOR)
	words = _words(_panel(m))
	T.ok(not words.contains("about"), "a town never seen: no garrison: " + words)
	T.ok(not words.contains(c.faction_name(c.state.cities[VELLMOOR].owner)), "and no owner: " + words)


## Fog: a siege between two other factions at a town out of the viewer's sight is not shown.
func test_an_unseen_siege_is_not_shown() -> void:
	var c := Campaign.create(1)
	c.state.known_cities[0][VELLMOOR] = c.city_seen(c.state.cities[VELLMOOR])
	var ct: Dictionary = c.state.cities[VELLMOOR]
	ct.owner = -1 # nobody's town, besieged by faction 1: a siege the Humans take no part in
	var foe := c.add_army(1, VELLMOOR, { swarm = 100 })
	ct.siege = { faction = 1, armies = [foe], turns = 3, ladder_points = 0.0, men = 100 }
	T.ok(not c.sees_cell(0, c.state.cities[VELLMOOR].cell), "setup: the town is out of sight")
	T.ok(not c.siege_of(VELLMOOR).is_empty(), "setup: the town is besieged")
	var m := _map(c)
	await _focus(m, VELLMOOR)
	T.ok(not _panel(m)._chips.visible, "the siege is not shown")


## Phase D Part 2 Task 7: a camp's panel shows its guards and the kinds of loot it guards, and never the item it hides.
func test_camp_panel_hides_item() -> void:
	var c := Campaign.from_state(Campaign.generated(3, "small", "humans", 2))
	var camp := -1
	for i in c.state.camps.size():
		if String(c.state.camps[i].get("loot", { }).get("item", "")) != "":
			camp = i
			break
	T.ok(camp >= 0, "a camp guards an item")
	c.state.known_camps[0][camp] = c.camp_seen(c.state.camps[camp]) # what update_sight stores when the cell is seen
	var item := String(c.state.camps[camp].loot.item)
	var m := _map(c)
	m.focus_on_cell(c.state.camps[camp].cell)
	await tree.process_frame
	var words := _words(_panel(m))
	T.ok(words.contains("Camp"), "named a camp: " + words)
	T.ok(words.contains("Loot:"), "it says what the camp guards: " + words)
	for kind in ["gold", "xp", "item", "recruits"]:
		if c.camp_seen(c.state.camps[camp]).loot_kinds.has(kind):
			T.ok(words.contains(kind), "the %s kind is shown" % kind)
	T.ok(not words.contains(item), "never the item's key: " + words)
	T.ok(not words.contains(GameData.ITEMS[item].name), "never the item's name: " + words)



## BUG-14: the besiege hint is a right click, so the mouse glyph lights its right button.
func test_mouse_glyph_lights_the_right_button() -> void:
	var body := TownPlate.Glyph.mouse_body()
	var lit := TownPlate.Glyph.lit_button()
	T.ok(lit.get_center().x > body.get_center().x, "the lit button is on the right half of the mouse")
	T.ok(body.encloses(lit), "and inside the mouse")
