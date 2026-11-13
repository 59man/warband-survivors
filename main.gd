extends Node2D
## Game controller: waves, camp shop, group orders, formation slots, terrain, HUD.
## Self-check: godot --headless --fixed-fps 30 --path . -- --autotest

const ARENA := Rect2(0, 0, 3200, 2000)
const WAVES := 10
const CELL := 48.0  # spatial grid cell, must be >= 2 x biggest unit radius
const RANK := 12  # units per formation rank
const SPAWN_GROUP := 8
const GROUPS := ["inf", "rng", "cav"]
const GROUP_NAMES := {"inf": "Infantry", "rng": "Ranged", "cav": "Cavalry"}
const GROUP_COLS := {"inf": Color(0.4, 0.55, 1.0, 0.7), "rng": Color(0.4, 0.9, 0.4, 0.7), "cav": Color(1.0, 0.65, 0.3, 0.7)}
const FOLLOW_OFFSET := {"inf": 70.0, "rng": -60.0, "cav": 0.0}
enum { FOLLOW, HOLD, CHARGE }
const ORDER_NAMES := ["Follow", "Hold", "Charge"]

var friends: Array[Unit] = []  # hero + troops
var enemies: Array[Unit] = []
var hero: Unit
var grid := {}  # Vector2i cell -> Array of units, rebuilt every frame
var features: Array[Dictionary] = []  # terrain: {kind, pos, r}

# Orders are per group. sel = group that receives the next order ("all" = every group).
var sel := "all"
var orders := {"inf": FOLLOW, "rng": FOLLOW, "cav": FOLLOW}
var anchors := {"inf": Vector2.ZERO, "rng": Vector2.ZERO, "cav": Vector2.ZERO}
var facings := {"inf": Vector2.RIGHT, "rng": Vector2.RIGHT, "cav": Vector2.RIGHT}
var cav_flank := true  # cavalry split on both flanks (follow, or hold given to all)
var facing := Vector2.RIGHT  # follow formation faces the nearest threat
var threat_dir := Vector2.RIGHT
var threat_t := 0.0
var cursor := Vector2.ZERO  # right-stick aim point for Hold
var cursor_on := false
var pad := false  # last input came from a gamepad: order menu shows pad buttons
var input_lock := 0.0  # swallows the button press that closed a menu

var gold := Data.START_GOLD
var wave := 0
var leadership := Data.START_LEADERSHIP
var in_camp := true
var over := false
var to_spawn: Array[String] = []
var spawn_t := 0.0
var spawn_gap := 1.0
var wave_ang := 0.0
var coins: Array[Dictionary] = []
var cry_cd := 0.0
var kills := 0
var lost := 0
var charge_hits := 0  # statistics only
var braced := 0

var autotest := false
var stress := false
var bot_dir := Vector2.ZERO
var bot_ordered := false
var frames := 0
var _last_us := 0
var _acc_us := 0
var _acc_n := 0
var _max_us := 0
var _peak := 0

var world: Node2D
var hud: Label
var bar: PanelContainer  # order menu, bottom left
var bar_groups := {}  # group -> Label
var bar_cmds: Label
var camp: PanelContainer
var box: VBoxContainer
var focus_i := -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	autotest = "--autotest" in OS.get_cmdline_user_args()
	_inputs()
	_make_terrain()
	world = Node2D.new()
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(world)
	hero = _add("hero", ARENA.get_center())
	var cam := Camera2D.new()
	cam.zoom = Vector2(0.8, 0.8)
	cam.limit_left = -100
	cam.limit_top = -100
	cam.limit_right = int(ARENA.end.x) + 100
	cam.limit_bottom = int(ARENA.end.y) + 100
	hero.add_child(cam)
	for i in Data.START_RECRUITS:
		_add("recruit", hero.position + Vector2(60 + (i % 2) * 26, (i >> 1) * 26 - 52))
	_ui()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--wave="):  # dev aid: start at a later wave with a full, promoted army
			wave = int(a.trim_prefix("--wave=")) - 1
			leadership = 60
			for i in 60:
				_add(["spearman", "archer", "rider"][i % 3], hero.position + Vector2(randf_range(-150, 150), randf_range(-150, 150)))
		stress = stress or a == "--stress"  # dev aid: whole wave spawns at once, for frame-time measurement
	_camp()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			_shots(a.trim_prefix("--shot="))


func _inputs() -> void:
	_act("left", [KEY_A, KEY_LEFT], [], JOY_AXIS_LEFT_X, -1.0)
	_act("right", [KEY_D, KEY_RIGHT], [], JOY_AXIS_LEFT_X, 1.0)
	_act("up", [KEY_W, KEY_UP], [], JOY_AXIS_LEFT_Y, -1.0)
	_act("down", [KEY_S, KEY_DOWN], [], JOY_AXIS_LEFT_Y, 1.0)
	_act("aim_left", [], [], JOY_AXIS_RIGHT_X, -1.0)
	_act("aim_right", [], [], JOY_AXIS_RIGHT_X, 1.0)
	_act("aim_up", [], [], JOY_AXIS_RIGHT_Y, -1.0)
	_act("aim_down", [], [], JOY_AXIS_RIGHT_Y, 1.0)
	_act("ability", [KEY_SPACE], [JOY_BUTTON_A])
	_act("g_inf", [KEY_1], [JOY_BUTTON_DPAD_LEFT])
	_act("g_rng", [KEY_2], [JOY_BUTTON_DPAD_UP])
	_act("g_cav", [KEY_3], [JOY_BUTTON_DPAD_RIGHT])
	_act("g_all", [KEY_4, KEY_0], [JOY_BUTTON_DPAD_DOWN])
	_act("hold", [KEY_F1], [JOY_BUTTON_Y, JOY_BUTTON_RIGHT_SHOULDER])
	_act("follow", [KEY_F2], [JOY_BUTTON_X, JOY_BUTTON_LEFT_SHOULDER])
	_act("charge", [KEY_F3], [JOY_BUTTON_B], JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_act("halt", [KEY_F4], [], JOY_AXIS_TRIGGER_LEFT, 1.0)
	_act("pause", [KEY_ESCAPE], [JOY_BUTTON_START])


func _act(n: String, keys: Array, btns: Array = [], axis := -1, val := 0.0) -> void:
	if InputMap.has_action(n):
		return  # scene reload after restart
	InputMap.add_action(n, 0.3)
	for k in keys:
		var e := InputEventKey.new()
		e.physical_keycode = k
		InputMap.action_add_event(n, e)
	for bt in btns:
		var b := InputEventJoypadButton.new()
		b.button_index = bt
		InputMap.action_add_event(n, b)
	if axis >= 0:
		var a := InputEventJoypadMotion.new()
		a.axis = axis as JoyAxis
		a.axis_value = val
		InputMap.action_add_event(n, a)


func _make_terrain() -> void:
	var kinds: Array = Data.TERRAIN.keys()
	var tries := 0
	while features.size() < 12 and tries < 300:
		tries += 1
		var r := randf_range(130.0, 240.0)
		var p := Vector2(randf_range(r, ARENA.end.x - r), randf_range(r, ARENA.end.y - r))
		if p.distance_to(ARENA.get_center()) < r + 220.0:
			continue  # keep the start area open
		if features.any(func(f: Dictionary) -> bool: return f.pos.distance_to(p) < f.r + r + 40.0):
			continue
		features.append({kind = kinds[features.size() % kinds.size()], pos = p, r = r})


func terrain_at(p: Vector2) -> String:
	for f in features:
		if p.distance_squared_to(f.pos) < f.r * f.r:
			return f.kind
	return ""


func _add(k: String, pos: Vector2) -> Unit:
	var u := Unit.new().setup(self, k, pos)
	world.add_child(u)
	if u.foe:
		enemies.append(u)
	else:
		friends.append(u)
	return u


func army() -> int:
	return friends.size() - 1


func fighting() -> bool:
	return not (in_camp or over or get_tree().paused)


func hero_dir() -> Vector2:
	if in_camp:
		return Vector2.ZERO  # stick navigates the shop
	return bot_dir if autotest else Input.get_vector("left", "right", "up", "down")


func _input(e: InputEvent) -> void:
	if e is InputEventJoypadButton or (e is InputEventJoypadMotion and absf(e.axis_value) > 0.5):
		pad = true
	elif e is InputEventKey or e is InputEventMouseButton:
		pad = false


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("pause") and not over and not in_camp:
		_toggle_pause()
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and fighting():
		give(HOLD, get_canvas_transform().affine_inverse() * e.position)


func _toggle_pause() -> void:
	get_tree().paused = not get_tree().paused
	if get_tree().paused:
		_help("Resume", _toggle_pause)
	else:
		camp.hide()
		input_lock = 0.25


# ---------- grid: cheap neighbour lookup for hundreds of units ----------

func _build_grid() -> void:
	grid.clear()
	for list: Array in [friends, enemies]:
		for u: Unit in list:
			var k := Vector2i(u.position / CELL)
			if grid.has(k):
				grid[k].append(u)
			else:
				grid[k] = [u]


func near(p: Vector2) -> Array:
	var out := []
	var c := Vector2i(p / CELL)
	for x in range(c.x - 1, c.x + 2):
		for y in range(c.y - 1, c.y + 2):
			var a = grid.get(Vector2i(x, y))
			if a:
				out.append_array(a)
	return out


# ---------- frame ----------

func _process(delta: float) -> void:
	_hud()
	queue_redraw()
	if autotest:
		frames += 1
		if frames > 120000:
			print("AUTOTEST result=timeout wave=%d" % wave)
			get_tree().quit(1)
	if get_tree().paused or over:
		_last_us = 0
		return
	# Grid and formation slots are needed in camp too: troops keep moving there,
	# and a fresh recruit without a slot would walk to the map corner.
	_build_grid()
	_slots()
	if in_camp:
		_last_us = 0
		return
	if autotest:
		var now := Time.get_ticks_usec()
		if _last_us > 0:
			_acc_us += now - _last_us
			_acc_n += 1
			_max_us = maxi(_max_us, now - _last_us)
		_last_us = now
		_peak = maxi(_peak, friends.size() + enemies.size())

	cry_cd -= delta
	input_lock -= delta
	# Aim point for "Hold position": mouse pointer, or right stick around the Captain on a gamepad.
	var aim := Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down")
	cursor_on = pad and aim.length() > 0.25
	if cursor_on:
		cursor = hero.position + aim * 450.0
	else:
		cursor = hero.position if pad else get_global_mouse_position()
	cursor = cursor.clamp(ARENA.position, ARENA.end)
	if input_lock <= 0.0:
		for g: String in ["inf", "rng", "cav", "all"]:
			if Input.is_action_just_pressed("g_" + g):
				select(g)
		if Input.is_action_just_pressed("follow"):
			give(FOLLOW)
		if Input.is_action_just_pressed("hold"):
			give(HOLD, cursor)
		if Input.is_action_just_pressed("charge"):
			give(CHARGE)
		if Input.is_action_just_pressed("halt"):
			halt()
		if Input.is_action_just_pressed("ability") and cry_cd <= 0.0:
			war_cry()

	# Follow formation faces the nearest threat, so infantry stands between hero and enemy.
	threat_t -= delta
	if threat_t <= 0.0:
		threat_t = 0.2
		var t := hero.nearest(enemies, hero.position, INF)
		if t:
			threat_dir = hero.position.direction_to(t.position)
	var f := facing.lerp(threat_dir, minf(1.0, 4.0 * delta)).normalized()
	if f != Vector2.ZERO:
		facing = f

	spawn_t -= delta
	if not to_spawn.is_empty() and spawn_t <= 0.0:
		spawn_t = spawn_gap
		var ang := wave_ang + randfn(0.0, 0.35) if randf() < 0.8 else randf() * TAU
		var p := hero.position + Vector2.RIGHT.rotated(ang) * 850.0
		for i in mini(SPAWN_GROUP, to_spawn.size()):
			_add(to_spawn.pop_back(), (p + Vector2(randf_range(-70, 70), randf_range(-70, 70))).clamp(ARENA.position, ARENA.end))

	for i in range(coins.size() - 1, -1, -1):
		var c := coins[i]
		c.t -= delta
		if c.pos.distance_squared_to(hero.position) < Data.PICKUP_RADIUS * Data.PICKUP_RADIUS:
			gold += c.val
			coins.remove_at(i)
		elif c.t <= 0.0:
			coins.remove_at(i)

	if autotest:
		_bot()
	if to_spawn.is_empty() and enemies.is_empty():
		_wave_done()


# ---------- orders and formations ----------

func select(g: String) -> void:
	sel = g
	for u in friends:
		u.queue_redraw()


## Give order o to the selected group(s). For HOLD, p is where the formation stands.
func give(o: int, p := Vector2.ZERO) -> void:
	var gs: Array = GROUPS if sel == "all" else [sel]
	if o == HOLD:
		var t := hero.nearest(enemies, p, INF)
		var f: Vector2 = p.direction_to(t.position) if t else facing
		for g: String in gs:
			facings[g] = f
			anchors[g] = p + f * FOLLOW_OFFSET[g] if sel == "all" else p
		if "cav" in gs:
			cav_flank = sel == "all"
	for g: String in gs:
		orders[g] = o


## Selected group(s) stop and hold where they stand right now.
func halt() -> void:
	for g: String in GROUPS if sel == "all" else [sel]:
		var sum := Vector2.ZERO
		var n := 0
		for u in friends:
			if u.cls == g:
				sum += u.position
				n += 1
		if n == 0:
			continue
		var c := sum / n
		var t := hero.nearest(enemies, c, INF)
		facings[g] = c.direction_to(t.position) if t else facing
		anchors[g] = c
		orders[g] = HOLD
		if g == "cav":
			cav_flank = false


@warning_ignore("integer_division")
func _slots() -> void:
	var groups := {"inf": [], "rng": [], "cav": []}
	for u in friends:
		if u != hero:
			groups[u.cls].append(u)
	var half_w: float = minf(groups["inf"].size(), RANK) * 15.0 + 70.0
	for g: String in groups:
		var list: Array = groups[g]
		var hold: bool = orders[g] == HOLD
		var f: Vector2 = facings[g] if hold else facing
		var side := f.orthogonal()
		var c: Vector2 = anchors[g] if hold else hero.position + f * FOLLOW_OFFSET[g]
		var flank: bool = g == "cav" and (cav_flank or not hold)
		for i in list.size():
			if flank:
				var j := i >> 1
				list[i].slot = c + side * (1.0 if i % 2 == 0 else -1.0) * (half_w + (j % 3) * 32.0) - f * (j / 3) * 32.0
			else:
				var rank := i / RANK
				var count := mini(RANK, list.size() - rank * RANK)
				list[i].slot = c + side * ((i % RANK) - (count - 1) / 2.0) * 30.0 - f * rank * 28.0


func war_cry() -> void:
	cry_cd = 20.0
	for u in friends:
		if u.position.distance_to(hero.position) < 400.0:
			u.buff_t = 5.0


func on_death(u: Unit) -> void:
	if u == hero:
		_end("You fell on wave %d." % wave, false)
		return
	if u.foe:
		enemies.erase(u)
		kills += 1
		coins.append({pos = u.position, val = u.s.gold, t = 15.0})
	else:
		friends.erase(u)
		lost += 1
	u.queue_free()


# ---------- waves ----------

func start_wave() -> void:
	wave += 1
	in_camp = false
	camp.hide()
	input_lock = 0.25
	bot_ordered = false
	sel = "all"
	for g: String in GROUPS:
		orders[g] = FOLLOW
	wave_ang = randf() * TAU
	threat_dir = Vector2.RIGHT.rotated(wave_ang)
	spawn_t = 1.0
	to_spawn.clear()
	var mix := Data.wave_mix(wave)
	for k: String in mix:
		for i in mix[k]:
			to_spawn.append(k)
	to_spawn.shuffle()
	spawn_gap = 25.0 / ceilf(to_spawn.size() / float(SPAWN_GROUP))
	if stress:
		spawn_gap = 0.0


func _wave_done() -> void:
	for c in coins:
		gold += c.val
	coins.clear()
	for g: String in GROUPS:
		orders[g] = FOLLOW  # army gathers around the Captain in camp
	for u in friends:
		u.hp = u.s.hp
		if u != hero:
			u.waves += 1
		u.queue_redraw()
	if autotest:
		print("wave %d cleared: army=%d lost=%d gold=%d kills=%d | frame avg=%.2f ms max=%.2f ms peak_units=%d" % [
			wave, army(), lost, gold, kills, _acc_us / 1000.0 / maxi(_acc_n, 1), _max_us / 1000.0, _peak])
		_acc_us = 0
		_acc_n = 0
		_max_us = 0
		_peak = 0
	if wave >= WAVES:
		_end("Victory! The warband stands.", true)
	else:
		in_camp = true
		_camp()


func _end(text: String, won: bool) -> void:
	over = true
	if autotest:
		print("charge hits=%d, charges absorbed by braced infantry=%d" % [charge_hits, braced])
		print("AUTOTEST result=%s wave=%d army=%d lost=%d kills=%d | frame avg=%.2f ms max=%.2f ms peak_units=%d" % [
			"victory" if won else "defeat", wave, army(), lost, kills, _acc_us / 1000.0 / maxi(_acc_n, 1), _max_us / 1000.0, _peak])
		get_tree().quit(0)
		return
	get_tree().paused = true
	_clear_box()
	_label(text)
	_label("Kills %d   Troops lost %d" % [kills, lost])
	_btn("New run", func():
		get_tree().paused = false
		get_tree().reload_current_scene()).grab_focus.call_deferred()
	camp.show()


# ---------- camp shop ----------

## Hires up to one squad, limited by free army slots. Returns false if nothing was hired.
func recruit(k: String) -> bool:
	var n := mini(Data.SQUAD, leadership - army())
	var cost: int = Data.UNITS[k].cost * n
	if n <= 0 or gold < cost:
		return false
	gold -= cost
	for i in n:
		_add(k, hero.position + Vector2(randf_range(-90, 90), randf_range(-90, 90)))
	return true


func ready_for_promotion(k: String) -> Array:
	return friends.filter(func(u: Unit) -> bool: return u.kind == k and u.waves >= Data.PROMOTE_AFTER_WAVES)


## Promotes as many ready units of this kind as gold allows.
func promote(k: String) -> bool:
	var cost: int = Data.UNITS[k].up
	var done := false
	for u: Unit in ready_for_promotion(k):
		if gold < cost:
			break
		gold -= cost
		u.become(Data.UNITS[k].next)
		done = true
	return done


func leadership_cost() -> int:
	return 100 + 50 * (leadership - Data.START_LEADERSHIP) / Data.LEADERSHIP_STEP


func buy_leadership() -> bool:
	if gold < leadership_cost():
		return false
	gold -= leadership_cost()
	leadership += Data.LEADERSHIP_STEP
	return true


func _camp() -> void:
	if autotest:
		_bot_camp()
		return
	_clear_box()
	var mix := Data.wave_mix(wave + 1)
	var parts: Array[String] = []
	for k: String in mix:
		if mix[k] > 0:
			parts.append("%d %s (%s)" % [mix[k], Data.UNITS[k].name, GROUP_NAMES[Data.UNITS[k].cls]])
	_label("CAMP  -  wave %d of %d is coming" % [wave + 1, WAVES])
	_label("Enemy: " + ", ".join(parts), 20)
	_label("Gold %d     Army %d / %d" % [gold, army(), leadership])
	var free := mini(Data.SQUAD, leadership - army())
	for k: String in Data.RECRUITS:
		var s: Dictionary = Data.UNITS[k]
		var cost: int = s.cost * maxi(free, 1)
		_btn("Hire %d x %s  (%d g)" % [maxi(free, 1), s.name, cost] if free > 0 else "Hire %s  -  army full" % s.name, func():
			recruit(k)
			_camp(), free > 0 and gold >= cost)
	for k: String in Data.RECRUITS:
		var n := ready_for_promotion(k).size()
		if n > 0:
			var s: Dictionary = Data.UNITS[k]
			_btn("Promote %s to %s  (%d g each)  -  %d ready" % [s.name, Data.UNITS[s.next].name, s.up, n], func():
				promote(k)
				_camp(), gold >= s.up)
	_btn("Leadership +%d  (%d g)" % [Data.LEADERSHIP_STEP, leadership_cost()], func():
		buy_leadership()
		_camp(), gold >= leadership_cost())
	_btn("How to play", func(): _help("Back", _camp))
	var start := _btn("Start wave", start_wave)
	camp.show()
	# Keep cursor on the same row after a purchase, so repeat buys are one press each.
	var target: Control = box.get_child(focus_i) if focus_i >= 0 and focus_i < box.get_child_count() else start
	if not target is Button or target.text == "How to play":
		target = start
	target.grab_focus.call_deferred()


func help_text() -> String:
	var t := "CONTROLS   keyboard and mouse  /  gamepad\n"
	t += "Move: WASD  /  left stick          War cry: Space  /  A          Pause: Esc  /  Start\n"
	t += "Select group: 1 Infantry, 2 Ranged, 3 Cavalry, 4 All  /  D-pad left, up, right, down\n"
	t += "Orders to the selected group (also listed bottom left in battle):\n"
	t += "   F1 Hold position at mouse pointer, or left click  /  R1, aim with right stick\n"
	t += "   F2 Follow me  /  L1          F3 Charge  /  R2          F4 Halt where they stand  /  L2\n"
	t += "Hold = line stays put, facing the enemy.  Charge = attack freely.\n\n"
	t += "COUNTERS   square = infantry, triangle = ranged, diamond = cavalry (enemies too, in red tones)\n"
	t += "Infantry beats Cavalry beats Ranged beats Infantry:  x%.2f damage, and x%.2f the other way.\n" % [Data.ADV, Data.DISADV]
	t += "Cavalry of both sides goes for ranged units first.\n"
	t += "CHARGE BONUS: a melee unit that has run %d+ px hits much harder on impact (cavalry up to x%.1f).\n" % [Data.CHARGE_RUN, Data.UNITS["rider"].charge]
	t += "No bonus against infantry that stands still (braced), and none in forest or marsh. Pull back and charge again.\n\n"
	t += "TERRAIN   works the same for both sides\n"
	for k: String in Data.TERRAIN:
		t += "%s: %s\n" % [Data.TERRAIN[k].name, Data.TERRAIN[k].desc]
	t += "\nGold lies on the ground for 15 s and only the Captain picks it up. Dead troops are gone for the run.\n"
	t += "A gold dot above a troop = ready for promotion in camp."
	return t


func _help(back_text: String, back: Callable) -> void:
	_clear_box()
	_label(help_text(), 19, HORIZONTAL_ALIGNMENT_LEFT)
	_btn(back_text, back).grab_focus.call_deferred()
	camp.show()


func _clear_box() -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()


func _label(t: String, size := 24, align := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.horizontal_alignment = align
	box.add_child(l)


func _btn(t: String, f: Callable, enabled := true) -> Button:
	var b := Button.new()
	b.text = t
	b.disabled = not enabled
	b.custom_minimum_size = Vector2(560, 46)
	b.add_theme_font_size_override("font_size", 24)
	box.add_child(b)
	var i := b.get_index()
	b.pressed.connect(func():
		focus_i = i
		f.call())
	return b


func _ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Label.new()
	hud.position = Vector2(16, 10)
	hud.add_theme_font_size_override("font_size", 20)
	hud.add_theme_color_override("font_outline_color", Color.BLACK)
	hud.add_theme_constant_override("outline_size", 6)
	layer.add_child(hud)
	bar = PanelContainer.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE  # clicks on the menu area still reach the battlefield
	layer.add_child(bar)
	var bm := MarginContainer.new()
	bm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right", "top", "bottom"]:
		bm.add_theme_constant_override("margin_" + side, 10)
	bar.add_child(bm)
	var bv := VBoxContainer.new()
	bv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bv.add_theme_constant_override("separation", 1)
	bm.add_child(bv)
	for g: String in GROUPS + ["all", "cmds"]:
		var l := Label.new()
		l.add_theme_font_size_override("font_size", 18)
		bv.add_child(l)
		if g == "cmds":
			bar_cmds = l
		else:
			bar_groups[g] = l
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 12)
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE  # clicks on the battlefield must reach the game
	layer.add_child(center)
	camp = PanelContainer.new()
	center.add_child(camp)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	camp.add_child(margin)
	box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	margin.add_child(box)


func _hud() -> void:
	var cry := "ready" if cry_cd <= 0.0 else "%d s" % ceili(cry_cd)
	var t := "Wave %d/%d   Enemies %d   Gold %d   HP %d/%d   Army %d/%d   War cry: %s\n" % [
		wave, WAVES, enemies.size() + to_spawn.size(), gold, ceili(maxf(hero.hp, 0.0)), int(hero.s.hp), army(), leadership, cry]
	var counts := {"inf": 0, "rng": 0, "cav": 0}
	for u in friends:
		if u != hero:
			counts[u.cls] += 1
	# Order menu: groups with their select key, then the orders with their key.
	bar.visible = not in_camp and not over
	var gk: Array = ["D-left", "D-up", "D-right", "D-down"] if pad else ["1", "2", "3", "4"]
	for i in 4:
		var g: String = (GROUPS + ["all"])[i]
		var l: Label = bar_groups[g]
		var on: bool = sel == g or sel == "all"
		l.text = "%s %s   %s" % ["> " if on else "   ", gk[i],
			"All groups" if g == "all" else "%s  %d  -  %s" % [GROUP_NAMES[g], counts[g], ORDER_NAMES[orders[g]]]]
		l.add_theme_color_override("font_color", Color.GOLD if on else Color(0.75, 0.75, 0.75))
	var ck: Array = ["R1", "L1", "R2", "L2"] if pad else ["F1", "F2", "F3", "F4"]
	bar_cmds.text = "\n%s  Hold position at %s\n%s  Follow me\n%s  Charge\n%s  Halt (hold where they stand)" % [
		ck[0], "cursor (right stick)" if pad else "mouse pointer", ck[1], ck[2], ck[3]]
	var ground: Dictionary = Data.TERRAIN.get(hero.terrain, {})
	t += "Ground: %s" % ("%s  -  %s" % [ground.name, ground.desc] if not ground.is_empty() else "open")
	if get_tree().paused and not over:
		t += "\nPAUSED"
	hud.text = t


func _draw() -> void:
	draw_rect(ARENA, Color(0.13, 0.15, 0.12))
	for x in range(100, int(ARENA.end.x), 100):  # ground grid, so movement is visible
		draw_line(Vector2(x, 0), Vector2(x, ARENA.end.y), Color(1, 1, 1, 0.04))
	for y in range(100, int(ARENA.end.y), 100):
		draw_line(Vector2(0, y), Vector2(ARENA.end.x, y), Color(1, 1, 1, 0.04))
	var font := ThemeDB.fallback_font
	for ft in features:
		var t: Dictionary = Data.TERRAIN[ft.kind]
		var p: Vector2 = ft.pos
		var r: float = ft.r
		var col: Color = t.col
		draw_circle(p, r, col)
		draw_arc(p, r, 0, TAU, 48, col.lightened(0.2), 2.0)
		match ft.kind:
			"hill":
				draw_circle(p, r * 0.66, col.lightened(0.07))
				draw_circle(p, r * 0.33, col.lightened(0.14))
			"forest":
				for i in 16:
					draw_circle(p + Vector2.RIGHT.rotated(i * 2.4) * r * 0.85 * sqrt((i + 0.5) / 16.0), 15.0, col.darkened(0.3))
			"marsh":
				for i in 8:
					var q := p + Vector2.RIGHT.rotated(i * 2.4) * r * 0.8 * sqrt((i + 0.5) / 8.0)
					draw_line(q - Vector2(22, 0), q + Vector2(22, 0), col.lightened(0.18), 3.0)
		draw_string(font, p + Vector2(-r, 8), t.name.to_upper(), HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, 22, Color(1, 1, 1, 0.4))
	draw_rect(ARENA, Color(0.4, 0.4, 0.3), false, 4.0)
	for c in coins:
		draw_circle(c.pos, 5.0, Color.GOLD)
	if in_camp:
		return
	for g: String in GROUPS:  # where each holding group stands and which way it faces
		if orders[g] == HOLD:
			var a: Vector2 = anchors[g]
			var f: Vector2 = facings[g]
			draw_line(a - f.orthogonal() * 60.0, a + f.orthogonal() * 60.0, GROUP_COLS[g], 3.0)
			draw_line(a, a + f * 30.0, GROUP_COLS[g], 3.0)
	if cursor_on:
		draw_line(hero.position, cursor, Color(1, 1, 1, 0.2), 1.5)
		draw_arc(cursor, 16.0, 0, TAU, 20, Color(1, 1, 1, 0.8), 2.0)


## Dev aid: xvfb-run -a godot --path . -- --shot=/some/prefix
## Saves camp, help and battle screenshots and checks the real input path (key + mouse click).
func _shots(prefix: String) -> void:
	var grab := func(name: String) -> void:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%s.png" % [prefix, name])
	await get_tree().create_timer(0.5).timeout
	await grab.call("camp")
	_help("Back", _camp)
	await get_tree().create_timer(0.3).timeout
	await grab.call("help")
	wave = 3
	gold = 900
	_bot_camp()
	await get_tree().create_timer(7.0).timeout
	var press := func(code: Key) -> void:
		for down in [true, false]:
			var k := InputEventKey.new()
			k.physical_keycode = code
			k.pressed = down
			Input.parse_input_event(k)
			await get_tree().create_timer(0.1).timeout
	await press.call(KEY_3)
	await press.call(KEY_F3)
	await press.call(KEY_2)
	await press.call(KEY_F4)
	await press.call(KEY_1)
	var m := InputEventMouseButton.new()
	m.button_index = MOUSE_BUTTON_LEFT
	m.pressed = true
	m.position = Vector2(900, 250)
	Input.parse_input_event(m)
	await get_tree().create_timer(0.2).timeout
	print("SHOT input check: sel=%s cav=%s rng=%s inf=%s inf_anchor=%s hero=%s" % [
		sel, ORDER_NAMES[orders["cav"]], ORDER_NAMES[orders["rng"]], ORDER_NAMES[orders["inf"]], anchors["inf"], hero.position])
	print("SHOT expect:      sel=inf cav=Charge rng=Hold inf=Hold, inf_anchor = hero + (325, -188)")
	await get_tree().create_timer(9.0).timeout
	await grab.call("battle")
	get_tree().quit()


# ---------- autotest bot (no skill: picks up near gold, buys in fixed order, uses each order type) ----------

func _bot() -> void:
	bot_dir = Vector2.ZERO
	var bd := 300.0 * 300.0
	for c in coins:
		var d: float = hero.position.distance_squared_to(c.pos)
		if d < bd and hero.hp > hero.s.hp * 0.5:
			bd = d
			bot_dir = hero.position.direction_to(c.pos)
	if cry_cd <= 0.0 and enemies.size() > 10:
		war_cry()
	if not bot_ordered and not enemies.is_empty():
		bot_ordered = true
		if wave % 2 == 0:
			select("all")
			give(HOLD, hero.position)
		if wave % 3 == 0:
			select("cav")
			give(CHARGE)
			select("all")
	if wave % 2 == 0 and to_spawn.is_empty() and enemies.size() < 15:
		select("all")
		give(CHARGE)


func _bot_camp() -> void:
	for k: String in Data.RECRUITS:
		promote(k)
	var i := 0
	var fails := 0
	while fails < Data.RECRUITS.size():
		if army() >= leadership and not buy_leadership():
			break
		fails = 0 if recruit(Data.RECRUITS[i % Data.RECRUITS.size()]) else fails + 1
		i += 1
	await get_tree().create_timer(1.5).timeout  # like a player spending time in the shop
	var far := 0.0
	for u in friends:
		if u != hero and orders[u.cls] == FOLLOW:
			far = maxf(far, u.position.distance_to(u.slot))
	if far > 400.0:
		print("CAMP DRIFT: a troop is %d px from its formation slot after 1.5 s in camp" % far)
	start_wave()
