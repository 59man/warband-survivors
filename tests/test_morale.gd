extends RefCounted
## Morale, routing, rally and the end of a field battle (phase 3 Task 2). Direct calls of _hit, _shake and _think
## keep each rule on its own; the stepped tests run the whole sim.

const MORALE_STATE_SKIRMISH := 1732466266 # phase E Task 3 (rigid melee: men in ranks strike from their slots, only the front ranks; a Charge attacks the nearest band in ranks) changed it on purpose: 1045805931 -> 1732466266 (siege unchanged); phase E Task 2 (regiments: a band per regiment at spawn, ranks that march and wheel, walking orders) changed it on purpose: 2345268417 -> 1045805931 and siege 2921230849 -> 493692735; phase 6 Task 5 (TROOP_HP_SCALE 8.5) changed it on purpose: 146621716 -> 2345268417; battle pace 45 and fresh charges (owner 2026-11-21) changed it on purpose: 2271303924 -> 146621716 and siege 1691041733 -> 3458582643; battle pace (owner 2026-11-21: troop hp x10, dmg x0.2) changed it on purpose: 714866701 -> 2271303924 and siege 516847146 -> 1691041733; 1359149996 -> 714866701 and siege 2836829270 -> 516847146 by the owner's slower bows (2026-11-21) on purpose; state_hash after 300 steps, seed 1, before morale existed (phase 3 after Task 1); 3289519271 -> 1359149996 and the siege hash 1697559780 -> 3216371890 by phase 4 Task 3 (bow reach and fire rate) on purpose
const MORALE_STATE_SIEGE := 493692735 # phase E Task 2 (regiments: a band per regiment at spawn, ranks that march and wheel, walking orders) changed it on purpose: 2921230849 -> 493692735; phase 7 Task 14b (wall sections are structure units) changed it on purpose: 2220296395 -> 2921230849, the BATTLE line stays the same; phase 7 Task 14 (towers get hit points, Ruling 13) changed it on purpose: 2063900317 -> 2220296395, only the towers' hp (with the old hp written back the hash is the old one); phase 6 Task 5 (TROOP_HP_SCALE 8.5, GATE_HP_SCALE 3.75) changed it on purpose: 1372694149 -> 2063900317; 3458582643 -> 1372694149 by the scaled towers and gate x4 (2026-11-22) on purpose; 3216371890 -> 2836829270 by phase 4 Task 5 on purpose: the siege preset brings 2 ladders


func side(faction: String, units: Dictionary, at: Vector2, hero := "") -> Dictionary:
	return { faction = faction, controller = "ai", hero = hero, units = units, at = at }


## A field battle (no waves, so morale is on). `arena` is the base one unless given.
func field(a: Dictionary, b: Dictionary, arena := Rect2(0, 0, 160, 100)) -> BattleSim:
	var st := BattleSetup.new()
	st.seed = 3
	st.arena = arena
	st.sides.append(a)
	st.sides.append(b)
	return BattleSim.new(st)


func put(s: BattleSim, u: SimUnit, p: Vector2, facing := Vector2.RIGHT) -> void:
	s._teleport(u, p)
	u.facing = facing


## One think of `u` on its own schedule (the morale step runs only on a unit's own think step).
func think_now(s: BattleSim, u: SimUnit) -> void:
	s._build_grids()
	s._step_index = (6 - u.id % 6) % 6
	s._think(u)


func events_of(s: BattleSim, kind: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e in s.events:
		if e.kind == kind:
			out.append(e)
	return out


func test_morale_runs_only_in_field_battles_without_waves() -> void:
	T.ok(BattleSim.new(Presets.make("field", 1, 0.1)).morale_on, "field")
	T.ok(BattleSim.new(Presets.make("mirror", 1)).morale_on, "mirror")
	T.ok(not BattleSim.new(Presets.make("skirmish", 1)).morale_on, "skirmish has waves")
	T.ok(not BattleSim.new(Presets.make("last_stand", 1)).morale_on, "last_stand has waves")
	T.ok(not BattleSim.new(Presets.make("siege", 1, 0.1)).morale_on, "siege")
	T.ok(not BattleSim.new(Presets.make("defence", 1, 0.1)).morale_on, "defence")


func test_every_troop_has_morale_and_the_hero_none() -> void:
	for k: String in GameData.UNITS:
		var d: Dictionary = GameData.UNITS[k]
		var u := SimUnit.from_data(k, 0, Vector2.ZERO, 0)
		if d.get("structure", false) or d.cls == "hero" or d.get("engine", false): # an engine never routs (Ruling 12)
			T.eq(u.max_morale, 0.0, k + " has no morale")
		else:
			T.ok(u.max_morale > 0.0, k + " has morale")
			T.eq(u.morale, u.max_morale, k + " starts full")


func test_ally_death_costs_morale_within_the_radius_only() -> void:
	var s := field(side("humans", { spearman = 3 }, Vector2(60, 50)), side("dead", { swarm = 1 }, Vector2(90, 50)))
	var v := s.units[0]
	var near := s.units[1]
	var far := s.units[2]
	var att := s.units[3]
	put(s, v, Vector2(50, 50))
	put(s, near, Vector2(50 + GameData.MORALE.ally_death_r - 1.0, 50))
	put(s, far, Vector2(50 + GameData.MORALE.ally_death_r + 3.0, 50))
	put(s, att, Vector2(50, 51.2))
	s._build_grids()
	v.hp = 1.0
	s._hit(att, v)
	T.ok(v.dead, "the victim died")
	T.near(near.morale, near.max_morale - GameData.MORALE.ally_death * GameData.MORALE.loss_scale, 0.001, "near ally")
	T.eq(far.morale, far.max_morale, "ally beyond the radius")
	T.eq(att.morale, att.max_morale, "the killer's side is not shaken")


func test_flank_rear_and_front_hits() -> void:
	var s := field(side("humans", { spearman = 3 }, Vector2(60, 50)), side("dead", { swarm = 1 }, Vector2(90, 50)))
	var att := s.units[3]
	put(s, att, Vector2(52, 50))
	var front := s.units[0]
	put(s, front, Vector2(50, 50), Vector2.RIGHT)
	var flank := s.units[1]
	put(s, flank, Vector2(50, 50), Vector2.UP)
	var rear := s.units[2]
	put(s, rear, Vector2(50, 50), Vector2.LEFT)
	for v: SimUnit in [front, flank, rear]:
		s._hit(att, v)
	T.eq(front.morale, front.max_morale, "front hit costs nothing")
	T.near(flank.morale, flank.max_morale - GameData.MORALE.flank_hit / GameData.BATTLE_PACE * GameData.MORALE.loss_scale, 0.001, "flank hit")
	T.near(rear.morale, rear.max_morale - GameData.MORALE.rear_hit / GameData.BATTLE_PACE * GameData.MORALE.loss_scale, 0.001, "rear hit")


func test_an_arrow_never_costs_morale_by_side() -> void:
	var s := field(side("humans", { spearman = 1 }, Vector2(60, 50)), side("dead", { shooter = 1 }, Vector2(90, 50)))
	var v := s.units[0]
	put(s, v, Vector2(50, 50), Vector2.LEFT)
	put(s, s.units[1], Vector2(58, 50))
	s._hit(s.units[1], v)
	T.eq(v.morale, v.max_morale, "arrow in the back")


func test_a_charge_that_lands_costs_charged() -> void:
	var s := field(side("humans", { archer = 1 }, Vector2(60, 50)), side("dead", { charger = 1 }, Vector2(90, 50)))
	var v := s.units[0]
	var att := s.units[1]
	put(s, v, Vector2(50, 50), Vector2.RIGHT)
	put(s, att, Vector2(51, 50))
	att.run = 10.0
	T.ok(Combat.charge_applies(att, v), "the charge applies (archers do not brace)")
	s._hit(att, v)
	T.near(v.morale, v.max_morale - GameData.MORALE.charged * GameData.MORALE.loss_scale, 0.001, "charged, front hit") # not divided by the pace: a charge is fresh


func test_outnumbered_unit_loses_morale_per_second() -> void:
	var s := field(
		side("humans", { spearman = 3 }, Vector2(60, 50)),
		side("dead", { swarm = 6 }, Vector2(90, 50)),
	)
	var u := s.units[0]
	put(s, u, Vector2(49.2, 50))
	put(s, s.units[1], Vector2(48.4, 50.6))
	put(s, s.units[2], Vector2(50.0, 49.2))
	for i in 6:
		put(s, s.units[3 + i], Vector2(50.4 + 0.4 * i, 50.8 + 0.2 * (i % 2)))
	think_now(s, u)
	T.near(u.morale, u.max_morale - GameData.MORALE.outnumber_rate / GameData.BATTLE_PACE * GameData.MORALE.loss_scale * 0.2, 0.001, "6 foes against 2 friends for 0.2 s")


func test_evenly_matched_unit_loses_nothing() -> void:
	var s := field(
		side("humans", { spearman = 4 }, Vector2(60, 50)),
		side("dead", { swarm = 3 }, Vector2(90, 50)),
	)
	var u := s.units[0]
	put(s, u, Vector2(49.2, 50))
	put(s, s.units[1], Vector2(48.4, 50.6))
	put(s, s.units[2], Vector2(50.0, 49.2))
	put(s, s.units[3], Vector2(50.0, 50.8))
	for i in 3:
		put(s, s.units[4 + i], Vector2(50.4 + 0.4 * i, 50.8))
	think_now(s, u)
	T.eq(u.morale, u.max_morale, "3 foes against 3 friends is not outnumbered")


func test_calm_unit_recovers_and_the_hero_helps() -> void:
	var s := field(
		side("humans", { spearman = 1 }, Vector2(60, 50), "hero"),
		side("dead", { swarm = 1 }, Vector2(150, 90)),
	)
	var u := s.units[1]
	put(s, s.units[2], Vector2(150, 90))
	put(s, s.units[0], Vector2(10, 10)) # the hero far away
	put(s, u, Vector2(60, 50))
	u.morale = 10.0
	think_now(s, u)
	T.near(u.morale, 10.0 + GameData.MORALE.recover_rate * 0.2, 0.001, "calm: recover_rate")
	put(s, s.units[0], Vector2(60 + GameData.MORALE.hero_aura_radius - 1.0, 50))
	u.morale = 10.0
	think_now(s, u)
	T.near(
		u.morale,
		10.0 + (GameData.MORALE.recover_rate + GameData.MORALE.hero_aura_rate / GameData.BATTLE_PACE) * 0.2,
		0.001,
		"calm and by the hero",
	)
	u.morale = u.max_morale
	think_now(s, u)
	T.eq(u.morale, u.max_morale, "never above max")


func test_no_recovery_with_a_foe_near() -> void:
	var s := field(side("humans", { spearman = 1 }, Vector2(60, 50)), side("dead", { swarm = 1 }, Vector2(90, 50)))
	put(s, s.units[1], Vector2(60 + GameData.MORALE.calm_r - 2.0, 50))
	s.units[0].morale = 10.0
	think_now(s, s.units[0])
	T.eq(s.units[0].morale, 10.0, "a foe within calm_r: no recovery")


func test_hero_fall_shakes_every_own_unit_and_the_hero_never_routs() -> void:
	var s := field(
		side("humans", { spearman = 2 }, Vector2(60, 50), "hero"),
		side("dead", { swarm = 2 }, Vector2(90, 50)),
	)
	var hero := s.units[0]
	put(s, hero, Vector2(30, 50))
	put(s, s.units[1], Vector2(10, 10)) # far from the hero: still shaken
	put(s, s.units[2], Vector2(31, 50))
	s._build_grids()
	hero.hp = 0.01 # a swarm hit is below 1 hit point at the battle pace
	s._hit(s.units[3], hero)
	T.ok(hero.dead, "hero died")
	for i in [1, 2]:
		T.near(s.units[i].morale, s.units[i].max_morale - GameData.MORALE.hero_fall * GameData.MORALE.loss_scale, 0.001, "own unit %d" % i)
	T.eq(s.units[4].morale, s.units[4].max_morale, "the other side")
	var h2 := field(side("humans", { spearman = 1 }, Vector2(60, 50), "hero"), side("dead", { swarm = 1 }, Vector2(90, 50)))
	h2._shake(h2.units[0], 1000000.0)
	T.ok(not h2.units[0].routed, "the hero never routs")


func test_last_death_is_the_time_of_the_latest_death() -> void:
	var s := field(side("humans", { spearman = 1 }, Vector2(60, 50)), side("dead", { swarm = 1 }, Vector2(90, 50)))
	T.eq(s.last_death, 0.0, "none yet")
	s.time = 5.0
	put(s, s.units[1], Vector2(61, 50))
	s.units[0].hp = 0.01 # a swarm hit is below 1 hit point at the battle pace
	s._hit(s.units[1], s.units[0])
	T.eq(s.last_death, 5.0, "latest death")


func test_unit_at_zero_morale_routs_ignores_orders_and_runs_from_the_foe() -> void:
	var s := field(side("humans", { spearman = 1 }, Vector2(80, 50)), side("dead", { swarm = 1 }, Vector2(90, 50)))
	var u := s.units[0]
	put(s, s.units[1], Vector2(90, 50))
	put(s, u, Vector2(80, 50))
	s._build_grids()
	s._shake(u, u.max_morale / GameData.MORALE.loss_scale)
	T.ok(u.routed, "routed at 0")
	T.eq(events_of(s, "rout").size(), 1, "one rout event")
	T.eq(events_of(s, "rout")[0].id, u.id, "of that unit")
	s.give_order(0, "all", BattleSim.Order.CHARGE)
	var x0 := u.pos.x
	for i in 30:
		s.step()
	T.ok(u.routed, "still routed")
	T.ok(u.target == null, "no target")
	T.ok(u.pos.x < x0 - 5.0, "ran west, away from the foe: %s" % u.pos)
	T.ok(u.facing.x < -0.9, "faces the way it runs")
	var speed := u.speed * GameData.MORALE.rout_speed
	T.ok(x0 - u.pos.x < speed * 1.0 + 0.5, "no faster than rout_speed")


func test_routed_units_are_skipped_by_group_selection_and_formation() -> void:
	var s := field(side("humans", { spearman = 2 }, Vector2(60, 50)), side("dead", { swarm = 1 }, Vector2(120, 50)))
	s._shake(s.units[0], 1000000.0)
	T.eq(s.group_ids(0, "inf"), [1] as Array[int], "the routed one is not selected")


func test_a_pursuer_hits_a_fleeing_unit_from_behind() -> void:
	var s := field(side("humans", { spearman = 1 }, Vector2(100, 50)), side("dead", { rider = 1 }, Vector2(108, 50)))
	put(s, s.units[0], Vector2(100, 50))
	put(s, s.units[1], Vector2(108, 50))
	s._build_grids()
	s._shake(s.units[0], 1000000.0)
	var side_hit := -1
	for i in 200:
		s.step()
		for e in events_of(s, "hit"):
			if e.target == 0 and side_hit == -1:
				side_hit = e.side
		if side_hit != -1:
			break
	T.eq(side_hit, Combat.REAR, "the rider caught it from behind")


func rout_far_from_foes() -> BattleSim: # a big arena: the runner has a long way to the edge and nobody near
	var s := field(
		side("humans", { spearman = 1 }, Vector2(200, 200)),
		side("dead", { swarm = 1 }, Vector2(390, 390)),
		Rect2(0, 0, 400, 400),
	)
	s._build_grids()
	s._shake(s.units[0], 1000000.0)
	return s


func test_loss_scale() -> void:
	T.near(GameData.MORALE.loss_scale, 0.95, 0.0001, "phase 6 Task 5: morale losses 5 % smaller (0.65 before, owner phase C)")
	var s := field(side("humans", { spearman = 1 }, Vector2(60, 50)), side("dead", { swarm = 1 }, Vector2(90, 50)))
	var v := s.units[0]
	put(s, v, Vector2(50, 50), Vector2.UP)
	put(s, s.units[1], Vector2(52, 50))
	s._hit(s.units[1], v)
	T.near(v.max_morale - v.morale, GameData.MORALE.flank_hit / GameData.BATTLE_PACE * 0.95, 0.001, "a flank hit costs flank_hit x 0.95 / BATTLE_PACE")
	s._shake(v, 10.0)
	T.near(v.max_morale - v.morale, (GameData.MORALE.flank_hit / GameData.BATTLE_PACE + 10.0) * 0.95, 0.001, "every _shake is scaled")


## A Dead ghoul and a human spearman 8 m off (inside calm_r, so nothing recovers); the ghoul is the unit under test.
func crumble_pair() -> BattleSim:
	var s := field(side("humans", { spearman = 1 }, Vector2(60, 50)), side("dead", { swarm = 1 }, Vector2(90, 50)))
	put(s, s.units[0], Vector2(50, 50))
	put(s, s.units[1], Vector2(58, 50))
	s._build_grids()
	return s


func test_dead_crumble() -> void:
	var s := crumble_pair()
	var g := s.units[1]
	T.eq(g.breaks, "crumble", "a Dead troop crumbles")
	T.eq(s.units[0].breaks, "rout", "a Human troop routs (the default)")
	s._shake(g, g.max_morale * 10.0)
	T.ok(g.crumbling, "crumbling at 0 morale")
	T.ok(not g.routed, "not routed")
	T.eq(g.morale, 0.0, "morale stays at 0")
	T.ok(events_of(s, "rout").is_empty(), "no rout event")
	s.give_order(1, "all", BattleSim.Order.CHARGE)
	T.eq(s.sides[1].bands[g.band].order, BattleSim.Order.CHARGE, "it takes orders and keeps its order")
	var hp0 := g.hp
	s._morale_step(g)
	T.near(hp0 - g.hp, GameData.MORALE.crumble_rate / GameData.BATTLE_PACE * g.max_hp * BattleSim.THINK_EVERY * BattleSim.STEP, 0.0001, "loses crumble_rate x max_hp per second")
	T.ok(g.crumbling, "still crumbling at 0 morale")
	g.morale = GameData.MORALE.waver_at * g.max_morale + 1.0
	hp0 = g.hp
	s._morale_step(g)
	T.ok(not g.crumbling, "stops above waver_at")
	T.eq(g.hp, hp0, "no more hit point loss")
	var marks := s.morale_marks(1)
	T.ok(marks.is_empty(), "no mark once it holds again")
	s._shake(g, g.max_morale * 10.0)
	marks = s.morale_marks(0)
	T.eq(marks.size(), 1, "a crumbling band shows like a routed one")
	T.eq(marks[0].state, "rout", "red")


func test_crumble_ends() -> void:
	# The foe cannot hurt (0 dmg) and cannot die: the ghoul never calms (foe within calm_r) and so never recovers.
	var s := crumble_pair()
	var g := s.units[1]
	var f := s.units[0]
	f.dmg = 0.0
	f.hp = 1.0e9
	s._shake(g, g.max_morale * 10.0)
	var steps := 0
	var secs := 1.0 / (GameData.MORALE.crumble_rate / GameData.BATTLE_PACE) # 1250 s at the battle pace
	while not s.over() and steps < (secs + 30.0) * 30:
		s.step()
		steps += 1
	T.ok(g.dead, "the crumbling ghoul died")
	T.ok(not g.fled, "it did not run")
	T.ok(s.over(), "the battle ended")
	T.eq(s.winner(), 0, "the other side won")
	T.near(steps / 30.0, secs, 1.5, "in max_hp / (crumble_rate / BATTLE_PACE x max_hp) seconds")
	T.eq(events_of(s, "death").size(), 1, "one death event")


func test_crumbling_units_count_as_fighting() -> void:
	var s := crumble_pair()
	s._shake(s.units[1], 1000.0)
	T.eq(s.fighting(1), 1, "a crumbling unit is still fighting")
	T.ok(not s.over(), "the battle goes on")


func test_routed_unit_rallies_after_a_calm_while() -> void:
	var s := rout_far_from_foes()
	var u := s.units[0]
	var steps := 0
	while u.routed and steps < 600:
		s.step()
		steps += 1
	T.ok(not u.routed, "rallied")
	var want := GameData.MORALE.rally_at * u.max_morale / GameData.MORALE.rally_rate
	T.near(steps / 30.0, want, 0.6, "after about rally_at x max / rally_rate seconds")
	T.ok(u.morale >= GameData.MORALE.rally_at * u.max_morale - 0.01, "morale at rally_at x max")
	T.ok(not u.dead, "still on the field")


func test_rally_event_and_back_in_the_band() -> void:
	var s := rout_far_from_foes()
	var u := s.units[0]
	var band := u.band
	var seen := false
	for i in 600:
		s.step()
		if not events_of(s, "rally").is_empty():
			seen = true
			break
	T.ok(seen, "rally event")
	T.eq(u.band, band, "same band")
	T.ok(s.sides[0].bands.has(band), "its band still exists")


func test_no_rally_while_a_foe_is_near() -> void:
	var s := field(side("humans", { spearman = 1 }, Vector2(60, 50)), side("dead", { swarm = 1 }, Vector2(90, 50)))
	var u := s.units[0]
	var foe := s.units[1]
	put(s, foe, Vector2(70, 50))
	foe.dmg = 0.0
	foe.speed = 0.0
	s._build_grids()
	s._shake(u, 1000000.0)
	for i in 100: # 20 s of thinks, the foe within rally_safe
		s._rout_think(u)
	T.ok(u.routed, "no rally with a foe near")
	T.eq(u.morale, 0.0, "no gain either")
	put(s, foe, Vector2(70 + GameData.MORALE.rally_safe + 5.0, 50))
	s._build_grids()
	for i in 100:
		s._rout_think(u)
		if not u.routed:
			break
	T.ok(not u.routed, "rallies once the foe is beyond rally_safe")


func test_a_routed_unit_at_the_edge_has_fled() -> void:
	var s := field(side("humans", { spearman = 1 }, Vector2(20, 50)), side("dead", { swarm = 1 }, Vector2(140, 50)))
	var u := s.units[0]
	put(s, u, Vector2(10, 50))
	s._build_grids()
	s._shake(u, 1000000.0)
	var fled := false
	for i in 120:
		s.step()
		if not events_of(s, "fled").is_empty():
			fled = true
			break
	T.ok(fled, "fled event")
	T.ok(u.fled and u.dead, "fled and dead for every loop")
	T.eq(s._dead[u.id], 1, "in the packed dead flags")
	var r := s.result()
	T.eq(r.survivors[0].get("spearman", 0), 1, "a survivor")
	T.ok(not r.losses[0].has("spearman"), "not a loss")
	T.ok(s.alive(0).is_empty(), "not alive")


func rout_two_far_from_foes() -> BattleSim: # side 0 is a person's: no computer reorders its bands
	var mine := side("humans", { spearman = 2 }, Vector2(200, 200), "hero")
	mine.controller = "human"
	var s := field(
		mine,
		side("dead", { swarm = 1 }, Vector2(390, 390)),
		Rect2(0, 0, 400, 400),
	)
	s._build_grids()
	s._shake(troops(s, 0)[0], 1000000.0)
	return s


func steps_to_rally(s: BattleSim, u: SimUnit) -> void:
	var n := 0
	while u.routed and n < 900:
		s.step()
		n += 1
	T.ok(not u.routed, "rallied")


## Phase E Task 2: a runner stays in his regiment; an order given while he runs reaches the band, and he takes it on rally.
func test_rally_current_order() -> void:
	var s := rout_two_far_from_foes()
	var u := troops(s, 0)[0]
	var mate := troops(s, 0)[1]
	T.eq(s.sides[0].bands[u.band].order, BattleSim.Order.FOLLOW, "it started with the default order")
	s.give_order(0, "inf", BattleSim.Order.CHARGE) # the routed one is skipped, his band is not
	T.eq(u.band, mate.band, "the runner is still in his regiment")
	steps_to_rally(s, u)
	T.eq(u.band, mate.band, "still with his mate")
	T.eq(s.sides[0].bands[u.band].order, BattleSim.Order.CHARGE, "its order is Charge, not the old one")


func test_rally_keeps_the_band_while_mates_are_unordered() -> void:
	var s := rout_two_far_from_foes()
	var u := troops(s, 0)[0]
	var band := u.band
	steps_to_rally(s, u)
	T.eq(u.band, band, "no order was given: same band")
	T.eq(troops(s, 0)[1].band, band, "with its mate")


func test_a_side_that_is_all_routed_ends_the_battle() -> void:
	var s := field(side("humans", { spearman = 3 }, Vector2(60, 50)), side("dead", { spearman = 3 }, Vector2(100, 50)))
	T.ok(not s.over(), "going on")
	for u in s.alive(1):
		s._shake(u, 1000000.0)
	T.ok(s.over(), "over at once")
	T.eq(s.winner(), 0, "the other side wins")
	var r := s.result()
	T.eq(r.winner, 0, "result winner")
	T.eq(r.survivors[1].get("spearman", 0), 3, "routed units are survivors")
	T.ok(r.losses[1].is_empty(), "no losses")
	T.eq(s.fighting(1), 0, "none fighting")
	T.eq(s.fighting(0), 3, "all fighting")
	T.eq(s.routed_share(1), 1.0, "all routed")
	T.eq(s.routed_share(0), 0.0, "none routed")


func test_everyone_routed_on_both_sides_is_a_draw() -> void:
	var s := field(side("humans", { spearman = 2 }, Vector2(60, 50)), side("dead", { spearman = 2 }, Vector2(100, 50)))
	for u in s.alive(0) + s.alive(1):
		s._shake(u, 1000000.0)
	T.ok(s.over(), "over")
	T.eq(s.winner(), -1, "nobody won")


func test_a_side_with_only_its_hero_left_keeps_fighting() -> void:
	var s := field(
		side("humans", { spearman = 2 }, Vector2(60, 50), "hero"),
		side("dead", { spearman = 2 }, Vector2(100, 50)),
	)
	s._shake(s.units[1], 1000000.0)
	s._shake(s.units[2], 1000000.0)
	T.ok(not s.over(), "the hero is still fighting")
	T.eq(s.fighting(0), 1, "one fighting")
	T.eq(s.routed_share(0), 1.0, "both troops routed")
	T.eq(s.routed_share(1), 0.0, "none of the others")
	for u in s.alive(1):
		s._shake(u, 1000000.0)
	T.ok(s.over(), "now the other side is routed too")
	T.eq(s.winner(), 0, "the hero's side wins")


func test_routed_share_is_zero_with_no_troops() -> void:
	var s := field(side("humans", { }, Vector2(60, 50), "hero"), side("dead", { spearman = 1 }, Vector2(100, 50)))
	T.eq(s.routed_share(0), 0.0, "no troops")


func test_a_boxed_in_routed_unit_neither_loops_nor_blocks_the_end() -> void:
	var st := BattleSetup.new()
	st.seed = 1
	st.sides.append(side("humans", { spearman = 1 }, Vector2(52, 50)))
	st.sides.append(side("dead", { swarm = 3 }, Vector2(30, 50)))
	for r: Rect2 in [Rect2(44, 44, 16, 4), Rect2(44, 52, 16, 4), Rect2(44, 44, 4, 12), Rect2(56, 44, 4, 12)]:
		st.blocks.append({ rect = r, piece = "wall" })
	var s := BattleSim.new(st)
	var u := s.units[0]
	T.ok(Rect2(48, 48, 8, 4).has_point(u.pos), "starts in the room: %s" % u.pos)
	s._build_grids()
	s._shake(u, 1000000.0)
	T.ok(s.over(), "its side has nobody fighting: over")
	for i in 300:
		s.step()
	T.ok(u.routed and not u.dead, "still there, still routed")
	T.ok(Rect2(48, 48, 8, 4).grow(0.01).has_point(u.pos), "never left the room: %s" % u.pos)
	T.eq(s.winner(), 1, "the foes win")


func test_skirmish_and_siege_never_rout_and_keep_their_hashes() -> void:
	var sk := BattleSim.new(Presets.make("skirmish", 1))
	var sg := BattleSim.new(Presets.make("siege", 1))
	for i in 300:
		sk.step()
		sg.step()
	T.eq(sk.state_hash(), MORALE_STATE_SKIRMISH, "skirmish unchanged")
	T.eq(sg.state_hash(), MORALE_STATE_SIEGE, "siege unchanged")
	for s: BattleSim in [sk, sg]:
		for u in s.units:
			T.ok(not u.routed and not u.fled, "nobody routs without morale")


func test_morale_battle_is_deterministic() -> void:
	var hs: Array[int] = []
	for r in 2:
		var s := BattleSim.new(Presets.make("mirror", 2))
		for i in 600:
			s.step()
		hs.append(s.state_hash())
	T.eq(hs[0], hs[1], "same seed, same state")


## A rider (cavalry prefers ranged foes in _nearest) with a spearman close and an archer farther off.
func rider_with_foes(spear_at: Vector2, archer_at: Vector2) -> BattleSim:
	var s := field(
		side("humans", { rider = 1 }, Vector2(100, 150)),
		side("dead", { }, Vector2(300, 150)),
		Rect2(0, 0, 400, 300),
	)
	s.spawn("spearman", 1, spear_at)
	s.spawn("archer", 1, archer_at)
	put(s, s.units[0], Vector2(100, 150))
	put(s, s.units[1], spear_at)
	put(s, s.units[2], archer_at)
	s._build_grids()
	return s


func test_a_routed_rider_runs_from_the_nearest_foe_not_the_nearest_archer() -> void:
	var s := rider_with_foes(Vector2(105, 150), Vector2(100, 158)) # archer: 0.2 x 64 < 25, the biased search picks it
	s._shake(s.units[0], 1000000.0)
	T.ok(s.units[0].flee_dir.x < -0.9, "flees west from the spearman beside it: %s" % s.units[0].flee_dir)


func test_a_routed_rider_does_not_rally_with_a_spearman_within_rally_safe() -> void:
	var near := GameData.MORALE.rally_safe - 5.0
	var far := GameData.MORALE.rally_safe + 15.0 # 0.2 x far^2 < near^2: the biased search picks the archer
	var s := rider_with_foes(Vector2(100 + near, 150), Vector2(100, 150 + far))
	s._shake(s.units[0], 1000000.0)
	for i in 60:
		s._rout_think(s.units[0])
	T.ok(s.units[0].routed, "no rally with a spearman within rally_safe")
	T.eq(s.units[0].morale, 0.0, "no gain")


func test_a_rider_with_a_spearman_within_calm_r_is_not_calm() -> void:
	var near := GameData.MORALE.calm_r - 1.0
	var far := GameData.MORALE.calm_r + 3.0
	var s := rider_with_foes(Vector2(100 + near, 150), Vector2(100, 150 + far))
	T.ok(not s._calm(s.units[0]), "a foe within calm_r, whatever the cavalry preference")
	var s2 := rider_with_foes(Vector2(100 + far + 20.0, 150), Vector2(100, 150 + far + 20.0))
	T.ok(s2._calm(s2.units[0]), "calm with every foe beyond calm_r")


func test_a_unit_that_routs_in_a_crush_runs_straight_away() -> void:
	var s := field(side("humans", { spearman = 1 }, Vector2(80, 50)), side("dead", { swarm = 1 }, Vector2(90, 50)))
	put(s, s.units[0], Vector2(80, 50))
	put(s, s.units[1], Vector2(90, 50))
	s._build_grids()
	s._push[0] = Vector2(0.0, 1.0) # what the crowd pushed it with when it broke
	s._shake(s.units[0], 1000000.0)
	T.eq(s._push[0], Vector2.ZERO, "the stale push is cleared")
	for i in 15:
		s.step()
	T.near(s.units[0].pos.y, 50.0, 0.05, "no sideways drift: %s" % s.units[0].pos)
	T.ok(s.units[0].pos.x < 78.0, "ran away: %s" % s.units[0].pos)


## Marks (task 3): a band of `n` spearmen per side, morale and routed set by hand.
func marks_sim(n := 6) -> BattleSim:
	return field(side("humans", { spearman = n }, Vector2(40, 50)), side("dead", { swarm = n }, Vector2(120, 50)))


func troops(s: BattleSim, side_i: int) -> Array[SimUnit]:
	var out: Array[SimUnit] = []
	for u in s.units:
		if u.side == side_i and u.max_morale > 0.0:
			out.append(u)
	return out


func test_a_third_routed_gives_one_rout_mark_at_their_centre_and_no_waver() -> void:
	var s := marks_sim()
	var us := troops(s, 0)
	for i in 2:
		us[i].routed = true
		us[i].pos = Vector2(10 + i * 2, 20)
	us[2].morale = 1.0 # low, but a band with routed units gives no waver mark
	var m := s.morale_marks(0).filter(func(x: Dictionary) -> bool: return x.side == 0)
	T.eq(m.size(), 1, "one mark")
	T.eq(m[0].state, "rout", "rout")
	T.eq(m[0].n, 2, "the routed count")
	T.near(m[0].pos.distance_to(Vector2(11, 20)), 0.0, 0.01, "centre of the routed")


func test_a_calm_band_gives_no_mark_and_a_wavering_band_gives_waver() -> void:
	var s := marks_sim()
	T.eq(s.morale_marks(0).size(), 0, "calm")
	for u in troops(s, 0):
		u.morale = u.max_morale * 0.4
	var m := s.morale_marks(0)
	T.eq(m.size(), 1, "one band")
	T.eq(m[0].state, "waver", "waver")
	T.eq(m[0].n, 6, "all of the band")
	var one := troops(s, 0)[0]
	one.routed = true # 1 of 6 routed: under a third, no rout mark; the other 5 still waver
	var w := s.morale_marks(0)
	T.eq(w.size(), 1, "a few routed: only the waver mark")
	T.eq(w[0].n, 5, "the wavering ones")


func test_half_wavering_none_routed_gives_one_waver_mark() -> void:
	var s := marks_sim()
	var us := troops(s, 0)
	for i in 3:
		us[i].morale = us[i].max_morale * 0.3
		us[i].pos = Vector2(10 + i, 20)
	var m := s.morale_marks(0)
	T.eq(m.size(), 1, "one mark")
	T.eq(m[0].state, "waver", "waver")
	T.eq(m[0].n, 3, "the wavering ones")
	T.near(m[0].pos.distance_to(Vector2(11, 20)), 0.0, 0.01, "centre of the wavering")


func test_a_third_routed_and_the_rest_wavering_gives_only_rout() -> void:
	var s := marks_sim()
	var us := troops(s, 0)
	for i in us.size():
		if i < 2:
			us[i].routed = true
		else:
			us[i].morale = us[i].max_morale * 0.3
	var m := s.morale_marks(0)
	T.eq(m.size(), 1, "one mark")
	T.eq(m[0].state, "rout", "rout only")


func test_the_viewer_sees_foe_rout_but_not_foe_waver() -> void:
	var s := marks_sim()
	for u in troops(s, 1):
		u.morale = u.max_morale * 0.2
	T.eq(s.morale_marks(0).size(), 0, "foe wavering is hidden")
	T.eq(s.morale_marks(1).size(), 1, "the foe's own side sees it")
	for u in troops(s, 1):
		u.routed = true
	var m := s.morale_marks(0)
	T.eq(m.size(), 1, "foe rout shown")
	T.eq(m[0].side, 1, "of side 1")


func test_marks_follow_the_units_and_none_in_sieges() -> void:
	var s := marks_sim()
	var us := troops(s, 0)
	for u in us:
		u.routed = true
	var a: Vector2 = s.morale_marks(0)[0].pos
	for u in us:
		u.pos += Vector2(7, 0)
	T.near(s.morale_marks(0)[0].pos.x - a.x, 7.0, 0.01, "moved with the units")
	T.eq(BattleSim.new(Presets.make("siege", 1, 0.1)).morale_marks(0).size(), 0, "siege: none")


func test_group_counts_of_wavering_and_routing_troops() -> void:
	var s := marks_sim(20)
	var us := troops(s, 0)
	for i in 14:
		us[i].morale = us[i].max_morale * 0.3
	for i in 6:
		us[14 + i].routed = true
	var c := s.morale_counts(0, "inf")
	T.eq(c.waver, 14, "wavering")
	T.eq(c.rout, 6, "routing")
	T.eq(s.morale_counts(0, "rng").rout, 0, "other class")


## Banners (phase C task 8): one per living band of both sides, at the centre of its living units, with the icon of its
## most common troop and its state (0 calm, 1 wavering of the viewer's own side, 2 running or crumbling).
func test_band_banners_one_per_living_band_with_icon_and_state() -> void:
	var s := marks_sim()
	var b := s.band_banners(0)
	T.eq(b.size(), 2, "one per side's band: %s" % [b])
	var mine: Dictionary = b.filter(func(x: Dictionary) -> bool: return x.side == 0)[0]
	T.eq(mine.icon, GameData.UNITS.spearman.icon, "the icon of its troop")
	T.eq(mine.state, 0, "calm")
	var us := troops(s, 0)
	for i in 3:
		us[i].morale = us[i].max_morale * 0.1 # a third wavers
	T.eq(s.band_banners(0).filter(func(x: Dictionary) -> bool: return x.side == 0)[0].state, 1, "wavering")
	for i in 2:
		us[i].routed = true
		us[i].morale = 0.0
	T.eq(s.band_banners(0).filter(func(x: Dictionary) -> bool: return x.side == 0)[0].state, 2, "a third runs")
	var foe := troops(s, 1)
	for u in foe:
		u.morale = 0.0
	T.eq(s.band_banners(0).filter(func(x: Dictionary) -> bool: return x.side == 1)[0].state, 0, "foe wavering is hidden")
	for u in us:
		u.dead = true
	T.eq(s.band_banners(0).size(), 1, "a band with no living unit has no banner")



## Phase 6 Task 5: a rout spreads. Three spearmen of one side: the runner, one within ally_rout_r and one beyond it.
func test_a_rout_costs_allies_within_ally_rout_r_only() -> void:
	var s := field(side("humans", { spearman = 3 }, Vector2(60, 50)), side("dead", { swarm = 1 }, Vector2(140, 50)))
	var v := s.units[0]
	var near := s.units[1]
	var far := s.units[2]
	var foe := s.units[3]
	var r: float = GameData.MORALE.ally_rout_r
	put(s, v, Vector2(50, 50))
	put(s, near, Vector2(50 + r - 1.0, 50))
	put(s, far, Vector2(50, 50 + r + 3.0))
	put(s, foe, Vector2(140, 50))
	s._build_grids()
	s._shake(v, v.max_morale * 10.0)
	T.ok(v.routed, "the runner routs")
	T.near(near.morale, near.max_morale - GameData.MORALE.ally_rout * GameData.MORALE.loss_scale, 0.001, "an ally within ally_rout_r loses ally_rout")
	T.eq(far.morale, far.max_morale, "an ally beyond ally_rout_r loses nothing")
	T.eq(foe.morale, foe.max_morale, "the foe loses nothing")
	T.eq(v.morale, 0.0, "the runner itself is not shaken again")


## A crumbling unit (the Dead) neither spreads a rout nor takes one: a ghoul next to a routing spearman of its own side
## keeps its morale, and a ghoul that crumbles shakes no ally.
func test_a_crumbling_unit_neither_spreads_nor_takes_a_rout() -> void:
	var s := field(side("humans", { "spearman": 2, "swarm": 2 }, Vector2(60, 50)), side("dead", { swarm = 1 }, Vector2(140, 50)))
	var spears: Array[SimUnit] = []
	var ghouls: Array[SimUnit] = []
	for u in s.units:
		if u.side == 0:
			(spears if u.key == "spearman" else ghouls).append(u)
	put(s, spears[0], Vector2(50, 50))
	put(s, spears[1], Vector2(51.5, 50))
	put(s, ghouls[0], Vector2(50, 51.5))
	put(s, ghouls[1], Vector2(51.5, 51.5))
	put(s, s.units[4], Vector2(140, 50))
	s._build_grids()
	s._shake(ghouls[1], ghouls[1].max_morale * 10.0)
	T.ok(ghouls[1].crumbling and not ghouls[1].routed, "the ghoul crumbles")
	T.eq(spears[0].morale, spears[0].max_morale, "a crumbling ghoul spreads nothing")
	T.eq(ghouls[0].morale, ghouls[0].max_morale, "not even to a ghoul")
	s._shake(spears[0], spears[0].max_morale * 10.0)
	T.ok(spears[0].routed, "the spearman routs")
	T.eq(ghouls[0].morale, ghouls[0].max_morale, "a ghoul does not take a rout")
	T.near(spears[1].morale, spears[1].max_morale - GameData.MORALE.ally_rout * GameData.MORALE.loss_scale, 0.001, "a spearman does")


## A rout shakes an ally no lower than ally_rout_floor of its max: in a crowd of 200 already at that floor one rout
## breaks nobody (no chain through a dense army in one step), and an ally just above it stops at it.
func test_a_rout_shakes_no_lower_than_the_floor() -> void:
	var s := field(side("humans", { spearman = 200 }, Vector2(60, 50)), side("dead", { swarm = 1 }, Vector2(150, 90)))
	var fl: float = GameData.MORALE.ally_rout_floor
	var i := 0
	for u in s.units:
		if u.side == 0:
			put(s, u, Vector2(10 + (i % 20) * 1.5, 20 + (i / 20) * 1.5))
			u.morale = fl * u.max_morale
			i += 1
	var above := s.units[1]
	above.morale = fl * above.max_morale + 1.0
	s._build_grids()
	s._shake(s.units[0], 1000.0)
	var n := 0
	for u in s.units:
		if u.side == 0 and u.routed:
			n += 1
	T.eq(n, 1, "only the first runner routs")
	T.near(above.morale, fl * above.max_morale, 0.001, "an ally just above the floor stops at it")
	T.near(s.units[2].morale, fl * s.units[2].max_morale, 0.001, "an ally at the floor keeps it")
