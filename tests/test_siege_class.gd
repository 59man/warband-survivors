extends RefCounted
## Phase 7 Ruling 12, the siege class: the Ram (an engine: hits only structures, a roof against arrows, not fighting, lost
## with its side, at the keep in a garrison, nothing in the field odds) and the Gravedigger (a sapper: gate_mult on a
## gate, ladder_work in the campaign). Under Charge siege troops go for the standing gate first.

const TOWN := 3 # Duskhallow: Dead, a town, wall 1 (as test_campaign_siege)


## Sets one key's men of army `i`, keeping the other keys (phase E: campaign armies hold regiments).
func _set_army_key(c: Campaign, i: int, key: String, n: int) -> void:
	var u := Regiments.counts(c.state.armies[i].regiments)
	u[key] = n
	if n <= 0:
		u.erase(key)
	c.state.armies[i].regiments = c.state.new_regiments(u)


## Sends an army to a map node's cell with a whole turn's points and more (the tests are about what happens on arrival).
func _send(c: Campaign, id: int, node: int) -> Dictionary:
	c.state.armies[c.army_index(id)].points = CampaignData.ARMY_POINTS * 30.0
	return c.move_to_node(id, node)


## A siege of the town (wall level `walls`, gate `gate_hp` campaign hit points); side 0 attacks, side 1 holds it.
func siege(
	attackers: Dictionary,
	defenders: Dictionary,
	controller := "ai",
	gate_hp := 30000.0,
) -> BattleSim:
	var st := BattleSetup.new()
	st.seed = 3
	st.sides = [
		{
			faction = "humans",
			controller = controller,
			hero = "",
			units = attackers,
			at = Vector2.ZERO,
		},
		{
			faction = "dead",
			controller = controller,
			hero = "",
			units = defenders,
			at = Vector2.ZERO,
		},
	]
	st.add_city(CityLayouts.TOWN, 1, 1, gate_hp)
	return BattleSim.new(st)


func first(s: BattleSim, key: String, side := 0) -> SimUnit:
	for u in s.units:
		if u.key == key and u.side == side:
			return u
	return null


func test_data_blocks() -> void:
	var ram: Dictionary = GameData.UNITS.ram
	T.eq(
		[ram.cls, ram.engine, ram.breaks_walls],
		["siege", true, true],
		"the ram is a siege engine that breaks walls",
	)
	T.near(ram.ranged_in, 0.25, 0.0001, "its roof: arrows x0.25")
	T.ok(ram.radius * 2.0 <= BattleSim.CELL, "fits the crowd grid")
	var dig: Dictionary = GameData.UNITS.gravedigger
	T.eq(
		[dig.cls, dig.get("engine", false), dig.gate_mult, dig.ladder_work],
		["siege", false, 9.0, 3.0],
		"the sapper",
	)
	var cat: Dictionary = GameData.UNITS.bone_catapult # phase 8 Part 2 Task 3
	T.eq(
		[cat.cls, cat.engine, cat.recruit.building, cat.recruit.level],
		["siege", true, "workshop", 2],
		"the bone catapult is a hired siege engine",
	)
	T.ok(cat.reach >= GameData.RANGED_REACH, "it shoots (so BattleSim._engine_mark marks it)")
	T.ok(cat.radius * 2.0 <= BattleSim.CELL, "fits the crowd grid")


## Phase 8 Part 2 Task 3: the Dead's bone catapult breaks a wall section like the Mangonel (a breach opens), then aims at
## the gate.
func test_a_bone_catapult_breaks_a_wall_section() -> void:
	var s := siege({ bone_catapult = 1 }, { }, "ai")
	var cat := first(s, "bone_catapult")
	var on_section := 0
	while s.time < 500.0 and s.breaches.is_empty():
		s.step()
		for e in s.events:
			if e.kind == "hit" and e.attacker == cat.id and s.units[e.target].key == "section":
				on_section += 1
	T.ok(on_section > 0, "the catapult shot a wall section (%d blows)" % on_section)
	T.ok(not s.breaches.is_empty(), "a section broke within 500 s")
	for i in 30 * 4:
		s.step()
	T.ok(cat.target in s.gates, "with a breach open it aims at a gate")


func test_a_ram_ignores_a_man_beside_it_and_hits_the_gate() -> void:
	var s := siege({ ram = 1 }, { }, "ai")
	var ram := first(s, "ram")
	var man := s.spawn("rider", 1, ram.pos + Vector2(0.0, 2.0))
	man.dmg = 0.0 # stands beside it without killing it
	var on_man := 0
	var on_gate := 0
	for i in 30 * 60:
		s.step()
		for e in s.events:
			if e.kind == "hit" and e.attacker == ram.id:
				on_man += 1 if e.target == man.id else 0
				on_gate += 1 if e.target == s.gate.id else 0
		if on_gate > 0 and i > 30 * 20:
			break
	T.eq(on_man, 0, "never hits the man")
	T.ok(on_gate > 0, "hits the gate")


## Ruling 12's target: one ram alone breaks a level 1 gate (battle hit points) in 70 to 120 s, its march included (owner note 27: twice as fast as before).
func test_one_ram_breaks_a_level_1_gate_in_70_to_120_s() -> void:
	var s := siege({ ram = 1 }, { }, "ai", CampaignData.BUILDINGS.wall.gate_hp[1])
	while not s.gate.dead and s.time < 400.0:
		s.step()
	T.ok(s.gate.dead, "broken")
	print("RAM_GATE level=1 s=%.1f" % s.time)
	T.ok(s.time >= 70.0 and s.time <= 120.0, "in %.1f s" % s.time)


func test_a_battle_with_only_engines_left_ends_and_they_are_lost() -> void:
	var s := siege({ ram = 2 }, { swarm = 3 }, "ai")
	T.ok(s.over(), "over at once: engines do not fight")
	T.eq(s.winner(), 1, "the defender wins")
	T.eq(s.fighting(0), 0, "nothing of side 0 fights")
	var r := s.result()
	T.eq(r.losses[0].get("ram", 0), 2, "the rams are lost")
	T.eq(r.survivors[0].get("ram", 0), 0, "none survive")
	T.eq(r.survivors[1].get("swarm", 0), 3, "the defenders stand")


func test_a_winning_sides_engines_survive() -> void:
	var s := siege({ ram = 1, spearman = 5 }, { }, "ai")
	T.eq(s.winner(), 0, "side 0 wins")
	T.eq(s.result().survivors[0].get("ram", 0), 1, "its ram survives")


func test_a_gravediggers_gate_blow_is_6_times_its_blow_on_a_man() -> void:
	var dig := SimUnit.from_data("gravedigger", 0, Vector2(1.0, 0.0), 1)
	var man := SimUnit.from_data("recruit", 1, Vector2.ZERO, 2) # faces right: the blow lands in front
	var gate := SimUnit.from_data("gate", 1, Vector2.ZERO, 0)
	T.near(Combat.damage(dig, gate), 9.0 * Combat.damage(dig, man), 0.0001, "x9 on the gate")
	var spear := SimUnit.from_data("spearman", 0, Vector2(1.0, 0.0), 3)
	T.near(
		Combat.damage(spear, gate),
		Combat.damage(spear, man) / spear.vs.get("inf", 1.0),
		0.0001,
		"others x1",
	)


func test_a_ram_takes_a_quarter_of_an_arrow() -> void:
	var ram := SimUnit.from_data("ram", 1, Vector2.ZERO, 1)
	var a := SimUnit.from_data("hunter", 0, Vector2(30.0, 0.0), 2)
	var roofed := Combat.damage(a, ram)
	ram.ranged_in = 1.0
	T.near(roofed, 0.25 * Combat.damage(a, ram), 0.0001, "x0.25")
	var m := SimUnit.from_data("recruit", 0, Vector2(1.0, 0.0), 3)
	var bare := Combat.damage(m, ram)
	ram.ranged_in = 0.25
	T.near(Combat.damage(m, ram), bare, 0.0001, "melee unchanged by the roof")


func test_siege_troops_go_for_the_gate_first_under_a_persons_charge() -> void:
	var s := siege({ gravedigger = 6 }, { swarm = 1 }, "human")
	var dig := first(s, "gravedigger")
	s.spawn("swarm", 1, dig.pos + Vector2(0.0, 3.0)) # a foe beside them
	s.give_order(0, "siege", BattleSim.Order.CHARGE)
	for i in 30:
		s.step()
	for u in s.units:
		if u.key == "gravedigger" and not u.dead:
			T.eq(u.target, s.gate, "a digger goes for the gate")


func test_the_computers_besieger_sends_siege_troops_to_the_gate_at_once() -> void:
	var s := siege({ spearman = 20, ram = 1, gravedigger = 4 }, { swarm = 5 }, "ai")
	for i in 31:
		s.step()
	T.eq(s.order_of(0, "siege"), BattleSim.Order.CHARGE, "siege charges")
	T.eq(first(s, "ram").target, s.gate, "the ram goes for the gate")
	T.eq(first(s, "gravedigger").target, s.gate, "the digger too")


func test_a_ram_at_a_broken_gate_stops() -> void:
	var s := siege({ ram = 1 }, { }, "ai", 1.0)
	var ram := first(s, "ram")
	while not s.gate.dead and s.time < 120.0:
		s.step()
	T.ok(s.gate.dead, "broken")
	for i in 3:
		s.step()
	var at := ram.pos
	var man := s.spawn("swarm", 1, ram.pos + Vector2(2.0, 0.0))
	var hits := 0
	for i in 30 * 5:
		s.step()
		for e in s.events:
			hits += 1 if e.kind == "hit" and e.attacker == ram.id else 0
	T.eq(ram.target, null, "no target")
	T.ok(
		ram.pos.distance_to(at) < 1.5,
		"stands where it broke it: moved %.2f m" % ram.pos.distance_to(at),
	)
	T.eq(hits, 0, "hits nobody")
	T.ok(not man.dead, "the man lives")


func test_an_engine_in_a_defending_garrison_stays_at_the_keep() -> void:
	var s := siege({ spearman = 30 }, { ram = 1, swarm = 10 }, "ai")
	var ram := first(s, "ram", 1)
	s.spawn("spearman", 0, ram.pos + Vector2(3.0, 0.0)) # a foe beside it from the start
	for i in 30 * 40:
		s.step()
	T.ok(not ram.dead, "alive")
	T.ok(ram.pos.distance_to(s.keep.pos) <= 12.0, "at the keep: %.1f m" % ram.pos.distance_to(
			s.keep.pos
		))
	T.eq(ram.target, null, "fights nobody")


func test_engines_never_count_in_the_field_odds() -> void:
	var st := Presets.make("field", 1)
	st.sides[0].units = { ram = 3 }
	st.sides[0].hero = ""
	var s := BattleSim.new(st)
	T.eq(SideAI.power(s, 0), 0.0, "rams have no power")
	T.ok(SideAI.power(s, 1) > 0.0, "the foe has")


func test_a_ram_holds_behind_the_line_in_a_field_battle() -> void:
	var st := Presets.make("field", 1)
	st.sides[0].units["ram"] = 2
	for d in st.sides:
		d.controller = "ai"
	var s := BattleSim.new(st)
	for i in 30 * 20:
		s.step()
	var foe := Vector2.ZERO
	var n := 0
	for u in s.units:
		if u.side == 1 and not u.dead:
			foe += u.pos
			n += 1
	foe /= n
	var ram := first(s, "ram")
	var line := INF # the nearest own infantry's distance to the foe's centre
	for id in s.place_ids(0, "front"):
		line = minf(line, s.units[id].pos.distance_to(foe))
	T.ok(ram.pos.distance_to(foe) > line + 10.0, "the ram stands behind the line")
	T.eq(ram.target, null, "and hits nobody")


func test_an_army_with_a_ram_may_assault_at_once() -> void:
	var c := Campaign.create(1)
	for f: Dictionary in c.state.factions:
		f.gold = 1000000
	c.state.armies[0].cell = c.node_cell(9)
	_set_army_key(c, 0, "ram", 1)
	T.eq(_send(c, 0, TOWN).get("kind"), "siege_started", "a siege")
	T.eq(c.ladders(TOWN), 0, "no ladders yet")
	T.ok(c.can_assault(TOWN), "the ram breaks the walls")


func test_gravediggers_build_ladders_three_times_faster() -> void:
	var c := Campaign.create(1)
	c.state.armies.clear()
	var id := c.add_army(1, 4, { gravedigger = 10, swarm = 10 })
	T.eq(_send(c, id, 0).get("kind"), "siege_started", "Harrowgate is besieged")
	var eta := c.ladder_eta(0)
	T.near(
		eta.per_turn,
		(10 * 3 + 10) * CampaignData.LADDER_POINTS / CampaignData.LADDER_COST,
		0.0001,
		"eta rate",
	)
	c._new_round()
	T.near(
		c.siege_of(0).ladder_points,
		(10 * 3 + 10) * CampaignData.LADDER_POINTS,
		0.0001,
		"a digger counts 3",
	)


## Phase D Part 2 Task 2: every army has a hero, so a ram is never quite alone — the hero beside it is enough to assault
## (the old rule was "an engine with no men and no Captain beside it may not", Can_assault's `a.get("hero", "")`).
func test_a_ram_with_its_hero_may_assault() -> void:
	var c := Campaign.create(1)
	c.state.armies.clear()
	var id := c.add_army(0, 9, { ram = 1 })
	T.eq(_send(c, id, TOWN).get("kind"), "siege_started", "a siege")
	T.ok(c.can_assault(TOWN), "the hero beside the ram is enough")
	_set_army_key(c, c.army_index(id), "spearman", 1)
	T.ok(c.can_assault(TOWN), "one man is enough too")


func test_a_ram_builds_no_ladders() -> void:
	T.near(Campaign.ladder_men({ ram = 2, spearman = 5 }), 5.0, 0.0001, "only the men")


func test_engines_keep_their_count_and_their_blow_scales_with_the_battle_size() -> void:
	for size: float in [0.25, 0.5, 1.5, 3.0]:
		var st := BattleSetup.new()
		st.sides = [{ units = { ram = 1, spearman = 100 } }, { units = { spearman = 100 } }]
		var got := st.scale_units(size, 100000)
		T.eq(st.sides[0].units.ram, 1, "one ram at size %.2f" % got)
		var men := 0 # phase E Task 2 (Ruling 10): each regiment scales, at least 1 man (100 are two of 50)
		for r in Regiments.split("spearman", 100):
			men += maxi(1, floori(r.men * got))
		T.eq(st.sides[0].units.spearman, men, "men scale")
		var s := siege({ ram = 1 }, { swarm = 1 }, "ai")
		var bare := first(s, "ram").gate_mult
		st = BattleSetup.new()
		st.size = got
		st.sides = [{ faction = "humans", controller = "ai", hero = "", units = { }, at = Vector2.ZERO }]
		var sim := BattleSim.new(st)
		T.near(sim.spawn("ram", 0, Vector2(5.0, 5.0)).gate_mult, bare * got, 0.0001, "blow x%.2f" % got)
