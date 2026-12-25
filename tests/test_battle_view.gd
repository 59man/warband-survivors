extends RefCounted
## BattleView: terrain nodes, ground, events played once per sim step, missiles, hold markers. Needs the tree.

const STEP := 1.0 / 30.0


## Stands in for UnitRenderer and counts what reaches it.
class StubRenderer extends Node3D:
	var struck: Array[Dictionary] = []
	var syncs := 0
	var plays := 0
	var deaths: Array[int] = [] # ids of the death events it was given
	var hits: Array[Dictionary] = [] # the hit events it was given


	func setup(_colours: Array[Color]) -> void:
		pass


	func sync(_units: Array[SimUnit], _blend: float, _dt: float, _sim_time: float) -> void:
		syncs += 1


	func play(event: Dictionary) -> void:
		plays += 1
		if event.kind == "hit":
			hits.append(event)
		if event.kind == "death":
			deaths.append(event.id)


var tree: SceneTree
var sim: BattleSim
var view: BattleView
var stub: StubRenderer


func needs_tree() -> bool:
	return true


func setup() -> void:
	sim = BattleSim.new(Presets.make("skirmish", 1))
	view = BattleView.new()
	stub = StubRenderer.new()
	view.renderer = stub
	tree.root.add_child(view)
	view.setup(sim, [Color.BLUE, Color.RED] as Array[Color])


func teardown() -> void:
	view.free()


func events(list: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.assign(list)
	return out


func test_one_terrain_node_per_feature_at_its_position():
	T.eq(view.terrain_nodes.size(), sim.terrain.size(), "one node per feature")
	T.ok(sim.terrain.size() > 0, "the preset has terrain")
	var kinds := { }
	for i in sim.terrain.size():
		var f: Dictionary = sim.terrain[i]
		var n: Node3D = view.terrain_nodes[i]
		T.near(n.position.x, f.pos.x, 0.001, "x of feature %d" % i)
		T.near(n.position.z, f.pos.y, 0.001, "z of feature %d" % i)
		T.ok(n.get_child_count() > 0, "feature %d draws something" % i)
		kinds[f.kind] = true
	T.eq(kinds.size(), 3, "all three kinds present")


func test_ground_covers_the_arena():
	var ground: MeshInstance3D = view.ground
	T.ok(ground != null, "has ground")
	var size: Vector2 = (ground.mesh as PlaneMesh).size
	T.ok(size.x >= sim.arena.size.x and size.y >= sim.arena.size.y, "ground at least arena sized")
	T.near(ground.position.x, sim.arena.get_center().x, 0.001, "centred x")
	T.near(ground.position.z, sim.arena.get_center().y, 0.001, "centred z")


func test_sync_forwards_every_call_and_plays_events_once_per_step():
	sim.time = 1.0
	sim.events = events(
		[
			{ kind = "hit", attacker = 0, target = 1, ranged = false, charged = false },
			{ kind = "death", id = 1 },
		]
	)
	view.sync(0.3, 0.016)
	view.sync(0.9, 0.016)
	T.eq(stub.syncs, 2, "renderer synced every call")
	T.eq(stub.plays, 2, "each event played once for two syncs in one step")
	sim.time += STEP # the next step, one new event
	sim.events = events([{ kind = "death", id = 2 }])
	view.sync(0.0, 0.016)
	view.sync(0.5, 0.016)
	T.eq(stub.plays, 3, "the new step's event played once")
	view.sync(1.0, 0.016)
	T.eq(stub.plays, 3, "nothing replayed")


## A unit of `view`'s sim whose block has a missile (a shooter), and one foe of it.
func _shooter() -> SimUnit:
	for u in sim.units:
		if GameData.UNITS[u.key].has("missile"):
			return u
	return null


func test_ranged_hit_launches_a_missile_that_lands_and_is_reused():
	var sh := _shooter()
	T.ok(sh != null, "the preset has a shooter")
	var foe: SimUnit = sim.units[0] if sim.units[0].side != sh.side else sim.units[sim.units.size() - 1]
	var miss: Missiles = view.missiles
	sim.time = 1.0
	sim.events = events([{ kind = "hit", attacker = sh.id, target = foe.id, ranged = false, charged = false }])
	view.sync(1.0, 0.016)
	T.eq(miss.in_flight(), 0, "melee hit has no missile")
	sim.time = 2.0
	sim.events = events([{ kind = "hit", attacker = sh.id, target = foe.id, ranged = true, charged = false }])
	view.sync(1.0, 0.016)
	T.eq(miss.in_flight(), 1, "ranged hit has a missile")
	view.sync(1.0, 5.0)
	T.eq(miss.in_flight(), 0, "gone after its flight")
	sim.time = 3.0
	view.sync(1.0, 0.016) # same events list again, but a new step
	T.eq(miss.in_flight(), 1, "a missile again")


func _foe_of(sh: SimUnit) -> SimUnit:
	return sim.units[0] if sim.units[0] != sh else sim.units[1] # the preset starts with one side's units only


func _shot_events(sh: SimUnit, foe: SimUnit) -> Array[Dictionary]:
	return events([
		{ kind = "hit", attacker = sh.id, target = foe.id, ranged = true, charged = false },
		{ kind = "death", id = foe.id },
	])


## Phase 10 Part 1 Task 2: a unit a missile kills stands (the renderer is held off) until the missile lands.
func test_a_missiles_target_falls_when_it_lands():
	var sh := _shooter()
	var foe := _foe_of(sh)
	sim.time = 1.0
	sim.events = _shot_events(sh, foe)
	view.sync(1.0, 0.016)
	T.eq(stub.deaths.size(), 0, "no fall while the missile flies")
	T.ok(view._held_deaths.has(foe.id), "the death is held")
	view.sync(1.0, 0.016)
	T.eq(stub.deaths.size(), 0, "still flying, still standing")
	view.sync(1.0, 5.0)
	T.eq(stub.deaths, [foe.id] as Array[int], "it falls once the missile landed")
	T.ok(view._held_deaths.is_empty(), "nothing held any more")
	view.sync(1.0, 5.0)
	T.eq(stub.deaths.size(), 1, "never twice")


func test_a_melee_kill_falls_at_once():
	var sh := _shooter()
	var foe := _foe_of(sh)
	sim.time = 1.0
	sim.events = events([
		{ kind = "hit", attacker = sh.id, target = foe.id, ranged = false, charged = false },
		{ kind = "death", id = foe.id },
	])
	view.sync(1.0, 0.016)
	T.eq(stub.deaths, [foe.id] as Array[int], "played at once")
	T.ok(view._held_deaths.is_empty(), "nothing held")


func test_each_step_of_a_frame_holds_its_own_death():
	var sh := _shooter()
	var foes: Array[SimUnit] = []
	for u in sim.units:
		if u != sh and foes.size() < 2:
			foes.append(u)
	sim.time = 1.0
	var both := _shot_events(sh, foes[0])
	both.append_array(_shot_events(sh, foes[1]))
	view.sync(1.0, 0.016, both)
	T.eq(stub.deaths.size(), 0, "both held")
	T.eq(view.missiles.in_flight(), 2, "two missiles fly")
	view.sync(1.0, 5.0)
	T.eq(stub.deaths.size(), 2, "both fall after their flights")


func test_two_missiles_on_one_target_let_it_fall_once():
	var sh := _shooter()
	var foe := _foe_of(sh)
	sim.time = 1.0
	var evs := _shot_events(sh, foe)
	evs.insert(1, evs[0].duplicate())
	view.sync(1.0, 0.016, evs)
	T.eq(view.missiles.in_flight(), 2, "two missiles")
	view.sync(1.0, 5.0)
	T.eq(stub.deaths, [foe.id] as Array[int], "one fall")


func test_a_shot_never_drawn_holds_no_death():
	var sh := _shooter()
	var foe := _foe_of(sh)
	sim.time = 1.0
	foe.pos = sh.pos # point blank: no missile is drawn
	sim.events = _shot_events(sh, foe)
	view.sync(1.0, 0.016)
	T.eq(view.missiles.in_flight(), 0, "nothing flies")
	T.eq(stub.deaths, [foe.id] as Array[int], "it falls at once")


func test_flush_deaths_plays_every_held_death_and_free_leaks_nothing():
	var sh := _shooter()
	var foe := _foe_of(sh)
	sim.time = 1.0
	sim.events = _shot_events(sh, foe)
	view.sync(1.0, 0.016)
	T.eq(stub.deaths.size(), 0, "held")
	view.flush_deaths()
	T.eq(stub.deaths, [foe.id] as Array[int], "flush plays it")
	view.flush_deaths()
	T.eq(stub.deaths.size(), 1, "and only once")
	view.sync(1.0, 5.0)
	T.eq(stub.deaths.size(), 1, "the landing adds none")
	sim.time = 2.0
	sim.events = _shot_events(sh, _foe_of(sh))
	view.sync(1.0, 0.016) # held again, then the view is freed by teardown with a death held


## A held unit the sim has dead stays drawn standing (real renderer), then falls on the death event.
func test_the_real_renderer_keeps_a_held_dead_unit_standing():
	var r := UnitRenderer.new()
	var v := BattleView.new()
	v.renderer = r
	tree.root.add_child(v)
	v.setup(sim, [Color.BLUE, Color.RED] as Array[Color])
	var sh := _shooter()
	var foe := _foe_of(sh)
	sim.time = 1.0
	v.sync(1.0, 0.016)
	foe.dead = true
	sim.time = 2.0
	sim.events = _shot_events(sh, foe)
	v.sync(1.0, 0.016)
	T.ok(r._slots[foe.id].dying < 0.0, "the dead unit still stands while the missile flies")
	v.sync(1.0, 5.0) # the missile lands, the fall starts
	T.ok(not r._slots.has(foe.id) or r._slots[foe.id].dying >= 0.0, "it falls after the landing")
	v.free()


## Phase 10 Part 1: a hero's melee hit says ranged (reach over RANGED_REACH) but it has no missile: nothing flies.
func test_a_hero_blow_launches_no_missile():
	var hero: SimUnit = null
	for u in sim.units:
		if u.cls == "hero":
			hero = u
			break
	T.ok(hero != null, "a hero stands in the preset")
	sim.time = 1.0
	sim.events = events([{ kind = "hit", attacker = hero.id, target = 1, ranged = true, charged = false }])
	view.sync(1.0, 0.016)
	T.eq(view.missiles.in_flight(), 0, "no missile for a hero")


## BUG-11: a boulder's dust puff is round stone, also after a missile has flown.
func test_rock_dust_puffs_after_a_missile():
	var sh := _shooter()
	sim.time = 1.0
	sim.events = events([{ kind = "hit", attacker = sh.id, target = 1 if sh.id != 1 else 0, ranged = true, charged = false }])
	view.sync(1.0, 0.016)
	T.eq(view.missiles.in_flight(), 1, "a missile flies")
	var before := view.get_child_count()
	view._show_rock({ at = Vector2(10, 10) })
	var p: CPUParticles3D = view.get_child(view.get_child_count() - 1)
	T.eq(view.get_child_count(), before + 1, "one puff added")
	T.ok(p.mesh is QuadMesh, "the puff is a soft card")


func mark(p: Vector2, f: Vector2) -> Dictionary:
	return { anchor = p, facing = f }


func test_hold_marks_placed_oriented_reused_and_cleared():
	T.eq(view.hold_markers(0).size(), 0, "no marker yet")
	view.set_hold_marks(0, [mark(Vector2(30, 40), Vector2.RIGHT)])
	var m: MeshInstance3D = view.hold_markers(0)[0]
	T.ok(m.visible, "marker shown")
	T.near(m.position.x, 30.0, 0.001, "x")
	T.near(m.position.z, 40.0, 0.001, "z")
	T.near(m.basis.z.normalized().x, 1.0, 0.01, "points along facing")
	view.set_hold_marks(0, [mark(Vector2(10, 10), Vector2.DOWN)])
	T.ok(view.hold_markers(0)[0] == m, "same node reused")
	T.near(m.position.x, 10.0, 0.001, "moved")
	T.near(m.basis.z.normalized().z, 1.0, 0.01, "turned")
	view.set_hold_marks(1, [mark(Vector2(50, 50), Vector2.LEFT)])
	T.ok(view.hold_markers(1)[0] != m, "markers per side")
	view.set_hold_marks(0, [mark(Vector2(1, 1), Vector2.UP), mark(Vector2(5, 5), Vector2.UP)])
	T.eq(view.hold_markers(0).size(), 2, "one per mark")
	view.set_hold_marks(0, [])
	T.ok(not m.visible and not view.hold_markers(0)[1].visible, "cleared markers hidden")
	view.set_hold_marks(0, [mark(Vector2(1, 1), Vector2.UP)])
	T.ok(m.visible, "shown again")


func test_real_renderer_is_created_when_none_injected():
	var v := BattleView.new()
	tree.root.add_child(v)
	v.setup(sim, [Color.BLUE, Color.RED] as Array[Color])
	T.ok(v.renderer is UnitRenderer, "default renderer")
	v.sync(0.5, 0.016)
	T.ok(v.renderer.visible_count() > 0, "units drawn")
	v.free()


func test_ground_height_follows_the_hill_mound():
	var st := Presets.make("skirmish", 1)
	st.terrain = [{ kind = "hill", pos = Vector2(50, 50), r = 10.0 }] # only this hill, so nothing overlaps it
	var v := BattleView.new()
	v.renderer = StubRenderer.new()
	tree.root.add_child(v)
	v.setup(BattleSim.new(st), [Color.BLUE, Color.RED] as Array[Color])
	T.near(v.ground_height_at(Vector2(50, 50)), BattleView.HILL_HEIGHT.x, 0.001, "top of the mound")
	var edge := TerrainShape.radius(TerrainShape.outline(st.terrain[0]), Vector2.RIGHT) # uneven (phase 10 Part 4)
	T.near(
		v.ground_height_at(Vector2(50 + edge * 0.5, 50)),
		BattleView.HILL_HEIGHT.x * pow(0.75, 1.5),
		0.001,
		"half way out",
	)
	T.near(v.ground_height_at(Vector2(60.5, 50)), 0.0, 0.001, "outside the hill")
	T.ok(BattleView._hill_height(90.0) > BattleView.HILL_HEIGHT.x * 2.0, "a long ridge stands higher")
	v.free()


func banner(key: int, state := 0, side := 0, icon := "spear") -> Dictionary:
	return { key = key, side = side, pos = Vector2(10 * key, 10), icon = icon, state = state }


func test_banners_one_per_band_reused_hidden_and_coloured_by_state() -> void:
	var list: Array[Dictionary] = [banner(1), banner(2, 1), banner(3, 2, 1, "bow")]
	view.set_banners(list, { })
	T.eq(view.banner_count(), 3, "one per band")
	T.eq(view.banner_edge(1), BattleView.BANNER_EDGE, "calm edge")
	T.eq(view.banner_edge(2), BattleView.WAVER_COLOUR, "amber when wavering")
	T.eq(view.banner_edge(3), BattleView.ROUT_COLOUR, "red when routed")
	var node: Node3D = view.banner_node(1)
	view.set_banners(list, { 1: true, 3: true })
	T.eq(view.banner_edge(1), BattleView.BANNER_GOLD, "gold when selected")
	T.eq(view.banner_edge(3), BattleView.ROUT_COLOUR, "red outranks gold")
	T.ok(view.banner_node(1) == node, "same node reused")
	T.near(node.position.x, 10.0, 0.001, "at the band")
	T.ok(view.banner_texture(1) != view.banner_texture(3), "icon and colour pick the picture")
	T.ok(view.banner_texture(1) == view.banner_texture(2), "one picture per icon and colour")
	var runs := banner(4, 2)
	var falls := banner(5, 2)
	falls.troop = "swarm"
	view.set_banners([list[0], list[1], runs, falls] as Array[Dictionary], { })
	T.ok(view._banners[2].sign.visible, "a wavering band has a mark of its own shape (owner note 23)")
	T.ok(view._banners[1].sign == null, "a steady one has none")
	T.ok(view.banner_texture(4) != view.banner_texture(1), "a routed band's picture is another: the torn white flag")
	T.ok(view.banner_texture(5) != view.banner_texture(4), "the Dead's cracks, not the white flag")
	var red: Color = view._banners[4].frame.modulate
	OS.delay_msec(200)
	view._follow_banners(0.2)
	T.ok(view._banners[4].frame.modulate != red, "and its frame flashes")
	view.set_banners([banner(2, 0)] as Array[Dictionary], { })
	T.ok(not view._banners[2].sign.visible, "steady again: the mark goes")
	view.set_banners(list, { 1: true, 3: true })
	view.set_banners([list[0]] as Array[Dictionary], { })
	T.eq(view.banner_count(), 1, "banners of gone bands are dropped")
	list[0].doing = "fight"
	view.set_banners([list[0]] as Array[Dictionary], { })
	view._follow_banners(10.0)
	T.near(view.banner_node(1).scale.x, BattleView.BANNER_MELEE, 0.01, "small in a melee")
	list[0].doing = "march"
	view.set_banners([list[0]] as Array[Dictionary], { })
	view._follow_banners(10.0)
	T.near(view.banner_node(1).scale.x, 1.0, 0.01, "and whole again")
	view.set_banners([] as Array[Dictionary], { })
	T.eq(view.banner_count(), 0, "cleared")


func test_flag_bars_show_the_men_left_and_only_ones_own_morale() -> void:
	T.eq(view._bars_cell(1.0, -1.0).position.y, 0.0, "a foe's flag has no morale bar")
	T.ok(view._bars_cell(1.0, 0.0).position.y > 0.0, "one's own has, empty at 0")
	T.ok(view._bars_cell(0.01, -1.0).position.x > 0.0, "a last man still shows")
	var tex := Rect2(Vector2.ZERO, view._bars_tex().get_size())
	for men: float in [0.0, 0.5, 1.0, 2.0]:
		for morale: float in [-1.0, 0.0, 0.5, 1.0]:
			T.ok(tex.encloses(view._bars_cell(men, morale)), "men %.1f morale %.1f: a cell of the picture" % [men, morale])


func make_view(preset: String) -> BattleView:
	var v := BattleView.new()
	v.renderer = StubRenderer.new()
	tree.root.add_child(v)
	v.setup(BattleSim.new(Presets.make(preset, 1)), [Color.BLUE, Color.RED] as Array[Color])
	return v


func test_river_nodes_one_water_per_strip_one_per_crossing() -> void:
	var v := make_view("crossing")
	var s: BattleSim = v.get("_sim")
	var water := 0
	var bridges := 0
	var fords := 0
	for n in v.river_nodes:
		if n.name.begins_with("Water"):
			water += 1
		elif n.name.begins_with("Bridge"):
			bridges += 1
		elif n.name.begins_with("Ford"):
			fords += 1
	var strips := 0
	for b: Dictionary in s.blocks:
		if b.piece == "river":
			strips += 1
	T.ok(strips > 0, "the preset has river blocks")
	T.eq(water, strips, "one water node per strip between the gaps")
	T.eq(bridges + fords, s.crossings.size(), "one node per crossing")
	T.eq(bridges, 1, "one bridge")
	T.eq(fords, 1, "one ford")
	T.ok(v.city == null, "a river is not a town")
	v.free()


func test_no_river_nodes_without_a_river_and_siege_has_a_city() -> void:
	var v := make_view("skirmish")
	T.eq(v.river_nodes.size(), 0, "no river, no nodes")
	T.ok(v.city == null, "no town in a skirmish")
	v.free()
	v = make_view("siege")
	T.ok(v.city != null, "a siege has its town")
	T.eq(v.river_nodes.size(), 0, "a siege has no river")
	v.free()


func test_unit_on_the_bridge_stands_on_the_deck() -> void:
	var v := make_view("crossing")
	var s: BattleSim = v.get("_sim")
	var br: Rect2
	var ford: Rect2
	for c: Dictionary in s.crossings:
		if c.kind == "bridge":
			br = c.rect
		else:
			ford = c.rect
	T.near(v.ground_height_at(br.get_center()), BattleView.BRIDGE_LIFT, 0.0001, "on the deck")
	T.near(v.ground_height_at(ford.get_center()), 0.0, 0.0001, "the ford is at ground level")
	T.near(v.ground_height_at(br.get_center() + Vector2(-30, 0)), 0.0, 0.0001, "off the bridge")
	v.free()


func test_a_spell_plays_its_effect_and_flashes_its_targets_banner_then_both_go():
	var t: SimUnit = null
	for u in sim.units:
		if u.band != -1 and not u.dead:
			t = u
			break
	view.set_banners(sim.band_banners(0), { })
	sim.time = 5.0
	sim.events = events(
		[{ kind = "spell", spell = "grave_fire", at = t.pos, radius = 3.5, side = 1, caster = 0, target = t.id, amount = 1.0, harm = 0.0 }]
	)
	view.sync(1.0, 0.016)
	T.eq(view.spell_fx.active("burst"), 1, "grave_fire plays its burst")
	T.eq(view.visible_spell_rings(), 0, "no flat ring any more")
	var b = view._banners[BattleSim.band_key(t)]
	T.ok(b.flash > 0.0, "the target's banner flashes")
	T.ok(b.frame.modulate != b.edge, "in the spell's colour")
	view.sync(1.0, BattleView.SPELL_TIME)
	T.eq(view.visible_spell_rings(), 0, "the ring is gone after its time")
	view.sync(1.0, float(SpellFx.LOOKS.burst.time) + 3.0)
	T.eq(view.spell_fx.active(), 0, "the effect is over")
	T.eq(b.frame.modulate, b.edge, "the frame is back to its edge")


## PLAY-18: a shot flies a parabola (higher in the middle than the line between its ends).
func test_arrow_flies_an_arc() -> void:
	var to := Vector3(40, 0, 0)
	T.near(Missiles.arc_point(Vector3.ZERO, to, 4.0, 0.5).y, 4.0, 0.001, "highest in the middle")
	T.near(Missiles.arc_point(Vector3.ZERO, to, 4.0, 0.0).y, 0.0, 0.001, "starts at the bow")
	T.near(Missiles.arc_point(Vector3.ZERO, to, 4.0, 1.0).y, 0.0, 0.001, "lands on the target")


## PLAY-18: a break shakes the lens a little and it settles; the focus never moves.
func test_camera_shake_settles_and_keeps_the_focus() -> void:
	var rig := CameraRig.new()
	tree.root.add_child(rig)
	rig.focus = Vector2(10, 20)
	rig.shake(0.35)
	rig._process(0.1)
	T.ok(absf(rig.camera.h_offset) <= 0.35 and absf(rig.camera.v_offset) <= 0.35, "within the shake")
	rig._process(5.0)
	T.eq(rig.camera.h_offset, 0.0, "settled")
	T.eq(rig.focus, Vector2(10, 20), "the focus did not move")
	rig.free()


## Phase 10 Part 1 Task 5: dust under marching bands, charge bursts, blood.
func _move_band(key: int, x: float, troop := "") -> void:
	var d := banner(1)
	d.pos = Vector2(x, 10)
	d.troop = troop
	view.set_banners([d] as Array[Dictionary], { })
	view.sync(1.0, 0.5)


func test_a_moving_band_raises_dust_riders_more_and_a_stopped_one_none() -> void:
	_move_band(1, 10.0, "squire")
	T.eq(view.dust_emitters().size(), 0, "a new band has not moved")
	_move_band(1, 10.0 + BattleView.DUST_SPEED * 0.5 * 0.5, "squire") # half the speed it needs
	T.eq(view.dust_emitters().size(), 0, "a slow band raises none")
	_move_band(1, 30.0, "squire")
	T.eq(view.dust_emitters().size(), 1, "a fast band has one emitter")
	var riders: int = view.dust_emitters()[0].amount
	_move_band(1, 30.0, "squire")
	T.eq(view.dust_emitters().size(), 0, "a stopped band raises none")
	_move_band(1, 60.0, "spearman")
	T.eq(view.dust_emitters().size(), 1, "the same emitter again")
	T.ok(riders > view.dust_emitters()[0].amount, "riders raise more than foot")
	view.set_banners([] as Array[Dictionary], { })
	view.sync(1.0, 0.1)
	T.eq(view.dust_emitters().size(), 0, "a band that is gone has none")


func test_a_landed_charge_is_marked_and_heard_once() -> void:
	var u: SimUnit = sim.units[0]
	u.band = 0
	view.set_banners(sim.band_banners(0), { })
	var b: BattleView.Banner = view._banners[BattleSim.band_key(u)]
	var foe: SimUnit = sim.units[1] # whom it hits does not matter here
	var hit := { kind = "hit", attacker = u.id, target = foe.id, ranged = false, charged = true, impact = 5.0 }
	var crashes := func() -> int: return view.noises.filter(func(n: Dictionary) -> bool: return n.get("clip", "") == "charge_hit").size()
	sim.time = 1.0
	sim.events = events([hit, hit])
	view.sync(1.0, 0.016)
	T.eq([b.landed_mark == null, crashes.call()], [true, 0], "one or two men who run at a foe are no charge of the regiment")
	var many: Array = []
	for i in BattleView.CHARGE_BLOWS * 3:
		many.append(hit)
	sim.time = 2.0
	sim.events = events(many)
	view.sync(1.0, 0.016)
	T.eq([b.landed > 0.0, crashes.call()], [true, 1], "a mark and one crash")
	sim.time = 2.5
	sim.events = events([])
	view.sync(1.0, BattleView.CHARGE_MARK_TIME)
	T.ok(not b.landed_mark.visible, "the mark goes again")


func test_charged_hit_bursts_big_and_melee_blood_is_capped_per_frame() -> void:
	var foe: SimUnit = sim.units[0]
	var other: SimUnit = sim.units[1]
	var hit := { kind = "hit", attacker = other.id, target = foe.id, ranged = false, charged = false }
	sim.time = 1.0
	sim.events = events([hit])
	view.sync(1.0, 0.016)
	T.eq(view.burst_starts.blood, 1, "a melee hit sprays blood")
	T.eq(view.burst_starts.charge, 0, "no charge burst for a plain hit")
	var many: Array = []
	for i in 20:
		many.append(hit)
	sim.time = 2.0
	sim.events = events(many)
	view.sync(1.0, 0.016)
	T.eq(view.burst_starts.blood, 1 + BattleView.BLOOD_PER_FRAME, "at most BLOOD_PER_FRAME sprays in a frame")
	var charged := hit.duplicate()
	charged.charged = true
	sim.time = 3.0
	sim.events = events([charged])
	view.sync(1.0, 0.016)
	T.eq(view.burst_starts.charge, 1, "a charged hit makes a burst")
	T.ok(view.last_burst_amount.charge > view.last_burst_amount.blood, "bigger than a blood spray")
	for k in 40: # pools stay capped even when no burst ever finishes
		sim.time = 10.0 + k
		sim.events = events(many)
		view.sync(1.0, 0.016)
	T.ok(view._fx_made.blood <= BattleView.BLOOD_POOL, "blood nodes capped")


func test_a_flying_shot_flashes_its_target_when_it_lands() -> void:
	var sh := _shooter()
	var foe := _foe_of(sh)
	sim.time = 1.0
	sim.events = events([{ kind = "hit", attacker = sh.id, target = foe.id, ranged = true, charged = false }])
	stub.hits.clear()
	view.sync(1.0, 0.016)
	T.eq(stub.hits.size(), 1, "the shooter's half of the hit plays at once (owner 2026-12-22: archers did not move when shooting)")
	T.eq(stub.hits[0].attacker, sh.id, "it carries the shooter: his shoot clip starts")
	T.eq(stub.hits[0].target, -1, "no target yet: no flash while the arrow flies")
	T.eq(view.burst_starts.blood, 0, "an arrow draws no blood spray")
	view.sync(1.0, 5.0)
	T.eq(stub.hits.size(), 2, "the target's half plays at the landing")
	T.eq(stub.hits[1].target, foe.id, "the target flashes at the landing")
	T.eq(stub.hits[1].attacker, -1, "the shooter does not play a second shot")
## Phase 10 Part 1 Task 3: engine shots, tower shots, debris and smoke.

## A siege view with its sim; the first unit of `key` and the first structure of kind `skey` (a section, tower or gate).
func _siege_unit(v: BattleView, key: String) -> SimUnit:
	for u in v.get("_sim").units:
		if u.key == key:
			return u
	return null


func test_a_stone_on_a_wall_makes_debris_and_dust_on_men_only_dust() -> void:
	var v := make_view("siege")
	var s: BattleSim = v.get("_sim")
	var wall: SimUnit = _siege_unit(v, "section")
	var eng: SimUnit = s.spawn("mangonel", 1 - wall.side, wall.pos + s.out_at(wall.pos) * 60.0)
	var man: SimUnit = s.spawn("spearman", wall.side, Vector2(180, 80))
	s.time = 1.0
	s.events = events([{ kind = "hit", attacker = eng.id, target = wall.id, ranged = true, charged = false }])
	v.sync(1.0, 0.016)
	T.eq(v.missiles.in_flight(), 1, "the stone flies")
	T.ok(v.missiles._kinds["stone"].recs[0].lift >= 15.0, "the stone arcs high (lift %.1f)" % v.missiles._kinds["stone"].recs[0].lift)
	T.eq(v.debris_bursts(), 0, "no debris while it flies")
	v.sync(1.0, 5.0)
	T.eq(v.debris_bursts(), 1, "debris where it landed on the wall")
	T.eq(v.smoke_columns(), 0, "a wall hit starts no smoke")
	var nodes := v.get_child_count()
	s.time = 2.0
	s.events = events([{ kind = "hit", attacker = eng.id, target = man.id, ranged = true, charged = false }])
	v.sync(1.0, 0.016)
	v.sync(1.0, 5.0)
	T.eq(v.debris_bursts(), 1, "a stone on a man throws no debris")
	T.eq(v.get_child_count(), nodes + 1, "a puff of dust only: one new pooled node")
	v.free()


func test_a_rock_bursts_once_at_its_landing() -> void:
	var v := make_view("siege")
	var s: BattleSim = v.get("_sim")
	var wall: SimUnit = _siege_unit(v, "section")
	var eng: SimUnit = s.spawn("mangonel", 1 - wall.side, Vector2(120, 80))
	eng.splash = { radius = 6.0, dmg = 1.0 } # as the Rock Thrower's block: its `rock` event follows the hit
	s.time = 1.0
	s.events = events([
		{ kind = "hit", attacker = eng.id, target = wall.id, ranged = true, charged = false },
		{ kind = "rock", at = wall.pos, radius = 6.0, by = eng.id, side = eng.side },
	])
	var before := v.get_child_count()
	v.sync(1.0, 0.016)
	T.eq(v.get_child_count(), before, "no burst at hit time: the boulder flies")
	v.sync(1.0, 5.0)
	T.eq(v.get_child_count(), before + 2, "one dust burst and one debris burst at the landing")
	T.ok(v.get("_rock_flying").is_empty(), "nothing left waiting")
	v.free()


func test_a_tower_shot_leaves_the_tower_top() -> void:
	var v := make_view("siege")
	var s: BattleSim = v.get("_sim")
	var tower: SimUnit = _siege_unit(v, "tower")
	T.ok(tower != null, "the siege has a tower")
	if tower == null:
		v.free()
		return
	var foe: SimUnit = null
	for u in s.units:
		if not u.structure and u.side != tower.side:
			foe = u
			break
	s.time = 1.0
	s.events = events([{ kind = "hit", attacker = tower.id, target = foe.id, ranged = true, charged = false }])
	v.sync(1.0, 0.016)
	T.eq(v.missiles.in_flight(), 1, "the tower's arrow flies")
	T.near(v.shot_height(tower), float(GameData.UNITS.tower.top), 0.001, "from the tower top")
	T.eq(v.missiles._kinds["arrow"].recs[0].from.y, v.shot_height(tower), "it starts there")
	v.free()


func test_a_broken_tower_and_a_dead_gate_each_start_one_smoke_column() -> void:
	var v := make_view("siege")
	var s: BattleSim = v.get("_sim")
	T.ok(not s.towers.is_empty(), "the siege has towers")
	v.sync(1.0, 0.016)
	T.eq(v.smoke_columns(), 0, "no smoke in a whole town")
	s.towers[0].dead = true
	s.time = 1.0
	v.sync(1.0, 0.016)
	T.eq(v.smoke_columns(), 1, "a broken tower smokes")
	s.time = 2.0
	v.sync(1.0, 0.016)
	T.eq(v.smoke_columns(), 1, "once")
	s.gate.dead = true
	s.time = 3.0
	v.sync(1.0, 0.016)
	T.eq(v.smoke_columns(), 2, "a dead gate smokes too")
	v.sync(1.0, 100.0)
	T.eq(v.smoke_columns(), 2, "the columns burn on")
	v.free()


## Owner 2026-12-22, better battlefield: every shape faces outwards (a wrong winding draws a hollow shell), and the land
## goes on beyond the field with trees that stand outside it.
func test_terrain_shapes_face_outwards() -> void:
	var m := BattleView._lump(1.0, 0.8, 0.2, 1)
	var v: PackedVector3Array = m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var out := 0
	for i in range(0, v.size(), 3):
		var n := (v[i + 2] - v[i]).cross(v[i + 1] - v[i]) # Godot's front faces wind clockwise
		if n.length() > 0.0001:
			out += 1 if n.dot(v[i] + v[i + 1] + v[i + 2]) > 0.0 else -100
	T.ok(out > 0, "no face looks inwards")
