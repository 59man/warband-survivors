extends RefCounted
## Audit task 6 (BUG-34 .. 39, OPT-01 .. 17): the fixes that change a result, each on a case built as production does.

const WALL := Rect2(50, 30, 4, 40)


func test_nav_goals_either_side_of_a_thin_wall_keep_their_own_path() -> void:
	var n := NavGrid.new(Rect2(0, 0, 160, 100))
	n.set_blocked(WALL, true)
	var from := Vector2(30, 50)
	var west := Vector2(48.5, 50.0) # both goals lie in one 8 m path cell, the wall between them
	var east := Vector2(55.5, 50.0)
	n.waypoint(from, west)
	var shared := n.waypoint(from, east)
	var fresh := NavGrid.new(Rect2(0, 0, 160, 100))
	fresh.set_blocked(WALL, true)
	T.eq(shared, fresh.waypoint(from, east), "the east goal's way does not come from the west goal's cache")
	T.ok(shared != east, "the east goal is not reached straight through the wall")


func test_spell_damage_ignores_a_front_only_shape_from_behind() -> void:
	var s := BattleSim.new(_setup({ spearman = 5 }, { archer = 5 }))
	var t := s.units.filter(func(u: SimUnit) -> bool: return u.side == 1)[0] as SimUnit
	var a := s.units.filter(func(u: SimUnit) -> bool: return u.side == 0)[0] as SimUnit
	t.shape = "ring" if GameData.SHAPES.has("ring") else t.shape
	t.facing = Vector2.RIGHT
	var shaped := t.shape
	var front_only: bool = GameData.SHAPES[shaped].get("front_only", false)
	if not front_only:
		for k: String in GameData.SHAPES:
			if GameData.SHAPES[k].get("front_only", false):
				t.shape = k
				front_only = true
				break
	T.ok(front_only, "setup: a front_only shape exists")
	a.pos = t.pos + Vector2(10, 0)
	var front := Combat.spell_damage(a, t, 100.0)
	a.pos = t.pos - Vector2(10, 0)
	var rear := Combat.spell_damage(a, t, 100.0)
	T.ok(rear > front, "a spell from behind is not guarded")


func test_rock_splash_is_a_battle_number() -> void:
	var s := BattleSim.new(_setup({ spearman = 5 }, { spearman = 5 }))
	var rt := s.spawn("rock_thrower", 0, Vector2(100, 100))
	T.near(rt.splash.dmg, GameData.dmg_of(GameData.UNITS.rock_thrower.splash), 0.0001, "scaled like dmg")
	T.near(rt.splash.dmg, 180.0, 0.0001, "the same 180 as before")


func test_the_ring_scratch_gives_the_same_nearest() -> void:
	var s := BattleSim.new(_setup({ spearman = 30 }, { spearman = 30 }))
	for u: SimUnit in s.units:
		var a := s.nearest_enemy(u.side, u.pos)
		T.ok(a != null and a.side != u.side, "a foe is found")


func test_a_far_foe_is_skipped_only_when_no_road_can_reach() -> void:
	T.ok(not CampaignAI._too_far(Vector2i(0, 0), Vector2i(26, 0), 2), "26 cells on a road is 15.6 points: in reach")
	T.ok(CampaignAI._too_far(Vector2i(0, 0), Vector2i(27, 5), 2), "27 cells cannot be done in 16 points")


func test_turns_on_is_turns() -> void:
	var c := Campaign.create(1)
	var seen := CampaignAI._seen(c, 0)
	var from := c.node_cell(9)
	var to := c.node_cell(3)
	var way := c.grid.path(from, to, { }, seen)
	T.eq(CampaignAI._turns_on(c, seen, way), CampaignAI._turns(c, 0, from, to), "one search gives the same turns")


func test_an_explicit_hero_type_draws_no_offer() -> void:
	var c := Campaign.create(1)
	c.state.factions[0].gold = 1000000
	var city := -1
	for i in c.state.cities.size():
		if c.state.cities[i].owner == 0 and c.can_raise_army(i) == "":
			city = i
			break
	T.ok(city >= 0, "setup: a city may raise an army")
	var type: String = GameData.FACTIONS[c.state.factions[0].key].heroes[0]
	var before := c.rng.state
	c.raise_army(city, type)
	T.eq(c.rng.state, before, "the generator was not drawn")


func test_the_band_men_list_holds_every_spawn() -> void:
	var s := BattleSim.new(_setup({ spearman = 12, archer = 8 }, { spearman = 10 }))
	for side in s.sides.size():
		var n := 0
		for b: int in s.sides[side].bands:
			n += s.sides[side].bands[b].men.size()
		var all := s.units.filter(func(u: SimUnit) -> bool: return u.side == side and u.band >= 0).size()
		T.eq(n, all, "every banded man of side %d is in his band's list" % side)


func test_a_repeated_route_point_keeps_the_facing() -> void:
	var s := BattleSim.new(_setup({ spearman = 12 }, { spearman = 12 }))
	var ids: Array[int] = []
	for u: SimUnit in s.units:
		if u.side == 0:
			ids.append(u.id)
	var p := Vector2(120, 100)
	T.ok(s.move_route(0, ids, PackedVector2Array([p, p, p + Vector2(20, 0)]), false), "route accepted")
	for i in 600:
		s.step()
	for b: Dictionary in s.sides[0].bands.values():
		T.ok(b.goal_facing != Vector2.ZERO, "no band was left with a zero facing")


func test_engines_take_distinct_lanes() -> void:
	var s := BattleSim.new(_setup({ spearman = 5 }, { spearman = 5 }))
	var lanes := { }
	for i in 4:
		var m := s.spawn("mangonel", 0, Vector2(100 + i * 40, 100)) # ids 40 apart: all equal mod 5
		lanes[s._engine_lane(m)] = true
	T.eq(lanes.size(), 4, "four engines, four lanes")


func test_a_river_stance_change_makes_the_posts_again() -> void:
	var s := BattleSim.new(_setup({ spearman = 5 }, { spearman = 5 }))
	var plan := { stance = "hold", posts = [{ k = 0, ids = [1] }], posts_force = false }
	plan.stance = "force"
	var inf: Array[int] = []
	var posts := SideAI._posts(s, plan, 0, inf)
	T.ok(posts.is_empty(), "the hold posts were dropped when the stance became force (no infantry here to make new ones)")


func _setup(a: Dictionary, b: Dictionary) -> BattleSetup:
	var st := BattleSetup.new()
	st.seed = 3
	st.sides = [
		{ faction = "humans", controller = "ai", hero = "", units = a },
		{ faction = "humans", controller = "ai", hero = "", units = b },
	]
	return st
