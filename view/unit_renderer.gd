# Approach B, provisional until docs/decisions.md 'Unit drawing' is decided.
class_name UnitRenderer
extends Node3D
## Draws every living sim unit as one MeshInstance3D (shared mesh per key, shared material per side), places it from
## sim state, animates by code. Approach-specific details stay in this file and team_colour.gdshader; the public API
## (setup, sync, play, set_selected) does not change if the drawing approach does.

# View tuning (not rules data).
const HERO_SCALE := 1.15
const BOB_HEIGHT := 0.05  # metres, while moving
const BOB_RATE := 14.0  # radians per second
const SWAY_ANGLE := 0.03  # radians, standing
const SWAY_RATE := 1.6
const LUNGE_DIST := 0.3  # metres toward the target
const LUNGE_TIME := 0.15
const FLASH_TIME := 0.1
const DEATH_TIME := 0.65  # tip over for the first part, sink for the rest
const DEATH_TIP := 0.4  # fraction of DEATH_TIME spent tipping
const DEATH_SINK := 0.6  # metres
const MIN_FRAME := 1.0 / 60.0  # animation clock advances at least this much per sync call, so animations also finish when frames are fast
const FALLBACK_COLOUR := Color(0.5, 0.5, 0.5)
const RING_COLOUR := Color(1.0, 0.8, 0.2)
const MOVE_EPS := 0.0005  # metres per step that count as moving

class Slot extends RefCounted:
	var node: MeshInstance3D
	var prev_pos := Vector2.ZERO
	var cur_pos := Vector2.ZERO
	var prev_yaw := 0.0
	var cur_yaw := 0.0
	var scale := 1.0
	var phase := 0.0
	var seen := -1  # sync stamp
	var lunge := 0.0  # seconds left
	var lunge_dir := Vector2.ZERO
	var flash := 0.0  # seconds left
	var dying := -1.0  # seconds since death started, -1 = alive
	var radius := 0.5

var _colours: Array[Color] = []
var _materials: Array[ShaderMaterial] = []
var _meshes := {}  # key to Mesh
var _slots := {}  # unit id to Slot
var _free: Array[MeshInstance3D] = []
var _rings := {}  # unit id to ring MeshInstance3D, only for selected living units
var _ring_mesh: TorusMesh
var _ring_material: StandardMaterial3D
var _selected := {}  # unit id to true
var _shader: Shader
var _stamp := 0
var _last_msec := 0
var _clock := 0.0


func setup(side_colours: Array[Color]) -> void:
	_colours = side_colours
	_materials.clear()


## Places every living unit (and every unit whose death animation is still running) between its previous and its
## current sim step by blend. Call every frame. O(units), reuses nodes.
func sync(units: Array[SimUnit], blend: float) -> void:
	var now := Time.get_ticks_msec()
	var dt := minf(maxf((now - _last_msec) / 1000.0, MIN_FRAME), 0.1) if _last_msec > 0 else MIN_FRAME
	_last_msec = now
	_clock += dt
	_stamp += 1
	for u in units:
		var s: Slot = _slots.get(u.id)
		if s == null:
			if u.dead:
				continue
			s = _new_slot(u)
		s.seen = _stamp
		if u.dead:
			if s.dying < 0.0:
				s.dying = 0.0
		else:
			var yaw := atan2(u.facing.x, u.facing.y)
			if u.pos != s.cur_pos:  # a new sim step
				s.prev_pos = s.cur_pos
				s.prev_yaw = s.cur_yaw
				s.cur_pos = u.pos
			s.cur_yaw = yaw
		_pose(s, u, blend, dt)
	for id in _slots.keys():  # units gone from the list
		var s: Slot = _slots[id]
		if s.seen != _stamp:
			_release(id, s)
	for id in _rings.keys():  # rings of units no longer selected or alive go
		var s: Slot = _slots.get(id)
		if s == null or s.dying >= 0.0 or not _selected.has(id):
			_rings[id].free()
			_rings.erase(id)
	for id in _selected:  # rings of selected living units appear and follow
		var s: Slot = _slots.get(id)
		if s == null or s.dying >= 0.0:
			continue
		if not _rings.has(id):
			var ring := MeshInstance3D.new()
			ring.mesh = _get_ring_mesh()
			ring.scale = Vector3(s.radius * 1.4, 1.0, s.radius * 1.4)
			ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(ring)
			_rings[id] = ring
		_rings[id].position = Vector3(s.node.position.x, 0.03, s.node.position.z)


## Reacts to sim events: hit makes the attacker lunge and the target flash, death starts the fall.
func play(event: Dictionary) -> void:
	match event.get("kind"):
		"hit":
			var a: Slot = _slots.get(event.attacker)
			var t: Slot = _slots.get(event.target)
			if t != null:
				t.flash = FLASH_TIME
			if a != null and t != null:
				a.lunge = LUNGE_TIME
				a.lunge_dir = (t.cur_pos - a.cur_pos).normalized()
		"death":
			var s: Slot = _slots.get(event.id)
			if s != null and s.dying < 0.0:
				s.dying = 0.0


func set_selected(ids: Array[int]) -> void:
	_selected.clear()
	for id in ids:
		_selected[id] = true


## Number of unit nodes currently drawn (visible).
func visible_count() -> int:
	var n := 0
	for s: Slot in _slots.values():
		if s.node.visible:
			n += 1
	return n


## The node drawing a unit, or null.
func node_of(id: int) -> Node3D:
	var s: Slot = _slots.get(id)
	return s.node if s != null else null


func _pose(s: Slot, u: SimUnit, blend: float, dt: float) -> void:
	var p := s.prev_pos.lerp(s.cur_pos, blend)
	var yaw := lerp_angle(s.prev_yaw, s.cur_yaw, blend)
	var y := 0.0
	var sway := 0.0
	var tip := 0.0
	if s.dying >= 0.0:
		s.dying += dt
		if s.dying >= DEATH_TIME:
			_release(u.id, s)
			return
		var k := s.dying / DEATH_TIME
		tip = smoothstep(0.0, DEATH_TIP, k) * (PI / 2.0)
		y = -DEATH_SINK * smoothstep(DEATH_TIP, 1.0, k)
	else:
		if s.cur_pos.distance_to(s.prev_pos) > MOVE_EPS:
			y = absf(sin(_clock * BOB_RATE + s.phase)) * BOB_HEIGHT
		else:
			sway = sin(_clock * SWAY_RATE + s.phase) * SWAY_ANGLE
		if s.lunge > 0.0:
			s.lunge = maxf(s.lunge - dt, 0.0)
			p += s.lunge_dir * (sin(PI * (1.0 - s.lunge / LUNGE_TIME)) * LUNGE_DIST)
		if s.flash > 0.0:
			s.flash = maxf(s.flash - dt, 0.0)
			s.node.set_instance_shader_parameter("flash", s.flash / FLASH_TIME)
	s.node.position = Vector3(p.x, y, p.y)
	s.node.basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -tip) * Basis(Vector3.FORWARD, sway) * Basis.from_scale(Vector3.ONE * s.scale)


func _new_slot(u: SimUnit) -> Slot:
	var s := Slot.new()
	s.prev_pos = u.pos
	s.cur_pos = u.pos
	s.prev_yaw = atan2(u.facing.x, u.facing.y)
	s.cur_yaw = s.prev_yaw
	s.scale = HERO_SCALE if u.cls == "hero" else 1.0
	s.phase = fmod(u.id * 0.7, TAU)
	s.radius = u.radius
	var n: MeshInstance3D = _free.pop_back() if not _free.is_empty() else MeshInstance3D.new()
	n.mesh = _mesh_of(u.key)
	n.material_override = _material_of(u.side)
	n.set_instance_shader_parameter("flash", 0.0)
	n.visible = true
	if n.get_parent() == null:
		add_child(n)
	s.node = n
	_slots[u.id] = s
	return s


func _release(id: int, s: Slot) -> void:
	s.node.visible = false
	_free.append(s.node)
	_slots.erase(id)


func _material_of(side: int) -> ShaderMaterial:
	while _materials.size() <= side:
		var i := _materials.size()
		if _shader == null:
			_shader = load("res://view/team_colour.gdshader")
		var m := ShaderMaterial.new()
		m.shader = _shader
		m.set_shader_parameter("side_color", _colours[i] if i < _colours.size() else FALLBACK_COLOUR)
		_materials.append(m)
	return _materials[side]


func _mesh_of(key: String) -> Mesh:
	if _meshes.has(key):
		return _meshes[key]
	var mesh: Mesh = null
	var root: Node = (load("res://assets/models/%s_ss.glb" % key) as PackedScene).instantiate()
	var stack: Array[Node] = [root]
	while not stack.is_empty() and mesh == null:
		var c: Node = stack.pop_back()
		if c is MeshInstance3D:
			mesh = c.mesh
		stack.append_array(c.get_children())
	root.free()
	_meshes[key] = mesh
	return mesh


func _get_ring_mesh() -> TorusMesh:
	if _ring_mesh == null:
		_ring_mesh = TorusMesh.new()
		_ring_mesh.inner_radius = 0.9
		_ring_mesh.outer_radius = 1.0
		_ring_mesh.rings = 24
		_ring_mesh.ring_segments = 4
		_ring_material = StandardMaterial3D.new()
		_ring_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_ring_material.albedo_color = RING_COLOUR
		_ring_mesh.material = _ring_material
	return _ring_mesh
