extends RefCounted
## Task 11 (UI fix 6): the map's side panel explains itself with words. Small headings group what it shows (Siege,
## Army, Garrison, Buildings), troops are compact unit cards, a building shows "level / max" beside its drawing, the
## top bar is an iron plate with faction, turn, gold and income (and Help); the map fills the freed bottom strip.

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


func test_headings_of_an_own_city() -> void:
	var m := _map(Campaign.create(1))
	await _focus(m, HOME)
	T.eq(m.headings(), PackedStringArray(["Garrison", "Army", "Buildings"]), "own city with its army")
	var c := Campaign.create(1)
	c.state.armies.clear()
	var empty := _map(c)
	await _focus(empty, HOME)
	T.eq(empty.headings(), PackedStringArray(["Garrison", "Buildings"]), "own city, no army")


## Fog: another faction's town (or nobody's) shows its garrison as last seen, never its buildings.
func test_headings_of_an_enemy_city() -> void:
	var c := Campaign.create(1)
	for i in [VELLMOOR, RUIN]:
		c.state.known_cities[0][i] = c.city_seen(c.state.cities[i])
	var m := _map(c)
	await _focus(m, VELLMOOR)
	T.eq(m.headings(), PackedStringArray(["Garrison"]), "an enemy city")
	await _focus(m, RUIN)
	T.eq(m.headings(), PackedStringArray(["Garrison"]), "a city nobody holds")


func test_headings_of_an_army_and_of_a_road() -> void:
	var c := Campaign.create(1)
	c.add_army(1, 12, { swarm = 663 })
	_watch(c, 12)
	var m := _map(c)
	await _focus(m, 12)
	T.eq(m.headings(), PackedStringArray(["Army"]), "another faction's army on a road")
	await _focus(m, 5)
	T.eq(m.headings(), PackedStringArray(), "an empty road has no section")
	m.select_army(c.state.armies[0].id)
	await tree.process_frame
	T.eq(m.headings(), PackedStringArray(["Army"]), "the selected army shows while another place is focused")


## Phase D Part 2 Task 2: every army has a hero, so an army's tooltip is its hero's name and its faction, never the
## faction twice.
func test_army_tooltip_names_the_hero_and_its_faction() -> void:
	var c := Campaign.create(1)
	var first := c.add_army(1, 12, { swarm = 663 })
	var named := c.add_army(1, 12, { swarm = 5 }, "", "Osric Hale")
	_watch(c, 12)
	var m := _map(c)
	await _focus(m, 12)
	var first_tip := (m.find_child("Army%d" % first, true, false).get_child(0) as Control).tooltip_text
	var named_tip := (m.find_child("Army%d" % named, true, false).get_child(0) as Control).tooltip_text
	T.eq(
		first_tip,
		"%s, The Hollow Host army" % c.state.armies[c.army_index(first)].champion.name,
		"its hero's name and its faction",
	)
	T.eq(named_tip, "Osric Hale, The Hollow Host army", "the chosen name and its faction")
	T.ok(not first_tip.begins_with("The Hollow Host"), "the faction is not said twice")


func test_headings_of_a_siege() -> void:
	var m := _map(_besieging())
	await _focus(m, TOWN)
	T.eq(m.headings(), PackedStringArray(["Siege", "Garrison", "Army"]), "the siege comes first, then the garrison and the army")
	var d := Campaign.create(1)
	var id := d.add_army(1, 4, { swarm = 300 })
	_send(d, id, HOME)
	var n := _map(d)
	await _focus(n, HOME)
	T.ok("Siege" in n.headings(), "the besieged owner sees it too: %s" % [n.headings()])


func test_the_panel_says_what_each_thing_is() -> void:
	var m := _map(_besieging())
	await _focus(m, TOWN)
	var words := _words(m.find_child("Panel", true, false))
	for w in ["Duskhallow", "Ground", "Food", "Ladders", "Moves"]:
		T.ok(words.contains(w), "the word '%s' is in the panel: %s" % [w, words])
	T.ok(not words.contains("Garrison:"), "headings, not 'Garrison:' lists")


## phase E Task 16: the garrison shows a compact card per regiment (two recruit regiments are two cards, men over full on the bar).
func test_the_garrison_has_a_card_per_regiment() -> void:
	var c := Campaign.create(1)
	c.state.cities[0].garrison_regiments = c.state.new_regiments({ recruit = 90 }) # 45 + 45
	var m := _map(c)
	await _focus(m, HOME)
	var cards := m.find_child("Garrison", true, false).find_children("*", "UnitCard", true, false)
	T.eq(cards.size(), 2, "a card per regiment")
	for card: UnitCard in cards:
		T.eq(card.count, 45, "its own men")
		T.near(card.strength, 45.0 / 60.0, 0.001, "the bar is men over a full regiment")


func test_troops_are_compact_cards_and_buildings_show_level_of_max() -> void:
	var m := _map(Campaign.create(1))
	await _focus(m, HOME)
	var cards := m.find_child("Panel", true, false).find_children("*", "UnitCard", true, false)
	T.ok(cards.size() >= 4, "garrison and army troops are cards: %d" % cards.size())
	for card: UnitCard in cards:
		T.ok(card.compact, "compact card")
		T.ok(not card.hover_light, "it does nothing on a click, so it does not brighten on hover")
		T.eq(card.size, UnitCard.COMPACT_SIZE, "48 x 64")
		T.ok(card.tooltip_text != "", "with the troop's name in the tooltip")
	var buildings := m.find_child("Buildings", true, false)
	for key: String in CampaignData.BUILDINGS:
		var cell := buildings.find_child(key, true, false)
		var level: int = m.c.state.cities[0].buildings.get(key, 0)
		var label := cell.find_child("Level", true, false) as Label
		T.eq(label.text, "%d / %d" % [level, CampaignData.BUILDINGS[key].levels.size()], "%s level of max" % key)
		T.ok(cell.find_child("Picture", true, false) is TextureRect, "beside its drawing")
		T.eq((cell.find_child("Name", true, false) as Label).text, CampaignData.BUILDINGS[key].name, "%s has its name written" % key)


func test_the_compact_card_fits_four_digits() -> void:
	var card := UnitCard.new()
	card.compact = true
	card.set_troop(GameData.UNITS.spearman.icon, 9999, 1.0, 0, Color.RED)
	vp.add_child(card)
	await tree.process_frame
	T.eq(card.size, UnitCard.COMPACT_SIZE, "still 48 x 64")
	var width := UiTheme.font("bold").get_string_size("9999", HORIZONTAL_ALIGNMENT_LEFT, -1, UnitCard.COUNT_FONT).x
	T.ok(width <= 44.0, "four digits fit the card: %f" % width)
	T.eq(UnitCard.new().custom_minimum_size, UnitCard.SIZE, "the plain card is as before")
	T.ok(UnitCard.new().hover_light, "other screens' cards still brighten on hover")


func test_top_bar_is_an_iron_plate_with_words_and_help() -> void:
	var c := Campaign.create(1)
	c.state.factions[0].gold = 9999
	var m := _map(c)
	await tree.process_frame
	var bar := m.find_child("TopBar", true, false) as Control
	T.ok(bar != null and bar.find_child("Plate", true, false) is Panel, "an iron plate")
	T.ok(SCREEN.encloses(bar.get_global_rect()), "inside the screen: %s" % bar.get_global_rect())
	var text := m.bar_text()
	for w in ["Lantern", "Turn 1", "Gold 9999", "+%d" % c.income(0), "per turn"]:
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


func test_the_map_fills_the_bottom_strip() -> void:
	T.ok(MapScreen.MAP_RECT.end.y >= 780.0, "the map reaches the bottom: %s" % MapScreen.MAP_RECT)
	T.ok(MapScreen.PANEL_RECT.end.y >= 780.0, "and so does the panel")
	T.ok(SCREEN.encloses(MapScreen.MAP_RECT) and SCREEN.encloses(MapScreen.PANEL_RECT), "inside the screen")
	var m := _map(Campaign.create(1))
	var bar := m.find_child("TopBar", true, false) as Control
	T.ok(bar.get_global_rect().end.y <= MapScreen.MAP_RECT.position.y, "the bar is above the map")
	for n in CampaignData.MAP.nodes.size():
		m.focus_node(n)
		T.ok(MapScreen.MAP_RECT.has_point(m.node_pos(n)), "node %d on the map" % n)


## Own city, enemy city, long name, army, siege, with 4-digit gold: nothing past the screen edge, the panel keeps its
## rect and End turn stays inside it.
func test_nothing_outside_the_screen() -> void:
	var c := _besieging()
	c.state.factions[0].gold = 9999
	c.add_army(1, 12, { swarm = 663 })
	var m := _map(c)
	var end: Button = null
	for w in _widgets(m):
		if w is Button and w.text == "End turn":
			end = w
	T.ok(end != null, "End turn exists")
	var panel := m.find_child("Panel", true, false) as Control
	for node in [HOME, RUIN, VELLMOOR, TOWN, 12, 5]:
		await _focus(m, node)
		T.eq(panel.get_global_rect(), MapScreen.PANEL_RECT, "node %d: panel rect" % node)
		T.ok(SCREEN.encloses(end.get_global_rect()), "node %d: End turn on screen" % node)
		T.ok(MapScreen.PANEL_RECT.encloses(end.get_global_rect()), "node %d: End turn in the panel" % node)
		for w in _widgets(m):
			if m._scroll.is_ancestor_of(w): # the list scrolls: only its width is held
				var r := w.get_global_rect()
				T.ok(
					r.position.x >= MapScreen.PANEL_RECT.position.x and r.end.x <= MapScreen.PANEL_RECT.end.x,
					"node %d: '%s' inside the panel's width: %s" % [node, w.get("text"), r],
				)
			else:
				T.ok(SCREEN.encloses(w.get_global_rect()), "node %d: '%s' on screen: %s" % [node, w.get("text"), w.get_global_rect()])
			T.ok(w.get_theme_font_size(&"font_size") >= 18, "node %d: text 18 px: '%s'" % [node, w.get("text")])


## The Siege section is the first thing in the list after the place's name: its last line is in view without scrolling,
## for the besieger (with and without its army selected) and for the besieged owner.
func test_the_siege_lines_are_in_view_without_scrolling() -> void:
	var d := Campaign.create(1)
	var id := d.add_army(1, 4, { swarm = 300 })
	_send(d, id, HOME)
	d.state.cities[HOME].food = 0
	for case: Array in [[_besieging(), TOWN, false], [_besieging(), TOWN, true], [d, HOME, false]]:
		var m := _map(case[0])
		if case[2]:
			m.select_army(0)
		await _focus(m, case[1])
		await tree.process_frame
		T.ok("Siege" in m.headings(), "siege shows")
		var view: Rect2 = m._scroll.get_global_rect()
		var last: Rect2 = m._siege_note.get_global_rect()
		T.ok(view.encloses(last), "node %d (selected %s): the siege's last line %s is inside the list page %s" % [case[1], case[2], last, view])
		T.ok(m._scroll.get_v_scroll_bar().value == 0, "no scrolling needed")


## Own city: nothing that repeats a plate below the list, and a next-step box no taller than two lines of text.
func test_the_list_is_short() -> void:
	var m := _map(Campaign.create(1))
	await _focus(m, HOME)
	T.ok(not m._actions.text.contains("Open the city"), "the Open city plate says it: " + m._actions.text)
	T.ok(MapScreen.NEXT_H <= 60.0, "next-step box: %f" % MapScreen.NEXT_H)
	T.ok(m._scroll.get_global_rect().size.y >= 440.0, "the list page is %s" % m._scroll.get_global_rect())


## Fog: another faction's town shows what the viewer last saw of it (garrison, owner, the turn) and never its
## buildings; a town never seen reads as unexplored land; an army out of sight is not listed.
func test_the_panel_shows_only_what_the_viewer_knows() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	c.state.known_cities[0][VELLMOOR] = c.city_seen(c.state.cities[VELLMOOR])
	c.state.cities[VELLMOOR].garrison_regiments.append_array(c.state.new_regiments({ swarm = 2000 }))
	await _focus(m, VELLMOOR)
	T.eq(m.headings(), PackedStringArray(["Garrison"]), "another faction's town: its garrison, never its buildings")
	var live := Regiments.men(c.state.cities[VELLMOOR].garrison_regiments)
	T.ok(not _words(m).contains("about %d" % m._rough(live)), "a garrison grown out of sight is not shown")
	c.state.known_cities[0].erase(VELLMOOR)
	await _focus(m, VELLMOOR)
	T.eq(m.headings(), PackedStringArray(), "a town never seen: nothing of it")
	var far := c.add_army(1, VELLMOOR, { swarm = 50 })
	await _focus(m, VELLMOOR)
	T.eq(c.sees_army(0, far), false, "setup: the army is out of sight")
	T.eq(m.headings(), PackedStringArray(), "an army out of sight is not listed")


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
	T.ok(not m.headings().has("Siege"), "the siege is not shown")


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
	T.eq(m.headings(), PackedStringArray(["Camp"]), "the camp's own section")
	var words := _words(m.find_child("Panel", true, false))
	T.ok(words.contains("Camp"), "named a camp: " + words)
	T.ok(words.contains("Loot:"), "it says what the camp guards: " + words)
	for kind in ["gold", "xp", "item", "recruits"]:
		if c.camp_seen(c.state.camps[camp]).loot_kinds.has(kind):
			T.ok(words.contains(kind), "the %s kind is shown" % kind)
	T.ok(not words.contains(item), "never the item's key: " + words)
	T.ok(not words.contains(GameData.ITEMS[item].name), "never the item's name: " + words)

