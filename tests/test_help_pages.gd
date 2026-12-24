extends RefCounted
## The help panel in pages (the control tables, then the rules) that each fit 1280x800, Tab / Shift+Tab / LB / RB turn them.

const PAGES := 15 # Camera, Select, Orders, Formations, Captain, counters, classes and mages, spells, traits, terrain, regiments, field rules x2, siege x2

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


## The rules page that starts with `head`.
func _page(head: String) -> String:
	for p in BattleHud.help_pages():
		if p.begins_with(head) and not (head == "FIELD RULES" and p.begins_with("FIELD RULES (continued)")):
			return p
	T.ok(false, "a page starts with " + head)
	return ""


func test_the_pages_and_help_text_is_their_join() -> void:
	var pages := BattleHud.help_pages()
	T.eq(pages.size(), PAGES, "the pages")
	T.eq(BattleHud.help_text(), "\n".join(pages), "help_text joins the pages")


func test_every_page_fits_the_screen() -> void:
	var b := _paused()
	var panel: Control = b.hud._help.get_child(0)
	for i in PAGES:
		b.hud.show_help_page(i)
		var s := panel.get_combined_minimum_size()
		T.ok(s.x <= 1280.0 and s.y <= 800.0, "page %d fits 1280x800, needs %s" % [i + 1, s])
		var title: Label = b.hud._help.get_meta("title")
		T.ok(title.text != "", "page %d has a title" % [i + 1])
		T.ok(title.get_theme_font_size(&"font_size") >= 18, "title font")
		T.ok(b.hud._help.get_meta("about").get_theme_font_size(&"font_size") >= 18, "text font")
		T.ok(b.hud._help.get_meta("table").get_child(0).get_child_count() >= 3, "page %d is made of tiles" % [i + 1])


func test_keys_and_buttons_turn_pages_and_wrap() -> void:
	var b := _paused()
	var mode0 := b.mode
	T.eq(b.hud.help_page(), 0, "opens on page 1")
	_key(KEY_TAB)
	T.eq(b.hud.help_page(), 1, "Tab: next")
	_pad(JOY_BUTTON_RIGHT_SHOULDER)
	T.eq(b.hud.help_page(), 2, "RB: next")
	for i in PAGES - 3:
		_key(KEY_TAB)
	T.eq(b.hud.help_page(), PAGES - 1, "Tab: the last page")
	_key(KEY_TAB)
	T.eq(b.hud.help_page(), 0, "next on the last page wraps")
	_key(KEY_TAB, true)
	T.eq(b.hud.help_page(), PAGES - 1, "Shift+Tab: previous wraps to the last")
	_pad(JOY_BUTTON_LEFT_SHOULDER)
	T.eq(b.hud.help_page(), PAGES - 2, "LB: previous")
	T.eq(b.mode, mode0, "the mode did not change while paused")


func test_terrain_descs_are_on_the_terrain_page() -> void:
	var page := _page("TERRAIN")
	for k: String in GameData.TERRAIN:
		T.ok(page.contains(GameData.TERRAIN[k].desc), "terrain page has %s" % k)
	var siege := _page("SIEGE")
	T.ok(siege.begins_with("SIEGE"), "page 6 is the siege rules")
	T.ok(siege.contains(GameData.WALL_TOP.desc), "siege page has the wall-top rule")
	var flat := siege.replace("\n", " ")
	T.ok(flat.contains("shoot over walls for 60 %"), "siege page has the arcing-fire rule")
	for k: String in GameData.UNITS: # the list grows with the rosters (phase 8 added the Wight Archer)
		if GameData.UNITS[k].get("arc", false):
			T.ok(flat.contains(String(GameData.UNITS[k].name).trim_suffix("man")), "the arcing list names %s" % k)
	var ways := _page("SIEGE: STAIRS")
	T.ok(ways.contains("Stair doors") and ways.contains("climb for %d s" % roundi(GameData.STAIR_TIME)), "stairs")
	T.ok(ways.contains("Ladders:") and ways.contains("open it for good"), "ladders and openers")


func test_field_rules_page_states_the_facing_rule() -> void:
	var page := _page("FIELD RULES")
	T.ok(page.begins_with("FIELD RULES"), "a page is the field rules")
	T.ok(page.contains("FACING"), "facing paragraph")
	T.ok(page.contains("x%.2f" % GameData.FLANK_DMG), "flank number from GameData")
	T.ok(page.contains("x%.1f" % GameData.REAR_DMG), "rear number from GameData")
	T.ok(BattleHud.help_text().contains("spears hit from the front"), "the braced line says front")


func test_field_rules_page_states_the_morale_rules() -> void:
	var page := _page("FIELD RULES")
	T.ok(page.contains("MORALE"), "morale paragraph")
	T.ok(page.contains("each regiment has one morale"), "morale per regiment (phase E Task 5)")
	T.ok(page.contains("the whole regiment routs"), "it routs as one")
	T.ok(page.contains("x%.1f speed" % GameData.MORALE.rout_speed), "rout speed from GameData")
	T.ok(page.contains("rallies once a battle"), "rally once (Amendment 1)")
	T.ok(page.contains("after %d s with no foe within %d m" % [roundi(GameData.MORALE.rally_time), roundi(GameData.MORALE.rally_safe)]), "rally numbers from GameData")
	T.ok(page.contains("shattered") and page.contains("never comes back"), "shattered")
	T.ok(page.contains("have fled"), "fled")
	T.ok(page.contains("within %d m of one that breaks" % roundi(GameData.MORALE.ally_rout_r)), "rout spread radius from GameData")
	T.ok(page.contains("BANNERS") and page.contains("exclamation mark: the band\nwavers") and page.contains("A gold frame: you have it selected"), "the banners")
	T.ok(page.contains("card has an amber frame"), "the group cards")
	var wall := _page("FIELD RULES (continued)")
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


## Phase 7 Task 10: the page "Classes and mages" is built from CLASSES and SPELLS, the campaign help names the new buildings.
func test_the_classes_and_mages_page_is_built_from_data() -> void:
	var page := ""
	for p in BattleHud.help_pages():
		if p.begins_with("CLASSES AND MAGES"):
			page = p
	T.ok(page != "", "the page exists")
	for c: String in GameData.CLASSES:
		T.ok(page.contains(GameData.CLASSES[c].name), "names the class %s" % c)
	var spells := _page("SPELLS") # Task 13d: the spells moved to a page of their own
	for k: String in GameData.UNITS:
		if GameData.UNITS[k].has("spell"):
			T.ok(spells.replace("\n", " ").contains(GameData.SPELLS[GameData.UNITS[k].spell].desc), "the words of %s's spell" % k)
		if GameData.UNITS[k].get("summoned", false):
			T.ok(page.contains(GameData.UNITS[k].name), "the classes page names the called %s" % k)


func test_the_campaign_help_names_the_roster_buildings_and_units() -> void:
	var t := CampaignHelp.text()
	for b in ["sanctum", "workshop"]:
		T.ok(t.contains(String(CampaignData.BUILDINGS[b].name).to_lower()) or t.contains(CampaignData.BUILDINGS[b].name), "names the %s" % b)
	for w in ["Promote", "Ram", "Gravedigger"]:
		T.ok(t.contains(w), "mentions " + w)


## Review fix L2: the town-defence sentence of the help names every class of GameData.WALL_GROUPS.
func test_the_wall_sentence_names_every_wall_group() -> void:
	var t := BattleHud.help_text().replace("\n", " ")
	t = t.substr(t.find("Defending a town:"), 200)
	for g: String in GameData.WALL_GROUPS:
		T.ok(t.contains(GameData.GROUP_NAMES[g].to_lower()), "the help names the wall group %s" % g)
