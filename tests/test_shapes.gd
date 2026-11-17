extends RefCounted
## Formation shapes (phase 3 Task 4): line, shield wall, loose. Spacing, speed, the damage rules, orders on bands, the keys,
## the order menu row and the help text.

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


func side(controller: String, units: Dictionary, at: Vector2) -> Dictionary:
	return { faction = "humans", controller = controller, hero = "", units = units, at = at }


func army(spears: int, archers := 0) -> BattleSim:
	var st := BattleSetup.new()
	st.seed = 5
	st.sides.append(side("human", { spearman = spears, archer = archers }, Vector2(60, 50)))
	st.sides.append(side("ai", { }, Vector2(150, 50)))
	return BattleSim.new(st)


## Hold every unit of `ids` at (60, 50) facing +x, `width` to a rank.
func hold(s: BattleSim, ids: Array[int], width := 10) -> void:
	s.order_units(0, ids, BattleSim.Order.HOLD, Vector2(60, 50), Vector2.RIGHT, width)
	s._orders_phase()


## Width (across the facing, y) and depth (x) of the slots of `ids`.
func extent(s: BattleSim, ids: Array[int]) -> Vector2:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for id in ids:
		lo = lo.min(s.units[id].slot)
		hi = hi.max(s.units[id].slot)
	return Vector2(hi.y - lo.y, hi.x - lo.x)


func speed_of(s: BattleSim, u: SimUnit) -> float:
	s._build_grids()
	s._think(u)
	return s._speed[u.id]


func unit(key: String, shape := "line") -> SimUnit:
	var u := SimUnit.from_data(key, 0, Vector2.ZERO, 0)
	u.shape = shape
	return u


func test_the_data_has_three_shapes_with_the_ruling_numbers() -> void:
	var sh: Dictionary = GameData.SHAPES
	T.eq(sh.keys(), ["line", "wall", "loose"], "line, wall, loose in this order")
	T.eq(sh.line.file, GameData.FORMATION_FILE, "line = today's file")
	T.eq(sh.line.row, GameData.FORMATION_ROW, "line = today's row")
	T.eq(sh.wall.classes, ["inf"], "wall is infantry only")
	T.eq([sh.wall.file, sh.wall.row], [1.0, 1.0], "wall spacing")
	T.eq([sh.wall.speed, sh.wall.ranged_in, sh.wall.charge_taken], [0.6, 0.5, 0.5], "wall numbers")
	T.ok(sh.wall.front_only, "wall protects the front only")
	T.eq([sh.loose.file, sh.loose.row], [3.0, 2.4], "loose spacing")
	T.eq([sh.loose.ranged_in, sh.loose.dmg_out], [0.6, 0.8], "loose numbers")
	for k: String in sh:
		T.ok(sh[k].name != "", k + " has a name")


func test_a_wall_stands_narrower_and_shallower_than_a_line() -> void:
	var s := army(40)
	var ids := s.group_ids(0, "inf")
	hold(s, ids)
	var line := extent(s, ids)
	T.near(line.x, 9 * GameData.SHAPES.line.file, 0.01, "line width: 10 files")
	T.near(line.y, 3 * GameData.SHAPES.line.row, 0.01, "line depth: 4 ranks")
	s.set_shape(0, ids, "wall")
	s._orders_phase()
	var wall := extent(s, ids)
	T.near(wall.x, 9 * GameData.SHAPES.wall.file, 0.01, "wall width")
	T.near(wall.y, 3 * GameData.SHAPES.wall.row, 0.01, "wall depth")
	T.ok(wall.x < line.x and wall.y < line.y, "narrower and shallower")
	s.set_shape(0, ids, "loose")
	s._orders_phase()
	var loose := extent(s, ids)
	T.near(loose.x, 9 * 3.0, 0.01, "loose stands 3.0 m apart")
	T.ok(loose.x > line.x and loose.y > line.y, "wider and deeper than the line")


func test_a_wall_walks_at_six_tenths() -> void:
	var s := army(12)
	var ids := s.group_ids(0, "inf")
	hold(s, ids)
	var u := s.units[ids[0]]
	var base := speed_of(s, u)
	s.set_shape(0, ids, "wall")
	T.near(speed_of(s, u), base * GameData.SHAPES.wall.speed, 0.0001, "walking speed x0.6")
	s.set_shape(0, ids, "line")
	T.near(speed_of(s, u), base, 0.0001, "line: normal again")


func test_an_archer_in_the_selection_stays_in_line() -> void:
	var s := army(12, 6)
	var all := s.group_ids(0, "all")
	hold(s, all)
	s.set_shape(0, all, "wall")
	for id in all:
		var u := s.units[id]
		T.eq(u.shape, "wall" if u.cls == "inf" else "line", "%s of class %s" % [u.key, u.cls])
	T.eq(s.shape_of(0, "inf"), "wall", "the spearmen are in a wall")
	T.eq(s.shape_of(0, "rng"), "line", "the archers are in a line")
	T.eq(s.shape_of(0, "all"), "", "a mixed group has no one shape")
	T.eq(s.shape_of(0, "cav"), "", "no cavalry: no shape")


func test_a_wall_takes_half_an_arrow() -> void:
	var a := unit("archer")
	var t := unit("spearman")
	var line := Combat.damage(a, t)
	t.shape = "wall"
	T.near(Combat.damage(a, t), line * GameData.SHAPES.wall.ranged_in, 0.0001, "x0.5")
	t.shape = "loose"
	T.near(Combat.damage(a, t), line * GameData.SHAPES.loose.ranged_in, 0.0001, "loose x0.6")


## `t` at the origin facing +x, `a` hits it from `from`, having run.
func charge_into(t: SimUnit, from: Vector2, charge := 2.6) -> float:
	var a := unit("charger")
	a.charge = charge
	a.run = 10.0
	a.pos = from
	t.facing = Vector2.RIGHT
	t.run = 2.0 # moving: infantry that stands still would brace
	var side := Combat.hit_side(a, t)
	T.ok(Combat.charge_applies(a, t, side), "the charge lands")
	return Combat.damage(a, t, side)


func test_a_wall_halves_the_charge_bonus_from_the_front_only() -> void:
	var line := unit("spearman")
	var wall := unit("spearman", "wall")
	var front := Vector2(2, 0)
	var flank := Vector2(0, 2)
	var rear := Vector2(-2, 0)
	var base := Combat.hit_multiplier(unit("charger"), line) # same for both
	var dmg: float = unit("charger").dmg
	T.near(charge_into(line, front), dmg * base * 2.6, 0.0001, "line, front: x2.6")
	T.near(charge_into(wall, front), dmg * base * 1.3, 0.0001, "wall, front: x1.3")
	T.near(charge_into(wall, flank), charge_into(line, flank), 0.0001, "wall, flank: unprotected")
	T.near(charge_into(wall, rear), charge_into(line, rear), 0.0001, "wall, rear: unprotected")
	T.near(charge_into(wall, front, 1.4), dmg * base * 1.0, 0.0001, "never below x1: max(1, c x 0.5)")


func test_loose_hits_for_eight_tenths_in_melee() -> void:
	var line := unit("spearman")
	var loose := unit("spearman", "loose")
	var t := unit("swarm")
	t.pos = Vector2(1, 0)
	line.pos = Vector2.ZERO
	loose.pos = Vector2.ZERO
	T.near(
		Combat.damage(loose, t),
		Combat.damage(line, t) * GameData.SHAPES.loose.dmg_out,
		0.0001,
		"x0.8",
	)
	var archer := unit("archer", "loose")
	T.near(Combat.damage(archer, t), Combat.damage(unit("archer"), t), 0.0001, "arrows are not melee damage")


func test_the_shape_reaches_the_hit_through_the_sim() -> void:
	var st := BattleSetup.new()
	st.seed = 3
	st.sides.append(side("human", { spearman = 1, archer = 1 }, Vector2(40, 50)))
	st.sides.append(side("ai", { }, Vector2(150, 50)))
	var s := BattleSim.new(st)
	var sp: SimUnit
	var ar: SimUnit
	for u in s.units:
		if u.key == "spearman":
			sp = u
		elif u.key == "archer":
			ar = u
	sp.pos = Vector2(40, 50)
	ar.pos = Vector2(60, 50)
	sp.hp = 1000.0
	sp.max_hp = 1000.0
	sp.shape = "wall"
	var plain := 0.0
	ar.cooldown = 0.0
	var before := sp.hp
	s._hit(ar, sp)
	var walled := before - sp.hp
	sp.shape = "line"
	before = sp.hp
	s._hit(ar, sp)
	plain = before - sp.hp
	T.near(walled, plain * 0.5, 0.0001, "the sim's hit applies the wall's half")


func test_a_charge_order_after_a_wall_puts_the_band_back_in_line() -> void:
	var s := army(12)
	var ids := s.group_ids(0, "inf")
	hold(s, ids)
	s.set_shape(0, ids, "wall")
	T.eq(s.shape_of(0, "inf"), "wall", "set")
	s.order_units(0, ids, BattleSim.Order.CHARGE)
	T.eq(s.shape_of(0, "inf"), "line", "charge: line")
	hold(s, ids)
	s.set_shape(0, ids, "loose")
	s.order_units(0, ids, BattleSim.Order.FOLLOW)
	T.eq(s.shape_of(0, "inf"), "line", "follow: line")
	hold(s, ids)
	s.set_shape(0, ids, "wall")
	s.halt_units(0, ids)
	T.eq(s.shape_of(0, "inf"), "line", "halt: line")


func test_a_new_hold_keeps_the_shape() -> void:
	var s := army(12, 6)
	var all := s.group_ids(0, "all")
	hold(s, all)
	s.set_shape(0, all, "wall")
	var inf := s.group_ids(0, "inf")
	s.order_units(0, inf, BattleSim.Order.HOLD, Vector2(90, 30), Vector2.LEFT, 6) # a reposition
	T.eq(s.shape_of(0, "inf"), "wall", "moved: still a wall")
	s.order_units(0, all, BattleSim.Order.HOLD, Vector2(70, 60), Vector2.RIGHT) # the whole army, mixed classes
	T.eq(s.shape_of(0, "inf"), "wall", "the army moved: the spearmen are still a wall")
	T.eq(s.shape_of(0, "rng"), "line", "and the archers still a line")
	s.set_shape(0, s.group_ids(0, "inf"), "loose")
	s.order_units(0, inf, BattleSim.Order.HOLD, Vector2(50, 50), Vector2.RIGHT)
	T.eq(s.shape_of(0, "inf"), "loose", "loose is kept too")


func test_a_hold_given_to_bands_of_different_shapes_ends_in_line() -> void:
	var s := army(12)
	var ids := s.group_ids(0, "inf")
	hold(s, ids)
	var wall: Array[int] = ids.slice(0, 6)
	s.set_shape(0, wall, "wall")
	T.eq(s.shape_of(0, "inf"), "", "a wall and a line")
	s.order_units(0, ids, BattleSim.Order.HOLD, Vector2(70, 50), Vector2.RIGHT)
	T.eq(s.shape_of(0, "inf"), "line", "one Hold for both: line")
	s.set_shape(0, wall, "wall")
	s.set_shape(0, ids.slice(6), "loose")
	s.order_units(0, ids, BattleSim.Order.HOLD, Vector2(70, 50), Vector2.RIGHT)
	T.eq(s.shape_of(0, "inf"), "line", "a wall and a loose band: line")


func test_the_deployment_line_keeps_the_shape() -> void:
	var s := army(12)
	var ids := s.group_ids(0, "inf")
	hold(s, ids)
	s.set_shape(0, ids, "wall")
	var z := s.deploy_zone(0)
	T.ok(s.deploy_line(0, ids, z.get_center() + Vector2(0, -6), z.get_center() + Vector2(0, 6)), "placed")
	T.eq(s.shape_of(0, "inf"), "wall", "deployed again: still a wall")


func test_a_shape_on_part_of_a_band_splits_it() -> void:
	var s := army(12)
	var ids := s.group_ids(0, "inf")
	s.order_units(0, ids, BattleSim.Order.HOLD, Vector2(70, 40), Vector2(0, -1), 6)
	var old: int = s.units[ids[0]].band
	var before: Dictionary = s.sides[0].bands[old].duplicate()
	var half: Array[int] = ids.slice(0, 6)
	s.set_shape(0, half, "wall")
	var nb: int = s.units[half[0]].band
	T.ok(nb != old, "a new band")
	for id in half:
		T.eq(s.units[id].band, nb, "selected unit %d is in it" % id)
	for id in ids.slice(6):
		T.eq(s.units[id].band, old, "unselected unit %d stays" % id)
	var b: Dictionary = s.sides[0].bands[nb]
	T.eq(b.order, BattleSim.Order.HOLD, "order kept")
	T.eq(b.anchor, before.anchor, "anchor kept")
	T.eq(b.facing, before.facing, "facing kept")
	T.eq(b.width, before.width, "width kept")
	T.eq(b.shape, "wall", "new band is a wall")
	T.eq(s.sides[0].bands[old].get("shape", "line"), "line", "the rest stay in line")
	T.eq(s.sides[0].bands[old].anchor, before.anchor, "the rest keep their anchor")
	T.eq(s.shape_of(0, "inf"), "", "the group now differs")


func test_a_whole_band_changes_in_place_and_a_routed_member_stays_in_it() -> void:
	var s := army(12)
	var ids := s.group_ids(0, "inf")
	hold(s, ids)
	var band: int = s.units[ids[0]].band
	var next: int = s.sides[0].next_band
	s.units[ids[0]].routed = true # a routed unit ignores the order and stays in its band
	s.set_shape(0, ids, "wall")
	T.eq(s.sides[0].next_band, next, "no new band: every unit still under orders was selected")
	T.eq(s.sides[0].bands[band].shape, "wall", "the band is a wall")
	T.eq(s.units[ids[0]].band, band, "the routed unit is still in its band")
	# part of the band selected, the routed one with them: it stays where it is
	var s2 := army(12)
	var ids2 := s2.group_ids(0, "inf")
	hold(s2, ids2)
	var band2: int = s2.units[ids2[0]].band
	s2.units[ids2[0]].routed = true
	s2.set_shape(0, ids2.slice(0, 6), "wall")
	T.eq(s2.units[ids2[0]].band, band2, "routed and selected: not moved")
	T.ok(s2.units[ids2[1]].band != band2, "the rest of the selection moved")


func test_a_routed_unit_drops_the_shape_and_takes_it_again_when_it_rallies() -> void:
	var s := army(12)
	var ids := s.group_ids(0, "inf")
	hold(s, ids)
	s.set_shape(0, ids, "wall")
	var u := s.units[ids[0]]
	var band: int = u.band
	var wall_speed := speed_of(s, u)
	s._rout(u)
	T.eq(u.shape, "line", "a routed unit is in no shape")
	T.eq(u.band, band, "it stays in its band")
	T.near(s._speed[u.id], wall_speed / GameData.SHAPES.wall.speed, 0.0001, "it runs at the line's speed")
	var a := unit("archer")
	T.near(Combat.damage(a, u), Combat.damage(a, unit("spearman")), 0.0001, "an arrow does full damage to it")
	s.set_shape(0, ids, "loose") # the order changes the band; the runner stays out of it
	T.eq(u.shape, "line", "a shape order does not put it back in a shape")
	s.set_shape(0, ids, "wall")
	u.routed = false # rallied: the next think puts it back in its band's shape
	s._think(u)
	T.eq(u.shape, "wall", "rallied: back in the wall")
	T.near(s._speed[u.id], wall_speed, 0.0001, "at the wall's speed again")


func test_a_shape_on_a_band_that_does_not_hold_halts_it_first() -> void:
	var s := army(12)
	var ids := s.group_ids(0, "inf") # new units are in a FOLLOW band
	T.eq(s.order_of(0, "inf"), BattleSim.Order.FOLLOW, "following")
	s.set_shape(0, ids, "wall")
	T.eq(s.order_of(0, "inf"), BattleSim.Order.HOLD, "holds where it stands")
	T.eq(s.shape_of(0, "inf"), "wall", "as a wall")


func test_nothing_happens_for_an_unknown_shape_an_empty_or_a_dead_selection() -> void:
	var s := army(12)
	var ids := s.group_ids(0, "inf")
	hold(s, ids)
	var bands: Dictionary = s.sides[0].bands.duplicate(true)
	var next: int = s.sides[0].next_band
	s.set_shape(0, ids, "phalanx")
	s.set_shape(0, [] as Array[int], "wall")
	for id in ids:
		s.units[id].dead = true
	s.set_shape(0, ids, "wall")
	T.eq(s.sides[0].bands, bands, "bands unchanged")
	T.eq(s.sides[0].next_band, next, "no band made")
	for id in ids:
		T.eq(s.units[id].shape, "line", "still line")


func test_the_shape_keys_are_keyboard_only() -> void:
	var keys := [KEY_F5, KEY_F6, KEY_F7]
	var i := 0
	for k: String in GameData.SHAPES:
		var a := "shape_" + k
		T.ok(InputMap.has_action(a), a + " exists")
		var evs := InputMap.action_get_events(a)
		T.eq(evs.size(), 1, a + " has one event")
		T.ok(evs[0] is InputEventKey, a + " is a key, no gamepad event")
		T.eq((evs[0] as InputEventKey).physical_keycode, keys[i], a + " key")
		i += 1


func _press(key: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = key
		e.keycode = key
		e.pressed = down
		vp.push_input(e, true)


func _battle() -> Battle:
	var b: Battle = load("res://game/battle.tscn").instantiate()
	vp.add_child(b)
	b.start(Presets.make("skirmish", 1))
	b._deploy_done()
	return b


func test_f5_f6_f7_set_the_shape_of_the_selection_and_the_menu_shows_it() -> void:
	var b := _battle()
	b.select_group("inf")
	b.order(BattleSim.Order.HOLD, b.sim.units[b.selection[0]].pos)
	_press(KEY_F6)
	T.eq(b.sim.shape_of(0, "inf"), "wall", "F6: shield wall")
	b.hud.refresh(1.0)
	T.ok(b.hud._rows["inf"].text.contains("Hold, Shield wall"), "row: " + b.hud._rows["inf"].text)
	_press(KEY_F7)
	T.eq(b.sim.shape_of(0, "inf"), "loose", "F7: loose")
	b.hud.refresh(1.0)
	T.ok(b.hud._rows["inf"].text.contains("Hold, Loose"), "row: " + b.hud._rows["inf"].text)
	_press(KEY_F5)
	T.eq(b.sim.shape_of(0, "inf"), "line", "F5: line")
	b.hud.refresh(1.0)
	T.ok(not b.hud._rows["inf"].text.contains("Line"), "a line is not repeated in the row")
	T.ok(b.hud._rows["inf"].text.contains("Hold"), "row: " + b.hud._rows["inf"].text)


func test_the_help_names_the_three_shapes_with_their_numbers() -> void:
	var pages := BattleHud.help_pages()
	var page := pages[4]
	T.ok(page.contains("SHAPES"), "a SHAPES paragraph on page 5")
	for k: String in GameData.SHAPES:
		T.ok(page.contains(GameData.SHAPES[k].name), "names " + k)
	var sh: Dictionary = GameData.SHAPES
	T.ok(page.contains("x%.1f speed" % sh.wall.speed), "wall speed")
	T.ok(page.contains("x%.1f" % sh.wall.ranged_in), "wall arrows")
	T.ok(page.contains("x%.1f" % sh.wall.charge_taken), "wall charge")
	T.ok(page.contains("x%.1f" % sh.loose.dmg_out), "loose melee")
	T.ok(page.contains("%.1f m" % sh.loose.file), "loose spacing")
	T.ok(page.contains("F5") and page.contains("F6") and page.contains("F7"), "the keys")
	T.ok(not page.contains("A Hold order"), "a Hold does not reset the shape")
	T.ok(page.contains("a new Hold order") and page.contains("keeps its shape"), "the Hold rule")
	for k: String in GameData.SHAPES: # the help names the key the action is bound to
		var ev := InputMap.action_get_events(Controls.shape_action(k))[0] as InputEventKey
		T.ok(page.contains("%s %s" % [OS.get_keycode_string(ev.physical_keycode), sh[k].name]), "key of " + k)
