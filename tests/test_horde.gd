extends RefCounted
## Phase 8 Part 3 Task 1: the Beasts' horde camp. A faction whose economy has the `horde` switch holds no towns: every
## army carries a camp ({level, buildings, growth, encamped, building}) that builds and recruits like a town while the
## army is encamped, grows each turn it stays so, and is what its faction lives by (no town, so it is alive while an army
## lives). Every rule is data (CampaignData.ECONOMY.beasts, FACTION_BUILDINGS.beasts, HOME.beasts, CAMP_GROWTH/CAMP_LEVELS)
## read by shared code; the Humans' and the Dead's campaigns are untouched.

const BEASTS := ["beasts"]


## A campaign with a person's Humans and a computer's Beasts: the Beasts hold no town (their HOME has `town = false`).
func _plan() -> Array[Dictionary]:
	return [
		{ key = "humans", controller = "human", hero = "" },
		{ key = "beasts", controller = "ai", hero = "" },
	]


func _horde() -> Campaign:
	return Campaign.from_state(Campaign.setup(1, "small", _plan(), "normal"))


## The factions index whose key is "beasts".
func _beast(c: Campaign) -> int:
	for i in c.state.factions.size():
		if c.state.factions[i].key == "beasts":
			return i
	return -1


## The first army of `faction` ({ } when it has none).
func _army(c: Campaign, faction: int) -> Dictionary:
	for a: Dictionary in c.state.armies:
		if a.faction == faction:
			return a
	return { }


## Runs the round change alone (no turn of the computer in between), as test_bones does.
func _round(c: Campaign) -> void:
	c.state.current = c.state.factions.size()
	c.advance()


## The data the camp runs on: the switches and the camp building set, with no code knowing a faction key.
func test_the_horde_switches_and_buildings_are_data() -> void:
	var eco := CampaignData.economy("beasts")
	T.eq(bool(eco.get("horde", false)), true, "the horde switch")
	T.eq(bool(eco.get("meat", false)), true, "and meat")
	T.eq(bool(eco.get("food", true)), false, "no food rule: a horde does not eat from a town")
	T.eq(CampaignData.HOME.beasts.town, false, "a horde holds no town")
	T.eq(CampaignData.promotes_key("beasts"), "pens", "the camp building that promotes")
	T.eq(CampaignData.camp_core("beasts"), "den", "the camp's core building")
	var set := CampaignData.buildings_of("beasts")
	for key in ["den", "pens", "run", "stone_pit", "totem"]:
		T.ok(set.has(key), "the camp building %s" % key)
	for key in ["keep", "barracks", "stable", "workshop", "smithy", "market", "farm", "wall", "towers", "range", "sanctum"]:
		T.ok(not set.has(key), "the base %s is removed from a camp" % key)
	T.eq(GameData.UNITS.brute.recruit.building, "pens", "the Tusk Brute hires at the pens")
	T.eq(GameData.UNITS.centaur.recruit.building, "run", "the Centaur at the run")


# ---- start: a horde faction begins with armies only, each carrying its camp ----

func test_horde_starts_with_armies_only() -> void:
	var c := _horde()
	var beast := _beast(c)
	T.ok(c.is_horde(beast), "the Beasts are a horde")
	T.ok(not c.is_horde(0), "the Humans are not")
	for ct: Dictionary in c.state.cities:
		T.ok(ct.owner != beast, "no town belongs to the horde")
	T.ok(c.state.cities.size() > 0, "the map still has towns")
	var mine := c.state.armies.filter(
		func(a: Dictionary) -> bool:
			return a.faction == beast,
	)
	T.eq(mine.size(), 1, "one army to begin with")
	T.eq(mine[0].camp.buildings, { den = 1 }, "the camp holds its Den")
	T.eq(mine[0].camp.level, 1, "at level 1")
	T.eq(mine[0].camp.growth, 0, "no growth yet")
	T.eq(mine[0].camp.encamped, false, "and it is not encamped")
	T.eq(Regiments.counts(mine[0].regiments), CampaignData.HOME.beasts.army, "its whole starting army")


# ---- encamp: an order that ends the movement for that turn ----

func test_encamp_ends_movement() -> void:
	var c := _horde()
	var beast := _beast(c)
	var a := _army(c, beast)
	a.points = CampaignData.ARMY_POINTS * 3.0
	T.ok(c.encamp(a.id), "the army encamps")
	T.eq(a.points, 0.0, "and its movement is spent for the turn")
	T.eq(c.camp_of(a.id).encamped, true, "the camp is encamped")
	var human := _army(c, 0)
	T.ok(not c.encamp(human.id), "an army with no camp cannot encamp")
	c.move_army(a.id, _step_cell(c, a.cell))
	T.eq(c.camp_of(a.id).encamped, true, "an order with no movement left keeps the camp")
	# a march breaks the camp
	a.points = CampaignData.ARMY_POINTS
	c.move_army(a.id, _step_cell(c, a.cell))
	T.eq(c.camp_of(a.id).encamped, false, "a march breaks the camp")


## A neighbour cell of `cell` one step away by road or land (the first the grid paths to in one step).
func _step_cell(c: Campaign, cell: Vector2i) -> Vector2i:
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if c.grid.path(cell, cell + d).size() == 2:
			return cell + d
	return cell


func test_encamp_drops_the_march_order() -> void:
	var c := _horde()
	var a := _army(c, _beast(c))
	a.target = a.cell + Vector2i(5, 0)
	c.encamp(a.id)
	T.eq(a.target, Campaign.NO_CELL, "encamping drops a standing march")
	T.eq(a.target_army, -1, "and a follow order")
	_round(c)
	T.eq(c.camp_of(a.id).encamped, true, "so the next round does not walk it off")


func test_beaten_horde_stays_where_it_broke() -> void:
	var c := _horde()
	var beast := _beast(c)
	var a := _army(c, beast)
	var cell := _far_cell(c, beast) # far from where it started
	a.cell = cell
	c._retreat([a.id])
	T.eq(a.cell, cell, "a horde has no town to fall back to: it stays")
	T.eq(a.points, 0.0, "with its movement spent")


func test_save_keeps_the_horde() -> void:
	var c := _horde()
	var beast := _beast(c)
	var a := _army(c, beast)
	c.encamp(a.id)
	c.state.factions[beast].gold = 5000
	T.ok(c.start_build_camp(a.id, "pens"), "the pens start")
	var city := _foe_town(c, beast)
	c._burn(city, beast)
	c.state.cities[0].raided_by = beast
	var back := CampaignState.from_dict(bytes_to_var(var_to_bytes(c.state.to_dict())))
	T.eq(back.factions[beast].meat, c.state.factions[beast].meat, "meat survives a save")
	T.eq(back.cities[city].ruin, true, "a ruin survives")
	T.eq(back.cities[0].raided_by, beast, "a raid mark survives")
	var b: Dictionary = back.armies[c.army_index(a.id)].camp
	T.eq(b.encamped, true, "the camp stays encamped")
	T.eq(b.building.key, "pens", "its building goes on")
	T.eq(int(b.building.turns_left), int(a.camp.building.turns_left), "with its turns left")


# ---- recruit in a camp: only encamped, and only at a standing building ----

func test_recruit_in_camp_needs_encamped_and_building() -> void:
	var c := _horde()
	var beast := _beast(c)
	var a := _army(c, beast)
	c.state.factions[beast].gold = 100000
	T.eq(c.can_recruit_camp(a.id, "brute"), "Encamp first", "an army must encamp first")
	T.ok(not c.recruit_camp(a.id, "brute"), "and nothing is hired")
	c.encamp(a.id)
	T.eq(c.can_recruit_camp(a.id, "brute"), "Needs pens level 1", "the camp has only its Den")
	T.ok(not c.recruit_camp(a.id, "brute"), "still nothing")
	T.eq(c.can_recruit_camp(a.id, "recruit"), "Not available here", "a camp hires its own troops")
	c.camp_of(a.id).buildings.pens = 1
	T.eq(c.can_recruit_camp(a.id, "brute"), "", "the pens hire the Brute")
	var n := Regiments.size_of("brute")
	var before: int = Regiments.counts(a.regiments).get("brute", 0)
	var regs: int = a.regiments.size()
	var gold: int = c.state.factions[beast].gold
	T.ok(c.recruit_camp(a.id, "brute"), "hired")
	T.eq(Regiments.counts(a.regiments).get("brute", 0), before + n, "a whole regiment joins the army")
	T.eq(a.regiments.size(), regs + 1, "as its own regiment")
	T.eq(gold - c.state.factions[beast].gold, GameData.UNITS.brute.cost * n, "paid in gold, as a town recruit")
	T.eq(c.can_recruit_camp(a.id, "colossus"), "Needs pens level 3", "the colossus needs a higher pens")


# ---- growth: the camp grows each turn it stays encamped and levels up at CAMP_LEVELS ----

func test_camp_grows_while_encamped() -> void:
	var c := _horde()
	var beast := _beast(c)
	var a := _army(c, beast)
	c.state.factions[beast].gold = 100000
	c.encamp(a.id)
	var g0 := int(c.camp_of(a.id).growth)
	_round(c)
	T.eq(int(c.camp_of(a.id).growth), g0 + CampaignData.CAMP_GROWTH, "a turn encamped adds CAMP_GROWTH")
	T.eq(int(c.camp_of(a.id).level), 1, "still level 1")
	var turns := 0
	while int(c.camp_of(a.id).level) < 2 and turns < 40:
		_round(c)
		turns += 1
	T.ok(turns > 0, "it took turns to grow")
	T.ok(int(c.camp_of(a.id).growth) >= CampaignData.CAMP_LEVELS[1], "the growth reached CAMP_LEVELS[1]")
	T.eq(int(c.camp_of(a.id).level), 2, "the camp levels up at CAMP_LEVELS[1]")
	# and a building waits for the level: the Den to level 2 needs the camp at level 2
	T.eq(c.can_build_camp(a.id, "den"), "", "the Den may rise now the camp is level 2")


# ---- alive while an army lives, out with no army (Review Focus 1) ----

func test_horde_alive_while_an_army_lives() -> void:
	var c := _horde()
	var beast := _beast(c)
	T.eq(c._check_over().get("kind", ""), "", "not over while both fight")
	T.eq(c.state.factions[beast].alive, true, "the horde lives")
	T.ok(_army(c, beast) != { }, "with an army to fight with")


func test_horde_out_with_no_army() -> void:
	var c := _horde()
	var beast := _beast(c)
	c.state.armies.assign(
		c.state.armies.filter(
			func(a: Dictionary) -> bool:
				return a.faction != beast,
		)
	)
	c._check_over()
	T.eq(c.state.factions[beast].alive, false, "out when its last army is gone")


# ---- the Humans are unchanged: only a horde's armies carry a camp ----

func test_humans_unchanged() -> void:
	var c := Campaign.from_state(Campaign.generated(7, "small", "humans", 3))
	T.ok(not c.is_horde(0), "the Humans are no horde")
	for a: Dictionary in c.state.armies:
		T.eq(a.camp.is_empty(), not c.is_horde(a.faction), "only a horde army carries a camp")
	T.ok(c.state.armies.size() > 0, "the campaign has armies")


# ---- raid: an order for a horde in foe land (phase 8 Part 3 Task 2) ----


## The first town held by a faction other than `faction` (a foe town), -1 when there is none.
func _foe_town(c: Campaign, faction: int) -> int:
	for i in c.state.cities.size():
		var owner: int = c.state.cities[i].owner
		if owner >= 0 and owner != faction:
			return i
	return -1


## A land cell with no foe town within RAID_REACH of it (a horde's own land), the first found.
func _far_cell(c: Campaign, faction: int) -> Vector2i:
	for y in c.grid.size.y:
		for x in c.grid.size.x:
			var cell := Vector2i(x, y)
			if c.foe_town_near(cell, faction) < 0:
				return cell
	return Vector2i(-1, -1)


## The gold a single city of `owner` pays before a raid (CampaignData.CITY_INCOME plus its market), for the cut test.
func _city_gold(c: Campaign, city: int) -> int:
	var gold := CampaignData.CITY_INCOME
	var set := CampaignData.buildings_of(c.faction_kind(c.state.cities[city].owner))
	for key: String in set:
		var b: Dictionary = set[key]
		if b.has("income"):
			gold += int(b.income[c.state.cities[city].buildings.get(key, 0)])
	return gold


func test_raid_only_in_foe_land() -> void:
	var c := _horde()
	var beast := _beast(c)
	var a := _army(c, beast)
	var city := _foe_town(c, beast)
	var store: Dictionary = c.state.factions[beast]
	var gold: int = store.gold # the start chest and herds (HOME.beasts)
	var meat := c.meat(beast)
	a.cell = _far_cell(c, beast)
	a.points = c.army_points(a)
	T.eq(c.foe_town_near(a.cell, beast), -1, "the army stands out of foe land")
	T.eq(c.raid(a.id), { }, "no foe town within RAID_REACH: no raid")
	T.eq(store.gold, gold, "and no gold is taken")
	a.cell = c.state.cities[city].cell
	a.points = c.army_points(a)
	var out := c.raid(a.id)
	T.ok(not out.is_empty(), "in foe land the raid happens")
	T.eq(int(out.city), city, "on the foe town")
	T.eq(store.gold, gold + CampaignData.RAID_GOLD, "RAID_GOLD taken")
	T.eq(c.meat(beast), meat + CampaignData.RAID_MEAT, "and RAID_MEAT")
	T.eq(a.points, 0.0, "the raid is an order: it ends the army's turn")


func test_raid_cuts_the_town_income() -> void:
	var c := _horde()
	var beast := _beast(c)
	var a := _army(c, beast)
	var city := _foe_town(c, beast)
	var owner: int = c.state.cities[city].owner
	var before := c.income(owner)
	var city_gold := _city_gold(c, city)
	a.cell = c.state.cities[city].cell
	a.points = c.army_points(a)
	T.ok(not c.raid(a.id).is_empty(), "the raid happens")
	T.eq(c.state.cities[city].raided_by, beast, "the town is marked raided by the horde")
	T.eq(
		c.income(owner),
		before - city_gold + floori(city_gold * (1.0 - CampaignData.RAID_INCOME_CUT)),
		"its income falls by RAID_INCOME_CUT",
	)
	_round(c)
	T.eq(c.state.cities[city].raided_by, -1, "the mark lasts the turn only")
	T.eq(c.income(owner), before, "and the income comes back")


# ---- burn: a horde's siege win leaves a ruin (phase 8 Part 3 Task 2) ----


func test_burn_makes_a_ruin() -> void:
	var c := _horde()
	var beast := _beast(c)
	var city := _foe_town(c, beast)
	var ct: Dictionary = c.state.cities[city]
	var worth := c.city_worth(city)
	var gold: int = c.state.factions[beast].gold
	var meat := c.meat(beast)
	T.ok(worth > 0, "the town is worth something to burn")
	c._burn(city, beast)
	T.eq(ct.owner, -1, "the town is nobody's now")
	T.eq(ct.ruin, true, "it is a ruin")
	T.eq(ct.buildings, { }, "its buildings are gone")
	T.eq(ct.garrison_regiments.size(), 0, "its garrison is gone")
	T.eq(ct.gate_hp, 0.0, "and its gate")
	T.eq(c.state.factions[beast].gold, gold + roundi(worth * CampaignData.BURN_SHARE), "BURN_SHARE of its building worth")
	T.eq(c.meat(beast), meat + CampaignData.BURN_MEAT, "and BURN_MEAT meat")


func test_ruin_can_be_taken_by_others() -> void:
	var c := _horde()
	var beast := _beast(c)
	var city := _foe_town(c, beast)
	var ct: Dictionary = c.state.cities[city]
	c._burn(city, beast)
	c._claim(city, beast)
	T.eq(ct.owner, -1, "a horde never holds a town: it stays nobody's")
	T.eq(ct.ruin, true, "and still a ruin")
	c._claim(city, 0)
	T.eq(ct.owner, 0, "another faction takes the ruin")
	T.eq(ct.ruin, false, "and it is a town again, ready to rebuild")
	T.eq(c.can_build(city, "keep"), "", "the new owner may raise the keep again")


func test_a_ruin_is_no_foe_land() -> void:
	var c := _horde()
	var beast := _beast(c)
	var city := _foe_town(c, beast)
	c._burn(city, beast)
	T.ok(c.foe_town_near(c.state.cities[city].cell, beast) != city, "a ruin is nothing to raid or eat from")
	var ct: Dictionary = c.state.cities[city]
	_round(c)
	T.eq(ct.gate_hp, 0.0, "and its gate is not rebuilt by itself")


# ---- meat: eating in foe land and starving at home (phase 8 Part 3 Task 2) ----


func test_horde_eats_free_in_foe_land() -> void:
	var c := _horde()
	var beast := _beast(c)
	var a := _army(c, beast)
	c.state.factions[beast].gold = 100000
	c.state.factions[beast].meat = 0
	a.cell = c.state.cities[_foe_town(c, beast)].cell
	var men := Regiments.men(a.regiments)
	T.ok(c.in_foe_land(a.id), "the army stands in foe land")
	_round(c)
	T.eq(Regiments.men(a.regiments), men, "it eats free: no man is lost")
	T.eq(c.meat(beast), 0, "and no meat is spent")


func test_starve_takes_men_not_all() -> void:
	var c := _horde()
	var beast := _beast(c)
	var a := _army(c, beast)
	c.state.factions[beast].gold = 100000
	c.state.factions[beast].meat = 0
	a.cell = _far_cell(c, beast)
	var men := Regiments.men(a.regiments)
	T.ok(not c.in_foe_land(a.id), "the army is at home, out of foe land")
	_round(c)
	var after := Regiments.men(a.regiments)
	T.ok(after < men, "with no meat it starves: men are lost")
	T.ok(after > 0, "but a single starve tick never wipes it (Review Focus 2)")


# ---- camp: a beaten camp gives its meat (phase 8 Part 3 Task 2) ----


func test_camp_gives_meat() -> void:
	var c := _horde()
	var beast := _beast(c)
	var a := _army(c, beast)
	c.state.camps.append(
		{ id = c.state.camps.size(), cell = a.cell, regiments = [], loot = { gold = 100 }, beaten = false },
	)
	var camp := c.state.camps.size() - 1
	var before := c.meat(beast)
	var parts: Array[Dictionary] = [{ armies = [a.id], faction = beast }, { armies = [], faction = -1 }]
	c._camp_loot(parts, camp, 0)
	T.eq(c.state.camps[camp].beaten, true, "the camp is beaten")
	T.eq(c.meat(beast), before + CampaignData.CAMP_MEAT, "a beaten camp gives its meat")


## A horde whose only army is its beaten main hero, troop-less and wounded, is out (phase 9 Part 2 review).
func test_horde_out_with_only_a_troopless_hero() -> void:
	var c := _horde()
	var beast := _beast(c)
	for a: Dictionary in c.state.armies:
		if a.faction == beast:
			a.regiments.clear()
			a.champion.wounded = CampaignData.HERO_WOUND_TURNS
	c._check_over()
	T.eq(c.state.factions[beast].alive, false, "a hero with no troops keeps no horde alive")


## BUG-04: the Beasts' economy says plainly it pays no troop upkeep, and the per-army figure agrees with the faction's.
func test_horde_pays_no_troop_upkeep() -> void:
	var c := _horde()
	var beast := _beast(c)
	T.eq(CampaignData.economy("beasts").get("upkeep", true), false, "the data says no upkeep")
	var a := _army(c, beast)
	T.eq(c.army_upkeep(a.id), c.upkeep(beast), "the army's upkeep is the faction's")
	var hero := c.hero_upkeep(a)
	T.eq(c.upkeep(beast), hero, "only a hero is paid for")


func test_a_burnt_town_is_told() -> void:
	var c := _horde()
	var beast := _beast(c)
	c.take_news(beast)
	c._burn(_foe_town(c, beast), beast)
	var news := c.take_news(beast)
	T.ok(str(news).contains("is burnt") and str(news).contains("%d meat" % CampaignData.BURN_MEAT), "what burning gave: %s" % [news])


## Owner note 30: raiding reaches 5 cells, so the areas of two towns overlap: the nearest town is the one raided. The Cult's own land and a
## besieger's supply keep their own, shorter reach.
func test_the_nearest_town_is_raided() -> void:
	var c := _horde()
	var beast := _beast(c)
	var foes: Array[int] = []
	for i in c.state.cities.size():
		if c.state.cities[i].owner != beast and not c.state.cities[i].get("ruin", false):
			foes.append(i)
	var first: Dictionary = c.state.cities[foes[0]]
	var second: Dictionary = c.state.cities[foes[1]]
	second.cell = first.cell + Vector2i(6, 0)
	T.eq(c.foe_town_near(first.cell + Vector2i(4, 0), beast), foes[1], "4 cells from the first, 2 from the second")
	T.eq(c.foe_town_near(first.cell + Vector2i(2, 0), beast), foes[0], "and the other way round")
	T.eq(CampaignData.RAID_REACH, 5, "the raiding reach")
	T.eq(CampaignData.LAND_REACH, 3, "own land keeps its reach")
