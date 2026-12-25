extends SceneTree
## Dev picture of BattleView, not a test. Run on a virtual display (never on the desktop):
## xvfb-run -a -s "-screen 0 1280x800x24" godot --path . -s tests/render_battle_shot.gd -- --out=build/shots/battle_10s.png [--seed=1] [--preset=skirmish] [--seconds=10] [--viewer=0|1 (whose wavering banners show)] [--select (gold banners for every band of side 0)] [--hold] [--hill] [--yaw=0] [--distance=45] [--focus=x,y] [--watch] [--size=village|town|city] [--towers=N] [--ladders=N] [--sally] [--battle-size=2.0] [--cap=N (men on the field at once; the rest wait and march in)] [--ground=plain|hills|forest|marsh] [--weather=rain|fog|storm] [--shape=<GameData.SHAPES key>] [--river] [--captain-wall] [--spell=<GameData.SPELLS key>|any] [--rams=N] [--mangonels=N] [--style=humans|dead|beasts|cult|crown (a siege: the defender's faction kind, so its town kit)]
## --rams=N (a siege preset): the attacker brings N Rams (phase 7 Ruling 12); --mangonels=N: N Mangonels (Ruling 13);
## --rocks=N: N Rock Throwers (phase 8 Part 3 Task 3); --rock: step on until the first boulder lands and look at its dust burst.
## --spell: after --seconds the sim steps on with the view drawing every step until that spell is cast (at most 20 s more), and
## the camera looks at its ring (a spell's ring shows 0.6 s, BattleView._show_spell).
## --live=S: after the rest, S more seconds with the view drawing a frame every step (missiles fly, dust and blood play; phase 10).
## --raise: the same for the first raise event (phase 8 Part 2; BattleView._show_raise draws a short green-grey ring there).
## --ground (field preset): the terrain a campaign field battle on that ground gets (CampaignData.GROUND); use --distance=140 for the widest view.
## --all-buildings (a siege preset, after --size and --style): every building that holds a place stands, one on each place.
## --river: lays a river (bridge and ford) across any field preset; the view does not draw it until phase 3 Task 6.
## --sally (a siege preset): the defender is person-played and its infantry holds 12 m outside its gate; the camera looks at the gate.
## --shape: side 0 is 80 spearmen alone (no hero, no enemy) holding in that formation shape; use with --hold and --distance=60.
## --captain-wall (a siege preset): the defender is person-played with a Captain, who takes a wall order up the nearest stair door; the camera follows him.
## --captain-gate (with --captain-wall): after he is up, he stands on the wall-top over the gate (phase D2 Task 10).
## Builds the preset, steps the sim, and looks at side 0's units from the battle camera. --hold adds a hold marker per group, --hill puts a hill under side 0's start.


func _initialize() -> void:
	var out := "build/shots/battle_10s.png"
	var seed_n := 1
	var preset := "skirmish"
	var seconds := 10.0
	var live := 0.0
	var weather := "clear"
	var spell := ""
	var raise_wait := false # phase 8 Part 2: step until a raise event and look at its ring
	var viewer := 0
	var hold := false
	var hill := false
	var yaw := 0.0
	var distance := 45.0
	var focus := Vector2.INF
	var watch := false
	var city := "town"
	var towers := 2
	var standing := { }
	var ladders := -1 # -1: as the preset has them
	var sally := false
	var battle_size := 1.0
	var style := ""
	var cap := 0
	var ground := ""
	var shape := ""
	var river := false
	var select := false
	var captain_wall := false
	var captain_gate := false
	var rams := 0
	var mangonels := 0
	var rocks := 0
	var volley_wait := false # --volley: step on until the first Ribauldequin fires, --live=S later is the picture
	var volley_by := "" # --volley=musketeer: until the first shot of this troop
	var rock_wait := false # phase 8 Part 3: step on until the first rock event and look at its dust burst
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.get_slice("=", 1)
		elif a == "--select":
			select = true
		elif a.begins_with("--seed="):
			seed_n = int(a.get_slice("=", 1))
		elif a.begins_with("--preset="):
			preset = a.get_slice("=", 1)
		elif a.begins_with("--viewer="):
			viewer = int(a.substr(9))
		elif a.begins_with("--spell="):
			spell = a.get_slice("=", 1)
		elif a.begins_with("--raise"):
			raise_wait = true
		elif a.begins_with("--weather="):
			weather = a.get_slice("=", 1)
		elif a.begins_with("--live="):
			live = float(a.get_slice("=", 1))
		elif a.begins_with("--seconds="):
			seconds = float(a.get_slice("=", 1))
		elif a.begins_with("--yaw="):
			yaw = float(a.get_slice("=", 1))
		elif a.begins_with("--distance="):
			distance = float(a.get_slice("=", 1))
		elif a.begins_with("--focus="):
			focus = Vector2(
				float(a.get_slice("=", 1).get_slice(",", 0)),
				float(a.get_slice("=", 1).get_slice(",", 1)),
			)
		elif a.begins_with("--size="): # the city of a siege or defence preset
			city = a.get_slice("=", 1)
		elif a.begins_with("--towers="):
			towers = int(a.get_slice("=", 1))
		elif a.begins_with("--ladders="): # ladders the attacker of a siege preset built
			ladders = int(a.get_slice("=", 1))
		elif a.begins_with("--style="):
			style = a.get_slice("=", 1)
		elif a.begins_with("--battle-size="): # army size multiplier, as the menu setting
			battle_size = float(a.get_slice("=", 1))
		elif a.begins_with("--cap="):
			cap = int(a.get_slice("=", 1))
		elif a.begins_with("--ground="):
			ground = a.get_slice("=", 1)
		elif a.begins_with("--shape="):
			shape = a.get_slice("=", 1)
		elif a == "--watch":
			watch = true
		elif a == "--hold":
			hold = true
		elif a == "--hill":
			hill = true
		elif a.begins_with("--rams="):
			rams = int(a.get_slice("=", 1))
		elif a.begins_with("--mangonels="):
			mangonels = int(a.get_slice("=", 1))
		elif a.begins_with("--rocks="):
			rocks = int(a.get_slice("=", 1))
		elif a == "--rock":
			rock_wait = true
		elif a == "--volley":
			volley_wait = true
		elif a.begins_with("--volley="):
			volley_wait = true
			volley_by = a.trim_prefix("--volley=")
		elif a == "--captain-wall":
			captain_wall = true
		elif a == "--captain-gate":
			captain_gate = true
		elif a == "--sally":
			sally = true
		elif a == "--river":
			river = true
		elif a == "--all-buildings": # a siege city with every building that holds a place, one per place in order
			var keys: Array = CampaignData.buildings_of(style).keys().filter(CampaignData.needs_place)
			for i in mini(keys.size(), CityLayouts.BY_SIZE[city].places.size()):
				standing[keys[i]] = i
	var st := Presets.make(preset, seed_n, battle_size, city, towers, river, standing if not standing.is_empty() else CityLayouts.DEFAULT_STANDING)
	if style != "":
		st.defender_kind = style
	if raise_wait: # phase 8 Part 2: a small battle where a Dead hero (raise, front) brings the fallen back, for the picture
		st = Presets.built(
			[
				{ faction = "humans", controller = "ai", units = { spearman = 60, hunter = 20 } },
				{ faction = "dead", controller = "ai", hero = "cairn_lord", units = { swarm = 60, ossuary_guard = 20 } },
			],
			"plain",
			{ },
			seed_n,
		)
		st.sides[0].at = Vector2(0.44 * st.arena.size.x, st.arena.size.y / 2.0)
		st.sides[1].at = Vector2(0.56 * st.arena.size.x, st.arena.size.y / 2.0)
	st.weather = weather
	if cap > 0:
		st.cap = cap
	if ladders >= 0:
		st.ladders = ladders
	if watch: # every side computer-played
		for d in st.sides:
			d.controller = "ai"
	if ground != "":
		var g: Dictionary = CampaignData.GROUND[ground]
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_n
		st.terrain = BattleSetup.ground_terrain(rng, st.arena, g, st.start_zones() + st.river_clear())
	if hill:
		st.terrain = [{ kind = "hill", pos = Presets.HUMANS_AT, r = 14.0 }]
	if sally:
		st.sides[st.defender].controller = "human"
	if shape != "":
		st.sides[0].units = { spearman = 80 }
		st.sides[0].hero = ""
		st.sides[1].units = { }
	if rams > 0 and st.defender >= 0:
		st.sides[1 - st.defender].units["ram"] = rams
	if mangonels > 0 and st.defender >= 0:
		st.sides[1 - st.defender].units["mangonel"] = mangonels
	if rocks > 0 and st.defender >= 0:
		st.sides[1 - st.defender].units["rock_thrower"] = rocks
	if captain_wall:
		st.sides[st.defender].hero = "hero"
		st.sides[st.defender].controller = "human"
	var sim := BattleSim.new(st)
	if captain_wall:
		var h: SimUnit = sim.sides[sim.defender].hero
		sim._teleport(h, sim.doors[0] + Vector2(8.0, 0.0))
		var p := Vector2(sim.gate_rect.get_center().x, sim.doors[0].y)
		print("CAPTAIN wall order ", sim.wall_order(sim.defender, [h.id] as Array[int], p, p))
		while not h.on_wall and sim.time < 30.0:
			sim.step()
		if captain_gate and h.on_wall:
			sim._put_on_wall(h, sim.gate_rect.get_center())
		print("CAPTAIN up=", h.on_wall, " at ", h.pos, " t=", sim.time)
		focus = h.pos if focus == Vector2.INF else focus
	if shape != "":
		var spears := sim.group_ids(0, "inf")
		sim.order_units(0, spears, BattleSim.Order.HOLD, st.sides[0].at, Vector2.RIGHT)
		sim.set_shape(0, spears, shape)
	if sally:
		sim.give_order(sim.defender, "inf", BattleSim.Order.HOLD, sim.gate_outside(12.0))
		focus = sim.gate_rect.get_center() if focus == Vector2.INF else focus
	while sim.time < seconds:
		sim.step()
	var view := BattleView.new()
	root.add_child(view)
	view.setup(sim, [Color("#27365a"), Color("#62191a")] as Array[Color])
	var rig := CameraRig.new()
	root.add_child(rig)
	view.set_weather(rig.camera)
	await process_frame # the tree starts on its first frame: pooled particles need to be in it
	rig.bounds = sim.arena
	var sum := Vector2.ZERO
	var n := 0
	for u in sim.units:
		if u.side == 0 and not u.dead:
			sum += u.pos
			n += 1
	rig.focus = sum / maxf(n, 1)
	if not sim.breaches.is_empty(): # phase 7 Task 14b: a breach is what such a shot is for
		print("BREACHES ", sim.breaches)
		rig.focus = sim.breaches[0].get_center()
	if focus != Vector2.INF:
		rig.focus = focus
	rig.yaw = yaw
	rig.distance = distance
	if spell != "":
		var seen := Vector2.INF
		var end := sim.time + 20.0
		while seen == Vector2.INF and sim.time < end:
			sim.step()
			view.sync(1.0, BattleSim.STEP)
			for e in sim.events:
				if e.kind == "spell" and (spell == "any" or e.spell == spell):
					seen = e.at
		for i in 6: # a few more steps: the ring grows, others may join it
			sim.step()
			view.sync(1.0, BattleSim.STEP)
		print("SPELL ", spell, " at ", seen, " effects ", view.spell_fx.active(), " t=", sim.time)
		if seen != Vector2.INF and focus == Vector2.INF:
			rig.focus = seen
	if raise_wait: # phase 8 Part 2: the Dead bring the fallen back; wait for the first raise ring
		var seen := Vector2.INF
		var end := sim.time + 20.0
		while seen == Vector2.INF and sim.time < end:
			sim.step()
			view.sync(1.0, BattleSim.STEP)
			for e in sim.events:
				if e.kind == "raise":
					seen = e.at
		for i in 3: # a few more steps: the ring grows and the risen man is drawn
			sim.step()
			view.sync(1.0, BattleSim.STEP)
		print("RAISE at ", seen, " rings ", view.visible_spell_rings(), " t=", sim.time)
		if seen != Vector2.INF and focus == Vector2.INF:
			rig.focus = seen
	if rock_wait: # phase 8 Part 3: the Rock Thrower's boulder lands; look at its dust burst
		var seen := Vector2.INF
		var end := sim.time + 60.0
		while seen == Vector2.INF and sim.time < end:
			sim.step()
			view.sync(1.0, BattleSim.STEP)
			for e in sim.events:
				if e.kind == "rock":
					seen = e.at
		for i in 2: # a couple more steps: the dust puffs up
			sim.step()
			view.sync(1.0, BattleSim.STEP)
		print("ROCK at ", seen, " t=", sim.time)
		if seen != Vector2.INF:
			rig.focus = seen # the boulder's landing point is what this shot is for
	if volley_wait:
		sim.sides[0].controller = "ai" # somebody leads the carts to their place
		var end := sim.time + 60.0
		var fired := false
		while not fired and sim.time < end:
			sim.step()
			view.sync(1.0, BattleSim.STEP, sim.events) # no frame drawn until it fires: the march is long
			for e in sim.events:
				if (e.kind == "volley" or (e.kind == "hit" and e.ranged and sim.units[e.attacker].key == volley_by)) and not fired:
					fired = true
					rig.focus = sim.units[e.attacker].pos + sim.units[e.attacker].facing * 6.0 if focus == Vector2.INF else focus
					focus = rig.focus
					print("VOLLEY t=", sim.time, " by=", sim.units[e.attacker].key)
	var live_end := sim.time + live
	while sim.time < live_end:
		sim.step()
		view.set_banners(sim.band_banners(viewer), { }) # as in the game: a landed charge is marked over them
		view.sync(1.0, BattleSim.STEP, sim.events)
		if not volley_wait or sim.time > live_end - 0.7: # after a volley only the last moments are drawn: the frames are slow without a graphics card
			await process_frame
	if live > 0.0 and focus == Vector2.INF: # look where the newest arrows came down
		for m in view.missiles._queue:
			if m.stuck:
				rig.focus = Vector2(m.to.x, m.to.z)
	if live > 0.0:
		print("LIVE t=", sim.time, " missiles=", view.missiles.in_flight(), " stuck=", view.missiles.stuck(), " dust=", view.dust_emitters(), " debris=", view.debris_bursts(), " smoke=", view.smoke_columns(), " spells=", view.spell_fx.active())
	if hold:
		var centre: Vector2 = rig.focus
		var marks: Array[Dictionary] = []
		for p in [Vector2(6, -4), Vector2(-2, 3), Vector2(3, 8)]:
			marks.append({ anchor = centre + p, facing = Vector2.RIGHT })
		view.set_hold_marks(0, marks)
	if cap > 0:
		print("WAITING ", sim.waiting(0).size(), " ", sim.waiting(1).size())
	var banners := sim.band_banners(viewer)
	var picked := { }
	for d in banners:
		if select and d.side == 0:
			picked[d.key] = true
	view.set_banners(banners, picked)
	print("BANNERS ", banners.size(), " waver=", banners.filter(func(d): return d.state == 1).size(), " rout=", banners.filter(func(d): return d.state == 2).map(func(d): return d.pos.snappedf(1.0)))
	for i in 4:
		view.sync(1.0, 1.0 / 60.0)
		await process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(out.get_base_dir())
	var err := root.get_texture().get_image().save_png(out)
	var kinds := { }
	for f in sim.terrain:
		kinds[f.kind] = int(kinds.get(f.kind, 0)) + 1
	print(
		"SHOT ",
		out,
		" err=",
		err,
		" focus=",
		rig.focus,
		" terrain=",
		kinds,
		" units=",
		view.renderer.visible_count(),
	)
	view.free()
	rig.free()
	await process_frame
	quit()
