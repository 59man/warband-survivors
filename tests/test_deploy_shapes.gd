extends RefCounted
## The formation keys F5 to F10 while placing the army, through the real input path (Viewport.push_input), in a quick
## battle and in a campaign battle: with a band selected only that band takes the shape, with nothing selected every
## band does, with the Start button focused and after a click. Needs the tree.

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


func _quick() -> Battle:
	return _battle(Presets.make("field", 1))


## A campaign battle: the setup Campaign.battle_setup builds for the Humans attacking a Dead army (no hero, mixed troops).
func _campaign() -> Battle:
	var c := Campaign.create(1)
	c.state.armies[0].regiments = c.state.new_regiments({ recruit = 30, hunter = 12, squire = 5 })
	c.state.armies[0].hero = ""
	c.add_army(1, 4, { swarm = 100, shooter = 20 })
	c.state.armies[0].points = CampaignData.ARMY_POINTS * 30.0
	c.move_to_node(c.state.armies[0].id, 4)
	return _battle(c.battle_setup(0.2))


func _battle(st: BattleSetup) -> Battle:
	var b: Battle = load("res://game/battle.tscn").instantiate()
	vp.add_child(b)
	b.start(st)
	b.group_slots = { 1: "inf", 2: "rng", 3: "cav", 4: "all", 5: "mage", 6: "siege" } # phase D2 Task 9: groups start empty; these tests use the class groups
	return b


func _key(key: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = key
		e.keycode = key
		e.pressed = down
		vp.push_input(e, true)


func _click(pos: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = pos
		e.global_position = pos
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		vp.push_input(e, true)


## Shape name to the number of the person's living troops standing in it.
func _shapes(b: Battle) -> Dictionary:
	var out := { }
	for u in b.sim.units:
		if u.side == b.human and not u.dead:
			out[u.shape] = out.get(u.shape, 0) + 1
	return out


## Every shape key in turn on the battle `b`: `check` gets the key's shape name after each press.
func _every_key(b: Battle, what: String, check: Callable) -> void:
	var i := 0
	for k: String in GameData.SHAPES:
		_key(Controls.shape_keycode(i))
		check.call(b, k, "%s: %s" % [what, k])
		i += 1


## What a unit of class `cls` stands in when its band was given shape `k` (a class the shape does not take stays in line).
func _takes(cls: String, k: String) -> String:
	return k if cls in GameData.SHAPES[k].get("classes", [cls]) else "line"


func _only_inf(b: Battle, k: String, what: String) -> void:
	for u in b.sim.units:
		if u.side == b.human and not u.dead:
			var want := _takes(u.cls, k) if u.cls == "inf" else "line"
			if u.shape != want:
				T.ok(false, "%s: unit %d (%s) is %s, wanted %s" % [what, u.id, u.cls, u.shape, want])
				return
	T.ok(true, what + " (only the selected band)")


func _everyone(b: Battle, k: String, what: String) -> void:
	for u in b.sim.units:
		if u.side == b.human and not u.dead and u.cls != "hero" and u.shape != _takes(u.cls, k): # the hero is in no group
			T.ok(false, "%s: unit %d (%s) is %s, wanted %s" % [what, u.id, u.cls, u.shape, _takes(u.cls, k)])
			return
	T.ok(true, what + " (the whole army)")


func _ready_for_keys(b: Battle) -> void:
	T.ok(b.deploying, "placing the army")
	T.ok(b.hud.deploy_visible(), "the Start panel shows")


func test_quick_one_band_selected() -> void:
	var b := _quick()
	_ready_for_keys(b)
	b.select_group("inf")
	_every_key(b, "quick, inf selected", _only_inf)
	T.eq(b.sim.time, 0.0, "the battle has not begun")


func test_quick_nothing_selected_shapes_every_band() -> void:
	var b := _quick()
	_ready_for_keys(b)
	b.select_units([] as Array[int])
	T.ok(b.selection.is_empty(), "nothing selected")
	_every_key(b, "quick, nothing selected", _everyone)


func test_quick_start_focused() -> void:
	var b := _quick()
	_ready_for_keys(b)
	b.hud._deploy_start.grab_focus()
	T.ok(b.hud._deploy_start.has_focus(), "Start has the focus")
	b.select_group("inf")
	_every_key(b, "quick, Start focused", _only_inf)


func test_quick_after_a_click_on_the_ground() -> void:
	var b := _quick()
	_ready_for_keys(b)
	b.select_group("inf")
	_click(Vector2(40, 400)) # an empty bit of ground: the selection goes
	T.ok(b.selection.is_empty(), "the click cleared the selection")
	_every_key(b, "quick, after a click on the ground", _everyone)


func test_campaign_one_band_selected() -> void:
	var b := _campaign()
	_ready_for_keys(b)
	b.select_group("inf")
	_every_key(b, "campaign, inf selected", _only_inf)


func test_campaign_nothing_selected_shapes_every_band() -> void:
	var b := _campaign()
	_ready_for_keys(b)
	b.select_units([] as Array[int])
	_every_key(b, "campaign, nothing selected", _everyone)


func test_campaign_start_focused() -> void:
	var b := _campaign()
	_ready_for_keys(b)
	b.hud._deploy_start.grab_focus()
	b.select_group("inf")
	_every_key(b, "campaign, Start focused", _only_inf)


func test_campaign_after_a_card_click() -> void:
	var b := _campaign()
	_ready_for_keys(b)
	b.select_units([] as Array[int])
	b._bar_regiment(b.hud.bar.regiment_cards()[0].get_meta(&"band"), false) # the first card of the command bar, as a click on it does
	_every_key(b, "campaign, after a card click", _only_inf)


func test_the_plates_work_with_nothing_selected() -> void:
	var b := _quick()
	b.select_units([] as Array[int])
	b.hud.refresh_bar()
	var plate := b.hud.bar.plate(Controls.shape_action("wedge"))
	T.ok(not plate.disabled, "the wedge plate is on with nothing selected in deployment")
	b.run_order(Controls.shape_action("wedge"))
	_everyone(b, "wedge", "plate, nothing selected")
