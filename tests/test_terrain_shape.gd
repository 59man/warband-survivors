extends RefCounted
## Phase 10 Part 4: terrain outlines are irregular, stay inside `r`, never change for one feature, and the sim's ground is
## the drawn one.

const F := { kind = "forest", pos = Vector2(60, 40), r = 20.0 }


func test_the_outline_is_uneven_and_inside_r() -> void:
	var share := 0.0
	for k in 40:
		var e := TerrainShape.outline({ kind = "hill", pos = Vector2(10 + k * 7, 30 + k * 3), r = 20.0 })
		var lo := INF
		var hi := 0.0
		for v in e:
			lo = minf(lo, v)
			hi = maxf(hi, v)
			share += v * v / 400.0 / e.size() / 40.0
		T.near(hi, 20.0, 0.001, "its farthest point is r")
		T.near(lo, 20.0 * (1.0 - TerrainShape.DEPTH), 0.001, "its deepest bay")
	T.near(share, TerrainShape.AREA, 0.05, "AREA is the share of the circle it covers")


func test_a_ford_stays_round() -> void:
	for v in TerrainShape.outline({ kind = "ford", pos = Vector2(5, 5), r = 9.0 }):
		T.eq(v, 9.0, "no bays in a crossing")


func test_the_same_feature_has_the_same_outline() -> void:
	T.eq(TerrainShape.outline(F), TerrainShape.outline(F.duplicate()), "made from the position alone")


func test_the_sim_uses_the_outline() -> void:
	var st := BattleSetup.new()
	st.arena = Rect2(0, 0, 160, 100)
	st.sides.append({ faction = "humans", controller = "human", hero = "", units = { spearman = 1 }, at = Vector2(140, 90) })
	st.sides.append({ faction = "dead", controller = "human", hero = "", units = { spearman = 1 }, at = Vector2(140, 10) })
	st.terrain.append(F)
	var s := BattleSim.new(st)
	var e := TerrainShape.outline(F)
	for i in TerrainShape.STEPS:
		var d := Vector2.from_angle(TAU * i / TerrainShape.STEPS)
		T.eq(s.terrain_at(F.pos + d * (e[i] - 0.2)), "forest", "just inside the edge at step %d" % i)
		T.eq(s.terrain_at(F.pos + d * (e[i] + 0.2)), "", "just outside it at step %d" % i)
