extends RefCounted
## Phase 4 Task 2, Ruling 3 (owner: hire captains): a faction raises an army in a city with barracks for CAPTAIN_COST
## gold, up to 1 + its cities armies; the army has a hero (a `champion` record, the faction's first hero type by
## default, named from CAPTAIN_NAMES) and no troops, and stays at the end of its faction's turn while it has a hero.
## Phase D Part 2 Task 2: every army keeps its hero, so a hero-only army is never disbanded.
## The computer raises its sorties by the same action and price.
## Harrowgate (city 0, node 0) is the Humans' (faction 0), Vellmoor (city 2) and Duskhallow (city 3) the Dead's.

const DIR := "user://test_raise_saves"

var tree: SceneTree
var vp: SubViewport
var _dead := { } # the Dead's own building blocks in the data, put back in teardown (phase 8 Part 2 Task 1)


func needs_tree() -> bool:
	return true


func setup() -> void:
	Controls.ensure()
	vp = SubViewport.new()
	vp.size = Vector2i(1280, 800)
	tree.root.add_child(vp)
	DirAccess.make_dir_recursive_absolute(DIR)
	# The Dead's binding cap is far under this file's old fixtures (garrisons of hundreds of men): the cases here are
	# about captains and sorties, so it is lifted (tests/test_bones.gd tests the cap itself).
	_dead = T.wide_binding()


func teardown() -> void:
	vp.free()
	T.restore_binding("dead", _dead)


func _rich(c: Campaign) -> Campaign:
	for f in c.state.factions:
		f.gold = 5000
	return c


## Gives `faction` knowledge of the whole map (phase D Task 5): seen every cell, every town as it stands, every foe army
## where it stands, so a sortie case has a town to go at. The AI still reads its choices through the fog.
func _reveal(c: Campaign, faction: int) -> void:
	var n := c.grid.size.x * c.grid.size.y
	var seen := PackedByteArray()
	seen.resize(n)
	seen.fill(1)
	c.state.seen[faction] = seen
	var known := { }
	var last := { }
	for i in c.state.cities.size():
		known[i] = c.city_seen(c.state.cities[i])
	for a: Dictionary in c.state.armies:
		if a.faction != faction:
			last[a.id] = { cell = a.cell, turn = c.state.turn }
	c.state.known_cities[faction] = known
	c.state.last_seen[faction] = last


## Sends an army to a map node's cell with a whole turn's points and more (the tests are about what happens on arrival).
func _send(c: Campaign, id: int, node: int) -> Dictionary:
	c.state.armies[c.army_index(id)].points = CampaignData.ARMY_POINTS * 30.0
	return c.move_to_node(id, node)


## The men per key of a regiment list (phase E: campaign armies and garrisons hold regiments).
func _counts(regs: Array) -> Dictionary:
	return Regiments.counts(regs)


## The id of the first regiment of `key` in `regs`, -1 when there is none.
func _rid(regs: Array, key: String) -> int:
	for g: Dictionary in regs:
		if g.key == key:
			return g.id
	return -1


func test_price_barracks_and_the_new_army() -> void:
	T.eq(CampaignData.CAPTAIN_COST, 200, "the price of a captain")
	var c := Campaign.create(1)
	c.state.factions[0].gold = 1000
	T.eq(c.can_raise_army(0), "", "Harrowgate has barracks")
	var id := c.raise_army(0)
	T.ok(id >= 0, "raised")
	T.eq(c.state.factions[0].gold, 800, "paid 200")
	var a: Dictionary = c.state.armies[c.army_index(id)]
	T.eq(a.faction, 0, "the city owner's army")
	T.eq(a.cell, c.state.cities[0].cell, "on the city's cell")
	T.ok(a.regiments.is_empty(), "no troops")
	T.eq(a.champion.type, GameData.FACTIONS.humans.heroes[0], "the faction's first hero type")
	T.eq(a.hero, a.champion.type, "its hero is the champion's type")
	T.eq(a.points, CampaignData.ARMY_POINTS, "may march this turn")
	c.state.cities[0].buildings.barracks = 0
	T.eq(c.can_raise_army(0), "Needs barracks level 1", "no barracks, no captain")
	T.eq(c.raise_army(0), -1, "refused")
	T.eq(c.can_raise_army(1), "Not available here", "nobody's ruin")


## A faction with no entry in CAPTAIN_NAMES (a new one) still raises an army: no hero type either, so it has no champion
## and no name. The tables are constants, so a key that is in neither stands in for the new faction.
func test_a_faction_without_captain_names_raises_an_army() -> void:
	var c := Campaign.create(1)
	c.state.factions[0].gold = 1000
	c.state.factions[0].key = "wanderers"
	T.ok(not CampaignData.CAPTAIN_NAMES.has("wanderers"), "no captain names")
	var id := c.raise_army(0)
	T.ok(id >= 0, "raised")
	T.ok(c.state.armies[c.army_index(id)].champion.is_empty(), "no hero type to name")
	T.ok(c.state.armies[c.army_index(id)].regiments.is_empty(), "no troops")
	T.eq(c.state.factions[0].gold, 800, "paid 200")


func test_limit_is_one_plus_cities() -> void:
	var c := Campaign.create(1)
	T.eq(c.army_limit(0), 2, "one city")
	T.eq(c.army_limit(1), 3, "two cities")
	c.state.cities[1].owner = 0
	T.eq(c.army_limit(0), 3, "the ruin taken")


func test_raise_army_limits() -> void:
	var c := _rich(Campaign.create(1))
	T.ok(c.raise_army(0) >= 0, "second army (the Captain's is the first)")
	var gold: int = c.state.factions[0].gold
	var count := c.state.armies.size()
	T.eq(c.can_raise_army(0), "At most 2 armies (1 + cities held)", "at the limit")
	T.eq(c.raise_army(0), -1, "refused at the limit")
	T.eq(c.state.factions[0].gold, gold, "nothing paid")
	T.eq(c.state.armies.size(), count, "no army added")
	# no gold: the Dead, the same rule
	c.state.factions[1].gold = CampaignData.CAPTAIN_COST - 1
	T.eq(c.can_raise_army(2), "Not enough gold", "199 gold")
	T.eq(c.raise_army(2), -1, "refused")
	T.eq(c.state.factions[1].gold, CampaignData.CAPTAIN_COST - 1, "gold kept")
	c.state.factions[1].gold = CampaignData.CAPTAIN_COST
	T.ok(c.raise_army(2) >= 0, "exactly the price")
	T.eq(c.state.factions[1].gold, 0, "all spent")


func test_hero_names() -> void:
	for key: String in GameData.campaign_factions():
		T.ok(CampaignData.CAPTAIN_NAMES.get(key, []).size() >= 3, "names for every faction: " + key)
	var c := _rich(Campaign.create(1))
	var a := c.raise_army(2)
	var b := c.raise_army(3)
	var names: Array = CampaignData.CAPTAIN_NAMES.dead
	var la: String = c.state.armies[c.army_index(a)].champion.name
	var lb: String = c.state.armies[c.army_index(b)].champion.name
	T.ok(la in names and lb in names, "Dead names: %s, %s" % [la, lb])
	T.ok(la != lb, "two living heroes are not called the same")
	T.eq(c.army_name(a), la, "an army is called by its hero's name")
	T.ok(c.state.armies[0].champion.name in CampaignData.CAPTAIN_NAMES.humans, "the start army's hero has a captain's name")
	T.eq(c.state.armies[0].champion.type, "hero", "the start army keeps the Captain")


## Phase D Part 2 Task 2: every army has a hero, so a raised army (a lone hero) may march at once.
func test_hero_only_army_may_march() -> void:
	var c := _rich(Campaign.create(1))
	c.state.cities[1].owner = -1 # the ruin, empty: taken on arrival by any army that reaches it
	var id := c.raise_army(0)
	T.eq(c.can_march(id), "", "a lone hero may march")
	_send(c, id, 5)
	T.eq(c.state.armies[c.army_index(id)].cell, c.node_cell(5), "it marches to the road stop")
	c.transfer(id, _rid(c.state.cities[0].garrison_regiments, "recruit"), true) # a whole recruit regiment moves in
	T.eq(c.can_march(id), "", "with troops it may too")


func test_computer_reserves_the_price_only_when_a_city_can_raise() -> void:
	var c := Campaign.create(1)
	for ci in [2, 3]:
		c.state.cities[ci].buildings.barracks = 0 # no city of the Dead can raise
	var batch: int = CampaignAI._cheapest_batch(1, c) # the build reserve: 10 men of the cheapest troop
	c.state.factions[1].gold = CampaignData.BUILDINGS.barracks.levels[0].cost + batch
	c.state.turn = CampaignData.AI.first_attack_turn
	CampaignAI.take_turn(c, 1)
	T.eq(c.state.cities[2].building.get("key", ""), "barracks", "the gold goes to a barracks, none kept back")


## Phase D Part 2 Task 2: every army keeps its hero, so a hero-only army is never disbanded.
func test_hero_only_army_is_not_disbanded() -> void:
	var c := _rich(Campaign.create(1))
	var hero_only := c.raise_army(0)
	var dead_hero_only := c.raise_army(2)
	var kept := c.raise_army(3)
	c.transfer(kept, _rid(c.state.cities[3].garrison_regiments, "swarm"), true) # a whole swarm regiment moves in
	var gold: int = c.state.factions[0].gold
	T.eq(c.state.current, 0, "the Humans' turn")
	c.end_turn()
	T.ok(c.army_index(hero_only) >= 0, "a hero-only army stays")
	T.ok(c.army_index(dead_hero_only) >= 0, "another faction's too")
	T.eq(c.state.factions[0].gold, gold, "the gold stays spent")
	c.end_turn()
	T.ok(c.army_index(dead_hero_only) >= 0, "it stays at the Dead's turn end")
	T.ok(c.army_index(kept) >= 0, "an army with troops stays")


func test_hero_only_army_stays_in_siege() -> void:
	var c := _rich(Campaign.create(1))
	c.state.armies.clear() # Harrowgate holds with its garrison alone
	var dead := c.add_army(1, 4, { swarm = 300 })
	c.state.current = 1
	T.eq(_send(c, dead, 0).get("kind", ""), "siege_started", "a siege, no battle")
	T.eq(c.siege_of(0).armies, [dead], "Harrowgate besieged")
	c.end_turn()
	c.state.current = 0
	var raised := c.raise_army(0)
	T.ok(raised >= 0, "a besieged city with barracks may raise")
	c.end_turn()
	T.ok(c.army_index(raised) >= 0, "the lone hero stays")
	T.eq(c.siege_of(0).armies, [dead], "the siege goes on, nobody joined it")
	T.eq(c.state.cities[0].owner, 0, "the city is still held")
	T.ok(c.state.pending_battle.is_empty(), "no battle")
	c._new_round()
	T.eq(c.state.cities[0].owner, 0, "held by its garrison at the round change")
	T.eq(c.siege_of(0).armies, [dead], "not lifted")


## Phase D Task 2: SaveGame refuses every file from before the living map (version < SAVE_VERSION), so the old-shape
## defaults are checked through CampaignState.from_dict; a written older file is still refused.
func test_old_save_shape_gets_a_champion() -> void:
	T.eq(CampaignData.SAVE_VERSION, 12, "raised for the leader field, the building places, regiments, the living map, the champion, the difficulty, the hero record fields, then the weather")
	T.eq(CampaignData.SAVE_OLDEST, 3, "phase C saves are the oldest shape from_dict still fills")
	var c := Campaign.create(1)
	c.state.cities[0].buildings.market = 2
	var d := c.state.to_dict()
	for a: Dictionary in d.armies:
		a.erase("champion")
	var back := CampaignState.from_dict(d)
	T.ok(not back.armies[0].champion.is_empty(), "armies get a champion")
	T.eq(back.armies[0].hero, back.armies[0].champion.type, "and its hero key")
	T.eq(back.cities[0].buildings, c.state.cities[0].buildings, "buildings kept")
	var path := DIR.path_join("slot1.save")
	T.eq(SaveGame.write_file(path, 3, { version = 3, saved_at = 1.0, turn = 1, state = d }), OK, "a version 3 file")
	T.eq(SaveGame.load_slot("slot1", DIR).error, "old_version", "older files are refused")
	T.eq(SaveGame.write_file(path, 2, { version = 2 }), OK, "a version 2 file")
	T.eq(SaveGame.load_slot("slot1", DIR).error, "old_version", "and older still")


func test_computer_pays_for_its_sortie() -> void:
	var c := Campaign.create(1)
	c.state.turn = CampaignData.AI.first_attack_turn
	c.state.factions[1].gold = 0
	CampaignAI.take_turn(c, 1)
	T.eq(c.state.armies.filter(func(a): return a.faction == 1).size(), 0, "no gold, no army")
	T.eq(_counts(c.state.cities[2].garrison_regiments).swarm, 600, "garrison kept")
	c = Campaign.create(1)
	for i in [2, 3]: # everything built: nothing to save for, so the rest is hired
		c.state.cities[i].buildings = { keep = 2, barracks = 2, range = 1, stable = 2, market = 2, smithy = 2, wall = 2 }
	c.state.cities[2].buildings.merge({ sanctum = 2, workshop = 1 }) # the muster city's hiring buildings (phase 7), a city of seven places
	c.state.factions[1].bones = 100000 # the Dead's own coin beside gold (phase 8 Part 2 Task 1): the rest of the gold hires
	c.state.turn = CampaignData.AI.first_attack_turn
	_reveal(c, 1) # the sortie needs a town to go at (see _reveal)
	var batch: int = GameData.UNITS.swarm.cost * Regiments.size_of("swarm") # the Dead's cheapest whole regiment
	c.state.factions[1].gold = CampaignData.CAPTAIN_COST + 3 * batch
	CampaignAI.take_turn(c, 1)
	var dead := c.state.armies.filter(func(a): return a.faction == 1)
	T.eq(dead.size(), 1, "the price kept back from hiring, then a sortie raised")
	T.ok(dead[0].champion.name in CampaignData.CAPTAIN_NAMES.dead, "led by a hero with a captain's name")
	T.ok(c.state.factions[1].gold < batch, "the rest hired")


func test_computer_at_its_limit_raises_nothing() -> void:
	var c := _rich(Campaign.create(1))
	for i in c.army_limit(1):
		c.add_army(1, 2, { swarm = 10 }) # idle at home: no sortie is out, but the limit is reached
	c.state.turn = CampaignData.AI.first_attack_turn
	_reveal(c, 1)
	var before := c.state.armies.size()
	CampaignAI._sortie(c, 1)
	T.eq(c.state.armies.size(), before, "no army over the limit")


# ---- the town panel ----


func _settle() -> void:
	for i in 2:
		await tree.process_frame


func _click(ctl: Control) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = ctl.get_global_rect().get_center()
		e.pressed = down
		vp.push_input(e, true)


func test_town_panel_raises_an_army() -> void:
	var c := Campaign.create(1)
	c.state.factions[0].gold = 1000
	var s := CityScreen.new()
	vp.add_child(s)
	s.open(c, 0)
	s.open_panel()
	await _settle()
	var plate := s.raise_plate()
	T.ok(plate != null and not plate.disabled, "a Raise plate")
	T.ok(plate.text.contains("200"), "its price on it: " + plate.text)
	T.ok(plate.tooltip_text.contains("200"), "and in its tooltip")
	T.ok(not s.army_picker().visible, "one army here: no picker")
	_click(plate)
	await _settle()
	T.ok(s.hire_panel_open(), "the hire panel offers a hero")
	var offer := s.hire_offer()
	T.ok(offer.size() >= 2, "%d hero types" % offer.size())
	_click(s.hire_card(offer[0]))
	await _settle()
	T.eq(c.state.factions[0].gold, 800, "paid")
	var id: int = c.state.armies[-1].id
	T.eq(s.shown_army(), id, "the strip shows the new army")
	T.ok(s.army_picker().visible, "two armies here: the picker")
	T.eq(s.army_picker().item_count, 2, "both listed")
	T.ok(s.army_picker().get_item_text(1).contains(c.state.armies[-1].champion.name), "by its hero's name")
	T.ok(s.army_card("spearman") == null, "the new army is empty")
	_click(s.garrison_card("recruit"))
	T.eq(_counts(c.state.armies[-1].regiments).get("recruit", 0), Regiments.size_of("recruit"), "a whole regiment moves into the shown army")
	s.army_picker().select(0)
	s.army_picker().item_selected.emit(0)
	await _settle()
	T.eq(s.shown_army(), 0, "the picker shows the Captain's army")
	T.ok(s.army_card("spearman") != null, "with its troops")
	T.ok(plate.disabled, "at the limit")
	T.ok(plate.tooltip_text.contains("At most"), "the reason in the tooltip: " + plate.tooltip_text)
