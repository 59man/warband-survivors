class_name Controls
extends RefCounted
## The InputMap, built in code (one place). Keys are physical, so WASD and 1 to 4 stay where they are on any layout.
## Gamepad: SDL3 names, A/B/X/Y by position. Devices are told apart by event type, never by device id (4.7).
## Actions: move_*, select_1..4, hold, follow, charge, halt, ability, mode, pause, confirm, reroll, cam_left/right (Q E and
## right stick x), cam_in/out (right stick y).

const DEADZONE := 0.3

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
	_act("select_1", [KEY_1], [JOY_BUTTON_DPAD_LEFT])
	_act("select_2", [KEY_2], [JOY_BUTTON_DPAD_UP])
	_act("select_3", [KEY_3], [JOY_BUTTON_DPAD_RIGHT])
	_act("select_4", [KEY_4], [JOY_BUTTON_DPAD_DOWN])
	_act("hold", [KEY_F1], [JOY_BUTTON_RIGHT_SHOULDER])
	_act("follow", [KEY_F2], [JOY_BUTTON_LEFT_SHOULDER])
	_act("charge", [KEY_F3], [], JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_act("halt", [KEY_F4], [], JOY_AXIS_TRIGGER_LEFT, 1.0)
	_act("ability", [KEY_SPACE], [JOY_BUTTON_A])
	_act("mode", [KEY_TAB], [JOY_BUTTON_RIGHT_STICK])
	_act("pause", [KEY_ESCAPE], [JOY_BUTTON_START])
	_act("confirm", [KEY_ENTER, KEY_KP_ENTER], [JOY_BUTTON_A])
	_act("reroll", [KEY_R], [JOY_BUTTON_Y])


static func _act(name: StringName, keys: Array, buttons: Array = [], axis := -1, value := 0.0) -> void:
	InputMap.add_action(name, DEADZONE)
	for k: Key in keys:
		var e := InputEventKey.new()
		e.physical_keycode = k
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
