extends RefCounted
## Phase C Task 6: the battle command bar (ui/command_bar.gd) and its unit cards (ui/unit_card.gd). Clicks go through the
## viewport, the path a real click takes.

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


func start(preset: String) -> Battle:
	var b: Battle = load("res://game/battle.tscn").instantiate()
	vp.add_child(b)
	b.start(Presets.make(preset, 1))
	b.group_slots = { 1: "inf", 2: "rng", 3: "cav", 4: "all", 5: "mage", 6: "siege" } # phase D2 Task 9: groups start empty; these tests use the class groups
	b._deploy_done()
	return b


## Two frames: containers sort a frame after a change.
func settle() -> void:
	for i in 2:
		await tree.process_frame


func click(c: Control, shift := false) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = c.get_global_rect().get_center()
		e.pressed = down
		e.shift_pressed = shift
		vp.push_input(e, true)


func test_card_states() -> void:
	var c := UnitCard.new()
	vp.add_child(c)
	c.set_troop("sword", 1999, 0.5, 0, Color.RED)
	T.eq(c.count_text(), "1999", "count")
	T.eq(c.custom_minimum_size, Vector2(72, 96), "card size")
	T.eq(c.border_colour(), UnitCard.STEADY, "steady: iron border")
	c.set_troop("sword", 12, 0.5, 1, Color.RED)
	T.eq(c.count_text(), "12", "count follows")
	T.eq(c.border_colour(), UnitCard.AMBER, "wavering: amber")
	c.set_troop("sword", 12, 0.5, 2, Color.RED)
	T.eq(c.border_colour(), UnitCard.RED, "routed or crumbling: red")
	T.eq(c.outline_colour(), Color.TRANSPARENT, "not selected: no gold")
	c.selected = true
	T.eq(c.outline_colour(), UiTheme.GOLD, "selected: gold")
	T.eq(c.border_colour(), UnitCard.RED, "the state still shows")


## Each plate runs the Battle path of its key: Hold holds the selection (at the screen centre, the plate is under the
## pointer), shapes go through set_shape, the war cry through use_ability. Formation plates need held troops.
func test_bar_orders() -> void:
	var b := start("skirmish")
	var s := b.sim
	var bar: CommandBar = b.hud.bar
	b.select_group("inf")
	b._slow_tick()
	await settle()
	T.eq(
		bar.plate(&"charge").tooltip_text,
		"Charge (%s)" % UiTheme.key_name(&"charge"),
		"tooltip names the key",
	)
	T.ok(bar.plate(&"charge").text == "", "no text on a plate")
	click(bar.plate(&"charge"))
	T.eq(s.order_of(0, "inf"), BattleSim.Order.CHARGE, "Charge")
	b._slow_tick()
	T.ok(bar.plate(Controls.shape_action("wall")).disabled, "nobody holds: formation plates off")
	click(bar.plate(&"follow"))
	T.eq(s.order_of(0, "inf"), BattleSim.Order.FOLLOW, "Follow")
	click(bar.plate(&"hold"))
	T.eq(s.order_of(0, "inf"), BattleSim.Order.HOLD, "Hold")
	T.ok(s.anchor_of(0, "inf").distance_to(b.camera.centre_point()) < 0.5, "at the screen centre")
	b._slow_tick()
	T.ok(not bar.plate(Controls.shape_action("wall")).disabled, "held troops: formation plates on")
	for k: String in ["wall", "loose", "line"]:
		click(bar.plate(Controls.shape_action(k)))
		T.eq(s.shape_of(0, "inf"), k, "shape " + k)
	click(bar.plate(&"charge"))
	click(bar.plate(&"halt"))
	T.eq(s.order_of(0, "inf"), BattleSim.Order.HOLD, "Halt holds where they stand")
	click(bar.plate(&"ability"))
	T.ok(s.ability_wait(0, 0) > 0.0, "war cry used")
	b._slow_tick()
	T.ok(bar.plate(&"ability").disabled, "war cry waits")
	T.eq(
		bar.cooldown_text(),
		str(ceili(s.ability_wait(0, 0))),
		"the plate shows the seconds left",
	)


## Phase D2 review fix: the ability plates read the side's real ability list (its type's own and its skill-granted ones)
## and a second plate shows when the side has two.
func test_ability_plates() -> void:
	# a ranger has no ability of its own; the skill horn_blast grants war_horn
	var st := Presets.make("skirmish", 1)
	st.sides[0].hero = "ranger"
	st.sides[0].abilities = ["war_horn"]
	var b: Battle = load("res://game/battle.tscn").instantiate()
	vp.add_child(b)
	b.start(st)
	b._deploy_done()
	b._slow_tick()
	T.eq(b.hud._ability(0, 0).get("name", ""), "War horn", "the skill's ability is the first plate")
	T.eq((b.hud.bar.plate(&"ability") as CommandBar.Plate).kind, "charge", "its war_horn icon")
	T.ok(not b.hud.bar.plate(&"ability_2").visible, "no second plate with one ability")
	# a marshal's own ability plus a skill's: two plates
	var st2 := Presets.make("skirmish", 1)
	st2.sides[0].hero = "marshal"
	st2.sides[0].abilities = ["hold_the_line", "war_horn"]
	var b2: Battle = load("res://game/battle.tscn").instantiate()
	vp.add_child(b2)
	b2.start(st2)
	b2._deploy_done()
	b2._slow_tick()
	T.eq(b2.hud._ability(0, 1).get("name", ""), "War horn", "the second ability")
	T.ok(b2.hud.bar.plate(&"ability_2").visible, "the second plate shows with two abilities")
	click(b2.hud.bar.plate(&"ability_2"))
	T.ok(b2.sim.ability_wait(0, 1) > 0.0, "clicking it uses ability 1")


func test_bar_groups() -> void:
	var b := start("skirmish")
	var bar: CommandBar = b.hud.bar
	b._slow_tick()
	await settle()
	click(bar.head(2)) # a box's heading is the group: a click selects it
	T.eq(b.selection, b.slot_ids(2), "a click selects the group")
	T.eq(b.selected_slot, 2, "from slot 2")
	T.eq(bar.head(2).focus_mode, Control.FOCUS_NONE, "a heading never takes focus: number keys select")
	T.eq(bar.cards_in(2)[0].focus_mode, Control.FOCUS_NONE, "nor does a card")
	b._slow_tick()
	T.ok(bar.head(2).selected and not bar.head(1).selected, "its heading is gold")
	click(bar.head(1), true)
	T.eq(b.selection.size(), b.slot_ids(1).size() + b.slot_ids(2).size(), "Shift adds")
	T.eq(bar.men_in(2), b.slot_ids(2).size(), "the cards of the box count the living")
	var icons := bar.cards_in(1).map(func(c: UnitCard) -> String: return c.ink_icon())
	T.ok(icons.has(GameData.UNITS[b.sim.units[b.slot_ids(1)[0]].key].icon), "icon from the unit data")


## The GUI hands a release to a card only when the press began on it, so a box let go over the bar still selects.
func test_a_box_let_go_over_the_bar_still_selects() -> void:
	var b := start("skirmish")
	b._slow_tick()
	await settle()
	var a := Vector2(1, 1)
	var to := Vector2.ZERO # the right-most regiment card: the box spans the army
	for slot in range(1, Controls.GROUP_SLOTS + 1):
		for c in b.hud.bar.cards_in(slot):
			if c.get_global_rect().get_center().x > to.x:
				to = c.get_global_rect().get_center()
	var want := b.units_in_box(a, to)
	T.ok(not want.is_empty(), "the box holds own units")
	for step in [[true, a], [null, to], [false, to]]:
		var e: InputEvent
		if step[0] == null:
			var m := InputEventMouseMotion.new()
			m.position = to
			m.button_mask = MOUSE_BUTTON_MASK_LEFT
			e = m
		else:
			var k := InputEventMouseButton.new()
			k.button_index = MOUSE_BUTTON_LEFT
			k.position = step[1]
			k.pressed = step[0]
			e = k
		vp.push_input(e, true)
	want.sort()
	T.eq(b.selection, want, "selected on release")
	T.eq(b.selected_slot, 0, "not the card's group")
	T.ok(not b.hud.box_visible(), "box gone")


## Ruling 10: each command bar card shows its control-group number in a dark tab; a card without one (0) has no tab.
func test_card_group_number() -> void:
	var c := UnitCard.new()
	vp.add_child(c)
	c.set_troop("sword", 3, 1.0, 0, Color.RED)
	T.eq(c.group_tab_text(), "", "no tab unless a group number is set")
	c.group_number = 7
	T.eq(c.group_tab_text(), "7", "the tab shows the slot")
	c.group_number = 0
	T.eq(c.group_tab_text(), "", "0 means no tab again")


func groups_of(boxes: int, regiments: int, men: int) -> Array[Dictionary]:
	var groups: Array[Dictionary] = []
	for i in boxes:
		var cards: Array[Dictionary] = []
		for r in regiments:
			cards.append({ band = i * 100 + r, icon = "sword", men = men, full = men, morale = 0.7, state = (i + r) % 3, selected = i == 0, name = "Swordsmen" })
		groups.append({ slot = i + 1, name = "Group", selected = i == 0, men = men * regiments, cards = cards })
	return groups


## Each box shows its own slot number, 1 to 9, in its heading.
func test_bar_boxes_show_their_slot() -> void:
	var bar := CommandBar.new()
	bar.theme = UiTheme.make()
	vp.add_child(bar)
	bar.refresh(groups_of(Controls.GROUP_SLOTS, 1, 5))
	await settle()
	for i in Controls.GROUP_SLOTS:
		T.ok(bar.head(i + 1).text.begins_with(str(i + 1)), "box %d shows its slot: %s" % [i + 1, bar.head(i + 1).text])


## Review Focus 4: nine boxes of three full regiments each (27 cards) fit 1280 px, nothing overlaps, every count fits.
func test_command_bar_fits() -> void:
	var bar := CommandBar.new()
	bar.theme = UiTheme.make()
	vp.add_child(bar)
	bar.refresh(groups_of(Controls.GROUP_SLOTS, 3, 120))
	await settle()
	var rects: Array[Rect2] = []
	var screen := Rect2(0, 0, 1280, 800)
	for i in Controls.GROUP_SLOTS:
		for c in bar.cards_in(i + 1):
			T.ok(c.is_visible_in_tree(), "card shown")
			T.ok(c.count_label().get_minimum_size().x <= c.size.x, "%s fits its card %s" % [c.count_text(), c.size])
			rects.append(c.get_global_rect())
	T.eq(rects.size(), 27, "a card per regiment")
	for p in bar.plates():
		rects.append(p.get_global_rect())
	for i in rects.size():
		T.ok(screen.encloses(rects[i]), "on screen: %s" % rects[i])
		for j in range(i + 1, rects.size()):
			T.ok(not rects[i].intersects(rects[j]), "no overlap: %s %s" % [rects[i], rects[j]])


## The wheel over the bar still zooms (Control.mouse_force_pass_scroll_events, on by default); a right click on a card
## gives no ground order.
func test_wheel_passes_the_bar_right_click_does_not() -> void:
	var b := start("skirmish")
	b._slow_tick()
	await settle()
	var bar: CommandBar = b.hud.bar
	for c: Control in [bar.cards_in(1)[0], bar.plates()[0]]:
		var d := b.camera.distance
		var w := InputEventMouseButton.new()
		w.button_index = MOUSE_BUTTON_WHEEL_DOWN
		w.position = c.get_global_rect().get_center()
		w.pressed = true
		vp.push_input(w, true)
		T.ok(b.camera.distance > d, "wheel over %s zooms" % c.get_class())
	click(bar.cards_in(1)[0])
	var bands := b.selection.map(func(i: int) -> int: return b.sim.units[i].band)
	for down in [true, false]:
		var r := InputEventMouseButton.new()
		r.button_index = MOUSE_BUTTON_RIGHT
		r.position = bar.cards_in(2)[0].get_global_rect().get_center()
		r.pressed = down
		vp.push_input(r, true)
	T.eq(b.selection.map(func(i: int) -> int: return b.sim.units[i].band), bands, "no order from a right click on a card")
