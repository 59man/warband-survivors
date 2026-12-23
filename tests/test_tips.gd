extends RefCounted
## Phase 9 UI Task 7: first-time tips (ui/tips.gd) and hover names. A tip shows once; "Got it" saves its key in
## Settings.seen_tips and saves the settings; "No more tips" switches Settings.tips off and saves it; with tips off
## nothing shows; no tip text runs over three lines; every Button of a built MapScreen and BattleHud has a tooltip.

var tree: SceneTree
var vp: SubViewport
var _saved_tips := true
var _saved_seen := PackedStringArray()


func needs_tree() -> bool:
	return true


func setup() -> void:
	Controls.ensure()
	_saved_tips = Settings.tips
	_saved_seen = Settings.seen_tips.duplicate()
	Settings.tips = true
	Settings.hover_names = true
	Settings.seen_tips = PackedStringArray()
	vp = SubViewport.new()
	vp.size = Vector2i(1280, 800)
	tree.root.add_child(vp)


func teardown() -> void:
	Settings.tips = _saved_tips
	Settings.seen_tips = _saved_seen
	Settings.save_settings()
	vp.free()


func test_tip_shows_once_then_got_it_hides_it() -> void:
	var parent := Control.new()
	parent.size = Vector2(1280, 800)
	vp.add_child(parent)
	Tips.show(parent, "select_army", Rect2(100.0, 100.0, 200.0, 60.0))
	await tree.process_frame
	var tip := parent.get_node_or_null("Tip")
	T.ok(tip != null, "the tip shows")
	if tip == null:
		return
	var got_it := tip.find_child("GotIt", true, false) as Button
	T.ok(got_it != null, "the tip has a Got it button")
	if got_it != null:
		got_it.pressed.emit()
	await tree.process_frame
	T.ok(parent.get_node_or_null("Tip") == null, "Got it removes the tip")
	T.ok(Settings.seen_tips.has("select_army"), "the key is in seen_tips")
	Tips.show(parent, "select_army", Rect2())
	T.ok(parent.get_node_or_null("Tip") == null, "the tip never shows again")
	Settings.save_settings()
	Settings.load_settings()
	T.ok(Settings.seen_tips.has("select_army"), "the key survived saving and loading")


func test_no_more_tips_switches_tips_off() -> void:
	var parent := Control.new()
	parent.size = Vector2(1280, 800)
	vp.add_child(parent)
	Tips.show(parent, "march", Rect2())
	var tip := parent.get_node_or_null("Tip")
	T.ok(tip != null, "the tip shows")
	if tip == null:
		return
	var no_more := tip.find_child("NoMoreTips", true, false) as Button
	T.ok(no_more != null, "the tip has a No more tips button")
	if no_more != null:
		no_more.pressed.emit()
	await tree.process_frame
	T.ok(parent.get_node_or_null("Tip") == null, "the tip is gone")
	T.ok(not Settings.tips, "tips are off")
	Tips.show(parent, "march", Rect2())
	T.ok(parent.get_node_or_null("Tip") == null, "nothing shows with tips off")
	Settings.save_settings()
	Settings.load_settings()
	T.ok(not Settings.tips, "tips stayed off after saving and loading")


func test_tips_off_nothing_shows() -> void:
	var parent := Control.new()
	parent.size = Vector2(1280, 800)
	vp.add_child(parent)
	Settings.tips = false
	Tips.show(parent, "select_army", Rect2())
	T.ok(parent.get_node_or_null("Tip") == null, "nothing shows with tips off")


func test_no_tip_text_over_three_lines() -> void:
	for key: String in Tips.TIPS.keys():
		var data: Dictionary = Tips.TIPS[key]
		var lines: Array = data.lines
		T.ok(lines.size() <= 3, "tip %s has at most three lines (%d)" % [key, lines.size()])
		T.ok(String(data.title) != "", "tip %s has a title" % key)


func test_every_button_has_a_tooltip() -> void:
	var c := Campaign.create(1)
	var m := MapScreen.new()
	vp.add_child(m)
	m.size = Vector2(1280, 800)
	m.open(c)
	await tree.process_frame
	_check_buttons(m, "MapScreen")
	var b: Battle = load("res://game/battle.tscn").instantiate() as Battle
	vp.add_child(b)
	b.start(Presets.make("skirmish", 1))
	b._deploy_done()
	b.hud.refresh_bar()
	await tree.process_frame
	_check_buttons(b.hud, "BattleHud")


func _check_buttons(root: Node, where: String) -> void:
	var stack := [root]
	while stack.size() > 0:
		var n := stack.pop_front() as Node
		if n is Button:
			T.ok(n.tooltip_text != "", "%s: button '%s' has no tooltip text" % [where, n.name])
		for ch in n.get_children():
			stack.push_back(ch)


## One tip at a time: a second tip in the same frame replaces the first (the old one once kept the name "Tip", the new
## one was renamed and two boxes stayed on screen); a tip about a rect sits above it, never over it.
func test_second_tip_replaces_first_and_sits_above() -> void:
	var parent := Control.new()
	parent.size = Vector2(1280, 800)
	vp.add_child(parent)
	Tips.show(parent, "deploy", Rect2())
	var near := Rect2(400.0, 600.0, 300.0, 150.0)
	Tips.show(parent, "battle_camera", near)
	await tree.process_frame
	var boxes := parent.get_children().filter(func(n: Node) -> bool: return n is PanelContainer)
	T.eq(boxes.size(), 1, "one tip box")
	var tip := parent.get_node_or_null("Tip") as Control
	T.ok(tip != null, "the new box is the Tip")
	if tip != null:
		T.ok(not Rect2(tip.position, tip.size).intersects(near), "the box does not cover the rect it is about")


## BUG-41: an unknown key shows nothing (no typed null assignment); a non-Control parent clamps to its viewport, not the
## window; the battle's deploy tip sits at the Start button's real place.
func test_unknown_key_and_viewport_clamp_and_deploy_anchor() -> void:
	var parent := Node.new()
	vp.add_child(parent)
	Tips.show(parent, "no_such_tip", Rect2())
	T.ok(parent.get_node_or_null("Tip") == null, "an unknown key shows nothing")
	Tips.show(parent, "deploy", Rect2(5000.0, 5000.0, 10.0, 10.0))
	var tip := parent.get_node_or_null("Tip") as Control
	T.ok(tip != null, "a tip shows under a plain Node")
	if tip != null:
		T.ok(Rect2(Vector2.ZERO, Vector2(vp.size)).encloses(Rect2(tip.position, tip.size)), "inside the viewport, not the window")
	var b: Battle = load("res://game/battle.tscn").instantiate() as Battle
	vp.add_child(b)
	b.start(Presets.make("skirmish", 1))
	await tree.process_frame
	await tree.process_frame
	var tip2 := b.hud.get_node_or_null("Tip") as Control
	T.ok(tip2 != null, "the deploy tip shows")
	if tip2 != null and b.hud._deploy_start != null:
		var start: Rect2 = b.hud._deploy.get_global_rect()
		T.ok(start.size != Vector2.ZERO and not Rect2(tip2.position, tip2.size).intersects(start), "above the laid out deployment panel, not over its hint line")
		T.ok(absf(tip2.position.y + tip2.size.y + 8.0 - start.position.y) < 2.0, "right on top of it (%s, %s)" % [tip2.position, start])


## The first turn's tips name the next step: doing a step ends its tip and brings the next; a question clears the box.
func test_the_first_turns_tips_follow_the_player() -> void:
	Settings.tips = true
	Settings.seen_tips = []
	var c := Campaign.create(1)
	var m := MapScreen.new()
	vp.add_child(m)
	m.size = Vector2(1280, 800)
	m.open(c)
	await tree.process_frame
	var key := func() -> String:
		var tip := m.get_node_or_null("Tip")
		return tip.get_meta(&"key") if tip != null else ""
	T.eq(key.call(), "select_army", "first: pick the army")
	for i in c.state.cities.size():
		if c.state.cities[i].owner != 0:
			m._focus_cell = c.state.cities[i].cell
			m._update_panels()
	T.eq(key.call(), "select_army", "a look at another town does not take the first step away")
	m.select_army(c.state.armies[0].id)
	T.eq(key.call(), "march", "picked: march")
	m.ask("A question?", "", "Yes", "No", func() -> void: pass)
	T.eq(key.call(), "", "no tip over a question")
	T.ok(not Settings.seen_tips.has("march"), "and it is not lost")
	Tips.done(m, "march")
	m.refresh()
	T.eq(key.call(), "town", "marched: the town")


## Playtest round 2 (2026-12): "No" to a question left the first turn without its tip.
func test_a_question_answered_no_brings_the_tip_back() -> void:
	Settings.tips = true
	Settings.seen_tips = PackedStringArray()
	var m := MapScreen.new()
	vp.add_child(m)
	m.size = Vector2(1280, 800)
	m.open(Campaign.create(1))
	m._next_tip()
	T.ok(m.get_node_or_null("Tip") != null, "the first tip")
	m.ask("End turn?", "", "Yes", "No", func() -> void: pass)
	await tree.process_frame
	T.ok(m.get_node_or_null("Tip") == null, "not over a question")
	m._confirm.no.pressed.emit()
	await tree.process_frame
	T.ok(m.get_node_or_null("Tip") != null, "back after No")
	m.select_army(m.c.state.armies[0].id)
	m._open_hero_panel()
	m.refresh()
	await tree.process_frame
	T.ok(m.get_node_or_null("Tip") == null, "not over the hero panel")
	m._hero_overlay.visible = false
	await tree.process_frame
	T.ok(m.get_node_or_null("Tip") != null, "back after it")


func test_a_tip_hides_under_the_pause_panel_and_comes_back() -> void:
	Settings.tips = true
	Settings.seen_tips = []
	var b: Battle = load("res://game/battle.tscn").instantiate()
	vp.add_child(b)
	b.start(Presets.make("skirmish", 1))
	await tree.process_frame
	Tips.show(b.hud, "deploy", Rect2())
	b.set_paused(true)
	T.ok(not b.hud.get_node("Tip").visible, "paused: hidden")
	b.set_paused(false)
	T.ok(b.hud.get_node("Tip").visible, "and back")


## Playtest round 3 (2026-12): nothing told a new Cult player what the converts in the bar are for.
func test_the_cult_is_told_of_converts_once_it_has_some() -> void:
	Settings.tips = true
	Settings.seen_tips = PackedStringArray(["select_army", "march", "town", "end_turn"])
	var plan: Array[Dictionary] = [{ key = "cult", controller = "human", hero = "" }, { key = "dead", controller = "ai", hero = "" }]
	var c := Campaign.from_state(Campaign.setup(5, "small", plan, "normal"))
	var m := MapScreen.new()
	vp.add_child(m)
	m.size = Vector2(1280, 800)
	m.open(c)
	m.select_army(c.state.armies[0].id)
	T.ok(m.get_node_or_null("Tip") == null, "none yet: no tip")
	c.state.factions[0].converts = 60
	m.refresh()
	T.eq(m.get_node("Tip").get_meta(&"key"), "converts", "the tip comes with the first converts")
	m._army_action("place_converts")
	T.ok(Settings.seen_tips.has("converts"), "and is done when they are placed")
