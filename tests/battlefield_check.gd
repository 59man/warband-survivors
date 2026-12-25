extends SceneTree
## Counts the faults of generated battlefields (the skill `map-check`), made as the quick battle and the campaign make them:
## godot --headless --path . -s tests/battlefield_check.gd [-- --seeds=20] [--ground=forest] [--men=600]
## One FIELDCHECK line per ground; exits 1 when there is a fault, and names the first seed of each kind.


func _initialize() -> void:
	var seeds := 20
	var men := 600
	var grounds: Array = CampaignData.GROUND.keys()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seeds="):
			seeds = int(a.get_slice("=", 1))
		elif a.begins_with("--ground="):
			grounds = [a.get_slice("=", 1)]
		elif a.begins_with("--men="):
			men = int(a.get_slice("=", 1))
	var bad := 0
	for ground: String in grounds:
		var count := { }
		var first := { }
		var cover := 0.0
		for s in range(1, seeds + 1):
			var st := field(ground, s, men)
			cover += share(st)
			var f := faults(st, ground)
			for k: String in f:
				count[k] = count.get(k, 0) + int(f[k])
				if f[k] and not first.has(k):
					first[k] = s
		var line := "FIELDCHECK ground=%s fields=%d cover=%.2f/%.2f" % [ground, seeds, cover / seeds, CampaignData.GROUND[ground].cover]
		for k: String in count:
			line += " %s=%d" % [k, count[k]] + ("(seed %d)" % first[k] if first.has(k) else "")
			bad += count[k]
		print(line)
	quit(1 if bad > 0 else 0)


static func field(ground: String, seed: int, men: int) -> BattleSetup:
	var side := { faction = "humans", controller = "ai", units = { spearman = men / 2 } }
	var foe := { faction = "dead", controller = "ai", units = { swarm = men / 2 } }
	return Presets.built([side, foe] as Array[Dictionary], ground, { }, seed)


## The part of the field under any feature.
static func share(st: BattleSetup) -> float:
	var sum := 0.0
	for f in st.terrain:
		sum += TerrainShape.area(f, st.arena)
	return sum / st.arena.get_area()


## Fault -> true where the field has it: `overlap`, two features on one spot; `in_zone`, a feature in a deploy strip; `in_river`, one in
## the water that is no ford; `no_own`, none of the ground's own kind near the middle (not asked of a plain or a river); `bare` / `crowded`, under
## half or over one and a half times the ground's cover; `no_way`, an army that cannot walk to the other; `cut`, a river without two crossings.
static func faults(st: BattleSetup, ground: String) -> Dictionary:
	var g: Dictionary = CampaignData.GROUND[ground]
	var out := { overlap = false, in_zone = false, in_river = false, no_own = false, bare = false, crowded = false, no_way = false, cut = false }
	var solid := st.terrain.filter(func(f: Dictionary) -> bool: return f.kind != "ford")
	for i in solid.size():
		var points := TerrainShape.polygon(solid[i])
		for z in st.start_zones():
			out.in_zone = out.in_zone or Array(points).any(func(p: Vector2) -> bool: return z.has_point(p))
		for r in st.rivers:
			out.in_river = out.in_river or Array(points).any(func(p: Vector2) -> bool: return r.has_point(p))
		for j in range(i + 1, solid.size()):
			out.overlap = out.overlap or not Geometry2D.intersect_polygons(points, TerrainShape.polygon(solid[j])).is_empty()
	if ground in ["hills", "forest", "marsh"]:
		var own: String = "hill" if ground == "hills" else ground
		var mid := Rect2(st.arena.position.x + st.arena.size.x * 0.35, st.arena.position.y, st.arena.size.x * 0.3, st.arena.size.y)
		out.no_own = not solid.any(
			func(f: Dictionary) -> bool:
				return f.kind == own and Array(TerrainShape.polygon(f)).any(func(p: Vector2) -> bool: return mid.has_point(p)),
		)
	var part := share(st) / float(g.cover)
	out.bare = part < 0.5
	out.crowded = part > 1.5
	out.cut = g.get("river", false) and crossings(st) < 2
	out.no_way = not joined(st)
	return out


## Gaps in the river's blocked stretches, counted down the middle of the strip.
static func crossings(st: BattleSetup) -> int:
	var n := 0
	for r in st.rivers:
		var open := false
		var y := r.position.y + 1.0
		while y < r.end.y:
			var p := Vector2(r.get_center().x, y)
			var free := not st.blocks.any(func(b: Dictionary) -> bool: return b.rect.has_point(p))
			n += int(free and not open)
			open = free
			y += 1.0
	return n


## Can a man walk from one army's place to the other's? A flood over 4 m squares clear of the blocks.
static func joined(st: BattleSetup) -> bool:
	var step := 4.0
	var size := Vector2i((st.arena.size / step).ceil())
	var cell := func(p: Vector2) -> Vector2i: return Vector2i((p - st.arena.position) / step)
	var goal: Vector2i = cell.call(st.sides[1].at)
	var open: Array[Vector2i] = [cell.call(st.sides[0].at)]
	var seen := { open[0]: true }
	while not open.is_empty():
		var c: Vector2i = open.pop_back()
		if c == goal:
			return true
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n := c + d
			if seen.has(n) or n.x < 0 or n.y < 0 or n.x >= size.x or n.y >= size.y:
				continue
			seen[n] = true
			var p := st.arena.position + (Vector2(n) + Vector2.ONE * 0.5) * step
			if st.arena.has_point(p) and not st.blocks.any(func(b: Dictionary) -> bool: return b.rect.has_point(p)):
				open.append(n)
	return false
