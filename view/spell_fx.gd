class_name SpellFx
extends Node3D
## Spell effects by data (phase 10 Part 1): a `spell` event plays the look named by GameData.SPELLS[k].fx.look, in the
## spell's colour. Every effect is a pooled set of nodes (CPUParticles3D, a ring, a ball), none made per cast once the
## pool is warm. Looks only: the sim never reads this. A burst (area spell) flies a ball from the caster first and its
## fire and smoke start when the ball lands; a wisps curse starts its cloud when the wisps arrive.

## Per look: `time` seconds from the second stage (landing, arrival, or the start) to the end, `min_radius` metres.
const LOOKS := {
	motes = { time = 1.4, min_radius = 1.2 },
	pulse = { time = 1.2, min_radius = 3.0 },
	burst = { time = 3.0, min_radius = 2.0 },
	wisps = { time = 1.6, min_radius = 1.4 },
	circle = { time = 1.8, min_radius = 2.0 },
}
const MAX_PER_LOOK := 16 # a cast beyond it takes over the oldest
const PARTICLE_LIFE := 0.6 # seconds a spark lives; looping emitters stop this long before the effect ends
const WISP_SPEED := 30.0 # m/s the wisps fly
const RING_TIME := 1.0 # seconds a pulse ring or a summon circle grows and fades
const RING_LIFT := 0.2 # metres above the ground
const FIRE_HEIGHT := 0.4

## Set by the view: ground height at an (x, z) point.
var ground := Callable()

var _pools := { } # look -> Array[Fx]
var _glow: SphereMesh
var _smoke: SphereMesh
var _ring_mesh: TorusMesh
var _fade_glow: Gradient
var _fade_smoke: Gradient


class Fx extends RefCounted:
	var look := ""
	var age := 0.0
	var life := 0.0 # seconds in all; 0 = free
	var delay := 0.0 # seconds until the second stage starts
	var late_on := false
	var stopped := false
	var early: Array[CPUParticles3D] = []
	var late: Array[CPUParticles3D] = []
	var loops: Array[CPUParticles3D] = [] # emitters that keep going until `life - PARTICLE_LIFE`
	var ring: MeshInstance3D
	var ring_mat: StandardMaterial3D
	var ring_radius := 1.0
	var ball: MeshInstance3D
	var ball_mat: StandardMaterial3D
	var from := Vector3.ZERO
	var to := Vector3.ZERO
	var lift := 0.0


## Plays the look of spell event `e` (a `spell` event): `from` is the caster, `to` the centre of the effect.
func play(e: Dictionary, from: Vector3, to: Vector3) -> void:
	var sp: Dictionary = GameData.SPELLS[e.spell]
	var look: String = sp.fx.look
	var spec: Dictionary = LOOKS[look]
	var colour: Color = sp.colour
	var radius := maxf(float(e.radius), float(spec.min_radius))
	var f := _take(look)
	f.age = 0.0
	f.late_on = false
	f.stopped = false
	f.from = from
	f.to = to
	f.delay = 0.0
	match look:
		"motes":
			_aim(f.early[0], to, radius, colour, Vector3.UP * 1.5)
		"pulse":
			_aim(f.early[0], to, radius, colour, Vector3.UP * 0.5)
			_ring(f, to, radius, colour)
		"burst":
			var m: Dictionary = sp.fx.missile
			var dist := from.distance_to(to)
			f.delay = maxf(dist / float(m.speed), Missiles.MIN_FLIGHT)
			f.lift = dist * float(m.arc)
			f.ball.scale = Vector3.ONE * float(m.size)
			f.ball_mat.albedo_color = colour
			f.ball.position = from
			f.ball.visible = true
			_aim(f.late[0], to + Vector3.UP * FIRE_HEIGHT, radius, colour.lightened(0.2), Vector3.UP * 2.5)
			_aim(f.late[1], to + Vector3.UP * FIRE_HEIGHT, radius, colour.darkened(0.7), Vector3.UP * 1.2)
		"wisps":
			var way := to - from
			var dist := way.length()
			f.delay = maxf(dist / WISP_SPEED, Missiles.MIN_FLIGHT)
			var w := f.early[0]
			_aim(w, from, 0.3, colour.darkened(0.5), Vector3.ZERO)
			w.direction = way.normalized() if dist > 0.01 else Vector3.UP
			w.initial_velocity_min = WISP_SPEED * 0.9
			w.initial_velocity_max = WISP_SPEED
			w.lifetime = f.delay
			_aim(f.late[0], to + Vector3.UP * 1.0, radius, colour.darkened(0.6), Vector3.UP * 0.4)
		"circle":
			_ring(f, to, radius, colour)
			_aim(f.late[0], to, radius, colour.darkened(0.7), Vector3.UP * 2.0)
	f.life = f.delay + float(spec.time)
	for p in f.early:
		p.restart()
	if f.delay <= 0.0:
		_start_late(f)


## Moves every effect on by `dt` seconds.
func step(dt: float) -> void:
	for look: String in _pools:
		for f: Fx in _pools[look]:
			if f.life > 0.0:
				_step_fx(f, dt)


## Effects of `look` playing now (all looks if empty).
func active(look := "") -> int:
	var n := 0
	for l: String in _pools:
		if look == "" or look == l:
			for f: Fx in _pools[l]:
				if f.life > 0.0:
					n += 1
	return n


## Effects of `look` playing whose second stage (a burst's fire, a curse's cloud) has started.
func landed(look: String) -> int:
	var n := 0
	for f: Fx in _pools.get(look, []):
		if f.life > 0.0 and f.late_on:
			n += 1
	return n


## Nodes held in all pools (a test aid: warm pools stop growing).
func pooled_nodes() -> int:
	return get_child_count()


func _step_fx(f: Fx, dt: float) -> void:
	f.age += dt
	if f.age >= f.life:
		_finish(f)
		return
	if not f.late_on and f.age >= f.delay:
		_start_late(f)
	if f.ball != null and f.ball.visible:
		f.ball.position = Missiles.arc_point(f.from, f.to + Vector3.UP * FIRE_HEIGHT, f.lift, clampf(f.age / f.delay, 0.0, 1.0))
	if f.ring != null:
		var k := clampf(f.age / RING_TIME, 0.0, 1.0)
		var s := f.ring_radius * lerpf(0.3, 1.0, k)
		f.ring.scale = Vector3(s, 0.3, s)
		f.ring_mat.albedo_color.a = 1.0 - k
		f.ring.visible = k < 1.0
	if not f.stopped and f.age >= f.life - PARTICLE_LIFE:
		f.stopped = true
		for p in f.loops:
			p.emitting = false


func _start_late(f: Fx) -> void:
	f.late_on = true
	if f.ball != null:
		f.ball.visible = false
	for p in f.late:
		p.restart()


func _finish(f: Fx) -> void:
	f.life = 0.0
	for p in f.early + f.late:
		p.emitting = false
	if f.ring != null:
		f.ring.visible = false
	if f.ball != null:
		f.ball.visible = false


## A free effect of `look`, a new one while the pool is below its cap, else the oldest running one.
func _take(look: String) -> Fx:
	var pool: Array = _pools.get(look, [])
	_pools[look] = pool
	var oldest: Fx
	for f: Fx in pool:
		if f.life <= 0.0:
			return f
		if oldest == null or f.age > oldest.age:
			oldest = f
	if pool.size() >= MAX_PER_LOOK:
		_finish(oldest)
		return oldest
	var f := _build(look)
	pool.append(f)
	return f


func _build(look: String) -> Fx:
	_make_shared()
	var f := Fx.new()
	f.look = look
	match look:
		"motes":
			f.early.append(_emitter(true, 14, 1.2, true, 0.2))
		"pulse":
			f.early.append(_emitter(true, 24, 1.0, true, 0.2))
			_add_ring(f)
		"burst":
			f.late.append(_emitter(true, 48, PARTICLE_LIFE, false, 0.0))
			f.late.append(_emitter(false, 20, PARTICLE_LIFE * 2.0, false, 0.0))
			f.loops.append_array(f.late)
			f.ball = MeshInstance3D.new()
			f.ball.mesh = _glow
			f.ball_mat = _unshaded()
			f.ball.material_override = f.ball_mat
			f.ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			f.ball.visible = false
			add_child(f.ball)
		"wisps":
			var w := _emitter(false, 14, 0.5, true, 0.0)
			w.spread = 12.0
			w.gravity = Vector3.ZERO
			f.early.append(w)
			f.late.append(_emitter(false, 18, 1.0, true, 0.3))
		"circle":
			_add_ring(f)
			f.late.append(_emitter(false, 28, 1.2, true, 0.7))
	return f


func _add_ring(f: Fx) -> void:
	f.ring_mat = _unshaded()
	f.ring = MeshInstance3D.new()
	f.ring.mesh = _ring_mesh
	f.ring.material_override = f.ring_mat
	f.ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	f.ring.visible = false
	add_child(f.ring)


func _ring(f: Fx, at: Vector3, radius: float, colour: Color) -> void:
	f.ring_radius = radius
	f.ring_mat.albedo_color = colour
	f.ring.position = Vector3(at.x, at.y + RING_LIFT, at.z)
	f.ring.scale = Vector3(radius * 0.3, 0.3, radius * 0.3)
	f.ring.visible = true


## Puts emitter `p` at `at`, spread over `radius` metres, in `colour`, rising at `lift`.
func _aim(p: CPUParticles3D, at: Vector3, radius: float, colour: Color, lift: Vector3) -> void:
	p.position = at
	p.emission_sphere_radius = radius
	p.color = colour
	p.gravity = lift


## `glow` particles are bright sparks, else dark smoke. Not started: `play` does it.
func _emitter(glow: bool, amount: int, life: float, one_shot: bool, burst: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.one_shot = one_shot
	p.emitting = false
	p.explosiveness = burst
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.direction = Vector3.UP
	p.spread = 60.0
	p.initial_velocity_min = 0.3
	p.initial_velocity_max = 1.2
	p.scale_amount_min = 1.0 if glow else 2.4 # large, to be seen from the battle camera; the spread is the true radius
	p.scale_amount_max = 2.0 if glow else 4.4
	p.mesh = _glow if glow else _smoke
	p.color_ramp = _fade_glow if glow else _fade_smoke
	p.local_coords = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p


func _unshaded() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


func _make_shared() -> void:
	if _glow != null:
		return
	var glow := _unshaded() # not additive: large sparks of any colour added up to white
	glow.vertex_color_use_as_albedo = true
	_glow = SphereMesh.new()
	_glow.radius = 0.25
	_glow.height = 0.5
	_glow.radial_segments = 6
	_glow.rings = 3
	_glow.material = glow
	var alpha := _unshaded()
	alpha.vertex_color_use_as_albedo = true
	_smoke = SphereMesh.new()
	_smoke.radius = 0.4
	_smoke.height = 0.8
	_smoke.radial_segments = 6
	_smoke.rings = 3
	_smoke.material = alpha
	_ring_mesh = TorusMesh.new()
	_ring_mesh.inner_radius = 0.75
	_ring_mesh.outer_radius = 1.0
	_ring_mesh.rings = 48
	_ring_mesh.ring_segments = 6
	_fade_glow = Gradient.new()
	_fade_glow.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.8), Color(1, 1, 1, 0)])
	_fade_glow.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
	_fade_smoke = Gradient.new()
	_fade_smoke.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)])
	_fade_smoke.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
