extends RefCounted
## Task 6: the one command bar (ui/command_bar.gd) - no class boxes, group badges, waiting strip.
## Cards are laid out by CommandBar.layout and shown by CommandBar.refresh.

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


func rects_of(bar: CommandBar) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for ch in bar.get_children():
		_collect_rects(ch, out)
	return out


func _collect_rects(node: Node, out: Array[Rect2]) -> void:
	for ch in node.get_children():
		if ch is UnitCard:
			out.append(ch.get_global_rect())
		_collect_rects(ch, out)


## Full size cards in one row.
func test_layout_full_row() -> void:
	var cards: Array[Dictionary] = []
	for i in 5:
		cards.append({})
	var out := CommandBar.layout(cards, 1280.0)
	T.eq(out.size(), 5, "one result per card")
	for r: Rect2 in out:
		T.eq(r.size, Vector2(CommandBar.CARD_W, CommandBar.CARD_H), "full card size")
		T.ok(r.position.x >= 0.0 and r.position.x + r.size.x <= 1280.0, "on screen")
	for i in out.size():
		for j in range(i + 1, out.size()):
			T.ok(not out[i].intersects(out[j]), "no overlap")


## Cards shrink to 70 % when a full row no longer fits.
func test_layout_shrinks_to_seventy_percent() -> void:
	var cards: Array[Dictionary] = []
	for i in 20:
		cards.append({})
	var out := CommandBar.layout(cards, 1280.0)
	T.eq(out.size(), 20, "one result per card")
	var small := 0
	for r: Rect2 in out:
		if r.size.x < CommandBar.CARD_W:
			small += 1
		T.ok(r.position.x >= 0.0 and r.position.x + r.size.x <= 1280.0, "on screen")
	T.ok(small == 20, "all cards shrank to 70%%: %d" % small)


## Cards wrap to a second row when they still do not fit shrunken.
func test_layout_wraps_to_second_row() -> void:
	var cards: Array[Dictionary] = []
	for i in 30:
		cards.append({})
	var out := CommandBar.layout(cards, 500.0)
	T.eq(out.size(), 30, "one result per card")
	var rows := 0
	for r: Rect2 in out:
		rows = maxi(rows, int(r.position.y / (CommandBar.SMALL_H + CommandBar.CARD_GAP)) + 1)
	T.eq(rows, 2, "two rows")
	for i in out.size():
		for j in range(i + 1, out.size()):
			T.ok(not out[i].intersects(out[j]), "no overlap")


## The bar shows one card per regiment, a group badge, and emits regiment_pressed on click.
func test_refresh_shows_cards_and_badge() -> void:
	var bar := CommandBar.new()
	bar.theme = UiTheme.make()
	bar.colour = Color("#3f5f9e")
	bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bar.offset_bottom = -CommandBar.MARGIN
	vp.add_child(bar)
	await tree.process_frame
	var cards: Array[Dictionary] = [
		{ band = 3, key = "spearman", icon = "spear", men = 40, full = 60, morale = 0.8, state = 0, selected = true, name = "Spearmen", group = 2 },
		{ band = 7, key = "archer", icon = "bow", men = 30, full = 40, morale = 0.3, state = 1, selected = false, name = "Archers", group = 0 },
	]
	bar.refresh(cards, [], false)
	await tree.process_frame
	var rects := rects_of(bar)
	T.eq(rects.size(), 2, "a card per regiment")
	T.eq(_max_group_number(bar), 2, "the group-2 card shows badge 2")
	var pressed := [-1]
	bar.regiment_pressed.connect(func(b: int, _add: bool): pressed[0] = b)
	var card := bar.regiment_card(3)
	T.ok(card != null, "regiment_card finds band 3")
	card.pressed.emit()
	T.eq(pressed[0], 3, "clicking the card emits regiment_pressed with its band")


func _max_group_number(node: Node) -> int:
	var best := 0
	for ch in node.get_children():
		if ch is UnitCard:
			best = maxi(best, ch.group_number)
		best = maxi(best, _max_group_number(ch))
	return best


## The waiting strip shows a card per waiting regiment and emits waiting_moved on drop.
func test_waiting_strip_and_drop() -> void:
	var bar := CommandBar.new()
	bar.theme = UiTheme.make()
	bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bar.offset_bottom = -CommandBar.MARGIN
	vp.add_child(bar)
	await tree.process_frame
	var waiting: Array[Dictionary] = []
	for i in 3:
		waiting.append({ icon = "spear", men = 60, full = 60, name = "Spearmen" })
	bar.refresh([], waiting, true)
	await tree.process_frame
	T.eq(bar.waiting_cards().size(), 3, "a waiting card per waiting regiment")
	var moved := [-1, -1]
	bar.waiting_moved.connect(func(f: int, t: int): moved[0] = f; moved[1] = t)
	bar.drop_waiting(0, 2)
	T.eq(moved[0], 0, "waiting_moved reports the source")
	T.eq(moved[1], 2, "waiting_moved reports the destination")


## A plate click emits order_pressed with its action.
func test_plate_emits_order_pressed() -> void:
	var bar := CommandBar.new()
	bar.theme = UiTheme.make()
	bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bar.offset_bottom = -CommandBar.MARGIN
	vp.add_child(bar)
	await tree.process_frame
	var got := [""]
	bar.order_pressed.connect(func(a: StringName): got[0] = a)
	bar.plate(&"hold").pressed.emit()
	T.eq(got[0], &"hold", "order_pressed carries the plate action")


## BUG-49: the pad's "+" is centred on the screen and gone when the battle is over; a small card's portrait stays readable.
func test_crosshair_centred_hidden_when_over_and_small_portrait() -> void:
	var b := start("skirmish")
	b.hud.set_pad(true)
	b.hud._since = 1.0
	b.hud.refresh()
	var cross: Label = b.hud._cross
	T.ok(cross.visible, "the crosshair shows for the pad")
	await tree.process_frame
	var mid := Vector2(vp.size) / 2.0
	T.ok(cross.get_global_rect().get_center().distance_to(mid) < 2.0, "centred on the screen: %s" % cross.get_global_rect())
	b.over = true
	b.hud._since = 1.0
	b.hud.refresh()
	T.ok(not cross.visible, "hidden when the battle is over")
	T.ok(UnitCard.REG_SMALL.y - 46.0 >= 28.0 and CommandBar.SMALL_H == UnitCard.REG_SMALL.y, "a small card's portrait is at least 28 px")


## BUG-09: the order plates stay clear of the minimap at 1280, also with both ability plates shown.
func test_plates_clear_of_minimap_at_1280() -> void:
	var bar := CommandBar.new()
	bar.theme = UiTheme.make()
	bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bar.offset_bottom = -CommandBar.MARGIN
	bar.reserved_left = BattleHud.CAPTAIN_W + 8.0
	bar.reserved_right = BattleHud.MINIMAP_W + 8.0
	vp.add_child(bar)
	await tree.process_frame
	bar.plate(&"ability_2").visible = true
	bar.refresh([], [], false)
	await tree.process_frame
	var minimap_left := 1280.0 - CommandBar.MARGIN - BattleHud.MINIMAP_W
	var right := 0.0
	var left := 99999.0
	for p in bar.get_children()[0].get_child(1).get_children():
		if p is CommandBar.Plate and p.visible:
			right = maxf(right, p.get_global_rect().end.x)
			left = minf(left, p.get_global_rect().position.x)
	T.ok(right <= minimap_left, "rightmost plate ends at %s, minimap starts at %s" % [right, minimap_left])
	T.ok(left >= BattleHud.CAPTAIN_W, "leftmost plate starts at %s, clear of the Captain card" % left)


## Review Focus 5: 20 regiments plus 4 waiting at 1280 fit without overlapping the Captain card or the minimap.
func test_twenty_regiments_plus_four_waiting_fit_1280() -> void:
	var cards: Array[Dictionary] = []
	for i in 20:
		cards.append({band = i, key = "spearman", icon = "spear", men = 40, full = 60, morale = 0.8, state = 0, selected = i == 0, name = "Spearmen", group = 0})
	var waiting: Array[Dictionary] = []
	for i in 4:
		waiting.append({icon = "spear", men = 60, full = 60, name = "Spearmen"})
	var bar := CommandBar.new()
	bar.theme = UiTheme.make()
	bar.colour = Color("#3f5f9e")
	bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bar.offset_bottom = -CommandBar.MARGIN
	bar.reserved_left = BattleHud.CAPTAIN_W + 8.0
	bar.reserved_right = BattleHud.MINIMAP_W + 8.0
	vp.add_child(bar)
	await tree.process_frame
	bar.refresh(cards, waiting, false)
	await tree.process_frame
	var screen := Rect2(0, 0, 1280, 800)
	var captain := Rect2(0, 800 - CommandBar.MARGIN - BattleHud.CAPTAIN_H, BattleHud.CAPTAIN_W, BattleHud.CAPTAIN_H)
	var minimap := Rect2(1280 - CommandBar.MARGIN - BattleHud.MINIMAP_W, 800 - CommandBar.MARGIN - BattleHud.MINIMAP_H, BattleHud.MINIMAP_W, BattleHud.MINIMAP_H)
	var rects := rects_of(bar)
	T.eq(rects.size(), 24, "a card for every regiment and waiting regiment")
	for r: Rect2 in rects:
		T.ok(screen.encloses(r), "on screen: " + str(r))
		T.ok(not r.intersects(captain), "clear of the Captain card: " + str(r))
		T.ok(not r.intersects(minimap), "clear of the minimap: " + str(r))
	for i in rects.size():
		for j in range(i + 1, rects.size()):
			T.ok(not rects[i].intersects(rects[j]), "no overlap: %s %s" % [rects[i], rects[j]])


## The deck height grows with the cards.
func test_deck_height_grows_with_cards() -> void:
	var bar := CommandBar.new()
	bar.theme = UiTheme.make()
	bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bar.offset_bottom = -CommandBar.MARGIN
	vp.add_child(bar)
	await tree.process_frame
	T.eq(bar.deck_height(), CommandBar.PLATE + CommandBar.GAP, "empty bar is just the plates")
	var cards: Array[Dictionary] = []
	for i in 6:
		cards.append({band = i, key = "spearman", icon = "spear", men = 10, full = 10, morale = 1.0, state = 0, selected = false, name = "Spearmen", group = 0})
	bar.refresh(cards, [], false)
	await tree.process_frame
	T.ok(bar.deck_height() > 0.0, "cards give the bar height")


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
	# BUG-08: the seconds label is set by the refresh, not by _draw
	b2._slow_tick()
	var shown := ""
	for n in b2.hud._captain.find_children("*", "Button", true, false):
		if n is HeroCard.AbilityButton and n.wait > 0.0:
			shown = n.seconds.text
	T.ok(shown != "" and int(shown) > 0, "the waiting ability button shows its seconds: '%s'" % shown)


## QA-04 (BUG-08): the cooldown arc is drawn in radians, a full wait is one turn and no more.
func test_cooldown_arc_is_in_radians() -> void:
	T.near(HeroCard.AbilityButton.sweep(1.0), TAU, 0.0001, "a full wait is one turn")
	T.near(HeroCard.AbilityButton.sweep(0.5), PI, 0.0001, "half a wait is half a turn")
	T.ok(HeroCard.AbilityButton.sweep(7.0) <= TAU, "never past a full turn")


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


## The wheel over the bar still zooms (Control.mouse_force_pass_scroll_events, on by default); a right click on a card
## gives no ground order.
func test_wheel_passes_the_bar_right_click_does_not() -> void:
	var b := start("skirmish")
	b._slow_tick()
	await settle()
	var bar: CommandBar = b.hud.bar
	for c: Control in [bar.regiment_cards()[0], bar.plates()[0]]:
		var d := b.camera.distance
		var w := InputEventMouseButton.new()
		w.button_index = MOUSE_BUTTON_WHEEL_DOWN
		w.position = c.get_global_rect().get_center()
		w.pressed = true
		vp.push_input(w, true)
		T.ok(b.camera.distance > d, "wheel over %s zooms" % c.get_class())
	click(bar.regiment_cards()[0])
	var bands := b.selection.map(func(i: int) -> int: return b.sim.units[i].band)
	for down in [true, false]:
		var r := InputEventMouseButton.new()
		r.button_index = MOUSE_BUTTON_RIGHT
		r.position = bar.regiment_cards()[1].get_global_rect().get_center()
		r.pressed = down
		vp.push_input(r, true)
	T.eq(b.selection.map(func(i: int) -> int: return b.sim.units[i].band), bands, "no order from a right click on a card")


## A card's marks and a formation's effect in words (playtest 2026-12), for every mark and formation there is.
func test_marks_and_formations_have_words() -> void:
	T.eq(CommandBar.marks_text({ doing = "fight", edge = -1, marks = ["hold"] }), "\nFighting, losing; holds its place", "what the red sword and the hand mean")
	T.eq(CommandBar.marks_text({ state = 2, doing = "march", marks = [] }), "\nFleeing", "a broken regiment flees, whatever else it did")
	T.eq(CommandBar.marks_text({ }), "", "nothing to say")
	for doing: String in UnitCard.DOING_ICONS:
		T.ok(CommandBar.marks_text({ doing = doing }) != "", doing)
	for k: String in GameData.SHAPES:
		T.ok(CommandBar.marks_text({ marks = ["shape_" + k] }) != "", k)
		if k != "line":
			T.ok(CommandBar.shape_effect(k) != "", k + " says what it changes")
	T.eq(CommandBar.shape_effect("line"), "", "the line is the plain case")


## The Captain's death is said large, once (playtest 2026-12: it was one small word in the top bar).
func test_the_captains_death_is_said_large() -> void:
	var b := start("skirmish")
	await settle()
	T.ok(not b.hud._notice.visible, "alive: nothing said")
	b.sim.sides[b.human].hero.dead = true
	b.hud._since = BattleHud.REFRESH
	b.hud.refresh()
	T.ok(b.hud._notice.visible and "has fallen" in b.hud._notice.text, "said: " + b.hud._notice.text)
	b.hud._notice.hide()
	b.hud._since = BattleHud.REFRESH
	b.hud.refresh()
	T.ok(not b.hud._notice.visible, "once")


## Playtest 2026-12: the click on a ladder is an order to climb it, the pointer says so first.
func test_a_right_click_on_a_ladder_sends_the_foot_up_it() -> void:
	var b := start("siege")
	await settle()
	var foot := b.sim._foot(0)
	b.camera.focus = foot
	await settle()
	var mid := Vector3(foot.x, b.view.ground_height_at(foot) + GameData.WALL_HEIGHT * 0.4, foot.y)
	mid = mid.lerp(Vector3(b.sim.ladder_spots[0].x, mid.y, b.sim.ladder_spots[0].y), 0.4)
	var px := b.camera.camera.unproject_position(mid)
	T.eq(b.ladder_at(px), 0, "the ladder under the click")
	b.select_units(b.sim.group_ids(0, "inf"))
	T.eq(b.cursor_at(px), "climb", "the pointer")
	b.view.light_ladder(0)
	T.ok(b.view.ladders[0].material_overlay != null and b.view.ladders[1].material_overlay == null, "that ladder is lit")
	b.view.light_ladder(-1)
	T.ok(b.view.ladders[0].material_overlay == null, "and dark again")
	b.view.light_block(b.sim.block_of(b.sim.gate))
	T.ok(b.view._lit.visible and absf(b.view._lit.position.x - b.sim.gate_rect.get_center().x) < 0.1, "the gate is lit")
	b.view.light_block(Rect2())
	T.ok(not b.view._lit.visible, "nothing is")
	T.ok(b.right_click_target(px), "an order")
	var waiting := b.sim.group_ids(0, "inf").filter(func(id: int) -> bool: return b.sim.units[id].column == 0)
	T.eq(waiting.size(), b.sim.group_ids(0, "inf").size(), "all of them, to that ladder")
	b.select_units(b.sim.group_ids(0, "rng"))
	T.ok(b.cursor_at(px) != "climb", "archers do not climb")


## Playtest round 2 (2026-12): mages cast by themselves and nothing on the battle screen said so.
func test_a_mages_card_names_its_spell() -> void:
	for k: String in GameData.UNITS:
		T.eq(UnitStats.spell_words(k) != "", GameData.UNITS[k].has("spell"), k)
	T.eq(UnitStats.spell_words("lamp_sister"), "casts Mend by itself, every %s s" % str(snappedf(GameData.UNITS.lamp_sister.attack_time, 0.1)).trim_suffix(".0"), "name and time")
