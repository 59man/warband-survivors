extends RefCounted
## Garrison placement before a siege: the sim waits while a human defender places the groups, set_posts re-places them,
## the panel is reachable with the D-pad and reads at 1280x800. Needs the tree.

const SCREEN := Rect2(0, 0, 1280, 800)

var tree: SceneTree
var vp: SubViewport


func needs_tree() -> bool:
	return true


func setup() -> void:
	Controls.ensure()
	vp = SubViewport.new()
	vp.size = Vector2i(1280, 800)
	tree.root.add_child(vp)


func teardown() -> void:
	vp.free()


func _start(preset: String, controllers := []) -> Battle:
	var st := Presets.make(preset, 1)
	for i in controllers.size():
		st.sides[i].controller = controllers[i]
	var b: Battle = load("res://game/battle.tscn").instantiate()
	vp.add_child(b)
	b.start(st)
	if b.hud.deploy_visible():
		_layout(b.hud._deploy)
	return b


func _key(key: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = key
		e.keycode = key
		e.pressed = down
		vp.push_input(e, true)


## A press of the focused button, the way A / Enter does it.
func _activate(btn: Button) -> void:
	btn.grab_focus()
	_key(KEY_ENTER)


## A test does not wait for a frame, so containers have not placed their children yet: do it now, top down.
func _layout(c: Control) -> void:
	if c is Container:
		c.notification(Container.NOTIFICATION_SORT_CHILDREN)
	for ch in c.get_children():
		if ch is Control:
			_layout(ch)


func _frames(b: Battle, n: int) -> void:
	for i in n:
		b._process(BattleSim.STEP)


func _on_wall(sim: BattleSim, side: int) -> int:
	var n := 0
	for u in sim.units:
		n += 1 if u.side == side and u.on_wall else 0
	return n


func _widgets(root: Node, out: Array[Control] = []) -> Array[Control]:
	for ch in root.get_children():
		if (ch is Label or ch is Button) and (ch as Control).is_visible_in_tree():
			out.append(ch)
		_widgets(ch, out)
	return out


func test_a_human_defender_places_the_garrison_first() -> void:
	var b := _start("defence")
	T.ok(b.deploying, "defence: deploying")
	T.ok(b.hud.deploy_visible(), "the panel is shown")
	_frames(b, 30)
	T.eq(b.sim.time, 0.0, "the sim does not step while deploying")
	T.ok(_on_wall(b.sim, 0) > 0, "the archers start on the walls")
	b.hud.deploy_start_button().grab_focus()
	_key(KEY_ENTER)
	T.ok(not b.deploying, "Start the battle ends deploying")
	T.ok(not b.hud.deploy_visible(), "the panel is gone")
	_frames(b, 30)
	T.ok(b.sim.time > 0.0, "the sim steps now")


func test_gate_on_the_ranged_row_takes_them_off_the_wall() -> void:
	var b := _start("defence")
	var n := _on_wall(b.sim, 0)
	var rng_n := b.sim.group_count(0, "rng")
	T.ok(n > 0, "some on the wall to begin with")
	_activate(b.hud.deploy_button("rng", "gate"))
	T.eq(_on_wall(b.sim, 0), 0, "Gate: nobody on a wall")
	T.eq(b.sim.group_count(0, "rng"), rng_n, "all of them still there")
	_activate(b.hud.deploy_button("rng", "walls"))
	T.eq(_on_wall(b.sim, 0), n, "Walls: the same ones go back up")
	T.ok(b.hud.deploy_button("rng", "walls").button_pressed, "the current post is pressed")
	T.ok(not b.hud.deploy_button("rng", "gate").button_pressed, "and the others are not")


func test_walls_only_for_wall_groups() -> void:
	var b := _start("defence")
	T.ok(b.hud.deploy_button("inf", "walls") == null, "no Walls for infantry")
	for p in ["gate", "keep"]:
		T.ok(b.hud.deploy_button("inf", p) != null, "infantry: " + p)
	for p in GameData.POSTS:
		T.ok(b.hud.deploy_button("rng", p) != null, "ranged: " + p)
	T.ok(b.hud.deploy_button("cav", "gate") == null, "no cavalry row: the garrison has none")
	T.ok(b.hud.deploy_button("inf", "gate").button_pressed, "infantry hold the gate by default")


func test_no_panel_without_a_human_defender() -> void:
	var b := _start("siege")
	T.ok(not b.deploying, "siege, human attacker: not deploying")
	T.ok(not b.hud.deploy_visible(), "no panel")
	_frames(b, 5)
	T.ok(b.sim.time > 0.0, "it steps at once")
	var c := _start("defence", ["ai", "ai"])
	T.ok(not c.deploying and not c.hud.deploy_visible(), "both sides computer: no panel")
	var d := _start("siege", ["human", "human"])
	T.ok(d.deploying, "two human sides: the defender deploys")
	T.ok(d.hud.deploy_start_button() != null, "the defender's panel")
	_activate(d.hud.deploy_start_button())
	T.ok(not d.deploying, "and starts for both")


func test_dpad_reaches_the_start_button() -> void:
	var b := _start("defence")
	T.eq(vp.gui_get_focus_owner(), b.hud.deploy_button("inf", "gate"), "focus: the first row's current post")
	var reached := false
	for i in 3:
		_key(KEY_DOWN)
		reached = reached or vp.gui_get_focus_owner() == b.hud.deploy_start_button()
	T.ok(reached, "ui_down reaches Start the battle")
	_key(KEY_UP)
	T.ok(vp.gui_get_focus_owner() is Button, "and back up onto a row")


func test_panel_is_readable_and_on_screen() -> void:
	var b := _start("defence")
	var seen := 0
	for w in _widgets(b.hud._deploy):
		seen += 1
		T.ok(w.get_theme_font_size(&"font_size") >= 18, "font size of '%s'" % w.get("text"))
		T.ok(SCREEN.encloses(w.get_global_rect()), "'%s' inside 1280x800" % w.get("text"))
	T.ok(
		b.hud.deploy_start_button().get_global_rect().size.x > 100.0,
		"laid out, so the bounds above mean something",
	)
	T.ok(seen > 6, "the panel has its title, rows and buttons")
	T.ok(b.hud._deploy.get_combined_minimum_size().y <= 800.0, "fits the height")


func test_the_panel_has_a_plan_of_the_town() -> void:
	var b := _start("defence")
	var plan: Control = b.hud._deploy_plan
	T.ok(plan != null and plan.get_global_rect().size.x >= 400.0, "a plan, laid out")
	T.ok(SCREEN.encloses(plan.get_global_rect()), "the plan is on screen")
	T.eq(plan.groups.size(), 2, "a badge per group of the garrison")
	_activate(b.hud.deploy_button("rng", "keep"))
	T.eq(b.sim.post_of(0, "rng"), "keep", "the post it marks follows the choice")


func test_every_hud_panel_is_readable_and_on_screen() -> void:
	var b := _start("defence")
	b.hud.refresh(1.0)
	b.hud.set_pad(true)
	b.hud.set_pad(false)
	b.set_paused(true)
	b.hud.show_result(b.sim.result())
	for panel: Control in [b.hud._menu, b.hud._help, b.hud._result, b.hud._deploy]:
		panel.visible = true
		_layout(panel)
		for w in _widgets(panel):
			T.ok(w.get_theme_font_size(&"font_size") >= 18, "font size of '%s'" % w.get("text"))
			T.ok(SCREEN.encloses(w.get_global_rect()), "'%s' inside 1280x800" % w.get("text"))
	T.ok(
		b.hud._help.get_child(0).get_combined_minimum_size().y <= 800.0,
		"the help fits the height",
	)


func test_pause_hides_the_panel_and_keeps_focus_after() -> void:
	var b := _start("defence")
	b.set_paused(true)
	T.ok(not b.hud.deploy_visible(), "hidden while the help is up")
	b.set_paused(false)
	T.ok(b.hud.deploy_visible(), "back after")
	T.ok(vp.gui_get_focus_owner() is Button, "with a button focused")


func test_orders_wait_until_the_battle_starts() -> void:
	var b := _start("defence")
	var before := b.sim.order_of(0, "inf")
	_key(KEY_F3) # charge
	T.eq(b.sim.order_of(0, "inf"), before, "no orders while placing the garrison")
	b.hud.refresh(1.0)
	T.ok(not b.hud._menu.visible, "the order menu waits too")

# ---------- BattleSim.set_posts ----------


func _siege_sim(posts := { }) -> BattleSim:
	var st := Presets.make("defence", 1)
	st.sides[0].posts = posts
	return BattleSim.new(st)


func test_set_posts_equals_posts_given_at_the_start() -> void:
	for posts: Dictionary in [
		{ rng = "gate" },
		{ rng = "keep", inf = "keep" },
		{ inf = "walls", rng = "walls" },
	]:
		var a := _siege_sim(posts)
		var s := _siege_sim()
		T.ok(s.set_posts(0, posts), "accepted at time 0")
		T.eq(s.units.size(), a.units.size(), "same units")
		var same := true
		for i in a.units.size():
			same = same and a.units[i].pos.is_equal_approx(s.units[i].pos)
			same = same and a.units[i].on_wall == s.units[i].on_wall
			same = same and (a.units[i].band == -1) == (s.units[i].band == -1)
		T.ok(same, "units end where posts at the start put them: %s" % [posts])
		T.eq(s._walled, _on_wall(s, 0) > 0, "the wall flag follows the units")


func test_set_posts_round_trip_restores_everything() -> void:
	var s := _siege_sim()
	var start: Array[Vector2] = []
	for u in s.units:
		start.append(u.pos)
	var walled := _on_wall(s, 0)
	T.ok(s.set_posts(0, { rng = "gate" }), "to the gate")
	T.ok(s.set_posts(0, { }), "and back to the defaults")
	T.eq(_on_wall(s, 0), walled, "same units on the wall")
	var same := true
	for i in s.units.size():
		same = same and s.units[i].pos.is_equal_approx(start[i])
	T.ok(same, "everybody back at the first positions")


func test_set_posts_only_before_the_first_step() -> void:
	var s := _siege_sim()
	s.step()
	T.ok(not s.set_posts(0, { rng = "gate" }), "refused after the first step")
	T.ok(_on_wall(s, 0) > 0, "nothing changed")
	var f := BattleSim.new(Presets.make("field", 1))
	T.ok(not f.set_posts(0, { }), "no posts in a field battle")
	var t := _siege_sim()
	T.ok(not t.set_posts(1, { }), "only the defender's side")
