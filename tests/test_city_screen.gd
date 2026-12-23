extends RefCounted
## The city screen: the town plan with a Button per building, the X panel with recruiting, garrison, army transfer and
## promotion, and its place in the campaign scene. Input goes through the viewport like real input.

const DIR := "user://test_city_saves"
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
	DirAccess.make_dir_recursive_absolute(DIR)
	CampaignScene.save_dir = DIR


func teardown() -> void:
	vp.free()
	CampaignScene.current = null
	CampaignScene.save_dir = "user://test_runner_saves" # never the owner's saves


func _screen(c: Campaign, city := 0) -> CityScreen:
	var s := CityScreen.new()
	vp.add_child(s)
	s.open(c, city)
	return s


## The men per key of a regiment list (phase E: campaign armies and garrisons hold regiments).
func _counts(regs: Array) -> Dictionary:
	return Regiments.counts(regs)


## Sets city `city`'s whole garrison / army `i` from unit counts (they become regiments).
func _garrison(c: Campaign, city: int, units: Dictionary) -> void:
	c.state.cities[city].garrison_regiments = c.state.new_regiments(units)


func _army(c: Campaign, i: int, units: Dictionary) -> void:
	c.state.armies[i].regiments = c.state.new_regiments(units)


## Sets one key's men of a city's garrison, keeping the others.
func _set_garrison(c: Campaign, city: int, key: String, n: int) -> void:
	var u := Regiments.counts(c.state.cities[city].garrison_regiments)
	u[key] = n
	if n <= 0:
		u.erase(key)
	c.state.cities[city].garrison_regiments = c.state.new_regiments(u)


func _send(e: InputEvent) -> void:
	vp.push_input(e, true)


func _key(key: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = key
		e.keycode = key
		e.pressed = down
		_send(e)


func _pad(button: JoyButton) -> void:
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = button
		e.pressed = down
		_send(e)


func _action(name: StringName) -> void:
	for down in [true, false]:
		var e := InputEventAction.new()
		e.action = name
		e.pressed = down
		_send(e)


func _widgets(root: Node, out: Array[Control] = []) -> Array[Control]:
	for ch in root.get_children():
		if (ch is Label or ch is Button) and (ch as Control).is_visible_in_tree():
			out.append(ch)
		_widgets(ch, out)
	return out


func _check_text_and_bounds(root: Node, what: String) -> void:
	var seen := 0
	for w in _widgets(root):
		seen += 1
		T.ok(
			w.get_theme_font_size(&"font_size") >= (18 if w.name != &"Title" else UnitCard.TITLE_FONT), # a card's name
			"%s: font size of '%s'" % [what, w.get("text")],
		)
		T.ok(
			SCREEN.encloses(w.get_global_rect()),
			"%s: '%s' inside 1280x800: %s" % [what, w.get("text"), w.get_global_rect()],
		)
	T.ok(seen > 0, what + ": has text")


func test_a_row_and_a_place_per_building() -> void:
	var s := _screen(Campaign.create(1))
	for key: String in CampaignData.BUILDINGS:
		var name: String = CampaignData.BUILDINGS[key].name
		T.ok(s.row_text(key).begins_with(name), "row for " + key + ": " + s.row_text(key))
		T.ok(s.build_button(key) != null, "a place for " + key)
		T.ok(s.build_button(key).text.begins_with(name), "the place says " + name)
	T.eq(vp.gui_get_focus_owner(), s.build_button("keep"), "focus starts on the keep")


func _row(s: CityScreen, key: String, part: String) -> Control:
	return s._rows[key].find_child(part, true, false)


func test_every_building_level_has_a_picture_and_an_effect() -> void:
	for key: String in CampaignData.BUILDINGS:
		var info: Dictionary = CampaignData.BUILDINGS[key]
		for level in info.levels.size() + 1:
			T.ok(ResourceLoader.exists(CityScreen.PICTURES % [key, level]), "picture %s level %d" % [key, level])
		for level in range(1, info.levels.size() + 1):
			var text := CampaignData.effect_text(key, level)
			T.ok(text != "" and not text.contains("{"), "effect %s level %d: %s" % [key, level, text])
	for kind: String in GameData.campaign_factions(): # playtest round 3: a building names its troops, and no level gives nothing
		for key: String in CampaignData.buildings_of(kind):
			for level in range(1, CampaignData.building(kind, key).levels.size() + 1):
				var text := CampaignData.effect_text(key, level, kind)
				T.ok(text != "" and not text.contains("{") and not text.ends_with(" "), "%s %s level %d: %s" % [kind, key, level, text])
	T.eq(CampaignData.effect_text("pyre_yard", 1, "cult"), "Hires %s" % GameData.UNITS.zealot.name, "the troop by its name")
	T.eq(CampaignData.effect_text("stone_pit", 2, "beasts"), CampaignData.effect_text("stone_pit", 1, "beasts"), "a level an old save holds")
	for kind: String in GameData.campaign_factions(): # a faction's own buildings too (phase 8: the Dead's, the Cult's)
		if CampaignData.economy(kind).get("horde", false):
			continue # a horde's camp has no town pictures
		var set := CampaignData.buildings_of(kind)
		for key: String in set:
			for level in set[key].levels.size() + 1:
				T.ok(ResourceLoader.exists(CityScreen.PICTURES % [key, level]), "%s picture %s level %d" % [kind, key, level])
	T.eq(CampaignData.effect_text("market", 2), "+%d gold a turn" % CampaignData.BUILDINGS.market.income[2], "market income from the data")
	T.eq(CampaignData.effect_text("wall", 1), "Gate with %d hp" % CampaignData.BUILDINGS.wall.gate_hp[1], "gate hp from the data")
	T.eq(CampaignData.effect_text("towers", 2), "%d towers shoot attackers" % CampaignData.BUILDINGS.towers.count[2], "tower count from the data")


func test_rows_have_picture_pips_cost_and_turns() -> void:
	var c := Campaign.create(1)
	c.state.cities[0].buildings.keep = 2
	var s := _screen(c)
	for key: String in CampaignData.BUILDINGS:
		var level: int = c.state.cities[0].buildings.get(key, 0)
		var pic := _row(s, key, "Picture") as TextureRect
		var want: String = CityScreen.PICTURES % [key, level]
		T.eq((pic.texture as AtlasTexture).atlas.resource_path, want, "%s row picture of level %d" % [key, level])
		T.eq(pic.custom_minimum_size, Vector2.ONE * CityScreen.ROW_PICTURE, key + " picture is ROW_PICTURE px")
		var pips := _row(s, key, "Pips") as Ink.Pips
		T.eq(pips.total, CampaignData.BUILDINGS[key].levels.size(), key + " pips: one per level")
		T.eq(pips.built, level, key + " pips: filled = built")
	T.eq((_row(s, "market", "Cost") as Label).text, "250", "market: next level costs 250")
	T.eq((_row(s, "market", "Turns") as Label).text, "3 turns", "and takes 3 turns")
	T.ok(_row(s, "market", "Coin").visible and _row(s, "market", "Glass").visible, "with the coin and the hourglass")
	T.ok(not _row(s, "market", "Lock").visible, "nothing blocks it")
	T.eq((_row(s, "keep", "Cost") as Label).text, "600", "keep: 600 for level 3")


func test_blocked_unaffordable_and_complete_rows() -> void:
	var c := Campaign.create(1)
	var s := _screen(c)
	T.ok(_row(s, "barracks", "Lock").visible, "barracks: the lock")
	T.eq((_row(s, "barracks", "Note") as Label).text, "Needs keep 2", "says what it needs")
	T.ok(not _row(s, "barracks", "Cost").visible, "no cost for a blocked building")
	T.ok(_row(s, "keep", "Cost").get_theme_color("font_color") != CityScreen.RED, "400 g pays the keep's 300")
	c.state.factions[0].gold = 100
	s.refresh()
	T.eq(_row(s, "keep", "Cost").get_theme_color("font_color"), CityScreen.RED, "a cost the faction cannot pay is red")
	for key: String in CampaignData.BUILDINGS:
		c.state.cities[0].buildings[key] = CampaignData.BUILDINGS[key].levels.size()
	s.refresh()
	for key: String in CampaignData.BUILDINGS:
		T.eq((_row(s, key, "Note") as Label).text, "Complete", key + " complete")
		T.ok(not _row(s, key, "Cost").visible and not _row(s, key, "Coin").visible, key + ": no cost when complete")
		T.ok(not _row(s, key, "Lock").visible, key + ": no lock")


func test_detail_follows_the_focus_and_builds() -> void:
	var c := Campaign.create(1)
	c.state.cities[0].buildings.keep = 2
	var s := _screen(c)
	var size_before := s._side.size
	s.build_button("market").grab_focus()
	T.eq(s._d_name.text, "Market", "the detail names the focused building")
	T.ok(s._d_effect.text.contains("+80 gold a turn"), "and what level 2 gives: " + s._d_effect.text)
	T.eq((s._big.texture as AtlasTexture).atlas.resource_path, CityScreen.PICTURES % ["market", 2], "next level's picture")
	T.eq(s._d_build.text, "Build level 2", "Build button")
	s._d_build.pressed.emit()
	T.ok(s._confirm.is_open, "the Build button asks first")
	T.eq(c.state.factions[0].gold, 400, "and has spent nothing")
	T.ok(s._confirm.no.has_focus(), "Cancel is focused")
	s._confirm.no.pressed.emit()
	T.ok(not s._confirm.is_open and c.state.factions[0].gold == 400, "Cancel builds nothing")
	s._d_build.pressed.emit()
	s._confirm.yes.pressed.emit()
	T.eq(c.state.factions[0].gold, 150, "Build builds: 400 - 250")
	T.eq(s._d_build.text, "Building...", "and shows it")
	s.build_button("barracks").grab_focus()
	T.eq(s._msg.text, "Already building", "a blocked building says why under its effect")
	for key: String in CampaignData.BUILDINGS:
		s.build_button(key).grab_focus()
		T.eq(s._side.size, size_before, "the side panel keeps its size on " + key)
		T.eq(s._side.size, CityScreen.SIDE_RECT.size, "and is as big as SIDE_RECT on " + key)


func test_clicking_a_row_puts_the_cursor_on_its_place() -> void:
	var s := _screen(Campaign.create(1))
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	s._rows.market.gui_input.emit(e)
	T.eq(s.focused_key(), "market", "the row's place has the cursor")


## Nine rows do not fit over the detail: the list scrolls to the focused building's row (Task 12, the smithy).
func test_the_list_scrolls_to_the_focused_row() -> void:
	var s := _screen(Campaign.create(1))
	await tree.process_frame
	var last: String = CampaignData.BUILDINGS.keys()[-1]
	s.build_button(last).grab_focus()
	await tree.process_frame
	await tree.process_frame
	T.ok(s._list.get_global_rect().encloses(s._rows[last].get_global_rect()), "the %s row is in view" % last)
	s.build_button("keep").grab_focus()
	await tree.process_frame
	await tree.process_frame
	T.ok(s._list.get_global_rect().encloses(s._rows.keep.get_global_rect()), "and back up to the keep")


## The mouse wheel over a row scrolls the list (the rows pass it on).
func test_the_wheel_over_a_row_scrolls_the_list() -> void:
	var s := _screen(Campaign.create(1))
	await tree.process_frame
	await tree.process_frame
	T.eq(s._list.scroll_vertical, 0, "starts at the top, the keep in view")
	var at: Vector2 = s._rows.market.get_global_rect().get_center()
	for i in 3:
		for down in [true, false]:
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_WHEEL_DOWN
			e.pressed = down
			e.factor = 1.0
			e.position = at
			e.global_position = at
			_send(e)
	await tree.process_frame
	T.ok(s._list.scroll_vertical > 0, "scrolled: %d" % s._list.scroll_vertical)


func test_dpad_moves_between_places() -> void:
	var s := _screen(Campaign.create(1))
	_action(&"ui_left")
	var first := vp.gui_get_focus_owner()
	T.ok(first != s.build_button("keep"), "left leaves the keep")
	T.ok(s.focused_key() != "keep", "the screen knows which place is focused: " + s.focused_key())
	_action(&"ui_right")
	T.eq(vp.gui_get_focus_owner(), s.build_button("keep"), "right comes back to the keep")


func test_focused_place_gets_the_red_ink_outline() -> void:
	var s := _screen(Campaign.create(1))
	var keep := s.build_button("keep")
	var rects := s.focus_outlines()
	T.eq(rects.size(), 1, "one outline on the keep")
	T.ok(
		rects[0].encloses(Rect2(keep.position, keep.size)),
		"round the keep's place: %s" % rects[0],
	)
	_action(&"ui_left")
	var moved := s.focus_outlines()
	T.ok(moved[0] != rects[0], "the outline follows the cursor")
	s.build_button("wall").grab_focus()
	T.eq(s.focus_outlines().size(), 2, "the wall's place also outlines the gate")
	s.build_button("towers").grab_focus()
	var layout: Dictionary = CityLayouts.BY_SIZE[s.c.state.cities[0].size]
	T.eq(
		s.focus_outlines().size(),
		1 + layout.towers.size(),
		"the towers' place outlines every tower block",
	)
	s.open_panel()
	s.close_panel()
	T.ok(not s.focus_outlines().is_empty(), "still outlined after the panel closes")


func test_back_leaves_and_help_opens() -> void:
	var s := _screen(Campaign.create(1))
	var closed := []
	s.closed.connect(
		func():
			closed.append(1),
	)
	T.ok(s.back_button().text == "Back to the map", "Back says where it goes")
	s.back_button().pressed.emit()
	T.eq(closed.size(), 1, "the Back button leaves the screen")
	s._help.open()
	T.ok(s._help.visible, "the Help button opens the campaign help")
	s._help.close()
	T.ok(not s._help.visible, "and Close hides it")


func test_market_build_costs_gold_and_shows_turns() -> void:
	var c := Campaign.create(1)
	c.state.cities[0].buildings.keep = 2 # the keep-level rule
	var s := _screen(c)
	T.ok(
		"250 g" in s.row_text("market") and "3 turns" in s.row_text("market"),
		"next level: " + s.row_text("market"),
	)
	T.ok(not s.build_button("market").disabled, "market may be built")
	s.build_button("market").pressed.emit()
	T.ok(s._confirm.is_open, "a click on a place asks first")
	T.eq(s._confirm._title.text, "Build Market level 2?", "the title names the building and level")
	T.eq(s._confirm._text.text, "250 gold, 3 turns.", "the text gives cost and turns")
	s._confirm.yes.pressed.emit()
	T.eq(c.state.factions[0].gold, 150, "gold 400 - 250")
	T.ok(
		"Building: 3 turns" in s.row_text("market"),
		"row shows the build: " + s.row_text("market"),
	)
	T.ok(s.build_button("keep").disabled, "only one build at a time")
	T.ok("Already building" in s.row_text("keep"), "and says why")


func test_barracks_disabled_with_reason() -> void:
	var c := Campaign.create(1)
	var s := _screen(c)
	T.ok(s.build_button("barracks").disabled, "barracks level 2 needs keep level 2")
	T.ok(
		"Needs keep level 2" in s.row_text("barracks"),
		"reason readable: " + s.row_text("barracks"),
	)
	s.build_button("barracks").pressed.emit()
	T.eq(c.state.factions[0].gold, 400, "a disabled place builds nothing")
	s.build_button("barracks").grab_focus()
	T.eq(
		s.focused_key(),
		"barracks",
		"a disabled place still takes the cursor, so its reason can be read",
	)


## Two frames: containers sort a frame after a change.
func _settle() -> void:
	for i in 2:
		await tree.process_frame


## A real mouse click on the middle of a control, through the viewport.
func _click(c: Control, shift := false) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = c.get_global_rect().get_center()
		e.pressed = down
		e.shift_pressed = shift
		_send(e)


func test_x_opens_the_panel_and_a_click_on_a_recruit_card_adds_a_regiment() -> void:
	var c := Campaign.create(1)
	var size := Regiments.size_of("recruit")
	var price: int = GameData.UNITS.recruit.cost * size
	c.state.factions[0].gold = price # exactly one whole regiment
	var s := _screen(c)
	T.ok(not s.panel_open, "plan first")
	_pad(JOY_BUTTON_X)
	T.ok(s.panel_open, "X opens the panel")
	await _settle()
	T.ok(s.is_ancestor_of(vp.gui_get_focus_owner()), "focus inside")
	var card := s.recruit_card("recruit")
	T.ok(not card.disabled, "recruit may be hired")
	T.eq(card.price_text(), str(price), "the card shows the price of a whole regiment of %d" % size)
	T.ok(s.recruit_card("squire").disabled, "squire needs stable level 2")
	T.ok("Needs stable level 2" in s.recruit_card("squire").tooltip_text, "reason in the tooltip")
	_click(card)
	T.eq(_counts(c.state.cities[0].garrison_regiments).get("recruit", 0), 60 + size, "a whole regiment joined the garrison")
	T.eq(c.state.factions[0].gold, 0, "for cost x size")
	T.eq(s.garrison_count("recruit"), 60 + size, "and the panel shows it")
	# phase E Task 16: one card per regiment, the new regiment has its own card
	var fresh: Dictionary = c.state.cities[0].garrison_regiments.back()
	T.eq(s.regiment_card(fresh.id).count_text(), str(size), "the new regiment has a card of its own with %d men" % size)
	T.eq(s.garrison_card("recruit").count_text(), "60", "the old one keeps its card")
	_click(s.recruit_card("recruit"))
	T.ok(s.recruit_card("recruit").disabled, "no gold left, no hiring")
	T.ok("Not enough gold" in s.recruit_card("recruit").tooltip_text, "and the card says why")
	_click(s.recruit_card("recruit"))
	T.eq(_counts(c.state.cities[0].garrison_regiments).get("recruit", 0), 60 + size, "a click on a card that cannot be hired does nothing")


func test_recruit_list_follows_the_faction() -> void:
	var c := Campaign.create(1)
	c.state.cities[0].owner = 1 # the Hollow Host holds Harrowgate for this test
	var s := _screen(c)
	s.open_panel()
	T.ok(s.recruit_card("swarm") != null, "that faction's troops")
	T.ok(s.recruit_card("recruit") == null, "and only those")


func test_click_moves_a_regiment_and_shift_click_moves_all() -> void:
	var c := Campaign.create(1)
	var size := Regiments.size_of("hunter")
	_garrison(c, 0, { recruit = 2 * size })
	_army(c, 0, { hunter = 2 * size }) # two hunter regiments in the army
	var s := _screen(c)
	s.open_panel()
	await _settle()
	var army: Array = c.state.armies[0].regiments
	var gar: Array = c.state.cities[0].garrison_regiments
	_click(s.army_card("hunter")) # army to garrison: one whole regiment
	T.eq(_counts(army).get("hunter", 0), size, "one hunter regiment left the army")
	T.eq(_counts(gar).get("hunter", 0), size, "one joined the garrison")
	T.eq(s.army_count("hunter"), size, "the panel shows it")
	await _settle()
	_click(s.garrison_card("hunter"), true) # Shift: every hunter regiment back
	T.eq(_counts(army).get("hunter", 0), 2 * size, "Shift moved all of them back")
	T.ok(not _counts(gar).has("hunter"), "garrison key gone at zero")
	T.ok(s.garrison_card("hunter") == null, "and its card with it")
	_click(s.garrison_card("recruit")) # garrison to army: one whole regiment
	T.eq(_counts(gar).get("recruit", 0), size, "one regiment at a time")
	T.eq(s.garrison_count("recruit"), size, "the panel follows")
	await _settle()
	_click(s.garrison_card("recruit"), true)
	T.ok(not _counts(gar).has("recruit"), "Shift moves all of them")
	T.eq(_counts(army).get("recruit", 0), 2 * size, "2 x size in the army")
	await _settle()
	_click(s.army_card("recruit"), true)
	T.eq(_counts(gar).get("recruit", 0), 2 * size, "Shift moves the whole army type to the garrison")
	T.ok(not _counts(army).has("recruit"), "army key gone")


## phase E Task 16: one card per regiment; a click moves that regiment and no other of its type.
func test_city_moves_regiment_by_click() -> void:
	var c := Campaign.create(1)
	_garrison(c, 0, { recruit = 100, hunter = 60 }) # recruit: 50 + 50, hunter: one
	_army(c, 0, { })
	var s := _screen(c)
	s.open_panel()
	await _settle()
	var gar: Array = c.state.cities[0].garrison_regiments
	var army: Array = c.state.armies[0].regiments
	T.eq(s._gar_strip.get_child_count(), 3, "a card per regiment: 2 recruit and 1 hunter")
	var second: Dictionary = gar[1]
	T.eq(s.regiment_card(second.id).count_text(), "50", "its card shows its own men")
	_click(s.regiment_card(second.id))
	T.eq(army.size(), 1, "one regiment moved")
	T.eq(army[0].id, second.id, "the one clicked, not the first of its type")
	T.eq(gar.size(), 2, "the other two stayed")
	await _settle()
	T.ok(s.regiment_card(second.id) in s._army_cards.values(), "its card is in the army strip now")
	_click(s.regiment_card(second.id)) # and back again by the army card
	T.eq(army.size(), 0, "it went back")
	T.eq(gar.size(), 3, "to the garrison")


## phase E Task 16: Merge shows under a regiment below full that has a mate; it pours the smallest mate in.
func test_merge_plate_pours_the_smallest_mate_in() -> void:
	var c := Campaign.create(1)
	_garrison(c, 0, { recruit = 60, hunter = 60 })
	c.state.cities[0].garrison_regiments.append_array(c.state.new_regiments({ recruit = 10 }))
	c.state.cities[0].garrison_regiments.append_array(c.state.new_regiments({ recruit = 20 }))
	_army(c, 0, { })
	var s := _screen(c)
	s.open_panel()
	await _settle()
	var regs: Array = c.state.cities[0].garrison_regiments
	var full: Dictionary = regs[0]
	var small: Dictionary = regs[2]
	var mid: Dictionary = regs[3]
	T.ok(not s.merge_plate(full.id).visible, "a full regiment has no Merge plate")
	T.ok(not s.merge_plate(regs[1].id).visible, "a lone type has none")
	T.ok(s.merge_plate(mid.id).visible, "a regiment below full with a mate has one")
	_click(s.merge_plate(mid.id))
	T.eq(regs.size(), 3, "the smaller mate was emptied away")
	T.eq(mid.men, 30, "the 20-man regiment took the 10 men")
	await _settle()
	T.ok(s.regiment_card(small.id) == null, "and its card went")
	T.eq(s.regiment_card(mid.id).count_text(), "30", "the card shows the new men")


## phase E Task 16: a Promote plate sits under each garrison regiment and promotes that one only.
func test_promote_plate_per_regiment() -> void:
	var c := Campaign.create(1)
	c.state.cities[0].buildings.barracks = 2
	_garrison(c, 0, { recruit = 100 }) # 50 + 50
	c.state.factions[0].gold = 100000
	var s := _screen(c)
	s.open_panel()
	await _settle()
	var regs: Array = c.state.cities[0].garrison_regiments
	var a: Dictionary = regs[0]
	var b: Dictionary = regs[1]
	T.ok(s.promote_plate_of(a.id, "spearman") != null and s.promote_plate_of(b.id, "spearman") != null, "a plate under each")
	_click(s.promote_plate_of(b.id, "spearman"))
	T.eq(b.key, "spearman", "the second regiment was promoted")
	T.eq(a.key, "recruit", "the first was not")
	await _settle()
	T.ok(s.promote_plate_of(a.id, "spearman") != null, "its plate is still there")


func test_a_card_takes_the_pad_button_too() -> void:
	var c := Campaign.create(1)
	var size := Regiments.size_of("recruit")
	_garrison(c, 0, { recruit = 2 * size })
	var s := _screen(c)
	s.open_panel()
	await _settle()
	s.garrison_card("recruit").grab_focus()
	_pad(JOY_BUTTON_A)
	T.eq(_counts(c.state.cities[0].garrison_regiments).get("recruit", 0), size, "A on a focused card moves one regiment")


func test_no_army_no_transfer() -> void:
	var c := Campaign.create(1)
	c.state.armies[0].cell = c.node_cell(4)
	var s := _screen(c)
	s.open_panel()
	await _settle()
	T.ok(s.army_card("recruit") == null, "no army here, no army strip")
	var card := s.garrison_card("recruit")
	T.ok(card.disabled, "nothing to move to")
	T.ok("army" in card.tooltip_text.to_lower(), "the tooltip says why: " + card.tooltip_text)
	_click(card)
	T.eq(_counts(c.state.cities[0].garrison_regiments).get("recruit", 0), 60, "nothing moved")


func test_promote_needs_barracks_two() -> void:
	var c := Campaign.create(1)
	var size := Regiments.size_of("recruit")
	c.state.factions[0].gold = 100000
	_garrison(c, 0, { recruit = 2 * size }) # two whole recruit regiments
	var s := _screen(c)
	s.open_panel()
	T.ok(s.promote_plate("recruit") == null, "no promote plate at barracks level 1")
	s.close_panel()
	c.state.cities[0].buildings.barracks = 2
	s.open_panel()
	await _settle()
	var b := s.promote_plate("recruit")
	T.ok(b != null and not b.disabled, "promote offered at barracks level 2")
	var price: int = GameData.UNITS.recruit.up * size
	T.ok("%d g" % price in b.tooltip_text, "the price of a whole regiment is in the tooltip: " + b.tooltip_text)
	_click(b)
	T.eq(_counts(c.state.cities[0].garrison_regiments).get("recruit", 0), size, "one whole regiment promoted")
	T.eq(_counts(c.state.cities[0].garrison_regiments).get("spearman", 0), size, "to spearmen")
	T.eq(c.state.factions[0].gold, 100000 - price, "at up x men")
	var sword := s.promote_plate("recruit", "swordsman")
	T.ok(sword != null and not sword.disabled, "the second choice has its own plate")
	T.ok(s.promote_plate("squire") == null, "an army-only type has no plate")
	_set_garrison(c, 0, "knight", 5)
	s.refresh()
	T.ok(s.promote_plate("knight") == null, "a type with no next has no plate")


## Phase 7 Ruling 7: one Promote plate per choice, named after the target; a tier 3 plate waits for barracks 3.
## BUG-12: a faction whose promoting building is not the barracks gets Promote plates, the tooltip names that building,
## and the plates appear at once when it reaches level 2 with the screen open.
func test_promote_follows_the_factions_building() -> void:
	var c := Campaign.create(1)
	c.state.factions[0].key = "cult"
	CampaignData.clear_building_cache()
	c.state.factions[0].gold = 100000
	c.state.cities[0].buildings = { keep = 1, pyre_yard = 1 }
	_garrison(c, 0, { zealot = Regiments.size_of("zealot") })
	var s := _screen(c)
	s.open_panel()
	await _settle()
	T.ok(s.promote_plate("zealot", "flagellant") == null, "no plate at pyre yard level 1")
	c.state.cities[0].buildings.pyre_yard = 2
	s.refresh()
	await _settle()
	var b := s.promote_plate("zealot", "flagellant")
	T.ok(b != null, "the plate shows when the pyre yard reaches level 2, no reopen")
	if b != null:
		T.ok(not b.disabled, "and is enabled")
	var hi := s.promote_plate("zealot", "ashguard")
	if hi != null and hi.disabled:
		T.ok("pyre yard" in hi.tooltip_text and not "barracks" in hi.tooltip_text, "the tooltip names the building: " + hi.tooltip_text)
	CampaignData.clear_building_cache()


func test_two_promote_plates_and_the_tier_rule() -> void:
	var c := Campaign.create(1)
	c.state.cities[0].buildings = { keep = 3, barracks = 2 }
	_garrison(c, 0, { recruit = 20, spearman = 20, hunter = 20 })
	c.state.factions[0].gold = 100000
	var s := _screen(c)
	s.open_panel()
	await _settle()
	var spear := s.promote_plate("recruit", "spearman")
	var sword := s.promote_plate("recruit", "swordsman")
	T.ok(spear != null and sword != null and spear != sword, "two plates under the recruit")
	T.eq(spear.text, "Spearman", "named after its target")
	T.eq(sword.text, "Swordsman", "both")
	var price: int = 20 * GameData.UNITS.recruit.up
	T.ok("Swordsman" in sword.tooltip_text and "%d g" % price in sword.tooltip_text, "price and target in the tooltip: " + sword.tooltip_text)
	T.eq(s.promote_plate("spearman").text, "Promote", "one choice: the plain word")
	T.ok(s.promote_plate("spearman").disabled, "a tier 3 target needs barracks 3 at barracks 2")
	T.ok("barracks level 3" in s.promote_plate("spearman").tooltip_text, "and says so: " + s.promote_plate("spearman").tooltip_text)
	_click(sword)
	T.eq(_counts(c.state.cities[0].garrison_regiments).get("swordsman", 0), 20, "the click promotes the whole regiment into the swordsman")
	T.eq(_counts(c.state.cities[0].garrison_regiments).get("spearman", 0), 20, "not into the spearman")
	T.eq(c.state.factions[0].gold, 100000 - price, "up x the regiment's men")
	s.close_panel()
	c.state.cities[0].buildings.barracks = 3
	s.open_panel()
	await _settle()
	T.ok(not s.promote_plate("spearman").disabled, "barracks 3 opens it")
	_click(s.promote_plate("spearman"))
	T.eq(_counts(c.state.cities[0].garrison_regiments).get("halberdier", 0), 20, "twenty halberdiers")


func test_recruit_cards_show_the_regiment_and_the_price_times_it() -> void:
	var c := Campaign.create(1)
	c.state.cities[0].buildings = { keep = 3, barracks = 1, sanctum = 2, workshop = 1 }
	c.state.factions[0].gold = 10000
	var s := _screen(c)
	s.open_panel()
	await _settle()
	var mage: int = Regiments.size_of("lamp_sister")
	var card := s.recruit_card("lamp_sister")
	T.ok(card != null and "+%d" % mage == card.count_label().text, "a mage card says +%d" % mage)
	var mage_price: int = mage * GameData.UNITS.lamp_sister.cost
	T.ok("%d g" % mage_price in card.tooltip_text, "%d x %d g in the tooltip: %s" % [mage, GameData.UNITS.lamp_sister.cost, card.tooltip_text])
	T.ok("+%d" % Regiments.size_of("ram") == s.recruit_card("ram").count_label().text, "the ram card says +%d" % Regiments.size_of("ram"))
	T.ok("+%d" % Regiments.size_of("recruit") == s.recruit_card("recruit").count_label().text, "a troop card +%d" % Regiments.size_of("recruit"))
	T.ok(s.recruit_card("recruit").count_label().visible, "and it can be seen") # playtest round 3: written, but hidden
	_click(card)
	T.eq(_counts(c.state.cities[0].garrison_regiments).get("lamp_sister", 0), mage, "the click hires a whole regiment")


## Review fix: the army card of a type going away must not drop the garrison's Promote plate from the panel's bookkeeping.
func test_promote_plate_survives_the_army_card_going() -> void:
	var c := Campaign.create(1)
	c.state.cities[0].buildings.barracks = 2
	var s := _screen(c)
	s.open_panel()
	await _settle()
	_click(s.army_card("recruit"), true) # all the army's recruits go to the garrison
	T.ok(s.army_card("recruit") == null, "the army card is gone")
	T.ok(s.promote_plate("recruit") != null, "the garrison's plate is still there")
	c.state.factions[0].gold = 0
	s.refresh()
	T.ok(s.promote_plate("recruit").disabled, "and it follows the gold")
	T.ok("not enough gold" in s.promote_plate("recruit").tooltip_text, "and says why")


## Review fix: a Shift press that never became a click (a disabled card) must not make a later pad press move all.
func test_shift_does_not_stick_to_a_disabled_card() -> void:
	var c := Campaign.create(1)
	var size := Regiments.size_of("recruit")
	_garrison(c, 0, { recruit = 2 * size })
	c.state.armies[0].cell = c.node_cell(4) # no army here: the garrison cards are disabled
	var s := _screen(c)
	s.open_panel()
	await _settle()
	_click(s.garrison_card("recruit"), true)
	c.state.armies[0].cell = c.node_cell(0) # the army comes back
	s.refresh()
	s.garrison_card("recruit").grab_focus()
	_pad(JOY_BUTTON_A)
	T.eq(_counts(c.state.cities[0].garrison_regiments).get("recruit", 0), size, "A moves one regiment, not all")


## Review fix: the garrison cells are all as wide, with or without a Promote plate; the focus outline of the first card
## is not clipped by the strip.
func test_even_cells_and_an_unclipped_focus_outline() -> void:
	var c := Campaign.create(1)
	c.state.cities[0].buildings.barracks = 2
	_set_garrison(c, 0, "knight", 5) # a type with no next: no plate
	var s := _screen(c)
	s.open_panel()
	await _settle()
	var widths := { }
	for rid: int in s._gar_cards: # phase E Task 16: the strip is keyed by regiment id
		widths[s._cell(s._gar_cards[rid], s._gar_strip).size.x] = true
	T.eq(widths.size(), 1, "one cell width in the garrison strip: %s" % [widths.keys()])
	for strip: HFlowContainer in [s._gar_strip, s._army_strip]:
		var clip := (strip.get_parent().get_parent() as Control).get_global_rect()
		var first := strip.get_child(0) as Control
		var card := first.get_child(0) as Control if first is VBoxContainer else first
		T.ok(clip.encloses(card.get_global_rect().grow(UnitCard.BORDER / 2.0 + 2.0)), "the outline fits the scroll area")


## Every troop type at four digits in both strips, gold for all, barracks 2: nothing leaves the screen, the strips scroll
## instead, and every card keeps its size.
func test_cards_fit_with_every_troop_at_a_full_regiment() -> void: # men/full at the biggest regiment is the widest count a card shows (1234 men of every type made ~1600 cards and an 8 GB peak)
	var c := Campaign.create(1)
	c.state.cities[0].buildings.barracks = 2
	c.state.factions[0].gold = 9999
	var types: Array[String] = []
	var gar := { }
	var army := { }
	for k: String in GameData.UNITS:
		if GameData.UNITS[k].cls != "hero" and GameData.UNITS[k].has("icon"): # not a hero type, the gate or the towers (they have no icon)
			types.append(k)
			gar[k] = Regiments.size_of(k)
			army[k] = Regiments.size_of(k)
	_garrison(c, 0, gar)
	_army(c, 0, army)
	var s := _screen(c)
	s.open_panel()
	await _settle()
	T.ok(SCREEN.encloses(s._panel_box.get_global_rect()), "the panel fits: %s" % s._panel_box.get_global_rect())
	var seen := 0
	for key in types:
		for card: UnitCard in [s.garrison_card(key), s.army_card(key)]:
			seen += 1
			T.ok(card != null, "a card for " + key)
			T.eq(card.custom_minimum_size.x, UnitCard.SIZE.x, "card width " + key)
			T.ok(card.count_label().get_theme_font_size(&"font_size") >= 20, "count at 20 px")
			T.ok(card.count_label().size.x >= card.count_label().get_minimum_size().x, "the men/full count fits its card")
	T.eq(seen, types.size() * 2, "both strips hold every type")
	var strip_box := s._panel_box.find_child("Strips", true, false) as Control
	T.ok(strip_box.get_global_rect().size.y <= 330, "the strips scroll instead of growing: %s" % strip_box.get_global_rect())


func test_b_and_esc_close_the_panel_then_the_screen() -> void:
	var s := _screen(Campaign.create(1))
	var closed := []
	s.closed.connect(
		func():
			closed.append(1),
	)
	_pad(JOY_BUTTON_X)
	_pad(JOY_BUTTON_B)
	T.ok(not s.panel_open, "B closes the panel")
	T.eq(closed.size(), 0, "not the screen")
	T.eq(vp.gui_get_focus_owner(), s.build_button("keep"), "focus back on the place")
	_action(&"ui_cancel")
	T.eq(closed.size(), 1, "ui_cancel closes the screen")
	_key(KEY_X)
	_key(KEY_ESCAPE)
	_key(KEY_ESCAPE)
	T.eq(closed.size(), 2, "Esc closes the panel, then the screen")


func test_text_size_and_bounds() -> void:
	var c := Campaign.create(1)
	c.state.cities[0].buildings.keep = 2
	c.state.cities[0].buildings.barracks = 2
	var s := _screen(c)
	_check_text_and_bounds(s, "plan")
	s.open_panel()
	await _settle()
	_check_text_and_bounds(s, "panel")
	s.close_panel()
	s.build_button("market").pressed.emit()
	_check_text_and_bounds(s, "the build confirm")
	s._confirm.yes.pressed.emit()
	_check_text_and_bounds(s, "plan while building")


func test_in_the_campaign_scene() -> void:
	CampaignScene.current = Campaign.create(1)
	CampaignScene.current.state.factions[0].gold = 2000 # a whole regiment of recruits costs 1200
	var scene: CampaignScene = load("res://game/campaign_scene.tscn").instantiate()
	vp.add_child(scene)
	_pad(JOY_BUTTON_Y)
	T.ok(scene.city_screen.visible, "Y opens the city screen")
	_action(&"ui_right")
	T.ok(scene.city_screen.is_ancestor_of(vp.gui_get_focus_owner()), "the D-pad moves in the city, not the map")
	_pad(JOY_BUTTON_X)
	scene.city_screen.recruit_card("recruit").pressed.emit()
	_pad(JOY_BUTTON_B)
	_key(KEY_ESCAPE)
	T.ok(not scene.city_screen.visible, "Esc closes it")
	T.ok(not scene.menu_open, "and does not also open the menu")
	T.eq(vp.gui_get_focus_owner(), scene.map.map_control(), "map focus back")
	T.ok(
		" %d " % (2000 - GameData.UNITS.recruit.cost * Regiments.size_of("recruit")) in scene.map.bar_text(),
		"the map shows the gold spent: " + scene.map.bar_text(),
	)


func test_the_empty_plot_picture_is_a_real_drawing() -> void:
	var t := CityScreen.plot_picture() as AtlasTexture
	T.ok(t != null and t.atlas != null and t.get_width() > 0, "the plot picture is a texture")
	var im := t.atlas.get_image().get_region(t.region)
	T.ok(not im.is_invisible(), "with pixels in it")
	T.ok(CityScreen.picture("range", 1) == CityScreen.picture("range", 1), "kept, so a draw command's texture is never freed")
	var opaque := 0
	for x in range(0, im.get_width(), 8):
		for y in range(0, im.get_height(), 8):
			opaque += 1 if im.get_pixel(x, y).a > 0.5 else 0
	T.ok(opaque > 100 and opaque < (im.get_width() / 8) * (im.get_height() / 8) * 0.8, "a drawing on a clear ground, not a filled square")


## Every layout size: a free place is an empty plot, a built building stands on its own place, and a building with no
## place (not built) has a ghost Button, which draws nothing and takes no click.
func test_free_places_are_plots_and_buildings_stand_on_places() -> void:
	for size: String in CityLayouts.BY_SIZE:
		var c := Campaign.create(1)
		c.state.cities[0].size = size
		c.state.cities[0].buildings = { keep = 1, barracks = 1, market = 1, wall = 1 }
		c.assign_places()
		var s := _screen(c)
		var layout: Dictionary = CityLayouts.BY_SIZE[size]
		var stand := []
		for key: String in CampaignData.BUILDINGS:
			if CampaignData.needs_place(key) and c.state.cities[0].buildings.get(key, 0) > 0:
				stand.append(key)
		T.eq(s._plots.size(), layout.places.size() - stand.size(), size + ": a plot per free place")
		for key: String in stand:
			T.ok(not s._is_ghost(key), "%s: %s stands on a place" % [size, key])
			T.ok(s.build_button(key).mouse_filter != Control.MOUSE_FILTER_IGNORE, "%s: %s takes clicks" % [size, key])
		T.ok(s._is_ghost("stable"), size + ": the unbuilt stable is a ghost")
		T.eq(s.build_button("stable").mouse_filter, Control.MOUSE_FILTER_IGNORE, size + ": which takes no click")
		T.eq(s.build_button("stable").get_rect(), s._plots[0].get_rect(), size + ": on the first free plot")
		T.ok(not s.label_rects().has("stable"), size + ": and has no name band of its own")
		s.build_button("stable").grab_focus()
		T.eq(s.focus_outlines().size(), 1, size + ": the unbuilt stable has the first free plot outlined")
		T.ok(s.focus_outlines()[0].encloses(s._plots[0].get_rect()), size + ": that plot")
		s._plots[0].pressed.emit()
		T.ok("free place" in s._msg.text.to_lower(), "a click on a plot says what to do: " + s._msg.text)
		s.free()


func test_upkeep_is_explained_in_tooltips() -> void:
	var c := Campaign.create(1)
	c.state.factions[0].gold = 10000 # enough to hire, so the recruit card shows its upkeep hint
	var s := _screen(c)
	var tip: String = s._bar_upkeep.tooltip_text
	T.ok("troops %d / support %d" % [roundi(c.feed(0)), c.support(0)] in tip, "the bar: " + tip)
	T.ok("x%d" % CampaignData.OVER_SUPPORT_UPKEEP in tip, "x3 above the support: " + tip)
	T.eq(s._bar_upkeep.mouse_filter, Control.MOUSE_FILTER_STOP, "the label takes the pointer")
	T.ok(s._bar_upkeep.get_index() < s._bar_converts_icon.get_index(), "the income stands by the gold, not by the converts")
	s.open_panel()
	var card := s.recruit_card("recruit")
	T.ok("upkeep %.1f" % GameData.UNITS.recruit.upkeep in card.tooltip_text, "the card: " + card.tooltip_text)
	T.ok("per ten" in card.tooltip_text, "per ten troops: " + card.tooltip_text)
	s.free()


## A state with a slot past the layout's places (nothing tidied it): the plan opens, the building is a ghost.
func test_the_plan_opens_with_a_slot_past_the_places() -> void:
	var c := Campaign.create(1)
	c.state.cities[0].size = "village"
	c.state.cities[0].buildings = { keep = 1, barracks = 1, market = 1, wall = 1 }
	c.state.cities[0].slots = { barracks = 9, market = 1 }
	var s := _screen(c)
	T.ok(s._is_ghost("barracks"), "the building without a place is a ghost")
	T.ok(not s._is_ghost("market"), "the other stands on its place")
	T.eq(s._plots.size(), 2, "two free plots of three places")
	s.free()


## Whichever buildings stand (none, one, three, all four: more than a village has places for, as an old save can have),
## no two name bands meet and every band is inside the plan, in every layout size.
func test_name_bands_never_meet_whatever_stands() -> void:
	for size: String in CityLayouts.BY_SIZE:
		for have: Array in [[], ["market"], ["barracks", "range", "stable"], ["barracks", "range", "stable", "market"]]:
			var c := Campaign.create(1)
			c.state.cities[0].size = size
			c.state.cities[0].buildings = { keep = 1, wall = 1 }
			for key: String in have:
				c.state.cities[0].buildings[key] = 1
			c.assign_places()
			var s := _screen(c)
			var rects := s.label_rects()
			var keys := rects.keys()
			for i in keys.size():
				T.ok(CityScreen.PLAN_RECT.encloses(rects[keys[i]]), "%s %s: %s inside the plan" % [size, have, keys[i]])
				for j in range(i + 1, keys.size()):
					T.ok(
						not (rects[keys[i]] as Rect2).intersects(rects[keys[j]]),
						"%s %s: the names of %s and %s meet" % [size, have, keys[i], keys[j]],
					)
			s.free()


func test_a_full_village_says_no_free_place() -> void:
	var c := Campaign.create(1)
	c.state.cities[0].size = "village"
	var s := _screen(c) # Harrowgate has barracks, range and market: a village holds three
	T.eq(s._plots.size(), 0, "no empty plot")
	T.ok("No free place" in s.row_text("stable"), "the row says why: " + s.row_text("stable"))
	T.ok(s.build_button("stable").disabled, "the place is disabled")
	s.build_button("stable").pressed.emit()
	T.ok(not s._confirm.is_open, "and asks nothing")
	T.ok("No free place" in s._msg.text, "the message says why: " + s._msg.text)
	s.free()


func test_a_fast_second_click_cannot_hit_build() -> void:
	var c := Campaign.create(1)
	c.state.cities[0].buildings.keep = 2
	var s := _screen(c)
	var now := [1000] # QA-05: the dialog's own clock is a fake, so no wall-clock wait and no stall can flip the guard
	s._confirm.clock = func() -> int: return now[0]
	s.build_button("market").pressed.emit()
	await _settle() # the dialog lays out on the next frame, well inside the 0.25 s guard
	var pos := s._confirm.yes.get_global_rect().get_center()
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = pos
		e.global_position = pos
		_send(e)
	T.eq(c.state.factions[0].gold, 400, "a click right after the dialog opened builds nothing")
	T.ok(s._confirm.is_open, "and the dialog stays")
	now[0] += ConfirmDialog.GUARD_MS + 50
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = pos
		e.global_position = pos
		_send(e)
	T.eq(c.state.factions[0].gold, 150, "after 0.25 s the same click builds")


func test_esc_closes_the_build_confirm_first() -> void:
	var c := Campaign.create(1)
	c.state.cities[0].buildings.keep = 2
	var s := _screen(c)
	var closed := [false]
	s.closed.connect(func() -> void: closed[0] = true)
	s.build_button("market").pressed.emit()
	T.ok(s._confirm.is_open, "the confirm is open")
	_key(KEY_ESCAPE)
	T.ok(not s._confirm.is_open, "Esc closes the confirm")
	T.ok(not closed[0], "and not the town")
	T.eq(c.state.factions[0].gold, 400, "nothing was built")


## Phase D Part 2 Task 7: the Raise an army plate opens a hire panel of 2-3 hero cards (type, starting numbers); picking
## one raises the army with that hero. The offer is the campaign's, stable within the turn.
func test_hire_panel_shows_the_offer() -> void:
	var c := Campaign.create(1)
	c.state.factions[0].gold = 1000
	var s := _screen(c)
	s.open_panel()
	await _settle()
	T.ok(not s.hire_panel_open(), "the hire panel is closed at first")
	_click(s.raise_plate())
	await _settle()
	T.ok(s.hire_panel_open(), "the Raise plate opens the hire panel")
	var offer := s.hire_offer()
	T.eq(offer, c.hire_offer(0), "the offer is the campaign's")
	T.ok(offer.size() >= 2 and offer.size() <= CampaignData.HERO_HIRE, "%d hero types" % offer.size())
	for type: String in offer:
		var card := s.hire_card(type)
		T.ok(card != null, "a card for " + type)
		T.ok(card.text.contains(String(GameData.UNITS[type].name)), "it names the type: " + card.text)
		T.ok(card.text.contains(HeroPanel.start_text(type)), "and its starting numbers: " + card.text)
	_click(s.hire_card(offer[0]))
	await _settle()
	T.ok(not s.hire_panel_open(), "a pick closes the panel")
	var id: int = c.state.armies[-1].id
	T.eq(String(c.state.armies[c.army_index(id)].champion.type), offer[0], "the chosen hero leads the new army")
	T.eq(c.state.factions[0].gold, 1000 - CampaignData.CAPTAIN_COST, "for the captain's price")
	s.open_hire()
	T.eq(s.hire_offer(), offer, "the offer is stable within the turn")
	s.close_hire()
	T.ok(not s.hire_panel_open(), "Cancel closes it")
