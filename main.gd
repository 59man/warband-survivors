extends Node2D
## Game controller: waves, camp shop, orders, formation slots, HUD.
## Self-check: godot --headless --fixed-fps 30 --path . -- --autotest

const ARENA := Rect2(0, 0, 2400, 1600)
const WAVES := 10
enum { FOLLOW, HOLD, CHARGE }
const ORDER_NAMES := ["FOLLOW", "HOLD", "CHARGE"]

var friends: Array[Unit] = []  # hero + troops
var enemies: Array[Unit] = []
var hero: Unit
var order := FOLLOW
var anchor := Vector2.ZERO
var facing := Vector2.RIGHT
var gold := 60
var wave := 0
var leadership := 6
var in_camp := true
var over := false
var to_spawn: Array[String] = []
var spawn_t := 0.0
var wave_ang := 0.0
var coins: Array[Dictionary] = []
var cry_cd := 0.0
var kills := 0
var lost := 0
var autotest := false
var bot_dir := Vector2.ZERO
var frames := 0

var world: Node2D
var hud: Label
var camp: PanelContainer
var box: VBoxContainer
var focus_i := -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	autotest = "--autotest" in OS.get_cmdline_user_args()
	_inputs()
	world = Node2D.new()
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(world)
	hero = _add("hero", ARENA.get_center())
	var cam := Camera2D.new()
	cam.limit_left = -100
	cam.limit_top = -100
	cam.limit_right = int(ARENA.end.x) + 100
	cam.limit_bottom = int(ARENA.end.y) + 100
	hero.add_child(cam)
	for i in 2:
		_add("recruit", hero.position + Vector2(50, i * 30 - 15))
	_ui()
	_camp()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			_shots(a.trim_prefix("--shot="))


func _inputs() -> void:
	_act("left", [KEY_A, KEY_LEFT], -1, JOY_AXIS_LEFT_X, -1.0)
	_act("right", [KEY_D, KEY_RIGHT], -1, JOY_AXIS_LEFT_X, 1.0)
	_act("up", [KEY_W, KEY_UP], -1, JOY_AXIS_LEFT_Y, -1.0)
	_act("down", [KEY_S, KEY_DOWN], -1, JOY_AXIS_LEFT_Y, 1.0)
	_act("ability", [KEY_SPACE], JOY_BUTTON_A)
	_act("follow", [KEY_1], JOY_BUTTON_X)
	_act("hold", [KEY_2], JOY_BUTTON_Y)
	_act("charge", [KEY_3], JOY_BUTTON_B)
	_act("pause", [KEY_ESCAPE], JOY_BUTTON_START)


func _act(n: String, keys: Array, btn := -1, axis := -1, val := 0.0) -> void:
	if InputMap.has_action(n):
		return  # scene reload after restart
	InputMap.add_action(n, 0.3)
	for k in keys:
		var e := InputEventKey.new()
		e.physical_keycode = k
		InputMap.action_add_event(n, e)
	if btn >= 0:
		var b := InputEventJoypadButton.new()
		b.button_index = btn as JoyButton
		InputMap.action_add_event(n, b)
	if axis >= 0:
		var a := InputEventJoypadMotion.new()
		a.axis = axis as JoyAxis
		a.axis_value = val
		InputMap.action_add_event(n, a)


func _add(k: String, pos: Vector2) -> Unit:
	var u := Unit.new().setup(self, k, pos)
	world.add_child(u)
	if u.team == 1:
		enemies.append(u)
	else:
		friends.append(u)
	return u


func hero_dir() -> Vector2:
	if in_camp:
		return Vector2.ZERO  # stick navigates the shop
	return bot_dir if autotest else Input.get_vector("left", "right", "up", "down")


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("pause") and not over:
		get_tree().paused = not get_tree().paused


func _process(delta: float) -> void:
	_hud()
	queue_redraw()
	if autotest:
		frames += 1
		if frames > 60000:
			print("AUTOTEST result=timeout wave=%d" % wave)
			get_tree().quit(1)
	if get_tree().paused or in_camp or over:
		return
	cry_cd -= delta
	if Input.is_action_just_pressed("follow"):
		order = FOLLOW
	if Input.is_action_just_pressed("hold"):
		order = HOLD
		anchor = hero.position
	if Input.is_action_just_pressed("charge"):
		order = CHARGE
	if Input.is_action_just_pressed("ability") and cry_cd <= 0.0:
		war_cry()

	# Formation faces the nearest threat, so infantry stands between hero and enemy.
	var near := hero.nearest(enemies, hero.position, INF)
	if order != HOLD and near:
		var f := facing.lerp(hero.position.direction_to(near.position), minf(1.0, 4.0 * delta)).normalized()
		if f != Vector2.ZERO:
			facing = f
	_slots()

	spawn_t -= delta
	if not to_spawn.is_empty() and spawn_t <= 0.0:
		spawn_t = 0.35
		var ang := wave_ang + randfn(0.0, 0.5) if randf() < 0.75 else randf() * TAU
		_add(to_spawn.pop_back(), (hero.position + Vector2.RIGHT.rotated(ang) * 750.0).clamp(ARENA.position, ARENA.end))

	for i in range(coins.size() - 1, -1, -1):
		var c := coins[i]
		c.t -= delta
		if c.pos.distance_to(hero.position) < 70.0:
			gold += c.val
			coins.remove_at(i)
		elif c.t <= 0.0:
			coins.remove_at(i)

	if autotest:
		_bot()
	if to_spawn.is_empty() and enemies.is_empty():
		_wave_done()


func _slots() -> void:
	var c := anchor if order == HOLD else hero.position
	var side := facing.orthogonal()
	var groups := {"inf": [], "rng": [], "cav": []}
	for u in friends:
		if u != hero:
			groups[u.line].append(u)
	for l: String in groups:
		var g: Array = groups[l]
		for i in g.size():
			var off := i - (g.size() - 1) / 2.0
			match l:
				"inf":
					g[i].slot = c + facing * 70.0 + side * off * 34.0
				"rng":
					g[i].slot = c - facing * 60.0 + side * off * 30.0
				"cav":
					g[i].slot = c + side * (1.0 if i % 2 == 0 else -1.0) * (120.0 + (i >> 1) * 34.0)


func war_cry() -> void:
	cry_cd = 20.0
	for u in friends:
		if u.position.distance_to(hero.position) < 320.0:
			u.buff_t = 5.0


func on_death(u: Unit) -> void:
	if u == hero:
		_end("You fell on wave %d." % wave, false)
		return
	if u.team == 1:
		enemies.erase(u)
		kills += 1
		coins.append({pos = u.position, val = u.s.gold, t = 10.0})
	else:
		friends.erase(u)
		lost += 1
	u.queue_free()


func start_wave() -> void:
	wave += 1
	in_camp = false
	camp.hide()
	order = FOLLOW
	wave_ang = randf() * TAU
	spawn_t = 1.0
	to_spawn.clear()
	var mix := Data.wave_mix(wave)
	for k: String in mix:
		for i in mix[k]:
			to_spawn.append(k)
	to_spawn.shuffle()


func _wave_done() -> void:
	for c in coins:
		gold += c.val
	coins.clear()
	for u in friends:
		u.hp = u.s.hp
		if u != hero:
			u.waves += 1
	if autotest:
		print("wave %d cleared: army=%d lost=%d gold=%d kills=%d" % [wave, friends.size() - 1, lost, gold, kills])
	if wave >= WAVES:
		_end("Victory! The warband stands.", true)
	else:
		in_camp = true
		_camp()


func _end(text: String, won: bool) -> void:
	over = true
	if autotest:
		print("AUTOTEST result=%s wave=%d army=%d lost=%d kills=%d" % ["victory" if won else "defeat", wave, friends.size() - 1, lost, kills])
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

func recruit(k: String) -> bool:
	var cost: int = Data.UNITS[k].cost
	if gold < cost or friends.size() - 1 >= leadership:
		return false
	gold -= cost
	_add(k, hero.position + Vector2(randf_range(-60, 60), randf_range(-60, 60)))
	return true


func ready_for_promotion(k: String) -> Array:
	return friends.filter(func(u: Unit): return u.kind == k and u.waves >= Data.PROMOTE_AFTER_WAVES)


func promote(k: String) -> bool:
	var ready := ready_for_promotion(k)
	var cost: int = Data.UNITS[k].up
	if ready.is_empty() or gold < cost:
		return false
	gold -= cost
	ready[0].become(Data.UNITS[k].next)
	return true


func leadership_cost() -> int:
	return 40 + 20 * (leadership - 6)


func buy_leadership() -> bool:
	if gold < leadership_cost():
		return false
	gold -= leadership_cost()
	leadership += 1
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
			parts.append("%d %s" % [mix[k], Data.UNITS[k].name])
	_label("CAMP  -  wave %d of %d is coming" % [wave + 1, WAVES])
	_label("Enemy: " + ", ".join(parts))
	_label("Gold %d     Army %d / %d" % [gold, friends.size() - 1, leadership])
	for k: String in Data.RECRUITS:
		var s: Dictionary = Data.UNITS[k]
		_btn("Hire %s  (%d g)" % [s.name, s.cost], func():
			recruit(k)
			_camp(), gold >= s.cost and friends.size() - 1 < leadership)
	for k: String in Data.RECRUITS:
		var n := ready_for_promotion(k).size()
		if n > 0:
			var s: Dictionary = Data.UNITS[k]
			_btn("Promote %s to %s  (%d g)  -  %d ready" % [s.name, Data.UNITS[s.next].name, s.up, n], func():
				promote(k)
				_camp(), gold >= s.up)
	_btn("Leadership +1  (%d g)" % leadership_cost(), func():
		buy_leadership()
		_camp(), gold >= leadership_cost())
	var start := _btn("Start wave", start_wave)
	camp.show()
	# Keep cursor on the same row after a purchase, so repeat buys are one press each.
	var target: Control = box.get_child(focus_i) if focus_i >= 0 and focus_i < box.get_child_count() else start
	if not target is Button:
		target = start
	target.grab_focus.call_deferred()


func _clear_box() -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()


func _label(t: String) -> void:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 24)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(l)


func _btn(t: String, f: Callable, enabled := true) -> Button:
	var b := Button.new()
	b.text = t
	b.disabled = not enabled
	b.custom_minimum_size = Vector2(520, 48)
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
	hud.add_theme_font_size_override("font_size", 22)
	hud.add_theme_color_override("font_outline_color", Color.BLACK)
	hud.add_theme_constant_override("outline_size", 6)
	layer.add_child(hud)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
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
	hud.text = "Wave %d/%d   Enemies %d   Gold %d   HP %d/%d   Army %d/%d\nOrder: %s   War cry: %s%s" % [
		wave, WAVES, enemies.size() + to_spawn.size(), gold, ceili(maxf(hero.hp, 0.0)), int(hero.s.hp),
		friends.size() - 1, leadership, ORDER_NAMES[order], cry, "\nPAUSED" if get_tree().paused and not over else ""]


func _draw() -> void:
	draw_rect(ARENA, Color(0.13, 0.15, 0.12))
	for x in range(100, int(ARENA.end.x), 100):  # ground grid, so movement is visible
		draw_line(Vector2(x, 0), Vector2(x, ARENA.end.y), Color(1, 1, 1, 0.04))
	for y in range(100, int(ARENA.end.y), 100):
		draw_line(Vector2(0, y), Vector2(ARENA.end.x, y), Color(1, 1, 1, 0.04))
	draw_rect(ARENA, Color(0.4, 0.4, 0.3), false, 4.0)
	for c in coins:
		draw_circle(c.pos, 5.0, Color.GOLD)
	if order == HOLD and not in_camp:
		draw_arc(anchor, 14.0, 0, TAU, 20, Color(1, 1, 1, 0.4), 2.0)


## Dev aid: godot --path . -- --shot=/some/prefix  saves camp and battle screenshots, then quits.
func _shots(prefix: String) -> void:
	await get_tree().create_timer(0.5).timeout
	get_viewport().get_texture().get_image().save_png(prefix + "_camp.png")
	recruit("hunter")
	recruit("squire")
	start_wave()
	await get_tree().create_timer(9.0).timeout
	get_viewport().get_texture().get_image().save_png(prefix + "_battle.png")
	get_tree().quit()


# ---------- autotest bot (no skill: follows coins, buys in fixed order) ----------

func _bot() -> void:
	bot_dir = Vector2.ZERO
	var bd := INF
	for c in coins:
		var d: float = hero.position.distance_squared_to(c.pos)
		if d < bd:
			bd = d
			bot_dir = hero.position.direction_to(c.pos)
	if cry_cd <= 0.0 and enemies.size() > 5:
		war_cry()


func _bot_camp() -> void:
	for k: String in Data.RECRUITS:
		while promote(k):
			pass
	var i := 0
	var fails := 0
	while fails < Data.RECRUITS.size():
		if friends.size() - 1 >= leadership and not buy_leadership():
			break
		fails = 0 if recruit(Data.RECRUITS[i % Data.RECRUITS.size()]) else fails + 1
		i += 1
	start_wave.call_deferred()
