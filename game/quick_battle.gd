extends Control
## Quick battle menu, opened from the main menu: pick a preset (arrows and Enter, D-pad and A, or the mouse), reroll the seed
## (R / Y), start. Dev: `-- --preset=<name> [--seed=<n>] [--size=<f>] [--watch]`, or `--shot=...`, start a battle at
## once. --size multiplies the troop counts, --watch makes every side computer-played.

const BATTLE_SCENE := "res://game/battle.tscn"
const MAIN_MENU := "res://game/main_menu.tscn"
const FONT := 22
const DESCRIPTIONS := {
	"skirmish": "Captain and 20 troops against three waves of the dead. Short.",
	"last_stand": "Captain and 60 veterans against six waves, hundreds of the dead at the peak.",
	"mirror": "Two computer armies fight each other. You only watch.",
	"crossing": "Your army faces twice its number of the dead across a river. They cross by the bridge or the ford.",
	"siege": "Your army storms a walled town. Break the gate, then hold the yard in front of the keep for %d s."
	% GameData.KEEP_TAKE_TIME,
	"defence": "Your Captain and his men hold a walled town against the dead. Keep the gate shut and the keep yard clear.",
}

var seed_value := 0
var battle_size := Settings.battle_size
var watch := false
var _seed_button: Button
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
		_reroll()
		get_viewport().set_input_as_handled()


func _build() -> void:
	theme = UiTheme.make()
	var bg := ColorRect.new()
	bg.color = Color("#14160f")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(c)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	c.add_child(col)
	_text(col, GameData.TITLE, 40, UiTheme.GOLD)
	var p := PanelContainer.new()
	col.add_child(p)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	p.add_child(box)
	UiTheme.heading(box, "Quick battle").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for n in Presets.names():
		var b := UiTheme.button(box, n.capitalize().replace("_", " "), Vector2(440, 44))
		b.pressed.connect(_start.bind(n))
		b.focus_entered.connect(
			func() -> void:
				_desc.text = DESCRIPTIONS.get(n, ""),
		)
		_buttons.append(b)
	_seed_button = UiTheme.button(box, _seed_text(), Vector2(440, 44))
	_seed_button.pressed.connect(_reroll)
	_desc = _text(box, "", FONT, UiTheme.INK_DIM)
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc.custom_minimum_size = Vector2(440, 64)
	var q := UiTheme.button(box, "Back", Vector2(440, 44))
	q.pressed.connect(get_tree().change_scene_to_file.bind(MAIN_MENU))
	_buttons.append(q)
	_buttons[0].grab_focus.call_deferred()


func _seed_text() -> String:
	return "New seed (now %d)" % seed_value


func _reroll() -> void:
	seed_value = randi() % 100000
	_seed_button.text = _seed_text()


func _text(parent: Node, t: String, size: int, colour: Color) -> Label:
	var l := UiTheme.label(parent, t, size, colour)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _start(preset: String) -> void:
	var st := Presets.make(preset, seed_value, battle_size)
	if watch:
		for d in st.sides:
			d.controller = "ai"
	Battle.pending = st
	get_tree().change_scene_to_file(BATTLE_SCENE)
