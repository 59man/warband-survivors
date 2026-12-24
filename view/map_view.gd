class_name MapView
extends Node3D
## The 3D campaign map (phase D Task 6): one ArrayMesh terrain from the MapGrid's cell-corner heights (a corner's height
## is the mean of the four cells that touch it, so the land is smooth and never reads as tiles), the ground kind as a
## vertex-colour blend and roads as a darker track (the vertex colour's alpha, see view/map_terrain.gdshader). Forests
## are one MultiMeshInstance3D, rivers a strip with view/water.gdshader, bridges and fords small meshes, towns the city
## kit and armies the unit models with a banner pin. Fog is one R8 texture, a texel per cell, the terrain shader reads.
##
## It reads the grid and never writes campaign state; every dictionary it takes is a plain copy the screen builds. Cheap:
## no per-cell nodes, one draw call for the terrain and one for every tree in the map.
##
## World mapping: map units map to 3D (x, height, z); MapGrid.origin is cell (0, 0)'s corner, CampaignData.MAP_CELL the
## cell size. The battle camera's tilt is 55 degrees; this node draws nothing that depends on the camera.

signal walked(id: int)

const NO_CELL := Vector2i(-1, -1)
const TEAM_SHADER := preload("res://view/team_colour.gdshader")
const WATER_SHADER := preload("res://view/water.gdshader")
const TERRAIN_SHADER := preload("res://view/map_terrain.gdshader")
const PROP_SHADER := preload("res://view/map_prop.gdshader")
const WEATHER_SHADER := preload("res://view/map_weather.gdshader")
const NOISE_SIZE := 256
const WEATHER_SPAN := 400.0 # metres: a whole region, what WEATHER_RAIN_DIVISOR counts for
const WEATHER_LIFT := 14.0 # metres above the highest ground the weather sheets lie
const WEATHER_FOG_ALPHA := 0.45
const WEATHER_SPREAD := 1.3 # a sheet reaches this much past its region, so that the round banks of two neighbours meet
const WEATHER_RAIN_ALPHA := 0.24
const WEATHER_STORM_ALPHA := 0.4
const WEATHER_RAIN_DIVISOR := 8 # GameData.WEATHER rain (drops a second in a battle) / this = streaks over one 400 m region
const WEATHER_RAIN_SPEED := 40.0 # metres a second
const WEATHER_STREAK := Color(0.78, 0.84, 0.92, 0.55)

# Look tuning (not rules data). Grimdark: cold greens, browns and grey rock.
const WATER_LIFT := 0.25 # metres the river strip lies above the ground
const RIVER_WIDTH := 1.1 * CampaignData.MAP_CELL # metres across a river ribbon
const FORD_LIFT := 0.05 # metres a ford's shallow piece lies above the deep ribbon
const MAP_WATER_DARK := Color("#2c3c44") # the map's water: lighter than a battle's murky green, so it reads from above
const MAP_WATER_LIGHT := Color("#3f5560")
const PATH_LIFT := 0.4 # metres the path ribbon lies above the ground
const REACH_LIFT := 0.2
const PATH_GREEN := Color("#6fae5a")
const PATH_RED := Color("#c25a4a")
const PATH_MARK := Color("#e6c36a")
const PATH_WIDTH := 3.0 # metres
const PATH_MARK_SIZE := 5.0
const REACH_COLOUR := Color(1.0, 1.0, 1.0, 0.14)
const RAID_COLOUR := Color(0.85, 0.28, 0.08, 0.13) # the land a horde may raid
const RAID_EDGE := Color(0.95, 0.38, 0.12, 0.85) # its border
const RAID_EDGE_WIDTH := 0.12 # cells
const ROAD_TEXELS := 4 # per cell of the roads texture
const ROAD_REACH := 0.7 # cells
const TREES_PER_CELL := 6 # of a forest
const TREE_TRUNK := Color("#3a2c1c")
const TREE_FOLIAGE := Color("#26361f")
const UNIT_SCALE := 4.0 # unit models are man-sized; on a 10 m cell they are lifted to read
const FIGURE_SCALE := 3.0 # an army's figure: 0.75 x UNIT_SCALE, standing a bit under a keep (phase 9 UI Task 4)
const PICK_PAD := 8.0 # px round a figure that still picks it
const TOWN_PICK_R := 12.0 # m from a town's middle to the side of what picks it
const FIGURE_MIN_PX := 40.0 # the figure is scaled up so its height on screen never drops below this
const SHIELD_OFFSET := Vector2(110.0, 50.0) # texture pixels: the shield stands right of the feet, a fixed screen distance
const SHIELD_PIXEL := 0.00048 # the men shield and its number: fixed screen size (about 60 px wide)
const BANNER_POLE := Color("#2a2118")
const PIN_HEIGHT := 13.0 # metres the army's banner stands
const PIN_FIGURE := 9.0 # beside a figure this tall; it grows and shrinks with the figure
const PIN_SIZE := 6.0
const CAMP_TENT := Color("#3b342b") # a camp's tents
const CAMP_MARK := Color("#8a2a22") # a camp's strength stakes
const CAMP_SCALE := 2.0 # a camp drawn this many times its tents' size, so it reads beside a town
const TOTEM_WOOD := Color("#5a4326") # an encamped horde's totem pole (phase 8 Part 3 Task 4)
const TOTEM_BONE := Color("#cfc6a8") # the skull on a totem (phase 8 Part 3 Task 4)
const RUIN_CHAR := Color("#221d18") # a burned town's charred timbers (phase 8 Part 3 Task 4)
const LABEL_HEIGHT := 16.0
const TOWN_HOUSES := { village = 5, town = 9, city = 16 } # small houses round the keep
const HOUSE_HEIGHT := 4.5
const TOWN_HEIGHT := { village = 11.0, town = 17.0, city = 23.0 } # metres a town model is scaled to
const BANNER_HEIGHT := { village = 16.0, town = 22.0, city = 28.0 }
const BANNER_SIZE := { village = 6.0, town = 8.0, city = 10.0 }
const BRIDGE_WIDTH := 5.0 # metres between the outer faces of the parapets
const BRIDGE_RISE := 0.10 # how high the deck humps over the middle, share of its length
const BRIDGE_PARAPET := Vector2(0.45, 0.85) # metres thick, high
const BRIDGE_STEPS := 24 # pieces along the deck
const BRIDGE_STONE := Color("#857d6e")
const BRIDGE_DECK := Color("#8a7350") # trodden earth, as the road
const BRIDGE_SHADE := Color("#2b2822") # under the arches
const STONE_COLOUR := Color("#4a4438")
const SUN_COLOUR := Color("#c2d0ea")
const SUN_ENERGY := 1.6
const SUN_ROTATION := Vector3(-33.0, 35.0, 0.0)
const BEYOND := 8.0 # the dark land round the map reaches this many times as far from its middle as the border does
const BEYOND_COLOUR := Color(0.135, 0.136, 0.137) # comes out as the never-seen land does (map_fog)
const SKY_TOP := Color("#4a5260")
const SKY_HORIZON := Color("#7f8890")
const AMBIENT_COLOUR := Color("#8b93a0")
const AMBIENT_ENERGY := 1.1
const FOG_COLOUR := Color("#76808c")
const FOG_DENSITY := 0.00003 # far thinner than a battle: the map is hundreds of metres across and the camera ~1 km off

var grid: MapGrid
var terrain: MeshInstance3D
var trees: MultiMeshInstance3D
## The fog texture's image (one R8 texel per cell: 0 dark, 0.5 greyed, 1 clear); the test reads it.
var fog_image: Image
var fog_texture: ImageTexture
var _fog_bytes := PackedByteArray() # what fog_image holds, one byte per cell

var _corner_h := PackedFloat32Array()
var _cols := 0
var _terrain_mat: ShaderMaterial
var _fog_materials: Array[ShaderMaterial] = [] # terrain, water and props: everything that reads the map fog
## The bridges of the map, one for each road crossing (_find_bridges).
var bridges: Array[Dictionary] = []
var _river_lines: Array = [] # PackedVector2Array centre lines, one per river (smoothed), in map units
var _deep_mesh: ArrayMesh # the deep river ribbon mesh (the test reads it)
var _towns_root: Node3D
var _armies_root: Node3D
var _path_root: Node3D
var _reach_root: Node3D
var _raid_root: Node3D
var _raid_shown := [] # the towns and the reach drawn now
var _water_root: Node3D
var _crossing_root: Node3D
var _atmo_root: Node3D
var _weather_root: Node3D # one node per region with rain, fog or a storm (set_weather)
var _weather_sig := [] # the region side and kinds the weather nodes were built for
var _army_nodes := { } # id -> Node3D
var _figures := { } # id -> {node: Node3D (the figure, pin and shield: scaled up when far), height: float (metres)}
var _figure_view := Transform3D() # the camera the figures were last sized for
var _camps_root: Node3D
var _camp_nodes := { } # camp id -> Node3D
var _town_nodes := { } # city index -> {sig, node}, see _diff_node
var _army_cache := { } # army id -> {sig, node}
var _camp_cache := { } # camp id -> {sig, node}
var _camp_tent: CylinderMesh
var _camp_mark: BoxMesh
var _camp_mats: Array[ShaderMaterial] = [] # the camps' two fogged materials (dropped from the fog list on a new set)
var _army_cells := { } # id -> Vector2i
var _town_cells := { } # city index -> Vector2i
var _town_mat: StandardMaterial3D
var _city_meshes := { } # model path -> Mesh
var _unit_meshes := { } # model key -> Mesh
var _tree_mesh: ArrayMesh
var _noise: ImageTexture


## Draws `grid`: terrain, trees, rivers and crossings, light and sky. Replaces anything drawn before.
func build(g: MapGrid) -> void:
	grid = g
	_cols = grid.size.x + 1
	_corner_heights()
	_clear()
	bridges = []
	_build_terrain()
	_build_trees()
	_build_water()
	_build_crossings()
	_build_atmosphere()
	_init_fog()


## One texel per cell: in sight 1, seen before 0.5, never seen 0. Both arrays are one byte per cell in `grid.idx` order.
func set_fog(seen: PackedByteArray, in_sight: PackedByteArray) -> void:
	if grid == null:
		return
	var bytes := PackedByteArray()
	bytes.resize(grid.size.x * grid.size.y)
	for i in bytes.size():
		bytes[i] = 255 if i < in_sight.size() and in_sight[i] != 0 else (128 if i < seen.size() and seen[i] != 0 else 0)
	if bytes == _fog_bytes: # nothing changed (a click, a selection): no new texture (OPT-19)
		return
	_fog_bytes = bytes
	fog_image.set_data(grid.size.x, grid.size.y, false, Image.FORMAT_R8, bytes)
	fog_texture.update(fog_image) # the same texture object, so no material is rebound


## Places the towns: {city: int, cell: Vector2i, size: String, colour: Color, name: String, style: String (the owner's
## town kit, GameData.town_style; "" or absent the Humans'; a neutral town and a ruin use the base kit)}. A city-kit piece scaled to
## the size, and a banner in the owner's colour. Replaces the earlier towns.
func set_towns(towns: Array[Dictionary]) -> void:
	_town_cells.clear()
	if _towns_root == null:
		_towns_root = Node3D.new()
		_towns_root.name = "Towns"
		add_child(_towns_root)
	var keep := { }
	if grid != null:
		for t: Dictionary in towns:
			var cell: Vector2i = t.cell
			if not grid.inside(cell):
				continue
			var city := int(t.get("city", -1))
			keep[city] = true
			_town_cells[city] = cell
			_diff_node(_town_nodes, city, t, _towns_root, _build_town)
	_drop_missing(_town_nodes, keep)


## One town's node: the keep and its banner, or a ruin.
func _build_town(t: Dictionary) -> Node3D:
	var cell: Vector2i = t.cell
	var size := String(t.get("size", "town"))
	var centre := grid.centre(cell)
	var root := Node3D.new()
	root.position = Vector3(centre.x, ground_height(cell), centre.y)
	if bool(t.get("ruin", false)):
		_add_ruin(root, cell, size) # a horde-burned town: charred timbers, no banner (phase 8 Part 3 Task 4)
		return root
	var mesh := _city_mesh("keep" if size != "village" else "house", String(t.get("style", "")))
	if mesh != null:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = _town_material() # the kit's colours are vertex colours; a bare mesh drew white
		mi.scale = Vector3.ONE * _fit_scale(mesh, float(TOWN_HEIGHT.get(size, 17.0)))
		root.add_child(mi)
	var colour: Color = t.get("colour", Color.GRAY)
	root.add_child(_banner(colour, float(BANNER_HEIGHT.get(size, 22.0)), float(BANNER_SIZE.get(size, 8.0))))
	_add_houses(root, cell, size, String(t.get("style", "")))
	return root


## The town around its keep: a loose ring of small houses, more for a bigger town, on the ground under each.
func _add_houses(root: Node3D, cell: Vector2i, size: String, style: String) -> void:
	var mesh := _city_mesh("house", style)
	if mesh == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(cell)
	var n := int(TOWN_HOUSES.get(size, 9))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = n
	var fit := _fit_scale(mesh, HOUSE_HEIGHT)
	var middle := Vector2(root.position.x, root.position.z)
	for i in n:
		var dir := Vector2.from_angle(TAU * (i + rng.randf_range(-0.3, 0.3)) / n)
		var off := dir * (float(TOWN_HEIGHT.get(size, 17.0)) * 0.75 + 3.0 + rng.randf_range(0.0, 5.0))
		var y := ground_height_at(middle + off) - root.position.y
		var turn := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * fit * rng.randf_range(0.8, 1.2))
		mm.set_instance_transform(i, Transform3D(turn, Vector3(off.x, y, off.y)))
	var mi := MultiMeshInstance3D.new()
	mi.name = "Houses"
	mi.multimesh = mm
	mi.material_override = _town_material()
	root.add_child(mi)


## The diff the three setters share (OPT-20): an entry whose data is unchanged keeps its node, a changed one is rebuilt,
## so selecting an army no longer rebuilds every keep, tent and figure on the map. `cache` is key -> {sig, node}.
func _diff_node(cache: Dictionary, key: int, data: Dictionary, parent: Node3D, build: Callable) -> Node3D:
	var sig := data.hash()
	var old: Variant = cache.get(key)
	if old != null and old.sig == sig:
		return old.node
	if old != null:
		_clear_node(old.node)
	var node: Node3D = build.call(data)
	parent.add_child(node)
	cache[key] = { sig = sig, node = node }
	return node


## Frees the cached nodes whose key is not in `keep`.
func _drop_missing(cache: Dictionary, keep: Dictionary) -> void:
	for key: int in cache.keys():
		if not keep.has(key):
			_clear_node(cache[key].node)
			cache.erase(key)


## A burned town: a low scorched mound with a few charred, leaning timbers, so a ruin reads as a town that was (phase 8
## Part 3 Task 4). Plain materials (a town is drawn only where the viewer has seen it, as its banner is).
func _add_ruin(root: Node3D, cell: Vector2i, size: String) -> void:
	var rng := _cell_rng(cell)
	var char_mat := _matte(RUIN_CHAR, false)
	var soot := SphereMesh.new()
	soot.radius = 4.0
	soot.height = 3.0
	soot.radial_segments = 8
	soot.rings = 3
	var mound := MeshInstance3D.new()
	mound.mesh = soot
	mound.material_override = char_mat
	mound.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mound)
	var beam := BoxMesh.new()
	beam.size = Vector3(15.0, 1.6, 1.6)
	for i in 3: # charred timbers fallen across the fire
		var mi := MeshInstance3D.new()
		mi.mesh = beam
		mi.material_override = char_mat
		mi.position = Vector3((rng.randf() - 0.5) * 6.0, 1.5 + i * 0.6, (rng.randf() - 0.5) * 6.0)
		mi.rotation = Vector3(0.0, rng.randf() * TAU, deg_to_rad(8.0 + rng.randf() * 14.0) * (1.0 if i % 2 == 0 else -1.0))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)


## Places the armies: {id: int, cell: Vector2i, model: String, colour: Color, count: int, selected: bool, men: int
## (0 = no shield), men_text: String (the shield's text, default the number), wounded: int (turns the hero is hurt, 0 = not;
## a red mark above the shield)}. One figure (the hero's model) with a banner
## pin and a men shield, the count as a label when it is more than one. Replaces the earlier armies.
func set_armies(armies: Array[Dictionary]) -> void:
	_army_cells.clear()
	if _armies_root == null:
		_armies_root = Node3D.new()
		_armies_root.name = "Armies"
		add_child(_armies_root)
	var keep := { }
	if grid != null:
		for a: Dictionary in armies:
			var cell: Vector2i = a.cell
			if not grid.inside(cell):
				continue
			var id := int(a.get("id", -1))
			keep[id] = true
			_army_cells[id] = cell
			_army_nodes[id] = _diff_node(_army_cache, id, a, _armies_root, _build_army)
	_drop_missing(_army_cache, keep)
	for id: int in _army_nodes.keys():
		if not keep.has(id):
			_army_nodes.erase(id)
			_figures.erase(id)
	_figure_view = Transform3D() # a new army is sized at the next update_figures, camera still or not
	update_figures()


## One army's node: figure, banner pin, men shield, count and wound marks. Registers its `_figures` entry.
func _build_army(a: Dictionary) -> Node3D:
	var cell: Vector2i = a.cell
	var id := int(a.get("id", -1))
	var centre := spot(cell) # on a river cell: the deck of its bridge
	var root := Node3D.new()
	root.position = Vector3(centre.x, ground_height_at(centre), centre.y)
	var fig := Node3D.new() # figure, pin and shield: scaled up together when the camera is far
	fig.name = "Figure"
	root.add_child(fig)
	var mesh := _unit_mesh(String(a.get("model", "")))
	var height := PIN_HEIGHT
	if mesh != null:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.scale = Vector3.ONE * FIGURE_SCALE
		mi.rotation.y = _cell_rng(cell).randf() * TAU
		var paint := ShaderMaterial.new()
		paint.shader = TEAM_SHADER
		paint.set_shader_parameter(&"side_color", a.get("colour", Color.GRAY))
		mi.material_override = paint
		fig.add_child(mi)
		height = mesh.get_aabb().get_longest_axis_size() * FIGURE_SCALE # a hound is low but long: by its height it grew twice a man's size, banner and all
	_figures[id] = { node = fig, height = height }
	if bool(a.get("camp", false)):
		_add_army_camp(root, cell) # an encamped horde: tents and a totem round its army (phase 8 Part 3 Task 4)
	var colour: Color = a.get("colour", Color.GRAY)
	var pin := _banner(colour.lightened(0.15) if a.get("selected", false) else colour, PIN_HEIGHT, PIN_SIZE)
	if mesh != null: # a banner of one size on the screen, whatever stands under it (update_figures scales both)
		pin.scale = Vector3.ONE * height / PIN_FIGURE
	fig.add_child(pin)
	if int(a.get("men", 0)) > 0:
		root.add_child(_men_shield(String(a.get("men_text", str(int(a.men))))))
	if int(a.get("wounded", 0)) > 0:
		root.add_child(_wound_mark(int(a.wounded)))
	if int(a.get("count", 0)) > 1:
		root.add_child(_count_label(int(a.count)))
	return root


## An encamped horde army: a ring of hide tents round it and a totem pole with a bone skull, so a camp reads beside the
## army (phase 8 Part 3 Task 4). Plain materials (an army is drawn only where the viewer sees it).
func _add_army_camp(root: Node3D, cell: Vector2i) -> void:
	var rng := _cell_rng(cell)
	var tent := CylinderMesh.new()
	tent.top_radius = 0.0
	tent.bottom_radius = 2.6
	tent.height = 5.4
	tent.radial_segments = 5
	tent.rings = 1
	var tent_mat := _matte(CAMP_TENT, false)
	for i in 4:
		var mi := MeshInstance3D.new()
		mi.mesh = tent
		var a := TAU * (float(i) + rng.randf() * 0.25) / 4.0
		mi.position = Vector3(cos(a) * 8.0, tent.height * 0.5, sin(a) * 8.0)
		mi.material_override = tent_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	var pole := CylinderMesh.new()
	pole.top_radius = 0.8
	pole.bottom_radius = 1.1
	pole.height = 15.0
	pole.radial_segments = 6
	pole.rings = 1
	var pmi := MeshInstance3D.new()
	pmi.mesh = pole
	pmi.position = Vector3(0.0, 7.5, -9.0)
	pmi.material_override = _matte(TOTEM_WOOD, false)
	pmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(pmi)
	var skull := SphereMesh.new()
	skull.radius = 1.6
	skull.height = 2.8
	skull.radial_segments = 6
	skull.rings = 4
	var smi := MeshInstance3D.new()
	smi.mesh = skull
	smi.position = Vector3(0.0, 15.4, -9.0)
	smi.material_override = _matte(TOTEM_BONE, false)
	smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(smi)


## Places the neutral camps: {id: int, cell: Vector2i, strength: int}. `strength` is 0 (no mark shown, the camp is not yet
## sized up) to 3 marks. Each camp is a ring of dark tents (more with strength) round a plain grey banner
## (`CampaignData.CAMP_COLOUR`); the tents read the map fog like every prop, so a camp on land never seen is not drawn.
## Replaces the earlier camps.
func set_camps(camps: Array[Dictionary]) -> void:
	if _camps_root == null:
		_camps_root = Node3D.new()
		_camps_root.name = "Camps"
		add_child(_camps_root)
	if _camp_tent == null: # one mesh and one material pair for every camp
		_camp_tent = CylinderMesh.new()
		_camp_tent.top_radius = 0.0
		_camp_tent.bottom_radius = 1.6
		_camp_tent.height = 2.6
		_camp_tent.radial_segments = 5
		_camp_tent.rings = 1
		_camp_mark = BoxMesh.new()
		_camp_mark.size = Vector3(0.9, 1.6, 0.9)
		var tent_mat := _matte(CAMP_TENT) as ShaderMaterial
		var mark_mat := _matte(CAMP_MARK) as ShaderMaterial
		_camp_mats.append_array([tent_mat, mark_mat])
		_apply_fog(tent_mat)
		_apply_fog(mark_mat)
	var keep := { }
	if grid != null:
		for c: Dictionary in camps:
			var cell: Vector2i = c.cell
			if not grid.inside(cell):
				continue
			var id := int(c.get("id", -1))
			keep[id] = true
			_camp_nodes[id] = _diff_node(_camp_cache, id, c, _camps_root, _build_camp)
	_drop_missing(_camp_cache, keep)
	for id: int in _camp_nodes.keys():
		if not keep.has(id):
			_camp_nodes.erase(id)


## One camp's node: a ring of tents, the strength stakes and a grey banner.
func _build_camp(c: Dictionary) -> Node3D:
	var cell: Vector2i = c.cell
	var strength := clampi(int(c.get("strength", 0)), 0, 3)
	var centre := grid.centre(cell)
	var root := Node3D.new()
	root.position = Vector3(centre.x, ground_height(cell), centre.y)
	root.scale = Vector3.ONE * CAMP_SCALE
	var rng := _cell_rng(cell)
	var tents := 2 + strength
	for i in tents:
		var mi := MeshInstance3D.new()
		mi.mesh = _camp_tent
		var a := TAU * (float(i) + rng.randf() * 0.3) / float(tents)
		mi.position = Vector3(cos(a) * 3.2, _camp_tent.height * 0.5, sin(a) * 3.2)
		mi.material_override = _camp_mats[0]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	for i in strength: # the strength marks: a row of red stakes by the banner
		var mi := MeshInstance3D.new()
		mi.mesh = _camp_mark
		mi.position = Vector3((float(i) - (strength - 1) * 0.5) * 1.4, _camp_mark.size.y * 0.5, 1.4)
		mi.material_override = _camp_mats[1]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	root.add_child(_banner(CampaignData.CAMP_COLOUR, PIN_HEIGHT * 0.8 / CAMP_SCALE, PIN_SIZE / CAMP_SCALE))
	return root


## A ribbon along `cells`' centres: green up to `ends[0]`, red after, a mark at every end. Replaces the earlier path.
func show_path(cells: Array[Vector2i], ends: Array[int]) -> void:
	_clear_node(_path_root)
	_path_root = Node3D.new()
	_path_root.name = "Path"
	add_child(_path_root)
	if grid == null or cells.is_empty():
		return
	var green_to := int(ends[0]) if not ends.is_empty() else cells.size() - 1
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var pts := PackedVector2Array()
	var steps: Array[int] = [] # which step of the march each point belongs to
	for i in cells.size():
		var p := spot(cells[i])
		var wet := grid.has(cells[i], MapGrid.BRIDGE) or (i + 1 < cells.size() and grid.has(cells[i + 1], MapGrid.BRIDGE))
		for k in 5 if wet and i + 1 < cells.size() else 1: # over the hump of a bridge in short pieces
			pts.append(p.lerp(spot(cells[mini(i + 1, cells.size() - 1)]), k / 5.0))
			steps.append(i)
	for i in pts.size():
		var p := pts[i]
		var dir := Vector2.RIGHT
		if i + 1 < pts.size():
			dir = pts[i + 1] - p
		elif i > 0:
			dir = p - pts[i - 1]
		if dir.length_squared() < 0.0001:
			dir = Vector2.RIGHT
		var side := dir.normalized().orthogonal() * PATH_WIDTH * 0.5
		var c := PATH_GREEN if steps[i] <= green_to else PATH_RED
		var y := ground_height_at(p) + PATH_LIFT
		verts.append(Vector3(p.x - side.x, y, p.y - side.y))
		cols.append(c)
		verts.append(Vector3(p.x + side.x, y, p.y + side.y))
		cols.append(c)
	for i in pts.size() - 1:
		var a := i * 2
		idx.append_array([a, a + 1, a + 2, a + 1, a + 3, a + 2])
	for e in ends:
		if e < 0 or e >= cells.size():
			continue
		var p := spot(cells[e])
		_add_mark(verts, cols, idx, p, ground_height_at(p) + PATH_LIFT + 0.05)
	_path_root.add_child(_flat_mesh(verts, cols, idx))


## A faint wash over `cells`: the selected army's reach this turn. Replaces the earlier reach.
func show_reach(cells: Array[Vector2i]) -> void:
	_clear_node(_reach_root)
	_reach_root = Node3D.new()
	_reach_root.name = "Reach"
	add_child(_reach_root)
	if grid == null or cells.is_empty():
		return
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var s := CampaignData.MAP_CELL
	for c: Vector2i in cells:
		if not grid.inside(c):
			continue
		var x0 := grid.origin.x + c.x * s
		var z0 := grid.origin.y + c.y * s
		var base := verts.size()
		for o: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]: # each corner on the land's own corner
			verts.append(Vector3(x0 + o.x * s, _corner(c.x + o.x, c.y + o.y) + REACH_LIFT, z0 + o.y * s))
			cols.append(REACH_COLOUR)
		idx.append_array([base, base + 1, base + 3, base + 1, base + 2, base + 3]) # cut as _build_terrain cuts the land
	_reach_root.add_child(_flat_mesh(verts, cols, idx))


## The land where the selected horde may raid (owner note 30): every cell within `reach` cells of a town of `towns`, washed, with one border
## round all of it. No towns: nothing is drawn.
func show_raid(towns: Array[Vector2i], reach: int) -> void:
	if _raid_shown == [towns, reach]:
		return
	_raid_shown = [towns.duplicate(), reach]
	_clear_node(_raid_root)
	_raid_root = Node3D.new()
	_raid_root.name = "Raid"
	add_child(_raid_root)
	var land := { }
	for t in towns:
		for y in range(-reach, reach + 1):
			for x in range(-reach, reach + 1):
				if grid.inside(t + Vector2i(x, y)):
					land[t + Vector2i(x, y)] = true
	if land.is_empty():
		return
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var quad := func(c: Vector2i, from: Vector2, to: Vector2, lift: float, colour: Color) -> void: # a piece of cell `c`, corners in shares of it
		var base := verts.size()
		for o: Vector2 in [from, Vector2(to.x, from.y), to, Vector2(from.x, to.y)]:
			var p := grid.origin + (Vector2(c) + o) * CampaignData.MAP_CELL
			verts.append(Vector3(p.x, _land_height_at(p) + lift, p.y))
			cols.append(colour)
		idx.append_array([base, base + 1, base + 3, base + 1, base + 2, base + 3])
	var w := RAID_EDGE_WIDTH
	for c: Vector2i in land:
		quad.call(c, Vector2.ZERO, Vector2.ONE, REACH_LIFT * 0.8, RAID_COLOUR)
		for side: Array in [[Vector2i(0, -1), Vector2(0, 0), Vector2(1, w)], [Vector2i(0, 1), Vector2(0, 1 - w), Vector2(1, 1)], [Vector2i(-1, 0), Vector2(0, 0), Vector2(w, 1)], [Vector2i(1, 0), Vector2(1 - w, 0), Vector2(1, 1)]]:
			if not land.has(c + side[0]):
				quad.call(c, side[1], side[2], REACH_LIFT * 1.5, RAID_EDGE)
	_raid_root.add_child(_flat_mesh(verts, cols, idx))


## What stands under `screen_pos`: {cell: Vector2i, army: int (-1), city: int (-1)}. The ray of the viewport's current
## camera (a CameraRig's or a Camera3D the caller set) onto the terrain height; the cell is where it lands.
## `prefer`: army ids in order of preference when several stand on the cell (the selected one, then the viewer's own).
## `skip` is an army whose figure does not count: the ground behind the army being ordered stays clickable.
func pick(screen_pos: Vector2, prefer: Array = [], skip := -1) -> Dictionary:
	var miss := { cell = NO_CELL, army = -1, city = -1 }
	if grid == null:
		return miss
	var cam := _camera()
	if cam == null:
		return miss
	var o := cam.project_ray_origin(screen_pos)
	var n := cam.project_ray_normal(screen_pos)
	if n.y >= -0.0001:
		return miss
	var hit = _ray_ground(o, n)
	if hit == null:
		return miss
	var cell := grid.cell_of(Vector2(hit.x, hit.z))
	if not grid.inside(cell):
		return miss
	# the drawn figure counts too, not only the cell under its feet (owner 2026-12-22)
	if not _army_cells.values().has(cell):
		var fig := _figure_at(cam, screen_pos, prefer, skip)
		if fig >= 0:
			cell = _army_cells[fig]
		elif not _town_cells.values().has(cell):
			var town := _town_at(cam, screen_pos)
			if town >= 0:
				cell = _town_cells[town]
	var army := -1
	for id: int in prefer:
		if _army_cells.get(id, NO_CELL) == cell:
			army = id
			break
	if army < 0:
		for id: int in _army_cells:
			if _army_cells[id] == cell:
				army = id
				break
	var city := -1
	for k: int in _town_cells:
		if _town_cells[k] == cell:
			city = k
			break
	return { cell = cell, army = army, city = city }


## The army whose drawn figure (PICK_PAD px round it) lies under `screen_pos`, the nearest one, those of `prefer` first; -1.
func _figure_at(cam: Camera3D, screen_pos: Vector2, prefer: Array, skip: int) -> int:
	var best := -1
	var best_d := INF
	for id: int in _figures:
		var root := (_figures[id].node as Node3D).get_parent() as Node3D
		if id == skip or not _army_cells.has(id) or cam.is_position_behind(root.global_position):
			continue
		var px := figure_px(id)
		var foot := cam.unproject_position(root.global_position)
		var box := Rect2(foot.x - px * 0.5, foot.y - px, px, px).grow(PICK_PAD)
		if not box.has_point(screen_pos):
			continue
		var d := box.get_center().distance_to(screen_pos) - (10000.0 if id in prefer else 0.0)
		if d < best_d:
			best_d = d
			best = id
	return best


## The town whose walls or keep lie under `screen_pos` (from its ground to its banner, TOWN_PICK_R m to each side); -1.
func _town_at(cam: Camera3D, screen_pos: Vector2) -> int:
	var best := -1
	var best_d := INF
	for k: int in _town_cells:
		var c := grid.centre(_town_cells[k])
		var base := Vector3(c.x, ground_height(_town_cells[k]), c.y)
		if cam.is_position_behind(base):
			continue
		var foot := cam.unproject_position(base)
		var r := maxf(foot.distance_to(cam.unproject_position(base + cam.global_basis.x * TOWN_PICK_R)), PICK_PAD)
		var top := cam.unproject_position(town_top(k, "")).y
		var box := Rect2(foot.x - r, top, r * 2.0, maxf(foot.y - top, 0.0) + r * 0.6)
		var d := foot.distance_to(screen_pos)
		if box.has_point(screen_pos) and d < best_d:
			best_d = d
			best = k
	return best


## Walks the army's node over the cells' centres at the ground height in `seconds`, then emits `walked(id)`. Ends exactly
## on the last cell. Does nothing (and emits at once) when the army has no node or the node is not in the tree.
func walk(id: int, cells: Array[Vector2i], seconds: float) -> void:
	if cells.is_empty() or not _army_nodes.has(id):
		return
	if not is_inside_tree():
		_place_army(id, cells, 1.0)
		walked.emit.call_deferred(id)
		return
	var t := create_tween()
	t.tween_method(
		func(k: float) -> void:
			_place_army(id, cells, k),
		0.0,
		1.0,
		seconds,
	)
	t.finished.connect(
		func() -> void:
			_place_army(id, cells, 1.0)
			walked.emit.call_deferred(id)
	)


## Where an army on cell `c` stands and its march line runs (map units): the cell's centre; on the cells of a river that a bridge lets it over, the
## bridge's deck.
func spot(c: Vector2i) -> Vector2:
	var p := grid.centre(c)
	if not grid.has(c, MapGrid.RIVER) or not grid.has(c, MapGrid.BRIDGE):
		return p
	var best := p
	var near := 4.0 * CampaignData.MAP_CELL
	for b in bridges:
		var q := Geometry2D.get_closest_point_to_segment(p, b.from, b.to)
		if q.distance_to(p) < near:
			near = q.distance_to(p)
			best = q
	return best


## Height in metres of what one stands on at cell `c`'s centre: the drawn land, or a bridge's deck.
func ground_height(c: Vector2i) -> float:
	if grid == null or not grid.inside(c):
		return 0.0
	return ground_height_at(grid.centre(c))


## Height in metres of what one stands on at a world point (map units): the drawn land, or a bridge's deck over it.
func ground_height_at(p: Vector2) -> float:
	var y := _land_height_at(p)
	for b in bridges:
		var along: Vector2 = b.to - b.from
		var t: float = (p - b.from).dot(along) / along.length_squared()
		if t >= 0.0 and t <= 1.0 and absf((p - b.from).dot(along.normalized().orthogonal())) <= BRIDGE_WIDTH * 0.5:
			y = maxf(y, _deck_height(b, t))
	return y


## Height in metres of the drawn land at a world point, bilinear over the corner heights.
func _land_height_at(p: Vector2) -> float:
	if grid == null:
		return 0.0
	var u := clampf((p.x - grid.origin.x) / CampaignData.MAP_CELL, 0.0, float(grid.size.x))
	var v := clampf((p.y - grid.origin.y) / CampaignData.MAP_CELL, 0.0, float(grid.size.y))
	var i := clampi(floori(u), 0, grid.size.x - 1)
	var j := clampi(floori(v), 0, grid.size.y - 1)
	var top := lerpf(_corner(i, j), _corner(i + 1, j), u - i)
	var bot := lerpf(_corner(i, j + 1), _corner(i + 1, j + 1), u - i)
	return lerpf(top, bot, v - j)


# --- test hooks -----------------------------------------------------------------------------------------------------

## The node drawing army `id`, or null.
func army_node(id: int) -> Node3D:
	return _army_nodes.get(id)


## The deep river ribbon mesh (null when the map has no river).
func river_mesh() -> ArrayMesh:
	return _deep_mesh


## Every material that reads the map fog (terrain, water and the props).
func fog_materials() -> Array[ShaderMaterial]:
	return _fog_materials


## The materials of the map props that read the fog: the tree, the bridge and the ford stones. Missing kinds are left out.
func prop_materials() -> Array:
	var out: Array = []
	if _tree_mesh != null:
		out.append(_tree_mesh.surface_get_material(0))
	if _crossing_root != null:
		for name in ["Bridges", "FordStones"]:
			var n := _crossing_root.get_node_or_null(name)
			if n != null:
				var mesh: Mesh = (n as MeshInstance3D).mesh
				for s in mesh.get_surface_count():
					out.append(mesh.surface_get_material(s))
	return out


# --- terrain --------------------------------------------------------------------------------------------------------

func _corner_heights() -> void:
	_corner_h.resize(_cols * (grid.size.y + 1))
	for j in grid.size.y + 1:
		for i in _cols:
			var sum := 0.0
			var n := 0
			for dy in [-1, 0]:
				for dx in [-1, 0]:
					var c := Vector2i(i + dx, j + dy)
					if grid.inside(c):
						sum += grid.height[grid.idx(c)]
						n += 1
			_corner_h[j * _cols + i] = sum / n if n > 0 else 0.0


func _corner(i: int, j: int) -> float:
	return _corner_h[j * _cols + i]


## A corner's normal from the height field's gradient (not the winding), so hills read from above.
func _corner_normal(i: int, j: int) -> Vector3:
	var left := _corner(maxi(i - 1, 0), j)
	var right := _corner(mini(i + 1, grid.size.x), j)
	var down := _corner(i, maxi(j - 1, 0))
	var up := _corner(i, mini(j + 1, grid.size.y))
	return Vector3(left - right, 2.0 * CampaignData.MAP_CELL, down - up).normalized()


func _build_terrain() -> void:
	var w := grid.size.x + 1
	var h := grid.size.y + 1
	var verts := PackedVector3Array()
	verts.resize(w * h)
	var normals := PackedVector3Array()
	normals.resize(w * h)
	for j in h:
		for i in w:
			var k := j * w + i
			verts[k] = Vector3(
				grid.origin.x + i * CampaignData.MAP_CELL,
				_corner(i, j),
				grid.origin.y + j * CampaignData.MAP_CELL,
			)
			normals[k] = _corner_normal(i, j)
	var idx := PackedInt32Array()
	idx.resize(grid.size.x * grid.size.y * 6)
	var k := 0
	for j in grid.size.y:
		for i in grid.size.x:
			var a := j * w + i
			var b := a + 1
			var c := a + w
			var d := c + 1
			idx[k] = a
			idx[k + 1] = b
			idx[k + 2] = c
			idx[k + 3] = b
			idx[k + 4] = d
			idx[k + 5] = c
			k += 6
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = normals
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_terrain_mat = ShaderMaterial.new()
	_terrain_mat.shader = TERRAIN_SHADER
	_terrain_mat.set_shader_parameter(&"kinds", ImageTexture.create_from_image(_kinds_image()))
	_terrain_mat.set_shader_parameter(&"roads", ImageTexture.create_from_image(_roads_image()))
	_terrain_mat.set_shader_parameter(&"noise", _get_noise())
	_fog_materials.append(_terrain_mat)
	terrain = MeshInstance3D.new()
	terrain.name = "Terrain"
	terrain.mesh = mesh
	terrain.material_override = _terrain_mat
	add_child(terrain)
	_build_beyond(verts, w, h)


## Dark land never seen all round the map, from its border (`verts`, `w` x `h` corners) out into the haze: without it a camera
## zoomed out looks past the edge into an empty grey sky.
func _build_beyond(verts: PackedVector3Array, w: int, h: int) -> void:
	var ring := PackedInt32Array() # the border's corners, once round
	for i in w:
		ring.append(i)
	for j in range(1, h):
		ring.append(j * w + w - 1)
	for i in range(w - 2, -1, -1):
		ring.append((h - 1) * w + i)
	for j in range(h - 2, -1, -1):
		ring.append(j * w)
	var mid := (verts[0] + verts[w * h - 1]) / 2.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	st.set_normal(Vector3.UP)
	for k in ring:
		var v := verts[k]
		var far := mid + (v - mid) * BEYOND
		st.add_vertex(v)
		st.add_vertex(Vector3(far.x, 0.0, far.z))
	var mat := StandardMaterial3D.new()
	mat.albedo_color = BEYOND_COLOUR
	mat.roughness = 1.0
	mat.metallic_specular = 0.0
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var land := MeshInstance3D.new()
	land.name = "Beyond"
	land.mesh = st.commit()
	land.material_override = mat
	add_child(land)


## What the terrain shader draws each cell as: one texel per cell, r hills, g forest, b marsh.
func _kinds_image() -> Image:
	var img := Image.create_empty(grid.size.x, grid.size.y, false, Image.FORMAT_RGB8)
	for y in grid.size.y:
		for x in grid.size.x:
			var c := Vector2i(x, y)
			var k := grid.ground_at(c)
			img.set_pixel(x, y, Color(float(k == "hills"), float(k == "forest"), float(k == "marsh")))
	return img


## The roads as lines from each road cell to its neighbours, ROAD_TEXELS a cell: 1 on the line, 0 at ROAD_REACH cells from it
## (one texel a cell broke a diagonal road into beads).
func _roads_image() -> Image:
	var w := grid.size.x * ROAD_TEXELS
	var h := grid.size.y * ROAD_TEXELS
	var bytes := PackedByteArray()
	bytes.resize(w * h)
	var reach := ROAD_REACH * ROAD_TEXELS
	for y in grid.size.y:
		for x in grid.size.x:
			var c := Vector2i(x, y)
			if not grid.has(c, MapGrid.ROAD):
				continue
			for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(-1, 1)]:
				if not grid.has(c + d, MapGrid.ROAD):
					continue
				if d.x != 0 and d.y != 0 and (grid.has(c + Vector2i(d.x, 0), MapGrid.ROAD) or grid.has(c + Vector2i(0, d.y), MapGrid.ROAD)):
					continue # the road goes round this corner
				var a := (Vector2(c) + Vector2(0.5, 0.5)) * ROAD_TEXELS
				var b := a + Vector2(d) * ROAD_TEXELS
				for ty in range(maxi(floori(a.y - reach), 0), mini(ceili(b.y + reach), h)):
					for tx in range(maxi(floori(minf(a.x, b.x) - reach), 0), mini(ceili(maxf(a.x, b.x) + reach), w)):
						var q := Vector2(tx + 0.5, ty + 0.5)
						var v := int(255.0 * maxf(1.0 - q.distance_to(Geometry2D.get_closest_point_to_segment(q, a, b)) / reach, 0.0))
						if v > bytes[ty * w + tx]:
							bytes[ty * w + tx] = v
	return Image.create_from_data(w, h, false, Image.FORMAT_R8, bytes)


# --- trees ----------------------------------------------------------------------------------------------------------

func _build_trees() -> void:
	var cells: Array[Vector2i] = []
	for y in grid.size.y:
		for x in grid.size.x:
			var c := Vector2i(x, y)
			if grid.ground_at(c) == "forest" and not grid.has(c, MapGrid.ROAD) and not grid.has(c, MapGrid.RIVER):
				cells.append(c)
	if cells.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _get_tree_mesh()
	mm.instance_count = cells.size() * TREES_PER_CELL
	var rng: RandomNumberGenerator
	for i in mm.instance_count:
		@warning_ignore("integer_division")
		var c: Vector2i = cells[i / TREES_PER_CELL]
		if i % TREES_PER_CELL == 0:
			rng = _cell_rng(c)
		var at := grid.centre(c) + Vector2(rng.randf_range(-0.55, 0.55), rng.randf_range(-0.55, 0.55)) * CampaignData.MAP_CELL
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled_local(Vector3.ONE * rng.randf_range(0.9, 1.9))
		mm.set_instance_transform(
			i,
			Transform3D(
				b,
				Vector3(at.x, ground_height_at(at), at.y),
			),
		)
	trees = MultiMeshInstance3D.new()
	trees.name = "Trees"
	trees.multimesh = mm
	trees.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(trees)


## One tree: a dark cone on a brown trunk, two surfaces so each has its colour.
func _get_tree_mesh() -> ArrayMesh:
	if _tree_mesh == null:
		var trunk := CylinderMesh.new()
		trunk.top_radius = 0.15
		trunk.bottom_radius = 0.22
		trunk.height = 1.0
		trunk.radial_segments = 6
		trunk.rings = 1
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 1.1
		cone.height = 3.6
		cone.radial_segments = 8
		cone.rings = 1
		_tree_mesh = ArrayMesh.new()
		for part: Array in [[trunk, 0.5, TREE_TRUNK], [cone, 2.2, TREE_FOLIAGE]]:
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			st.append_from(part[0], 0, Transform3D(Basis.IDENTITY, Vector3(0.0, part[1], 0.0)))
			st.set_material(_matte(part[2]))
			st.commit(_tree_mesh)
	return _tree_mesh


# --- rivers, bridges and fords --------------------------------------------------------------------------------------

func _build_water() -> void:
	_water_root = Node3D.new()
	_water_root.name = "Water"
	add_child(_water_root)
	_river_lines = _make_river_lines()
	_deep_mesh = _deep_river_mesh()
	if _deep_mesh != null:
		_water_root.add_child(_water_node(_deep_mesh, 0.0))
	var ford := _ford_mesh()
	if ford != null:
		_water_root.add_child(_water_node(ford, 1.0))


## The centre line of every river: the chain cells' centres in order, smoothed with two Chaikin rounds (ends kept).
func _make_river_lines() -> Array:
	var lines: Array = []
	for cells: Array in grid.rivers:
		if cells.size() < 2:
			continue
		var pts := PackedVector2Array()
		for c: Vector2i in cells:
			pts.append(grid.centre(c))
		lines.append(_chaikin(_chaikin(pts)))
	return lines


## Chaikin corner cutting: each segment becomes its 1/4 and 3/4 points, the two ends kept.
func _chaikin(pts: PackedVector2Array) -> PackedVector2Array:
	if pts.size() < 3:
		return pts
	var out := PackedVector2Array()
	out.append(pts[0])
	for i in pts.size() - 1:
		out.append(pts[i].lerp(pts[i + 1], 0.25))
		out.append(pts[i].lerp(pts[i + 1], 0.75))
	out.append(pts[pts.size() - 1])
	return out


## The deep water: one triangle strip RIVER_WIDTH across each smoothed river line, at the ground height + WATER_LIFT.
## One surface per river, so the strips never join. Null when the map has no river.
func _deep_river_mesh() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var any := false
	for line: PackedVector2Array in _river_lines:
		var st := _ribbon(line, RIVER_WIDTH, WATER_LIFT)
		if st != null:
			st.commit(mesh)
			any = true
	return mesh if any else null


## The fords: a short shallow ribbon over each FORD cell, one cell long, FORD_LIFT above the deep water. Null when none.
func _ford_mesh() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var any := false
	for y in grid.size.y:
		for x in grid.size.x:
			var c := Vector2i(x, y)
			if not grid.has(c, MapGrid.FORD):
				continue
			var line := _nearest_river_line(grid.centre(c))
			if line.is_empty():
				continue
			var st := _ribbon(_ford_piece(line, c), RIVER_WIDTH, WATER_LIFT + FORD_LIFT, true)
			if st != null:
				st.commit(mesh)
				any = true
	return mesh if any else null


## `line`'s stretch about one cell long, centred on the point nearest cell `c`'s centre.
func _ford_piece(line: PackedVector2Array, c: Vector2i) -> PackedVector2Array:
	var centre := grid.centre(c)
	var at := 0
	var best := INF
	for i in line.size():
		var d := line[i].distance_squared_to(centre)
		if d < best:
			best = d
			at = i
	var half := CampaignData.MAP_CELL * 0.5
	var lo := at
	var acc := 0.0
	while lo > 0 and acc < half:
		acc += line[lo].distance_to(line[lo - 1])
		lo -= 1
	var hi := at
	acc = 0.0
	while hi < line.size() - 1 and acc < half:
		acc += line[hi].distance_to(line[hi + 1])
		hi += 1
	var out := PackedVector2Array()
	for i in range(lo, hi + 1):
		out.append(line[i])
	return out


## The river line whose nearest point is closest to `p` (empty when the map has no river).
func _nearest_river_line(p: Vector2) -> PackedVector2Array:
	var best := PackedVector2Array()
	var best_d := INF
	for line: PackedVector2Array in _river_lines:
		for q in line:
			var d := q.distance_squared_to(p)
			if d < best_d:
				best_d = d
				best = line
	return best


## The point on a smoothed river line nearest `p` and the line's tangent there (empty when the map has no river).
func _river_hit(p: Vector2) -> Dictionary:
	var best := { }
	var best_d := INF
	for line: PackedVector2Array in _river_lines:
		for i in line.size():
			var d := line[i].distance_squared_to(p)
			if d >= best_d:
				continue
			best_d = d
			var tangent := Vector2.RIGHT
			if i + 1 < line.size():
				tangent = line[i + 1] - line[i]
			elif i > 0:
				tangent = line[i] - line[i - 1]
			if tangent.length_squared() < 0.0001:
				tangent = Vector2.RIGHT
			best = { point = line[i], tangent = tangent.normalized() }
	return best


## A triangle strip of width `width` across `pts`, each vertex at the land's height + `lift`. UV.x runs 0 to 1 across the
## ribbon, UV.y the distance along it divided by a cell (`whole_v` gives 0 to 1 along `pts` instead, for a ford piece).
func _ribbon(pts: PackedVector2Array, width: float, lift: float, whole_v := false) -> SurfaceTool:
	if pts.size() < 2:
		return null
	var total := 0.0
	for i in range(1, pts.size()):
		total += pts[i].distance_to(pts[i - 1])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var run := 0.0
	for i in pts.size():
		if i > 0:
			run += pts[i].distance_to(pts[i - 1])
		var dir := Vector2.RIGHT
		if i + 1 < pts.size():
			dir = pts[i + 1] - pts[i]
		elif i > 0:
			dir = pts[i] - pts[i - 1]
		if dir.length_squared() < 0.0001:
			dir = Vector2.RIGHT
		var perp := Vector2(-dir.y, dir.x).normalized() * width * 0.5
		var y := _land_height_at(pts[i]) + lift
		var v := (run / total if total > 0.0 else 0.0) if whole_v else run / CampaignData.MAP_CELL
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(1.0, v))
		st.add_vertex(Vector3(pts[i].x + perp.x, y, pts[i].y + perp.y))
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(0.0, v))
		st.add_vertex(Vector3(pts[i].x - perp.x, y, pts[i].y - perp.y))
	return st


func _water_node(mesh: Mesh, shallow: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var m := ShaderMaterial.new()
	m.shader = WATER_SHADER
	m.set_shader_parameter(&"noise", _get_noise())
	m.set_shader_parameter(&"shallow", shallow)
	m.set_shader_parameter(&"deep_dark", MAP_WATER_DARK)
	m.set_shader_parameter(&"deep_light", MAP_WATER_LIGHT)
	_fog_materials.append(m)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _build_crossings() -> void:
	_crossing_root = Node3D.new()
	_crossing_root.name = "Crossings"
	add_child(_crossing_root)
	bridges = _find_bridges()
	var stonework := { } # colour -> SurfaceTool: one surface and one material per colour, not per piece (OPT-21)
	for b in bridges:
		_add_bridge(stonework, b)
	var stones := { }
	for y in grid.size.y:
		for x in grid.size.x:
			if grid.has(Vector2i(x, y), MapGrid.FORD):
				_add_stones(stones, Vector2i(x, y))
	for part: Array in [["Bridges", stonework], ["FordStones", stones]]:
		var mesh := _commit_surfaces(part[1])
		if mesh.get_surface_count() > 0:
			var mi := MeshInstance3D.new()
			mi.name = part[0]
			mi.mesh = mesh
			_crossing_root.add_child(mi)


## One bridge for each place where a road crosses a river (owner note 26), from the road on one bank to the road on the other:
## { from, to (map points), y0, y1 (the land there), wet (Vector2: where along it the water begins and ends, 0..1) }. The other cells marked
## BRIDGE beside the road only let an army over; nothing is drawn on them.
func _find_bridges() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var seen := { }
	for y in grid.size.y:
		for x in grid.size.x:
			var c := Vector2i(x, y)
			if seen.has(c) or not _road_over_water(c):
				continue
			var over: Array[Vector2i] = [c] # the road's cells in the river, one after another
			var banks: Array[Vector2i] = []
			seen[c] = true
			var k := 0
			while k < over.size():
				for o in grid.circle(over[k], 1.5): # the cell and its eight neighbours
					if seen.has(o):
						continue
					if _road_over_water(o):
						seen[o] = true
						over.append(o)
					elif grid.has(o, MapGrid.ROAD) and not grid.has(o, MapGrid.RIVER):
						banks.append(o)
				k += 1
			var b := _span(over, banks)
			if not b.is_empty():
				out.append(b)
	return out


func _road_over_water(c: Vector2i) -> bool:
	return grid.has(c, MapGrid.ROAD) and grid.has(c, MapGrid.RIVER) and grid.has(c, MapGrid.BRIDGE)


## The bridge over the river cells `over` of a road whose dry cells beside them are `banks`: between the two on opposite sides that
## cross the water most squarely; square over the river when the road has no cell on one side.
func _span(over: Array[Vector2i], banks: Array[Vector2i]) -> Dictionary:
	var hit := _river_hit(grid.centre(over[over.size() / 2]))
	if hit.is_empty():
		return { }
	var at: Vector2 = hit.point
	var across: Vector2 = (hit.tangent as Vector2).orthogonal()
	var from := at - across * RIVER_WIDTH
	var to := at + across * RIVER_WIDTH
	var best := 0.0
	for p in banks:
		for q in banks:
			var a := grid.centre(p)
			var b := grid.centre(q)
			var square := (b - a).normalized().dot(across)
			if (a - at).dot(across) < 0.0 and (b - at).dot(across) > 0.0 and square > best:
				best = square
				from = a
				to = b
	var mid := 0.5
	for line: PackedVector2Array in _river_lines:
		for i in line.size() - 1:
			var x: Variant = Geometry2D.segment_intersects_segment(from, to, line[i], line[i + 1])
			if x != null:
				mid = from.distance_to(x) / from.distance_to(to)
	var half := RIVER_WIDTH * 0.5 / maxf(absf((to - from).normalized().dot(across)), 0.4) / from.distance_to(to)
	return {
		from = from,
		to = to,
		y0 = _land_height_at(from),
		y1 = _land_height_at(to),
		wet = Vector2(clampf(mid - half, 0.08, 0.5), clampf(mid + half, 0.5, 0.92)),
	}


## The deck of bridge `b` at `t` (0..1 along it): from the ground of one bank to the ground of the other, humped, never under the land.
func _deck_height(b: Dictionary, t: float) -> float:
	var span: float = b.from.distance_to(b.to)
	return maxf(lerpf(b.y0, b.y1, t) + BRIDGE_RISE * span * pow(sin(PI * t), 1.5), _land_height_at(b.from.lerp(b.to, t))) + 0.12


## A stone bridge: a humped deck between two parapets, two round arches over the water and a pier with a cutwater between them.
func _add_bridge(out: Dictionary, b: Dictionary) -> void:
	var dir: Vector2 = (b.to - b.from).normalized()
	var side := dir.orthogonal()
	var w := BRIDGE_WIDTH * 0.5
	var inner := w - BRIDGE_PARAPET.x
	var water := _land_height_at(b.from.lerp(b.to, (b.wet.x + b.wet.y) * 0.5)) + WATER_LIFT
	var point := func(t: float, off: float, y: float) -> Vector3:
		var p: Vector2 = b.from.lerp(b.to, t) + side * off
		return Vector3(p.x, y, p.y)
	var arch := func(t: float) -> float: # the underside: two half rounds from the water up, solid ground elsewhere
		var u: float = (t - b.wet.x) / (b.wet.y - b.wet.x) * 2.0
		if u <= 0.0 or u >= 2.0:
			return water - 1.5
		u = clampf((fmod(u, 1.0) - 0.08) / 0.84, 0.0, 1.0)
		return water + (_deck_height(b, t) - 0.45 - water) * sqrt(1.0 - pow(2.0 * u - 1.0, 2.0)) if u > 0.0 and u < 1.0 else water - 1.5
	var ts := PackedFloat32Array()
	for i in BRIDGE_STEPS + 1:
		ts.append(i / float(BRIDGE_STEPS))
	for i in BRIDGE_STEPS:
		var t0 := ts[i]
		var t1 := ts[i + 1]
		var y0 := _deck_height(b, t0)
		var y1 := _deck_height(b, t1)
		var h0: float = y0 + BRIDGE_PARAPET.y * minf(minf(t0, 1.0 - t0) * 8.0, 1.0) # the parapets run out at the banks
		var h1: float = y1 + BRIDGE_PARAPET.y * minf(minf(t1, 1.0 - t1) * 8.0, 1.0)
		var u0: float = arch.call(t0)
		var u1: float = arch.call(t1)
		_face(out, BRIDGE_DECK, [point.call(t0, -inner, y0), point.call(t1, -inner, y1), point.call(t1, inner, y1), point.call(t0, inner, y0)], Vector3.UP)
		_face(out, BRIDGE_SHADE, [point.call(t0, -w, u0), point.call(t1, -w, u1), point.call(t1, w, u1), point.call(t0, w, u0)], Vector3.DOWN)
		for s: float in [-1.0, 1.0]:
			var face := Vector3(side.x, 0.0, side.y) * s
			_face(out, BRIDGE_STONE, [point.call(t0, s * w, u0), point.call(t1, s * w, u1), point.call(t1, s * w, h1), point.call(t0, s * w, h0)], face)
			_face(out, BRIDGE_STONE, [point.call(t0, s * w, h0), point.call(t1, s * w, h1), point.call(t1, s * inner, h1), point.call(t0, s * inner, h0)], Vector3.UP)
			_face(out, BRIDGE_STONE, [point.call(t0, s * inner, y0), point.call(t1, s * inner, y1), point.call(t1, s * inner, h1), point.call(t0, s * inner, h0)], -face)
	var pier: float = (b.wet.x + b.wet.y) * 0.5
	var thick: float = 0.7 / b.from.distance_to(b.to)
	var top := lerpf(water, _deck_height(b, pier), 0.7)
	for s: float in [-1.0, 1.0]: # the cutwater, a wedge against the stream
		var tip: Vector3 = point.call(pier, s * (w + 1.2), top)
		var a: Vector3 = point.call(pier - thick, s * w, top)
		var c: Vector3 = point.call(pier + thick, s * w, top)
		var down := Vector3.DOWN * (top - water + 1.0)
		var along := Vector3(dir.x, 0.0, dir.y)
		var outward := Vector3(side.x, 0.0, side.y) * s
		_face(out, BRIDGE_STONE, [a, tip, tip + down, a + down], (outward - along).normalized())
		_face(out, BRIDGE_STONE, [c, tip, tip + down, c + down], (outward + along).normalized())
		_face(out, BRIDGE_STONE, [a, tip, c, c], Vector3.UP)


## One flat four-cornered face, its corners in order round it, seen from the side `normal` points to (Godot draws clockwise faces).
func _face(out: Dictionary, colour: Color, p: Array, normal: Vector3) -> void:
	if not out.has(colour):
		out[colour] = SurfaceTool.new()
		(out[colour] as SurfaceTool).begin(Mesh.PRIMITIVE_TRIANGLES)
	var st: SurfaceTool = out[colour]
	var seen: bool = (p[1] - p[0]).cross(p[2] - p[0]).dot(normal) < 0.0
	for k: int in ([0, 1, 2, 0, 2, 3] if seen else [0, 2, 1, 0, 3, 2]):
		st.set_normal(normal)
		st.add_vertex(p[k])


func _add_stones(out: Dictionary, c: Vector2i) -> void:
	var rng := _cell_rng(c)
	var centre := grid.centre(c)
	var y := ground_height(c) + WATER_LIFT
	var stone := SphereMesh.new()
	stone.radius = 0.5
	stone.height = 0.6
	stone.radial_segments = 6
	stone.rings = 3
	for i in 14:
		var t := Transform3D(
			Basis().scaled(Vector3.ONE * rng.randf_range(0.6, 1.4)),
			Vector3(
				centre.x + rng.randf_range(-0.4, 0.4) * CampaignData.MAP_CELL,
				y + 0.1,
				centre.y + rng.randf_range(-0.4, 0.4) * CampaignData.MAP_CELL,
			),
		)
		_append_surface(out, stone, t, STONE_COLOUR)


func _append_surface(out: Dictionary, src: Mesh, xform: Transform3D, colour: Color) -> void:
	if not out.has(colour):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		out[colour] = st
	(out[colour] as SurfaceTool).append_from(src, 0, xform)


## One surface per colour, each with a single fogged material.
func _commit_surfaces(parts: Dictionary) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for colour: Color in parts:
		var st: SurfaceTool = parts[colour]
		st.set_material(_matte(colour))
		st.commit(mesh)
	return mesh


# --- atmosphere -----------------------------------------------------------------------------------------------------

func _build_atmosphere() -> void:
	_atmo_root = Node3D.new()
	_atmo_root.name = "Atmosphere"
	add_child(_atmo_root)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = SUN_ROTATION
	sun.light_color = SUN_COLOUR
	sun.light_energy = SUN_ENERGY
	sun.shadow_enabled = false # a map this wide wants no shadow pass on an iGPU
	_atmo_root.add_child(sun)
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = SKY_TOP
	sky_mat.sky_horizon_color = SKY_HORIZON
	sky_mat.ground_horizon_color = SKY_HORIZON
	sky_mat.ground_bottom_color = SKY_HORIZON.darkened(0.3)
	sky_mat.sun_angle_max = 0.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = AMBIENT_COLOUR
	env.ambient_light_energy = AMBIENT_ENERGY
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = FOG_COLOUR
	env.fog_density = FOG_DENSITY
	var we := WorldEnvironment.new()
	we.environment = env
	_atmo_root.add_child(we)


## The weather over the land: `kinds` is one GameData.WEATHER key per region of `side` cells square, row by row (the campaign's
## state.weather.now). A region with rain, fog or a storm gets a node "Region<i>": a soft tinted sheet above the land (fog
## a pale one, rain and storm a dark one) and, for rain and storm, one CPUParticles3D of falling streaks. Clear regions get
## nothing. Rebuilt only when the weather changed, so a refresh costs nothing.
func set_weather(side: int, kinds: Array) -> void:
	if grid == null:
		return
	var sig := [side, kinds.duplicate()]
	if sig == _weather_sig and _weather_root != null and is_instance_valid(_weather_root):
		return
	_weather_sig = sig
	_clear_node(_weather_root)
	_weather_root = Node3D.new()
	_weather_root.name = "Weather"
	add_child(_weather_root)
	var across := grid.regions(side).x
	var top := 0.0
	for h in _corner_h:
		top = maxf(top, h)
	var span := side * CampaignData.MAP_CELL
	for i in kinds.size():
		var look: Dictionary = GameData.weather(String(kinds[i])).look
		if look.is_empty():
			continue # clear
		# the region's square cut to the map (the last column and row of regions are partial)
		var lo := grid.origin + Vector2(i % across, i / across) * span
		var hi := (lo + Vector2.ONE * span).min(grid.origin + Vector2(grid.size) * CampaignData.MAP_CELL)
		var mid := (lo + hi) * 0.5
		var node := Node3D.new()
		node.name = "Region%d" % i
		node.position = Vector3(mid.x, top + WEATHER_LIFT, mid.y)
		node.set_meta("kind", String(kinds[i]))
		_weather_root.add_child(node)
		var sheet := MeshInstance3D.new()
		sheet.name = "Sheet"
		var quad := QuadMesh.new()
		quad.orientation = PlaneMesh.FACE_Y
		quad.size = (hi - lo) * WEATHER_SPREAD
		sheet.mesh = quad
		var mat := ShaderMaterial.new()
		mat.shader = WEATHER_SHADER
		var fog_like: bool = look.rain == 0
		var tint: Color = look.fog_colour if fog_like else look.sky_tint
		tint.a = WEATHER_FOG_ALPHA if fog_like else (WEATHER_STORM_ALPHA if look.lightning else WEATHER_RAIN_ALPHA)
		mat.set_shader_parameter("tint", tint)
		mat.set_shader_parameter("noise", _get_noise())
		sheet.material_override = mat
		sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(sheet)
		if not fog_like:
			node.add_child(_rain_streaks(hi - lo, int(look.rain) / WEATHER_RAIN_DIVISOR))


## The falling streaks over one region: a pooled CPUParticles3D box that starts already in flight.
func _rain_streaks(extent: Vector2, amount: int) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Streaks"
	p.amount = maxi(int(amount * extent.x * extent.y / (WEATHER_SPAN * WEATHER_SPAN)), 8)
	p.lifetime = 1.0
	p.preprocess = 1.0
	p.local_coords = false
	p.position.y = -WEATHER_LIFT # the node sits at the sheet: the streaks start at the highest ground and fall
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(extent.x * 0.5, 1.0, extent.y * 0.5)
	p.direction = Vector3(0.25, -1.0, 0.0)
	p.spread = 3.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = WEATHER_RAIN_SPEED
	p.initial_velocity_max = WEATHER_RAIN_SPEED * 1.15
	var m := BoxMesh.new()
	m.size = Vector3(0.6, 9.0, 0.6)
	p.mesh = m
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = WEATHER_STREAK
	p.material_override = mat
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


# --- towns and armies' pieces ---------------------------------------------------------------------------------------

## A city-kit model scaled so its height is `height` metres. Null when the model is missing.
func _city_mesh(piece: String, style := "") -> Mesh:
	var path := "res://assets/models/city/%s.glb" % piece
	if style != "" and ResourceLoader.exists("res://assets/models/city/%s/%s.glb" % [style, piece]):
		path = "res://assets/models/city/%s/%s.glb" % [style, piece]
	if _city_meshes.has(path):
		return _city_meshes[path]
	var mesh := _load_first_mesh(path)
	if mesh == null:
		push_error("MapView: no city model '%s'" % path)
	_city_meshes[path] = mesh
	return mesh


func _unit_mesh(key: String) -> Mesh:
	if key == "":
		return null
	if _unit_meshes.has(key):
		return _unit_meshes[key]
	var mesh := _load_first_mesh("res://assets/models/%s_ss.glb" % GameData.model_of(key))
	if mesh == null:
		push_error("MapView: no unit model '%s'" % key)
	_unit_meshes[key] = mesh
	return mesh


func _load_first_mesh(path: String) -> Mesh:
	if not ResourceLoader.exists(path):
		return null
	var root: Node = (load(path) as PackedScene).instantiate()
	var mesh: Mesh = null
	for n in root.find_children("*", "MeshInstance3D", true, false):
		if mesh == null:
			mesh = (n as MeshInstance3D).mesh
	root.free()
	return mesh


func _town_material() -> StandardMaterial3D:
	if _town_mat == null:
		_town_mat = StandardMaterial3D.new()
		_town_mat.vertex_color_use_as_albedo = true
		_town_mat.roughness = 1.0
	return _town_mat


func _fit_scale(mesh: Mesh, height: float) -> float:
	var h := mesh.get_aabb().size.y
	return height / h if h > 0.01 else 1.0


## A pole and a coloured pennant `height` metres up, `size` metres across.
func _banner(colour: Color, height: float, size: float) -> Node3D:
	var root := Node3D.new()
	var pole := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = size * 0.04
	cyl.bottom_radius = size * 0.05
	cyl.height = height
	cyl.radial_segments = 5
	cyl.rings = 1
	pole.mesh = cyl
	pole.position.y = height * 0.5
	pole.material_override = _matte(BANNER_POLE, false)
	pole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(pole)
	var flag := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(size, size * 0.55, 0.3)
	flag.mesh = box
	flag.position = Vector3(size * 0.5, height - size * 0.35, 0.0)
	flag.material_override = _matte(colour, false)
	flag.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(flag)
	return root


## The men shield beside an army's feet: a parchment shield, the men as a number on it. Both keep one size and place on screen
## (the figure may be scaled up when far; the shield is not its child).
func _men_shield(text: String) -> Node3D:
	var root := Node3D.new()
	root.name = "Shield"
	var back := Sprite3D.new()
	var w := 36 + 50 * text.length() # as wide as its number
	var at := Vector2(SHIELD_OFFSET.x - 64.0 + w * 0.5, SHIELD_OFFSET.y)
	back.texture = _shield_texture(w)
	back.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	back.no_depth_test = true
	back.fixed_size = true
	back.pixel_size = SHIELD_PIXEL
	back.shaded = false
	back.offset = at
	back.render_priority = 0
	root.add_child(back)
	var l := Label3D.new()
	l.name = "Men"
	l.text = text
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = true
	l.pixel_size = SHIELD_PIXEL
	l.font_size = 96
	l.modulate = Color("#2a1c10")
	l.outline_size = 0
	l.offset = at
	l.render_priority = 1
	root.add_child(l)
	return root


## Where the number of every army drawn lies on the screen of `cam`, the lowest first (a town's plate keeps clear of them).
func shield_rects(cam: Camera3D) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var k := SHIELD_PIXEL * cam.get_viewport().get_visible_rect().size.y / (2.0 * tan(deg_to_rad(cam.fov) * 0.5)) # fixed size: as at 1 m
	for id: int in _army_nodes:
		var shield: Node3D = (_army_nodes[id] as Node3D).get_node_or_null("Shield")
		if shield == null or cam.is_position_behind(shield.global_position):
			continue
		var back: Sprite3D = shield.get_child(0)
		var side := back.texture.get_size() * k
		out.append(Rect2(cam.unproject_position(shield.global_position) + back.offset * Vector2(k, -k) - side * 0.5, side))
	out.sort_custom(func(a: Rect2, b: Rect2) -> bool: return a.position.y > b.position.y)
	return out


## A red "+n" over the men shield: the army's hero is wounded for n turns. Fixed screen size like the shield.
func _wound_mark(turns: int) -> Label3D:
	var l := Label3D.new()
	l.name = "Wounded"
	l.text = "+%d" % turns
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = true
	l.pixel_size = SHIELD_PIXEL
	l.font_size = 96
	l.modulate = Color("#d83a2e")
	l.outline_size = 24
	l.outline_modulate = Color("#1a0d0a")
	l.offset = SHIELD_OFFSET + Vector2(0.0, 70.0)
	l.render_priority = 2
	return l


var _shield_tex := { } # width in pixels -> ImageTexture


## A heater shield, parchment inside, dark ink border; made once.
func _shield_texture(w: int) -> ImageTexture:
	if _shield_tex.has(w):
		return _shield_tex[w]
	var h := 80
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var half := (w * 0.5 - 2.0) * (1.0 if y < h * 0.55 else 1.0 - (y - h * 0.55) / (h * 0.45 + 1.0))
			var dx := absf(x + 0.5 - w * 0.5)
			if y < 2 or dx > half:
				continue
			var edge := dx > half - 4.0 or y < 6 or y > h - 3 or half - dx < 4.0
			img.set_pixel(x, y, Color("#2a1c10") if edge else Color("#e4d6b0"))
	_shield_tex[w] = ImageTexture.create_from_image(img)
	return _shield_tex[w]


## Scales each figure up so it stands at least FIGURE_MIN_PX tall on screen (never below its own size). Run each frame
## the camera moves; the tests call it directly.
func update_figures() -> void:
	var cam := _camera()
	if cam == null or _figures.is_empty():
		return
	if cam.global_transform == _figure_view:
		return
	_figure_view = cam.global_transform
	for id: int in _figures:
		var f: Dictionary = _figures[id]
		var fig: Node3D = f.node
		var root := fig.get_parent() as Node3D
		fig.scale = Vector3.ONE
		var px := _projected_px(cam, root.global_position, float(f.height))
		fig.scale = Vector3.ONE * (maxf(1.0, FIGURE_MIN_PX / px) if px > 0.01 else 1.0)


func _projected_px(cam: Camera3D, base: Vector3, height: float) -> float:
	var depth := -(cam.global_transform.affine_inverse() * base).z
	if depth < cam.near:
		return 0.0
	# not the drawn length: a pole seen from right above has none, and the figure would grow into the camera
	var metre := cam.get_viewport().get_visible_rect().size.y * 0.5 / (tan(deg_to_rad(cam.fov) * 0.5) * depth)
	return height * metre * cam.global_basis.y.y


## The height in screen pixels an army's figure shows at now (0 when there is none or it is behind the camera).
func figure_px(id: int) -> float:
	var cam := _camera()
	if cam == null or not _figures.has(id):
		return 0.0
	var f: Dictionary = _figures[id]
	var fig: Node3D = f.node
	return _projected_px(cam, (fig.get_parent() as Node3D).global_position, float(f.height) * fig.scale.y)


func _process(_delta: float) -> void:
	update_figures()


## The ground in the middle of town `city`'s cell (a point in the map's 3D space).
func town_foot(city: int) -> Vector3:
	var cell: Vector2i = _town_cells.get(city, Vector2i(-1, -1))
	var centre := grid.centre(cell)
	return Vector3(centre.x, ground_height(cell), centre.y)


## True when an army is drawn on town `city`'s cell.
func army_in_town(city: int) -> bool:
	return _army_cells.values().has(_town_cells.get(city, NO_CELL))


## Where a town's plate hangs: above its keep's banner (a point in the map's 3D space), for the town of `city`.
func town_top(city: int, size: String) -> Vector3:
	var cell: Vector2i = _town_cells.get(city, Vector2i(-1, -1))
	var centre := grid.centre(cell)
	return Vector3(centre.x, ground_height(cell) + float(BANNER_HEIGHT.get(size, 22.0)) + 3.0, centre.y)


func _count_label(count: int) -> Label3D:
	var l := Label3D.new()
	l.text = str(count)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = true
	l.pixel_size = 0.0007
	l.modulate = Color.WHITE
	l.outline_size = 8
	l.position.y = LABEL_HEIGHT
	return l


# --- fog, meshes and helpers ----------------------------------------------------------------------------------------

func _init_fog() -> void:
	fog_image = Image.create_empty(grid.size.x, grid.size.y, false, Image.FORMAT_R8)
	fog_image.fill(Color(1.0, 0.0, 0.0))
	_fog_bytes = PackedByteArray() # unknown, the first set_fog always writes
	fog_texture = ImageTexture.create_from_image(fog_image)
	_set_fog_on_all()


## Gives the fog texture and the grid mapping to every material that reads the fog (terrain, water and props).
func _set_fog_on_all() -> void:
	for m: ShaderMaterial in _fog_materials:
		_apply_fog(m)


func _apply_fog(m: ShaderMaterial) -> void:
	m.set_shader_parameter(&"fog_texture", fog_texture)
	m.set_shader_parameter(&"grid_origin", grid.origin)
	m.set_shader_parameter(&"grid_cells", Vector2(grid.size))
	m.set_shader_parameter(&"cell_size", CampaignData.MAP_CELL)


## The terrain ray hit of `o` + `n * t`, marching then bisecting; null when the ray never meets the land.
func _ray_ground(o: Vector3, n: Vector3):
	var span := (grid.size.x + grid.size.y) * CampaignData.MAP_CELL + 200.0
	var step := CampaignData.MAP_CELL * 0.5
	var prev_t := 0.0
	var t := 0.0
	while t <= span:
		var p := o + n * t
		if p.y <= ground_height_at(Vector2(p.x, p.z)):
			var lo := prev_t
			var hi := t
			for i in 24:
				var mid := (lo + hi) * 0.5
				var q := o + n * mid
				if q.y <= ground_height_at(Vector2(q.x, q.z)):
					hi = mid
				else:
					lo = mid
			return o + n * hi
		prev_t = t
		t += step
	return null


func _camera() -> Camera3D:
	var vp := get_viewport()
	if vp != null:
		var c := vp.get_camera_3d()
		if c != null:
			return c
	for n in find_children("*", "Camera3D", true, false):
		return n
	return null


func _place_army(id: int, cells: Array[Vector2i], k: float) -> void:
	var node: Node3D = _army_nodes.get(id)
	if node == null:
		return
	var n := cells.size() - 1
	var at := clampf(k, 0.0, 1.0) * n
	var i := clampi(floori(at), 0, n - 1) if n > 0 else 0
	var frac := at - i if n > 0 else 0.0
	var a := spot(cells[i])
	var b := spot(cells[mini(i + 1, n)])
	var p := a.lerp(b, frac)
	node.position = Vector3(p.x, ground_height_at(p), p.y)
	_army_cells[id] = cells[clampi(roundi(at), 0, n)]


func _add_mark(verts: PackedVector3Array, cols: PackedColorArray, idx: PackedInt32Array, p: Vector2, y: float) -> void:
	var s := PATH_MARK_SIZE * 0.5
	var base := verts.size()
	for o: Vector2 in [Vector2(-s, -s), Vector2(s, -s), Vector2(s, s), Vector2(-s, s)]:
		verts.append(Vector3(p.x + o.x, y, p.y + o.y))
		cols.append(PATH_MARK)
	idx.append_array([base, base + 1, base + 2, base, base + 2, base + 3])


func _flat_mesh(verts: PackedVector3Array, cols: PackedColorArray, idx: PackedInt32Array) -> MeshInstance3D:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## A matte material for a map prop. `fog` (default) gives the map's prop shader and keeps the material in the fog list;
## false gives a plain material (the towns' and armies' banners: the screen decides when those show).
func _matte(c: Color, fog := true) -> Material:
	if not fog: # the towns' and armies' banners stay plain: the screen decides when those show
		var plain := StandardMaterial3D.new()
		plain.albedo_color = c
		plain.roughness = 1.0
		return plain
	var m := ShaderMaterial.new()
	m.shader = PROP_SHADER
	m.set_shader_parameter(&"albedo", c)
	_fog_materials.append(m)
	return m


## Deterministic 0..1 noise per cell (same on every run): trees and stones never move between builds.
func _cell_rng(c: Vector2i) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(c.x * 73856093, c.y * 19349663))
	return rng


## Three seamless fractal noises in the red, green and blue channels (broad, medium, fine), made once per view.
func _get_noise() -> ImageTexture:
	if _noise == null:
		var channels: Array[Image] = []
		for i in 3:
			var n := FastNoiseLite.new()
			n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
			n.fractal_type = FastNoiseLite.FRACTAL_FBM
			n.fractal_octaves = 3
			n.seed = 7 + i * 101
			n.frequency = [0.012, 0.03, 0.09][i]
			channels.append(n.get_seamless_image(NOISE_SIZE, NOISE_SIZE))
		var img := Image.create(NOISE_SIZE, NOISE_SIZE, true, Image.FORMAT_RGB8)
		for y in NOISE_SIZE:
			for x in NOISE_SIZE:
				img.set_pixel(
					x,
					y,
					Color(
						channels[0].get_pixel(x, y).r,
						channels[1].get_pixel(x, y).r,
						channels[2].get_pixel(x, y).r,
					),
				)
		img.generate_mipmaps()
		_noise = ImageTexture.create_from_image(img)
	return _noise


func _clear() -> void:
	for n: Node in [
		terrain, trees, _towns_root, _armies_root, _camps_root, _path_root, _reach_root, _raid_root, _water_root, _crossing_root, _atmo_root, _weather_root,
	]:
		if n != null and is_instance_valid(n):
			remove_child(n)
			n.queue_free()
	terrain = null
	trees = null
	_towns_root = null
	_armies_root = null
	_camps_root = null
	_camp_nodes.clear()
	_town_nodes.clear()
	_army_cache.clear()
	_camp_cache.clear()
	_camp_tent = null
	_camp_mats.clear()
	_path_root = null
	_reach_root = null
	_raid_root = null
	_raid_shown = []
	_water_root = null
	_crossing_root = null
	_atmo_root = null
	_weather_root = null
	_weather_sig = []
	_army_nodes.clear()
	_figures.clear()
	_army_cells.clear()
	_town_cells.clear()
	_fog_materials.clear()
	_river_lines.clear()
	_deep_mesh = null


func _clear_node(n: Node3D) -> void:
	if n != null and is_instance_valid(n):
		n.get_parent().remove_child(n)
		n.queue_free()
