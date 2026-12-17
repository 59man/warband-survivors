class_name MapScreen
extends Control
## The campaign map (phase D Task 7): the 3D living map (view/map_view.gd) inside a SubViewport with a CameraRig, and the
## side panel around it (Total War style). The map reads the campaign and changes it only through Campaign calls
## (move_army, attack_army); ending the turn and opening a city are signals for the scene around it.
##
## Clicks (Total War rules; mouse and keyboard only, the pad path is phase 11): the left button selects. Left on one of
## your armies selects it (again on the same cell: the next army there), left on a town selects the town (the panel
## describes it, double click opens your own), left on anything else selects nothing; a double click on empty ground
## centres the camera. The right button orders the selected army with one click: on land or a town it marches (a foe or
## neutral town is besieged on arrival), on a foe army you can see it attacks; with nothing selected it does nothing.
## With an army selected the mouse held still for `HOVER_WAIT` s shows the march (`hover_at`, planned once per cell);
## `hover_action` says what a right click there would do. Esc deselects. The wheel zooms, a drag on empty land (or the
## middle button) pans.
##
## The fog shown is `viewer()`'s: the faction whose turn it is when a person plays it, else the last person's. Towns are
## drawn only where `known_city` knows them, foe armies only where `sees_army` sees them.
##
## Playback: after `advance()` the scene calls `play(moves)` (Campaign.take_moves) and the armies walk one after another
## (a person's walks 0.8 s, a computer's inside the viewer's sight 0.4 s); any click skips to the end. The rules never
## wait for the playback.
##
## The top bar is an iron plate (faction, turn, gold, income, Help); the side panel has small headings (Siege, Garrison,
## Army, Buildings) over its parts and shows troops as compact UnitCards (`headings()` lists the ones showing). A
## report panel ("Marching on you") lists foe armies the viewer sees marching on its cities; red arrows mark them on the
## 3D view. Esc clears a selection first, then it is the scene's menu key.

signal end_turn_pressed
signal city_opened(city: int)
signal camp_opened(army: int) # a horde army's camp screen (phase 8 Part 3 Task 4): the scene opens CityScreen.open_camp
## An army was moved by the person; the scene asks the campaign what comes next (a battle may be pending).
signal army_moved
signal menu_pressed # the Game menu plate in the top bar (the scene opens its in-game menu, as Esc does)
signal level_up(army: int) # the hero card's Level up plate: the scene opens the level-up panel

const TOP_RECT := Rect2(16, 8, 1248, 52) # the iron top bar
const MAP_RECT := Rect2(16, 68, 930, 716)
const PANEL_RECT := Rect2(962, 68, 302, 716)
const HOVER_WAIT := 0.1 # s the mouse must be still before the march is planned and shown
const PANEL_TEXT_W := 248.0 # PANEL_RECT width less the panel's content margins: wider text pushes the frame off screen
const NEXT_H := 56.0 # two lines of the next-step text (the siege line has its own words in the Siege section)
const SCROLL_TEXT_W := 226.0 # PANEL_TEXT_W less the scroll bar
const NO_CELL := Vector2i(-1, -1)
const CAMERA_PITCH := 60.0 # degrees: steeper than the battle camera, to read the land from above
const CAMERA_MIN := 60.0 # metres
const CAMERA_START := 200.0 # metres: an army's sight round it fills the view; the wheel zooms out to the whole map
const ROUND := 100 # other factions' armies are shown rounded to this
const NAME_FONT := 22
const ICON := 26.0 # a siege, ground or moves icon in the panel
const WORD_FONT := 18 # the word beside an icon
const HEADING_FONT := 20
const COUNT_FONT := 20
const BUILDING_PIC := 40.0 # a row of the Buildings list: drawing, name, "level / max"
const BACKDROP := Color("#14160f")
const DRAG_PX := 6.0 # a left drag past this many pixels pans instead of clicking
const WHEEL_STEP := 1.18 # one wheel notch's zoom factor
const OWN_WALK_SECS := 0.8 # a person's army walks its turn-length in this long
const FOE_WALK_SECS := 0.4 # a computer's army inside the viewer's sight

var c: Campaign
var selected := -1 # army id, -1 = none
var confirm_open: bool:
	get:
		return _confirm != null and _confirm.is_open

var _view: MapView
var _rig: CameraRig
var _sub: SubViewport
var _container: SubViewportContainer
var _marks_layer: Control
var _focus_cell := NO_CELL # the cell the side panel describes
var _hover_cell := NO_CELL # the cell whose plan is drawn (planned once per cell)
var _plan: Dictionary = { } # the plan drawn now ({cells, ends} or {})
var _marks: Array[Dictionary] = [] # Campaign.attack_marks(viewer()), worked out in refresh
var _locked := false
var _left_down := false
var _hover_local := Vector2.ZERO # the still mouse, in map coordinates
var _hover_timer: Timer
var _mid_down := false
var _dragged := false
var _double := false
var _press_px := Vector2.ZERO
var _centred_on: Campaign # the campaign the camera was centred for: reopening keeps the view
var _playing := false
var _skip := false
var _play_queue: Array = []
var _walking := false
var _walk_node: Node3D
var _walk_pts: Array[Vector3] = []
var _walk_t := 0.0
var _walk_secs := 0.0

# panel widgets
var _sections := { } # key to the section box of the panel's list, in the order shown
var _next: Label
var _title: Label
var _sub_label: Label
var _terrain_row: HFlowContainer
var _siege_who: Label
var _siege_note: Label
var _garrison_empty: Label
var _buildings: GridContainer
var _camp_guards: HFlowContainer
var _camp_loot: Label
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
# top bar labels
var _bar_flag: Ink.Symbol
var _bar_faction: Label
var _bar_turn: Label
var _bar_gold: Label
var _bar_bones: Label
var _bar_bone_icon: Ink.Symbol
var _bar_meat: Label # a meat faction's store (the Beasts, phase 8 Part 3); hidden for the others
var _bar_meat_icon: Ink.Symbol
var _bar_income: Label
var _bar_converts: Label # a converts faction's pool (the Cult, phase 8 Part 4); hidden for the others
var _bar_converts_icon: Ink.Symbol
var _place: Button # "Place converts" (phase 8 Part 4 Task 2): the selected army's, or the town's garrison
var _encamp: Button # a horde army's Encamp and Raid orders (phase 8 Part 3 Task 4)
var _raid: Button
var _open_camp: Button


## Show a campaign for the faction whose turn it is. The camera goes to that faction's home on the first open of a campaign.
func open(camp: Campaign) -> void:
	c = camp
	if _view == null:
		_build()
	selected = -1
	_clear_plan()
	_playing = false
	_skip = false
	_play_queue.clear()
	_walking = false
	_walk_node = null
	set_process(false)
	say("")
	_confirm.close()
	lock(false)
	var home: int = c.state.factions[c.state.current].home
	_focus_cell = c.node_cell(home)
	if _centred_on != camp: # only the first open of a campaign
		_centred_on = camp
		_rig.focus = c.grid.centre(_focus_cell)
	refresh()
	_show_report()


## Redraw everything from the campaign state: the 3D view (fog, towns, armies), the marks and the side panel.
func refresh() -> void:
	if c == null or _view == null:
		return
	if selected >= 0:
		var i := c.army_index(selected)
		if i < 0 or c.state.armies[i].faction != c.state.current:
			selected = -1
			_clear_plan()
	var f: Dictionary = c.state.factions[c.state.current]
	var colour := c.faction_colour(c.state.current)
	_bar_faction.text = c.faction_name(c.state.current)
	_bar_faction.add_theme_color_override("font_color", colour.lightened(0.35))
	_bar_flag.colour = colour
	_bar_flag.queue_redraw()
	_bar_turn.text = "Turn %d" % c.state.turn
	_bar_gold.text = "Gold %d" % f.gold
	var cur := c.state.current
	var bones := c.bones(cur) if CampaignData.economy(c.faction_kind(cur)).get("bones", false) else -1
	_bar_bone_icon.visible = bones >= 0
	_bar_bones.visible = bones >= 0
	_bar_bones.text = "Bones %d" % bones if bones >= 0 else ""
	var meat := c.meat(cur) if CampaignData.economy(c.faction_kind(cur)).get("meat", false) else -1
	_bar_meat_icon.visible = meat >= 0
	_bar_meat.visible = meat >= 0
	_bar_meat.text = "Meat %d" % meat if meat >= 0 else ""
	var converts := c.converts_of(cur) if CampaignData.economy(c.faction_kind(cur)).get("converts", false) else -1
	_bar_converts_icon.visible = converts >= 0
	_bar_converts.visible = converts >= 0
	_bar_converts.text = "Converts %d" % converts if converts >= 0 else ""
	if bones >= 0: # a bones faction pays no upkeep: the line tells the binding its men fill instead (phase 8 Part 2)
		_bar_income.text = "%+d per turn, binding %d / %d" % [c.income(cur), c.bound(cur), c.binding(cur)]
		_bar_income.add_theme_color_override(
			"font_color",
			UiTheme.BAR_WARN if c.bound(cur) >= c.binding(cur) else UiTheme.DIM,
		)
	else:
		var up := c.upkeep(cur)
		_bar_income.text = "%+d per turn, -%d upkeep" % [c.income(cur), up]
		_bar_income.add_theme_color_override("font_color", UiTheme.BAR_WARN if f.gold + c.income(cur) < up else UiTheme.DIM)
	_bar_income.tooltip_text = UiTheme.upkeep_tip(c, cur)
	_refresh_view()
	_sync_marks()
	_update_panel()
	_marks_layer.queue_redraw()


## The faction whose fog is shown: the current faction if a person plays it, else the last person's.
func viewer() -> int:
	if c == null:
		return -1
	if c.is_human(c.state.current):
		return c.state.current
	var last := -1
	for i in c.state.factions.size():
		if c.is_human(i):
			last = i
	return last


## The building set kind of the faction whose panel is shown (viewer; "" when nobody plays). Phase 8 Part 1.
func _viewer_kind() -> String:
	var v := viewer()
	if v < 0 or v >= c.state.factions.size():
		return ""
	return c.state.factions[v].key


## The cell the side panel describes.
func focus_cell() -> Vector2i:
	return _focus_cell


## Puts the side panel (and the camera) on the cell of map node `n` (the tests and the dev shots order places by node).
func focus_node(n: int) -> void:
	if c == null or n < 0:
		return
	_focus_cell = c.node_cell(n)
	_rig.focus = c.grid.centre(_focus_cell)
	refresh()


## Selects an army by id (the tests and dev shots use it in place of the old banner click).
func select_army(id: int) -> void:
	if c == null or c.army_index(id) < 0:
		return
	selected = id
	_clear_plan()
	refresh()


## Puts the camera (and the panel) on a land cell, so a test can click it.
func focus_on_cell(cell: Vector2i) -> void:
	if c == null or not c.grid.inside(cell):
		return
	_focus_cell = cell
	_rig.focus = c.grid.centre(cell)
	refresh()


## Points the camera at a map-units spot without rebuilding the view (the `--map-perf` pan; the fog, towns and armies
## stay as they are). Does nothing before the view is built.
func pan_to(p: Vector2) -> void:
	if _rig != null:
		_rig.focus = p


## The screen point (this control's coordinates) the map cell `cell` is drawn at.
func screen_of(cell: Vector2i) -> Vector2:
	return node_pos_at(c.grid.centre(cell))


## Where a map node's cell is drawn on screen.
func node_pos(n: int) -> Vector2:
	return screen_of(c.node_cell(n))


## Where a point of the map (map units) is drawn on screen, at the land's height there.
func node_pos_at(p: Vector2) -> Vector2:
	if _rig == null or _view == null or not _rig.camera.is_inside_tree():
		return MAP_RECT.position
	var y := _view.ground_height_at(p)
	return MAP_RECT.position + _rig.camera.unproject_position(Vector3(p.x, y, p.y))


## The map control (the SubViewportContainer): the focus target that keeps the map in the pad / keyboard focus chain.
func map_control() -> Control:
	return _container


## The selected army's shown march to its target as screen points, empty when nothing is shown.
func path_points() -> PackedVector2Array:
	var pts := PackedVector2Array()
	if _plan.is_empty():
		return pts
	for s: Vector2i in _plan.cells:
		pts.append(node_pos_at(c.grid.centre(s)))
	return pts


## The map nodes the selected army can still reach this turn (used by the panel and tests).
func reachable() -> Array[int]:
	var out: Array[int] = []
	if selected < 0:
		return out
	var a: Dictionary = c.state.armies[c.army_index(selected)]
	for n in c.map().nodes.size():
		var cell := c.node_cell(n)
		var cells := c.grid.path(a.cell, cell)
		if cell != a.cell and not cells.is_empty() and c.grid.path_cost(cells) <= a.points:
			out.append(n)
	return out


## The foe armies' marches on the viewer, as screen points along the way they will take (the same cells as
## Campaign.attack_marks); one polyline each, drawn as red marks over the 3D view.
func attack_arrows() -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for m: Dictionary in _marks:
		var pts := PackedVector2Array()
		for cell: Vector2i in m.path:
			pts.append(node_pos_at(c.grid.centre(cell)))
		out.append(pts)
	return out


## Plays the walks of a campaign advance (`Campaign.take_moves`): a person's army 0.8 s a turn-length, a computer's inside
## the viewer's sight 0.4 s, one after another. Any click skips to the end.
func play(moves: Array) -> void:
	if moves.is_empty() or _view == null:
		return
	if _playing:
		_play_queue.append_array(moves)
		return
	_play_queue.assign(moves)
	_playing = true
	_skip = false
	set_process(true)
	_play_next()


## Whether a playback is running.
func playing() -> bool:
	return _playing


## Skips the rest of the playback and settles every army on its final cell.
func skip_playback() -> void:
	_skip = true
	_walking = false
	_walk_node = null
	_play_queue.clear()
	_finish_play()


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


## Stops the map taking input (a menu or panel is on top). Unlocking puts the focus back on the map.
func lock(on: bool) -> void:
	_locked = on
	if not on and _container != null and is_inside_tree():
		_container.grab_focus()


## What an army's marker says: exact for the faction whose turn it is, rounded ("about 700") for the others.
func marker_text(army_id: int) -> String:
	var a: Dictionary = c.state.armies[c.army_index(army_id)]
	var n := Regiments.men(a.regiments)
	if a.faction == c.state.current:
		return str(n)
	return "about %d" % _rough(n)


## The strength pips of an army (Campaign.strength_pips), as the map shows them.
func pips_of(id: int) -> int:
	return c.strength_pips(id)


## Scrolls the panel's list to its end, or back to its top (the dev shots look at the buildings at the end).
func scroll_panel_to_end(end := true) -> void:
	await get_tree().process_frame
	_scroll.scroll_vertical = int(_scroll.get_v_scroll_bar().max_value) if end else 0


## The red-ink marks, worked out once per state change (a path search per army).
func _sync_marks() -> void:
	_marks = c.attack_marks(viewer())


func bar_text() -> String:
	var parts: Array[String] = [_bar_faction.text, _bar_turn.text, _bar_gold.text]
	if _bar_bones.visible: # a bones faction shows its store between the gold and the income line (phase 8 Part 2)
		parts.append(_bar_bones.text)
	if _bar_meat.visible: # a meat faction shows its store too (the Beasts, phase 8 Part 3)
		parts.append(_bar_meat.text)
	if _bar_converts.visible: # a converts faction shows its pool too (the Cult, phase 8 Part 4)
		parts.append(_bar_converts.text)
	parts.append(_bar_income.text)
	return " ".join(parts)


# ---- building ----

func _build() -> void:
	theme = UiTheme.make()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bar := UiTheme.top_bar(self, TOP_RECT)
	_bar_flag = Ink.Symbol.new("banner", Ink.INK, 30.0)
	bar.add_child(_bar_flag)
	_bar_faction = UiTheme.label(bar, "", UiTheme.TITLE, UiTheme.TEXT)
	_bar_faction.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(Ink.Symbol.new("hourglass", UiTheme.TEXT, 26.0))
	_bar_turn = UiTheme.label(bar, "", 22, UiTheme.TEXT)
	bar.add_child(Ink.Symbol.new("coin", UiTheme.TEXT, 26.0))
	_bar_gold = UiTheme.label(bar, "", 22, UiTheme.TEXT)
	_bar_bone_icon = Ink.Symbol.new("bone", UiTheme.TEXT, 26.0)
	bar.add_child(_bar_bone_icon)
	_bar_bones = UiTheme.label(bar, "", 22, UiTheme.TEXT) # a bones faction's store (phase 8 Part 2); hidden for the others
	_bar_meat_icon = Ink.Symbol.new("meat", UiTheme.TEXT, 26.0)
	bar.add_child(_bar_meat_icon)
	_bar_meat = UiTheme.label(bar, "", 22, UiTheme.TEXT) # a meat faction's store (the Beasts, phase 8 Part 3)
	_bar_converts_icon = Ink.Symbol.new("convert", UiTheme.TEXT, 26.0)
	bar.add_child(_bar_converts_icon)
	_bar_converts = UiTheme.label(bar, "", 22, UiTheme.TEXT) # a converts faction's pool (the Cult, phase 8 Part 4)
	_bar_converts.tooltip_text = "Converts: men won from beaten foes and taken towns. Place them as zealots in your own land."
	_bar_converts.mouse_filter = Control.MOUSE_FILTER_STOP
	_bar_income = UiTheme.label(bar, "", UiTheme.FONT, UiTheme.DIM)
	_bar_income.mouse_filter = Control.MOUSE_FILTER_STOP # a Label ignores the pointer, and then shows no tooltip
	var help := UiTheme.button(bar, "Help", Vector2(96, 40))
	help.name = "Help"
	help.focus_mode = Control.FOCUS_NONE # the map keeps the focus; H opens it too
	var menu := UiTheme.button(bar, "Game menu", Vector2(96, 40)) # not "Menu": that is the pad button's name
	menu.name = "Menu"
	menu.focus_mode = Control.FOCUS_NONE # Esc / Start open it too
	menu.pressed.connect(menu_pressed.emit)
	_build_map()
	_hover_timer = Timer.new()
	_hover_timer.one_shot = true
	_hover_timer.wait_time = HOVER_WAIT
	_hover_timer.timeout.connect(func() -> void: hover_at(_hover_local))
	add_child(_hover_timer)
	_build_panel()
	_build_report()
	_build_confirm()
	_help = CampaignHelp.new(_viewer_kind()) # last: over everything
	add_child(_help)
	help.pressed.connect(_help.open)


## The 3D map: a SubViewportContainer (stretch) holding a SubViewport with the MapView and a CameraRig, plus a marks
## overlay Control that draws the attack arrows over the view (the MapView draws the terrain, the towns, the armies and
## the selected army's path; it has no arrow API).
func _build_map() -> void:
	_container = SubViewportContainer.new()
	_container.name = "MapView"
	_container.position = MAP_RECT.position
	_container.size = MAP_RECT.size
	_container.custom_minimum_size = MAP_RECT.size
	_container.stretch = true
	_container.mouse_filter = Control.MOUSE_FILTER_IGNORE # the screen handles the clicks
	_container.focus_mode = Control.FOCUS_ALL
	add_child(_container)
	_sub = SubViewport.new()
	_sub.name = "Viewport"
	_sub.size = Vector2i(MAP_RECT.size)
	_sub.own_world_3d = true # the map's own light and sky, kept out of the rest of the game
	_sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_container.add_child(_sub)
	_view = MapView.new()
	_sub.add_child(_view)
	_view.build(c.grid)
	_rig = CameraRig.new()
	_rig.pitch_deg = CAMERA_PITCH
	_rig.min_distance = CAMERA_MIN
	var span := maxf(float(c.grid.size.x), float(c.grid.size.y)) * CampaignData.MAP_CELL
	_rig.max_distance = maxf(500.0, span * 2.0)
	_rig.bounds = Rect2(c.grid.origin, Vector2(c.grid.size) * CampaignData.MAP_CELL)
	_rig.distance = CAMERA_START
	_sub.add_child(_rig)
	_marks_layer = Control.new()
	_marks_layer.name = "Marks"
	_marks_layer.position = MAP_RECT.position
	_marks_layer.size = MAP_RECT.size
	_marks_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marks_layer.draw.connect(_draw_marks)
	add_child(_marks_layer)


## The fog, towns and armies the viewer may see, sent to the 3D view.
func _refresh_view() -> void:
	if _view == null:
		return
	var v := viewer()
	if v < 0:
		v = c.state.current
	var seen := PackedByteArray()
	if v >= 0 and v < c.state.seen.size():
		seen = c.state.seen[v]
	_view.set_fog(seen, c.in_sight(v))
	var towns: Array[Dictionary] = []
	for i in c.state.cities.size():
		var known := c.known_city(v, i)
		if known.is_empty():
			continue # a town the viewer has never seen is not drawn
		var ct: Dictionary = c.state.cities[i]
		towns.append(
			{
				city = i,
				cell = ct.cell,
				size = String(known.get("size", ct.size)),
				ruin = bool(known.get("ruin", ct.get("ruin", false))), # a horde-burnt town reads as a ruin (phase 8 Part 3)
				colour = c.faction_colour(int(known.get("owner", ct.owner))),
				style = GameData.town_style(c.faction_kind(int(known.get("owner", ct.owner)))),
				name = c.map().nodes[ct.node].city,
			}
		)
	_view.set_towns(towns)
	var armies: Array[Dictionary] = []
	var on_cell := { } # cell -> armies the viewer sees there (MapView shows a number when more than one)
	for a: Dictionary in c.state.armies:
		if a.faction == v or c.sees_army(v, a.id):
			on_cell[a.cell] = int(on_cell.get(a.cell, 0)) + 1
	for a: Dictionary in c.state.armies:
		if a.faction != v and not c.sees_army(v, a.id):
			continue # a foe army outside sight is not drawn
		armies.append(
			{
				id = a.id,
				cell = a.cell,
				model = _army_model(a),
				colour = c.faction_colour(a.faction),
				count = on_cell[a.cell],
				selected = a.id == selected,
				camp = bool(a.get("camp", { }).get("encamped", false)), # an encamped horde shows its camp (phase 8 Part 3)
			}
		)
	_view.set_armies(armies)
	var camps: Array[Dictionary] = []
	for i in c.state.camps.size():
		var known := c.known_camp(v, i)
		if known.is_empty():
			continue # a camp never seen (or already beaten) is not drawn
		camps.append({ id = i, cell = known.cell, strength = _camp_strength(known) })
	_view.set_camps(camps)


## The strength marks of a seen camp (MapView.set_camps, 1 to 3): its guards' strength against the median army, as the map's
## army pips are counted (Campaign.pips_for), kept to the three marks a camp shows.
func _camp_strength(known: Dictionary) -> int:
	var median := c.median_strength()
	var ratio := AutoResolve.strength(known.get("guards", { }), "") / median if median > 0.0 else 1.0
	return clampi(Campaign.pips_for(ratio) - 1, 1, 3)


## The unit model a campaign army is drawn with: its first regiment's key, else its hero's.
func _army_model(a: Dictionary) -> String:
	if not a.regiments.is_empty():
		return String(a.regiments[0].key)
	if a.hero != "":
		return a.hero
	return ""


func _draw_marks() -> void:
	if c == null:
		return
	for pts: PackedVector2Array in attack_arrows():
		if pts.size() < 2:
			continue
		var local := PackedVector2Array()
		for p in pts:
			local.append(p - MAP_RECT.position)
		_marks_layer.draw_polyline(local, Color(0.76, 0.35, 0.29, 0.9), 4.0)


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
		_open_city_here()
	elif e.is_action_pressed(&"ui_cancel", false) and _report.visible:
		_report.visible = false # Esc closes the report first
	elif (
		e.is_action_pressed(&"ui_cancel", false)
		and (selected >= 0 or not e.is_action_pressed(&"pause", false))
	):
		_deselect() # Esc clears a selection first; with nothing selected it is the scene's menu key
	else:
		return
	get_viewport().set_input_as_handled()


func _gui_input(e: InputEvent) -> void:
	if c == null or _locked:
		return
	if e is InputEventMouseButton:
		if not MAP_RECT.has_point(e.position):
			return
		if _playing and e.pressed and e.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			skip_playback() # any click skips the rest of the playback
			accept_event()
			return
		match e.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				if e.pressed:
					_zoom(true)
				accept_event()
			MOUSE_BUTTON_WHEEL_DOWN:
				if e.pressed:
					_zoom(false)
				accept_event()
			MOUSE_BUTTON_RIGHT:
				if e.pressed:
					_order_click(e.position - MAP_RECT.position)
				accept_event()
			MOUSE_BUTTON_MIDDLE:
				_mid_down = e.pressed
				if e.pressed:
					_press_px = e.position
				accept_event()
			MOUSE_BUTTON_LEFT:
				if e.pressed:
					_left_down = true
					_dragged = false
					_press_px = e.position
					_double = e.double_click
				else:
					_left_down = false
					if not _dragged:
						_click_map(e.position - MAP_RECT.position, _double)
					_double = false
				accept_event()
	elif e is InputEventMouseMotion and (_left_down or _mid_down):
		if _left_down and e.position.distance_to(_press_px) > DRAG_PX:
			_dragged = true
		_pan(e.relative)
		accept_event()
	elif e is InputEventMouseMotion and selected >= 0:
		_hover_local = e.position - MAP_RECT.position
		_hover_timer.start() # the path shows once the mouse has been still for HOVER_WAIT


## A left click on the map selects what stands under the pointer: one of your armies, a town, or nothing.
func _click_map(local: Vector2, double: bool) -> void:
	var cell: Vector2i = _view.pick(local).cell
	if cell == NO_CELL:
		return
	_focus_cell = cell
	var own := _own_army_at_cell(cell)
	var city := c.state.city_at_cell(cell)
	if double and city >= 0 and c.state.cities[city].owner == c.state.current:
		city_opened.emit(city)
		return
	if own >= 0:
		if selected == own:
			var ids := _own_ids_on(cell) # again on the same cell: the next army there
			if ids.size() > 1:
				selected = ids[(ids.find(own) + 1) % ids.size()]
		else:
			selected = own
	else:
		selected = -1
		if double and city < 0:
			_rig.focus = c.grid.centre(cell) # a double click on empty ground centres the camera
	_clear_plan()
	refresh()


## A right click orders the selected army: a foe army you can see is attacked, anything else is marched to (a foe or
## neutral town is besieged on arrival). With nothing selected it does nothing.
func _order_click(local: Vector2) -> void:
	if selected < 0:
		return
	var hit := _view.pick(local)
	if hit.cell == NO_CELL:
		return
	_focus_cell = hit.cell
	if hit.army >= 0 and c.state.armies[c.army_index(hit.army)].faction != c.state.current:
		_order_attack(hit.army)
	else:
		_order_move(hit.cell)


## What the mouse at `local` (map coordinates) can do now: "select" (a left click picks one of your armies or your own
## town), and with an army selected "attack" (a foe army you can see), "siege" (a town it can take), "march" (other
## ground), each by a right click; "" for nothing.
func hover_action(local: Vector2) -> String:
	if c == null or _view == null:
		return ""
	var hit := _view.pick(local)
	var cell: Vector2i = hit.cell
	if cell == NO_CELL:
		return ""
	var own := _own_army_at_cell(cell)
	var city := c.state.city_at_cell(cell)
	if selected < 0 or (own >= 0 and own != selected):
		if own >= 0 or (city >= 0 and c.state.cities[city].owner == c.state.current):
			return "select"
		return ""
	if hit.army >= 0 and c.state.armies[c.army_index(hit.army)].faction != c.state.current:
		return "attack"
	if _can_take_cell(cell):
		return "siege"
	return "select" if own == selected else "march"


## The mouse has been still at `local`: with an army selected, plans its march to the cell under it and shows the path.
## The plan is made once per cell. The still-mouse timer calls this; the tests call it directly.
func hover_at(local: Vector2) -> void:
	if c == null or _view == null or selected < 0 or _playing:
		return
	var cell: Vector2i = _view.pick(local).cell
	if cell == _hover_cell:
		return
	if hover_action(local) in ["march", "siege"]:
		_show_plan(cell)
	else:
		_clear_plan()
		_hover_cell = cell


## Plans the selected army's march to `cell` and draws it (nothing is drawn when there is no plan).
func _show_plan(cell: Vector2i) -> void:
	var a: Dictionary = c.state.armies[c.army_index(selected)]
	var p := c.plan(selected, cell)
	_clear_plan()
	_hover_cell = cell
	if cell == a.cell or p.reason != "":
		return
	_plan = p
	_view.show_path(p.cells, p.ends)
	_view.show_reach(_reach_cells(a))
	_marks_layer.queue_redraw()
	_update_panel()


## The walk order: marches the selected army to `cell` (through Campaign.move_army) and plays the walk.
func _order_move(cell: Vector2i) -> void:
	if selected < 0 or c == null or not c.state.pending_battle.is_empty() or _playing:
		return
	var a: Dictionary = c.state.armies[c.army_index(selected)]
	if cell == a.cell and not _can_take_cell(cell):
		return
	if a.points <= 0.0:
		say("This army has no moves left this turn.")
		return
	if c.can_march(selected) != "":
		say(c.can_march(selected))
		return
	var p := c.plan(selected, cell)
	if p.reason != "":
		say(p.reason)
		return
	var city := c.besieged_city(selected)
	if city >= 0 and cell != a.cell and c.siege_of(city).armies == [selected]:
		var name: String = c.map().nodes[c.state.cities[city].node].city
		var id := selected
		ask(
			"Leave the siege of %s?" % name,
			"The ladders built are lost.",
			"Leave",
			"Stay",
			func() -> void: _do_move(id, cell),
			true,
		)
		return
	_do_move(selected, cell)


func _do_move(id: int, cell: Vector2i) -> void:
	c.move_army(id, cell)
	_clear_plan()
	refresh()
	play(c.take_moves())
	army_moved.emit()


## Orders an attack on the army `foe` and plays the walk.
func _order_attack(foe: int) -> void:
	c.attack_army(selected, foe)
	_clear_plan()
	refresh()
	play(c.take_moves())
	army_moved.emit()


## The cells the army can still reach this turn (a Dijkstra flood over the ground costs, bounded by its points).
func _reach_cells(a: Dictionary) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if a.points <= 0.0:
		return out
	var best := { a.cell: 0.0 }
	var open: Array[Vector2i] = [a.cell]
	while not open.is_empty():
		var at := 0
		for i in open.size():
			if best[open[i]] < best[open[at]]:
				at = i
		var cur: Vector2i = open[at]
		open.remove_at(at)
		var d: float = best[cur]
		if cur != a.cell:
			out.append(cur)
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				if dx == 0 and dy == 0:
					continue
				var n := cur + Vector2i(dx, dy)
				if not c.grid.inside(n):
					continue
				var step := c.grid.cost(n) * (MapGrid.DIAGONAL if dx != 0 and dy != 0 else 1.0)
				if step == INF:
					continue
				var nd := d + step
				if nd > a.points + 0.0001:
					continue
				if not best.has(n) or nd < best[n] - 0.0001:
					best[n] = nd
					if not open.has(n):
						open.append(n)
	return out


func _deselect() -> void:
	if selected >= 0:
		selected = -1
		_clear_plan()
		refresh()


func _clear_plan() -> void:
	_hover_cell = NO_CELL
	_plan = { }
	if _view != null:
		_view.show_path([] as Array[Vector2i], [] as Array[int])
		_view.show_reach([] as Array[Vector2i])


## The zoom and pan of the map camera. `zoom_at` / `pan_by` are the dev-shot and test entry points.
func _zoom(inward: bool) -> void:
	if _rig == null:
		return
	_rig.distance = clampf(
		_rig.distance / WHEEL_STEP if inward else _rig.distance * WHEEL_STEP,
		_rig.min_distance,
		_rig.max_distance,
	)
	_marks_layer.queue_redraw()


func zoom_at(_pivot: Vector2, factor: float) -> void:
	if _rig == null:
		return
	_rig.distance = clampf(_rig.distance / factor, _rig.min_distance, _rig.max_distance)
	_marks_layer.queue_redraw()


func _pan(delta: Vector2) -> void:
	if _rig == null:
		return
	_rig.focus = _rig.focus + Vector2(-delta.x, -delta.y) * _ground_per_px()
	_marks_layer.queue_redraw()


func pan_by(delta: Vector2) -> void:
	_pan(delta)


## Metres of ground one screen pixel covers at the focus, for a drag.
func _ground_per_px() -> float:
	var half := deg_to_rad(_rig.camera.fov * 0.5)
	return 2.0 * _rig.distance * tan(half) / maxf(MAP_RECT.size.x, 1.0)


# ---- playback ----

func _play_next() -> void:
	if _skip or _play_queue.is_empty():
		_finish_play()
		return
	var m: Dictionary = _play_queue.pop_front()
	var id := int(m.get("army", -1))
	var cells: Array[Vector2i] = []
	cells.assign(m.get("cells", []))
	if not _play_visible(m) or _view.army_node(id) == null or cells.size() < 2:
		_play_next()
		return
	_walk_node = _view.army_node(id)
	_walk_pts = []
	for cell: Vector2i in cells:
		var centre := c.grid.centre(cell)
		_walk_pts.append(Vector3(centre.x, _view.ground_height_at(centre), centre.y))
	_walk_t = 0.0
	_walk_secs = OWN_WALK_SECS if int(m.get("faction", -1)) == viewer() else FOE_WALK_SECS
	_walking = true


func _play_visible(m: Dictionary) -> bool:
	var v := viewer()
	if int(m.get("faction", -1)) == v:
		return true
	for cell: Vector2i in m.get("cells", []):
		if c.sees_cell(v, cell):
			return true
	return false


func _process(delta: float) -> void:
	if not _walking or _walk_node == null:
		return
	_walk_t += delta
	var k := 1.0 if _walk_secs <= 0.0 else clampf(_walk_t / _walk_secs, 0.0, 1.0)
	_place_walk(k)
	if k >= 1.0:
		_walking = false
		_walk_node = null
		_play_next()


func _place_walk(k: float) -> void:
	var n := _walk_pts.size() - 1
	if n < 1:
		return
	var at := clampf(k, 0.0, 1.0) * n
	var i := clampi(floori(at), 0, n - 1)
	_walk_node.position = _walk_pts[i].lerp(_walk_pts[i + 1], at - i)


func _finish_play() -> void:
	_playing = false
	_walking = false
	_walk_node = null
	set_process(false)
	refresh()


# ---- the side panel ----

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
	_sub_label = UiTheme.label(list, "")
	_terrain_row = _flow(list, "GroundRow")
	_actions = _wrapped(list, UiTheme.INK, SCROLL_TEXT_W)
	_actions.add_theme_font_override("font", UiTheme.font("bold"))
	_msg = _wrapped(list, UiTheme.WARN, SCROLL_TEXT_W)
	var siege := _section(list, "siege", "Siege")
	_siege_who = _wrapped(siege, UiTheme.INK, SCROLL_TEXT_W)
	_siege = _flow(siege, "Siege")
	_siege_note = _wrapped(siege, UiTheme.INK_DIM, SCROLL_TEXT_W)
	var camp := _section(list, "camp", "Camp")
	_camp_guards = _flow(camp, "Guards")
	_camp_loot = _wrapped(camp, UiTheme.INK_DIM, SCROLL_TEXT_W)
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
	for key: String in CampaignData.buildings_of(_viewer_kind()):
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
	_place = _panel_button(box, "Place converts", _place_pressed)
	_encamp = _panel_button(box, "Encamp", _encamp_pressed)
	_raid = _panel_button(box, "Raid", _raid_pressed)
	_open_city = _panel_button(box, "Open city", _open_city_here)
	_open_camp = _panel_button(box, "Open camp", _open_camp_here)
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
	var title := UiTheme.label(cell, CampaignData.building(_viewer_kind(), key).name, WORD_FONT, UiTheme.INK)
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


func _update_panel() -> void:
	if c == null or _title == null:
		return
	_next.text = _next_text()
	if not c.grid.inside(_focus_cell):
		return
	var city := c.state.city_at_cell(_focus_cell)
	var me := c.state.current
	_clear(_garrison)
	_clear(_siege)
	_clear(_terrain_row)
	_clear(_camp_guards)
	var ground := ground_key(_focus_cell)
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
	var known := c.known_city(viewer(), city) if city >= 0 else { } # fog: another faction's town as last seen
	var has_city := not known.is_empty()
	(_sections.buildings as Control).visible = has_city and known.owner == me
	(_sections.garrison as Control).visible = has_city
	(_sections.siege as Control).visible = false
	(_sections.camp as Control).visible = false
	_building_row.visible = false
	var camp := c.camp_at(_focus_cell)
	var known_camp := c.known_camp(viewer(), camp) if camp >= 0 else { }
	if has_city:
		var ct: Dictionary = c.state.cities[city]
		_title.text = c.map().nodes[ct.node].city
		_sub_label.text = _faction_name(known.owner)
		if known.owner != me and int(known.turn) < c.state.turn:
			_sub_label.text += " (seen on turn %d)" % int(known.turn)
		_sub_label.add_theme_color_override("font_color", _colour(known.owner).darkened(0.45))
		if known.owner == me:
			_update_buildings(ct)
		var g := 0
		for n: int in (known.get("garrison", { }) as Dictionary).values():
			g += n
		if known.owner == me:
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
	elif not known_camp.is_empty():
		_title.text = "Camp"
		_sub_label.text = "Neutral"
		_sub_label.add_theme_color_override("font_color", CampaignData.CAMP_COLOUR.darkened(0.35))
		_camp_section(known_camp)
	else:
		_title.text = "Road" if c.has_seen(viewer(), _focus_cell) else "Unexplored land"
		_sub_label.text = ""
	_sub_label.visible = _sub_label.text != ""
	for id in c.state.armies_on(_focus_cell):
		if c.sees_army(viewer(), id):
			_army_block(id)
	if selected >= 0 and c.state.armies[c.army_index(selected)].cell != _focus_cell:
		_army_block(selected)
	(_sections.army as Control).visible = _armies.get_child_count() > 0
	_actions.text = "\n".join(_action_lines(_focus_cell, city))
	_actions.visible = _actions.text != ""
	_open_city.visible = has_city and known.owner == me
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
	_update_horde_actions(me)
	_update_place(me, city)


## Where the Place converts plate puts the pool: the selected own army (near own land), else the focused own town's
## garrison. {} when neither is a place (the plate is hidden).
func _place_target(me: int, city: int) -> Dictionary:
	if selected >= 0 and c.army_index(selected) >= 0 and c.state.armies[c.army_index(selected)].faction == me:
		return { army = selected }
	if city >= 0 and c.state.cities[city].owner == me:
		return { city = city }
	return { }


## The Place converts plate (phase 8 Part 4 Task 2): shown for a converts faction with an own army selected or an own town
## in focus; enabled when the pool holds a regiment and the place takes it (Campaign.place_converts refuses otherwise).
func _update_place(me: int, city: int) -> void:
	var on: bool = CampaignData.economy(c.faction_kind(me)).get("converts", false) and not _place_target(me, city).is_empty()
	_place.visible = on
	if not on:
		return
	var size := Regiments.size_of(String(CampaignData.economy(c.faction_kind(me)).convert_unit))
	var pool := c.converts_of(me)
	_place.disabled = pool < size
	_place.tooltip_text = (
		"Place %d converts as zealots here (a regiment at a time; own land only)" % (pool / size * size)
		if pool >= size
		else "Converts wait in the pool until there are %d: win battles and take towns" % size
	)


func _place_pressed() -> void:
	var where := _place_target(c.state.current, c.state.city_at_cell(_focus_cell))
	if where.is_empty():
		return
	var n := c.place_converts(where, c.converts_of(c.state.current))
	say("%d converts join as zealots." % n if n > 0 else "No place here takes them: stand in your own land with room for a regiment.")
	refresh()
	army_moved.emit()


## The Encamp / Raid / Open camp plates (phase 8 Part 3 Task 4): shown when the selected army is the person's own horde army
## (a faction whose economy has the `horde` switch). Encamp ends the army's move and grows its camp; Raid takes gold and
## meat from the foe land it stands in; Open camp opens its camp screen.
func _update_horde_actions(me: int) -> void:
	var sel := selected if selected >= 0 and c.army_index(selected) >= 0 else -1
	var a: Dictionary = c.state.armies[c.army_index(sel)] if sel >= 0 else { }
	var mine: bool = sel >= 0 and int(a.get("faction", -1)) == me and c.is_horde(int(a.get("faction", -1)))
	_encamp.visible = mine
	_raid.visible = mine
	_open_camp.visible = mine
	if not mine:
		return
	var camp: Dictionary = a.get("camp", { })
	var encamped := bool(camp.get("encamped", false))
	_encamp.disabled = a.points <= 0.0 and not encamped
	_encamp.tooltip_text = (
		"The camp is encamped: it grows, builds and hires. It stays until the army marches."
		if encamped
		else "Encamp: end the army's move to grow, build and hire in its camp this turn"
	)
	var can_raid: bool = a.points > 0.0 and c.in_foe_land(sel)
	_raid.disabled = not can_raid
	_raid.tooltip_text = (
		"Raid this foe land: take gold and meat, cut the town's income. It ends the army's move."
		if can_raid
		else "Raid: stand in foe land (within %d cells of a foe town) with a move left" % CampaignData.RAID_REACH
	)
	_open_camp.tooltip_text = "Open the camp: its buildings and recruits"


## The ground kind of a cell as a CampaignData.GROUND key (a river cell reads River, a road or ford reads its land).
func ground_key(cell: Vector2i) -> String:
	if c.grid.has(cell, MapGrid.RIVER):
		return "river"
	var g := c.grid.ground_at(cell)
	return String(CampaignData.MAP_TERRAIN[g].get("battle", "plain"))


## The grid of building drawings with "level / max" beside each; a building under construction gets its own line.
func _update_buildings(ct: Dictionary) -> void:
	var kind: String = c.state.factions[ct.owner].key if ct.owner >= 0 else ""
	for key: String in CampaignData.buildings_of(kind):
		if not _cells.has(key): # the grid is the viewer's own set: a foe's own building (the Dead's graveyard) has no cell
			continue
		var info: Dictionary = CampaignData.building(kind, key)
		var level: int = ct.buildings.get(key, 0)
		var cell: Control = _cells[key]
		(cell.find_child("Picture", true, false) as TextureRect).texture = CityScreen.picture(
			key,
			level,
			kind,
		)
		(cell.find_child("Level", true, false) as Label).text = "%d / %d" % [level, info.levels.size()]
		cell.tooltip_text = "%s, level %d of %d" % [info.name, level, info.levels.size()]
	if not ct.building.is_empty():
		var key: String = ct.building.key
		var left: int = ct.building.turns_left
		_building_row.visible = true
		_building_pic.texture = CityScreen.picture(key, ct.buildings.get(key, 0) + 1, kind)
		_building_turns.text = "%d %s left" % [left, "turn" if left == 1 else "turns"]
		_building_row.tooltip_text = "Building %s: %d turns left" % [CampaignData.building(kind, key).name, left]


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
## Fog: only the besieger, the town's owner and a faction that sees the town know of the siege.
func _siege_section(city: int) -> void:
	var s := c.siege_of(city)
	var v := viewer()
	if s.is_empty():
		return
	if s.faction != v and c.state.cities[city].owner != v and not c.sees_cell(v, c.state.cities[city].cell):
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


## The Camp section: the guards as last seen (a compact card per troop key) and the kinds of loot it guards. Never the
## item's key: the prize itself shows only once the camp is beaten (phase D Part 2 Global Constraints).
func _camp_section(known: Dictionary) -> void:
	(_sections.camp as Control).visible = true
	var guards: Dictionary = known.get("guards", { })
	for key: String in guards:
		var n: int = int(guards[key])
		var card := _card(_camp_guards, key, n, CampaignData.CAMP_COLOUR)
		card.tooltip_text = "%s: about %d guards (as last seen)" % [GameData.UNITS[key].name, n]
	var kinds := PackedStringArray(known.get("loot_kinds", []))
	_camp_loot.text = "Loot: " + ("nothing" if kinds.is_empty() else ", ".join(kinds))


## One army of the Army section: its faction's banner and name (leader, hero, or faction), then (own army) its troops as cards and its moves left,
## or (another faction's) the rough count. Shown for the armies on the focused cell and for the selected one.
func _army_block(id: int) -> void:
	var a: Dictionary = c.state.armies[c.army_index(id)]
	var block := VBoxContainer.new()
	block.name = "Army%d" % id
	block.add_theme_constant_override("separation", 4)
	_armies.add_child(block)
	var tip := c.army_name(id)
	if String(a.get("champion", { }).get("name", "")) != "": # else the name already is "<faction> army"
		tip += ", %s army" % _faction_name(a.faction)
	var col := _colour(a.faction)
	_chip(block, "banner", "", tip + (", selected" if id == selected else ""), col, UiTheme.INK, "", c.army_name(id))
	var f := _flow(block, "Troops")
	if a.faction != c.state.current:
		_chip(f, "helm", marker_text(id), tip, Ink.INK, UiTheme.INK, "", "Troops")
		return
	_troop_cards(f, a.regiments, "", col)
	_chip(
		f,
		"march",
		"%d/%d" % [floori(a.points), floori(c.army_points(a))],
		"Moves left: %d of %d" % [floori(a.points), floori(c.army_points(a))],
		Ink.INK,
		UiTheme.INK,
		"",
		"Moves",
	)
	if not String(a.get("champion", { }).get("type", "")) == "":
		var hero := HeroPanel.new()
		hero.name = "Hero%d" % id
		hero.show_army(c, id)
		hero.dismiss_pressed.connect(_ask_dismiss.bind(id))
		hero.level_up_pressed.connect(func() -> void: level_up.emit(id))
		block.add_child(hero)


## The hero card of army `id` in the panel (the map's own card; null when the panel shows none).
func hero_panel(id: int) -> HeroPanel:
	return find_child("Hero%d" % id, true, false)


## Asks before dismissing a hero-only army (his level, skills and gear go with him).
func _ask_dismiss(id: int) -> void:
	ask(
		"Dismiss %s?" % c.army_name(id),
		"His level, skills and gear are lost.",
		"Dismiss",
		"Keep",
		func() -> void: _do_dismiss(id),
		true,
	)


func _do_dismiss(id: int) -> void:
	if c.dismiss_hero(id):
		selected = -1
		say("The hero is gone.")
	refresh()


## The city the focused cell holds if it is under siege, else -1.
func _sieged_focus() -> int:
	var city := c.state.city_at_cell(_focus_cell)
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


## Phase 8 Part 3 Task 4: the horde orders. Encamp plants the selected army's camp (ending its move); Raid takes from the
## foe land it stands in; Open camp opens its camp screen.
func _encamp_pressed() -> void:
	if selected >= 0 and c.encamp(selected):
		say("%s encamps." % c.army_name(selected))
		refresh()
		army_moved.emit()


func _raid_pressed() -> void:
	if selected >= 0 and not c.raid(selected).is_empty():
		say("%s raids the foe land." % c.army_name(selected))
		refresh()
		army_moved.emit()


func _open_camp_here() -> void:
	if selected >= 0 and c.army_index(selected) >= 0:
		camp_opened.emit(selected)


## The Encamp, Raid and Open camp plates of the panel (the tests read them).
func place_button() -> Button:
	return _place


func encamp_button() -> Button:
	return _encamp


func raid_button() -> Button:
	return _raid


func camp_button() -> Button:
	return _open_camp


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


## A click on a place: select an own army there, else march the selected one (used by the dev shots and tests).
func _activate(n: int) -> void:
	if c == null or n < 0:
		return
	_focus_cell = c.node_cell(n)
	var own := _own_army_at_cell(_focus_cell)
	if own >= 0:
		selected = own
		_clear_plan()
		refresh()
	elif selected >= 0:
		_order_move(_focus_cell)


## Marches the selected army to a map node (the dev shots and tests order by node).
func _move_selected(n: int) -> void:
	if c == null or n < 0:
		return
	_focus_cell = c.node_cell(n)
	_order_move(_focus_cell)


## Shows the selected army's march to a map node without marching (the dev shots: what hovering shows).
func preview_to_node(n: int) -> void:
	if c == null or n < 0 or selected < 0:
		return
	_show_plan(c.node_cell(n))


## Opens the city on the focused cell, when it is one of the faction whose turn it is.
func _open_city_here() -> void:
	var city := c.state.city_at_cell(_focus_cell)
	if city >= 0 and c.state.cities[city].owner == c.state.current:
		city_opened.emit(city)


func _ask_end_turn() -> void:
	ask("End turn?", "", "Yes", "No", end_turn_pressed.emit)


## The confirm dialog (ConfirmDialog): `on_yes` runs on yes; `safe` starts the focus on no.
func ask(title: String, text: String, yes: String, no: String, on_yes: Callable, safe := false) -> void:
	_confirm.open(title, text, yes, no, on_yes, safe)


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
				return "Select an army: click it on the map."
		return "No army in the field."
	var a: Dictionary = c.state.armies[c.army_index(selected)]
	if a.points <= 0.0:
		return "This army has marched this turn."
	return "Choose where to march: right click the land."


func _action_lines(cell: Vector2i, city: int) -> Array[String]:
	var out: Array[String] = []
	var own := _own_army_at_cell(cell)
	if own >= 0 and own != selected:
		out.append("Select this army")
	elif selected >= 0 and own < 0:
		var a: Dictionary = c.state.armies[c.army_index(selected)]
		var p := c.plan(selected, cell)
		if cell == a.cell or p.cells.is_empty():
			pass
		elif a.points <= 0.0:
			out.append("No moves left this turn")
		else:
			var turns: int = p.ends.size()
			out.append(
				"%s (%d steps, %s)"
				% [
					"Attack" if _hostile_cell(cell, city) else "March here",
					p.cells.size() - 1,
					"this turn" if turns <= 1 else "%d turns" % turns,
				],
			)
	return out # "Open the city" is the plate below, not a line


# ---- helpers ----

func _can_take_cell(cell: Vector2i) -> bool:
	var city := c.state.city_at_cell(cell)
	if city < 0:
		return false
	var ct: Dictionary = c.state.cities[city]
	var a: Dictionary = c.state.armies[c.army_index(selected)] if selected >= 0 else { }
	return (
		ct.owner != int(a.get("faction", c.state.current))
		and ct.siege.get("faction", -1) != int(a.get("faction", c.state.current))
	)


## Fog: by what the viewer knows (a town as last seen, an army only in sight).
func _hostile_cell(cell: Vector2i, city: int) -> bool:
	var known := c.known_city(viewer(), city) if city >= 0 else { }
	if not known.is_empty() and known.owner >= 0 and known.owner != c.state.current:
		return true
	for id in c.state.armies_on(cell):
		if c.state.armies[c.army_index(id)].faction != c.state.current and c.sees_army(viewer(), id):
			return true
	return false


## The ids of the faction whose turn it is on a cell.
func _own_ids_on(cell: Vector2i) -> Array[int]:
	var out: Array[int] = []
	for id in c.state.armies_on(cell):
		if c.state.armies[c.army_index(id)].faction == c.state.current:
			out.append(id)
	return out


func _own_army_at_cell(cell: Vector2i) -> int:
	var ids := _own_ids_on(cell)
	return ids[0] if not ids.is_empty() else -1


func _colour(faction: int) -> Color:
	return c.faction_colour(faction)


func _faction_name(faction: int) -> String:
	return c.faction_name(faction)


func _rough(n: int) -> int:
	return maxi(ROUND, roundi(n / float(ROUND)) * ROUND)
