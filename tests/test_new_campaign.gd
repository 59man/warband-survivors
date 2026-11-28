extends RefCounted
## The new campaign screen: its settings step within the size's ranges, the preview follows them, Start's campaign has what was
## chosen and no widget leaves the 1280x800 screen.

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


func test_defaults_and_stepping() -> void:
	var n := _screen()
	T.eq(n.size_key, "medium", "medium by default")
	T.eq(
		n.count,
		CampaignData.MAP_SIZES.medium.factions[2],
		"the size's default number of factions",
	)
	T.eq(n.button("size").text, "Map size: Medium", "the size shows")
	n.button("size").pressed.emit()
	T.eq(n.size_key, "large", "a click steps the size on")
	T.eq(
		n.count,
		CampaignData.MAP_SIZES.large.factions[2],
		"and the count follows the new size's default",
	)
	n._step_size(1)
	T.eq(n.size_key, "small", "the sizes wrap")
	for size: String in CampaignData.MAP_SIZES:
		n.size_key = size
		n.count = CampaignData.MAP_SIZES[size].factions[0]
		var seen := { }
		for i in 10:
			n._step_count(1)
			seen[n.count] = true
			T.ok(
				n.count >= CampaignData.MAP_SIZES[size].factions[0]
				and n.count <= CampaignData.MAP_SIZES[size].factions[1],
				"%s: the count stays in range" % size,
			)
		T.eq(
			seen.size(),
			CampaignData.MAP_SIZES[size].factions[1] - CampaignData.MAP_SIZES[size].factions[0] + 1,
			"%s: every count is reachable" % size,
		)
	var kinds := { }
	for i in GameData.FACTIONS.size():
		n._step_kind(1)
		kinds[n.kind] = true
	T.eq(kinds.size(), GameData.campaign_factions().size(), "the person may pick every campaign faction")
	T.ok(not kinds.has("beasts"), "never the Beasts (campaign = false until phase 8)")


func test_left_and_right_keys_step() -> void:
	var n := _screen()
	var e := InputEventAction.new()
	e.action = &"ui_right"
	e.pressed = true
	n.button("count").gui_input.emit(e)
	T.eq(n.count, CampaignData.MAP_SIZES.medium.factions[2] + 1, "right steps the count up")
	e.action = &"ui_left"
	n.button("count").gui_input.emit(e)
	T.eq(n.count, CampaignData.MAP_SIZES.medium.factions[2], "left steps it back")


func test_preview_and_start_follow_the_choices() -> void:
	var n := _screen()
	n.seed_value = 42
	n.size_key = "large"
	n.count = 5
	n.kind = "dead"
	n._refresh()
	var m: Dictionary = n._preview._map
	T.eq(m.seed, 42, "the preview is the map of the seed")
	T.eq(m.size, "large", "... and the size")
	T.eq(m.homes.size(), 5, "... with a home for every faction")
	T.eq(n._legend.get_child_count(), 5, "the legend lists every faction")
	var s := n.make()
	T.eq(s.factions.size(), 5, "Start: five factions")
	T.eq(s.factions[0].key, "dead", "Start: the person's kind first")
	T.eq(s.factions[0].controller, "human", "Start: the person plays it")
	T.eq(s.map.homes, m.homes, "Start: the map is the one shown")
	n._reroll()
	T.eq(n._preview._map.seed, n.seed_value, "a new map shows its own seed")


func test_text_stays_on_the_screen() -> void:
	var n := _screen()
	n.count = CampaignData.MAP_SIZES.large.factions[1]
	n.size_key = "large"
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
