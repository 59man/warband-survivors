extends RefCounted
## Phase E Task 13: the campaign's armies and garrisons are lists of regiments {id, key, men}. Recruit hires one full
## regiment, transfer and promote move a regiment by its id, a battle's losses come back per regiment id, and upkeep only
## counts men. Harrowgate (city 0) is the Humans', with their army 0 inside.


func _rich() -> Campaign:
	var c := Campaign.create(1)
	c.state.cities[0].buildings = { keep = 3, barracks = 3, range = 3, stable = 3, market = 1, wall = 1 }
	c.state.cities[0].garrison_regiments = c.state.new_regiments({ recruit = 60 })
	c.state.factions[0].gold = 1000000
	return c


func _find(regs: Array, rid: int) -> Dictionary:
	for r: Dictionary in regs:
		if r.id == rid:
			return r
	return { }


func test_recruit_whole_regiment() -> void:
	var c := _rich()
	var gar: Array = c.state.cities[0].garrison_regiments
	var before := gar.size()
	var rid: int = c.state.next_regiment
	var gold: int = c.state.factions[0].gold
	var size := Regiments.size_of("hunter")
	T.ok(c.recruit(0, "hunter"), "a regiment of hunters is hired")
	T.eq(gar.size(), before + 1, "one regiment more in the garrison")
	T.eq(gar[-1], { id = rid, key = "hunter", men = size }, "full size, the next id")
	T.eq(c.state.next_regiment, rid + 1, "the id is used up")
	T.eq(gold - c.state.factions[0].gold, GameData.UNITS.hunter.cost * size, "price x size")
	c.state.factions[0].gold = GameData.UNITS.hunter.cost * size - 1
	T.ok(not c.recruit(0, "hunter"), "one gold short of a whole regiment: nothing")
	T.eq(c.can_recruit(0, "hunter"), "Not enough gold", "and the reason says so")
	T.eq(gar.size(), before + 1, "no regiment added")


func test_transfer_by_regiment() -> void:
	var c := _rich()
	var gar: Array = c.state.cities[0].garrison_regiments
	var army: Array = c.state.armies[0].regiments
	var reg: Dictionary = gar[0].duplicate()
	var in_army := army.size()
	T.ok(c.transfer(0, reg.id, true), "the garrison regiment joins the army")
	T.eq(_find(army, reg.id), reg, "the same regiment, id and men kept")
	T.eq(_find(gar, reg.id), { }, "it left the garrison")
	T.eq(army.size(), in_army + 1, "one regiment more in the army")
	T.ok(not c.transfer(0, reg.id, true), "it is no longer in the garrison")
	T.ok(c.transfer(0, reg.id, false), "and goes back")
	T.eq(_find(gar, reg.id), reg, "back in the garrison")
	T.ok(not c.transfer(0, 99999, true), "an unknown id moves nothing")
	c.state.armies[0].cell = c.node_cell(4) # a road stop, no city
	var other: int = army[0].id
	T.ok(not c.transfer(0, other, false), "outside a city of its own nothing moves")
	T.eq(_find(army, other).is_empty(), false, "the regiment stays in the army")


func test_promote_regiment() -> void:
	var c := _rich()
	var reg: Dictionary = c.state.cities[0].garrison_regiments[0]
	var gold: int = c.state.factions[0].gold
	T.ok(c.promote(0, reg.id, "spearman"), "the recruits become spearmen")
	T.eq(reg.key, "spearman", "the whole regiment")
	T.eq(reg.men, 60, "its men")
	T.eq(gold - c.state.factions[0].gold, 60 * GameData.UNITS.recruit.up, "up per man")
	T.ok(not c.promote(0, reg.id, "knight"), "not a choice: refused")
	T.ok(not c.promote(0, 99999, "halberdier"), "an unknown id: refused")
	c.state.factions[0].gold = 60 * GameData.UNITS.spearman.up - 1
	T.ok(not c.promote(0, reg.id, "halberdier"), "a whole regiment or nothing: one gold short")
	T.eq(reg.key, "spearman", "unchanged")
	# A target with smaller regiments: the men are cut into the fewest that hold them, the first keeps the id.
	for k: String in GameData.UNITS:
		for to: String in GameData.UNITS[k].get("next", []):
			if GameData.UNITS[to].faction != "humans" or Regiments.size_of(to) >= Regiments.size_of(k):
				continue
			var d := _rich()
			d.state.cities[0].garrison_regiments = d.state.new_regiments({ k: Regiments.size_of(k) })
			var rid: int = d.state.cities[0].garrison_regiments[0].id
			T.ok(d.promote(0, rid, to), "%s to %s" % [k, to])
			var regs: Array = d.state.cities[0].garrison_regiments
			T.eq(Regiments.counts(regs), { to: Regiments.size_of(k) }, "%s: every man promoted" % to)
			T.eq(regs[0].id, rid, "%s: the first keeps the id" % to)
			for r: Dictionary in regs:
				T.ok(r.men <= Regiments.size_of(to), "%s: each fits a regiment" % to)
			return
	T.ok(false, "the Humans have a promotion into smaller regiments")


func test_battle_losses_per_regiment() -> void:
	var c := Campaign.create(1)
	c.add_army(1, 4, { swarm = 100 })
	c.state.armies[0].points = CampaignData.ARMY_POINTS * 10.0
	c.move_to_node(0, 4)
	var army: Array = c.state.armies[0].regiments
	var hit: Dictionary = army[0]
	var gone: Dictionary = army[army.size() - 1]
	var before := { }
	for r: Dictionary in army:
		before[r.id] = r.men
	var st := c.battle_setup(1.0)
	var r := BattleResult.new()
	r.winner = 0
	r.regiment_losses = [{ hit.id: 10, gone.id: gone.men }, { }]
	var left := Regiments.counts(army)
	left[hit.key] -= 10
	left[gone.key] -= gone.men
	r.survivors = [left.merged({ hero = 1 }), { }]
	r.losses = [{ }, Regiments.counts(st.sides[1].regiments)]
	c.apply_result(st, r)
	army = c.state.armies[0].regiments
	T.eq(_find(army, hit.id).get("men", 0), before[hit.id] - 10, "the hit regiment lost its 10")
	T.eq(_find(army, gone.id), { }, "a regiment at 0 is gone")
	for id: int in before:
		if id != hit.id and id != gone.id:
			T.eq(_find(army, id).get("men", 0), before[id], "regiment %d untouched" % id)
	# The sim counts its dead per campaign regiment.
	var d := Campaign.create(1)
	d.add_army(1, 4, { swarm = 100 })
	d.state.armies[0].points = CampaignData.ARMY_POINTS * 10.0
	d.move_to_node(0, 4)
	var squires: Dictionary = { }
	for g: Dictionary in d.state.armies[0].regiments:
		if g.key == "squire":
			squires = g
	var sim := BattleSim.new(d.battle_setup(1.0))
	for u in sim.units:
		if u.side == 0 and u.key == "squire":
			u.dead = true
	T.eq(sim.result().regiment_losses[0].get(squires.id, 0), squires.men, "the sim's dead, by regiment id")


func test_upkeep_unchanged_for_same_men() -> void:
	var c := Campaign.create(1)
	# Numbers of the start before regiments (phase E Task 13 measure): the same men cost the same.
	T.eq(c.upkeep(0), 30, "Humans' upkeep")
	T.eq(c.feed(0), 330.0, "Humans' feed")
	T.eq(c.upkeep(1), 0, "the Dead pay no upkeep: their economy has none (phase 8 Part 2 Task 1)")
	T.eq(c.troops(0), { spearman = 60, recruit = 120, archer = 40, hunter = 80, squire = 30 }, "Humans' troops")
	# The same men cut differently: two half regiments weigh what one full one does.
	var gar: Array = c.state.cities[0].garrison_regiments
	gar.append({ id = c.state.next_regiment, key = "spearman", men = 40 })
	gar.append({ id = c.state.next_regiment + 1, key = "spearman", men = 35 })
	c.state.next_regiment += 2
	T.eq(c.upkeep(0), 38, "75 more spearmen in two regiments")
	T.eq(c.feed(0), 405.0, "and their food")
	gar.resize(gar.size() - 2)
	gar.append_array(c.state.new_regiments({ spearman = 75 }))
	T.eq(c.upkeep(0), 38, "the same 75 cut by from_counts")
