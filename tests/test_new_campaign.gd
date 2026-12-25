extends RefCounted
## The new campaign screen (phase 8 Part 1 Task 2): the size, one row a campaign faction (Person / Computer / Absent,
## the person's rows stepping the faction's starting hero types), the difficulty, the preview and legend of the present
## factions; Start's campaign carries the choices and no widget leaves the 1280x800 screen.

const SCREEN := Rect2(0, 0, 1280, 800)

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


func _screen() -> NewCampaign:
	var n: NewCampaign = load("res://game/new_campaign.tscn").instantiate()
	vp.add_child(n)
	return n


func test_defaults() -> void:
	var n := _screen()
	T.eq(n.size_key, "medium", "medium by default")
	T.eq(n.difficulty, "normal", "normal difficulty by default")
	T.eq(n.rows.size(), GameData.campaign_factions().size(), "one row a campaign faction")
	T.eq(n.rows[0].controller, "human", "the first faction is the person's")
	T.eq(n.rows[0].hero, NewCampaign._default_hero(n.rows[0].key), "at its starting hero")
	for i in range(1, n.rows.size()):
		T.eq(n.rows[i].controller, "ai" if i < n._top() else "absent", "the rest are the computer's, as many as the map takes")
	T.ok(n.can_start(), "two factions present and a person: Start is on")


func test_the_size_steps_and_wraps() -> void:
	var n := _screen()
	n.button("size").pressed.emit()
	T.eq(n.size_key, "large", "a click steps the size on")
	n._step_size(1)
	T.eq(n.size_key, "small", "the sizes wrap")


func test_left_and_right_keys_step() -> void:
	var n := _screen()
	var e := InputEventAction.new()
	e.action = &"ui_left"
	e.pressed = true
	n.button("size").gui_input.emit(e)
	T.eq(n.size_key, "small", "left steps the size back")
	e.action = &"ui_right"
	n.button("size").gui_input.emit(e)
	T.eq(n.size_key, "medium", "right steps it on")


func test_rows_step_and_the_start_guard() -> void:
	var n := _screen()
	n._step_row(0, 1)
	T.eq(n.rows[0].controller, "ai", "Person steps to Computer")
	T.eq(n.human_count(), 0, "no person is left")
	T.ok(not n.can_start(), "Start is off with no person")
	n._step_row(0, 1)
	T.eq(n.rows[0].controller, "absent", "Computer steps to Absent")
	n._step_row(0, 1)
	T.eq(n.rows[0].controller, "human", "Absent steps back to Person")
	T.ok(n.can_start(), "Start is on again")
	for r in range(1, n.rows.size()): # every other faction: Computer steps to Absent
		if n.rows[r].controller == "ai":
			n._step_row(r, 1)
	T.eq(n.rows[1].controller, "absent", "the second faction steps to Absent")
	T.eq(n.present_count(), 1, "one faction present")
	T.ok(not n.can_start(), "at least two factions are needed")


func test_the_person_steps_his_starting_hero() -> void:
	var n := _screen()
	var heroes: Array = GameData.FACTIONS[n.rows[0].key].heroes
	var start: String = NewCampaign._default_hero(n.rows[0].key)
	T.eq(n.rows[0].hero, start, "the starting hero")
	n._step_hero(0, 1)
	T.eq(
		n.rows[0].hero,
		heroes[posmod(heroes.find(start) + 1, heroes.size())],
		"a click steps through the hero types",
	)
	n._step_hero(0, -1)
	T.eq(n.rows[0].hero, start, "left steps it back")
	n._step_hero(1, 1)
	T.eq(n.rows[1].hero, "", "the computer's row keeps no hero of choice")


func test_difficulty_steps_easy_normal_hard() -> void:
	var n := _screen()
	var seen := { }
	for _i in 5:
		seen[n.difficulty] = true
		n._step_difficulty(1)
	T.eq(seen.size(), CampaignData.AI_LEVELS.size(), "every level is reachable")
	T.eq(
		n.button("difficulty").text,
		"Difficulty: %s" % CampaignData.AI_LEVELS[n.difficulty].name,
		"the level shows",
	)


func test_preview_and_start_follow_the_choices() -> void:
	var n := _screen()
	n.seed_value = 42
	n.size_key = "medium"
	n._refresh()
	var m: Dictionary = n._preview._map
	T.eq(m.seed, 42, "the preview is the map of the seed")
	T.eq(m.size, "medium", "... and the size")
	T.eq(m.homes.size(), n.plan().size(), "... with a home for every row that has a seat")
	T.eq(n._legend.get_child_count(), n.present_count(), "the legend lists the present factions")
	var s := n.make()
	T.eq(s.factions.size(), n.present_count(), "Start: one faction a present row")
	T.eq(s.factions[0].controller, "human", "Start: the person plays the first")
	T.eq(s.factions[0].key, n.rows[0].key, "Start: the first kind is the first row's")
	T.eq(s.difficulty, n.difficulty, "Start: the difficulty chosen")
	T.eq(s.map.homes, m.homes, "Start: the map is the one shown")
	n._reroll()
	T.eq(n._preview._map.seed, n.seed_value, "a new map shows its own seed")


func test_text_stays_on_the_screen() -> void:
	var n := _screen()
	n.rows[1].controller = "human"
	n.rows[1].hero = NewCampaign._default_hero(n.rows[1].key)
	n._refresh()
	n.get_viewport().size = Vector2i(1280, 800)
	for i in 3:
		await tree.process_frame
	var all: Array[Node] = [n]
	while not all.is_empty():
		var c: Node = all.pop_back()
		all.append_array(c.get_children())
		if (c is Label or c is Button) and (c as Control).is_visible_in_tree():
			var r := (c as Control).get_global_rect()
			T.ok(SCREEN.encloses(r), "%s inside the screen: %s" % [c.name, r])
			if c is Label:
				T.ok((c as Label).get_theme_font_size("font_size") >= 18, "text is at least 18 px")


func test_right_moves_focus_from_the_row_to_its_hero_button() -> void:
	var n := _screen()
	var key: String = n.rows[0].key
	var row := n.button("row:%s" % key)
	var hero := n.button("hero:%s" % key)
	T.ok(hero.visible, "a person's row has a hero button")
	var before: String = n.rows[0].controller
	var e := InputEventAction.new()
	e.action = &"ui_right"
	e.pressed = true
	row.gui_input.emit(e)
	T.eq(n.rows[0].controller, before, "right did not step the row")
	T.ok(hero.has_focus(), "right moved the focus to Hero")
	e.action = &"ui_left"
	hero.gui_input.emit(e)
	T.ok(row.has_focus(), "left comes back to the row")


## Playtest round 2 (2026-12): every row's button stepped the second row, so only the Dead could be handed over.
func test_a_click_on_a_row_steps_that_row() -> void:
	var n := _screen()
	for i in n.rows.size():
		var before: Array = n.rows.map(func(r: Dictionary) -> String: return r.controller)
		n.button("row:%s" % n.rows[i].key).pressed.emit()
		for k in n.rows.size():
			T.eq(n.rows[k].controller != before[k], k == i, "a click on row %d, row %d" % [i, k])
	var hero := n.button("hero:%s" % n.rows[0].key)
	n._set_controller(0, "human")
	var was: String = n.rows[0].hero
	hero.pressed.emit()
	T.ok(n.rows[0].hero != was, "its hero button steps its hero")


## Playtest round 3 (2026-12): a small map takes three factions, but the fourth row (the Cult) could never be one of them.
func test_a_small_map_takes_any_factions() -> void:
	var n := _screen()
	n.size_key = "small"
	n._refresh()
	var last: int = n.rows.size() - 1
	var key: String = n.rows[last].key
	var row := n.button("row:%s" % key)
	T.eq(n.present_count(), n._top(), "the map is full")
	T.ok(row.disabled and row.tooltip_text != "", "the last row waits for a place and says why")
	n._set_controller(0, "absent")
	n._refresh()
	T.ok(not row.disabled, "a place is free: the last row can be switched on")
	row.pressed.emit()
	T.eq(n.rows[last].controller, "human", "a person plays it")
	T.ok(n.can_start(), "Start is on")
	T.ok(n.button("row:%s" % n.rows[0].key).disabled, "now the first row waits")
	var s := n.make()
	T.eq(s.factions.size(), n._top(), "a full small map")
	T.eq(s.factions[-1].key, key, "with the last row's faction in it")
	T.eq(n._preview._map.homes, s.map.homes, "on the map shown")


func test_a_smaller_map_drops_the_computer_not_the_person() -> void:
	var n := _screen()
	n._set_controller(0, "ai")
	n._set_controller(n.rows.size() - 1, "human")
	n.size_key = "small"
	n._refresh()
	T.eq(n.present_count(), n._top(), "as many as the map takes")
	T.eq(n.rows[-1].controller, "human", "the person's faction stays")
