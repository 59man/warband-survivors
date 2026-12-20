extends RefCounted
## Phase 9 Part 2 Task 3: wounded and dead heroes.
## A beaten hero is wounded HERO_WOUND_TURNS at the nearest own town; his faction's turn start counts the
## count down; while wounded can_march gives a reason and can_exchange refuses to take regiments from him;
## with the death roll the army is removed and the gear still returned; main and deathless never die;
## the same seed gives the same result.

const CELL := Vector2i(10, 10) # open land, no town there

## A seed whose first randf() (0.062) is below HERO_DEATH_CHANCE, so a beaten non-main, non-deathless hero dies.
const DEATH_SEED := 13
## A seed whose first randf() (0.329) is at or above HERO_DEATH_CHANCE, so a beaten hero is wounded instead.
const WOUND_SEED := 1
## Any seed for the "same seed gives the same result" check.
const SAME_SEED := 7

func _campaign() -> Campaign:
	return Campaign.create(1)

## Adds one army of `faction` at `cell` and returns its id.
func _army(c: Campaign, faction: int, cell: Vector2i, units: Dictionary, type: String = "hero") -> int:
	c.state.add_army({ faction = faction, cell = cell, units = units, hero = type })
	return c.state.armies[-1].id

## The champion record of army `id`.
func _rec(c: Campaign, id: int) -> Dictionary:
	return c.state.armies[c.army_index(id)].champion

func test_beaten_hero_is_wounded() -> void:
	# a deathless hero never dies: he is always wounded HERO_WOUND_TURNS at the nearest own town
	var c := _campaign()
	c.state.cities[0].owner = -1 # Harrowgate is no longer Human's
	c.state.cities[1].owner = 0 # the ruin, the Human's nearest own town
	var id := _army(c, 0, CELL, { spearman = 10 }, "ranger")
	var rec := _rec(c, id)
	rec.gear = { weapon = "rusted_falchion", banner = "torn_standard" }
	rec.skills = ["hard_to_kill"] # deathless = 1
	var gear := c.hero_escape(id)
	var back := c.state.armies[c.army_index(id)]
	T.ok(c.army_index(id) >= 0, "the hero's army is back")
	T.eq(back.cell, c.state.cities[1].cell, "at the nearest own town")
	T.ok(back.regiments.is_empty(), "with no regiments")
	T.eq(back.champion.wounded, CampaignData.HERO_WOUND_TURNS, "wounded HERO_WOUND_TURNS")
	T.eq(back.champion.gear, { }, "his gear is stripped")
	T.eq(gear.size(), 2, "the gear came back")
	T.ok("rusted_falchion" in gear and "torn_standard" in gear, "the worn items: %s" % [gear])


## While wounded > 0 the hero cannot march.
func test_can_march_refuses_while_wounded() -> void:
	var c := _campaign()
	var id := _army(c, 0, CELL, { spearman = 10 }, "ranger")
	T.eq(c.can_march(id), "", "may march when not wounded")
	_rec(c, id).wounded = CampaignData.HERO_WOUND_TURNS
	T.eq(c.can_march(id), "His hero is wounded", "refuses while wounded")
	_rec(c, id).wounded = 0
	T.eq(c.can_march(id), "", "may march again at 0")


## The count-down happens at the start of the hero's faction's turn.
func test_wound_counts_down_at_turn_start() -> void:
	var c := _campaign()
	var id := _army(c, 0, CELL, { spearman = 10 }, "ranger")
	var rec := _rec(c, id)
	rec.wounded = CampaignData.HERO_WOUND_TURNS # 3
	T.eq(c.advance().get("faction", -1), 0, "faction 0's turn")
	T.eq(_rec(c, id).wounded, 2, "counts down at the turn start")
	c.advance()
	T.eq(_rec(c, id).wounded, 2, "a second advance() in the same turn counts nothing")
	for n: int in [1, 0]:
		var turn := int(c.state.turn)
		while int(c.state.turn) == turn or int(c.state.current) != 0: # round the factions to faction 0's next turn
			c.end_turn()
			c.advance()
		T.eq(_rec(c, id).wounded, n, "one step at each of his faction's turns")


## While wounded > 0 can_exchange refuses to take regiments from him (he may still receive).
func test_can_exchange_refuses_wounded_giver() -> void:
	var c := _campaign()
	var a := _army(c, 0, CELL, { spearman = 60, recruit = 60 })
	var b := _army(c, 0, CELL + Vector2i(1, 0), { archer = 40 })
	var rid: int = c.state.armies[c.army_index(a)].regiments[0].id
	_rec(c, a).wounded = CampaignData.HERO_WOUND_TURNS
	T.eq(c.can_exchange(a, b), "The giver's hero is wounded", "refuses to take from a wounded giver")
	T.eq(c.can_exchange(b, a), "", "a wounded army may still receive")
	T.ok(not c.exchange(a, rid, b), "the exchange does nothing")
	T.eq(_regiment(c, a, rid), { id = rid, key = "spearman", men = 60 }, "a still holds the regiment")


## With the death roll the army is removed and the gear still returned.
func test_death_roll_removes_army_and_returns_gear() -> void:
	var c := Campaign.create(DEATH_SEED)
	c.state.cities[1].owner = 0
	var id := _army(c, 0, CELL, { spearman = 10 }, "ranger")
	var rec := _rec(c, id)
	rec.gear = { weapon = "rusted_falchion" }
	var gear := c.hero_escape(id)
	T.eq(c.army_index(id), -1, "the army is removed")
	T.eq(gear, ["rusted_falchion"] as Array[String], "the gear still came back")


## The main hero never dies, only wounds.
func test_main_never_dies() -> void:
	var c := Campaign.create(WOUND_SEED)
	var id := _army(c, 0, CELL, { spearman = 10 }, "ranger")
	var rec := _rec(c, id)
	rec.main = true
	rec.gear = { weapon = "rusted_falchion" }
	var gear := c.hero_escape(id)
	T.ok(c.army_index(id) >= 0, "the main hero's army is not removed")
	T.eq(_rec(c, id).wounded, CampaignData.HERO_WOUND_TURNS, "the main hero is wounded, not dead")
	T.eq(gear, ["rusted_falchion"] as Array[String], "his gear came back")


## A deathless hero never dies.
func test_deathless_never_dies() -> void:
	var c := Campaign.create(WOUND_SEED)
	var id := _army(c, 0, CELL, { spearman = 10 }, "ranger")
	var rec := _rec(c, id)
	rec.skills = ["hard_to_kill"] # deathless = 1
	rec.gear = { weapon = "rusted_falchion" }
	var gear := c.hero_escape(id)
	T.ok(c.army_index(id) >= 0, "the deathless hero's army is not removed")
	T.eq(_rec(c, id).wounded, CampaignData.HERO_WOUND_TURNS, "wounded, not dead")


## The same seed gives the same result (army present or removed together, the same gear back).
func test_same_seed_same_result() -> void:
	var c1 := Campaign.create(SAME_SEED)
	var c2 := Campaign.create(SAME_SEED)
	var id1 := _army(c1, 0, CELL, { spearman = 10 }, "ranger")
	var id2 := _army(c2, 0, CELL, { spearman = 10 }, "ranger")
	_rec(c1, id1).gear = { weapon = "rusted_falchion" }
	_rec(c2, id2).gear = { weapon = "rusted_falchion" }
	var g1 := c1.hero_escape(id1)
	var g2 := c2.hero_escape(id2)
	T.eq(c1.army_index(id1), c2.army_index(id2), "same seed: the army is present or removed together")
	T.eq(g1, g2, "same seed: the same gear comes back")
	if c1.army_index(id1) >= 0:
		T.eq(_rec(c1, id1).wounded, _rec(c2, id2).wounded, "same seed: the same wound count")


## The index of regiment `rid` of army `id`, or { }.
func _regiment(c: Campaign, id: int, rid: int) -> Dictionary:
	for r: Dictionary in c.state.armies[c.army_index(id)].regiments:
		if r.id == rid:
			return r
	return { }
