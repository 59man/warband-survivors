class_name Battle
extends Node
## One playable battle: owns the sim, the 3D view, the camera and the HUD. Steps the sim at BattleSim.STEP from
## accumulated frame time, turns input into orders for the human side (the first side whose controller is "human";
## with none the battle is only watched) and reports the end with `finished`.
## Dev aid: `-- --shot=<prefix>` saves <prefix>_1s.png, _15s.png and _help.png, then quits.
## Dev aid: `-- --vsync=off` removes the frame cap; `-- --measure=<s>` is the frame-rate test: command mode, camera at the
## highest point over the middle of the field, 3 s of warm-up, then `s` seconds (or to the battle's end) of frame
## times, one PERF line printed and appended to build/perf/game.txt, then quit.

signal finished(result: BattleResult)

const MENU_SCENE := "res://game/quick_battle.tscn"
const MAX_STEPS := 5 # per frame; a longer hitch drops the backlog instead of simulating it
const COLOURS: Array[Color] = [Color("#3f5f9e"), Color("#a63a34")] # side 0 blue-ish, side 1 red-ish, muted, by index
const START_DISTANCE := 30.0 # metres, the camera's starting zoom
const EDGE_PX := 6.0 # command mode: the pointer this close to the window edge pans the camera
const STICK_ZOOM := 20.0 # metres per second at full right-stick deflection
const WHEEL_ZOOM := 3.0 # metres per wheel notch
const DRAG_TURN := 0.003 # camera turn (rotate_by units) per pixel of middle-mouse drag
const LEAVE_LOCK_MS := 1000 # leave is ignored this long after the pause or result panel opens
const MEASURE_WARMUP := 3.0 # sim seconds skipped before --measure records
const PERF_FILE := "res://build/perf/game.txt"
const TICK := 0.2 # seconds between selection, marker and group-count updates

## The setup the next battle scene starts with (set by the start menu before switching scenes).
static var pending: BattleSetup

var sim: BattleSim
var view: BattleView
var camera: CameraRig
var hud: BattleHud
var mode := "command" # "command" or "captain"
var paused := false
var over := false
var left := false # leave() was called
var human := -1 # side index of the person playing, -1 = watching
var selected := "all" # a group of GameData.GROUPS or "all"

var _acc := 0.0
var _size := 1.0 # the setup's battle size multiplier
var _mid := Vector2.ZERO # middle of the sides' starting points
var _measure := 0.0 # --measure seconds, 0 = off
var _recording := false # --measure is past its warm-up
var _frames := PackedFloat32Array() # --measure: frame times in seconds
var _measure_total := 0.0
var _measure_steps := 0
var _measure_step_us := 0
var _measure_units := 0
var _tick := TICK
var _mouse_seen := false # no edge pan before the first pointer event (a headless or idle window reports 0,0)
var _leave_ok_at := 0 # Time.get_ticks_msec() from which leave is accepted
var _held := { } # action to true while a trigger axis is past its threshold, for one order per press


func _ready() -> void:
	Controls.ensure()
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
	sim = BattleSim.new(setup)
	_size = setup.size
	for d in setup.sides:
		_mid += d.get("at", sim.arena.get_center()) / setup.sides.size()
	var cols: Array[Color] = []
	for i in sim.sides.size():
		cols.append(COLOURS[i % COLOURS.size()])
	view = BattleView.new()
	add_child(view)
	view.setup(sim, cols)
	camera = CameraRig.new()
	add_child(camera)
	camera.bounds = sim.arena
	for i in sim.sides.size():
		if sim.sides[i].controller == "human":
			human = i
			break
	var hero := _hero()
	mode = "captain" if hero != null else "command"
	camera.focus = _start_focus()
	camera.distance = START_DISTANCE
	hud = BattleHud.new()
	add_child(hud)
	hud.setup(self)
	_slow_tick()


func _process(delta: float) -> void:
	if sim == null:
		return
	var blend := _acc / BattleSim.STEP
	var move := Vector2.ZERO
	if not paused and not over:
		if mode == "captain" and _hero() == null:
			mode = "command" # the Captain fell
		move = Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
		if human >= 0:
			sim.set_hero_move(
				human,
				move.rotated(-camera.yaw) if mode == "captain" else Vector2.ZERO,
			)
		_acc += delta
		var n := 0
		while _acc >= BattleSim.STEP and n < MAX_STEPS:
			var t0 := Time.get_ticks_usec() if _recording else 0
			sim.step()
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
	view.sync(blend, delta)
	_tick += delta
	if _tick >= TICK:
		_slow_tick()
	hud.refresh(delta)
	if _measure > 0.0:
		_measure_frame(delta)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_MOUSE_EXIT:
		_mouse_seen = false


func _input(e: InputEvent) -> void:
	if hud == null:
		return
	if e is InputEventMouseMotion:
		_mouse_seen = true
	elif e is InputEventJoypadButton or (e is InputEventJoypadMotion and absf(e.axis_value) > 0.5):
		hud.set_pad(true) # told apart by event type, not device id
	elif e is InputEventKey or e is InputEventMouseButton:
		hud.set_pad(false)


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
		if _pressed(e, &"leave"):
			leave()
		return
	if _pressed(e, &"pause"):
		set_paused(not paused)
		return
	if paused:
		if _pressed(e, &"leave"):
			leave()
		return
	if human < 0:
		return
	var names: Array = GameData.GROUPS + ["all"]
	for i in mini(names.size(), Controls.SELECT.size()):
		if _pressed(e, Controls.SELECT[i]):
			selected = names[i]
			_slow_tick()
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		order(BattleSim.Order.HOLD, camera.ground_point(e.position)) # the click's own viewport position
	elif _pressed(e, &"hold"):
		# F1 holds at the pointer, the pad's R1 at the crosshair in the screen centre
		order(
			BattleSim.Order.HOLD,
			(
				camera.centre_point()
				if e is InputEventJoypadButton
				else camera.ground_point(get_viewport().get_mouse_position())
			),
		)
	if _pressed(e, &"follow"):
		order(BattleSim.Order.FOLLOW)
	if _pressed(e, &"charge"):
		order(BattleSim.Order.CHARGE)
	if _pressed(e, &"halt"):
		sim.halt(human, selected)
		_slow_tick()
	if _pressed(e, &"ability"):
		sim.use_ability(human)
	if _pressed(e, &"mode"):
		mode = "captain" if mode == "command" and _hero() != null else "command"


## Gives the selected group an order and updates the markers at once. HOLD always needs its point.
func order(kind: int, point := Vector2.ZERO) -> void:
	if human >= 0:
		sim.give_order(human, selected, kind, point)
		_slow_tick()


func set_paused(on: bool) -> void:
	paused = on
	if on:
		_leave_ok_at = Time.get_ticks_msec() + LEAVE_LOCK_MS
	hud.show_help(on)


## Back to the start menu (the end of the battle flow). Ignored for a second after the pause or result panel opens, so a
## stray press at that moment does not skip it. Tests and dev runs that did not make this the current scene stay put.
func leave() -> void:
	if Time.get_ticks_msec() < _leave_ok_at:
		return
	left = true
	if get_tree().current_scene == self:
		get_tree().change_scene_to_file(MENU_SCENE)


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


func _move_camera(move: Vector2, dt: float) -> void:
	if mode == "captain" and _hero() != null:
		camera.follow(_hero().pos, dt)
	else:
		camera.pan((move + _edge_push()).limit_length(1.0), dt)
	camera.rotate_by(-Input.get_axis(&"cam_left", &"cam_right") * dt)
	camera.zoom_by(Input.get_axis(&"cam_in", &"cam_out") * STICK_ZOOM * dt)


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
	set_paused(false)
	_leave_ok_at = Time.get_ticks_msec() + LEAVE_LOCK_MS
	if human >= 0:
		sim.set_hero_move(human, Vector2.ZERO)
	var r := sim.result()
	hud.show_result(r)
	finished.emit(r)
	return true


## Selection rings and hold markers follow the sim; a few times a second and after each order.
func _slow_tick() -> void:
	_tick = 0.0
	if human < 0:
		return
	var ids: Array[int] = []
	var s := sim.sides[human]
	for u in sim.units:
		if (
			u.side == human and not u.dead
			and (selected == "all" or u.cls == selected) and u != s.hero
		):
			ids.append(u.id)
	view.renderer.set_selected(ids)
	for g: String in GameData.GROUPS:
		if s.orders[g] == BattleSim.Order.HOLD and sim.group_count(human, g) > 0:
			view.show_hold_marker(human, g, s.anchors[g], s.facings[g])
		else:
			view.clear_hold_marker(human, g)

# ---------- dev aid: --measure ----------


func _start_measure() -> void:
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
	await _shot_at(1.0, prefix + "_1s.png")
	selected = "rng"
	if human >= 0:
		order(
			BattleSim.Order.HOLD,
			camera.ground_point(get_viewport().get_visible_rect().size * Vector2(0.62, 0.4)),
		)
	await _shot_at(15.0, prefix + "_15s.png")
	set_paused(true)
	await _shot_at(15.0, prefix + "_help.png")
	get_tree().quit()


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
