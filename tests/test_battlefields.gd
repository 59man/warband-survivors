extends RefCounted
## Generated battlefields have none of the faults of tests/battlefield_check.gd, and that check finds each one when it is planted.

const T := preload("res://tests/t.gd")
const Check := preload("res://tests/battlefield_check.gd")


func test_generated_fields_have_no_faults() -> void:
	for ground: String in CampaignData.GROUND:
		for s in [1, 2, 3]:
			var f := Check.faults(Check.field(ground, s, 600), ground)
			T.eq(f.keys().filter(func(k: String) -> bool: return f[k]), [], "%s, seed %d" % [ground, s])


func test_every_fault_is_found() -> void:
	var st := Check.field("forest", 1, 600)
	st.terrain.append(st.terrain[0].duplicate())
	T.ok(Check.faults(st, "forest").overlap, "two woods on one spot")
	st = Check.field("forest", 1, 600)
	st.terrain.append({ kind = "hill", pos = st.sides[0].at, r = 20.0 })
	T.ok(Check.faults(st, "forest").in_zone, "a hill where an army deploys")
	st.terrain = []
	var f := Check.faults(st, "forest")
	T.ok(f.no_own and f.bare, "a forest without a wood")
	st.terrain = [{ kind = "forest", pos = st.arena.get_center(), r = st.arena.size.x }] as Array[Dictionary]
	T.ok(Check.faults(st, "forest").crowded, "all wood")
	st = Check.field("river", 1, 600)
	st.terrain.append({ kind = "hill", pos = st.rivers[0].get_center(), r = 20.0 })
	T.ok(Check.faults(st, "river").in_river, "a hill in the river")
	st.blocks.append({ rect = st.rivers[0], piece = "river" })
	f = Check.faults(st, "river")
	T.ok(f.cut and f.no_way, "a river without a crossing")
