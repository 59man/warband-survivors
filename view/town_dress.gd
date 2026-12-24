class_name TownDress
extends Node3D
## What makes the ground inside a siege's walls a town (phase 10 Part 4b): trodden earth, the paved square, a street from every
## gate to it with a lane to every building, and clutter against the buildings' walls. Looks only: the sim knows none of
## it. Clutter therefore stands within CLUTTER_OUT of a blocked rect, where men seldom walk.

const STREET := 7.0 # metres wide, the main street
const LANE := 3.5
const CLUTTER_OUT := 1.1 # metres from a building's wall
const CLUTTER_STEP := 3.2 # metres of wall per piece, about
const PLAIN: Array[String] = ["wall", "corner", "gate", "tower", "river"] # blocks that get no lane and no clutter
const WOOD := Color("#6b4c30")
const WOOD_DARK := Color("#4a3422")
const STRAW := Color("#8f7a45")
const SACK := Color("#8a7a5c")
const STONE := Color("#77766d")


## `earth` draws the yard, `road` the streets and the square (their edges fray: UV.x).
func setup(sim: BattleSim, earth: Material, road: Material) -> void:
	if sim.gates.is_empty() or sim.keep.is_empty():
		return
	var yard := PlaneMesh.new()
	yard.size = sim.inner.size
	_show("Yard", yard, earth, Vector3(sim.inner.get_center().x, 0.012, sim.inner.get_center().y))
	var square: Vector2 = sim.keep.pos
	var out := Vector2(sim.keep.r + 1.0, 0.0)
	var roads := streets(sim)
	var widths: Array[float] = []
	widths.resize(roads.size())
	widths.fill(STREET)
	roads.append(PackedVector2Array([square - out, square + out]))
	widths.append(out.x * 2.0)
	var main := roads.size()
	for b: Dictionary in sim.blocks:
		if b.piece in PLAIN or b.piece == "house" or b.piece == "keep":
			continue
		var c: Vector2 = b.rect.get_center()
		var to := square
		for i in main:
			var on := Geometry2D.get_closest_point_to_segment(c, roads[i][0], roads[i][1])
			if c.distance_squared_to(on) < c.distance_squared_to(to):
				to = on
		roads.append(PackedVector2Array([c, to]))
		widths.append(LANE)
	_show("Streets", _roads(roads, widths), road, Vector3(0.0, 0.024, 0.0))
	_clutter(sim)


## Every gate's street, [gate, square].
static func streets(sim: BattleSim) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for g in sim.gates:
		var way := sim.out_at(g.pos)
		var to: Vector2 = sim.keep.pos
		out.append(PackedVector2Array([g.pos, Vector2(to.x, g.pos.y) if way.x != 0.0 else Vector2(g.pos.x, to.y)]))
	return out


func _show(title: String, mesh: Mesh, mat: Material, at: Vector3) -> void:
	var n := MeshInstance3D.new()
	n.name = title
	n.mesh = mesh
	n.material_override = mat
	n.position = at
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)


## Flat ribbons: UV.x runs from 0 in the middle to 1 at both edges and the ends.
func _roads(roads: Array[PackedVector2Array], widths: Array[float]) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	st.set_color(Color.WHITE)
	for i in roads.size():
		var p := roads[i][0]
		var q := roads[i][1]
		if p.distance_to(q) < 1.0:
			continue
		var side := p.direction_to(q).orthogonal() * widths[i] * 0.5
		for s: float in [-1.0, 1.0]:
			var quad := [[p, 0.0], [q, 0.0], [q + side * s, 1.0], [p + side * s, 1.0]]
			for k: int in ([0, 2, 1, 0, 3, 2] if s > 0.0 else [0, 1, 2, 0, 2, 3]):
				st.set_uv(Vector2(quad[k][1], 0.0))
				st.add_vertex(Vector3(quad[k][0].x, 0.0, quad[k][0].y))
	return st.commit()


## Barrels, crates, sacks, woodpiles and hay along the buildings' walls.
func _clutter(sim: BattleSim) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var kinds := [_barrels(), _crates(), _sacks(), _woodpile(), _hay()]
	var at: Array[Array] = [[], [], [], [], []]
	for p in clutter_spots(sim):
		var turn := Basis(Vector3.UP, roundi(rng.randf()) * PI / 2.0 + rng.randf_range(-0.2, 0.2))
		at[rng.randi() % kinds.size()].append(Transform3D(turn, Vector3(p.x, 0.0, p.y)))
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 1.0
	for k in kinds.size():
		_many("Clutter%d" % k, kinds[k], mat, at[k])


## Where the clutter stands: CLUTTER_OUT from the buildings' walls, clear of every block and the gates' streets.
static func clutter_spots(sim: BattleSim) -> PackedVector2Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var out := PackedVector2Array()
	var ways := streets(sim)
	for b: Dictionary in sim.blocks:
		if b.piece in PLAIN:
			continue
		var ring: Rect2 = b.rect.grow(CLUTTER_OUT)
		var corners := [ring.position, Vector2(ring.end.x, ring.position.y), ring.end, Vector2(ring.position.x, ring.end.y)]
		for s in 4:
			var from: Vector2 = corners[s]
			var to: Vector2 = corners[(s + 1) % 4]
			var side := from.distance_to(to)
			for i in floori(side / CLUTTER_STEP):
				var p := from.lerp(to, (i + rng.randf_range(0.2, 0.8)) * CLUTTER_STEP / side)
				if rng.randf() < 0.45 or ways.any(func(w: PackedVector2Array) -> bool: return p.distance_to(Geometry2D.get_closest_point_to_segment(p, w[0], w[1])) < STREET * 0.5 + 1.0):
					continue
				if not sim.blocks.any(func(o: Dictionary) -> bool: return o.rect.grow(0.4).has_point(p)):
					out.append(p)
	return out


func _many(title: String, mesh: Mesh, mat: Material, at: Array) -> void:
	if at.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = at.size()
	for i in at.size():
		mm.set_instance_transform(i, at[i])
	var n := MultiMeshInstance3D.new()
	n.name = title
	n.multimesh = mm
	n.material_override = mat
	add_child(n)


## One coloured mesh from `parts`: [mesh, Transform3D, colour].
static func _join(parts: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for part: Array in parts:
		var arrays: Array = part[0].surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var t: Transform3D = part[1]
		for i: int in arrays[Mesh.ARRAY_INDEX]:
			st.set_color(part[2])
			st.set_normal((t.basis * normals[i]).normalized())
			st.add_vertex(t * points[i])
	return st.commit()


static func _box(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m


static func _tube(r: float, top: float, h: float, sides := 8) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.bottom_radius = r
	m.top_radius = top
	m.height = h
	m.radial_segments = sides
	m.rings = 1
	return m


static func _at(x: float, y: float, z: float, turn := Basis.IDENTITY) -> Transform3D:
	return Transform3D(turn, Vector3(x, y, z))


static func _barrels() -> ArrayMesh:
	var lying := Basis(Vector3.RIGHT, PI / 2.0)
	return _join([
		[_tube(0.38, 0.38, 1.0), _at(-0.45, 0.5, 0.0), WOOD],
		[_tube(0.41, 0.41, 0.12), _at(-0.45, 0.5, 0.0), WOOD_DARK],
		[_tube(0.38, 0.38, 1.0), _at(0.45, 0.5, 0.1), WOOD],
		[_tube(0.38, 0.38, 1.0), _at(1.3, 0.38, 0.0, lying), WOOD_DARK],
	])


static func _crates() -> ArrayMesh:
	return _join([
		[_box(Vector3(1.0, 0.9, 0.9)), _at(-0.4, 0.45, 0.0), WOOD],
		[_box(Vector3(0.8, 0.7, 0.8)), _at(0.6, 0.35, 0.1, Basis(Vector3.UP, 0.3)), WOOD_DARK],
		[_box(Vector3(0.7, 0.6, 0.7)), _at(-0.3, 1.2, 0.0, Basis(Vector3.UP, 0.5)), WOOD],
	])


static func _sacks() -> ArrayMesh:
	return _join([
		[_tube(0.42, 0.22, 0.75, 7), _at(-0.5, 0.37, 0.0), SACK],
		[_tube(0.42, 0.22, 0.7, 7), _at(0.3, 0.35, 0.15), SACK],
		[_tube(0.4, 0.2, 0.65, 7), _at(-0.1, 0.32, -0.4), STONE],
	])


static func _woodpile() -> ArrayMesh:
	var parts := []
	var lying := Basis(Vector3.BACK, PI / 2.0)
	for row in 3:
		for i in 4 - row:
			parts.append([_tube(0.17, 0.17, 1.8, 6), _at(0.0, 0.17 + row * 0.3, (i - (3 - row) * 0.5) * 0.35, lying), WOOD if (i + row) % 2 else WOOD_DARK])
	return _join(parts)


static func _hay() -> ArrayMesh:
	return _join([[_tube(1.0, 0.75, 0.8, 9), _at(0.0, 0.4, 0.0), STRAW], [_tube(0.75, 0.1, 0.8, 9), _at(0.0, 1.2, 0.0), STRAW]])
