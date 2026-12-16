extends RefCounted
## Phase 8 Part 2 Task 1: the Dead's campaign economy. Bones instead of food and upkeep (a troop's `bones` price beside a
## small gold one, and the fallen of every battle), a `binding` cap instead of `support`, and a graveyard as bone income.
## Every rule is a switch in CampaignData.ECONOMY["dead"] read by shared code, so another faction would play this way by
## setting the same switches (and the Humans' own economy is untouched).

const CITY := 2 # Vellmoor: the Dead's city (CampaignData.START: barracks 2, range 1, stable 2, keep 2)
const CITIES := [2, 3] # the Dead's two cities: keep 2 binds 1500 men each


## The fixed campaign (CampaignData.START): faction 0 the Humans, faction 1 the Dead.
func _camp() -> Campaign:
	return Campaign.create(1)


func _garrison(c: Campaign, city: int, counts: Dictionary) -> void:
	c.state.cities[city].garrison_regiments = c.state.new_regiments(counts)


## Empties the Dead's two cities, so a test that hires or fills the binding cap starts from known numbers.
func _empty_dead(c: Campaign) -> void:
	for city: int in CITIES:
		_garrison(c, city, { })


func _counts(regs: Array) -> Dictionary:
	return Regiments.counts(regs)


## Runs the round change (no turn of the computer in between), the way test_upkeep does.
func _round(c: Campaign) -> void:
	c.state.current = c.state.factions.size()
	c.advance()


## Sends an army to a map node's cell with a whole turn's points and more (the tests are about what happens on arrival).
func _send(c: Campaign, id: int, node: int) -> Dictionary:
	c.state.armies[c.army_index(id)].points = CampaignData.ARMY_POINTS * 30.0
	return c.move_to_node(id, node)


func test_the_dead_switches_are_data() -> void:
	var eco := CampaignData.economy("dead")
	T.eq(bool(eco.get("food", true)), false, "no food rule")
	T.eq(bool(eco.get("upkeep", true)), false, "no upkeep rule")
	T.eq(bool(eco.get("bones", false)), true, "bones")
	T.eq(bool(eco.get("binding", false)), true, "binding")
	var humans := CampaignData.economy("humans")
	T.eq(bool(humans.get("food", false)), true, "the Humans eat")
	T.eq(bool(humans.get("bones", false)), false, "and take no bones")
	T.eq(CampaignData.start_bones("dead"), CampaignData.START_BONES, "a bones faction starts with bones")
	T.eq(CampaignData.start_bones("humans"), 0, "the others start with none")
	T.eq(_camp().bones(1), CampaignData.START_BONES, "and the campaign gives them")


## Every Dead troop carries its `bones` a man: the price a bones faction pays for it beside a small gold one.
func test_every_dead_troop_has_a_bones_price() -> void:
	for k: String in GameData.UNITS:
		var u: Dictionary = GameData.UNITS[k]
		if u.get("faction", "") != "dead" or u.get("cls", "") == "hero":
			continue
		T.ok(int(u.get("bones", 0)) > 0, "%s has a bones price" % k)


## The hire price: bones a man x the regiment, and the gold is a third of what it was (phase 8 Part 2 Task 1).
func test_recruit_takes_bones_and_the_reduced_gold() -> void:
	var c := _camp()
	_empty_dead(c)
	var n := Regiments.size_of("swarm")
	var gold_before: int = 2000
	c.state.factions[1].gold = gold_before
	c.state.factions[1].bones = 1000
	T.eq(c.can_recruit(CITY, "swarm"), "", "the barracks hires Ghouls")
	T.ok(c.recruit(CITY, "swarm"), "hired")
	T.eq(c.bone_price("swarm", n), int(GameData.UNITS.swarm.bones) * n, "bone_price is the unit's bones a man")
	T.eq(c.state.factions[1].bones, 1000 - c.bone_price("swarm", n), "the bones a man x the regiment")
	T.eq(c.state.factions[1].gold, gold_before - GameData.UNITS.swarm.cost * n, "and the reduced gold price")
	T.eq(_counts(c.state.cities[CITY].garrison_regiments), { swarm = n }, "the regiment stands in the town")
	T.eq(GameData.UNITS.swarm.cost, 3, "the Ghoul's gold (was 8: about a third)")
	T.eq(GameData.UNITS.charger.cost, 10, "the Charger's gold (was 30)")
	T.eq(GameData.UNITS.shooter.cost, 7, "the Hexer's gold (was 20)")


## 0 bones refuses with the bone reason (not the gold), and one bone short is short.
func test_no_bones_refuses() -> void:
	var c := _camp()
	c.state.factions[1].bones = 0
	c.state.factions[1].gold = 100000
	T.eq(c.can_recruit(CITY, "swarm"), "Not enough bones", "the bones are named, not the gold")
	T.ok(not c.recruit(CITY, "swarm"), "and nothing is hired")
	T.eq(c.state.factions[1].gold, 100000, "no gold spent")
	c.state.factions[1].bones = c.bone_price("swarm", Regiments.size_of("swarm")) - 1
	T.eq(c.can_recruit(CITY, "swarm"), "Not enough bones", "one bone short is short")


## The binding cap: the Keep binds 1500 men a city (600 at level 1, 2000 at level 3), a graveyard 200 more (400, 600).
func test_binding_full_refuses() -> void:
	var c := _camp()
	_empty_dead(c)
	c.state.factions[1].bones = 100000
	c.state.factions[1].gold = 100000
	var cap := 0
	for city: int in CITIES:
		cap += int(CampaignData.building("dead", "keep").binding[c.state.cities[city].buildings.keep])
	T.eq(c.binding(1), cap, "the Dead's two keeps at level 2")
	T.eq(c.binding(1), 3000, "1500 men each")
	_garrison(c, CITY, { swarm = cap })
	T.eq(c.bound(1), cap, "the men fill the cap")
	T.eq(c.can_recruit(CITY, "swarm"), "Binding full", "nothing new is raised at the cap")
	T.ok(not c.recruit(CITY, "swarm"), "and nothing is hired")
	_garrison(c, CITY, { swarm = cap - 140 }) # the horde has shrunk: room for one 120-man regiment again
	T.eq(c.bound(1), cap - 140, "140 men under the cap")
	T.eq(c.can_recruit(CITY, "swarm"), "", "room again")
	c.state.cities[CITY].buildings.graveyard = 1
	T.eq(c.binding(1), cap + 200, "a graveyard level 1 binds 200 more")
	T.eq(c.bound(1), cap - 140, "and its men are not changed by it")


## A bones faction pays no upkeep for its troops, never deserts, and its heroes still pay their own gold.
func test_the_dead_never_desert() -> void:
	var c := _camp()
	_garrison(c, CITY, { swarm = 600, shooter = 60 })
	_garrison(c, 3, { swarm = 600, charger = 40 })
	c.state.factions[1].bones = 500
	c.state.factions[1].gold = 0
	T.eq(c.upkeep(1), 0, "no upkeep for its troops")
	c.add_army(1, 4, { }) # a hero with no troops: a person's army of one (data/heroes)
	T.eq(c.upkeep(1), ceili(CampaignData.HERO_UPKEEP), "a hero alone still pays HERO_UPKEEP")
	var before := _counts(c.state.cities[CITY].garrison_regiments)
	_round(c)
	T.eq(_counts(c.state.cities[CITY].garrison_regiments), before, "the round took nobody")
	T.eq(int(c.stats.deserted.get(1, 0)), 0, "and no round of desertion was counted")
	T.eq(c.state.factions[1].bones, 500 + c.bones_income(1), "no bones were spent on it, only the round's income came in")


## A battle pays a bones faction for the fallen of both sides; a faction with no bones rule gets none.
func test_a_battle_with_forty_fallen_gives_the_dead_twenty_bones() -> void:
	var c := _camp()
	c.add_army(1, 4, { swarm = 100 }) # the Dead hold the road stop
	c.state.factions[1].bones = 0
	T.eq(_send(c, 0, 4).get("kind"), "field", "the march starts a field battle")
	T.eq(c.state.pending_battle.kind, "field", "pending")
	var st := c.battle_setup(1.0)
	var r := BattleResult.new()
	r.winner = 0
	r.survivors = [
		{ spearman = 40, recruit = 60, archer = 40, hunter = 40, squire = 30 }, # 20 spearmen fell
		{ swarm = 80 }, # 20 Ghouls fell
	]
	var out := c.apply_result(st, r)
	T.eq(int(out.lost[0].get("spearman", 0)), 20, "setup: 20 Humans fell")
	T.eq(int(out.lost[1].get("swarm", 0)), 20, "setup: 20 Dead fell")
	T.eq(c.bones(1), 20, "BONES_PER_MAN x the 40 fallen of both sides")
	T.eq(c.bones(0), 0, "the Humans take none")
	T.eq(c.bones(1), floori(40 * CampaignData.BONES_PER_MAN), "the data's number")


## A graveyard gives its bones each round (level 1: 20, level 3: 70) and nothing else does.
func test_a_graveyard_gives_bones_each_round() -> void:
	var c := _camp()
	c.state.factions[1].bones = 0
	var base := CampaignData.CITY_BONES * CITIES.size() # every Dead city gives its own dead
	T.eq(c.bones_income(1), base, "no graveyard: the cities' base bones only")
	_round(c)
	T.eq(c.bones(1), base, "which the round pays")
	c.state.cities[CITY].buildings.graveyard = 1
	T.eq(c.bones_income(1), base + 20, "a graveyard level 1 adds 20")
	_round(c)
	T.eq(c.bones(1), 2 * base + 20, "which the round pays")
	c.state.cities[CITY].buildings.graveyard = 3
	T.eq(c.bones_income(1), base + 70, "level 3 adds 70")
	_round(c)
	T.eq(c.bones(1), 3 * base + 90, "and the round pays that")


## The Humans' economy is unchanged: the same upkeep and food as before this part (the rule of test_upkeep).
func test_the_humans_are_unchanged() -> void:
	var c := _camp()
	_garrison(c, 0, { }) # the test army alone: the start garrison is not part of the sum below
	c.state.armies[0].regiments = c.state.new_regiments({ recruit = 11, hunter = 1 })
	T.eq(
		c.upkeep(0),
		ceili(2 * GameData.UNITS.recruit.upkeep + GameData.UNITS.hunter.upkeep),
		"11 recruits are 2 tens, 1 hunter 1 ten",
	)
	T.eq(c.feed(0), 12.0, "and their food counts as before")
	T.eq(c.upkeep(1), 0, "while the Dead's 1400 men cost no upkeep at all")
	T.eq(c.feed(1), 0.0, "and no food: the Dead do not eat")


## The city screen and the map load a picture and an ink icon for the Dead's own building and store.
func test_the_graveyard_pictures_and_the_bone_icon_exist() -> void:
	for level in 4:
		T.ok(ResourceLoader.exists(CityScreen.PICTURES % ["graveyard", level]), "graveyard picture level %d" % level)
	T.ok(InkIcons.has("bone"), "the ink bone icon")
	T.eq(CampaignData.effect_text("graveyard", 1, "dead"), "20 bones a turn, 200 bound troops", "the level 1 effect text")


## The town page of a bones faction tells its own rule, with the numbers from the data, and leaves the Humans' upkeep
## paragraph to the others.
func test_the_help_tells_the_bones_rule() -> void:
	var t := CampaignHelp.text("dead").replace("\n", " ")
	T.ok(t.contains("Bones: a battle pays this faction"), "the bones paragraph: the upkeep one is not there")
	T.ok(
		t.contains("%s bones for each man" % String.num(CampaignData.BONES_PER_MAN, 1)),
		"BONES_PER_MAN from the data",
	)
	T.ok(t.contains("starts a campaign with %d bones" % CampaignData.START_BONES), "START_BONES from the data")
	T.ok(
		t.contains("A Keep binds up to %d men" % int(CampaignData.building("dead", "keep").binding[-1])),
		"the keep's binding from the data",
	)
	T.ok(not t.contains("Upkeep: every troop costs"), "no upkeep rule for a faction that pays none")
	T.ok(CampaignHelp.text().contains("Upkeep: every troop costs"), "the Humans keep it")


## The Dead's own set is the base one without the farm, plus its graveyard; the Humans' set is the base one alone (phase 8 Part 1).
func test_the_dead_buildings() -> void:
	var dead := CampaignData.buildings_of("dead")
	var want: Array = CampaignData.BUILDINGS.keys().filter(func(k: String) -> bool: return k != "farm")
	T.eq(dead.keys(), want + ["graveyard"], "the base set without the farm, and the graveyard")
	T.eq(CampaignData.needs_place("graveyard", "dead"), true, "it holds a building place")
	T.eq(CampaignData.needs_place("keep", "dead"), false, "the keep holds none")
	T.eq(CampaignData.building("dead", "keep").binding, [0, 600, 1500, 2000], "the keep's binding by level")
	T.eq(CampaignData.building("dead", "graveyard").bones_income, [0, 20, 40, 70], "the graveyard's bones income")
	T.eq(CampaignData.buildings_of("humans").keys(), CampaignData.BUILDINGS.keys(), "the Humans keep the base set")


## Review fix: a refill pays bones like a hire, and stops at the binding cap.
func test_refill_pays_bones_and_keeps_the_cap() -> void:
	var c := _camp()
	_empty_dead(c)
	_garrison(c, CITY, { swarm = 50 })
	c.state.factions[1].gold = 100000
	c.state.factions[1].bones = 0
	c.refill(1)
	T.eq(Regiments.men(c.state.cities[CITY].garrison_regiments), 50, "no bones: no refill")
	c.state.factions[1].bones = 100000
	c.refill(1)
	var men := Regiments.men(c.state.cities[CITY].garrison_regiments)
	T.ok(men > 50, "with bones it refills")
	T.eq(c.state.factions[1].bones, 100000 - (men - 50) * int(GameData.UNITS.swarm.bones), "and pays bones a man")


## Review fix: a besieged Dead town eats nothing, so its siege never starves it.
func test_a_dead_siege_never_starves() -> void:
	var c := _camp()
	var ct: Dictionary = c.state.cities[CITY]
	ct.food = 0
	ct.siege = { faction = 0, armies = [], turns = 1, ladder_points = 0 }
	var before := Regiments.men(ct.garrison_regiments)
	c._siege_round()
	T.eq(Regiments.men(ct.garrison_regiments), before, "no men starve")


## Review fix: a town taken by another faction loses the buildings its new owner's set lacks, places included.
func test_a_taken_town_drops_buildings_its_new_owner_lacks() -> void:
	var c := _camp()
	var ct: Dictionary = c.state.cities[CITY]
	ct.buildings.graveyard = 1
	c.assign_places()
	T.ok(ct.slots.has("graveyard"), "the graveyard holds a place")
	c._take_city(CITY, 0)
	T.ok(not ct.buildings.has("graveyard"), "the Humans tear it down")
	T.ok(not ct.slots.has("graveyard"), "and free its place")
	T.eq(ct.buildings.get("barracks", 0), 2, "a building both sets have stays")
