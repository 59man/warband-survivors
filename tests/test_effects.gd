extends RefCounted
## Phase 7 Task 2 (Ruling 11): timed effects and hero abilities as data.


func test_every_ability_is_whole() -> void:
	for k in GameData.ABILITIES:
		var d: Dictionary = GameData.ABILITIES[k]
		for field in ["name", "icon", "radius", "wait", "effect", "desc"]:
			T.ok(d.has(field), "%s has %s" % [k, field])
		T.ok(GameData.EFFECTS.has(d.effect), "%s effect exists" % k)
		T.ok(d.radius > 0, "%s radius > 0" % k)
		T.ok(d.wait > 0, "%s wait > 0" % k)
		T.ok(GameData.EFFECTS[d.effect].time > 0, "%s effect time > 0" % k)


func test_every_hero_ability_exists() -> void:
	for u in GameData.UNITS:
		var d: Dictionary = GameData.UNITS[u]
		if d.get("cls", "") != "hero":
			continue
		for a in d.get("abilities", []):
			T.ok(GameData.ABILITIES.has(a), "%s ability %s exists" % [u, a])


func test_war_cry_numbers() -> void:
	T.eq(GameData.EFFECTS.war_cry.time, 5.0, "war_cry time")
	T.eq(GameData.EFFECTS.war_cry.attack_speed, 2.0, "war_cry attack_speed")
	T.eq(GameData.ABILITIES.war_cry.radius, 20.0, "war_cry radius")
	T.eq(GameData.ABILITIES.war_cry.wait, 20.0, "war_cry wait")
	var desc: String = GameData.ABILITIES.war_cry.desc
	T.ok(desc.contains("20 m"), "desc has 20 m")
	T.ok(desc.contains("5 s"), "desc has 5 s")
	T.ok(desc.contains("20 s"), "desc has 20 s")


func test_effect_helpers() -> void:
	T.near(GameData.effect_product([], "dmg"), 1.0, 0.0001, "empty product")
	T.near(
		GameData.effect_product(["war_cry"], "attack_speed"),
		2.0,
		0.0001,
		"war_cry attack_speed",
	)
	T.near(GameData.effect_product(["war_cry"], "dmg"), 1.0, 0.0001, "war_cry dmg")
	T.near(GameData.effect_sum(["war_cry"], "armour"), 0.0, 0.0001, "war_cry armour")
	T.near(GameData.effect_sum([], "armour"), 0.0, 0.0001, "empty sum")


## A made-up table: each field of an effect changes exactly its stat, and two kinds multiply (armour adds).
func test_fields_change_exactly_their_stat() -> void:
	var table := {
		"a": { time = 4.0, dmg = 0.5, speed = 1.5 },
		"b": { time = 4.0, dmg = 3.0, armour = 1.0, reach = 0.6 },
		"c": { time = 4.0, armour = 2.0, dmg_taken = 1.25, morale_loss = 0.5, attack_speed = 2.0 },
	}
	for f: String in ["attack_speed", "dmg", "dmg_taken", "speed", "reach", "morale_loss"]:
		T.near(GameData.effect_product([], f, table), 1.0, 0.0001, f + " none")
	T.near(GameData.effect_product(["a"], "dmg", table), 0.5, 0.0001, "a: dmg")
	T.near(GameData.effect_product(["a"], "speed", table), 1.5, 0.0001, "a: speed")
	T.near(GameData.effect_product(["a"], "reach", table), 1.0, 0.0001, "a: reach untouched")
	T.near(GameData.effect_sum(["a"], "armour", table), 0.0, 0.0001, "a: armour untouched")
	T.near(GameData.effect_product(["a", "b"], "dmg", table), 1.5, 0.0001, "two kinds multiply")
	T.near(GameData.effect_sum(["b", "c"], "armour", table), 3.0, 0.0001, "armour adds")
	T.near(GameData.effect_product(["c"], "morale_loss", table), 0.5, 0.0001, "morale_loss")
	T.near(GameData.effect_product(["c"], "dmg_taken", table), 1.25, 0.0001, "dmg_taken")


func _army() -> BattleSim:
	var st := BattleSetup.new()
	st.seed = 11
	st.sides.append(
		{
			faction = "humans",
			controller = "human",
			hero = "hero",
			units = { spearman = 12, archer = 6 },
			at = Vector2(40, 50),
		}
	)
	st.sides.append(
		{
			faction = "humans",
			controller = "ai",
			hero = "",
			units = { swarm = 4 },
			at = Vector2(150, 50),
		}
	)
	return BattleSim.new(st)


func _hero(s: BattleSim) -> SimUnit:
	return s.sides[0].hero


func test_war_cry_as_before() -> void:
	var s := _army()
	var a: Dictionary = GameData.ABILITIES.war_cry
	var near := s.alive(0)[1]
	T.eq(near.fx_attack, 1.0, "no effect, no change")
	T.ok(s.use_ability(0), "used")
	T.ok(near.fx.has("war_cry"), "unit near the Captain carries it")
	T.eq(near.fx_attack, 0.5, "attack time halved (attack speed doubled)")
	T.eq(near.fx_dmg, 1.0, "damage untouched")
	T.eq(near.fx_taken, 1.0, "damage taken untouched")
	T.eq(near.fx_speed, 1.0, "speed untouched")
	T.eq(s.ability_wait(0, 0), a.wait, "20 s wait")
	T.ok(not s.use_ability(0), "not ready again")
	T.ok(not s.use_ability(0, 1), "no second ability")
	T.ok(not s.use_ability(1), "no Captain, no ability")
	for u in s.alive(0):
		var inside: bool = u.pos.distance_to(_hero(s).pos) < a.radius
		T.eq(u.fx.has("war_cry"), inside, "radius %d: unit %d" % [a.radius, u.id])


func test_refresh_does_not_stack() -> void:
	var s := _army()
	var u := s.alive(0)[1]
	s.apply_effect(u, "war_cry")
	for i in 60: # 2 s
		s.step()
	T.near(u.fx.war_cry, 5.0 - 60.0 / 30.0, 0.001, "time ran down")
	s.apply_effect(u, "war_cry")
	T.eq(u.fx.war_cry, 5.0, "refreshed to the full time")
	T.eq(u.fx.size(), 1, "one entry per kind")
	T.eq(u.fx_attack, 0.5, "not 0.25: no stacking")
	T.eq(s._fx_units.count(u), 1, "listed once")


func test_expiry_on_the_step_it_is_due() -> void:
	var s := _army()
	var u := s.alive(0)[1]
	s.apply_effect(u, "war_cry")
	var n := 0
	while u.fx.has("war_cry") and n < 400:
		s.step()
		n += 1
	var want := 0 # the same repeated subtraction: 5 s is 150 or 151 steps by float rounding (the old buff_time ran the same)
	var t := 5.0
	while t > 0.0:
		t -= BattleSim.STEP
		want += 1
	T.eq(n, want, "gone on the step its time ran out")
	T.ok(n >= 150 and n <= 151, "5 s is about 150 steps")
	T.eq(u.fx_attack, 1.0, "multiplier gone with it")
	T.ok(not s._fx_units.has(u), "left _fx_units")


func test_dead_unit_leaves_fx_units() -> void:
	var s := _army()
	s.use_ability(0)
	var u := s.alive(0)[1]
	T.ok(s._fx_units.has(u), "carrier listed")
	u.dead = true
	s.step()
	T.ok(not s._fx_units.has(u), "the dead leave")
	var v := s.alive(0)[2]
	s.apply_effect(u, "war_cry") # never on the dead
	T.ok(not s._fx_units.has(u), "not re-added")
	T.ok(s._fx_units.has(v), "the living stay")


func test_fx_units_stay_in_id_order() -> void:
	var s := _army()
	s.apply_effect(s.units[9], "war_cry")
	s.apply_effect(s.units[3], "war_cry")
	s.apply_effect(s.units[5], "war_cry")
	var ids: Array = s._fx_units.map(
		func(u: SimUnit) -> int:
			return u.id,
	)
	T.eq(ids, [3, 5, 9], "id order")


## The war cry is used at fixed steps (side 0 at 100, 140 (not ready) and 800, side 1 at 400) and the state compared with
## the hash recorded on the code before Task 2 (the cry as `buff_time`). last_stand was 279666267 until Task 3 gave the
## Spearman `vs cav 1.25` (its Spearmen meet the Dead's riders in these 43 s); field has no such hit in that time and kept its number.
## Phase E Task 2 (regiments in the sim) changed both on purpose: last_stand 3939083426 -> 687355186, field 512137972 -> 4040274792.
## Phase E Task 3 (rigid melee: strikes from the slots, front ranks only) changed both on purpose: last_stand 687355186 -> 27987685,
## field 4040274792 -> 2609508529.
## Phase E Task 4 (charge impact by speed) changed both on purpose: last_stand 27987685 -> 1033138589, field 2609508529 -> 2525343492.
## Phase E Task 5 (band morale: one morale per regiment, it routs as one) changed field on purpose: 2525343492 -> 2301362116
## (last_stand has waves, no morale: unchanged).
## Audit tasks 8 and 9 (PLAY-07 arrow ammunition and friendly fire, PLAY-08..11 riders, reinforcements, deploy line) changed
## both on purpose: last_stand 1033138589 -> 988127971, field 2301362116 -> 3167635929.
## Owner 2026-12-22 TROOP_HP_SCALE 8.5 -> 6.375 changed both on purpose: last_stand 988127971 -> 198129342, field 3167635929 -> 997939241.
## Melee at contact (owner 2026-12-22) moved both on purpose: last_stand 198129342, field 997939241 before.
const CRY_HASHES := { last_stand = 2049867533, field = 1518514170 } # note 66 (the whole regiment fights) changed last_stand on purpose, from 2344558709; note 65 (stronger charge) and the round's other rules changed last_stand on purpose, from 3010234414; owner notes 37 to 39, 2026-12-24 (riders break ranks under any order and break off) changed last_stand on purpose: 2032100323 -> 3010234414; owner notes 2026-12-23 (men engage at 6 m, a landed cavalry charge breaks ranks, larger woods and ridges) changed it on purpose: 1373984672 and 3542411643 before


func test_war_cry_hash_equals_before_the_change() -> void:
	for p: String in CRY_HASHES:
		var sim := BattleSim.new(Presets.make(p, 1))
		for i in 1300:
			if i == 100 or i == 140 or i == 800:
				sim.use_ability(0)
			if i == 400:
				sim.use_ability(1)
			sim.step()
		T.eq(sim.state_hash(), CRY_HASHES[p], p + " with the war cry")


func test_same_seed_with_the_cry_is_the_same() -> void:
	var h := []
	for r in 2:
		var sim := BattleSim.new(Presets.make("field", 1))
		for i in 500:
			if i == 100:
				sim.use_ability(0)
			sim.step()
		h.append(sim.state_hash())
	T.eq(h[0], h[1], "same seed, same state")


## Review fix M1: an engine (and a gate) is never buffed, whatever the source: apply_effect is the one place.
func test_no_effect_reaches_an_engine_or_a_structure() -> void:
	var st := BattleSetup.new()
	st.seed = 1
	st.sides = [
		{ faction = "humans", controller = "human", hero = "", units = { }, at = Vector2(40, 50) },
		{ faction = "dead", controller = "human", hero = "", units = { }, at = Vector2(120, 50) },
	]
	var s := BattleSim.new(st)
	var ram := s.spawn("ram", 0, Vector2(50, 50))
	var man := s.spawn("spearman", 0, Vector2(51, 50))
	s.apply_effect(ram, "war_cry")
	s.apply_effect(man, "war_cry")
	T.ok(ram.fx.is_empty(), "the ram carries no effect")
	T.near(ram.fx_attack, 1.0, 0.0001, "its attack time is unchanged")
	T.ok(not man.fx.is_empty(), "a spearman does")
	T.ok(not s._fx_units.has(ram), "the ram is not an effect carrier")


## Review fix L1: using one ability leaves the wait of every other ability alone.
func test_using_an_ability_keeps_the_other_waits() -> void:
	var s := BattleSim.new(Presets.make("skirmish", 1))
	s.sides[0].ability_waits = [0.0, 9.0]
	T.ok(s.use_ability(0), "ability 0 is used")
	T.near(s.ability_wait(0, 0), GameData.ABILITIES.war_cry.wait, 0.0001, "its wait is set")
	T.near(s.ability_wait(0, 1), 9.0, 0.0001, "ability 1 keeps its wait")
