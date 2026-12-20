extends RefCounted
## Phase 9 Part 2 Task 7: the computer exchanges regiments between its own armies side by side (the weaker's regiments
## move to the one with the better hero until it is full), picks the due story with the higher Heroes.value gain, and
## leaves a wounded army put.

const CELL := Vector2i(10, 10)


## A fresh campaign with no armies.
func _empty() -> Campaign:
	var c := Campaign.create(1)
	c.state.armies.clear()
	return c


## Adds one army of `faction` at `cell` with `units` and a level-1 hero of `type`, returns its id.
func _army(c: Campaign, faction: int, cell: Vector2i, units: Dictionary, type: String = "hero") -> int:
	c.state.add_army({ faction = faction, cell = cell, units = units, hero = type })
	return c.state.armies[-1].id


## The champion record of army `id`.
func _rec(c: Campaign, id: int) -> Dictionary:
	return c.state.armies[c.army_index(id)].champion


## `n` full recruit regiments on army `id`.
func _regiments(c: Campaign, id: int, n: int) -> void:
	var regs: Array[Dictionary] = c.state.armies[c.army_index(id)].regiments
	for _i in range(n):
		regs.append_array(c.state.new_regiments({ recruit = 40 }))


func test_weaker_moves_to_stronger_until_full() -> void:
	var c := _empty()
	var a := _army(c, 0, CELL, { recruit = 40 })
	_regiments(c, a, 1) # A has 2 regiments, a bare hero worth 0
	var b := _army(c, 0, CELL + Vector2i(1, 0), { recruit = 40 })
	_regiments(c, b, 18) # B has 19 regiments, an axe-wielding hero worth 350
	_rec(c, b).gear = { weapon = "oathbreaker_axe" }
	T.eq(Heroes.value(_rec(c, a)), 0.0, "setup: A is the weaker hero")
	T.ok(Heroes.value(_rec(c, b)) > Heroes.value(_rec(c, a)), "setup: B is stronger")
	T.eq(c.state.armies[c.army_index(b)].regiments.size(), 19, "setup: B one short of the cap")
	CampaignAI._exchange(c, 0)
	T.eq(c.state.armies[c.army_index(b)].regiments.size(), CampaignData.ARMY_CAP, "B is filled to the cap")
	T.eq(c.state.armies[c.army_index(a)].regiments.size(), 1, "A gave one regiment")


func test_weaker_moves_to_stronger() -> void:
	var c := _empty()
	var a := _army(c, 0, CELL, { recruit = 40 })
	_regiments(c, a, 2) # A has 3 regiments, bare hero worth 0
	var b := _army(c, 0, CELL + Vector2i(1, 0), { recruit = 40 })
	_rec(c, b).gear = { weapon = "rusted_falchion" } # B worth 100
	T.ok(Heroes.value(_rec(c, b)) > Heroes.value(_rec(c, a)), "setup: B is stronger")
	CampaignAI._exchange(c, 0)
	T.eq(c.state.armies[c.army_index(b)].regiments.size(), 4, "B took A's regiments")
	T.eq(c.state.armies[c.army_index(a)].regiments.size(), 0, "A is empty")


func test_wounded_stays_put() -> void:
	var c := _empty()
	var a := _army(c, 0, CELL, { recruit = 40 })
	_regiments(c, a, 1) # A has 2 regiments, bare hero worth 0, and is wounded
	_rec(c, a).wounded = CampaignData.HERO_WOUND_TURNS
	var b := _army(c, 0, CELL + Vector2i(1, 0), { recruit = 40 })
	_rec(c, b).gear = { weapon = "oathbreaker_axe" } # B is stronger but cannot take from a wounded giver
	T.eq(c.can_exchange(a, b), "The giver's hero is wounded", "refuses to take from the wounded")
	CampaignAI._exchange(c, 0)
	T.eq(c.state.armies[c.army_index(a)].regiments.size(), 2, "A keeps its regiments")
	T.eq(c.state.armies[c.army_index(b)].regiments.size(), 1, "B keeps its regiments")


func test_story_picks_higher_value_gain() -> void:
	var c := _empty()
	var a := _army(c, 0, CELL, { })
	var rec := _rec(c, a)
	c.stories = {
		hero = [
			{
				trigger = { },
				title = "T",
				text = "x",
				choices = [
					{ label = "item", effect = { item = "rusted_falchion" } }, # worth 100
					{ label = "xp", effect = { xp = 1000 } }, # worth about 600 in levels
				],
			},
		],
	}
	T.ok(not c.story_due(a).is_empty(), "setup: the moment is due")
	CampaignAI._choose_stories(c, 0)
	T.eq(int(rec.story), 1, "the moment was taken")
	T.ok(int(rec.xp) >= 1000 and int(rec.level) >= 2, "the higher-value xp choice was picked: %d xp, level %d" % [rec.xp, rec.level])


func test_story_not_chosen_when_not_due() -> void:
	var c := _empty()
	var a := _army(c, 0, CELL, { })
	var rec := _rec(c, a)
	rec.story = 99 # all moments done
	c.stories = {
		hero = [
			{ trigger = { }, title = "T", text = "x", choices = [{ label = "x", effect = { xp = 1000 } }] },
		],
	}
	T.eq(c.story_due(a), { }, "no moment due: story used up")
	CampaignAI._choose_stories(c, 0)
	T.eq(int(rec.story), 99, "nothing was taken")
	T.eq(int(rec.xp), 0, "no xp was gained")


## A trait against a trait: the computer takes the one with the better gain for its cost, not always the first.
func test_story_weighs_traits() -> void:
	var c := _empty()
	var a := _army(c, 0, CELL, { })
	var rec := _rec(c, a)
	c.stories = {
		hero = [
			{
				trigger = { },
				title = "T",
				text = "x",
				choices = [
					{ label = "weak", effect = { "trait": { army_dmg = 0.05, army_morale = -0.1 } } },
					{ label = "strong", effect = { "trait": { army_dmg = 0.1, upkeep = -0.02 } } },
				],
			},
		],
	}
	CampaignAI._choose_stories(c, 0)
	T.eq(rec.traits.size(), 1, "a trait was taken")
	T.ok(is_equal_approx(float(rec.traits[0].get("army_dmg", 0.0)), 0.1), "the second, better choice: %s" % [rec.traits])
