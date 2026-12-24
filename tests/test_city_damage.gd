extends RefCounted
## Gate damage stays on the city: gate_hp in the state, what a siege result does to it, repair each round, a wall
## upgrade, a taken city's dead gate in the next battle, calculated sieges, the save version and the city screen line.

const DIR := "user://test_city_damage"

var tree: SceneTree
var vp: SubViewport


func needs_tree() -> bool:
	return true


func setup() -> void:
	vp = SubViewport.new()
	vp.size = Vector2i(1280, 800)
	tree.root.add_child(vp)
	DirAccess.make_dir_recursive_absolute(DIR)


func teardown() -> void:
	vp.free()


## The gate hit points at wall level `n`.
func gate(n := 1) -> float:
	return CampaignData.BUILDINGS.wall.gate_hp[n]


## Sends an army to a map node's cell with a whole turn's points and more (the tests are about what happens on arrival).
func _send(c: Campaign, id: int, node: int) -> Dictionary:
	c.state.armies[c.army_index(id)].points = CampaignData.ARMY_POINTS * 30.0
	return c.move_to_node(id, node)


## Dead army at node 4 attacks Harrowgate (city 0, wall level 1, a full gate).
func with_siege(dead := { swarm = 300, shooter = 40, charger = 20 }) -> Campaign:
	var c := Campaign.create(1)
	var id := c.add_army(1, 4, dead)
	_send(c, id, 0)
	T.storm(c, 0)
	return c


func result_for(st: BattleSetup, winner: int, gate_hp: float) -> BattleResult:
	var r := BattleResult.new()
	r.winner = winner
	for d in st.sides:
		var s: Dictionary = d.units.duplicate()
		if d.hero != "":
			s[d.hero] = 1
		r.survivors.append(s)
		r.losses.append({ })
	r.gate_hp = gate_hp
	return r


## Every faction's end_turn, then advance(): one new round.
func one_round(c: Campaign) -> void:
	for i in c.state.factions.size():
		c.end_turn()
	c.advance()


func test_new_campaign_has_full_gates() -> void:
	var c := Campaign.create(1)
	for ct: Dictionary in c.state.cities:
		T.near(
			ct.gate_hp,
			CampaignData.BUILDINGS.wall.gate_hp[ct.buildings.wall],
			0.001,
			"gate hp of city at node %d" % ct.node,
		)
	T.near(c.state.cities[0].gate_hp, gate(1), 0.001, "Harrowgate wall 1")
	T.near(c.state.cities[1].gate_hp, 0.0, 0.001, "no wall, no gate")


func test_battle_result_defaults_to_no_gate() -> void:
	T.near(BattleResult.new().gate_hp, -1.0, 0.0001, "-1 = no gate in the battle")


func test_siege_result_leaves_the_damage() -> void:
	var c := with_siege()
	var st := c.battle_setup(1.0)
	T.eq(st.size, 1.0, "size 1")
	T.near(st.gates[0].hp, gate(1), 0.001, "the setup carries the city's gate hp")
	c.apply_result(st, result_for(st, 1, 1200.0))
	T.near(c.state.cities[0].gate_hp, 1200.0, 0.001, "defender won: damage stays")
	T.eq(c.state.cities[0].owner, 0, "still the humans'")


## Battle size scales the troops, so it scales the gate too (else its damage per second would scale and its hp not);
## the result maps back by the same factor, never above the wall level's maximum.
func test_gate_scales_with_battle_size() -> void:
	var c := with_siege()
	var st := c.battle_setup(0.5)
	T.eq(st.size, 0.5, "size 0.5")
	T.near(st.gates[0].hp, gate(1) * 0.5, 0.001, "half the city's gate")
	T.near(st.gates[0].max_hp, gate(1) * 0.5, 0.001, "and half its maximum")
	c.apply_result(st, result_for(st, 1, st.gates[0].hp))
	T.eq(c.state.cities[0].gate_hp, gate(1), "an untouched gate maps back exactly")
	c = with_siege()
	st = c.battle_setup(0.5)
	c.apply_result(st, result_for(st, 1, 1000.0))
	T.near(c.state.cities[0].gate_hp, 2000.0, 0.001, "damage maps back by the size")
	c = with_siege()
	st = c.battle_setup(0.5)
	c.apply_result(st, result_for(st, 1, gate(1)))
	T.near(c.state.cities[0].gate_hp, gate(1), 0.001, "never above the maximum")


func test_a_field_result_does_not_touch_gates() -> void:
	var c := Campaign.create(1)
	c.add_army(1, 4, { swarm = 100 })
	_send(c, 0, 4)
	var st := c.battle_setup(1.0)
	c.apply_result(st, result_for(st, 0, -1.0))
	T.near(c.state.cities[0].gate_hp, gate(1), 0.001, "untouched")


func test_repair_per_round_and_stop_at_maximum() -> void:
	var c := with_siege()
	var st := c.battle_setup(1.0)
	c.apply_result(st, result_for(st, 1, 1200.0))
	c.state.cities[0].siege = { } # lifted: no repair while a siege lasts (test_campaign_siege)
	one_round(c)
	T.near(
		c.state.cities[0].gate_hp,
		1200.0 + CampaignData.GATE_REPAIR,
		0.001,
		"one round later + GATE_REPAIR",
	)
	for i in 10:
		one_round(c)
	T.near(c.state.cities[0].gate_hp, gate(1), 0.001, "never above the maximum")
	T.near(c.state.cities[1].gate_hp, 0.0, 0.001, "a city without a wall stays at 0")


func test_taken_city_keeps_a_dead_gate_with_open_cells() -> void:
	var c := with_siege()
	var st := c.battle_setup(1.0)
	var out := c.apply_result(st, result_for(st, 0, 0.0))
	T.ok(out.city_taken, "taken")
	T.near(c.state.cities[0].gate_hp, 0.0, 0.001, "the broken gate stays broken")
	# The humans come back for it.
	var id := c.add_army(0, 4, { spearman = 30 })
	_send(c, id, 0)
	T.storm(c, 0)
	T.eq(c.state.pending_battle.kind, "siege", "a siege of the taken city")
	var next := c.battle_setup(1.0)
	T.ok(not next.gates.is_empty(), "the gate is still in the setup")
	T.near(next.gates[0].hp, 0.0, 0.001, "at 0 hp")
	var sim := BattleSim.new(next)
	T.ok(sim.gate.dead, "the sim starts it dead")
	T.ok(not sim.nav.is_blocked(sim.gate_rect.get_center()), "its cells are open")
	var broke := 0
	for i in 30:
		sim.step()
		for e in sim.events:
			if e.kind == "gate_break":
				broke += 1
	T.eq(broke, 0, "no gate_break event")
	T.near(sim.result().gate_hp, 0.0, 0.001, "the result says 0")


func test_wall_upgrade_resets_the_gate() -> void:
	var c := Campaign.create(1)
	var ct: Dictionary = c.state.cities[0]
	ct.buildings.keep = 2
	ct.gate_hp = 1200.0
	ct.building = { key = "wall", turns_left = 1 }
	one_round(c)
	T.eq(ct.buildings.wall, 2, "level 2")
	T.near(ct.gate_hp, gate(2), 0.001, "a new gate at the new maximum")


func test_wall_built_from_nothing_gets_its_gate() -> void:
	var c := Campaign.create(1)
	var ct: Dictionary = c.state.cities[0]
	ct.buildings.wall = 0
	ct.gate_hp = 0.0
	ct.building = { key = "wall", turns_left = 1 }
	one_round(c)
	T.near(ct.gate_hp, gate(1), 0.001, "level 1 maximum")


func test_auto_resolve_defender_wins_keeps_the_hp() -> void:
	var c := with_siege({ swarm = 1 })
	c.state.cities[0].gate_hp = 1200.0
	var st := c.battle_setup(1.0)
	var r := AutoResolve.resolve(st, RandomNumberGenerator.new())
	T.eq(r.winner, 1, "defender wins")
	T.near(r.gate_hp, 1200.0, 0.001, "gate hp as it went in")
	c.auto_resolve()
	T.near(c.state.cities[0].gate_hp, 1200.0, 0.001, "and on the city")


func test_auto_resolve_defender_loses_the_gate() -> void:
	var c := with_siege({ swarm = 100000 })
	var st := c.battle_setup(1.0)
	var r := AutoResolve.resolve(st, RandomNumberGenerator.new())
	T.eq(r.winner, 0, "attacker wins")
	T.near(r.gate_hp, 0.0, 0.001, "gate broken")
	c.auto_resolve()
	T.near(c.state.cities[0].gate_hp, 0.0, 0.001, "on the taken city")


func test_auto_resolve_field_has_no_gate() -> void:
	var c := Campaign.create(1)
	c.add_army(1, 4, { swarm = 100 })
	_send(c, 0, 4)
	var r := AutoResolve.resolve(c.battle_setup(1.0), RandomNumberGenerator.new())
	T.near(r.gate_hp, -1.0, 0.0001, "no gate")


func test_sim_result_reports_the_gate() -> void:
	var c := with_siege()
	var sim := BattleSim.new(c.battle_setup(1.0))
	T.near(sim.result().gate_hp, gate(1), 0.001, "whole")
	for g in sim.gates:
		g.hp = 1234.5 * GameData.GATE_HP_SCALE # battle units; the result is in the campaign's
	T.near(sim.result().gate_hp, 1234.5, 0.001, "damaged")
	for g in sim.gates:
		g.hp = -40.0
		g.dead = true
	T.near(sim.result().gate_hp, 0.0, 0.001, "broken is 0, never negative")
	var field := Presets.make("last_stand", 1, 1.0)
	T.near(BattleSim.new(field).result().gate_hp, -1.0, 0.0001, "no gate in a field battle")


func test_partly_damaged_gate_starts_at_that_strength() -> void:
	var c := with_siege()
	c.state.cities[0].gate_hp = 1200.0
	var sim := BattleSim.new(c.battle_setup(1.0))
	T.ok(not sim.gate.dead, "standing")
	T.near(sim.gate.hp, 1200.0 * GameData.GATE_HP_SCALE, 0.001, "at 1200 (x GATE_HP_SCALE in battle)")
	T.near(sim.gate.max_hp, gate(1) * GameData.GATE_HP_SCALE, 0.001, "of the level 1 maximum")
	T.ok(sim.nav.is_blocked(sim.gate_rect.get_center()), "still shut")


func test_old_save_version_is_refused() -> void:
	T.ok(CampaignData.SAVE_VERSION >= 2, "version raised")
	var path := DIR.path_join("old.save")
	T.eq(
		SaveGame.write_file(path, CampaignData.SAVE_OLDEST - 1, { version = 1 }),
		OK,
		"old file written",
	)
	var got := SaveGame.load_slot("old", DIR)
	T.eq(got.state, null, "no state")
	T.eq(got.error, "old_version", "the older-version error")


func test_gate_hp_survives_a_save() -> void:
	var c := Campaign.create(1)
	c.state.cities[0].gate_hp = 1200.0
	T.eq(SaveGame.save(c.state, "gate", DIR), OK, "saved")
	T.near(SaveGame.load_slot("gate", DIR).state.cities[0].gate_hp, 1200.0, 0.001, "loaded")


func test_city_screen_wall_row_shows_the_damage() -> void:
	Controls.ensure()
	var c := Campaign.create(1)
	var s := CityScreen.new()
	vp.add_child(s)
	s.open(c, 0)
	T.ok(not ("Gate" in s.row_text("wall")), "whole gate: no line: " + s.row_text("wall"))
	c.state.cities[0].gate_hp = 1200.0
	s.refresh()
	T.ok(
		("Gate 1200 / %d, repairs %d per turn" % [gate(1), CampaignData.GATE_REPAIR])
		in s.row_text("wall"),
		"the line: " + s.row_text("wall"),
	)
