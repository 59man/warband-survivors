class_name TownPicture
extends Control
## The painted town over the whole town screen (owner note 12). tools/blender/town.py draws each faction's town once and
## cuts it into layers: the land, the houses of a town and a city, every building at every level, its plot and its
## scaffold, each by daylight and by the light of its own fires. This control lays them over one another, back to front,
## and moves what moves: the hour (day and night go by while one looks), the weather, flames, smoke, flags, people and
## animals, and a new building that rises behind its scaffold. Each building is a Button with the outline of its picture
## (`spots`); CityScreen decides what a click does. Places are in pixels of the 2560 x 1440 picture (places.json).

signal hovered(key: String) # "" when the mouse leaves

const ART := "res://assets/ui/town/%s/"
const FOLK := "res://assets/ui/town/folk/%s.webp"
const SAFE := 0.94 # the middle part of the picture's width that always shows
const DAY_SECONDS := 300.0 # a day and a night, while one looks
const START_HOURS: Array[float] = [8.0, 12.5, 17.8, 21.5] # by the turn
## Hour, the light's colour, how strong the lamps are.
const LIGHT := [
	[0.0, Color(0.13, 0.17, 0.30), 1.0],
	[4.5, Color(0.15, 0.19, 0.33), 1.0],
	[6.3, Color(0.72, 0.55, 0.52), 0.7],
	[8.0, Color(1.0, 0.94, 0.86), 0.12],
	[12.0, Color(1.06, 1.05, 1.0), 0.0],
	[16.5, Color(1.05, 0.96, 0.82), 0.05],
	[18.6, Color(0.95, 0.62, 0.42), 0.55],
	[20.0, Color(0.42, 0.34, 0.45), 0.95],
	[21.5, Color(0.16, 0.20, 0.35), 1.0],
	[24.0, Color(0.13, 0.17, 0.30), 1.0],
]
const WEATHER := { # how the weather dims the day, how thick the clouds are, what falls
	clear = { dim = Color(1, 1, 1), cloud = 0.35, fall = 0, mist = 0.0 },
	rain = { dim = Color(0.62, 0.68, 0.74), cloud = 0.95, fall = 700, mist = 0.12 },
	storm = { dim = Color(0.46, 0.52, 0.60), cloud = 1.0, fall = 1300, mist = 0.2 },
	fog = { dim = Color(0.74, 0.77, 0.78), cloud = 0.9, fall = 0, mist = 0.55 },
}
const BEHIND := ["wall", "towers"]
const COLD := Color(0.28, 1.5, 2.6) # the Dead's corpse-light: what turns a flame green
const CELL := 128.0 # one drawing of a walker's sheet, 2.4 m high and wide
const STEPS := 8

## A building's or a plot's place: a Button that is as large as its picture and takes the mouse only on its outline.
class Spot:
	extends Button
	var key := ""
	var outline := PackedVector2Array()


	func _init(k: String) -> void:
		key = k
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())


	func _has_point(p: Vector2) -> bool:
		return Geometry2D.is_point_in_polygon(p, outline)


var spots := { } # building key to its Spot
var hour := 12.0
var weather := "clear"
var snow := false
var colour := Color.WHITE
var _kind := ""
var _places := { }
var _view: Control # everything placed in pixels of the picture
var _sky: ShaderMaterial
var _days: Array[CanvasItem] = [] # lit by the hour
var _lamps: Array[CanvasItem] = [] # shine by the hour
var _lit := { } # building key to its layer, to brighten under the mouse
var _walkers: Array[Dictionary] = []
var _fall: CPUParticles2D
var _mist: ColorRect
var _hot := ""
var _noise: NoiseTexture2D
var _rng := RandomNumberGenerator.new()


## The folder of a faction's town ("" and a kind without pictures of its own: the Lantern Holds').
static func art_of(kind: String) -> String:
	return ART % (kind if ResourceLoader.exists(ART % kind + "places.json") else "humans")


static func places_of(kind: String) -> Dictionary:
	return (load(art_of(kind) + "places.json") as JSON).data


## A building's painted picture at a level, for lists and panels.
static func picture(kind: String, key: String, level: int) -> Texture2D:
	var path := art_of(kind) + "%s_%d.webp" % [key, level]
	return load(path) if ResourceLoader.exists(path) else null


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Lays the town out. `size_class`: village, town or city (more houses); `buildings`: key to level; `work`: {key, turns_left}
## of the building going up ({} for none); `open_plots`: whether what is not built shows its plot.
func lay_out(kind: String, size_class: String, buildings: Dictionary, work: Dictionary, turns: int, open_plots: bool) -> void:
	_kind = kind
	_places = places_of(kind)
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()
	for list: Array in [_days, _lamps, _walkers]:
		list.clear()
	spots.clear()
	_lit.clear()
	_rng.seed = hash(kind + size_class)
	_noise = NoiseTexture2D.new()
	_noise.seamless = true
	_noise.noise = FastNoiseLite.new()
	_noise.noise.frequency = 0.012
	_view = Control.new()
	_view.size = Vector2(_places.size[0], _places.size[1])
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_view)
	var sky := ColorRect.new()
	sky.size = Vector2(_view.size.x, _view.size.y * 0.55)
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sky = ShaderMaterial.new()
	_sky.shader = load("res://assets/ui/town/sky.gdshader")
	_sky.set_shader_parameter(&"noise", _noise)
	sky.material = _sky
	_view.add_child(sky)
	_layer("base")
	var housed := false
	for key: String in _places.order:
		if not housed and not BEHIND.has(key): # the houses stand before the wall and behind everything else
			housed = true
			for n in { "village": 0, "town": 1, "city": 2 }[size_class]:
				if _places.layers.has("houses_%d" % (n + 1)):
					_layer("houses_%d" % (n + 1))
		var level: int = buildings.get(key, 0)
		var name := "%s_%d" % [key, level]
		var rising: bool = work.get("key", "") == key
		if _places.layers.has(name) and (level > 0 or rising or open_plots):
			_lit[key] = _layer(name)
			_spot(key, name)
		if rising:
			_rise(key, level + 1, 1.0 - float(work.get("turns_left", 1)) / float(maxi(turns, 1) + 1))
		for w: Dictionary in _places.walks:
			if w.after == key:
				_folk(w.at)
	_weather_nodes()
	_fit()
	_light()


func _ready() -> void:
	resized.connect(_fit)


func _fit() -> void:
	if _view == null:
		return
	var k := minf(maxf(size.x / _view.size.x, size.y / _view.size.y), size.x / (_view.size.x * SAFE))
	_view.scale = Vector2(k, k)
	_view.position = (size - _view.size * k) * 0.5


static func _rect(a: Array) -> Rect2:
	return Rect2(a[0], a[1], a[2], a[3])


func _image(tex: Texture2D, at: Rect2, parent: Control) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.position = at.position
	t.size = at.size
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)
	return t


## One layer by day with its lamplight over it, and what moves on it.
func _layer(name: String, parent: Control = null, off := Vector2.ZERO) -> TextureRect:
	var on := _view if parent == null else parent
	var info: Dictionary = _places.layers[name]
	var at := _rect(info.rect)
	at.position -= off
	var art := art_of(_kind) + name
	var day := _image(load(art + ".webp"), at, on)
	day.material = _material("day")
	_days.append(day)
	var lamp := _image(load(art + "_lamp.webp"), at, on)
	lamp.material = _material("lamp")
	_lamps.append(lamp)
	for p: Array in info.get("smoke", []):
		_smoke(Vector2(p[0], p[1]) - off, p[2], on)
	for p: Array in info.get("flag", []):
		_flag(Vector2(p[0], p[1]) - off, p[2], on)
	for p: Array in info.get("fire", []):
		_fire(Vector2(p[0], p[1]) - off, p[2], on)
	for p: Array in info.get("torch", []): # lit at dusk, out by day
		_lamps.append(_fire(Vector2(p[0], p[1]) - off, p[2], on))
	return day


static var _materials := { }


static func _material(name: String) -> ShaderMaterial:
	if not _materials.has(name):
		_materials[name] = ShaderMaterial.new()
		_materials[name].shader = load("res://assets/ui/town/%s.gdshader" % name)
	return _materials[name]


## The next level rises out of the ground behind its scaffold: `done` (0 to 1) of its height shows.
func _rise(key: String, level: int, done: float) -> void:
	var name := "%s_%d" % [key, level]
	if not _places.layers.has(name):
		return
	var full := _rect(_places.layers[name].rect)
	var cut := full.size.y * (1.0 - clampf(done, 0.12, 0.9))
	var window := Control.new()
	window.clip_contents = true
	window.mouse_filter = Control.MOUSE_FILTER_IGNORE
	window.position = full.position + Vector2(0, cut)
	window.size = full.size - Vector2(0, cut)
	_view.add_child(window)
	var t := _image(load(art_of(_kind) + name + ".webp"), Rect2(Vector2(0, -cut), full.size), window)
	t.material = _material("day")
	_days.append(t)
	if _places.layers.has(key + "_work"):
		_layer(key + "_work")
	if not spots.has(key):
		_spot(key, name)


func _spot(key: String, name: String) -> void:
	var s := Spot.new(key)
	var pts := PackedVector2Array()
	for p: Array in _places.hit[name]:
		pts.append(Vector2(p[0], p[1]))
	var box := Rect2(pts[0], Vector2.ZERO)
	for p in pts:
		box = box.expand(p)
	for i in pts.size():
		pts[i] -= box.position
	s.outline = pts
	s.position = box.position
	s.size = box.size
	s.mouse_entered.connect(_point_at.bind(key))
	s.mouse_exited.connect(_point_at.bind(""))
	_view.add_child(s)
	spots[key] = s


func _point_at(key: String) -> void:
	_hot = key
	hovered.emit(key)


## The place of a building in the coordinates of this control ("" size when it has none).
func rect_of(key: String) -> Rect2:
	if not spots.has(key):
		return Rect2()
	var s: Spot = spots[key]
	return Rect2(_view.position + s.position * _view.scale, s.size * _view.scale)


# ---- what moves ----

func _fire(foot: Vector2, w: float, on: Control) -> CanvasItem:
	var flame := ColorRect.new()
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/ui/menu/flame.gdshader")
	m.set_shader_parameter(&"noise", _noise)
	m.set_shader_parameter(&"seed", _rng.randf())
	flame.material = m
	flame.size = Vector2(w * 2.0, w * 2.6)
	flame.position = foot - Vector2(flame.size.x * 0.5, flame.size.y * 0.92)
	flame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flame.modulate = COLD if _kind == "dead" else Color.WHITE
	on.add_child(flame)
	var glow := Sprite2D.new()
	glow.texture = MainMenu._round(64, [Color(1.0, 0.5, 0.18), Color(0.3, 0.1, 0.02), Color.BLACK], [0.0, 0.4, 1.0])
	glow.position = foot - Vector2(0, w * 0.6)
	glow.scale = Vector2.ONE * w * 7.0 / 64.0
	glow.material = CanvasItemMaterial.new()
	glow.material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow.modulate = COLD if _kind == "dead" else Color.WHITE
	on.add_child(glow)
	_lamps.append(glow)
	var tw := glow.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	for f in [0.8, 1.05, 0.7, 1.0, 0.86]: # it flickers by its size, its strength belongs to the hour
		tw.tween_property(glow, "scale", Vector2.ONE * w * 7.0 / 64.0 * f, _rng.randf_range(0.09, 0.2))
	return flame


func _smoke(from: Vector2, metre: float, on: Control) -> void:
	var p := puffs(from, metre)
	on.add_child(p)
	_days.append(p)


## Smoke that rises from `from` (the main menu's chimneys and fires too); `metre`: the pixels of a metre there.
static func puffs(from: Vector2, metre: float) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.amount = 16
	p.lifetime = 7.0
	p.preprocess = 7.0
	p.position = from
	p.direction = Vector2(0.45, -1)
	p.spread = 9.0
	p.gravity = Vector2(1.5, -1.5)
	p.initial_velocity_min = metre * 0.55
	p.initial_velocity_max = metre * 0.9
	p.texture = MainMenu._round(32, [Color(1, 1, 1, 0.75), Color(1, 1, 1, 0.3), Color(1, 1, 1, 0)], [0.0, 0.5, 1.0])
	p.scale_amount_min = metre / 32.0 * 0.9
	p.scale_amount_max = metre / 32.0 * 1.5
	p.scale_amount_curve = Curve.new()
	p.scale_amount_curve.max_value = 3.0
	p.scale_amount_curve.add_point(Vector2(0, 0.5))
	p.scale_amount_curve.add_point(Vector2(1, 2.8))
	p.color = Color(0.62, 0.61, 0.6, 0.5)
	p.color_ramp = Gradient.new()
	p.color_ramp.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color(1, 1, 1, 0)])
	p.color_ramp.offsets = PackedFloat32Array([0.0, 0.18, 1.0])
	return p


func _flag(top: Vector2, w: float, on: Control) -> void:
	var f := ColorRect.new()
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/ui/town/flag.gdshader")
	m.set_shader_parameter(&"seed", _rng.randf() * 9.0)
	f.material = m
	f.color = colour
	f.size = Vector2(w, w * 0.75)
	f.position = top - Vector2(0, w * 0.05)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	on.add_child(f)
	_days.append(f)


## People and animals along a road: [x, y, pixels in a metre] for each point.
func _folk(road: Array) -> void:
	var sorts: Array = _places.get("folk", [])
	if sorts.is_empty():
		return
	var line := Curve2D.new()
	for p: Array in road:
		line.add_point(Vector2(p[0], p[1]))
	var layer := Control.new()
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.add_child(layer)
	for i in 4:
		var sort: Dictionary = sorts[_rng.randi() % sorts.size()]
		var s := Sprite2D.new()
		s.texture = load(FOLK % sort.pic)
		s.hframes = STEPS
		s.centered = false
		s.offset = Vector2(-CELL * 0.5, -CELL * 0.94)
		layer.add_child(s)
		_days.append(s)
		_walkers.append({
			node = s, line = line, road = road, far = line.get_baked_length(), at = _rng.randf() * line.get_baked_length(),
			pace = float(sort.pace) * _rng.randf_range(0.85, 1.15), way = 1.0 if _rng.randf() < 0.5 else -1.0, side = _rng.randf_range(-0.9, 0.9), step = _rng.randf(),
			night = sort.get("night", true),
		})


func _walk(w: Dictionary, dt: float) -> void:
	var i: float = clampf(w.at / maxf(w.far, 1.0), 0.0, 1.0) * (w.road.size() - 1)
	var metre: float = lerpf(w.road[int(i)][2], w.road[mini(int(i) + 1, w.road.size() - 1)][2], i - int(i))
	w.at += w.pace * w.way * metre * dt
	if w.at < 0.0 or w.at > w.far:
		w.way = -w.way
		w.at = clampf(w.at, 0.0, w.far)
	var p: Vector2 = w.line.sample_baked(w.at)
	var ahead: Vector2 = w.line.sample_baked(clampf(w.at + w.way * 6.0, 0.0, w.far))
	var s: Sprite2D = w.node
	s.position = p + Vector2(0, w.side * metre)
	if absf(ahead.x - p.x) > 0.6:
		s.flip_h = ahead.x < p.x
	s.scale = Vector2.ONE * metre * 2.4 / CELL
	w.step = fposmod(w.step + dt * w.pace * 1.5, 1.0)
	s.frame = int(w.step * STEPS)


func _weather_nodes() -> void:
	_mist = ColorRect.new()
	_mist.size = _view.size
	_mist.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/ui/town/mist.gdshader")
	m.set_shader_parameter(&"noise", _noise)
	_mist.material = m
	_view.add_child(_mist)
	_fall = CPUParticles2D.new()
	_fall.emitting = false
	_fall.position = Vector2(_view.size.x * 0.5, -40)
	_fall.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_fall.emission_rect_extents = Vector2(_view.size.x * 0.62, 30)
	_fall.gravity = Vector2.ZERO
	_view.add_child(_fall)


## The weather over the town, `is_snow` for a winter's.
func set_weather(kind: String, is_snow: bool) -> void:
	weather = kind if WEATHER.has(kind) else "clear"
	snow = is_snow
	var n: int = WEATHER[weather].fall
	_fall.emitting = n > 0
	if n > 0:
		var speed := 190.0 if snow else 1500.0
		_fall.amount = n
		_fall.lifetime = _view.size.y / speed * 1.15
		_fall.preprocess = _fall.lifetime
		_fall.direction = Vector2(0.25 if weather == "rain" else 0.6, 1.0).normalized()
		_fall.spread = 14.0 if snow else 2.0
		_fall.initial_velocity_min = speed * 0.85
		_fall.initial_velocity_max = speed * 1.2
		_fall.scale_amount_min = 0.5
		_fall.scale_amount_max = 1.2
		_fall.particle_flag_align_y = not snow
		_fall.texture = MainMenu._round(10, [Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)], [0.0, 0.4, 1.0]) if snow else _streak()
		_fall.color = Color(0.95, 0.96, 1.0, 0.85) if snow else Color(0.75, 0.82, 0.92, 0.32)
		_fall.restart() # so that the air is full of it at once, not only from the top down
	_light()


static func _streak() -> GradientTexture2D:
	var g := GradientTexture2D.new()
	g.width = 3
	g.height = 44
	g.fill_to = Vector2(0, 1)
	g.gradient = Gradient.new()
	g.gradient.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE])
	return g


## The light of an hour: [colour, how strong the lamps are].
static func light_at(h: float) -> Array:
	for i in range(1, LIGHT.size()):
		if h <= LIGHT[i][0]:
			var t: float = inverse_lerp(LIGHT[i - 1][0], LIGHT[i][0], h)
			return [LIGHT[i - 1][1].lerp(LIGHT[i][1], t), lerpf(LIGHT[i - 1][2], LIGHT[i][2], t)]
	return [LIGHT[0][1], LIGHT[0][2]]


func _light() -> void:
	if _view == null:
		return
	var now := light_at(hour)
	var w: Dictionary = WEATHER[weather]
	var day: Color = now[0] * w.dim
	day.a = 1.0
	var lamps: float = maxf(now[1], (1.0 - w.dim.g) * 0.8)
	for n in _days:
		n.self_modulate = day
	for n in _lamps:
		n.self_modulate = Color(lamps, lamps, lamps)
	if _lit.has(_hot):
		(_lit[_hot] as CanvasItem).self_modulate = Color(day.r * 1.3 + 0.08, day.g * 1.26 + 0.07, day.b * 1.15 + 0.04)
	_sky.set_shader_parameter(&"light", day)
	_sky.set_shader_parameter(&"cloud", w.cloud)
	_sky.set_shader_parameter(&"night", smoothstep(0.6, 1.0, now[1]) * (1.0 - w.cloud * 0.8))
	(_mist.material as ShaderMaterial).set_shader_parameter(&"amount", w.mist)
	_mist.color = Color(day.r * 0.8, day.g * 0.84, day.b * 0.86)
	for walker in _walkers: # few are out at night
		walker.node.visible = walker.night or now[1] < 0.8


func _process(dt: float) -> void:
	if _view == null or not is_visible_in_tree():
		return
	hour = fposmod(hour + dt * 24.0 / DAY_SECONDS, 24.0)
	_light()
	for w in _walkers:
		_walk(w, dt)
