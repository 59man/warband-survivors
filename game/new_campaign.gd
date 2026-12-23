class_name NewCampaign
extends Control
## New campaign menu, opened from the main menu (phase 8 Part 1 Task 2): the map size, one row per campaign faction
## (Person / Computer / Absent, the person's rows also stepping the faction's starting hero types), the difficulty
## (Easy / Normal / Hard) and the map's seed, with a preview of the map and a legend of the present factions. Start
## builds the campaign with Campaign.setup. Dev: `-- --seed=<n> --size=<key> --difficulty=<key> --plan=<key:controller:
## hero,...> --start` set the choices (the shot script reads them), `--start` starts at once.

const CAMPAIGN_SCENE := "res://game/campaign_scene.tscn"
const MAIN_MENU := "res://game/main_menu.tscn"
const BUTTON := Vector2(400, 48)
const ROW_BUTTON := Vector2(300, 48)
const HERO_BUTTON := Vector2(200, 48)
const PREVIEW := Vector2(560, 336)
const CONTROLLERS: Array[String] = ["human", "ai", "absent"]
const CONTROLLER_NAMES := { human = "Person", ai = "Computer", absent = "Absent" }

var seed_value := 0
var size_key := "medium"
var difficulty := "normal"
var rows: Array[Dictionary] = [] # one per campaign faction: {key, controller ("human"|"ai"|"absent"), hero}
var _buttons := { }
var _preview: MapPreview
var _legend: VBoxContainer


func _ready() -> void:
	UiSound.ensure(self, "menu_music")
	Controls.ensure()
	seed_value = randi() % 100000 # menu only; the campaign has its own seeded generator
	_default_rows()
	var start := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			seed_value = int(a.get_slice("=", 1))
		elif a.begins_with("--size=") and CampaignData.MAP_SIZES.has(a.get_slice("=", 1)):
			size_key = a.get_slice("=", 1)
		elif a.begins_with("--difficulty=") and CampaignData.AI_LEVELS.has(a.get_slice("=", 1)):
			difficulty = a.get_slice("=", 1)
		elif a.begins_with("--plan="):
			rows = _parse_plan(a.get_slice("=", 1))
		elif a == "--start":
			start = true
	_cap_rows()
	_build()
	_refresh()
	if start:
		_start.call_deferred()


func button(key: String) -> Button:
	return _buttons[key]


## The campaign these choices make.
func make() -> CampaignState:
	return Campaign.setup(seed_value, size_key, plan(), difficulty)


## The plan Campaign.setup reads: one entry a row, in home order, {key, controller, hero}.
func plan() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for row in _seats():
		out.append({ key = row.key, controller = row.controller, hero = row.hero })
	return out


## The rows that get a home on the map, in row order: all of them while the size has room, else without the last Absent
## ones, so that any factions may share a small map (playtest round 3: the Cult, the fourth row, could not).
func _seats() -> Array[Dictionary]:
	var out := rows.duplicate()
	for i in range(rows.size() - 1, -1, -1):
		if out.size() <= _top():
			break
		if not _present(rows[i]):
			out.remove_at(i)
	return out


## How many factions are present (a person's or the computer's): the map size's top count at most.
func present_count() -> int:
	return rows.filter(_present).size()


## How many of the present factions a person plays.
func human_count() -> int:
	return rows.filter(func(row: Dictionary) -> bool: return row.controller == "human").size()


## Start is on when at least two factions are present and at least one of them is a person.
func can_start() -> bool:
	return present_count() >= 2 and human_count() >= 1


## The map size's most factions: the range caps how many rows may be switched on at once, whichever they are.
func _top() -> int:
	return CampaignData.MAP_SIZES[size_key].factions[1]


static func _present(row: Dictionary) -> bool:
	return row.controller == "human" or row.controller == "ai"


## The faction's starting hero type: its `hero` when it is one of `heroes`, else the first (what a champion falls back to).
static func _default_hero(key: String) -> String:
	if not GameData.FACTIONS.has(key):
		return ""
	var heroes: Array = GameData.FACTIONS[key].heroes
	var hero: String = GameData.FACTIONS[key].get("hero", "")
	if hero != "" and hero in heroes:
		return hero
	return String(heroes[0]) if not heroes.is_empty() else ""


## The default rows: every campaign faction, the first a person's and the rest the computer's, at its starting hero.
func _default_rows() -> void:
	rows.clear()
	for key: String in GameData.campaign_factions():
		rows.append({ key = key, controller = "absent", hero = "" })
		_set_controller(rows.size() - 1, "human" if rows.size() == 1 else "ai")


## More factions than the size takes: the last of the computer's become Absent, a person's only when none is left.
func _cap_rows() -> void:
	for controller: String in ["ai", "human"]:
		for i in range(rows.size() - 1, -1, -1):
			if present_count() > _top() and rows[i].controller == controller:
				_set_controller(i, "absent")


## The map is full: an Absent row cannot be switched on until another one is Absent.
func _shut_out(i: int) -> bool:
	return not _present(rows[i]) and present_count() >= _top()


## `--plan=key:controller:hero,...` into rows. A bad controller is the computer's; a person's faction keeps its given
## hero when it is a hero type, else its starting hero.
func _parse_plan(text: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for part: String in text.split(",", false):
		var bits := part.split(":")
		if bits.size() == 0 or bits[0] == "":
			continue
		var key: String = bits[0]
		var controller: String = bits[1] if bits.size() > 1 and bits[1] in CONTROLLERS else "ai"
		var hero: String = bits[2] if bits.size() > 2 else ""
		out.append({
			key = key,
			controller = controller,
			hero = (hero if hero != "" else _default_hero(key)) if controller == "human" else "",
		})
	return out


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
	for i in rows.size():
		_row_controls(box, i)
	_stepper(box, "difficulty", _step_difficulty)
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


## One faction's row: a button that steps Person / Computer / Absent, and (for a person's faction) a button that steps
## its starting hero types.
func _row_controls(parent: Node, i: int) -> void:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	parent.add_child(line)
	var key: String = rows[i].key
	_stepper(line, "row:%s" % key, func(dir: int) -> void: _step_row(i, dir), ROW_BUTTON, "", "hero:%s" % key)
	var hero := _stepper(line, "hero:%s" % key, func(dir: int) -> void: _step_hero(i, dir), HERO_BUTTON, "row:%s" % key)
	hero.visible = false


## A button that steps a setting: a click steps on, left / right step either way (focus stays up and down). `left_key` /
## `right_key` name a visible sibling button that left / right move the focus to instead (the row button and its hero button).
func _stepper(parent: Node, key: String, step: Callable, min_size := BUTTON, left_key := "", right_key := "") -> Button:
	var b := UiTheme.button(parent, "", min_size)
	b.pressed.connect(step.bind(1))
	b.focus_neighbor_left = b.get_path()
	b.focus_neighbor_right = b.get_path()
	b.gui_input.connect(
		func(e: InputEvent) -> void:
			var dir := 0
			if e.is_action_pressed(&"ui_left"):
				dir = -1
			elif e.is_action_pressed(&"ui_right"):
				dir = 1
			else:
				return
			b.accept_event()
			var to: String = left_key if dir < 0 else right_key
			if to != "" and _buttons[to].visible:
				_buttons[to].grab_focus()
			elif not (dir < 0 and left_key != ""): # the hero button has no "back" step: left only goes to the row
				step.call(dir),
	)
	_buttons[key] = b
	return b


func _step_size(dir: int) -> void:
	var keys := CampaignData.MAP_SIZES.keys()
	size_key = keys[posmod(keys.find(size_key) + dir, keys.size())]
	_cap_rows()
	_refresh()


func _step_difficulty(dir: int) -> void:
	var keys := CampaignData.AI_LEVELS.keys()
	difficulty = keys[posmod(keys.find(difficulty) + dir, keys.size())]
	_refresh()


## Steps row `i`'s controller; on a full map an Absent row stays Absent.
func _step_row(i: int, dir: int) -> void:
	if _shut_out(i):
		return
	var next: String = CONTROLLERS[posmod(CONTROLLERS.find(rows[i].controller) + dir, CONTROLLERS.size())]
	_set_controller(i, next)
	_refresh()


## Steps the starting hero type of row `i` (a person's faction only, through its `heroes`).
func _step_hero(i: int, dir: int) -> void:
	if rows[i].controller != "human":
		return
	var heroes: Array = GameData.FACTIONS[rows[i].key].heroes if GameData.FACTIONS.has(rows[i].key) else []
	if heroes.is_empty():
		return
	rows[i].hero = String(heroes[posmod(heroes.find(rows[i].hero) + dir, heroes.size())])
	_refresh()


## Sets a row's controller and its hero (a person's faction takes its starting hero; the others have no hero of choice).
func _set_controller(i: int, controller: String) -> void:
	rows[i].controller = controller
	rows[i].hero = _default_hero(rows[i].key) if controller == "human" else ""


func _reroll() -> void:
	seed_value = randi() % 100000
	_refresh()


func _refresh() -> void:
	_cap_rows()
	_buttons.size.text = "Map size: %s" % CampaignData.MAP_SIZES[size_key].name
	_buttons.difficulty.text = "Difficulty: %s" % CampaignData.AI_LEVELS[difficulty].name
	for i in rows.size():
		var key: String = rows[i].key
		var name: String = GameData.FACTIONS[key].name if GameData.FACTIONS.has(key) else key
		var b: Button = _buttons["row:%s" % key]
		b.text = "%s: %s" % [name, CONTROLLER_NAMES.get(rows[i].controller, "Absent")]
		b.disabled = _shut_out(i)
		b.tooltip_text = "This map size takes %d factions: set another one to Absent first." % _top() if b.disabled else ""
		var hero: Button = _buttons["hero:%s" % key]
		hero.visible = rows[i].controller == "human" and not _heroes_of(key).is_empty()
		if hero.visible:
			hero.text = "Hero: %s" % GameData.UNITS[rows[i].hero].name
	_buttons.start.disabled = not can_start()
	_buttons.seed.text = "New map (now %d)" % seed_value
	_refresh_legend()
	_refresh_preview()


func _refresh_legend() -> void:
	for ch in _legend.get_children():
		_legend.remove_child(ch)
		ch.queue_free()
	for row in _seats():
		if not _present(row):
			continue
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 10)
		_legend.add_child(line)
		var flag := ColorRect.new()
		flag.color = GameData.FACTIONS[row.key].colour
		flag.custom_minimum_size = Vector2(18, 18)
		flag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(flag)
		var nm: String = GameData.FACTIONS[row.key].name
		UiTheme.label(line, nm + ("  (you)" if row.controller == "human" else ""), UiTheme.FONT, UiTheme.INK)


var _map_key: Array = []
var _map: Dictionary = { }


func _refresh_preview() -> void:
	var seats := _seats()
	var n := seats.size()
	var colours: Array[Color] = []
	for row in seats:
		colours.append(GameData.FACTIONS[row.key].colour if _present(row) else CampaignData.UNOWNED)
	var key := [seed_value, size_key, n]
	if key != _map_key: # toggling difficulty or a hero does not make the map again (OPT-34)
		_map_key = key
		_map = MapGen.make(seed_value, size_key, n)
	_preview.show_map(_map, colours)


static func _heroes_of(key: String) -> Array:
	return GameData.FACTIONS[key].heroes if GameData.FACTIONS.has(key) else []


func _start() -> void:
	if not can_start():
		return
	CampaignScene.current = Campaign.from_state(make())
	CampaignScene.current.open_campaign()
	get_tree().change_scene_to_file(CAMPAIGN_SCENE)


func _back() -> void:
	get_tree().change_scene_to_file(MAIN_MENU)
