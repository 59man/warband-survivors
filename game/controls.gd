class_name Controls
extends RefCounted
## The InputMap, built in code (one place). Keys are physical, so WASD and 1 to 4 stay where they are on any layout.
## Gamepad: SDL3 names, A/B/X/Y by position. Devices are told apart by event type, never by device id (4.7).
## Back / leave: Esc (continues from the pause panel, leaves from the result panel) and pad B; Enter only presses the focused button.
## Actions: move_*, select_1..9 (keys 1..9; the D-pad also takes 1..4), group_set_1..9 (Ctrl + 1..9, keyboard only), pick (X), pick_add (Y), clear_pick (B), hold, follow, charge, halt, ability (G, A), ability_2 (H, the second hero ability; keyboard only), show_range (hold Space, keyboard only), mode, pause, leave, reroll, cam_left/right (Q E and
## right stick x), cam_in/out (right stick y).
## shape_<key> (F5 to F10: line, shield wall, loose, hollow square, ring, wedge; keyboard only).
## split (F11: the selected control group by subclass; keyboard only).
## run (F12: the selected regiments run or walk; keyboard only). Mouse, no action: right click orders (move, attack, aim), double right click runs.
## help_next / help_prev (Tab, Shift+Tab, RB, LB): turn the help pages while paused.
## Campaign map: map_city (Y, C), map_end_turn (X, key X). A / B / D-pad come from Godot's own ui_accept, ui_cancel,
## ui_left/right/up/down (A and B are added here); pause (Start, Esc) opens the campaign menu too.
## City screen: city_panel (X, key X) opens the garrison and recruit panel; B / Esc / Start close it, then the screen.

const DEADZONE := 0.3
const GROUP_SLOTS := 9 # control groups: key N selects group N, Ctrl+N saves the selection as group N
const SELECT: Array[StringName] = [
	&"select_1",
	&"select_2",
	&"select_3",
	&"select_4",
	&"select_5",
	&"select_6",
	&"select_7",
	&"select_8",
	&"select_9",
]
const GROUP_SET: Array[StringName] = [
	&"group_set_1",
	&"group_set_2",
	&"group_set_3",
	&"group_set_4",
	&"group_set_5",
	&"group_set_6",
	&"group_set_7",
	&"group_set_8",
	&"group_set_9",
]


## The action that sets formation shape `key` of GameData.SHAPES on the selection.
static func shape_action(key: String) -> StringName:
	return StringName("shape_" + key)


## The key of the `i`-th shape of GameData.SHAPES: F5, F6, F7 ... F10 (the help page names it from here too).
static func shape_keycode(i: int) -> Key:
	return (KEY_F5 + i) as Key


static func ensure() -> void:
	if InputMap.has_action(&"move_left"):
		return
	_act("move_left", [KEY_A, KEY_LEFT], [], JOY_AXIS_LEFT_X, -1.0)
	_act("move_right", [KEY_D, KEY_RIGHT], [], JOY_AXIS_LEFT_X, 1.0)
	_act("move_up", [KEY_W, KEY_UP], [], JOY_AXIS_LEFT_Y, -1.0)
	_act("move_down", [KEY_S, KEY_DOWN], [], JOY_AXIS_LEFT_Y, 1.0)
	_act("cam_left", [KEY_Q], [], JOY_AXIS_RIGHT_X, -1.0)
	_act("cam_right", [KEY_E], [], JOY_AXIS_RIGHT_X, 1.0)
	_act("cam_in", [], [], JOY_AXIS_RIGHT_Y, -1.0)
	_act("cam_out", [], [], JOY_AXIS_RIGHT_Y, 1.0)
	var pads := [
		JOY_BUTTON_DPAD_LEFT,
		JOY_BUTTON_DPAD_UP,
		JOY_BUTTON_DPAD_RIGHT,
		JOY_BUTTON_DPAD_DOWN,
	]
	for i in SELECT.size():
		_act(SELECT[i], [KEY_1 + i], [pads[i]] if i < pads.size() else [])
		_act(GROUP_SET[i], [KEY_1 + i], [], -1, 0.0, true) # keyboard only until phase 11
	# the mouse does its own picking in Battle (left click, shift, drag); these are the gamepad's
	_act("pick", [], [JOY_BUTTON_X]) # tap: the band at the crosshair; hold and move the camera: a box
	_act("pick_add", [], [JOY_BUTTON_Y])
	_act("clear_pick", [], [JOY_BUTTON_B])
	_act("hold", [KEY_F1], [JOY_BUTTON_RIGHT_SHOULDER])
	_act("follow", [KEY_F2], [JOY_BUTTON_LEFT_SHOULDER])
	_act("charge", [KEY_F3], [], JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_act("halt", [KEY_F4], [], JOY_AXIS_TRIGGER_LEFT, 1.0)
	var i := 0 # one action per GameData.SHAPES key; keyboard only until phase 11
	for k: String in GameData.SHAPES:
		_act(shape_action(k), [shape_keycode(i)])
		i += 1
	_act("split", [KEY_F11]) # splits the selected group by subclass; keyboard only until phase 11
	_act("run", [KEY_F12]) # phase E Task 8: toggles run / walk of the selected regiments; keyboard only until phase 11
	_act("ability", [KEY_G], [JOY_BUTTON_A]) # the war cry; Space moved to show_range (owner, 2026-11-16)
	_act("ability_2", [KEY_H]) # the second hero ability; keyboard only until phase 11 (phase D2 fix round)
	_act("hero_auto", [KEY_J]) # the Captain fights by himself, on and off
	_act("show_range", [KEY_SPACE]) # held: draws the ranges on the ground; keyboard only until phase 11
	_act("mode", [KEY_TAB], [JOY_BUTTON_RIGHT_STICK])
	_act("pause", [KEY_ESCAPE], [JOY_BUTTON_START])
	_act("tactical_pause", [KEY_P]) # freezes the battle clock; orders, selection and the camera still work. Keyboard and mouse only until phase 11
	_act("fast", [KEY_T]) # toggles 2x speed; keyboard only until phase 11
	_act("leave", [], [JOY_BUTTON_B]) # no key: Enter never goes back (owner, 2026-11-15); on the keyboard Esc leaves the result panel and the Leave button of the pause panel takes Enter / A when focused. Not pad A: A is the war cry
	# help pages, only read while paused (Tab is the mode switch and LB / RB the orders otherwise); Shift+Tab also
	# matches help_next in Battle, which checks the shift itself
	_act("help_next", [KEY_TAB], [JOY_BUTTON_RIGHT_SHOULDER])
	_act("help_prev", [KEY_TAB], [JOY_BUTTON_LEFT_SHOULDER])
	_act("reroll", [KEY_R], [JOY_BUTTON_Y])
	_act("map_range", [KEY_R]) # how far the selected army can go this turn, on and off
	_act("map_city", [KEY_C], [JOY_BUTTON_Y])
	_act("map_end_turn", [KEY_X], [JOY_BUTTON_X])
	_act("city_panel", [KEY_X], [JOY_BUTTON_X])
	_act("campaign_help", [KEY_H]) # keyboard and mouse only for now: the pad path comes in phase 11
	# Godot's own menu actions: A accepts and B cancels (the default map has no gamepad button for these here)
	_pad_button(&"ui_accept", JOY_BUTTON_A)
	_pad_button(&"ui_cancel", JOY_BUTTON_B)


static func _pad_button(action: StringName, button: JoyButton) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = button
	if not InputMap.action_has_event(action, e):
		InputMap.action_add_event(action, e)


static func _act(
	name: StringName,
	keys: Array,
	buttons: Array = [],
	axis := -1,
	value := 0.0,
	ctrl := false,
) -> void:
	InputMap.add_action(name, DEADZONE)
	for k: Key in keys:
		var e := InputEventKey.new()
		e.physical_keycode = k
		e.ctrl_pressed = ctrl
		InputMap.action_add_event(name, e)
	for b: JoyButton in buttons:
		var e := InputEventJoypadButton.new()
		e.button_index = b
		InputMap.action_add_event(name, e)
	if axis >= 0:
		var e := InputEventJoypadMotion.new()
		e.axis = axis as JoyAxis
		e.axis_value = value
		InputMap.action_add_event(name, e)
