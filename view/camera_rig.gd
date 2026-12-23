class_name CameraRig
extends Node3D
## Free battle camera. Sim (x, y) maps to 3D (x, 0, y); the ground is y = 0.
## Convention: yaw 0 looks toward sim -Y (3D -Z, Godot's default view); "forward on screen" is
## Vector2.UP.rotated(-yaw) in sim space. Pitch and lens follow the zoom (close_view). Feel tunables live here, not in Data.

const MIN_DISTANCE := 10.0
const MAX_DISTANCE := 140.0 # Task 15: the whole frontage of a 400-unit field battle on its 320 m wide arena
const PAN_SPEED := 0.8 # m/s per metre of distance at full input
const ROTATE_SPEED := 1.5 # rad per unit of rotate_by
const ZOOM_SPEED := 1.0 # m per unit of zoom_by
const FOLLOW_RATE := 6.0
const EDGE_EPS := 0.001
const SHAKE_DECAY := 0.7 # metres of shake lost per second

var camera := Camera3D.new()
var pitch_deg := 55.0
## Zoomed in, the camera comes down to CLOSE_PITCH and its lens narrows to CLOSE_FOV; from FAR_VIEW metres on it is `pitch_deg`
## and FAR_FOV. Steep and wide close up, men off the middle of the screen seem to topple (playtest 2026-12). Every ray
## still meets the ground: the pitch stays above half the lens. The campaign map switches it off.
const CLOSE_PITCH := 30.0
const CLOSE_FOV := 50.0
const FAR_FOV := 75.0
const FAR_VIEW := 60.0
var close_view := true
## Ground height at a sim point (BattleView.land_height_at); the camera looks at the land under its focus, not at sea level.
## Unset (the campaign map, tests) = flat at 0.
var height_at := Callable()
## How far the camera may zoom in and out. The battle keeps MIN_DISTANCE / MAX_DISTANCE; the campaign map (phase D Task 7)
## raises `max_distance` to frame a map hundreds of metres across (CameraRig cannot know the map's size).
var min_distance := MIN_DISTANCE
var max_distance := MAX_DISTANCE
var bounds := Rect2(0, 0, 160, 100):
	set(v):
		bounds = v
		focus = focus # re-clamp
var focus := Vector2(80, 50):
	set(v):
		focus = v.clamp(bounds.position, bounds.end - Vector2(EDGE_EPS, EDGE_EPS)) # Rect2.has_point excludes the end
		_apply()
var yaw := 0.0:
	set(v):
		yaw = v
		_apply()
var distance := 40.0:
	set(v):
		distance = clampf(v, min_distance, max_distance)
		_apply()


var _shake := 0.0 # metres of shake left


func _ready() -> void:
	add_child(camera)
	camera.current = true
	_apply()


## A short jolt of the picture, `metres` at first and fading out (PLAY-18: a gate, tower or wall breaking). It moves the lens
## sideways, never the focus, so panning and picking stay exact.
func shake(metres: float) -> void:
	_shake = maxf(_shake, metres)


func _process(dt: float) -> void:
	_shake = move_toward(_shake, 0.0, dt * SHAKE_DECAY)
	camera.h_offset = randf_range(-1.0, 1.0) * _shake
	camera.v_offset = randf_range(-1.0, 1.0) * _shake


func _apply() -> void:
	var k := clampf(inverse_lerp(min_distance, FAR_VIEW, distance), 0.0, 1.0) if close_view else 1.0
	camera.fov = lerpf(CLOSE_FOV, FAR_FOV, k)
	var p := deg_to_rad(lerpf(CLOSE_PITCH, pitch_deg, k))
	var fwd := Vector2.UP.rotated(-yaw)
	var target := Vector3(focus.x, target_height(), focus.y)
	var offset := Vector3(-fwd.x * cos(p), sin(p), -fwd.y * cos(p)) * distance
	camera.transform = Transform3D(Basis.looking_at(-offset, Vector3.UP), target + offset)


## Height of the point the camera looks at.
func target_height() -> float:
	return float(height_at.call(focus)) if height_at.is_valid() else 0.0


func pan(dir: Vector2, dt: float) -> void:
	focus += dir.rotated(-yaw) * PAN_SPEED * distance * dt


func rotate_by(amount: float) -> void:
	yaw += amount * ROTATE_SPEED


func zoom_by(amount: float) -> void:
	distance += amount * ZOOM_SPEED


func follow(point: Vector2, dt: float) -> void:
	focus = focus.lerp(point, 1.0 - exp(-FOLLOW_RATE * dt))


## Where the ray through `screen_pos` meets the level plane `height` metres up (the ground by default), as a sim point.
func ground_point(screen_pos: Vector2, height := 0.0) -> Vector2:
	var o := camera.project_ray_origin(screen_pos)
	var n := camera.project_ray_normal(screen_pos)
	if n.y > -0.0001:
		return focus # parallel or upward: cannot happen at pitch 55
	var hit := o + n * ((height - o.y) / n.y)
	return Vector2(hit.x, hit.z)


## The four corners of the viewport on the ground (top-left, top-right, bottom-right, bottom-left, sim points): the
## camera's view box for the minimap.
func view_corners() -> PackedVector2Array:
	var s := camera.get_viewport().get_visible_rect().size
	var corners := PackedVector2Array()
	corners.append(ground_point(Vector2.ZERO))
	corners.append(ground_point(Vector2(s.x, 0.0)))
	corners.append(ground_point(s))
	corners.append(ground_point(Vector2(0.0, s.y)))
	return corners


func centre_point() -> Vector2:
	return ground_point(camera.get_viewport().get_visible_rect().size / 2.0)
