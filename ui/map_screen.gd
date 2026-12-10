class_name MapScreen
extends Control
## The campaign map: an old hand-drawn war map on stained parchment (ui/ink.gd, ui/parchment.gdshader) with a side
## panel (Total War style). Every map node is a Button and so is the banner pin of every army of the faction whose
## turn it is, so the D-pad moves focus over nodes and pins with Godot's own focus rules. Roads, mountains, forests
## and castles are drawn on one layer (redrawn on refresh), the march path, the marks on reachable places and the
## banner pins on another (redrawn when focus moves). Mountains and forests are placed from the map data and its seed,
## away from roads and cities, so a generated map gets them too.
## A generated map (it has a `rect`, `rivers` and `features`) is drawn with its rivers as ink lines, a bridge or a ford
## mark at each river stop, and mountains, woods and marsh inside its feature circles. It is larger than the frame at the
## zoom where it covers the frame, so it pans and zooms inside it: the wheel zooms about the pointer, a drag on empty
## map pans (left or middle button), and the focus moving to a place brings it into the frame. The fixed hand-made map
## keeps its old fixed view.
## It shows the faction whose turn it is (state.current), never "the player", and changes the campaign only through
## Campaign.move_army; ending the turn and opening a city are signals for the scene around it.
## The top bar is an iron plate (faction, turn, gold, income, Help); the side panel has small headings (Siege, Army,
## Garrison, Buildings) over its parts and shows troops as compact UnitCards (`headings()` lists the ones showing).
## A / Enter / left click on an army's banner (or on the node of an own army): select it. Then A / Enter or left click on
## a place: march there (it stops at a hostile army or city: a battle is pending). A click on a place with an own army
## selects that army instead; on the selected army's own node it does nothing. Right click anywhere, B, or Esc while an
## army is selected: clear. A right click never marches.
## Y / C / double click: open an own city. X: end the turn, after a confirm (A yes, B no). Esc / Start with nothing
## selected belong to the campaign scene (menu).

signal end_turn_pressed
signal city_opened(city: int)
## An army was moved by the person; the scene asks the campaign what comes next (a battle may be pending).
signal army_moved
signal menu_pressed # the Menu plate in the top bar (the scene opens its in-game menu, as Esc does)

const TOP_RECT := Rect2(16, 8, 1248, 52) # the iron top bar
const MAP_RECT := Rect2(16, 68, 930, 716)
const PANEL_RECT := Rect2(962, 68, 302, 716)
const PANEL_TEXT_W := 248.0 # PANEL_RECT width less the panel's content margins: wider text pushes the frame off screen
const NEXT_H := 56.0 # two lines of the next-step text (the siege line has its own words in the Siege section)
const SCROLL_TEXT_W := 226.0 # PANEL_TEXT_W less the scroll bar
const MAP_SCALE := 0.95 # map units (1000 x 600) to pixels
const STOP_SIZE := Vector2(40, 40)
const NAME_FONT := 22
const NAME_H := 30.0 # the band under a castle that holds the city name
const CASTLE_DROP := 14.0 # a castle's foot sits this far below its node
const MARK_FONT := 18
const ICON := 26.0 # a siege, ground or moves icon in the panel
const WORD_FONT := 18 # the word beside an icon
const HEADING_FONT := 20
const RIVER_LENGTH := 84.0 # a river mark on the war map
const COUNT_FONT := 20
const BUILDING_PIC := 40.0 # a row of the Buildings list: drawing, name, "level / max"
const RING := Vector2(112, 94) # half-axes of the ring of pin middles for 2 to RING_MAX armies on one place
const RING_MAX := 6 # more armies than this on one place share one pin with a count badge
const GLIDE_TIME := 0.4 # seconds an army marker takes to walk its road
const ROUND := 100 # other factions' armies are shown rounded to this
const BACKDROP := Color("#14160f")
const UNOWNED := Color("#6b6a5c")
const SPENT_DARKEN := 0.5 # an own army with no moves left: its flag is darker
const DECO_MARGIN := 12.0 # px kept free between decoration and roads, cities or each other
const DECO_EDGE := 34.0 # px kept free along the burnt edge of the map
const ZOOM_MIN := 1.0 # px per map unit, the farthest a generated map zooms out (less and the city labels run together)
const ZOOM_MAX := 1.8 # px per map unit, the closest a generated map zooms in
const ZOOM_STEP := 1.15 # one wheel notch
const REVEAL_MARGIN := 80.0 # px a place focused by key or pad is kept from the frame edge (room for its castle)
const FEATURE_STOP_GAP := 14.0 # px a drawn feature keeps from a stop (the hand-made map's scatter keeps STOP_SIZE.x)
const FEATURE_SIZE := Vector2(11.0, 20.0) # drawings in a generated map's features: smaller, the roads are dense
const FEATURE_MARGIN := 4.0 # px they keep from roads and rivers
const FEATURE_KEEP := 2 # keep level whose castle they keep clear of
const FEATURE_HEAD := 64.0 # px kept clear above a castle (a banner stands there)
const PIP_STEP := 11.0 # px between strength pips under a banner
const CROSSING_LEN := 34.0 # px a bridge or ford mark runs along the road

var c: Campaign
var selected := -1 # army id, -1 = none
var node_buttons: Array[Button] = []
var confirm_open: bool:
	get:
		return _confirm != null and _confirm.is_open

var _focus_node := -1
var _locked := false
var _glide := { } # army id to the marker's centre while it walks
var _pins := { } # army id to its Button (own armies of the faction whose turn it is)
var _pin_base := { } # army id to where its pin is stuck in the map
var _marks: Array[Dictionary] = [] # Campaign.attack_marks of the faction whose turn it is, worked out in refresh (a path search per army)
var _pips := { } # army id to its strength pips, worked out in refresh (one median for all)
var _centred_on: Campaign # the campaign the generated map was centred for: reopening it (after a battle, a town visit) keeps the view
var _stacks := { } # army id to the ids sharing its pin (one faction's armies on a place with more than RING_MAX)
var _deco: Array[Dictionary] = []
var _deco_base: Array[Dictionary] = [] # a generated map's decoration at the first view, with `map` (map units)
var _zoom := MAP_SCALE # px per map unit
var _ref_zoom := MAP_SCALE # the zoom the decoration was laid out at
var _origin := Vector2.ZERO # where map point (0, 0) is on screen
var _hovering := false # focus is moving because of the pointer
var _pannable := false # a generated map: pans and zooms, drawing clipped to the frame
var _plane: Control # everything that moves with the map, in screen coordinates (clipped to the frame when pannable)
var _ground: Control
var _top: Control
var _bar_flag: Ink.Symbol
var _bar_faction: Label
var _bar_turn: Label
var _bar_gold: Label
var _bar_income: Label
var _sections := { } # key to the section box of the panel's list, in the order shown
var _next: Label
var _title: Label
var _sub: Label
var _terrain_row: HFlowContainer
var _siege_who: Label
var _siege_note: Label
var _garrison_empty: Label
var _buildings: GridContainer
var _cells := { } # building key to its cell in _buildings
var _building_row: HBoxContainer # the building under construction: picture, hourglass, turns
var _building_pic: TextureRect
var _building_turns: Label
var _garrison: HFlowContainer
var _siege: HFlowContainer
var _armies: VBoxContainer
var _actions: Label
var _assault: Button
var _sally: Button
var _scroll: ScrollContainer
var _msg: Label
var _open_city: Button
var _confirm: ConfirmDialog
var _report: PanelContainer # the start-of-turn list of foe armies marching on you (Campaign.turn_report)
var _report_lines: VBoxContainer
var _report_close: Button
var _report_camp: Campaign # the campaign and turn it was last shown for: open() shows it once a turn, Close keeps it shut
var _report_key := ""
var _yes: Button
var _no: Button
var _help: CampaignHelp


## Show a campaign for the faction whose turn it is. Focus goes to that faction's home node.
func open(camp: Campaign) -> void:
	c = camp
	if node_buttons.is_empty():
		_build()
	selected = -1
	_glide.clear()
	say("")
	_confirm.close()
	lock(false)
	if _pannable and _centred_on != camp: # only the first open of a campaign
		_centred_on = camp
		var home: int = c.state.factions[c.state.current].home
		_origin = MAP_RECT.get_center() - (c.map().nodes[home].pos as Vector2) * _zoom
		_apply_view()
	refresh()
	_focus_node = c.state.factions[c.state.current].home
	node_buttons[_focus_node].grab_focus()
	_update_panel()
	_show_report()


## Redraw everything from the campaign state.
func refresh() -> void:
	if selected >= 0:
		var i := c.army_index(selected)
		if i < 0 or c.state.armies[i].faction != c.state.current:
			selected = -1
	var f: Dictionary = c.state.factions[c.state.current]
	var colour := c.faction_colour(c.state.current)
	_bar_faction.text = c.faction_name(c.state.current)
	_bar_faction.add_theme_color_override("font_color", colour.lightened(0.35))
	_bar_flag.colour = colour
	_bar_flag.queue_redraw()
	_bar_turn.text = "Turn %d" % c.state.turn
	_bar_gold.text = "Gold %d" % f.gold
	var up := c.upkeep(c.state.current)
	_bar_income.text = "%+d per turn, -%d upkeep" % [c.income(c.state.current), up]
	_bar_income.add_theme_color_override("font_color", UiTheme.BAR_WARN if f.gold + c.income(c.state.current) < up else UiTheme.DIM)
	_bar_income.tooltip_text = UiTheme.upkeep_tip(c, c.state.current)
	_place_cities()
	_sync_pins()
	_sync_marks()
	_ground.queue_redraw()
	_top.queue_redraw()
	_update_panel()


## The red-ink marks and the strength pips, worked out once per state change instead of on every redraw of the top layer
## (hover and focus changes, every frame of a march).
func _sync_marks() -> void:
	_marks = c.attack_marks(c.state.current)
	_pips.clear()
	var median := c.median_strength()
	for a: Dictionary in c.state.armies:
		_pips[a.id] = Campaign.pips_for(AutoResolve.strength(Regiments.counts(a.regiments), a.hero) / median if median > 0.0 else 1.0)


## An army's strength pips as last worked out (see _sync_marks).
func pips_of(id: int) -> int:
	return _pips.get(id, 3)


## The pips drawn under an army's pin. A shared pin (more than RING_MAX armies of a faction on a place) shows one army's
## banner (pin_shown), so its pips are those of the strongest army under it.
func pin_pips(id: int) -> int:
	var best := pips_of(id)
	for other: int in _stacks.get(id, []):
		best = maxi(best, pips_of(other))
	return best


func bar_text() -> String:
	return " ".join([_bar_faction.text, _bar_turn.text, _bar_gold.text, _bar_income.text])


## Scrolls the panel's list to its end, or back to its top (the dev shots look at the buildings at the end).
func scroll_panel_to_end(end := true) -> void:
	await get_tree().process_frame
	_scroll.scroll_vertical = int(_scroll.get_v_scroll_bar().max_value) if end else 0


## The headings of the panel's parts that show now, in order (Siege, Army, Garrison, Buildings).
func headings() -> PackedStringArray:
	var out := PackedStringArray()
	for sec: Control in _sections.values():
		if sec.visible:
			out.append((sec.get_child(0) as Label).text)
	return out


## The panel's first line: what to do next, with the keys.
func next_text() -> String:
	return _next.text


## A line under the panel's actions, cleared when focus moves (and by open()).
func say(text: String) -> void:
	_msg.text = text
	_msg.visible = text != "" # an empty line would only take room from the list


## Stops the map taking input (a menu or panel is on top). Unlocking puts the focus back on the node it was on.
func lock(on: bool) -> void:
	_locked = on
	for b in node_buttons:
		b.focus_mode = Control.FOCUS_NONE if on else Control.FOCUS_ALL
	for id in _pins:
		(_pins[id] as Button).focus_mode = Control.FOCUS_NONE if on else Control.FOCUS_ALL
	if not on and _focus_node >= 0 and is_inside_tree():
		node_buttons[_focus_node].grab_focus()
	if _top != null:
		_top.queue_redraw()


## What an army's marker says: exact for the faction whose turn it is, rounded ("about 700") for the others.
func marker_text(army_id: int) -> String:
	var a: Dictionary = c.state.armies[c.army_index(army_id)]
	var n := Regiments.men(a.regiments)
	if a.faction == c.state.current:
		return str(n)
	return "about %d" % _rough(n)


## The banner pin Button of an own army (of the faction whose turn it is), null for any other army.
func army_pin(army_id: int) -> Button:
	return _pins.get(army_id)


## The selected army's march to the focused place as screen points, empty when nothing is selected or it is there.
func path_points() -> PackedVector2Array:
	var pts := PackedVector2Array()
	if selected < 0 or _focus_node < 0:
		return pts
	var a: Dictionary = c.state.armies[c.army_index(selected)]
	var cells := c.grid.path(a.cell, c.node_cell(_focus_node))
	if cells.size() < 2:
		return pts
	for s: Vector2i in cells:
		pts.append(node_pos_at(c.grid.centre(s)))
	return pts


## The nodes the selected army can still reach this turn.
func reachable() -> Array[int]:
	var out: Array[int] = []
	if selected < 0:
		return out
	var a: Dictionary = c.state.armies[c.army_index(selected)]
	for n in c.map().nodes.size():
		var cells := c.grid.path(a.cell, c.node_cell(n))
		if c.node_cell(n) != a.cell and not cells.is_empty() and c.grid.path_cost(cells) <= a.points:
			out.append(n)
	return out


## Mountains and forests: [{kind "mountain" or "forest", pos (foot or centre), size, centre, radius (a circle that
## holds the drawing), seed}], from the map data and its seed.
func decoration() -> Array[Dictionary]:
	return _deco


## The river marks on the war map, one per node whose ground is a river: {node, at (the node), along (unit vector the river
## runs: square to the road through the node), length, seed}.
func river_marks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if c.map().has("rivers"):
		return out # a generated map draws whole rivers (river_lines) and a bridge or ford at each stop (crossings)
	for n in c.map().nodes.size():
		if not CampaignData.GROUND[c.map().nodes[n].ground].get("river", false):
			continue
		var ends: Array[int] = []
		for r: Array in c.map().roads:
			if r[0] == n:
				ends.append(r[1])
			elif r[1] == n:
				ends.append(r[0])
		if ends.is_empty():
			continue # a river ground with no road through it gets no mark (none on the hand-made map)
		var road := (node_pos(ends[ends.size() - 1]) - node_pos(ends[0])).normalized()
		out.append(
			{
				node = n,
				at = node_pos(n),
				along = road.orthogonal(),
				length = RIVER_LENGTH,
				seed = c.map().seed + n,
			}
		)
	return out


## The screen rect a city's castle and name take at a keep level (the focus box of its button).
func city_plate(n: int, level: int) -> Rect2:
	var cs := Ink.castle_size(level)
	var city: String = c.map().nodes[n].city
	var head := UiTheme.font("head")
	var name_w := head.get_string_size(city, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_FONT).x
	var w := maxf(cs.x, name_w) + 20.0
	var p := node_pos(n)
	var top := p.y + CASTLE_DROP - cs.y - 10.0
	return Rect2(p.x - w / 2.0, top, w, p.y + CASTLE_DROP + 4.0 + NAME_H - top)


func node_pos(n: int) -> Vector2:
	return node_pos_at(c.map().nodes[n].pos)


## Where a point of the map (map units) is on screen.
func node_pos_at(p: Vector2) -> Vector2:
	return _origin + p * _zoom


## Px per map unit now.
func view_zoom() -> float:
	return _zoom


## The generated map's rivers as screen polylines (none on the hand-made map).
func river_lines() -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for line: PackedVector2Array in c.map().get("rivers", []):
		var pts := PackedVector2Array()
		for p in line:
			pts.append(node_pos_at(p))
		out.append(pts)
	return out


## A bridge or a ford at every river stop of a generated map: {node, at, bridge (by (seed + node) % 2), river (unit
## vector the river runs there), road (unit vector the road runs through the stop), seed}.
func crossings() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var lines := river_lines()
	for k in river_marks_nodes():
		var at := node_pos(k)
		var ends: Array[int] = []
		for r: Array in c.map().roads:
			if r[0] == k:
				ends.append(r[1])
			elif r[1] == k:
				ends.append(r[0])
		var river := Vector2.DOWN
		var best := INF
		for line in lines:
			for i in line.size() - 1:
				var d := at.distance_to(
					Geometry2D.get_closest_point_to_segment(at, line[i], line[i + 1])
				)
				if d < best:
					best = d
					river = (line[i + 1] - line[i]).normalized()
		var road := river.orthogonal()
		if ends.size() > 1:
			road = (node_pos(ends[ends.size() - 1]) - node_pos(ends[0])).normalized()
		out.append(
			{
				node = k,
				at = at,
				bridge = (int(c.map().seed) + k) % 2 == 0,
				river = river,
				road = road,
				seed = c.map().seed + k,
			}
		)
	return out


## The nodes whose ground is a river, on a generated map only.
func river_marks_nodes() -> Array[int]:
	var out: Array[int] = []
	if not c.map().has("rivers"):
		return out
	for n in c.map().nodes.size():
		if CampaignData.GROUND[c.map().nodes[n].ground].get("river", false):
			out.append(n)
	return out


## Zoom by `factor` about the screen point `pivot` (stops at the whole map covering the frame, and at ZOOM_MAX).
func zoom_at(pivot: Vector2, factor: float) -> void:
	if not _pannable:
		return
	var z := clampf(_zoom * factor, _min_zoom(), ZOOM_MAX)
	_origin = pivot - (pivot - _origin) * (z / _zoom)
	_zoom = z
	_apply_view()


## Drag the map by `delta` px (it never leaves the frame).
func pan_by(delta: Vector2) -> void:
	if not _pannable:
		return
	_origin += delta
	_apply_view()


func _map_size() -> Vector2:
	return (c.map().get("rect", Rect2(0, 0, 1000, 600)) as Rect2).size


## The farthest out a map zooms: not less than ZOOM_MIN, and always the zoom at which it covers the frame, so the
## backdrop never shows.
func _min_zoom() -> float:
	return maxf(ZOOM_MIN, maxf(MAP_RECT.size.x / _map_size().x, MAP_RECT.size.y / _map_size().y))


## The first view: the hand-made map at its fixed scale; a generated map at its covering zoom, centred.
func _reset_view() -> void:
	_pannable = c.map().has("rect")
	if _pannable:
		_zoom = _min_zoom()
		_origin = MAP_RECT.get_center() - _map_size() * _zoom / 2.0
	else:
		_zoom = MAP_SCALE
		_origin = MAP_RECT.position + Vector2(0, (MAP_RECT.size.y - 600.0 * MAP_SCALE) / 2.0)
	_ref_zoom = _zoom


## Keep the map over the whole frame, then put everything that stands on it back where it belongs.
func _apply_view() -> void:
	var size := _map_size() * _zoom
	_origin.x = clampf(_origin.x, MAP_RECT.end.x - size.x, MAP_RECT.position.x)
	_origin.y = clampf(_origin.y, MAP_RECT.end.y - size.y, MAP_RECT.position.y)
	for n in node_buttons.size():
		if c.map().nodes[n].city == "":
			node_buttons[n].position = node_pos(n) - STOP_SIZE / 2
	_deco = _project_deco()
	_place_cities()
	_sync_pins()
	_ground.queue_redraw()
	_top.queue_redraw()


## Brings the place `n` into the frame, away from its edge by REVEAL_MARGIN, when it is outside that.
func _reveal(n: int) -> void:
	if not _pannable:
		return
	var p := node_pos(n)
	var inner := MAP_RECT.grow(-REVEAL_MARGIN)
	var d := p.clamp(inner.position, inner.end) - p
	if d != Vector2.ZERO:
		pan_by(d)

# ---- building ----


func _build() -> void:
	_reset_view()
	theme = UiTheme.make()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bar := UiTheme.top_bar(self, TOP_RECT)
	_bar_flag = Ink.Symbol.new("banner", Ink.INK, 30.0)
	bar.add_child(_bar_flag)
	_bar_faction = UiTheme.label(bar, "", UiTheme.TITLE, UiTheme.TEXT)
	_bar_faction.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(Ink.Symbol.new("hourglass", UiTheme.TEXT, 26.0))
	_bar_turn = UiTheme.label(bar, "", 22, UiTheme.TEXT)
	bar.add_child(Ink.Symbol.new("coin", UiTheme.TEXT, 26.0))
	_bar_gold = UiTheme.label(bar, "", 22, UiTheme.TEXT)
	_bar_income = UiTheme.label(bar, "", UiTheme.FONT, UiTheme.DIM)
	_bar_income.mouse_filter = Control.MOUSE_FILTER_STOP # a Label ignores the pointer, and then shows no tooltip
	var help := UiTheme.button(bar, "Help", Vector2(96, 40))
	help.name = "Help"
	help.focus_mode = Control.FOCUS_NONE # the map keeps the focus; H opens it too
	var menu := UiTheme.button(bar, "Game menu", Vector2(96, 40)) # not "Menu": that is the pad button's name
	menu.name = "Menu"
	menu.focus_mode = Control.FOCUS_NONE # Esc / Start open it too
	menu.pressed.connect(menu_pressed.emit)
	add_child(Ink.parchment(MAP_RECT, c.map().seed))
	# What moves with the map lives in a plane in screen coordinates; on a generated map the frame clips it, so a
	# river or a name that runs off the map never paints over the bar or the panel.
	var clip := Control.new()
	clip.position = MAP_RECT.position
	clip.size = MAP_RECT.size
	clip.clip_contents = _pannable
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(clip)
	_plane = Control.new()
	_plane.position = -MAP_RECT.position
	_plane.size = Vector2(1280, 800)
	_plane.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.add_child(_plane)
	_ground = _layer(_draw_ground)
	var nodes: Array = c.map().nodes
	for i in nodes.size():
		var b := Button.new()
		b.text = nodes[i].city
		if b.text == "":
			b.custom_minimum_size = STOP_SIZE
			b.size = STOP_SIZE
			b.position = node_pos(i) - STOP_SIZE / 2
		else:
			b.add_theme_font_override("font", UiTheme.font("head"))
			b.add_theme_font_size_override("font_size", NAME_FONT)
			for col in [
				"font_color",
				"font_hover_color",
				"font_focus_color",
				"font_pressed_color",
				"font_hover_pressed_color",
			]:
				b.add_theme_color_override(col, Ink.INK)
			b.add_theme_color_override("font_outline_color", Color(Ink.PAPER, 0.85))
			b.add_theme_constant_override("outline_size", 6)
		_empty_styles(b)
		b.pressed.connect(_activate.bind(i))
		b.focus_entered.connect(_on_focus.bind(i))
		b.gui_input.connect(_node_input.bind(i))
		b.mouse_entered.connect(_on_hover.bind(i))
		_plane.add_child(b)
		node_buttons.append(b)
	_top = _layer(_draw_top)
	if _pannable:
		_place_feature_decoration()
		_deco = _project_deco()
	else:
		_deco = _place_decoration()
	_build_panel()
	_build_report()
	_build_confirm()
	_help = CampaignHelp.new() # last: over everything
	add_child(_help)
	help.pressed.connect(_help.open)


## A plain Control over the map that only draws (the parchment is a child, so the ink must be one after it).
func _layer(painter: Callable) -> Control:
	var l := Control.new()
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.draw.connect(painter)
	_plane.add_child(l)
	return l


## The button draws nothing (a city its name, at the bottom of its box); its focus box is drawn by _draw_focus.
func _empty_styles(b: Button) -> void:
	for s in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		var st := StyleBoxEmpty.new()
		st.content_margin_bottom = 2.0
		b.add_theme_stylebox_override(s, st)


func _build_panel() -> void:
	var p := PanelContainer.new()
	p.name = "Panel"
	p.position = PANEL_RECT.position
	p.custom_minimum_size = PANEL_RECT.size
	p.size = PANEL_RECT.size
	p.clip_contents = true
	add_child(p)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	p.add_child(box)
	# The next-step line sits in a box of fixed height, so its text can never push End turn off the panel.
	_heading(box, "Next step")
	var top := Control.new()
	top.custom_minimum_size = Vector2(PANEL_TEXT_W, NEXT_H)
	top.clip_contents = true
	box.add_child(top)
	_next = _wrapped(top, UiTheme.INK, 0.0)
	_next.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_next.add_theme_font_override("font", UiTheme.font("bold"))
	var rule := HSeparator.new()
	rule.add_theme_color_override("separator", UiTheme.INK_DIM)
	box.add_child(rule)
	# Everything that varies in length (title, sections) scrolls in the space left over.
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_scroll)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 6)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(list)
	_title = UiTheme.heading(list, "")
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title.custom_minimum_size.x = SCROLL_TEXT_W
	_sub = UiTheme.label(list, "")
	_terrain_row = _flow(list, "GroundRow")
	_actions = _wrapped(list, UiTheme.INK, SCROLL_TEXT_W)
	_actions.add_theme_font_override("font", UiTheme.font("bold"))
	_msg = _wrapped(list, UiTheme.WARN, SCROLL_TEXT_W)
	var siege := _section(list, "siege", "Siege")
	_siege_who = _wrapped(siege, UiTheme.INK, SCROLL_TEXT_W)
	_siege = _flow(siege, "Siege")
	_siege_note = _wrapped(siege, UiTheme.INK_DIM, SCROLL_TEXT_W)
	var garrison := _section(list, "garrison", "Garrison")
	_garrison = _flow(garrison, "Garrison")
	_garrison_empty = _wrapped(garrison, UiTheme.INK_DIM, SCROLL_TEXT_W)
	_garrison_empty.text = "Nobody is inside."
	var army := _section(list, "army", "Army")
	_armies = VBoxContainer.new()
	_armies.name = "Armies"
	_armies.add_theme_constant_override("separation", 8)
	army.add_child(_armies)
	var buildings := _section(list, "buildings", "Buildings")
	_buildings = GridContainer.new()
	_buildings.name = "Buildings"
	_buildings.columns = 1
	_buildings.add_theme_constant_override("v_separation", 2)
	buildings.add_child(_buildings)
	for key: String in CampaignData.BUILDINGS:
		_make_cell(key)
	_building_row = HBoxContainer.new()
	_building_row.name = "Construction"
	_building_row.add_theme_constant_override("separation", 6)
	buildings.add_child(_building_row)
	_building_pic = CityScreen.picture_rect(36.0)
	_building_row.add_child(_building_pic)
	_building_row.add_child(Ink.Symbol.new("hourglass", Ink.INK, ICON))
	_building_turns = UiTheme.label(_building_row, "", WORD_FONT, UiTheme.INK)
	_assault = _panel_button(box, "Assault", _assault_pressed)
	_sally = _panel_button(box, "Sally out", _sally_pressed)
	_open_city = _panel_button(
		box,
		"Open city",
		func() -> void:
			_open(_focus_node),
	)
	_panel_button(box, "End turn", _ask_end_turn)


## A small heading in blood-red small caps: the words that say what a part of the panel is.
func _heading(parent: Node, text: String) -> Label:
	var l := UiTheme.label(parent, text, HEADING_FONT, UiTheme.BLOOD)
	l.name = "Heading"
	l.add_theme_font_override("font", UiTheme.font("head"))
	return l


## A part of the list: a box with its heading first, hidden until the panel has something to put in it.
func _section(list: Node, key: String, title: String) -> VBoxContainer:
	var s := VBoxContainer.new()
	s.name = key.capitalize() + "Section"
	s.add_theme_constant_override("separation", 4)
	_heading(s, title)
	list.add_child(s)
	_sections[key] = s
	return s


func _flow(parent: Node, node_name: String) -> HFlowContainer:
	var f := HFlowContainer.new()
	f.name = node_name
	f.custom_minimum_size.x = SCROLL_TEXT_W
	f.add_theme_constant_override("h_separation", 10)
	f.add_theme_constant_override("v_separation", 4)
	parent.add_child(f)
	return f


## One building of the list: its drawing, its name and "level / max".
func _make_cell(key: String) -> void:
	var cell := HBoxContainer.new()
	cell.name = key
	cell.mouse_filter = Control.MOUSE_FILTER_PASS
	cell.custom_minimum_size.x = SCROLL_TEXT_W
	cell.add_theme_constant_override("separation", 6)
	_buildings.add_child(cell)
	var pic := CityScreen.picture_rect(BUILDING_PIC)
	pic.name = "Picture"
	cell.add_child(pic)
	var title := UiTheme.label(cell, CampaignData.BUILDINGS[key].name, WORD_FONT, UiTheme.INK)
	title.name = "Name"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var level := UiTheme.label(cell, "", COUNT_FONT, UiTheme.INK)
	level.name = "Level"
	level.add_theme_font_override("font", UiTheme.font("bold"))
	_cells[key] = cell


## An icon with a word and a number: a Control named `node_name` (when given) holding an Ink.Symbol "Icon", a Label
## "Word" (`word`, left out when "") and a Label "Count" (`count`, left out when ""). The tooltip says more.
func _chip(
	parent: Node,
	kind: String,
	count: String,
	tip: String,
	colour := Ink.INK,
	text_colour := UiTheme.INK,
	node_name := "",
	word := "",
) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_PASS # a wheel over a chip still scrolls the list
	h.tooltip_text = tip
	h.add_theme_constant_override("separation", 4)
	if node_name != "":
		h.name = node_name
	var icon := Ink.Symbol.new(kind, colour, ICON)
	icon.name = "Icon"
	h.add_child(icon)
	if word != "":
		var w := UiTheme.label(h, word, WORD_FONT, text_colour)
		w.name = "Word"
	if count != "":
		var l := UiTheme.label(h, count, COUNT_FONT, text_colour)
		l.name = "Count"
		l.add_theme_font_override("font", UiTheme.font("bold"))
	parent.add_child(h)
	return h


static func _clear(box: Node) -> void:
	for ch in box.get_children():
		box.remove_child(ch)
		ch.queue_free()


func _wrapped(parent: Node, colour: Color, width := PANEL_TEXT_W) -> Label:
	var l := UiTheme.label(parent, "", UiTheme.FONT, colour)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = width
	return l


## Mouse convenience: the same actions have keys, so these never take focus away from the map.
func _panel_button(parent: Node, text: String, on_press: Callable) -> Button:
	var b := UiTheme.button(parent, text)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(on_press)
	return b


func _build_confirm() -> void:
	_confirm = ConfirmDialog.new()
	_confirm.opened.connect(lock.bind(true))
	_confirm.closed.connect(lock.bind(false))
	add_child(_confirm)
	_yes = _confirm.yes
	_no = _confirm.no


## The foe armies' marches on the faction whose turn it is, as screen points along the roads they will take (the same
## nodes as Campaign.path from the army to its target); one arrow each.
func attack_arrows() -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for m: Dictionary in _marks:
		var pts := PackedVector2Array()
		for cell: Vector2i in m.path:
			pts.append(node_pos_at(c.grid.centre(cell)))
		out.append(pts)
	return out


func report_open() -> bool:
	return _report.visible


func report_lines() -> PackedStringArray:
	var out := PackedStringArray()
	for l: Label in report_labels():
		out.append(l.text)
	return out


func report_labels() -> Array[Label]:
	var out: Array[Label] = []
	for l in _report_lines.get_children():
		out.append(l)
	return out


func report_close_button() -> Button:
	return _report_close


func report_rect() -> Rect2:
	return Rect2(_report.global_position, _report.size)


## A dismissable parchment panel in the corner of the map: who marches on you, one line each.
func _build_report() -> void:
	_report = PanelContainer.new()
	_report.name = "Report"
	_report.visible = false
	_report.position = MAP_RECT.position + Vector2(14, 14)
	add_child(_report)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	_report.add_child(box)
	UiTheme.heading(box, "Marching on you")
	_report_lines = VBoxContainer.new()
	box.add_child(_report_lines)
	_report_close = UiTheme.button(box, "Close", Vector2(120, 44))
	_report_close.focus_mode = Control.FOCUS_NONE # the map keeps the focus; Esc closes it too
	_report_close.pressed.connect(func() -> void: _report.visible = false)


## At the start of a turn (open), once for each campaign and turn: lists the foe armies marching on this faction's cities.
func _show_report() -> void:
	var key := "%d/%d" % [c.state.turn, c.state.current]
	if _report_camp == c and key == _report_key:
		return
	_report_camp = c
	_report_key = key
	_clear(_report_lines)
	for line in c.turn_report(c.state.current):
		var l := UiTheme.label(_report_lines, line)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 380
	_report.visible = _report_lines.get_child_count() > 0
	_report.reset_size()


## City buttons cover their castle (which grows with the keep) and the name under it.
func _place_cities() -> void:
	for n in node_buttons.size():
		var b := node_buttons[n]
		var city := c.state.city_at(n)
		if city < 0:
			continue
		var r := city_plate(n, c.state.cities[city].buildings.get("keep", 1))
		b.custom_minimum_size = r.size
		b.size = r.size
		b.position = r.position
		for s in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			(b.get_theme_stylebox(s) as StyleBoxEmpty).content_margin_top = r.size.y - NAME_H


## One pin per army; own armies of the faction whose turn it is also get a focusable, clickable Button on it. One
## army stands above its place, two side by side above it, 3 to RING_MAX fan out in a ring round it. With more, each
## faction's armies there share one pin (with a count badge), laid out the same way. Every pin is kept on the map (a generated map's pins stay on their places instead, and the
## frame clips them).
func _sync_pins() -> void:
	_pin_base.clear()
	_stacks.clear()
	for n in c.map().nodes.size():
		var ids := c.state.armies_on(c.node_cell(n))
		var p := node_pos(n)
		var city := c.state.city_at(n)
		var top := p.y # one pin: above the castle, or on the stop
		var mid := p # the ring's middle
		if city >= 0:
			var h := Ink.castle_size(c.state.cities[city].buildings.get("keep", 1)).y
			top = p.y + CASTLE_DROP - h - 2.0
			mid.y = p.y + CASTLE_DROP - h / 2.0
		var groups: Array = [] # the pins of the place: each an array of the ids sharing it
		for id in ids:
			var f: int = c.state.armies[c.army_index(id)].faction
			var g: Array = groups.filter(
				func(x: Array) -> bool:
					return ids.size() > RING_MAX and c.state.armies[c.army_index(x[0])].faction == f,
			)
			if g.is_empty():
				groups.append([id])
			else:
				g[0].append(id)
		var all := Rect2()
		for k in groups.size():
			var g: Array = groups[k]
			var w := _flag_w(g[0])
			var base := Vector2(p.x - (w + 22.0) / 2.0 + 4.0, top)
			if groups.size() == 2: # a pair side by side above the place, 8 px apart, clear of its name
				base.x = p.x - w - 22.0 if k == 0 else p.x + 16.0
			elif groups.size() > 2:
				var at := -PI / 2.0 + TAU * k / groups.size()
				# the pin's middle is (w + 6) / 2 right of its pole and 25 above its foot
				base = mid + Vector2(cos(at) * RING.x, sin(at) * RING.y) - Vector2((w + 6.0) / 2.0, -25.0)
			for id: int in g:
				_pin_base[id] = base
				if g.size() > 1:
					_stacks[id] = g
			all = _pin_rect(base, w) if k == 0 else all.merge(_pin_rect(base, w))
		if _pannable:
			continue # a generated map's pins stay on their places: the frame clips them with the rest
		var shift := MAP_RECT.end.min(all.end) - all.end # the place's pins together pushed back onto the map
		shift += MAP_RECT.position.max(all.position + shift) - (all.position + shift)
		for id in ids:
			_pin_base[id] += shift
	for id in _pins.keys():
		var i := c.army_index(id)
		if i < 0 or c.state.armies[i].faction != c.state.current:
			var b: Button = _pins[id]
			var had_focus := b.has_focus()
			_pins.erase(id)
			b.queue_free()
			b.focus_mode = Control.FOCUS_NONE
			if had_focus and _focus_node >= 0:
				node_buttons[_focus_node].grab_focus()
	for id: int in _pin_base:
		if c.state.armies[c.army_index(id)].faction != c.state.current:
			continue
		if not _pins.has(id):
			var b := Button.new()
			_empty_styles(b)
			b.focus_mode = Control.FOCUS_NONE if _locked else Control.FOCUS_ALL
			b.pressed.connect(_select.bind(id))
			b.focus_entered.connect(_on_pin_focus.bind(id))
			b.gui_input.connect(_pin_input.bind(id))
			_plane.add_child(b)
			_plane.move_child(b, _top.get_index() + 1)
			_pins[id] = b
		var r := pin_rect(id)
		var pin: Button = _pins[id]
		pin.custom_minimum_size = r.size
		pin.size = r.size
		pin.position = r.position


## The banner's width of an army's pin (its marker text and the flag round it).
func _flag_w(id: int) -> float:
	var font := UiTheme.font("bold")
	var tw := font.get_string_size(marker_text(id), HORIZONTAL_ALIGNMENT_LEFT, -1, MARK_FONT).x
	return Ink.banner_rect(Vector2.ZERO, tw).size.x


## Where a pin stuck at `base` with a banner `w` wide takes clicks: flag, pole and foot.
static func _pin_rect(base: Vector2, w: float) -> Rect2:
	var flag := Rect2(base.x, base.y - 58.0, w, 30.0) # Ink.banner_rect
	return Rect2(
		flag.position.x - 12.0,
		flag.position.y - 10.0,
		flag.size.x + 30.0,
		base.y - flag.position.y + 18.0,
	)


## Where an army's pin is, in this screen's coordinates.
func pin_rect(army_id: int) -> Rect2:
	return _pin_rect(_pin_base[army_id], _flag_w(army_id))


## How many armies share this army's pin (more than RING_MAX on its place), 0 when it has its own.
func stack_count(army_id: int) -> int:
	return _stacks.get(army_id, []).size()


## The army's banner is drawn: it has its own pin, or it is the one shown on a shared pin (the selected army if it is
## under it, else the first of them).
func pin_shown(army_id: int) -> bool:
	var stack: Array = _stacks.get(army_id, [])
	return stack.is_empty() or army_id == (selected if selected in stack else stack[0])


## Mountain ranges and forests from the map's seed: clusters around random centres, each symbol kept clear of the
## roads, the stops, every city's castle and name at the highest keep level (with room for banners above it), the
## burnt edge, and each other.
func _place_decoration() -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	rng.seed = c.map().seed
	var blocked := _deco_blocked()
	var inner := MAP_RECT.grow(-DECO_EDGE)
	var out: Array[Dictionary] = []
	for cluster in 22:
		var kind := "mountain" if cluster % 2 == 0 else "forest"
		var centre := Vector2(
			rng.randf_range(inner.position.x, inner.end.x),
			rng.randf_range(inner.position.y, inner.end.y),
		)
		for k in 22:
			var item := _deco_item(
				rng,
				kind,
				centre + Vector2(rng.randfn(0.0, 60.0), rng.randfn(0.0, 36.0)),
			)
			if _deco_clear(item, inner, blocked, out):
				out.append(item)
	out.sort_custom(
		func(a: Dictionary, b: Dictionary) -> bool:
			return a.pos.y < b.pos.y,
	)
	return out


## A generated map's mountains, woods and marsh: scattered inside feature circles the land grid's grounds make (hills
## draw mountains), laid out at the first view into `_deco_base` (and kept in map units, for _project_deco).
func _place_feature_decoration() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = c.map().seed
	var blocked := _deco_blocked(FEATURE_KEEP, FEATURE_HEAD)
	var inner := Rect2(node_pos_at(Vector2.ZERO), _map_size() * _zoom).grow(-DECO_EDGE)
	var placed: Array[Dictionary] = []
	for f: Dictionary in _ground_features():
		var kind: String = { hills = "mountain", forest = "forest", marsh = "marsh" }.get(f.ground, "")
		if kind == "": # a ground kind with no picture yet: no decoration, not a crash
			continue
		var at := node_pos_at(f.at)
		var rad: float = f.radius * _zoom
		for k in 120:
			var p := at + Vector2.from_angle(rng.randf() * TAU) * rad * sqrt(rng.randf())
			var item := _deco_item(rng, kind, p, FEATURE_SIZE)
			item.map_radius = rad / _zoom # the feature circle, in map units, not the drawing's own radius
			if _deco_clear(item, inner, blocked, placed, FEATURE_STOP_GAP, FEATURE_MARGIN):
				placed.append(item)
	for item in placed:
		item.map = (item.pos - _origin) / _zoom
	placed.sort_custom(
		func(a: Dictionary, b: Dictionary) -> bool:
			return a.pos.y < b.pos.y,
	)
	_deco_base = placed


## The land grid's hills, woods and marsh as feature circles {ground, at (map units), radius (map units)} for the ink
## drawing, a spread of up to `per_kind` circles a kind (MapGen leaves `map.features` empty for old readers).
func _ground_features() -> Array[Dictionary]:
	var perks := { hills = [], forest = [], marsh = [] }
	for y in range(0, c.grid.size.y, 2):
		for x in range(0, c.grid.size.x, 2):
			var g := c.grid.ground_at(Vector2i(x, y))
			if perks.has(g):
				perks[g].append(Vector2i(x, y))
	var out: Array[Dictionary] = []
	var per_kind := 10
	for g: String in perks:
		var cells: Array = perks[g]
		if cells.is_empty():
			continue
		var stride: int = maxi(1, cells.size() / per_kind)
		for i in range(0, cells.size(), stride):
			out.append({ ground = g, at = c.grid.centre(cells[i]), radius = 5.5 * CampaignData.MAP_CELL })
	return out


## The base decoration at the present view: positions follow the map, sizes the zoom.
func _project_deco() -> Array[Dictionary]:
	if not _pannable:
		return _deco
	var out: Array[Dictionary] = []
	var k := _zoom / _ref_zoom
	for b in _deco_base:
		var pos := node_pos_at(b.map)
		out.append(
			{
				kind = b.kind,
				pos = pos,
				size = b.size * k,
				seed = b.seed,
				centre = pos + (b.centre - b.pos) * k,
				radius = b.radius * k,
				map = b.map,
				map_radius = b.map_radius * k,
			},
		)
	return out


## One drawing: its foot or middle `pos`, a size and the circle that holds it.
func _deco_item(
	rng: RandomNumberGenerator,
	kind: String,
	pos: Vector2,
	sizes := Vector2(16.0, 30.0),
) -> Dictionary:
	var size := rng.randf_range(sizes.x, sizes.y)
	var item := { kind = kind, pos = pos, size = size, seed = rng.randi() }
	if kind == "mountain":
		item.centre = pos + Vector2(size * 0.3, -size * 0.55)
		item.radius = size * 1.45
	elif kind == "marsh":
		item.size = size * 0.8
		item.centre = pos
		item.radius = item.size + 10.0
	else:
		item.centre = pos + Vector2(0, -6.0)
		item.radius = size + 12.0
	return item


## The rects the decoration keeps out of: every city's plate at the highest keep level, with room above for banners.
func _deco_blocked(
	top_keep := CampaignData.BUILDINGS.keep.levels.size(),
	head := 92.0,
) -> Array[Rect2]:
	var blocked: Array[Rect2] = []
	var nodes: Array = c.map().nodes
	for n in nodes.size():
		if nodes[n].city != "":
			var r := city_plate(n, top_keep)
			blocked.append(
				Rect2(r.position.x, r.position.y - head, r.size.x + 60.0, r.size.y + head)
			)
	return blocked


func _deco_clear(
	item: Dictionary,
	inner: Rect2,
	blocked: Array[Rect2],
	placed: Array[Dictionary],
	stop_gap := STOP_SIZE.x,
	margin := DECO_MARGIN,
) -> bool:
	var ctr: Vector2 = item.centre
	var rad: float = item.radius
	if not inner.grow(-rad).has_point(ctr):
		return false
	for r in blocked:
		if _circle_hits_rect(ctr, rad + margin, r):
			return false
	for road: Array in c.map().roads:
		var q := Geometry2D.get_closest_point_to_segment(ctr, node_pos(road[0]), node_pos(road[1]))
		if q.distance_to(ctr) < rad + margin:
			return false
	for n in c.map().nodes.size():
		if node_pos(n).distance_to(ctr) < rad + stop_gap:
			return false
	for line in river_lines():
		for i in line.size() - 1:
			var q := Geometry2D.get_closest_point_to_segment(ctr, line[i], line[i + 1])
			if q.distance_to(ctr) < rad + Ink.RIVER_WIDTH:
				return false
	for o in placed:
		if (o.centre as Vector2).distance_to(ctr) < rad + o.radius:
			return false
	return true


static func _circle_hits_rect(centre: Vector2, radius: float, r: Rect2) -> bool:
	var q := centre.clamp(r.position, r.end)
	return q.distance_to(centre) < radius

# ---- input ----


func _unhandled_input(e: InputEvent) -> void:
	if c == null or not is_visible_in_tree():
		return
	if confirm_open or _locked: # the dialog closes itself on Esc
		return
	if e.is_action_pressed(&"campaign_help", false):
		_help.open()
	elif e.is_action_pressed(&"map_end_turn", false):
		_ask_end_turn()
	elif e.is_action_pressed(&"map_city", false):
		_open(_focus_node)
	elif e.is_action_pressed(&"ui_cancel", false) and _report.visible:
		_report.visible = false # Esc closes the report first
	elif (
		e.is_action_pressed(&"ui_cancel", false)
		and (selected >= 0 or not e.is_action_pressed(&"pause", false))
	):
		selected = -1 # Esc clears a selection first; with nothing selected it is the scene's menu key
		refresh()
	else:
		return
	get_viewport().set_input_as_handled()


func _node_input(e: InputEvent, n: int) -> void:
	if not e is InputEventMouseButton or not e.pressed or _locked:
		return
	if e.button_index != MOUSE_BUTTON_LEFT and e.button_index != MOUSE_BUTTON_RIGHT:
		_wheel(e) # the wheel zooms over a place too
		return
	get_viewport().set_input_as_handled() # the button's own press is swallowed: the click rule below is the only one
	if e.button_index == MOUSE_BUTTON_RIGHT:
		_deselect()
	elif e.button_index == MOUSE_BUTTON_LEFT:
		if e.double_click:
			_open(n)
			return
		say("")
		var own := _own_army_at(n)
		if own >= 0 and own != selected:
			selected = own # an own army standing there: select it
		elif selected >= 0 and _is_own_city(n) and not e.shift_pressed and c.state.armies[c.army_index(selected)].cell != c.node_cell(n):
			say("Shift + click marches into your own city; double click opens it.") # the first press of a double click must not march
		elif selected >= 0:
			_move_selected(n) # march (guards inside); on the army's own node only a besiegeable enemy city does anything
		refresh()


func _pin_input(e: InputEvent, _id: int) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT and not _locked:
		_deselect()
		get_viewport().set_input_as_handled()


func _deselect() -> void:
	if selected >= 0:
		selected = -1
		refresh()


## A right click on empty map deselects; the places and pins take their own clicks. Left click on empty map does nothing.
func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT and not _locked:
		_deselect()
		accept_event()
	elif e is InputEventMouseButton and e.pressed and not _locked:
		_wheel(e)
	elif (
		e is InputEventMouseMotion
		and _pannable
		and not _locked
		and (e.button_mask & (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_MIDDLE)) != 0
		and MAP_RECT.has_point(e.position)
	):
		pan_by(e.relative) # a drag on empty map (a place or a pin takes its own clicks)
		accept_event()


## The wheel zooms a generated map about the pointer.
func _wheel(e: InputEventMouseButton) -> void:
	if not _pannable or not MAP_RECT.has_point(e.global_position):
		return
	if e.button_index == MOUSE_BUTTON_WHEEL_UP:
		zoom_at(e.global_position, ZOOM_STEP)
	elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		zoom_at(e.global_position, 1.0 / ZOOM_STEP)
	else:
		return
	get_viewport().set_input_as_handled()


## The pointer over a place with an army selected puts the cursor there, so the march path shows.
func _on_hover(n: int) -> void:
	if selected >= 0 and not _locked:
		_hovering = true # the pointer is already there: the map must not move under it
		node_buttons[n].grab_focus()
		_hovering = false


func _on_focus(n: int) -> void:
	_focus_node = n
	if not _hovering:
		_reveal(n)
	say("")
	_scroll.scroll_vertical = 0
	_top.queue_redraw()
	_update_panel()


func _on_pin_focus(id: int) -> void:
	_on_focus(_node_at_cell(c.state.armies[c.army_index(id)].cell))


## A map node standing on this cell, the lowest index; -1 when none.
func _node_at_cell(cell: Vector2i) -> int:
	for n in c.map().nodes.size():
		if c.node_cell(n) == cell:
			return n
	return -1


func _select(id: int) -> void:
	say("")
	var stack: Array = _stacks.get(id, [])
	if selected in stack: # the shared pin of a crowded place (one faction's): each click steps to the next under it
		id = stack[(stack.find(selected) + 1) % stack.size()]
	selected = id
	refresh()


func _activate(n: int) -> void:
	say("")
	var own := _own_army_at(n)
	if own >= 0:
		selected = own
	elif selected >= 0:
		_move_selected(n)
	refresh()


func _move_selected(n: int) -> void:
	if selected < 0 or c == null or not c.state.pending_battle.is_empty() or not _glide.is_empty():
		return # nothing selected, a battle pending, or a march still gliding: no double move
	var a: Dictionary = c.state.armies[c.army_index(selected)]
	var to := c.node_cell(n)
	if to == a.cell and not _can_take_here(a):
		return
	if a.points <= 0.0:
		say("This army has no moves left this turn.")
		return
	if c.can_march(selected) != "":
		say(c.can_march(selected))
		return
	var p := c.plan(selected, to)
	if p.reason != "":
		say(p.reason)
		return
	var city := c.besieged_city(selected)
	if city >= 0 and to != a.cell and c.siege_of(city).armies == [selected]:
		var name: String = c.map().nodes[c.state.cities[city].node].city
		var id := selected
		ask(
			"Leave the siege of %s?" % name,
			"The ladders built are lost.",
			"Leave",
			"Stay",
			func() -> void: _march(id, n),
			true,
		)
		return
	_march(selected, n)


func _march(id: int, n: int) -> void:
	var a: Dictionary = c.state.armies[c.army_index(id)]
	var to := c.node_cell(n)
	var steps := c.grid.path(a.cell, to)
	var from: Vector2 = _pin_base.get(id, node_pos_at(c.grid.centre(a.cell)))
	c.move_army(id, to)
	refresh()
	_glide_along(id, steps, a.cell, from)
	army_moved.emit()


## An army standing on a city node that is not its faction's and not already besieged by it (the winner of a field
## battle there) may be sent to that same node: it besieges or takes the city.
func _can_take_here(a: Dictionary) -> bool:
	var city := c.state.city_at_cell(a.cell)
	return (
		city >= 0 and c.state.cities[city].owner != a.faction
		and c.state.cities[city].siege.get("faction", -1) != a.faction
	)


func _open(n: int) -> void:
	if _is_own_city(n):
		city_opened.emit(c.state.city_at(n))


## A city of the faction whose turn it is stands on node `n`.
func _is_own_city(n: int) -> bool:
	var city := c.state.city_at(n) if n >= 0 else -1
	return city >= 0 and c.state.cities[city].owner == c.state.current


func _ask_end_turn() -> void:
	ask("End turn?", "", "Yes", "No", end_turn_pressed.emit)


## The confirm dialog (ConfirmDialog): `on_yes` runs on yes; `safe` starts the focus on no.
func ask(title: String, text: String, yes: String, no: String, on_yes: Callable, safe := false) -> void:
	_confirm.open(title, text, yes, no, on_yes, safe)

# ---- the markers' walk ----


## The pin walks from where it stood along the cells to the cell it stopped at, then settles on its place there.
func _glide_along(id: int, steps: Array[Vector2i], last: Vector2i, from: Vector2) -> void:
	var pts: Array[Vector2] = [from]
	for s: Vector2i in steps.slice(1):
		pts.append(node_pos_at(c.grid.centre(s)))
		if s == last:
			break
	if pts.size() < 2:
		return
	pts[pts.size() - 1] = _pin_base.get(id, pts[pts.size() - 1])
	_glide[id] = pts[0]
	var tw := create_tween()
	tw.tween_method(
		func(t: float) -> void:
			var i := mini(floori(t), pts.size() - 2)
			_glide[id] = pts[i].lerp(pts[i + 1], t - i)
			_top.queue_redraw(),
		0.0,
		float(pts.size() - 1),
		GLIDE_TIME,
	)
	tw.finished.connect(
		func() -> void:
			_glide.erase(id)
			_top.queue_redraw(),
	)

# ---- drawing ----


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BACKDROP)
	draw_rect(MAP_RECT.grow(3.0), Color("#070805"))


## Roads, stops, mountains, forests and castles: redrawn on refresh only.
func _draw_ground() -> void:
	if c == null:
		return
	var ci := _ground
	var seed: int = c.map().seed
	var rivers := river_lines()
	for k in rivers.size():
		Ink.river_line(ci, rivers[k], seed + k * 11)
	for k in c.map().roads.size():
		var r: Array = c.map().roads[k]
		Ink.dotted(
			ci,
			PackedVector2Array([node_pos(r[0]), node_pos(r[1])]),
			Ink.FADED,
			seed + k,
			3.5,
			8.0,
			6.0,
		)
	for k in river_marks():
		Ink.river(ci, k.at, k.along, k.length, k.seed)
	for k in crossings():
		if k.bridge:
			Ink.bridge(ci, k.at, k.road, k.river, CROSSING_LEN, k.seed)
		else:
			Ink.ford(ci, k.at, k.road, CROSSING_LEN, k.seed)
	for d in _deco:
		match d.kind:
			"mountain":
				Ink.mountain(ci, d.pos, d.size, d.seed)
			"marsh":
				Ink.marsh(ci, d.pos, d.size, d.seed)
			_:
				Ink.forest(ci, d.pos, d.size, d.seed)
	var nodes: Array = c.map().nodes
	for n in nodes.size():
		var city := c.state.city_at(n)
		if city < 0:
			ci.draw_circle(node_pos(n), 6.0, Ink.PAPER, true, -1.0, true)
			ci.draw_arc(node_pos(n), 6.0, 0.0, TAU, 20, Ink.INK, 2.5, true)
			ci.draw_circle(node_pos(n), 1.8, Ink.INK, true, -1.0, true)
			continue
		var ct: Dictionary = c.state.cities[city]
		Ink.castle(
			ci,
			node_pos(n) + Vector2(0, CASTLE_DROP),
			ct.buildings.get("keep", 1),
			_colour(ct.owner),
			n,
		)
		var siege := c.siege_of(city)
		if not siege.is_empty():
			Ink.siege_mark(ci, city_plate(n, ct.buildings.get("keep", 1)), _colour(siege.faction), n)


## The marks on reachable places, the march path and the banner pins: redrawn when focus or armies move.
func _draw_top() -> void:
	if c == null:
		return
	var ci := _top
	for n in reachable():
		var city := c.state.city_at(n)
		var r := 14.0
		if city >= 0:
			r = Ink.castle_size(c.state.cities[city].buildings.get("keep", 1)).x / 2.0 + 12.0
		var at := node_pos(n) + (Vector2(0, CASTLE_DROP - r * 0.5) if city >= 0 else Vector2.ZERO)
		Ink.ring(ci, at, r, Color(Ink.FRESH, 0.75), 2.5, n)
		if _hostile(n, city):
			var p := node_pos(n) + Vector2(r * 0.7 + 8.0, -r * 0.7 - 8.0)
			Ink.line(
				ci,
				PackedVector2Array([p + Vector2(-7, -7), p + Vector2(7, 7)]),
				3.0,
				Ink.FRESH,
				n,
			)
			Ink.line(
				ci,
				PackedVector2Array([p + Vector2(7, -7), p + Vector2(-7, 7)]),
				3.0,
				Ink.FRESH,
				n + 1,
			)
	_draw_path(ci)
	var seed: int = c.map().seed
	var arrows := attack_arrows()
	for k in arrows.size():
		var pts := arrows[k]
		Ink.line(ci, pts, 5.0, Color(Ink.FRESH, 0.9), seed + k * 17, 1.4)
		_arrow_head(ci, pts)
	var font := UiTheme.font("bold")
	var order: Array = _pin_base.keys()
	order.sort_custom(
		func(a: int, b: int) -> bool:
			return (
				(a != selected and b == selected)
				or ((a == selected) == (b == selected) and _pin_base[a].y < _pin_base[b].y)
			),
	)
	for id: int in order:
		var a: Dictionary = c.state.armies[c.army_index(id)]
		var stack: Array = _stacks.get(id, [])
		if not pin_shown(id) and not _glide.has(id):
			continue # one pin per faction on a crowded place
		var col := _colour(a.faction)
		if a.faction == c.state.current and a.points <= 0.0:
			col = col.darkened(SPENT_DARKEN)
		var base: Vector2 = _glide.get(id, _pin_base[id])
		var flag := Ink.banner_pin(ci, base, col, marker_text(id), font, MARK_FONT, id == selected, id)
		_draw_pips(ci, flag, pin_pips(id))
		if not stack.is_empty() and not _glide.has(id):
			_draw_badge(ci, Vector2(flag.end.x + 10.0, flag.position.y), stack.size(), font)
	_draw_focus(ci)


## A count badge (how many armies share a pin) centred at `at`: a dark disc with the number in parchment colour.
func _draw_badge(ci: CanvasItem, at: Vector2, n: int, font: Font) -> void:
	ci.draw_circle(at, 15.0, Ink.INK, true, -1.0, true)
	ci.draw_circle(at, 15.0, Ink.FRESH, false, 2.0, true)
	var t := str(n)
	var tw := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, MARK_FONT).x
	ci.draw_string(font, at + Vector2(-tw / 2.0, 6.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, MARK_FONT, UiTheme.TEXT)


## The gamepad cursor on a node or a pin: gold between two dark lines, so it shows on parchment and on dark flags.
func _draw_focus(ci: CanvasItem) -> void:
	var f := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	if _locked or f == null or not (f in node_buttons or f in _pins.values()):
		return
	var r := Rect2(f.position, f.size).grow(2.0)
	ci.draw_rect(r.grow(3.5), Color(Ink.INK, 0.85), false, 3.0)
	ci.draw_rect(r, UiTheme.GOLD, false, 4.0)
	ci.draw_rect(r.grow(-3.0), Color(Ink.INK, 0.6), false, 2.0)


## The selected army's march as fresh red ink: solid as far as it gets this turn, dashed beyond, an arrowhead at
## the end.
func _draw_path(ci: CanvasItem) -> void:
	var pts := path_points()
	if pts.is_empty():
		return
	var a: Dictionary = c.state.armies[c.army_index(selected)]
	var ends: Array[int] = c.plan(selected, c.node_cell(_focus_node)).ends
	var at: int = ends[0] if not ends.is_empty() else 0
	var reach := PackedVector2Array()
	var rest := PackedVector2Array()
	for k in pts.size():
		if k <= at:
			reach.append(pts[k])
		if k >= at:
			rest.append(pts[k])
	if reach.size() > 1:
		Ink.line(ci, reach, 6.0, Ink.FRESH, selected * 31 + _focus_node, 1.4)
	if rest.size() > 1:
		Ink.dotted(ci, rest, Color(Ink.FRESH, 0.7), selected + _focus_node, 4.0, 10.0, 8.0)
	_arrow_head(ci, pts)


## The arrowhead at the end of a march drawn as the points `pts`, in fresh red ink.
func _arrow_head(ci: CanvasItem, pts: PackedVector2Array) -> void:
	var tip := pts[pts.size() - 1]
	var dir := (tip - pts[pts.size() - 2]).normalized()
	tip -= dir * 10.0
	var side := dir.orthogonal() * 9.0
	ci.draw_colored_polygon(
		PackedVector2Array([tip + dir * 6.0, tip - dir * 12.0 + side, tip - dir * 12.0 - side]),
		Ink.FRESH,
	)


## A strength mark under a banner's flag `flag`: a small parchment tag with `pips` ink dots (Campaign.strength_pips).
func _draw_pips(ci: CanvasItem, flag: Rect2, pips: int) -> void:
	var tag := Rect2(0.0, flag.end.y + 3.0, pips * PIP_STEP + 6.0, 14.0)
	tag.position.x = flag.get_center().x - tag.size.x / 2.0
	ci.draw_rect(tag, Color(Ink.PAPER, 0.95))
	ci.draw_rect(tag, Ink.INK, false, 1.5)
	for k in pips:
		ci.draw_circle(tag.position + Vector2(3.0 + PIP_STEP * (k + 0.5), 7.0), 3.6, Ink.INK, true, -1.0, true)

# ---- the side panel ----


func _update_panel() -> void:
	if c == null or _title == null:
		return
	_next.text = _next_text()
	var n := _focus_node
	if n < 0:
		return
	var city := c.state.city_at(n)
	var me := c.state.current
	_clear(_garrison)
	_clear(_siege)
	_clear(_terrain_row)
	var ground: String = c.map().nodes[n].ground
	_chip(
		_terrain_row,
		ground,
		"",
		CampaignData.GROUND[ground].name,
		Ink.INK,
		UiTheme.INK,
		"Ground",
		"Ground: " + CampaignData.GROUND[ground].name,
	)
	_clear(_armies)
	var has_city := city >= 0
	(_sections.buildings as Control).visible = has_city
	(_sections.garrison as Control).visible = has_city
	(_sections.siege as Control).visible = false
	_building_row.visible = false
	if has_city:
		var ct: Dictionary = c.state.cities[city]
		_title.text = c.map().nodes[n].city
		_sub.text = _faction_name(ct.owner)
		_sub.add_theme_color_override("font_color", _colour(ct.owner).darkened(0.45))
		_update_buildings(ct)
		var g := Regiments.men(ct.garrison_regiments)
		if ct.owner == me:
			_troop_cards(_garrison, ct.garrison_regiments, "", _colour(ct.owner))
			_garrison_empty.visible = ct.garrison_regiments.is_empty()
		else:
			_garrison_empty.visible = false
			_chip(
				_garrison,
				"helm",
				"about %d" % _rough(g),
				"Garrison, about %d troops" % _rough(g),
				Ink.INK,
				UiTheme.INK,
				"",
				"Troops",
			)
		_siege_section(city)
	else:
		_title.text = "Road"
		_sub.text = ""
	_sub.visible = _sub.text != ""
	for id in c.state.armies_on(c.node_cell(n)):
		_army_block(id)
	if selected >= 0 and c.state.armies[c.army_index(selected)].cell != c.node_cell(n):
		_army_block(selected)
	(_sections.army as Control).visible = _armies.get_child_count() > 0
	_actions.text = "\n".join(_action_lines(n, city))
	_actions.visible = _actions.text != ""
	_open_city.visible = has_city and c.state.cities[city].owner == me
	var besieged: Dictionary = c.siege_of(city) if has_city else { }
	_assault.visible = not besieged.is_empty() and besieged.faction == me
	_sally.visible = not besieged.is_empty() and c.state.cities[city].owner == me
	if _assault.visible:
		_assault.disabled = not c.can_assault(city)
		_assault.tooltip_text = (
			"Storm the walls"
			if not _assault.disabled
			else "Build %d ladders first (or bring an army that breaks walls)"
			% CampaignData.LADDERS_TO_ASSAULT
		)
	if _sally.visible:
		_sally.disabled = not c.can_sally(city)
		_sally.tooltip_text = (
			"Fall on the besiegers in the open"
			if not _sally.disabled
			else "No sally now: the city sallies once a round and needs men inside"
		)


## The grid of building drawings with "level / max" beside each; a building under construction gets its own line.
func _update_buildings(ct: Dictionary) -> void:
	for key: String in CampaignData.BUILDINGS:
		var info: Dictionary = CampaignData.BUILDINGS[key]
		var level: int = ct.buildings.get(key, 0)
		var cell: Control = _cells[key]
		(cell.find_child("Picture", true, false) as TextureRect).texture = CityScreen.picture(
			key,
			level,
		)
		(cell.find_child("Level", true, false) as Label).text = "%d / %d" % [level, info.levels.size()]
		cell.tooltip_text = "%s, level %d of %d" % [info.name, level, info.levels.size()]
	if not ct.building.is_empty():
		var key: String = ct.building.key
		var left: int = ct.building.turns_left
		_building_row.visible = true
		_building_pic.texture = CityScreen.picture(key, ct.buildings.get(key, 0) + 1)
		_building_turns.text = "%d %s left" % [left, "turn" if left == 1 else "turns"]
		_building_row.tooltip_text = "Building %s: %d turns left" % [CampaignData.BUILDINGS[key].name, left]


## Compact unit cards, one per regiment in their order (phase E Task 16), in the colour of `col`: the men and a bar of
## men over a full regiment. `hero` (a unit key or "") is a card of one first.
func _troop_cards(parent: Node, regs: Array, hero: String, col: Color) -> void:
	if hero != "":
		_card(parent, hero, 1, col)
	for r: Dictionary in regs:
		_card(parent, r.key, r.men, col)


func _card(parent: Node, key: String, n: int, col: Color) -> UnitCard:
	var card := UnitCard.new()
	card.compact = true
	card.hover_light = false # it does nothing on a click: it must not look like a button
	card.mouse_filter = Control.MOUSE_FILTER_PASS # a wheel over a card still scrolls the list
	card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var full := Regiments.size_of(key)
	card.set_troop(GameData.UNITS[key].icon, n, n / float(full), 0, col)
	card.tooltip_text = "%s: %d" % [GameData.UNITS[key].name, n] + (" of %d" % full if full > 1 else "")
	parent.add_child(card)
	return card


## "+0.5 per turn, next in 3 turns" for the siege of a city (what is wrong when none is coming).
func ladder_eta_text(city: int) -> String:
	var e := c.ladder_eta(city)
	if e.turns < 0:
		return "No more ladders can be built" if e.per_turn > 0.0 else "No troops to build ladders"
	return "+%s per turn, next in %d %s" % [
		snappedf(e.per_turn, 0.01),
		e.turns,
		"turn" if e.turns == 1 else "turns",
	]


## The Siege section: who besieges, turns of siege, food left, ladders built over the ladders needed and how fast.
func _siege_section(city: int) -> void:
	var s := c.siege_of(city)
	if s.is_empty():
		return
	(_sections.siege as Control).visible = true
	var ct: Dictionary = c.state.cities[city]
	_siege_who.text = "Besieged by %s" % _faction_name(s.faction)
	_chip(
		_siege,
		"hourglass",
		str(s.turns),
		"The siege has lasted %d turns" % s.turns,
		Ink.INK,
		UiTheme.INK,
		"Turns",
		"Turns",
	)
	var hungry: bool = ct.food <= 0
	_chip(
		_siege,
		"food",
		str(ct.food),
		"Starving: the garrison loses men every turn" if hungry else "Food: %d turns left" % ct.food,
		Ink.INK,
		UiTheme.WARN if hungry else UiTheme.INK,
		"Food",
		"Food",
	)
	var built := c.ladders(city)
	_chip(
		_siege,
		"ladder",
		"%d / %d" % [built, CampaignData.LADDERS_TO_ASSAULT],
		"Ladders built: %d. %d are needed to assault, or an army that breaks walls. %s."
		% [built, CampaignData.LADDERS_TO_ASSAULT, ladder_eta_text(city)],
		Ink.INK,
		UiTheme.INK,
		"Ladders",
		"Ladders",
	)
	_siege_note.text = ladder_eta_text(city)


## One army of the Army section: its faction's banner and name (leader, hero, or faction), then (own army) its troops as cards and its moves left,
## or (another faction's) the rough count. Shown for the armies on the focused node and for the selected one.
func _army_block(id: int) -> void:
	var a: Dictionary = c.state.armies[c.army_index(id)]
	var block := VBoxContainer.new()
	block.name = "Army%d" % id
	block.add_theme_constant_override("separation", 4)
	_armies.add_child(block)
	var tip := c.army_name(id)
	if a.leader != "" or a.hero != "": # else the name already is "<faction> army"
		tip += ", %s army" % _faction_name(a.faction)
	var col := _colour(a.faction)
	_chip(block, "banner", "", tip + (", selected" if id == selected else ""), col, UiTheme.INK, "", c.army_name(id))
	var f := _flow(block, "Troops")
	if a.faction != c.state.current:
		_chip(f, "helm", marker_text(id), tip, Ink.INK, UiTheme.INK, "", "Troops")
		return
	_troop_cards(f, a.regiments, a.hero, col)
	_chip(
		f,
		"march",
		"%d/%d" % [floori(a.points), floori(CampaignData.ARMY_POINTS)],
		"Moves left: %d of %d" % [floori(a.points), floori(CampaignData.ARMY_POINTS)],
		Ink.INK,
		UiTheme.INK,
		"",
		"Moves",
	)


## The city the focused node holds if it is under siege, else -1.
func _sieged_focus() -> int:
	var city := c.state.city_at(_focus_node) if _focus_node >= 0 else -1
	return city if city >= 0 and not c.siege_of(city).is_empty() else -1


func _assault_pressed() -> void:
	var city := _sieged_focus()
	if city >= 0 and not c.assault(city).is_empty():
		refresh()
		army_moved.emit()


func _sally_pressed() -> void:
	var city := _sieged_focus()
	if city >= 0 and not c.sally(city).is_empty():
		refresh()
		army_moved.emit()


## The map nodes of the cities under siege (each carries the besiegers' tents).
func sieged_nodes() -> Array[int]:
	var out: Array[int] = []
	for i in c.state.cities.size():
		if not c.siege_of(i).is_empty():
			out.append(c.state.cities[i].node)
	return out


func assault_button() -> Button:
	return _assault


func sally_button() -> Button:
	return _sally


## What to do next: pick an army, or where to march; in a siege, what the siege wants.
func _next_text() -> String:
	if selected >= 0:
		var besieged := c.besieged_city(selected)
		if besieged >= 0:
			var name: String = c.map().nodes[c.state.cities[besieged].node].city
			if c.can_assault(besieged):
				return "%s: the siege is ready. Assault now, or wait." % name
			return "Besieging %s. Ladders: %s." % [name, ladder_eta_text(besieged)]
	else:
		for i in c.state.cities.size():
			if c.state.cities[i].owner == c.state.current and not c.siege_of(i).is_empty():
				var name: String = c.map().nodes[c.state.cities[i].node].city
				return "%s is besieged: sally out, or hold." % name
	if selected < 0:
		for a: Dictionary in c.state.armies:
			if a.faction == c.state.current:
				return "Select an army: click its banner."
		return "No army in the field."
	var a: Dictionary = c.state.armies[c.army_index(selected)]
	if a.points <= 0.0:
		return "This army has marched this turn."
	return "Choose where to march: left click a place."


func _action_lines(n: int, city: int) -> Array[String]:
	var out: Array[String] = []
	var own := _own_army_at(n)
	if own >= 0 and own != selected:
		out.append("Select this army")
	elif selected >= 0 and own < 0:
		var a: Dictionary = c.state.armies[c.army_index(selected)]
		var p := c.plan(selected, c.node_cell(n))
		if c.node_cell(n) == a.cell or p.cells.is_empty():
			pass
		elif a.points <= 0.0:
			out.append("No moves left this turn")
		else:
			var turns: int = p.ends.size()
			out.append(
				"%s (%d steps, %s)"
				% [
					"Attack" if _hostile(n, city) else "March here",
					p.cells.size() - 1,
					"this turn" if turns <= 1 else "%d turns" % turns,
				],
			)
	return out # "Open the city" is the plate below, not a line

# ---- helpers ----


func _hostile(n: int, city: int) -> bool:
	if (
		city >= 0 and c.state.cities[city].owner >= 0
		and c.state.cities[city].owner != c.state.current
	):
		return true
	for id in c.state.armies_on(c.node_cell(n)):
		if c.state.armies[c.army_index(id)].faction != c.state.current:
			return true
	return false


func _own_army_at(n: int) -> int:
	for id in c.state.armies_on(c.node_cell(n)):
		if c.state.armies[c.army_index(id)].faction == c.state.current:
			return id
	return -1


func _colour(faction: int) -> Color:
	return c.faction_colour(faction)


func _faction_name(faction: int) -> String:
	return c.faction_name(faction)


func _rough(n: int) -> int:
	return maxi(ROUND, roundi(n / float(ROUND)) * ROUND)
