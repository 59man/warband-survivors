class_name CityView
extends Node3D
## The city of a siege, drawn from the kit in assets/models/city/ (tools/blender/city.py). Each block of the setup
## ({rect, piece}) becomes one instance of the model named by its `piece`; all instances of a piece share one
## MultiMeshInstance3D, so the whole town is a handful of draw calls however many wall segments it has. The sim only
## knows the blocked rects; this node is the picture of them and never writes to the sim.
##
## A building of the town (a CampaignData.buildings_of key) is a block of that piece on its place (BattleSetup.add_city), so
## only a built one is drawn.
##
## Kit conventions: a model stands centred on its rect with the ground at its origin, front towards -x. Pieces in
## LINEAR run along their z (long side) and are turned to the rect; a wall rect is tiled with ceili(length / 4) pieces
## stretched to fill it exactly, so the ends meet with no gap. A gate faces out of the town.

const KIT := "res://assets/models/city/%s.glb"
const KIT_STYLE := "res://assets/models/city/%s/%s.glb" # a faction's own kit (GameData.town_style); a piece it lacks falls back to KIT
const WALL := "wall"
const GATE := "gate"
const BROKEN := "gate_broken"
const OPEN := "gate_open" # doors swung in while the defender's own troops pass (BattleSim.gate_open)
const KEEP := "keep"
const TOWER := "tower"
const TOWER_BROKEN := "tower_broken" # a tower a mangonel broke: no crown (BattleSim.towers, phase 7 Ruling 13)
const WALL_BROKEN := "wall_broken" # rubble of a wall piece in a breach (BattleSim.breaches, phase 7 Task 14b)
const DOOR := "door" # a stair door in the wall's inner face; the model's origin is on the face, its front to the town
const WALL_LENGTH := 4.0 # metres of one wall model
const KIT_THICKNESS := 8.0 # metres thick the wall and gate models are (CityLayouts.WALL_T); stretched across if a rect differs
const KIT_TOWER := 6.0 # metres square the tower model is; stretched sideways (not up: its deck is at TOWER_HEIGHT) to the block
const HOUSE := "house"
const TWINS := { TOWER: [TOWER_BROKEN], WALL: [WALL_BROKEN], GATE: [BROKEN, OPEN] } # what a piece turns into, hidden until then
const LINEAR: Array[String] = [WALL, WALL_BROKEN, GATE, BROKEN, OPEN]
const DUST_TIME := 1.6 # seconds
const DUST_COLOUR := Color(0.42, 0.39, 0.34, 0.7)
const HIDE_DROP := 100.0 # metres an instance out of sight is sunk under the ground

## Height of the drawn ground at a sim point; BattleView hands over its own.
var ground_height := func(_p: Vector2) -> float:
	return 0.0

var _dust_pool: Array[CPUParticles3D] = [] # finished dust puffs, reused
var _dust_mesh: SphereMesh
var _dust_fade: Gradient
var _meshes := { } # piece to its model's mesh, loaded once
var _nodes := { } # piece to its MultiMeshInstance3D
var _transforms := { } # piece to the Array[Transform3D] given to its MultiMesh (the headless renderer cannot read them back)
var _material: StandardMaterial3D
var _inner := Rect2() # the ground inside the walls
var _shown: Array[String] = [] # per gate, the model on show: GATE, OPEN or BROKEN
var _hidden := { } # piece to { instance index: true } of instances moved out of sight (a broken tower or wall piece and its whole twin)
var _breached: Array[Rect2] = [] # the breaches drawn (break_section)
var _style := "" # the defender's town kit folder (GameData.town_style of `kind`; "" the Humans')
var _on_places: Array[String] = [] # the pieces that are buildings of the owner's set and stand on a place


## `blocks` are the setup's {rect, piece}; `inner` the ground inside the walls (BattleSim.inner). Each gate stands shut, with its
## open and broken twins hidden. `doors` are the stair doors' ground spots (BattleSim.doors), CityLayouts.DOOR_IN in front of the
## wall's inner face: a door arch stands in the face behind each.
## `kind` is the defender's faction kind: its building set stretches its buildings to their place ("" the base set).
func setup(blocks: Array[Dictionary], inner: Rect2, doors := PackedVector2Array(), kind := "") -> void:
	_inner = inner
	for key: String in CampaignData.buildings_of(kind):
		if CampaignData.needs_place(key, kind):
			_on_places.append(CampaignData.building(kind, key).get("piece", key))
	_style = GameData.town_style(kind)
	var by_piece := { }
	for b: Dictionary in blocks:
		if b.piece == "river":
			continue
		_add(by_piece, b.piece, b.rect)
		for twin: String in TWINS.get(b.piece, []):
			_add(by_piece, twin, b.rect)
		if b.piece == GATE:
			_shown.append(GATE)
	for p in doors:
		var out := CityLayouts.OUT[CityLayouts.side_at(inner, p)]
		var face := p + out * CityLayouts.DOOR_IN
		if not by_piece.has(DOOR):
			by_piece[DOOR] = []
		by_piece[DOOR].append(
			Transform3D(Basis(Vector3.UP, atan2(-out.y, out.x)), Vector3(face.x, ground_height.call(face), face.y))
		)
	for piece: String in by_piece:
		var mesh := _mesh_of(piece)
		if mesh == null:
			continue
		var list: Array = by_piece[piece]
		_transforms[piece] = list
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
		if piece in [TOWER_BROKEN, WALL_BROKEN, BROKEN, OPEN]: # each shows when its tower, section or gate breaks (or opens)
			for i in list.size():
				_hide(mm, piece, i)
		var mi := MultiMeshInstance3D.new()
		mi.name = piece
		mi.multimesh = mm
		mi.material_override = _get_material()
		add_child(mi)
		_nodes[piece] = mi


## Swaps gate `k` (the order of the blocks, as BattleSim.gates) for the smashed one with a puff of dust. Does nothing twice.
func break_gate(k := 0) -> void:
	if k < _shown.size() and _shown[k] != BROKEN:
		_show_gate(k, BROKEN)
		if is_inside_tree():
			var t: Transform3D = _transforms[BROKEN][k]
			_dust(Vector2(t.origin.x, t.origin.z), t.origin.y + 1.0)


func _show_gate(k: int, piece: String) -> void:
	_hide(_nodes[_shown[k]].multimesh, _shown[k], k)
	(_nodes[piece] as MultiMeshInstance3D).multimesh.set_instance_transform(k, _transforms[piece][k])
	_hidden[piece].erase(k)
	_shown[k] = piece


## Swaps tower `i` (BattleSim.towers order, which is the setup's tower blocks' order) for its broken twin with a puff of
## dust. Does nothing twice.
func break_tower(i: int) -> void:
	if not _nodes.has(TOWER_BROKEN) or _hidden.get(TOWER, { }).has(i):
		return
	_hide(_nodes[TOWER].multimesh, TOWER, i)
	var t: Transform3D = _transforms[TOWER_BROKEN][i]
	(_nodes[TOWER_BROKEN] as MultiMeshInstance3D).multimesh.set_instance_transform(i, t)
	_hidden[TOWER_BROKEN].erase(i)
	if is_inside_tree():
		_dust(Vector2(t.origin.x, t.origin.z), t.origin.y + GameData.TOWER_HEIGHT)


## Swaps the wall pieces whose middle lies in `rect` (a breach, BattleSim.breaches) for rubble with a puff of dust.
## Does nothing twice for one rect.
func break_section(rect: Rect2) -> void:
	if not _nodes.has(WALL_BROKEN) or rect in _breached:
		return
	_breached.append(rect)
	var whole: Array = _transforms[WALL]
	for i in whole.size():
		var t: Transform3D = whole[i]
		if rect.has_point(Vector2(t.origin.x, t.origin.z)):
			_hide(_nodes[WALL].multimesh, WALL, i)
			(_nodes[WALL_BROKEN] as MultiMeshInstance3D).multimesh.set_instance_transform(i, _transforms[WALL_BROKEN][i])
			_hidden[WALL_BROKEN].erase(i)
	if is_inside_tree():
		var c := rect.get_center()
		_dust(c, ground_height.call(c) + GameData.WALL_HEIGHT)


func _hide(mm: MultiMesh, piece: String, i: int) -> void:
	if not _hidden.has(piece):
		_hidden[piece] = { }
	_hidden[piece][i] = true
	mm.set_instance_transform(i, _transforms[piece][i].translated(Vector3.DOWN * HIDE_DROP))


## Shows the standing gate `k` with its doors open (`on`) or shut. Does nothing once it is broken.
func set_gate_open(on: bool, k := 0) -> void:
	if k < _shown.size() and _shown[k] != BROKEN and _shown[k] != (OPEN if on else GATE):
		_show_gate(k, OPEN if on else GATE)


## How many pieces of this kind are on show: wall segments, houses, the shut gate (1 until it breaks, 0 while open),
## the open gate (1 while open), the broken gate (0 until it breaks), towers whole and broken.
func piece_count(piece: String) -> int:
	var n: MultiMeshInstance3D = _nodes.get(piece)
	return n.multimesh.instance_count - _hidden.get(piece, { }).size() if n != null and n.visible else 0


## Test hook: where each instance of a piece stands, in the order they were placed.
func piece_transforms(piece: String) -> Array:
	return _transforms.get(piece, [])


func _add(by_piece: Dictionary, piece: String, rect: Rect2) -> void:
	if not by_piece.has(piece):
		by_piece[piece] = []
	var list: Array = by_piece[piece]
	var c := rect.get_center()
	if piece == WALL or piece == WALL_BROKEN:
		var horizontal := rect.size.x > rect.size.y
		var length := maxf(rect.size.x, rect.size.y)
		var n := ceili(length / WALL_LENGTH)
		var thick := minf(rect.size.x, rect.size.y) / KIT_THICKNESS
		var seg := length / n
		var dir := Vector2.RIGHT if horizontal else Vector2.DOWN
		var b := Basis(Vector3.UP, PI / 2.0 if horizontal else 0.0).scaled_local(
			Vector3(thick, 1, seg / WALL_LENGTH)
		)
		for i in n:
			var p := c + dir * (-length / 2.0 + (i + 0.5) * seg)
			var y: float = ground_height.call(p)
			for e in [-1.0, 1.0]:
				y = maxf(y, ground_height.call(p + dir * e * seg / 2.0))
			list.append(Transform3D(b, Vector3(p.x, y, p.y)))
		return
	var out := CityLayouts.OUT[CityLayouts.side_at(_inner, c)]
	var basis := Basis(Vector3.UP, atan2(out.y, -out.x) if piece in LINEAR else 0.0) # a gate's front looks out of the town
	if piece == TOWER or piece == TOWER_BROKEN:
		basis = basis.scaled_local(Vector3(rect.size.x / KIT_TOWER, 1, rect.size.y / KIT_TOWER))
	if piece in _on_places or piece == HOUSE: # stretched sideways to its place; a house also up or down a little, so no two in a row are alike
		var mesh := _mesh_of(piece)
		if mesh != null:
			var foot := mesh.get_aabb().size # the model's own footprint, so a new building needs no table here
			var up := 1.0 if piece != HOUSE else 0.9 + 0.1 * (int(absf(c.x) * 3.0 + absf(c.y)) % 5)
			basis = basis.scaled_local(Vector3(rect.size.x / foot.x, up, rect.size.y / foot.z))
	if piece in LINEAR: # the gate and its broken twin are as thick as the wall (the kit's x is the thickness)
		basis = basis.scaled_local(Vector3(absf(rect.size.dot(out)) / KIT_THICKNESS, 1, 1))
	list.append(Transform3D(basis, Vector3(c.x, _lift(c, rect.size), c.y)))


## Height to stand a footprint at: the highest ground under its middle and corners, so nothing hangs in the air
## (the kit's plinth reaches half a metre under the origin and hides the rest).
func _lift(c: Vector2, size: Vector2) -> float:
	var y: float = ground_height.call(c)
	for sx in [-0.5, 0.5]:
		for sy in [-0.5, 0.5]:
			y = maxf(y, ground_height.call(c + Vector2(sx * size.x, sy * size.y)))
	return y


func _mesh_of(piece: String) -> Mesh:
	if _meshes.has(piece):
		return _meshes[piece]
	var path := KIT % piece
	if _style != "" and ResourceLoader.exists(KIT_STYLE % [_style, piece]):
		path = KIT_STYLE % [_style, piece]
	var mesh: Mesh = null
	if ResourceLoader.exists(path):
		var root: Node = (load(path) as PackedScene).instantiate()
		for n in root.find_children("*", "MeshInstance3D", true, false):
			if mesh == null:
				mesh = (n as MeshInstance3D).mesh
		root.free()
	if mesh == null:
		push_error("CityView: no model for piece '%s' (%s)" % [piece, path])
	_meshes[piece] = mesh
	return mesh


func _get_material() -> StandardMaterial3D:
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
		_material.roughness = 1.0
	return _material


## One puff of dust at sim point `at`, `height` metres up, gone by itself.
func _dust(at: Vector2, height: float) -> void:
	var p: CPUParticles3D
	if _dust_pool.is_empty():
		p = CPUParticles3D.new()
		p.one_shot = true
		p.amount = 28
		p.lifetime = DUST_TIME
		p.explosiveness = 0.95
		p.direction = Vector3.UP
		p.spread = 80.0
		p.initial_velocity_min = 1.0
		p.initial_velocity_max = 3.0
		p.gravity = Vector3(0, -0.6, 0)
		p.scale_amount_min = 0.7
		p.scale_amount_max = 1.5
		if _dust_mesh == null: # one mesh, material and fade for every puff (OPT-25)
			_dust_fade = Gradient.new()
			_dust_fade.set_color(0, Color.WHITE)
			_dust_fade.set_color(1, Color(1, 1, 1, 0))
			_dust_mesh = SphereMesh.new()
			_dust_mesh.radius = 0.5
			_dust_mesh.height = 1.0
			_dust_mesh.radial_segments = 6
			_dust_mesh.rings = 3
			var mat := StandardMaterial3D.new()
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.vertex_color_use_as_albedo = true
			mat.albedo_color = DUST_COLOUR
			_dust_mesh.material = mat
		p.color_ramp = _dust_fade
		p.mesh = _dust_mesh
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(p)
		p.finished.connect(_dust_pool.append.bind(p)) # a finished puff waits for the next one
	else:
		p = _dust_pool.pop_back()
	p.position = Vector3(at.x, height, at.y)
	p.restart()
