extends RefCounted
## Phase E Task 14, Ruling 11: a regiment below full in an own city where its key is hired refills a quarter of full a
## round, at the hire price per man, and two regiments of one key in the same place merge. Harrowgate (city 0) is the
## Humans' (faction 0) and hires recruits with its barracks.

const SIZE := 60 # Regiments.size_of("recruit")


func _camp(gold := 100000) -> Campaign:
	var c := Campaign.create(1)
	c.state.armies[0].regiments.clear() # only what a test puts in
	c.state.cities[0].garrison_regiments.clear()
	c.state.cities[0].buildings = { keep = 1, barracks = 1 }
	c.state.factions[0].gold = gold
	return c


## A fresh regiment of `key` with `men` in city 0's garrison.
func _garrison(c: Campaign, city: int, key: String, men: int) -> Dictionary:
	c.state.cities[city].garrison_regiments = c.state.new_regiments({ key: men })
	return c.state.cities[city].garrison_regiments[0]


## A fresh regiment of `key` with `men` added to army 0.
func _to_army(c: Campaign, key: String, men: int) -> Dictionary:
	var reg: Dictionary = c.state.new_regiments({ key: men })[0]
	c.state.armies[0].regiments.append(reg)
	return reg


func _find(regs: Array, rid: int) -> Dictionary:
	for r: Dictionary in regs:
		if r.id == rid:
			return r
	return { }


func test_refill_in_own_city() -> void:
	var c := _camp()
	T.eq(Regiments.size_of("recruit"), SIZE, "the test key is a 60-man regiment")
	var reg := _garrison(c, 0, "recruit", 30)
	var gold: int = c.state.factions[0].gold
	c.refill(0)
	T.eq(reg.men, 45, "30 of 60 gains a quarter of full")
	T.eq(gold - c.state.factions[0].gold, 15 * GameData.UNITS.recruit.cost, "pays the hire price per man")


func test_no_refill_without_building() -> void:
	var c := _camp()
	c.state.cities[0].buildings = { keep = 1 } # no barracks
	var reg := _garrison(c, 0, "recruit", 30)
	var gold: int = c.state.factions[0].gold
	c.refill(0)
	T.eq(reg.men, 30, "no hiring building: no men")
	T.eq(c.state.factions[0].gold, gold, "and no gold paid")


func test_no_refill_without_gold() -> void:
	var c := _camp(0)
	var reg := _garrison(c, 0, "recruit", 30)
	c.refill(0)
	T.eq(reg.men, 30, "no gold: no men")
	T.eq(c.state.factions[0].gold, 0, "gold stays at 0")


func test_no_refill_under_siege() -> void:
	var c := _camp()
	var reg := _garrison(c, 0, "recruit", 30)
	var gold: int = c.state.factions[0].gold
	c.state.cities[0].siege = { faction = 1, armies = [1], turns = 0, ladder_points = 0.0, men = 100 } # as Campaign starts one
	c.refill(0)
	T.eq(reg.men, 30, "a besieged garrison gets no men")
	T.eq(c.state.factions[0].gold, gold, "and pays nothing")


func test_merge_tops_up() -> void:
	var c := _camp()
	var a := _to_army(c, "recruit", 50)
	var b := _to_army(c, "recruit", 30)
	T.ok(c.merge(a.id, b.id), "50 and 30 merge")
	T.eq(a.men, SIZE, "a is filled to 60")
	T.eq(b.men, 20, "the rest stays in b")
	T.eq(c.state.armies[0].regiments.size(), 2, "b is not empty")
	var d := _camp()
	var x := _to_army(d, "recruit", 40)
	var y := _to_army(d, "recruit", 10)
	T.ok(d.merge(x.id, y.id), "40 and 10 merge")
	T.eq(x.men, 50, "50 in a")
	T.eq(_find(d.state.armies[0].regiments, y.id), { }, "b is gone at 0")
	T.eq(d.state.armies[0].regiments.size(), 1, "one regiment left")


func test_merge_needs_same_key_and_place() -> void:
	var c := _camp()
	var a := _to_army(c, "recruit", 50)
	var b := _to_army(c, "hunter", 30)
	T.ok(not c.merge(a.id, b.id), "different keys: false")
	T.eq([a.men, b.men], [50, 30], "nothing changed")
	T.eq(c.state.armies[0].regiments.size(), 2, "both stay")
	T.ok(not c.merge(a.id, a.id), "the same id: false")
	var d := _camp()
	var p := _to_army(d, "recruit", 50)
	d.add_army(0, 0, { recruit = 30 })
	var q: Dictionary = d.state.armies[1].regiments[0]
	T.ok(not d.merge(p.id, q.id), "same key, different armies: false")
	T.eq([p.men, q.men], [50, 30], "nothing changed")
	T.eq(d.state.armies[0].regiments.size(), 1, "the first army keeps its one")
	T.eq(d.state.armies[1].regiments.size(), 1, "the second keeps its one")

## Playtest round 2 (2026-12): refilling took the whole income turn after turn; a town can hold it back.
func test_a_town_can_stop_its_refill() -> void:
	var c := _camp()
	var reg := _garrison(c, 0, "recruit", 30)
	var gold: int = c.state.factions[0].gold
	c.state.cities[0].no_refill = true
	c.refill(0)
	T.eq([reg.men, c.state.factions[0].gold], [30, gold], "no man, no gold")
	c.state.cities[0].no_refill = false
	c.refill(0)
	T.eq(reg.men, 45, "and on again")


## Owner note 28: the Beasts hold no towns, so their regiments never filled up. They do in the camp of their own encamped army, by the same rule.
func _beasts() -> Campaign:
	var plan: Array[Dictionary] = [
		{ key = "beasts", controller = "human", hero = "" },
		{ key = "humans", controller = "ai", hero = "" },
	]
	var c := Campaign.from_state(Campaign.setup(1, "small", plan, "normal"))
	c.state.factions[0].gold = 5000
	return c


func test_a_horde_refills_in_its_camp() -> void:
	var c := _beasts()
	var a: Dictionary = c.state.armies.filter(func(x: Dictionary) -> bool: return x.faction == 0)[0]
	var key := ""
	for k: String in GameData.FACTIONS.beasts.recruits[0]:
		key = k
		break
	var full := Regiments.size_of(key)
	a.regiments = c.state.new_regiments({ key: full })
	var reg: Dictionary = a.regiments[0]
	var need: Dictionary = GameData.UNITS[key].recruit
	a.camp.buildings[need.building] = need.level
	reg.men = 1
	a.camp.encamped = false
	c.refill(0)
	T.eq(reg.men, 1, "on the march nobody joins")
	T.eq(c.refill_forecast(0)[reg.id].why, "Encamp to refill", "and the sign says what to do")
	c.encamp(a.id)
	var gold: int = c.state.factions[0].gold
	c.refill(0)
	var gained := ceili(full * CampaignData.REFILL_SHARE)
	T.eq(reg.men, 1 + gained, "a quarter of the regiment joins in the camp")
	T.eq(gold - c.state.factions[0].gold, gained * GameData.UNITS[key].cost, "for the hire price a man")
	a.camp.no_refill = true
	T.eq(c.refill_forecast(0)[reg.id].men, 0, "the camp's own switch holds it back")
	a.camp.no_refill = false
	a.camp.buildings[need.building] = 0
	T.ok(c.refill_forecast(0)[reg.id].why.begins_with("Needs"), "without the building nobody joins")


## The sign and the rule read one plan: what the card says today is what the round brings.
func test_the_sign_says_what_the_round_brings() -> void:
	for gold: int in [100000, 90, 0]:
		var c := _camp(gold)
		var one := _garrison(c, 0, "recruit", 10)
		var two := _to_army(c, "recruit", 59)
		c.state.armies[0].cell = c.state.cities[0].cell
		var signs := c.refill_forecast(0)
		var before := { one.id: one.men, two.id: two.men }
		c._new_round()
		for reg: Dictionary in [one, two]:
			var now: int = reg.men
			T.eq(now - int(before[reg.id]), int(signs[reg.id].men), "%d gold: regiment %d gains what its sign said" % [gold, reg.id])
			T.ok(signs[reg.id].men > 0 or signs[reg.id].why != "", "or it says why not")
	T.eq(UnitCard.refill_words({ men = 15, gold = 45, bones = 0, turns = 3, why = "" }), "Next turn +15 men for 45 gold, full in 3 turns.", "the words")
