extends RefCounted
## Owner note 21: each lesson played from its first step to its last with mouse and key events, clicking what the lesson
## frames; skipping it; the first-start offer. A lesson leaves no save and marks no tip.

const DIR := "user://test_tutorial"

var tree: SceneTree
var vp: SubViewport
var _seen := PackedStringArray()


func needs_tree() -> bool:
	return true


func setup() -> void:
	Controls.ensure()
	Settings.load_settings()
	Settings.seen_tips = PackedStringArray()
	Settings.tips = true
	_seen = Settings.seen_tips.duplicate()
	vp = SubViewport.new()
	vp.size = Vector2i(1280, 800)
	tree.root.add_child(vp)
	DirAccess.make_dir_recursive_absolute(DIR)
	for f in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR.path_join(f))
	CampaignScene.save_dir = DIR


func teardown() -> void:
	Input.action_release(&"move_up")
	Tutorial.stop()
	vp.free()
	CampaignScene.save_dir = "user://test_runner_saves"
	Engine.time_scale = 1.0

# ---------- helpers ----------


func _frames(n := 2) -> void:
	for i in n:
		await tree.process_frame


func _mouse(button: MouseButton, pos: Vector2, down: bool, double := false) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.position = pos
	e.pressed = down
	e.double_click = double
	vp.push_input(e, true)


func _move(pos: Vector2, mask := 0, rel := Vector2.ZERO) -> void:
	var e := InputEventMouseMotion.new()
	e.position = pos
	e.button_mask = mask
	e.relative = rel
	vp.push_input(e, true)


func _click(pos: Vector2, button := MOUSE_BUTTON_LEFT, double := false) -> void:
	_move(pos)
	_mouse(button, pos, true, double)
	_mouse(button, pos, false)
	await _frames(3)


func _key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	vp.push_input(e, true)


## The lesson's box over `host`, checked: on the screen and not over what it frames.
func _lesson(host: Node, at_step: int) -> Tutorial:
	await _frames(3)
	var t: Tutorial = host.get_node("Tutorial")
	T.eq(Tutorial.step, at_step, "at step %d: %s" % [at_step, t.text()])
	var box: Rect2 = t._box.get_global_rect()
	T.ok(
		Rect2(0, 0, 1280, 800).encloses(box),
		"step %d: the box is on the screen %s" % [at_step, box],
	)
	if t._box.visible:
		T.ok(
			t.target().size == Vector2.ZERO or not box.intersects(t.target()),
			"step %d: the box covers nothing it frames" % at_step,
		)
	return t

# ---------- the lessons ----------


func test_battle_lesson_from_start_to_end() -> void:
	T.eq(Tutorial.begin("battle"), "res://game/battle.tscn", "the battle scene")
	var b: Battle = load("res://game/battle.tscn").instantiate()
	vp.add_child(b)
	await _lesson(b, 0)
	Input.action_press(&"move_up")
	for i in 600:
		await tree.process_frame
		if Tutorial.step > 0:
			break
	Input.action_release(&"move_up")
	await _lesson(b, 1)
	for i in 4:
		_mouse(MOUSE_BUTTON_WHEEL_DOWN, Vector2(640, 400), true)
	await _lesson(b, 2)
	_move(Vector2(640, 400), MOUSE_BUTTON_MASK_MIDDLE, Vector2(160, 0))
	var t := await _lesson(b, 3)
	await _click(t.target().get_center()) # Start the battle
	t = await _lesson(b, 4)
	await _click(t.target().get_center()) # the spearmen's card
	t = await _lesson(b, 5)
	await _click(t.target().get_center(), MOUSE_BUTTON_RIGHT)
	t = await _lesson(b, 6)
	var from: Vector2 = t.target().position + Vector2(24, 24)
	var to: Vector2 = t.target().end - Vector2(24, 24)
	_move(from)
	_mouse(MOUSE_BUTTON_RIGHT, from, true)
	_move(to, MOUSE_BUTTON_MASK_RIGHT, to - from)
	_mouse(MOUSE_BUTTON_RIGHT, to, false)
	t = await _lesson(b, 7)
	await _click(t.target().get_center()) # Shield wall
	t = await _lesson(b, 8)
	await _click(t.target().get_center()) # the archers' card
	await _lesson(b, 9)
	_key(Controls.key_of(&"show_range"), true)
	await _frames(3)
	T.eq(Tutorial.step, 9, "still on the range while the key is down")
	_key(Controls.key_of(&"show_range"), false)
	await _lesson(b, 10)
	_key(Controls.key_of(&"blades"), true)
	_key(Controls.key_of(&"blades"), false)
	await _lesson(b, 11)
	_key(Controls.key_of(&"blades"), true)
	_key(Controls.key_of(&"blades"), false)
	t = await _lesson(b, 12)
	await _click(t.target().get_center(), MOUSE_BUTTON_RIGHT) # the skeletons
	t = await _lesson(b, 13)
	await _click(t.target().get_center()) # the riders' card
	t = await _lesson(b, 14)
	await _click(t.target().get_center()) # Charge
	await _lesson(b, 15)
	T.eq(b.sim.sides[1].controller, "ai", "the foe fights back now")
	for i in 40000:
		if b.sim.over():
			break
		b.sim.step()
	T.ok(b._check_end(), "the small fight ends")
	T.eq(b.sim.winner(), b.human, "and is won (%.0f s)" % b.sim.time)
	t = await _lesson(b, 16)
	T.ok(not t._box.visible, "the box leaves the result panel free")
	T.eq(Settings.seen_tips, _seen, "no tip was marked")
	await tree.create_timer(1.1).timeout # the result panel's lock against stray presses
	await _click(t.target().get_center()) # Back to the menu
	T.eq(Tutorial.lesson, "", "over")


func test_campaign_lesson_from_start_to_end() -> void:
	T.eq(Tutorial.begin("campaign"), "res://game/campaign_scene.tscn", "the campaign scene")
	var s: CampaignScene = load("res://game/campaign_scene.tscn").instantiate()
	vp.add_child(s)
	await _frames(5)
	var c := s.current
	var t := await _lesson(s, 0)
	await _click(t.target().get_center()) # the army
	t = await _lesson(s, 1)
	await _click(t.target().get_center(), MOUSE_BUTTON_RIGHT)
	s.map.skip_playback()
	t = await _lesson(s, 2)
	await _click(t.target().get_center(), MOUSE_BUTTON_RIGHT) # the village
	s.map.skip_playback()
	t = await _lesson(s, 3)
	await _click(t.target().get_center(), MOUSE_BUTTON_LEFT, true)
	t = await _lesson(s, 4)
	await _click(t.target().get_center()) # Buildings
	t = await _lesson(s, 5)
	await _click(t.target().get_center()) # Build
	await tree.create_timer(0.4).timeout # the dialog's double-click guard
	t = await _lesson(s, 5)
	await _click(t.target().get_center()) # yes
	t = await _lesson(s, 6)
	await _click(t.target().get_center()) # Garrison and recruits
	t = await _lesson(s, 7)
	await _click(t.target().get_center()) # a troop card
	t = await _lesson(s, 8)
	await _click(t.target().get_center()) # Close
	t = await _lesson(s, 8)
	await _click(t.target().get_center()) # Back to the map
	t = await _lesson(s, 9)
	await _click(t.target().get_center()) # End turn
	await tree.create_timer(0.4).timeout
	t = await _lesson(s, 9)
	await _click(t.target().get_center()) # Yes
	s.map.skip_playback()
	t = await _lesson(s, 10)
	if s.map.selected != c.state.armies[0].id:
		await _click(t.target().get_center())
		t = await _lesson(s, 10)
	await _click(t.target().get_center(), MOUSE_BUTTON_RIGHT) # the walled town
	s.map.skip_playback()
	t = await _lesson(s, 11)
	await _click(t.target().get_center()) # Assault
	t = await _lesson(s, 12)
	T.ok(s.flow_visible(), "the pre-battle panel")
	T.ok(not t._box.get_global_rect().intersects(s.flow_panel_rect()), "the box leaves the panel's text free")
	await _click(s.flow_x.get_global_rect().get_center())
	await tree.create_timer(0.4).timeout
	t = await _lesson(s, 12)
	await _click(t.target().get_center()) # Auto-resolve: yes
	t = await _lesson(s, 13)
	T.eq(c.state.cities[Tutorial.FORT].owner, 0, "the walled town is taken")
	T.eq(DirAccess.get_files_at(DIR).size(), 0, "no save was written")
	T.eq(Settings.seen_tips, _seen, "no tip was marked")
	T.ok(not t._box.visible, "the box leaves the result panel free")
	await tree.create_timer(1.1).timeout # the result panel's lock against stray presses
	await _click(s.flow_a.get_global_rect().get_center()) # Continue
	await _frames(3)
	T.ok(t._box.visible, "the last words show on the map")
	s.open_menu()
	T.ok(
		s.menu_button("save1").disabled and s.menu_button("loadauto").disabled,
		"nothing to save or load in a lesson",
	)
	s.menu_button("quit").pressed.emit()
	s._ask_dlg.yes.pressed.emit()
	T.eq(Tutorial.lesson, "", "quitting ends the lesson")


func test_a_siege_fought_by_hand_keeps_the_step() -> void:
	Tutorial.begin("campaign")
	var c := CampaignScene.current
	Tutorial.step = 12
	Battle.pending = c.battle_setup(1.0) if not c.state.pending_battle.is_empty() else Presets.make(
		"skirmish",
		1,
	)
	Battle.return_scene = Tutorial.CAMPAIGN_SCENE
	var b: Battle = load("res://game/battle.tscn").instantiate()
	vp.add_child(b)
	await _frames(3)
	var t: Tutorial = b.get_node("Tutorial")
	T.ok(t.text().contains("ram"), "it says how the siege is won: " + t.text())
	T.eq(Tutorial.step, 12, "the campaign's step waits")
	b.leave()
	T.eq(Tutorial.lesson, "campaign", "back to the campaign, the lesson goes on")


func test_skip_ends_either_lesson_at_once() -> void:
	for kind in ["battle", "campaign"]:
		var path := Tutorial.begin(kind)
		var host: Node = load(path).instantiate()
		vp.add_child(host)
		await _frames(5)
		var t: Tutorial = host.get_node("Tutorial")
		await _click(t.skip_button().get_global_rect().get_center())
		T.eq(Tutorial.lesson, "", kind + ": skipped")
		T.ok(not host.has_node("Tutorial"), kind + ": the box is gone")
		T.ok(Battle.pending == null and CampaignScene.current == null, kind + ": nothing left over")
		host.free()


func test_leaving_the_battle_lesson_ends_it() -> void:
	Tutorial.begin("battle")
	var b: Battle = load("res://game/battle.tscn").instantiate()
	vp.add_child(b)
	T.ok(not Battle.in_campaign(), "a lesson battle is not a campaign's")
	b._leave_ok_at = 0
	b.leave()
	T.eq(Tutorial.lesson, "", "leaving ends the lesson")

# ---------- the menu ----------


func test_lessons_are_offered_once() -> void:
	var m: MainMenu = load("res://game/main_menu.tscn").instantiate()
	m.save_dir = DIR
	m.settings_path = DIR.path_join("settings.cfg")
	vp.add_child(m)
	await _frames(3)
	T.ok(not m.slot_button("back"), "a test's menu asks nothing by itself")
	T.ok(not Settings.tutorial_offered, "not offered yet")
	m.offer_lessons()
	await _frames(3)
	T.ok(
		m.slot_button("battle").is_visible_in_tree()
		and m.slot_button("campaign").is_visible_in_tree(),
		"both lessons",
	)
	await _click(m.slot_button("back").get_global_rect().get_center()) # Not now
	T.ok(not m.slot_button("back").is_visible_in_tree(), "closed")
	Settings.load_settings(m.settings_path)
	T.ok(Settings.tutorial_offered, "and remembered")
	await _click(m.button("lessons").get_global_rect().get_center())
	T.ok(m.slot_button("battle").is_visible_in_tree(), "the Lessons button opens them again")
