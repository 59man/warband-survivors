class_name MapScreen
extends Control
## The campaign map (phase D Task 7): the 3D living map (view/map_view.gd) inside a SubViewport with a CameraRig, and
## the bottom panels (hero card, army panel, minimap, End turn) plus the top bar. The map fills the window below the
## top bar; panels anchor to the bottom corners and the right edge, so on wide screens only the map widens. The map
## reads the campaign and changes it only through Campaign calls (move_army, attack_army); ending the turn and opening
## a city are signals for the scene around it.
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

signal end_turn_pressed
signal city_opened(city: int)
signal camp_opened(army: int) # a horde army's camp screen (phase 8 Part 3 Task 4): the scene opens CityScreen.open_camp
## An army was moved by the person; the scene asks the campaign what comes next (a battle may be pending).
signal army_moved
signal menu_pressed # the Game menu plate in the top bar (the scene opens its in-game menu, as Esc does)
signal level_up(army: int) # the hero card's Level up plate: the scene opens the level-up panel

## A never-seen cell on the minimap.
const UNKNOWN_GROUND := Color("#1c1a17")
const TOP_RECT := Rect2(16, 8, 1248, 52) # the iron top bar as the town screen still draws it (the map anchors its own bar)
const CURSOR_MS := 50 # at most one look at the pointer per this many ms of mouse motion
const HOVER_WAIT := 0.1 # s the mouse must be still before the march is planned and shown
const NO_CELL := Vector2i(-1, -1)
const CAMERA_PITCH := 60.0 # degrees: steeper than the battle camera, to read the land from above
const ARMY_ROOM_PX := 64.0 # an army in a town: its number and figure stand this tall under the town's plate
const TIP_AT := Rect2(236, 112, 0, 0) # the first-time tips: under the weather line, right of the ribbon, off the panels and questions
const CAMERA_MIN := 60.0 # metres
const ZOOM_OUT := 0.7 # times the map's width: all of it in view with room round it (at 2.0 it shrank to a stamp)
const CAMERA_START := 200.0 # metres: an army's sight round it fills the view; the wheel zooms out to the whole map
const BACKDROP := Color("#14160f")
const DRAG_PX := 6.0 # a left drag past this many pixels pans instead of clicking
const WHEEL_STEP := 1.18 # one wheel notch's zoom factor
const OWN_WALK_SECS := 0.8 # a person's army walks its turn-length in this long
const FOE_WALK_SECS := 0.4 # a computer's army inside the viewer's sight
const TOP_H := 52.0 # height of the iron top bar
const SEASON_GLYPH := { spring = "plain", summer = "clear", autumn = "forest", winter = "fog" } # the ink glyph beside the season in the top bar
const BOTTOM_H := 190.0 # height of the bottom panels
const MINIMAP := 190.0 # diameter of the round minimap
const END_TURN := 92.0 # diameter of the round End turn button, over the minimap's bottom right corner
const ARMY_W := 700.0 # width of the army panel (it stays this wide on a wide screen: only the map widens)
const HERO_W := 250.0
const EVENT_W := 60.0 # width of the right-edge event-button strip
const RESOURCES := ["food", "bones", "coal", "meat", "converts"] # economy stores shown after gold, in this order
const RES_SYMBOL := { "gold": "coin", "food": "food", "bones": "bone", "coal": "coal", "meat": "meat", "converts": "convert" }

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
var _plates_layer: Control # the town plates, placed over the map each frame (phase 9 UI Task 4)
var _plates := { } # city index -> TownPlate
var _plate_size := { } # city index -> the town's size (where its plate hangs)
var _hint_city := -1 # the town whose plate shows the right-click hint
var _focus_cell := NO_CELL # the cell the bottom panel describes
var _hover_cell := NO_CELL # the cell whose plan is drawn (planned once per cell)
var _hover_said := "" # PLAY-16: the reason the last hover said, so only that line is cleared
var _plan: Dictionary = { } # the plan drawn now ({cells, ends} or {})
var _marks: Array[Dictionary] = [] # Campaign.attack_marks(viewer()), worked out in refresh
var _locked := false
var _left_down := false
var _cursor_ms := 0 # when the pointer was last chosen (_show_cursor)
var _hover_local := Vector2.ZERO # the still mouse, in map coordinates
var _hover_timer: Timer
var _mid_down := false
var _dragged := false
var _double := false
var _press_px := Vector2.ZERO
var _centred_on: Campaign # the campaign the camera was centred for: reopening keeps the view
var _playing := false
var _moved_after_play := false # the `army_moved` of an order waits for the end of its walk (`_moved`)
var _skip := false
var _play_queue: Array = []
var _say_after_play := "" # why one's own march stopped short, told when the figures stand
var _walking := false
var _walk_node: Node3D
var _walk_pts: Array[Vector3] = []
var _walk_t := 0.0
var _walk_secs := 0.0

# top bar widgets
var _bar_flag: Ink.Symbol
var _bar_faction: Label
var _bar_turn: Label
var _bar_season: Label # "Autumn 3/6" (phase 10 Part 3)
var _bar_season_glyph: Ink.Symbol
var _weather_tip: PanelContainer # the weather under the mouse: glyph, now, glyph, next
var _bar_gold: Label # the gold number label, from stat_slot
var _bar_income: Label # the income line beside the gold slot
var _stat_slot: Dictionary = { } # resource key to its slot Panel
var _stat_label: Dictionary = { } # resource key to its number Label
# bottom panels
var _hero_card: HeroCard
var _hero_panel: HeroPanel # the full hero card (gear, skills, dismiss) in an overlay opened from the hero card
var _hero_overlay: Control
var _msg: Label # a short line above the army panel (`say`)
var _panel_key: Array = [] # what the panels showed last: [selected, focus cell]
var _army_panel: ArmyPanel
var _minimap: Minimap
var _arrows_key: Array = []
var _arrows_cache: Array[PackedVector2Array] = []
var _order_key: Array = [] # what _order_plan was searched for
var _order_plan := { }
var _ribbon: RealmRibbon
var _report: TurnReport # what happened since the person last looked, a click goes there
var _reach_key: Array = [] # what _reach_cache was flooded for
var _reach_cache: Array[Vector2i] = []
var _plates_cam := Transform3D() # the camera (and map size) the plates were last hung for
var _plates_size := Vector2.ZERO
var _minimap_cam := Transform3D() # the camera the minimap's view box was drawn for
var _minimap_fog := [] # [viewer, seen, sight] the ground picture was built from: rebuilt only when it changes
var _end_turn: Button
# right-edge event buttons
var _events: Control
var _event_buttons: Array[Button] = []
var _help: CampaignHelp
var _confirm: ConfirmDialog
var _yes: Button
var _no: Button


## Show a campaign for the faction whose turn it is. The camera goes to that faction's home on the first open of a campaign.
func open(camp: Campaign) -> void:
	c = camp
	if _view == null:
		_build()
	selected = -1
	_clear_plan()
	_playing = false
	_moved_after_play = false
	_skip = false
	_play_queue.clear()
	_walking = false
	_walk_node = null
	# _process stays on: it also hangs the town plates (phase 9 UI Task 4)
	say("")
	_confirm.close()
	lock(false)
	var home: int = c.state.factions[c.state.current].home
	_focus_cell = c.node_cell(home)
	var first := _centred_on != camp # the first open of a campaign: a new one or one just loaded
	if first:
		_centred_on = camp
		_rig.focus = c.grid.centre(_focus_cell)
	refresh()
	if c.is_human(c.state.current):
		var news := c.take_news(c.state.current)
		if first:
			news = c.state.factions[c.state.current].told # with what was told before the save
		if c.state.turn == 1:
			_report.show_news(news, "Your campaign begins")
		else:
			_report.show_news(news)
	else:
		_report.hide()
	_show_events()


## Redraw everything from the campaign state: the 3D view (fog, towns, armies), the marks, the bottom panels and the
## top bar, and the right-edge event buttons.
func refresh() -> void:
	if c == null or _view == null:
		return
	if selected >= 0:
		var i := c.army_index(selected)
		if i < 0 or c.state.armies[i].faction != c.state.current:
			selected = -1
			_clear_plan()
	_ribbon.show_realm(c, selected)
	var f: Dictionary = c.state.factions[c.state.current]
	var colour := c.faction_colour(c.state.current)
	_bar_faction.text = c.faction_name(c.state.current)
	_bar_faction.add_theme_color_override("font_color", colour.lightened(0.35))
	_bar_flag.colour = colour
	_bar_flag.queue_redraw()
	_bar_turn.text = "Turn %d" % c.state.turn
	_bar_season.text = season_text()
	_bar_season_glyph.kind = SEASON_GLYPH.get(c.season(), "clear")
	_bar_season_glyph.queue_redraw()
	# the stat slots: gold always, then each economy store that is on
	var cur := c.state.current
	var econ := CampaignData.economy(c.faction_kind(cur))
	_bar_gold.text = str(f.gold)
	_var_income(cur, f)
	for key: String in RESOURCES:
		if not econ.get(key, false):
			continue
		var label: Label = _stat_label.get(key, null) as Label
		if label == null:
			continue
		if key == "food":
			label.text = str(roundi(c.support(cur)))
		elif key == "bones":
			label.text = str(c.bones(cur))
		elif key == "coal":
			label.text = str(c.coal(cur))
		elif key == "meat":
			label.text = str(c.meat(cur))
		elif key == "converts":
			label.text = str(c.converts_of(cur))
		var eaten := c.meat_due(cur) if key == "meat" else c.coal_need(cur) if key == "coal" else 0
		var change := _stat_slot[key].get_node("Row/Income") as Label
		var given := c.coal_income(cur) if key == "coal" else 0
		change.visible = eaten > 0 or given > 0
		change.text = "%+d" % (given - eaten)
		change.add_theme_color_override("font_color", UiTheme.DIM if int(label.text) >= eaten else UiTheme.BLOOD)
	_refresh_view()
	_sync_marks()
	_update_panels()
	_update_minimap()
	_show_events()
	_marks_layer.queue_redraw()


## The income line beside the gold slot, what is left of it after the upkeep: green when the faction can pay its upkeep, blood red when it cannot.
func _var_income(cur: int, f: Dictionary) -> void:
	var up := c.upkeep(cur)
	var inc := c.income(cur)
	_bar_income.text = "%+d" % (inc - up) # what it is made of is in the tooltip
	_bar_income.visible = true
	_bar_income.add_theme_color_override(
		"font_color",
		UiTheme.INCOME if f.gold + inc >= up else UiTheme.BLOOD,
	)
	_bar_income.tooltip_text = "%+d income, -%d upkeep a turn. Refilling regiments in your towns costs extra.\n%s" % [inc, up, UiTheme.upkeep_tip(c, cur)]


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


## The building set kind of the faction whose help is shown (viewer; "" when nobody plays).
func _viewer_kind() -> String:
	var v := viewer()
	if v < 0 or v >= c.state.factions.size():
		return ""
	return c.state.factions[v].key


## The cell the bottom panel describes.
func focus_cell() -> Vector2i:
	return _focus_cell


## Puts the bottom panel (and the camera) on the cell of map node `n` (the tests and the dev shots order places by node).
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
		return Vector2(0.0, TOP_H)
	var y := _view.ground_height_at(p)
	return _container.position + _rig.camera.unproject_position(Vector3(p.x, y, p.y))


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
	var key := [hash(_marks), _container.position, _rig.camera.global_transform if _rig != null else null]
	if key == _arrows_key: # projected again only when the marks or the camera change (OPT-32)
		return _arrows_cache
	var out: Array[PackedVector2Array] = []
	_arrows_key = key
	_arrows_cache = out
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
	for m: Dictionary in moves:
		if m.get("end", "") == "sighted" and int(m.get("faction", -1)) == c.state.current:
			_say_after_play = "A foe came into sight, so the army stopped. March on goes on."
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


## The season and the turn in it ("Autumn 3/6"): CampaignData.SEASONS and TURNS_PER_SEASON.
func season_text() -> String:
	return "%s %d/%d" % [c.season().capitalize(), (c.state.turn - 1) % CampaignData.TURNS_PER_SEASON + 1, CampaignData.TURNS_PER_SEASON]


## The weather on `cell` as one line: "Rain now (marching costs 10 % more), Storm next turn". An effect shows only where it is not 1.
func weather_text(cell: Vector2i) -> String:
	var now := GameData.weather(c.weather_at(cell))
	var next := GameData.weather(c.forecast_at(cell))
	var fx: Array[String] = []
	if not is_equal_approx(float(now.map_cost_mult), 1.0):
		var by := roundi((float(now.map_cost_mult) - 1.0) * 100.0)
		fx.append("marching costs %d %% %s" % [absi(by), "more" if by > 0 else "less"])
	if int(now.sight) != 0:
		fx.append("sight %d" % int(now.sight))
	return "%s now%s, %s next turn" % [now.name, " (%s)" % ", ".join(fx) if not fx.is_empty() else "", next.name]


## The top bar as a single line of text: faction, turn, gold, each resource and the income (used by tests and older screens).
func bar_text() -> String:
	var parts: Array[String] = [_bar_faction.text, _bar_turn.text, _bar_season.text, _bar_gold.text]
	if _bar_income != null:
		parts.append(_bar_income.text)
	for key: String in RESOURCES:
		var label: Label = _stat_label.get(key, null) as Label
		if label != null:
			parts.append(label.text)
	return " ".join(parts)


## A short line above the army panel (why an order failed, what it did), cleared when focus moves (and by open()).
func say(text: String) -> void:
	_msg.text = text
	_msg.visible = text != ""


## Stops the map taking input (a menu or panel is on top). Unlocking puts the focus back on the map.
func lock(on: bool) -> void:
	_locked = on
	if on and _weather_tip != null:
		_weather_tip.visible = false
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


## The red-ink marks, worked out once per state change (a path search per army).
func _sync_marks() -> void:
	_marks = c.attack_marks(viewer())


## The minimap's ground picture, one pixel per cell (the minimap scales it with nearest filtering), with the same fog as
## the 3D map: a never-seen cell is UNKNOWN_GROUND, a cell seen before but out of sight now is dimmed, in sight is full.
func _minimap_ground() -> Image:
	var g: MapGrid = c.grid
	var v := viewer()
	if v < 0:
		v = c.state.current
	var seen := PackedByteArray()
	if v >= 0 and v < c.state.seen.size():
		seen = c.state.seen[v]
	var sight := c.in_sight(v)
	var img := Image.create(g.size.x, g.size.y, false, Image.FORMAT_RGBA8)
	var colours := {
		"plain": Color("#c9b88a"),
		"hills": Color("#8a7a5a"),
		"forest": Color("#5a6a4a"),
		"marsh": Color("#6a7a6a"),
		"river": Color("#5a7a8a"),
	}
	for y in g.size.y:
		for x in g.size.x:
			var cell := Vector2i(x, y)
			var i := g.idx(cell)
			var col := UNKNOWN_GROUND
			if i < seen.size() and seen[i] != 0:
				col = colours.get(g.ground_at(cell), Color("#a8a592")) as Color
				if i >= sight.size() or sight[i] == 0:
					col = col * 0.6
					col.a = 1.0
			img.set_pixel(x, y, col)
	return img


## The marks the minimap draws: known towns and seen armies as coloured dots.
func _minimap_marks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var v := viewer()
	if v < 0:
		v = c.state.current
	for i in c.state.cities.size():
		var known := c.known_city(v, i)
		if known.is_empty():
			continue
		var ct: Dictionary = c.state.cities[i]
		out.append(
			{
				pos = c.grid.centre(ct.cell),
				colour = c.faction_colour(int(known.get("owner", ct.owner))),
				size = 5.0,
			}
		)
	for a: Dictionary in c.state.armies:
		if a.faction != v and not c.sees_army(v, a.id):
			continue
		out.append(
			{
				pos = c.grid.centre(a.cell),
				colour = c.faction_colour(a.faction),
				size = 4.0,
			}
		)
	return out


## The camera's view box: the four world-space corners of the map viewport.
func _minimap_view() -> PackedVector2Array:
	var poly := PackedVector2Array()
	var sub := _sub
	if sub == null:
		return poly
	var s := sub.get_visible_rect().size
	for corner in [Vector2(0, 0), Vector2(s.x, 0), Vector2(s.x, s.y), Vector2(0, s.y)]:
		poly.append(_rig.ground_point(corner))
	return poly


## Updates the minimap (world, ground, marks and view box) from the campaign state.
func _update_minimap() -> void:
	if c == null or _minimap == null:
		return
	_minimap.set_world(Rect2(c.grid.origin, Vector2(c.grid.size) * CampaignData.MAP_CELL))
	var v := viewer() if viewer() >= 0 else c.state.current
	var fog := [v, c.state.seen[v].duplicate() if v < c.state.seen.size() else PackedByteArray(), c.in_sight(v)]
	if fog != _minimap_fog:
		_minimap_fog = fog
		_minimap.set_ground(_minimap_ground())
	_minimap.set_marks(_minimap_marks())
	_minimap.set_view(_minimap_view())


## Updates the bottom panels (hero card and army panel) from the selection / focus.
func _update_panels() -> void:
	var city := _panel_city()
	var key := [selected, _focus_cell]
	if key != _panel_key: # the line belongs to what was selected or focused when it was said
		_panel_key = key
		say("")
	_hero_card.visible = false
	_army_panel.visible = true
	var besieges := selected >= 0 and c.besieged_city(selected) >= 0 # an army beside a ruin it burnt has nothing to besiege
	if Settings.seen_tips.has("march") and city >= 0 and (selected < 0 or besieges) and c.known_city(c.state.current, city).get("owner", c.state.current) != c.state.current:
		Tips.show(self, "siege", TIP_AT) # the town as seen: a never-seen town tells nothing; after the first steps, not over them
	if selected >= 0:
		var a: Dictionary = c.state.armies[c.army_index(selected)]
		if not (a.get("champion", { }) as Dictionary).is_empty():
			_hero_card.show_hero(c, selected)
			_hero_card.visible = true
			_hero_panel.show_army(c, selected)
		_army_panel.show_army(c, selected, city)
		Tips.done(self, "select_army")
		_next_tip()
	elif city >= 0:
		_army_panel.show_town(c, city, viewer())
	else:
		var camp := c.camp_at(_focus_cell)
		var known: Dictionary = c.known_camp(viewer(), camp) if camp >= 0 else { }
		if known.is_empty():
			_army_panel.clear()
			_army_panel.visible = false
		else:
			_army_panel.show_camp(c, known)


## The town the bottom panel is about: the one the selected army besieges, else the one on the focused cell.
func _panel_city() -> int:
	var city := c.besieged_city(selected) if selected >= 0 else -1
	return city if city >= 0 else c.state.city_at_cell(_focus_cell)


## The first turn's tips, one at a time and always the next thing to do: pick the army, march, build, end the turn.
func _next_tip() -> void:
	if _hero_overlay != null and _hero_overlay.visible:
		return
	for k: String in ["select_army", "march", "town", "end_turn", "converts"]:
		if k == "converts" and c.converts_of(c.state.current) <= 0:
			continue
		if k == "town" and c.is_horde(c.state.current):
			k = "camp" # a horde has no town
		if not Settings.seen_tips.has(k):
			Tips.show(self, k, TIP_AT)
			return


## The right-edge event buttons: marching foes (`attack_marks`), a pending skill pick and a finished building.
func _show_events() -> void:
	if c == null:
		return
	for b: Button in _event_buttons:
		_events.remove_child(b)
		b.queue_free()
	_event_buttons.clear()
	var me := c.state.current
	# marching foes: the nearest attack mark
	var marks := c.attack_marks(me)
	if not marks.is_empty():
		var m: Dictionary = marks[0]
		var city := c.state.city_at_cell(m.target)
		var tip: String = c.map().nodes[c.state.cities[city].node].city if city >= 0 else "the road"
		var b := _event_button("march", "foe", "A foe marches on %s" % tip)
		b.pressed.connect(func() -> void: _jump_event(m.target))
		_event_buttons.append(b)
	# marches ordered before, waiting for the person's word: the first such army
	for a: Dictionary in c.state.armies:
		if a.faction == me and c.can_march_on(a.id):
			var b := _event_button("banner", "orders", "%s waits to march on" % c.army_name(a.id))
			b.pressed.connect(_ribbon_army.bind(int(a.id)))
			_event_buttons.append(b)
			break
	# a pending skill pick: the first own hero with a level waiting
	for a: Dictionary in c.state.armies:
		if a.faction != me:
			continue
		var rec: Dictionary = a.get("champion", { }) as Dictionary
		if not rec.is_empty() and int(rec.get("pending", 0)) > 0:
			var b := _event_button("war_cry", "skill", "%s may choose a skill" % c.army_name(a.id))
			b.pressed.connect(func() -> void: level_up.emit(int(a.id)))
			_event_buttons.append(b)
			break
	# a finished building: an own town whose building is done
	for i in c.state.cities.size():
		var ct: Dictionary = c.state.cities[i]
		if ct.owner != me or ct.building.is_empty():
			continue
		var b := _event_button("hourglass", "build", "%s: building, %s" % [c.map().nodes[ct.node].city, UiTheme.turns(ct.building.turns_left)])
		b.pressed.connect(func() -> void: focus_node(_city_node(i)))
		_event_buttons.append(b)
		break
	# lay the buttons out down the strip
	var y := 10.0
	for b: Button in _event_buttons:
		b.position = Vector2(EVENT_W * 0.5 - b.get_combined_minimum_size().x * 0.5, y)
		b.size = Vector2(EVENT_W, EVENT_W)
		y += EVENT_W + 10.0


func _ribbon_army(id: int) -> void:
	if _locked or c.army_index(id) < 0:
		return
	focus_on_cell(c.state.armies[c.army_index(id)].cell)
	select_army(id)


## A battle of the strip: shows the place and asks; on yes the attack goes out, and the pre-battle panel offers to fight or
## to calculate it.
func _ribbon_battle(o: Dictionary) -> void:
	if _locked:
		return
	focus_on_cell(o.cell)
	ask(
		"%s?" % c.option_name(o),
		"%d men against about %d. If calculated: %s." % [o.men[0], ArmyPanel.rough(o.men[1]), ArmyPanel.forecast_text(o.forecast)],
		"Attack",
		"Wait",
		func() -> void:
			c.start_option(o)
			_clear_plan()
			refresh()
			play(c.take_moves())
			_moved(),
		true,
	)


func _ribbon_city(city: int, open: bool) -> void:
	if _locked:
		return
	if open:
		city_opened.emit(city)
		return
	selected = -1
	_clear_plan()
	focus_node(c.state.cities[city].node)


## One event button on the right edge, an oak plate as every button.
func _event_button(icon: String, name: String, tip: String) -> Button:
	var b := Button.new()
	b.name = name
	b.custom_minimum_size = Vector2(EVENT_W, EVENT_W)
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = tip
	var sym := Ink.Symbol.new(icon, InkIcons.BONE, EVENT_W * 0.5)
	sym.position = Vector2((EVENT_W - EVENT_W * 0.5) * 0.5, (EVENT_W - EVENT_W * 0.5) * 0.5)
	sym.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(sym)
	_events.add_child(b)
	return b


## Centres the camera on a sim point (an event button's target).
func _jump_event(cell: Vector2i) -> void:
	if c == null:
		return
	_focus_cell = cell
	_rig.focus = c.grid.centre(cell)
	refresh()


## The map node of a city index, for event buttons.
func _city_node(city: int) -> int:
	for n in c.map().nodes.size():
		if c.state.cities[city].node == n:
			return n
	return -1


# ---- building ----

func _build() -> void:
	theme = UiTheme.make()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	# the iron top bar, anchored to the top
	var bar := Control.new()
	bar.name = "TopBar"
	bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bar.offset_bottom = TOP_H
	add_child(bar)
	var plate := Panel.new()
	plate.name = "Plate"
	plate.set_anchors_preset(Control.PRESET_FULL_RECT)
	var st := UiTheme._plate()
	st.set_content_margin_all(0)
	plate.add_theme_stylebox_override("panel", st)
	bar.add_child(plate)
	var row := HBoxContainer.new()
	row.name = "Row"
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 16.0
	row.offset_right = -10.0
	row.offset_top = 6.0
	row.offset_bottom = -6.0
	row.add_theme_constant_override("separation", 14)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_child(row)
	_bar_flag = Ink.Symbol.new("banner", Ink.INK, 30.0)
	row.add_child(_bar_flag)
	_bar_faction = UiTheme.label(row, "", UiTheme.TITLE, UiTheme.TEXT)
	_bar_spacer(row)
	row.add_child(Ink.Symbol.new("hourglass", UiTheme.TEXT, 26.0))
	_bar_turn = UiTheme.label(row, "", 22, UiTheme.TEXT)
	_bar_season_glyph = Ink.Symbol.new("plain", UiTheme.TEXT, 26.0)
	row.add_child(_bar_season_glyph)
	_bar_season = UiTheme.label(row, "", 22, UiTheme.TEXT)
	# the stat slots: gold always, then each economy store that is on
	_build_stat_slots(row)
	_bar_spacer(row)
	var help := UiTheme.button(row, "Help", Vector2(96, 40))
	help.name = "Help"
	help.focus_mode = Control.FOCUS_NONE
	var menu := UiTheme.button(row, "Game menu", Vector2(96, 40)) # not "Menu": that is the pad button's name
	menu.name = "Menu"
	menu.focus_mode = Control.FOCUS_NONE
	menu.pressed.connect(menu_pressed.emit)
	# the map: full width below the top bar, down to the bottom
	_build_map()
	# the bottom panels, anchored to the bottom corners
	_build_bottom_panels()
	# the right-edge event strip
	_build_events()
	# the person's heroes and towns down the left edge
	_ribbon = RealmRibbon.new()
	_ribbon.name = "Ribbon"
	_ribbon.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	_ribbon.offset_left = 8.0
	_ribbon.offset_right = 8.0 + RealmRibbon.WIDTH
	_ribbon.offset_top = TOP_H + 12.0
	_ribbon.offset_bottom = -(BOTTOM_H + 20.0)
	_ribbon.army_picked.connect(_ribbon_army)
	_ribbon.city_picked.connect(_ribbon_city)
	_ribbon.battle_picked.connect(_ribbon_battle)
	add_child(_ribbon)
	_report = TurnReport.new()
	_report.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_report.offset_right = -(EVENT_W + 8.0)
	_report.offset_left = _report.offset_right - TurnReport.WIDTH
	_report.offset_top = TOP_H + 12.0
	_report.picked.connect(_jump_event)
	add_child(_report)
	# input timer
	_hover_timer = Timer.new()
	_hover_timer.one_shot = true
	_hover_timer.wait_time = HOVER_WAIT
	_hover_timer.timeout.connect(func() -> void: hover_at(_hover_local); _show_cursor())
	mouse_exited.connect(Cursors.use.bind("point")) # onto a panel or a button
	mouse_exited.connect(_set_hint_city.bind(-1))
	visibility_changed.connect(Cursors.use.bind("point")) # to the town screen or a battle, and back
	tree_exiting.connect(Cursors.use.bind("point"))
	add_child(_hover_timer)
	_help = CampaignHelp.new(_viewer_kind()) # last: over everything
	add_child(_help)
	help.pressed.connect(_help.open)
	_confirm = ConfirmDialog.new()
	_confirm.opened.connect(lock.bind(true))
	_confirm.closed.connect(lock.bind(false))
	_confirm.no.pressed.connect(_next_tip) # ask() took the tip away
	add_child(_confirm)
	_yes = _confirm.yes
	_no = _confirm.no


func _bar_spacer(row: HBoxContainer) -> void:
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(sp)


## The stat slots of the top bar: one per resource (gold always, then each economy store that is on).
func _build_stat_slots(row: HBoxContainer) -> void:
	if c == null:
		return
	var cur := c.state.current
	var econ := CampaignData.economy(c.faction_kind(cur))
	var keys := ["gold"]
	for key: String in RESOURCES:
		if econ.get(key, false):
			keys.append(key)
	for key: String in keys:
		var symbol: String = RES_SYMBOL.get(key, "coin") as String
		var tip: String = _stat_tip(key)
		var label := UiTheme.stat_slot(row, symbol, tip)
		_stat_label[key] = label
		_stat_slot[key] = label.get_parent().get_parent() # the slot Panel
		if key == "gold":
			_bar_gold = label
			_bar_income = label.get_parent().get_node("Income") as Label # green income beside the number
			_bar_income.mouse_filter = Control.MOUSE_FILTER_STOP # a Label ignores the pointer, and then shows no tooltip


## The tooltip (resource name on hover) of a stat slot.
func _stat_tip(key: String) -> String:
	match key:
		"gold":
			return "Gold: the faction's treasury. Pays upkeep, recruits and buildings."
		"food":
			return "Food: the troops the faction's lands can support each turn."
		"bones":
			return "Bones: taken from the fallen and graveyards; they bind the Dead's men instead of gold."
		"coal":
			return "Coal: dug in your mines. Machines cost coal and burn it on the march. The number beside it is what the mines give each turn less what your machines burn if all of them march; with less in store, armies with machines march at half speed."
		"meat":
			return "Meat: taken by raiding and burning. The horde eats some each turn, none in foe land; with none left its men starve."
		"converts":
			return "Converts: men won from beaten foes and taken towns. Place them as zealots in your own land."
		_:
			return key


## The 3D map: a SubViewportContainer (stretch) holding a SubViewport with the MapView and a CameraRig, plus a marks
## overlay Control that draws the attack arrows over the view. Anchored below the top bar to the bottom, full width.
func _build_map() -> void:
	_container = SubViewportContainer.new()
	_container.name = "MapView"
	_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	_container.offset_top = TOP_H
	_container.offset_bottom = 0.0
	_container.stretch = true
	_container.mouse_filter = Control.MOUSE_FILTER_IGNORE # the screen handles the clicks
	_container.focus_mode = Control.FOCUS_ALL
	add_child(_container)
	_sub = SubViewport.new()
	_sub.name = "Viewport"
	_sub.own_world_3d = true # the map's own light and sky, kept out of the rest of the game
	_sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_container.add_child(_sub)
	_view = MapView.new()
	_sub.add_child(_view)
	_view.build(c.grid)
	_rig = CameraRig.new()
	_rig.pitch_deg = CAMERA_PITCH
	_rig.close_view = false
	_rig.min_distance = CAMERA_MIN
	var span := maxf(float(c.grid.size.x), float(c.grid.size.y)) * CampaignData.MAP_CELL
	_rig.max_distance = maxf(500.0, span * ZOOM_OUT)
	_rig.bounds = Rect2(c.grid.origin, Vector2(c.grid.size) * CampaignData.MAP_CELL)
	_rig.distance = CAMERA_START
	_sub.add_child(_rig)
	_marks_layer = Control.new()
	_marks_layer.name = "Marks"
	_marks_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_marks_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE # draws only; clicks go to the screen
	_container.add_child(_marks_layer)
	_marks_layer.draw.connect(_draw_marks)
	_plates_layer = Control.new()
	_plates_layer.name = "Plates"
	_plates_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_plates_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_container.add_child(_plates_layer)


## The bottom panels: hero card (bottom left), army panel (bottom centre), minimap + End turn (bottom right).
func _build_bottom_panels() -> void:
	# hero card: bottom left
	_hero_card = HeroCard.new()
	_hero_card.name = "HeroCard"
	_hero_card.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_hero_card.offset_left = 8.0
	_hero_card.offset_bottom = -8.0
	_hero_card.offset_right = 8.0 + HERO_W
	_hero_card.offset_top = -(8.0 + BOTTOM_H)
	_hero_card.open_hero.connect(_open_hero_panel)
	add_child(_hero_card)
	# army panel: bottom centre
	_army_panel = ArmyPanel.new()
	_army_panel.name = "ArmyPanel"
	_army_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_army_panel.offset_left = -ARMY_W * 0.5
	_army_panel.offset_right = ARMY_W * 0.5
	_army_panel.offset_bottom = -8.0
	_army_panel.offset_top = -(8.0 + BOTTOM_H)
	_army_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN # a tall order column grows up, never off the screen
	_army_panel.action.connect(_army_action)
	_army_panel.exchange_card.connect(_exchange_card)
	add_child(_army_panel)
	# the short message line above the army panel
	_msg = UiTheme.label(self, "", 20, UiTheme.GOLD)
	_msg.name = "Message"
	_msg.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_msg.offset_left = -ARMY_W * 0.5
	_msg.offset_right = ARMY_W * 0.5
	_msg.offset_bottom = -(8.0 + BOTTOM_H + 4.0)
	_msg.offset_top = _msg.offset_bottom - 28.0
	_msg.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_msg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_msg.add_theme_color_override("font_outline_color", Color.BLACK)
	_msg.add_theme_constant_override("outline_size", 6)
	_msg.add_theme_stylebox_override("normal", UiTheme.box(TopBar.IRON, TopBar.IRON_EDGE, 1)) # over names and numbers on the map
	_msg.visible = false
	# the weather under the mouse, a small plate under the top bar (phase 10 Part 3)
	_weather_tip = PanelContainer.new()
	_weather_tip.name = "WeatherTip"
	_weather_tip.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_weather_tip.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_weather_tip.offset_top = TOP_H + 8.0
	_weather_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_weather_tip.visible = false
	_weather_tip.add_theme_stylebox_override("panel", UiTheme.box(Color(UiTheme.PANEL, 0.85), UiTheme.DIM, 1))
	var tip_row := HBoxContainer.new()
	tip_row.add_theme_constant_override("separation", 8)
	_weather_tip.add_child(tip_row)
	tip_row.add_child(Ink.Symbol.new("clear", UiTheme.TEXT, 24.0))
	UiTheme.label(tip_row, "", 18, UiTheme.TEXT)
	tip_row.add_child(Ink.Symbol.new("clear", UiTheme.TEXT, 24.0))
	add_child(_weather_tip)
	# minimap: bottom right
	_minimap = Minimap.new()
	_minimap.name = "Minimap"
	_minimap.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_minimap.offset_right = -8.0
	_minimap.offset_bottom = -8.0
	_minimap.offset_left = -8.0 - MINIMAP
	_minimap.offset_top = -(8.0 + MINIMAP)
	_minimap.jump.connect(func(w: Vector2) -> void: _jump_minimap(w))
	add_child(_minimap)
	# End turn: round, over the minimap's bottom right corner (the mockup)
	_end_turn = UiTheme.button(self, "End turn", Vector2(END_TURN, END_TURN))
	_end_turn.name = "EndTurn"
	_end_turn.focus_mode = Control.FOCUS_NONE
	_end_turn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_end_turn.offset_right = -4.0
	_end_turn.offset_bottom = -4.0
	_end_turn.offset_left = _end_turn.offset_right - END_TURN
	_end_turn.offset_top = _end_turn.offset_bottom - END_TURN
	for state in ["normal", "hover", "pressed", "focus"]:
		var round_box := UiTheme.box(UiTheme.PANEL, UiTheme.GOLD if state != "pressed" else UiTheme.BLOOD, 4)
		round_box.set_corner_radius_all(int(END_TURN * 0.5))
		_end_turn.add_theme_stylebox_override(state, round_box)
	_end_turn.add_theme_font_size_override("font_size", 18)
	_end_turn.pressed.connect(_ask_end_turn)
	_next_tip()
	_build_hero_overlay()


## The hero overlay: the hero's full card (skills, gear, pack, dismiss) over the map, opened by the hero card's button.
## Moved here from the old side panel so equipping and dismissing stay possible; closing it hands the map back.
func _build_hero_overlay() -> void:
	_hero_overlay = Control.new()
	_hero_overlay.name = "HeroOverlay"
	_hero_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hero_overlay.visible = false
	_hero_overlay.visibility_changed.connect( # no tip over the hero panel; it comes back after it
		func() -> void:
			if _hero_overlay.visible:
				Tips.clear(self)
			elif c != null and is_visible_in_tree() and not _locked:
				_next_tip()
	)
	add_child(_hero_overlay)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.5)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hero_overlay.add_child(dim)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hero_overlay.add_child(centre)
	var card := PanelContainer.new()
	centre.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	card.add_child(box)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(HeroPanel.TEXT_W + 40.0, 520.0)
	box.add_child(scroll)
	_hero_panel = HeroPanel.new()
	_hero_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hero_panel.dismiss_pressed.connect(
		func() -> void:
			_hero_overlay.visible = false
			_ask_dismiss(_hero_panel.army)
	)
	_hero_panel.level_up_pressed.connect(
		func() -> void:
			_hero_overlay.visible = false
			level_up.emit(_hero_panel.army)
	)
	scroll.add_child(_hero_panel)
	var close := UiTheme.button(box, "Close")
	close.name = "HeroClose"
	close.pressed.connect(func() -> void: _hero_overlay.visible = false)


func _open_hero_panel() -> void:
	if selected >= 0:
		_hero_panel.show_army(c, selected)
		_hero_overlay.visible = true


## The right-edge event strip.
func _build_events() -> void:
	_events = Control.new()
	_events.name = "Events"
	_events.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	_events.offset_right = 0.0
	_events.offset_top = TOP_H + 16.0
	_events.offset_bottom = -(BOTTOM_H + 16.0)
	_events.offset_left = -EVENT_W
	add_child(_events)


## A click on the minimap: centre the camera on the sim point under the pointer.
func _jump_minimap(w: Vector2) -> void:
	if c == null:
		return
	var cell := c.grid.cell_of(w)
	if not c.grid.inside(cell):
		return
	_focus_cell = cell
	_rig.focus = c.grid.centre(cell)
	refresh()


## A card of the exchange strips was clicked: move the regiment (every one of its type when `all`) to the other army.
func _exchange_card(from_army: int, rid: int, to_army: int, all: bool) -> void:
	if c == null or c.army_index(from_army) < 0:
		return
	var regs: Array = c.state.armies[c.army_index(from_army)].regiments
	var i: int = regs.find_custom(func(r: Dictionary) -> bool: return r.id == rid)
	if i < 0:
		return
	var key: String = regs[i].key
	var ids: Array = regs.filter(func(r: Dictionary) -> bool: return r.id == rid or (all and r.key == key)).map(
		func(r: Dictionary) -> int: return r.id
	)
	var men := 0
	for id: int in ids:
		var r: Dictionary = regs[regs.find_custom(func(g: Dictionary) -> bool: return g.id == id)]
		if c.exchange(from_army, id, to_army):
			men += int(r.men)
	say("Moved %d %s to %s." % [men, GameData.UNITS[key].name, c.army_name(to_army)] if men > 0 else "Could not move it.")
	refresh()
	army_moved.emit()


## Handles the army panel's `action` signal.
func _army_action(name: String) -> void:
	if c == null:
		return
	if selected < 0 and name in ["encamp", "raid", "open_camp"]:
		return
	match name:
		"encamp":
			if c.encamp(selected):
				say("%s encamps." % c.army_name(selected))
				refresh()
				army_moved.emit()
		"raid":
			if not c.raid(selected).is_empty():
				say("%s raids the foe land." % c.army_name(selected))
				refresh()
				army_moved.emit()
		"open_camp":
			camp_opened.emit(selected)
		"place_converts":
			_place_pressed()
		"open_town":
			_open_city_here()
		"march_on":
			_march_on_pressed()
		"cancel_march":
			c.cancel_march(selected)
			_clear_plan()
			refresh()
		"range":
			_toggle_range()
		"assault":
			_assault_pressed()
		"sally":
			_sally_pressed()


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
	_refresh_plates(v, towns)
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
				hero = String(a.hero),
				men = Regiments.men(a.regiments),
				men_text = _men_text(a, v),
				wounded = int(a.get("champion", { }).get("wounded", 0)) if a.faction == v else 0,
				colour = c.faction_colour(a.faction),
				count = on_cell[a.cell],
				selected = a.id == selected,
				camp = bool(a.get("camp", { }).get("encamped", false)), # an encamped horde shows its camp (phase 8 Part 3)
			}
		)
	_view.set_weather(CampaignData.WEATHER_REGION, c.state.weather.get("now", []))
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


## The unit model a campaign army is drawn with: its hero's (each hero type has its own model), else its faction's base
## troop (the first it recruits), else its first regiment's key.
func _army_model(a: Dictionary) -> String:
	if a.hero != "":
		return a.hero
	var recruits: Array = GameData.FACTIONS.get(c.faction_kind(a.faction), { }).get("recruits", [])
	if not recruits.is_empty() and not recruits[0].is_empty():
		return String(recruits[0][0])
	if not a.regiments.is_empty():
		return String(a.regiments[0].key)
	return ""


## The men on an army's shield: the exact number for the viewer's own, "~" and rounded (`_rough`) for a foe's.
func _men_text(a: Dictionary, v: int) -> String:
	var n := Regiments.men(a.regiments)
	return str(n) if a.faction == v else "~%d" % _rough(n) # rounded as in the army panel


## One plate per town the viewer knows: its name and owner's colour, the garrison (a foe's as last seen, "~" and `_rough`;
## nothing when never counted), the wall and the towers. Rebuilt with the view.
func _refresh_plates(v: int, towns: Array[Dictionary]) -> void:
	var old := _plates.duplicate() # plates are reused by town: a selection does not rebuild them (OPT-31)
	_plates.clear()
	_plate_size.clear()
	_plates_cam = Transform3D() # hang them again
	var hint := _hint_city if selected >= 0 else -1 # the hovered town keeps its hint across the rebuild, while an army could go there
	_hint_city = -2 # neither a town nor none: _set_hint_city tells every plate again
	for t: Dictionary in towns:
		var i: int = t.city
		var known := c.known_city(v, i)
		var garrison := ""
		if not bool(t.ruin) and known.has("garrison"):
			var n := 0
			for k: String in known.garrison:
				n += int(known.garrison[k])
			if n > 0 or int(known.owner) == v:
				garrison = str(n) if int(known.owner) == v else "~%d" % _rough(n)
		var plate: TownPlate = old.get(i)
		old.erase(i)
		if plate == null:
			plate = TownPlate.new()
			plate.name = "Plate%d" % i
			_plates_layer.add_child(plate)
		plate.show_town(String(t.name), t.colour, garrison, int(known.get("wall", 0)) > 0, int(known.get("towers", 0)))
		_plates[i] = plate
		_plate_size[i] = String(t.size)
	for p: TownPlate in old.values():
		p.queue_free()
	_set_hint_city(hint)


## The plate of town `city`, or null when the viewer has not seen the town.
func town_plate(city: int) -> TownPlate:
	return _plates.get(city)


## Hangs every plate over its town: a camera projection each frame, hidden behind the camera or outside the map view.
func _place_plates() -> void:
	if _rig == null or _view == null or _container == null or not _rig.camera.is_inside_tree():
		return
	var cam := _rig.camera
	if cam.global_transform == _plates_cam and _container.size == _plates_size:
		return # nothing moved: the plates hang where they were
	_plates_cam = cam.global_transform
	_plates_size = _container.size
	var view := Rect2(Vector2.ZERO, _container.size)
	var numbers := _view.shield_rects(cam)
	for i: int in _plates:
		var p: TownPlate = _plates[i]
		var top := _view.town_top(i, String(_plate_size[i]))
		if cam.is_position_behind(top):
			p.visible = false
			continue
		var at := cam.unproject_position(top)
		if _view.army_in_town(i): # far away the plate would lie over the army's number
			at.y = minf(at.y, cam.unproject_position(_view.town_foot(i)).y - ARMY_ROOM_PX)
		p.hang_at(at, 4.0)
		for n in numbers: # up, clear of the number of an army behind the town
			if n.intersects(Rect2(p.position, p.size)):
				p.position.y = n.position.y - p.size.y - 2.0
		p.visible = view.has_point(at) # a town on screen; its plate is kept whole on screen at the edges
		p.position = p.position.clamp(view.position, view.end - p.size).round()


## Shows the siege hint on town `city`'s plate and clears it on the others (-1: none).
func _set_hint_city(city: int) -> void:
	if city == _hint_city:
		return
	_hint_city = city
	_plates_cam = Transform3D() # the hint changes a plate's size: hang them again
	for i: int in _plates:
		(_plates[i] as TownPlate).set_hint("siege" if i == city else "")


func _draw_marks() -> void:
	if c == null:
		return
	for pts: PackedVector2Array in attack_arrows():
		if pts.size() < 2:
			continue
		var local := PackedVector2Array()
		for p in pts:
			local.append(p - _container.position)
		var red := Color(0.76, 0.35, 0.29, 0.9)
		_marks_layer.draw_polyline(local, red, 4.0)
		# PLAY-16: an arrowhead at the foe end
		var tip := local[local.size() - 1]
		var back := (local[local.size() - 2] - tip).normalized() * 14.0
		_marks_layer.draw_colored_polygon(PackedVector2Array([tip, tip + back.rotated(0.5), tip + back.rotated(-0.5)]), red)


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
	elif e.is_action_pressed(&"map_range", false):
		_toggle_range()
	elif e.is_action_pressed(&"map_city", false):
		_open_city_here()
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
		var map_rect := Rect2(0.0, TOP_H, size.x, size.y - TOP_H)
		if not map_rect.has_point(e.position):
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
					_order_click(e.position - Vector2(0.0, TOP_H))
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
						_click_map(e.position - Vector2(0.0, TOP_H), _double)
					_double = false
				accept_event()
	elif e is InputEventMouseMotion and (_left_down or _mid_down):
		# a button released outside the window never reports its release: the motion's own mask says it is up
		if _left_down and not (e.button_mask & MOUSE_BUTTON_MASK_LEFT):
			_left_down = false
		if _mid_down and not (e.button_mask & MOUSE_BUTTON_MASK_MIDDLE):
			_mid_down = false
		if not (_left_down or _mid_down):
			return
		if _left_down and e.position.distance_to(_press_px) > DRAG_PX:
			_dragged = true
		_pan(e.relative)
		accept_event()
	elif e is InputEventMouseMotion:
		_hover_local = e.position - Vector2(0.0, TOP_H)
		_hover_timer.start() # the path shows once the mouse has been still for HOVER_WAIT
		if Time.get_ticks_msec() - _cursor_ms >= CURSOR_MS:
			_show_cursor()


## The pointer says what a click at the mouse would do (hover_action).
func _show_cursor() -> void:
	_cursor_ms = Time.get_ticks_msec()
	if not is_visible_in_tree(): # the still-mouse timer may end after the town screen opened
		return
	var action := hover_action(_hover_local)
	Cursors.use(action if action != "" else "point")


## A left click on the map selects what stands under the pointer: one of your armies, a town, or nothing.
func _click_map(local: Vector2, double: bool) -> void:
	var cell: Vector2i = _view.pick(local, _pick_order()).cell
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


## Whether army `id` still exists and belongs to another faction than the one whose turn it is (a stale id is none).
func _is_foe_army(id: int) -> bool:
	var i := c.army_index(id) if id >= 0 else -1
	return i >= 0 and c.state.armies[i].faction != c.state.current


## A right click orders the selected army: a foe army you can see is attacked, anything else is marched to (a foe or
## neutral town is besieged on arrival). With nothing selected it does nothing.
func _order_click(local: Vector2) -> void:
	if selected < 0:
		return
	var hit := _view.pick(local, _pick_order(), selected)
	if hit.cell == NO_CELL:
		return
	_focus_cell = hit.cell
	if _is_foe_army(hit.army):
		_order_attack(hit.army)
	else:
		_order_move(hit.cell)


## What the mouse at `local` (map coordinates) can do now: "select" (a left click picks one of your armies or your own
## town), and with an army selected "attack" (a foe army you can see), "siege" (a town it can take), "march" (other
## ground), each by a right click; "" for nothing.
func hover_action(local: Vector2, picked := { }) -> String:
	if c == null or _view == null:
		return ""
	var hit: Dictionary = picked if not picked.is_empty() else _view.pick(local, _pick_order()) # hover_at picks once (OPT-29)
	var cell: Vector2i = hit.cell
	if cell == NO_CELL:
		return ""
	var own := _own_army_at_cell(cell)
	var city := c.state.city_at_cell(cell)
	if selected < 0 or (own >= 0 and own != selected):
		if own >= 0 or (city >= 0 and c.state.cities[city].owner == c.state.current):
			return "select"
		return ""
	if _is_foe_army(hit.army):
		return "attack"
	if _can_take_cell(cell):
		return "siege"
	return "select" if own == selected else "march"


## The mouse has been still at `local`: with an army selected, plans its march to the cell under it and shows the path.
## The plan is made once per cell. The still-mouse timer calls this; the tests call it directly.
func hover_at(local: Vector2) -> void:
	if c == null or _view == null:
		return
	_show_weather_tip(local)
	if selected < 0 or _playing:
		_set_hint_city(-1)
		return
	var hit: Dictionary = _view.pick(local, _pick_order(), selected)
	var cell: Vector2i = hit.cell
	var action := hover_action(local, hit)
	_set_hint_city(c.state.city_at_cell(cell) if action == "siege" and cell != NO_CELL else -1)
	if cell == _hover_cell:
		return
	if action in ["march", "siege", "attack"]: # PLAY-16: a foe army shows the way and the cost to it too
		_show_plan(cell)
	else:
		_clear_plan()
		_hover_cell = cell


## The weather of the cell under `local` in the small plate under the top bar; hidden over no land.
func _show_weather_tip(local: Vector2) -> void:
	var cell: Vector2i = _view.pick(local, _pick_order()).cell
	_weather_tip.visible = cell != NO_CELL
	if cell == NO_CELL:
		return
	var row := _weather_tip.get_child(0)
	row.get_child(0).kind = c.weather_at(cell)
	row.get_child(1).text = weather_text(cell)
	row.get_child(2).kind = c.forecast_at(cell)
	for k in [0, 2]:
		row.get_child(k).queue_redraw()


## Plans the selected army's march to `cell` and draws it (nothing is drawn when there is no plan).
func _show_plan(cell: Vector2i) -> void:
	var a: Dictionary = c.state.armies[c.army_index(selected)]
	var p := c.plan(selected, cell)
	_clear_plan()
	_hover_cell = cell
	if _hover_said != "" and _msg.text == _hover_said: # PLAY-16: the last hover's reason goes when the mouse moves on
		say("")
	_hover_said = ""
	if cell != a.cell and p.reason != "":
		_hover_said = p.reason # PLAY-16: an unreachable cell says why
		say(p.reason)
	if cell == a.cell or p.reason != "":
		return
	_plan = p
	_view.show_path(p.cells, p.ends)
	_view.show_reach(_reach_cells(a))
	_marks_layer.queue_redraw()
	_update_panels()


## The checks every order shares. "-" when nothing may be said (no army, a battle waiting, a walk playing), "" when the
## selected army may go, else the reason it may not.
func _order_blocked() -> String:
	if selected < 0 or c == null or c.army_index(selected) < 0 or not c.state.pending_battle.is_empty() or _playing:
		return "-"
	if c.state.armies[c.army_index(selected)].points <= 0.0:
		return "This army has no moves left this turn."
	return c.can_march(selected)


## Runs `go`, after a confirmation when the selected army is the only one besieging a town (it leaves the siege).
func _leave_siege_then(go: Callable) -> void:
	var city := c.besieged_city(selected)
	if city >= 0 and c.siege_of(city).armies == [selected]:
		ask(
			"Leave the siege of %s?" % c.map().nodes[c.state.cities[city].node].city,
			"The ladders built are lost.",
			"Leave",
			"Stay",
			go,
			true,
		)
		return
	go.call()


## The walk order: marches the selected army to `cell` (through Campaign.move_army) and plays the walk.
func _order_move(cell: Vector2i) -> void:
	var blocked := _order_blocked()
	if blocked == "-":
		return
	var a: Dictionary = c.state.armies[c.army_index(selected)]
	if cell == a.cell and not _can_take_cell(cell):
		return
	if blocked != "":
		say(blocked)
		return
	var p := c.plan(selected, cell)
	if p.reason != "":
		say(p.reason)
		return
	var id := selected
	if cell == a.cell:
		_do_move(id, cell)
	else:
		_leave_siege_then(func() -> void: _do_move(id, cell))


func _do_move(id: int, cell: Vector2i) -> void:
	Tips.done(self, "march")
	var from: Vector2i = c.state.armies[c.army_index(id)].cell
	c.move_army(id, cell)
	_ordered(id, from)


## Orders an attack on the army `foe` and plays the walk.
func _order_attack(foe: int) -> void:
	var blocked := _order_blocked()
	if blocked == "-":
		return
	if blocked != "":
		say(blocked)
		return
	var id := selected
	_leave_siege_then(func() -> void: _do_attack(id, foe))


func _do_attack(id: int, foe: int) -> void:
	var from: Vector2i = c.state.armies[c.army_index(id)].cell
	c.attack_army(id, foe)
	_ordered(id, from)


## Shows what an order did: the walk, or, when army `id` could not take one step from `from`, that it waits for next turn.
func _ordered(id: int, from: Vector2i) -> void:
	_clear_plan()
	refresh()
	play(c.take_moves())
	var i := c.army_index(id)
	if i >= 0 and c.state.pending_battle.is_empty() and c.state.armies[i].cell == from and c.has_order(id):
		var why := "Too few moves left for the next step: it goes on next turn."
		if _playing:
			_say_after_play = why
		else:
			say(why)
	_moved()


## The `army_moved` after an order: the scene opens the pre-battle panel on it, so while the march plays it waits for the
## end of the playback (`_finish_play`), else the panel would cover the walk.
func _moved() -> void:
	if _playing:
		_moved_after_play = true
	else:
		army_moved.emit()


## The cells the army can still reach this turn (a Dijkstra flood over the ground costs, bounded by its points).
func _reach_cells(a: Dictionary) -> Array[Vector2i]:
	var key := [a.id, a.cell, a.points, c.state.armies.size()] # the flood is repeated only when one of these moves (OPT-29)
	if key == _reach_key:
		return _reach_cache
	var out: Array[Vector2i] = []
	_reach_key = key
	_reach_cache = out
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
					if not best.has(n):
						open.append(n)
					best[n] = nd # a cell is queued once: it is in `open` exactly when it is in `best` and not yet taken
	return out


func _deselect() -> void:
	if selected >= 0:
		selected = -1
		_clear_plan()
		refresh()


## No hovered march: what stays drawn is the selected army's standing order and, with the Range toggle on, its reach.
func _clear_plan() -> void:
	_hover_cell = NO_CELL
	_plan = { }
	if _view == null:
		return
	var cells: Array[Vector2i] = []
	var ends: Array[int] = []
	var reach: Array[Vector2i] = []
	var i := c.army_index(selected) if c != null and selected >= 0 else -1
	if i >= 0 and not _playing:
		var a: Dictionary = c.state.armies[i]
		if a.target != NO_CELL:
			var key := [a.id, a.cell, a.target, a.points]
			if key != _order_key: # hovering clears the plan at every cell: the way is searched once
				_order_key = key
				_order_plan = c.plan(selected, a.target)
			if _order_plan.reason == "":
				cells = _order_plan.cells
				ends = _order_plan.ends
		if Settings.map_range:
			reach = _reach_cells(a)
	_view.show_path(cells, ends)
	_view.show_reach(reach)
	_view.show_raid(_raid_towns(), CampaignData.RAID_REACH)


## The cells of the towns the selected army may raid round: a horde's, the viewer's own army, towns he has seen.
func _raid_towns() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var i := c.army_index(selected) if c != null and selected >= 0 else -1
	if i < 0 or not c.is_horde(c.state.armies[i].faction) or c.state.armies[i].faction != viewer():
		return out
	for k in c.state.cities.size():
		var seen := c.known_city(viewer(), k)
		if not seen.is_empty() and seen.owner != viewer() and not seen.get("ruin", false):
			out.append(c.state.cities[k].cell)
	return out


func _toggle_range() -> void:
	Settings.map_range = not Settings.map_range
	Settings.save_settings()
	_clear_plan()
	refresh()


## The person confirms the selected army's march of an earlier turn.
func _march_on_pressed() -> void:
	var blocked := _order_blocked()
	if blocked != "":
		if blocked != "-":
			say(blocked)
		return
	var id := selected
	_leave_siege_then(
		func() -> void:
			c.march_on(id)
			_clear_plan()
			refresh()
			play(c.take_moves())
			_moved()
	)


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
	return 2.0 * _rig.distance * tan(half) / maxf(_container.size.y, 1.0) # the camera fov is the vertical one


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
		var at := _view.spot(cell)
		_walk_pts.append(Vector3(at.x, 0.0, at.y))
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
	if c != null and _rig != null and not _locked and not confirm_open and not _help.visible and is_visible_in_tree():
		var dir := Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
		if dir != Vector2.ZERO:
			_rig.pan(dir, delta)
	_place_plates()
	if _minimap != null and _rig != null and _rig.camera.global_transform != _minimap_cam:
		_minimap_cam = _rig.camera.global_transform # the view box follows every camera move (wheel, drag, keys)
		_minimap.set_view(_minimap_view())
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
	var p := _walk_pts[i].lerp(_walk_pts[i + 1], at - i)
	_walk_node.position = Vector3(p.x, _view.ground_height_at(Vector2(p.x, p.z)), p.z)


func _finish_play() -> void:
	_playing = false
	_walking = false
	_walk_node = null
	refresh()
	if _say_after_play != "": # after the refresh, which clears the line of what was selected before
		say(_say_after_play)
		_say_after_play = ""
	if _moved_after_play:
		_moved_after_play = false
		army_moved.emit()


# ---- the place actions ----

## Where the Place converts plate puts the pool: the selected own army (near own land), else the focused own town's
## garrison. {} when neither is a place (the plate is hidden).
func _place_target(me: int, city: int) -> Dictionary:
	if selected >= 0 and c.army_index(selected) >= 0 and c.state.armies[c.army_index(selected)].faction == me:
		return { army = selected }
	if city >= 0 and c.state.cities[city].owner == me:
		return { city = city }
	return { }


func _place_pressed() -> void:
	var where := _place_target(c.state.current, c.state.city_at_cell(_focus_cell))
	if where.is_empty():
		return
	var n := c.place_converts(where, c.converts_of(c.state.current))
	Tips.done(self, "converts")
	say("%d converts join as zealots." % n if n > 0 else "No place here takes them: stand in your own land with room for a regiment.")
	refresh()
	army_moved.emit()


## The hero card of army `id` in the panel (the map's own card; null when the panel shows none).
func hero_panel(id: int) -> HeroPanel:
	return _hero_panel if _hero_panel.army == id else null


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
	var city := _panel_city()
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


## The map nodes of the cities under siege (each carries the besiegers' tents).
func sieged_nodes() -> Array[int]:
	var out: Array[int] = []
	for i in c.state.cities.size():
		if not c.siege_of(i).is_empty():
			out.append(c.state.cities[i].node)
	return out


func assault_button() -> Button:
	return _army_panel.assault_button()


func sally_button() -> Button:
	return _army_panel.sally_button()


## The Encamp, Raid and Open camp plates of the panel (the tests read them).
func place_button() -> Button:
	return _army_panel.place_button()


func encamp_button() -> Button:
	return _army_panel.encamp_button()


func raid_button() -> Button:
	return _army_panel.raid_button()


func camp_button() -> Button:
	return _army_panel.open_camp_button()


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
	Tips.done(self, "end_turn")
	ask("End turn?", "", "Yes", "No", end_turn_pressed.emit)


## The confirm dialog (ConfirmDialog): `on_yes` runs on yes; `safe` starts the focus on no.
func ask(title: String, text: String, yes: String, no: String, on_yes: Callable, safe := false) -> void:
	Tips.clear(self) # never over a question
	_confirm.open(title, text, yes, no, on_yes, safe)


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


## The ids of the faction whose turn it is on a cell.
func _own_ids_on(cell: Vector2i) -> Array[int]:
	var out: Array[int] = []
	for id in c.state.armies_on(cell):
		if c.state.armies[c.army_index(id)].faction == c.state.current:
			out.append(id)
	return out


## Army ids a click on a stacked cell prefers: the selected army, then the viewer's own.
func _pick_order() -> Array:
	var out: Array = [selected] if selected >= 0 else []
	for a: Dictionary in c.state.armies:
		if a.faction == c.state.current:
			out.append(a.id)
	return out


func _own_army_at_cell(cell: Vector2i) -> int:
	var ids := _own_ids_on(cell)
	return ids[0] if not ids.is_empty() else -1


func _colour(faction: int) -> Color:
	return c.faction_colour(faction)


func _faction_name(faction: int) -> String:
	return c.faction_name(faction)


func _rough(n: int) -> int:
	return ArmyPanel.rough(n)
