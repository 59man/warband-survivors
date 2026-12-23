extends RefCounted
## Phase C Task 9 (UI fix 4): the campaign's pre-battle panel and result panel show both armies as UnitCards (one per
## troop type), a strength-balance bar, the ground, and per card the losses. The cases are built through the real campaign
## hand-over (Campaign.battle_setup -> BattleResult -> apply_result) as production does.

const SCREEN := Rect2(0, 0, 1280, 800)

var tree: SceneTree
var vp: SubViewport


func needs_tree() -> bool:
	return true


func setup() -> void:
	Controls.ensure()
	vp = SubViewport.new()
	vp.size = Vector2i(1280, 800)
	tree.root.add_child(vp)
	CampaignScene.save_dir = "user://test_flow_saves"
	_reset_statics()


func teardown() -> void:
	vp.free()
	CampaignScene.current = null
	CampaignScene.save_dir = "user://test_runner_saves" # never the owner's saves
	_reset_statics()


func _reset_statics() -> void:
	Battle.pending = null
	Battle.last_setup = null
	Battle.last_result = null


## Sends an army to a map node's cell with a whole turn's points and more (the tests are about what happens on arrival).
func _send(c: Campaign, id: int, node: int) -> Dictionary:
	c.state.armies[c.army_index(id)].points = CampaignData.ARMY_POINTS * 30.0
	return c.move_to_node(id, node)


## The human army (mixed types, no hero) attacks a Dead army of two types on node 4 (a forest).
func _field() -> Campaign:
	var c := Campaign.create(1)
	c.state.armies[0].regiments = c.state.new_regiments({ recruit = 30, hunter = 12, squire = 5 })
	c.state.armies[0].hero = ""
	c.add_army(1, 4, { swarm = 100, shooter = 20 })
	_send(c, c.state.armies[0].id, 4)
	return c


func _scene(c: Campaign) -> CampaignScene:
	CampaignScene.current = c
	var s: CampaignScene = load("res://game/campaign_scene.tscn").instantiate()
	vp.add_child(s)
	return s


## Men shown per troop icon (phase E Task 16: the cards are regiments, so the men of one type add up).
func _shown(s: CampaignScene, side: int) -> Dictionary:
	var out := { }
	for card in s.cards(side):
		out[card.kind] = out.get(card.kind, 0) + card.count
	return out


func _icons(units: Dictionary) -> Dictionary:
	var out := { }
	for k: String in units:
		out[k] = units[k]
	return out


func test_cards_match_the_troops_of_both_sides() -> void:
	var s := _scene(_field())
	T.eq(_shown(s, 0), _icons({ recruit = 30, hunter = 12, squire = 5 }), "attackers: one card per type")
	T.eq(_shown(s, 1), _icons({ swarm = 100, shooter = 20 }), "defenders: one card per type")
	for card in s.cards(0):
		T.near(card.strength, 1.0, 0.001, "before the fight every card is full")
		T.eq(card.loss_text(), "", "no loss line before the fight")
	T.eq(s.cards(0)[0].colour, GameData.FACTIONS.humans.colour, "faction colour on the card")
	T.eq(s.cards(1)[0].colour, GameData.FACTIONS.dead.colour, "the other side's colour")


func test_a_siege_defender_counts_army_and_garrison() -> void:
	var c := Campaign.create(1)
	_send(c, c.add_army(1, 4, { swarm = 300 }), 0)
	T.storm(c, 0)
	var want := { }
	for pool: Array in c._battle_sides()[1].pools:
		for g: Dictionary in pool:
			want[g.key] = want.get(g.key, 0) + g.men
	var s := _scene(c)
	T.eq(_shown(s, 1), want, "army plus garrison, merged per type")
	T.eq(_shown(s, 0), _icons({ swarm = 300 }), "the besiegers")
	T.eq(s.ground_kind(), "", "a siege has no open ground to show")


func test_the_ground_icon_follows_the_node() -> void:
	var s := _scene(_field())
	T.eq(s.ground_kind(), "forest", "node 4 is a forest")
	T.ok(InkIcons.has(s.ground_kind()), "an icon InkIcons draws")
	T.ok(s.flow_text().contains(CampaignData.GROUND.forest.name), "and its name: " + s.flow_text())


func test_the_balance_bar_is_the_odds() -> void:
	var c := _field()
	var s := _scene(c)
	var o := c.odds() # the person's side (the attacker) over the other
	var sh := s.balance_shares()
	T.near(sh[0], o / (1.0 + o), 0.001, "attackers' share of the strength")
	T.near(sh[0] + sh[1], 1.0, 0.001, "two shares fill the bar")
	T.ok(s.flow_x.visible and s.flow_a.text == "Fight", "Fight and Auto-resolve both stay")
	T.ok(s._forecast.is_visible_in_tree() and "win " in s._forecast.text and " men" in s._forecast.text, "what calculating it would bring: " + s._forecast.text)


## The defender is the person: the bar still runs attacker (left) to defender (right).
func test_the_balance_bar_keeps_the_sides_in_order() -> void:
	var c := Campaign.create(1)
	_send(c, c.add_army(1, 4, { swarm = 300 }), 0)
	T.storm(c, 0)
	var s := _scene(c)
	var o := c.odds() # mine is the defender here
	T.near(s.balance_shares()[1], o / (1.0 + o), 0.001, "the defender's share is the person's")


func _fight_result(c: Campaign, keep: float, winner: int) -> BattleSetup:
	var setup := c.battle_setup(1.0)
	var r := BattleResult.new()
	r.winner = winner
	r.losses = [{ }, { }]
	for i in 2:
		var left := { }
		for k: String in setup.sides[i].units:
			left[k] = int(setup.sides[i].units[k] * keep)
		r.survivors.append(left)
	Battle.last_setup = setup
	Battle.last_result = r
	return setup


func test_result_cards_show_losses_equal_start_minus_end() -> void:
	var c := _field()
	var setup := _fight_result(c, 0.6, 0)
	var s := _scene(c)
	T.ok(s.flow_a.text == "Continue", "the result panel")
	for i in 2:
		T.eq(s.cards(i).size(), BattleSetup.regiments_of(setup.sides[i]).size(), "a card per regiment, side %d" % i) # phase E Task 16
		for card in s.cards(i):
			var key := ""
			for k: String in setup.sides[i].units:
				if k == card.kind:
					key = k
			var start: int = setup.sides[i].units[key]
			var end := int(start * 0.6)
			T.eq(card.count, end, "%s: survivors on the card" % key)
			T.eq(card.loss_text(), "-%d" % (start - end), "%s: loss is start minus end" % key)
			T.near(card.strength, end / float(start), 0.001, "%s: the bar is the survivors" % key)


## phase E Task 16: two regiments of one type are two cards, each with its own men and its own "-n" from
## BattleResult.regiment_losses; a size of the army past MAX_CARDS shares a card per type.
func test_result_panel_per_regiment() -> void:
	var c := Campaign.create(1)
	c.state.armies[0].regiments = c.state.new_regiments({ recruit = 120, hunter = 40 })
	c.state.armies[0].hero = ""
	c.add_army(1, 4, { swarm = 120 })
	_send(c, c.state.armies[0].id, 4)
	var setup := c.battle_setup(1.0)
	var mine: Array = c.state.armies[0].regiments
	T.eq(mine.size(), 3, "two recruit regiments and one hunter regiment")
	var r := BattleResult.new()
	r.winner = 0
	r.losses = [{ }, { }]
	r.survivors = [{ recruit = 90, hunter = 40 }, { swarm = 60 }]
	r.regiment_losses = [{ mine[0].id: 20, mine[1].id: 10 }, { }]
	Battle.last_setup = setup
	Battle.last_result = r
	var s := _scene(c)
	T.eq(s.cards(0).size(), 3, "a card per regiment, not per type")
	T.eq(s.cards(0)[0].count, 40, "the first recruit regiment lost 20 of 60")
	T.eq(s.cards(0)[0].loss_text(), "-20", "and says so")
	T.eq(s.cards(0)[1].count, 50, "the second lost 10")
	T.eq(s.cards(0)[1].loss_text(), "-10", "and says so")
	T.eq(s.cards(0)[2].loss_text(), "", "the hunters lost none")
	T.near(s.cards(0)[0].strength, 40.0 / 60.0, 0.001, "the bar is its own regiment's")
	T.ok(s.flow_text().contains("lost 30 of 160"), "the heading adds them up: " + s.flow_text())


## Playtest choice I (2026-12): the campaign's panel says it all: plunder and experience after a win, the lost and the saved after a defeat.
func test_the_result_panel_tells_plunder_experience_and_losses() -> void:
	var c := _field()
	_fight_result(c, 0.5, 0)
	var s := _scene(c)
	T.ok("Plunder: " in s.flow_text() and " experience." in s.flow_text(), "a win: " + s.flow_text())
	c = _field()
	_fight_result(c, 0.5, 1)
	s = _scene(c)
	T.ok("of your men are lost, " in s.flow_text() and not "Plunder" in s.flow_text(), "a defeat: " + s.flow_text())


func test_the_heading_is_gold_for_a_victory_and_blood_for_a_defeat() -> void:
	var won := _scene(_fight_result_for(_field(), 0.9, 0))
	T.ok(won.flow_text().contains("VICTORY"), "the attacker is the person and won")
	T.eq(won.title_tone(), "victory", "gold")
	T.eq(won._flow_title.get_theme_color(&"font_color"), UiTheme.GOLD, "gold text")
	var lost := _scene(_fight_result_for(_field(), 0.1, 1))
	T.ok(lost.flow_text().contains("DEFEAT"), "the attacker lost")
	T.eq(lost.title_tone(), "defeat", "blood")
	T.eq(lost.title_plate_colour(), UiTheme.BLOOD, "the plate is blood red")


func _fight_result_for(c: Campaign, keep: float, winner: int) -> Campaign:
	_fight_result(c, keep, winner)
	return c


## Every troop type of each side's own faction (and 5-digit counts), on a 1280x800 screen: nothing leaves it. (Phase 7: the
## two rosters have 15 and 9 types; an army never holds the other faction's types.)
func test_the_panel_fits_with_every_type_on_both_sides() -> void:
	var c := Campaign.create(1)
	var mine := { }
	var theirs := { }
	for k: String in GameData.UNITS:
		if k != "hero" and GameData.UNITS[k].has("icon"): # not the gate or the towers
			if GameData.UNITS[k].faction == "humans":
				mine[k] = 12345
			elif GameData.UNITS[k].faction == "dead": # the other campaign faction (the Beasts and the Cult are quick battles only)
				theirs[k] = 12345
	c.state.armies[0].regiments = c.state.new_regiments(mine)
	c.state.armies[0].hero = ""
	c.add_army(1, 4, theirs)
	_send(c, c.state.armies[0].id, 4)
	var s := _scene(c)
	for i in 3:
		await tree.process_frame
	T.ok(s.flow_panel_rect().size.x > 0.0, "laid out")
	T.ok(SCREEN.encloses(s.flow_panel_rect()), "the pre-battle panel inside 1280x800: %s" % s.flow_panel_rect())
	for i in 2:
		for card in s.cards(i):
			T.ok(SCREEN.encloses(card.get_global_rect()), "a card inside the screen: %s" % card.get_global_rect())
	T.ok(SCREEN.encloses(s.flow_a.get_global_rect()) and SCREEN.encloses(s.flow_x.get_global_rect()), "buttons on screen")
	s._auto_resolve()
	for i in 3:
		await tree.process_frame
	T.ok(SCREEN.encloses(s.flow_panel_rect()), "the result panel inside 1280x800: %s" % s.flow_panel_rect())
	T.ok(SCREEN.encloses(s.flow_a.get_global_rect()), "Continue on screen")


func test_text_is_18_or_more() -> void:
	var s := _scene(_field())
	var stack: Array[Node] = [s._flow]
	var seen := 0
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if (n is Label or n is Button) and (n as Control).is_visible_in_tree():
			seen += 1
			T.ok(n.get_theme_font_size(&"font_size") >= 18, "font size of '%s'" % n.get("text"))
	T.ok(seen > 4, "the cards' counts and the headings were checked")


## Phase 10 Part 3 Task 4: the pre-battle panel names the weather of the battle's region, with its glyph.
func test_the_panel_names_the_battle_weather() -> void:
	var c := _field()
	var n := c.grid.regions(CampaignData.WEATHER_REGION)
	var kinds: Array[String] = []
	kinds.resize(n.x * n.y)
	kinds.fill("storm")
	c.grid.set_weather(CampaignData.WEATHER_REGION, kinds)
	var s := _scene(c)
	T.ok(s.flow_text().contains("Weather: " + GameData.weather("storm").name), "the panel names the storm: " + s.flow_text())
	T.eq(s._weather_icon.kind, "storm", "with the storm glyph")
	T.ok(InkIcons.has("storm"), "an icon InkIcons draws")
	T.eq(s._flow_weather.tooltip_text, GameData.weather("storm").desc, "and the weather's desc as its tooltip")


## A focused button draws its frame outside itself: the scroll box round a panel leaves room for it at the lower edge.
func test_a_fitted_scroll_box_leaves_room_for_the_last_buttons_frame() -> void:
	var s := FitScroll.new()
	vp.add_child(s)
	var box := VBoxContainer.new()
	s.add_child(box)
	var b := Button.new()
	b.custom_minimum_size = Vector2(200, 48)
	box.add_child(b)
	await tree.process_frame
	await tree.process_frame
	T.ok(s.size.y >= b.get_rect().end.y + 4.0, "box %s, button ends at %s" % [s.size.y, b.get_rect().end.y])
