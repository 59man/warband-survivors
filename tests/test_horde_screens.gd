extends RefCounted
## Phase 8 Part 3 Task 4: the horde's screens. The map shows the Encamp / Raid / Open camp plates only for the person's
## own horde army, and the camp screen (CityScreen.open_camp) reads the camp, never a town.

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


## A campaign with a person's Beasts and a computer's Humans.
func _campaign() -> Campaign:
	var plan: Array[Dictionary] = [
		{ key = "beasts", controller = "human", hero = "" },
		{ key = "humans", controller = "ai", hero = "" },
	]
	return Campaign.from_state(Campaign.setup(1, "small", plan, "normal"))


func _army_of(c: Campaign, faction: int) -> int:
	for a: Dictionary in c.state.armies:
		if a.faction == faction:
			return a.id
	return -1


func test_horde_plates_only_for_own_horde_army() -> void:
	var c := _campaign()
	var m := MapScreen.new()
	vp.add_child(m)
	m.size = Vector2(1280, 800)
	m.open(c)
	m.select_army(_army_of(c, 0))
	m.refresh()
	var p := m._army_panel
	T.ok(p.encamp_button().visible and p.raid_button().visible and p.open_camp_button().visible, "the person's horde army shows the plates")
	m.select_army(_army_of(c, 1))
	m.refresh()
	T.ok(not p.encamp_button().visible and not p.raid_button().visible, "a foe.s army shows none")


## Owner note 30: the land one may raid is marked while a horde army is selected, round the towns the person has seen.
func test_the_raid_land_shows_for_a_selected_horde() -> void:
	var c := _campaign()
	var m := MapScreen.new()
	vp.add_child(m)
	m.size = Vector2(1280, 800)
	m.open(c)
	for i in c.state.cities.size():
		c.state.known_cities[0][i] = c.city_seen(c.state.cities[i])
	m.select_army(_army_of(c, 0))
	m.refresh()
	T.ok(not m._raid_towns().is_empty(), "seen foe towns are marked")
	T.ok(m._view._raid_root.get_child_count() > 0, "and drawn")
	m._deselect()
	m.refresh()
	T.eq(m._view._raid_root.get_child_count(), 0, "nothing selected: no mark")


func test_camp_screen_reads_the_camp() -> void:
	var c := _campaign()
	var id := _army_of(c, 0)
	c.encamp(id)
	c.state.factions[0].gold = 5000
	var s := CityScreen.new()
	vp.add_child(s)
	s.open_camp(c, id)
	T.ok(s.is_camp(), "the screen shows a camp")
	s.open_panel()
	T.ok(not s.panel_open, "a camp has no town panel to open")
	T.eq(s._can_build("pens"), c.can_build_camp(id, "pens"), "the rows ask the camp what it may build")
	T.eq(s._can_build("pens"), "", "an encamped camp with gold may build its pens")
	c.camp_of(id).buildings.pens = 1 # the next pens level waits on the den
	s.refresh()
	T.ok(c.can_build_camp(id, "pens").begins_with("Needs"), "pens level 2 needs the den")
	var locks := 0
	for key: String in s._rows:
		var why := c.can_build_camp(id, key)
		var lock := (s._rows[key] as Control).find_child("Lock", true, false) as Control
		T.eq(lock.visible, why.begins_with("Needs"), "the %s row's lock follows the camp (%s)" % [key, why])
		locks += int(lock.visible)
	T.ok(locks > 0 and locks < s._rows.size(), "some rows are locked, not all")


## Playtest round 2 (2026-12): a click on a building row asked the town plan, which a camp has none of.
func test_a_click_on_a_camp_row_picks_the_building() -> void:
	var c := _campaign()
	var id := _army_of(c, 0)
	c.encamp(id)
	c.state.factions[0].gold = 5000
	var s := CityScreen.new()
	vp.add_child(s)
	s.open_camp(c, id)
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	(s._rows["pens"] as Control).gui_input.emit(e)
	T.eq(s._focus_key, "pens", "the clicked row is picked")
	T.ok(not s._d_build.disabled and s._big.texture != null, "Build is ready, with the picture of the pens")
	s._start_build(s._focus_key)
	T.eq(c.camp_of(id).building.get("key", ""), "pens", "and starts it")


func test_the_minimap_shows_an_army_on_its_own_ground() -> void:
	var c := _campaign()
	var m := MapScreen.new()
	vp.add_child(m)
	m.size = Vector2(1280, 800)
	m.open(c)
	var mini: Minimap = m._minimap
	var cell: Vector2i = c.state.armies[0].cell
	var r := mini._image_rect()
	var at := (mini._to_local(c.grid.centre(cell)) - r.position) / r.size
	var want := (Vector2(cell) + Vector2(0.5, 0.5)) / Vector2(c.grid.size)
	T.ok(at.distance_to(want) < 0.02, "the dot at %s, its cell's pixel at %s" % [at, want])
	T.ok(mini._to_world(mini._to_local(c.grid.centre(cell))).distance_to(c.grid.centre(cell)) < 1.0, "a click there goes there")


func test_the_horde_reads_about_its_camp_not_a_town() -> void:
	var c := _campaign()
	var id := _army_of(c, 0)
	var m := MapScreen.new()
	vp.add_child(m)
	m.size = Vector2(1280, 800)
	m.open(c)
	var due := c.meat_due(0)
	var meat := c.meat(0)
	T.ok(due > 0, "a horde at home eats")
	T.eq((m._stat_slot["meat"].get_node("Row/Income") as Label).text, "-%d" % due, "the bar says how much")
	c._eat(0)
	T.eq(c.meat(0), meat - due, "and it eats that")
	c.encamp(id)
	m.select_army(id)
	m.refresh()
	T.eq(m._army_panel.encamp_button().text, "Encamped", "the plate says the camp stands")
	T.eq(c.can_build_camp(id, "den").left(12), "Needs camp l", "what makes a camp larger: %s" % c.can_build_camp(id, "den"))
	var seen := Settings.seen_tips.duplicate()
	var on := Settings.tips
	Settings.tips = true
	Settings.seen_tips = PackedStringArray(["select_army", "march"])
	m._next_tip()
	var tip := m.get_node_or_null("Tip")
	T.eq(tip.get_meta(&"key") if tip != null else "", "camp", "the camp tip in place of the town's")
	Settings.tips = on
	Settings.seen_tips = seen
