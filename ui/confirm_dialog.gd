class_name ConfirmDialog
extends ColorRect
## The one confirm dialog of the campaign screens (map: End turn, leave a siege; town: Build): a title, a line of text,
## a yes and a no button. Esc or no closes it. Focus starts on `yes` unless `safe` (a step that costs something or cannot
## be taken back starts on no). The screen locks its own input on `opened` and unlocks on `closed`.

signal opened
signal closed

var is_open := false
var yes: Button
var no: Button
var _title: Label
var _text: Label
var _on_yes := Callable()
var clock: Callable = Time.get_ticks_msec # msec; a test swaps in a fake one (QA-05)
var _opened_at := 0 # msec; mouse presses on the buttons are ignored for GUARD_MS after open() (a double click)

const GUARD_MS := 250


func _init() -> void:
	color = Color(0, 0, 0, 0.6)
	visible = false # sized to the viewport in open(): a screen has no size of its own in the scene
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	var p := PanelContainer.new()
	centre.add_child(p)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	p.add_child(box)
	_title = UiTheme.heading(box, "")
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text = UiTheme.label(box, "")
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size.x = 476
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	box.add_child(row)
	yes = UiTheme.button(row, "Yes", Vector2(230, 52))
	yes.alignment = HORIZONTAL_ALIGNMENT_LEFT
	yes.pressed.connect(_confirmed)
	yes.gui_input.connect(_guard.bind(yes))
	no = UiTheme.button(row, "No", Vector2(230, 52))
	no.alignment = HORIZONTAL_ALIGNMENT_LEFT
	no.pressed.connect(close)
	no.gui_input.connect(_guard.bind(no))


func open(
	title: String,
	text: String,
	yes_text: String,
	no_text: String,
	on_yes: Callable,
	safe := false,
) -> void:
	_title.text = title
	_text.text = text
	_text.visible = text != ""
	yes.text = yes_text
	no.text = no_text
	_on_yes = on_yes
	is_open = true
	_opened_at = clock.call()
	opened.emit()
	position = Vector2.ZERO
	size = get_viewport_rect().size
	visible = true
	(no if safe else yes).grab_focus()


func close() -> void:
	if not is_open:
		return
	is_open = false
	visible = false
	closed.emit()


func _guard(e: InputEvent, button: Control) -> void:
	if e is InputEventMouseButton and int(clock.call()) - _opened_at < GUARD_MS:
		button.accept_event()


func _confirmed() -> void:
	close()
	_on_yes.call()


func _unhandled_input(e: InputEvent) -> void:
	if is_open and e.is_action_pressed(&"ui_cancel", false):
		close()
		get_viewport().set_input_as_handled()
