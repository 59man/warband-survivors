class_name MainMenu
extends Control
## Main scene: New campaign (opens NewCampaign), Continue (newest loadable save, hidden without one), Load (the saves; one that cannot be
## loaded shows why and the menu stays), Quick battle, Battle size (left / right or A steps through
## GameData.BATTLE_SIZES, kept in Settings), Quit. Focus with the D-pad and A, arrows and Enter, or the mouse.
## Dev aid: `-- --campaign-shot=<prefix>` starts a new campaign at once (see CampaignScene); `-- --preset=...` and
## `-- --shot=...` go straight to the quick battle, which starts it (not together with `--campaign-shot`, which then
## fights its own siege).

const CAMPAIGN_SCENE := "res://game/campaign_scene.tscn"
const QUICK_SCENE := "res://game/quick_battle.tscn"
const NEW_SCENE := "res://game/new_campaign.tscn"
const BUTTON := Vector2(460, 52)

var save_dir := SaveGame.DIR
var settings_path := "user://settings.cfg"
var _main: VBoxContainer
var _slots: VBoxContainer
var _title: Label
var _msg: Label
var _buttons := { }
var _slot_buttons := { }


func _ready() -> void:
	Controls.ensure()
	Settings.load_settings(settings_path)
	theme = UiTheme.make()
	UiTheme.backdrop(self)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	centre.add_child(col)
	_title = UiTheme.label(col, GameData.TITLE, 56, UiTheme.GOLD)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var panel := PanelContainer.new()
	col.add_child(panel)
	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 10)
	panel.add_child(inner)
	_main = VBoxContainer.new()
	_main.add_theme_constant_override("separation", 10)
	inner.add_child(_main)
	_slots = VBoxContainer.new()
	_slots.add_theme_constant_override("separation", 10)
	_slots.visible = false
	inner.add_child(_slots)
	_msg = UiTheme.label(inner, "", UiTheme.FONT, UiTheme.WARN)
	_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_msg.custom_minimum_size = Vector2(BUTTON.x, 0)
	_add("new", "New campaign", _new_campaign)
	_add("continue", "Continue", _continue)
	_add("load", "Load", _open_load)
	_add("quick", "Quick battle", change_scene.bind(QUICK_SCENE))
	_add("size", "", _step_size.bind(1))
	_add("quit", "Quit", get_tree().quit)
	_buttons.size.focus_neighbor_left = _buttons.size.get_path() # left / right change the size, not the focus
	_buttons.size.focus_neighbor_right = _buttons.size.get_path()
	_buttons.size.gui_input.connect(_size_input)
	_show_size()
	_buttons.continue.visible = _newest_slot() != ""
	_buttons.new.grab_focus()
	var args := OS.get_cmdline_user_args()
	var dev_campaign := Array(args).any(
		func(a: String) -> bool:
			return a.begins_with("--campaign-shot=") or a.begins_with("--map-perf="),
	)
	for a in args:
		if a.begins_with("--campaign-shot=") or a.begins_with("--map-perf="):
			_dev_campaign.call_deferred()
		elif (a.begins_with("--preset=") or a.begins_with("--shot=")) and not dev_campaign:
			change_scene.call_deferred(QUICK_SCENE) # the quick battle reads the dev arguments itself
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


func _add(key: String, text: String, action: Callable) -> void:
	var b := UiTheme.button(_main, text, BUTTON)
	b.pressed.connect(action)
	_buttons[key] = b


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
		return
	_start(Campaign.from_state(r.state))


func _open_load() -> void:
	_msg.text = ""
	for ch in _slots.get_children():
		_slots.remove_child(ch)
		ch.queue_free()
	_slot_buttons.clear()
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
	_main.visible = false
	_slots.visible = true
	(_slot_buttons.values()[0] if not _slot_buttons.is_empty() else back).grab_focus()


func _close_load() -> void:
	_msg.text = ""
	_slots.visible = false
	_main.visible = true
	_buttons.load.grab_focus()


func _show_size() -> void:
	_buttons.size.text = "Battle size x%s" % str(Settings.battle_size)


## Steps through GameData.BATTLE_SIZES, wrapping, and keeps the choice.
func _step_size(dir: int) -> void:
	var sizes := GameData.BATTLE_SIZES
	var i := 0
	for k in sizes.size():
		if is_equal_approx(sizes[k], Settings.battle_size):
			i = k
	Settings.battle_size = sizes[posmod(i + dir, sizes.size())]
	Settings.save_settings(settings_path)
	_show_size()


func _size_input(e: InputEvent) -> void:
	if e.is_action_pressed(&"ui_left"):
		_step_size(-1)
	elif e.is_action_pressed(&"ui_right"):
		_step_size(1)
	else:
		return
	_buttons.size.accept_event()
