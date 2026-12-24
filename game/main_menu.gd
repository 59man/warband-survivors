class_name MainMenu
extends Control
## Main scene: a place of one faction at night in which every choice is a thing on a sign (owner note 13, after Age of
## Empires II's menu). The sign pointed at is lit and swings. There is a picture for each faction, drawn by lot once a run
## (UiTheme.menu_folder, owner note 32); the signs hang at about the same places in all. Pictures, places and the colours of
## what moves: tools/blender/menu.py. New campaign (opens NewCampaign), Continue (newest loadable save, hidden without one), Load (the saves; one that cannot be
## loaded shows why and the menu stays; on parchment over the darkened street), Quick battle, Options (OptionsScreen: display, tips and the battle size, kept in
## Settings), Quit. Focus with the D-pad and A, arrows and Enter, or the mouse. The first start applies the saved display
## settings to the window (not on a dev run with `--` arguments).
## Dev aid: `-- --campaign-shot=<prefix>` starts a new campaign at once (see CampaignScene); `-- --preset=...` and
## `-- --shot=...` go straight to the quick battle, which starts it (not together with `--campaign-shot`, which then
## fights its own siege).

const CAMPAIGN_SCENE := "res://game/campaign_scene.tscn"
const QUICK_SCENE := "res://game/army_builder.tscn" # quick battle = the army builder (owner 2026-12-21)
const PRESET_SCENE := "res://game/quick_battle.tscn" # the ready battles, dev arguments only
const NEW_SCENE := "res://game/new_campaign.tscn"
const BUTTON := Vector2(460, 52)
const SAFE := 0.9 # the middle part of the street's width that always shows; no sign hangs outside it
const LIT := Color(1.45, 1.32, 1.15)
const SWING := [0.035, -0.025, 0.015, -0.007, 0.0] # radians, one after the other

var save_dir := SaveGame.DIR
var settings_path := "" # "" = Settings.file (user://settings.cfg; the test runner points it elsewhere)
var _street: Control # everything placed in pixels of the picture
var _panel: PanelContainer # the load list and the messages
var _options: OptionsScreen
var _main: Control # the signs
var _slots: VBoxContainer
var _title: Label
var _msg: Label
var _buttons := { }
var _slot_buttons := { }
var _swings := { }


func _ready() -> void:
	Cursors.use("point")
	Controls.ensure()
	Settings.load_settings(settings_path)
	UiSound.ensure(self, "menu_music")
	if OS.get_cmdline_user_args().is_empty():
		Settings.apply(get_window())
	theme = UiTheme.make()
	var night := ColorRect.new()
	night.color = Color.BLACK
	night.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(night)
	var places: Dictionary = (load(UiTheme.menu_folder() + "places.json") as JSON).data
	_street = Control.new()
	_street.size = _vec(places.size)
	_street.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_street)
	_picture("street", Rect2(Vector2.ZERO, _street.size))
	live(_street, places)
	_write_title(_rect(places.title))
	_main = Control.new()
	_main.size = _street.size
	_main.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_street.add_child(_main)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(centre)
	_panel = PanelContainer.new()
	centre.add_child(_panel)
	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 10)
	_panel.add_child(inner)
	_slots = VBoxContainer.new()
	_slots.add_theme_constant_override("separation", 10)
	_slots.visible = false
	inner.add_child(_slots)
	_msg = UiTheme.label(inner, "", UiTheme.FONT, UiTheme.WARN)
	_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_msg.custom_minimum_size = Vector2(BUTTON.x, 0)
	_add(places.signs.new, "new", "New campaign", _new_campaign)
	_add(places.signs.continue, "continue", "Continue", _continue)
	_add(places.signs.load, "load", "Load", _open_load)
	_add(places.signs.quick, "quick", "Quick battle", change_scene.bind(QUICK_SCENE))
	_add(places.signs.options, "options", "Options", _open_options)
	_add(places.signs.quit, "quit", "Quit", get_tree().quit)
	_buttons.continue.visible = _newest_slot() != ""
	_buttons.new.grab_focus()
	for key in _buttons:
		if key != "quit": # it stands on a post
			_buttons[key].focus_entered.connect(_swing.bind(_buttons[key]))
	_add_lessons_button() # after the loop: it is no sign and does not swing
	_show_panel()
	resized.connect(_fit)
	_fit()
	_first_start.call_deferred() # deferred: only then is this the current scene
	var args := OS.get_cmdline_user_args()
	var dev_campaign := Array(args).any(
		func(a: String) -> bool:
			return a.begins_with("--campaign-shot=") or a.begins_with("--map-perf="),
	)
	for a in args:
		if a.begins_with("--campaign-shot=") or a.begins_with("--map-perf="):
			_dev_campaign.call_deferred()
		elif (a.begins_with("--preset=") or a.begins_with("--shot=")) and not dev_campaign:
			change_scene.call_deferred(PRESET_SCENE) # the preset screen reads the dev arguments itself
			break # once: a second deferred change finds this menu already out of the tree


func button(key: String) -> Button:
	return _buttons.get(key)


func slot_button(slot: String) -> Button:
	return _slot_buttons.get(slot)


func title_text() -> String:
	return _title.text


func message_text() -> String:
	return _msg.text


func _unhandled_input(e: InputEvent) -> void:
	if _slots.visible and e.is_action_pressed(&"ui_cancel", false):
		_close_load()
		get_viewport().set_input_as_handled()


## The Lessons button stands in the top right corner of the window, over the street.
func _add_lessons_button() -> void:
	var b := UiTheme.button(
		self,
		"Lessons",
		Vector2(170, 52),
		"Learn the battle and the campaign by playing",
	)
	move_child(b, _panel.get_parent().get_index()) # under the parchment
	b.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	b.offset_left = -186.0
	b.offset_right = -16.0
	b.offset_top = 16.0
	b.offset_bottom = 68.0
	b.pressed.connect(_open_lessons)
	_buttons["lessons"] = b


## The very first start asks whether to take a lesson (not on a dev run, nor in a test's own menu).
func _first_start() -> void:
	if (
		get_tree().current_scene == self and OS.get_cmdline_user_args().is_empty()
		and not Settings.tutorial_offered
	):
		offer_lessons()


## The lessons on the parchment as a question; either answer and it is not asked again.
func offer_lessons() -> void:
	Settings.tutorial_offered = true
	Settings.save_settings(settings_path)
	_open_lessons("New here? Take a lesson", "Not now")


func _open_lessons(heading := "Lessons", back_text := "Back") -> void:
	_msg.text = ""
	_clear_slots()
	UiTheme.heading(_slots, heading).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for row: Array in [["battle", "A battle"], ["campaign", "A campaign"]]:
		var b := UiTheme.button(_slots, row[1], BUTTON)
		b.pressed.connect(
			func() -> void:
				change_scene(Tutorial.begin(row[0])),
		)
		_slot_buttons[row[0]] = b
	var back := UiTheme.button(_slots, back_text, BUTTON)
	back.pressed.connect(_close_load)
	_slot_buttons["back"] = back
	_slots.visible = true
	_show_panel()
	_slot_buttons.battle.grab_focus()


func _clear_slots() -> void:
	for ch in _slots.get_children():
		_slots.remove_child(ch)
		ch.queue_free()
	_slot_buttons.clear()


## The street covers the window; in one narrower than 16:10 it leaves bars above and below instead of cutting signs off.
func _fit() -> void:
	var pic := _street.size
	var k := minf(maxf(size.x / pic.x, size.y / pic.y), size.x / (pic.x * SAFE))
	_street.scale = Vector2(k, k)
	_street.position = (size - pic * k) * 0.5


static func _vec(a: Array) -> Vector2:
	return Vector2(a[0], a[1])


static func _rect(a: Array) -> Rect2:
	return Rect2(a[0], a[1], a[2], a[3])


static func _colour(a: Array) -> Color:
	return Color(a[0], a[1], a[2], a[3] if a.size() > 3 else 1.0)


func _picture(key: String, at: Rect2) -> void:
	var t := TextureRect.new()
	t.texture = load(UiTheme.menu_folder() + key + ".webp")
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.position = at.position
	t.size = at.size
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_street.add_child(t)


## The game's name on the red cloth.
func _write_title(at: Rect2) -> void:
	var f := UiTheme.font("head")
	var px := int(100.0 * at.size.x * 0.9 / f.get_string_size(GameData.TITLE, HORIZONTAL_ALIGNMENT_LEFT, -1, 100).x)
	_title = UiTheme.label(_street, GameData.TITLE, mini(px, int(at.size.y)), Color("#f3dcae"))
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.position = at.position
	_title.size = at.size
	_title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	_title.add_theme_constant_override("shadow_offset_x", 3)
	_title.add_theme_constant_override("shadow_offset_y", 6)


## What moves in the picture: flames in the braziers and torches with their light, smoke, the glow of the fires further off,
## embers and ash, in the faction's colours.
static func live(on: Control, places: Dictionary, air := 0.4) -> void:
	var light := _colour(places.light)
	var fires: Array = places.fires
	var smooth := NoiseTexture2D.new()
	smooth.seamless = true
	smooth.width = 256
	smooth.height = 256
	smooth.noise = FastNoiseLite.new()
	smooth.noise.frequency = 0.02
	for i in fires.size():
		var foot := _vec(fires[i])
		var w: float = fires[i][2]
		glow(on, foot - Vector2(0, w * 0.6), w * 7.0, light, 0.32, 0.9 + i * 0.23)
		var flame := ColorRect.new()
		var m := ShaderMaterial.new()
		m.shader = load(UiTheme.MENU_PICTURES + "flame.gdshader")
		m.set_shader_parameter(&"noise", smooth)
		m.set_shader_parameter(&"seed", i * 0.37)
		flame.material = m
		flame.modulate = _colour(places.flame)
		flame.size = Vector2(w * 2.2, w * 2.6)
		flame.position = foot - Vector2(flame.size.x * 0.5, flame.size.y * 0.94)
		flame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		on.add_child(flame)
	for s: Array in places.smoke:
		var smoke := TownPicture.puffs(Vector2(s[0], s[1]), s[2])
		smoke.modulate.a = air # thin in the menu: the signs and their names are read through this air
		on.add_child(smoke)
	glow(on, on.size * Vector2(0.5, 0.6), on.size.y * 0.75, light, 0.3, 1.7)
	drift(on, 60, _colour(places.embers), 5.0, Vector2(30, -70), true)
	drift(on, 110, _colour(places.ash), 6.0, Vector2(-25, 45), false)


static func _round(px: int, colours: Array[Color], at: Array[float]) -> GradientTexture2D:
	var g := GradientTexture2D.new()
	g.width = px
	g.height = px
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(0.5, 0.0)
	g.gradient = Gradient.new()
	g.gradient.colors = PackedColorArray(colours)
	g.gradient.offsets = PackedFloat32Array(at)
	return g


## A round light that flickers, `strong` at its height.
static func glow(on: Control, at: Vector2, across: float, colour: Color, strong: float, pace: float) -> void:
	var g := _round(64, [colour, colour * Color(0.35, 0.22, 0.14), Color.BLACK], [0.0, 0.45, 1.0])
	var t := Sprite2D.new()
	t.texture = g
	t.position = at
	t.scale = Vector2.ONE * across / g.get_width()
	t.material = CanvasItemMaterial.new()
	t.material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	t.modulate = Color(strong, strong, strong)
	on.add_child(t)
	var tw := t.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	for f in [0.72, 0.95, 0.6, 1.0, 0.8, 0.9]:
		tw.tween_property(t, "modulate", Color(strong * f, strong * f, strong * f), 0.16 / pace + 0.05)


## Small specks over the whole picture: embers that rise and glow, or ash that falls.
static func drift(on: Control, n: int, colour: Color, px: float, wind: Vector2, glows: bool) -> void:
	var p := CPUParticles2D.new()
	p.amount = n
	p.lifetime = 14.0
	p.preprocess = 14.0
	p.position = on.size * Vector2(0.5, 0.65 if glows else 0.35)
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = on.size * Vector2(0.5, 0.35)
	p.gravity = Vector2.ZERO
	p.direction = wind.normalized()
	p.spread = 25.0
	p.initial_velocity_min = wind.length() * 0.5
	p.initial_velocity_max = wind.length() * 1.3
	p.texture = _round(16, [Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)], [0.0, 0.35, 1.0])
	p.scale_amount_min = px / 16.0
	p.scale_amount_max = px / 6.0
	p.color = colour
	p.color_ramp = Gradient.new()
	p.color_ramp.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
	p.color_ramp.offsets = PackedFloat32Array([0.0, 0.15, 0.6, 1.0])
	if glows:
		p.material = CanvasItemMaterial.new()
		p.material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	on.add_child(p)


## A sign: a button that looks like its picture, its name written on the board. Pointing at it takes the focus, so only
## one sign is lit at a time.
func _add(place: Dictionary, key: String, text: String, action: Callable) -> void:
	var at := _rect(place.rect)
	var words := _rect(place.words)
	var b := UiTheme.button(_main, text, at.size)
	b.tooltip_text = "" # the sign says it large enough
	b.position = at.position
	b.size = at.size
	b.pivot_offset = _vec(place.pivot) - at.position
	b.clip_text = true
	b.add_theme_font_override("font", UiTheme.font("head"))
	b.add_theme_font_size_override("font_size", int(words.size.y * 0.6))
	b.add_theme_constant_override("outline_size", 8)
	var tints := { "normal": Color.WHITE, "hover": LIT, "focus": LIT, "pressed": Color(0.8, 0.78, 0.75) }
	for state in tints:
		var s := StyleBoxTexture.new()
		s.texture = load(UiTheme.menu_folder() + key + ".webp")
		s.modulate_color = tints[state]
		s.content_margin_left = words.position.x - at.position.x
		s.content_margin_right = at.end.x - words.end.x
		s.content_margin_top = words.position.y - at.position.y
		s.content_margin_bottom = at.end.y - words.end.y
		b.add_theme_stylebox_override(state, s)
	b.mouse_entered.connect(b.grab_focus)
	b.pressed.connect(action)
	_buttons[key] = b


func _swing(b: Button) -> void:
	if _swings.has(b):
		_swings[b].kill()
	_swings[b] = b.create_tween().set_trans(Tween.TRANS_SINE)
	for angle in SWING:
		_swings[b].tween_property(b, "rotation", angle, 0.32)


## The parchment shows only with something on it. Under the load list the street is dark and its signs are out of reach.
func _show_panel() -> void:
	_msg.visible = _msg.text != ""
	_panel.visible = _slots.visible or _msg.visible
	_street.modulate = Color(0.42, 0.42, 0.48) if _slots.visible else Color.WHITE
	_main.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED if _slots.visible else Control.FOCUS_BEHAVIOR_INHERITED
	_main.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED if _slots.visible else Control.MOUSE_BEHAVIOR_INHERITED
	var lessons: Button = _buttons.get("lessons") # not on the street, so it is locked by itself
	if lessons != null:
		lessons.focus_behavior_recursive = _main.focus_behavior_recursive
		lessons.mouse_behavior_recursive = _main.mouse_behavior_recursive


func change_scene(path: String) -> void:
	get_tree().change_scene_to_file(path)


func _start(c: Campaign) -> void:
	CampaignScene.current = c
	change_scene(CAMPAIGN_SCENE)


func _new_campaign() -> void:
	change_scene(NEW_SCENE)


## Dev aid: `--campaign-shot` starts at once on a generated map: small by default, or the `--map=<size>` size (the first
## faction Humans, or the kind `--faction=` names; the size's default number of factions). With `--map-perf=<s>` the
## default is large.
func _dev_campaign() -> void:
	var size := (
		"large" if Array(OS.get_cmdline_user_args()).any(func(a: String) -> bool: return a.begins_with("--map-perf=")) else "small"
	)
	var kind := "humans"
	var map_seed := randi()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--map="):
			size = a.get_slice("=", 1)
		elif a.begins_with("--map-seed="):
			map_seed = int(a.get_slice("=", 1))
		elif a.begins_with("--faction="):
			kind = a.get_slice("=", 1)
	_start(Campaign.from_state(Campaign.generated(map_seed, size, kind, CampaignData.MAP_SIZES[size].factions[2])))


## The newest slot that loads, "" if none.
func _newest_slot() -> String:
	for e in SaveGame.slots(save_dir):
		if e.error == "":
			return e.slot
	return ""


func _continue() -> void:
	_load(_newest_slot())


func _load(slot: String) -> void:
	var r := SaveGame.load_slot(slot, save_dir)
	if r.error != "":
		_msg.text = SaveGame.message(r.error) # stay here, focus where it was
		_show_panel()
		return
	_start(Campaign.from_state(r.state))


func _open_load() -> void:
	_msg.text = ""
	_clear_slots()
	UiTheme.heading(_slots, "Load a campaign").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for e in SaveGame.slots(save_dir):
		var b := UiTheme.button(
			_slots,
			"%s: %s" % [CampaignScene.slot_name(e.slot), CampaignScene.describe(e)],
			BUTTON,
		)
		b.pressed.connect(_load.bind(e.slot))
		_slot_buttons[e.slot] = b
	if _slot_buttons.is_empty():
		UiTheme \
				.label(_slots, "There are no saves yet.", UiTheme.FONT, UiTheme.INK_DIM) \
				.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var back := UiTheme.button(_slots, "Back", BUTTON)
	back.pressed.connect(_close_load)
	_slots.visible = true
	_show_panel()
	(_slot_buttons.values()[0] if not _slot_buttons.is_empty() else back).grab_focus()


func _close_load() -> void:
	_msg.text = ""
	_slots.visible = false
	_show_panel()
	_buttons.load.grab_focus()


func _open_options() -> void:
	_options = OptionsScreen.new()
	_options.settings_path = settings_path
	_options.closed.connect(_close_options)
	_street.visible = false
	_panel.visible = false
	add_child(_options)


func _close_options() -> void:
	_options.queue_free()
	_options = null
	_street.visible = true
	_show_panel()
	_buttons.options.grab_focus()
