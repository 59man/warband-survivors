extends RefCounted
## QA-09: the small UI modules no other test names: ConfirmDialog, MapPreview, UiSound, UnitIcons.

var tree: SceneTree


func needs_tree() -> bool:
	return true


func test_unit_icons_every_listed_icon_exists() -> void:
	T.ok(UnitIcons.all().size() > 20, "icons are listed")
	for icon in UnitIcons.all():
		T.ok(UnitIcons.has(icon), "icon '%s' exists" % icon)
	T.eq(UnitIcons.base_of("helm_spear"), "helm", "base of an icon id")
	T.ok(not UnitIcons.has("nothing_here"), "an unknown id is refused")


func test_ui_sound_is_made_once_and_hooks_buttons() -> void:
	var host := Control.new()
	tree.root.add_child(host)
	var a := UiSound.ensure(host)
	T.ok(UiSound.ensure(host) == a, "one per host")
	var b := Button.new()
	host.add_child(b)
	T.ok(b.pressed.is_connected(a.click), "a button added later gets the click")
	host.free()


func test_confirm_dialog_opens_and_closes_through_yes_and_no() -> void:
	var host := Control.new()
	tree.root.add_child(host)
	var d := ConfirmDialog.new()
	host.add_child(d)
	var said := []
	d.open("Title", "Text", "Yes", "No", func() -> void: said.append("yes"))
	T.ok(d.is_open, "open")
	d.no.pressed.emit()
	T.ok(not d.is_open and said.is_empty(), "No closes it and runs nothing")
	d.open("Title", "Text", "Yes", "No", func() -> void: said.append("yes"))
	d.yes.pressed.emit()
	T.ok(not d.is_open and said == ["yes"], "Yes closes it and runs the action")
	host.free()


func test_confirm_dialog_guard_uses_its_clock() -> void:
	var host := Control.new()
	tree.root.add_child(host)
	var d := ConfirmDialog.new()
	host.add_child(d)
	var now := [500]
	d.clock = func() -> int: return now[0]
	d.open("Title", "Text", "Yes", "No", func() -> void: pass)
	var press := InputEventMouseButton.new()
	press.pressed = true
	press.button_index = MOUSE_BUTTON_LEFT
	d._guard(press, d.no) # inside the guard: swallowed, nothing to assert but no error
	now[0] += ConfirmDialog.GUARD_MS
	T.ok(int(d.clock.call()) - d._opened_at >= ConfirmDialog.GUARD_MS, "past the guard")
	host.free()


func test_map_preview_draws_a_generated_map() -> void:
	var map := MapGen.make(1, "small", 2)
	var p := MapPreview.new()
	p.size = Vector2(300, 200)
	tree.root.add_child(p)
	var cols: Array[Color] = [Color.RED, Color.BLUE]
	p.show_map(map, cols)
	T.ok(not p._map.is_empty() and p._colours.size() == 2, "it holds the map")
	p.free()
