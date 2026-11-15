extends Control
## Quick battle menu, opened from the main menu: pick a preset (arrows and Enter, D-pad and A, or the mouse), reroll the seed
## (R / Y), start. Dev: `-- --preset=<name> [--seed=<n>] [--size=<f>] [--watch]`, or `--shot=...`, start a battle at
## once. --size multiplies the troop counts, --watch makes every side computer-played.

const BATTLE_SCENE := "res://game/battle.tscn"
const MAIN_MENU := "res://game/main_menu.tscn"
const FONT := 24
const DESCRIPTIONS := {
	"skirmish": "Captain and 20 troops against three waves of the dead. Short.",
	"last_stand": "Captain and 60 veterans against six waves, hundreds of the dead at the peak.",
	"mirror": "Two computer armies fight each other. You only watch.",
	"siege": "Your army storms a walled town. Break the gate, then hold the yard in front of the keep for %d s." % GameData.KEEP_TAKE_TIME,
	"defence": "Your Captain and his men hold a walled town against the dead. Keep the gate shut and the keep yard clear.",
}

var seed_value := 0
var battle_size := Settings.battle_size
var watch := false
var _seed_label: Label
var _desc: Label
var _buttons: Array[Button] = []


func _ready() -> void:
	Controls.ensure()
	Settings.load_settings()
	battle_size = Settings.battle_size
	seed_value = randi() % 100000 # menu only; the sim has its own seeded generator
	_build()
	var preset := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--preset="):
			preset = a.get_slice("=", 1)
		elif a.begins_with("--shot=") and preset == "":
			preset = "skirmish"
		elif a.begins_with("--seed="):
			seed_value = int(a.get_slice("=", 1))
		elif a.begins_with("--size="):
			battle_size = float(a.get_slice("=", 1))
		elif a == "--watch":
			watch = true
	if preset != "":
		_start.call_deferred(preset)


func preset_names() -> Array[String]:
	return Presets.names()


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed(&"ui_cancel", false):
		get_tree().change_scene_to_file(MAIN_MENU)
		return
	if e.is_action_pressed(&"reroll", false):
		seed_value = randi() % 100000
		_seed_label.text = _seed_text()
		get_viewport().set_input_as_handled()


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color("#14160f")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(c)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	c.add_child(box)
	_text(box, GameData.TITLE, 44, Color.GOLD)
	_text(box, "Quick battle", FONT, Color.WHITE)
	_text(box, "", FONT, Color.WHITE)
	for n in Presets.names():
		var b := Button.new()
		b.text = n.capitalize().replace("_", " ")
		b.custom_minimum_size = Vector2(440, 52)
		b.add_theme_font_size_override("font_size", FONT)
		b.pressed.connect(_start.bind(n))
		b.focus_entered.connect(
			func() -> void:
				_desc.text = DESCRIPTIONS.get(n, ""),
		)
		box.add_child(b)
		_buttons.append(b)
	var q := Button.new()
	q.text = "Back"
	q.custom_minimum_size = Vector2(440, 52)
	q.add_theme_font_size_override("font_size", FONT)
	q.pressed.connect(get_tree().change_scene_to_file.bind(MAIN_MENU))
	box.add_child(q)
	_buttons.append(q)
	_text(box, "", FONT, Color.WHITE)
	_seed_label = _text(box, _seed_text(), FONT, Color.WHITE)
	_desc = _text(box, "", 20, Color(0.8, 0.8, 0.8))
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc.custom_minimum_size = Vector2(440, 60)
	_text(
		box,
		"Up / Down and Enter, or D-pad and A, or the mouse. B / Esc: back.   In battle: Esc / Start for help.",
		18,
		Color(0.65, 0.65, 0.65),
	)
	_buttons[0].grab_focus.call_deferred()


func _seed_text() -> String:
	return "Seed %d      R / Y: new seed" % seed_value


func _text(parent: Node, t: String, size: int, colour: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", colour)
	parent.add_child(l)
	return l


func _start(preset: String) -> void:
	var st := Presets.make(preset, seed_value, battle_size)
	if watch:
		for d in st.sides:
			d.controller = "ai"
	Battle.pending = st
	get_tree().change_scene_to_file(BATTLE_SCENE)
