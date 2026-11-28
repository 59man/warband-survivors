class_name NewCampaign
extends Control
## New campaign menu, opened from the main menu: map size, number of factions (the size's range), the faction the person
## plays and the map's seed, with a preview of the map and who starts where. Each setting is one button: click or left /
## right steps it. Start builds the campaign with Campaign.generated. Dev: `-- --seed=<n> --size=<key> --factions=<n>
## --faction=<key>` set the choices (the shot script reads them), `--start` starts at once.

const CAMPAIGN_SCENE := "res://game/campaign_scene.tscn"
const MAIN_MENU := "res://game/main_menu.tscn"
const BUTTON := Vector2(400, 48)
const PREVIEW := Vector2(560, 336)

var seed_value := 0
var size_key := "medium"
var count := 3
var kind := "humans"
var _buttons := { }
var _preview: MapPreview
var _legend: VBoxContainer


func _ready() -> void:
	Controls.ensure()
	seed_value = randi() % 100000 # menu only; the campaign has its own seeded generator
	count = _range()[2]
	var start := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			seed_value = int(a.get_slice("=", 1))
		elif a.begins_with("--size=") and CampaignData.MAP_SIZES.has(a.get_slice("=", 1)):
			size_key = a.get_slice("=", 1)
			count = _range()[2]
		elif a.begins_with("--factions="):
			count = clampi(int(a.get_slice("=", 1)), _range()[0], _range()[1])
		elif a.begins_with("--faction=") and a.get_slice("=", 1) in GameData.campaign_factions():
			kind = a.get_slice("=", 1)
		elif a == "--start":
			start = true
	_build()
	_refresh()
	if start:
		_start.call_deferred()


func button(key: String) -> Button:
	return _buttons[key]


## The campaign these choices make.
func make() -> CampaignState:
	return Campaign.generated(seed_value, size_key, kind, count)


func _range() -> Array:
	return CampaignData.MAP_SIZES[size_key].factions


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed(&"ui_cancel", false):
		_back()
		get_viewport().set_input_as_handled()


func _build() -> void:
	theme = UiTheme.make()
	UiTheme.backdrop(self)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	centre.add_child(col)
	UiTheme.label(col, GameData.TITLE, 40, UiTheme.GOLD).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	col.add_child(row)
	var left := PanelContainer.new()
	row.add_child(left)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	left.add_child(box)
	UiTheme.heading(box, "New campaign").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stepper(box, "size", _step_size)
	_stepper(box, "count", _step_count)
	_stepper(box, "kind", _step_kind)
	_buttons.seed = UiTheme.button(box, "", BUTTON)
	_buttons.seed.pressed.connect(_reroll)
	_buttons.start = UiTheme.button(box, "Start", BUTTON)
	_buttons.start.pressed.connect(_start)
	_buttons.back = UiTheme.button(box, "Back", BUTTON)
	_buttons.back.pressed.connect(_back)
	var right := PanelContainer.new()
	row.add_child(right)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 8)
	right.add_child(rv)
	_preview = MapPreview.new()
	_preview.custom_minimum_size = PREVIEW
	rv.add_child(_preview)
	_legend = VBoxContainer.new()
	rv.add_child(_legend)
	_buttons.size.grab_focus.call_deferred()


## A button that steps a setting: a click steps on, left / right step either way (focus stays).
func _stepper(parent: Node, key: String, step: Callable) -> void:
	var b := UiTheme.button(parent, "", BUTTON)
	b.pressed.connect(step.bind(1))
	b.focus_neighbor_left = b.get_path()
	b.focus_neighbor_right = b.get_path()
	b.gui_input.connect(
		func(e: InputEvent) -> void:
			if e.is_action_pressed(&"ui_left"):
				step.call(-1)
			elif e.is_action_pressed(&"ui_right"):
				step.call(1)
			else:
				return
			b.accept_event(),
	)
	_buttons[key] = b


func _step_size(dir: int) -> void:
	var keys := CampaignData.MAP_SIZES.keys()
	size_key = keys[posmod(keys.find(size_key) + dir, keys.size())]
	count = _range()[2]
	_refresh()


func _step_count(dir: int) -> void:
	var r := _range()
	count = r[0] + posmod(count - r[0] + dir, r[1] - r[0] + 1)
	_refresh()


func _step_kind(dir: int) -> void:
	var keys := GameData.campaign_factions()
	kind = keys[posmod(keys.find(kind) + dir, keys.size())]
	_refresh()


func _reroll() -> void:
	seed_value = randi() % 100000
	_refresh()


func _refresh() -> void:
	_buttons.size.text = "Map size: %s" % CampaignData.MAP_SIZES[size_key].name
	_buttons.count.text = "Factions: %d" % count
	_buttons.kind.text = "You play: %s" % GameData.FACTIONS[kind].name
	_buttons.seed.text = "New map (now %d)" % seed_value
	var kinds := Campaign.faction_kinds(kind, count)
	var colours: Array[Color] = []
	for ch in _legend.get_children():
		_legend.remove_child(ch)
		ch.queue_free()
	for i in kinds.size():
		var colour: Color = kinds[i].get("colour", GameData.FACTIONS[kinds[i].key].colour)
		colours.append(colour)
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 10)
		_legend.add_child(line)
		var flag := ColorRect.new()
		flag.color = colour
		flag.custom_minimum_size = Vector2(18, 18)
		flag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(flag)
		var nm: String = kinds[i].get("name", GameData.FACTIONS[kinds[i].key].name)
		UiTheme.label(line, nm + ("  (you)" if i == 0 else ""), UiTheme.FONT, UiTheme.INK)
	_preview.show_map(MapGen.make(seed_value, size_key, count), colours)


func _start() -> void:
	CampaignScene.current = Campaign.from_state(make())
	get_tree().change_scene_to_file(CAMPAIGN_SCENE)


func _back() -> void:
	get_tree().change_scene_to_file(MAIN_MENU)
