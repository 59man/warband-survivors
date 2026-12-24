extends RefCounted
## Phase 7 Task 9 (Ruling 16): control groups up to eight. Slots 1 to 6 start from GameData.CLASSES (4 is All), 7 to 9 empty;
## a card shows only for a slot with men.
## Review Focus 5: D-pad 1 to 4 unchanged, Ctrl+N over a default slot.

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


## A battle (deployment over) in which side 0 has `units`; the other side is the roster's.
func start(units: Dictionary) -> Battle:
	var setup := Presets.make("roster", 1)
	setup.sides[0].units = units
	var b: Battle = load("res://game/battle.tscn").instantiate()
	vp.add_child(b)
	b.start(setup)
	b._deploy_done()
	b.hud.refresh_bar()
	return b


## Phase D2 Task 9: groups start empty; these tests need class-following groups (as the old defaults), so they set them.
func classes(b: Battle) -> void:
	b.group_slots = { 1: "inf", 2: "rng", 3: "cav", 4: "all", 5: "mage", 6: "siege" }
	b.hud.refresh_bar()


func press(key: Key, ctrl := false) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = key
		e.keycode = key
		e.ctrl_pressed = ctrl
		e.pressed = down
		vp.push_input(e, true)


func shown(b: Battle) -> Array:
	b.hud.refresh_bar()
	var out := []
	for i in range(1, Controls.GROUP_SLOTS + 1):
		if b.hud.bar.regiment_cards().any(func(c: UnitCard) -> bool: return c.group_number == i):
			out.append(i)
	return out


func test_groups_start_empty_and_the_cards_are_ungrouped() -> void:
	var b := start({ recruit = 10, hunter = 10, squire = 10, lamp_sister = 4, ram = 2 })
	T.eq(shown(b), [], "no numbered box in a new battle")
	T.ok(b.group_slots.is_empty(), "no group at all")
	T.ok(b.hud.bar.regiment_cards().all(func(c: UnitCard) -> bool: return c.group_number == 0), "every regiment is ungrouped")


func test_a_class_group_has_no_box_for_a_class_with_no_men() -> void:
	var b := start({ recruit = 10, spearman = 10 })
	classes(b)
	T.eq(shown(b), [1], "no box for a class with no men")


func test_dpad_keeps_the_first_four() -> void:
	for i in 9:
		var pads := InputMap.action_get_events(Controls.SELECT[i]).filter(func(e: InputEvent) -> bool: return e is InputEventJoypadButton)
		T.eq(pads.size(), 1 if i < 4 else 0, "select_%d pad buttons" % (i + 1))




func test_ctrl_number_over_a_default_slot_replaces_it() -> void:
	var b := start({ recruit = 20, hunter = 10, lamp_sister = 3 })
	classes(b)
	var ids: Array[int] = b.sim.group_ids(0, "inf").slice(0, 4)
	b.select_units(ids)
	press(KEY_5, true)
	T.eq(b.group_slots[5], ids, "Ctrl+5 saved four infantry over the mages")
	b.select_units([] as Array[int])
	press(KEY_5)
	T.eq(b.selection, ids, "5 selects them")
	b.hud.refresh_bar()
	T.eq(shown(b), [2, 5], "the badge 5 sits on them, 1 has no regiment left")


## Owner note 17: a click on the Captain's portrait selects him, a second one brings the camera to him.
func test_the_captains_portrait_selects_him_and_brings_the_camera() -> void:
	var b := start({ recruit = 20 })
	var hero: SimUnit = b.sim.sides[0].hero
	b.camera.focus = hero.pos + Vector2(60, 20)
	var far: Vector2 = b.camera.focus
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	var face: Control = b.hud._captain._portrait
	face.gui_input.emit(click)
	T.eq(b.selection, [hero.id] as Array[int], "he is selected")
	T.eq(b.camera.focus, far, "the camera stays")
	face.gui_input.emit(click)
	T.eq(b.camera.focus, hero.pos, "the second click brings it")
	b.select_units(b.sim.group_ids(0, "inf"))
	var n: int = b.selection.size()
	click.shift_pressed = true
	face.gui_input.emit(click)
	T.eq(b.selection.size(), n + 1, "Shift adds him")
