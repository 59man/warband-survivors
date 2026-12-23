class_name WeatherFx
extends Node3D
## The look of a battle's weather (phase 10 Part 3), read from GameData.WEATHER[kind].look: depth fog, a darker or paler sky and
## light, rain streaks in a box that follows the camera and, in a storm, a lightning flash every FLASH_MIN to FLASH_MAX seconds with
## thunder (the `thunder` signal, BattleAudio plays it) THUNDER_MIN to THUNDER_MAX seconds later. View only: its own random numbers,
## nothing here reaches the sim. Clear weather changes nothing and adds no node.

signal thunder

const FOG_NEAR := 0.8 # the share of the way to the ground in the middle of the picture where a fog with a span begins
const FLASH_MIN := 8.0
const FLASH_MAX := 20.0
const FLASH_TIME := 0.15 # seconds a flash lasts
const FLASH_LIGHT := 4.0 # sun energy added by a flash
const FLASH_SKY := 3.0 # the sky's brightness is multiplied by this in a flash
const THUNDER_MIN := 0.5
const THUNDER_MAX := 2.0
const RAIN_LIFE := 0.5 # seconds a drop falls
const RAIN_SPEED := 30.0 # metres per second
const RAIN_TOP := 15.0 # metres above the ground the drops start (RAIN_SPEED x RAIN_LIFE)
const RAIN_BOX_MIN := 30.0 # half width of the rain box at the nearest zoom, metres
const RAIN_BOX_SCALE := 0.9 # x the camera's height: the box grows as the camera climbs

var kind := "clear"
var rain: CPUParticles3D ## the rain, null when this weather has none
var flashes := 0 ## lightning flashes so far
var until_flash := -1.0 ## seconds to the next flash, -1 without lightning
var _look := { }
var _env: Environment
var _sun: DirectionalLight3D
var _camera: Camera3D
var _sun_energy := 0.0 # the sun's energy with the weather's light, a flash adds to it
var _sky_energy := 1.0
var _flash_left := 0.0
var _thunder_in := -1.0
var _rng := RandomNumberGenerator.new()


func setup(weather_kind: String, env: Environment, sun: DirectionalLight3D, camera: Camera3D) -> void:
	kind = weather_kind
	_look = GameData.weather(kind).get("look", { })
	_env = env
	_sun = sun
	_camera = camera
	set_process(false)
	if _look.is_empty():
		return
	_rng.randomize()
	var light: float = _look.get("light_mult", 1.0)
	if _look.get("fog_density", 0.0) > 0.0: # depth fog (the Compatibility renderer has no volumetric fog)
		env.fog_enabled = true
		# `fog_span`: a fog that begins at the ground the camera looks at and is full (fog_density) that many metres behind it
		env.fog_mode = Environment.FOG_MODE_DEPTH if _look.has("fog_span") else Environment.FOG_MODE_EXPONENTIAL
		env.fog_sky_affect = 0.0 # the sky has its own tint
	env.fog_density = _look.get("fog_density", env.fog_density)
	env.fog_light_color = _look.get("fog_colour", env.fog_light_color)
	env.ambient_light_energy *= light
	sun.light_energy *= light
	_sun_energy = sun.light_energy
	_sky_energy = env.background_energy_multiplier
	var sky_mat := env.sky.sky_material if env.sky != null else null
	if _look.has("sky_tint") and sky_mat is ProceduralSkyMaterial:
		var tint: Color = _look.sky_tint
		sky_mat.sky_top_color = tint.darkened(0.15)
		sky_mat.sky_horizon_color = tint
		sky_mat.ground_horizon_color = tint
		sky_mat.ground_bottom_color = tint.darkened(0.3)
	if _look.get("rain", 0) > 0:
		rain = _make_rain(float(_look.rain))
		add_child(rain)
	if _look.get("lightning", false):
		until_flash = _rng.randf_range(FLASH_MIN, FLASH_MAX)
	set_process(true)


func _process(dt: float) -> void:
	tick(dt)


## One frame: the rain box follows the camera, the lightning timers run.
func tick(dt: float) -> void:
	if rain != null and _camera != null:
		_follow()
	if _look.has("fog_span") and _camera != null and _camera.is_inside_tree():
		_env.fog_depth_begin = _to_ground() * FOG_NEAR
		_env.fog_depth_end = _env.fog_depth_begin + float(_look.fog_span)
	if _sun == null:
		return
	if _flash_left > 0.0:
		_flash_left -= dt
		if _flash_left <= 0.0:
			_sun.light_energy = _sun_energy
			_env.background_energy_multiplier = _sky_energy
	if _thunder_in >= 0.0:
		_thunder_in -= dt
		if _thunder_in < 0.0:
			thunder.emit()
	if until_flash >= 0.0:
		until_flash -= dt
		if until_flash < 0.0:
			flash()
			until_flash = _rng.randf_range(FLASH_MIN, FLASH_MAX)


## Metres from the camera to the ground in the middle of its picture, so the men it watches stand clear at any zoom.
func _to_ground() -> float:
	var t := _camera.global_transform
	return t.origin.y / maxf(t.basis.z.y, 0.1)


## A lightning flash now: the sun and the sky blaze for FLASH_TIME, the thunder follows.
func flash() -> void:
	flashes += 1
	_flash_left = FLASH_TIME
	_sun.light_energy = _sun_energy + FLASH_LIGHT
	_env.background_energy_multiplier = _sky_energy * FLASH_SKY
	_thunder_in = _rng.randf_range(THUNDER_MIN, THUNDER_MAX)


## True while a flash is lit.
func flashing() -> bool:
	return _flash_left > 0.0


func _make_rain(drops_per_second: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Rain"
	p.local_coords = false
	p.lifetime = RAIN_LIFE
	p.preprocess = RAIN_LIFE # full from the first frame
	p.amount = int(drops_per_second * RAIN_LIFE)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(RAIN_BOX_MIN, 0.5, RAIN_BOX_MIN)
	p.direction = Vector3(0.15, -1.0, 0.05).normalized()
	p.spread = 0.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = RAIN_SPEED
	p.initial_velocity_max = RAIN_SPEED * 1.2
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-200, -40, -200), Vector3(400, 80, 400)) # CPUParticles3D culls by this box; the drops are always near the camera
	var streak := QuadMesh.new()
	streak.size = Vector2(0.05, 1.4)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	m.albedo_color = Color(0.78, 0.84, 0.92, 0.4)
	m.disable_fog = true
	streak.material = m
	p.mesh = streak
	return p


## Puts the rain box over the ground the camera looks at, and thickens the streaks as it climbs.
func _follow() -> void:
	var t := _camera.global_transform
	var fwd := -t.basis.z
	var at := t.origin
	if fwd.y < -0.05:
		at = t.origin + fwd * (t.origin.y / -fwd.y)
	var half := maxf(RAIN_BOX_MIN, t.origin.y * RAIN_BOX_SCALE)
	rain.global_position = Vector3(at.x, RAIN_TOP, at.z)
	rain.emission_box_extents = Vector3(half, 0.5, half)
	rain.scale_amount_min = half / RAIN_BOX_MIN
	rain.scale_amount_max = half / RAIN_BOX_MIN

