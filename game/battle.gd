class_name Battle
extends Node
## One playable battle: owns the sim, the 3D view, the camera and the HUD. Steps the sim at BattleSim.STEP from
## accumulated frame time, turns input into orders for the human side (the first side whose controller is "human";
## with none the battle is only watched) and reports the end with `finished`.
## Troop selection (Total War style): left click a band, shift adds, left drag a box (a drag under DRAG_PX is a click),
## click on empty ground clears; right click or F1 holds the selection at the point, a right drag from a to b holds it
## as a line along a-b (as wide as the line, facing away from it). Gamepad: X taps a band or, held
## PAD_BOX_HOLD seconds while the camera moves, draws a box from the crosshair's first ground point; Y adds; B clears.
## A battle with a human side starts with `deploying`: the sim waits until the HUD's Start button (deploy_start) begins
## the battle; the selection is placed with a right click (a point) or a right drag (a line) through sim.deploy_line,
## the side's deploy_zone is drawn on the ground. Camera, selection, pause and formations work, other orders do not.
## Going back: Esc (the pause panel continues, the result panel leaves) and pad B (leaves from both), plus the panels'
## Leave / Back buttons that Enter or A press when focused. Enter itself never leaves.
## Dev aid: `-- --shot=<prefix>` saves <prefix>_deploy.png (only when deploying), _deploy_drag.png (a right drag in deployment), <prefix>_1s.png, _15s.png, _groups.png (control groups as cards in the command bar), _split_before.png and _split_after.png (the default groups, then Split on the infantry and the cavalry), _ranges_near.png (Space held at the play distance, archers selected), _ranges.png (Space held from 80 m; in a siege also _ranges_towers.png), _stats_archers.png, _stats_mixed.png and _stats_foe.png (the Space stat cards, Captain first: archers selected, the whole army selected, the pointer on a foe; with `--stats-keys=a,b` also _stats_a.png ...), _drag.png (mid-drag), _tooltip.png (the pointer on the Charge plate) and _help.png, _help2.png, _help3.png, _help4.png, _help5.png, _help6.png (the help pages), then quits.
## Dev aid: `-- --multimesh=on` draws the units by MultiMesh this run; `-- --vsync=off` removes the frame cap; `-- --measure=<s>` is the frame-rate test: command mode, camera at the
## highest point over the middle of the field, 3 s of warm-up, then `s` seconds (or to the battle's end) of frame
## times, one PERF line printed and appended to build/perf/game.txt, then quit.

signal finished(result: BattleResult)

const MENU_SCENE := "res://game/army_builder.tscn" # a quick battle ends back in the army builder
const SHAKE_BREAK := 0.35 # metres of camera shake when a gate, tower or wall section breaks (PLAY-18)
const MAX_STEPS := 5 # per frame; a longer hitch drops the backlog instead of simulating it
const COLOURS: Array[Color] = [Color("#3f5f9e"), Color("#a63a34")] # by side index, for sides of one faction
const START_DISTANCE := 30.0 # metres, the camera's starting zoom
const ALT_HOLD_MS := 150 # _hold_pointer_for_alt
const EDGE_PX := 6.0 # command mode: the pointer this close to the window edge pans the camera
const STICK_ZOOM := 20.0 # metres per second at full right-stick deflection
const WHEEL_ZOOM := 3.0 # metres per wheel notch
const DRAG_TURN := 0.003 # camera turn (rotate_by units) per pixel of middle-mouse drag
const LEAVE_LOCK_MS := 1000 # leave is ignored this long after the pause or result panel opens
const MEASURE_WARMUP := 3.0 # sim seconds skipped before --measure records
const PERF_FILE := "res://build/perf/game.txt"
const DRAG_PX := 6.0 # a left drag shorter than this is a click
const PICK_PX := 18.0 # a click picks the nearest unit this close (screen pixels)
const BANNER_PICK_PX := 22.0 # a click picks a banner this close (screen pixels), PLAY-14: zoomed out, the men are specks
const PAD_PICK_PX := 60.0 # the crosshair is less exact than the mouse
const PAD_BOX_HOLD := 0.3 # seconds X is held before it draws a box
const DOUBLE_PRESS_MS := 400 # a second press of a group key within this moves the camera to the group
const WALL_CELL := 20.0 # metres: wall troops (no band) share a range ring per cell this wide
const HOVER_PX := 36.0 # how near the pointer must be to a unit for Space to list its type
const LADDER_PICK_PX := 16.0 # a right click this near a ladder on the screen picks it
const CURSOR_EVERY := 0.1 # seconds between two looks at what the mouse points at (cursor_at)
const EDGE_TIME := 4.0 # seconds over which a regiment's losses are smoothed to say who wins a melee (_watch_bands)
const EDGE_RATIO := 1.5 # it wins (or loses) when it loses this many times less (or more) of itself than its foe
const MARK_PACE := 3 # the marks of a very large army (50 ms at 1,300 men) wait this many times their own cost, so the drag stays smooth
const MARK_STEP := 0.25 # metres the pointer moves before the formation marks are computed again
const TICK := 0.2 # seconds between selection, marker and group-count updates

## The setup the next battle scene starts with (set by the start menu before switching scenes).
static var pending: BattleSetup
## Where leave() goes: the menu, or the campaign scene for a campaign battle (set by whoever starts the battle).
static var return_scene := MENU_SCENE
## The setup of the battle that ran last, and its result once it ended: the campaign applies them when its scene is back.
static var last_setup: BattleSetup
static var last_result: BattleResult

var sim: BattleSim
var view: BattleView
var camera: CameraRig
var hud: BattleHud
var audio: BattleAudio
var mode := "command" # "command" or "captain"
var paused := false # the Esc menu and its help pages: nothing moves, no orders
var tactical := false # the clock stands still (P, the top bar's Pause) but orders, selection and the camera work
var over := false
## Where battle tips show: top left under the top bar, off the field's middle where clicks go.
const TIP_AT := Rect2(8, 108, 0, 0)
var deploying := false # a person is still placing the army: the sim does not step
var left := false # leave() was called
var human := -1 # side index of the person playing, -1 = watching
var selection: Array[int] = [] # the units orders go to (own, living, never the hero)
var selected_group := "all" # a group of GameData.GROUPS or "all" while the selection is that group; "" after a pick
## Control groups: slot 1..GROUP_SLOTS to a GameData group name (follows its class) or an Array[int] of unit ids (saved
## with Ctrl+number). They start empty (phase D2 Task 9: the person makes them; Split fills free slots);
## Ctrl+number overwrites them. Per battle, a view concept.
var group_slots := { }
var selected_slot := 0 # the slot the selection was last taken from, 0 after any other pick
## What each regiment does (BattleSim.band_banners by band_key, with `edge`: 1 it wins its melee, -1 it loses it, 0 even or no
## melee), from the last slow tick: the cards show it.
var band_info := { }
var _watched_at := 0.0 # sim time of the last _watch_bands
var _loss_rate := { } # band_key -> the share of its hit points it loses a second, smoothed over EDGE_TIME
var _cursor_in := 0.0 # seconds to the next look at what the pointer stands on (cursor_at)
var _pointer := Vector2.ZERO # where the last mouse motion put the pointer (viewport pixels): Space lists the type under it
var ranges_held := false # Space is down: the ground shows the reach of ranged troops and towers

var _slot_press := 0 # the slot pressed last and when, for the double press that moves the camera to it
var _slot_press_ms := 0
var _acc := 0.0
var _size := 1.0 # the setup's battle size multiplier
const ALARM_TIME := 4.0 # seconds the mark over the gate stays after a blow
var _gate_struck := { } # a gate's unit id to when it was last struck
var spell_sums := { } # band_key to [spell events, their amount] of its mages: what their spell has done so far (UnitStats.spell_done)
var _frame_events: Array[Dictionary] = [] # the sim events of the steps run since the last view sync
var _mid := Vector2.ZERO # middle of the sides' starting points
var _measure := 0.0 # --measure seconds, 0 = off
var _recording := false # --measure is past its warm-up
var _frames := PackedFloat32Array() # --measure: frame times in seconds
var _measure_total := 0.0
var _measure_steps := 0
var _measure_step_us := 0
var _measure_units := 0
var _tick := TICK
var _alt_since := -1 # when Alt went down (ms), -1 while it is up
var _mouse_seen := false # no edge pan before the first pointer event (a headless or idle window reports 0,0)
var _leave_ok_at := 0 # Time.get_ticks_msec() from which leave is accepted
var _mouse_down := false # left button down, from _drag_from
var _drag_from := Vector2.ZERO
var _drag_add := false # shift was down at the press
var _marks_from := Vector2.ZERO # the line the marks were last computed for (_preview)
var _marks_to := Vector2.ZERO
var _marks_due := Vector2.INF # where the pointer is while the marks wait for their turn (MARK_PACE)
var _marks_next := 0 # Time.get_ticks_msec() from which they may be computed again
var _marked_bands := { } # the selection's bands when they were shown
var _right_down := false # right button down, from _right_from (a ground point) / _right_px (the pixel)
var _right_from := Vector2.ZERO
var _right_px := Vector2.ZERO
var _route_raw := PackedVector2Array() # a Ctrl + right drag's points so far (sim ground points), phase D2 Task 9
var _lclick_id := -1 # the regiment a left click or card press picked last, and when: a second press centres the camera on it
var _lclick_ms := 0
var _rclick_ms := -DOUBLE_PRESS_MS * 2 # the last right click that moved the selection, for the double click that runs
var _rclick_px := Vector2.ZERO
var _box := Rect2() # the box being drawn, viewport pixels
var _boxing := false
var _pad_x := -1.0 # seconds the pad's X has been held; -1 = up
var _pad_from := Vector2.ZERO # ground point at the crosshair when X went down
var _held := { } # action to true while a trigger axis is past its threshold, for one order per press


func _ready() -> void:
	Controls.ensure()
	if OS.get_cmdline_user_args().has("--multimesh=on"): # dev aid: the frame-rate test of Settings.multimesh_units, nothing saved
		Settings.multimesh_units = true
	if pending != null:
		var setup := pending
		pending = null
		start(setup)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot=") and sim != null:
			_shots.call_deferred(a.get_slice("=", 1))
		elif a == "--vsync=off":
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
			Engine.max_fps = 0
		elif a.begins_with("--measure=") and sim != null:
			_measure = float(a.get_slice("=", 1))
			_start_measure()


func start(setup: BattleSetup) -> void:
	last_setup = setup
	last_result = null
	sim = BattleSim.new(setup)
	_size = setup.size
	_mid = Vector2.ZERO # BUG-56: start() can run again
	for d in setup.sides:
		_mid += d.get("at", sim.arena.get_center()) / setup.sides.size()
	var cols: Array[Color] = []
	for i in sim.sides.size(): # the faction's colour; by side index when two sides share a faction
		var f := sim.sides[i].faction
		var shared := sim.sides.any(
			func(s: SimSide) -> bool:
				return s.index != i and s.faction == f,
		)
		var col := COLOURS[i % COLOURS.size()]
		if sim.sides[i].colour.a > 0.0: # the campaign's own (a rival's, an unclaimed city's)
			col = sim.sides[i].colour
		elif not shared and GameData.FACTIONS.has(f):
			col = GameData.FACTIONS[f].colour
		cols.append(col)
	view = BattleView.new()
	add_child(view)
	view.setup(sim, cols)
	camera = CameraRig.new()
	add_child(camera)
	camera.bounds = sim.arena
	camera.height_at = view.land_height_at
	audio = BattleAudio.new()
	add_child(audio)
	audio.setup(camera)
	view.set_weather(camera.camera) # camera.camera joins the tree in the rig's _ready, which add_child ran
	audio.set_weather(sim.weather_key)
	view.weather_fx.thunder.connect(audio.thunder)
	for i in sim.sides.size():
		if sim.sides[i].controller == "human":
			human = i
			break
	var hero := _hero()
	mode = "command"
	if human >= 0:
		sim.sides[human].hero_auto = Settings.hero_auto
	UiSound.ensure(self, UiSound.faction_music("battle_music", sim.sides[maxi(human, 0)].faction))
	camera.focus = _start_focus()
	camera.distance = START_DISTANCE
	camera.yaw = _start_yaw()
	hud = BattleHud.new()
	add_child(hud)
	hud.setup(self)
	hud.bar.regiment_pressed.connect(_bar_regiment)
	hud.bar.waiting_moved.connect(_bar_waiting)
	hud.bar.order_pressed.connect(run_order.bind(true)) # Hold from a plate: the pointer is on the plate
	group_slots = { } # phase D2 Task 9: no groups at the start of a battle, Ctrl + N makes one
	select_group("all")
	if human >= 0:
		deploying = true
		view.show_deploy_zone(sim.deploy_zone(human), sim.deploy_hole(human))
		hud.deploy_done.connect(_deploy_done)
		hud.show_deploy() # it shows the deploy tip beside Start
	Tutorial.attach(self)


func _process(delta: float) -> void:
	if sim == null:
		return
	var blend := _acc / BattleSim.STEP
	var move := Vector2.ZERO
	if _right_down and _marks_due != Vector2.INF:
		_preview(_marks_due)
	if view.marks_visible() and _band_set() != _marked_bands: # another selection: these are not its places
		view.hide_marks()
	_hold_pointer_for_alt()
	audio.running = not (paused or tactical or over or deploying)
	audio.hear_crowd(sim, delta)
	if not paused and not over:
		if mode == "captain" and _hero() == null:
			mode = "command" # the Captain fell
		if not Controls.picking():
			move = Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
		if human >= 0:
			sim.set_hero_move(
				human,
				move.rotated(-camera.yaw) if mode == "captain" else Vector2.ZERO,
			)
		if not deploying and not tactical:
			_acc += delta
		var n := 0
		while _acc >= BattleSim.STEP and n < MAX_STEPS:
			var t0 := Time.get_ticks_usec() if _recording else 0
			sim.step()
			_frame_events.append_array(sim.events) # BUG-56: the view plays the events of every step of the frame
			for e in sim.events:
				if e.kind == "gate_hit":
					_gate_struck[e.id] = sim.time
				elif e.kind == "spell":
					count_spell(e)
				if e.kind in ["gate_break", "tower_break", "wall_break"]:
					camera.shake(SHAKE_BREAK) # PLAY-18
			audio.play_events(sim.events, sim)
			if _recording:
				_measure_step_us += Time.get_ticks_usec() - t0
				_measure_steps += 1
			_acc -= BattleSim.STEP
			n += 1
			if _check_end():
				break
		if _acc >= BattleSim.STEP:
			_acc = fmod(_acc, BattleSim.STEP) # backlog dropped
		blend = _acc / BattleSim.STEP
	elif human >= 0:
		sim.set_hero_move(human, Vector2.ZERO)
	if not paused:
		_move_camera(move, delta)
		if _pad_x >= 0.0:
			_pad_x += delta
			if _pad_x >= PAD_BOX_HOLD:
				_set_box(_pad_corner(), get_viewport().get_visible_rect().size / 2.0)
	# no steps run: the view takes the sim's own events (the spawn events before the first step)
	view.sync(blend, delta, _frame_events if not _frame_events.is_empty() else null)
	audio.play_noises(view.noises, sim)
	_frame_events = []
	_tick += delta
	if _tick >= TICK:
		_slow_tick()
	hud.refresh(delta)
	_cursor_in -= delta
	if _cursor_in <= 0.0:
		_cursor_in = CURSOR_EVERY
		_point()
	if _measure > 0.0:
		_measure_frame(delta)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_MOUSE_EXIT:
		_mouse_seen = false
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT and ranges_held:
		ranges_held = false # the release goes to another window
		_refresh_rings()


func _input(e: InputEvent) -> void:
	if hud == null:
		return
	if e is InputEventMouseMotion:
		_mouse_seen = true
		_pointer = e.position
	elif e is InputEventJoypadButton or (e is InputEventJoypadMotion and absf(e.axis_value) > 0.5):
		hud.set_pad(true) # told apart by event type, not device id
		_mouse_seen = false # the pointer is idle until it moves again: no stats under it, no edge pan
	elif e is InputEventKey or e is InputEventMouseButton:
		hud.set_pad(false)
	if e is InputEventKey and e.is_action(&"show_range") and not e.echo and sim != null:
		# here, so the deployment's focused Start button never gets this Space; paused or over, the panels keep it
		if e.pressed and human >= 0 and not paused and not over:
			ranges_held = true
			_refresh_rings()
			get_viewport().set_input_as_handled()
		elif not e.pressed and ranges_held:
			ranges_held = false
			_refresh_rings()
			get_viewport().set_input_as_handled()
	if paused and not over: # here, not in _unhandled_input: a focused button would take Tab for focus movement
		if _pressed(e, &"help_prev") and (not e is InputEventKey or e.shift_pressed):
			hud.turn_help(-1)
			get_viewport().set_input_as_handled()
		elif _pressed(e, &"help_next"):
			hud.turn_help(1)
			get_viewport().set_input_as_handled()


func _unhandled_input(e: InputEvent) -> void:
	if sim == null:
		return
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			camera.zoom_by(-WHEEL_ZOOM)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			camera.zoom_by(WHEEL_ZOOM)
	elif e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
		camera.rotate_by(-e.relative.x * DRAG_TURN)
	if over:
		if _pressed(e, &"leave") or _pressed(e, &"pause"): # Esc and B go back; Enter only presses the Back button
			leave()
		return
	if paused and hud.modal_open(): # Options or the Leave question is up: Esc and Start belong to it
		return
	if _pressed(e, &"pause"):
		set_paused(not paused)
		return
	if not paused and not over and not deploying:
		if _pressed(e, &"tactical_pause"):
			set_tactical(not tactical)
			return
		if _pressed(e, &"fast"):
			set_speed(1.0 if Engine.time_scale > 1.0 else 2.0)
			return
	if paused:
		if _pressed(e, &"leave"): # pad B closes the pause panel like Esc; only the Leave button leaves (no leave by accident)
			set_paused(false)
		return
	if human < 0:
		return
	for c: String in ["all"] + GameData.CLASSES.keys():
		if _pressed(e, Controls.pick_action(c)): # Ctrl + R is not R too
			pick_kind(c, e.shift_pressed)
			return
	for i in Controls.GROUP_SLOTS:
		if _pressed(e, Controls.GROUP_SET[i]): # Ctrl+number first: the plain action also matches it
			save_group(i + 1)
		elif _pressed(e, Controls.SELECT[i]):
			select_slot(i + 1)
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		_left_button(e)
	elif e is InputEventMouseMotion and _mouse_down:
		if _boxing or e.position.distance_to(_drag_from) >= DRAG_PX:
			_set_box(_drag_from, e.position)
	elif e is InputEventMouseMotion and _right_down:
		if not e.button_mask & MOUSE_BUTTON_MASK_RIGHT: # released over a HUD panel: that release never got here
			_end_right()
		elif e.position.distance_to(_right_px) >= DRAG_PX:
			if e.ctrl_pressed: # Ctrl + drag draws a route: every point the pointer passes over
				var p := _point_at(e.position)
				if p.distance_to(_route_raw[_route_raw.size() - 1]) >= 1.0:
					_route_raw.append(p)
				view.show_route_drag(_route_raw)
				view.hide_marks()
				_marks_due = Vector2.INF
			else:
				var to := _point_at(e.position)
				view.show_drag_line(_right_from, to)
				_preview(to)
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_RIGHT:
		_right_button(e)
	elif _pressed(e, &"hold"):
		run_order(&"hold", e is InputEventJoypadButton) # F1 holds at the pointer, the pad's R1 at the crosshair
	var actions: Array[StringName] = [&"follow", &"charge", &"halt", &"run", &"blades"]
	for k: String in GameData.SHAPES:
		actions.append(Controls.shape_action(k))
	actions.append(&"ability")
	actions.append(&"ability_2")
	actions.append(&"hero_auto")
	for a in actions:
		if _pressed(e, a):
			run_order(a)
	_pad_selection(e)
	if _pressed(e, &"mode") and not deploying: # the Captain cannot walk before Start, so the camera would not move
		mode = "captain" if mode == "command" and _hero() != null else "command"


## Runs order action `action` of Controls (hold, follow, charge, halt, run, shape_<GameData.SHAPES key>, ability, ability_2) for the
## person's selection: the one path for the keys, the pad and the command bar's plates. Hold stands at the mouse pointer,
## or at the crosshair in the screen centre when `at_centre`. In deployment only the shapes run (set_shape).
func run_order(action: StringName, at_centre := false) -> void:
	if human < 0:
		return
	match action:
		&"hold":
			order(
				BattleSim.Order.HOLD,
				_point_at(
					get_viewport().get_visible_rect().size / 2.0 if at_centre
					else get_viewport().get_mouse_position()
				),
			)
		&"follow":
			order(BattleSim.Order.FOLLOW)
		&"charge":
			order(BattleSim.Order.CHARGE)
			if not deploying and selection.any(func(id: int) -> bool: return sim.units[id].cls == "cav"):
				_ordered("charge") # the hooves and shouts of a charge (the horn of order() sounds as well)
		&"halt":
			if not deploying:
				sim.halt_units(human, selection)
				sim.unmark(selection)
				_ordered("halt")
				_slow_tick()
		&"run": # phase E Task 8: the selected regiments walk if the first one runs, else they run
			var bs := _selected_bands()
			if not deploying and not bs.is_empty():
				sim.set_run(human, selection, not sim.sides[human].bands[sim.units[bs[0][0]].band].run)
				_ordered("run")
		&"blades": # all the selected shooters change as the first one does
			var on := blades_of(selection)
			if on >= 0:
				sim.set_blades(human, selection, on == 0)
				_ordered("run")
				_slow_tick()
		&"ability":
			if not deploying and sim.use_ability(human):
				_ordered("ability")
		&"ability_2":
			if not deploying and sim.use_ability(human, 1):
				_ordered("ability")
		&"hero_auto": # also in deployment; remembered for the next battle
			Settings.hero_auto = not Settings.hero_auto
			Settings.save_settings()
			sim.sides[human].hero_auto = Settings.hero_auto
		_:
			for k: String in GameData.SHAPES:
				if action == Controls.shape_action(k):
					set_shape(k)


## -1 with no shooter among `ids`, else 0 if the first one has his bow in hand, 1 his blade.
func blades_of(ids: Array[int]) -> int:
	for id in ids:
		var u := sim.units[id]
		if not u.dead and BattleSim.has_blade(u):
			return 0 if u.ranged else 1
	return -1


## A regiment card of the command bar: a click selects that regiment, Shift adds it.
func _bar_regiment(band: int, add: bool) -> void:
	var ids: Array[int] = []
	for u in sim.units:
		if u.side == human and u.band == band and not u.dead:
			ids.append(u.id)
	select_units(ids, add)
	_double_press(ids)


## Phase D2 Task 9: a second press on the same men (a regiment's or the Captain's card, or themselves on the field) within
## DOUBLE_PRESS_MS puts the camera over them, the distance kept.
func _double_press(ids: Array[int]) -> void:
	var now := Time.get_ticks_msec()
	if ids.is_empty() or ids[0] != _lclick_id or now - _lclick_ms > DOUBLE_PRESS_MS:
		_lclick_id = -1 if ids.is_empty() else ids[0]
		_lclick_ms = now
		return
	var sum := Vector2.ZERO
	for id in ids:
		sum += sim.units[id].pos
	camera.focus = sum / ids.size()
	_lclick_id = -1


## A click on the Captain's portrait selects him and brings the camera to him, the zoom stays; Shift only adds him to the
## selection (owner notes 17 and 63).
func select_captain(add: bool) -> void:
	var hero := _hero()
	if hero == null:
		return
	var ids: Array[int] = [hero.id]
	select_units(ids, add)
	if not add:
		camera.focus = hero.pos


## Selects every regiment of class `c` of GameData.CLASSES; "all" takes the whole army with its engines and the Captain (owner note
## 62). `add` keeps what is selected. With no such men nothing changes.
func pick_kind(c: String, add := false) -> void:
	if human < 0:
		return
	var ids := sim.group_ids(human, c, true)
	if c == "all" and _hero() != null:
		ids.append(_hero().id)
	if not ids.is_empty():
		select_units(ids, add)


## A waiting card dropped on another in deployment (move_waiting); the bar shows the new order at once.
func _bar_waiting(from: int, to: int) -> void:
	if move_waiting(from, to):
		_slow_tick()


func _deploy_done() -> void:
	deploying = false # Command mode stays (playtest choice H): the camera is where the person put it, Tab takes the Captain
	_end_right()
	view.hide_deploy_zone()
	hud.hide_deploy()
	if human >= 0: # one tip at a time: the camera first, the orders in a later battle
		for k: String in ["battle_camera", "battle_orders"]:
			if not Settings.seen_tips.has(k):
				Tips.show(hud, k, TIP_AT)
				break


## Right button (phase E Task 8, Total War): a click on a foe regiment attacks it, on a tower, wall section or the gate
## with engines selected aims them at it (right_click_target); on the ground it puts the selection at the point (HOLD
## there, or in deployment one rank-width block), a second click within DOUBLE_PRESS_MS runs there (set_run); a drag
## from a to b puts it along the line a-b, one share of it per regiment (line_slots). The points are the ground or wall-top under the press and under the release
## (their own viewport positions, _point_at).
func _right_button(e: InputEventMouseButton) -> void:
	if e.pressed:
		_right_down = true
		_right_px = e.position
		_right_from = _point_at(e.position)
		_route_raw = PackedVector2Array([_right_from])
		view.hide_marks()
		# held still: the marks of a plain click (a modifier gives a route or a face order, which has none)
		if not (e.ctrl_pressed or e.shift_pressed or e.alt_pressed) and _moves_to(e.position):
			_preview(_right_from)
	elif _right_down:
		var a := _right_from
		var b := _point_at(e.position)
		var dragged := e.position.distance_to(_right_px) >= DRAG_PX
		var raw := _route_raw
		_end_right()
		if dragged and (e.ctrl_pressed or raw.size() > 1): # Ctrl let go before the button still keeps the drawn route
			raw.append(b)
			route_order(route_points(raw), e.alt_pressed)
		elif dragged:
			line_order(a, b)
		elif e.ctrl_pressed and not deploying and face_target(e.position):
			pass # Ctrl + click on a foe regiment: move up and face it, no charge
		elif not right_click_target(e.position):
			var now := Time.get_ticks_msec()
			var twice := now - _rclick_ms <= DOUBLE_PRESS_MS and e.position.distance_to(_rclick_px) < PICK_PX
			if e.shift_pressed and not deploying:
				route_order(sim.route_of(human, selection) + PackedVector2Array([a]), false) # a waypoint after the others
			elif e.alt_pressed and not deploying:
				route_order(PackedVector2Array([a]), true) # the regiments keep their places to each other
			else:
				line_order(a, a)
			if twice and not deploying and human >= 0:
				sim.set_run(human, selection, true) # the second click of a double click: run there
			_rclick_ms = -DOUBLE_PRESS_MS * 2 if twice else now
			_rclick_px = e.position


## Phase D2 Task 9: the selection walks `points` in order (BattleSim.move_route; `keep`: each regiment keeps its place to the
## others instead of forming one new line). Waypoints: each is a HOLD at its point; a plain order drops the rest.
func route_order(points: PackedVector2Array, keep: bool) -> void:
	if human < 0 or deploying or selection.is_empty() or points.is_empty():
		return
	if sim.move_route(human, selection, points, keep):
		_ordered()
		_slow_tick()


## A drag's raw ground points as a route: the jitter smoothed out (each point the mean of the five round it, the ends kept),
## then one point every GameData.ROUTE_STEP metres along it, the last point the drag's own end.
static func route_points(raw: PackedVector2Array) -> PackedVector2Array:
	if raw.size() < 3:
		return raw
	var smooth := PackedVector2Array([raw[0]])
	for i in range(1, raw.size() - 1):
		var sum := Vector2.ZERO
		var n := 0
		for k in range(maxi(i - 2, 0), mini(i + 2, raw.size() - 1) + 1):
			sum += raw[k]
			n += 1
		smooth.append(sum / n)
	smooth.append(raw[raw.size() - 1])
	var out := PackedVector2Array([smooth[0]])
	var carried := 0.0 # path length since the last point we kept
	for i in range(1, smooth.size()):
		carried += smooth[i].distance_to(smooth[i - 1])
		if carried >= GameData.ROUTE_STEP and i < smooth.size() - 1:
			out.append(smooth[i])
			carried = 0.0
	out.append(smooth[smooth.size() - 1])
	return out


## The selection stands along a-b: a point (a == b) is one block at it. In deployment the units are placed at once;
## in battle they get a HOLD order with the line's facing and width (a line shorter than one SPACING is a point). In
## battle a line that starts on the town's wall-top is a wall order: troops go up by the stair doors (BattleSim.wall_order).
func line_order(a: Vector2, b: Vector2) -> void:
	if human < 0:
		return
	var marks := preview_order(a, b) # before the order: what the drag showed
	if deploying:
		if sim.deploy_line(human, selection, a, b):
			view.snap_units()
			hud.deploy_placed()
			_ordered()
			_slow_tick()
	elif sim.wall_order(human, _wall_ids(), a, b):
		_ordered()
		_slow_tick()
	else:
		var calls := _line_calls(a, b)
		if calls.size() == 1:
			order(BattleSim.Order.HOLD, calls[0].point, calls[0].facing, calls[0].width)
		else:
			for c in calls:
				sim.order_units(human, c.ids, BattleSim.Order.HOLD, c.point, c.facing, c.width)
			_ordered()
			_slow_tick()
	_show_marks(marks)
	view.fade_marks()


## The orders a line a-b gives the selection in battle, {ids, point, facing, width} each: several regiments stand each in
## its own share of the line (line_slots), all facing as one; a point (a == b) keeps their widths.
func _line_calls(a: Vector2, b: Vector2) -> Array[Dictionary]:
	var width := floori(a.distance_to(b) / BattleSim.SPACING)
	var out: Array[Dictionary] = []
	if width <= 0:
		out.append({ ids = selection, point = a, facing = Vector2.ZERO, width = 0 })
	elif _selected_bands().size() <= 1:
		out.append({ ids = selection, point = (a + b) / 2.0, facing = sim.line_facing(human, a, b), width = width })
	else:
		var plan := _line_plan(a, b)
		for i in plan.bands.size():
			var ids: Array[int] = []
			ids.assign(plan.bands[i])
			out.append({ ids = ids, point = plan.slots[i].anchor, facing = plan.facing, width = plan.slots[i].width })
	return out


## Where the men would stand after line_order(a, b) (OrderPreview), for the marks on the ground.
func preview_order(a: Vector2, b: Vector2) -> Dictionary:
	var out := OrderPreview.empty()
	if human < 0 or selection.is_empty():
		return out
	if deploying:
		OrderPreview.deploy(sim, human, selection, a, b, out)
	elif not OrderPreview.wall(sim, human, _wall_ids(), a, b, out):
		var calls := _line_calls(a, b)
		for c in calls:
			if calls.size() > 1 or not OrderPreview.wall(sim, human, _wall_ids(), c.point, c.point, out):
				OrderPreview.hold(sim, human, c.ids, c.point, c.facing, c.width, out)
	return out


func _show_marks(p: Dictionary) -> void:
	view.show_marks(p)
	_marked_bands = _band_set()


## The bands of the selection, to clear the marks when another is selected.
func _band_set() -> Dictionary:
	var out := { }
	for id in selection:
		out[sim.units[id].band] = true
	return out


## The marks of the held right button, from _right_from to `to`; recomputed only when the pointer is somewhere else.
func _preview(to: Vector2) -> void:
	if view.marks_visible() and to.distance_squared_to(_marks_to) < MARK_STEP * MARK_STEP and _marks_from == _right_from:
		return
	if view.marks_visible() and _marks_from == _right_from and Time.get_ticks_msec() < _marks_next:
		_marks_due = to # _process shows them when it is time, also if the pointer rests by then
		return
	_marks_due = Vector2.INF
	_marks_to = to
	_marks_from = _right_from
	var began := Time.get_ticks_msec()
	_show_marks(preview_order(_right_from, to))
	var now := Time.get_ticks_msec()
	_marks_next = now + (now - began) * MARK_PACE


## True when a right click at screen point `px` would be a move, not an attack, a climb or an aim (right_click_target).
func _moves_to(px: Vector2) -> bool:
	if deploying:
		return true
	if _selection_has_engine() and structure_at(px) != null:
		return false
	if sim.town_shut() and human != sim.defender and _selection_climbs() and ladder_at(px) >= 0:
		return false
	return foe_band_at(px, PICK_PX) < 0


## An order was given: its sound, and the last order's marks go.
func _ordered(kind := "") -> void:
	audio.order_given(kind)
	view.hide_marks()


## Deployment only (phase E Task 8): the waiting regiment `from` of a person's side enters at place `to` instead (the
## others shift). The card bar's waiting cards drag onto each other (_bar_waiting); false when not deploying or the places are out of range.
func move_waiting(from: int, to: int) -> bool:
	if human < 0 or not deploying:
		return false
	var n := sim.waiting(human).size()
	if from < 0 or to < 0 or from >= n or to >= n:
		return false
	var order: Array[int] = []
	order.assign(range(n))
	order.remove_at(from)
	order.insert(to, from)
	return sim.set_waiting_order(human, order)


## The selection's living units by band (a regiment), in order along the line a-b: each entry {ids, men}.
func _selected_bands() -> Array[Array]:
	var by := { }
	for id in selection:
		var u := sim.units[id]
		if not u.dead and u.band != -1:
			if not by.has(u.band):
				by[u.band] = [] as Array[int]
			by[u.band].append(id)
	var out: Array[Array] = []
	for b: int in by:
		out.append(by[b])
	return out


## The selected regiments sorted along a-b with the slot each takes: {bands, slots, facing}.
func _line_plan(a: Vector2, b: Vector2) -> Dictionary:
	var bands := _selected_bands()
	var dir := (b - a).normalized()
	var along := func(ids: Array) -> float: # where the regiment stands now, along the line: they keep their order, no crossing
		var sum := 0.0
		for id: int in ids:
			sum += sim.units[id].pos.dot(dir)
		return sum / ids.size()
	bands.sort_custom(func(x: Array, y: Array) -> bool: return along.call(x) < along.call(y))
	var men: Array[int] = []
	for ids in bands:
		men.append(ids.size())
	return { bands = bands, slots = line_slots(men, a, b), facing = sim.line_facing(human, a, b) }


## A right click without a drag at screen point `px`, in battle: on a foe regiment the selection attacks it
## (BattleSim.attack); on a tower, wall section or gate of the foe, with an engine selected, the engines aim at it
## (BattleSim.aim). True when it did one of these; false when there is none (the click is a move).
func right_click_target(px: Vector2) -> bool:
	if human < 0 or deploying or selection.is_empty():
		return false
	if _selection_has_engine():
		var st := structure_at(px)
		if st != null and sim.aim(human, selection, st):
			_ordered()
			_slow_tick()
			return true
	if sim.climb(human, selection, ladder_at(px)):
		_ordered()
		_slow_tick()
		return true
	var key := foe_band_at(px, PICK_PX)
	if key >= 0 and sim.attack(human, selection, key):
		_ordered()
		_slow_tick()
		return true
	return false


## Ctrl + right click at screen point `px`, in battle: the selection walks up to the foe regiment there and faces it, a HOLD
## (BattleSim.face). True when it did.
func face_target(px: Vector2) -> bool:
	if human < 0 or deploying or selection.is_empty():
		return false
	var key := foe_band_at(px, PICK_PX)
	if key >= 0 and sim.face(human, selection, key):
		_ordered()
		_slow_tick()
		return true
	return false


func _selection_has_engine() -> bool:
	for id in selection:
		var u := sim.units[id]
		if u.engine and u.ranged and not u.dead:
			return true
	return false


## The band_key of the foe regiment whose man stands nearest screen point `px`, within `radius_px`; -1 when none.
func foe_band_at(px: Vector2, radius_px: float) -> int:
	var best := -1
	var best_d := radius_px
	for u in sim.units:
		if u.side != human and not u.dead and u.band != -1:
			var d := _screen_of(u).distance_to(px)
			if d <= best_d:
				best = BattleSim.band_key(u)
				best_d = d
	if best < 0:
		best = _banner_at(px, BANNER_PICK_PX, false)
	return best


## The pointer (Cursors) for the mouse at screen point `px`: with troops selected a sword on a foe ("shoot" when every one
## of them is a shooter with arrows left) and a ram on a gate, tower or wall an engine can hit; gold ticks on own troops.
func cursor_at(px: Vector2, key := band_at(px)) -> String:
	if human < 0 or paused or over:
		return "point"
	if not deploying and not selection.is_empty():
		if sim.town_shut() and human != sim.defender and _selection_climbs() and ladder_at(px) >= 0:
			return "climb"
		if _selection_has_engine() and structure_at(px) != null:
			return "siege"
		if sim.town_shut() and human == sim.defender and _selection_mans_walls() and sim._on_wall_block(_point_at(px)):
			return "stairs"
		if key >= 0 and _side_of(key) != human:
			return "shoot" if selection.all(func(id: int) -> bool: return sim.units[id].ranged and sim.units[id].ammo != 0) else "attack"
	return "select" if key >= 0 and _side_of(key) == human else "point"


## The band_key of the regiment at screen point `px`: a foe's first, else the person's own; -1 when none.
func band_at(px: Vector2) -> int:
	if human < 0:
		return -1
	var key := foe_band_at(px, PICK_PX)
	if key < 0:
		var own := pick_band(px, PICK_PX)
		if not own.is_empty():
			key = BattleSim.band_key(sim.units[own[0]])
	return key


func _side_of(key: int) -> int:
	@warning_ignore("integer_division")
	return key / BattleSim.BAND_KEY


## The pointer, and the men it stands on lit up: red for a foe, gold for one's own; a card lights its regiment too.
func _point() -> void:
	var on := get_viewport().gui_get_hovered_control()
	var key := -1
	if on == null:
		key = band_at(_pointer)
	elif on is UnitCard and on.has_meta(&"band") and human >= 0:
		key = human * BattleSim.BAND_KEY + int(on.get_meta(&"band"))
	var pointer := cursor_at(_pointer, key) if on == null else "point"
	Cursors.use(pointer)
	view.light_ladder(ladder_at(_pointer) if pointer == "climb" else -1)
	if pointer == "stairs": # up the stairs to this piece of one's own wall
		view.light_block(sim.wall_block_at(_point_at(_pointer)))
	else:
		view.light_block(sim.block_of(structure_at(_pointer)) if pointer == "siege" else Rect2())
	view.renderer.set_pointed(key if not paused and not over else -1, human)
	hud.show_pointed(key if on == null and not over else -1, _pointer) # a card has its own name panel


## Keeps `band_info` and the losses behind its `edge`: `dt` seconds since the last call.
func _watch_bands(list: Array[Dictionary], dt: float) -> void:
	var info := { }
	var share := 1.0 - exp(-dt / EDGE_TIME)
	for d in list:
		var old: float = band_info[d.key].hp if band_info.has(d.key) else d.hp
		_loss_rate[d.key] = lerpf(_loss_rate.get(d.key, 0.0), maxf(old - d.hp, 0.0) / maxf(dt, 0.001), share)
		info[d.key] = d
	for d in list:
		var own: float = _loss_rate[d.key]
		var foe: float = _loss_rate.get(d.foe, 0.0) if d.doing == "fight" and d.foe >= 0 else own
		d.edge = 1 if own * EDGE_RATIO < foe else (-1 if foe * EDGE_RATIO < own else 0)
	band_info = info


## The band_key of the banner nearest screen point `px` within `radius_px`, of the human's own bands (`own`) or the others';
## -1 when none.
func _banner_at(px: Vector2, radius_px: float, own: bool) -> int:
	var best := -1
	var best_d := radius_px
	for k: int in view.banner_keys():
		if (k / BattleSim.BAND_KEY == human) != own:
			continue
		var at := view.banner_node(k).global_position
		if camera.camera.is_position_behind(at):
			continue
		var d := camera.camera.unproject_position(at).distance_to(px)
		if d <= best_d:
			best = k
			best_d = d
	return best


func _selection_climbs() -> bool:
	return selection.any(func(id: int) -> bool: return sim.units[id].cls in GameData.CLIMB_GROUPS and not sim.units[id].no_climb)


func _selection_mans_walls() -> bool:
	return selection.any(func(id: int) -> bool: return sim.units[id].cls in GameData.WALL_GROUPS and not sim.units[id].no_climb)


## The ladder whose picture, foot to top, lies within LADDER_PICK_PX of screen point `px`; -1 when none does.
func ladder_at(px: Vector2) -> int:
	for k in sim.ladder_spots.size():
		var foot := sim._foot(k)
		var a := Vector3(foot.x, view.ground_height_at(foot), foot.y)
		var top := sim.ladder_spots[k]
		var b := Vector3(top.x, a.y + GameData.WALL_HEIGHT, top.y)
		if sim.ladder_down[k] == BattleSim.Ladder.LYING: # on the ground, its foot where it stood: men sent there raise it
			var end := foot + sim.out_at(top) * GameData.WALL_HEIGHT
			b = Vector3(end.x, view.ground_height_at(end), end.y)
		if sim.ladder_down[k] == BattleSim.Ladder.GONE or camera.camera.is_position_behind(a) or camera.camera.is_position_behind(b):
			continue
		var on := Geometry2D.get_closest_point_to_segment(px, camera.camera.unproject_position(a), camera.camera.unproject_position(b))
		if on.distance_to(px) <= LADDER_PICK_PX:
			return k
	return -1


## The standing tower, wall section or gate of another side that is seen under screen point `px`, its front included; null
## when none.
func structure_at(px: Vector2) -> SimUnit:
	var from := camera.camera.global_position
	var best: SimUnit = null
	var best_d := INF
	var all: Array[SimUnit] = sim.towers + sim.sections + sim.gates
	for t in all:
		if t.dead or t.side == human:
			continue
		var hit: Variant = _hit_block(px, sim.block_of(t))
		if hit != null and from.distance_to(hit) < best_d:
			best = t
			best_d = from.distance_to(hit)
	return best


## Phase E Task 8: regiments side by side along a-b, each taking a share of the line in proportion to its men. Returns
## one {anchor: Vector2, facing: Vector2, width: int} per entry of men, in order from a to b. facing =
## (b - a).orthogonal().normalized() (the caller turns it towards the foe); width = maxi(1, floori(share_length /
## BattleSim.SPACING)). When a == b (or the total men is 0) every regiment gets anchor a, facing Vector2.ZERO, width 1.
static func line_slots(men: Array[int], a: Vector2, b: Vector2) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var total := 0
	for n in men:
		total += n
	if a == b or total <= 0:
		for n in men:
			out.append({ anchor = a, facing = Vector2.ZERO, width = 1 })
		return out
	var span := a.distance_to(b)
	var dir := (b - a).normalized()
	var facing := (b - a).orthogonal().normalized()
	var at := 0.0
	for n in men:
		var share := span * n / total
		out.append({
			anchor = a + dir * (at + share / 2.0),
			facing = facing,
			width = maxi(1, floori(share / BattleSim.SPACING)),
		})
		at += share
	return out


## Who a wall order takes up: the selection, and in captain mode the Captain too (he is never in a selection; the
## sim sends him up by a door, then the person walks him on the wall-top).
func _wall_ids() -> Array[int]:
	var ids := selection.duplicate()
	var hero := _hero()
	if mode == "captain" and hero != null:
		ids.append(hero.id)
	return ids


## The sim point under the pointer `px`: on a wall-top or tower when the ray meets one at the wall's height or on its side
## (then the edge nearest the eye), else on the ground. ponytail: a tower is taken at the wall's height (its deck is higher), so a click on a tower lands a few metres
## off; exact enough to pick the tower, the order takes the places nearest the point.
func _point_at(px: Vector2) -> Vector2:
	var top := camera.ground_point(px, GameData.WALL_HEIGHT)
	if view.ground_height_at(top) >= GameData.WALL_HEIGHT:
		return top
	var best := camera.ground_point(px)
	var best_d := INF
	for b: Dictionary in sim.blocks:
		if (b.piece == "wall" or b.piece == "tower") and view.ground_height_at(b.rect.get_center()) >= GameData.WALL_HEIGHT:
			var hit: Variant = _hit_block(px, b.rect)
			if hit != null and camera.camera.global_position.distance_to(hit) < best_d:
				best_d = camera.camera.global_position.distance_to(hit)
				best = Vector2(hit.x, hit.z).clamp(b.rect.position, b.rect.end - Vector2(0.01, 0.01))
	return best


## Where the ray through screen point `px` meets the piece of wall on block `r` (BattleView.block_box); null when it misses.
func _hit_block(px: Vector2, r: Rect2) -> Variant:
	return view.block_box(r).intersects_ray(camera.camera.project_ray_origin(px), camera.camera.project_ray_normal(px))


func _end_right() -> void:
	_right_down = false
	_marks_due = Vector2.INF
	view.hide_drag_line()
	view.hide_marks()


## Gives the selection an order and updates the markers at once. HOLD always needs its point; not in deployment
## (units are placed there, see line_order). `facing` and `width` as in BattleSim.order_units. A HOLD on the town's
## wall-top is a wall order (BattleSim.wall_order).
func order(kind: int, point := Vector2.ZERO, facing := Vector2.ZERO, width := 0) -> void:
	if human >= 0 and not deploying:
		if kind != BattleSim.Order.HOLD or not sim.wall_order(human, _wall_ids(), point, point):
			sim.order_units(human, selection, kind, point, facing, width)
		_ordered()
		_slow_tick()


## Gives the selection formation shape `shape` (GameData.SHAPES key), as BattleSim.set_shape; in deployment the
## units stand in it at once (BattleSim.deploy_shape), and with nothing selected the whole army does, so the key always
## does something.
func set_shape(shape: String) -> void:
	if human < 0:
		return
	if deploying:
		var ids := selection if not selection.is_empty() else sim.group_ids(human, "all")
		if not sim.deploy_shape(human, ids, shape):
			return
		view.snap_units()
	else:
		sim.set_shape(human, selection, shape)
	_ordered()
	_slow_tick()


## Selects a whole group of GameData.GROUPS, or "all". It follows the group (units that join later too).
func select_group(group: String) -> void:
	selected_group = group
	selected_slot = 0
	selection.assign(sim.group_ids(human, group, true) if human >= 0 else [])
	_slow_tick()


## Selects `ids`, on top of the selection when `add`.
func select_units(ids: Array[int], add := false) -> void:
	var set := { }
	if add:
		for id in selection:
			set[id] = true
	for id in ids:
		set[id] = true
	selected_group = ""
	selected_slot = 0
	selection.assign(set.keys())
	selection.sort()
	_slow_tick()


func _slot_has_men(slot: int) -> bool:
	var g: Variant = group_slots[slot]
	if g is String:
		return sim.group_count(human, g) > 0
	return not slot_ids(slot).is_empty()


## Saves the selection as control group `slot` (an empty selection clears the slot).
func save_group(slot: int) -> void:
	if selection.is_empty():
		group_slots.erase(slot)
		selected_slot = 0
	else:
		group_slots[slot] = selection.duplicate()
		selected_slot = slot
	hud.refresh_bar()


## The living units of control group `slot` (a class group follows its class); empty for an unsaved slot.
func slot_ids(slot: int) -> Array[int]:
	var g: Variant = group_slots.get(slot)
	if g is String:
		return sim.group_ids(human, g, true)
	var live: Array[int] = []
	if g is Array:
		for id: int in g:
			if not sim.units[id].dead:
				live.append(id)
	return live


## Selects control group `slot`; an unsaved slot changes nothing. A second press within DOUBLE_PRESS_MS puts the
## camera over the group.
func select_slot(slot: int) -> void:
	if human < 0 or not group_slots.has(slot):
		return
	var g: Variant = group_slots[slot]
	if g is String:
		select_group(g)
	else:
		var ids := slot_ids(slot)
		if ids.is_empty():
			return # every man of the group is dead: keep the selection, a second press does not recentre either
		select_units(ids)
	selected_slot = slot
	var now := Time.get_ticks_msec()
	if slot == _slot_press and now - _slot_press_ms <= DOUBLE_PRESS_MS and not selection.is_empty():
		var sum := Vector2.ZERO
		for id in selection:
			sum += sim.units[id].pos
		camera.focus = sum / selection.size()
	_slot_press = slot
	_slot_press_ms = now


## The band of the own unit (never the hero) whose screen point lies nearest to `screen_pos`, within `radius_px`;
## empty when none does.
func pick_band(screen_pos: Vector2, radius_px: float) -> Array[int]:
	var best := -1
	var best_d := radius_px
	for u in _own_units():
		var d := _screen_of(u).distance_to(screen_pos)
		if d <= best_d:
			best = u.id
			best_d = d
	if best < 0 and not deploying:
		var k := _banner_at(screen_pos, BANNER_PICK_PX, true) # no man under the click: the banner above his regiment
		for u in _own_units():
			if k >= 0 and BattleSim.band_key(u) == k:
				best = u.id
				break
	if best >= 0 and deploying and sim.units[best].on_wall:
		return [best] # in deployment a wall unit is picked alone (its band holds the whole wall)
	return sim.band_ids(human, best) if best >= 0 else ([] as Array[int])


## Own living units (never the hero) whose screen point lies in the box spanned by `a` and `b`: a man in it picks his whole
## regiment (phase E Task 8; in deployment too since the owner's note of 2026-12-23), but in deployment a man on the
## wall-top only himself (as pick_band: his band holds the whole wall).
func units_in_box(a: Vector2, b: Vector2) -> Array[int]:
	var r := Rect2(a, b - a).abs()
	var bands := { }
	for u in _own_units():
		if u.band != -1 and not (deploying and u.on_wall) and r.has_point(_screen_of(u)):
			bands[u.band] = true
	var out: Array[int] = []
	for u in _own_units():
		if bands.has(u.band) or r.has_point(_screen_of(u)):
			out.append(u.id)
	return out


func _own_units() -> Array[SimUnit]:
	var out: Array[SimUnit] = []
	if human >= 0:
		var hero := sim.sides[human].hero
		for u in sim.units:
			if u.side == human and not u.dead and u != hero:
				out.append(u)
	return out


## Where a unit is on the screen: a metre above its feet, about its middle. Vector2.INF for a unit behind the camera
## (unproject mirrors such a point onto the screen): no pick, box or distance test reaches it.
func _screen_of(u: SimUnit) -> Vector2:
	var at := Vector3(u.pos.x, view.ground_height_at(u.pos) + 1.0, u.pos.y)
	if camera.camera.is_position_behind(at):
		return Vector2.INF
	return camera.camera.unproject_position(at)


func _left_button(e: InputEventMouseButton) -> void:
	if e.pressed:
		_mouse_down = true
		_drag_from = e.position
		_drag_add = e.shift_pressed
	elif _mouse_down:
		_mouse_down = false
		if e.position.distance_to(_drag_from) < DRAG_PX:
			var ids := pick_band(e.position, PICK_PX)
			if not ids.is_empty():
				select_units(ids, _drag_add)
				_double_press(ids)
				Tips.show(hud, "battle_select", TIP_AT)
			elif not _drag_add:
				select_units([] as Array[int])
		else:
			select_units(units_in_box(_drag_from, e.position), _drag_add)
		_end_box()


## The gamepad's X (tap: the band at the crosshair; held: a box), Y (add the band) and B (clear).
func _pad_selection(e: InputEvent) -> void:
	var centre := get_viewport().get_visible_rect().size / 2.0
	if _pressed(e, &"pick"):
		_pad_x = 0.0
		_pad_from = camera.centre_point()
	elif _pad_x >= 0.0 and e is InputEventJoypadButton and e.is_action_released(&"pick"):
		if _boxing:
			select_units(units_in_box(_pad_corner(), centre))
		else:
			var ids := pick_band(centre, PAD_PICK_PX)
			if not ids.is_empty():
				select_units(ids)
		_end_box()
	elif _pressed(e, &"pick_add"):
		var ids := pick_band(centre, PAD_PICK_PX)
		if not ids.is_empty():
			select_units(ids, true)
	elif _pressed(e, &"clear_pick") and not selection.is_empty():
		select_units([] as Array[int])


## The screen point of the ground the crosshair was over when X went down (the camera has moved since).
func _pad_corner() -> Vector2:
	return camera.camera.unproject_position(
		Vector3(_pad_from.x, view.ground_height_at(_pad_from), _pad_from.y)
	)


func _set_box(a: Vector2, b: Vector2) -> void:
	_box = Rect2(a, b - a).abs()
	_boxing = true
	hud.show_box(_box)


func _end_box() -> void:
	_boxing = false
	_mouse_down = false
	_pad_x = -1.0
	hud.hide_box()


func _exit_tree() -> void:
	Cursors.use("point")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Engine.time_scale = 1.0 # also when the node is freed without leave() (tests, scene change by the campaign)


## The top bar's Pause / Play / Fast and the P and T keys: the clock stops (`tactical`) or runs at `scale` times.
func set_tactical(on: bool) -> void:
	tactical = on
	if on:
		Engine.time_scale = 1.0 # the camera must not glide at 2x while the battle stands still
	_refresh_rings()
	hud.top_bar.set_speed(1.0 if on else Engine.time_scale, on)


func set_speed(scale: float) -> void:
	if paused:
		set_paused(false) # Play / Fast from the Esc menu resume, as the buttons always did
	tactical = false
	Engine.time_scale = scale
	hud.top_bar.set_speed(scale, false)


func set_paused(on: bool) -> void:
	paused = on
	_refresh_rings()
	if on:
		Engine.time_scale = 1.0 # the Fast button's 2x must not outlive a pause (BUG-02)
		hud.top_bar.set_speed(1.0, tactical)
		_end_box()
		_end_right()
		_leave_ok_at = Time.get_ticks_msec() + LEAVE_LOCK_MS
	hud.show_help(on)


## True while the battle is part of a campaign (it was started with return_scene set to the campaign).
static func in_campaign() -> bool:
	return return_scene == CampaignScene.CAMPAIGN_SCENE


## Back to `return_scene` (the end of the battle flow), which is the menu again afterwards; a menu battle's setup and
## result are dropped, a campaign battle's are left for the campaign. Ignored for a second after the pause or result
## panel opens, so a stray press at that moment does not skip it. Tests and dev runs that did not make this the
## current scene stay put.
func leave() -> void:
	if Time.get_ticks_msec() < _leave_ok_at:
		return
	left = true
	Engine.time_scale = 1.0
	var scene := return_scene
	return_scene = MENU_SCENE
	if scene != CampaignScene.CAMPAIGN_SCENE:
		last_setup = null
		last_result = null
		Tutorial.stop() # leaving the battle lesson ends it
	if get_tree().current_scene == self:
		get_tree().change_scene_to_file(scene)


## A press of `action` in this event. A trigger axis reports many events per pull, so it counts once, on the way past
## its threshold.
func _pressed(e: InputEvent, action: StringName) -> bool:
	if e is InputEventJoypadMotion:
		if not e.is_action(action):
			return false
		var down: bool = e.is_action_pressed(action)
		var fresh: bool = down and not _held.get(action, false)
		_held[action] = down
		return fresh
	return e.is_action_pressed(action, false)


func _hero() -> SimUnit:
	if human < 0:
		return null
	var h := sim.sides[human].hero
	return h if h != null and not h.dead else null


func _start_focus() -> Vector2:
	var hero := _hero()
	if hero != null:
		return hero.pos
	var sum := Vector2.ZERO
	var n := 0
	for u in sim.units:
		if not u.dead and (human < 0 or u.side == human):
			sum += u.pos
			n += 1
	return sum / n if n > 0 else sim.arena.get_center()


## The camera looks from the person's army towards the enemy, so a line of troops across the front reads wide. 0 when
## nobody is the person's or no enemy stands.
func _start_yaw() -> float:
	if human < 0:
		return 0.0
	var mine := Vector2.ZERO
	var theirs := Vector2.ZERO
	var n := [0, 0]
	for u in sim.units:
		if u.dead or u.structure:
			continue
		var own: bool = u.side == human
		if own:
			mine += u.pos
		else:
			theirs += u.pos
		n[0 if own else 1] += 1
	if n[0] == 0 or n[1] == 0:
		return 0.0
	var dir: Vector2 = theirs / n[1] - mine / n[0]
	return -Vector2.UP.angle_to(dir) if dir.length() > 1.0 else 0.0


func _move_camera(move: Vector2, dt: float) -> void:
	var riding := mode == "captain" and _hero() != null
	view.see_through(_hero().pos if riding else Vector2.INF)
	if riding:
		camera.follow(_hero().pos, dt)
	else:
		camera.pan((move + _edge_push()).limit_length(1.0), dt)
	camera.rotate_by(-Input.get_axis(&"cam_left", &"cam_right") * dt)
	camera.zoom_by(Input.get_axis(&"cam_in", &"cam_out") * STICK_ZOOM * dt)


## Alt + right click belongs to many Linux desktops (Cinnamon resizes a window with it), which take the click before the game
## sees it. A game that holds the pointer gets it all the same, so it is held while Alt is down with troops selected; not at
## once, so that Alt + Tab still leaves the game.
func _hold_pointer_for_alt() -> void:
	var alt := Input.is_key_pressed(KEY_ALT) and human >= 0 and not selection.is_empty() and not paused and not over and get_window().has_focus()
	if not alt:
		_alt_since = -1
	elif _alt_since < 0:
		_alt_since = Time.get_ticks_msec()
	var mode := Input.MOUSE_MODE_CONFINED if alt and Time.get_ticks_msec() - _alt_since >= ALT_HOLD_MS else Input.MOUSE_MODE_VISIBLE
	if Input.mouse_mode != mode:
		Input.mouse_mode = mode


## Command mode only: -1 to 1 per axis while the pointer is at the window edge.
func _edge_push() -> Vector2:
	if mode != "command" or not _mouse_seen or not get_window().has_focus():
		return Vector2.ZERO
	var r := get_viewport().get_visible_rect()
	var p := get_viewport().get_mouse_position()
	var v := Vector2.ZERO
	if p.x <= r.position.x + EDGE_PX:
		v.x = -1.0
	elif p.x >= r.end.x - EDGE_PX:
		v.x = 1.0
	if p.y <= r.position.y + EDGE_PX:
		v.y = -1.0
	elif p.y >= r.end.y - EDGE_PX:
		v.y = 1.0
	return v


func _check_end() -> bool:
	if not sim.over():
		return false
	over = true
	view.flush_deaths() # a unit a missile in flight kills falls now, not never
	Engine.time_scale = 1.0
	_refresh_rings()
	set_paused(false)
	_leave_ok_at = Time.get_ticks_msec() + LEAVE_LOCK_MS
	if human >= 0:
		sim.set_hero_move(human, Vector2.ZERO)
	var r := sim.result()
	last_result = r
	if human >= 0 and r.winner >= 0:
		audio.victory() if r.winner == human else audio.defeat()
	if r.winner >= 0:
		view.cheer(r.winner)
	hud.show_result(r)
	finished.emit(r)
	return true


## Selection (gold banners for wholly selected bands, rings for the Captain and for the picked units of a band a box
## cut), hold markers and band banners follow the sim; a few times a second and after each order. A group selection
## follows its group; a picked one drops its dead. While a box is drawn the rings show what it would select.
func _slow_tick() -> void:
	_tick = 0.0
	if human < 0:
		return
	if selected_group != "":
		selection = sim.group_ids(human, selected_group, true)
	else:
		var live: Array[int] = []
		for id in selection:
			if not sim.units[id].dead:
				live.append(id)
		selection = live
	var shown: Array[int] = selection
	if _boxing:
		shown = units_in_box(_box.position, _box.end)
		if _mouse_down and _drag_add: # a shift-drag adds to the selection
			var seen := { }
			for id in shown:
				seen[id] = true
			for id in selection:
				if not seen.has(id):
					shown.append(id)
	# A wholly selected band shows it on its banner (gold); the Captain, and the picked units of a band a box cut, get rings.
	var picked := { } # band key -> its selected ids
	var rings: Array[int] = []
	for id in shown:
		if sim.units[id].band == -1:
			rings.append(id)
		else:
			var k = BattleSim.band_key(sim.units[id])
			if not picked.has(k):
				picked[k] = []
			picked[k].append(id)
	var alive := { } # band key -> how many of its units can be selected (living, not routed)
	for u in sim.units:
		var k := BattleSim.band_key(u)
		if not u.dead and not u.routed and u.band != -1 and picked.has(k):
			alive[k] = alive.get(k, 0) + 1
	var bands := { }
	for k in picked:
		if alive.get(k, 0) > picked[k].size(): # none left when the whole band has broken
			rings.append_array(picked[k])
		else:
			bands[k] = true
	view.renderer.set_selected(rings)
	view.set_hold_marks(human, sim.hold_marks(human))
	var list := sim.band_banners(human)
	_watch_bands(list, sim.time - _watched_at)
	_watched_at = sim.time
	_show_route()
	view.set_banners(list, bands)
	view.set_alarms(_alarms(), 1 - human)
	_refresh_rings()
	hud.refresh_bar()


func count_spell(e: Dictionary) -> void:
	var sum: Array = spell_sums.get_or_add(BattleSim.band_key(sim.units[e.caster]), [0, 0.0])
	sum[0] += 1
	sum[1] += e.amount


## What a defender is shown over his own wall (playtest round 3: from inside the town it hides them): every ladder with men on
## it, and a gate while it is struck. Nothing once the town stands open.
func _alarms() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if human < 0 or human != sim.defender or not sim.town_shut():
		return out
	for k in sim.ladders_climbed():
		out.append({ icon = "ladder", pos = sim.ladder_spots[k] })
	for g in sim.gates:
		if sim.time - _gate_struck.get(g.id, -INF) < ALARM_TIME:
			out.append({ icon = "ram", pos = g.pos + sim.out_at(g.pos).orthogonal().abs() * CityLayouts.GATE_W }) # beside the flag of its men
	return out


## The line each selected regiment still walks (its anchor, then the points of its route), and a red one to the foe it was
## sent at, or the ladder it climbs; none for one without either.
func _show_route() -> void:
	var lines: Array[PackedVector2Array] = []
	var attacks: Array[PackedVector2Array] = []
	if human >= 0 and not deploying:
		var seen := {}
		for id in selection:
			var u: SimUnit = sim.units[id]
			if u.dead or seen.has(u.band):
				continue
			seen[u.band] = true
			var mark: Dictionary = band_info.get(sim.mark_of(id), { })
			var own: Dictionary = band_info.get(BattleSim.band_key(u), { })
			if not mark.is_empty() and not own.is_empty(): # from up on the wall
				attacks.append(PackedVector2Array([own.pos, mark.pos]))
				continue
			var ladder := sim.ladder_of(human, u.band) if sim.kind == "siege" and u.band >= 0 else -1
			if ladder != -1: # up the wall, not at the gate its charge has for a target
				if ladder >= 0:
					attacks.append(PackedVector2Array([sim.sides[human].bands[u.band].anchor, sim.ladder_spots[ladder]]))
				continue
			var way := sim.route_of(human, [id])
			if not way.is_empty():
				var line := PackedVector2Array([sim.sides[human].bands[u.band].anchor])
				line.append_array(way)
				lines.append(line)
			elif u.band >= 0:
				var foe: Dictionary = band_info.get(sim.sides[human].bands[u.band].target, { })
				if not foe.is_empty():
					attacks.append(PackedVector2Array([sim.sides[human].bands[u.band].anchor, foe.pos]))
	view.set_route_lines(lines, attacks)


## The rings Space shows, each {pos, r, kind, unit}: "own" = the reach of every ranged band of the selection (all own
## units when nothing is selected) and of the person's towers, centred on the band's units; "foe" = the same for the
## other sides, drawn darker; "aura" = the war cry round the Captain. Read from the units' stats, so a new unit type
## with a reach shows without code. A band's ring is as far as its longest reach (a hill or wall-top lengthens it).
## Wall troops are in no band: they are grouped by 20 m cell.
func range_rings() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if human < 0:
		return out
	var picked := { }
	for id in selection:
		picked[id] = true
	var groups := { } # key to {sum, n, r, unit, kind}
	for u in sim.units:
		if u.dead:
			continue
		var own := u.side == human
		if own and u.cls == "hero":
			out.append({ pos = u.pos, r = GameData.MORALE.hero_aura_radius, kind = "aura", unit = u.id })
		if not u.ranged or u.cls == "hero":
			continue
		if own and not u.structure and not picked.is_empty() and not picked.has(u.id):
			continue
		var key := "%d:%s:%d:%s" % [
			u.side,
			u.key,
			u.band,
			Vector2i((u.pos / WALL_CELL).floor()) if u.band == -1 else "",
		]
		if u.structure:
			key = "t%d" % u.id
		if not groups.has(key):
			groups[key] = {
				sum = Vector2.ZERO,
				n = 0,
				r = 0.0,
				unit = u.id,
				kind = "own" if own else "foe",
			}
		var g: Dictionary = groups[key]
		g.sum += u.pos
		g.n += 1
		g.r = maxf(g.r, u.reach * u.mods.get("range", 1.0))
	for g: Dictionary in groups.values():
		out.append({ pos = g.sum / g.n, r = g.r, kind = g.kind, unit = g.unit })
	return out


## Draws or hides the rings and the stat panel: only while Space is held, in a battle with a person, not paused or over.
func _refresh_rings() -> void:
	if ranges_held and human >= 0 and not paused and not over:
		view.show_rings(range_rings())
	else:
		view.hide_rings()
	_refresh_stats()


## The stat cards (Space held): the troop type under the pointer (either side), else the type with most men in the
## selection; plus the Captain's card of the pointed-at side, else of the person's own. The Captain is never the troop
## card (his own card is the Captain's).
var shot_unit: SimUnit = null # dev aid (`--stats-keys`): the unit whose card the Space panel shows instead of the pointer's


func _refresh_stats() -> void:
	if not (ranges_held and human >= 0 and not paused and not over):
		hud.hide_stats()
		return
	var men := { } # type key to living men of the selection
	for id in selection:
		var u := sim.units[id]
		if not u.dead and u.cls != "hero":
			men[u.key] = men.get(u.key, 0) + 1
	var side := human
	var troop := ""
	var under := shot_unit if shot_unit != null else unit_under_pointer()
	if under != null:
		side = under.side
		troop = "" if under.cls == "hero" else under.key
	else:
		for k: String in men:
			if troop == "" or men[k] > men[troop] or (men[k] == men[troop] and k < troop):
				troop = k
	# the average current health of the men the card is about: the selected ones of that type, else all of the side's
	var hp_sum := 0.0
	var hp_n := 0
	var chosen := troop != "" and side == human and men.has(troop)
	var picked := { }
	for id in selection:
		picked[id] = true
	for u in sim.units:
		if u.side == side and u.key == troop and not u.dead and (not chosen or picked.has(u.id)):
			hp_sum += u.hp
			hp_n += 1
	hud.show_stats(troop, side, men.get(troop, -1) if side == human else -1, side, hp_sum / hp_n if hp_n > 0 else -1.0)


## The living unit of either side (the Captain too, never a structure) nearest the pointer within HOVER_PX, or null.
func unit_under_pointer() -> SimUnit:
	if not _mouse_seen:
		return null
	var p := _pointer
	var best: SimUnit = null
	var best_d := HOVER_PX
	for u in sim.units:
		if u.dead or u.structure:
			continue
		var d := _screen_of(u).distance_to(p) # INF behind the camera
		if d <= best_d:
			best = u
			best_d = d
	return best


# ---------- dev aid: --measure ----------


func _start_measure() -> void:
	_deploy_done()
	mode = "command"
	camera.focus = _mid
	camera.distance = CameraRig.MAX_DISTANCE


func _measure_frame(delta: float) -> void:
	if not _recording:
		if sim.time < MEASURE_WARMUP:
			return
		_recording = true
		for u in sim.units:
			if not u.dead:
				_measure_units += 1
		return
	_frames.append(delta)
	_measure_total += delta
	var total := _measure_total
	if total < _measure and not over:
		return
	var sorted := _frames.duplicate()
	sorted.sort()
	var n := sorted.size()
	var p99 := sorted[mini(n - 1, floori(n * 0.99))]
	var worst := maxi(1, floori(n * 0.01)) # the slowest 1 % of frames
	var worst_sum := 0.0
	for i in worst:
		worst_sum += sorted[n - 1 - i]
	var line := (
		"PERF size=%.2f units=%d seconds=%.1f avg_fps=%.1f p99_ms=%.2f low1_fps=%.1f step_avg_ms=%.2f"
		% [
			_size,
			_measure_units,
			total,
			n / total,
			p99 * 1000.0,
			worst / worst_sum,
			_measure_step_us / 1000.0 / maxi(_measure_steps, 1),
		]
	)
	print(line)
	DirAccess.make_dir_recursive_absolute(PERF_FILE.get_base_dir())
	var f := FileAccess.open(
		PERF_FILE,
		FileAccess.READ_WRITE if FileAccess.file_exists(PERF_FILE) else FileAccess.WRITE,
	)
	if f != null:
		f.seek_end()
		f.store_line(line)
	_measure = 0.0
	get_tree().quit()

# ---------- dev aid: --shot ----------


func _shots(prefix: String) -> void:
	DirAccess.make_dir_recursive_absolute(prefix.get_base_dir())
	if deploying:
		var near := camera.distance
		camera.distance = 90.0 # the whole zone and the army in it
		await _shot_at(0.0, prefix + "_deploy.png")
		await _shot_deploy_drag(prefix + "_deploy_drag.png")
		if sim.kind == "siege" and human == sim.defender and not sim.towers.is_empty():
			await _shot_deploy_wall(prefix + "_deploy_wall.png")
		camera.distance = near
		_deploy_done()
	await _shot_at(1.0, prefix + "_1s.png")
	select_group("rng")
	if human >= 0:
		order(
			BattleSim.Order.HOLD,
			camera.ground_point(get_viewport().get_visible_rect().size * Vector2(0.62, 0.4)),
		)
	await _shot_at(15.0, prefix + "_15s.png")
	if human >= 0:
		await _shot_groups(prefix + "_groups.png")
		await _shot_ranges(prefix + "_ranges.png")
		await _shot_stats(prefix + "_stats")
		await _shot_drag(prefix + "_drag.png")
		await _shot_right_drag(prefix + "_rdrag.png")
		await _shot_tooltip(prefix + "_tooltip.png")
	set_paused(true)
	await _shot_at(15.0, prefix + "_help.png")
	for i in range(1, BattleHud.help_pages().size()):
		hud.show_help_page(i)
		await _shot_at(15.0, "%s_help%d.png" % [prefix, i + 1])
	get_tree().quit()


## Space held, from further out so the rings read: the whole army selected, then, in a siege, the first tower close to
## the wall.
func _shot_ranges(path: String) -> void:
	var near := camera.distance
	var at := camera.focus
	select_group("rng") # at the play distance first: an archer band selected, the way the owner holds Space
	ranges_held = true
	camera.distance = 40.0
	await get_tree().create_timer(TICK * 2.0).timeout
	await _shot_at(sim.time, path.replace(".png", "_near.png"))
	select_group("all")
	camera.distance = 80.0
	await get_tree().create_timer(TICK * 2.0).timeout
	_refresh_rings()
	print("RINGS ", view.ring_count())
	await _shot_at(sim.time, path)
	if not sim.towers.is_empty():
		camera.focus = sim.towers[0].pos
		camera.distance = 110.0
		await _shot_at(sim.time, path.replace(".png", "_towers.png"))
	shot_unit = null
	ranges_held = false
	_refresh_rings()
	camera.distance = near
	camera.focus = at


## Space held at the play distance: the stat panel for the archers, for the whole army, and, with nothing selected,
## for the foe band under the pointer (a pushed motion, the real hover path).
func _shot_stats(prefix: String) -> void:
	var near := camera.distance
	var at := camera.focus
	camera.distance = 40.0
	ranges_held = true
	for pick in ["rng", "all"]:
		select_group(pick)
		await get_tree().create_timer(TICK * 2.0).timeout
		await _shot_at(sim.time, "%s_%s.png" % [prefix, "archers" if pick == "rng" else "mixed"])
	selected_group = ""
	selection.clear()
	camera.distance = 90.0 # the foes stand further off than the play distance shows
	var foe: SimUnit = null # the foe nearest the screen centre (the camera follows the Captain, so it is not moved)
	var mid := get_viewport().get_visible_rect().size / 2.0
	for u in sim.units:
		if u.side != human and not u.dead and not u.structure and (foe == null or _screen_of(u).distance_to(mid) < _screen_of(foe).distance_to(mid)):
			foe = u
	if foe != null:
		var m := InputEventMouseMotion.new()
		m.position = _screen_of(foe)
		get_viewport().push_input(m)
		await get_tree().create_timer(TICK * 2.0).timeout
		await _shot_at(sim.time, prefix + "_foe.png")
	for a in OS.get_cmdline_user_args(): # `--stats-keys=crossbowman,rot_cantor`: the card of those types, pointer on one such unit
		if a.begins_with("--stats-keys="):
			for key in a.get_slice("=", 1).split(","):
				var tgt: SimUnit = null
				for u in sim.units:
					if u.key == key and not u.dead:
						tgt = u
						break
				if tgt == null:
					continue
				shot_unit = tgt
				_refresh_stats()
				await get_tree().create_timer(TICK * 2.0).timeout
				await _shot_at(sim.time, "%s_%s.png" % [prefix, key])
	ranges_held = false
	_refresh_rings()
	camera.distance = near
	camera.focus = at


## Control groups: three own units saved as 5, ten as 7, then group 5 selected; the cards are in the command bar.
func _shot_groups(path: String) -> void:
	var ids := sim.group_ids(human, "all")
	select_units(ids.slice(0, 10))
	save_group(7)
	select_units(ids.slice(0, 3))
	save_group(5)
	select_slot(5)
	await _shot_at(sim.time, path)


## The pointer on the command bar's Charge plate (a pushed motion, the real hover path) until its tooltip shows; then
## away again.
func _shot_tooltip(path: String) -> void:
	var m := InputEventMouseMotion.new()
	m.position = hud.bar.plate(&"charge").get_global_rect().get_center()
	get_viewport().push_input(m)
	await get_tree().create_timer(1.5).timeout
	await _shot_at(sim.time, path)
	m = InputEventMouseMotion.new()
	m.position = get_viewport().get_visible_rect().size * Vector2(0.5, 0.3)
	get_viewport().push_input(m)


## A left drag through the real input path, photographed while the button is still down: the box, and the rings of
## the units in it. The box is around the middle of the own army (its mean screen point).
func _shot_drag(path: String) -> void:
	var own := _own_units()
	if own.is_empty():
		return
	var mid := Vector2.ZERO
	for u in own:
		mid += _screen_of(u) / own.size()
	var vp := get_viewport()
	var from := mid - Vector2(150, 90)
	var to := mid + Vector2(150, 90)
	for step in [[true, from], [null, to]]:
		var e: InputEvent
		if step[0] == null:
			var m := InputEventMouseMotion.new()
			m.position = step[1]
			m.button_mask = MOUSE_BUTTON_MASK_LEFT
			e = m
		else:
			var m := InputEventMouseButton.new()
			m.button_index = MOUSE_BUTTON_LEFT
			m.position = step[1]
			m.pressed = true
			e = m
		vp.push_input(e, true)
	await get_tree().create_timer(TICK * 2.0).timeout # the rings follow the box on the slow tick
	await _shot_at(sim.time, path)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.position = to
	vp.push_input(up, true)


## A right drag through the real input path, photographed while the button is still down (the ghost line), then
## released: in deployment the selection (the whole army) stands along the line, in battle it holds there. The line
## is horizontal on the screen, across the middle of the own army unless `from` and `to` (screen pixels) are given.
func _shot_right_drag(path: String, from := Vector2.INF, to := Vector2.INF) -> void:
	var own := _own_units()
	if own.is_empty():
		return
	var mid := Vector2.ZERO
	for u in own:
		mid += _screen_of(u) / own.size()
	var vp := get_viewport()
	if from == Vector2.INF:
		from = mid + Vector2(-220, 60)
		to = mid + Vector2(220, 60)
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_RIGHT
	down.position = from
	down.pressed = true
	vp.push_input(down, true)
	var m := InputEventMouseMotion.new()
	m.position = to
	m.button_mask = MOUSE_BUTTON_MASK_RIGHT
	vp.push_input(m, true)
	await get_tree().create_timer(TICK * 2.0).timeout
	await _shot_at(sim.time, path)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_RIGHT
	up.position = to
	vp.push_input(up, true)


## In deployment: select everything and right drag a line across the middle of the screen, photographed after the
## release so the placed army shows.
func _shot_deploy_drag(path: String) -> void:
	select_group("all")
	var size := get_viewport().get_visible_rect().size
	await _shot_right_drag(path, size * Vector2(0.15, 0.3), size * Vector2(0.85, 0.3))
	await get_tree().create_timer(TICK * 2.0).timeout
	await _shot_at(sim.time, path.replace(".png", "_placed.png"))


## A siege defender's right drag along the wall through the first tower, close up: the ranged troops stand on the
## wall and the tower.
func _shot_deploy_wall(path: String) -> void:
	var t := sim.towers[0].pos
	camera.focus = t
	camera.distance = 45.0
	select_group("rng")
	var a := _screen_at(t - Vector2(0, 12))
	var b := _screen_at(t + Vector2(0, 12))
	await _shot_right_drag(path.replace(".png", "_ghost.png"), a, b)
	await get_tree().create_timer(TICK * 2.0).timeout
	await _shot_at(sim.time, path)


func _screen_at(p: Vector2) -> Vector2:
	return camera.camera.unproject_position(Vector3(p.x, view.ground_height_at(p), p.y))


func _shot_at(t: float, path: String) -> void:
	while sim.time < t - 0.5:
		sim.step() # fast-forward; the last half second plays in real frames
	while sim.time < t:
		await get_tree().process_frame
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	print(
		"SHOT ",
		path,
		" err=",
		get_viewport().get_texture().get_image().save_png(path),
		" t=",
		snappedf(sim.time, 0.01),
	)
