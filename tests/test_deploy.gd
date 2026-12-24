extends RefCounted
## Deployment before the first step: BattleSim.deploy_line puts units in ranks along a line (width and facing), inside
## deploy_zone and on free ground; a siege defender's line on a wall fills wall and tower spots. Also the garrison
## panel of a person's defender: the sim waits until Start, the panel reads at 1280x800. Needs the tree.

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

# ---------- BattleSim.deploy_line ----------


## Side 0 (person) `units` at (40, 50), side 1 (computer) 10 ghouls at (120, 50): the enemy is east.
func _field(units := { spearman = 40 }) -> BattleSim:
	var st := BattleSetup.new()
	st.seed = 3
	st.sides = [
		{ faction = "humans", controller = "human", hero = "", units = units, at = Vector2(40, 50) },
		{
			faction = "dead",
			controller = "ai",
			hero = "",
			units = { swarm = 10 },
			at = Vector2(120, 50),
		},
	]
	return BattleSim.new(st)


## `city` held by side 1 (`defenders`, a person), attacked by 20 spearmen of side 0 from the west.
func _siege(defenders: Dictionary, city := CityLayouts.TOWN, towers := 0) -> BattleSim:
	var st := BattleSetup.new()
	st.seed = 3
	st.sides = [
		{ faction = "humans", controller = "ai", hero = "", units = { spearman = 20 } },
		{ faction = "dead", controller = "human", hero = "", units = defenders },
	]
	st.add_city(city, 1, 1, 3000.0, towers)
	return BattleSim.new(st)


## Every living troop of `side`, on a wall or not.
func _all(s: BattleSim, side: int) -> Array[int]:
	var out: Array[int] = []
	for u in s.units:
		if u.side == side and not u.dead and u.cls in GameData.GROUPS:
			out.append(u.id)
	return out


func _of(s: BattleSim, ids: Array[int], cls: String) -> Array[int]:
	var out: Array[int] = []
	for id in ids:
		if s.units[id].cls == cls:
			out.append(id)
	return out


func _band(s: BattleSim, side: int, id: int) -> Dictionary:
	return s.sides[side].bands[s.units[id].band]


func _wall_rect(s: BattleSim, p: Vector2, piece := "") -> bool:
	for b in s.blocks:
		if (
			(b.piece == piece or (piece == "" and b.piece in ["wall", "tower"]))
			and b.rect.has_point(p)
		):
			return true
	return false


func test_line_sets_width_and_facing() -> void:
	var s := _field()
	var ids := s.group_ids(0, "inf")
	T.eq(ids.size(), 40, "40 infantry")
	var a := Vector2(55, 35)
	var b := Vector2(55, 65) # 30 m, north to south; the enemy is east
	T.ok(s.deploy_line(0, ids, a, b), "accepted before the first step")
	var first := 0
	for id in ids:
		var u := s.units[id]
		first += 1 if Geometry2D.get_closest_point_to_segment(u.pos, a, b).distance_to(u.pos) < 0.5 else 0
		T.ok(rad_to_deg(absf(u.facing.angle_to(Vector2.RIGHT))) < 5.0, "unit %d faces east" % id)
		T.eq(u.pos, u.slot, "standing on its slot")
	T.eq(first, 20, "20 per rank fit 30 m at SPACING")
	var band := _band(s, 0, ids[0])
	T.eq(band.order, BattleSim.Order.HOLD, "holds")
	T.eq(band.width, 20, "the band keeps the width")
	T.ok(rad_to_deg(absf(band.facing.angle_to(Vector2.RIGHT))) < 5.0, "the band faces east")
	var at: Array[Vector2] = []
	for id in ids:
		at.append(s.units[id].pos)
	s.step()
	var moved := 0.0
	for i in ids.size():
		moved = maxf(moved, s.units[ids[i]].slot.distance_to(at[i]))
	T.ok(moved < 0.01, "the formation keeps the deployed slots: %.2f m off" % moved)


func test_point_uses_rank_width() -> void:
	var s := _field()
	var ids := s.group_ids(0, "inf")
	var p := Vector2(50, 50)
	T.ok(s.deploy_line(0, ids, p, p), "a point")
	var band := _band(s, 0, ids[0])
	T.eq(band.width, Formations.rank_width(40), "a point: the regiment keeps its width, rank_width of its men") # phase E Task 2
	var first := 0
	for id in ids:
		first += 1 if absf((s.units[id].pos - p).dot(band.facing)) < 0.1 else 0
	T.eq(first, Formations.rank_width(40), "the first rank is rank_width wide")
	T.ok(rad_to_deg(absf(band.facing.angle_to(Vector2.RIGHT))) < 5.0, "facing the enemy")


func test_line_clamped_into_zone() -> void:
	var f := _field()
	T.eq(
		f.deploy_zone(0),
		Rect2(10, 0, GameData.DEPLOY_DEPTH, 100),
		"field: a strip round the start",
	)
	T.eq(f.deploy_zone(1), Rect2(90, 0, 60, 100).intersection(f.arena), "cut to the arena")
	var ids := f.group_ids(0, "inf")
	T.ok(f.deploy_line(0, ids, Vector2(60, 20), Vector2(110, 20)), "half outside")
	var zone := f.deploy_zone(0).grow(0.001)
	for id in ids:
		T.ok(zone.has_point(f.units[id].pos), "unit %d in the zone: %s" % [id, f.units[id].pos])
	var s := _siege({ spearman = 200, archer = 20 })
	T.eq(s.deploy_zone(1), s.inner, "a siege defender: inside the walls")
	T.eq(s.deploy_zone(0), s.arena, "an attacker: the whole field")
	for b in s.blocks:
		if b.piece in ["wall", "corner", "gate", "tower"]:
			T.ok(s.deploy_hole(0).encloses(b.rect.grow(GameData.DEPLOY_WALL_GAP)), "but not the town nor close to its %s" % b.piece)
	T.ok(not s.deploy_hole(1).has_area(), "the defender has no such hole")
	var garrison := s.group_ids(1, "inf")
	var c := s.inner.get_center()
	T.ok(
		s.deploy_line(1, garrison, c + Vector2(-10, -20), c + Vector2(-80, -20)),
		"across the barracks and out",
	)
	var room := s.inner.grow(0.001)
	for id in garrison:
		var p := s.units[id].pos
		T.ok(
			room.has_point(p) and not s.nav.is_blocked(p),
			"unit %d inside, on free ground: %s" % [id, p],
		)


func test_defender_line_on_wall_fills_spots() -> void:
	var s := _siege({ archer = 20, spearman = 30, rider = 10 })
	var ids := _all(s, 1)
	var wall := Rect2()
	for b in s.blocks: # the west wall south of the gate
		if (
			b.piece == "wall" and b.rect.size.y > b.rect.size.x
			and b.rect.position.x < s.inner.position.x
			and b.rect.position.y > s.gate_rect.position.y
		):
			wall = b.rect
	var a := Vector2(wall.get_center().x, wall.position.y)
	var b := Vector2(wall.get_center().x, wall.end.y)
	T.ok(s.deploy_line(1, ids, a, b), "a line along the west wall")
	var archers := _of(s, ids, "rng")
	var last_y := -INF
	for id in archers:
		var u := s.units[id]
		T.ok(u.on_wall and wall.has_point(u.pos), "archer %d on that wall: %s" % [id, u.pos])
		T.ok(u.pos.y >= last_y, "in order along the line")
		last_y = u.pos.y
		T.ok(Array(s.wall_spots).has(u.pos), "on a wall spot")
		T.eq(u.mods, GameData.WALL_TOP, "wall-top mods")
	for id in _of(s, ids, "inf"):
		T.ok(
			s.units[id].on_wall and wall.has_point(s.units[id].pos),
			"infantry %d on that wall too" % id,
		)
	for id in _of(s, ids, "cav"):
		var u := s.units[id]
		T.ok(not u.on_wall, "cavalry stays on the ground")
		T.ok(s.inner.grow(0.001).has_point(u.pos), "rider %d inside: %s" % [id, u.pos])
		T.ok(u.pos.x < s.inner.position.x + 10.0, "just behind the wall: %s" % u.pos)
	T.ok(s.group_ids(1, "rng").is_empty(), "the computer's group orders pass the archers up there by")


func test_tower_spots() -> void:
	var s := _siege({ archer = 10 }, CityLayouts.TOWN, 2)
	T.eq(s.tower_spots.size(), 2 * GameData.TOWER_SPOTS, "places on both towers")
	var tower := s.towers[0].pos
	T.ok(s.deploy_line(1, _all(s, 1), tower, tower), "a point on a tower")
	var up := 0
	for id in _all(s, 1):
		var u := s.units[id]
		T.ok(u.on_wall, "archer %d on a wall or tower" % id)
		up += 1 if _wall_rect(s, u.pos, "tower") else 0
	T.eq(up, GameData.TOWER_SPOTS, "the tower is full, the rest on the wall beside it")


func test_huge_garrison_deploys_inside() -> void:
	var s := _siege({ spearman = 900, archer = 300 }, CityLayouts.VILLAGE, 2)
	var ids := _all(s, 1)
	T.eq(ids.size(), 1200, "1200 defenders")
	var wall := s.blocks.filter(
		func(b: Dictionary) -> bool:
			return b.piece == "wall",
	)[0].rect as Rect2
	T.ok(
		s.deploy_line(
			1,
			ids,
			Vector2(wall.position.x + 2, wall.get_center().y),
			Vector2(wall.end.x - 2, wall.get_center().y),
		),
		"everybody on a line along a wall",
	)
	var room := s.inner.grow(0.001)
	var on_wall := 0
	for id in ids:
		var u := s.units[id]
		if u.on_wall:
			on_wall += 1
			T.ok(_wall_rect(s, u.pos), "unit %d on a wall or tower: %s" % [id, u.pos])
		else:
			T.ok(
				room.has_point(u.pos) and not s.nav.is_blocked(u.pos),
				"unit %d inside: %s" % [id, u.pos],
			)
	T.eq(on_wall, s.wall_spots.size() + s.tower_spots.size(), "every wall and tower place taken")


func test_mixed_classes_on_a_field_line() -> void:
	var s := _field({ spearman = 20, archer = 10, rider = 6 })
	var ids := _all(s, 0)
	var a := Vector2(55, 35)
	var b := Vector2(55, 65)
	T.ok(s.deploy_line(0, ids, a, b), "accepted")
	var zone := s.deploy_zone(0)
	var seen := { }
	for id in ids:
		var u := s.units[id]
		T.ok(zone.has_point(u.pos), "unit %d inside the zone: %s" % [id, u.pos])
		T.ok(rad_to_deg(absf(u.facing.angle_to(Vector2.RIGHT))) < 5.0, "unit %d faces east" % id)
		seen[u.pos.snapped(Vector2(0.05, 0.05))] = true
	T.eq(seen.size(), ids.size(), "nobody shares a spot")
	var band := _band(s, 0, ids[0])
	T.eq(band.width, 20, "the dragged width, for each class's row") # phase E Task 2: no "army" layout, a band is a regiment
	for cls in ["inf", "rng", "cav"]:
		T.eq(s.order_of(0, cls), BattleSim.Order.HOLD, "%s holds" % cls)
	var inf_x := 0.0
	var rng_x := 0.0
	for id in _of(s, ids, "inf"):
		inf_x += s.units[id].pos.x / 20.0
	for id in _of(s, ids, "rng"):
		rng_x += s.units[id].pos.x / 10.0
	T.ok(inf_x > rng_x, "the archers stand behind the infantry (west of it, the foe is east)")


func test_attacker_line_stays_out_of_the_town() -> void:
	var s := _siege({ spearman = 5 })
	var ids := _all(s, 0)
	var zone := s.deploy_zone(0)
	var hole := s.deploy_hole(0)
	var room := zone.grow(0.001) # has_point leaves the far edge out
	var a := Vector2(hole.position.x - 10.0, 90)
	var b := Vector2(hole.position.x - 10.0, 120)
	T.ok(s.deploy_line(0, ids, a, b), "accepted")
	var on_line := 0
	for id in ids:
		var u := s.units[id]
		T.ok(
			room.has_point(u.pos) and not s.nav.is_blocked(u.pos),
			"unit %d in the zone on free ground" % id,
		)
		T.ok(not u.on_wall, "an attacker never stands on a wall")
		on_line += 1 if Geometry2D.get_closest_point_to_segment(u.pos, a, b).distance_to(u.pos) < 0.5 else 0
		T.ok(u.facing.x > 0.9, "unit %d faces the town (east)" % id)
	T.eq(on_line, mini(ids.size(), 20), "the first rank stands on the line")
	var far := s.inner.get_center()
	T.ok(s.deploy_line(0, ids, far, far), "a point inside the town is accepted")
	for id in ids:
		T.ok(room.has_point(s.units[id].pos) and not hole.grow(-0.01).has_point(s.units[id].pos), "unit %d pulled out of the town" % id)
	var east := Vector2(hole.end.x + 15.0, s.inner.get_center().y)
	T.ok(s.deploy_line(0, ids, east, east), "behind the town is accepted")
	for id in ids:
		T.ok(s.units[id].pos.distance_to(east) < 15.0, "unit %d stands behind the town" % id)


func test_a_deep_block_fits_the_zone() -> void:
	var s := _field({ spearman = 400 })
	var ids := _all(s, 0)
	var a := Vector2(40, 50)
	var b := Vector2(40, 56) # 4 wide: 100 ranks of 1.4 m would be 140 m deep, the zone is 60 m
	T.ok(s.deploy_line(0, ids, a, b), "accepted")
	var zone := s.deploy_zone(0)
	var seen := { }
	for id in ids:
		T.ok(zone.has_point(s.units[id].pos), "unit %d inside the zone: %s" % [id, s.units[id].pos])
		seen[s.units[id].pos.snapped(Vector2(0.05, 0.05))] = true
	T.eq(seen.size(), ids.size(), "nobody piles up at the zone edge")
	var files := 0 # phase E Task 2: 400 men are seven regiments side by side; their files together were widened
	var seen_b := { }
	for id in ids:
		if not seen_b.has(s.units[id].band):
			seen_b[s.units[id].band] = true
			files += _band(s, 0, id).width
	T.ok(files > 4, "the ranks were widened (%d files)" % files)


func test_no_deploy_after_start() -> void:
	var s := _field()
	var ids := s.group_ids(0, "inf")
	T.ok(
		not s.deploy_line(0, s.group_ids(1, "inf"), Vector2(50, 50), Vector2(50, 50)),
		"not the enemy's units",
	)
	T.ok(not s.deploy_line(0, [] as Array[int], Vector2(50, 50), Vector2(50, 50)), "nobody")
	s.step()
	var at := s.units[ids[0]].pos
	T.ok(not s.deploy_line(0, ids, Vector2(20, 20), Vector2(20, 40)), "refused after one step")
	T.eq(s.units[ids[0]].pos, at, "nothing moved")


func test_a_shape_before_the_start_stands_at_once() -> void:
	var s := _field({ spearman = 40 })
	var ids := s.group_ids(0, "inf")
	T.ok(s.deploy_shape(0, ids, "square"), "shape taken before the first step")
	T.eq(_band(s, 0, ids[0]).shape, "square", "the band is a hollow square")
	var zone := s.deploy_zone(0)
	for id in ids:
		var u := s.units[id]
		T.eq(u.shape, "square", "unit %d in the square" % id)
		T.eq(u.pos, u.slot, "unit %d stands on its place, not walking there" % id)
		T.ok(zone.grow(0.01).has_point(u.pos), "unit %d in the deploy zone" % id)
	s.deploy_line(0, ids, Vector2(50, 40), Vector2(50, 60))
	T.eq(_band(s, 0, ids[0]).shape, "square", "placed again: still a square")
	T.ok(not s.deploy_shape(0, ids, "nonsense"), "unknown shape: nothing")
	s.step()
	T.ok(not s.deploy_shape(0, ids, "wedge"), "refused after one step")


func test_formation_plates_and_keys_work_in_deployment() -> void:
	var b := _start("field")
	T.ok(b.deploying, "placing the army")
	b.select_group("inf")
	b._slow_tick()
	_layout(b.hud.bar)
	var plate := b.hud.bar.plate(Controls.shape_action("wedge"))
	T.ok(plate.is_visible_in_tree() and not plate.disabled, "the formation plates show in deployment")
	_layout(b.hud._deploy)
	for a: StringName in [Controls.shape_action("line"), Controls.shape_action("wedge")]:
		T.ok(
			not b.hud.bar.plate(a).get_global_rect().intersects(b.hud._deploy.get_global_rect()),
			"the Start panel sits above the formation plate %s" % a,
		)
	T.ok(not b.hud.bar.plate(&"charge").is_visible_in_tree(), "the order plates still wait")
	b.run_order(Controls.shape_action("wedge"))
	T.eq(b.sim.shape_of(b.human, "inf"), "wedge", "a formation is taken before Start")
	T.eq(b.sim.time, 0.0, "and the battle has not begun")


func test_order_units_width_facing() -> void:
	var s := _field()
	var ids := s.group_ids(0, "inf")
	var p := Vector2(60, 50)
	s.order_units(0, ids, BattleSim.Order.HOLD, p, Vector2(0, 2), 5)
	var band := _band(s, 0, ids[0])
	T.eq(band.goal_facing, Vector2(0, 1), "the given facing") # phase E Task 2: the band wheels to it, marches to p
	T.eq(band.goal, p, "at the point")
	T.eq(band.width, 5, "the given width")
	s.step()
	var first := 0
	for id in ids:
		first += 1 if s.units[id].rank == 0 else 0
	T.eq(first, 5, "5 per rank")
	s.order_units(0, ids, BattleSim.Order.HOLD, p)
	T.eq(_band(s, 0, ids[0]).width, 5, "no width: the regiment keeps its files")

# ---------- the garrison panel (game/battle.gd, ui/battle_hud.gd) ----------


func _start(preset: String, controllers := []) -> Battle:
	var st := Presets.make(preset, 1)
	for i in controllers.size():
		st.sides[i].controller = controllers[i]
	var b: Battle = load("res://game/battle.tscn").instantiate()
	vp.add_child(b)
	b.start(st)
	b.group_slots = { 1: "inf", 2: "rng", 3: "cav", 4: "all", 5: "mage", 6: "siege" } # phase D2 Task 9: groups start empty; these tests use the class groups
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


func test_units_on_a_tower_are_drawn_on_top_of_it() -> void:
	var s := _siege({ archer = 10 }, CityLayouts.TOWN, 2)
	var v := BattleView.new()
	tree.root.add_child(v)
	v.setup(s, [Color.BLUE, Color.RED] as Array[Color])
	T.eq(v.ground_height_at(s.tower_spots[0]), GameData.TOWER_HEIGHT, "on the tower")
	T.eq(v.ground_height_at(s.wall_spots[0]), GameData.WALL_HEIGHT, "on the wall")
	v.free()


func test_a_human_defender_places_the_garrison_first() -> void:
	var b := _start("defence")
	T.ok(b.deploying, "defence: deploying")
	T.ok(b.hud.deploy_visible(), "the panel is shown")
	_frames(b, 30)
	T.eq(b.sim.time, 0.0, "the sim does not step while deploying")
	T.ok(_on_wall(b.sim, 0) > 0, "the archers start on the walls")
	T.eq(vp.gui_get_focus_owner(), b.hud.deploy_start_button(), "focus on Start the battle")
	_key(KEY_ENTER)
	T.ok(not b.deploying, "Start the battle ends deploying")
	T.ok(not b.hud.deploy_visible(), "the panel is gone")
	_frames(b, 30)
	T.ok(b.sim.time > 0.0, "the sim steps now")


func test_every_battle_with_a_person_deploys() -> void:
	var b := _start("siege")
	T.ok(b.deploying, "siege, human attacker: deploys too")
	T.ok(b.hud.deploy_visible(), "the panel")
	var c := _start("defence", ["ai", "ai"])
	T.ok(not c.deploying and not c.hud.deploy_visible(), "both sides computer: no panel")
	_frames(c, 5)
	T.ok(c.sim.time > 0.0, "it steps at once")
	var d := _start("siege", ["human", "human"])
	T.ok(d.deploying, "two human sides: deploying")
	_activate(d.hud.deploy_start_button())
	T.ok(not d.deploying, "and starts for both")


func test_orders_wait_until_the_battle_starts() -> void:
	var b := _start("defence")
	var before := b.sim.order_of(0, "inf")
	_key(KEY_F3) # charge
	T.eq(b.sim.order_of(0, "inf"), before, "no orders while placing the garrison")
	b._slow_tick()
	_layout(b.hud.bar)
	T.ok(not b.hud.bar.plate(&"charge").is_visible_in_tree(), "the order plates wait too")
	T.ok(not b.hud.bar.regiment_cards().is_empty(), "the cards select in deployment")
	for c in b.hud.bar.regiment_cards():
		T.ok(not c.get_global_rect().intersects(b.hud._deploy.get_global_rect()), "the Start panel sits above the cards")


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
	T.eq(seen, 2, "the panel has its title and Start")


func test_every_hud_panel_is_readable_and_on_screen() -> void:
	var b := _start("defence")
	b.hud.refresh(1.0)
	b.hud.set_pad(true)
	b.hud.set_pad(false)
	b.set_paused(true)
	b.hud.show_result(b.sim.result())
	for panel: Control in [b.hud.bar, b.hud._help, b.hud._result, b.hud._deploy]:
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
	T.eq(vp.gui_get_focus_owner(), b.hud.deploy_start_button(), "Start focused again")
