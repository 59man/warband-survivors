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
	# a march breaks the camp
	a.points = CampaignData.ARMY_POINTS
	c.move_army(a.id, a.cell)
	T.eq(c.camp_of(a.id).encamped, false, "a march breaks the camp")


# ---- recruit in a camp: only encamped, and only at a standing building ----

func test_recruit_in_camp_needs_encamped_and_building() -> void:
	var c := _horde()
	var beast := _beast(c)
	var a := _army(c, beast)
	c.state.factions[beast].gold = 100000
	T.eq(c.can_recruit_camp(a.id, "brute"), "Not encamped", "an army must encamp first")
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


# ---- the Humans are unchanged: their armies carry no camp ----

func test_humans_unchanged() -> void:
	var c := Campaign.from_state(Campaign.generated(7, "small", "humans", 3))
	for a: Dictionary in c.state.armies:
		T.eq(a.camp, { }, "no Humans army carries a camp")
	for i in c.state.factions.size():
		T.ok(not c.is_horde(i), "no faction of a Humans campaign is a horde")
	T.ok(c.state.armies.size() > 0, "the campaign has armies")
