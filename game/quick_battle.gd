extends Control
## Quick battle menu, opened from the main menu: pick a preset (arrows and Enter, D-pad and A, or the mouse), reroll the seed
## (R / Y), start. Dev: `-- --preset=<name> [--seed=<n>] [--size=<f>] [--watch]`, or `--shot=...`, start a battle at
## once. --size multiplies the troop counts, --watch makes every side computer-played.

const BATTLE_SCENE := "res://game/battle.tscn"
const MAIN_MENU := "res://game/main_menu.tscn"
const BUILDER := "res://game/army_builder.tscn"
const FONT := 22
const DESCRIPTIONS := {
	"skirmish": "Captain and 20 troops against three waves of the dead. Short.",
	"last_stand": "Captain and 60 veterans against six waves, hundreds of the dead at the peak.",
	"field": "Your army and the dead meet in the open, about a thousand troops in all, among hills, forest and marsh.",
	"mirror": "Two computer armies fight each other. You only watch.",
	"roster": "Every troop type of both sides in the open, mages too: lamp sisters mend, chaplains steady, corpse-candles burn and rot cantors curse.",
	"starters": "You lead the Beasts, every type of them: brutes, centaurs, hounds, horn-callers and two Horned Colossi, against the Cult and its summoned demons.",
	"crown": "The Sun-Forged Crown: pikes hold the line, musketeers fire rank by rank, three steam carts fire fourteen barrels at once, against the Dead. Keep the ground before the guns clear: they do not shoot through your own men.",
	"crossing": "Your army faces twice its number of the dead across a river. They cross by the bridge or the ford.",
	"build": "Pick two factions of the four, each side's gold (5000 to 40000) and who plays it, then buy troops by the batch. A siege prices the wall, the towers and the ladders too.",
	"siege": "Your army storms a walled town with %d ladders. Break the gate or climb, then hold the yard in front of the keep for %d s."
	% [Presets.SIEGE_LADDERS, GameData.KEEP_TAKE_TIME],
	"defence": "Your Captain and his men hold a walled town against the dead, who bring %d ladders. Keep the gate shut, the walls clear and the keep yard free."
	% Presets.SIEGE_LADDERS,
}

var seed_value := 0
var battle_size := Settings.battle_size
var watch := false
var _seed_button: Button
var _name: Label
var _desc: Label
var _buttons: Array[Button] = []


func _ready() -> void:
	Controls.ensure()
	UiSound.ensure(self, "menu_music")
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
	UiTheme.backdrop(self)
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(c)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	c.add_child(col)
	_text(col, GameData.TITLE, 40, UiTheme.GOLD)
	var row := HBoxContainer.new() # the presets on the left, what the focused one is on the right
	row.add_theme_constant_override("separation", 16)
	col.add_child(row)
	var p := PanelContainer.new()
	row.add_child(p)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	p.add_child(box)
	UiTheme.heading(box, "Quick battle").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var side := PanelContainer.new()
	side.custom_minimum_size.x = 420
	side.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(side)
	var sv := VBoxContainer.new()
	side.add_child(sv)
	_name = UiTheme.heading(sv, "")
	_desc = UiTheme.label(sv, "", FONT, UiTheme.INK)
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc.custom_minimum_size = Vector2(380, 0)
	for n in Presets.names():
		var b := UiTheme.button(box, _title(n), Vector2(440, 44))
		b.pressed.connect(_start.bind(n))
		b.focus_entered.connect(_describe.bind(n))
		b.mouse_entered.connect(_describe.bind(n))
		_buttons.append(b)
	var build := UiTheme.button(box, "Build armies", Vector2(440, 44))
	build.pressed.connect(get_tree().change_scene_to_file.bind(BUILDER))
	build.focus_entered.connect(_describe.bind("build"))
	build.mouse_entered.connect(_describe.bind("build"))
	_buttons.append(build)
	_seed_button = UiTheme.button(box, _seed_text(), Vector2(440, 44))
	_seed_button.pressed.connect(_reroll)
	var q := UiTheme.button(box, "Back", Vector2(440, 44))
	q.pressed.connect(get_tree().change_scene_to_file.bind(MAIN_MENU))
	_buttons.append(q)
	_describe(Presets.names()[0]) # BUG-56: the description is there on the first frame, before the deferred focus
	_buttons[0].grab_focus.call_deferred()


func _title(preset: String) -> String:
	if preset == "build":
		return "Build armies"
	return preset.capitalize().replace("_", " ")


func _describe(preset: String) -> void:
	_name.text = _title(preset)
	_desc.text = DESCRIPTIONS.get(preset, "")


func _seed_text() -> String:
	return "New seed (now %d)" % seed_value


func _reroll() -> void:
	seed_value = randi() % 100000
	_seed_button.text = _seed_text()
	_describe("seed") # BUG-56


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
