extends RefCounted
## Owner 2026-11-15: no key or pad label next to a button or in a hint line; controls live in the help pages only.
## Walks the visible Label / Button / RichTextLabel of every screen and fails on a binding shown as "[K]", "(K)", "K:",
## a "key · pad" pair or a button that is only a key. The forbidden keys come from Controls through UiTheme.hint.

const DIR := "user://test_no_key_hints"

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


## Sends an army to a map node's cell with a whole turn's points and more (the tests are about what happens on arrival).
func _send(c: Campaign, id: int, node: int) -> Dictionary:
	c.state.armies[c.army_index(id)].points = CampaignData.ARMY_POINTS * 30.0
	return c.move_to_node(id, node)


## Every key / pad name some Controls action shows.
func _names() -> Array[String]:
	var out: Array[String] = []
	for a in InputMap.get_actions():
		if a.contains("/"):
			continue
		for part in UiTheme.hint(a).split(" · "):
			if part != "" and not out.has(part):
				out.append(part)
	return out


func _bad(text: String) -> String:
	if text.contains(" · "):
		return "key · pad pair"
	for n in _names():
		var q := RegEx.create_from_string(
			"\\[%s\\]|\\(%s\\)|(^|\\s)%s:" % [_esc(n), _esc(n), _esc(n)],
		)
		# a bare digit is a count (the number keys 1..9 select control groups): only bracketed digits are a hint
		if q.search(text) != null or (text.strip_edges() == n and not n.is_valid_int()):
			return "'%s'" % n
	return ""


func _esc(s: String) -> String:
	return RegEx.create_from_string("[\\\\.^$*+?()\\[\\]{}|]").sub(s, "\\$0", true)


func _check(root: Node, what: String) -> void:
	var seen := 0
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if not (n is Label or n is Button or n is RichTextLabel) or not (n as Control).is_visible_in_tree():
			continue
		seen += 1
		var t: String = n.get("text")
		T.eq(_bad(t), "", "%s: '%s' shows no key" % [what, t])
	T.ok(seen > 0, what + " has text")


## The map's side panel with a siege running: Assault, Sally out, the icon rows and the siege chips.
func test_no_key_hints_on_the_siege_panel() -> void:
	var c := Campaign.create(1)
	c.state.armies[0].cell = c.node_cell(9)
	_send(c, 0, 3)
	var map := MapScreen.new()
	vp.add_child(map)
	map.open(c)
	map.focus_node(3)
	await tree.process_frame
	T.ok(map.assault_button().is_visible_in_tree(), "Assault shows")
	_check(map, "map with a siege (besieger)")
	var d := Campaign.create(1)
	var did := d.add_army(1, 4, { swarm = 300 })
	_send(d, did, 0)
	var own := MapScreen.new()
	vp.add_child(own)
	own.open(d)
	own.focus_node(0)
	await tree.process_frame
	T.ok(own.sally_button().is_visible_in_tree(), "Sally out shows")
	_check(own, "map with a siege (besieged)")


func test_checker_catches_hints() -> void:
	T.ok(_bad("Hold [F1]") != "" and _bad("Esc · B") != "" and _bad("Space: war cry") != "", "finds them")
	T.eq(_bad("Start the battle"), "", "plain words pass")


func test_no_key_hints_on_screens() -> void:
	var m: MainMenu = load("res://game/main_menu.tscn").instantiate()
	m.save_dir = DIR
	m.settings_path = DIR.path_join("settings.cfg")
	vp.add_child(m)
	_check(m, "main menu")
	m.free()
	var q: Node = load("res://game/quick_battle.tscn").instantiate()
	vp.add_child(q)
	_check(q, "quick battle menu")
	q.free()
	var c := Campaign.create(1)
	var map := MapScreen.new()
	vp.add_child(map)
	map.open(c)
	_check(map, "map")
	map.free()
	var city := CityScreen.new()
	vp.add_child(city)
	city.open(c, 0)
	_check(city, "town")
	city.open_panel()
	_check(city, "town panel")
	city.free()
	var b: Battle = load("res://game/battle.tscn").instantiate()
	vp.add_child(b)
	b.start(Presets.make("skirmish", 1))
	b._process(0.1)
	b.hud.refresh()
	_check(b.hud, "battle HUD")


## The campaign's flow panel: the pre-battle panel (Fight and Auto-resolve), the summary; and the end of the campaign.
func test_no_key_hints_on_the_campaign_flow_panel() -> void:
	var c := Campaign.create(1)
	c.state.armies[0].regiments = c.state.new_regiments({ swarm = 400 })
	c.state.armies[0].hero = ""
	c.add_army(1, 4, { swarm = 100 })
	_send(c, c.state.armies[0].id, 4)
	CampaignScene.current = c
	var s: CampaignScene = load("res://game/campaign_scene.tscn").instantiate()
	vp.add_child(s)
	T.ok(s.flow_x.visible, "the battle panel offers both buttons")
	_check(s._flow, "campaign battle panel")
	s._auto_resolve()
	_check(s._flow, "campaign summary panel")
	var over := Campaign.create(1)
	over.state.cities[0].owner = 1
	CampaignScene.current = over
	var o: CampaignScene = load("res://game/campaign_scene.tscn").instantiate()
	vp.add_child(o)
	T.ok(o.ending != null, "the end shows its scene")
	_check(o.ending, "campaign game-over scene")


func test_campaign_help_has_the_keys_and_opens_from_the_map() -> void:
	var c := Campaign.create(1)
	var map := MapScreen.new()
	vp.add_child(map)
	map.open(c)
	T.ok(not map._help.visible, "closed at first")
	map._help.open()
	T.ok(map._help.visible, "opens")
	var t := CampaignHelp.text()
	for a in [&"ui_accept", &"map_city", &"map_end_turn", &"city_panel", &"campaign_help"]:
		T.ok(t.contains(UiTheme.key_name(a)), "the help names the key of %s" % a)
	T.ok(not t.contains(" · "), "no key · pad pairs: " + t)
	for pad in ["Start", "LT", "RT", "LB", "RB", "D-pad", "stick"]:
		T.ok(not t.contains(pad), "no pad name %s" % pad)


func test_hint_never_repeats_a_name() -> void:
	for a in InputMap.get_actions():
		var parts := UiTheme.hint(a).split(" · ")
		T.ok(parts.size() < 2 or parts[0] != parts[1], "%s: %s" % [a, UiTheme.hint(a)])
	T.eq(UiTheme.hint(&"map_end_turn"), "X", "key X and pad X are one name")


func test_status_line_shows_faction_names() -> void:
	var b: Battle = load("res://game/battle.tscn").instantiate()
	vp.add_child(b)
	b.start(Presets.make("skirmish", 1))
	var s: String = b.hud.status_text()
	for side in b.sim.sides:
		T.ok(s.contains(GameData.FACTIONS[side.faction].name), "status names %s" % side.faction)
		T.ok(not s.contains(side.faction.capitalize() + " "), "not the key %s" % side.faction)
