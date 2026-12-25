class_name BattleView
extends Node3D
## The 3D battlefield around the units: ground, terrain, light, sky, fog, missiles and hold markers. Feeds the
## sim's state and events to the unit renderer. Sim (x, y) maps to 3D (x, ground_height_at(x, y), y); the sim itself
## stays flat, a hill only lifts what is drawn on it.

# View tuning (not rules data). Colours are muted on purpose: grimdark, overcast, cold.
const TREE_SHADER := preload("res://view/tree.gdshader") # thins out between the camera and the Captain it follows
const WATER_SHADER := preload("res://view/water.gdshader") # murky water, muddy banks, shallow ford
const GROUND_SHADER := preload("res://view/ground.gdshader") # mud, ruts and grass patches from world-space noise
const NOISE_SIZE := 256 # pixels of the seamless noise the ground shader samples
const OUTER_MARGIN := 200.0 # metres of darker ground beyond each arena edge
const OUTER_DROP := 0.5 # metres the outer ground lies below the arena: any closer and the depth buffer z-fights the two at max zoom-out (stripes)
const HILL_TOP_COLOUR := Color("#fff6d6") # tints the ground shader: dry, pale grass on the crest
const HILL_EDGE_COLOUR := Color("#d8cfae") # darker at the foot, so the mound reads from above
const HILL_HEIGHT := Vector2(2.0, 12.0) # metres at the middle: the least and the most
const HILL_RISE := 0.11 # and between them this share of its r: a long ridge stands higher than a knoll
const FOREST_GROUND_TINT := Color("#7d7a58") # dark leaf mould
const TREE_FOLIAGE := Color("#1d3a22")
const TREE_TRUNK := Color("#3d3226")
const TREE_FOLIAGE_TOP := Color("#24392a") # the upper tiers catch the light
const LEAF_COLOUR := Color("#3d4527")
const LEAF_DARK := Color("#2c361e")
const GRASS_COLOUR := Color("#565a30")
const CLEAR_ROUND := 10.0 # metres round the followed Captain that no tree hides
const SURROUND_TREES := 900 # beyond the field's edge
const SURROUND_GAP := 6.0
const SURROUND_DEPTH := 110.0
const LITTER_AREA := 900.0 # m2 of field per stone, bush and log lying about
const GRASS_AREA := 11.0 # m2 of open ground per tuft of grass
const GRASS_MAX := 16000 # at High
const GRASS_SHARE: Array[float] = [0.0, 0.5, 1.0, 1.5] # of the tufts, by Settings.detail
const BURST_SHARE: Array[float] = [0.4, 0.7, 1.0, 1.0] # of the specks in a burst of dust or blood
const TOWN_EARTH := Color(1.0, 0.95, 0.86) # trodden ground behind the wall
const STREET_TINT := Color(1.2, 1.28, 1.36) # worn, dusty road: over 1, the tint multiplies the dark mud
const DEAD_WOOD := Color("#5c5145")
const ROCK_COLOUR := Color("#4d4a45")
const ROCK_DARK := Color("#3b3935")
const ROCK_AREA := 45.0 # m2 of hill per pair of stones
const BUSH_AREA := 14.0 # m2 of forest per bush
const TREE_AREA := 8.0 # m2 of forest per tree
const MARSH_TINT := Color("#8f9478") # black-green bog water over the same mud
const MARSH_ROUGHNESS := 0.8 # its mud and moss; the pools in it are smooth (ground.gdshader bog)
const WATER_LIFT := 0.03 # metres the water lies above the ground
const BRIDGE_LIFT := 0.12 # metres the bridge deck is above the ground: units on it stand at this height
const PLANK_COLOUR := Color("#6a5238")
const RAIL_COLOUR := Color("#3e2f20")
const STONE_COLOUR := Color("#4a4034") # stones in the ford
const REED_COLOUR := Color("#7b7448")
const REED_AREA := 5.0 # m2 of marsh per reed tuft
const SUN_COLOUR := Color("#dcd6cc") # a pale, low evening sun against the cold sky (phase 10 Part 4)
const SUN_ENERGY := 1.5
const FILL_COLOUR := Color("#aab4c4") # cold, as the sky
const FILL_ROTATION := Vector3(-15.0, -90.0, 0.0) # degrees: onto the side of a town wall that attackers see, low, so the ground stays dark
const FILL_ENERGY := 1.2 # a second light, without shadows: a wall between the sun and the camera is not black
const SHADOW_DISTANCE := 220.0 # metres from the camera; the farthest zoom-out is 140
const SUN_ROTATION := Vector3(-33.0, 35.0, 0.0) # degrees, low so shadows run long
const SKY_TOP := Color("#4a5260")
const SKY_HORIZON := Color("#7f8890")
const AMBIENT_ENERGY := 1.05
const FOG_COLOUR := Color("#76808c")
const FOG_DENSITY := 0.001
const SHOT_HEIGHT := 1.0 # metres above the ground at both ends of a shot
const PUFF_AMOUNT := 5 # a landing arrow's dust: a few specks, the rock's burst is 24
const ROCK_DUST_TIME := 1.2 # seconds a rock event's dust puff lives (phase 8 Part 3: the Rock Thrower's boulder landing)
const ROCK_DUST_COLOUR := Color("#8a8172")
const ROCK_DUST_HEIGHT := 0.6 # metres above the ground the burst starts
const WALL_SAMPLE := 1.0 # m between two looks for a wall under a shot's path (_wall_lift)
const WALL_STAND := 3.0 # m round a man on a wall-top whose own wall does not count
const WALL_CLEAR := 1.2 # m over the wall-walk: above the merlons
const WALL_LIFT_MAX := 30.0
const MARKER_LENGTH := 3.0 # metres, tip to tail
const MARKER_WIDTH := 1.8
const MARKER_LIFT := 0.06 # metres above the ground, above the grass and the forest floor
const LADDER_COLOUR := Color("#5a4128") # weathered wood
const LADDER_TIP := 1.1 # seconds a ladder takes to fall over or to be raised
const LADDER_WIDTH := 0.7 # metres between the rails
const LADDER_BAR := 0.12 # metres thick, rails and rungs
const LADDER_RUNG := 0.45 # metres between rungs
const LADDER_OVER := 0.9 # metres the rails stick up over the walkway, above the parapet
const MARKER_LIGHTEN := 0.4
const BANNER_LIFT := 4.0 # metres above the ground: over the heads of the band, seen from the battle camera
const BANNER_PIXEL := 0.0006 # Sprite3D pixel_size of a fixed-size picture: its edge on screen is about BANNER_PX x this x the view height
const BANNER_PX := 128 # the picture's pixels
const BANNER_FRAME_SCALE := 1.2 # the frame is this much bigger than the picture: a rim of it shows
const BARS_STEPS := 16 # steps a flag's bars have (men and morale), one cell of _bars_tex each
const BARS_SIZE := Vector2i(128, 30) # a cell's pixels, on the scale of the picture
const BANNER_MELEE := 0.6 # a banner's size while its band fights hand to hand: a dozen whole ones hid the men
const BANNER_FOLLOW := 10.0 # per second: how fast a banner catches up with its band
const BANNER_EDGE := Color("#1c140c") # calm: a dark rim
const BANNER_GOLD := Color("#e0b84a") # selected (the style guide's GOLD)
const BANNER_PARCHMENT := Color("#dccba0")
const WAVER_COLOUR := Color(0.95, 0.65, 0.1)
const ROUT_COLOUR := Color(0.9, 0.12, 0.1)
const ROUT_BEAT := 7.0 # how fast a broken band's frame flashes (radians a second)
const ZONE_COLOUR := Color("#a63a34") # the deployment zone: ink-red outline, light wash
const ZONE_WASH := 0.10 # alpha of the wash
const ZONE_LINE := 0.35 # metres wide
const ZONE_LIFT := 0.12 # metres above the ground
const DRAG_COLOUR := Color("#e6c36a") # the ghost line of a right drag
const DRAG_LINE := 0.6
const MARK_COLOUR := Color(0.97, 0.95, 0.86, 0.9) # the formation preview's marks (note 67)
const MARK_RIM := Color(0.08, 0.07, 0.05, 0.7)
const MARK_LIFT := 0.14
const MARK_HOLD := 2.5 # seconds the marks stay after the order, then MARK_FADE
const MARK_FADE := 1.0
const ROUTE_COLOUR := Color("#8fd0e8") # the route line of the selected regiments (their waypoints)
const ATTACK_COLOUR := Color("#d2402e") # the line to the foe a selected regiment was sent at
const RING_WIDTH := 0.8 # metres: the range rings Space shows
const RING_LIFT := 0.15 # above the ground, over the zone wash
const RING_OWN_LIGHTEN := 0.45 # own reach: the side colour, light
const RING_FOE_DARKEN := 0.35 # the enemy's reach: the side colour, dark
const RING_AURA := Color("#e6c36a") # a Captain's war cry radius
const RING_FILL := 0.3 # alpha of a zone's band at the ring line (at the play distance the line is off screen, the band is not)
const RING_BAND := 12.0 # metres: the band inside the line fades from RING_FILL to clear over this width
const RING_FILL_LIFT := 0.10 # the zone lies under the ring line
const RING_SEGMENT := 2.0 # metres of arc per segment, at least 24 segments per ring
const RIBBON_STEP := 3.0 # metres between the height samples of a ribbon
const SPELL_TIME := 0.6 # seconds a spell's target banner flashes (GameData.SPELLS colour), and a raise ring grows and fades
const SPELL_RING_MIN := 2.0 # metres: the smallest raise ring
const SPELL_RING_START := 0.3 # share of its radius a ring starts at
const SPELL_RING_LIFT := 0.2 # metres above the ground
const RAISE_RING_RADIUS := 3.5 # metres: the short green-grey ring a raise event draws (GameData.RAISE_COLOUR)


class Banner extends RefCounted:
	var root: Node3D
	var plate: Sprite3D
	var frame: Sprite3D
	var bars: Sprite3D
	var sign: Sprite3D # the mark of a band that wavers, made when it first does
	var picture := "" # what the plate shows: its icon, or with the sign of a broken band over it
	var target: Vector3
	var icon := ""
	var side := -1
	var state := 0
	var edge := Color.WHITE
	var seen := 0
	var fresh := false
	var flash := 0.0 # seconds left of a spell's flash on the frame
	var flash_colour := Color.WHITE
	var size := 1.0 # BANNER_MELEE while the band fights hand to hand
	var troop := "" # the band's most common troop key (riders raise more dust)
	var last := Vector2.ZERO # the anchor when `speed` was last measured
	var since := 0.0 # seconds since then
	var speed := 0.0 # m/s of the anchor between the last two marks
	var blows := 0 # charge blows of the last CHARGE_SPAN (_charge_blow)
	var blows_for := 0.0 # seconds left of that span
	var landed := 0.0 # seconds left of the mark of a landed charge
	var landed_mark: Node3D # that mark, made when the band's first charge lands
	var dust: CPUParticles3D # its dust emitter while it has one


class SpellRing extends RefCounted:
	var node: MeshInstance3D
	var mat: StandardMaterial3D
	var radius := 1.0
	var life := 0.0 # seconds left, 0 = hidden and free


## What draws the units. Assign a stand-in before setup() to replace the default UnitRenderer.
var renderer
var ground: MeshInstance3D
## The town of a siege (blocks in the sim), else null.
var city: CityView
var _grass_tufts: MultiMeshInstance3D
## One root node per sim terrain feature, in the order of sim.terrain, named "<kind>_<index>".
var terrain_nodes: Array[Node3D] = []
const LIT_COLOUR := Color(1.0, 0.78, 0.3, 0.28) # what an order at the pointer would go to: gold, as one's own men under it
var _lit: MeshInstance3D # the glow round a gate, tower or wall section


## Lights ladder `k` (-1: none), the one a click would send the men up.
func light_ladder(k: int) -> void:
	for i in ladders.size():
		ladders[i].material_overlay = _lit_material() if i == k else null


## Lights the block `r` of a gate, tower or wall section (no area: none), the one a click would send the engines at.
func light_block(r: Rect2) -> void:
	if not r.has_area():
		if _lit != null:
			_lit.hide()
		return
	if _lit == null:
		_lit = _mesh_node(BoxMesh.new(), _lit_material())
		_lit.name = "Lit"
		_lit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_lit)
	var box := block_box(r)
	_lit.position = box.get_center()
	_lit.scale = box.size
	_lit.show()


## The box round the block `r` of a gate, tower or wall section, over its battlements: what lights up and what a click hits.
func block_box(r: Rect2) -> AABB:
	var high := maxf(ground_height_at(r.get_center()), GameData.WALL_HEIGHT) + 1.6
	return AABB(Vector3(r.position.x, 0.0, r.position.y), Vector3(r.size.x, high, r.size.y)).grow(0.3)


func _lit_material() -> StandardMaterial3D:
	if _lit_mat == null:
		_lit_mat = StandardMaterial3D.new()
		_lit_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_lit_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_lit_mat.albedo_color = LIT_COLOUR
	return _lit_mat


## One node per ladder of a siege (sim.ladder_spots), leaning from its foot to the wall-top.
var square: SquareMark # the ring and flag of a town's main square, null in a field battle
var ladders: Array[MeshInstance3D] = []
var _ladders_at := PackedVector2Array() # sim.ladder_spots as they are built
var _ladder_tip := PackedFloat32Array() # per ladder, 0 against the wall to 1 on the ground
## The river's pieces: "Water_<i>" per strip between the crossings, "Bridge_<i>" and "Ford_<i>" per crossing. Empty without a river.
var river_nodes: Array[Node3D] = []

var weather_fx: WeatherFx ## the weather's look, null until set_weather
var _sun: DirectionalLight3D
var _fill: DirectionalLight3D
var _lit_mat: StandardMaterial3D
var _env: Environment
var _sim: BattleSim
var _hills: Array[Dictionary] = [] # {pos: Vector2, r: float}, the hill features of the sim
var _gates: Array[Rect2] = [] # the sim's gate blocks: a unit on the wall-top over one stands at GameData.GATE_HEIGHT
var _walls: Array[Rect2] = [] # the sim's wall blocks: units on them stand at GameData.WALL_HEIGHT
var _bridges: Array[Rect2] = [] # the sim's bridge gaps: units on them stand at BRIDGE_LIFT
var _towers: Array[Rect2] = [] # the sim's tower blocks: units on them stand at GameData.TOWER_HEIGHT
var _zone: Node3D # the deployment zone (outline + wash), null when not shown
var _drag_line: MeshInstance3D # the ghost line of a right drag, null when not shown
var mark_places := PackedVector2Array() # the formation preview shown now, empty when hidden
var _marks: MultiMeshInstance3D
var _arrows: MeshInstance3D
var _mark_fade: Tween
var _route_key := 0 # hash of the route drawn, so an unchanged route is not rebuilt
var _door_ring: MeshInstance3D # PLAY-06: the ring round a Captain at a stair door, null until first shown
var _rings_key := 0 # hash of the rings drawn
var _route_line: Node3D # the route the selected regiments still walk (phase D2 Task 9), null when none
var _rings: MeshInstance3D # every range ring in one mesh (Space), null when not shown
var _ring_count := 0
var _ring_fill_tris := 0 # triangles of the zone fans in the ring mesh
var _colours: Array[Color] = []
var _last_sim_time := -1.0
var missiles: Missiles ## the shots in flight (phase 10 Part 1)
var spell_fx: SpellFx ## what a spell looks like (phase 10 Part 1), by GameData.SPELLS[k].fx
var _held_deaths := { } # id of a unit a missile in flight kills -> true; it falls when that missile lands (flush_deaths)
var _rock_pool: Array[CPUParticles3D] = [] # finished dust bursts, reused
var _puff_pool: Array[CPUParticles3D] = [] # finished arrow-landing puffs, reused
var _powder_pool: Array[CPUParticles3D] = [] # finished muzzle smoke, reused
var _flash_pool: Array[CPUParticles3D] = [] # finished muzzle flashes, reused
var _flash_mesh: QuadMesh
var _spell_rings: Array[SpellRing] = []
var _spell_mesh: TorusMesh
var _markers := { } # side to its pooled MeshInstance3D markers
var _banners := { } # band key to its Banner
var _banner_stamp := 0
var _banner_texes := { } # icon|colour to its picture
var _banner_frame: ImageTexture
var _banner_bars: ImageTexture # see _bars_tex
var _marker_mesh: ArrayMesh
var _tree_mesh: ArrayMesh
var _tree_mats: Array[ShaderMaterial] = [] # of the trees, see_through
var _reed_mesh: ArrayMesh
var _log_mesh: ArrayMesh
var _tussock_mesh: ArrayMesh
var _leaf_tree_mesh: ArrayMesh
var _dead_tree_mesh: ArrayMesh
var _bush_mesh: ArrayMesh
var _boulder_mesh: ArrayMesh
var _ground_noise: ImageTexture # made once per run, shared by every battle (OPT-26)


## The colour side `side` is drawn in (grey for a side it has none for).
func side_colour(side: int) -> Color:
	return _colours[side] if side < _colours.size() else Color.GRAY


func setup(sim: BattleSim, side_colours: Array[Color]) -> void:
	_sim = sim
	_colours = side_colours
	if renderer == null:
		renderer = UnitRenderer.new()
	if renderer.get_parent() == null:
		add_child(renderer)
	renderer.set(&"multimesh", Settings.multimesh_units) # a stand-in renderer without the property ignores it
	renderer.setup(side_colours)
	if missiles == null:
		missiles = Missiles.new()
		missiles.name = "Missiles"
		missiles.ground = ground_height_at
		missiles.landed.connect(_on_missile_landed)
		add_child(missiles)
	if spell_fx == null:
		spell_fx = SpellFx.new()
		spell_fx.name = "SpellFx"
		spell_fx.ground = ground_height_at
		add_child(spell_fx)
	renderer.set(&"held", _held_deaths) # the renderer lets these units stand though the sim has them dead
	renderer.set(&"ground_height", ground_height_at) # a stand-in renderer without the property ignores it
	renderer.set(&"top_height", wall_top_height_at)
	for f in sim.terrain:
		if f.kind == "hill":
			_hills.append({ pos = f.pos, r = f.r, edge = TerrainShape.outline(f), h = _hill_height(f.r) })
	for b: Dictionary in sim.blocks:
		if b.piece == "wall" or b.piece == "corner":
			_walls.append(b.rect)
		elif b.piece == "tower":
			_towers.append(b.rect)
		elif b.piece == "gate":
			_gates.append(b.rect)
	_build_ground()
	_build_river()
	if sim.kind == "siege":
		city = CityView.new()
		city.name = "City"
		city.ground_height = land_height_at # the town stands on the land, not on its own walls
		add_child(city)
		city.setup(sim.blocks, sim.inner, sim.doors, sim.defender_kind)
		var dress := TownDress.new() # the town around the blocks, looks only
		dress.name = "TownDress"
		add_child(dress)
		dress.setup(sim, _ground_material(TOWN_EARTH, -0.2, 1.0, 0.3), _patch_material(STREET_TINT, -1.0, 0.9, 0.4))
		if not sim.keep.is_empty():
			square = SquareMark.new()
			square.name = "SquareMark"
			add_child(square)
			square.setup(sim, side_colour, land_height_at(sim.keep.pos))
	_build_ladders()
	for i in sim.terrain.size():
		var f: Dictionary = sim.terrain[i]
		var n := _build_feature(f)
		n.name = "%s_%d" % [f.kind, i]
		n.position = Vector3(f.pos.x, 0.0, f.pos.y)
		add_child(n)
		terrain_nodes.append(n)
	_build_atmosphere()


## The besieger's ladders where they stand now (they follow his troops during deployment).
func _build_ladders() -> void:
	for l in ladders:
		remove_child(l)
		l.queue_free()
	ladders.clear()
	_ladders_at = _sim.ladder_spots
	_ladder_tip.resize(_ladders_at.size())
	_ladder_tip.fill(0.0)
	for p in _ladders_at:
		var l := _ladder_node(p, _sim.out_at(p))
		add_child(l)
		ladders.append(l)


## Height in metres where a unit at sim point `p` stands: the top of a tower block (GameData.TOWER_HEIGHT), the walkway
## inside a wall block (GameData.WALL_HEIGHT), the deck of a bridge (BRIDGE_LIFT), else the land.
func ground_height_at(p: Vector2) -> float:
	for r in _towers:
		if r.has_point(p):
			return GameData.TOWER_HEIGHT
	for r in _sim.breaches if _sim != null else []: # the rubble of a breach is ground
		if r.has_point(p):
			return land_height_at(p)
	for r in _walls:
		if r.has_point(p):
			return GameData.WALL_HEIGHT
	for r in _bridges:
		if r.has_point(p):
			return BRIDGE_LIFT
	return land_height_at(p)


## Height in metres where a unit standing on the wall-top at sim point `p` stands: the gatehouse's deck over the gate (the
## sim keeps it on the wall-top there; a unit on the ground in the gateway is `ground_height_at`), else as `ground_height_at`.
func wall_top_height_at(p: Vector2) -> float:
	for r in _gates:
		if r.has_point(p):
			return GameData.GATE_HEIGHT
	return ground_height_at(p)


## Height in metres of the drawn land at sim point `p`: the highest hill mound over it (see _dome_point), else 0.
func land_height_at(p: Vector2) -> float:
	var y := 0.0
	for h: Dictionary in _hills:
		var d2 := p.distance_squared_to(h.pos)
		if d2 < h.r * h.r:
			var e := TerrainShape.radius(h.edge, p - h.pos)
			if d2 < e * e:
				y = maxf(y, h.h * pow(1.0 - d2 / (e * e), 1.5)) # as _patch_mesh
	return y


static func _hill_height(r: float) -> float:
	return clampf(r * HILL_RISE, HILL_HEIGHT.x, HILL_HEIGHT.y)


## Call every frame. blend (0 to 1) is how far the frame lies between the sim's previous and current step, dt the frame
## time. The events of a sim step play on the first call after that step (a different sim.time) and never again.
## When a frame runs several steps the sim only keeps the last step's events: the caller passes `step_events`, the events
## of every step it ran this frame (BUG-56), and then they play instead of the sim's last ones.
func sync(blend: float, dt: float, step_events: Variant = null) -> void:
	var new_step := _sim.time != _last_sim_time
	_last_sim_time = _sim.time
	var evs: Array = []
	_blood_frame = 0
	noises.clear()
	if step_events != null or new_step:
		evs = _sim.events if step_events == null else step_events
		_launch_shots(evs) # before the renderer syncs: a unit a missile kills is held standing
	renderer.sync(_sim.units, blend, dt, _sim.time) # first, so units of this step have their slots when events arrive
	for b: Dictionary in renderer.struck:
		if b.on >= 0:
			noises.append({ by = b.by, on = b.on, at = _sim.units[b.on].pos })
	_follow_banners(dt)
	_band_dust()
	_grow_spell_rings(dt)
	_show_door_progress()
	missiles.step(dt)
	spell_fx.step(dt)
	if square != null:
		square.refresh(_sim, dt)
	if city != null:
		for i in _sim.towers.size():
			if _sim.towers[i].dead: # state, as the gate below
				city.break_tower(i)
				_smoke_start("tower%d" % i, _sim.towers[i].pos)
		for r in _sim.breaches:
			city.break_section(r)
		if _ladders_at != _sim.ladder_spots:
			_build_ladders()
		for k in ladders.size():
			ladders[k].visible = _sim.ladder_down[k] != BattleSim.Ladder.GONE
			var lying := 1.0 if _sim.ladder_down[k] == BattleSim.Ladder.LYING else 0.0
			if _ladder_tip[k] != lying:
				_ladder_tip[k] = move_toward(_ladder_tip[k], lying, dt / LADDER_TIP)
				ladders[k].transform = _ladder_place(_ladders_at[k], _sim.out_at(_ladders_at[k]), _ladder_tip[k] * _ladder_tip[k])
		for k in _sim.gates.size():
			if _sim.gates[k].dead and _sim.gate_opened[k] == 0: # an opened gate is dead to the sim too, but drawn open
				city.break_gate(k) # state, not the gate_break event: a frame of several steps keeps only the last step's events
				_smoke_start("gate%d" % k, _sim.gates[k].pos)
			else:
				city.set_gate_open(_sim.gate_open(k), k)
	if step_events != null or new_step:
		for i in evs.size():
			var e: Dictionary = evs[i]
			if e.kind == "death" and _held_deaths.has(e.id):
				continue # falls when its missile lands
			if e.kind == "hit":
				_hit_fx(e, _flown.has(i))
			if not _flown.has(i):
				renderer.play(e)
			else: # a shot that flies: the shooter draws and looses now, its target flashes when it lands (_on_missile_landed)
				renderer.play({ kind = "hit", attacker = e.attacker, target = -1, ranged = true })
			if e.kind == "spell":
				_show_spell(e)
			elif e.kind == "raise":
				_show_raise(e) # phase 8 Part 2: a short rising ring where the fallen came back
			elif e.kind == "rock":
				_show_rock(e) # phase 8 Part 3: a dust burst where a boulder landed
			elif e.kind == "volley":
				_show_volley(e)
		_rock_flying.clear()


## The winners throw up their arms (see UnitRenderer.cheer).
func cheer(side: int) -> void:
	if renderer.has_method(&"cheer"): # a stand-in renderer may not have it
		renderer.cheer(side)


## Draws the units where the sim put them now, without the slide of a step (see UnitRenderer.snap).
func snap_units() -> void:
	if renderer.has_method(&"snap"): # a stand-in renderer may not have it
		renderer.snap(_sim.units)


## One flat arrow per mark ({anchor, facing}) on the ground at its anchor pointing along its facing, in the side's
## colour; replaces the side's earlier marks. Nodes are pooled per side.
func set_hold_marks(side: int, marks: Array[Dictionary]) -> void:
	if not _markers.has(side):
		_markers[side] = []
	var pool: Array = _markers[side]
	while pool.size() < marks.size():
		var m := MeshInstance3D.new()
		m.mesh = _get_marker_mesh()
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.albedo_color = (_colours[side] if side < _colours.size() else Color.GRAY).lightened(
			MARKER_LIGHTEN
		)
		m.material_override = mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		pool.append(m)
	for i in pool.size():
		var m: MeshInstance3D = pool[i]
		m.visible = i < marks.size()
		if m.visible:
			var p: Vector2 = marks[i].anchor
			var f: Vector2 = marks[i].facing
			m.position = Vector3(p.x, ground_height_at(p) + MARKER_LIFT, p.y)
			m.basis = Basis(Vector3.UP, atan2(f.x, f.y)) # forward is +Z, as for units


## One banner per band ({key, side, pos, icon, state}, see BattleSim.band_banners) a few metres over its centre, a
## billboard: the troop's ink icon on parchment under a strip in the side's colour, in a frame that is amber when
## the band wavers (state 1; an exclamation mark too), flashing red when it runs or crumbles (2; a torn white flag, or cracks), gold when its key is in `selected` (a dict of band
## keys), else dark. Red outranks gold. Under it stand the bars: the men it has left and one's own morale. Nodes are kept by band key and follow the band smoothly (the marks come
## a few times a second); a banner of a band no longer listed goes. Pictures are drawn once per icon and colour.
func set_banners(list: Array[Dictionary], selected: Dictionary) -> void:
	_banner_stamp += 1
	for d in list:
		var k: int = d.key
		var b: Banner = _banners.get(k)
		if b == null:
			b = Banner.new()
			b.root = Node3D.new()
			b.frame = _banner_sprite(_banner_frame_tex(), BANNER_FRAME_SCALE, 0)
			b.plate = _banner_sprite(null, 1.0, 1)
			b.root.add_child(b.frame)
			b.root.add_child(b.plate)
			b.bars = _banner_sprite(_bars_tex(), 1.0, 1)
			b.bars.region_enabled = true
			b.bars.offset.y = -0.5 * (BANNER_PX * BANNER_FRAME_SCALE + BARS_SIZE.y)
			b.root.add_child(b.bars)
			add_child(b.root)
			b.fresh = true
			_banners[k] = b
		b.seen = _banner_stamp
		var p: Vector2 = d.pos
		b.target = Vector3(p.x, ground_height_at(p) + BANNER_LIFT, p.y)
		if b.fresh:
			b.root.position = b.target
			b.last = p
			b.fresh = false
		if b.since > 0.0: # speed from the anchor between marks (the view never writes the sim)
			b.speed = p.distance_to(b.last) / b.since
			b.last = p
			b.since = 0.0
		b.troop = d.get("troop", "")
		b.size = BANNER_MELEE if d.get("doing", "") == "fight" else 1.0
		var sign := InkIcons.morale_sign(d.state, b.troop) # a shape of its own, not only a colour (owner note 23)
		var picture: String = d.icon if sign in ["", "waver"] else "%s+%s" % [d.icon, sign]
		if b.picture != picture or b.side != d.side:
			b.icon = d.icon
			b.side = d.side
			b.picture = picture
			b.plate.texture = _banner_tex(picture, side_colour(b.side))
		if sign == "waver" and b.sign == null:
			b.sign = _banner_sprite(_sign_tex("waver"), 1.0, 2)
			b.sign.offset = Vector2(0.36, 0.42) * BANNER_PX
			b.root.add_child(b.sign)
		if b.sign != null:
			b.sign.visible = sign == "waver"
		b.bars.region_rect = _bars_cell(d.get("men", 1.0), d.get("morale", -1.0))
		b.state = d.state
		b.edge = (
			ROUT_COLOUR if d.state == 2
			else BANNER_GOLD if selected.has(k)
			else WAVER_COLOUR if d.state == 1
			else BANNER_EDGE
		)
		b.frame.modulate = b.edge
	for k: int in _banners.keys():
		if _banners[k].seen != _banner_stamp:
			if _banners[k].dust != null: # its emitter waits for the next moving band
				_banners[k].dust.emitting = false
				_dust_idle.append(_banners[k].dust)
			_banners[k].root.free()
			_banners.erase(k)


## Marks over the places of a town under attack, {icon, pos} each, in a red frame over the wall-top: a defender sees from inside
## the town where they climb and that the gate is struck. `side` is the attacker's.
func set_alarms(list: Array[Dictionary], side: int) -> void:
	while _alarms.size() < list.size():
		var mark := Node3D.new() # not the frame itself: a sprite's colour goes on to its children
		mark.add_child(_banner_sprite(null, 1.0, 3)) # before the banners of the men there
		var frame := _banner_sprite(_banner_frame_tex(), BANNER_FRAME_SCALE, 2)
		frame.modulate = ROUT_COLOUR
		mark.add_child(frame)
		add_child(mark)
		_alarms.append(mark)
	for i in _alarms.size():
		_alarms[i].visible = i < list.size()
		if _alarms[i].visible:
			var p: Vector2 = list[i].pos
			_alarms[i].position = Vector3(p.x, GameData.WALL_HEIGHT + ALARM_LIFT, p.y)
			(_alarms[i].get_child(0) as Sprite3D).texture = _banner_tex(list[i].icon, side_colour(side))


const ALARM_LIFT := 2.0 # metres over the wall-top: higher, and it leaves the picture of a camera inside the town
var _alarms: Array[Node3D] = []


## Banners glide to their band's place (a frame's share of the way, whatever the frame rate).
func _follow_banners(dt: float) -> void:
	var t := 1.0 - exp(-BANNER_FOLLOW * dt)
	for b: Banner in _banners.values():
		b.since += dt
		b.blows_for -= dt
		if b.landed_mark != null:
			b.landed = maxf(b.landed - dt, 0.0)
			b.landed_mark.visible = b.landed > 0.0
		b.root.position = b.root.position.lerp(b.target, t)
		b.root.scale = Vector3.ONE * lerpf(b.root.scale.x, b.size, t)
		if b.state == 2: # broken: its frame flashes white
			var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.001 * ROUT_BEAT)
			b.frame.modulate = ROUT_COLOUR.lerp(Color.WHITE, beat)
		elif b.flash > 0.0:
			b.flash = maxf(b.flash - dt, 0.0)
			b.frame.modulate = b.edge.lerp(b.flash_colour, b.flash / SPELL_TIME)


# --- combat feel: dust under marching bands, charge bursts, blood (phase 10 Part 1 Task 5) -------------------------

const DUST_SPEED := 2.0 # m/s an anchor must move to raise dust; a stopped band raises none
const DUST_AMOUNT := 10 # specks of a foot band's emitter (alive at once); riders' is DUST_RIDER_MULT times
const DUST_RIDER_MULT := 3
const DUST_LIFE := 1.2
const DUST_COLOUR := Color(0.55, 0.5, 0.42, 0.45)
const BLOOD_PER_FRAME := 4 # sprays one frame may start, however many blows land
const BLOOD_POOL := 24 # nodes ever made for blood
const CHARGE_BLOWS := 5 # charge blows of one regiment within CHARGE_SPAN that count as its charge landing: single men who run at a new foe do not
const CHARGE_SPAN := 1.0 # seconds
const CHARGE_MARK_TIME := 2.0 # seconds the mark stands over its banner
const CHARGE_POOL := 12 # nodes ever made for charge bursts
const BLOOD_COLOUR := Color("#4a0c0c") # dark, grim, not gore
const FX_BURSTS := {
	blood = { amount = 5, speed = 2.2, size = 0.12, life = 0.45, colour = BLOOD_COLOUR, cap = BLOOD_POOL, lift = 1.0 },
	charge = { amount = 14, speed = 3.2, size = 0.6, life = 0.9, colour = ROCK_DUST_COLOUR, cap = CHARGE_POOL, lift = 0.5 },
}

## What is to be heard of the last sync, for BattleAudio.play_noises: a blow { by, on, at } as the drawn weapon lands, a shot as it
## leaves the bow and as it strikes { clip, at }.
var noises: Array[Dictionary] = []
var _flown := { } # indexes in this frame's events of the hits whose shot flies a missile
var _blood_frame := 0 # sprays started this frame
var _fx_pools := { blood = [], charge = [] } # finished bursts waiting for reuse
var _fx_made := { blood = 0, charge = 0 } # nodes made per kind (the cap)
var _fx_mesh: SphereMesh
var _puff_mesh: QuadMesh
var _dust_idle: Array[CPUParticles3D] = [] # emitters of bands that left
var burst_starts := { blood = 0, charge = 0 } # test aid: bursts started, by kind
var last_burst_amount := { blood = 0, charge = 0 } # test aid: the specks of the latest one


## Test hook: the dust emitters that are emitting now.
func dust_emitters() -> Array[CPUParticles3D]:
	var out: Array[CPUParticles3D] = []
	for b: Banner in _banners.values():
		if b.dust != null and b.dust.emitting:
			out.append(b.dust)
	return out


## One continuous emitter per band whose anchor moves faster than DUST_SPEED, at its anchor, more for riders; it stops
## when the band does.
func _band_dust() -> void:
	for b: Banner in _banners.values():
		var moving := b.speed > DUST_SPEED
		if b.dust == null:
			if not moving:
				continue
			b.dust = _dust_idle.pop_back() if not _dust_idle.is_empty() else _new_dust_emitter()
		var rider: bool = GameData.UNITS.get(b.troop, { }).get("cls", "") == "cav"
		var n := DUST_AMOUNT * (DUST_RIDER_MULT if rider else 1)
		if b.dust.amount != n:
			b.dust.amount = n
		var at := Vector2(b.root.position.x, b.root.position.z)
		b.dust.position = Vector3(at.x, ground_height_at(at) + ROCK_DUST_HEIGHT, at.y)
		b.dust.emitting = moving


func _new_dust_emitter() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.lifetime = DUST_LIFE
	p.local_coords = false # specks stay where they were raised, so a marching band leaves a trail
	p.direction = Vector3.UP
	p.spread = 35.0
	p.initial_velocity_min = 0.2
	p.initial_velocity_max = 0.9
	p.gravity = Vector3(0, -0.2, 0)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 2.5
	p.scale_amount_min = 0.8
	p.scale_amount_max = 1.6
	var fade := Gradient.new()
	fade.set_color(0, DUST_COLOUR)
	fade.set_color(1, Color(DUST_COLOUR, 0.0))
	p.color_ramp = fade
	p.mesh = _soft_puff()
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p


## A soft round cloud that faces the camera, for dust (hard-edged specks read as flat discs up close).
func _soft_puff() -> QuadMesh:
	if _puff_mesh == null:
		var g := Gradient.new()
		g.set_color(0, Color.WHITE)
		g.set_color(1, Color(1, 1, 1, 0))
		var tex := GradientTexture2D.new()
		tex.gradient = g
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(0.5, 0.0)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		mat.vertex_color_use_as_albedo = true
		mat.albedo_texture = tex
		_puff_mesh = QuadMesh.new()
		_puff_mesh.size = Vector2(1.7, 1.7)
		_puff_mesh.material = mat
	return _puff_mesh


func _fx_speck() -> SphereMesh:
	if _fx_mesh == null:
		_fx_mesh = SphereMesh.new()
		_fx_mesh.radius = 0.5
		_fx_mesh.height = 1.0
		_fx_mesh.radial_segments = 6
		_fx_mesh.rings = 3
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.vertex_color_use_as_albedo = true
		_fx_mesh.material = mat
	return _fx_mesh


## The look of a `hit` event. A charged blow throws a big burst of dust at its target; a melee blow (not a shot that
## flies) sprays a little dark blood, at most BLOOD_PER_FRAME a frame, never on the undead or a structure.
func _hit_fx(e: Dictionary, flown: bool) -> void:
	var t := _sim.units[e.target]
	if e.get("charged", false):
		_fx_burst("charge", t.pos)
		if e.get("impact", 0.0) > 0.0:
			_charge_blow(_sim.units[e.attacker], t.pos)
	if not flown and not t.structure and not GameData.UNITS[t.key].get("undead", false) and _blood_frame < BLOOD_PER_FRAME:
		_blood_frame += 1
		_fx_burst("blood", t.pos)


## Counts a charge blow of `u`'s regiment; at CHARGE_BLOWS of them its charge has landed (owner note 65): a mark over its
## banner and one heavy crash at `at`.
func _charge_blow(u: SimUnit, at: Vector2) -> void:
	var b: Banner = _banners.get(BattleSim.band_key(u))
	if b == null or b.landed > 0.0:
		return
	if b.blows_for <= 0.0:
		b.blows = 0
		b.blows_for = CHARGE_SPAN
	b.blows += 1
	if b.blows < CHARGE_BLOWS:
		return
	b.landed = CHARGE_MARK_TIME
	b.blows_for = 0.0
	noises.append({ clip = "charge_hit", at = at, first = true })
	if b.landed_mark == null:
		b.landed_mark = Node3D.new()
		var plate := _banner_sprite(_banner_tex("charge", side_colour(b.side)), 1.0, 3)
		var frame := _banner_sprite(_banner_frame_tex(), BANNER_FRAME_SCALE, 2)
		frame.modulate = BANNER_GOLD
		for s: Sprite3D in [frame, plate]:
			s.offset.y = BANNER_PX * 1.25
			b.landed_mark.add_child(s)
		b.root.add_child(b.landed_mark)


## A pooled one-shot burst of the kind `kind` (FX_BURSTS) at `at`; none when its pool is empty and its cap is reached.
func _fx_burst(kind: String, at: Vector2) -> void:
	var spec: Dictionary = FX_BURSTS[kind]
	var pool: Array = _fx_pools[kind]
	var p: CPUParticles3D
	if not pool.is_empty():
		p = pool.pop_back()
	elif _fx_made[kind] < spec.cap:
		_fx_made[kind] += 1
		p = CPUParticles3D.new()
		p.one_shot = true
		p.emitting = false
		p.amount = maxi(1, roundi(spec.amount * BURST_SHARE[Settings.detail]))
		p.lifetime = spec.life
		p.explosiveness = 0.95
		p.direction = Vector3.UP
		p.spread = 75.0
		p.initial_velocity_min = spec.speed / 3.0
		p.initial_velocity_max = spec.speed
		p.gravity = Vector3(0, -6.0 if kind == "blood" else -0.6, 0)
		p.scale_amount_min = 0.7 * spec.size
		p.scale_amount_max = 1.5 * spec.size
		if kind == "blood":
			p.color = spec.colour
			p.mesh = _fx_speck()
		else: # dust thins out as it drifts
			var fade := Gradient.new()
			fade.set_color(0, spec.colour)
			fade.set_color(1, Color(spec.colour, 0.0))
			p.color_ramp = fade
			p.mesh = _soft_puff()
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(p)
		p.finished.connect(pool.append.bind(p))
	else:
		return
	p.position = Vector3(at.x, ground_height_at(at) + spec.lift, at.y)
	p.restart()
	burst_starts[kind] += 1
	last_burst_amount[kind] = p.amount


## Breaks the pool cycles (a pooled node's `finished` holds its pool).
## A billboard that shows over units and ground alike; `priority` orders the frame behind its plate.
func _banner_sprite(tex: Texture2D, scale: float, priority: int) -> Sprite3D:
	var sp := Sprite3D.new()
	sp.texture = tex
	sp.pixel_size = BANNER_PIXEL * scale
	sp.fixed_size = true # the same size on the screen whether the camera is near or far
	sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sp.shaded = false
	sp.no_depth_test = true
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	sp.render_priority = priority
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return sp


## The bars under a flag, every look in one picture so a flag costs one node for them: across, the men left (0 to
## BARS_STEPS); down, the morale (row 0 = not shown, a foe's; then 0 to BARS_STEPS), green, amber or red.
func _bars_tex() -> ImageTexture:
	if _banner_bars == null:
		var img := Image.create_empty(BARS_SIZE.x * (BARS_STEPS + 1), BARS_SIZE.y * (BARS_STEPS + 2), false, Image.FORMAT_RGBA8)
		var room := BARS_SIZE.x - 8
		for x in BARS_STEPS + 1:
			for y in BARS_STEPS + 2:
				var at := Vector2i(x, y) * BARS_SIZE
				img.fill_rect(Rect2i(at, Vector2i(BARS_SIZE.x, BARS_SIZE.y if y > 0 else 18)), BANNER_EDGE)
				img.fill_rect(Rect2i(at + Vector2i(4, 4), Vector2i(roundi(float(room * x) / BARS_STEPS), 10)), BANNER_PARCHMENT)
				if y > 0:
					var m := float(y - 1) / BARS_STEPS
					var pen := UnitCard.GOOD.lightened(0.25) if m > 0.5 else (WAVER_COLOUR if m > 0.25 else ROUT_COLOUR)
					img.fill_rect(Rect2i(at + Vector2i(4, 18), Vector2i(roundi(room * m), 8)), pen)
		_banner_bars = ImageTexture.create_from_image(img)
	return _banner_bars


func _bars_cell(men: float, morale: float) -> Rect2:
	var cell := Vector2i(ceili(clampf(men, 0.0, 1.0) * BARS_STEPS), 0 if morale < 0.0 else 1 + ceili(minf(morale, 1.0) * BARS_STEPS))
	return Rect2(cell * BARS_SIZE, BARS_SIZE)


## The plain white square the frame colours (modulate), made once.
func _banner_frame_tex() -> ImageTexture:
	if _banner_frame == null:
		var img := Image.create_empty(BANNER_PX, BANNER_PX, false, Image.FORMAT_RGBA8)
		img.fill(Color.WHITE)
		_banner_frame = ImageTexture.create_from_image(img)
	return _banner_frame


## The banner picture of `icon` for a side colour, drawn once into a small viewport (it is drawn the first frame, then
## kept): parchment, a strip in the side's colour on top, the ink icon below it.
func _banner_tex(icon: String, colour: Color) -> Texture2D:
	var id := "%s|%s" % [icon, colour.to_html()]
	if _banner_texes.has(id):
		return _banner_texes[id]
	var vp := SubViewport.new()
	vp.size = Vector2i(BANNER_PX, BANNER_PX)
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var c := Control.new()
	c.size = Vector2(BANNER_PX, BANNER_PX)
	c.draw.connect(
		func() -> void:
			var sign := icon.get_slice("+", 1) if icon.contains("+") else ""
			c.draw_rect(Rect2(0, 0, BANNER_PX, BANNER_PX), BANNER_PARCHMENT if sign != "rout" else colour.darkened(0.45))
			c.draw_rect(Rect2(0, 0, BANNER_PX, BANNER_PX * 0.26), colour)
			var r := Rect2(BANNER_PX * 0.1, BANNER_PX * 0.3, BANNER_PX * 0.8, BANNER_PX * 0.66)
			if sign != "rout":
				InkIcons.draw(c, r, icon.get_slice("+", 0))
			if sign != "":
				InkIcons.draw(c, Rect2(4, 4, BANNER_PX - 8, BANNER_PX - 8), sign)
	)
	vp.add_child(c)
	add_child(vp)
	# Baked: the picture is a plain texture (blank until the viewport has drawn once) and the viewport is freed (OPT-23).
	var tex := ImageTexture.create_from_image(Image.create_empty(BANNER_PX, BANNER_PX, false, Image.FORMAT_RGBA8))
	_banner_texes[id] = tex
	_bake_banner(vp, tex)
	return tex


## A sign alone on nothing, BANNER_PX * 0.55 wide, drawn once.
func _sign_tex(sign: String) -> Texture2D:
	if _banner_texes.has(sign):
		return _banner_texes[sign]
	var wide := roundi(BANNER_PX * 0.55)
	var vp := SubViewport.new()
	vp.size = Vector2i(wide, wide)
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var c := Control.new()
	c.size = Vector2(wide, wide)
	c.draw.connect(func() -> void: InkIcons.draw(c, Rect2(3, 3, wide - 6, wide - 6), sign))
	vp.add_child(c)
	add_child(vp)
	var tex := ImageTexture.create_from_image(Image.create_empty(wide, wide, false, Image.FORMAT_RGBA8))
	_banner_texes[sign] = tex
	_bake_banner(vp, tex)
	return tex


func _bake_banner(vp: SubViewport, tex: ImageTexture) -> void:
	await RenderingServer.frame_post_draw
	if not is_instance_valid(vp): # the battle ended first
		return
	var img := vp.get_texture().get_image()
	if img != null and not img.is_empty() and img.get_width() == tex.get_width():
		img.convert(Image.FORMAT_RGBA8)
		tex.update(img)
	vp.queue_free()


## Test hooks: the banners shown, the frame colour / node / picture of a band's banner, the banners in a state.
## The band keys of the banners shown.
func banner_keys() -> Array:
	return _banners.keys()


func banner_count() -> int:
	return _banners.size()


func banner_edge(key: int) -> Color:
	return _banners[key].edge if _banners.has(key) else Color.TRANSPARENT


func banner_node(key: int) -> Node3D:
	return _banners[key].root if _banners.has(key) else null


func banner_texture(key: int) -> Texture2D:
	return _banners[key].plate.texture if _banners.has(key) else null


func banners_in_state(state: int) -> int:
	var n := 0
	for b: Banner in _banners.values():
		n += 1 if b.state == state else 0
	return n


## The deployment zone on the ground, `r` without `hole` (no area: none): a thin ink-red outline and a light wash. Replaces an earlier one.
func show_deploy_zone(r: Rect2, hole := Rect2()) -> void:
	hide_deploy_zone()
	_zone = Node3D.new()
	add_child(_zone)
	_zone_outline(r)
	if not hole.has_area():
		_zone_wash(r)
		return
	hole = hole.intersection(r)
	_zone_outline(hole)
	_zone_wash(Rect2(r.position, Vector2(hole.position.x - r.position.x, r.size.y)))
	_zone_wash(Rect2(hole.end.x, r.position.y, r.end.x - hole.end.x, r.size.y))
	_zone_wash(Rect2(hole.position.x, r.position.y, hole.size.x, hole.position.y - r.position.y))
	_zone_wash(Rect2(hole.position.x, hole.end.y, hole.size.x, r.end.y - hole.end.y))


func _zone_outline(r: Rect2) -> void:
	var loop := PackedVector2Array(
		[
			r.position,
			Vector2(r.end.x, r.position.y),
			r.end,
			Vector2(r.position.x, r.end.y),
			r.position,
		],
	)
	_zone.add_child(_ribbon_node(_sampled(loop), ZONE_LINE, ZONE_COLOUR))


func _zone_wash(r: Rect2) -> void:
	if not r.has_area():
		return
	var wash := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = r.size
	wash.mesh = plane
	wash.material_override = _flat(Color(ZONE_COLOUR, ZONE_WASH))
	wash.position = Vector3(r.get_center().x, ZONE_LIFT * 0.5, r.get_center().y)
	wash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_zone.add_child(wash)


func hide_deploy_zone() -> void:
	if _zone != null:
		remove_child(_zone)
		_zone.queue_free()
		_zone = null
	hide_drag_line()


func deploy_zone_visible() -> bool:
	return _zone != null


## The ghost line of a right drag from `a` to `b` (sim points), over the ground.
func show_drag_line(a: Vector2, b: Vector2) -> void:
	hide_drag_line()
	_drag_line = _ribbon_node(_sampled(PackedVector2Array([a, b])), DRAG_LINE, DRAG_COLOUR)
	add_child(_drag_line)


## The formation preview (owner note 67): one mark per man where an order would put him, pointing the way he will look,
## and an arrow per regiment. `p`: OrderPreview's dictionary. One MultiMesh for the whole battle.
func show_marks(p: Dictionary) -> void:
	hide_marks()
	if _marks == null:
		_marks = _marks_node()
		add_child(_marks)
	var places: PackedVector2Array = p.places
	var top: PackedVector2Array = p.top
	var mm := _marks.multimesh
	if mm.instance_count < places.size() + top.size():
		mm.instance_count = places.size() + top.size()
	mm.visible_instance_count = places.size() + top.size()
	for i in places.size():
		var at := places[i]
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, -p.faces[i].angle()), Vector3(at.x, ground_height_at(at) + MARK_LIFT, at.y)))
	for i in top.size():
		var at := top[i]
		var out: Vector2 = _sim.out_at(at)
		mm.set_instance_transform(places.size() + i, Transform3D(Basis(Vector3.UP, -out.angle()), Vector3(at.x, wall_top_height_at(at) + MARK_LIFT, at.y)))
	mark_places = places + top
	_marks.visible = true
	if p.arrows.is_empty():
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for arrow: Array in p.arrows:
		var at: Vector2 = arrow[0]
		var f: Vector2 = arrow[1]
		var across := f.orthogonal()
		var h := ground_height_at(at) + MARK_LIFT
		for q: Vector2 in [at + f * 1.0 + across * 0.9, at + f * 1.0 - across * 0.9, at + f * 3.5]:
			st.add_vertex(Vector3(q.x, h, q.y))
	_arrows = MeshInstance3D.new()
	_arrows.mesh = st.commit()
	_arrows.material_override = _flat(DRAG_COLOUR)
	_arrows.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_arrows)


## The marks stay MARK_HOLD s, then fade away.
func fade_marks() -> void:
	if not marks_visible():
		return
	_mark_fade = create_tween()
	_mark_fade.tween_interval(MARK_HOLD)
	_mark_fade.tween_property(_marks, "transparency", 1.0, MARK_FADE)
	if _arrows != null:
		_mark_fade.parallel().tween_property(_arrows, "transparency", 1.0, MARK_FADE)
	_mark_fade.tween_callback(hide_marks)


func hide_marks() -> void:
	if _mark_fade != null:
		_mark_fade.kill()
		_mark_fade = null
	mark_places = PackedVector2Array()
	if _marks != null:
		_marks.visible = false
		_marks.transparency = 0.0
	if _arrows != null:
		remove_child(_arrows)
		_arrows.queue_free()
		_arrows = null


func marks_visible() -> bool:
	return _marks != null and _marks.visible


## A flat arrowhead pointing +x, light with a dark rim so it reads on grass, snow and stone.
func _marks_node() -> MultiMeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var shape := PackedVector2Array([Vector2(0.55, 0), Vector2(-0.3, 0.36), Vector2(-0.3, -0.36)])
	for layer: Array in [[1.0, MARK_RIM, 0.0], [0.7, MARK_COLOUR, 0.01]]:
		for i in range(1, shape.size() - 1):
			for q: Vector2 in [shape[0], shape[i], shape[i + 1]]:
				st.set_color(layer[1])
				st.add_vertex(Vector3(q.x * layer[0], layer[2], q.y * layer[0]))
	var mat := _flat(Color.WHITE)
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = st.commit()
	mm.mesh.surface_set_material(0, mat)
	var n := MultiMeshInstance3D.new()
	n.name = "FormationMarks"
	n.multimesh = mm
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n


## The ghost line of a Ctrl + right drag: the route so far (sim points, at least two), over the ground.
func show_route_drag(points: PackedVector2Array) -> void:
	hide_drag_line()
	if points.size() >= 2:
		_drag_line = _ribbon_node(_sampled(points), DRAG_LINE, DRAG_COLOUR)
		add_child(_drag_line)


## The routes of the selected regiments, one array per regiment (anchor, then each point to go): a line with a ring on
## each waypoint; an array with no route of two points or more hides them. Replaced on every call (BUG-56: every
## selected regiment, not only the first).
func set_route_lines(lines: Array[PackedVector2Array], attacks: Array[PackedVector2Array] = []) -> void:
	var key := hash([lines, attacks])
	if _route_line != null and key == _route_key: # same routes: keep the meshes (OPT-24)
		return
	_route_key = key
	if _route_line != null:
		remove_child(_route_line)
		_route_line.queue_free()
		_route_line = null
	for points in lines + attacks:
		if points.size() < 2:
			continue
		var colour := ATTACK_COLOUR if points in attacks else ROUTE_COLOUR
		if _route_line == null:
			_route_line = Node3D.new()
			add_child(_route_line)
		var ribbon := _ribbon_node(_sampled(_sim.way_along(points)), DRAG_LINE * 0.7, colour)
		_route_line.add_child(ribbon)
		for k in range(1, points.size()):
			var ring := MeshInstance3D.new()
			var torus := TorusMesh.new()
			torus.inner_radius = 0.9
			torus.outer_radius = 1.3
			ring.mesh = torus
			ring.material_override = _flat(colour)
			ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			ring.position = Vector3(points[k].x, ground_height_at(points[k]) + ZONE_LIFT, points[k].y)
			ribbon.add_child(ring)


## PLAY-06: a ring that closes round a Captain waiting at a stair door (BattleSim.door_progress); hidden when nobody waits.
func _show_door_progress() -> void:
	var who: SimUnit = null
	var progress := 0.0
	for side in _sim.sides:
		if side.hero != null and not side.hero.dead and _sim.door_progress(side.hero) > progress:
			who = side.hero
			progress = _sim.door_progress(who)
	if who == null:
		if _door_ring != null:
			_door_ring.visible = false
		return
	if _door_ring == null:
		_door_ring = MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 1.2
		torus.outer_radius = 1.5
		_door_ring.mesh = torus
		_door_ring.material_override = _flat(ROUTE_COLOUR)
		_door_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_door_ring)
	_door_ring.visible = true
	_door_ring.scale = Vector3.ONE * lerpf(2.2, 1.0, progress)
	_door_ring.position = Vector3(who.pos.x, ground_height_at(who.pos) + ZONE_LIFT, who.pos.y)


func door_ring_visible() -> bool:
	return _door_ring != null and _door_ring.visible


func route_line_visible() -> bool:
	return _route_line != null


func hide_drag_line() -> void:
	if _drag_line != null:
		remove_child(_drag_line)
		_drag_line.queue_free()
		_drag_line = null


func drag_line_visible() -> bool:
	return _drag_line != null


## Draws `rings` ({pos, r, kind, unit}, see Battle.range_rings) as thin rings on the ground, all in one mesh that is
## replaced on every call: own = the unit's side colour light, foe = dark, aura = gold. Own and foe rings also get a
## gradient band just inside the line (RING_BAND m wide, clear at the inner edge), so a zone reads by its edge and the
## middle of the ground stays visible; the war cry stays a ring. Two surfaces: the bands, then the lines over them.
## Stacking is capped by the shape, not by a stencil (BaseMaterial3D stencil does nothing in the Compatibility renderer,
## measured on 4.7.2): only the thin bands can overlap, each at most RING_FILL, and the ground between them stays bare.
func show_rings(rings: Array[Dictionary]) -> void:
	var key := hash(rings)
	if _rings != null and key == _rings_key: # same rings as the last call: keep the mesh (OPT-24)
		return
	hide_rings()
	if rings.is_empty():
		return
	_rings_key = key
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var fverts := PackedVector3Array()
	var fcols := PackedColorArray()
	var fidx := PackedInt32Array()
	for ring: Dictionary in rings:
		var c := RING_AURA
		var zone: bool = ring.kind != "aura"
		if zone:
			var side_col := _colours[_sim.units[ring.unit].side] if _sim.units[ring.unit].side < _colours.size() else Color.GRAY
			c = side_col.lightened(RING_OWN_LIGHTEN) if ring.kind == "own" else side_col.darkened(
				RING_FOE_DARKEN
			)
		var n := maxi(ceili(TAU * ring.r / RING_SEGMENT), 24)
		if zone:
			var inner: float = maxf(ring.r - RING_BAND, 0.0)
			var fbase := fverts.size()
			for i in n:
				var dir := Vector2.from_angle(TAU * i / n)
				for e in [[inner, 0.0], [ring.r, RING_FILL]]:
					var p: Vector2 = ring.pos + dir * e[0]
					fverts.append(Vector3(p.x, land_height_at(p) + RING_FILL_LIFT, p.y))
					fcols.append(Color(c, e[1]))
				var j := fbase + i * 2
				var k := fbase + ((i + 1) % n) * 2
				fidx.append_array([j, j + 1, k, j + 1, k + 1, k])
		var base := verts.size()
		for i in n:
			var dir := Vector2.from_angle(TAU * i / n)
			for w in [-0.5, 0.5]:
				var p: Vector2 = ring.pos + dir * (ring.r + w * RING_WIDTH)
				verts.append(Vector3(p.x, land_height_at(p) + RING_LIFT, p.y))
				cols.append(c)
			var j := base + i * 2
			var k := base + ((i + 1) % n) * 2
			idx.append_array([j, j + 1, k, j + 1, k + 1, k])
	var mesh := ArrayMesh.new()
	if not fidx.is_empty():
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _ring_arrays(fverts, fcols, fidx))
		var fm := _flat(Color.WHITE)
		fm.vertex_color_use_as_albedo = true
		fm.render_priority = 0
		mesh.surface_set_material(0, fm)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _ring_arrays(verts, cols, idx))
	var lm := _flat(Color.WHITE)
	lm.vertex_color_use_as_albedo = true
	lm.render_priority = 1
	mesh.surface_set_material(mesh.get_surface_count() - 1, lm)
	_rings = MeshInstance3D.new()
	_rings.mesh = mesh
	_rings.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_rings)
	_ring_count = rings.size()
	_ring_fill_tris = fidx.size() / 3


func _ring_arrays(verts: PackedVector3Array, cols: PackedColorArray, idx: PackedInt32Array) -> Array:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	return arr


func hide_rings() -> void:
	if _rings != null:
		remove_child(_rings)
		_rings.queue_free()
		_rings = null
		_ring_count = 0
		_ring_fill_tris = 0


func rings_visible() -> bool:
	return _rings != null


func ring_count() -> int:
	return _ring_count


func ring_fill_triangles() -> int:
	return _ring_fill_tris


## Centre of the drawn rings' bounding box (test aid: the mesh follows the bands, not only the data).
func rings_centre() -> Vector3:
	return _rings.mesh.get_aabb().get_center() if _rings != null else Vector3.ZERO


## `pts` (a polyline) with a point at least every RIBBON_STEP metres, so a ribbon follows hills and wall-tops.
func _sampled(pts: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array([pts[0]])
	for i in range(1, pts.size()):
		var n := maxi(ceili(pts[i - 1].distance_to(pts[i]) / RIBBON_STEP), 1)
		for k in range(1, n + 1):
			out.append(pts[i - 1].lerp(pts[i], k / float(n)))
	return out


func _flat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = c
	return m


## A flat strip `width` metres wide along the polyline `pts`, lifted ZONE_LIFT above the ground at each point.
func _ribbon_node(pts: PackedVector2Array, width: float, c: Color) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in pts.size():
		var d := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized().orthogonal() * width * 0.5
		for side in [-1.0, 1.0]:
			var p: Vector2 = pts[i] + d * side
			st.add_vertex(Vector3(p.x, ground_height_at(pts[i]) + ZONE_LIFT, p.y))
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	m.material_override = _flat(c)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m


## Test hook: the side's pooled marker nodes, shown or not (shown ones first, in mark order).
func hold_markers(side: int) -> Array:
	return _markers.get(side, [])


## A spell event (BattleSim._cast): the spell's look (SpellFx, from GameData.SPELLS[k].fx) from the caster to `at`, and
## the target's band banner flashes the spell's colour.
func _show_spell(e: Dictionary) -> void:
	var colour: Color = GameData.SPELLS[e.spell].colour
	var t := _sim.units[e.target]
	var b: Banner = _banners.get(BattleSim.band_key(t)) if t.band != -1 else null
	if b != null:
		b.flash = SPELL_TIME
		b.flash_colour = colour
		b.frame.modulate = colour
	var c := _sim.units[e.caster]
	spell_fx.play(e, Vector3(c.pos.x, ground_height_at(c.pos) + SHOT_HEIGHT * 1.5, c.pos.y), Vector3(e.at.x, ground_height_at(e.at), e.at.y))


## A raise event (BattleSim._spawn_raised, phase 8 Part 2): a short green-grey ring where the fallen came back (the colour
## from data, GameData.RAISE_COLOUR).
func _show_raise(e: Dictionary) -> void:
	_ring_at(e.at, GameData.RAISE_COLOUR, RAISE_RING_RADIUS)


## A rock event (BattleSim._splash, phase 8 Part 3): a one-shot puff of dust where the Rock Thrower's boulder landed. Its
## stone mesh is a small sphere of its own, made once and reused (never a missile).
func _show_rock(e: Dictionary) -> void:
	if _rock_flying.get(e.get("by", -1), 0) > 0: # its boulder flies: the burst comes with the landing (_on_missile_landed), once
		_rock_flying[e.by] -= 1
		return
	_dust(e.at, _rock_pool, 24, 3.0, 1.0)


## The shots of one regiment in one frame: one flash and one bank of smoke along the men who fired, not one a man; one sound too.
func _show_salvo(men: Array[SimUnit]) -> void:
	var dir := Vector2.ZERO
	var mid := Vector2.ZERO
	for u in men:
		dir += u.facing
		mid += u.pos / men.size()
	dir = dir.normalized() if dir != Vector2.ZERO else men[0].facing
	var across := dir.orthogonal()
	var lo := 0.0
	var hi := 0.0
	for u in men:
		lo = minf(lo, (u.pos - mid).dot(across))
		hi = maxf(hi, (u.pos - mid).dot(across))
	var muzzle: Dictionary = GameData.UNITS[men[0].key].muzzle
	var at := mid + dir * float(muzzle.ahead) + across * (lo + hi) * 0.5
	_powder(at, dir, shot_height(men[0]) - SHOT_HEIGHT + float(muzzle.height), hi - lo + float(muzzle.wide), mini(men.size() * (8 if men[0].engine else 1), 24))
	noises.append({ clip = "volley" if men.size() >= 6 or men[0].engine else "musket", at = mid })


## All barrels of a cart at once (BattleSim._volley): a flash along the row of muzzles, a bank of smoke, one sound.
func _show_volley(e: Dictionary) -> void:
	var u: SimUnit = _sim.units[e.attacker]
	var muzzle: Dictionary = GameData.UNITS[u.key].muzzle
	var at := u.pos + u.facing * float(muzzle.ahead)
	_powder(at, u.facing, ground_height_at(at) + float(muzzle.height), muzzle.wide, u.volley.barrels)
	noises.append({ clip = "volley", at = u.pos })


## Flash and smoke of `shots` shots fired from `at` towards `dir`, side by side over `wide` metres, `height` up.
func _powder(at: Vector2, dir: Vector2, height: float, wide: float, shots: int) -> void:
	for smoke: bool in [true, false]:
		var pool := _powder_pool if smoke else _flash_pool
		var p: CPUParticles3D = pool.pop_back() if not pool.is_empty() else _new_powder(smoke, pool)
		p.amount = maxi(2, roundi(shots * (3.5 if smoke else 1.5) * BURST_SHARE[Settings.detail]))
		p.emission_box_extents = Vector3(wide * 0.5, 0.12, 0.1)
		p.transform = Transform3D(Basis.looking_at(Vector3(dir.x, 0, dir.y)), Vector3(at.x, height, at.y))
		p.restart()


func _new_powder(smoke: bool, pool: Array[CPUParticles3D]) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.direction = Vector3.FORWARD
	p.local_coords = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.custom_aabb = AABB(Vector3(-15, -5, -20), Vector3(30, 20, 30))
	var fade := Gradient.new()
	if smoke:
		p.lifetime = POWDER_TIME
		p.explosiveness = 0.93
		p.spread = 16.0
		p.initial_velocity_min = 3.0
		p.initial_velocity_max = 9.0
		p.damping_min = 4.0
		p.damping_max = 6.0
		p.gravity = Vector3(0.35, 0.22, 0.0) # the slight wind of the smoke columns
		p.scale_amount_min = 1.8
		p.scale_amount_max = 3.6
		var grow := Curve.new()
		grow.add_point(Vector2(0.0, 0.25))
		grow.add_point(Vector2(0.25, 0.75))
		grow.add_point(Vector2(1.0, 1.0))
		p.scale_amount_curve = grow
		fade.set_color(0, POWDER_SMOKE)
		fade.set_color(1, Color(POWDER_SMOKE, 0.0))
		fade.add_point(0.35, Color(POWDER_SMOKE, POWDER_SMOKE.a * 0.8))
		p.mesh = _soft_puff()
	else:
		p.lifetime = FLASH_TIME
		p.explosiveness = 0.6 # not quite together: the volley ripples along the row
		p.spread = 10.0
		p.initial_velocity_min = 4.0
		p.initial_velocity_max = 9.0
		p.gravity = Vector3.ZERO
		p.scale_amount_min = 0.35
		p.scale_amount_max = 0.8
		fade.set_color(0, FLASH_COLOUR)
		fade.set_color(1, Color(FLASH_COLOUR.darkened(0.3), 0.0))
		if _flash_mesh == null:
			_flash_mesh = _soft_puff().duplicate(true)
			(_flash_mesh.material as StandardMaterial3D).blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		p.mesh = _flash_mesh
	p.color_ramp = fade
	add_child(p)
	p.finished.connect(pool.append.bind(p))
	return p


## A one-shot burst of `amount` dust specks at `at`, from the pool `pool` (finished bursts wait in it, OPT-25): the rock's
## big burst and an arrow's small puff (PLAY-18) are the same node, so the stone mesh is shared.
func _dust(at: Vector2, pool: Array[CPUParticles3D], amount: int, speed: float, size: float) -> void:
	var p: CPUParticles3D
	if pool.is_empty():
		p = CPUParticles3D.new()
		p.one_shot = true
		p.amount = maxi(1, roundi(amount * BURST_SHARE[Settings.detail]))
		p.lifetime = ROCK_DUST_TIME
		p.explosiveness = 0.95
		p.direction = Vector3.UP
		p.spread = 80.0
		p.initial_velocity_min = speed / 3.0
		p.initial_velocity_max = speed
		p.gravity = Vector3(0, -0.6, 0)
		p.scale_amount_min = 0.7 * size
		p.scale_amount_max = 1.5 * size
		var fade := Gradient.new()
		fade.set_color(0, ROCK_DUST_COLOUR)
		fade.set_color(1, Color(ROCK_DUST_COLOUR, 0.0))
		p.color_ramp = fade
		p.mesh = _soft_puff()
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(p)
		p.finished.connect(pool.append.bind(p))
	else:
		p = pool.pop_back()
	p.position = Vector3(at.x, ground_height_at(at) + ROCK_DUST_HEIGHT, at.y)
	p.restart()


## A pooled flat ring in `colour` round `at`, growing to `radius` and fading over SPELL_TIME (the raise path).
func _ring_at(at: Vector2, colour: Color, radius: float) -> void:
	var r: SpellRing
	for c in _spell_rings:
		if c.life <= 0.0:
			r = c
			break
	if r == null:
		if _spell_mesh == null:
			_spell_mesh = TorusMesh.new()
			_spell_mesh.inner_radius = 0.75
			_spell_mesh.outer_radius = 1.0
			_spell_mesh.rings = 48
			_spell_mesh.ring_segments = 6
		r = SpellRing.new()
		r.mat = StandardMaterial3D.new()
		r.mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		r.mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		r.node = MeshInstance3D.new()
		r.node.mesh = _spell_mesh
		r.node.material_override = r.mat
		r.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(r.node)
		_spell_rings.append(r)
	r.radius = maxf(radius, SPELL_RING_MIN)
	r.mat.albedo_color = colour
	r.node.position = Vector3(at.x, ground_height_at(at) + SPELL_RING_LIFT, at.y)
	r.life = SPELL_TIME
	r.node.visible = true
	_grow_spell_rings(0.0)


## Rings grow from SPELL_RING_START of their radius to all of it and fade out; a finished one hides.
func _grow_spell_rings(dt: float) -> void:
	for r in _spell_rings:
		if r.life <= 0.0:
			continue
		r.life = maxf(r.life - dt, 0.0)
		var k := 1.0 - r.life / SPELL_TIME
		var s := r.radius * lerpf(SPELL_RING_START, 1.0, k)
		r.node.scale = Vector3(s, 0.3, s)
		r.mat.albedo_color.a = 1.0 - k
		r.node.visible = r.life > 0.0


## Test hook: raise rings on screen now.
func visible_spell_rings() -> int:
	var n := 0
	for r in _spell_rings:
		if r.life > 0.0:
			n += 1
	return n


## Height in metres a unit's shot leaves from: the top of a tower (UNITS top), else a little above the ground it stands on.
func shot_height(u: SimUnit) -> float:
	return GameData.UNITS[u.key].get("top", ground_height_at(u.pos) + SHOT_HEIGHT)


## The ranged `hit` events of one frame's events: each flies a missile (a hero's melee hit says ranged too, through its
## long reach: only troops with a `missile` field shoot one). A unit that dies in the same list from a missile that
## flies is held in `_held_deaths`: it stands till the missile lands (a shot never drawn holds nothing).
func _launch_shots(evs: Array) -> void:
	var shot := { } # id of a target a missile flies at
	var guns := { } # band_key: the men of one regiment who shot, for one bank of smoke
	_flown.clear()
	for i in evs.size():
		var e: Dictionary = evs[i]
		if e.kind == "hit" and e.ranged:
			if _show_shot(_sim.units[e.attacker], _sim.units[e.target]):
				shot[e.target] = true
				_flown[i] = true
				var by: SimUnit = _sim.units[e.attacker]
				if by.powder:
					guns.get_or_add(BattleSim.band_key(by), [] as Array[SimUnit]).append(by)
				if not _sim.units[e.attacker].splash.is_empty() and _sim.units[e.target].structure:
					_rock_flying[e.attacker] = _rock_flying.get(e.attacker, 0) + 1
		elif e.kind == "volley":
			for id: int in e.targets:
				if _show_shot(_sim.units[e.attacker], _sim.units[id]):
					shot[id] = true
		elif e.kind == "death" and shot.has(e.id):
			_held_deaths[e.id] = true
	for k: int in guns:
		_show_salvo(guns[k])


## The lift a shot from `a` to `b` needs to clear every wall on its way (owner 2026-12-22: slingers' stones flew through the
## wall). 0.0 in the open, at or from a structure, and for the stone under a man's own feet on a wall-top.
func _wall_lift(from: SimUnit, to: SimUnit, a: Vector3, b: Vector3) -> float:
	if _sim.defender < 0 or from.structure or to.structure:
		return 0.0
	var nav := _sim.nav_for(from.side)
	var dist := from.pos.distance_to(to.pos)
	var lift := 0.0
	var d := WALL_SAMPLE
	while nav != null and d < dist:
		if not (from.on_wall and d < WALL_STAND) and not (to.on_wall and dist - d < WALL_STAND) and nav.is_blocked(from.pos.lerp(to.pos, d / dist)):
			var k := d / dist
			lift = maxf(lift, (GameData.WALL_HEIGHT + WALL_CLEAR - lerpf(a.y, b.y, k)) / (4.0 * k * (1.0 - k)))
		d += WALL_SAMPLE
	return minf(lift, WALL_LIFT_MAX)


## Sends one missile of the shooter's kind from its shot height to the target; false when none flies.
func _show_shot(from: SimUnit, to: SimUnit) -> bool:
	var kind: String = GameData.UNITS[from.key].get("missile", "")
	if kind.is_empty() or from.pos.distance_to(to.pos) < 0.01:
		return false
	var flying := missiles.in_flight()
	var a := Vector3(from.pos.x, shot_height(from) + float(GameData.MISSILES[kind].get("rise", 0.0)), from.pos.y)
	var b := Vector3(to.pos.x, ground_height_at(to.pos) + SHOT_HEIGHT, to.pos.y)
	missiles.launch(kind, a, b, to.id, _wall_lift(from, to, a, b))
	if missiles.in_flight() == flying: # MAX_FLYING is reached
		return false
	if not from.powder: # guns: one sound for all who fired (_show_salvo, _show_volley)
		noises.append({ clip = GameData.MISSILES[kind].loose, at = from.pos })
	return true


func _on_missile_landed(info: Dictionary) -> void:
	renderer.play({ kind = "hit", attacker = -1, target = info.target_id, ranged = true }) # the target flashes as it lands
	var at := Vector2(info.at.x, info.at.z)
	noises.append({ clip = GameData.MISSILES[info.kind].lands, at = at })
	if info.kind == "grenade":
		_dust(at, _rock_pool, 24, 2.2, 0.8)
	if info.target_id < _sim.units.size() and _sim.units[info.target_id].structure:
		_debris(at, info.at.y) # a shot on a wall, gate or tower: chunks and dust
		if info.kind == "rock":
			_dust(at, _rock_pool, 24, 3.0, 1.0) # the Rock Thrower's burst, once, where its boulder lands
		else:
			_dust(at, _puff_pool, PUFF_AMOUNT * 2, 1.6, 0.5)
	else:
		_dust(at, _puff_pool, PUFF_AMOUNT, 1.2, 0.35) # the shot lands on men
	if _held_deaths.erase(info.target_id): # the first missile to land on a held unit lets it fall
		renderer.play({ kind = "death", id = info.target_id })


## Lets every held unit fall now (the battle ends, or a missile was lost): none stays standing for good.
func flush_deaths() -> void:
	for id: int in _held_deaths.keys():
		renderer.play({ kind = "death", id = id })
	_held_deaths.clear()


# --- ground, light, sky, fog ---------------------------------------------------------------------------------------


func _build_ground() -> void:
	var a := _sim.arena
	ground = MeshInstance3D.new()
	ground.name = "Ground"
	var plane := PlaneMesh.new()
	plane.size = a.size
	ground.mesh = plane
	ground.material_override = _ground_material(Color.WHITE, 0.3, 1.0, 1.0)
	ground.position = Vector3(a.get_center().x, 0.0, a.get_center().y)
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF # a flat plane shades nothing
	add_child(ground)
	var outer := MeshInstance3D.new() # darker ground beyond the edge, so the arena does not end in a void
	outer.name = "OuterGround"
	var big := PlaneMesh.new()
	big.size = a.size + Vector2.ONE * 2.0 * OUTER_MARGIN
	outer.mesh = big
	var beyond := _ground_material(Color.WHITE, 0.3, 1.0, 1.0)
	beyond.set_shader_parameter(&"field", Vector4(a.position.x, a.position.y, a.end.x, a.end.y))
	outer.material_override = beyond
	outer.position = Vector3(a.get_center().x, -OUTER_DROP, a.get_center().y)
	outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(outer)
	_grass_tufts = _grass()
	add_child(_grass_tufts)
	_build_surroundings()


## The land beyond the field's edge: thin woods of pines and bare trees from SURROUND_GAP metres out, thicker further off,
## and stones, bushes and logs lying about on the field itself. Looks only; nothing here blocks anyone.
func _build_surroundings() -> void:
	var a := _sim.arena
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var woods: Array[Transform3D] = []
	for i in SURROUND_TREES:
		var out := SURROUND_GAP + (SURROUND_DEPTH - SURROUND_GAP) * sqrt(rng.randf())
		var r := a.grow(out)
		var along := rng.randf() * 2.0 * (r.size.x + r.size.y) # a point on the outline of the field grown by `out`
		var p := r.position
		if along < 2.0 * r.size.x:
			p += Vector2(fmod(along, r.size.x), 0.0 if along < r.size.x else r.size.y)
		else:
			along -= 2.0 * r.size.x
			p += Vector2(0.0 if along < r.size.y else r.size.x, fmod(along, r.size.y))
		if _sim.river.has_area() and absf(p.x - _sim.river.get_center().x) < _sim.river.size.x:
			continue
		woods.append(_stood(rng, p, 0.8, 1.6, -OUTER_DROP))
	var cut := roundi(woods.size() * 0.72)
	add_child(_copies(_get_tree_mesh(), woods.slice(0, cut), rng, "Woods"))
	add_child(_copies(_get_dead_tree_mesh(), woods.slice(cut), rng, "BareWoods"))
	var town := Rect2()
	for b: Dictionary in _sim.blocks:
		town = b.rect if not town.has_area() else town.merge(b.rect)
	var k := 0
	for mesh: ArrayMesh in [_get_boulder_mesh(), _get_bush_mesh(), _get_log_mesh()]:
		var at: Array[Transform3D] = []
		for i in roundi(a.get_area() / LITTER_AREA):
			var p := a.position + Vector2(rng.randf(), rng.randf()) * a.size
			if _sim.terrain_at(p) == "" and not town.grow(4.0).has_point(p) and not _sim.river.has_point(p):
				at.append(_stood(rng, p, 0.3, 0.75, 0.0))
		add_child(_copies(mesh, at, rng, "Litter%d" % k))
		k += 1


func _stood(rng: RandomNumberGenerator, p: Vector2, lo: float, hi: float, y: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(lo, hi)), Vector3(p.x, y, p.y))


## A MultiMeshInstance3D of `mesh` at each of `at`, every copy a little lighter or darker, greener or browner.
func _copies(mesh: Mesh, at: Array[Transform3D], rng: RandomNumberGenerator, title: String) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = at.size()
	for i in at.size():
		mm.set_instance_transform(i, at[i])
		mm.set_instance_color(i, _shade(rng))
	var n := MultiMeshInstance3D.new()
	n.name = title
	n.multimesh = mm
	return n


static func _shade(rng: RandomNumberGenerator) -> Color:
	var v := rng.randf_range(0.72, 1.28)
	var warm := rng.randf_range(-0.06, 0.08)
	return Color(v * (1.0 + warm), v, v * (1.0 - warm))


## Tufts of dry grass over the open ground: none in a terrain feature, on a crossing, in the river or in a town.
func _grass() -> MultiMeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var a := _sim.arena
	var clear: Array[Rect2] = [_sim.river]
	for b: Dictionary in _sim.blocks:
		clear.append(b.rect)
	var town := Rect2()
	for b: Dictionary in _sim.blocks:
		if b.piece != "river":
			town = b.rect if not town.has_area() else town.merge(b.rect)
	clear.append(town)
	var at: Array[Transform3D] = []
	for i in roundi(minf(a.get_area() / GRASS_AREA, GRASS_MAX) * GRASS_SHARE[-1]): # all; apply_graphics shows a share
		var p := a.position + Vector2(rng.randf(), rng.randf()) * a.size
		var turn := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.6, 1.3))
		if _sim.terrain_at(p) == "" and not clear.any(func(r: Rect2) -> bool: return r.has_point(p)):
			at.append(Transform3D(turn, Vector3(p.x, 0.0, p.y)))
	var parts := []
	for i in 10: # a clump of thin blades, the outer ones leaning out
		var lean := Basis(Vector3.UP, i * 2.4) * Basis(Vector3.RIGHT, 0.08 + 0.055 * i)
		var h := 0.75 - 0.035 * i
		parts.append([_cone(0.05, 0.0, h, 3), Transform3D(lean, lean.y * h * 0.45 + lean.z * 0.02 * i), GRASS_COLOUR])
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _join(parts)
	mm.instance_count = at.size()
	for i in at.size():
		mm.set_instance_transform(i, at[i])
	var n := MultiMeshInstance3D.new()
	n.name = "Grass"
	n.multimesh = mm
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n


## The river from sim state: water for each stretch between the crossings, a bridge deck with rails and a ford of
## gravel under thin water. Seven meshes on the crossing preset, built once, no per-frame work.
func _build_river() -> void:
	for b: Dictionary in _sim.blocks:
		if b.piece == "river":
			_add_river_node(_water_node(_past_the_edge(b.rect), 0.0), "Water")
	for c: Dictionary in _sim.crossings:
		if c.kind == "bridge":
			_bridges.append(c.rect)
			_add_river_node(_bridge_node(c.rect), "Bridge")
		else:
			_add_river_node(_ford_node(c.rect), "Ford")


## `rect` drawn on over the outer ground where it touches the arena's edge: the river runs out of sight, not to a square end.
func _past_the_edge(rect: Rect2) -> Rect2:
	var a := _sim.arena
	if rect.position.y <= a.position.y + 0.01:
		rect = rect.grow_side(SIDE_TOP, OUTER_MARGIN)
	if rect.end.y >= a.end.y - 0.01:
		rect = rect.grow_side(SIDE_BOTTOM, OUTER_MARGIN)
	return rect


func _add_river_node(n: Node3D, prefix: String) -> void:
	n.name = "%s_%d" % [prefix, river_nodes.size()]
	add_child(n)
	river_nodes.append(n)


## A node at the middle of `rect` (sim coordinates) holding one water plane (view/water.gdshader); `shallow` 1 makes a ford.
func _water_node(rect: Rect2, shallow: float) -> Node3D:
	var root := Node3D.new()
	var c := rect.get_center()
	root.position = Vector3(c.x, 0.0, c.y)
	var plane := PlaneMesh.new()
	plane.size = rect.size
	var m := ShaderMaterial.new()
	m.shader = WATER_SHADER
	m.set_shader_parameter(&"noise", _get_ground_noise())
	m.set_shader_parameter(&"shallow", shallow)
	root.add_child(_mesh_node(plane, m, WATER_LIFT))
	return root


## A bridge over `rect`: water under it, a plank deck at BRIDGE_LIFT, a rail with posts on each side.
func _bridge_node(rect: Rect2) -> Node3D:
	var root := _water_node(rect, 0.0)
	var plank := BoxMesh.new()
	plank.size = Vector3(0.6, 0.1, rect.size.y - 0.4)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in floori(rect.size.x / 0.7):
		st.append_from(plank, 0, Transform3D(Basis(), Vector3(-rect.size.x / 2.0 + 0.35 + i * 0.7, BRIDGE_LIFT - 0.05, 0.0)))
	root.add_child(_mesh_node(st.commit(), _matte(PLANK_COLOUR)))
	var rails := SurfaceTool.new()
	rails.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rail := BoxMesh.new()
	rail.size = Vector3(rect.size.x, 0.12, 0.15)
	var post := BoxMesh.new()
	post.size = Vector3(0.2, 1.0, 0.2)
	for z in [-rect.size.y / 2.0 + 0.1, rect.size.y / 2.0 - 0.1]:
		rails.append_from(rail, 0, Transform3D(Basis(), Vector3(0.0, BRIDGE_LIFT + 0.95, z)))
		for i in 5:
			rails.append_from(post, 0, Transform3D(Basis(), Vector3(-rect.size.x / 2.0 + 0.3 + i * (rect.size.x - 0.6) / 4.0, BRIDGE_LIFT + 0.45, z)))
	root.add_child(_mesh_node(rails.commit(), _matte(RAIL_COLOUR)))
	return root


## A ford over `rect`: the water shader as shallow gravel and mud (fading into the deep water at both ends) and a few stones.
func _ford_node(rect: Rect2) -> Node3D:
	var root := _water_node(rect, 1.0)
	var rng := RandomNumberGenerator.new()
	var c := rect.get_center()
	rng.seed = hash(Vector2i(roundi(c.x * 10.0), roundi(c.y * 10.0)))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stone := SphereMesh.new()
	stone.radius = 0.25
	stone.height = 0.3
	stone.radial_segments = 6
	stone.rings = 3
	for i in 18:
		var t := Transform3D(Basis().scaled(Vector3.ONE * rng.randf_range(0.6, 1.5)), Vector3(rng.randf_range(-0.4, 0.4) * rect.size.x, WATER_LIFT + 0.03, rng.randf_range(-0.35, 0.35) * rect.size.y))
		st.append_from(stone, 0, t)
	root.add_child(_mesh_node(st.commit(), _matte(STONE_COLOUR)))
	return root


## Shadows and grass by the player's graphics settings; Settings.apply calls it again when they change in a battle.
func apply_graphics() -> void:
	if _sun != null:
		_sun.shadow_enabled = Settings.shadows > 0
		_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if Settings.shadows > 1 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	if _grass_tufts != null:
		var mm := _grass_tufts.multimesh
		mm.visible_instance_count = roundi(mm.instance_count * GRASS_SHARE[Settings.detail] / GRASS_SHARE[-1])


func _build_atmosphere() -> void:
	var sun := DirectionalLight3D.new()
	_sun = sun
	_fill = DirectionalLight3D.new()
	_fill.name = "Fill"
	_fill.rotation_degrees = FILL_ROTATION
	_fill.light_color = FILL_COLOUR
	_fill.light_energy = FILL_ENERGY
	_fill.light_specular = 0.0
	_fill.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY # no second sun in the sky
	add_child(_fill)
	sun.name = "Sun"
	sun.rotation_degrees = SUN_ROTATION
	sun.light_color = SUN_COLOUR
	sun.light_energy = SUN_ENERGY
	sun.directional_shadow_max_distance = SHADOW_DISTANCE
	add_child(sun)
	add_to_group(&"graphics")
	apply_graphics()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = SKY_TOP
	sky_mat.sky_horizon_color = SKY_HORIZON
	sky_mat.ground_horizon_color = SKY_HORIZON
	sky_mat.ground_bottom_color = SKY_HORIZON.darkened(0.3)
	sky_mat.sun_angle_max = 0.0 # overcast: no sun disc
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	_env = env
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = AMBIENT_ENERGY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC # deeper darks, no burnt lights
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL # the fog mode Compatibility supports
	env.fog_light_color = FOG_COLOUR
	env.fog_density = FOG_DENSITY
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	add_child(we)


## Dresses the battle in the sim's weather (WeatherFx): `camera` is what the rain follows. Call once, after setup.
func set_weather(camera: Camera3D) -> void:
	if weather_fx != null:
		return
	weather_fx = WeatherFx.new()
	weather_fx.name = "Weather"
	add_child(weather_fx)
	weather_fx.setup(_sim.weather_key, _env, _sun, camera)
	_fill.light_energy *= _sun.light_energy / SUN_ENERGY # as much darker as the sun

# --- terrain ---------------------------------------------------------------------------------------------------------


func _build_feature(f: Dictionary) -> Node3D:
	var root := Node3D.new()
	var edge := TerrainShape.outline(f)
	match f.kind:
		"hill":
			root.add_child(_mesh_node(_patch_mesh(edge, _hill_height(f.r)), _blend_material(Color.WHITE, 0.62, 1.0, 0.0)))
			root.add_child(_scatter(_get_boulder_mesh(), f, ROCK_AREA, 0.95, 0.4, 1.5, 0.4))
			root.add_child(_scatter(_get_bush_mesh(), f, BUSH_AREA * 3.0, 0.9, 0.5, 1.0, 0.1, 5))
		"forest":
			root.add_child(_mesh_node(_patch_mesh(edge, 0.0), _blend_material(FOREST_GROUND_TINT, 0.1, 1.0, 0.0), 0.02))
			root.add_child(_scatter(_get_tree_mesh(), f, TREE_AREA * 1.7, 0.88, 0.7, 1.35, 0.05))
			root.add_child(_scatter(_get_leaf_tree_mesh(), f, TREE_AREA * 3.6, 0.95, 0.75, 1.25, 0.05, 1))
			root.add_child(_scatter(_get_dead_tree_mesh(), f, TREE_AREA * 14.0, 0.95, 0.8, 1.2, 0.12, 2))
			root.add_child(_scatter(_get_bush_mesh(), f, BUSH_AREA, 1.0, 0.6, 1.3, 0.1, 3))
			root.add_child(_scatter(_get_log_mesh(), f, TREE_AREA * 9.0, 1.0, 0.7, 1.2, 0.06, 4))
		"marsh":
			var bog := _blend_material(MARSH_TINT, 0.35, MARSH_ROUGHNESS, 0.4)
			bog.set_shader_parameter(&"bog", 1.0)
			root.add_child(_mesh_node(_patch_mesh(edge, 0.0), bog, 0.03))
			root.add_child(_scatter(_get_tussock_mesh(), f, REED_AREA * 3.0, 0.95, 0.5, 1.4, 0.1, 6))
			root.add_child(_scatter(_get_log_mesh(), f, TREE_AREA * 14.0, 0.85, 0.7, 1.1, 0.12, 4))
			var reeds := _scatter(_get_reed_mesh(), f, REED_AREA, 0.95, 0.7, 1.3, 0.3)
			reeds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF # tufts too small to read a shadow
			root.add_child(reeds)
			root.add_child(_scatter(_get_dead_tree_mesh(), f, TREE_AREA * 25.0, 0.9, 0.6, 1.0, 0.25, 2))
		"ford":
			pass # drawn with the river
		_:
			push_error("BattleView: no look for terrain kind '%s'" % f.kind)
	return root


## A MultiMeshInstance3D of `mesh` copies spread inside the feature's outline: one per `area` m2, golden-angle spiral with
## a little jitter, seeded from the feature's position so the same feature always looks the same. `tilt` leans copies.
func _scatter(
	mesh: Mesh,
	f: Dictionary,
	area: float,
	spread: float,
	scale_min: float,
	scale_max: float,
	tilt: float,
	salt := 0,
) -> MultiMeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(roundi(f.pos.x * 100.0), roundi(f.pos.y * 100.0))) + salt
	var edge := TerrainShape.outline(f)
	var turn := salt * 0.7 # kinds of one feature do not stand on one spot
	var count := maxi(roundi(TerrainShape.area(f) / area), 3)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = count
	for i in count:
		var ang := i * 2.39996 + turn + rng.randf_range(-0.3, 0.3)
		var rad := TerrainShape.radius(edge, Vector2.from_angle(ang)) * spread * sqrt((i + rng.randf_range(0.1, 0.9)) / count)
		var b := Basis(Vector3.UP, rng.randf() * TAU)
		if tilt > 0.0:
			b *= Basis(Vector3.RIGHT, rng.randf_range(-tilt, tilt)) * Basis(
				Vector3.FORWARD,
				rng.randf_range(-tilt, tilt),
			)
		b = b.scaled_local(Vector3.ONE * rng.randf_range(scale_min, scale_max))
		var off := Vector2(cos(ang), sin(ang)) * rad
		mm.set_instance_transform(i, Transform3D(b, Vector3(off.x, land_height_at(f.pos + off), off.y))) # on the hill, not under it
		mm.set_instance_color(i, _shade(rng))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	return mi


## Where a ladder at `spot` is: against the wall (`tip` 0) or tipped outwards about its foot, down to the ground (1).
func _ladder_place(spot: Vector2, out: Vector2, tip: float) -> Transform3D:
	var at := spot + out * GameData.LADDER_FOOT
	var foot := Vector3(at.x, 0.0, at.y)
	var up := (Vector3(spot.x, GameData.WALL_HEIGHT + LADDER_OVER, spot.y) - foot).normalized()
	var along := Vector3(absf(out.y), 0.0, absf(out.x)) # the rungs run along the wall
	up = up.slerp(Vector3(out.x, 0.02, out.y).normalized(), tip)
	return Transform3D(Basis(along, up, along.cross(up)), foot)


## A ladder against the wall: its top at sim point `spot` (on the wall's outer face) a little over the walkway, its foot
## GameData.LADDER_FOOT out from the wall on the side `out` points to (its sign). Two rails and a rung every LADDER_RUNG.
func _ladder_node(spot: Vector2, out: Vector2) -> MeshInstance3D:
	var at := spot + out * GameData.LADDER_FOOT
	var foot := Vector3(at.x, 0.0, at.y)
	var top := Vector3(spot.x, GameData.WALL_HEIGHT + LADDER_OVER, spot.y)
	var length := foot.distance_to(top)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rail := BoxMesh.new()
	rail.size = Vector3(LADDER_BAR, length, LADDER_BAR)
	for x in [-LADDER_WIDTH / 2.0, LADDER_WIDTH / 2.0]:
		st.append_from(rail, 0, Transform3D(Basis(), Vector3(x, length / 2.0, 0.0)))
	var rung := BoxMesh.new()
	rung.size = Vector3(LADDER_WIDTH, LADDER_BAR * 0.7, LADDER_BAR * 0.7)
	for i in range(1, floori(length / LADDER_RUNG)):
		st.append_from(rung, 0, Transform3D(Basis(), Vector3(0.0, i * LADDER_RUNG, 0.0)))
	var mi := _mesh_node(st.commit(), _matte(LADDER_COLOUR))
	mi.name = "ladder"
	mi.transform = _ladder_place(spot, out, 0.0)
	return mi


func _mesh_node(mesh: Mesh, mat: Material, lift := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position.y = lift
	return mi


func _matte(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 1.0
	return m


## The ground look (view/ground.gdshader) with a tint, how much of it is grass (0 to 1), a roughness and how dark the
## wet patches are (0 to 1). The mesh's vertex colour multiplies in too.
func _ground_material(
	tint: Color,
	grass_cover: float,
	roughness: float,
	puddles: float,
) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = GROUND_SHADER
	m.set_shader_parameter(&"noise", _get_ground_noise())
	m.set_shader_parameter(&"tint", tint)
	m.set_shader_parameter(&"grass_cover", grass_cover)
	m.set_shader_parameter(&"roughness", roughness)
	m.set_shader_parameter(&"puddles", puddles)
	return m


## Three seamless fractal noises in the red, green and blue channels (broad, medium, fine), made once per view.
func _get_ground_noise() -> ImageTexture:
	if _ground_noise == null:
		var channels: Array[Image] = []
		for i in 3:
			var n := FastNoiseLite.new()
			n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
			n.fractal_type = FastNoiseLite.FRACTAL_FBM
			n.fractal_octaves = 3
			n.seed = 7 + i * 101 # fixed: the ground looks the same in every battle
			n.frequency = [0.012, 0.03, 0.09][i]
			channels.append(n.get_seamless_image(NOISE_SIZE, NOISE_SIZE))
		# Interleaved from the channels' bytes: the same texels as 65k get_pixel / set_pixel calls, a fraction of the time.
		var bytes := PackedByteArray()
		bytes.resize(NOISE_SIZE * NOISE_SIZE * 3)
		var datas: Array[PackedByteArray] = []
		for ch in channels:
			ch.convert(Image.FORMAT_L8)
			datas.append(ch.get_data())
		for i in NOISE_SIZE * NOISE_SIZE:
			bytes[i * 3] = datas[0][i]
			bytes[i * 3 + 1] = datas[1][i]
			bytes[i * 3 + 2] = datas[2][i]
		var img := Image.create_from_data(NOISE_SIZE, NOISE_SIZE, false, Image.FORMAT_RGB8, bytes)
		img.generate_mipmaps()
		_ground_noise = ImageTexture.create_from_image(img)
	return _ground_noise


## _ground_material for a flat patch whose edge frays (the shader's `ragged`, _patch_mesh's UV.x).
func _patch_material(tint: Color, grass_cover: float, roughness: float, puddles: float) -> ShaderMaterial:
	var m := _ground_material(tint, grass_cover, roughness, puddles)
	m.set_shader_parameter(&"ragged", 1.0)
	return m


## A feature's ground that turns into the open ground round it at its rim.
func _blend_material(tint: Color, grass_cover: float, roughness: float, puddles: float) -> ShaderMaterial:
	var m := _ground_material(tint, grass_cover, roughness, puddles)
	m.set_shader_parameter(&"blend", 1.0)
	return m


## The ground of a feature inside its outline `edge`: flat, or with `h` > 0 a mound, `h` high at the middle and falling to
## 0 at the edge, flat at both ends (land_height_at). UV.x is the share of the way to the edge.
func _patch_mesh(edge: PackedFloat32Array, h: float) -> ArrayMesh:
	const RINGS := 16
	var n := edge.size()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring in RINGS + 1:
		var k := ring / float(RINGS)
		for s in n:
			var d := Vector2.from_angle(TAU * s / n) * edge[s] * k
			st.set_color(HILL_EDGE_COLOUR.lerp(HILL_TOP_COLOUR, 1.0 - k * k) if h > 0.0 else Color.WHITE)
			st.set_uv(Vector2(k, 0.0))
			st.add_vertex(Vector3(d.x, h * pow(1.0 - k * k, 1.5), d.y))
	for ring in RINGS:
		for s in n:
			var a := ring * n + s
			var b := ring * n + (s + 1) % n
			for i: int in [a, a + n, b + n, a, b + n, b]:
				st.add_index(i)
	st.generate_normals()
	return st.commit()


## Keeps the trees from hiding what stands at `pos` (the Captain the camera follows); INF: every tree is whole.
func see_through(pos: Vector2) -> void:
	for m in _tree_mats:
		m.set_shader_parameter(&"radius", CLEAR_ROUND if pos != Vector2.INF else 0.0)
		if pos != Vector2.INF:
			m.set_shader_parameter(&"hero", Vector3(pos.x, ground_height_at(pos) + 1.0, pos.y))
			m.set_shader_parameter(&"to_sun", _sun.global_basis.z.normalized())


## One mesh of `parts` ([mesh, Transform3D, colour]), a surface per colour. `tree`: it may thin out (see_through).
func _join(parts: Array, tree := false) -> ArrayMesh:
	var out := ArrayMesh.new()
	var tools := { }
	for part: Array in parts:
		if not tools.has(part[2]):
			tools[part[2]] = SurfaceTool.new()
			tools[part[2]].begin(Mesh.PRIMITIVE_TRIANGLES)
		tools[part[2]].append_from(part[0], 0, part[1])
	for c: Color in tools:
		if tree:
			var wood := ShaderMaterial.new()
			wood.shader = TREE_SHADER
			wood.set_shader_parameter(&"albedo", c)
			_tree_mats.append(wood)
			tools[c].set_material(wood)
		else:
			var mat := _matte(c)
			mat.vertex_color_use_as_albedo = true # each copy's own shade (_shade)
			tools[c].set_material(mat)
		tools[c].commit(out)
	return out


func _cone(bottom: float, top: float, height: float, sides := 7) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.bottom_radius = bottom
	m.top_radius = top
	m.height = height
	m.radial_segments = sides
	m.rings = 1
	return m


static func _up(y: float, x := 0.0, z := 0.0, turn := Basis.IDENTITY) -> Transform3D:
	return Transform3D(turn, Vector3(x, y, z))


## A broad-leaved tree, 6 m: a forked trunk under six ragged clumps of leaves.
func _get_leaf_tree_mesh() -> ArrayMesh:
	if _leaf_tree_mesh == null:
		var parts := [[_cone(0.3, 0.14, 3.4, 6), _up(1.7), TREE_TRUNK]]
		for b: Array in [[0.0, 2.6, 1.0], [2.2, 3.0, 0.9], [4.1, 2.8, 1.1]]: # turn, height, lean of a bough
			var turn := Basis(Vector3.UP, b[0]) * Basis(Vector3.RIGHT, b[2])
			parts.append([_cone(0.1, 0.04, 1.6, 4), Transform3D(turn, Vector3(0.0, b[1], 0.0) + turn.y * 0.7), TREE_TRUNK])
		var i := 0
		for b: Array in [[1.35, 4.9, 0.0, 0.0], [1.05, 4.0, 1.1, 0.4], [1.0, 4.2, -0.9, 0.8], [1.05, 3.8, -0.2, -1.1], [0.8, 5.7, 0.4, -0.3], [0.7, 3.5, 0.9, -0.9]]:
			parts.append([_lump(b[0], 0.8, 0.3, i), _up(b[1], b[2], b[3]), LEAF_COLOUR if i % 2 == 0 else LEAF_DARK])
			i += 1
		_leaf_tree_mesh = _join(parts, true)
	return _leaf_tree_mesh


## A bare dead tree: a leaning trunk and three broken boughs.
func _get_dead_tree_mesh() -> ArrayMesh:
	if _dead_tree_mesh == null:
		var parts := [[_cone(0.2, 0.06, 3.4, 5), _up(1.7), DEAD_WOOD]]
		for b: Array in [[1.8, 0.2, 0.9], [2.3, 2.4, 0.8], [2.7, 4.4, 1.0]]: # height, turn, lean
			var turn := Basis(Vector3.UP, b[1]) * Basis(Vector3.RIGHT, b[2])
			parts.append([_cone(0.07, 0.02, 1.3, 4), Transform3D(turn, Vector3(0.0, b[0], 0.0) + turn.y * 0.6), DEAD_WOOD])
		_dead_tree_mesh = _join(parts, true)
	return _dead_tree_mesh


func _get_bush_mesh() -> ArrayMesh:
	if _bush_mesh == null:
		_bush_mesh = _join([
			[_lump(0.55, 0.75, 0.35, 1), _up(0.28), LEAF_DARK],
			[_lump(0.4, 0.8, 0.35, 2), _up(0.24, 0.45, 0.15), LEAF_COLOUR],
			[_lump(0.32, 0.8, 0.35, 3), _up(0.18, -0.3, 0.4), LEAF_COLOUR],
		])
	return _bush_mesh


## A fallen trunk, half sunk, with a broken stub and moss along its back.
func _get_log_mesh() -> ArrayMesh:
	if _log_mesh == null:
		var lie := Basis(Vector3.FORWARD, PI / 2.0 - 0.05)
		_log_mesh = _join([
			[_cone(0.24, 0.17, 2.8, 7), _up(0.14, 0.0, 0.0, lie), DEAD_WOOD],
			[_cone(0.07, 0.02, 0.6, 4), _up(0.4, 0.5, 0.1, Basis(Vector3.RIGHT, 0.6)), DEAD_WOOD],
			[_lump(0.3, 0.45, 0.3, 4), _up(0.27, -0.5, 0.0), LEAF_COLOUR],
		])
	return _log_mesh


## A mossy hump in the bog with a few blades on it.
func _get_tussock_mesh() -> ArrayMesh:
	if _tussock_mesh == null:
		var parts := [[_lump(0.6, 0.45, 0.25, 5), _up(0.05), LEAF_COLOUR]]
		for i in 9:
			var turn := Basis(Vector3.UP, i * 2.4) * Basis(Vector3.RIGHT, 0.15 + 0.07 * i)
			parts.append([_cone(0.035, 0.0, 0.75, 3), Transform3D(turn, Vector3(0.0, 0.2, 0.0) + turn.y * 0.3 + turn.z * 0.03 * i), REED_COLOUR])
		_tussock_mesh = _join(parts)
	return _tussock_mesh


## A boulder and a smaller stone against it, half in the ground.
func _get_boulder_mesh() -> ArrayMesh:
	if _boulder_mesh == null:
		_boulder_mesh = _join([
			[_lump(0.85, 0.75, 0.45, 6), _up(0.2), ROCK_COLOUR],
			[_lump(0.45, 0.7, 0.45, 7), _up(0.08, 0.95, 0.3), ROCK_DARK],
			[_lump(0.28, 0.7, 0.45, 8), _up(0.05, -0.6, 0.75), ROCK_COLOUR],
		])
	return _boulder_mesh


## A pine, 7 m: seven ragged rings of drooping boughs on a brown trunk, a surface per colour.
func _get_tree_mesh() -> ArrayMesh:
	if _tree_mesh == null:
		var parts := [[_cone(0.24, 0.05, 7.0, 6), _up(3.5), TREE_TRUNK]]
		for i in 7:
			var k := i / 6.0
			parts.append([_boughs(lerpf(1.55, 0.35, k), lerpf(1.35, 1.0, k), i), _up(lerpf(1.7, 6.5, k), 0.0, 0.0, Basis(Vector3.UP, i * 0.9)), TREE_FOLIAGE if i % 2 == 0 else TREE_FOLIAGE_TOP])
		_tree_mesh = _join(parts, true)
	return _tree_mesh


## One ring of a pine's drooping boughs: a ragged cone `r` wide and `h` high, its points of uneven length.
static func _boughs(r: float, h: float, salt: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 100 + salt
	const POINTS := 9
	var rim: Array[Vector3] = []
	for i in POINTS * 2:
		var tip := i % 2 == 0
		var d := r * (rng.randf_range(0.82, 1.15) if tip else rng.randf_range(0.42, 0.55))
		var a := TAU * (i + rng.randf_range(-0.2, 0.2)) / (POINTS * 2)
		rim.append(Vector3(cos(a) * d, -h * (rng.randf_range(0.5, 0.65) if tip else 0.3), sin(a) * d))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in rim.size():
		var b := rim[(i + 1) % rim.size()]
		for p: Vector3 in [Vector3.UP * h * 0.4, rim[i], b, Vector3.DOWN * h * 0.25, b, rim[i]]: # above, and the dark underside
			st.add_vertex(p)
	st.generate_normals()
	return st.commit()


## A ball of radius `r` squashed to `flat` of its height, every corner pushed in or out by up to `rough` of the radius: a
## clump of leaves or a stone. Flat faces.
static func _lump(r: float, flat: float, rough: float, salt: int) -> ArrayMesh:
	const RINGS := 5
	const SIDES := 8
	var rng := RandomNumberGenerator.new()
	rng.seed = 200 + salt
	var at: Array[Vector3] = []
	for y in RINGS + 1:
		for s in SIDES:
			var polar := PI * y / RINGS
			var a := TAU * (s + 0.5 * (y % 2)) / SIDES
			var d := r * (1.0 + rng.randf_range(-rough, rough) * (1.0 if y > 0 and y < RINGS else 0.0))
			at.append(Vector3(sin(polar) * cos(a) * d, cos(polar) * d * flat, sin(polar) * sin(a) * d))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for y in RINGS:
		for s in SIDES:
			var a := y * SIDES + s
			var b := y * SIDES + (s + 1) % SIDES
			var tris := [a, a + SIDES, b, b, a + SIDES, b + SIDES]
			if y % 2 == 1:
				tris = [a, b + SIDES, b, a, a + SIDES, b + SIDES]
			for i: int in tris:
				st.add_vertex(at[i])
	st.generate_normals()
	return st.commit()


## A stand of reeds, a few with a brown head.
func _get_reed_mesh() -> ArrayMesh:
	if _reed_mesh == null:
		var parts := []
		for i in 11:
			var turn := Basis(Vector3.UP, i * 2.4) * Basis(Vector3.RIGHT, 0.05 + 0.03 * i)
			var h := 1.2 + 0.2 * (i % 4)
			var foot := Vector3(cos(i * 2.4), 0.0, sin(i * 2.4)) * 0.05 * i
			parts.append([_cone(0.035, 0.0, h, 3), Transform3D(turn, foot + turn.y * h / 2.0), REED_COLOUR])
			if i % 3 == 0: # a bulrush's brown head
				parts.append([_cone(0.06, 0.05, 0.28, 5), Transform3D(turn, foot + turn.y * h * 0.86), TREE_TRUNK])
		_reed_mesh = _join(parts)
	return _reed_mesh


func _get_marker_mesh() -> ArrayMesh:
	if _marker_mesh == null:
		# An arrow lying on the ground, tip at +Z, centred on the point it marks.
		var l := MARKER_LENGTH
		var w := MARKER_WIDTH
		var shaft := w * 0.3
		var head_at := l * 0.1 # z where the head starts
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for p: Vector3 in [
			Vector3(-w / 2, 0, head_at),
			Vector3(w / 2, 0, head_at),
			Vector3(0, 0, l / 2), # head
			Vector3(-shaft / 2, 0, -l / 2),
			Vector3(shaft / 2, 0, -l / 2),
			Vector3(shaft / 2, 0, head_at), # shaft
			Vector3(-shaft / 2, 0, -l / 2),
			Vector3(shaft / 2, 0, head_at),
			Vector3(-shaft / 2, 0, head_at),
		]:
			st.add_vertex(p)
		_marker_mesh = st.commit()
	return _marker_mesh


# --- engine shots: debris and smoke (phase 10 Part 1 Task 3) -----------------------------------------------------------

const DEBRIS_AMOUNT := 14 # chunks of one burst
const DEBRIS_TIME := 1.1 # seconds a burst lives
const DEBRIS_COLOUR := Color("#6b6256")
const SMOKE_MAX := 12 # columns of a battle: a town has few towers and one gate
## Black powder (note 72): a flash of a few frames at the muzzle, then white smoke that is blown out, stops and drifts off.
const POWDER_SMOKE := Color(0.86, 0.85, 0.81, 0.7)
const POWDER_TIME := 4.5 # seconds a puff hangs in the air
const FLASH_TIME := 0.12
const FLASH_COLOUR := Color(1.0, 0.78, 0.36)
const SMOKE_COLOUR := Color(0.16, 0.15, 0.14, 0.6)

var _rock_flying := { } # attacker id -> boulders it flew this frame, whose `rock` event must not burst a second time
var _debris_pool: Array[CPUParticles3D] = [] # finished bursts, reused
var _debris_all: Array[CPUParticles3D] = []
var _debris_mesh: BoxMesh
var _smoke_cols := { } # "tower<i>" / "gate<i>" -> its column; one per broken thing, kept till the battle ends
var _smoke_mesh: SphereMesh
var _smoke_fade: Gradient


func _exit_tree() -> void: # the pools and the emitters' finished signal hold each other: cut those cycles
	for pool: Array in [_rock_pool, _puff_pool, _debris_pool]:
		pool.clear()
	_debris_all.clear()
	_smoke_cols.clear()
	for k: String in _fx_pools: # Task 5's dust, charge and blood pools
		_fx_pools[k].clear()


## A one-shot burst of stone chunks at sim point `at`, `y` metres up, from a pool (no node made once it is warm).
func _debris(at: Vector2, y: float) -> void:
	var p: CPUParticles3D
	if _debris_pool.is_empty():
		if _debris_mesh == null:
			_debris_mesh = BoxMesh.new()
			_debris_mesh.size = Vector3.ONE * 0.3
			var mat := StandardMaterial3D.new()
			mat.vertex_color_use_as_albedo = true
			mat.roughness = 1.0
			_debris_mesh.material = mat
		p = CPUParticles3D.new()
		p.one_shot = true
		p.amount = DEBRIS_AMOUNT
		p.lifetime = DEBRIS_TIME
		p.explosiveness = 1.0
		p.direction = Vector3.UP
		p.spread = 70.0
		p.initial_velocity_min = 3.0
		p.initial_velocity_max = 8.0
		p.gravity = Vector3(0, -18.0, 0)
		p.scale_amount_min = 0.5
		p.scale_amount_max = 1.5
		p.color = DEBRIS_COLOUR
		p.mesh = _debris_mesh
		p.local_coords = false
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(p)
		_debris_all.append(p)
		p.finished.connect(_debris_pool.append.bind(p))
	else:
		p = _debris_pool.pop_back()
	p.position = Vector3(at.x, y, at.y)
	p.restart()


## Test hook: debris bursts still flying.
func debris_bursts() -> int:
	var n := 0
	for p in _debris_all:
		if p.emitting:
			n += 1
	return n


## A smoke column over a broken tower or a dead gate, started once per `key` and left burning till the battle ends.
func _smoke_start(key: String, at: Vector2) -> void:
	if _smoke_cols.has(key) or _smoke_cols.size() >= SMOKE_MAX:
		return
	if _smoke_mesh == null:
		_smoke_fade = Gradient.new()
		_smoke_fade.set_color(0, Color.WHITE)
		_smoke_fade.set_color(1, Color(1, 1, 1, 0))
		_smoke_mesh = SphereMesh.new()
		_smoke_mesh.radius = 0.5
		_smoke_mesh.height = 1.0
		_smoke_mesh.radial_segments = 6
		_smoke_mesh.rings = 3
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.vertex_color_use_as_albedo = true
		_smoke_mesh.material = mat
	var p := CPUParticles3D.new()
	p.amount = 16
	p.lifetime = 5.0
	p.direction = Vector3.UP
	p.spread = 10.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 3.5
	p.gravity = Vector3(0.4, 0.3, 0.0) # a slight wind leans the column
	p.scale_amount_min = 1.5
	p.scale_amount_max = 3.0
	p.color = SMOKE_COLOUR
	p.color_ramp = _smoke_fade
	p.mesh = _smoke_mesh
	p.local_coords = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.position = Vector3(at.x, ground_height_at(at) + 1.5, at.y)
	add_child(p)
	_smoke_cols[key] = p


## Test hook: smoke columns burning.
func smoke_columns() -> int:
	return _smoke_cols.size()
