extends RefCounted
## Task 12 (UI fixes 7 to 10): the help as tables that fit 1280x800 and list every battle action, the campaign help in
## pages, the menu backdrop, town name bands that never meet, and the deploy hint that goes after the first placement.

const SCREEN := Vector2(1280, 800)
const NOT_BATTLE := ["map_city", "map_range", "map_end_turn", "city_panel", "campaign_help", "reroll"] # campaign and menu actions

var tree: SceneTree
var vp: SubViewport
var _size := Settings.battle_size # the quick battle menu loads the owner's settings into this static: put it back


func needs_tree() -> bool:
	return true


func setup() -> void:
	Controls.ensure()
	vp = SubViewport.new()
	vp.size = Vector2i(1280, 800)
	tree.root.add_child(vp)


func teardown() -> void:
	Settings.battle_size = _size
	vp.free()


func _battle(preset := "skirmish") -> Battle:
	var b: Battle = load("res://game/battle.tscn").instantiate()
	vp.add_child(b)
	b.start(Presets.make(preset, 1))
	return b


func _labels(root: Node, out: Array[Label] = []) -> Array[Label]:
	for ch in root.get_children():
		if ch is Label and (ch as Label).is_visible_in_tree():
			out.append(ch)
		_labels(ch, out)
	return out


func test_every_help_page_fits_the_screen_at_18_px() -> void:
	var b := _battle()
	b.set_paused(true)
	var panel: Control = b.hud._help.get_child(0)
	var n := BattleHud.help_pages().size()
	T.ok(n >= 9, "five control pages and the rules pages: %d" % n)
	for i in n:
		b.hud.show_help_page(i)
		var s := panel.get_combined_minimum_size()
		T.ok(s.x <= SCREEN.x and s.y <= SCREEN.y, "page %d needs %s" % [i + 1, s])
		for l in _labels(panel):
			T.ok(
				l.get_theme_font_size(&"font_size") >= 18,
				"page %d: '%s' is 18 px or more" % [i + 1, l.text.left(20)],
			)


func test_the_control_pages_are_tables_and_list_every_battle_action() -> void:
	var tables := BattleHud.help_tables()
	T.eq(tables.size(), 5, "Camera, Select, Orders, Formations, Captain")
	var listed := { }
	for t in tables:
		T.ok(t.rows.size() >= 3, "%s has rows" % t.title)
		for r: Array in t.rows:
			T.eq(r.size(), 6, "a row is what, keys, actions, icon, short name, chips")
			for a in r[2]:
				listed[a] = true
	for a in InputMap.get_actions():
		if a.begins_with("ui_") or a.contains("/") or NOT_BATTLE.has(a):
			continue
		T.ok(listed.has(a), "the help lists %s" % a)
	var b := _battle()
	b.set_paused(true)
	b.hud.show_help_page(0)
	var grid := func() -> Node: return b.hud._help.get_meta("table").get_child(0)
	T.eq(grid.call().get_child_count(), tables[0].rows.size() + 1, "a tile per control, and one for the note")
	for i in range(tables.size(), BattleHud.help_pages().size()):
		b.hud.show_help_page(i)
		T.ok(grid.call().get_child_count() >= 3, "rules page %d is cut into tiles" % (i + 1))
		var about: Label = b.hud._help.get_meta("about")
		grid.call().get_child(0).mouse_entered.emit()
		T.ok(about.text.length() > 20 and about.text != BattleHud.ABOUT, "pointing at a tile tells its rule")


func test_the_rules_text_has_no_faction_or_unit_key() -> void:
	var t := BattleHud.help_text()
	T.ok(not t.contains("The Dead"), "no hard-coded Dead")
	T.ok(not t.contains("Humans and"), "no Humans and ... line")
	T.ok(t.contains("Every side follows these rules"), "the rules are the same for every side")
	for f: String in GameData.FACTIONS:
		var crumbles := GameData.UNITS.values().any(
			func(u: Dictionary) -> bool:
				return (
					u.get("faction", "") == f and u.get("breaks", "rout") == "crumble"
					and not u.get("summoned", false)
				),
		)
		T.eq(
			t.contains(GameData.FACTIONS[f].name + " do not run"),
			crumbles,
			"crumble sentence for %s" % f,
		)
	T.ok(
		t.contains("A shooter with a foe within 4 m"),
		"the close-in rule from the shooters' min_reach",
	)
	T.ok(not t.contains("its ranged troops"), "the stair door sentence is clear")


func test_the_campaign_help_has_pages_that_fit() -> void:
	var h := CampaignHelp.new()
	vp.add_child(h)
	h.open()
	var panel: Control = h.get_child(1).get_child(0)
	var n := CampaignHelp.pages().size()
	T.ok(n >= 2, "paged")
	for i in n:
		h.show_page(i)
		var s := panel.get_combined_minimum_size()
		T.ok(s.x <= SCREEN.x and s.y <= SCREEN.y, "campaign help page %d needs %s" % [i + 1, s])
	h.show_page(1, true)
	T.eq(h.page(), 0, "next wraps round")


## Playtest choice N (2026-12): page 1 is "Your first turns", each step with its picture, for every faction.
func test_the_first_help_page_shows_the_first_turns_with_pictures() -> void:
	for kind: String in GameData.FACTIONS:
		var h := CampaignHelp.new(kind)
		vp.add_child(h)
		h.open()
		T.ok(CampaignHelp.pages(kind)[0].begins_with("YOUR FIRST TURNS"), "page 1 of " + kind)
		var pics := h._first.find_children("*", "TextureRect", true, false)
		var converts: bool = CampaignData.economy(kind).get("converts", false)
		T.eq(pics.size(), 4 if converts else 3, "a picture a step beside the hourglass, " + kind)
		for p: TextureRect in pics:
			T.ok(p.texture != null, "a picture is there, " + kind)
		T.ok(h._first.visible and not h._body.visible, "the steps show on page 1")
		h.show_page(1)
		T.ok(h._body.visible and not h._first.visible, "the text on the others")
		h.free()


## Phase D Task 9: the map help names the movement points and every ground cost from CampaignData (never hard-coded), and
## the three fog states (never seen, seen before, in sight).
func test_the_campaign_help_names_the_ground_costs_and_the_three_fog_states() -> void:
	var t := CampaignHelp.text()
	T.ok(
		t.contains("%s movement points" % _cost(CampaignData.ARMY_POINTS)),
		"the help names the movement points per turn",
	)
	for key: String in ["road", "plain", "hills", "forest", "marsh", "ford"]:
		T.ok(
			t.contains("%s %s" % [key, _cost(CampaignData.MAP_TERRAIN[key].cost)]),
			"the help names the %s cost %s" % [key, _cost(CampaignData.MAP_TERRAIN[key].cost)],
		)
	for word in ["dark", "grey", "in sight"]:
		T.ok(t.contains(word), "the help names the fog state '%s'" % word)


static func _cost(v: float) -> String:
	return String.num(v, 1).trim_suffix(".0")


## Phase D Part 2 Task 7: the campaign help has a "Heroes and camps" page that states every new rule with numbers read
## from data (the hire offer, the level offers and table, the pack, the slots, the hero's upkeep, the camps per size).
func test_help_names_hero_rules() -> void:
	var t := CampaignHelp.text()
	T.ok(t.contains("HEROES AND CAMPS"), "a heroes and camps page")
	for slot: String in Heroes.SLOTS:
		T.ok(t.contains(slot), "the help names the %s slot" % slot)
	T.ok(
		t.contains("%d of your faction's hero types" % CampaignData.HERO_HIRE),
		"the hire offer: " + t,
	)
	T.ok(
		t.contains("%d skills to pick one of" % CampaignData.HERO_OFFER),
		"the skills a level offers",
	)
	T.ok(t.contains("up to %d more in his pack" % CampaignData.HERO_PACK), "the pack size")
	T.ok(t.contains("%d gold a turn" % roundi(CampaignData.HERO_UPKEEP)), "a lone hero's upkeep")
	T.ok(t.contains("up to level %d" % CampaignData.HERO_XP.size()), "the level cap")
	T.ok(t.contains("a small map %d" % CampaignData.CAMPS.small.count), "camps on a small map")
	T.ok(t.contains("survives a save"), "a waiting pick survives a save")
	T.ok(t.contains("never move"), "camps never move")
	T.ok(not t.contains(" · "), "no key · pad pairs")


func test_the_menu_backdrop_exists_loads_and_fills_the_menus() -> void:
	T.ok(ResourceLoader.exists(UiTheme.BACKDROP), "the backdrop picture exists")
	var tex := load(UiTheme.BACKDROP) as Texture2D
	T.ok(
		tex != null and tex.get_width() >= 1280 and tex.get_height() >= 800,
		"it loads at 1280x800 or more",
	)
	for path in ["res://game/quick_battle.tscn", "res://game/new_campaign.tscn"]:
		var m: Control = load(path).instantiate()
		vp.add_child(m)
		var t := m.get_children().filter(
			func(c: Node) -> bool:
				return c is TextureRect,
		)
		T.eq(t.size(), 1, "%s has one backdrop" % path)
		T.eq((t[0] as TextureRect).texture, tex, "it is the backdrop picture")
		m.free()


func test_quick_battle_describes_the_focused_preset() -> void:
	var q: Control = load("res://game/quick_battle.tscn").instantiate()
	vp.add_child(q)
	for i in Presets.names().size():
		q._describe(Presets.names()[i])
		T.ok(q._desc.text != "", "%s has a description" % Presets.names()[i])
	q.free()


func test_town_name_bands_never_meet_in_any_size() -> void:
	for size in ["village", "town", "city"]:
		var c := Campaign.create(1)
		c.state.cities[0].size = size
		var s := CityScreen.new()
		vp.add_child(s)
		s.open(c, 0)
		var rects := s.label_rects()
		var keys := rects.keys()
		for i in keys.size():
			T.ok(CityScreen.PLAN_RECT.encloses(rects[keys[i]]), "%s: %s inside the plan"
				% [size, keys[i]])
			for j in range(i + 1, keys.size()):
				T.ok(
					not (rects[keys[i]] as Rect2).intersects(rects[keys[j]]),
					"%s: the names of %s and %s meet" % [size, keys[i], keys[j]],
				)
		s.free()


func test_the_deploy_hint_shows_and_goes_after_the_first_placement() -> void:
	var b := _battle()
	T.ok(b.hud.deploy_visible() and b.hud.deploy_hint_visible(), "the hint shows in deployment")
	var l := _labels(b.hud._deploy).filter(
		func(x: Label) -> bool:
			return x.text.begins_with("Drag"),
	)
	T.eq(l.size(), 1, "one hint line")
	T.eq((l[0] as Label).text, "Drag to place a group; start when ready", "the line")
	await tree.process_frame
	var tall: float = b.hud._deploy.size.y
	b.select_group("all")
	var zone := b.sim.deploy_zone(b.human)
	var p := zone.get_center()
	b.line_order(p - Vector2(10, 0), p + Vector2(10, 0))
	T.ok(not b.hud.deploy_hint_visible(), "gone after the first placement")
	await tree.process_frame
	T.eq(b.hud._deploy.size.y, b.hud._deploy.get_combined_minimum_size().y, "the box closes over it")
	T.ok(b.hud._deploy.size.y < tall, "lower than with the hint: %s, was %s" % [b.hud._deploy.size.y, tall])
	T.ok(b.hud.deploy_visible(), "the Start button stays")


## Phase 10 Part 3 Task 4: the campaign help has a seasons and weather page built from the data.
func test_the_campaign_help_names_the_seasons_and_each_weather() -> void:
	var t := CampaignHelp.text()
	T.ok(t.contains("SEASONS AND WEATHER"), "the page exists")
	for k in CampaignData.SEASONS:
		T.ok(t.contains(k.capitalize()), "the help names " + k)
	for k in GameData.WEATHER:
		T.ok(t.contains(GameData.WEATHER[k].desc), "the help carries the desc of " + k)
