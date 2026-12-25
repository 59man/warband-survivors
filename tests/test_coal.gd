extends RefCounted
## The Sun-Forged Crown's coal (owner note 72): mines give it, machines cost it and burn it on the march; short of it their army
## marches at half speed. No other faction has any.


func _crown() -> Campaign:
	return Campaign.from_state(Campaign.generated(1, "small", "crown", 2))


func _home(c: Campaign) -> Dictionary:
	for ct: Dictionary in c.state.cities:
		if ct.owner == 0:
			return ct
	return { }


func test_a_machine_costs_coal_beside_its_gold() -> void:
	var c := _crown()
	var home := c.state.cities.find(_home(c))
	c.state.cities[home].buildings.workshop = 1
	c.state.factions[0].gold = 9999
	T.eq(c.coal(0), CampaignData.START_COAL, "it starts with some")
	c.state.factions[0].coal = GameData.UNITS.ribauldequin.coal + 5
	T.eq(c.can_recruit(home, "ribauldequin"), "", "enough for one")
	T.ok(c.recruit(home, "ribauldequin"), "hired")
	T.eq(c.coal(0), 5, "its coal is spent")
	T.eq(c.can_recruit(home, "ribauldequin"), "Not enough coal", "none for a second")
	T.eq(c.can_recruit(home, "pikeman"), "", "men need none")


func test_machines_burn_coal_only_on_the_march_and_crawl_without() -> void:
	var c := _crown()
	var a: Dictionary = c.state.armies.filter(func(x: Dictionary) -> bool: return x.faction == 0)[0]
	var burn: int = GameData.UNITS.ribauldequin.burn
	T.eq(c.coal_need(0), burn, "one cart in the army")
	var gives := c.coal_income(0)
	T.eq(gives, CampaignData.building("crown", "coal_mine").coal_income[1], "a level 1 mine at home")
	var full := c.army_points(a)
	c.state.factions[0].coal = 50
	a.points = full
	c._coal_round(0)
	T.eq(c.coal(0), 50 + gives, "a standing army burns none")
	a.points = full - 1.0
	c._coal_round(0)
	T.eq(c.coal(0), 50 + 2 * gives - burn, "a marching one burns its share")
	c.state.factions[0].coal = burn - 1
	T.near(c.army_points(a), full * 0.5, 0.001, "half speed without coal")
	a.regiments = a.regiments.filter(func(g: Dictionary) -> bool: return g.key != "ribauldequin")
	T.near(c.army_points(a), full, 0.001, "men alone march as ever")


func test_no_other_faction_has_coal() -> void:
	var c := Campaign.create(1)
	T.eq(c.coal(0) + c.coal_income(0) + c.coal_price(0, "ribauldequin", 3), 0, "the Humans")
	T.ok(not c.short_of_coal(0), "never short of it")


func test_an_old_save_has_none() -> void:
	var c := _crown()
	var d := c.state.to_dict()
	for f: Dictionary in d.factions:
		f.erase("coal")
	T.eq(int(CampaignState.from_dict(d).factions[0].coal), 0, "filled with 0")
