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
	T.ok(t.get_stylebox(&"normal", &"Button") is OakPlate, "buttons are oak boards")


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
		var same := UiTheme.key_name(a) == UiTheme.pad_name(a) # "X" and "X": one name
		T.eq(h.split(" · ").size(), keys + pads - (1 if same and keys + pads == 2 else 0), "%s: key and pad both named in '%s'" % [a, h])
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
	T.ok(vp.gui_get_focus_owner() != back, "focus is not on Back")


func test_quick_battle_back_is_last() -> void:
	var q: Control = load("res://game/quick_battle.tscn").instantiate()
	vp.add_child(q)
	T.ok(q._buttons[0].text != "Back", "the first button is a battle")
	var back: Button = q._buttons[-1]
	T.eq(back.text, "Back", "Back is there")
	_readable(q, "quick battle")


func test_main_menu_text_is_readable() -> void:
	var m := _menu()
	_readable(m, "main menu")
	m._open_load()
	_readable(m, "load view")


func test_pause_menu_text_is_readable() -> void:
	CampaignScene.current = Campaign.create(1)
	var s: CampaignScene = load("res://game/campaign_scene.tscn").instantiate()
	vp.add_child(s)
	s.open_menu()
	_readable(s._menu, "pause menu")
	var resume := s.menu_button("resume")
	T.eq(vp.gui_get_focus_owner(), resume, "Resume has the focus")


func test_every_faction_has_its_menu_picture_and_places() -> void:
	for kind: String in GameData.FACTIONS:
		var dir: String = UiTheme.MENU_PICTURES + kind + "/"
		for key in ["street", "new", "continue", "load", "quick", "options", "quit"]:
			T.ok(ResourceLoader.exists(dir + key + ".webp"), "%s: the picture %s" % [kind, key])
		T.ok(ResourceLoader.exists(dir + "places.json"), "%s: places.json" % kind)
		var places: Dictionary = (load(dir + "places.json") as JSON).data
		for field in ["size", "title", "signs", "fires", "smoke", "flame", "light", "embers", "ash"]:
			T.ok(places.has(field), "%s: places.json has %s" % [kind, field])
		T.ok(not places.get("fires", []).is_empty(), "%s: something burns" % kind)


func test_every_sign_is_inside_the_window_and_none_overlap() -> void:
	SaveGame.save(Campaign.create(1).state, "slot1", DIR) # Continue hangs too
	for kind: String in GameData.FACTIONS:
		UiTheme.menu_kind = kind
		var m := _menu()
		var places: Dictionary = (load(UiTheme.menu_folder() + "places.json") as JSON).data
		var boards: Array[Rect2] = []
		for key in ["new", "continue", "load", "quick", "options", "quit"]:
			var what := "%s, %s" % [kind, key]
			var b := m.button(key)
			T.ok(b.is_visible_in_tree() and b.text != "", "%s hangs with its name" % what)
			T.ok(SCREEN.encloses(b.get_global_rect()), "%s: the whole sign is in a 16:10 window: %s" % [what, b.get_global_rect()])
			var words := m._street.get_global_transform() * MainMenu._rect(places.signs[key].words)
			var wide := b.get_theme_font(&"font").get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size(&"font_size")).x
			T.ok(wide <= places.signs[key].words[2], "%s: the name fits on its board (%d of %d)" % [what, wide, places.signs[key].words[2]])
			for other in boards:
				T.ok(not other.intersects(words), "%s: its board is free" % what)
			boards.append(words)
		m.free()
	UiTheme.menu_kind = ""


func test_pointing_at_a_sign_lights_only_that_one() -> void:
	var m := _menu()
	m.button("quick").mouse_entered.emit()
	T.eq(vp.gui_get_focus_owner(), m.button("quick"), "the sign pointed at has the focus")


func test_the_load_list_locks_the_signs() -> void:
	var m := _menu()
	T.ok(not m._panel.visible, "no empty parchment over the street")
	m._open_load()
	T.ok(m._panel.visible, "the list is on parchment")
	var next := vp.gui_get_focus_owner().find_next_valid_focus()
	T.ok(next == null or m._slots.is_ancestor_of(next), "the signs behind the list are out of reach")
	m._close_load()
	T.ok(not m._panel.visible, "the parchment is gone")
	T.eq(vp.gui_get_focus_owner(), m.button("load"), "back on the Load sign")
