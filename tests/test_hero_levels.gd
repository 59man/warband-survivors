extends RefCounted
## Phase D Part 2 Task 3: experience, levels and gear from battle. A won battle's hero gains experience from the beaten
## side's strength; each level offers a skill the person picks in a panel (the computer picks at once); a beaten hero's
## gear goes to the winning hero, or is lost.

const DIR := "user://test_hero_levels_saves"


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	for f in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR.path_join(f))


## Sends an army to a map node's cell with a whole turn's points and more (the tests are about what happens on arrival).
func _send(c: Campaign, id: int, node: int) -> Dictionary:
	c.state.armies[c.army_index(id)].points = CampaignData.ARMY_POINTS * 30.0
	return c.move_to_node(id, node)


## A result in which every unit of the setup is alive (as test_handover's all_alive).
func _all_alive(st: BattleSetup, winner: int) -> BattleResult:
	var r := BattleResult.new()
	r.winner = winner
	for i in st.sides.size():
		var d: Dictionary = st.sides[i]
		var s: Dictionary = d.units.duplicate() if i == winner else { } # the beaten side falls (its men lost give the experience)
		if d.get("hero", "") != "" and i == winner:
			s[d.hero] = 1
		r.survivors.append(s)
		r.losses.append({ })
	return r


## A campaign field battle: the Humans' army (400 spearmen) beats a Dead army of 1000 swarm (HERO_XP_PER_MAN x 1000 experience).
func _field() -> Array:
	var c := Campaign.create(1)
	c.state.armies[0].regiments = c.state.new_regiments({ spearman = 400 })
	var dead := c.add_army(1, 4, { swarm = 1000 })
	_send(c, 0, 4)
	return [c, dead]


func test_win_gives_xp_and_level_pending() -> void:
	var x := _field()
	var c: Campaign = x[0]
	var st := c.battle_setup(1.0)
	c.apply_result(st, _all_alive(st, 0))
	var rec: Dictionary = c.state.armies[c.army_index(0)].champion
	T.ok(int(rec.xp) > 0, "the winning hero gained experience: %d" % int(rec.xp))
	T.ok(int(rec.level) >= 2, "and reached a level: %d" % int(rec.level))
	T.eq(int(rec.pending), int(rec.level) - 1, "one pending pick per level over the first")
	T.ok(c.level_offer(0).size() > 0, "a level-up offer is ready")
	T.eq(int(c.state.armies[c.army_index(x[1])].champion.xp), 0, "the beaten hero gains nothing")


func test_choose_skill_applies_and_clears() -> void:
	var c := Campaign.create(1)
	var rec: Dictionary = c.state.armies[0].champion
	rec.pending = 1
	var offer := c.level_offer(0)
	T.ok(offer.size() > 0, "an offer while a pick is pending")
	T.eq(c.level_offer(0), offer, "the same offer again (kept on the record)")
	T.ok(c.choose_skill(0, offer[0]), "the first is picked")
	T.eq(rec.skills, [offer[0]] as Array[String], "the skill is on the record")
	T.eq(int(rec.pending), 0, "the pick is spent")
	T.eq(c.level_offer(0), [] as Array[String], "no offer with nothing pending")
	T.ok(not c.choose_skill(0, offer[0]), "nothing left to pick")
	T.ok(not c.choose_skill(999, "blade_master"), "no such army")


## Phase D2 review fix: when the skill pool is used up, Heroes.offer returns [] and the pending pick is cleared, so the
## person's level-up panel never shows an empty offer.
func test_empty_offer_clears_pending() -> void:
	var c := Campaign.create(1)
	var rec: Dictionary = c.state.armies[0].champion
	for k: String in GameData.UNITS[rec.type].skill_weights:
		for _i in int(GameData.HERO_SKILLS[k].get("max", 1)):
			rec.skills.append(k)
	rec.pending = 1
	T.eq(c.level_offer(0), [] as Array[String], "every skill maxed: no offer")
	T.eq(int(rec.pending), 0, "the empty offer clears the pending pick")


## Review Focus 4: a pending pick and its offer survive a save and are offered again; a computer hero picks at once.
func test_pending_level_saved_and_offered() -> void:
	var c := Campaign.create(1)
	var rec: Dictionary = c.state.armies[0].champion
	rec.pending = 2
	var offer := c.level_offer(0)
	T.ok(offer.size() > 0, "an offer")
	T.eq(SaveGame.save(c.state, "slot1", DIR), OK, "saved")
	var got := SaveGame.load_slot("slot1", DIR)
	T.eq(got.error, "", "it loads")
	if got.state == null:
		return
	var back := Campaign.from_state(got.state)
	T.eq(int(back.state.armies[0].champion.pending), 2, "the pending picks survive the save")
	T.eq(back.level_offer(0), offer, "the same offer comes back")
	T.ok(back.choose_skill(0, offer[0]), "and may be picked after the load")
	# a computer faction's hero picks at once, in apply_result
	var d := Campaign.create(1)
	d.state.armies[0].regiments = d.state.new_regiments({ spearman = 400 })
	var dead := d.add_army(1, 4, { swarm = 10 })
	_send(d, 0, 4)
	var st := d.battle_setup(1.0)
	var r := _all_alive(st, 1)
	r.losses[0] = r.survivors[0]
	r.survivors[0] = { }
	d.apply_result(st, r)
	var dead_rec: Dictionary = d.state.armies[d.army_index(dead)].champion
	T.ok(int(dead_rec.xp) > 0, "the computer's hero gained experience: %d" % int(dead_rec.xp))
	T.eq(int(dead_rec.pending), 0, "it picks at once, nothing left pending")
	T.ok(dead_rec.skills.size() >= 1, "and has a skill: %s" % [dead_rec.skills])


func test_beaten_hero_gear_goes_to_winner() -> void:
	var c := Campaign.create(1)
	var dead := c.add_army(1, 4, { swarm = 100 })
	c.state.armies[c.army_index(dead)].champion.gear = {
		weapon = "rusted_falchion",
		trinket = "bone_charm",
	}
	_send(c, 0, 4)
	var st := c.battle_setup(1.0)
	var r := _all_alive(st, 0)
	r.losses[1] = r.survivors[1]
	r.survivors[1] = { }
	c.apply_result(st, r)
	var wrec: Dictionary = c.state.armies[c.army_index(0)].champion
	T.eq(wrec.gear.get("weapon", ""), "rusted_falchion", "the beaten hero's weapon goes to the winner")
	T.eq(wrec.gear.get("trinket", ""), "bone_charm", "and its trinket")
	var home: Dictionary = c.state.armies[c.army_index(dead)]
	T.eq(home.champion.gear, { }, "the beaten hero keeps no gear")
	T.ok(home.regiments.is_empty(), "and no troops")


## A winner with no hero (a town's garrison) takes no gear: it is lost.
func test_beaten_by_garrison_gear_lost() -> void:
	var c := Campaign.create(1)
	c.state.armies[0].champion.gear = { weapon = "oathbreaker_axe" }
	c.state.armies[0].cell = c.node_cell(9)
	T.eq(_send(c, 0, 3).get("kind", ""), "siege_started", "the Humans besiege Duskhallow")
	T.storm(c, 3)
	T.eq(c.state.pending_battle.kind, "siege", "an assault")
	var st := c.battle_setup(1.0)
	T.eq(st.sides[1].hero, "", "the Dead's city has no defending army hero")
	var r := _all_alive(st, 1)
	r.losses[0] = r.survivors[0]
	r.survivors[0] = { }
	c.apply_result(st, r)
	var home: Dictionary = c.state.armies[c.army_index(0)]
	T.eq(home.champion.gear, { }, "the beaten hero loses his gear")
	T.ok(home.regiments.is_empty(), "and his troops")
	for a: Dictionary in c.state.armies:
		for item: String in a.champion.gear.values():
			T.ok(item != "oathbreaker_axe", "nobody won the axe")
