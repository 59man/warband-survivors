class_name CampaignHelp
extends Control
## The campaign's help page, over the map or the town: what the keys and the mouse do there. The controls are listed here
## and in the battle help pages only; no button or hint line elsewhere carries a key. Closes on Back, Esc or the Close button.

var _close: Button


func _init() -> void:
	theme = UiTheme.make() # top left, sized to the window in open()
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
	var body := UiTheme.label(v, text(), UiTheme.FONT)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size.x = 1100
	_close = UiTheme.button(v, "Close", Vector2(0, 48))
	_close.pressed.connect(close)


func open() -> void:
	visible = true
	top_level = true # the screen that owns it may be smaller than the window
	position = Vector2.ZERO
	size = get_viewport_rect().size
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


## Keyboard keys and the mouse only (the pad comes in phase 11), built from the InputMap so it follows the bindings.
static func text() -> String:
	var k := UiTheme.key_name
	var t := "THE MAP\n"
	t += "Arrows move between places. %s on a banner selects that army; %s on a place marches it there.\n" % [k.call(&"ui_accept"), k.call(&"ui_accept")]
	t += "Mouse: left click a banner to select the army, right click a place to march, double click a city to open it.\n"
	t += "%s clears the selection. %s opens the city at the cursor. %s ends the turn (it asks first). %s opens the menu (save, load).\n" % [k.call(&"ui_cancel"), k.call(&"map_city"), k.call(&"map_end_turn"), k.call(&"pause")]
	t += "The side panel tells about the place you point at: Next step, the ground (a battle in the open there is fought on plain, hills, forest or marsh, or across a river with crossings to fight over; a sally uses the city's ground), then headings Siege, Army, Garrison and Buildings. Hover a card or a building for its name. The top bar shows the turn, gold and income, and the Help plate.\n"
	t += "After a battle in the open the beaten army, if any troops are left, retreats to its faction's home city (or the first city it holds) and cannot march until the next turn; the winner keeps the ground.\n"
	t += "Before any battle, siege or field, the panel offers Auto-resolve: the game calculates the result instead of fighting it (even odds included).\n"
	t += "\nSIEGES\n"
	t += "An army that marches onto a walled enemy city camps before it: tents show on the map. Each turn the siege builds ladders (the more troops besiege, the faster: the panel shows the rate and when the next one is done), the city eats its food (the garrison starves when it runs out) and the besiegers lose men.\n"
	t += "Click the besieged city: the panel shows the turns of the siege, the food left and the ladders built over the ladders needed. Assault storms the walls once the ladders are ready, or at once with an army that breaks walls; End turn keeps waiting.\n"
	t += "An enemy city with no garrison and no army is taken on arrival, walled or not; one with no men and no defending army falls at the next round. An unwalled city with defenders is attacked at once. Marching the last besieging army away ends the siege and loses its ladders; the game asks first (Leave or Stay). A second army that stays keeps the siege.\n"
	t += "A besieged city of yours has Sally out: a battle in the open against the besiegers, once per turn. If you destroy them the siege ends.\n"
	t += "\nTHE TOWN\n"
	t += "Arrows choose a place on the plan. %s builds or upgrades it, %s opens the garrison and recruits, %s goes back to the map.\n" % [k.call(&"ui_accept"), k.call(&"city_panel"), k.call(&"ui_cancel")]
	t += "The garrison panel: the cards on top hire ten troops of that type for the price shown (a card that cannot be hired says why when you hover it). Under them the garrison is on the left and the army standing here on the right, one card per troop type. Click a card to move ten of that type to the other side, Shift-click to move all of them. A Promote plate under a garrison card turns ten of that type into the next type up (the price is in its tooltip; the barracks needs level 2). With the pad: arrows choose a card, %s uses it (ten at a time), %s or %s closes the panel.\n" % [k.call(&"ui_accept"), k.call(&"city_panel"), k.call(&"ui_cancel")]
	t += "\nThis help: the Help button, or %s. %s closes it." % [k.call(&"campaign_help"), k.call(&"ui_cancel")]
	return t
