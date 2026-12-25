class_name EndingScreen
extends Control
## The end of a campaign over the whole window (owner note 31): the faction's own place, moving, then the sentence, what
## was reached and the button. Victory: the standard is raised, the faction's soldiers cheer (their own models, in a 3D
## layer drawn by the camera of the picture), fires and sparks. Defeat: the place burns broken, the standard falls, ash and
## crows. A click or a key skips the movement. Pictures and places: tools/blender/endings.py, so a new faction is a picture
## folder and its GameData.FACTIONS block.

signal closed # the button

const SKIP_KEYS: Array[StringName] = [&"ui_accept", &"ui_cancel"]
const RAISE_S := 2.6
const FALL_S := 1.7
const GIANT_X := 2.8 # metres left or right of the standard

var info := { } # describe()
var button: Button
var banner: WarBanner
var soldiers: Array[SimUnit] = []
var _stage: Control # everything placed in pixels of the picture
var _pole: Control # turns about the standard's foot
var _words: Array[Control] = [] # fade in after the movement
var _renderer: UnitRenderer
var _move: Tween
var _catcher: Control # takes the click that skips, so it does not press the button under it
var _text: Label
var _title: Label


## What the end of `c` with `winner` (a faction index, -1 nobody) shows: { won, faction (whose place and standard),
## title, text, stats }. A person who is out has lost; a person who is named has won; with no person playing, the winner
## has won its own war.
static func describe(c: Campaign, winner: int) -> Dictionary:
	var f: Array[Dictionary] = c.state.factions
	var fallen := -1
	var others := 0
	for i in f.size():
		if f[i].controller == "human" and not f[i].alive and fallen < 0:
			fallen = i
		if f[i].alive and i != winner:
			others += 1
	var won: bool = winner >= 0 and (f[winner].controller == "human" or fallen < 0)
	var who: int = winner if won else maxi(fallen, 0)
	var text := "Nobody is left standing."
	if won:
		text = "%s has beaten every other faction." % c.faction_name(winner)
		if others > 0: # another person fell and the rest still stands
			text = "%s has fallen. %s holds the most towns." % [c.faction_name(fallen), c.faction_name(winner)]
	elif fallen >= 0:
		text = ("The last army of %s is gone." if c.is_horde(fallen) else "%s has lost its last town.") % c.faction_name(fallen)
		if winner >= 0:
			text += " %s holds the most towns." % c.faction_name(winner)
	var towns := c.state.cities.filter(func(t: Dictionary) -> bool: return t.owner == who).size()
	var reached := "Towns burnt: %d" % int(f[who].get("burnt", 0)) if c.is_horde(who) else (
		"Towns held: %d" % towns if won else "Most towns held: %d" % maxi(towns, int(f[who].get("peak_towns", 0)))
	)
	return {
		won = won,
		faction = who,
		kind = c.faction_kind(who),
		colour = c.faction_colour(who),
		title = "VICTORY" if won else "DEFEAT",
		text = text,
		stats = "Turns: %d      %s      Battles won: %d" % [c.state.turn, reached, int(f[who].get("won", 0))],
	}


func _init(what: Dictionary) -> void:
	info = what
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	clip_contents = true
	theme = UiTheme.make()


func _ready() -> void:
	Controls.ensure()
	var look := "victory" if info.won else "defeat"
	var places := WarBanner.places(info.kind, look)
	var back := ColorRect.new()
	back.color = Color.BLACK
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	_stage = Control.new()
	_stage.size = MainMenu._vec(places.size)
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)
	var pic := TextureRect.new()
	pic.texture = load(WarBanner.art_of(info.kind) + look + ".webp")
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.size = _stage.size
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(pic)
	MainMenu.live(_stage, places, 0.4 if info.won else 0.85)
	_raise_standard(places)
	if info.won:
		_stand_soldiers(places)
		_sparks(places)
	else:
		_crows()
	_write_words()
	resized.connect(_fit)
	_fit()
	_catcher = Control.new()
	_catcher.set_anchors_preset(Control.PRESET_FULL_RECT)
	_catcher.gui_input.connect(
		func(e: InputEvent) -> void:
			if e is InputEventMouseButton and e.pressed:
				skip(),
	)
	add_child(_catcher)
	_play(places)


func moving() -> bool:
	return _catcher.visible


## Everything at its end at once.
func skip() -> void:
	if _move != null and _move.is_valid():
		_move.custom_step(100.0)


func _unhandled_input(e: InputEvent) -> void:
	if moving() and SKIP_KEYS.any(func(a: StringName) -> bool: return e.is_action_pressed(a)):
		skip()
		get_viewport().set_input_as_handled()


func texts() -> String:
	return "\n".join([_title.text, _text.text, info.stats])


func _fit() -> void:
	var pic := _stage.size
	var k := maxf(size.x / pic.x, size.y / pic.y)
	_stage.scale = Vector2(k, k)
	_stage.position = Vector2((size.x - pic.x * k) * 0.5, size.y - pic.y * k) # the sky gives way first, never the ground


## The standard stands at its place; _play raises it out of the ground or lets it fall about its foot.
func _raise_standard(places: Dictionary) -> void:
	var foot := MainMenu._vec(places.foot)
	banner = WarBanner.new(info.kind, info.colour, not info.won)
	var ground := Control.new() # the ground line: what is below it is not yet raised; flattens what lies down
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pole = Control.new()
	_pole.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pole.add_child(banner)
	banner.position = banner.at.position - foot
	_stage.add_child(ground)
	ground.add_child(_pole)
	ground.position = Vector2(0, 0)
	ground.size = Vector2(_stage.size.x, foot.y + 6.0)
	ground.clip_contents = info.won
	_pole.position = foot


## The faction's own models where the picture has room, its hero in the middle, cheering.
func _stand_soldiers(places: Dictionary) -> void:
	var frame := SubViewportContainer.new()
	frame.stretch = true
	frame.size = _stage.size
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(frame)
	var world := SubViewport.new()
	world.own_world_3d = true
	world.transparent_bg = true
	world.msaa_3d = Viewport.MSAA_4X
	frame.add_child(world)
	var cam := Camera3D.new()
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.fov = rad_to_deg(2.0 * atan(18.0 / float(places.camera.lens)))
	cam.position = Vector3(0, places.camera.height, places.camera.back)
	world.add_child(cam)
	var light: Color = MainMenu._colour(places.light)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = light.lerp(Color(0.5, 0.55, 0.75), 0.6)
	env.ambient_light_energy = 1.3
	var sky := WorldEnvironment.new()
	sky.environment = env
	world.add_child(sky)
	for l: Array in [[Vector3(-35, -35, 0), light.lerp(Color.WHITE, 0.75), 2.0], [Vector3(-20, 140, 0), light, 1.4]]:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = l[0]
		sun.light_color = l[1]
		sun.light_energy = l[2]
		world.add_child(sun)
	_renderer = UnitRenderer.new()
	_renderer.multimesh = true
	world.add_child(_renderer)
	_renderer.setup([info.colour] as Array[Color])
	soldiers = _muster(places.soldiers)
	for u in soldiers:
		world.add_child(_shadow(Vector3(u.pos.x, 0.01, u.pos.y), u.radius))
	_renderer.cheer(0)
	_renderer.sync(soldiers, 1.0, 0.0, 0.0)


## One unit for each place: the hero on the first, riders and giants on the big ones, the others by turns. Engines stay away.
func _muster(spots: Array) -> Array[SimUnit]:
	var faction: Dictionary = GameData.FACTIONS[info.kind]
	var men: Array[String] = []
	var big: Array[String] = []
	for group: Array in faction.recruits:
		for key: String in group:
			match GameData.rig_of(key):
				"man", "beast":
					men.append(key)
				"rider", "giant":
					big.append(key)
	var out: Array[SimUnit] = []
	var m := 0
	var b := 0
	for i in spots.size():
		var u := SimUnit.new()
		u.id = i
		if i == 0:
			u.key = faction.heroes[0]
		elif spots[i][2] and not big.is_empty():
			u.key = big[b % big.size()]
			b += 1
		else:
			u.key = men[m % men.size()]
			m += 1
		var d: Dictionary = GameData.UNITS[u.key]
		u.cls = d.get("cls", "")
		u.ranged = d.get("ranged", false)
		u.speed = d.get("speed", 1.0)
		u.radius = d.get("radius", 0.5)
		u.band = -1
		u.pos = Vector2(spots[i][0], spots[i][1])
		if GameData.rig_of(u.key) == "giant": # as wide as the standard: further out, or it covers the sign
			u.pos.x = signf(u.pos.x) * GIANT_X
		u.facing = Vector2(-u.pos.x * 0.06, 1.0).normalized() # towards the one who looks, a little to the middle
		out.append(u)
	return out


static func _shadow(at: Vector3, radius: float) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2.ONE * radius * 3.2
	q.orientation = PlaneMesh.FACE_Y
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = MainMenu._round(64, [Color(0, 0, 0, 0.6), Color(0, 0, 0, 0.35), Color(0, 0, 0, 0)], [0.0, 0.5, 1.0])
	q.material = m
	var n := MeshInstance3D.new()
	n.mesh = q
	n.position = at
	return n


func _process(dt: float) -> void:
	if _renderer != null:
		_renderer.sync(soldiers, 1.0, dt, 0.0)


## Bursts of sparks that fly up over the place, in the faction's fire colour.
func _sparks(places: Dictionary) -> void:
	for i in 3:
		var p := CPUParticles2D.new()
		p.amount = 70
		p.lifetime = 2.2
		p.one_shot = false
		p.explosiveness = 0.92
		p.preprocess = i * 0.7
		p.position = _stage.size * Vector2([0.22, 0.78, 0.5][i], [0.3, 0.26, 0.14][i])
		p.direction = Vector2.UP
		p.spread = 180.0
		p.initial_velocity_min = 90.0
		p.initial_velocity_max = 330.0
		p.gravity = Vector2(0, 190)
		p.damping_min = 40.0
		p.damping_max = 90.0
		p.texture = MainMenu._round(16, [Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)], [0.0, 0.35, 1.0])
		p.scale_amount_min = 0.35
		p.scale_amount_max = 0.8
		p.color = MainMenu._colour(places.embers).lightened(0.25)
		p.color_ramp = Gradient.new()
		p.color_ramp.colors = PackedColorArray([Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
		p.color_ramp.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
		p.material = CanvasItemMaterial.new()
		p.material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_stage.add_child(p)


func _crows() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	for i in 9:
		var c := Crow.new()
		c.centre = _stage.size * Vector2(rng.randf_range(0.2, 0.8), rng.randf_range(0.12, 0.38))
		c.reach = Vector2(rng.randf_range(120, 420), rng.randf_range(30, 110))
		c.pace = rng.randf_range(0.25, 0.6) * (1.0 if rng.randf() < 0.5 else -1.0)
		c.turn = rng.randf() * TAU
		c.scale = Vector2.ONE * rng.randf_range(0.7, 1.5)
		_stage.add_child(c)


## The heading over the sky, the words and the button along the foot.
func _write_words() -> void:
	var tone := UiTheme.GOLD if info.won else Color("#e0604a")
	_title = UiTheme.label(self, info.title, 96, tone)
	_title.add_theme_font_override("font", UiTheme.font("head"))
	_title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_title.add_theme_constant_override("outline_size", 14)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_title.offset_top = 12.0
	var strip := PanelContainer.new()
	var box := UiTheme.box(Color(0.06, 0.045, 0.035, 0.86), UiTheme.GOLD.darkened(0.3), 2, false)
	box.set_content_margin_all(14)
	strip.add_theme_stylebox_override(&"panel", box)
	strip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	strip.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(strip)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 48)
	strip.add_child(row)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 4)
	row.add_child(words)
	_text = UiTheme.label(words, info.text.replace(". ", ".\n"), 26, Color("#f3e6c8")) # a sentence a line: fits 1280
	UiTheme.label(words, info.stats, 20, Color("#cbb98f"))
	button = UiTheme.button(row, "Main menu", Vector2(240, 52))
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.pressed.connect(func() -> void: closed.emit())
	_words = [_title, strip]


func _play(places: Dictionary) -> void:
	for w in _words:
		w.modulate.a = 0.0
	button.disabled = true
	modulate = Color.BLACK
	_move = create_tween()
	_move.tween_property(self, "modulate", Color.WHITE, 0.5)
	if info.won:
		var foot := MainMenu._vec(places.foot)
		_pole.position.y = foot.y + banner.size.y
		_move.tween_property(_pole, "position:y", foot.y, RAISE_S).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	else:
		_move.tween_interval(1.1)
		_move.tween_property(_pole, "rotation", deg_to_rad(-87.0), FALL_S).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		var ground := _pole.get_parent() as Control
		ground.pivot_offset = _pole.position
		_move.parallel().tween_property(ground, "scale:y", 0.5, FALL_S).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_move.parallel().tween_property(banner, "modulate", Color(0.6, 0.55, 0.52), FALL_S)
		_move.tween_property(_pole, "rotation", deg_to_rad(-83.0), 0.16)
		_move.tween_property(_pole, "rotation", deg_to_rad(-87.0), 0.16)
	_move.tween_property(_words[0], "modulate:a", 1.0, 0.6)
	_move.tween_property(_words[1], "modulate:a", 1.0, 0.6)
	_move.tween_callback(
		func() -> void:
			_catcher.visible = false
			button.disabled = false
			button.grab_focus(),
	)


## A crow that circles and beats its wings: a small black shape, drawn here.
class Crow:
	extends Node2D
	var centre := Vector2.ZERO
	var reach := Vector2.ONE
	var pace := 0.4
	var turn := 0.0
	var _t := 0.0


	func _process(dt: float) -> void:
		_t += dt
		turn += pace * dt
		position = centre + Vector2(cos(turn), sin(turn * 2.0) * 0.5) * reach
		queue_redraw()


	func _draw() -> void:
		var way := -signf(sin(turn) * pace) # it looks where it flies
		var beat := sin(_t * 9.0 + centre.x)
		var ink := Color(0.015, 0.012, 0.014)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(way if way != 0.0 else 1.0, 1.0))
		var body := PackedVector2Array([Vector2(-22, 2), Vector2(-9, -5), Vector2(6, -6), Vector2(13, -9), Vector2(21, -6), Vector2(14, -3), Vector2(8, 4), Vector2(-7, 5), Vector2(-20, 8)])
		draw_colored_polygon(body, ink)
		for side: float in [0.75, 1.0]: # the far wing, then the near one
			var tip := Vector2(-8.0 * side, -34.0 * beat * side)
			draw_colored_polygon(PackedVector2Array([Vector2(7, -3), Vector2(2, -4 - 15 * beat), tip, tip + Vector2(-7, 4), Vector2(-9, 1 - 5 * beat), Vector2(-8, 2)]), ink)
