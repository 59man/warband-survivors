extends RefCounted
## Phase 9 Part 2 Task 6: the story panel (ui/story_panel.gd) shows a due moment with its choices as numbers and picks through
## Campaign.choose_story; the campaign scene offers it at the start of a person's turn; a wounded hero shows on the hero
## card, the hero panel and the map; a taken trait is listed on the hero panel; the upkeep discount reads with the right sign.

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


func _moment(effects: Array) -> Dictionary:
	var choices := []
	for e: Dictionary in effects:
		choices.append({ label = "Choice", effect = e })
	return { trigger = { }, title = "A title", text = "Some words.", choices = choices }


func _campaign() -> Campaign:
	var c := Campaign.create(1)
	c.stories = { hero = [_moment([{ "trait": { army_morale = 0.1 }, "gold": -120 }, { "trait": { upkeep = -0.08 } }]), _moment([{ xp = 5 }])] }
	return c


func _click(control: Control) -> void:
	var at := control.get_global_rect().get_center()
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		e.global_position = at
		vp.push_input(e, true)


func test_effect_text_is_numbers() -> void:
	T.eq(StoryPanel.effect_text({ "trait": { army_morale = 0.1 }, "gold": -120 }), "+10% troop morale, -120 gold", "trait and gold")
	T.eq(StoryPanel.effect_text({ "trait": { upkeep = -0.08 } }), "+8% upkeep", "a negative upkeep discount costs more")
	T.eq(StoryPanel.effect_text({ "trait": { upkeep = 0.1 } }), "-10% upkeep", "a positive one saves")
	T.eq(StoryPanel.effect_text({ xp = 60, skill = "hardened" }), "Skill: %s, +60 xp" % GameData.HERO_SKILLS.hardened.name, "skill and xp")


func test_every_story_effect_has_words() -> void:
	for type: String in GameData.HERO_STORIES:
		for m: Dictionary in GameData.HERO_STORIES[type]:
			for ch: Dictionary in m.choices:
				T.ok(StoryPanel.effect_text(ch.effect) != "", "%s / %s: words for %s" % [type, m.title, ch.label])


func test_panel_shows_the_moment_and_picks() -> void:
	var c := _campaign()
	var p := StoryPanel.new()
	vp.add_child(p)
	T.ok(p.open_for(c, 0), "a moment is due for the Humans")
	T.ok(p.is_open() and p.visible, "open")
	T.eq(p.title_text(), "A title", "the title")
	T.eq(p.choice_buttons().size(), 2, "a plate per choice")
	T.ok(p.choice_buttons()[0].text.contains("+10% troop morale"), "the plate shows the numbers")
	var gold: int = c.state.factions[0].gold
	var fired := [0]
	p.done.connect(func() -> void: fired[0] += 1)
	T.ok(p.pick(0), "pick the first")
	T.eq(int(c.state.factions[0].gold), gold - 120, "the gold went")
	T.eq(c.state.armies[0].champion.traits.size(), 1, "the trait is on the hero")
	T.ok(not p.is_open() and fired[0] == 1, "no second moment the same turn: closed, done fired once")
	T.ok(not p.pick(0), "nothing to pick now")


func test_a_click_on_a_plate_picks() -> void:
	var c := _campaign()
	var p := StoryPanel.new()
	vp.add_child(p)
	p.open_for(c, 0)
	await tree.process_frame
	await tree.process_frame
	_click(p.choice_buttons()[1])
	T.eq(int(c.state.armies[0].champion.story), 1, "the click chose")
	T.eq(c.state.armies[0].champion.traits, [{ upkeep = -0.08 }], "the second choice")


func test_no_moment_no_panel() -> void:
	var c := Campaign.create(1)
	c.stories = { }
	var p := StoryPanel.new()
	vp.add_child(p)
	T.ok(not p.open_for(c, 0), "nothing due")
	T.ok(not p.visible, "hidden")


func test_scene_offers_it_at_the_turn_start() -> void:
	var c := _campaign()
	CampaignScene.current = c
	var s: CampaignScene = load("res://game/campaign_scene.tscn").instantiate()
	vp.add_child(s)
	await tree.process_frame
	T.ok(s.story_panel.is_open(), "the Humans' turn opens with the story moment")
	s.story_panel.pick(0)
	T.ok(not s.story_panel.is_open(), "closed after the pick")
	s.queue_free()


func test_wounded_hero_shows_on_card_panel_and_map() -> void:
	var c := Campaign.create(1)
	var id: int = c.state.armies[0].id
	var rec: Dictionary = c.state.armies[0].champion
	rec.wounded = 2
	rec.traits.append({ army_morale = 0.1 })
	var card := HeroCard.new()
	vp.add_child(card)
	card.show_hero(c, id)
	T.eq(card.wound_text(), "Wounded 2", "the hero card says so")
	var hp := HeroPanel.new()
	vp.add_child(hp)
	hp.show_army(c, id)
	T.eq(hp.wound_text(), "Wounded 2", "the hero panel says so")
	T.eq(hp.traits_text(), "Story: +10% troop morale", "the trait is listed")
	rec.wounded = 0
	card.show_hero(c, id)
	T.eq(card.wound_text(), "", "healed: nothing")
	rec.wounded = 3
	var m := MapScreen.new()
	vp.add_child(m)
	m.open(c)
	var shields := m.find_children("Wounded", "Label3D", true, false)
	T.eq(shields.size(), 1, "one wounded mark on the map")
	T.eq((shields[0] as Label3D).text, "+3", "with the turns left")
