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
