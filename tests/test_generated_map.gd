extends RefCounted
## Neutral camps on a generated map (phase D Part 2 Task 4): MapGen.make places them away from towns and each other, off
## the rivers, in the size's count, and draws the same camps from the same seed. Their guards and recruits are troops of
## any faction's roster.

const SIZES := ["small", "medium", "large"]


func _make(seed: int, size: String) -> Dictionary:
	return MapGen.make(seed, size, CampaignData.MAP_SIZES[size].factions[2])


## The men of a camp's guards (a troop key to men map).
func _men(units: Dictionary) -> int:
	var n := 0
	for v: int in units.values():
		n += v
	return n


func test_camps_placed_away_from_towns() -> void:
	for size: String in SIZES:
		var gap: int = CampaignData.CAMPS[size].gap
		for seed in [1, 2, 3]:
			var m := _make(seed, size)
			var tag := "%s seed %d" % [size, seed]
			T.eq(m.camps.size(), CampaignData.CAMPS[size].count, tag + ": the size's camp count")
			var grid := MapGrid.of(m)
			var town_cells: Array[Vector2i] = []
			for n: Dictionary in m.nodes:
				if String(n.get("city", "")) != "":
					town_cells.append(grid.cell_of(n.pos))
			T.ok(not town_cells.is_empty(), tag + ": setup, the map has towns")
			for camp: Dictionary in m.camps:
				var c: Vector2i = camp.cell
				T.ok(grid.inside(c), "%s: camp %s is on the map" % [tag, c])
				T.ok(grid.has(c, MapGrid.CAMP), "%s: camp %s carries the CAMP flag" % [tag, c])
				for t: Vector2i in town_cells:
					var d := maxi(absi(c.x - t.x), absi(c.y - t.y))
					T.ok(d >= gap, "%s: camp %s is %d cells from a town (gap %d)" % [tag, c, d, gap])
				T.ok(not grid.has(c, MapGrid.RIVER), "%s: camp %s is off the river" % [tag, c])
				T.ok(_men(camp.units) > 0, "%s: camp %s has guards" % [tag, c])
				var recruits: Dictionary = camp.loot.recruits
				if not recruits.is_empty():
					T.ok(GameData.UNITS.has(recruits.key), "%s: a camp recruit is a real troop" % tag)
			for i in m.camps.size():
				for j in range(i + 1, m.camps.size()):
					var a: Vector2i = m.camps[i].cell
					var b: Vector2i = m.camps[j].cell
					T.ok(
						maxi(absi(a.x - b.x), absi(a.y - b.y)) >= gap,
						"%s: camps %s and %s stay apart" % [tag, a, b],
					)


func test_camps_deterministic() -> void:
	for size: String in SIZES:
		T.eq(_make(9, size).camps, _make(9, size).camps, "%s: the same seed makes the same camps" % size)
	T.ok(_make(1, "small").camps != _make(2, "small").camps, "another seed, another set of camps")


## Guards are stronger farther from the homes: over the camps sorted by their distance to the nearest home, the men never
## fall (the nearest camp the strength's low end, the farthest its high end).
func test_camps_stronger_farther_from_homes() -> void:
	for size: String in SIZES:
		for seed in [1, 2, 3]:
			var m := _make(seed, size)
			var grid := MapGrid.of(m)
			var home_cells: Array[Vector2i] = []
			for h: int in m.homes:
				home_cells.append(grid.cell_of(m.nodes[h].pos))
			var rows: Array = []
			for camp: Dictionary in m.camps:
				var d := 1 << 30
				for hc: Vector2i in home_cells:
					d = mini(d, maxi(absi(camp.cell.x - hc.x), absi(camp.cell.y - hc.y)))
				rows.append([d, _men(camp.units)])
			rows.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
			for i in range(1, rows.size()):
				T.ok(
					rows[i][1] >= rows[i - 1][1],
					"%s seed %d: a camp %d cells out holds %d, no more than one %d out (%d)"
					% [size, seed, rows[i][0], rows[i][1], rows[i - 1][0], rows[i - 1][1]],
				)
