extends RefCounted
## Phase 4 Task 9, Ruling 11: the barracks hires infantry, the range ranged troops, the stable cavalry. Each hired unit
## has `recruit = { building, level }` in GameData.UNITS; promotion still needs barracks level 2.
## Harrowgate (city 0) is the Humans', Vellmoor (city 2) the Dead's.

const DIR := "user://test_recruit_saves"


func setup() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)


func _rich(buildings: Dictionary) -> Campaign:
	var c := Campaign.create(1)
	c.state.cities[0].buildings = { keep = 3 }.merged(buildings)
	c.state.cities[2].buildings = { keep = 3 }.merged(buildings)
	c.state.factions[0].gold = 100000
	c.state.factions[1].gold = 100000
	return c


func test_every_hired_unit_names_its_building() -> void:
	for f in GameData.FACTIONS:
		for tier: Array in GameData.FACTIONS[f].recruits:
			for k: String in tier:
				var r: Dictionary = GameData.UNITS[k].get("recruit", { })
				T.ok(CampaignData.BUILDINGS.has(r.get("building", "")), k + " has a building")
				T.ok(
					r.get("level", 0) <= CampaignData.BUILDINGS[r.building].levels.size(),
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
		var c := _rich({ barracks = 2, range = 1, stable = 2 })
		var ci := 0 if f == 0 else 2
		for tier: Array in GameData.FACTIONS[c.state.factions[f].key].recruits:
			for k: String in tier:
				T.eq(c.can_recruit(ci, k), "", k + " open")


func test_promotion_needs_barracks_two() -> void:
	var c := _rich({ barracks = 1, range = 2, stable = 2 })
	c.state.cities[0].garrison = { recruit = 20 }
	T.eq(c.promote(0, "recruit", 10), 0, "range and stable do not promote")
	c.state.cities[0].buildings.barracks = 2
	T.eq(c.promote(0, "recruit", 10), 10, "barracks 2 does")


## A version 3 file as SaveGame.save writes it (to_dict minus the army `leader`), barracks 2 and no range or stable.
func test_old_save_keeps_its_troops() -> void:
	var c := Campaign.create(1)
	c.state.cities[0].buildings = { keep = 2, barracks = 2, market = 1, wall = 1 }
	c.state.cities[0].garrison = { recruit = 60, hunter = 40, squire = 20 }
	var d := c.state.to_dict()
	for a: Dictionary in d.armies:
		a.erase("leader")
	var path := DIR.path_join("slot1.save")
	T.eq(
		SaveGame.write_file(path, 3, { version = 3, saved_at = 1.0, turn = 1, state = d }),
		OK,
		"written",
	)
	var got := SaveGame.load_slot("slot1", DIR)
	T.eq(got.error, "", "loads")
	T.eq(got.state.cities[0].garrison, c.state.cities[0].garrison, "garrison unchanged")
	T.eq(got.state.cities[0].buildings, c.state.cities[0].buildings, "buildings unchanged")
	for i in c.state.armies.size():
		T.eq(got.state.armies[i].units, c.state.armies[i].units, "army %d unchanged" % i)
	var g := Campaign.new()
	g.state = got.state
	T.eq(g.can_recruit(0, "hunter"), "Needs range level 1", "it must build a range to hire more")
	T.eq(g.can_recruit(0, "squire"), "Needs stable level 2", "the squire needs a stable now")
