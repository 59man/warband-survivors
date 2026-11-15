extends RefCounted
## The iron-and-parchment theme: fonts load, key hints come from the InputMap, Back is never the first focus and Enter
## never means Back, text is >= 18 px and inside 1280x800 on the menus.

const DIR := "user://test_ui_theme"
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
	DirAccess.make_dir_recursive_absolute(DIR)
	for f in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR.path_join(f))


func teardown() -> void:
	vp.free()
	CampaignScene.current = null


func _menu() -> MainMenu:
	var m: MainMenu = load("res://game/main_menu.tscn").instantiate()
	m.save_dir = DIR
	m.settings_path = DIR.path_join("settings.cfg")
	vp.add_child(m)
	return m


func _widgets(root: Node, out: Array[Control] = []) -> Array[Control]:
	for ch in root.get_children():
		if (ch is Label or ch is Button) and (ch as Control).is_visible_in_tree():
			out.append(ch)
		_widgets(ch, out)
	return out


func _readable(root: Node, what: String) -> void:
	var seen := 0
	for w in _widgets(root):
		seen += 1
		T.ok(
			w.get_theme_font_size(&"font_size") >= 18,
			"%s: font size of '%s'" % [what, w.get("text")],
		)
		T.ok(
			SCREEN.encloses(w.get_global_rect()),
			"%s: '%s' inside 1280x800" % [what, w.get("text")],
		)
	T.ok(seen > 0, what + " has text")


func test_fonts_load() -> void:
	for kind in ["body", "bold", "head"]:
		var f := UiTheme.font(kind)
		T.ok(f != null and f.has_char("A".unicode_at(0)), kind + " font loads")
	var t := UiTheme.make()
	T.eq(t.default_font, UiTheme.font("body"), "body text is Alegreya")
	T.eq(t.get_font(&"font", &"Button"), UiTheme.font("bold"), "buttons are bold")
	T.ok(t.get_stylebox(&"panel", &"PanelContainer") is StyleBoxTexture, "panels are parchment")
	T.ok(t.get_stylebox(&"normal", &"Button") is StyleBoxTexture, "buttons are iron plates")


func test_hint_names_a_key_and_a_pad_button_for_every_action() -> void:
	var n := 0
	for a in InputMap.get_actions():
		if a.begins_with("ui_") or a.contains("/"):
			continue
		n += 1
		var keys := 0
		var pads := 0
		for e in InputMap.action_get_events(a):
			keys = 1 if e is InputEventKey else keys
			pads = 1 if (e is InputEventJoypadButton or e is InputEventJoypadMotion) else pads
		var h := UiTheme.hint(a)
		T.ok(h != "", "%s has a hint" % a)
		T.eq(h.split(" · ").size(), keys + pads, "%s: key and pad both named in '%s'" % [a, h])
	T.ok(n >= 29, "checked the Controls actions")
	T.eq(UiTheme.hint(&"map_city"), "C · Y", "a key and a pad button")
	T.eq(UiTheme.hint(&"pause"), "Esc · Start", "Esc is short")
	T.eq(UiTheme.hint(&"charge"), "F3 · RT", "a trigger is named")
	T.ok(UiTheme.hint(&"ui_cancel").begins_with("Esc"), "Back is Esc")
	T.ok(UiTheme.hint(&"ui_cancel").ends_with("B"), "and B")
	T.eq(UiTheme.hint(&"no_such_action"), "", "unknown action: nothing")


func test_enter_accepts_and_never_goes_back() -> void:
	for key in [KEY_ENTER, KEY_KP_ENTER]:
		var e := InputEventKey.new()
		e.keycode = key
		e.physical_keycode = key
		T.ok(not InputMap.event_is_action(e, &"ui_cancel"), "Enter is not ui_cancel")
		T.ok(InputMap.event_is_action(e, &"ui_accept"), "Enter is ui_accept")


func test_main_menu_first_focus_is_not_back() -> void:
	var m := _menu()
	T.eq(vp.gui_get_focus_owner(), m.button("new"), "New campaign has the focus")
	SaveGame.save(Campaign.create(1).state, "slot1", DIR)
	var m2 := _menu()
	m2._open_load()
	T.eq(vp.gui_get_focus_owner(), m2.slot_button("slot1"), "the load view starts on a save")
	var back: Button = null
	for b in _widgets(m2._slots):
		if b is Button and b.text == "Back":
			back = b
	T.ok(back != null, "the load view has a Back button")
	T.ok(
		back.get_child(0) is Label and (back.get_child(0) as Label).text.begins_with("Esc"),
		"Back shows Esc",
	)
	T.ok(vp.gui_get_focus_owner() != back, "focus is not on Back")


func test_quick_battle_back_is_last_and_shows_esc() -> void:
	var q: Control = load("res://game/quick_battle.tscn").instantiate()
	vp.add_child(q)
	T.ok(q._buttons[0].text != "Back", "the first button is a battle")
	var back: Button = q._buttons[-1]
	T.eq(back.text, "Back", "Back is there")
	T.ok((back.get_child(0) as Label).text.begins_with("Esc"), "Back shows Esc")
	_readable(q, "quick battle")


func test_main_menu_text_is_readable() -> void:
	var m := _menu()
	_readable(m, "main menu")
	m._open_load()
	_readable(m, "load view")


func test_pause_menu_text_is_readable_and_resume_names_its_key() -> void:
	CampaignScene.current = Campaign.create(1)
	var s: CampaignScene = load("res://game/campaign_scene.tscn").instantiate()
	vp.add_child(s)
	s.open_menu()
	_readable(s._menu, "pause menu")
	var resume := s.menu_button("resume")
	T.eq(vp.gui_get_focus_owner(), resume, "Resume has the focus")
	T.ok((resume.get_child(0) as Label).text.begins_with("Esc"), "Resume shows Esc")
