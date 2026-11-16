class_name CampaignHelp
extends Control
## The campaign's help page, over the map or the town: what the keys and the mouse do there. The controls are listed here
## and in the battle help pages only; no button or hint line elsewhere carries a key. Closes on Back, Esc or the Close button.

var _close: Button


func _init() -> void:
	theme = UiTheme.make()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT) # a ColorRect stops the mouse by default
	add_child(dim)
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(centre)
	var p := PanelContainer.new()
	centre.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	UiTheme.heading(v, "Help: the map and the towns")
	UiTheme.label(v, text(), UiTheme.FONT)
	_close = UiTheme.button(v, "Close", Vector2(0, 48))
	_close.pressed.connect(close)


func open() -> void:
	visible = true
	_close.grab_focus()


func close() -> void:
	visible = false


## While open it takes every key press, so the screen below never reacts to one.
func _unhandled_input(e: InputEvent) -> void:
	if not visible:
		return
	if e.is_action_pressed(&"ui_cancel", false) or e.is_action_pressed(&"pause", false) or e.is_action_pressed(&"campaign_help", false):
		close()
	if e is InputEventKey or e is InputEventJoypadButton:
		get_viewport().set_input_as_handled()


## Built from the InputMap (`UiTheme.hint`), so it follows the bindings.
static func text() -> String:
	var h := UiTheme.hint
	var t := "THE MAP\n"
	t += "Arrows / D-pad (or the mouse) move between places. %s on a banner selects that army; %s on a place marches it there.\n" % [h.call(&"ui_accept"), h.call(&"ui_accept")]
	t += "Mouse: left click a banner to select the army, right click a place to march, double click a city to open it.\n"
	t += "%s clears the selection. %s opens the city at the cursor. %s ends the turn (it asks first). %s opens the menu (save, load).\n" % [h.call(&"ui_cancel"), h.call(&"map_city"), h.call(&"map_end_turn"), h.call(&"pause")]
	t += "\nTHE TOWN\n"
	t += "Arrows / D-pad choose a place on the plan. %s builds or upgrades it, %s opens the garrison and recruits, %s goes back to the map.\n" % [h.call(&"ui_accept"), h.call(&"city_panel"), h.call(&"ui_cancel")]
	t += "In the garrison panel: arrows choose a unit, %s recruits it, %s or %s closes the panel.\n" % [h.call(&"ui_accept"), h.call(&"city_panel"), h.call(&"ui_cancel")]
	t += "\nThis help: the Help button, or %s on the keyboard. %s closes it." % [h.call(&"campaign_help"), h.call(&"ui_cancel")]
	return t
