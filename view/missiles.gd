class_name Missiles
extends Node3D
## Shots in flight (phase 10 Part 1): one MultiMeshInstance3D per kind of GameData.MISSILES, no node per shot. A missile
## holds positions, never unit ids, so one whose shooter died still lands. It flies a parabola, points along it, and on
## landing sends `landed` once; one with `stick > 0` then stays tilted in the ground for that long (at most MAX_STUCK
## of all kinds, the oldest goes first). Looks only: the sim has no misses and never reads this.

## { kind, at: Vector3, target_id } once per missile, when it reaches its end point.
signal landed(info: Dictionary)

const MAX_FLYING := 600 # per kind; a shot launched beyond it is not drawn
const MAX_STUCK := 600 # landed missiles kept, all kinds together
const STUCK_SINK := 0.35 # share of its length a stuck missile is buried
const IRON := Color("#3b3d42")
const MIN_FLIGHT := 0.05 # seconds, so a point-blank shot still shows one frame

## Set by the view: ground height at an (x, z) point; without it a landing stays at the aim point's height.
var ground := Callable()

var _kinds := { } # kind -> Kind
var _free: Array[Missile] = []
var _stuck_total := 0
var _seq := 0
var _queue: Array[Missile] = [] # stuck missiles in landing order; entries gone or reused are skipped by `seq`
var _queue_seq: Array[int] = []
var _queue_head := 0
var _rng := RandomNumberGenerator.new()


class Kind extends RefCounted:
	var spec: Dictionary
	var mm: MultiMesh
	var recs: Array[Missile] = [] # instance i of the multimesh = recs[i]
	var flying := 0


class Missile extends RefCounted:
	var kind: Kind
	var name := ""
	var idx := 0
	var from := Vector3.ZERO
	var to := Vector3.ZERO
	var lift := 0.0
	var t := 0.0
	var dur := 1.0
	var target_id := -1
	var stuck := false
	var seq := 0
	var stick_left := 0.0


## Seconds a shot of `kind` takes over `dist` metres.
static func flight_time(kind: String, dist: float) -> float:
	return dist / float(GameData.MISSILES[kind].speed)


## Where a shot is at `k` (0 to 1) of its way: the straight line plus `lift` metres at the middle.
static func arc_point(from: Vector3, to: Vector3, lift: float, k: float) -> Vector3:
	return from.lerp(to, k) + Vector3.UP * (lift * 4.0 * k * (1.0 - k))


func _exit_tree() -> void: # Missile and Kind point at each other: cut the cycle so both are freed
	for k: Kind in _kinds.values():
		k.recs.clear()
	_kinds.clear()
	_queue.clear()
	_free.clear()


func in_flight() -> int:
	var n := 0
	for k: Kind in _kinds.values():
		n += k.flying
	return n


func stuck() -> int:
	return _stuck_total


## Sends one missile of `kind` from `from` towards `to`. A kind that sticks lands on the ground within its `scatter`
## of `to`, any other ends at `to`.
func launch(kind: String, from: Vector3, to: Vector3, target_id: int, least_lift := 0.0) -> void:
	var k := _kind(kind)
	if k.flying >= MAX_FLYING:
		return
	var spec: Dictionary = k.spec
	var end := to
	if spec.stick > 0.0:
		var a := _rng.randf() * TAU
		var r: float = spec.scatter * sqrt(_rng.randf())
		end = Vector3(to.x + cos(a) * r, to.y, to.z + sin(a) * r)
		if ground.is_valid():
			end.y = ground.call(Vector2(end.x, end.z))
	var m: Missile = _free.pop_back() if not _free.is_empty() else Missile.new()
	m.kind = k
	m.name = kind
	m.from = from
	m.to = end
	var dist := from.distance_to(end)
	m.lift = maxf(minf(dist * float(spec.arc), float(spec.arc_max)), least_lift) # least_lift: over a wall in its way
	m.dur = maxf(flight_time(kind, dist), MIN_FLIGHT)
	m.t = 0.0
	m.target_id = target_id
	m.stuck = false
	m.idx = k.recs.size()
	k.recs.append(m)
	k.flying += 1
	k.mm.visible_instance_count = k.recs.size()
	k.mm.set_instance_transform(m.idx, _flying_transform(m))


## Moves every missile on by `dt` seconds: flying ones along their path, landed ones counting down their stay.
func step(dt: float) -> void:
	for k: Kind in _kinds.values():
		var i := k.recs.size() - 1
		while i >= 0: # backwards: a removal swaps in the last one, which has been done already
			var m := k.recs[i]
			if m.stuck:
				m.stick_left -= dt
				if m.stick_left <= 0.0:
					_stuck_total -= 1
					_remove(m)
			else:
				m.t += dt
				if m.t >= m.dur:
					_land(m)
				else:
					k.mm.set_instance_transform(m.idx, _flying_transform(m))
			i -= 1
	while _stuck_total > MAX_STUCK:
		_evict_oldest()


func _land(m: Missile) -> void:
	var k := m.kind
	k.flying -= 1
	var info := { kind = m.name, at = m.to, target_id = m.target_id }
	if k.spec.stick > 0.0:
		m.stuck = true
		m.stick_left = k.spec.stick
		_seq += 1
		m.seq = _seq
		_queue.append(m)
		_queue_seq.append(m.seq)
		_stuck_total += 1
		k.mm.set_instance_transform(m.idx, _stuck_transform(m))
	else:
		_remove(m)
	landed.emit(info)


func _evict_oldest() -> void:
	while _queue_head < _queue.size():
		var m := _queue[_queue_head]
		var s := _queue_seq[_queue_head]
		_queue[_queue_head] = null
		_queue_head += 1
		if m.stuck and m.seq == s:
			_stuck_total -= 1
			_remove(m)
			break
	if _queue_head > 256 and _queue_head * 2 > _queue.size(): # drop the spent front now and then
		_queue = _queue.slice(_queue_head)
		_queue_seq = _queue_seq.slice(_queue_head)
		_queue_head = 0


## Takes `m` out of its multimesh, the last instance moving into its place.
func _remove(m: Missile) -> void:
	var k := m.kind
	var last: Missile = k.recs.pop_back()
	if last != m:
		k.recs[m.idx] = last
		last.idx = m.idx
		k.mm.set_instance_transform(last.idx, _stuck_transform(last) if last.stuck else _flying_transform(last))
	k.mm.visible_instance_count = k.recs.size()
	m.stuck = false
	m.kind = null
	_free.append(m)


func _flying_transform(m: Missile) -> Transform3D:
	var k := clampf(m.t / m.dur, 0.0, 1.0)
	var at := arc_point(m.from, m.to, m.lift, k)
	var ahead := arc_point(m.from, m.to, m.lift, minf(k + 0.05, 1.0))
	var way := ahead - at
	if way.length_squared() < 0.000001:
		way = m.to - m.from
	return _along(at, way)


func _stuck_transform(m: Missile) -> Transform3D:
	var way := m.to - arc_point(m.from, m.to, m.lift, 0.95) # the last stretch of the arc
	var down := way.normalized() if way.length_squared() > 0.000001 else Vector3.DOWN
	return _along(m.to + down * (m.kind.spec.length * STUCK_SINK) - down * (m.kind.spec.length * 0.5), way)


## A transform at `at` whose Y axis (the mesh's length) lies along `way`.
static func _along(at: Vector3, way: Vector3) -> Transform3D:
	var y := way.normalized() if way.length_squared() > 0.000001 else Vector3.DOWN
	var x := y.cross(Vector3.UP)
	x = x.normalized() if x.length_squared() > 0.000001 else Vector3.RIGHT
	return Transform3D(Basis(x, y, x.cross(y)), at)


## An arrow, bolt or javelin along Y, tip up: a wooden shaft (surface 0), an iron head, and with `vanes` in its block
## three feathers at the tail. Head and feathers are drawn larger than life, to read from the battle camera.
static func _shaft_mesh(spec: Dictionary) -> ArrayMesh:
	var out := ArrayMesh.new()
	var l: float = spec.length
	var r: float = spec.radius
	var head: float = (0.13 if spec.has("head") else 0.2) * l
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = l - head
	c.radial_segments = 5
	c.rings = 1
	st.append_from(c, 0, Transform3D(Basis(), Vector3.DOWN * head / 2.0))
	st.commit(out)
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	c = CylinderMesh.new()
	c.top_radius = 0.0
	c.bottom_radius = r * 3.2
	c.height = head
	c.radial_segments = 4
	c.rings = 1
	st.append_from(c, 0, Transform3D(Basis(), Vector3.UP * (l - head) / 2.0))
	st.set_material(_plain(spec.get("head", IRON)))
	st.commit(out)
	if spec.has("binding"): # hide wound round the shaft under the head, as on the one in the hand
		st = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		c = CylinderMesh.new()
		c.top_radius = r * 1.6
		c.bottom_radius = r * 1.6
		c.height = 0.08 * l
		c.radial_segments = 5
		c.rings = 1
		st.append_from(c, 0, Transform3D(Basis(), Vector3.UP * (l * 0.5 - head - 0.03 * l)))
		st.set_material(_plain(spec.binding))
		st.commit(out)
	if spec.has("vanes"):
		st = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 3:
			var side := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 3.0) * r * 5.0
			var tail := Vector3.DOWN * l / 2.0
			var nock := tail + Vector3.UP * 0.05 * l
			var front := tail + Vector3.UP * 0.32 * l
			for p: Vector3 in [nock, tail + side, front, front, tail + side, tail + side + Vector3.UP * 0.18 * l]:
				st.set_normal(Vector3.UP)
				st.add_vertex(p)
		var m := _plain(spec.vanes)
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		st.set_material(m)
		st.commit(out)
	return out


static func _plain(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.9
	return m


func _kind(kind: String) -> Kind:
	var k: Kind = _kinds.get(kind)
	if k != null:
		return k
	k = Kind.new()
	k.spec = GameData.MISSILES[kind]
	var mesh: Mesh
	if k.spec.length < 4.0 * k.spec.radius: # a stone: a ball
		var s := SphereMesh.new()
		s.radius = k.spec.radius
		s.height = 2.0 * k.spec.radius
		s.radial_segments = 8
		s.rings = 4
		mesh = s
	else:
		mesh = _shaft_mesh(k.spec)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = k.spec.colour
	mat.roughness = 0.9
	if k.spec.get("glow", false): # a hex shines, by night too
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.surface_set_material(0, mat)
	k.mm = MultiMesh.new()
	k.mm.transform_format = MultiMesh.TRANSFORM_3D
	k.mm.mesh = mesh
	k.mm.instance_count = MAX_FLYING + MAX_STUCK
	k.mm.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.name = kind
	node.multimesh = k.mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	_kinds[kind] = k
	return k
