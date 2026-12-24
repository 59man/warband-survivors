extends RefCounted
## Phase D2 Task 10: the person's Captain steered by hand (WASD, `BattleSim.set_hero_move`) on the town walls: the wall-top
## holds him across the gate section, the view's height changes only in a smooth ride (stairs) or ease (a step in the
## geometry), and a door takes him once he stands in its spot (also with the key held against the wall).

const STEP := 1.0 / 30.0

var tree: SceneTree


func needs_tree() -> bool:
	return true


func hero_keys() -> Array[String]:
	var out: Array[String] = []
	for k: String in GameData.UNITS:
		if GameData.UNITS[k].get("cls", "") == "hero":
			out.append(k)
	return out


## A siege of the TOWN; side 1 holds it with a person's Captain of type `hero`, standing on the ground 8 m east of door 0.
func siege(hero: String, towers := 0) -> BattleSim:
	var st := BattleSetup.new()
	st.seed = 5
	st.sides = [
		{ faction = "dead", controller = "human", hero = "", units = { spearman = 4 } },
		{ faction = "humans", controller = "human", hero = hero, units = { archer = 2 } },
	]
	st.add_city(CityLayouts.TOWN, 1, 1, 3000.0, towers)
	st.sides[0].at = st.keep.pos + Vector2(-75, 0)
	var s := BattleSim.new(st)
	s._teleport(s.sides[1].hero, s.doors[0] + Vector2(3.5, 0.0))
	return s


func view_of(s: BattleSim) -> BattleView:
	var v := BattleView.new()
	tree.root.add_child(v)
	v.setup(s, [Color.BLUE, Color.RED] as Array[Color])
	return v


## One step of the sim and one frame of the view (the real game runs both from `Battle._process`).
func frame(s: BattleSim, v: BattleView) -> void:
	s.step()
	v.sync(1.0, STEP)


func drawn_y(v: BattleView, u: SimUnit) -> float:
	return v.renderer.drawn_at(u.id).y


## Fault 1: walking the wall-top across the gate section he stays on the wall-top, and the view keeps him at wall height
## or above (the gatehouse deck), never down at the ground.
func test_wall_top_holds_him_over_the_gate() -> void:
	for key in hero_keys():
		var s := siege(key)
		var h: SimUnit = s.sides[1].hero
		var v := view_of(s)
		s._put_on_wall(h, s._door_top(0))
		var crossed := false
		s.set_hero_move(1, Vector2.DOWN)
		for i in 240:
			frame(s, v)
			T.ok(h.on_wall and h.stair <= 0.0, "%s: on the wall-top at %s" % [key, h.pos])
			T.ok(
				drawn_y(v, h) >= GameData.WALL_HEIGHT - 0.001,
				"%s: drawn at wall height or above at %s: %.2f" % [key, h.pos, drawn_y(v, h)],
			)
			crossed = crossed or h.pos.y > s.gate_rect.end.y + 1.0
		T.ok(crossed, "%s: walked across the gate section: %s" % [key, h.pos])
		v.free()


## Fault 3a: whatever the geometry under a drawn unit does (the gate deck, a tower), its height eases, no pop.
func test_drawn_height_eases_in_steps() -> void:
	var r := UnitRenderer.new()
	tree.root.add_child(r)
	r.setup([Color.BLUE, Color.RED] as Array[Color])
	var high := [false]
	r.ground_height = func(_p: Vector2) -> float:
		return 5.3 if high[0] else 0.0
	var u := SimUnit.from_data("spearman", 0, Vector2(5, 5), 1)
	var us: Array[SimUnit] = [u]
	r.sync(us, 1.0, 1.0 / 60.0, 0.0)
	T.near(r.node_of(1).position.y, 0.0, 0.001, "starts on the ground")
	high[0] = true
	var last := 0.0
	var worst := 0.0
	for i in 120:
		r.sync(us, 1.0, 1.0 / 60.0, 0.0)
		var y := r.node_of(1).position.y
		worst = maxf(worst, absf(y - last))
		last = y
	T.ok(worst <= GameData.HEIGHT_EASE / 60.0 + 0.001, "no pop: the biggest step in a frame %.3f m" % worst)
	T.near(last, 5.3, 0.001, "and it arrives at the wall-top")
	r.free()


## Fault 3b: a ride on the stairs is a smooth climb (up) or descent (down) of WALL_HEIGHT in STAIR_TIME, no pop at its end.
func test_the_ride_is_a_smooth_climb() -> void:
	for key in hero_keys():
		var s := siege(key)
		var h: SimUnit = s.sides[1].hero
		var v := view_of(s)
		var ease_step := GameData.HEIGHT_EASE * STEP + 0.06 # a step in the geometry (the gatehouse) is eased; 0.06: the walking bob
		var ride_step := GameData.WALL_HEIGHT / GameData.STAIR_TIME * STEP * 1.2 + 0.06
		var ys: Array[float] = []
		var riding: Array[bool] = []
		var up := false
		var down := false
		var phase := 0
		for i in 1200:
			var mv := Vector2.ZERO
			if phase == 0: # walk to door 0's spot and stop
				var to: Vector2 = s.doors[0] - h.pos
				mv = to.normalized() if to.length() > 1.0 else Vector2.ZERO
				phase = 1 if mv == Vector2.ZERO else 0
			elif phase == 1 and h.on_wall and h.stair <= 0.0: # up: walk 12 m south, back to the top spot, stop
				phase = 2
			elif phase == 2:
				mv = Vector2.DOWN
				phase = 3 if h.pos.y > s.doors[0].y + 12.0 else 2
			elif phase == 3:
				var to: Vector2 = s._door_top(0) - h.pos
				mv = to.normalized() if to.length() > 0.5 else Vector2.ZERO
				phase = 4 if mv == Vector2.ZERO else 3
			elif phase == 4 and not h.on_wall and h.stair <= 0.0:
				phase = 5
			s.set_hero_move(1, mv)
			up = up or (h.stair > 0.0 and not h.on_wall)
			down = down or (h.stair > 0.0 and h.on_wall)
			frame(s, v)
			ys.append(drawn_y(v, h))
			riding.append(h.stair > 0.0)
			if phase == 5:
				break
		T.eq(phase, 5, "%s: up, along the top, and down again" % key)
		T.ok(up and down, "%s: a ride up and a ride down" % key)
		var worst := 0.0
		var worst_ride := 0.0
		for i in range(1, ys.size()):
			var d := absf(ys[i] - ys[i - 1])
			worst = maxf(worst, d)
			if riding[i] or riding[i - 1]:
				worst_ride = maxf(worst_ride, d)
		T.ok(worst <= ease_step, "%s: the drawn height never pops: biggest step %.3f m, allowed %.3f" % [key, worst, ease_step])
		T.ok(worst_ride <= ride_step, "%s: a ride climbs evenly: biggest step %.3f m, allowed %.3f" % [key, worst_ride, ride_step])
		T.near(ys[ys.size() - 1], 0.0, 0.05, "%s: ends on the ground" % key)
		v.free()


## Fault 3c: troops on the wall ride smoothly too (a band ordered to the ground comes down a door).
func test_troops_ride_smoothly() -> void:
	var s := siege("hero")
	var v := view_of(s)
	var ids: Array[int] = []
	for u in s.units:
		if u.side == 1 and not u.structure and u != s.sides[1].hero and u.on_wall:
			ids.append(u.id)
	T.ok(not ids.is_empty(), "archers posted on the wall")
	s.order_units(1, ids, BattleSim.Order.HOLD, s.keep.pos)
	var u := s.units[ids[0]]
	var last := drawn_y(v, u) if v.renderer.drawn_at(u.id) != Vector3.INF else GameData.WALL_HEIGHT
	frame(s, v)
	last = drawn_y(v, u)
	var worst := 0.0
	for i in 600:
		frame(s, v)
		var y := drawn_y(v, u)
		worst = maxf(worst, absf(y - last))
		last = y
	T.ok(not u.on_wall, "an archer came down")
	T.ok(worst <= GameData.HEIGHT_EASE * STEP + 0.06, "no pop on the way down: %.3f m" % worst)
	v.free()


## Fault 2: a Captain who walks into a door's spot and keeps the key held (the wall stops him) is standing there: the door
## takes him after STAIR_ENTER, he is up STAIR_TIME later.
func test_a_held_key_against_the_wall_takes_the_door() -> void:
	for key in hero_keys():
		var s := siege(key)
		var h: SimUnit = s.sides[1].hero
		s.set_hero_move(1, Vector2.LEFT)
		var started := -1.0
		var up := -1.0
		while s.time < 12.0 and up < 0.0:
			s.set_hero_move(1, Vector2.LEFT)
			s.step()
			if started < 0.0 and h.stair > 0.0:
				started = s.time
			if h.on_wall:
				up = s.time
		T.ok(started > 0.0 and started < 4.0, "%s: the ride started at %.2f s" % [key, started])
		T.ok(up > 0.0, "%s: up the stairs" % key)
		T.ok(absf(up - started - GameData.STAIR_TIME) <= 0.1, "%s: %.2f s on the stairs" % [key, up - started])
