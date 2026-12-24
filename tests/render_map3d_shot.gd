extends SceneTree
## Dev picture of the 3D campaign map (phase D Task 6), not a test. Run on a virtual display:
## xvfb-run -a -s "-screen 0 1280x800x24" godot --path . -s tests/render_map3d_shot.gd --
##   --out=build/shots/map3d.png --size=large --seed=5 [--fog] [--camps] [--weather] [--town=N] [--factions=N]
## Builds a generated campaign map (small | medium | large), a MapView, a camera at the battle camera's 55 degree tilt
## looking at the middle, the map's towns and armies; --fog shows the fog of a fake sight circle round the first town.
## Saves the PNG and prints its mean brightness (a black frame is a failure), plus a `MAP3D build_ms=.. draw_calls=..`
## line (the headless proxy for tools/perf_game.sh's map pass, phase D Task 8).


func _initialize() -> void:
	var out := "build/shots/map3d.png"
	var size := "large"
	var map_seed := 5
	var fog := false
	var camps := false
	var weather := false
	var focus := Vector2.ZERO
	var town_n := -1
	var factions_n := 0
	var bridge_n := -1
	var raid := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.get_slice("=", 1)
		elif a.begins_with("--size="):
			size = a.get_slice("=", 1)
		elif a.begins_with("--seed="):
			map_seed = int(a.get_slice("=", 1))
		elif a == "--fog":
			fog = true
		elif a.begins_with("--town="): # close on city N (its owner's style); prints TOWN lines for every city
			town_n = int(a.get_slice("=", 1))
		elif a.begins_with("--factions="):
			factions_n = int(a.get_slice("=", 1))
		elif a == "--camps":
			camps = true
		elif a.begins_with("--bridge="): # close on bridge N, a march line over it
			bridge_n = int(a.get_slice("=", 1))
		elif a == "--raid": # the land a horde may raid, round the first six towns
			raid = true
		elif a == "--weather": # the regions cycle rain, fog, storm, clear
			weather = true
	await process_frame
	var factions: int = factions_n if factions_n > 0 else CampaignData.MAP_SIZES[size].factions[2]
	var camp := Campaign.from_state(Campaign.generated(map_seed, size, "humans", factions))
	var grid := camp.grid
	var view := MapView.new()
	root.add_child(view)
	var t0 := Time.get_ticks_usec()
	view.build(grid)
	var build_ms := (Time.get_ticks_usec() - t0) / 1000.0
	var towns: Array[Dictionary] = []
	for i in camp.state.cities.size():
		var ct: Dictionary = camp.state.cities[i]
		towns.append(
			{
				city = i,
				cell = ct.cell,
				size = ct.size,
				colour = camp.faction_colour(ct.owner),
				style = GameData.town_style(camp.faction_kind(ct.owner)),
				name = camp.map().nodes[ct.node].city,
			}
		)
	view.set_towns(towns)
	var armies: Array[Dictionary] = []
	for a: Dictionary in camp.state.armies:
		var counts := Regiments.counts(a.regiments)
		var model := "spearman"
		var men := 0
		for k: String in counts:
			model = k
			men += int(counts[k])
		armies.append(
			{
				id = a.id,
				cell = a.cell,
				model = model,
				colour = camp.faction_colour(a.faction),
				count = men,
				selected = a.faction == 0,
			}
		)
	view.set_armies(armies)
	if camps: # three hand-made camps (strength 1 to 3) a few cells from the first town, no campaign camps exist yet
		var t0c: Vector2i = camp.state.cities[0].cell
		var cl: Array[Dictionary] = []
		for i in 3:
			cl.append({ id = i, cell = t0c + Vector2i(4 + i * 3, 3 - i * 2), strength = i + 1 })
		view.set_camps(cl)
		focus = grid.centre(t0c + Vector2i(7, 1))
	for i in camp.state.cities.size():
		print("TOWN ", i, " owner=", camp.faction_kind(camp.state.cities[i].owner))
	if weather:
		var n := grid.regions(CampaignData.WEATHER_REGION)
		var kinds := []
		for i in n.x * n.y:
			kinds.append(["rain", "fog", "storm", "clear"][i % 4])
		view.set_weather(CampaignData.WEATHER_REGION, kinds)
	if fog:
		_fake_fog(view, grid, camp.state.cities[0].cell)
	var mid := grid.origin + Vector2(grid.size) * CampaignData.MAP_CELL * 0.5
	var pitch := deg_to_rad(55.0)
	var span := maxf(grid.size.x, grid.size.y) * CampaignData.MAP_CELL
	if camps: # close on the camps
		mid = focus
		span = 22.0 * CampaignData.MAP_CELL
	if town_n >= 0:
		mid = grid.centre(camp.state.cities[town_n].cell)
		span = 12.0 * CampaignData.MAP_CELL
	print("BRIDGES ", view.bridges.size())
	if raid:
		var cells: Array[Vector2i] = []
		for i in 6:
			cells.append(camp.state.cities[i].cell)
		view.show_raid(cells, CampaignData.RAID_REACH)
	if bridge_n >= 0:
		var b: Dictionary = view.bridges[bridge_n % view.bridges.size()]
		mid = (b.from + b.to) * 0.5
		span = 7.0 * CampaignData.MAP_CELL
		var way: Vector2 = (b.to - b.from).normalized() * CampaignData.MAP_CELL * 4.0
		if bridge_n % 2 == 1:
			view.show_path(grid.path(grid.cell_of(b.from - way), grid.cell_of(b.to + way)), [99] as Array[int])
	var cam := Camera3D.new()
	var at := Vector3(mid.x, 0.0, mid.y) + Vector3(0.0, sin(pitch), cos(pitch)) * (span * 0.72)
	cam.look_at_from_position(at, Vector3(mid.x, 0.0, mid.y), Vector3.UP)
	cam.far = span * 4.0
	cam.current = true
	root.add_child(cam)
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var draw_calls := RenderingServer.get_rendering_info(
		RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME
	)
	print("MAP3D build_ms=%.1f draw_calls=%d" % [build_ms, draw_calls])
	DirAccess.make_dir_recursive_absolute(out.get_base_dir())
	var img := root.get_texture().get_image()
	var err := img.save_png(out)
	var mean := _mean(img)
	print("SHOT ", out, " err=", err, " mean=%.3f" % mean)
	quit(0 if err == OK and mean > 0.02 else 1)


## Fog from a fake sight circle round one town: in sight inside the town's radius, seen before a little beyond it.
func _fake_fog(view: MapView, grid: MapGrid, town: Vector2i) -> void:
	var n := grid.size.x * grid.size.y
	var seen := PackedByteArray()
	seen.resize(n)
	var sight := PackedByteArray()
	sight.resize(n)
	for c: Vector2i in grid.circle(town, CampaignData.SIGHT.town):
		sight[grid.idx(c)] = 1
	for c: Vector2i in grid.circle(town, CampaignData.SIGHT.town + 4.0):
		seen[grid.idx(c)] = 1
	view.set_fog(seen, sight)


func _mean(img: Image) -> float:
	var total := 0.0
	var n := 0
	for y in range(0, img.get_height(), 8):
		for x in range(0, img.get_width(), 8):
			total += img.get_pixel(x, y).get_luminance()
			n += 1
	return total / maxf(n, 1)
