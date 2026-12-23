extends RefCounted
## Phase 4 Task 9, Ruling 11: the barracks hires infantry, the range ranged troops, the stable cavalry. Each hired unit
## has `recruit = { building, level }` in GameData.UNITS; promotion still needs barracks level 2.
## Harrowgate (city 0) is the Humans', Vellmoor (city 2) the Dead's.

const DIR := "user://test_recruit_saves"


func setup() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)


## A rich campaign: every named building stands in both test cities at keep 3 (the Dead's keep 3 binds 200 men a city),
## and both factions are rich. The Dead start with no men and plenty of bones, so their binding cap leaves room for what
## a test hires (their own bones and binding are tested in tests/test_bones.gd).
func _rich(buildings: Dictionary) -> Campaign:
	var c := Campaign.create(1)
	c.state.cities[0].buildings = { keep = 3 }.merged(buildings)
	c.state.cities[2].buildings = { keep = 3 }.merged(buildings)
	c.state.factions[0].gold = 100000
	c.state.factions[1].gold = 100000
	c.state.factions[1].bones = 100000
	for city in c.state.cities.size():
		if c.state.cities[city].owner == 1:
			_garrison(c, city, { })
	return c


## Sets `city`'s whole garrison from unit counts (phase E: they become regiments).
func _garrison(c: Campaign, city: int, counts: Dictionary) -> void:
	c.state.cities[city].garrison_regiments = c.state.new_regiments(counts)


## The men per key of a regiment list.
func _counts(regs: Array) -> Dictionary:
	return Regiments.counts(regs)


func test_every_hired_unit_names_its_building() -> void:
	for f in GameData.FACTIONS:
		var set := CampaignData.buildings_of(f) # the faction's own set: the Beasts hire at their camp buildings (phase 8 Part 3)
		for tier: Array in GameData.FACTIONS[f].recruits:
			for k: String in tier:
				var r: Dictionary = GameData.UNITS[k].get("recruit", { })
				T.ok(set.has(r.get("building", "")), k + " has a building")
				T.ok(
					r.get("level", 0) <= set[r.building].levels.size(),
					k + " level exists",
				)


func test_the_class_building_recruits_the_class() -> void:
	var c := _rich({ })
	T.eq(c.can_recruit(0, "recruit"), "Needs barracks level 1", "infantry: barracks")
	T.eq(c.can_recruit(0, "hunter"), "Needs range level 1", "ranged: range")
	T.eq(c.can_recruit(2, "charger"), "Needs stable level 2", "cavalry: stable")
	c = _rich({ barracks = 2 })
	T.eq(c.can_recruit(0, "hunter"), "Needs range level 1", "barracks does not hire ranged troops")
	T.eq(c.can_recruit(2, "shooter"), "Needs range level 1", "nor the Dead's")
	T.eq(c.can_recruit(2, "charger"), "Needs stable level 2", "nor cavalry")
	T.eq(c.can_recruit(0, "squire"), "Needs stable level 2", "barracks 2 does not hire the squire")
	c = _rich({ range = 1, stable = 1 })
	T.eq(c.can_recruit(0, "hunter"), "", "range 1: the hunter")
	T.eq(c.can_recruit(2, "shooter"), "", "range 1: the shooter")
	T.eq(c.can_recruit(2, "charger"), "Needs stable level 2", "stable 1 is not enough")
	T.eq(c.can_recruit(2, "swarm"), "Needs barracks level 1", "the range does not hire infantry")
	c = _rich({ stable = 2 })
	T.eq(c.can_recruit(2, "charger"), "", "stable 2: the charger")
	T.ok(c.recruit(2, "charger"), "and it is hired")


func test_same_sets_at_equivalent_buildings() -> void:
	# a city that had barracks level n now needs barracks, range and stable at n, so every troop of before is open
	for f in [0, 1]:
		var c := _rich({ barracks = 2, range = 1, stable = 2, sanctum = 2, workshop = 2 })
		var ci := 0 if f == 0 else 2
		for tier: Array in GameData.FACTIONS[c.state.factions[f].key].recruits:
			for k: String in tier:
				T.eq(c.can_recruit(ci, k), "", k + " open")


func test_promotion_needs_barracks_two() -> void:
	var c := _rich({ barracks = 1, range = 2, stable = 2 })
	_garrison(c, 0, { recruit = 20 })
	var rid: int = c.state.cities[0].garrison_regiments[0].id
	T.ok(not c.promote(0, rid), "range and stable do not promote")
	c.state.cities[0].buildings.barracks = 2
	T.ok(c.promote(0, rid), "barracks 2 does")


## A version 3 file as SaveGame.save writes it (to_dict minus the army champion), barracks 2 and no range or stable.
func test_old_save_keeps_its_troops() -> void:
	var c := Campaign.create(1)
	c.state.cities[0].buildings = { keep = 2, barracks = 2, market = 1, wall = 1 }
	_garrison(c, 0, { recruit = 60, hunter = 40, squire = 20 })
	var d := c.state.to_dict()
	for a: Dictionary in d.armies:
		a.erase("champion") # a shape from before phase D Part 2: from_dict gives it a champion again
	var path := DIR.path_join("slot1.save")
	T.eq(
		SaveGame.write_file(path, 3, { version = 3, saved_at = 1.0, turn = 1, state = d }),
		OK,
		"written",
	)
	T.eq(SaveGame.load_slot("slot1", DIR).error, "old_version", "a file from before the living map is refused")
	var back := CampaignState.from_dict(d)
	T.eq(_counts(back.cities[0].garrison_regiments), _counts(c.state.cities[0].garrison_regiments), "garrison unchanged")
	T.eq(back.cities[0].buildings, c.state.cities[0].buildings, "buildings unchanged")
	for i in c.state.armies.size():
		T.eq(Regiments.counts(back.armies[i].regiments), Regiments.counts(c.state.armies[i].regiments), "army %d unchanged" % i)
	var g := Campaign.from_state(back)
	T.eq(g.can_recruit(0, "hunter"), "Needs range level 1", "it must build a range to hire more")
	T.eq(g.can_recruit(0, "squire"), "Needs stable level 2", "the squire needs a stable now")


# ---- phase 7 Task 6: sanctum and workshop, batches of 2 and 1, the full lists ----


func test_sanctum_and_workshop_exist_with_their_prices() -> void:
	var s: Dictionary = CampaignData.BUILDINGS.sanctum
	T.eq(s.levels.size(), 2, "sanctum: two levels")
	T.eq([s.levels[0].cost, s.levels[0].turns, s.levels[1].cost, s.levels[1].turns], [250, 3, 450, 4], "sanctum 250/3, 450/4")
	var w: Dictionary = CampaignData.BUILDINGS.workshop
	T.eq(w.levels.size(), 2, "workshop: two levels")
	T.eq([w.levels[0].cost, w.levels[0].turns, w.levels[1].cost, w.levels[1].turns], [200, 3, 400, 3], "workshop 200/3, 400/3")
	T.ok(CampaignData.needs_place("sanctum") and CampaignData.needs_place("workshop"), "both stand on a building place")


func test_the_lists_hold_the_rosters_and_every_troop_has_a_building() -> void:
	T.eq(
		GameData.FACTIONS.humans.recruits,
		[["recruit", "hunter"], ["squire"], ["lamp_sister", "chaplain"], ["ram", "mangonel"]],
		"Humans hired lists (the mangonel since Task 14)",
	)
	T.eq(
		GameData.FACTIONS.dead.recruits,
		[["swarm", "shooter"], ["charger"], ["corpse_candle", "rot_cantor"], ["gravedigger", "bone_catapult"]],
		"Dead hired lists (the bone catapult since phase 8 Part 2 Task 3)",
	)
	for k: String in GameData.UNITS: # tier 2 and 3 are never hired
		var hired := false
		for f in GameData.FACTIONS:
			for tier: Array in GameData.FACTIONS[f].recruits:
				hired = hired or k in tier
		T.eq(GameData.UNITS[k].has("recruit"), hired, k + ": a `recruit` field exactly when hired")


func test_sanctum_hires_the_mages_by_level() -> void:
	var c := _rich({ })
	T.eq(c.can_recruit(0, "lamp_sister"), "Needs sanctum level 1", "no sanctum")
	T.eq(c.can_recruit(2, "corpse_candle"), "Needs sanctum level 1", "the Dead too")
	c = _rich({ sanctum = 1 })
	T.eq(c.can_recruit(0, "lamp_sister"), "", "sanctum 1: the Lamp Sister")
	T.eq(c.can_recruit(0, "chaplain"), "Needs sanctum level 2", "chaplain needs 2")
	T.eq(c.can_recruit(2, "corpse_candle"), "", "sanctum 1: the Corpse-Candle")
	T.eq(c.can_recruit(2, "rot_cantor"), "Needs sanctum level 2", "rot cantor needs 2")
	c = _rich({ sanctum = 2 })
	T.eq(c.can_recruit(0, "chaplain"), "", "sanctum 2: the chaplain")
	T.eq(c.can_recruit(2, "rot_cantor"), "", "and the Rot Cantor")
	T.eq(c.can_recruit(0, "ram"), "Needs siege workshop level 1", "the sanctum builds no rams")
	var gold: int = c.state.factions[0].gold
	var size := Regiments.size_of("lamp_sister")
	T.ok(c.recruit(0, "lamp_sister"), "hired")
	T.eq(_counts(c.state.cities[0].garrison_regiments).get("lamp_sister", 0), size, "one whole regiment of %d (was a batch of 2)" % size)
	T.eq(gold - c.state.factions[0].gold, GameData.UNITS.lamp_sister.cost * size, "cost x size (was 2 x 60 g)")
	gold = c.state.factions[1].gold
	size = Regiments.size_of("rot_cantor")
	T.ok(c.recruit(2, "rot_cantor"), "the Dead hire too")
	T.eq(_counts(c.state.cities[2].garrison_regiments).get("rot_cantor", 0), size, "one whole regiment of %d (was a batch of 2)" % size)
	T.eq(gold - c.state.factions[1].gold, GameData.UNITS.rot_cantor.cost * size, "cost x size (was 2 x 80 g)")


func test_workshop_hires_rams_one_at_a_time_and_sappers_by_ten() -> void:
	var c := _rich({ })
	T.eq(c.can_recruit(0, "ram"), "Needs siege workshop level 1", "no workshop")
	T.eq(c.can_recruit(2, "gravedigger"), "Needs siege workshop level 1", "the Dead's")
	c = _rich({ workshop = 1 })
	T.eq(c.can_recruit(0, "ram"), "", "workshop 1: the ram")
	T.eq(c.can_recruit(2, "gravedigger"), "", "workshop 1: the Gravedigger")
	T.eq(c.can_recruit(2, "ram"), "Not available here", "the Dead have no ram")
	var gold: int = c.state.factions[0].gold
	var size := Regiments.size_of("ram")
	T.ok(c.recruit(0, "ram"), "ram hired")
	T.eq(_counts(c.state.cities[0].garrison_regiments).get("ram", 0), size, "one whole engine regiment of %d (was a batch of 1)" % size)
	T.eq(gold - c.state.factions[0].gold, GameData.UNITS.ram.cost * size, "cost x size (was 150 g)")
	gold = c.state.factions[1].gold
	size = Regiments.size_of("gravedigger")
	T.ok(c.recruit(2, "gravedigger"), "diggers hired")
	T.eq(_counts(c.state.cities[2].garrison_regiments).get("gravedigger", 0), size, "one whole sapper regiment of %d (was a batch of ten)" % size)
	T.eq(gold - c.state.factions[1].gold, GameData.UNITS.gravedigger.cost * size, "cost x size (was 10 x 12 g)")


func test_a_mage_batch_needs_the_gold_of_the_batch() -> void:
	var c := _rich({ sanctum = 1 })
	var price: int = GameData.UNITS.lamp_sister.cost * Regiments.size_of("lamp_sister")
	c.state.factions[0].gold = price - 1
	T.eq(c.can_recruit(0, "lamp_sister"), "Not enough gold", "one gold short of a whole regiment (%d)" % price)
	c.state.factions[0].gold = price
	T.eq(c.can_recruit(0, "lamp_sister"), "", "%d is enough" % price)


## Playtest A (2026-12): a purse too small for a regiment hires tens of it, at the same price a man; less than ten is no.
func test_a_small_purse_hires_part_of_a_regiment() -> void:
	var c := Campaign.create(1)
	var price: int = GameData.UNITS.recruit.cost
	var full := Regiments.size_of("recruit")
	c.state.factions[0].gold = price * full
	T.eq(c.hire_men(0, "recruit"), full, "enough: the whole regiment")
	c.state.factions[0].gold = price * 25
	T.eq(c.hire_men(0, "recruit"), 20, "for 25 men: 20")
	var before: int = c.state.cities[0].garrison_regiments.size()
	T.ok(not c.recruit(0, "recruit"), "a whole one is still too dear")
	T.ok(c.recruit(0, "recruit", 20), "twenty are not")
	T.eq(c.state.factions[0].gold, price * 5, "paid a man")
	T.eq(c.state.cities[0].garrison_regiments.size(), before + 1, "one regiment more")
	T.eq(c.state.cities[0].garrison_regiments[-1].men, 20, "of twenty men")
	T.eq(c.hire_men(0, "recruit"), 0, "for five: none")
