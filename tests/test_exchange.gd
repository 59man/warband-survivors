extends RefCounted
## Phase 9 Part 2 Task 2: regiments move between two own armies standing side by side or in one town.
## `can_exchange(a, b)` is "" when allowed and a reason otherwise; `exchange(a, rid, b)` moves the regiment,
## keeps its id, returns false and changes nothing when not allowed.

const CELL := Vector2i(10, 10) # open land, no town there

func _campaign() -> Campaign:
	return Campaign.create(1)

## Adds one army of `faction` at `cell` and returns its id.
func _army(c: Campaign, faction: int, cell: Vector2i, units: Dictionary) -> int:
	c.state.add_army({ faction = faction, cell = cell, units = units, hero = "hero" })
	return c.state.armies[-1].id

## The regiment of army `id` with id `rid`, or { }.
func _regiment(c: Campaign, id: int, rid: int) -> Dictionary:
	for r: Dictionary in c.state.armies[c.army_index(id)].regiments:
		if r.id == rid:
			return r
	return { }

func _ids(regs: Array) -> Array[int]:
	var out: Array[int] = []
	for r: Dictionary in regs:
		out.append(r.id)
	return out

func test_can_exchange_side_by_side() -> void:
	var c := _campaign()
	var a := _army(c, 0, CELL, { spearman = 60 })
	var b := _army(c, 0, CELL + Vector2i(1, 0), { recruit = 60 })
	T.eq(c.can_exchange(a, b), "", "two own armies on neighbouring cells may exchange")
	T.eq(c.can_exchange(b, a), "", "either way")


func test_can_exchange_in_one_town() -> void:
	var c := _campaign()
	var home: Vector2i = c.state.cities[0].cell
	var a: int = c.state.armies[0].id # already at Harrowgate
	var b := _army(c, 0, home, { spearman = 60 })
	T.eq(c.can_exchange(a, b), "", "two own armies in one town may exchange")


func test_can_exchange_other_faction() -> void:
	var c := _campaign()
	var a := _army(c, 0, CELL, { spearman = 60 })
	var b := _army(c, 1, CELL + Vector2i(1, 0), { swarm = 60 })
	T.eq(c.can_exchange(a, b), "Different factions", "other faction: refused")


func test_can_exchange_two_cells_apart() -> void:
	var c := _campaign()
	var a := _army(c, 0, CELL, { spearman = 60 })
	var b := _army(c, 0, CELL + Vector2i(2, 0), { recruit = 60 })
	T.eq(c.can_exchange(a, b), "Too far apart", "two cells apart: refused")


func test_can_exchange_target_full() -> void:
	var c := _campaign()
	var a := _army(c, 0, CELL, { spearman = 60 })
	var b := _army(c, 0, CELL + Vector2i(1, 0), { })
	var regs: Array = []
	for _i in CampaignData.ARMY_CAP:
		regs.append({ id = c.state.next_regiment, key = "recruit", men = 1 })
		c.state.next_regiment += 1
	c.state.armies[c.army_index(b)].regiments = regs
	T.eq(c.can_exchange(a, b), "The other army is full", "target at ARMY_CAP: refused")


func test_can_exchange_giver_wounded() -> void:
	var c := _campaign()
	var a := _army(c, 0, CELL, { spearman = 60 })
	var b := _army(c, 0, CELL + Vector2i(1, 0), { recruit = 60 })
	c.state.armies[c.army_index(a)].champion.wounded = 3
	T.eq(c.can_exchange(a, b), "The giver's hero is wounded", "wounded giver: refused")
	T.eq(c.can_exchange(b, a), "", "a wounded army may still receive")


func test_exchange_moves_regiment() -> void:
	var c := _campaign()
	var a := _army(c, 0, CELL, { spearman = 60, recruit = 60 })
	var b := _army(c, 0, CELL + Vector2i(1, 0), { archer = 40 })
	var regs_a: Array = c.state.armies[c.army_index(a)].regiments
	var before_a: int = regs_a.size()
	var rid: int = regs_a[0].id
	var before_b: int = c.state.armies[c.army_index(b)].regiments.size()
	T.ok(c.exchange(a, rid, b), "the regiment moves")
	var A := c.state.armies[c.army_index(a)]
	var B := c.state.armies[c.army_index(b)]
	T.eq(_regiment(c, a, rid), { }, "it left a")
	T.eq(_regiment(c, b, rid), { id = rid, key = "spearman", men = 60 }, "id and men kept in b")
	T.eq(B.regiments.size(), before_b + 1, "one regiment more in b")
	T.eq(A.regiments.size(), before_a - 1, "a lost exactly one regiment")


func test_exchange_refused_changes_nothing() -> void:
	var c := _campaign()
	var a := _army(c, 0, CELL, { spearman = 60 })
	var b := _army(c, 1, CELL + Vector2i(1, 0), { swarm = 60 })
	var before_a: Array = c.state.armies[c.army_index(a)].regiments.duplicate()
	var before_b: Array = c.state.armies[c.army_index(b)].regiments.duplicate()
	T.ok(not c.exchange(a, before_a[0].id, b), "other faction: false")
	T.eq(c.state.armies[c.army_index(a)].regiments, before_a, "a unchanged")
	T.eq(c.state.armies[c.army_index(b)].regiments, before_b, "b unchanged")


func test_exchange_unknown_id() -> void:
	var c := _campaign()
	var a := _army(c, 0, CELL, { spearman = 60 })
	var b := _army(c, 0, CELL + Vector2i(1, 0), { recruit = 60 })
	T.ok(not c.exchange(a, 99999, b), "unknown regiment id: false")


func test_exchange_full_target_refused() -> void:
	var c := _campaign()
	var a := _army(c, 0, CELL, { spearman = 60 })
	var b := _army(c, 0, CELL + Vector2i(1, 0), { })
	var regs: Array = []
	for _i in CampaignData.ARMY_CAP:
		regs.append({ id = c.state.next_regiment, key = "recruit", men = 1 })
		c.state.next_regiment += 1
	c.state.armies[c.army_index(b)].regiments = regs
	var rid: int = c.state.armies[c.army_index(a)].regiments[0].id
	var before_a: Array = c.state.armies[c.army_index(a)].regiments.duplicate()
	T.ok(not c.exchange(a, rid, b), "full target: false")
	T.eq(c.state.armies[c.army_index(a)].regiments, before_a, "nothing moves")


func test_exchange_last_regiment() -> void:
	var c := _campaign()
	var a := _army(c, 0, CELL, { spearman = 60 })
	var b := _army(c, 0, CELL + Vector2i(1, 0), { recruit = 60 })
	var rid: int = c.state.armies[c.army_index(a)].regiments[0].id
	var champ: Dictionary = c.state.armies[c.army_index(a)].champion.duplicate()
	T.ok(c.exchange(a, rid, b), "the last regiment moves")
	var A := c.state.armies[c.army_index(a)]
	T.eq(A.regiments.size(), 0, "a has no troops")
	T.eq(A.champion, champ, "a keeps its hero")
	var B := c.state.armies[c.army_index(b)]
	T.eq(B.regiments.size(), 2, "b holds both regiments now")


## An army cannot exchange with itself.
func test_same_army_refused() -> void:
	var c := Campaign.create(1)
	var id: int = c.state.armies[0].id
	T.ok(c.can_exchange(id, id) != "", "the same army is refused")
