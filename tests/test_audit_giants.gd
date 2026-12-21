extends RefCounted
## Audit BUG-22: the 5 m giants (no_climb) never join a ladder column or take a wall-top place.


func siege(attackers: Dictionary, defenders: Dictionary, a_faction := "beasts") -> BattleSim:
	var st := BattleSetup.new()
	st.seed = 5
	st.sides = [
		{ faction = a_faction, controller = "human", hero = "", units = attackers },
		{ faction = "humans", controller = "human", hero = "", units = defenders },
	]
	st.add_city(CityLayouts.TOWN, 1, 1, 3000.0)
	st.ladders = 2
	var s := BattleSim.new(st)
	s.gate.hp = 1.0e9
	s.gate.max_hp = 1.0e9
	return s


func test_the_giants_are_flagged() -> void:
	T.ok(GameData.UNITS.colossus.get("no_climb", false), "colossus")
	T.ok(GameData.UNITS.bound_horror.get("no_climb", false), "bound_horror")


func test_a_colossus_takes_no_ladder() -> void:
	var s := siege({ colossus = 1 }, { spearman = 20 })
	s.order_units(0, s.group_ids(0, "inf"), BattleSim.Order.CHARGE)
	var giants := s.units.filter(func(u: SimUnit) -> bool: return u.key == "colossus")
	T.ok(not giants.is_empty(), "setup: a colossus fights")
	for u: SimUnit in giants:
		T.ok(u.no_climb, "the unit carries the flag")
		T.eq(s._ladder_for(u), -1, "no ladder for it")
		T.ok(u.column < 0, "no ladder column")


## Audit BUG-26: a hungry side's later spawns (reinforcements) and its ranged melee / splash damage are cut too.
func test_a_hungry_sides_late_spawns_deal_hungry_dmg() -> void:
	var st := BattleSetup.new()
	st.seed = 5
	st.sides = [
		{ faction = "humans", controller = "ai", hero = "", units = { spearman = 5 } },
		{ faction = "beasts", controller = "ai", hero = "", units = { spearman = 5 }, hungry = true },
	]
	var s := BattleSim.new(st)
	var late := s.spawn("rock_thrower", 1, Vector2(300, 100))
	var data: Dictionary = GameData.UNITS.rock_thrower
	T.near(late.dmg, GameData.dmg_of(data) * GameData.HUNGRY_DMG, 0.0001, "late spawn dmg")
	T.near(late.splash.dmg, GameData.dmg_of(data.splash) * GameData.HUNGRY_DMG, 0.0001, "splash dmg")
	T.near(float(data.splash.dmg), float(GameData.UNITS.rock_thrower.splash.dmg), 0.0, "the data block is untouched")
	var fresh := s.spawn("rock_thrower", 0, Vector2(100, 100))
	T.near(fresh.splash.dmg, GameData.dmg_of(data.splash), 0.0001, "the other side's is full")
	var archer := s.spawn("archer", 1, Vector2(300, 120))
	T.near(archer.melee_dmg, GameData.dmg_of(GameData.UNITS.archer, "melee_dmg") * GameData.HUNGRY_DMG, 0.0001, "melee dmg")
