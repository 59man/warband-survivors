class_name CityScreen
extends Control
## The city screen: the town as an inked plan on stained parchment (ui/ink.gd; the same look as the campaign map). The
## fixed layout from CityLayouts is drawn in ink: walls, gate and towers (dashed before they are built), the keep and
## every building by kind and level (Ink.building), scenery houses. Each building of the faction is
## a Button on the plan (it draws nothing but its name and level; the focused place gets a red ink outline), so the D-pad moves between places with Godot's focus; the focused place shows its row at the
## side: level, the next level's cost and turns or the reason it cannot be built, the build in progress. A on a place
## builds its next level (a place that cannot be built is disabled but still takes the cursor, so its reason can be read).
## X opens the panel: recruiting, the garrison, moving troops between the garrison and the own army standing here,
## promotion. B / Esc / Start closes the panel, then the screen (signal `closed`; the scene around it hides it).
## It changes the campaign only through Campaign's city actions. The scene calls MapScreen.refresh() on `closed`.

signal closed

const PLAN_RECT := Rect2(16, 68, 800, 640) # the walls of any layout fit in it, at plan_scale
const SIDE_RECT := Rect2(832, 68, 432, 640)
const MAX_SCALE := 10.0 # pixels per metre; a bigger city is drawn smaller (plan_scale)
const PLAN_MARGIN := 30.0 # the burnt edge of the parchment: the walls stay inside it
const PLACE_SIZE := Vector2(150, 96)
const LABEL_H := 48.0 # the band at the bottom of a place that holds its name and level
const NAME_FONT := 18
const BACKDROP := Color("#14160f")
const UNOWNED := Color("#6b6a5c")
const WALL_FILL := Color("#8f7a55") # stone on the plan: a little darker than the paper

var c: Campaign
var city := -1
var panel_open := false

var _places := { } # building key to its Button on the plan
var _rows := { } # building key to its Label at the side
var _focus_key := ""
var _scale := MAX_SCALE # pixels per metre of the open city's plan
var _metres := { } # building key to the layout rect (metres) its place stands for
var _seed := 0
var _ink: Control # the plan's ink: walls, buildings (redrawn on refresh)
var _top: Control # the red focus outline (redrawn when focus moves)
var _back: Button
var _bar_name: Label
var _bar_gold: Label
var _summary: Label
var _msg: Label
var _troops: Button
var _panel: Control
var _panel_box: VBoxContainer
var _panel_gold: Label
var _panel_msg: Label
var _recruit := { } # unit key to Button
var _gar_label := { }
var _army_label := { }
var _to_army := { }
var _to_garrison := { }
var _promote := { }


## Show city `idx` of campaign `camp`. Focus goes to the keep.
func open(camp: Campaign, idx: int) -> void:
	c = camp
	city = idx
	panel_open = false
	_build()
	_focus_key = "keep"
	refresh()
	_places[_focus_key].grab_focus()


## Redraw everything from the campaign state.
func refresh() -> void:
	var ct: Dictionary = c.state.cities[city]
	_bar_name.text = "%s  (%s)" % [CampaignData.MAP.nodes[ct.node].city, ct.size]
	_bar_gold.text = "Gold %d" % _gold()
	for key: String in _places:
		var level: int = ct.buildings.get(key, 0)
		var b: Button = _places[key]
		b.text = "%s\nLevel %d%s" % [
			CampaignData.BUILDINGS[key].name,
			level,
			" > %d" % (level + 1) if ct.building.get("key", "") == key else "",
		]
		b.disabled = c.can_build(city, key) != ""
		_rows[key].text = row_text(key)
		_rows[key].add_theme_color_override(
			"font_color",
			UiTheme.BLOOD if key == _focus_key else UiTheme.INK,
		)
	var garrison := _count(ct.garrison)
	var army := _army_here()
	_summary.text = "Garrison: %d" % garrison + (
		"" if army < 0 else "     Army here: %d" % _count(c.state.armies[c.army_index(army)].units)
	)
	if _ink != null:
		_ink.queue_redraw()
		_top.queue_redraw()
	if panel_open:
		_update_panel()


## The text of a building's row: name and level, then the next level (cost, turns) with the reason it cannot be started,
## or the build in progress with turns left.
func row_text(key: String) -> String:
	var info: Dictionary = CampaignData.BUILDINGS[key]
	var ct: Dictionary = c.state.cities[city]
	var level: int = ct.buildings.get(key, 0)
	var head := "%s   level %d of %d" % [info.name, level, info.levels.size()]
	if key == "wall" and ct.gate_hp < info.gate_hp[level]:
		head += "\nGate %d / %d, repairs %d per turn" % [
			ceili(ct.gate_hp),
			int(info.gate_hp[level]),
			int(CampaignData.GATE_REPAIR),
		]
	if ct.building.get("key", "") == key:
		return head + "\nBuilding: " + _turns(ct.building.turns_left)
	if level >= info.levels.size():
		return head + "\nHighest level"
	var step: Dictionary = info.levels[level]
	var reason := c.can_build(city, key)
	return head + "\nNext: %d g, %s - %s" % [
		step.cost,
		_turns(step.turns),
		"%s builds it" % UiTheme.hint(&"ui_accept") if reason == "" else reason,
	]


## The building key of the place that has the cursor, "" if none.
func focused_key() -> String:
	return _focus_key


func build_button(key: String) -> Button:
	return _places.get(key)


## The back button at the side (Esc, B).
func back_button() -> Button:
	return _back


## The rects (screen pixels) the red ink outline is drawn around: the focused place, and for the wall and towers also
## the gate and the tower blocks they stand for. Empty when no place has the cursor.
func focus_outlines() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if not _places.has(_focus_key):
		return out
	var b: Button = _places[_focus_key]
	out.append(Rect2(b.position, b.size).grow(3.0))
	var layout: Dictionary = CityLayouts.BY_SIZE[c.state.cities[city].size]
	if _focus_key == "wall":
		out.append(_px(layout.gate).grow(4.0))
	elif _focus_key == "towers":
		for t: Vector2 in layout.towers:
			out.append(_tower_px(t).grow(3.0))
	return out


func recruit_button(key: String) -> Button:
	return _recruit.get(key)


func transfer_button(key: String, to_army: bool) -> Button:
	return (_to_army if to_army else _to_garrison).get(key)


## Null when this troop cannot be promoted here (no next type, or the barracks is too low).
func promote_button(key: String) -> Button:
	return _promote.get(key)


func garrison_count(key: String) -> int:
	return c.state.cities[city].garrison.get(key, 0)


func army_count(key: String) -> int:
	var id := _army_here()
	return 0 if id < 0 else c.state.armies[c.army_index(id)].units.get(key, 0)


func open_panel() -> void:
	if panel_open:
		return
	panel_open = true
	_set_plan_focus(false)
	_build_panel_body()
	_panel.visible = true
	_update_panel()
	var first: Button = null
	for b: Button in _recruit.values():
		if not b.disabled:
			first = b
			break
	if first == null:
		first = _panel_box.get_node("Close") as Button
	first.grab_focus()


func close_panel() -> void:
	if not panel_open:
		return
	panel_open = false
	_panel.visible = false
	_set_plan_focus(true)
	_places[_focus_key if _focus_key != "" else "keep"].grab_focus()


func say(text: String) -> void:
	_msg.text = text
	if _panel_msg != null:
		_panel_msg.text = text

# ---- input ----


func _unhandled_input(e: InputEvent) -> void:
	if c == null or not is_visible_in_tree():
		return
	if e.is_action_pressed(&"ui_cancel", false) or e.is_action_pressed(&"pause", false):
		if panel_open:
			close_panel()
		else:
			closed.emit()
	elif e.is_action_pressed(&"city_panel", false):
		if panel_open:
			close_panel()
		else:
			open_panel()
	else:
		return
	get_viewport().set_input_as_handled()


func _on_place_focus(key: String) -> void:
	_focus_key = key
	_msg.text = ""
	for k: String in _rows:
		_rows[k].add_theme_color_override("font_color", UiTheme.BLOOD if k == key else UiTheme.INK)
	if _top != null:
		_top.queue_redraw()


func _build_pressed(key: String) -> void:
	var name: String = CampaignData.BUILDINGS[key].name
	if c.start_build(city, key):
		say("Started %s." % name)
	else:
		say("%s: %s" % [name, c.can_build(city, key)])
	refresh()


func _set_plan_focus(on: bool) -> void:
	var mode := Control.FOCUS_ALL if on else Control.FOCUS_NONE
	for b: Button in _places.values():
		b.focus_mode = mode
	_troops.focus_mode = mode
	_back.focus_mode = mode

# ---- building the plan ----


func _build() -> void:
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()
	_places.clear()
	_metres.clear()
	_rows.clear()
	_recruit.clear()
	_panel_msg = null
	theme = UiTheme.make()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT) # a CanvasLayer parent gives no size by itself
	_bar_name = UiTheme.label(self, "", UiTheme.TITLE, UiTheme.TEXT)
	_bar_name.position = Vector2(16, 12)
	_bar_gold = UiTheme.label(self, "", 22, UiTheme.TEXT)
	_bar_gold.position = Vector2(1000, 14)
	_bar_gold.custom_minimum_size.x = 264
	_bar_gold.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var layout: Dictionary = CityLayouts.BY_SIZE[c.state.cities[city].size]
	_scale = plan_scale(layout)
	_seed = int(c.state.cities[city].node) * 31 + 7
	add_child(Ink.parchment(PLAN_RECT, _seed))
	_ink = _layer(_draw_ink)
	for key: String in CampaignData.BUILDINGS:
		_add_place(key, layout)
	_top = _layer(_draw_top)
	_build_side()
	var hint := UiTheme.label(self, _hint_plan(), 18, UiTheme.DIM)
	hint.position = Vector2(16, 734)
	_build_panel()


## The place of a building on the plan: the keep, the gate (the wall and gate building), the first tower place or a
## piece of the layout named after the building key.
func _add_place(key: String, layout: Dictionary) -> void:
	var metres := Rect2()
	if key == "keep":
		metres = layout.keep.rect
	elif key == "wall":
		metres = layout.gate
	elif key == "towers": # the tower place nearest the gate
		metres = Rect2(
			layout.towers[0] - Vector2.ONE * BattleSetup.TOWER_SIZE / 2.0,
			Vector2.ONE * BattleSetup.TOWER_SIZE,
		)
	else:
		for b: Dictionary in layout.buildings:
			if b.piece == key:
				metres = b.rect
	var size := PLACE_SIZE.max(metres.size * _scale)
	if _is_structure(key, layout): # only a name: the walls, gate and tower blocks are drawn where they stand
		size = Vector2(PLACE_SIZE.x, LABEL_H)
	var pos := PLAN_RECT.get_center() + metres.get_center() * _scale - size / 2.0
	if key == "wall" or key == "towers": # thin on the wall line: the button stands just inside it
		pos.x = PLAN_RECT.get_center().x + metres.end.x * _scale
	if key == "towers" and _places.has("wall"): # the gate's button stands on the same side: stack them
		pos.y = _places.wall.position.y - size.y - 8.0
	pos = pos.clamp(PLAN_RECT.position, PLAN_RECT.end - size)
	var b := Button.new()
	b.size = size
	b.custom_minimum_size = size
	b.position = pos
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_theme_font_size_override("font_size", NAME_FONT)
	for col in [
		"font_color",
		"font_hover_color",
		"font_focus_color",
		"font_pressed_color",
		"font_hover_pressed_color",
	]:
		b.add_theme_color_override(col, Ink.INK)
	b.add_theme_color_override("font_disabled_color", Ink.INK.lerp(UiTheme.INK_DIM, 0.45))
	b.add_theme_color_override("font_outline_color", Color(Ink.PAPER, 0.85))
	b.add_theme_constant_override("outline_size", 5)
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		var e := StyleBoxEmpty.new() # the name sits at the bottom, under the drawing; the focus is drawn by _top
		e.content_margin_top = maxf(0.0, size.y - LABEL_H)
		e.content_margin_bottom = 2.0
		b.add_theme_stylebox_override(st, e)
	b.pressed.connect(_build_pressed.bind(key))
	b.focus_entered.connect(_on_place_focus.bind(key))
	add_child(b)
	_places[key] = b
	_metres[key] = metres


## A plain Control over the plan that only draws (the parchment is a child, so the ink must be one after it).
func _layer(painter: Callable) -> Control:
	var l := Control.new()
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.draw.connect(painter)
	add_child(l)
	return l


func _hint_plan() -> String:
	return "Arrows · D-pad: choose a place   %s: build   %s: garrison and recruits   %s: back to the map" % [
		UiTheme.hint(&"ui_accept"),
		UiTheme.hint(&"city_panel"),
		UiTheme.hint(&"ui_cancel"),
	]


func _hint_panel() -> String:
	return "Arrows · D-pad: choose   %s: do it   %s / %s: back to the plan" % [
		UiTheme.hint(&"ui_accept"),
		UiTheme.hint(&"city_panel"),
		UiTheme.hint(&"ui_cancel"),
	]


func _build_side() -> void:
	var p := PanelContainer.new()
	p.position = SIDE_RECT.position
	p.custom_minimum_size = SIDE_RECT.size
	p.size = SIDE_RECT.size
	add_child(p)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	p.add_child(box)
	UiTheme.heading(box, "Buildings")
	for key: String in CampaignData.BUILDINGS:
		_rows[key] = _wrapped(box, UiTheme.INK)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(spacer)
	_summary = UiTheme.label(box, "")
	_troops = UiTheme.action_button(box, "Garrison and recruits", &"city_panel", Vector2(0, 52))
	_troops.pressed.connect(open_panel)
	_back = UiTheme.action_button(box, "Back to the map", &"ui_cancel", Vector2(0, 52))
	_back.pressed.connect(closed.emit)
	_msg = _wrapped(box, UiTheme.WARN)


func _wrapped(parent: Node, colour: Color) -> Label:
	var l := UiTheme.label(parent, "", UiTheme.FONT, colour)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 400
	return l

# ---- the panel ----


func _build_panel() -> void:
	_panel = ColorRect.new()
	(_panel as ColorRect).color = Color(0, 0, 0, 0.75)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.visible = false
	add_child(_panel)
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.add_child(centre)
	var p := PanelContainer.new()
	centre.add_child(p)
	_panel_box = VBoxContainer.new()
	_panel_box.add_theme_constant_override("separation", 8)
	p.add_child(_panel_box)


## Rows are fixed while the panel is open (focus stays where it is); only their numbers and states change.
func _build_panel_body() -> void:
	for ch in _panel_box.get_children():
		_panel_box.remove_child(ch)
		ch.queue_free()
	for d: Dictionary in [_recruit, _gar_label, _army_label, _to_army, _to_garrison, _promote]:
		d.clear()
	var ct: Dictionary = c.state.cities[city]
	var head := HBoxContainer.new()
	_panel_box.add_child(head)
	var title := UiTheme.heading(
		head,
		"%s: garrison and recruits" % CampaignData.MAP.nodes[ct.node].city,
	)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_panel_gold = UiTheme.label(head, "", 22)
	UiTheme.label(
		_panel_box,
		"Recruit (%d at a time)" % CampaignData.RECRUIT_BATCH,
		UiTheme.FONT,
		UiTheme.INK_DIM,
	)
	var recruits := GridContainer.new()
	recruits.columns = 3
	recruits.add_theme_constant_override("h_separation", 12)
	recruits.add_theme_constant_override("v_separation", 8)
	_panel_box.add_child(recruits)
	var keys: Array[String] = []
	if ct.owner >= 0:
		for tier: Array in GameData.FACTIONS[c.state.factions[ct.owner].key].recruits:
			for key: String in tier:
				var b := UiTheme.button(recruits, "", Vector2(392, 68))
				b.pressed.connect(_recruit_pressed.bind(key))
				_recruit[key] = b
				keys.append(key)
	_collect_keys(keys, ct.garrison)
	var army := _army_here()
	if army >= 0:
		_collect_keys(keys, c.state.armies[c.army_index(army)].units)
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 6)
	_panel_box.add_child(grid)
	for h: String in ["Troop", "Garrison", "", "", "Army", ""]:
		UiTheme.label(grid, h, UiTheme.FONT, UiTheme.INK_DIM)
	var can_promote: bool = ct.buildings.get("barracks", 0) >= CampaignData.PROMOTE_BARRACKS
	for key in keys:
		_add_troop_row(grid, key, can_promote)
	_panel_msg = _wrapped(_panel_box, UiTheme.WARN)
	_panel_msg.custom_minimum_size.x = 1000
	UiTheme.label(_panel_box, _hint_panel(), 18, UiTheme.INK_DIM)
	var close := UiTheme.action_button(_panel_box, "Close", &"ui_cancel", Vector2(0, 48))
	close.name = "Close"
	close.pressed.connect(close_panel)


func _add_troop_row(grid: GridContainer, key: String, can_promote: bool) -> void:
	var info: Dictionary = GameData.UNITS[key]
	var name := UiTheme.label(grid, info.name)
	name.custom_minimum_size.x = 170
	_gar_label[key] = UiTheme.label(grid, "")
	(_gar_label[key] as Label).custom_minimum_size.x = 90
	(_gar_label[key] as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_to_army[key] = UiTheme.button(grid, "To army >", Vector2(160, 44))
	_to_army[key].pressed.connect(_transfer_pressed.bind(key, true))
	_to_garrison[key] = UiTheme.button(grid, "< To garrison", Vector2(190, 44))
	_to_garrison[key].pressed.connect(_transfer_pressed.bind(key, false))
	_army_label[key] = UiTheme.label(grid, "")
	(_army_label[key] as Label).custom_minimum_size.x = 80
	(_army_label[key] as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if can_promote and info.get("next", "") != "":
		_promote[key] = UiTheme.button(grid, "", Vector2(250, 44))
		_promote[key].pressed.connect(_promote_pressed.bind(key))
	else:
		var gap := Control.new()
		grid.add_child(gap)


## Adds the unit keys of a count dictionary, and the types they promote to, to `keys` (each once).
func _collect_keys(keys: Array[String], counts: Dictionary) -> void:
	var found: Array = counts.keys()
	found.sort()
	for k: String in found:
		var cur := k
		while cur != "" and cur not in keys:
			keys.append(cur)
			cur = GameData.UNITS[cur].get("next", "")


func _update_panel() -> void:
	var ct: Dictionary = c.state.cities[city]
	_panel_gold.text = "Gold %d" % _gold()
	var army := _army_here()
	for key: String in _recruit:
		var b: Button = _recruit[key]
		var reason := c.can_recruit(city, key)
		b.text = "%s x%d  -  %d g" % [
			GameData.UNITS[key].name,
			CampaignData.RECRUIT_BATCH,
			GameData.UNITS[key].cost * CampaignData.RECRUIT_BATCH,
		] + ("" if reason == "" else "\n" + reason)
		b.disabled = reason != ""
	for key: String in _gar_label:
		var g: int = ct.garrison.get(key, 0)
		var a := army_count(key)
		_gar_label[key].text = str(g)
		_army_label[key].text = str(a) if army >= 0 else "-"
		_to_army[key].disabled = army < 0 or g <= 0
		_to_garrison[key].disabled = army < 0 or a <= 0
		if _promote.has(key):
			var n := mini(CampaignData.RECRUIT_BATCH, g)
			var price: int = GameData.UNITS[key].up
			_promote[key].text = "Promote %d: %d g" % [n, n * price] if n > 0 else "Promote"
			_promote[key].disabled = n <= 0 or _gold() < price


func _recruit_pressed(key: String) -> void:
	var name: String = GameData.UNITS[key].name
	if c.recruit(city, key):
		say("Hired %d %s." % [CampaignData.RECRUIT_BATCH, name])
	else:
		say("%s: %s" % [name, c.can_recruit(city, key)])
	refresh()


func _transfer_pressed(key: String, to_army: bool) -> void:
	var n := c.transfer(_army_here(), key, CampaignData.RECRUIT_BATCH, to_army)
	say(
		"Moved %d %s %s."
		% [n, GameData.UNITS[key].name, "to the army" if to_army else "to the garrison"]
	)
	refresh()


func _promote_pressed(key: String) -> void:
	var n := c.promote(city, key, CampaignData.RECRUIT_BATCH)
	say("Promoted %d %s." % [n, GameData.UNITS[key].name])
	refresh()

# ---- helpers ----


func _gold() -> int:
	var owner: int = c.state.cities[city].owner
	return c.state.factions[owner].gold if owner >= 0 else 0


## The id of an army of the city's owner standing in the city (the first, if several), -1 if none.
func _army_here() -> int:
	var ct: Dictionary = c.state.cities[city]
	for a: Dictionary in c.state.armies:
		if a.node == ct.node and a.faction == ct.owner:
			return a.id
	return -1


func _count(units: Dictionary) -> int:
	var n := 0
	for v: int in units.values():
		n += v
	return n


func _turns(n: int) -> String:
	return "%d turn%s" % [n, "" if n == 1 else "s"]

# ---- drawing ----


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BACKDROP)


## The plan's ink: the road, scenery houses, the walls, gate and towers, then every building at its place.
func _draw_ink() -> void:
	if c == null or city < 0:
		return
	var ct: Dictionary = c.state.cities[city]
	var layout: Dictionary = CityLayouts.BY_SIZE[ct.size]
	_scale = plan_scale(layout)
	var wall_level: int = ct.buildings.get("wall", 0)
	var col: Color = GameData.FACTIONS[c.state.factions[ct.owner].key].colour if ct.owner >= 0 else UNOWNED
	var gate := _px(layout.gate)
	var kp := _px(layout.keep.rect)
	var road_from: float = gate.end.x # the road runs from the gate to the keep, past the wall's name
	if _places.has("wall"):
		road_from = (_places.wall as Button).get_rect().end.x + 10.0
	Ink.dotted(
		_ink,
		PackedVector2Array(
			[Vector2(road_from, gate.get_center().y), Vector2(kp.position.x, gate.get_center().y)]
		),
		Ink.FADED,
		_seed,
		3.0,
		8.0,
		7.0,
	)
	for i in layout.buildings.size(): # scenery, and any building a place does not stand for
		var b: Dictionary = layout.buildings[i]
		if _metres.get(b.piece) == b.rect:
			continue
		var level: int = ct.buildings.get(b.piece, 1)
		Ink.building(_ink, _px(b.rect), b.piece, level, Ink.PAPER_DARK, _seed + i)
	for i in layout.walls.size():
		_draw_wall(_px(layout.walls[i]), wall_level, _seed + 100 + i)
	_draw_gate(gate, wall_level)
	var built: int = _tower_count(ct)
	for i in layout.towers.size():
		_draw_tower(_tower_px(layout.towers[i]), i < built, _seed + 200 + i)
	var n := 0
	for key: String in _places:
		if _is_structure(key, layout):
			continue
		var b: Button = _places[key]
		var area := Rect2(b.position, b.size)
		area.size.y -= LABEL_H
		Ink.building(
			_ink,
			area.grow_individual(-6.0, -4.0, -6.0, 0.0),
			key,
			ct.buildings.get(key, 0),
			col if key == "keep" else Ink.PAPER_DARK,
			_seed + 300 + n,
		)
		n += 1


## A place that is no building of the layout (the wall and the towers): drawn as walls, gate and tower blocks.
func _is_structure(key: String, layout: Dictionary) -> bool:
	return key != "keep" and not layout.buildings.any(
			func(x: Dictionary) -> bool:
				return x.piece == key,
		)


func _tower_count(ct: Dictionary) -> int:
	var counts: Array = CampaignData.BUILDINGS.get("towers", { }).get("count", [0])
	return int(counts[mini(ct.buildings.get("towers", 0), counts.size() - 1)])


func _tower_px(centre: Vector2) -> Rect2:
	var t := Vector2.ONE * BattleSetup.TOWER_SIZE
	return _px(Rect2(centre - t / 2.0, t))


func _rect_points(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array(
		[
			r.position,
			Vector2(r.end.x, r.position.y),
			r.end,
			Vector2(r.position.x, r.end.y),
			r.position,
		]
	)


## A wall piece is solid ink once the city has a wall (a second course line from level 2); before that only its
## dashed outline shows where it would stand.
func _draw_wall(r: Rect2, level: int, seed: int) -> void:
	if level < 1:
		Ink.dotted(_ink, _rect_points(r), Ink.INK_SOFT, seed, 2.0, 8.0, 6.0)
		return
	_ink.draw_rect(r, WALL_FILL)
	Ink.outline(_ink, _rect_points(r).slice(0, 4), 2.5, Ink.INK, seed)
	if level >= 2:
		Ink.outline(_ink, _rect_points(r.grow(-4.0)).slice(0, 4), 1.2, Ink.FADED, seed + 1)


func _draw_gate(r: Rect2, level: int) -> void:
	if level < 1:
		Ink.dotted(_ink, _rect_points(r), Ink.INK_SOFT, _seed + 150, 2.0, 8.0, 6.0)
		return
	_ink.draw_rect(r, Ink.FADED)
	Ink.outline(_ink, _rect_points(r).slice(0, 4), 2.5, Ink.INK, _seed + 150)
	var mid := r.get_center()
	Ink.line(
		_ink,
		PackedVector2Array([Vector2(r.position.x, mid.y), Vector2(r.end.x, mid.y)]),
		2.0,
		Ink.INK,
		_seed + 151,
	)
	Ink.line(
		_ink,
		PackedVector2Array([Vector2(mid.x, r.position.y), Vector2(mid.x, r.end.y)]),
		2.0,
		Ink.INK,
		_seed + 152,
	)


func _draw_tower(r: Rect2, solid: bool, seed: int) -> void:
	if not solid:
		Ink.dotted(_ink, _rect_points(r), Ink.INK_SOFT, seed, 2.0, 8.0, 6.0)
		return
	_ink.draw_rect(r, WALL_FILL.darkened(0.15))
	Ink.outline(_ink, _rect_points(r).slice(0, 4), 3.0, Ink.INK, seed)
	var m := r.get_center()
	var d := r.size.x * 0.22
	Ink.line(
		_ink,
		PackedVector2Array([m - Vector2(d, d), m + Vector2(d, d)]),
		2.0,
		Ink.INK,
		seed + 1,
	)
	Ink.line(
		_ink,
		PackedVector2Array([m + Vector2(-d, d), m + Vector2(d, -d)]),
		2.0,
		Ink.INK,
		seed + 2,
	)


## The cursor: a red ink outline round the focused place (and its gate or towers), on a pale halo so it shows on stains.
func _draw_top() -> void:
	if c == null or city < 0:
		return
	var rects := focus_outlines()
	for i in rects.size():
		var r := rects[i]
		_top.draw_rect(r, Color(Ink.FRESH, 0.10))
		var pts := _rect_points(r).slice(0, 4)
		Ink.outline(_top, pts, 9.0, Color(Ink.PAPER, 0.8), _seed + 400 + i)
		Ink.outline(_top, pts, 4.5, Ink.FRESH, _seed + 500 + i)


func _px(metres: Rect2) -> Rect2:
	return Rect2(PLAN_RECT.get_center() + metres.position * _scale, metres.size * _scale)


## Pixels per metre that put the layout's walls (centred on the plan) inside PLAN_RECT, at most MAX_SCALE.
static func plan_scale(layout: Dictionary) -> float:
	var half := Vector2.ZERO
	for w: Rect2 in layout.walls:
		half = half.max(w.position.abs()).max(w.end.abs())
	var room := PLAN_RECT.size / 2.0 - Vector2.ONE * PLAN_MARGIN
	return minf(MAX_SCALE, minf(room.x / half.x, room.y / half.y))


## A rect of the layout, in metres, as the plan draws it (a test hook).
static func plan_px(layout: Dictionary, metres: Rect2) -> Rect2:
	var k := plan_scale(layout)
	return Rect2(PLAN_RECT.get_center() + metres.position * k, metres.size * k)
