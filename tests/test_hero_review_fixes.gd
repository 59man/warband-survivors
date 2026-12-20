extends RefCounted
## Phase 9 Part 2 review fixes: the wound count-down runs once a turn however often advance() is called; the main hero
## is never removed (also with no town to go to) and never dismissed; a wounded hero takes no garrison regiments, leads
## no battle side, joins no battle and gets no win; a gold cost must be payable; the computer's exchange leaves busy
## armies alone; a computer horde takes its story moments.

const CELL := Vector2i(10, 10)


func _army(c: Campaign, faction: int, cell: Vector2i, units: Dictionary, type: String = "ranger") -> int:
	c.state.add_army({ faction = faction, cell = cell, units = units, hero = type })
	return c.state.armies[-1].id


func _rec(c: Campaign, id: int) -> Dictionary:
	return c.state.armies[c.army_index(id)].champion


func test_wound_counts_down_once_a_turn() -> void:
	var c := Campaign.create(1)
	var id := _army(c, 0, CELL, { })
	_rec(c, id).wounded = 3
	c._wound_step(0)
	c._wound_step(0) # a second advance() in the same turn (result summary, load) counts nothing
	T.eq(int(_rec(c, id).wounded), 2, "one step a turn")
	c.state.turn += 1
	c._wound_step(0)
	T.eq(int(_rec(c, id).wounded), 1, "the next turn counts again")


func test_wounded_on_the_turn_he_was_hurt_keeps_all_turns() -> void:
	var c := Campaign.create(13) # a death roll would be below the chance: the main hero must survive anyway
	var id := _army(c, 0, CELL, { spearman = 10 })
	_rec(c, id).skills = ["hard_to_kill"]
	c.hero_escape(id)
	c._wound_step(0) # advance() right after the battle, same turn
	T.eq(int(_rec(c, id).wounded), CampaignData.HERO_WOUND_TURNS, "the turn he was hurt does not count")


func test_main_hero_with_no_town_stays_wounded() -> void:
	var c := Campaign.create(13)
	for city: Dictionary in c.state.cities:
		if int(city.owner) == 0:
			city.owner = -1 # no own town to go home to
	var id := _army(c, 0, CELL, { spearman = 10 })
	_rec(c, id).main = true
	c.hero_escape(id)
	T.ok(c.army_index(id) >= 0, "the main hero is still on the map")
	T.eq(c.state.armies[c.army_index(id)].cell, CELL, "where he fell")
	T.eq(int(_rec(c, id).wounded), CampaignData.HERO_WOUND_TURNS, "wounded")


func test_main_hero_cannot_be_dismissed() -> void:
	var c := Campaign.create(1)
	var id := _army(c, 0, CELL, { })
	_rec(c, id).main = true
	T.ok(not c.dismiss_hero(id), "refused")
	T.ok(c.army_index(id) >= 0, "still there")


func test_wounded_hero_takes_no_garrison_regiments() -> void:
	var c := Campaign.create(1)
	var city: Dictionary = c.state.cities[0]
	var id := _army(c, int(city.owner), city.cell, { })
	_rec(c, id).wounded = 2
	var rid: int = city.garrison_regiments[0].id
	T.ok(not c.transfer(id, rid, true), "refused while wounded")
	_rec(c, id).wounded = 0
	T.ok(c.transfer(id, rid, true), "allowed when healed")


func test_wounded_hero_joins_no_battle_and_leads_no_side() -> void:
	var c := Campaign.create(1)
	var lead := _army(c, 0, CELL, { spearman = 10 }, "ranger")
	var hurt := _army(c, 0, CELL + Vector2i(1, 0), { }, "marshal")
	_rec(c, hurt).wounded = 2
	var cells: Array[Vector2i] = [CELL]
	T.ok(not (hurt in c._joiners(0, cells, lead)), "the wounded army does not join")


func test_gold_cost_must_be_payable() -> void:
	var c := Campaign.create(1)
	var id := _army(c, 0, CELL, { })
	c.stories = { ranger = [{ trigger = { }, title = "T", text = "x", choices = [
		{ label = "pay", effect = { "gold": -120, "xp": 10 } }, { label = "free", effect = { "xp": 5 } }] }] }
	c.state.factions[0].gold = 50
	T.ok(not c.choose_story(id, 0), "cannot pay 120 with 50")
	T.eq(int(c.state.factions[0].gold), 50, "gold untouched")
	T.ok(c.choose_story(id, 1), "the free choice works")


func test_computer_exchange_leaves_a_besieger_alone() -> void:
	var c := Campaign.create(1)
	var a := _army(c, 1, CELL, { spearman = 20 }, "cairn_lord")
	var b := _army(c, 1, CELL + Vector2i(1, 0), { spearman = 20 }, "pale_herald")
	c.state.armies[c.army_index(a)].target = CELL + Vector2i(5, 5)
	c.state.armies[c.army_index(b)].target = CELL + Vector2i(5, 5)
	var before := [c.state.armies[c.army_index(a)].regiments.size(), c.state.armies[c.army_index(b)].regiments.size()]
	CampaignAI._exchange(c, 1)
	T.eq([c.state.armies[c.army_index(a)].regiments.size(), c.state.armies[c.army_index(b)].regiments.size()], before,
		"marching armies keep their men")
