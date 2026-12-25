extends RefCounted
## Phase 7 Task 15 (Ruling 20): the quick battle army builder. Prices are Campaign.unit_value (hire plus promotions); a
## click buys one whole regiment (Regiments.size_of men); a buy past the gold or MAX_BATTLE_UNITS is refused; a siege prices
## the defender's wall and towers (BUILDINGS levels) and the attacker's ladders; Presets.built gives the counts bought exactly.


var tree: SceneTree


func needs_tree() -> bool:
	return true


func test_price_is_the_sum_of_unit_values() -> void:
	var mix := { spearman = 10, knight = 3, lamp_sister = 2, ram = 1 }
	var want := 0
	for k: String in mix:
		want += Campaign.unit_value(k) * mix[k]
	T.eq(ArmyBuilder.price(mix), want, "price of a mix")
	T.eq(ArmyBuilder.price({ }), 0, "nothing costs nothing")
	T.eq(ArmyBuilder.price({ spearman = 10 }), 500, "a promoted troop costs its hire plus the promotion (20 + 30)")


func test_every_faction_is_offered_with_its_hired_types_only() -> void:
	T.eq(ArmyBuilder.factions(), GameData.FACTIONS.keys(), "all four factions")
	for f in ArmyBuilder.factions():
		var list := ArmyBuilder.buyable(f)
		T.ok(not list.is_empty(), f + " has troops to buy")
		for tier: Array in GameData.FACTIONS[f].recruits:
			for k: String in tier:
				T.ok(k in list, "%s offers hired %s" % [f, k])
		for k in list:
			T.ok(not GameData.UNITS[k].get("summoned", false), k + " is not summoned")
			T.ok(Campaign.unit_value(k) > 0, k + " has a price")
		for k: String in GameData.UNITS: # every type that promotion reaches is offered too
			for n: String in GameData.UNITS[k].get("next", []):
				if k in list:
					T.ok(n in list, "%s offers %s, the promotion of %s" % [f, n, k])
	T.ok("martyr_ram" in ArmyBuilder.buyable("cult"), "the Cult's ram is for sale")
	T.ok(not ("ash_fiend" in ArmyBuilder.buyable("cult")), "its demons are not")
	T.ok(not ("hero" in ArmyBuilder.buyable("humans")), "the Captain comes free, never bought")


func test_builder_buys_whole_regiments() -> void:
	var b := ArmyBuilder.new()
	var recruit := Regiments.size_of("recruit")
	var sister := Regiments.size_of("lamp_sister")
	var ram := Regiments.size_of("ram")
	T.eq(b.buy(0, "recruit"), "", "a recruit regiment")
	T.eq(b.sides[0].units.recruit, recruit, "%d troops" % recruit)
	T.eq(b.buy(0, "lamp_sister"), "", "a mage regiment")
	T.eq(b.sides[0].units.lamp_sister, sister, "mages %d at a time" % sister)
	T.eq(b.buy(0, "ram"), "", "an engine regiment")
	T.eq(b.sides[0].units.ram, ram, "engines %d at a time" % ram)
	var spent := recruit * Campaign.unit_value("recruit") + sister * Campaign.unit_value("lamp_sister") + ram * Campaign.unit_value("ram")
	T.eq(b.left(0), b.budget - spent, "gold left after the three buys")
	T.eq(b.left(1), b.budget, "the other side's gold is its own")
	T.ok(b.sell(0, "recruit"), "right click sells one regiment")
	T.ok(not b.sides[0].units.has("recruit"), "a type with none left is gone")
	T.ok(not b.sell(0, "recruit"), "nothing to sell")
	b.free()


func test_a_buy_past_the_gold_is_refused() -> void:
	var b := ArmyBuilder.new()
	var price := ArmyBuilder.regiment_price("knight")
	var budget := CampaignData.QUICK_BUDGETS[0]
	if budget / price == 0:
		budget = CampaignData.QUICK_BUDGETS[1]
	if budget / price == 0:
		budget = price * 3
	b.set_budget(budget)
	var bought := 0
	while b.buy(0, "knight") == "":
		bought += 1
	T.eq(bought, budget / price, "knight regiments until the gold is gone")
	T.ok(b.left(0) >= 0 and b.left(0) < price, "never below zero")
	T.ok(b.buy(0, "knight") != "", "still refused")
	if ArmyBuilder.regiment_price("recruit") <= b.left(0):
		T.eq(b.buy(0, "recruit"), "", "a cheaper regiment still fits")
	b.free()


func test_a_buy_past_the_unit_cap_is_refused() -> void:
	var b := ArmyBuilder.new()
	b.set_budget(CampaignData.QUICK_BUDGETS[-1])
	b.set_faction(0, "dead")
	var n := 0
	while b.buy(0, "swarm") == "":
		n += 1
	T.ok(b.left(0) > 0, "the gold was not the limit")
	T.ok(b.men() <= GameData.MAX_BATTLE_UNITS, "never over MAX_BATTLE_UNITS")
	T.ok(b.men() + Regiments.size_of("swarm") > GameData.MAX_BATTLE_UNITS, "no room for another regiment")
	T.ok(b.buy(1, "swarm") != "", "the other side cannot buy either")
	T.ok(b.sell(0, "swarm"), "selling makes room")
	T.eq(b.buy(1, "swarm"), "", "and the other side may use it")
	b.free()


func test_the_captain_counts_against_the_cap() -> void:
	var b := ArmyBuilder.new() # the Humans (side 0) bring a Captain
	b.set_budget(CampaignData.QUICK_BUDGETS[-1])
	b.set_faction(1, "dead")
	while b.buy(1, "swarm") == "":
		pass
	T.eq(b.men(), b.sides[1].units.swarm + 1, "the Captain is one of the men")
	T.ok(b.men() + Regiments.size_of("swarm") > GameData.MAX_BATTLE_UNITS, "full with him counted")
	b.free()


func test_siege_prices_come_from_the_buildings() -> void:
	var w: Array = CampaignData.BUILDINGS.wall.levels
	var t: Array = CampaignData.BUILDINGS.towers.levels
	T.eq(ArmyBuilder.siege_price(0, 0, 0), 0, "no wall, no tower, no ladder")
	T.eq(ArmyBuilder.siege_price(1, 0, 0), w[0].cost, "wall level 1")
	T.eq(ArmyBuilder.siege_price(2, 0, 0), w[0].cost + w[1].cost, "wall level 2 pays both steps")
	T.eq(ArmyBuilder.siege_price(1, 1, 0), w[0].cost + t[0].cost, "towers level 1")
	T.eq(ArmyBuilder.siege_price(2, 2, 0), w[0].cost + w[1].cost + t[0].cost + t[1].cost, "the whole defence")
	T.eq(ArmyBuilder.siege_price(0, 0, 3), 3 * CampaignData.QUICK_LADDER_PRICE, "ladders at their price each")
	T.eq(
		ArmyBuilder.siege_price(1, 1, 2),
		w[0].cost + t[0].cost + 2 * CampaignData.QUICK_LADDER_PRICE,
		"all three",
	)


func test_a_siege_charges_the_right_side() -> void:
	var b := ArmyBuilder.new()
	b.set_ground("siege")
	var wall := ArmyBuilder.siege_price(b.wall, b.towers, 0)
	var ladders := ArmyBuilder.siege_price(0, 0, b.ladders)
	T.ok(b.wall >= 1 and b.ladders >= 1, "a siege starts with a wall and ladders")
	T.eq(b.left(1), b.budget - wall, "the defender pays the wall and towers")
	T.eq(b.left(0), b.budget - ladders, "the attacker pays the ladders")
	T.eq(b.step_towers(1), "", "a tower level")
	T.eq(b.left(1), b.budget - ArmyBuilder.siege_price(b.wall, b.towers, 0), "paid by the defender")
	T.eq(b.step_wall(-1), "", "the wall down to none")
	T.eq(b.towers, 0, "takes the towers with it (they need a wall)")
	T.eq(b.ladders, 0, "and the ladders (nothing to lean them on)")
	T.ok(b.step_ladders(1) != "", "no ladders against no wall")
	b.step_wall(1)
	var most: int = CityLayouts.BY_SIZE.town.ladders_max
	while b.step_ladders(1) == "":
		pass
	T.eq(b.ladders, most, "ladders stop at the ladder spots")
	b.set_ground("plain")
	T.eq(b.left(0), b.budget, "no siege, no charge")
	b.free()


func test_built_gives_the_counts_bought_exactly() -> void:
	var units := [{ brute = 30, centaur = 20, war_hound = 10, horn_caller = 2, colossus = 1 }, { zealot = 30, slinger = 20 }]
	var st := Presets.built(_sides(units), "forest", { }, 3)
	T.eq(st.sides[0].units, units[0], "counts as bought, no battle size scaling")
	T.eq(st.sides[1].units, units[1], "both sides")
	T.eq(st.size, 1.0, "size stays 1")
	T.eq(st.sides[0].faction, "beasts", "factions")
	T.eq(st.sides[0].hero, GameData.FACTIONS.beasts.hero, "no hero named: the faction's first now (phase 8 Part 3)")
	T.eq(st.kind, "field", "a field battle")
	T.ok(not st.terrain.is_empty(), "forest ground")
	var big := [{ spearman = 900 }, { swarm = 1500 }] # more than the game's own size cap would let through
	T.eq(Presets.built(_sides(big, "humans", "dead"), "plain", { }, 1).sides[0].units.spearman, 900, "no cap here, the builder keeps it")


func test_built_gives_a_person_at_most_one_side() -> void:
	var s := _sides([{ spearman = 10 }, { swarm = 10 }], "humans", "dead")
	s[0].controller = "human"
	s[1].controller = "human"
	var st := Presets.built(s, "plain", { }, 1)
	var persons := st.sides.filter(func(d: Dictionary) -> bool: return d.controller == "human")
	T.eq(persons.size(), 1, "one person at most")
	T.eq(st.sides[0].controller, "human", "the first keeps it")
	s[0].controller = "ai"
	s[1].controller = "ai"
	st = Presets.built(s, "plain", { }, 1)
	T.eq(st.sides.filter(func(d: Dictionary) -> bool: return d.controller == "human").size(), 0, "nobody is also fine")


func test_built_river_and_siege() -> void:
	var s := _sides([{ spearman = 20 }, { swarm = 40 }], "humans", "dead")
	var st := Presets.built(s, "river", { }, 1)
	T.ok(not st.rivers.is_empty(), "river ground has its river")
	T.eq(st.holder, 1, "the second side waits, as in the campaign")
	st = Presets.built(s, "siege", { wall = 2, towers = 2, ladders = 3 }, 1)
	T.eq(st.kind, "siege", "a siege")
	T.eq(st.defender, 1, "the second side holds the town")
	T.eq(st.towers.size(), CampaignData.BUILDINGS.towers.count[2], "tower count of the level")
	T.eq(st.ladders, 3, "ladders")
	T.eq(st.gates[0].hp, CampaignData.BUILDINGS.wall.gate_hp[2], "gate hit points of the wall level")
	st = Presets.built(s, "siege", { wall = 0, towers = 0, ladders = 0 }, 1)
	T.ok(st.gates.is_empty(), "no wall, no gate")


func test_the_builder_makes_the_setup_it_shows() -> void:
	var b := ArmyBuilder.new()
	b.set_faction(0, "beasts")
	b.set_faction(1, "cult")
	b.buy(0, "brute")
	b.buy(0, "colossus")
	b.buy(1, "zealot")
	b.buy(1, "fiend_caller")
	b.set_ground("hills")
	var st := b.make_setup(5)
	T.eq(st.sides[0].units, { brute = Regiments.size_of("brute"), colossus = Regiments.size_of("colossus") }, "side 0")
	T.eq(st.sides[1].units, { zealot = Regiments.size_of("zealot"), fiend_caller = Regiments.size_of("fiend_caller") }, "side 1")
	T.eq(st.seed, 5, "seed")
	T.eq(st.sides[0].controller, "human", "the first side is the person's by default")
	b.set_controller(1, "human")
	T.eq(b.sides[0].controller, "ai", "a second person takes the first one's place: at most one")
	T.eq(b.make_setup(5).sides.filter(func(d: Dictionary) -> bool: return d.controller == "human").size(), 1, "one person")
	b.free()


func test_a_beasts_against_cult_built_battle_runs() -> void:
	var b := ArmyBuilder.new()
	b.set_faction(0, "beasts")
	b.set_faction(1, "cult")
	for i in 2:
		for k in ["brute", "centaur", "war_hound", "horn_caller", "colossus"]:
			b.buy(0, k)
		for k in ["zealot", "slinger", "pyre_priest", "fiend_caller", "horror_binder"]:
			b.buy(1, k)
	var st := b.make_setup(1)
	for d in st.sides:
		d.controller = "ai"
	var sim := BattleSim.new(st)
	var steps := 0
	while sim.time < 20.0 and not sim.over() and steps < 1000:
		sim.step()
		steps += 1
	T.ok(sim.time >= 20.0 or sim.over(), "20 s of battle, or it ended")
	T.ok(sim.units.size() > 100, "men on the field")
	b.free()


func test_the_screen_builds_and_follows_the_state() -> void:
	var b := ArmyBuilder.new()
	b.build_ui()
	T.eq(b.card_count(0), ArmyBuilder.buyable("humans").size(), "one card per type")
	b.buy(0, "spearman")
	T.eq(b.card(0, "spearman").count, Regiments.size_of("spearman"), "the card shows the count")
	var right := InputEventMouseButton.new()
	right.button_index = MOUSE_BUTTON_RIGHT
	right.pressed = true
	b.card(0, "spearman").gui_input.emit(right)
	T.ok(not b.sides[0].units.has("spearman"), "a right click sells a regiment")
	b.card(0, "spearman").pressed.emit()
	var del := InputEventKey.new()
	del.keycode = KEY_DELETE
	del.pressed = true
	b.card(0, "spearman").gui_input.emit(del)
	T.ok(not b.sides[0].units.has("spearman"), "so does Delete on a focused card")
	b.set_faction(0, "cult")
	T.eq(b.card_count(0), ArmyBuilder.buyable("cult").size(), "the Cult's cards")
	T.ok(b.sides[0].units.is_empty(), "a new faction starts empty")
	b.free()


func _sides(units: Array, f0 := "beasts", f1 := "cult") -> Array[Dictionary]:
	return [
		{ faction = f0, controller = "human", units = units[0] },
		{ faction = f1, controller = "ai", units = units[1] },
	]


## Part 2 review: a side with only engines cannot start (they never fight, it would lose at once).
func test_engines_alone_cannot_start() -> void:
	var b := ArmyBuilder.new()
	b.set_budget(CampaignData.QUICK_BUDGETS[-1])
	b.set_faction(0, "humans")
	b.set_faction(1, "dead")
	T.eq(b.buy(0, "mangonel"), "", "a mangonel bought")
	T.eq(b.buy(1, "swarm"), "", "the other side has troops")
	T.ok(b.start_problem() != "", "only engines: no start")
	T.eq(b.buy(0, "recruit"), "", "recruits bought")
	T.eq(b.start_problem(), "", "now it starts")
	b.free()


## Part 2 review: picking a faction with a Captain after the other side filled the battle puts it one over the cap.
func test_a_captain_past_the_cap_cannot_start() -> void:
	var b := ArmyBuilder.new()
	b.set_faction(0, "beasts")
	b.set_faction(1, "dead")
	b.sides[1].units = { "swarm": GameData.MAX_BATTLE_UNITS - 1 } # as filled while side 0 had no Captain
	b.set_faction(0, "humans")
	b.sides[0].units = { "recruit": 1 }
	T.eq(b.men(), GameData.MAX_BATTLE_UNITS + 1, "one over, the Captain counted")
	T.ok(b.start_problem().begins_with("A battle holds"), "over the cap: no start")
	b.free()


## Phase D Part 2 Task 7: each side chooses one of its faction's hero types (level 1, no skills, no gear); the choice goes
## into the setup and counts against the cap, and a faction with no hero types offers none.
func test_army_builder_hero_type() -> void:
	var b := ArmyBuilder.new()
	b.build_ui()
	T.eq(b.sides[0].hero, GameData.FACTIONS.humans.hero, "the Humans bring their first hero")
	T.ok(b.hero_button(0, "marshal") != null, "a button per type")
	b.set_hero(0, "marshal")
	T.eq(b.sides[0].hero, "marshal", "the chosen type")
	T.eq(b.make_setup(1).sides[0].hero, "marshal", "and it goes into the setup")
	b.set_hero(0, "not_a_hero")
	T.eq(b.sides[0].hero, "marshal", "an unknown type is refused")
	b.set_faction(1, "dead")
	T.ok(b.hero_button(1, "cairn_lord") != null, "the Dead's types too")
	b.set_hero(1, "cairn_lord")
	T.eq(b.make_setup(1).sides[1].hero, "cairn_lord", "a Dead hero in the setup")
	T.eq(b.men(), 2, "both heroes count against the cap")
	b.set_faction(0, "beasts")
	T.ok(b.hero_button(0, "brute") == null, "a troop is no hero type")
	T.ok(b.hero_button(0, "brood_chief") != null, "the Beasts' types now too (phase 8 Part 3)")
	T.eq(b.sides[0].hero, "brood_chief", "and bring their first")
	b.free()


func test_faction_and_budget_clicks_ask_before_dropping_regiments() -> void:
	var b := ArmyBuilder.new()
	tree.root.add_child(b) # _ready builds the screen
	var f0: String = b.sides[0].faction
	b.sides[0].units.clear()
	b._ui[0].faction.pressed.emit()
	T.ok(b.sides[0].faction != f0 and not b._ask_dlg.is_open, "an empty army changes faction at once")
	b.set_faction(0, f0)
	b.buy(0, "spearman")
	b._ui[0].faction.pressed.emit()
	T.ok(b._ask_dlg.is_open and b.sides[0].faction == f0, "bought regiments: it asks and waits")
	b._ask_dlg.no.pressed.emit()
	T.ok(b.sides[0].units.has("spearman"), "No keeps the army")
	var gold: int = b.budget
	b._next_budget()
	T.ok(b._ask_dlg.is_open and b.budget == gold, "a new budget asks too")
	b._ask_dlg.yes.pressed.emit()
	T.ok(b.budget != gold and b.sides[0].units.is_empty(), "Yes changes it and starts the armies again")
	b.free()


## Owner 2026-12-21: Random fills a side for its gold with a mix of its faction's troops; nothing more fits afterwards.
## Owner note 64.
func test_clear_empties_one_army_and_keeps_its_hero() -> void:
	var rng := RandomNumberGenerator.new()
	var b := ArmyBuilder.new()
	b.randomize_army(0, rng)
	b.randomize_army(1, rng)
	var hero: String = b.sides[0].hero
	b.clear_army(0)
	T.eq(b.troops(0), 0, "empty")
	T.eq(b.sides[0].hero, hero, "the hero stays")
	T.ok(b.troops(1) > 0, "the other army is untouched")
	b.free()


func test_random_fills_a_side_for_its_gold() -> void:
	var rng := RandomNumberGenerator.new()
	for f: String in ArmyBuilder.factions():
		var b := ArmyBuilder.new()
		b.set_faction(0, f)
		rng.seed = 7
		b.randomize_army(0, rng)
		var units: Dictionary = b.sides[0].units
		T.ok(units.size() >= 2, "%s: a mix of troops, got %s" % [f, units])
		T.ok(b.left(0) >= 0 and b.men() <= GameData.MAX_BATTLE_UNITS, "%s: within gold and cap" % f)
		var buyable := ArmyBuilder.buyable(f)
		for k: String in units:
			T.ok(k in buyable, "%s: %s is its own troop" % [f, k])
			T.ok(GameData.place_of(GameData.UNITS[k].cls) != "rear", "%s: no engines in a field battle" % f)
			T.eq(units[k] % Regiments.size_of(k), 0, "%s: whole regiments of %s" % [f, k])
		for k: String in buyable:
			var fits := ArmyBuilder.regiment_price(k) <= b.left(0) and b.men() + Regiments.size_of(k) <= GameData.MAX_BATTLE_UNITS
			T.ok(not fits or GameData.place_of(GameData.UNITS[k].cls) == "rear", "%s: %s would still fit" % [f, k])
		b.free()
	var c := ArmyBuilder.new()
	rng.seed = 7
	c.randomize_army(1, rng)
	var first: Dictionary = c.sides[1].units.duplicate()
	c.randomize_army(1, rng)
	T.ok(c.sides[1].units != first or first.size() <= 1, "a second click makes another army")
	c.free()


## Back from a quick battle the builder opens with the armies and ground of the battle just fought.
func test_the_builder_keeps_the_last_armies() -> void:
	ArmyBuilder.last = { }
	var b := ArmyBuilder.new()
	b.ground = "hills"
	T.eq(b.buy(0, "recruit"), "", "a regiment")
	b.last = { sides = b.sides.duplicate(true), budget = b.budget, ground = b.ground, wall = 0, towers = 0, ladders = 0 }
	var again := ArmyBuilder.new()
	T.eq(again.sides[0].units, b.sides[0].units, "the same army")
	T.eq(again.ground, "hills", "the same ground")
	again.sides[0].units.clear()
	T.ok(not ArmyBuilder.last.sides[0].units.is_empty(), "a copy: changing it leaves the saved choice")
	ArmyBuilder.last = { }
	b.free()
	again.free()


func test_the_weather_row_reaches_the_setup_and_last() -> void:
	ArmyBuilder.last = { }
	var b := ArmyBuilder.new()
	var seen: Array[String] = []
	for i in GameData.WEATHER.size():
		seen.append(b.weather)
		T.eq(b.make_setup(3).weather, b.weather, "the setup carries %s" % b.weather)
		b.next_weather()
	T.eq(seen, GameData.WEATHER.keys(), "the row cycles through every weather")
	T.eq(seen.size(), 4, "clear, rain, fog, storm")
	b.weather = "storm"
	b.remember()
	T.eq(ArmyBuilder.last.weather, "storm", "kept in last")
	var again := ArmyBuilder.new()
	T.eq(again.weather, "storm", "the next builder opens with it")
	ArmyBuilder.last = { }
	again.free()
	b.free()


## Playtest round 2 (2026-12): the cards said what a troop costs, not what it does.
func test_every_troop_says_what_it_does() -> void:
	for f in ArmyBuilder.factions():
		for k in ArmyBuilder.buyable(f):
			T.ok("health" in UnitStats.facts(k) and "damage" in UnitStats.facts(k), "%s: %s" % [k, UnitStats.facts(k)])
	T.ok("strong against Cavalry" in UnitStats.facts("spearman"), UnitStats.facts("spearman"))
	T.ok("strong against Ranged, Mages and Siege" in UnitStats.facts("war_hound"), UnitStats.facts("war_hound"))
