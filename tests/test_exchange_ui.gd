extends RefCounted
## Phase 9 Part 2 Task 6: the army panel's Exchange plate (shown only when `Campaign.can_exchange` allows it with an own
## army) and its two card strips: a click moves a regiment through `Campaign.exchange`, Shift moves every one of a type.

const CELL := Vector2i(10, 10) # open land, no town there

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


func _army(c: Campaign, cell: Vector2i, units: Dictionary) -> int:
	c.state.add_army({ faction = 0, cell = cell, units = units, hero = "hero" })
	return c.state.armies[-1].id


## The Humans with two armies side by side on open land; the first is selected on the map.
func _pair() -> Array:
	var c := Campaign.create(1)
	var a := _army(c, CELL, { spearman = 120, recruit = 60 })
	var b := _army(c, CELL + Vector2i(1, 0), { archer = 40 })
	var m := MapScreen.new()
	vp.add_child(m)
	m.open(c)
	m.select_army(a)
	return [c, m, a, b]


func _panel(m: MapScreen) -> ArmyPanel:
	return m.find_child("ArmyPanel", true, false) as ArmyPanel


## A click through the viewport's input path; waits a frame first so the cards have their place.
func _click(card: Control, shift := false) -> void:
	await tree.process_frame
	await tree.process_frame
	var at := card.get_global_rect().get_center()
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.shift_pressed = shift
		e.position = at
		e.global_position = at
		vp.push_input(e, true)


func test_plate_only_with_a_partner() -> void:
	var s := _pair()
	var c: Campaign = s[0]
	var m: MapScreen = s[1]
	var p := _panel(m)
	T.ok(p.exchange_button().visible, "an own army beside: the Exchange plate")
	c.state.armies[c.army_index(s[3])].cell = CELL + Vector2i(5, 0)
	m.refresh()
	T.ok(not p.exchange_button().visible, "too far apart: no plate")
	c.state.armies[c.army_index(s[3])].cell = CELL + Vector2i(1, 0)
	c.state.armies[c.army_index(s[3])].faction = 1
	m.refresh()
	T.ok(not p.exchange_button().visible, "a foe beside: no plate")


func test_plate_for_a_wounded_giver_with_a_taker() -> void:
	var s := _pair()
	var c: Campaign = s[0]
	var m: MapScreen = s[1]
	# the selected army is wounded: it may receive, so the plate stays; if both are wounded nobody gives, but the
	# other still can give to it
	c.state.armies[c.army_index(s[2])].champion.wounded = 2
	m.refresh()
	T.ok(_panel(m).exchange_button().visible, "a wounded army may still receive")
	c.state.armies[c.army_index(s[3])].champion.wounded = 2
	m.refresh()
	T.ok(not _panel(m).exchange_button().visible, "both wounded: nobody can give")


func test_a_card_click_moves_the_regiment() -> void:
	var s := _pair()
	var c: Campaign = s[0]
	var m: MapScreen = s[1]
	var a: int = s[2]
	var b: int = s[3]
	var p := _panel(m)
	await _click(p.exchange_button())
	T.ok(p.exchanging(), "the plate opens the two strips")
	var top := p.strip_cards(0)
	var low := p.strip_cards(1)
	T.eq(top.size(), c.state.armies[c.army_index(a)].regiments.size(), "the selected army above")
	T.eq(low.size(), 1, "the other below")
	var before: int = c.state.armies[c.army_index(b)].regiments.size()
	var rid: int = c.state.armies[c.army_index(a)].regiments[0].id
	await _click(top[0])
	T.eq(c.state.armies[c.army_index(b)].regiments.size(), before + 1, "the regiment went to the other army")
	T.ok(c.state.armies[c.army_index(b)].regiments.any(func(r: Dictionary) -> bool: return r.id == rid), "same regiment")
	T.eq(p.strip_cards(1).size(), before + 1, "the strips follow")
	await _click(p.strip_cards(1)[0]) # and back
	T.eq(c.state.armies[c.army_index(b)].regiments.size(), before, "a click on the lower strip gives back")


func test_shift_click_moves_every_regiment_of_the_type() -> void:
	var s := _pair()
	var c: Campaign = s[0]
	var m: MapScreen = s[1]
	var a: int = s[2]
	var p := _panel(m)
	var key: String = c.state.armies[c.army_index(a)].regiments[0].key
	var n := 0
	for r: Dictionary in c.state.armies[c.army_index(a)].regiments:
		n += 1 if r.key == key else 0
	T.ok(n >= 2, "the army holds more than one regiment of the type (%d)" % n)
	await _click(p.exchange_button())
	await _click(p.strip_cards(0)[0], true)
	for r: Dictionary in c.state.armies[c.army_index(a)].regiments:
		T.ok(r.key != key, "no %s regiment is left" % key)


func test_a_refused_card_is_disabled() -> void:
	var s := _pair()
	var c: Campaign = s[0]
	var m: MapScreen = s[1]
	c.state.armies[c.army_index(s[2])].champion.wounded = 2 # may receive, not give
	m.refresh()
	var p := _panel(m)
	await _click(p.exchange_button())
	for card in p.strip_cards(0):
		T.ok((card as Button).disabled, "a wounded giver's cards cannot be moved")
	for card in p.strip_cards(1):
		T.ok(not (card as Button).disabled, "the other army can give")


func test_the_strips_leave_with_the_selection() -> void:
	var s := _pair()
	var m: MapScreen = s[1]
	var p := _panel(m)
	await _click(p.exchange_button())
	T.ok(p.exchanging(), "open")
	m.select_army(s[3])
	T.ok(not p.exchanging(), "another army selected: the strips close")


func test_done_takes_the_lower_strip_away() -> void:
	var s := _pair()
	var m: MapScreen = s[1]
	var p := _panel(m)
	await _click(p.exchange_button())
	await _click(p.exchange_button())
	T.ok(not p.exchanging(), "Done closes the strips")
	T.eq(p.strip_cards(1).size(), 0, "no lower cards")
	T.ok(not p.find_child("Strip2", true, false).visible, "the lower strip is hidden")
