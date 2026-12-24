class_name Tutorial
extends CanvasLayer
## The two playable lessons (owner note 21): a battle and a short campaign with the Lantern Holds. A lesson is a table of
## steps (battle_steps, campaign_steps): {title, text, done, at, was}. A step names one action; `at` is the screen rect
## to frame (Rect2() for none) and `done` is true once the game's own state shows the person did it; `was`, read when the
## step begins, is what `done` compares with. The last step has no `done`: its button goes back to the menu.
## `lesson` and `step` are static, so a lesson goes through scene changes (the campaign's siege battle). Each battle and
## campaign scene calls `attach` when it is ready. While a lesson runs the first-time tips are off and the campaign
## writes no saves; the only thing kept is Settings.tutorial_offered.

const MENU_SCENE := "res://game/main_menu.tscn"
const BATTLE_SCENE := "res://game/battle.tscn"
const CAMPAIGN_SCENE := "res://game/campaign_scene.tscn"
const WIDTH := 300.0 # of the text
const MARGIN := 12.0
const VILLAGE := 1 # city indices of the campaign lesson (0 is the person's town): the empty village to take,
const FORT := 2 # and the walled one to besiege
## The campaign lesson's places (CampaignData.MAP node indices, the last one added for the lesson): town and village are
## one turn's march apart, village and fort too.
const HOME_NODE := 4
const VILLAGE_NODE := 5
const FORT_AT := Vector2(400, 290)

static var lesson := "" # "battle", "campaign", "" none
static var step := 0

var host: Node # the Battle or CampaignScene below
var _steps: Array[Dictionary]
var _entered := -1
var _was: Variant
var _box: PanelContainer
var _title: Label
var _text: Label
var _button: Button
var _frame: Frame


## The pulsing gold frame round what the step is about.
class Frame:
	extends Control
	var target := Rect2()


	func _draw() -> void:
		if target.size == Vector2.ZERO:
			return
		var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.006)
		var r := target.grow(5.0 + 4.0 * beat)
		draw_rect(r.grow(3.0), Color(0, 0, 0, 0.7), false, 3.0)
		draw_rect(r, UiTheme.GOLD.lightened(0.3 * beat), false, 4.0)


## Sets a lesson up and returns the scene to change to.
static func begin(kind: String) -> String:
	stop()
	lesson = kind
	if kind == "battle":
		Battle.pending = battle_setup()
		Battle.return_scene = MENU_SCENE
		return BATTLE_SCENE
	CampaignScene.current = Campaign.from_state(campaign_state())
	return CAMPAIGN_SCENE


## Ends the lesson, if one runs, and drops what it set up.
static func stop() -> void:
	if lesson == "":
		return
	lesson = ""
	step = 0
	Battle.pending = null
	Battle.return_scene = Battle.MENU_SCENE
	Battle.last_setup = null
	Battle.last_result = null
	CampaignScene.current = null


## Puts the lesson's box over `node` (a Battle or CampaignScene) while a lesson runs.
static func attach(node: Node) -> void:
	if lesson == "" or node.has_node(^"Tutorial"):
		return
	var t := Tutorial.new()
	t.name = "Tutorial"
	t.host = node
	node.add_child(t)


static func battle_setup() -> BattleSetup:
	var st := BattleSetup.new()
	st.seed = 1
	st.arena = Rect2(0, 0, 200, 130)
	st.sides.append(
		Presets._side(
			"humans",
			"human",
			"",
			{ spearman = 60, archer = 40, rider = 30 },
			Vector2(45, 65),
		)
	)
	# "idle": nobody commands them until the last step, they only hold their ground
	st.sides.append(Presets._side("dead", "idle", "", { swarm = 120 }, Vector2(155, 65)))
	st.scale_units(1.0, 1000000)
	return st


static func campaign_state() -> CampaignState:
	var s := CampaignState.new()
	s.seed = 1
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	s.rng_state = rng.state
	var nodes: Array = s.map.nodes # a copy of CampaignData.MAP
	for n: Dictionary in nodes:
		n.city = ""
	nodes[HOME_NODE].city = "Harrowgate"
	nodes[VILLAGE_NODE].city = "Millford"
	nodes[3].city = "Duskhallow"
	s.map.roads.append([VILLAGE_NODE, nodes.size()])
	nodes.append({ pos = FORT_AT, city = "Cairn Post", ground = "plain" })
	s.factions.append(
		{
			key = "humans",
			controller = "human",
			gold = 2000,
			home = HOME_NODE,
			alive = true,
			bones = 0,
			meat = 0,
			converts = 0,
		}
	)
	# "idle": the foe takes no turns (Campaign.advance)
	s.factions.append(
		{
			key = "dead",
			controller = "idle",
			gold = 0,
			home = 3,
			alive = true,
			bones = 0,
			meat = 0,
			converts = 0,
		}
	)
	var grid := MapGrid.of(s.map)
	s.add_city(
		{
			node = HOME_NODE,
			owner = 0,
			size = "town",
			buildings = { keep = 1, barracks = 1, range = 1, market = 1, wall = 1 },
			garrison = { recruit = 40 },
		},
		grid,
	)
	s.add_city(
		{
			node = VILLAGE_NODE,
			owner = -1,
			size = "village",
			buildings = { keep = 1, barracks = 1, market = 0, wall = 0 },
			garrison = { },
		},
		grid,
	)
	s.add_city(
		{
			node = nodes.size() - 1,
			owner = 1,
			size = "village",
			buildings = { keep = 1, wall = 1 },
			garrison = { swarm = 60 },
		},
		grid,
	)
	s.add_city(
		{
			node = 3,
			owner = 1,
			size = "town",
			buildings = { keep = 1, wall = 1 },
			garrison = { swarm = 100 },
		},
		grid,
	) # or taking the fort would end the campaign
	s.add_army(
		{
			faction = 0,
			node = HOME_NODE,
			main = true,
			units = { spearman = 120, archer = 60, ram = 1 },
		},
		grid,
	)
	return s


static func battle_steps() -> Array[Dictionary]:
	var out: Array[Dictionary] = [
		{
			title = "Camera",
			text = "Move the view with W, A, S and D.",
			was = func(b: Battle) -> Vector2:
				return b.camera.focus,
			done = func(b: Battle, was: Vector2) -> bool:
				return b.camera.focus.distance_to(was) > 8.0,
		},
		{
			title = "Zoom",
			text = "Turn the mouse wheel.",
			was = func(b: Battle) -> float:
				return b.camera.distance,
			done = func(b: Battle, was: float) -> bool:
				return absf(b.camera.distance - was) > 8.0,
		},
		{
			title = "Turn",
			text = "Hold the middle mouse button and drag sideways.",
			was = func(b: Battle) -> float:
				return b.camera.yaw,
			done = func(b: Battle, was: float) -> bool:
				return absf(angle_difference(b.camera.yaw, was)) > 0.3,
		},
		{
			title = "Start",
			text = "Press Start the battle.",
			at = func(b: Battle) -> Rect2:
				return _of(b.hud.deploy_start_button()),
			done = func(b: Battle, _was: Variant) -> bool:
				return not b.deploying,
		},
		{
			title = "Select",
			text = "Click the spearmen's card.",
			at = func(b: Battle) -> Rect2:
				return _card(b, "spearman"),
			done = func(b: Battle, _was: Variant) -> bool:
				return _picked(b, "spearman"),
		},
		{
			title = "Move",
			text = "Right click the marked ground.",
			at = func(b: Battle) -> Rect2:
				return _ground(b, Vector2(62, 60), Vector2(62, 70)) if _picked(b, "spearman") else _card(
					b,
					"spearman",
				),
			was = func(b: Battle) -> Array:
				return _bands(b, "point"),
			done = func(b: Battle, was: Array) -> bool:
				return _held(b) and _bands(b, "point") != was,
		},
		{
			title = "Draw a line",
			text = "Hold the right button, drag along the mark, let go.",
			at = func(b: Battle) -> Rect2:
				return _ground(b, Vector2(70, 52), Vector2(70, 78)) if _picked(b, "spearman") else _card(
					b,
					"spearman",
				),
			was = func(b: Battle) -> Array:
				return _bands(b, "width"),
			done = func(b: Battle, was: Array) -> bool:
				return _held(b) and _bands(b, "width") != was,
		},
		{
			title = "Formation",
			text = "Press Shield wall.",
			at = func(b: Battle) -> Rect2:
				return _of(b.hud.bar.plate(Controls.shape_action("wall"))) if _picked(b, "spearman") else _card(
					b,
					"spearman",
				),
			done = func(b: Battle, _was: Variant) -> bool:
				return "wall" in _bands(b, "shape"),
		},
		{
			title = "Archers",
			text = "Click the archers' card.",
			at = func(b: Battle) -> Rect2:
				return _card(b, "archer"),
			done = func(b: Battle, _was: Variant) -> bool:
				return _picked(b, "archer") or _men(b, "archer").is_empty(),
		},
		{
			title = "Range",
			text = "Hold Space to see how far they shoot, then let go.",
			was = func(_b: Battle) -> Dictionary:
				return { seen = false },
			done = func(b: Battle, was: Dictionary) -> bool:
				was.seen = was.seen or b.ranges_held
				return was.seen and not b.ranges_held,
		},
		{
			title = "Blades",
			text = "Press R: the archers draw their blades.",
			at = func(b: Battle) -> Rect2:
				return _of(b.hud.bar.plate(&"blades")) if _picked(b, "archer") else _card(
					b,
					"archer",
				),
			done = func(b: Battle, _was: Variant) -> bool:
				var men := _men(b, "archer")
				return men.all(
					func(u: SimUnit) -> bool:
						return not u.ranged,
				),
		},
		{
			title = "Bows",
			text = "Press R again: back to the bows.",
			at = func(b: Battle) -> Rect2:
				return _of(b.hud.bar.plate(&"blades")) if _picked(b, "archer") else _card(
					b,
					"archer",
				),
			done = func(b: Battle, _was: Variant) -> bool:
				return _men(b, "archer").all(
					func(u: SimUnit) -> bool:
						return u.ranged,
				),
		},
		{
			title = "Attack",
			text = "Right click the skeletons to attack them.",
			at = func(b: Battle) -> Rect2:
				return _foe(b),
			on = func(b: Battle) -> void: # they stand far off: show them
				b.camera.focus = _foe_at(b)
				b.camera.distance = maxf(b.camera.distance, 45.0),
			done = func(b: Battle, _was: Variant) -> bool:
				return b.sim.sides[b.human].bands.values().any(
					func(band: Dictionary) -> bool:
						return band.order == BattleSim.Order.CHARGE and band.target >= 0,
				),
		},
		{
			title = "Riders",
			text = "Click the riders' card.",
			at = func(b: Battle) -> Rect2:
				return _card(b, "rider"),
			done = func(b: Battle, _was: Variant) -> bool:
				return _picked(b, "rider") or _men(b, "rider").is_empty(),
		},
		{
			title = "Charge",
			text = "Press Charge.",
			at = func(b: Battle) -> Rect2:
				return _of(b.hud.bar.plate(&"charge")) if _picked(b, "rider") else _card(b, "rider"),
			done = func(b: Battle, _was: Variant) -> bool:
				return (
					_men(b, "rider").is_empty()
					or (BattleSim.Order.CHARGE in _bands(b, "order", "rider"))
				),
		},
		{
			title = "Win",
			text = "Now they fight back. Beat them all.",
			on = func(b: Battle) -> void:
				b.sim.sides[1 - b.human].controller = "ai",
			done = func(b: Battle, _was: Variant) -> bool:
				return b.over,
		},
		{
			title = "Lesson over",
			text = "You can command a battle.",
			at = func(b: Battle) -> Rect2:
				return _of(b.hud._result_back),
		},
	]
	return out


static func campaign_steps() -> Array[Dictionary]:
	var out: Array[Dictionary] = [
		{
			title = "Your army",
			text = "Left click your army.",
			at = func(s: CampaignScene) -> Rect2:
				return _army(s),
			done = func(s: CampaignScene, _was: Variant) -> bool:
				return _chosen(s),
		},
		{
			title = "March",
			text = "Right click the marked ground.",
			at = func(s: CampaignScene) -> Rect2:
				var way := (s.current.node_cell(HOME_NODE) + s.current.node_cell(VILLAGE_NODE)) / 2
				return _cell(s, way) if _chosen(s) else _army(s),
			was = func(s: CampaignScene) -> Vector2i:
				return _my(s).cell,
			done = func(s: CampaignScene, was: Vector2i) -> bool:
				return _my(s).cell != was,
		},
		{
			title = "Take a town",
			text = "Right click the empty village.",
			at = func(s: CampaignScene) -> Rect2:
				return _town(s, VILLAGE) if _chosen(s) else _army(s),
			done = func(s: CampaignScene, _was: Variant) -> bool:
				return s.current.state.cities[VILLAGE].owner == 0,
		},
		{
			title = "Go in",
			text = "Double click your new village.",
			at = func(s: CampaignScene) -> Rect2:
				return _town(s, VILLAGE),
			done = func(s: CampaignScene, _was: Variant) -> bool:
				return s.city_screen.visible and s.city_screen.city == VILLAGE,
		},
		{
			title = "Buildings",
			text = "Press Buildings.",
			at = func(s: CampaignScene) -> Rect2:
				return _of(s.city_screen._buildings) if s.city_screen.visible else _town(s, VILLAGE),
			done = func(s: CampaignScene, _was: Variant) -> bool:
				return s.city_screen.visible and s.city_screen._side.visible,
		},
		{
			title = "Build",
			text = "Pick a building and press Build.",
			at = func(s: CampaignScene) -> Rect2:
				var cs := s.city_screen
				if not cs.visible:
					return _town(s, VILLAGE)
				if cs._confirm.is_open:
					return _of(cs._confirm.yes)
				return _of(cs._d_build) if cs._side.visible else _of(cs._buildings),
			done = func(s: CampaignScene, _was: Variant) -> bool:
				return not s.current.state.cities[VILLAGE].building.is_empty(),
		},
		{
			title = "Troops",
			text = "Press Garrison and recruits.",
			at = func(s: CampaignScene) -> Rect2:
				return _of(s.city_screen._troops) if s.city_screen.visible else _town(s, VILLAGE),
			done = func(s: CampaignScene, _was: Variant) -> bool:
				return s.city_screen.visible and s.city_screen.panel_open,
		},
		{
			title = "Hire",
			text = "Click a troop card to hire them.",
			at = func(s: CampaignScene) -> Rect2:
				var cs := s.city_screen
				if not cs.visible:
					return _town(s, VILLAGE)
				if not cs.panel_open:
					return _of(cs._troops)
				for card: UnitCard in cs._recruit.values():
					if not card.disabled:
						return _of(card)
				return Rect2(),
			was = func(s: CampaignScene) -> int:
				return Regiments.men(s.current.state.cities[VILLAGE].garrison_regiments),
			done = func(s: CampaignScene, was: int) -> bool:
				return Regiments.men(s.current.state.cities[VILLAGE].garrison_regiments) > was,
		},
		{
			title = "Back",
			text = "Close this and go back to the map.",
			at = func(s: CampaignScene) -> Rect2:
				var cs := s.city_screen
				if cs.panel_open:
					return _of(cs._panel_box.get_node_or_null("Close") as Control)
				return _of(cs.back_button()),
			done = func(s: CampaignScene, _was: Variant) -> bool:
				return not s.city_screen.visible,
		},
		{
			title = "End the turn",
			text = "Press End turn, then Yes.",
			at = func(s: CampaignScene) -> Rect2:
				return _end_turn(s),
			was = func(s: CampaignScene) -> int:
				return s.current.state.turn,
			done = func(s: CampaignScene, was: int) -> bool:
				return s.current.state.turn > was,
		},
		{
			title = "Siege",
			text = "Select your army, then right click the walled town.",
			at = func(s: CampaignScene) -> Rect2:
				return _town(s, FORT) if _chosen(s) else _army(s),
			done = func(s: CampaignScene, _was: Variant) -> bool:
				return (
					not s.current.siege_of(FORT).is_empty()
					or s.current.state.cities[FORT].owner == 0
				),
		},
		{
			title = "Assault",
			text = "Your ram can break the gate. Press Assault.",
			at = func(s: CampaignScene) -> Rect2:
				return _of(s.map._army_panel.assault_button()) if _chosen(s) else _army(s),
			done = func(s: CampaignScene, _was: Variant) -> bool:
				return (
					not s.current.state.pending_battle.is_empty()
					or s.current.state.cities[FORT].owner == 0
				),
		},
		{
			title = "Fight or calculate",
			text = "Fight plays the battle. Auto-resolve only counts it. Choose one.",
			at = func(s: CampaignScene) -> Rect2:
				if s._ask_dlg.is_open:
					return _of(s._ask_dlg.yes)
				if s.flow_visible():
					return _of(s.flow_a).merge(_of(s.flow_x)) if s.flow_x.visible else _of(s.flow_a)
				return _of(s.map._army_panel.assault_button()) if _chosen(s) else _army(s),
			done = func(s: CampaignScene, _was: Variant) -> bool:
				return s.current.state.cities[FORT].owner == 0,
		},
		{
			title = "Lesson over",
			text = "You can run a campaign. Without a ram, end turns until ladders are built.",
		},
	]
	return out


func _ready() -> void:
	layer = 20
	_steps = battle_steps() if lesson == "battle" else campaign_steps()
	_frame = Frame.new()
	_frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_frame)
	_box = PanelContainer.new()
	_box.theme = UiTheme.make()
	add_child(_box)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	_box.add_child(v)
	_title = UiTheme.heading(v, "")
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text = UiTheme.label(v, "")
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size.x = WIDTH
	_button = UiTheme.button(
		v,
		"Skip lesson",
		Vector2(0, 36),
		"Leave the lesson and go to the main menu",
	)
	_button.focus_mode = Control.FOCUS_NONE # or Space and Enter, which the lesson asks for, would press it
	_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	_button.pressed.connect(skip)
	if lesson == "battle": # everybody stands until told: with no hero to follow they would drift
		var sim := (host as Battle).sim
		for side in sim.sides.size():
			sim.halt_units(side, sim.group_ids(side, "all"))
	_process(0.0)


func _process(_delta: float) -> void:
	if lesson == "": # ended under us
		queue_free()
		return
	if lesson == "campaign" and host is Battle: # the siege, fought by hand: the steps wait for the campaign to come back
		var b := host as Battle
		_show(
			"Siege battle",
			"Press Start. Your ram breaks the gate, then take the town.",
			_of(b.hud.deploy_start_button()),
			Vector2(8, 108),
		)
		_box.visible = not b.over
		return
	if host is Battle and (host as Battle).over:
		step = maxi(step, _steps.size() - 1) # the fight ended early
	var s := _steps[step]
	if _entered != step:
		_entered = step
		_was = s.was.call(host) if s.has("was") else null
		if s.has("on"):
			s.on.call(host)
	if s.has("done") and s.done.call(host, _was):
		step += 1
		s = _steps[step]
	_button.text = "Skip lesson" if s.has("done") else "Main menu"
	var at: Rect2 = s.at.call(host) if s.has("at") else Rect2()
	var corner := Vector2(8, 108)
	var width := float(WIDTH)
	if host is CampaignScene:
		var cs := host as CampaignScene
		corner = Vector2(8, 70) if cs.city_screen.visible or cs.flow_visible() else Vector2(
			272,
			112,
		) # right of the ribbon
		if cs.city_screen.visible and cs.city_screen._panel.visible: # the troop panel fills the screen; its middle is empty
			corner = get_viewport().get_visible_rect().size * 0.5 + Vector2(-270, 10)
		if cs.flow_visible(): # the battle and result panel: the box narrows to the strip left of it
			var chrome := _box.get_theme_stylebox("panel").get_minimum_size().x
			width = minf(width, cs.flow_panel_rect().position.x - corner.x - 8.0 - chrome)
	_title.custom_minimum_size.x = width
	_text.custom_minimum_size.x = width
	_show("%s  %d/%d" % [s.title, step + 1, _steps.size()], s.text, at, corner)
	# the result panel fills the middle of the screen: nothing may lie on it, its Back button is framed instead
	_box.visible = not (host is Battle and (host as Battle).over) \
			and not (host is CampaignScene and not s.has("done")
	and (host as CampaignScene).flow_visible())


## The box at `corner`, or at the other side of the screen when it would cover `at`; the frame round `at`.
func _show(title: String, text: String, at: Rect2, corner: Vector2) -> void:
	_title.text = title
	_text.text = text
	var screen := get_viewport().get_visible_rect().size
	if at.size != Vector2.ZERO: # a place off the screen is framed at its edge, which shows the way
		at.position = at.position.clamp(
			Vector2.ONE * MARGIN,
			(screen - at.size - Vector2.ONE * MARGIN).max(Vector2.ZERO),
		)
	var size := _box.get_combined_minimum_size()
	var spot := corner
	for p: Vector2 in [corner, Vector2(screen.x - size.x - 8.0, corner.y)]:
		if not Rect2(p, size).intersects(at.grow(12.0)):
			spot = p
			break
	_box.position = spot
	_box.size = size
	_frame.target = at
	_frame.queue_redraw()


## Ends the lesson and goes to the main menu (stays put in a test, where the scene is not the current one).
func skip() -> void:
	var tree := get_tree()
	var current := tree.current_scene == host
	stop()
	Engine.time_scale = 1.0
	queue_free()
	if current:
		tree.change_scene_to_file(MENU_SCENE)


## What the box says, for tests.
func text() -> String:
	return _text.text


func target() -> Rect2:
	return _frame.target


func skip_button() -> Button:
	return _button


static func _of(c: Control) -> Rect2:
	return c.get_global_rect() if c != null and c.is_visible_in_tree() else Rect2()

# ---- battle helpers ----


## The person's living men of troop `key`.
static func _men(b: Battle, key: String) -> Array[SimUnit]:
	var out: Array[SimUnit] = []
	for u in b.sim.units:
		if (
			u.side == b.human and not u.dead and u.band >= 0
			and b.sim.sides[b.human].bands[u.band].key == key
		):
			out.append(u)
	return out


## The selection is a pick of `key` alone (not the whole army the battle starts with).
static func _picked(b: Battle, key: String) -> bool:
	if b.selected_group != "" or b.selection.is_empty():
		return false
	return b.selection.all(
		func(id: int) -> bool:
			var u := b.sim.units[id]
			return u.band >= 0 and b.sim.sides[b.human].bands[u.band].key == key,
	)


## `field` of each of the person's regiments (of troop `key`, "" all).
static func _bands(b: Battle, field: String, key := "") -> Array:
	var out := []
	for band: Dictionary in b.sim.sides[b.human].bands.values():
		if key == "" or band.key == key:
			out.append(band[field])
	return out


## Some regiment of the person holds a place.
static func _held(b: Battle) -> bool:
	return BattleSim.Order.HOLD in _bands(b, "order")


static func _card(b: Battle, key: String) -> Rect2:
	var men := _men(b, key)
	return Rect2() if men.is_empty() else _of(b.hud.bar.regiment_card(men[0].band))


## The screen rect round the ground points `a` and `b`.
static func _ground(b: Battle, a: Vector2, c: Vector2) -> Rect2:
	var cam := b.camera.camera
	var r := Rect2(cam.unproject_position(Vector3(a.x, b.view.land_height_at(a), a.y)), Vector2.ZERO)
	r = r.expand(cam.unproject_position(Vector3(c.x, b.view.land_height_at(c), c.y)))
	return r.grow(24.0)


## Where one foe stands: the man nearest the middle of them all (the middle itself may be a gap between regiments).
static func _foe_at(b: Battle) -> Vector2:
	var men := b.sim.units.filter(
		func(u: SimUnit) -> bool:
			return u.side != b.human and not u.dead,
	)
	if men.is_empty():
		return Vector2.INF
	var mid := Vector2.ZERO
	for u: SimUnit in men:
		mid += u.pos / men.size()
	var best: SimUnit = men[0]
	for u: SimUnit in men:
		if u.pos.distance_squared_to(mid) < best.pos.distance_squared_to(mid):
			best = u
	return best.pos


static func _foe(b: Battle) -> Rect2:
	var p := _foe_at(b)
	return Rect2() if p == Vector2.INF else _ground(b, p, p).grow(20.0)

# ---- campaign helpers ----


## The person's army; { } when it is gone (a lost siege: only Skip is left).
static func _my(s: CampaignScene) -> Dictionary:
	for a: Dictionary in s.current.state.armies:
		if a.faction == 0:
			return a
	return { cell = Campaign.NO_CELL, id = -2 }


static func _chosen(s: CampaignScene) -> bool:
	return s.map.selected == _my(s).id


static func _cell(s: CampaignScene, cell: Vector2i) -> Rect2:
	if not s.map.is_visible_in_tree() or s.city_screen.visible or cell == Campaign.NO_CELL:
		return Rect2()
	return Rect2(s.map.global_position + s.map.screen_of(cell) - Vector2(30, 30), Vector2(60, 60))


static func _army(s: CampaignScene) -> Rect2:
	return _cell(s, _my(s).cell)


static func _town(s: CampaignScene, city: int) -> Rect2:
	return _cell(s, s.current.state.cities[city].cell)


static func _end_turn(s: CampaignScene) -> Rect2:
	if s.map.confirm_open:
		return _of(s.map._confirm.yes)
	return _of(s.map._end_turn)
