class_name CityScreen
extends Control
## The city screen: the town plan (the fixed layout from CityLayouts drawn as a plan). Each building of the faction is
## a Button on the plan, so the D-pad moves between places with Godot's focus; the focused place shows its row at the
## side: level, the next level's cost and turns or the reason it cannot be built, the build in progress. A on a place
## builds its next level (a place that cannot be built is disabled but still takes the cursor, so its reason can be read).
## X opens the panel: recruiting, the garrison, moving troops between the garrison and the own army standing here,
## promotion. B / Esc / Start closes the panel, then the screen (signal `closed`; the scene around it hides it).
## It changes the campaign only through Campaign's city actions. The scene calls MapScreen.refresh() on `closed`.

signal closed

const PLAN_RECT := Rect2(16, 68, 800, 640) # the walls of any layout fit in it, at plan_scale
const SIDE_RECT := Rect2(832, 68, 432, 640)
const MAX_SCALE := 10.0 # pixels per metre; a bigger city is drawn smaller (plan_scale)
const PLACE_SIZE := Vector2(150, 96)
const BACKDROP := Color("#14160f")
const GROUND := Color("#1c2017")
const STONE := Color("#7a7868")
const FAINT := Color("#3a3e2d")
const WOOD := Color("#8a6a3a")
const HOUSE := Color("#2a2d22")
const HINT_PLAN := "D-pad: choose a place   A: build   X: garrison and recruits   B / Esc: back to the map"
const HINT_PANEL := "D-pad: choose   A: do it   X / B / Esc: back to the plan"

var c: Campaign
var city := -1
var panel_open := false

var _places := { } # building key to its Button on the plan
var _rows := { } # building key to its Label at the side
var _focus_key := ""
var _scale := MAX_SCALE # pixels per metre of the open city's plan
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
			UiTheme.GOLD if key == _focus_key else UiTheme.TEXT,
		)
	var garrison := _count(ct.garrison)
	var army := _army_here()
	_summary.text = "Garrison: %d" % garrison + (
		"" if army < 0 else "     Army here: %d" % _count(c.state.armies[c.army_index(army)].units)
	)
	queue_redraw()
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
		"A builds it" if reason == "" else reason,
	]


## The building key of the place that has the cursor, "" if none.
func focused_key() -> String:
	return _focus_key


func build_button(key: String) -> Button:
	return _places.get(key)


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
		_rows[k].add_theme_color_override("font_color", UiTheme.GOLD if k == key else UiTheme.TEXT)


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

# ---- building the plan ----


func _build() -> void:
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()
	_places.clear()
	_rows.clear()
	_recruit.clear()
	_panel_msg = null
	theme = UiTheme.make()
	# most places are disabled for a reason that is shown: keep their text easy to read
	theme.set_color(&"font_disabled_color", &"Button", UiTheme.DIM)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT) # a CanvasLayer parent gives no size by itself
	_bar_name = UiTheme.label(self, "", UiTheme.TITLE, UiTheme.GOLD)
	_bar_name.position = Vector2(16, 12)
	_bar_gold = UiTheme.label(self, "", 22)
	_bar_gold.position = Vector2(1000, 14)
	_bar_gold.custom_minimum_size.x = 264
	_bar_gold.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var layout: Dictionary = CityLayouts.BY_SIZE[c.state.cities[city].size]
	_scale = plan_scale(layout)
	for key: String in CampaignData.BUILDINGS:
		_add_place(key, layout)
	_build_side()
	var hint := UiTheme.label(self, HINT_PLAN, 18, UiTheme.DIM)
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
	var pos := PLAN_RECT.get_center() + metres.get_center() * _scale - size / 2.0
	if key == "wall": # the gate is a thin slit in the wall: the button stands just inside it
		pos.x = PLAN_RECT.get_center().x + metres.end.x * _scale
	if key == "towers" and _places.has("wall"): # the gate's button stands on the same side: keep them apart
		pos.y = minf(pos.y, _places.wall.position.y - size.y)
	pos = pos.clamp(PLAN_RECT.position, PLAN_RECT.end - size)
	var b := Button.new()
	b.size = size
	b.custom_minimum_size = size
	b.position = pos
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.pressed.connect(_build_pressed.bind(key))
	b.focus_entered.connect(_on_place_focus.bind(key))
	add_child(b)
	_places[key] = b


func _build_side() -> void:
	var p := PanelContainer.new()
	p.position = SIDE_RECT.position
	p.custom_minimum_size = SIDE_RECT.size
	p.size = SIDE_RECT.size
	add_child(p)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	p.add_child(box)
	UiTheme.label(box, "Buildings", UiTheme.TITLE, UiTheme.GOLD)
	for key: String in CampaignData.BUILDINGS:
		_rows[key] = _wrapped(box, UiTheme.TEXT)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(spacer)
	_summary = UiTheme.label(box, "")
	_troops = UiTheme.button(box, "Garrison and recruits (X)", Vector2(0, 52))
	_troops.pressed.connect(open_panel)
	_msg = _wrapped(box, Color("#e08a6a"))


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
	var title := UiTheme.label(
		head,
		"%s: garrison and recruits" % CampaignData.MAP.nodes[ct.node].city,
		UiTheme.TITLE,
		UiTheme.GOLD,
	)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_panel_gold = UiTheme.label(head, "", 22)
	UiTheme.label(
		_panel_box,
		"Recruit (%d at a time)" % CampaignData.RECRUIT_BATCH,
		UiTheme.FONT,
		UiTheme.DIM,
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
		UiTheme.label(grid, h, UiTheme.FONT, UiTheme.DIM)
	var can_promote: bool = ct.buildings.get("barracks", 0) >= CampaignData.PROMOTE_BARRACKS
	for key in keys:
		_add_troop_row(grid, key, can_promote)
	_panel_msg = _wrapped(_panel_box, Color("#e08a6a"))
	_panel_msg.custom_minimum_size.x = 1000
	UiTheme.label(_panel_box, HINT_PANEL, 18, UiTheme.DIM)
	var close := UiTheme.button(_panel_box, "Close (B)", Vector2(0, 48))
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
	if c == null or city < 0:
		return
	var ct: Dictionary = c.state.cities[city]
	var layout: Dictionary = CityLayouts.BY_SIZE[ct.size]
	_scale = plan_scale(layout)
	var walled: bool = ct.buildings.get("wall", 0) >= 1
	var col: Color = GameData.FACTIONS[c.state.factions[ct.owner].key].colour if ct.owner >= 0 else STONE
	draw_rect(Rect2(Vector2.ZERO, size), BACKDROP)
	draw_rect(PLAN_RECT, GROUND)
	for b: Dictionary in layout.buildings:
		var r := _px(b.rect)
		draw_rect(r, HOUSE)
		draw_rect(r, FAINT, false, 2.0)
	for w: Rect2 in layout.walls:
		_draw_wall(_px(w), STONE, walled)
	_draw_wall(_px(layout.gate), WOOD, walled)
	var k := _px(layout.keep.rect)
	draw_rect(k, col.darkened(0.45))
	draw_rect(k, col.lightened(0.2), false, 3.0)
	draw_rect(PLAN_RECT, col.darkened(0.2), false, 2.0)


## A wall piece is solid once the city has a wall; before that only its outline shows where it would stand.
func _draw_wall(r: Rect2, colour: Color, solid: bool) -> void:
	if solid:
		draw_rect(r, colour)
	else:
		draw_rect(r, FAINT, false, 2.0)


func _px(metres: Rect2) -> Rect2:
	return Rect2(PLAN_RECT.get_center() + metres.position * _scale, metres.size * _scale)


## Pixels per metre that put the layout's walls (centred on the plan) inside PLAN_RECT, at most MAX_SCALE.
static func plan_scale(layout: Dictionary) -> float:
	var half := Vector2.ZERO
	for w: Rect2 in layout.walls:
		half = half.max(w.position.abs()).max(w.end.abs())
	return minf(MAX_SCALE, minf(PLAN_RECT.size.x / 2.0 / half.x, PLAN_RECT.size.y / 2.0 / half.y))


## A rect of the layout, in metres, as the plan draws it (a test hook).
static func plan_px(layout: Dictionary, metres: Rect2) -> Rect2:
	var k := plan_scale(layout)
	return Rect2(PLAN_RECT.get_center() + metres.position * k, metres.size * k)
