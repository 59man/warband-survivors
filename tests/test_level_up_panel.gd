extends RefCounted
## Phase D Part 2 Task 7: the level-up panel (ui/level_up_panel.gd): 2-3 skill cards from Campaign.level_offer, a pick adds
## the skill and spends one pending level, the panel offers the next pick while any remains.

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


func _click(control: Control) -> void:
	var at := control.get_global_rect().get_center()
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		e.global_position = at
		vp.push_input(e, true)


func test_level_up_panel_picks() -> void:
	var c := Campaign.create(1)
	var id: int = c.state.armies[0].id
	var rec: Dictionary = c.state.armies[0].champion
	rec.pending = 2 # two levels waiting (the campaign adds one per level reached)
	var p := LevelUpPanel.new()
	vp.add_child(p)
	var done := [0]
	p.done.connect(func() -> void: done[0] += 1)
	p.open(c, id)
	await tree.process_frame
	T.ok(p.is_open(), "open with a pick pending")
	var offer := p.offer()
	T.eq(offer, c.level_offer(id), "the panel shows the campaign's offer (the stored one)")
	T.ok(offer.size() >= 2 and offer.size() <= CampaignData.HERO_OFFER, "%d cards" % offer.size())
	T.eq(p.cards().size(), offer.size(), "a card per skill")
	for card: Button in p.cards():
		var key := String(card.get_meta("skill"))
		var s: Dictionary = GameData.HERO_SKILLS[key]
		T.ok(card.text.contains(String(s.name)), "the card names the skill: " + card.text)
		T.ok(card.text.contains(String(s.desc)), "and writes its numbers: " + card.text)
	var first := offer[0]
	_click(p.cards()[0])
	T.ok(first in rec.skills, "the click picked the first card")
	T.eq(int(rec.pending), 1, "one pick left")
	T.ok(p.is_open(), "the panel stays for the second pick")
	T.eq(done[0], 0, "not done yet")
	var second := p.offer()[0]
	T.ok(p.pick(second), "the second pick")
	T.ok(second in rec.skills, "it is in the record")
	T.eq(int(rec.pending), 0, "no pick left")
	T.ok(not p.is_open(), "the panel closed")
	T.eq(done[0], 1, "done fired")
	p.free()


func test_no_offer_no_panel() -> void:
	var c := Campaign.create(1)
	var id: int = c.state.armies[0].id
	var p := LevelUpPanel.new()
	vp.add_child(p)
	p.open(c, id)
	T.ok(not p.is_open(), "nothing pending: no panel")
	T.ok(not p.visible, "and it is not shown")
	p.free()


## BUG-50: every skill card carries the skill's icon, as the hero card shows it.
func test_cards_show_the_skill_icon() -> void:
	var c := Campaign.create(1)
	var id: int = c.state.armies[0].id
	c.state.armies[0].champion.pending = 1
	var p := LevelUpPanel.new()
	vp.add_child(p)
	p.open(c, id)
	await tree.process_frame
	for card: Button in p.cards():
		var found := false
		for ch in card.get_children():
			if ch is Ink.Symbol and ch.kind == String(GameData.HERO_SKILLS[card.get_meta("skill")].icon):
				found = true
		T.ok(found, "the card of %s has its icon" % card.get_meta("skill"))
	p.free()
