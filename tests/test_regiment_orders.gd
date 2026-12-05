extends RefCounted
## Phase E Task 8: regiment orders.


func test_line_slots_split() -> void:
	var men: Array[int] = [60, 30]
	var a := Vector2(0, 0)
	var b := Vector2(45, 0)
	var slots := Battle.line_slots(men, a, b)
	T.eq(slots.size(), 2, "one slot per regiment")
	T.eq(slots[0].width, 20, "the larger regiment takes two thirds of the line")
	T.eq(slots[1].width, 10, "the smaller one takes one third")
	T.near(slots[0].anchor.x, 15.0, 0.001, "first anchor x")
	T.near(slots[0].anchor.y, 0.0, 0.001, "first anchor y")
	T.near(slots[1].anchor.x, 37.5, 0.001, "second anchor x")
	T.near(slots[1].anchor.y, 0.0, 0.001, "second anchor y")
	var want := (b - a).orthogonal().normalized()
	T.near(slots[0].facing.x, want.x, 0.001, "first facing x")
	T.near(slots[0].facing.y, want.y, 0.001, "first facing y")
	T.near(slots[1].facing.x, want.x, 0.001, "second facing x")
	T.near(slots[1].facing.y, want.y, 0.001, "second facing y")


func test_line_slots_point() -> void:
	var men: Array[int] = [60, 4]
	var p := Vector2(3, 4)
	var slots := Battle.line_slots(men, p, p)
	T.eq(slots.size(), 2, "one slot per regiment")
	for s: Dictionary in slots:
		T.eq(s.anchor, p, "a point: every regiment at it")
		T.eq(s.width, 1, "one rank wide")
		T.eq(s.facing, Vector2.ZERO, "no facing")


func test_line_slots_empty() -> void:
	var men: Array[int] = []
	var slots := Battle.line_slots(men, Vector2(0, 0), Vector2(10, 0))
	T.eq(slots.size(), 0, "no regiments, no slots")


## Phase E Task 8: a person's shooting engine takes the structure they click as its mark until it falls.
func test_engine_aims_clicked_section() -> void:
	var st := BattleSetup.new()
	st.seed = 3
	st.sides = [
		{ faction = "humans", controller = "ai", hero = "", units = { mangonel = 1 }, at = Vector2.ZERO },
		{ faction = "dead", controller = "ai", hero = "", units = { }, at = Vector2.ZERO },
	]
	st.add_city(CityLayouts.TOWN, 1, 1, CampaignData.BUILDINGS.wall.gate_hp[1], 2)
	var s := BattleSim.new(st)
	var m: SimUnit = null
	for u in s.units:
		if u.key == "mangonel":
			m = u
			break
	T.ok(m != null, "a mangonel")
	var far: SimUnit = null # the standing section farthest from the mangonel: the default mark takes a tower first
	for w in s.sections:
		if not w.dead and (far == null or m.pos.distance_squared_to(w.pos) > m.pos.distance_squared_to(far.pos)):
			far = w
	T.ok(far != null, "a standing section")
	T.ok(s.aim(0, [m.id] as Array[int], far), "the engine takes the picked section")
	for i in 120:
		s.step()
	T.eq(m.target, far, "it aims at the picked section although towers stand")
	T.ok(not s.aim(0, [m.id] as Array[int], null), "a null mark changes nothing")
	T.ok(not s.aim(0, [m.id] as Array[int], m), "a unit of its own side changes nothing")
	far.hp = 0.0
	far.dead = true
	s.step()
	T.ok(m.target != far, "its mark is gone")
	T.eq(m.target.key, "tower", "back to the default mark, a tower")



## Phase E Task 8: no pad binding moved; the new controls are keyboard / mouse only.
func test_pad_bindings_unchanged() -> void:
	Controls.ensure()
	var want := {
		&"hold": JOY_BUTTON_RIGHT_SHOULDER,
		&"follow": JOY_BUTTON_LEFT_SHOULDER,
		&"pick": JOY_BUTTON_X,
		&"pick_add": JOY_BUTTON_Y,
		&"clear_pick": JOY_BUTTON_B,
		&"ability": JOY_BUTTON_A,
	}
	for action: StringName in want:
		var e := InputEventJoypadButton.new()
		e.button_index = want[action]
		T.ok(InputMap.action_has_event(action, e), "%s keeps its pad button" % action)
	for action: StringName in [&"run", &"split", &"show_range"]:
		for e in InputMap.action_get_events(action):
			T.ok(not (e is InputEventJoypadButton or e is InputEventJoypadMotion), "%s has no pad path yet" % action)
