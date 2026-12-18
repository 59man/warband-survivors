extends RefCounted
## Phase 9 UI Task 3: the campaign screen layout — the map fills the window below the top bar; the hero card, army
## panel, minimap and End turn anchor to the bottom corners and do not overlap; one top-bar stat slot per economy
## resource; horde and Cult actions; End turn asks as today; event buttons for marching foes and a pending skill.

const SIZES := [Vector2i(1280, 800), Vector2i(1920, 1080)]
const RESOURCES := ["food", "bones", "meat", "converts"]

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


## Opens a campaign in a viewport of `size` and waits a frame so anchors settle.
func _map(c: Campaign, size: Vector2i) -> MapScreen:
	vp.size = size
	var m := MapScreen.new()
	vp.add_child(m)
	m.size = Vector2(size)
	m.open(c)
	await tree.process_frame
	return m


## The stat slots (sunken panels named "StatSlot") in the top bar.
func _stat_slots(m: MapScreen) -> Array[Control]:
	var bar := m.find_child("TopBar", true, false) as Control
	var row := bar.find_child("Row", true, false) as Control
	var out: Array[Control] = []
	if row == null:
		return out
	for ch in row.get_children():
		if ch is Panel:
			out.append(ch)
	return out


## The number of resources the top bar should show for `c`: gold always, then each economy store that is on.
func _expected_slots(c: Campaign) -> int:
	var econ: Dictionary = CampaignData.economy(c.faction_kind(c.state.current))
	var n := 1 # gold
	for key: String in RESOURCES:
		if econ.get(key, false):
			n += 1
	return n


## A foe army marching on the viewer's home city, seen by the viewer, with its target set.
func _foe_marching_home(c: Campaign) -> int:
	var home: int = c.state.factions[0].home
	var id: int = c.state.next_army_id
	var far: Vector2i = c.node_cell(clampi(12, 0, c.map().nodes.size() - 1))
	c.state.add_army({ faction = 1, cell = far, units = { spearman = 100 }, hero = "" })
	c.state.armies[c.army_index(id)].target = c.node_cell(home)
	# the viewer sees the foe's cell
	c.state.add_army({ faction = 0, cell = far, units = { spearman = 1 }, hero = "" })
	return id


func test_map_covers_the_window_below_the_top_bar() -> void:
	for size in SIZES:
		var c := Campaign.from_state(Campaign.generated(1, "small", "humans", 1))
		var m := await _map(c, size)
		var container: Control = m._container
		T.eq(container.position, Vector2(0.0, MapScreen.TOP_H), "size %s: map starts below the top bar" % [size])
		T.eq(container.size, Vector2(float(size.x), float(size.y) - MapScreen.TOP_H), "size %s: map reaches the bottom" % [size])
		T.ok(container.get_global_rect().has_point(Vector2(size.x * 0.5, size.y * 0.5)), "size %s: map covers the centre" % [size])


func test_bottom_panels_do_not_overlap() -> void:
	for size in SIZES:
		var c := Campaign.from_state(Campaign.generated(1, "small", "humans", 1))
		var m := await _map(c, size)
		var hero: Rect2 = m._hero_card.get_global_rect()
		var army: Rect2 = m._army_panel.get_global_rect()
		var mini: Rect2 = m._minimap.get_global_rect()
		var end: Rect2 = m._end_turn.get_global_rect()
		T.ok(not hero.intersects(army), "size %s: hero card clear of army panel: %s vs %s" % [size, hero, army])
		T.ok(not army.intersects(mini), "size %s: army panel clear of minimap: %s vs %s" % [size, army, mini])
		# the mockup puts End turn over the minimap's bottom right corner; it must stay on screen and off the army panel
		T.ok(Rect2(Vector2.ZERO, Vector2(size)).encloses(end), "size %s: End turn on screen: %s" % [size, end])
		T.ok(end.get_center().x > mini.get_center().x and end.get_center().y > mini.get_center().y, "size %s: End turn at the minimap's bottom right" % [size])
		T.ok(not army.intersects(end), "size %s: army panel clear of End turn" % [size])
		T.ok(hero.position.x < army.position.x, "size %s: hero card left of army panel" % [size])
		T.ok(army.get_center().x < mini.position.x, "size %s: army panel left of minimap" % [size])


func test_top_bar_has_one_slot_per_economy_resource() -> void:
	var cases := [["humans", 2], ["dead", 2], ["beasts", 2], ["cult", 3]]
	for case in cases:
		var kind: String = case[0]
		var want: int = case[1]
		var c := Campaign.from_state(Campaign.generated(2, "small", kind, 1))
		var m := await _map(c, Vector2i(1280, 800))
		var slots := _stat_slots(m)
		T.eq(slots.size(), want, "%s: one slot per economy resource: %d slots (expected %d)" % [kind, slots.size(), want])
		T.eq(_expected_slots(c), want, "%s: data-driven expectation" % [kind])
		for slot: Control in slots:
			T.ok(slot.find_child("Icon", true, false) != null, "%s: slot has an icon square" % [kind])
			T.ok(slot.find_child("Number", true, false) is Label, "%s: slot has a number label" % [kind])


func test_horde_panel_shows_encamp_raid_open_camp_not_town() -> void:
	var c := Campaign.from_state(Campaign.generated(3, "small", "beasts", 1))
	T.ok(c.is_horde(0), "setup: Beasts are a horde")
	var id: int = c.state.armies[0].id
	var m := await _map(c, Vector2i(1280, 800))
	m.select_army(id)
	await tree.process_frame
	var p: ArmyPanel = m._army_panel
	T.ok(p.visible, "the army panel shows")
	T.ok(p.encamp_button().visible, "Encamp shows for a horde army")
	T.ok(p.raid_button().visible, "Raid shows for a horde army")
	T.ok(p.open_camp_button().visible, "Open camp shows for a horde army")
	T.ok(not p.open_town_button().visible, "Open town does not show for a horde army")


func test_cult_panel_shows_place_converts_near_own_town() -> void:
	var c := Campaign.from_state(Campaign.generated(4, "small", "cult", 1))
	var econ: Dictionary = CampaignData.economy(c.faction_kind(0))
	T.ok(econ.get("converts", false), "setup: Cult uses converts")
	var id: int = c.state.armies[0].id
	var m := await _map(c, Vector2i(1280, 800))
	m.select_army(id)
	await tree.process_frame
	T.ok(m._army_panel.place_button().visible, "Place converts shows for a Cult army near an own town")


func test_end_turn_asks_as_today() -> void:
	var c := Campaign.from_state(Campaign.generated(1, "small", "humans", 1))
	var m := await _map(c, Vector2i(1280, 800))
	var confirmed := false
	m.end_turn_pressed.connect(func() -> void: confirmed = true)
	m._end_turn.pressed.emit()
	T.ok(m._confirm.is_open, "End turn opens the confirm dialog")
	T.ok(not confirmed, "End turn does not fire until confirmed")


func test_event_buttons_for_marching_foes() -> void:
	var c := Campaign.from_state(Campaign.generated(5, "small", "humans", 1))
	_foe_marching_home(c)
	var m := await _map(c, Vector2i(1280, 800))
	T.ok(c.attack_marks(0).size() > 0, "setup: a foe marches on the viewer")
	T.ok(m._events.find_child("foe", true, false) != null, "a marching-foe event button appears")


func test_event_button_for_a_pending_skill() -> void:
	var c := Campaign.from_state(Campaign.generated(6, "small", "humans", 1))
	var home: int = c.state.factions[0].home
	var id: int = c.add_army(0, home, { spearman = 10 }, "hero", "Osric")
	var rec: Dictionary = c.state.armies[c.army_index(id)].champion
	rec.pending = 1
	var m := await _map(c, Vector2i(1280, 800))
	T.ok(m._events.find_child("skill", true, false) != null, "a pending-skill event button appears")


## The army panel's upkeep is the army's own (its regiments and hero), not the faction's total.
func test_army_panel_upkeep_is_the_armys_own() -> void:
	var c := Campaign.create(1)
	var small := c.add_army(c.state.current, c.state.factions[c.state.current].home, { spearman = Regiments.size_of("spearman") })
	T.ok(c.army_upkeep(small) < c.upkeep(c.state.current), "one regiment costs less than the whole faction")
	T.ok(c.army_upkeep(small) > 0, "and more than nothing")
	var m := await _map(c, SIZES[0])
	m.select_army(small)
	await tree.process_frame
	var line := (m.find_child("ArmyPanel", true, false) as ArmyPanel)._line.text
	T.ok(line.ends_with("%d upkeep" % c.army_upkeep(small)), "the panel shows it: " + line)
	m.free()
