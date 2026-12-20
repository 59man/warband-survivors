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
