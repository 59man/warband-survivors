# Approach B, decided 2026-11-14, see docs/decisions.md "Unit drawing".
class_name UnitRenderer
extends Node3D
## Draws every living sim unit as one MeshInstance3D (shared mesh per key, shared material per side), places it from
## sim state, animates by code. Approach-specific details stay in this file and team_colour.gdshader; the public API
## (setup, sync, play, set_selected) does not change if the drawing approach does.

# View tuning (not rules data).
const HERO_SCALE := 1.15
const BOB_HEIGHT := 0.05 # metres, while moving
const BOB_RATE := 14.0 # radians per second
const SWAY_ANGLE := 0.03 # radians, standing
const SWAY_RATE := 1.6
const LUNGE_DIST := 0.3 # metres toward the target
const LUNGE_TIME := 0.15
const FLASH_TIME := 0.1
const FLASH_ALPHA := 0.5 # fixed for the whole flash, no fade
const DEATH_TIME := 1.0 # tip over for the first part, sink for the rest
const DEATH_TIP := 0.4 # fraction of DEATH_TIME spent tipping
const DEATH_SINK := 0.6 # metres
const FALLBACK_COLOUR := Color(0.5, 0.5, 0.5)
const RING_COLOUR := Color(1.0, 0.8, 0.2)
const MOVE_EPS := 0.0005 # metres per step that count as moving


class Slot extends RefCounted:
	var node: MeshInstance3D
	var side := 0
	var prev_pos := Vector2.ZERO
	var cur_pos := Vector2.ZERO
	var prev_yaw := 0.0
	var cur_yaw := 0.0
	var scale := 1.0
	var phase := 0.0
	var seen := -1 # sync stamp
	var lunge := 0.0 # seconds left
	var lunge_dir := Vector2.ZERO
	var flash := 0.0 # seconds left
	var dying := -1.0 # seconds since death started, -1 = alive
	var radius := 0.5
	var climb_y := -1.0 # height on a ladder (the sim's SimUnit.climb), -1 when not on one


var _colours: Array[Color] = []
var _materials: Array[ShaderMaterial] = []
var _flash_material: StandardMaterial3D # shared white overlay for every hit unit
var _meshes := { } # key to Mesh (null when the model could not be loaded)
var _slots := { } # unit id to Slot
var _free: Array[MeshInstance3D] = []
var _rings := { } # unit id to ring MeshInstance3D, only for selected living units
var _ring_mesh: TorusMesh
var _ring_material: StandardMaterial3D
## Ground point (Vector2, sim plane) -> height in metres. BattleView sets it to its terrain shape; flat by default.
var ground_height := func(_p: Vector2) -> float:
	return 0.0
var _selected := { } # unit id to true
var _shader: Shader
var _stamp := 0
var _clock := 0.0
var _last_sim_time := -1.0
var _gone: Array[int] = [] # scratch list, reused


func setup(side_colours: Array[Color]) -> void:
	_colours = side_colours
	_materials.clear()
	for s: Slot in _slots.values(): # a second setup recolours what is already drawn
		s.node.material_override = _material_of(s.side)


## Places every living unit (and every unit whose death animation is still running) between its previous and its
## current sim step by blend (0 to 1). Call every frame. dt is the frame time in seconds and drives every animation;
## sim_time is the sim's current time: a different value than in the last call means a new sim step. O(units), reuses nodes.
func sync(units: Array[SimUnit], blend: float, dt: float, sim_time: float) -> void:
	var new_step := sim_time != _last_sim_time
	_last_sim_time = sim_time
	_clock += dt
	_stamp += 1
	var drawn := 0
	for u in units:
		if u.fled: # ran off the field: gone at once, no fall
			if _slots.has(u.id):
				_release(u.id)
			continue
		var s: Slot = _slots.get(u.id)
		if s == null:
			if u.dead or u.structure: # the gate is drawn by the city, not here
				continue
			s = _new_slot(u)
			if s == null:
				continue
		elif not u.dead and new_step:
			s.prev_pos = s.cur_pos
			s.prev_yaw = s.cur_yaw
			s.cur_pos = u.pos
			s.cur_yaw = atan2(u.facing.x, u.facing.y)
			s.climb_y = GameData.WALL_HEIGHT * (1.0 - u.climb / GameData.CLIMB_TIME) if u.climb > 0.0 else -1.0
		s.seen = _stamp
		if u.dead and s.dying < 0.0:
			_start_dying(s)
		if _pose(s, u.id, blend, dt):
			drawn += 1
	if drawn != _slots.size(): # some slot's unit left the list
		for id: int in _slots:
			if _slots[id].seen != _stamp:
				_gone.append(id)
		for id in _gone:
			_release(id)
		_gone.clear()
	if not _rings.is_empty(): # rings of units no longer selected or alive go
		for id: int in _rings:
			var s: Slot = _slots.get(id)
			if s == null or s.dying >= 0.0 or not _selected.has(id):
				_gone.append(id)
		for id in _gone:
			_rings[id].free()
			_rings.erase(id)
		_gone.clear()
	for id: int in _selected: # rings of selected living units appear and follow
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
		var at: Vector3 = s.node.position
		_rings[id].position = Vector3(at.x, ground_height.call(Vector2(at.x, at.z)) + 0.03, at.z)


## Reacts to sim events: hit makes the attacker lunge and the target flash, death starts the fall.
## An event for an id that has no slot yet (not synced so far) is ignored.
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
				_start_dying(s)


func set_selected(ids: Array[int]) -> void:
	_selected.clear()
	for id in ids:
		_selected[id] = true


## Test hook, approach B only: number of unit nodes currently drawn (visible).
func visible_count() -> int:
	var n := 0
	for s: Slot in _slots.values():
		if s.node.visible:
			n += 1
	return n


## Test hook, approach B only: the node drawing a unit, or null.
func node_of(id: int) -> Node3D:
	var s: Slot = _slots.get(id)
	return s.node if s != null else null


## Test hook, approach B only: the selection ring of a unit, or null.
func ring_of(id: int) -> Node3D:
	return _rings.get(id)


## The corpse stays where it fell: without this the blend would carry it back to the previous step's place.
func _start_dying(s: Slot) -> void:
	s.dying = 0.0
	s.prev_pos = s.cur_pos
	s.prev_yaw = s.cur_yaw


## Positions and poses one slot; returns false when its death animation ended and the slot was released.
func _pose(s: Slot, id: int, blend: float, dt: float) -> bool:
	var p := s.prev_pos.lerp(s.cur_pos, blend)
	var yaw := lerp_angle(s.prev_yaw, s.cur_yaw, blend)
	var y: float = s.climb_y if s.climb_y >= 0.0 else ground_height.call(p)
	var sway := 0.0
	var tip := 0.0
	if s.flash > 0.0:
		s.flash = maxf(s.flash - dt, 0.0)
		s.node.material_overlay = _flash_overlay() if s.flash > 0.0 else null
	if s.dying >= 0.0:
		s.dying += dt
		if s.dying >= DEATH_TIME:
			_release(id)
			return false
		var k := s.dying / DEATH_TIME
		tip = smoothstep(0.0, DEATH_TIP, k) * (PI / 2.0)
		y -= DEATH_SINK * smoothstep(DEATH_TIP, 1.0, k)
	else:
		if s.cur_pos.distance_to(s.prev_pos) > MOVE_EPS:
			y += absf(sin(_clock * BOB_RATE + s.phase)) * BOB_HEIGHT
		else:
			sway = sin(_clock * SWAY_RATE + s.phase) * SWAY_ANGLE
		if s.lunge > 0.0:
			s.lunge = maxf(s.lunge - dt, 0.0)
			p += s.lunge_dir * (sin(PI * (1.0 - s.lunge / LUNGE_TIME)) * LUNGE_DIST)
	var b := Basis(Vector3.UP, yaw)
	if tip != 0.0:
		b *= Basis(Vector3.RIGHT, -tip)
	if sway != 0.0:
		b *= Basis(Vector3.FORWARD, sway)
	if s.scale != 1.0:
		b = b.scaled_local(Vector3.ONE * s.scale)
	s.node.transform = Transform3D(b, Vector3(p.x, y, p.y))
	return true


## Shows every drawn unit at its sim position at once, without the slide from the previous step: for units the sim
## moved between steps (deployment places them before the first step).
func snap(units: Array[SimUnit]) -> void:
	for u in units:
		var s: Slot = _slots.get(u.id)
		if s != null and not u.dead:
			s.cur_pos = u.pos
			s.prev_pos = u.pos
			s.cur_yaw = atan2(u.facing.x, u.facing.y)
			s.prev_yaw = s.cur_yaw


## Null when the unit's model is missing (reported once, the unit is not drawn).
func _new_slot(u: SimUnit) -> Slot:
	var mesh := _mesh_of(u.key)
	if mesh == null:
		return null
	var s := Slot.new()
	s.side = u.side
	s.prev_pos = u.pos
	s.cur_pos = u.pos
	s.prev_yaw = atan2(u.facing.x, u.facing.y)
	s.cur_yaw = s.prev_yaw
	s.scale = HERO_SCALE if u.cls == "hero" else 1.0
	s.phase = fmod(u.id * 0.7, TAU)
	s.radius = u.radius
	var n: MeshInstance3D = _free.pop_back() if not _free.is_empty() else MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = _material_of(u.side)
	n.material_overlay = null
	n.visible = true
	if n.get_parent() == null:
		add_child(n)
	s.node = n
	_slots[u.id] = s
	return s


func _release(id: int) -> void:
	var s: Slot = _slots[id]
	s.node.visible = false
	_free.append(s.node)
	_slots.erase(id)


func _flash_overlay() -> StandardMaterial3D:
	if _flash_material == null:
		_flash_material = StandardMaterial3D.new()
		_flash_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_flash_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_flash_material.albedo_color = Color(1.0, 1.0, 1.0, FLASH_ALPHA)
	return _flash_material


func _material_of(side: int) -> ShaderMaterial:
	while _materials.size() <= side:
		var i := _materials.size()
		if _shader == null:
			_shader = load("res://view/team_colour.gdshader")
		var m := ShaderMaterial.new()
		m.shader = _shader
		m.set_shader_parameter(
			"side_color",
			_colours[i] if i < _colours.size() else FALLBACK_COLOUR,
		)
		_materials.append(m)
	return _materials[side]


func _mesh_of(key: String) -> Mesh:
	if _meshes.has(key):
		return _meshes[key]
	var mesh: Mesh = null
	var path := "res://assets/models/%s_ss.glb" % key
	if ResourceLoader.exists(path):
		var root: Node = (load(path) as PackedScene).instantiate()
		var stack: Array[Node] = [root]
		while not stack.is_empty() and mesh == null:
			var c: Node = stack.pop_back()
			if c is MeshInstance3D:
				mesh = c.mesh
			stack.append_array(c.get_children())
		root.free()
	if mesh == null:
		push_error("UnitRenderer: no model mesh for unit key '%s' (%s)" % [key, path])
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
