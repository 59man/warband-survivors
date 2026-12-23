class_name RealmRibbon
extends ScrollContainer
## The strip down the left edge of the campaign map: the current faction's armies (their heroes), then its towns. A click
## picks one, a double click opens a town. Above them the battles he can start this turn, with the odds. It only reads the campaign (owner 2026-12-22).

signal army_picked(id: int)
signal city_picked(city: int, open: bool)
signal battle_picked(option: Dictionary) # an entry of Campaign.battle_options

const WIDTH := 250.0 # "1200 v ~1300, win 100%" beside the picture
const ROW_H := 50.0

var _list: VBoxContainer


func _init() -> void:
	theme = UiTheme.make()
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	mouse_filter = Control.MOUSE_FILTER_IGNORE # the map takes the clicks beside the rows
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list.add_theme_constant_override("separation", 4)
	add_child(_list)


func show_realm(c: Campaign, selected: int) -> void:
	for n in _list.get_children():
		_list.remove_child(n)
		n.queue_free()
	var me := c.state.current
	var battles := c.battle_options()
	for i in battles.size():
		var o: Dictionary = battles[i]
		var state := "%d v ~%d, win %d%%" % [o.men[0], ArmyPanel.rough(o.men[1]), roundi(o.forecast.win * 100.0)] # the question's own number
		var b := _row("Battle%d" % i, null, "sword", c.option_name(o), state, false, UiTheme.DIM if o.forecast.win >= 0.5 else UiTheme.BAR_WARN)
		b.pressed.connect(func() -> void: battle_picked.emit(o))
	for a: Dictionary in c.state.armies:
		if a.faction != me:
			continue
		var id: int = a.id
		var type := String((a.get("champion", { }) as Dictionary).get("type", a.hero))
		var hurt := int((a.get("champion", { }) as Dictionary).get("wounded", 0))
		var moves := 0 if hurt > 0 else floori(a.points) # as the hero card counts them
		var state := "%d moves" % moves if moves > 0 else "no moves left"
		if hurt > 0:
			state = "wounded %d" % hurt
		elif c.can_march_on(id):
			state = "waits to march on"
		elif (a.get("camp", { }) as Dictionary).get("encamped", false):
			state = "encamped"
		var b := _row("Army%d" % id, UnitCard.portrait_of(type), "banner", c.army_name(id), state, id == selected)
		b.pressed.connect(func() -> void: army_picked.emit(id))
	for i in c.state.cities.size():
		var ct: Dictionary = c.state.cities[i]
		if ct.owner != me:
			continue
		var state := "building, %s" % UiTheme.turns(ct.building.turns_left) if not ct.building.is_empty() else "builds nothing"
		var ink := UiTheme.DIM
		if not ct.siege.is_empty() or c.foe_near(i) >= 0:
			state = "under siege" if not ct.siege.is_empty() else "a foe stands by"
			ink = UiTheme.BAR_WARN
		var b := _row("City%d" % i, null, "town", c.map().nodes[ct.node].city, state, false, ink)
		b.gui_input.connect(
			func(e: InputEvent) -> void:
				if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
					city_picked.emit(i, e.double_click)
		)


func _row(id: String, picture: Texture2D, icon: String, title: String, state: String, on: bool, ink := UiTheme.DIM) -> Button:
	var b := Button.new()
	b.name = id
	b.custom_minimum_size = Vector2(WIDTH - 12.0, ROW_H)
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = "%s: %s" % [title, state]
	b.add_theme_stylebox_override("normal", UiTheme.box(Color(UiTheme.PANEL, 0.88), UiTheme.GOLD if on else UiTheme.INK_DIM, 2 if on else 1))
	b.add_theme_stylebox_override("hover", UiTheme.box(UiTheme.PANEL, UiTheme.GOLD, 1))
	b.add_theme_stylebox_override("pressed", UiTheme.box(UiTheme.PANEL, UiTheme.GOLD, 2))
	_list.add_child(b)
	var face: Control
	if picture != null:
		var t := TextureRect.new()
		t.texture = picture
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		face = t
	else:
		face = Ink.Symbol.new(icon, UiTheme.TEXT, ROW_H - 14.0)
	face.position = Vector2(5.0, 5.0)
	face.size = Vector2.ONE * (ROW_H - 10.0)
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(face)
	for line: Array in [[title, 18, UiTheme.TEXT, 1.0], [state, 18, ink, 23.0]]:
		var l := UiTheme.label(b, line[0], line[1], line[2])
		l.position = Vector2(ROW_H + 2.0, line[3])
		l.clip_text = true # before the size: a label is never narrower than text it does not clip
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.size = Vector2(WIDTH - 12.0 - ROW_H - 6.0, 24.0)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b
