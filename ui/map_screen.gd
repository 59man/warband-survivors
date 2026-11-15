class_name MapScreen
extends Control
## The campaign map: a flat map with a side panel (Total War style). Every map node is a Button, so the D-pad moves focus
## with Godot's own focus rules. Roads, city plates and army markers are drawn in _draw (under the buttons).
## It shows the faction whose turn it is (state.current), never "the player", and changes the campaign only through
## Campaign.move_army; ending the turn and opening a city are signals for the scene around it.
## A / Enter / left click: select your army, or move the selected one to the focused node (it stops at a hostile
## army or city: a battle is pending). Right click: move. B: deselect. Y / C / double click: open an own city.
## X: end the turn, after a confirm (A yes, B no). Esc / Start belong to the campaign scene (menu).

signal end_turn_pressed
signal city_opened(city: int)
## An army was moved by the person; the scene asks the campaign what comes next (a battle may be pending).
signal army_moved

const MAP_RECT := Rect2(16, 68, 930, 650)
const PANEL_RECT := Rect2(962, 68, 302, 650)
const MAP_SCALE := 0.95 # map units (1000 x 600) to pixels
const CITY_SIZE := Vector2(214, 44)
const STOP_SIZE := Vector2(40, 40)
const MARKER_H := 28.0
const MARK_FONT := 18
const GLIDE_TIME := 0.4 # seconds an army marker takes to walk its road
const ROUND := 100 # other factions' armies are shown rounded to this
const BACKDROP := Color("#14160f")
const GROUND := Color("#1c2017")
const ROAD := Color("#5e4f37")
const UNOWNED := Color("#6b6a5c")
const HINTS := "A / Enter: select army, move   B: deselect   Y / C: city   X: end turn   Esc / Start: menu   Mouse: right click moves"

var c: Campaign
var selected := -1 # army id, -1 = none
var node_buttons: Array[Button] = []
var confirm_open := false

var _focus_node := -1
var _locked := false
var _glide := { } # army id to the marker's centre while it walks
var _bar_faction: Label
var _bar_info: Label
var _title: Label
var _sub: Label
var _body: Label
var _actions: Label
var _msg: Label
var _open_city: Button
var _confirm: Control
var _yes: Button


## Show a campaign for the faction whose turn it is. Focus goes to that faction's home node.
func open(camp: Campaign) -> void:
	c = camp
	if node_buttons.is_empty():
		_build()
	selected = -1
	_glide.clear()
	_msg.text = ""
	_close_confirm()
	lock(false)
	refresh()
	_focus_node = c.state.factions[c.state.current].home
	node_buttons[_focus_node].grab_focus()
	_update_panel()


## Redraw everything from the campaign state.
func refresh() -> void:
	if selected >= 0:
		var i := c.army_index(selected)
		if i < 0 or c.state.armies[i].faction != c.state.current:
			selected = -1
	var f: Dictionary = c.state.factions[c.state.current]
	var info: Dictionary = GameData.FACTIONS[f.key]
	_bar_faction.text = info.name
	_bar_faction.add_theme_color_override("font_color", info.colour.lightened(0.35))
	_bar_info.text = "Turn %d     Gold %d (+%d per turn)" % [
		c.state.turn,
		f.gold,
		c.income(c.state.current),
	]
	queue_redraw()
	_update_panel()


func bar_text() -> String:
	return _bar_faction.text + "   " + _bar_info.text


## A line under the panel's actions, cleared when focus moves (and by open()).
func say(text: String) -> void:
	_msg.text = text


## Stops the map taking input (a menu or panel is on top). Unlocking puts the focus back on the node it was on.
func lock(on: bool) -> void:
	_locked = on
	for b in node_buttons:
		b.focus_mode = Control.FOCUS_NONE if on else Control.FOCUS_ALL
	if not on and _focus_node >= 0 and is_inside_tree():
		node_buttons[_focus_node].grab_focus()


## What an army's marker says: exact for the faction whose turn it is, rounded ("about 700") for the others.
func marker_text(army_id: int) -> String:
	var a: Dictionary = c.state.armies[c.army_index(army_id)]
	var n := _count(a.units)
	if a.faction == c.state.current:
		return str(n)
	return "about %d" % _rough(n)

# ---- building ----


func _build() -> void:
	theme = UiTheme.make()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bar := HBoxContainer.new()
	bar.position = Vector2(16, 12)
	bar.custom_minimum_size = Vector2(1248, 44)
	bar.size = bar.custom_minimum_size
	add_child(bar)
	_bar_faction = UiTheme.label(bar, "", UiTheme.TITLE)
	_bar_faction.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bar_info = UiTheme.label(bar, "", 22)
	var nodes: Array = CampaignData.MAP.nodes
	for i in nodes.size():
		var is_city: bool = nodes[i].city != ""
		var b := Button.new()
		b.text = nodes[i].city
		b.custom_minimum_size = CITY_SIZE if is_city else STOP_SIZE
		b.size = b.custom_minimum_size
		b.position = _pos(i) - b.size / 2
		for s in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			b.add_theme_stylebox_override(s, StyleBoxEmpty.new()) # the plate is drawn in _draw; only focus shows
		b.pressed.connect(_activate.bind(i))
		b.focus_entered.connect(_on_focus.bind(i))
		b.gui_input.connect(_node_input.bind(i))
		add_child(b)
		node_buttons.append(b)
	_build_panel()
	_build_confirm()
	var hint := UiTheme.label(self, HINTS, MARK_FONT, UiTheme.DIM)
	hint.position = Vector2(16, 734)


func _build_panel() -> void:
	var p := PanelContainer.new()
	p.position = PANEL_RECT.position
	p.custom_minimum_size = PANEL_RECT.size
	p.size = PANEL_RECT.size
	add_child(p)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	p.add_child(box)
	_title = UiTheme.label(box, "", UiTheme.TITLE, UiTheme.GOLD)
	_sub = UiTheme.label(box, "")
	_body = _wrapped(box, UiTheme.TEXT)
	_actions = _wrapped(box, UiTheme.GOLD)
	_msg = _wrapped(box, Color("#e08a6a"))
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(spacer)
	_open_city = _panel_button(
		box,
		"Open city (Y)",
		func() -> void:
			_open(_focus_node),
	)
	_panel_button(box, "End turn (X)", _ask_end_turn)


func _wrapped(parent: Node, colour: Color) -> Label:
	var l := UiTheme.label(parent, "", UiTheme.FONT, colour)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 270
	return l


## Mouse convenience: the same actions are on Y and X, so these never take focus away from the map.
func _panel_button(parent: Node, text: String, action: Callable) -> Button:
	var b := UiTheme.button(parent, text, Vector2(0, 48))
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(action)
	return b


func _build_confirm() -> void:
	_confirm = ColorRect.new()
	(_confirm as ColorRect).color = Color(0, 0, 0, 0.6)
	_confirm.set_anchors_preset(Control.PRESET_FULL_RECT)
	_confirm.visible = false
	add_child(_confirm)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	_confirm.add_child(centre)
	var p := PanelContainer.new()
	centre.add_child(p)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	p.add_child(box)
	var t := UiTheme.label(box, "End turn?", UiTheme.TITLE, UiTheme.GOLD)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	box.add_child(row)
	_yes = UiTheme.button(row, "Yes (A)", Vector2(170, 52))
	_yes.pressed.connect(_confirmed)
	var no := UiTheme.button(row, "No (B)", Vector2(170, 52))
	no.pressed.connect(_close_confirm)

# ---- input ----


func _unhandled_input(e: InputEvent) -> void:
	if c == null or not is_visible_in_tree():
		return
	if confirm_open:
		if e.is_action_pressed(&"ui_cancel", false):
			_close_confirm()
			get_viewport().set_input_as_handled()
		return
	if _locked:
		return
	if e.is_action_pressed(&"map_end_turn", false):
		_ask_end_turn()
	elif e.is_action_pressed(&"map_city", false):
		_open(_focus_node)
	elif e.is_action_pressed(&"ui_cancel", false) and not e.is_action_pressed(&"pause", false):
		selected = -1
		refresh()
	else:
		return
	get_viewport().set_input_as_handled()


func _node_input(e: InputEvent, n: int) -> void:
	if not e is InputEventMouseButton or not e.pressed:
		return
	if e.button_index == MOUSE_BUTTON_RIGHT:
		_move_selected(n)
	elif e.button_index == MOUSE_BUTTON_LEFT and e.double_click:
		_open(n)


func _on_focus(n: int) -> void:
	_focus_node = n
	_msg.text = ""
	queue_redraw()
	_update_panel()


func _activate(n: int) -> void:
	_msg.text = ""
	var own := _own_army_at(n)
	if own >= 0:
		selected = own
	elif selected >= 0:
		_move_selected(n)
	refresh()


func _move_selected(n: int) -> void:
	if selected < 0 or c == null or not c.state.pending_battle.is_empty():
		return
	var a: Dictionary = c.state.armies[c.army_index(selected)]
	if n == a.node:
		return
	if a.moves_left <= 0:
		_msg.text = "This army has no moves left this turn."
		return
	var steps := c.path(a.node, n)
	if steps.is_empty():
		_msg.text = "No road leads there."
		return
	c.move_army(selected, n)
	_glide_along(selected, steps, a.node)
	refresh()
	army_moved.emit()


func _open(n: int) -> void:
	var city := c.state.city_at(n) if n >= 0 else -1
	if city >= 0 and c.state.cities[city].owner == c.state.current:
		city_opened.emit(city)


func _ask_end_turn() -> void:
	confirm_open = true
	lock(true)
	_confirm.visible = true
	_yes.grab_focus()


func _close_confirm() -> void:
	if not confirm_open:
		return
	confirm_open = false
	_confirm.visible = false
	lock(false)


func _confirmed() -> void:
	_close_confirm()
	end_turn_pressed.emit()

# ---- the markers' walk ----


func _glide_along(id: int, steps: Array[int], last: int) -> void:
	var pts: Array[Vector2] = []
	for s in steps:
		pts.append(_pos(s))
		if s == last:
			break
	if pts.size() < 2:
		return
	_glide[id] = pts[0]
	var tw := create_tween()
	tw.tween_method(
		func(t: float) -> void:
			var i := mini(floori(t), pts.size() - 2)
			_glide[id] = pts[i].lerp(pts[i + 1], t - i)
			queue_redraw(),
		0.0,
		float(pts.size() - 1),
		GLIDE_TIME,
	)
	tw.finished.connect(
		func() -> void:
			_glide.erase(id)
			queue_redraw(),
	)

# ---- drawing ----


func _draw() -> void:
	if c == null:
		return
	draw_rect(Rect2(Vector2.ZERO, size), BACKDROP)
	draw_rect(MAP_RECT, GROUND)
	draw_rect(MAP_RECT, Color("#3a3e2d"), false, 2.0)
	for r: Array in CampaignData.MAP.roads:
		draw_line(_pos(r[0]), _pos(r[1]), ROAD, 6.0, true)
	_draw_path()
	var nodes: Array = CampaignData.MAP.nodes
	for i in nodes.size():
		var city := c.state.city_at(i)
		if city < 0:
			draw_circle(_pos(i), 9.0, ROAD.lightened(0.15))
			continue
		var col := _colour(c.state.cities[city].owner)
		var r := Rect2(_pos(i) - CITY_SIZE / 2, CITY_SIZE)
		draw_style_box(UiTheme.box(col.darkened(0.45), col.lightened(0.2), 3), r)
	var font := get_theme_default_font()
	for i in nodes.size():
		var ids := c.state.armies_at(i)
		for k in ids.size():
			_draw_marker(font, ids[k], k)


func _draw_path() -> void:
	if selected < 0 or _focus_node < 0:
		return
	var a: Dictionary = c.state.armies[c.army_index(selected)]
	if a.node == _focus_node:
		return
	var steps := c.path(a.node, _focus_node)
	if steps.size() < 2:
		return
	var reach := PackedVector2Array()
	var rest := PackedVector2Array()
	for k in steps.size():
		if k <= a.moves_left:
			reach.append(_pos(steps[k]))
		if k >= a.moves_left:
			rest.append(_pos(steps[k]))
	if reach.size() > 1:
		draw_polyline(reach, UiTheme.GOLD, 7.0, true)
	if rest.size() > 1:
		draw_polyline(rest, UiTheme.GOLD.darkened(0.45), 5.0, true)


func _draw_marker(font: Font, id: int, slot: int) -> void:
	var a: Dictionary = c.state.armies[c.army_index(id)]
	var text := marker_text(id)
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, MARK_FONT).x + 18.0
	var centre: Vector2 = _glide.get(id, _pos(a.node))
	var half := (CITY_SIZE.y if c.state.city_at(a.node) >= 0 else STOP_SIZE.y) / 2.0
	var top := centre.y - half - 4.0 - (slot + 1) * MARKER_H - slot * 3.0
	var r := Rect2(centre.x - w / 2.0, top, w, MARKER_H)
	var col := _colour(a.faction)
	var spent: bool = a.faction == c.state.current and a.moves_left <= 0
	var border := UiTheme.GOLD if id == selected else col.lightened(0.4)
	draw_style_box(
		UiTheme.box(col.darkened(0.5) if spent else col, border, 3 if id == selected else 2),
		r,
	)
	var y := r.position.y + (MARKER_H - font.get_height(MARK_FONT)) / 2.0 + font.get_ascent(
		MARK_FONT
	)
	draw_string(
		font,
		Vector2(r.position.x, y),
		text,
		HORIZONTAL_ALIGNMENT_CENTER,
		w,
		MARK_FONT,
		Color.WHITE,
	)

# ---- the side panel ----


func _update_panel() -> void:
	if c == null or _title == null:
		return
	var n := _focus_node
	if n < 0:
		return
	var city := c.state.city_at(n)
	var me := c.state.current
	var lines: Array[String] = []
	if city >= 0:
		var ct: Dictionary = c.state.cities[city]
		_title.text = CampaignData.MAP.nodes[n].city
		_sub.text = _faction_name(ct.owner)
		_sub.add_theme_color_override("font_color", _colour(ct.owner).lightened(0.4))
		var parts: Array[String] = []
		for key: String in CampaignData.BUILDINGS:
			parts.append("%s %d" % [CampaignData.BUILDINGS[key].name, ct.buildings.get(key, 0)])
		lines.append("Buildings: " + ", ".join(parts))
		if not ct.building.is_empty():
			lines.append(
				"Building: %s, %d turns left"
				% [CampaignData.BUILDINGS[ct.building.key].name, ct.building.turns_left],
			)
		var g := _count(ct.garrison)
		lines.append("Garrison: " + (str(g) if ct.owner == me else "about %d" % _rough(g)))
	else:
		_title.text = "Road"
		_sub.text = ""
	_sub.visible = _sub.text != ""
	for id in c.state.armies_at(n):
		var a: Dictionary = c.state.armies[c.army_index(id)]
		var hero: String = (" and " + GameData.UNITS[a.hero].name) if a.hero != "" else ""
		lines.append("%s army: %s troops%s" % [_faction_name(a.faction), marker_text(id), hero])
	if selected >= 0:
		lines.append("")
		lines.append(_selected_text())
	_body.text = "\n".join(lines)
	_actions.text = "\n".join(_action_lines(n, city))
	_open_city.visible = city >= 0 and c.state.cities[city].owner == me


func _selected_text() -> String:
	var a: Dictionary = c.state.armies[c.army_index(selected)]
	var parts: Array[String] = []
	for key: String in a.units:
		parts.append("%s %d" % [GameData.UNITS[key].name, a.units[key]])
	var hero: String = (GameData.UNITS[a.hero].name + ", ") if a.hero != "" else ""
	return "Selected army: %s%s.\nMoves left: %d of %d." % [
		hero,
		", ".join(parts),
		a.moves_left,
		CampaignData.ARMY_MOVES,
	]


func _action_lines(n: int, city: int) -> Array[String]:
	var out: Array[String] = []
	var own := _own_army_at(n)
	if own >= 0 and own != selected:
		out.append("A: select this army")
	elif selected >= 0 and own < 0:
		var a: Dictionary = c.state.armies[c.army_index(selected)]
		var steps := c.path(a.node, n)
		if a.node == n or steps.is_empty():
			pass
		elif a.moves_left <= 0:
			out.append("No moves left this turn")
		else:
			var turns := 1 + ceili(
				maxf(0.0, steps.size() - 1 - a.moves_left) / CampaignData.ARMY_MOVES
			)
			out.append(
				"A: %s (%d steps, %s)"
				% [
					"attack" if _hostile(n, city) else "move here",
					steps.size() - 1,
					"this turn" if turns == 1 else "%d turns" % turns,
				],
			)
	if city >= 0 and c.state.cities[city].owner == c.state.current:
		out.append("Y: open the city")
	if selected >= 0:
		out.append("B: deselect")
	out.append("X: end turn")
	return out

# ---- helpers ----


func _hostile(n: int, city: int) -> bool:
	if (
		city >= 0 and c.state.cities[city].owner >= 0
		and c.state.cities[city].owner != c.state.current
	):
		return true
	for id in c.state.armies_at(n):
		if c.state.armies[c.army_index(id)].faction != c.state.current:
			return true
	return false


func _own_army_at(n: int) -> int:
	for id in c.state.armies_at(n):
		if c.state.armies[c.army_index(id)].faction == c.state.current:
			return id
	return -1


func _pos(n: int) -> Vector2:
	var offset := Vector2(0, (MAP_RECT.size.y - 600.0 * MAP_SCALE) / 2.0)
	return MAP_RECT.position + offset + CampaignData.MAP.nodes[n].pos * MAP_SCALE


func _colour(faction: int) -> Color:
	return UNOWNED if faction < 0 else GameData.FACTIONS[c.state.factions[faction].key].colour


func _faction_name(faction: int) -> String:
	return "Unclaimed" if faction < 0 else GameData.FACTIONS[c.state.factions[faction].key].name


func _count(units: Dictionary) -> int:
	var n := 0
	for k in units:
		n += units[k]
	return n


func _rough(n: int) -> int:
	return maxi(ROUND, roundi(n / float(ROUND)) * ROUND)
