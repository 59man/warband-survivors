extends RefCounted
## Phase 4 Task 12, Ruling 14: a hit's damage falls by ARMOUR_STEP for each point of the target's armour above the
## attacker's pierce; a faction's smithy adds its level to the armour of every troop of the faction in battle (the
## highest smithy among its cities), fought and calculated alike.


## Sends an army to a map node's cell with a whole turn's points and more (the tests are about what happens on arrival).
func _send(c: Campaign, id: int, node: int) -> Dictionary:
	c.state.armies[c.army_index(id)].points = CampaignData.ARMY_POINTS * 30.0
	return c.move_to_node(id, node)


## The humans' army (id 0, at Harrowgate) attacks a dead army on the next road stop (as test_handover).
func _field(dead := { swarm = 100 }) -> Campaign:
	var c := Campaign.create(1)
	c.add_army(1, 4, dead)
	_send(c, 0, 4)
	return c


func test_the_factor_by_armour_over_pierce() -> void:
	for gap in 4:
		T.near(
			GameData.armour_factor(gap, 0),
			1.0 - GameData.ARMOUR_STEP * gap,
			0.0001,
			"armour %d over pierce" % gap,
		)
	T.eq(GameData.armour_factor(2, 2), 1.0, "pierce equal to armour: no protection")
	T.eq(GameData.armour_factor(1, 3), 1.0, "pierce above armour: no protection and no bonus")
	T.eq(
		GameData.armour_factor(0, 0),
		1.0,
		"none: exactly 1, so a battle without armour is unchanged",
	)


func test_the_factor_has_a_floor() -> void:
	for gap in 16:
		T.ok(GameData.armour_factor(gap, 0) >= GameData.ARMOUR_MIN_FACTOR, "armour %d keeps the floor" % gap)
	T.eq(GameData.armour_factor(13, 0), GameData.ARMOUR_MIN_FACTOR, "armour 13: the floor")
	var a := SimUnit.from_data("recruit", 0, Vector2.ZERO, 0)
	var t := SimUnit.from_data("recruit", 1, Vector2(1, 0), 1)
	t.armour = 13
	T.ok(Combat.damage(a, t) > 0.0, "a hit on armour 13 still hurts")
	var tot := AutoResolve._totals({ knight = 10 }, "", false, 12)
	T.ok(is_finite(tot.hp) and tot.hp > 0.0, "auto-resolve hp stays finite and positive under max armour")


func test_a_hit_counts_armour_after_the_other_factors() -> void:
	var a := SimUnit.from_data("recruit", 0, Vector2.ZERO, 0)
	var t := SimUnit.from_data("recruit", 1, Vector2(1, 0), 1)
	t.facing = Vector2.UP # a flank hit: the flank factor and the armour multiply
	var plain := Combat.damage(a, t)
	T.near(plain, a.dmg * GameData.FLANK_DMG, 0.0001, "flank hit without armour")
	t.armour = 3
	T.near(Combat.damage(a, t), plain * (1.0 - 3 * GameData.ARMOUR_STEP), 0.0001, "armour 3")
	a.pierce = 1
	T.near(
		Combat.damage(a, t),
		plain * (1.0 - 2 * GameData.ARMOUR_STEP),
		0.0001,
		"armour 3, pierce 1",
	)


func test_every_unit_armour_and_pierce_in_range() -> void:
	for k: String in GameData.UNITS:
		var u: Dictionary = GameData.UNITS[k]
		for f in ["armour", "pierce"]:
			T.ok(int(u.get(f, 0)) >= 0 and int(u.get(f, 0)) <= 3, "%s %s 0-3" % [k, f])


func test_the_smithy_is_a_building_with_a_place_and_an_armour_list() -> void:
	var b: Dictionary = CampaignData.BUILDINGS.smithy
	T.eq(b.levels.size(), 2, "two levels")
	T.eq(b.armour, [0, 1, 2], "armour by level")
	T.ok(CampaignData.needs_place("smithy"), "holds a building place")
	T.ok(
		CampaignData.effect_text("smithy", 2).contains("2"),
		"effect names the armour: " + CampaignData.effect_text("smithy", 2),
	)


func test_a_smithy_adds_armour_in_battle() -> void:
	var c := _field()
	T.eq(c.battle_setup(1.0).sides[0].smithy, 0, "no smithy: 0")
	c.state.cities[0].buildings.smithy = 1
	c.state.cities[1].owner = 0 # a second city of the humans with the higher smithy: the highest counts
	c.state.cities[1].buildings.smithy = 2
	c.state.cities[2].buildings.smithy = 1 # the Dead's
	var st := c.battle_setup(1.0)
	T.eq(st.sides[0].smithy, 2, "the highest smithy of the faction")
	T.eq(st.sides[1].smithy, 1, "the other faction's own")
	var s := BattleSim.new(st)
	var hero := 0
	for u in s.units:
		T.eq(
			u.armour,
			GameData.UNITS[u.key].get("armour", 0) + (2 if u.side == 0 else 1),
			"%s side %d" % [u.key, u.side],
		)
		hero += 1 if u.cls == "hero" else 0
	T.eq(hero, 2, "the Captain and the Dead's hero are armoured too")


func test_a_siege_gate_and_towers_get_no_smithy() -> void:
	var c := Campaign.create(1)
	var id := c.add_army(1, 4, { swarm = 300 })
	_send(c, id, 0)
	T.storm(c, 0)
	c.state.cities[0].buildings.smithy = 2
	var s := BattleSim.new(c.battle_setup(1.0))
	for u in s.units:
		if u.structure:
			T.eq(u.armour, 0, "%s is no troop" % u.key)


## Ruling: armour - pierce <= 0 gives exactly 1.0, so the field preset with smithy 0 keeps the hash test_sim_core pins.
## (The pin follows test_sim_core: the battle pace, battle pace 45 with fresh charges, and phase 6 Task 5 changed it on purpose.)
func test_no_smithy_keeps_the_same_battle() -> void:
	var st := Presets.make("field", 1, 1.0)
	for d in st.sides:
		d.smithy = 0
	var s := BattleSim.new(st)
	for i in 900:
		s.step()
	# phase E Task 2 (regiments in the sim) changed it on purpose: 1885484682 -> 2781843018 (test_sim_core's field hash)
	# phase E Task 3 (rigid melee) changed it on purpose: 2781843018 -> 2143159033
	T.eq(s.state_hash(), 35259191, "same field result as before armour") # owner notes 2026-12-23 (men engage at 6 m, a landed cavalry charge breaks ranks, larger woods and ridges) changed it on purpose: 3465998697 -> 35259191
	var st2 := Presets.make("field", 1, 1.0)
	st2.sides[0].smithy = 1
	var s2 := BattleSim.new(st2)
	for i in 2250: # the regiments draw blood after 60 s (no smithy difference before), so compare at 75 s
		s2.step()
	for i in 1350:
		s.step()
	T.ok(s2.state_hash() != s.state_hash(), "a smithy changes the battle")


func test_auto_resolve_odds_rise_with_a_smithy() -> void:
	var c := _field({ swarm = 600 })
	var none := c.odds()
	c.state.cities[0].buildings.smithy = 1
	var one := c.odds()
	c.state.cities[0].buildings.smithy = 2
	var two := c.odds()
	T.ok(none < one and one < two, "odds %f < %f < %f" % [none, one, two])
	c.state.cities[2].buildings.smithy = 2
	T.ok(c.odds() < two, "the other side's smithy lowers them")
	# the computer's sortie odds count it the same way
	var d := Campaign.create(1)
	d.state.known_cities[1][0] = d.city_seen(d.state.cities[0]) # fog: faction 1 weighs the town as it last saw it
	var plain := CampaignAI.sortie_odds(d, 1, { swarm = 300 }, 0)
	d.state.cities[0].buildings.smithy = 2
	T.eq(CampaignAI.sortie_odds(d, 1, { swarm = 300 }, 0), plain, "a smithy built out of sight is not known")
	d.state.known_cities[1][0] = d.city_seen(d.state.cities[0]) # seen again
	T.ok(
		CampaignAI.sortie_odds(d, 1, { swarm = 300 }, 0) < plain,
		"the defender's smithy lowers an attacker's odds",
	)


func test_help_tells_armour_and_the_smithy() -> void:
	T.ok(BattleHud.help_text().contains("ARMOUR"), "field rules: armour line")
	T.ok(CampaignHelp.text().contains(CampaignData.BUILDINGS.smithy.name), "town help names the smithy")


## Sides swap: in a siege side 0 is the besieger, side 1 the city's owner; in a sally side 0 is the owner. Each side
## gets its own faction's smithy. Duskhallow (3) is the Dead's town the Humans' army can besiege.
func test_each_side_gets_its_own_factions_smithy_when_sides_swap() -> void:
	var c := Campaign.create(1)
	for f: Dictionary in c.state.factions:
		f.gold = 1000000
	c.state.cities[0].buildings.smithy = 1 # the Humans'
	c.state.cities[2].buildings.smithy = 2 # the Dead's
	c.state.armies[0].cell = c.node_cell(9)
	T.eq(_send(c, 0, 3).get("kind"), "siege_started", "the Humans besiege Duskhallow")
	T.storm(c, 3)
	var st := c.battle_setup(1.0)
	T.eq(
		[st.sides[0].faction, st.sides[0].smithy],
		["humans", 1],
		"side 0, the besieger: the Humans' smithy",
	)
	T.eq(
		[st.sides[1].faction, st.sides[1].smithy],
		["dead", 2],
		"side 1, the city's owner: the Dead's",
	)
	var d := Campaign.create(1)
	for f: Dictionary in d.state.factions:
		f.gold = 1000000
	d.state.cities[0].buildings.smithy = 1
	d.state.cities[2].buildings.smithy = 2
	d.state.armies[0].cell = d.node_cell(9)
	_send(d, 0, 3)
	d.add_army(1, 3, { swarm = 50 })
	d.state.current = 1
	d.sally(3)
	T.eq(d.state.pending_battle.get("sally"), true, "a sally is pending")
	var ss := d.battle_setup(1.0)
	T.eq(
		[ss.sides[0].faction, ss.sides[0].smithy],
		["dead", 2],
		"side 0, the sallying owner: the Dead's smithy",
	)
	T.eq(
		[ss.sides[1].faction, ss.sides[1].smithy],
		["humans", 1],
		"side 1, the besieger: the Humans'",
	)
	var s := BattleSim.new(ss)
	for u in s.units:
		T.eq(u.armour, 2 if u.side == 0 else 1, "%s on side %d" % [u.key, u.side])


func test_the_computer_counts_the_smithy_when_it_sallies() -> void:
	var c := Campaign.create(1)
	c.state.armies[0].cell = c.node_cell(9)
	_send(c, 0, 3)
	var plain := CampaignAI.sally_odds(c, 1, 3)
	c.state.cities[2].buildings.smithy = 2 # the Dead, inside
	var armoured := CampaignAI.sally_odds(c, 1, 3)
	T.ok(
		armoured > plain,
		"the defender's smithy raises its sally odds: %f > %f" % [armoured, plain],
	)
	c.state.cities[0].buildings.smithy = 2 # the Humans, outside
	T.ok(CampaignAI.sally_odds(c, 1, 3) < armoured, "the besieger's lowers them")


func test_a_unit_spawned_later_gets_its_sides_smithy() -> void:
	var st := Presets.make("field", 1, 1.0)
	st.sides[0].smithy = 2
	var s := BattleSim.new(st)
	T.eq(s.spawn("recruit", 0, Vector2(20, 20)).armour, 2, "a later troop of side 0")
	T.eq(s.spawn("recruit", 1, Vector2(20, 20)).armour, 0, "side 1 has none")
	T.eq(s.spawn("tower", 0, Vector2(30, 30)).armour, 0, "a structure never")
