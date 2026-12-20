extends RefCounted
## Phase 7 Task 9 (Ruling 16): control groups up to eight. Slots 1 to 6 start from GameData.CLASSES (4 is All), 7 to 9 empty;
## a card shows only for a slot with men; Split (F11, the Split plate) gives each subclass of the selected group a slot.
## Review Focus 5: no free slot, a split slot whose men die, D-pad 1 to 4 unchanged, Ctrl+N over a default slot.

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


## The units of side 0 in slot `slot`'s list.
func subs_of(b: Battle, slot: int) -> Dictionary:
	var out := { }
	for id: int in b.slot_ids(slot):
		var d: Dictionary = GameData.UNITS[b.sim.units[id].key]
		var s: String = d.get("sub", d.cls)
		out[s] = out.get(s, 0) + 1
	return out


# ---------- Battle.split_slots, the pure part ----------


func test_split_slots_fills_seven_and_eight_and_keeps_the_largest() -> void:
	var taken := { 1: "inf", 2: "rng", 3: "cav", 4: "all", 5: "mage", 6: "siege" }
	T.eq(Battle.split_slots(taken, { levy = 20, spear = 10, swarm = 5 }), { spear = 7, swarm = 8 }, "levy stays, 7 and 8")
	T.eq(Battle.split_slots(taken, { levy = 5, spear = 10, swarm = 20 }), { spear = 7, levy = 8 }, "the biggest of three keeps the slot")


func test_split_slots_ties_and_order() -> void:
	var taken := { 1: "inf", 4: "all" }
	T.eq(Battle.split_slots(taken, { b = 5, a = 5 }), { b = 7 }, "a tie keeps the first name")
	T.eq(Battle.split_slots(taken, { a = 9, b = 8, c = 7, d = 6, e = 5, f = 4 }), { b = 7, c = 8, d = 9, e = 5, f = 6 }, "7, 8, 9, then 5 and 6")


func test_split_slots_takes_only_the_free_slots() -> void:
	T.eq(Battle.split_slots({ 1: "inf", 7: [1], 8: [2] }, { a = 9, b = 8, c = 7 }), { b = 9, c = 5 }, "7 and 8 are taken")
	T.eq(Battle.split_slots({ 1: "inf", 5: "mage", 6: "siege", 7: [1], 8: [2], 9: [3] }, { a = 9, b = 8 }), { }, "no free slot: nothing moves")
	T.eq(Battle.split_slots({ 1: "inf" }, { a = 9 }), { }, "one subclass: nothing to split")


# ---------- the slots of an army ----------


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
	T.eq(
		InputMap.action_get_events(&"split").filter(func(e: InputEvent) -> bool: return e is InputEventJoypadButton).size(),
		0,
		"Split is keyboard only until phase 11",
	)
	T.eq(UiTheme.key_name(&"split"), "F11", "F11")


# ---------- Split ----------


func test_split_an_infantry_group_of_three_subclasses() -> void:
	var b := start({ recruit = 20, spearman = 10, swarm = 5 })
	classes(b)
	press(KEY_1)
	press(KEY_F11)
	T.eq(subs_of(b, 1), { levy = 20 }, "the largest keeps 1")
	T.eq(subs_of(b, 7), { spear = 10 }, "next in 7")
	T.eq(subs_of(b, 8), { swarm = 5 }, "then 8")
	T.ok(not b.group_slots.has(9), "9 stays empty")
	T.eq(b.selected_slot, 1, "the kept slot is selected")
	T.eq(b.selection.size(), 20, "and its men")
	b.hud.refresh_bar()
	T.eq(shown(b), [1, 7, 8], "boxes for 1, 7 and 8")
	T.eq(b.hud.bar.men_in(7), 10, "7 counts its ten")


func test_split_from_the_plate() -> void:
	var b := start({ recruit = 20, spearman = 10 })
	classes(b)
	press(KEY_1)
	b.hud.refresh_bar()
	var p := b.hud.bar.plate(&"split")
	T.ok(not p.disabled, "a selection: the plate is on")
	p.pressed.emit()
	T.eq(subs_of(b, 7), { spear = 10 }, "the plate splits as the key does")


func test_split_of_one_subclass_or_all_changes_nothing() -> void:
	var b := start({ recruit = 20, hunter = 10, archer = 10 })
	classes(b)
	press(KEY_2) # archers and hunters are both bows
	press(KEY_F11)
	T.ok(b.group_slots[2] is String, "one subclass: slot 2 still follows its class")
	T.ok(not b.group_slots.has(7), "nothing in 7")
	press(KEY_4)
	press(KEY_F11)
	T.ok(not b.group_slots.has(7), "All is not split")
	b.select_units([] as Array[int])
	press(KEY_F11)
	T.ok(not b.group_slots.has(7), "no selection: nothing")


func test_split_with_no_free_slot_leaves_the_rest_in_place() -> void:
	var b := start({ recruit = 20, spearman = 10, swarm = 5, hunter = 5, lamp_sister = 3 })
	classes(b)
	var ids: Array[int] = b.sim.group_ids(0, "rng")
	for slot in [6, 7, 8, 9]: # four own groups, and 5 holds the mages
		b.select_units(ids)
		b.save_group(slot)
	press(KEY_1)
	press(KEY_F11)
	T.ok(b.group_slots[1] is String, "slot 1 still follows the infantry")
	T.eq(subs_of(b, 1), { levy = 20, spear = 10, swarm = 5 }, "every man stays")
	T.ok(not (b.group_slots[7] as Array).has(b.sim.group_ids(0, "inf")[0]), "no infantry in 7")


func test_a_split_slot_whose_men_die_shows_no_card() -> void:
	var b := start({ recruit = 20, spearman = 10, swarm = 5 })
	classes(b)
	press(KEY_1)
	press(KEY_F11)
	for id: int in b.slot_ids(8):
		b.sim.units[id].dead = true
	b.hud.refresh_bar()
	T.eq(shown(b), [1, 7], "8 is gone from the bar")
	T.eq(b.slot_ids(8).size(), 0, "and selects nothing")
	b.select_slot(1)
	press(KEY_F11)
	T.eq(subs_of(b, 8), { }, "a second split with one subclass left does nothing")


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


func test_split_of_a_saved_group_with_the_captain() -> void:
	var b := start({ recruit = 20, spearman = 10 })
	var ids: Array[int] = b.sim.group_ids(0, "inf").duplicate()
	ids.append(b.sim.sides[0].hero.id)
	b.select_units(ids)
	press(KEY_7, true)
	press(KEY_7)
	press(KEY_F11)
	T.eq(subs_of(b, 7), { levy = 20 }, "the largest keeps 7")
	T.eq(b.slot_ids(8).size(), 10, "the spears in 8")
	T.eq(b.slot_ids(9), [b.sim.sides[0].hero.id] as Array[int], "the Captain in 9")
