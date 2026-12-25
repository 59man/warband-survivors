extends SceneTree
## Counts the faults of generated campaign maps (the skill `map-check`):
## godot --headless --path . -s tests/map_check.gd [-- --seeds=20] [--size=large] [--show]
## One MAPCHECK line per size; exits 1 when there is a fault. --show also prints the road cells round the first fault of each kind.

const SIZES: Array[String] = ["small", "medium", "large"]


func _initialize() -> void:
	var seeds := 20
	var sizes := SIZES
	var show := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seeds="):
			seeds = int(a.get_slice("=", 1))
		elif a.begins_with("--size="):
			sizes = [a.get_slice("=", 1)]
		elif a == "--show":
			show = true
	var bad := 0
	for size in sizes:
		var sum := { }
		var maps := { }
		var roads := 0
		for s in range(1, seeds + 1):
			var map := MapGen.make(s, size, 4)
			var g := MapGrid.of(map)
			var f := road_faults(g, map)
			for y in g.size.y:
				for x in g.size.x:
					roads += int(g.has(Vector2i(x, y), MapGrid.ROAD))
			for k: String in f:
				var cells: Array = f[k]
				sum[k] = sum.get(k, 0) + cells.size()
				if not cells.is_empty():
					if show and not maps.has(k):
						print(
							"%s size=%s seed=%d cell=%s\n%s"
							% [k, size, s, cells[0], picture(g, cells[0])]
						)
					maps[k] = maps.get(k, 0) + 1
		var line := "MAPCHECK size=%s maps=%d road_cells=%d" % [size, seeds, roads]
		for k: String in sum:
			line += " %s=%d in %d maps" % [k, sum[k], maps.get(k, 0)]
			bad += sum[k]
		print(line)
	quit(1 if bad > 0 else 0)


## The faults of the roads of `g`, kind -> the cells: `wide`, the upper left cell of four road cells in a square (a road is one
## cell wide; a square alone is where roads meet, two side by side are a double road; a town's gate is left out); `spare`, a road cell on no linked pair's way; `off_road`, a cell of such a way that is no road; `dead_end`, a road cell with at most one road beside it that is no town.
static func road_faults(g: MapGrid, map: Dictionary) -> Dictionary:
	var used := { }
	for link: Array in map.roads:
		for c in g.path(g.town_cell(map, link[0]), g.town_cell(map, link[1])):
			used[c] = true
	var towns := { }
	for i: int in map.nodes.size():
		towns[g.town_cell(map, i)] = true
	var out := { wide = [], spare = [], off_road = [], dead_end = [] }
	for c: Vector2i in used:
		if not g.has(c, MapGrid.ROAD) and not towns.has(c):
			out.off_road.append(c)
	for y in g.size.y:
		for x in g.size.x:
			var c := Vector2i(x, y)
			if not g.has(c, MapGrid.ROAD):
				continue
			var four := [c, c + Vector2i.RIGHT, c + Vector2i.DOWN, c + Vector2i.ONE]
			if four.all(
				func(o: Vector2i) -> bool:
					return g.has(o, MapGrid.ROAD) and not towns.has(o),
			):
				out.wide.append(c)
			if not used.has(c) and not towns.has(c):
				out.spare.append(c)
			var n := 0
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					n += int((dx != 0 or dy != 0) and g.has(c + Vector2i(dx, dy), MapGrid.ROAD))
			if n <= 1 and not towns.has(c):
				out.dead_end.append(c)
	var squares: Array = out.wide
	out.wide = squares.filter(
		func(c: Vector2i) -> bool:
			return squares.any(
				func(o: Vector2i) -> bool:
					return o != c and maxi(absi(o.x - c.x), absi(o.y - c.y)) == 1,
			),
	)
	return out


## The cells round `c` as text: # road, = bridge, ~ river, T town, . land.
static func picture(g: MapGrid, c: Vector2i, reach := 9) -> String:
	var s := ""
	for y in range(c.y - reach, c.y + reach + 1):
		for x in range(c.x - reach * 2, c.x + reach * 2 + 1):
			var o := Vector2i(x, y)
			var ch := "."
			if not g.inside(o):
				ch = " "
			elif g.has(o, MapGrid.TOWN):
				ch = "T"
			elif g.has(o, MapGrid.ROAD):
				ch = "=" if g.has(o, MapGrid.RIVER) else "#"
			elif g.has(o, MapGrid.RIVER):
				ch = "~"
			s += ch
		s += "\n"
	return s
