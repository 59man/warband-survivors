extends RefCounted
## The help panel in pages: six pages that each fit 1280x800, Tab / Shift+Tab / LB / RB turn them.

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


func _paused() -> Battle:
	var b: Battle = load("res://game/battle.tscn").instantiate()
	vp.add_child(b)
	b.start(Presets.make("skirmish", 1))
	b.set_paused(true)
	return b


func _key(key: Key, shift := false) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = key
		e.keycode = key
		e.shift_pressed = shift
		e.pressed = down
		vp.push_input(e, true)


func _pad(button: JoyButton) -> void:
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = button
		e.pressed = down
		vp.push_input(e, true)


func test_six_pages_and_help_text_is_their_join() -> void:
	var pages := BattleHud.help_pages()
	T.eq(pages.size(), 6, "six pages")
	T.eq(BattleHud.help_text(), "\n".join(pages), "help_text joins the pages")


func test_every_page_fits_the_screen() -> void:
	var b := _paused()
	var panel: Control = b.hud._help.get_child(0)
	for i in 6:
		b.hud.show_help_page(i)
		var s := panel.get_combined_minimum_size()
		T.ok(s.x <= 1280.0 and s.y <= 800.0, "page %d fits 1280x800, needs %s" % [i + 1, s])
		var title: Label = b.hud._help.get_meta("title")
		T.ok(title.text.contains("Page %d / 6" % (i + 1)), "page %d title line: %s"
			% [i + 1, title.text])
		T.ok(title.get_theme_font_size(&"font_size") >= 18, "title font")
		T.ok(b.hud._help.get_meta("body").get_theme_font_size(&"font_size") >= 18, "body font")


func test_keys_and_buttons_turn_pages_and_wrap() -> void:
	var b := _paused()
	var mode0 := b.mode
	T.eq(b.hud.help_page(), 0, "opens on page 1")
	_key(KEY_TAB)
	T.eq(b.hud.help_page(), 1, "Tab: next")
	_pad(JOY_BUTTON_RIGHT_SHOULDER)
	T.eq(b.hud.help_page(), 2, "RB: next")
	_key(KEY_TAB)
	T.eq(b.hud.help_page(), 3, "Tab: the fourth page")
	_key(KEY_TAB)
	T.eq(b.hud.help_page(), 4, "Tab: the fifth page")
	_key(KEY_TAB)
	T.eq(b.hud.help_page(), 5, "Tab: the sixth page")
	_key(KEY_TAB)
	T.eq(b.hud.help_page(), 0, "next on the last page wraps")
	_key(KEY_TAB, true)
	T.eq(b.hud.help_page(), 5, "Shift+Tab: previous wraps to the last")
	_pad(JOY_BUTTON_LEFT_SHOULDER)
	T.eq(b.hud.help_page(), 4, "LB: previous")
	T.eq(b.mode, mode0, "the mode did not change while paused")


func test_terrain_descs_are_on_the_terrain_page() -> void:
	var page: String = BattleHud.help_pages()[2]
	for k: String in GameData.TERRAIN:
		T.ok(page.contains(GameData.TERRAIN[k].desc), "terrain page has %s" % k)
	var siege: String = BattleHud.help_pages()[5]
	T.ok(siege.begins_with("SIEGE"), "page 6 is the siege rules")
	T.ok(siege.contains(GameData.WALL_TOP.desc), "siege page has the wall-top rule")
	T.ok(siege.contains("Hunters and Archers shoot over walls for 60 %"), "siege page has the arcing-fire rule")
	T.ok(siege.contains("STAIR DOORS") and siege.contains("climb for %d s" % roundi(GameData.STAIR_TIME)), "stairs")


func test_field_rules_page_states_the_facing_rule() -> void:
	var page: String = BattleHud.help_pages()[3]
	T.ok(page.begins_with("FIELD RULES"), "page 4 is the field rules")
	T.ok(page.contains("FACING"), "facing paragraph")
	T.ok(page.contains("x%.2f" % GameData.FLANK_DMG), "flank number from GameData")
	T.ok(page.contains("x%.1f" % GameData.REAR_DMG), "rear number from GameData")
	T.ok(BattleHud.help_text().contains("stands still and is hit from the front"), "the braced line says front")


func test_field_rules_page_states_the_morale_rules() -> void:
	var page: String = BattleHud.help_pages()[3]
	T.ok(page.contains("MORALE"), "morale paragraph")
	T.ok(page.contains("within %d m" % roundi(GameData.MORALE.ally_death_r)), "ally death radius from GameData")
	T.ok(page.contains("x%.1f speed" % GameData.MORALE.rout_speed), "rout speed from GameData")
	T.ok(page.contains("rallies"), "rally")
	T.ok(page.contains("has fled"), "fled")
	T.ok(page.contains("BANNERS") and page.contains("amber when the band wavers") and page.contains("gold when you have it selected"), "the banners")
	T.ok(page.contains("card has an amber frame"), "the group cards")
	var wall: String = BattleHud.help_pages()[4]
	T.ok(wall.contains("Arrows always count as front hits"), "a wall always halves arrows")
	T.ok(not wall.contains("only from the front"), "no arrow protection 'only from the front'")
	T.ok(page.contains("armies are beaten, not"), "the end of a battle")


func test_pause_opens_on_the_first_page() -> void:
	var b := _paused()
	b.hud.show_help_page(2)
	b.set_paused(false)
	b.set_paused(true)
	T.eq(b.hud.help_page(), 0, "reopens on page 1")


func test_siege_line_shows_the_time_left() -> void:
	T.eq(BattleHud.clock_text(900.0), "15:00", "full time")
	T.eq(BattleHud.clock_text(61.2), "1:02", "rounded up")
	T.eq(BattleHud.clock_text(-3.0), "0:00", "never negative")
	var b: Battle = load("res://game/battle.tscn").instantiate()
	vp.add_child(b)
	b.start(Presets.make("siege", 1))
	T.ok(b.hud.siege_text().contains("Time left 15:00"), "the line: " + b.hud.siege_text())
	b.sim.time = 100.0
	T.ok(b.hud.siege_text().contains("Time left 13:20"), "later: " + b.hud.siege_text())


func test_help_names_the_time_limit() -> void:
	T.ok(BattleHud.help_text().contains("not decided after 15 minutes"), "one help line")
