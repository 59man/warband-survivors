extends RefCounted
## The playable battle: stepping, input to orders, modes, pause, hold markers, HUD, result. Needs the tree.
## press() and click() push events into the root viewport, the path a real key or click takes.

var tree: SceneTree
var vp: SubViewport # exact-size viewport with a working pointer: the headless root window has neither


func needs_tree() -> bool:
	return true


func setup() -> void:
	vp = SubViewport.new()
	vp.size = Vector2i(1280, 800)
	tree.root.add_child(vp)


func teardown() -> void:
	vp.free()


## `deploy`: leave the battle in its deployment (a person's side); otherwise it is started at once, as the older tests
## expect.
func start(preset: String, all_ai := false, deploy := false) -> Battle:
	var setup := Presets.make(preset, 1)
	if all_ai:
		for d in setup.sides:
			d.controller = "ai"
	var b: Battle = load("res://game/battle.tscn").instantiate()
	vp.add_child(b)
	b.start(setup)
	# phase D2 Task 9: groups start empty; these older tests were written for the class groups, so they get them here
	b.group_slots = { 1: "inf", 2: "rng", 3: "cav", 4: "all", 5: "mage", 6: "siege" }
	if not deploy:
		b._deploy_done()
	b.hud.refresh_bar()
	return b


## A skirmish played by the computer whose side 0 is struck dead, so it ends at the next step. Phase E Task 3: in ranks
## (only the front ranks strike) the skirmish's 20 humans hold the swarm past 900 s, where before they fell by 132 s.
func lost_skirmish() -> Battle:
	var b := start("skirmish", true)
	for u in b.sim.units:
		if u.side == 0:
			u.dead = true
	return b


func advance_seconds(b: Battle, seconds: float) -> void:
	for i in ceili(seconds / BattleSim.STEP):
		b._process(BattleSim.STEP)


func send(e: InputEvent) -> void:
	vp.push_input(e, true) # local coordinates: the position is already in viewport space


func press(key: Key, ctrl := false) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = key
		e.keycode = key
		e.ctrl_pressed = ctrl
		e.pressed = down
		send(e)


func pad(button: JoyButton) -> void:
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = button
		e.pressed = down
		send(e)


func click(pos: Vector2) -> void: # a button event only: the order must use the click's own position
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = pos
		e.pressed = down
		send(e)


func mouse(button: MouseButton, pos: Vector2, down: bool, shift := false) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.position = pos
	e.pressed = down
	e.shift_pressed = shift
	send(e)


func shift_click(pos: Vector2) -> void:
	mouse(MOUSE_BUTTON_LEFT, pos, true, true)
	mouse(MOUSE_BUTTON_LEFT, pos, false, true)


func right_click(pos: Vector2) -> void:
	mouse(MOUSE_BUTTON_RIGHT, pos, true)
	mouse(MOUSE_BUTTON_RIGHT, pos, false)


## Left button down at a, motion to b, up at b.
func drag(a: Vector2, to: Vector2) -> void:
	mouse(MOUSE_BUTTON_LEFT, a, true)
	var m := InputEventMouseMotion.new()
	m.position = to
	m.relative = to - a
	m.button_mask = MOUSE_BUTTON_MASK_LEFT
	send(m)
	mouse(MOUSE_BUTTON_LEFT, to, false)


func screen_of(b: Battle, u: SimUnit) -> Vector2:
	return b.camera.camera.unproject_position(
		Vector3(u.pos.x, b.view.ground_height_at(u.pos) + 1.0, u.pos.y)
	)


## The lowest-id living unit of class `cls` on side 0.
func first_of(b: Battle, cls: String) -> SimUnit:
	for u in b.sim.units:
		if u.side == 0 and not u.dead and u.cls == cls:
			return u
	return null


func pad_event(button: JoyButton, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = button
	e.pressed = down
	send(e)


## Hold a button for `seconds` of battle frames.
func pad_hold(b: Battle, button: JoyButton, seconds: float) -> void:
	pad_event(button, true)
	for i in ceili(seconds / BattleSim.STEP):
		b._process(BattleSim.STEP)
	pad_event(button, false)


func start_field(size: float) -> Battle:
	var b: Battle = load("res://game/battle.tscn").instantiate()
	vp.add_child(b)
	b.start(Presets.make("field", 1, size))
	b.group_slots = { 1: "inf", 2: "rng", 3: "cav", 4: "all", 5: "mage", 6: "siege" } # see start()
	b._deploy_done()
	return b


## Right button down at a, motion to `to`, up at `to` (the move left to do between the motion and the release).
func right_drag(a: Vector2, to: Vector2, between := Callable()) -> void:
	mouse(MOUSE_BUTTON_RIGHT, a, true)
	var m := InputEventMouseMotion.new()
	m.position = to
	m.relative = to - a
	m.button_mask = MOUSE_BUTTON_MASK_RIGHT
	send(m)
	if between.is_valid():
		between.call()
	mouse(MOUSE_BUTTON_RIGHT, to, false)


## The screen point of the ground at sim point `p`.
func screen_at(b: Battle, p: Vector2) -> Vector2:
	return b.camera.camera.unproject_position(Vector3(p.x, 0.0, p.y))

# ---------- brief tests ----------


func test_runs_to_a_result():
	var b := start("field", true) # phase E Task 3: was the skirmish, which runs past 900 s now (lost_skirmish); field ends at 187 s
	var got := [null] # second argument: every side computer-played
	b.finished.connect(
		func(r):
			got[0] = r,
	)
	while got[0] == null and b.sim.time < 400.0: # stops at the result: the time after it proves nothing
		advance_seconds(b, 5.0)
	T.ok(got[0] != null, "finished was emitted")


func test_hitch_does_not_explode(): # one frame reporting 3 seconds
	var b := start("skirmish")
	var t := b.sim.time
	b._process(3.0)
	T.near(b.sim.time - t, 5 * BattleSim.STEP, 0.0001, "exactly 5 steps")
	t = b.sim.time
	b._process(0.0)
	T.eq(b.sim.time, t, "the backlog is dropped, no catching up")


func test_key_selects_and_orders():
	var b := start("skirmish")
	press(KEY_3)
	press(KEY_F3)
	T.eq(b.sim.order_of(0, "cav"), BattleSim.Order.CHARGE, "cavalry charges")
	T.eq(b.sim.order_of(0, "inf"), BattleSim.Order.FOLLOW, "infantry untouched")


func test_right_click_holds_the_selection_only():
	var b := start("skirmish")
	press(KEY_1)
	right_click(Vector2(900, 250))
	T.eq(b.sim.order_of(0, "inf"), BattleSim.Order.HOLD, "infantry holds")
	T.eq(b.sim.order_of(0, "rng"), BattleSim.Order.FOLLOW, "ranged untouched")
	T.ok(b.sim.anchor_of(0, "inf").distance_to(b.camera.ground_point(Vector2(900, 250))) < 0.5, "at the click")


func test_left_click_gives_no_hold():
	var b := start("skirmish")
	press(KEY_1)
	click(Vector2(900, 250))
	T.eq(b.sim.order_of(0, "inf"), BattleSim.Order.FOLLOW, "left click selects, never holds")


func test_no_hero_starts_in_command_mode():
	T.eq(start("mirror").mode, "command", "no hero to steer")


func test_pause_stops_the_sim():
	var b := start("skirmish")
	press(KEY_ESCAPE)
	var t := b.sim.time
	b._process(0.5)
	T.eq(b.sim.time, t, "paused")

# ---------- more ----------


func test_a_battle_starts_in_command_mode():
	T.eq(start("skirmish").mode, "command", "hero or not: Tab takes the hero")


func test_tab_switches_modes_and_hero_death_forces_command():
	var b := start("skirmish")
	press(KEY_TAB)
	T.eq(b.mode, "captain", "tab to captain")
	press(KEY_TAB)
	T.eq(b.mode, "command", "tab back to command")
	press(KEY_TAB)
	b.sim.sides[0].hero.dead = true
	b._process(0.01)
	T.eq(b.mode, "command", "hero died")
	press(KEY_TAB)
	T.eq(b.mode, "command", "no captain without a hero")


func test_watched_battle_ignores_orders():
	var b := start("mirror")
	press(KEY_F3)
	click(Vector2(600, 300))
	for i in b.sim.sides.size():
		for g in GameData.GROUPS:
			if b.sim.group_count(i, g) > 0:
				T.eq(b.sim.order_of(i, g), BattleSim.Order.FOLLOW, "no order given")
	T.ok(b.hud.status_text().contains("Watching"), "HUD says watching")


func test_halt_follow_and_default_selection_is_all():
	var b := start("skirmish")
	var groups := GameData.GROUPS.filter(
		func(g: String) -> bool:
			return b.sim.group_count(0, g) > 0,
	)
	T.eq(groups, ["inf", "rng", "cav"], "the skirmish has the old three")
	press(KEY_F4)
	for g in groups:
		T.eq(b.sim.order_of(0, g), BattleSim.Order.HOLD, "halted " + g)
	press(KEY_F2)
	for g in groups:
		T.eq(b.sim.order_of(0, g), BattleSim.Order.FOLLOW, "following " + g)


func test_hold_markers_follow_the_orders():
	var b := start("skirmish")
	press(KEY_1)
	right_click(Vector2(900, 250))
	b._process(0.01)
	var shown := b.view.hold_markers(0).filter(
		func(m: MeshInstance3D) -> bool:
			return m.visible,
	)
	T.eq(shown.size(), 1, "one marker, for the held group only")
	var a := b.sim.anchor_of(0, "inf")
	T.near(
		Vector2(shown[0].position.x, shown[0].position.z).distance_to(a),
		0.0,
		0.01,
		"at its anchor",
	)
	press(KEY_F2)
	b._process(0.01)
	T.ok(not shown[0].visible, "marker cleared when it follows again")


func test_pause_toggles_and_shows_help():
	var b := start("skirmish")
	press(KEY_ESCAPE)
	T.ok(b.paused and b.hud.help_visible(), "paused with help")
	press(KEY_ESCAPE)
	T.ok(not b.paused and not b.hud.help_visible(), "resumed")


func test_orders_while_paused_are_ignored():
	var b := start("skirmish")
	press(KEY_ESCAPE)
	press(KEY_3)
	press(KEY_F3)
	T.eq(b.sim.order_of(0, "cav"), BattleSim.Order.FOLLOW, "paused")


func test_gamepad_hold_at_crosshair():
	var b := start("skirmish")
	pad(JOY_BUTTON_DPAD_LEFT)
	pad(JOY_BUTTON_RIGHT_SHOULDER)
	T.eq(b.sim.order_of(0, "inf"), BattleSim.Order.HOLD, "RB holds")
	T.ok(b.sim.anchor_of(0, "inf").distance_to(b.camera.centre_point()) < 0.5, "at the screen centre")


func test_ability_key():
	var b := start("skirmish")
	press(KEY_G)
	T.ok(b.sim.ability_wait(0, 0) > 0.0, "war cry used")
	var c := start("skirmish")
	press(KEY_SPACE)
	T.eq(c.sim.ability_wait(0, 0), 0.0, "Space is the range overlay now, not the war cry")


func test_hud_status_and_menu_text():
	Settings.show_fps = true # off by default (BUG-56)
	var b := start("skirmish")
	b._process(0.1)
	var s: String = b.hud.status_text()
	Settings.show_fps = false
	for want in ["Captain", "FPS", GameData.FACTIONS.humans.name, GameData.FACTIONS.dead.name]:
		T.ok(s.contains(want), "status has " + want)
	b.hud.refresh(1.0)
	var tips := ""
	for c in b.hud.bar.plates():
		tips += c.tooltip_text + "\n"
	for want in ["Follow", "Charge", "Halt"]:
		T.ok(tips.contains(want), "command bar names " + want)


func test_help_text_has_terrain_and_metres():
	var h: String = BattleHud.help_text()
	for k in GameData.TERRAIN:
		T.ok(h.contains(GameData.TERRAIN[k].desc), "terrain rule " + k)
	T.ok(h.contains(" m") and not h.contains(" px"), "metres, not pixels")


func test_result_panel_after_finish():
	var b := lost_skirmish()
	advance_seconds(b, 400.0)
	T.ok(b.hud.result_visible(), "result panel shown")
	var t := b.sim.time
	b._process(1.0)
	T.eq(b.sim.time, t, "sim stops after the end")


## Note 31, through the real path: the sim ends, the view makes the winners cheer, the standard unrolls, a click skips it.
func test_the_end_of_a_battle_cheers_unrolls_the_standard_and_a_click_skips_it():
	var b := start("mirror", true) # both armies on the field from the start (a skirmish's foe comes in waves)
	for u in b.sim.units:
		if u.side == 0:
			u.dead = true
	b.human = 0 # the side struck dead is a person's
	advance_seconds(b, 1.0)
	T.ok(b.over, "battle is over")
	var renderer: UnitRenderer = b.view.renderer
	T.eq(renderer.cheering(), 1, "the winners")
	var dressed := 0
	for g in renderer._groups.values():
		var tex: Texture2D = g.node.material_override.get_shader_parameter("clip_tex")
		T.eq(tex == renderer.cheer_texture(g.arm), g.side == 1, "%d %s" % [g.side, g.arm])
		dressed += 1 if g.side == 1 else 0
	T.ok(dressed > 0, "somebody cheers")
	var banner := b.hud.end_banner
	T.ok(banner != null and not banner.won, "the standard of the side that lost")
	if banner == null:
		return
	T.eq(banner.word.text, "DEFEAT", "the word")
	T.ok(Battle.last_result != null, "the hand-over does not wait for the standard")
	T.eq(b.hud._result.modulate.a, 0.0, "the losses come after it")
	b._leave_ok_at = 0
	click(Vector2(200, 200))
	T.ok(not b.left, "the click only skips")
	T.eq(b.hud._result.modulate.a, 1.0, "the losses")
	T.ok(b.hud._result_back.has_focus(), "the button is ready")


func test_start_menu_lists_presets_and_starts():
	var q: Control = load("res://game/quick_battle.tscn").instantiate()
	vp.add_child(q)
	T.eq(q.preset_names(), Presets.names(), "all presets listed")
	T.ok(q.seed_value >= 0, "seed shown")
	var before: int = q.seed_value
	press(KEY_R)
	T.ok(q.seed_value != before, "R rerolls")


func trigger(axis: JoyAxis, value: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = value
	send(e)


func test_trigger_orders_once_per_pull():
	var b := start("skirmish")
	trigger(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	T.eq(b.sim.order_of(0, "cav"), BattleSim.Order.CHARGE, "R2 pulled: charge")
	b.sim.give_order(0, "all", BattleSim.Order.FOLLOW)
	trigger(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	T.eq(b.sim.order_of(0, "cav"), BattleSim.Order.FOLLOW, "still held: no second order")
	trigger(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	T.eq(b.sim.order_of(0, "cav"), BattleSim.Order.FOLLOW, "released: no order")
	trigger(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	T.eq(b.sim.order_of(0, "cav"), BattleSim.Order.CHARGE, "pulled again: charge again")


func test_enter_and_a_never_leave_a_paused_battle():
	var b := start("skirmish")
	b._leave_ok_at = 0
	for i in 2:
		press(KEY_ESCAPE)
		T.ok(b.paused, "paused")
		b._leave_ok_at = 0 # past the lock
		if i == 0:
			press(KEY_ENTER) # the focused button is Continue: it resumes
		else:
			pad(JOY_BUTTON_A)
		T.ok(not b.left, "Enter / A do not leave")
		T.ok(not b.paused, "they press the focused Continue button")
	T.ok(
		not InputMap.event_is_action(_key_event(KEY_ENTER), &"leave"),
		"Enter is not bound to leave",
	)
	T.ok(not InputMap.event_is_action(_key_event(KEY_KP_ENTER), &"leave"), "nor the keypad Enter")


func test_b_resumes_a_paused_battle_and_never_leaves():
	var b := start("skirmish")
	press(KEY_ESCAPE)
	b._leave_ok_at = 0
	pad(JOY_BUTTON_B)
	T.ok(not b.left, "B does not leave")
	T.ok(not b.paused, "B closes the pause panel")


func test_the_leave_button_leaves_a_paused_battle():
	var b := start("skirmish")
	press(KEY_ESCAPE)
	b._leave_ok_at = 0
	var leave: Button = null
	for btn in b.hud._help.get_meta("box").get_child(-1).get_children():
		if btn is Button and (btn as Button).text.begins_with("Leave"):
			leave = btn
	T.ok(leave != null, "the pause row has a Leave button")
	leave.grab_focus()
	press(KEY_ENTER) # Enter presses the focused Leave button, which asks first
	T.ok(b.hud._leave_ask.is_open and not b.left, "Leave asks before it leaves")
	b.hud._leave_ask.yes.pressed.emit()
	T.ok(b.left, "Enter on the focused Leave button, then Yes, leaves")


func test_a_right_after_the_result_does_not_leave():
	var b := lost_skirmish()
	var steps := 0
	while not b.over and steps < 400 * 30: # stop at the result: the lock runs on the real clock from there
		b._process(BattleSim.STEP)
		steps += 1
	T.ok(b.over, "battle is over")
	pad(JOY_BUTTON_B)
	press(KEY_ESCAPE)
	T.ok(not b.left, "nothing leaves within the lock")
	b._leave_ok_at = 0
	pad(JOY_BUTTON_A) # A presses the focused Back button, which leaves: the button is the way out
	T.ok(b.left, "the focused Back button leaves")


func test_esc_and_b_leave_the_result_but_enter_off_the_button_does_not():
	for key in [KEY_ESCAPE, -1]:
		var b := lost_skirmish()
		advance_seconds(b, 400.0)
		if b.hud.end_banner != null:
			b.hud.end_banner.skip()
		b._leave_ok_at = 0
		b.hud._result_back.release_focus()
		press(KEY_ENTER)
		T.ok(not b.left, "Enter with nothing focused does not leave")
		if key == KEY_ESCAPE:
			press(KEY_ESCAPE)
		else:
			pad(JOY_BUTTON_B)
		T.ok(b.left, "Esc / B leave the result")


func _key_event(key: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = key
	e.keycode = key
	e.pressed = true
	return e


func test_a_draw_ends_the_battle():
	var b := start("mirror")
	for u in b.sim.units:
		u.dead = true
	var got := [null]
	b.finished.connect(
		func(r):
			got[0] = r,
	)
	b._process(BattleSim.STEP)
	T.ok(b.over and got[0] != null, "finished on a draw")
	T.eq(got[0].winner, -1, "nobody won")
	T.ok(b.hud.result_visible(), "result shown")


func test_help_text_chain_comes_from_the_counter_table():
	var h: String = BattleHud.help_text()
	T.ok(h.contains("Infantry beats Cavalry beats Ranged beats Infantry"), "counter chain")
	T.ok(h.contains("nearest foe") and h.contains("prefers ranged"), "wording")
	T.ok(h.contains("Enter never goes back"), "Enter is only the focused button")
	T.ok(h.contains("Leave button"), "the leave button is named")

# ---------- selecting troops (phase 1, Task 6) ----------


func test_click_selects_the_band_under_the_pointer():
	var b := start("skirmish")
	var u: SimUnit = b.sim.alive(0)[1]
	click(screen_of(b, u))
	T.eq(b.selection, b.sim.band_ids(0, u.id), "its band")
	T.eq(b.selected_group, "", "no group after a pick")


func test_shift_click_adds():
	var b := start("skirmish")
	press(KEY_1)
	var a := first_of(b, "rng")
	shift_click(screen_of(b, a))
	T.eq(b.selection.size(), b.sim.group_count(0, "inf") + b.sim.band_ids(0, a.id).size(), "both")


func test_drag_box_selects_own_units_only():
	var b := start_field(0.25)
	drag(Vector2(2, 2), Vector2(1278, 798))
	T.ok(b.selection.size() > 0, "some")
	for id in b.selection:
		T.eq(b.sim.units[id].side, 0, "own only")
	T.ok(not b.selection.has(b.sim.sides[0].hero.id), "never the hero")


func test_tiny_drag_is_a_click():
	var b := start("skirmish")
	var u: SimUnit = b.sim.alive(0)[1]
	var p := screen_of(b, u)
	drag(p, p + Vector2(3, 2))
	T.eq(b.selection, b.sim.band_ids(0, u.id), "treated as a click")


## Band ids of side 0's infantry, each once, in id order (phase E: a band is a regiment).
func inf_bands(b) -> Array[int]:
	var out: Array[int] = []
	for id in b.sim.group_ids(0, "inf"):
		if not b.sim.units[id].band in out:
			out.append(b.sim.units[id].band)
	return out


func test_orders_go_to_a_box_selection():
	var b := start("skirmish")
	var inf := first_of(b, "inf")
	var p := screen_of(b, inf)
	drag(p - Vector2(40, 40), p + Vector2(40, 40))
	T.ok(b.selection.size() > 0, "the box picks men")
	var boxed := { } # phase E Task 2: an order reaches the whole regiments (bands) of the box, no band is split
	for id in b.selection:
		boxed[b.sim.units[id].band] = true
	for u in b.sim.alive(0): # phase E Task 8: the box takes whole regiments
		if u.band != -1 and boxed.has(u.band) and u != b.sim.sides[0].hero:
			T.ok(b.selection.has(u.id), "every man of a boxed regiment is selected")
	press(KEY_F3)
	for u in b.sim.alive(0):
		if u.band == -1:
			continue
		var o: int = b.sim.sides[0].bands[u.band].order
		if boxed.has(u.band):
			T.eq(o, BattleSim.Order.CHARGE, "the box's regiments charge, all of them")
		else:
			T.eq(o, BattleSim.Order.FOLLOW, "the others are untouched")


func test_click_on_empty_ground_clears():
	var b := start("skirmish")
	await tree.process_frame # the command bar's rows are sorted a frame later: before that its plates sit in this corner
	press(KEY_1)
	T.ok(b.selection.size() > 0, "selected")
	click(Vector2(2, 2))
	T.eq(b.selection.size(), 0, "cleared")
	press(KEY_F3)
	T.eq(b.sim.order_of(0, "inf"), BattleSim.Order.FOLLOW, "an order to nobody changes nothing")


func test_shift_click_on_empty_ground_keeps_the_selection():
	var b := start("skirmish")
	await tree.process_frame # the command bar is sorted a frame later (test_click_on_empty_ground_clears)
	press(KEY_1)
	shift_click(Vector2(2, 2))
	T.eq(b.selection.size(), b.sim.group_count(0, "inf"), "kept")


func test_selection_ignores_dead_units():
	var b := start("skirmish")
	press(KEY_1)
	var n := b.selection.size()
	b.sim.units[b.selection[0]].dead = true
	b._process(0.3)
	T.eq(b.selection.size(), n - 1, "dead one dropped")
	b._slow_tick()
	T.eq(b.hud.bar.men_in(1), n - 1, "the cards count the living")


func test_pad_x_selects_at_the_crosshair():
	var b := start("skirmish")
	var a := first_of(b, "rng")
	b.camera.focus = a.pos
	pad(JOY_BUTTON_X)
	T.eq(b.selection, b.sim.band_ids(0, a.id), "the archers' band")


func test_pad_y_adds_and_b_clears():
	var b := start("skirmish")
	press(KEY_1)
	var a := first_of(b, "rng")
	b.camera.focus = a.pos
	pad(JOY_BUTTON_Y)
	T.eq(b.selection.size(), b.sim.group_count(0, "inf") + b.sim.band_ids(0, a.id).size(), "Y adds")
	pad(JOY_BUTTON_B)
	T.eq(b.selection.size(), 0, "B clears")
	T.ok(not b.left, "and does not leave")


func test_pad_b_while_paused_resumes_and_keeps_the_selection():
	var b := start("skirmish")
	press(KEY_1)
	press(KEY_ESCAPE)
	b._leave_ok_at = 0
	pad(JOY_BUTTON_B)
	T.ok(not b.paused and not b.left and b.selection.size() > 0, "resumes, selection untouched")


func test_pad_hold_x_draws_a_box():
	var b := start("skirmish")
	press(KEY_TAB) # command mode: the camera stays where it is put
	var a := first_of(b, "inf")
	b.camera.focus = a.pos - Vector2(10, 10)
	var start_focus := b.camera.focus
	pad_event(JOY_BUTTON_X, true)
	for i in 14: # 0.47 s
		if i >= 3:
			b.camera.focus = b.camera.focus + Vector2(20, 20) / 11.0
		b._process(BattleSim.STEP)
	T.ok(b.hud.box_visible(), "box drawn while X is held")
	pad_event(JOY_BUTTON_X, false)
	T.ok(not b.hud.box_visible(), "hidden after release")
	T.ok(b.selection.size() > 0, "some selected")
	T.ok(b.selection.has(a.id), "the unit in the middle")
	for id in b.selection:
		T.eq(b.sim.units[id].side, 0, "own only")
	T.ok(b.camera.focus.distance_to(start_focus) > 10.0, "the camera moved")


func test_pad_tap_x_is_not_a_box():
	var b := start("skirmish")
	var a := first_of(b, "rng")
	b.camera.focus = a.pos
	pad_hold(b, JOY_BUTTON_X, 0.1)
	T.eq(b.selection, b.sim.band_ids(0, a.id), "a tap picks")
	T.ok(not b.hud.box_visible(), "no box")


func test_group_names_come_from_data():
	var b := start("skirmish")
	b._slow_tick()
	var hud_script: GDScript = load("res://ui/battle_hud.gd")
	T.ok(not hud_script.get_script_constant_map().has("GROUP_NAMES"), "the HUD keeps no copy")


func test_the_selected_group_card_is_gold():
	var b := start("skirmish")
	press(KEY_1)
	b._process(0.3)
	b._slow_tick()
	var cards := b.hud.bar.regiment_cards()
	T.ok(cards.any(func(c: UnitCard) -> bool: return c.group_number == 1 and c.selected), "group 1 gold")
	T.ok(not cards.any(func(c: UnitCard) -> bool: return c.group_number == 2 and c.selected), "group 2 not")


func test_help_text_has_the_selection_controls():
	var h: String = BattleHud.help_text()
	T.ok(h.contains("right click") and not h.contains("F1 or left click"), "right click holds")
	T.ok(h.contains("drag") and h.contains("Shift") and h.contains("hold X"), "selection controls")

# ---------- own control groups (Ctrl + number saves, number selects) ----------


func _three_units(b: Battle) -> Array[int]:
	var ids: Array[int] = []
	for u in b.sim.units:
		if u.side == 0 and not u.dead and u.cls == "inf" and ids.size() < 3:
			ids.append(u.id)
	return ids


func test_ctrl_number_saves_and_number_selects():
	var b := start("skirmish")
	var ids := _three_units(b)
	b.select_units(ids)
	press(KEY_5, true)
	b.select_units([] as Array[int])
	T.eq(b.selection.size(), 0, "nothing selected")
	press(KEY_5)
	T.eq(b.selection, ids, "group 5 is the saved three")
	T.eq(b.selected_group, "", "a saved group is a list of units, not a class group")


func test_ctrl_number_does_not_also_select_the_class_group():
	var b := start("skirmish")
	var ids := _three_units(b)
	b.select_units(ids)
	press(KEY_1, true) # overwrites slot 1 (infantry)
	T.eq(b.selection, ids, "the selection stands")
	b.select_units([] as Array[int])
	press(KEY_1)
	T.eq(b.selection, ids, "1 now selects the saved three, not all infantry")


func test_a_dead_unit_drops_out_of_a_group():
	var b := start("skirmish")
	var ids := _three_units(b)
	b.select_units(ids)
	press(KEY_6, true)
	b.sim.units[ids[0]].dead = true
	press(KEY_6)
	T.eq(b.selection, [ids[1], ids[2]], "two left")
	b.sim.units[ids[1]].dead = true
	b.sim.units[ids[2]].dead = true
	var before := b.selection.duplicate()
	press(KEY_6)
	T.eq(b.selection, before, "an all-dead group leaves the selection alone (BUG-48)")


func test_an_unsaved_group_leaves_the_selection():
	var b := start("skirmish")
	press(KEY_1)
	var n := b.selection.size()
	press(KEY_9)
	T.eq(b.selection.size(), n, "group 9 was never saved")


func test_groups_work_while_deploying():
	var b := start("field", false, true)
	var ids := _three_units(b)
	b.select_units(ids)
	press(KEY_7, true)
	b.select_units([] as Array[int])
	press(KEY_7)
	T.eq(b.selection, ids, "saved and selected in deployment")
	T.ok(b.deploying, "still deploying")


func test_groups_ignore_keys_while_paused():
	var b := start("skirmish")
	b.select_units(_three_units(b))
	press(KEY_ESCAPE)
	press(KEY_8, true)
	press(KEY_ESCAPE)
	b.select_units([] as Array[int])
	press(KEY_8)
	T.eq(b.selection.size(), 0, "the paused Ctrl+8 saved nothing")


func test_pressing_a_group_twice_moves_the_camera_to_it():
	var b := start("skirmish")
	var ids := _three_units(b)
	b.select_units(ids)
	press(KEY_5, true)
	var mid := Vector2.ZERO
	for id in ids:
		mid += b.sim.units[id].pos / ids.size()
	b.camera.focus = mid + Vector2(30, 0)
	var away: Vector2 = b.camera.focus
	press(KEY_5)
	T.eq(b.camera.focus, away, "the first press only selects")
	press(KEY_5)
	T.ok(b.camera.focus.distance_to(mid) < 0.5, "the second press centres on the group")


func test_hud_shows_filled_groups_as_numbered_slots():
	var b := start("skirmish")
	b._slow_tick()
	T.ok(not b.hud.bar.regiment_cards().any(func(c: UnitCard) -> bool: return c.group_number == 5), "no group 5 yet")
	b.select_units(_three_units(b))
	press(KEY_5, true)
	b._slow_tick()
	var five := b.hud.bar.regiment_cards().filter(func(c: UnitCard) -> bool: return c.group_number == 5)
	T.ok(not five.is_empty(), "group 5 has a badge")
	T.ok(b.hud.bar.men_in(5) >= 3, "on the regiment of its three units")


func test_the_new_keys_clash_with_no_other_action():
	Controls.ensure()
	for i in 9:
		T.ok(
			InputMap.has_action(Controls.SELECT[i]) and InputMap.has_action(Controls.GROUP_SET[i]),
			"slot %d" % [i + 1],
		)
	for i in range(4, 9): # 5..9: no pad button
		T.eq(
			InputMap.action_get_events(Controls.SELECT[i]).size(),
			1,
			"select %d is the key only" % [i + 1],
		)
	for a in InputMap.get_actions():
		if a.begins_with("select_") or a.begins_with("group_set_") or a.begins_with("ui_"):
			continue
		for e in InputMap.action_get_events(a):
			if e is InputEventKey:
				T.ok(
					not (e.physical_keycode >= KEY_1 and e.physical_keycode <= KEY_9),
					"%s does not use a digit" % a,
				)

# ---------- deployment and right-drag lines ----------


func test_a_person_s_battle_starts_in_deployment():
	var b := start("field", false, true)
	T.ok(b.deploying, "field with a person: deploying")
	T.ok(b.view.deploy_zone_visible(), "the zone is drawn")
	T.ok(b.hud.deploy_visible(), "the Start button is shown")
	for i in 60:
		b._process(BattleSim.STEP)
	T.eq(b.sim.time, 0.0, "the sim waits")
	b.audio.tick(0.1)
	T.eq(
		b.audio.loop_volume_db(),
		BattleAudio.LOOP_SILENT_DB,
		"the battle bed is silent in deployment",
	)
	var w := start("skirmish", false, true)
	T.ok(w.deploying, "every battle with a person deploys")


func test_the_camera_pans_in_deployment_with_a_hero():
	var b := start("field", false, true)
	T.ok(b._hero() != null, "the person's side has its Captain")
	var at: Vector2 = b.camera.focus
	Input.action_press(&"move_right")
	for i in 30:
		b._process(BattleSim.STEP)
	Input.action_release(&"move_right")
	T.ok(
		b.camera.focus.distance_to(at) > 1.0,
		"the camera moved in deployment (it followed a Captain who cannot walk)",
	)
	b.hud.deploy_start_button().pressed.emit()
	T.eq(b.mode, "command", "after Start the camera stays where the person put it")


func test_a_battle_without_a_person_never_deploys():
	var b := start("field", true, true)
	T.ok(
		not b.deploying and not b.view.deploy_zone_visible() and not b.hud.deploy_visible(),
		"no deployment",
	)
	b._process(BattleSim.STEP)
	T.ok(b.sim.time > 0.0, "it steps at once")


func test_start_ends_deployment_and_the_sim_steps():
	var b := start("field", false, true)
	b.hud.deploy_start_button().pressed.emit()
	T.ok(not b.deploying, "not deploying")
	T.ok(not b.view.deploy_zone_visible() and not b.hud.deploy_visible(), "zone and panel gone")
	for i in 10:
		b._process(BattleSim.STEP)
	T.ok(b.sim.time > 0.0, "the sim steps")
	for i in 5: # the bed fades in over BattleAudio.LOOP_FADE
		b.audio.tick(0.1)
	T.ok(
		b.audio.loop_volume_db() >= BattleAudio.LOOP_FLOOR_DB - 0.01,
		"the battle bed plays once it runs",
	)


func test_right_drag_in_deployment_places_the_selection_along_the_line():
	var b := start("field", false, true)
	var at: Vector2 = b.sim.sides[0].start
	var pa := screen_at(b, at + Vector2(0, -20))
	var pb := screen_at(b, at + Vector2(0, 20))
	var ga: Vector2 = b.camera.ground_point(pa)
	var gb: Vector2 = b.camera.ground_point(pb)
	var seen := [false]
	right_drag(
		pa,
		pb,
		func():
			seen[0] = b.view.drag_line_visible(),
	)
	T.ok(seen[0], "a ghost line while dragging")
	T.ok(not b.view.drag_line_visible(), "gone after the release")
	T.eq(b.sim.time, 0.0, "still before the first step")
	# phase E Task 2: the infantry's regiments stand side by side along the line, their files together as wide as it
	var files := 0
	var regs := 0
	for bid: int in inf_bands(b):
		var band: Dictionary = b.sim.sides[0].bands[bid]
		files += band.width
		regs += 1
		T.ok(band.point.distance_to((ga + gb) / 2.0) < 0.01, "centred on the line")
		T.ok(absf(band.facing.x) > 0.9, "facing across the line, east or west")
	var want := floori(ga.distance_to(gb) / BattleSim.SPACING)
	T.ok(absi(files + roundi((regs - 1) * GameData.BAND_GAP / GameData.FORMATION_FILE) - want) <= regs, "as wide as the line: %d files, %d regiments, want %d" % [files, regs, want])
	var near := 0
	var inf := b.sim.group_ids(0, "inf") # the cavalry stands beside the ranks, outside the span
	for id in inf:
		if absf(b.sim.units[id].pos.y - (ga.y + gb.y) / 2.0) <= ga.distance_to(gb) / 2.0 + 1.0:
			near += 1
	T.eq(near, inf.size(), "every infantryman stands inside the line's span")


func test_a_right_release_the_battle_never_saw_ends_the_drag():
	var b := start("field", false, true)
	var at: Vector2 = b.sim.sides[0].start
	var pa := screen_at(b, at + Vector2(0, -20))
	var pb := screen_at(b, at + Vector2(0, 20))
	var m := InputEventMouseMotion.new()
	mouse(MOUSE_BUTTON_RIGHT, pa, true)
	m.position = pb
	m.relative = pb - pa
	m.button_mask = MOUSE_BUTTON_MASK_RIGHT
	send(m)
	T.ok(b.view.drag_line_visible(), "a ghost line while the button is down")
	var n := InputEventMouseMotion.new() # the release went to a HUD panel; the next motion says no button is held
	n.position = pb + Vector2(5, 0)
	n.relative = Vector2(5, 0)
	send(n)
	T.ok(not b.view.drag_line_visible(), "the ghost line is gone")
	T.ok(not b._right_down, "the drag ended")


func test_the_camera_starts_behind_the_army_looking_at_the_enemy():
	var b := start("field", false, true)
	var mine: Vector2 = b.sim.sides[0].start
	var theirs: Vector2 = b.sim.sides[1].start
	var fwd := Vector2.UP.rotated(-b.camera.yaw)
	T.ok(
		fwd.dot(mine.direction_to(theirs)) > 0.99,
		"forward on screen is towards the enemy: %s" % fwd,
	)


func test_right_click_in_deployment_places_a_block():
	var b := start("field", false, true)
	press(KEY_1)
	var p := screen_at(b, b.sim.sides[0].start + Vector2(0, 10))
	right_click(p)
	var u: SimUnit = first_of(b, "inf")
	var band: Dictionary = b.sim.sides[0].bands[u.band]
	T.eq(band.width, Formations.rank_width(b.sim.band_ids(0, u.id).size()), "a point: each regiment keeps its width") # phase E Task 2
	T.ok(band.point.distance_to(b.camera.ground_point(p)) < 0.01, "at the click")


func test_no_orders_while_deploying():
	var b := start("field", false, true)
	var before := b.sim.order_of(0, "inf")
	press(KEY_3)
	press(KEY_F3)
	T.eq(b.sim.order_of(0, "cav"), before, "F3 does nothing in deployment")
	T.ok(b.deploying, "still deploying")


func test_right_drag_in_battle_holds_along_the_line():
	var b := start("field")
	press(KEY_1)
	var at: Vector2 = b.camera.focus
	var pa := screen_at(b, at + Vector2(-15, 0))
	var pb := screen_at(b, at + Vector2(15, 0))
	var ga: Vector2 = b.camera.ground_point(pa)
	var gb: Vector2 = b.camera.ground_point(pb)
	right_drag(pa, pb)
	T.eq(b.sim.order_of(0, "inf"), BattleSim.Order.HOLD, "holds")
	var files := 0 # phase E Task 2: the regiments side by side, their files together the dragged width
	var regs := 0
	for bid: int in inf_bands(b):
		var band: Dictionary = b.sim.sides[0].bands[bid]
		files += band.width
		regs += 1
		T.ok(absf(band.point.y - ga.y) < 0.5 and band.point.x > ga.x and band.point.x < gb.x, "on the line (Task 8: a share each)")
		T.ok(absf(band.goal_facing.y) > 0.9, "facing across a line along x")
	var want := floori(ga.distance_to(gb) / BattleSim.SPACING)
	T.ok(files <= want and files >= want - regs, "the dragged width: %d files, %d regiments, want %d" % [files, regs, want])


func test_a_tiny_right_drag_is_a_click_in_battle():
	var b := start("skirmish")
	press(KEY_1)
	var p := Vector2(900, 250)
	right_drag(p, p + Vector2(3, 0))
	var u: SimUnit = first_of(b, "inf")
	var band: Dictionary = b.sim.sides[0].bands[u.band]
	T.eq(band.width, Formations.rank_width(b.sim.band_ids(0, u.id).size()), "a plain hold at the point: its own width") # phase E Task 2
	T.ok(band.point.distance_to(b.camera.ground_point(p)) < 0.5, "at the press")


func test_placed_units_are_drawn_at_once():
	var b := start("field", false, true)
	b._process(BattleSim.STEP) # the renderer makes its nodes
	var u: SimUnit = first_of(b, "inf")
	var p := screen_at(b, b.sim.sides[0].start + Vector2(0, 30))
	right_click(p) # nothing selected yet: the default selection is all
	b._process(BattleSim.STEP)
	T.eq(b.sim.time, 0.0, "no step yet")
	var n: Vector3 = b.view.renderer.drawn_at(u.id)
	T.ok(n != Vector3.INF, "drawn")
	T.ok(
		Vector2(n.x, n.z).distance_to(u.pos) < 0.05,
		"at its placed spot, not where it started",
	)

# ---------- Task 12: hold Space to see ranges ----------


func hold(key: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = key
	e.keycode = key
	e.pressed = down
	send(e)


func rings_of(b: Battle, kind: String) -> Array:
	return b.range_rings().filter(
		func(r: Dictionary) -> bool:
			return r.kind == kind,
	)


func test_space_held_shows_the_rings_and_release_hides_them():
	var b := start("skirmish")
	T.ok(not b.view.rings_visible(), "hidden by default")
	hold(KEY_SPACE, true)
	T.ok(b.ranges_held and b.view.rings_visible(), "shown while held")
	T.ok(b.view.ring_count() > 0, "with rings")
	hold(KEY_SPACE, false)
	T.ok(not b.ranges_held and not b.view.rings_visible(), "hidden on release")


func test_one_own_ring_per_ranged_band_at_its_reach():
	var b := start("skirmish")
	var bands := { }
	for u in b.sim.units:
		if u.side == 0 and not u.dead and u.ranged and u.cls != "hero":
			bands[u.band] = u.reach
	T.ok(bands.size() > 0, "the skirmish has ranged bands")
	var own := rings_of(b, "own")
	T.eq(own.size(), bands.size(), "one own ring per ranged band")
	var reaches := bands.values()
	for r in own:
		T.ok(reaches.has(r.r), "ring radius %.1f is a unit's reach" % r.r)


func test_a_melee_selection_gets_no_reach_ring():
	var b := start("skirmish")
	b.select_group("inf")
	T.eq(rings_of(b, "own").size(), 0, "infantry has no range")
	b.select_group("rng")
	T.ok(rings_of(b, "own").size() > 0, "ranged selection has rings")


func test_the_foes_ranged_reach_is_shown_apart_and_the_hero_aura_too():
	var b := start("field")
	var foes := rings_of(b, "foe")
	T.ok(foes.size() > 0, "enemy ranged bands get rings")
	for r in foes:
		T.ok(b.sim.units[r.unit].side != 0, "a foe ring belongs to another side")
	var aura := rings_of(b, "aura")
	T.eq(aura.size(), 1, "one war cry ring")
	T.eq(aura[0].r, GameData.MORALE.hero_aura_radius, "of the war cry radius")


func test_no_hero_no_aura():
	var b := start("skirmish")
	b.sim.sides[0].hero.dead = true
	T.eq(rings_of(b, "aura").size(), 0, "dead Captain, no ring")


func test_siege_towers_show_their_reach():
	var b := start("siege")
	var towers := b.sim.towers.size()
	T.ok(towers > 0, "the siege has towers")
	var foe := rings_of(b, "foe").filter(
		func(r: Dictionary) -> bool:
			return b.sim.units[r.unit].structure,
	)
	T.eq(foe.size(), towers, "a ring per tower, the enemy's for the besieger")
	T.eq(foe[0].r, GameData.UNITS.tower.reach, "at the tower's reach")
	var d := start("defence")
	var own := rings_of(d, "own").filter(
		func(r: Dictionary) -> bool:
			return d.sim.units[r.unit].structure,
	)
	T.eq(own.size(), d.sim.towers.size(), "the defender's towers are its own")


func test_space_works_in_deployment_and_does_not_press_start():
	var b := start("field", false, true)
	hold(KEY_SPACE, true)
	T.ok(b.deploying, "Space did not press Start")
	T.ok(b.view.rings_visible(), "rings in deployment")
	hold(KEY_SPACE, false)
	T.ok(b.deploying and not b.view.rings_visible(), "gone on release")


func test_pause_and_the_end_hide_the_rings():
	var b := start("skirmish")
	hold(KEY_SPACE, true)
	b.set_paused(true)
	T.ok(not b.view.rings_visible(), "paused: hidden")
	hold(KEY_SPACE, false)
	b.set_paused(false)
	T.ok(not b.ranges_held, "release while paused is not lost")


func test_rings_follow_the_units_on_the_slow_tick():
	var b := start("field")
	hold(KEY_SPACE, true)
	var before: Vector2 = rings_of(b, "own")[0].pos
	b.select_group("all")
	b.order(BattleSim.Order.CHARGE)
	advance_seconds(b, 5.0)
	T.ok(
		b.view.rings_visible() and rings_of(b, "own")[0].pos != before,
		"the ring moved with its band",
	)
	hold(KEY_SPACE, false)


func test_rings_have_a_filled_zone_under_them():
	var b := start("field")
	b.select_group("rng")
	hold(KEY_SPACE, true)
	var zones := rings_of(b, "own").size() + rings_of(b, "foe").size()
	T.ok(zones > 0, "ranged bands have reach rings")
	T.ok(b.view.ring_fill_triangles() >= zones * 24, "a triangle fan of at least 24 per reach ring")
	b.view.show_rings(b.range_rings().filter(func(r: Dictionary) -> bool: return r.kind == "aura"))
	T.eq(b.view.ring_fill_triangles(), 0, "the war cry stays a ring, no disc")
	hold(KEY_SPACE, false)


func test_rings_follow():
	var b := start("field")
	b.select_group("rng")
	hold(KEY_SPACE, true)
	var before := b.view.rings_centre()
	b.order(BattleSim.Order.CHARGE) # the selection stays the archers: only the bands move
	advance_seconds(b, 5.0)
	T.ok(b.view.rings_visible(), "still shown while held")
	T.ok(b.view.rings_centre() != before, "the drawn mesh moved with the bands (the 0.2 s refresh), not only the data")
	hold(KEY_SPACE, false)
	T.ok(not b.view.rings_visible(), "gone on release")


func test_a_watched_battle_has_no_overlay():
	var b := start("skirmish", true)
	hold(KEY_SPACE, true)
	T.ok(not b.view.rings_visible(), "nobody to show it to")


func test_space_is_a_key_only_action():
	Controls.ensure()
	T.ok(InputMap.has_action(&"show_range"), "action exists")
	for e in InputMap.action_get_events(&"show_range"):
		T.ok(e is InputEventKey and e.physical_keycode == KEY_SPACE, "Space only")
	for e in InputMap.action_get_events(&"ability"):
		T.ok(not (e is InputEventKey and e.physical_keycode == KEY_SPACE), "the war cry left Space")


func test_the_help_explains_the_range_key_and_the_war_cry():
	var pages := BattleHud.help_pages()
	T.ok(pages[0].contains("Holding Space") and pages[0].contains("Show how far shooters reach: hold Space"), "the camera page names the range key")
	T.ok(pages[4].contains("War cry") and pages[4].contains("War cry: troops within"), "the Captain page names the war cry")


## Phase C Task 8: one banner per living band of both sides; a selected band's banner is gold; a banner band has no
## rings under its soldiers while the Captain keeps his.
func living_bands(b: Battle) -> Dictionary:
	var out := { }
	for u in b.sim.units:
		if not u.dead and u.band != -1:
			out[BattleSim.band_key(u)] = true
	return out


func test_banners_equal_the_living_bands() -> void:
	var b := start_field(0.1)
	b._slow_tick()
	var n := living_bands(b).size()
	T.ok(n >= 4, "bands of both sides: %d" % n)
	T.eq(b.view.banner_count(), n, "one banner per band")
	for u in b.sim.units:
		if u.side == 1 and u.cls == "inf" and not u.dead:
			u.dead = true # a whole band dies
	b._slow_tick()
	T.eq(b.view.banner_count(), living_bands(b).size(), "a band with no living unit has no banner")
	T.ok(living_bands(b).size() < n, "the band was gone")


## PLAY-14: a click on a banner (no man under it) picks its regiment; the drag preview lays one block per regiment.
func test_banner_click_picks_its_band_and_drag_blocks_match_the_line() -> void:
	var b := start_field(0.1)
	b._slow_tick()
	b.camera.camera.force_update_transform()
	var own: Array[int] = []
	for k: int in b.view.banner_keys():
		if k / 100000 == b.human:
			own.append(k)
	T.ok(not own.is_empty(), "the human has banners")
	var at := b.camera.camera.unproject_position(b.view.banner_node(own[0]).global_position)
	var ids := b.pick_band(at + Vector2(0, -3), 1.0) # radius 1 px: no man is that close, the banner is 3 px away
	T.ok(not ids.is_empty() and BattleSim.band_key(b.sim.units[ids[0]]) == own[0], "the banner picks its regiment")
	press(KEY_1)
	var a := b.sim.units[b.selection[0]].pos
	var blocks := b.drag_blocks(a, a + Vector2(30, 0))
	T.ok(not blocks.is_empty(), "a drag over a selection previews blocks")
	var bands := { }
	for id in b.selection:
		bands[b.sim.units[id].band] = true
	T.eq(blocks.size(), maxi(bands.size(), 1) if bands.size() > 1 else 1, "one block per regiment")


## PLAY-15: the battle minimap bakes terrain and the river into its ground picture, once.
func test_minimap_ground_shows_terrain_and_river() -> void:
	var b := start("crossing")
	b.hud._refresh_minimap()
	var img: Image = b.hud._minimap._ground
	T.ok(img != null and img.get_width() > 10, "the ground picture is set")
	var colours := { }
	for y in img.get_height():
		for x in img.get_width():
			colours[img.get_pixel(x, y)] = true
	T.ok(colours.size() >= 3, "ground, river and more than one terrain colour (%d)" % colours.size())


func test_selected_band_banner_is_gold_and_has_no_rings() -> void:
	var b := start_field(0.1)
	press(KEY_1) # the infantry group
	b._slow_tick()
	var gold := 0
	for id in b.selection:
		var u: SimUnit = b.sim.units[id]
		T.ok(u.band != -1, "the infantry are in bands")
		T.ok(b.view.renderer.ring_of(id) == null, "no ring under a banner band")
		T.eq(b.view.banner_edge(BattleSim.band_key(u)), BattleView.BANNER_GOLD, "its banner is gold")
		gold += 1
	T.ok(gold > 0, "something was selected")
	for k: int in living_bands(b):
		var sel := false
		for id in b.selection:
			sel = sel or BattleSim.band_key(b.sim.units[id]) == k
		if not sel:
			T.ok(b.view.banner_edge(k) != BattleView.BANNER_GOLD, "unselected band %d is not gold" % k)
	var hero := b.sim.sides[b.human].hero
	b.selection = [hero.id] as Array[int]
	b.selected_group = ""
	b._slow_tick()
	b.view.sync(1.0, 0.016) # the renderer makes rings when it draws
	T.ok(b.view.renderer.ring_of(hero.id) != null, "the Captain keeps his ring")



## A picked regiment that breaks stays in the selection without one man who can take an order: the flags, the cards and the
## selection go on (playtest 2026-12: a script error stopped them all until another group was picked).
func test_a_selected_band_that_breaks_does_not_stop_the_banners() -> void:
	var b := start_field(0.1)
	press(KEY_1)
	b._slow_tick()
	b.selection = b.selection.duplicate()
	b.selected_group = "" # picked by hand or by a saved number, not one of the class groups
	for id in b.selection:
		b.sim._rout(b.sim.units[id])
	b._watched_at = -1.0
	b._slow_tick()
	T.near(b._watched_at, b.sim.time, 0.0001, "the tick runs to its end")


## A box that cuts a band selects only part of it: those units keep their rings and the band's banner is not gold.
func test_part_of_a_band_shows_rings_not_gold() -> void:
	var b := start_field(0.1)
	press(KEY_1) # the infantry group
	b._slow_tick()
	var band_of := BattleSim.band_key(b.sim.units[b.selection[0]])
	var part: Array[int] = []
	for id in b.selection:
		if BattleSim.band_key(b.sim.units[id]) == band_of:
			part.append(id)
	T.ok(part.size() > 1, "the band has more than one unit")
	part.resize(part.size() / 2)
	b.selection = part
	b.selected_group = ""
	b._slow_tick()
	b.view.sync(1.0, 0.016) # the renderer makes rings when it draws
	T.ok(b.view.banner_edge(band_of) != BattleView.BANNER_GOLD, "a cut band is not gold")
	for id in part:
		T.ok(b.view.renderer.ring_of(id) != null, "picked unit %d has its ring" % id)

func test_morale_markers_and_hud_counts_follow_the_sim():
	var b := start_field(0.1)
	b._slow_tick()
	T.eq(b.view.banners_in_state(1) + b.view.banners_in_state(2), 0, "calm: no banner is amber or red")
	var n := 0
	var w := 0
	var inf: Array[int] = [] # phase E Task 5: morale is the band's; the first infantry band breaks, the others waver
	for u in b.sim.units:
		if u.side == 0 and u.cls == "inf" and u.max_morale > 0.0 and not u.dead:
			if not inf.has(u.band):
				inf.append(u.band)
			if u.band == inf[0]:
				n += 1
			else:
				w += 1
	b.sim._build_grids()
	for i in inf.size():
		var bd: Dictionary = b.sim.sides[0].bands[inf[i]]
		b.sim._set_morale(0, inf[i], 0.0 if i == 0 else bd.max_morale * 0.3)
	b._slow_tick()
	T.ok(b.view.banners_in_state(1) + b.view.banners_in_state(2) >= 1, "banners turn amber or red")
	b._slow_tick()
	var live := n + w # every living infantryman is routed or wavering
	var worst := 0
	for c in b.hud.bar.regiment_cards():
		worst = maxi(worst, c.state)
	T.eq(worst, 2, "a regiment of the infantry box is shown routed (its state is the band's own)")
	T.ok(b.hud.bar.regiment_cards().any(func(c: UnitCard) -> bool: return c.state == 1) or inf.size() < 2, "and one of the others wavers")
	b.sim._rally_band(0, inf[0])
	for bi in inf:
		b.sim._set_morale(0, bi, b.sim.sides[0].bands[bi].max_morale)
	b._slow_tick()
	T.ok(b.hud.bar.regiment_cards().all(func(c: UnitCard) -> bool: return c.state == 0), "steady again")


## Playtest round 3 (2026-12): from inside the town the wall hid the ladders and the men at the gate.
func test_a_defender_is_shown_the_ladders_and_the_gate_under_attack() -> void:
	var b := start("defence")
	T.eq(b._alarms().size(), 0, "nothing at the start")
	b.sim._ladder_load[1] = 3
	b._gate_struck[b.sim.gate.id] = b.sim.time
	b._slow_tick()
	T.eq(b._alarms().map(func(d: Dictionary) -> String: return d.icon), ["ladder", "ram"], "the ladder and the gate")
	T.eq(b.view._alarms.filter(func(m: Node3D) -> bool: return m.visible).size(), 2, "two marks")
	T.ok(Vector2(b.view._alarms[0].position.x, b.view._alarms[0].position.z).distance_to(b.sim.ladder_spots[1]) < 5.0, "over that ladder")
	b.sim._ladder_load[1] = 0
	b._gate_struck.clear()
	b._slow_tick()
	T.ok(not b.view._alarms[0].visible and not b.view._alarms[1].visible, "gone when it is over")
	var a := start("siege")
	a.sim._ladder_load[1] = 3
	T.eq(a._alarms().size(), 0, "a besieger sees his own ladders")


## Phase C Task 4: defending a town in battle, a right click on the wall-top (picked at the wall's height) is a wall
## order: the selected infantry heads for a stair door to the free wall places nearest the point (those left without one
## hold by that door). The posted wall archers are in the person's selection and take the order to the ground.
func test_right_click_on_the_wall_top_is_a_wall_order():
	var b := start("defence")
	var s := b.sim
	T.eq(b.human, s.defender, "the person defends")
	var p := Vector2(s.gate_rect.get_center().x, s.gate_rect.get_center().y + 30.0)
	b.camera.focus = p + Vector2(15, 0)
	var px := b.camera.camera.unproject_position(Vector3(p.x, GameData.WALL_HEIGHT, p.y))
	T.ok(b._point_at(px).distance_to(p) < 0.1, "picked on the wall-top: %s" % b._point_at(px))
	T.ok(not s._on_wall_block(b.camera.ground_point(px)), "the ground plane under the click is off the wall")
	b.select_units(s.group_ids(b.human, "inf"))
	T.eq(b.cursor_at(px), "stairs", "the pointer says they would go up")
	b._pointer = px
	b._point()
	T.ok(b.view._lit != null and b.view._lit.visible, "and that piece of the wall is lit")
	b.select_group("inf")
	var ids: Array[int] = b.selection.duplicate()
	T.ok(ids.size() > 0, "infantry selected")
	right_click(px)
	var going := 0
	var by_door := 0
	var up := 0 # the ladder guards (GameData.LADDER_GUARDS) stand on the wall from the start
	for id in ids:
		var u: SimUnit = s.units[id]
		if u.up_to != Vector2.INF:
			going += 1
		elif u.on_wall:
			up += 1
		elif s.sides[s.defender].bands[u.band].point in s.doors: # phase E Task 2: the order's point (the anchor marches)
			by_door += 1
	T.ok(going > 0, "infantry bound for the wall: %d" % going)
	T.eq(going + up + by_door, ids.size(), "the rest hold by a door: %d" % by_door)
	b.select_group("rng")
	var wall := b.selection.filter(func(id: int) -> bool: return s.units[id].on_wall)
	T.ok(wall.size() > 0, "the wall archers are in the selection")
	var foe := -1
	for u in s.units:
		if u.side != b.human and u.band >= 0 and not u.dead:
			foe = BattleSim.band_key(u)
			break
	T.ok(s.attack(b.human, b.selection, foe), "sent at a foe")
	T.ok(wall.all(func(id: int) -> bool: return s._wants_wall(s.units[id])), "they stay up")
	b._slow_tick()
	T.ok(b.view._route_line != null, "and a line shows their mark")
	right_click(screen_at(b, s.keep.pos))
	T.ok(not s._wants_wall(s.units[wall[0]]), "a ground order: they come down")


# ---------- phase E Task 8: Total War controls ----------


func test_right_click_foe_attacks():
	var b := start("field")
	press(KEY_1)
	var foe: SimUnit = null
	for u in b.sim.units:
		if u.side == 1 and not u.dead and u.band != -1:
			foe = u
			break
	T.ok(foe != null, "a foe regiment")
	b.camera.focus = foe.pos
	right_click(screen_of(b, foe))
	T.eq(b.sim.order_of(0, "inf"), BattleSim.Order.CHARGE, "the selection charges")
	var tgt: int = b.sim.sides[0].bands[b.sim.units[b.selection[0]].band].target
	T.ok(tgt >= 100000, "its mark is a foe regiment (side 1's band key)")
	b.camera.focus = b.sim.sides[0].hero.pos
	right_click(Vector2(900, 250))
	T.eq(b.sim.order_of(0, "inf"), BattleSim.Order.HOLD, "a click on bare ground still holds")


func test_double_click_runs():
	var b := start("skirmish")
	press(KEY_1)
	var band: Dictionary = b.sim.sides[0].bands[b.sim.units[b.selection[0]].band]
	right_click(Vector2(900, 250))
	T.ok(not band.run, "one click: a walk")
	right_click(Vector2(900, 250))
	T.ok(band.run, "the second click within the double-click time: a run")
	T.eq(b.sim.order_of(0, "inf"), BattleSim.Order.HOLD, "still a hold order")
	press(KEY_F12)
	T.ok(not band.run, "the run key toggles back to a walk")


func test_box_takes_whole_regiments():
	var b := start_field(0.25)
	var u: SimUnit = null
	for v in b.sim.units:
		if v.side == 0 and not v.dead and v.band != -1 and v != b.sim.sides[0].hero:
			u = v
			break
	b.camera.focus = u.pos
	var p := screen_of(b, u)
	var members := 0
	for v in b.sim.units:
		if v.side == 0 and not v.dead and v.band == u.band and v != b.sim.sides[0].hero:
			members += 1
	T.ok(members > 1, "the regiment has several men")
	drag(p - Vector2(2, 2), p + Vector2(6, 6))
	T.eq(b.selection.size(), members, "a box over one man picks his whole regiment")
	b.deploying = true # owner 2026-12-23: also while the army is placed
	T.eq(b.units_in_box(p - Vector2(2, 2), p + Vector2(6, 6)).size(), members, "the same in deployment")
	b.deploying = false


func test_right_drag_lays_regiments_along_the_line():
	var b := start("field")
	var at: Vector2 = b.camera.focus
	b.selection.assign(b.sim.alive(0).filter(func(u: SimUnit) -> bool: return u.band != -1 and u != b.sim.sides[0].hero).map(func(u: SimUnit) -> int: return u.id))
	var bands := {}
	for id in b.selection:
		bands[b.sim.units[id].band] = true
	T.ok(bands.size() > 1, "several regiments selected")
	var pa := screen_at(b, at + Vector2(-20, 0))
	var pb := screen_at(b, at + Vector2(20, 0))
	right_drag(pa, pb)
	var anchors := {}
	for bid: int in bands:
		anchors[b.sim.sides[0].bands[bid].anchor.snapped(Vector2(0.01, 0.01))] = true
	T.eq(anchors.size(), bands.size(), "each regiment has its own anchor on the line")


func test_move_waiting_in_deployment():
	var b: Battle = load("res://game/battle.tscn").instantiate()
	vp.add_child(b)
	var st: BattleSetup = load("res://tests/test_reinforcements.gd").new().setup(8, 60, 300) # the creator the cap tests use
	b.start(st)
	T.ok(b.deploying, "in deployment")
	var first: int = b.sim.waiting(0)[0].id
	var last: int = b.sim.waiting(0)[b.sim.waiting(0).size() - 1].id
	T.ok(b.move_waiting(0, b.sim.waiting(0).size() - 1), "moved")
	T.eq(b.sim.waiting(0)[b.sim.waiting(0).size() - 1].id, first, "the first now enters last")
	T.ok(not b.move_waiting(-1, 0), "out of range")
	b._deploy_done()
	T.ok(not b.move_waiting(0, 1), "not after Start")


## BUG-02: the Fast button's Engine.time_scale = 2 must not outlive a pause, the end of the battle, leave or the node.
func test_fast_forward_never_leaks_time_scale() -> void:
	var b := start("skirmish", true)
	b.hud.top_bar.fast_requested.emit()
	T.eq(Engine.time_scale, 2.0, "fast sets 2x")
	b.set_paused(true)
	T.eq(Engine.time_scale, 1.0, "pause resets it")
	b.hud.top_bar.fast_requested.emit()
	for u in b.sim.units:
		if u.side == 0:
			u.dead = true
	advance_seconds(b, 1.0)
	T.ok(b.over, "the battle ended")
	T.eq(Engine.time_scale, 1.0, "the end resets it")
	b.hud.top_bar.fast_requested.emit()
	b._leave_ok_at = 0
	b.leave()
	T.eq(Engine.time_scale, 1.0, "leave resets it")
	b.hud.top_bar.fast_requested.emit()
	b.free()
	T.eq(Engine.time_scale, 1.0, "freeing the node resets it")
	Engine.time_scale = 1.0


## BUG-07: a unit behind the camera is mirrored onto the screen by unproject_position; no pick, box or right-click
## attack may reach it.
func test_units_behind_the_camera_are_not_picked() -> void:
	var b := start("field")
	var own: SimUnit = null
	var foe: SimUnit = null
	for u in b.sim.units:
		if u.dead or u.structure or u == b.sim.sides[b.human].hero:
			continue
		if own == null and u.side == b.human:
			own = u
		elif foe == null and u.side != b.human:
			foe = u
	for u in b.sim.units: # only these two are left alive, so anything picked is one of them
		if u != own and u != foe and u != b.sim.sides[b.human].hero:
			u.dead = true
	var cam := b.camera.camera
	var fwd := Vector2(-cam.global_transform.basis.z.x, -cam.global_transform.basis.z.z).normalized()
	var behind := Vector2(cam.global_position.x, cam.global_position.z) - fwd * 120.0
	own.pos = behind
	foe.pos = behind + Vector2(1, 0)
	T.ok(cam.is_position_behind(Vector3(behind.x, b.view.ground_height_at(behind) + 1.0, behind.y)), "set up: behind the camera")
	T.eq(b.pick_band(Vector2(640, 400), 100000.0).size(), 0, "no own unit behind the camera is picked")
	T.eq(b.units_in_box(Vector2.ZERO, Vector2(1280, 800)).has(own.id), false, "a drag box skips it")
	T.eq(b.foe_band_at(Vector2(640, 400), 100000.0), -1, "nor is a foe regiment for a right click attack")
	T.ok(b.unit_under_pointer() != own, "nor hovered")


func test_tactical_pause_freezes_the_clock_but_orders_work() -> void:
	var b := start("skirmish")
	advance_seconds(b, 0.5)
	press(KEY_P)
	T.ok(b.tactical and not b.paused, "P stops the clock without the Esc menu")
	var t := b.sim.time
	advance_seconds(b, 1.0)
	T.eq(b.sim.time, t, "the sim clock stands still")
	T.ok(not b.hud._help.visible, "no help panel")
	b.run_order(&"charge") # an order still goes through
	T.ok(b.hud.top_bar._speed_pause.modulate == TopBar.ACTIVE, "the Pause button is lit")
	press(KEY_P)
	T.ok(not b.tactical, "P again runs it")
	advance_seconds(b, 0.5)
	T.ok(b.sim.time > t, "time moves again")
	press(KEY_T)
	T.eq(Engine.time_scale, 2.0, "T doubles the speed")
	press(KEY_T)
	T.eq(Engine.time_scale, 1.0, "and back")
	b.hud.top_bar.pause_requested.emit()
	T.ok(b.tactical, "the Pause button is the same pause")
	b.hud.top_bar.play_requested.emit()
	T.ok(not b.tactical, "Play resumes")
	b.free()


func test_help_tabs_open_their_page_with_the_mouse() -> void:
	var b := start("skirmish")
	b.set_paused(true)
	var tabs: Array[Node] = b.hud._help.get_meta("tabs").find_children("*", "Button", false, false)
	T.eq(tabs.size(), BattleHud.help_pages().size(), "one icon tab per page")
	(tabs[3] as Button).pressed.emit()
	T.eq(b.hud.help_page(), 3, "the fourth tab opens the fourth page")
	T.ok((tabs[3] as Button).button_pressed and not (tabs[0] as Button).button_pressed, "and only it is lit")
	b.hud.show_help_page(-1)
	T.eq(b.hud.help_page(), tabs.size() - 1, "going back from the first page wraps to the last")
	var p := BattleHud.help_pages()[4]
	T.ok(p.contains("Hold the line") or p.contains("Second ability"), "the Captain page names the second ability too")
	b.free()


func test_options_over_the_pause_menu_keeps_start_from_unpausing() -> void:
	var b := start("skirmish")
	b.set_paused(true)
	b.hud._open_options()
	T.ok(b.hud.modal_open(), "Options is a modal")
	var e := InputEventAction.new()
	e.action = &"pause"
	e.pressed = true
	b._unhandled_input(e)
	T.ok(b.paused, "Start does not unpause under Options")
	b.free()


## Owner 2026-12-22: the pointer says what a click does: gold ticks on own troops, a sword on a foe, a bow for shooters.
func test_the_pointer_follows_what_it_is_on() -> void:
	var b := start("field")
	for i in 5:
		b.sim.step()
	var foe: SimUnit = b.sim.alive(1)[0]
	b.camera.focus = foe.pos
	b._process(0.0)
	var at := b._screen_of(foe)
	b.selection.clear()
	T.eq(b.cursor_at(at), "point", "nothing selected: a foe is no order")
	press(KEY_1)
	T.eq(b.cursor_at(at), "attack", "infantry on a foe: a sword")
	press(KEY_2)
	T.eq(b.cursor_at(at), "shoot", "shooters on a foe: a bow")
	b.selection.clear()
	var own: SimUnit = b.sim.alive(0).filter(func(u: SimUnit) -> bool: return u.band != -1)[0]
	b.camera.focus = own.pos
	b._process(0.0)
	T.eq(b.cursor_at(b._screen_of(own)), "select", "an own man: he can be picked")
	b.paused = true
	T.eq(b.cursor_at(b._screen_of(own)), "point", "paused: the plain pointer")


## Owner 2026-12-22 (as in Total War): the regiment under the pointer lights up, a red line runs to the foe it was sent at.
func test_the_regiment_under_the_pointer_lights_up_and_an_attack_shows_its_line() -> void:
	var b := start("field")
	for i in 5:
		b.sim.step()
	var foe: SimUnit = b.sim.alive(1).filter(func(u: SimUnit) -> bool: return u.band != -1)[0]
	b.camera.focus = foe.pos
	b._process(0.0)
	var key := b.band_at(b._screen_of(foe))
	T.eq(key / BattleSim.BAND_KEY, 1, "a foe's regiment")
	b.view.renderer.set_pointed(key, b.human)
	b._process(0.0)
	var lit := 0
	for g: UnitRenderer.Group in b.view.renderer._groups.values():
		for i in g.n:
			if g.buf[i * UnitRenderer.MM_STRIDE + 16] >= UnitRenderer.POINTED:
				lit += 1
				T.eq(g.side, 1, "only the foe's men")
	T.eq(lit, b.sim.alive(1).filter(func(u: SimUnit) -> bool: return BattleSim.band_key(u) == key).size(), "every man of it")
	b._slow_tick()
	b.hud.show_pointed(key, Vector2(300, 300))
	T.ok(b.hud._pointed.visible, "its name beside the pointer")
	T.eq(b.hud._pointed.get_child(0).get_child(0).text, GameData.UNITS[foe.key].name, "the troop's name")
	T.eq(b.hud._pointed.get_child(0).get_child(1).text, "%d men" % lit, "and its men")
	b.hud.show_pointed(-1, Vector2.ZERO)
	T.ok(not b.hud._pointed.visible, "nothing there, no name")
	press(KEY_1)
	b._slow_tick()
	T.ok(b.view._route_line == null, "no order, no line")
	T.ok(b.sim.attack(b.human, b.selection, key), "sent at it")
	b._slow_tick()
	T.ok(b.view._route_line != null, "a line to the foe")


func test_who_loses_faster_is_losing_his_melee() -> void:
	var b := start("field")
	var d := func(key: int, hp: float, foe: int) -> Dictionary: return { key = key, hp = hp, doing = "fight", foe = foe }
	b.band_info = { }
	for i in 20:
		b._watch_bands([d.call(1, 1.0 - 0.01 * i, 2), d.call(2, 1.0 - 0.04 * i, 1)] as Array[Dictionary], 0.2)
	T.eq([b.band_info[1].edge, b.band_info[2].edge], [1, -1], "the first loses a quarter as much: it wins")
	for i in 200:
		b._watch_bands([d.call(1, 0.8, 2), d.call(2, 0.2, 1)] as Array[Dictionary], 0.2)
	T.eq(b._loss_rate[2] < 0.001, true, "with no more losses the rate fades")


## Trees thin out round the Captain while the camera follows him, and are whole again in Command mode.
func test_trees_do_not_hide_the_captain():
	var b := start("skirmish")
	b.view._get_tree_mesh()
	b._deploy_done()
	press(KEY_TAB)
	b._process(BattleSim.STEP)
	var wood: ShaderMaterial = b.view._tree_mats[0]
	T.ok(wood.get_shader_parameter(&"radius") > 0.0, "clear round him")
	var at: Vector3 = wood.get_shader_parameter(&"hero")
	T.ok(Vector2(at.x, at.z).distance_to(b._hero().pos) < 2.0, "where he is")
	press(KEY_TAB)
	b._process(BattleSim.STEP)
	T.eq(wood.get_shader_parameter(&"radius"), 0.0, "whole in Command mode")


## Playtest round 3 (2026-12): nothing told what a mage's spell had done.
func test_a_mages_card_tells_what_its_spell_did() -> void:
	var b := start("roster")
	var mage: SimUnit = b.sim.units.filter(func(u: SimUnit) -> bool: return u.side == b.human and u.spell == "mend")[0]
	var hurt: SimUnit = b.sim.units.filter(func(u: SimUnit) -> bool: return u.side == b.human and u.cls == "inf")[0]
	hurt.pos = mage.pos
	hurt.hp = hurt.max_hp * 0.5
	b.sim.step() # files him where he stands now
	b.sim.events.clear()
	var before := hurt.hp
	T.ok(b.sim._cast(mage), "it heals")
	for e in b.sim.events:
		if e.kind == "spell":
			b.count_spell(e)
	b.hud.refresh_bar()
	var card: Dictionary = b.hud.cards().filter(func(c: Dictionary) -> bool: return c.band == mage.band)[0]
	T.near(card.spell_sum[1], hurt.hp - before, 0.01, "as much as he got")
	T.eq(UnitStats.spell_done("lamp_sister", card.spell_sum), "Healed %d health so far" % roundi(hurt.hp - before), "in words")
	T.eq(UnitStats.spell_done("lamp_sister", []), "", "nothing before the first")
	T.eq(UnitStats.spell_done("horn_caller", [1, 0.0]), "Cast 1 time so far", "a buff counts its casts")
	for k: String in GameData.UNITS:
		if GameData.UNITS[k].has("spell"):
			T.ok(UnitStats.spell_done(k, [2, 3.0]).ends_with(" so far"), k)


## Playtest round 3 (2026-12): three quarters of the front of a wall picked nothing, so an engine sent at it walked there.
func test_the_front_of_a_wall_can_be_aimed_at() -> void:
	var b := start("siege")
	var cam := b.camera.camera
	var all: Array[SimUnit] = b.sim.towers + b.sim.sections + b.sim.gates
	for g in b.sim.gate_rects: # the west and the south one, whose fronts the camera sees
		var side := b.sim.out_at(g.get_center())
		b.camera.focus = g.get_center() + side * 18.0
		await tree.process_frame
		var seen := 0
		for t in all:
			var r := b.sim.block_of(t)
			var out := b.sim.out_at(r.get_center())
			if out != side:
				continue
			var front := r.get_center() + out * absf(r.size.dot(out)) * 0.5
			for h: float in [0.7, 2.6, 5.0]:
				var px := cam.unproject_position(Vector3(front.x, h, front.y))
				if vp.get_visible_rect().has_point(px):
					seen += 1
					T.eq(b.structure_at(px), t, "%s at %s, %.1f m up" % [t.key, t.pos, h])
		T.ok(seen >= 9, "%d points in view" % seen)
		var before := g.get_center() + side * (CityLayouts.WALL_T * 0.5 + 4.0)
		T.eq(b.structure_at(cam.unproject_position(Vector3(before.x, 0.0, before.y))), null, "the ground before the gate is ground")


## The same for a defender: the side of his own wall, seen from the town, was the ground behind it.
func test_the_side_of_ones_own_wall_is_the_wall() -> void:
	var b := start("defence")
	b.camera.focus = b.sim.gate_rect.get_center() + Vector2(18, 0)
	await tree.process_frame
	var cam := b.camera.camera
	var seen := 0
	for t: SimUnit in b.sim.towers + b.sim.sections:
		var r := b.sim.block_of(t)
		for h: float in [0.7, 2.6, 5.0]:
			var px := cam.unproject_position(Vector3(r.end.x, h, r.get_center().y))
			if vp.get_visible_rect().has_point(px):
				seen += 1
				T.ok(b.sim._on_wall_block(b._point_at(px)), "%s at %s, %.1f m up" % [t.key, t.pos, h])
	T.ok(seen >= 9, "%d points in view" % seen)
	var yard := Vector2(b.sim.gate_rect.end.x + 6.0, b.sim.gate_rect.get_center().y)
	T.ok(b._point_at(cam.unproject_position(Vector3(yard.x, 0.0, yard.y))).distance_to(yard) < 0.1, "the yard behind it is ground")
