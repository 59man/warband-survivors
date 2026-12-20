extends RefCounted
## Phase D Part 2 Task 7: the hero card (ui/hero_panel.gd) and the campaign's equip / unequip rules. Needs the tree: a
## real click and drag go through the viewport.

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


## A panel on the Humans' start army (Campaign.create builds the champion).
func _panel(c: Campaign) -> HeroPanel:
	var p := HeroPanel.new()
	vp.add_child(p)
	p.show_army(c, c.state.armies[0].id)
	return p


func _click(control: Control) -> void:
	var at := control.get_global_rect().get_center()
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		e.global_position = at
		vp.push_input(e, true)


## A press on `from` and a release on `to` (a drag).
func _drag(from: Control, to: Control) -> void:
	var a := from.get_global_rect().get_center()
	var b := to.get_global_rect().get_center()
	for e: Array in [[a, true], [b, false]]:
		var m := InputEventMouseButton.new()
		m.button_index = MOUSE_BUTTON_LEFT
		m.pressed = e[1]
		m.position = e[0]
		m.global_position = e[0]
		vp.push_input(m, true)


func test_hero_card_numbers_from_effect() -> void:
	var c := Campaign.create(1)
	var rec: Dictionary = c.state.armies[0].champion
	Heroes.wear(rec, "iron_wall") # shield: army_armour 1, army_morale 0.1
	rec.skills.append("forced_march") # points 2
	var p := _panel(c)
	var e := Heroes.effect(rec)
	var t := p.effect_text()
	T.ok(t.contains("+%d%% hero damage" % roundi(float(e.hero_dmg) * 100.0)), "the type's own start: " + t)
	T.ok(t.contains("+%d armour" % int(e.army_armour)), "the gear's armour: " + t)
	T.ok(t.contains("+%d%% troop morale" % roundi(float(e.army_morale) * 100.0)), "the gear's morale: " + t)
	T.ok(t.contains("+%d movement points" % int(e.points)), "the skill's movement: " + t)
	T.ok(not t.contains("strong") and not t.contains("weak"), "plain numbers, no strong / weak words: " + t)
	T.eq(p.level_text(), "Level 1", "the level")
	T.near(p.xp_share(), 0.0, 0.001, "no experience yet")
	T.eq(p.worn("shield"), "iron_wall", "the shield is worn")
	T.eq(p.skill_count(), 2, "the skill and the Captain's ability icons")
	p.free()


func test_equip_and_unequip() -> void:
	var c := Campaign.create(1)
	var id: int = c.state.armies[0].id
	var rec: Dictionary = c.state.armies[0].champion
	Heroes.wear(rec, "oathbreaker_axe") # a weapon: the weapon slot is empty, so it is worn
	Heroes.wear(rec, "warden_glaive") # another weapon: to the pack
	T.ok(not c.equip(id, 0, "helmet"), "a weapon does not go into the helmet slot")
	T.ok(c.equip(id, 0, "weapon"), "the pack weapon goes into the weapon slot")
	T.eq(rec.gear.weapon, "warden_glaive", "the new weapon is worn")
	T.eq(rec.pack[0], "oathbreaker_axe", "the old one swapped into the pack")
	T.ok(c.unequip(id, "weapon"), "and comes off again")
	T.eq(rec.gear.has("weapon"), false, "the slot is empty")
	T.ok(rec.pack.has("warden_glaive"), "the worn item went to the pack")
	T.ok(not c.unequip(id, "helmet"), "an empty slot has nothing to take off")
	T.ok(not c.equip(id, 99, "weapon"), "no such pack index")
	T.ok(not c.equip(9999, 0, "weapon"), "no such army")


func test_a_full_pack_keeps_the_item_worn() -> void:
	var c := Campaign.create(1)
	var id: int = c.state.armies[0].id
	var rec: Dictionary = c.state.armies[0].champion
	Heroes.wear(rec, "oathbreaker_axe") # weapon worn
	Heroes.wear(rec, "oaken_targe") # shield worn
	Heroes.wear(rec, "warden_glaive") # weapon slot full: to the pack
	Heroes.wear(rec, "rusted_falchion") # and a third
	Heroes.wear(rec, "iron_wall") # shield slot full: to the pack
	Heroes.wear(rec, "tower_shield") # and a fourth
	T.eq(rec.pack.size(), CampaignData.HERO_PACK, "the pack is full")
	T.ok(not c.unequip(id, "weapon"), "a full pack keeps the worn item on")
	T.ok(c.equip(id, 0, "weapon"), "but a pack item may still swap into a slot")
	T.eq(rec.gear.weapon, "warden_glaive", "the swapped-in weapon is worn")
	T.eq(rec.pack.size(), CampaignData.HERO_PACK, "the pack stays full (a swap)")


func test_a_click_moves_an_item_between_the_pack_and_a_slot() -> void:
	var c := Campaign.create(1)
	var rec: Dictionary = c.state.armies[0].champion
	Heroes.wear(rec, "oathbreaker_axe") # worn
	Heroes.wear(rec, "warden_glaive") # to the pack
	var p := _panel(c)
	await tree.process_frame
	_click(p.pack_button(0))
	await tree.process_frame
	T.eq(p.worn("weapon"), "warden_glaive", "a click on a pack item wears it")
	T.eq(p.pack_items(), ["oathbreaker_axe"] as Array[String], "the worn one swapped into the pack")
	_click(p.slot_button("weapon"))
	await tree.process_frame
	T.eq(p.worn("weapon"), "", "a click on a worn item takes it off")
	T.eq(p.pack_items().size(), 2, "both items are in the pack")
	p.free()


func test_a_drag_from_the_pack_to_a_slot() -> void:
	var c := Campaign.create(1)
	var rec: Dictionary = c.state.armies[0].champion
	Heroes.wear(rec, "oathbreaker_axe") # worn
	Heroes.wear(rec, "warden_glaive") # to the pack
	var p := _panel(c)
	await tree.process_frame
	_drag(p.pack_button(0), p.slot_button("weapon"))
	await tree.process_frame
	T.eq(p.worn("weapon"), "warden_glaive", "the dragged weapon is worn")
	T.eq(p.pack_items(), ["oathbreaker_axe"] as Array[String], "the old one is in the pack")
	p.free()


func test_the_card_marks_a_pending_level() -> void:
	var c := Campaign.create(1)
	var rec: Dictionary = c.state.armies[0].champion
	var p := _panel(c)
	T.ok(not p.level_pending(), "nothing pending")
	T.ok(not p.level_button().visible, "no Level up plate")
	rec.pending = 1
	p.show_army(c, c.state.armies[0].id)
	T.ok(p.level_pending(), "the gold dot is lit")
	T.ok(p.level_button().visible, "and the Level up plate shows")
	p.free()


## BUG-15: Enter on a focused gear or pack button does what a click does; the focus shows (drawn, not a stylebox).
func test_enter_equips_and_unequips() -> void:
	var c := Campaign.create(1)
	var rec: Dictionary = c.state.armies[0].champion
	Heroes.wear(rec, "oathbreaker_axe")
	Heroes.wear(rec, "warden_glaive") # to the pack
	var p := _panel(c)
	await tree.process_frame
	var pack := p.pack_button(0)
	T.eq(pack.focus_mode, Control.FOCUS_ALL, "a pack button takes the focus")
	pack.grab_focus()
	_enter()
	T.eq(p.worn("weapon"), "warden_glaive", "Enter on a pack item wears it")
	var slot := p.slot_button("weapon")
	slot.grab_focus()
	_enter()
	T.eq(p.worn("weapon"), "", "Enter on a worn item takes it off")
	p.free()


func _enter() -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = KEY_ENTER
		e.keycode = KEY_ENTER
		e.pressed = down
		vp.push_input(e, true)


## BUG-51: an ability the hero type has and a skill grants again shows once.
func test_a_repeated_ability_shows_once() -> void:
	var c := Campaign.create(1)
	var rec: Dictionary = c.state.armies[0].champion
	rec.type = "cairn_lord" # blows the war horn already
	rec.skills.append("horn_blast") # and the skill grants the war horn
	var p := _panel(c)
	await tree.process_frame
	T.eq(p.skill_count(), 2, "the skill's icon and the war horn once")
	p.free()


## BUG-51: dropping an item on a slot it does not fit says so on the slot.
func test_a_wrong_slot_drop_says_why() -> void:
	var c := Campaign.create(1)
	var rec: Dictionary = c.state.armies[0].champion
	Heroes.wear(rec, "oathbreaker_axe")
	Heroes.wear(rec, "warden_glaive") # to the pack
	var p := _panel(c)
	await tree.process_frame
	_drag(p.pack_button(0), p.slot_button("helmet"))
	T.ok("weapon" in p.slot_button("helmet").tooltip_text, "the helmet slot's tooltip names the right slot")
	p.free()
