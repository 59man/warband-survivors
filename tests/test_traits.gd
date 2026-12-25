extends RefCounted
## Phase 7 Task 3 (Ruling 5): troop traits as data. `brace` (braced against a charge into its front also while walking),
## `shield` (arrows into its front x SHIELD_RANGED_IN), `vs` (extra damage against a class), per-troop armour / pierce, `arc`.
## Today only the Spearman has traits; the others are tested on a unit given the field, as a new troop's block would.


## A unit of type `key` of side `side` at `at`, facing right.
func _u(key: String, side: int, at: Vector2) -> SimUnit:
	return SimUnit.from_data(key, side, at, side)


## `a` (a charging rider) hits `t` standing at the origin; `t.run` metres moved without stopping.
func _charges(t: SimUnit, from: Vector2) -> bool:
	var a := _u("squire", 1, from)
	a.run = GameData.CHARGE_RUN + 5.0
	return Combat.charge_applies(a, t)


func test_every_troop_has_a_sub_and_a_tier() -> void:
	for k: String in GameData.UNITS:
		var d: Dictionary = GameData.UNITS[k]
		if d.cls in ["hero", "structure"]:
			continue
		T.ok(d.get("sub", "") != "", k + " has a sub")
		T.ok(int(d.get("tier", 0)) in [1, 2, 3], k + " has a tier 1 to 3")


func test_the_spearman_has_brace_and_vs_cav() -> void:
	var d: Dictionary = GameData.UNITS.spearman
	T.eq(
		[d.sub, d.get("brace", false), d.get("vs", { })],
		["spear", true, { cav = 1.325 }],
		"the Spearman's traits",
	)
	var traited: Array[String] = []
	for k: String in GameData.UNITS:
		var u: Dictionary = GameData.UNITS[k]
		if k != "spearman" and (u.has("brace") or u.has("shield") or u.has("vs")):
			traited.append(k)
	# phase 7 Task 6: the new troops of Rulings 8 and 9 carry theirs, the six old types and the mages none; Task 13: the Beasts'; Task 13d: the Cult's
	T.eq(
		traited,
		["swordsman", "halberdier", "outrider", "ossuary_guard", "bone_spear", "deathless_guard", "gorehorn", "bramblehide", "pikeman", "swordbearer", "war_hound", "flagellant", "ashguard", "pyre_warden"],
		"only the new troops have traits",
	)


func test_a_walking_braced_spearman_takes_no_charge_bonus_from_the_front() -> void:
	var front := Vector2(2.0, 0.0)
	var flank := Vector2(0.0, 2.0)
	var spear := _u("spearman", 0, Vector2.ZERO)
	var recruit := _u("recruit", 0, Vector2.ZERO)
	for t: SimUnit in [spear, recruit]:
		t.run = 0.0
		T.eq(_charges(t, front), t.key == "recruit", "%s standing: only a brace troop stops it from the front" % t.key)
		T.ok(_charges(t, flank), "%s standing: a charge into the flank counts" % t.key)
		t.run = 6.0
	T.ok(not _charges(spear, front), "a walking Spearman is still braced from the front")
	T.ok(_charges(spear, flank), "but not in the flank")
	T.ok(_charges(spear, Vector2(-2.0, 0.0)), "nor in the rear")
	T.ok(_charges(recruit, front), "a walking Recruit takes the charge")


func test_brace_is_a_field_not_a_key() -> void:
	var t := _u("recruit", 0, Vector2.ZERO)
	t.run = 6.0
	T.ok(_charges(t, Vector2(2.0, 0.0)), "a walking Recruit takes it")
	t.brace = true
	T.ok(not _charges(t, Vector2(2.0, 0.0)), "with the field set it does not")
	var rider := _u("rider", 0, Vector2.ZERO)
	T.ok(_charges(rider, Vector2(2.0, 0.0)), "riders are never braced")


func test_a_shield_cuts_a_front_arrow_only() -> void:
	var archer := _u("archer", 1, Vector2(30.0, 0.0))
	var t := _u("recruit", 0, Vector2.ZERO) # faces right: the archer is in front of it
	var plain := Combat.hit_multiplier(archer, t)
	t.shield = true
	T.near(
		Combat.hit_multiplier(archer, t),
		plain * GameData.SHIELD_RANGED_IN,
		0.0001,
		"front arrow x SHIELD_RANGED_IN",
	)
	archer.pos = Vector2(0.0, 30.0)
	T.near(Combat.hit_multiplier(archer, t), plain, 0.0001, "a flank arrow is not cut")
	archer.pos = Vector2(-30.0, 0.0)
	T.near(Combat.hit_multiplier(archer, t), plain, 0.0001, "nor a rear arrow")
	archer.pos = Vector2(30.0, 0.0)
	var recruit := _u("recruit", 1, Vector2(1.0, 0.0))
	var base := Combat.hit_multiplier(recruit, _u("recruit", 0, Vector2.ZERO))
	T.near(Combat.hit_multiplier(recruit, t), base, 0.0001, "a melee hit on a shield is not cut")


func test_a_shield_does_not_stack_with_a_shield_wall() -> void:
	var archer := _u("archer", 1, Vector2(30.0, 0.0))
	var t := _u("recruit", 0, Vector2.ZERO)
	t.shape = "wall"
	var wall := Combat.hit_multiplier(archer, t)
	t.shield = true
	T.near(
		Combat.hit_multiplier(archer, t),
		wall,
		0.0001,
		"the wall's 0.5 is the better guard and stays",
	)
	t.shape = "loose" # 0.6 on every side: the shield's 0.6 in front is no better
	var loose := Combat.hit_multiplier(archer, t)
	t.shield = false
	T.near(
		loose,
		Combat.hit_multiplier(archer, t),
		0.0001,
		"loose and shield: the lower of the two",
	)


func test_vs_applies_only_to_its_class() -> void:
	var spear := _u("spearman", 0, Vector2.ZERO)
	var base := GameData.ADV
	T.near(
		Combat.hit_multiplier(spear, _u("squire", 1, Vector2.ZERO)),
		base * 1.325,
		0.0001,
		"Spearman against cavalry: ADV x 1.325",
	)
	T.near(
		Combat.hit_multiplier(spear, _u("recruit", 1, Vector2.ZERO)),
		1.0,
		0.0001,
		"against infantry: nothing extra",
	)
	T.near(
		Combat.hit_multiplier(spear, _u("hunter", 1, Vector2.ZERO)),
		GameData.DISADV,
		0.0001,
		"against ranged: only the counter",
	)
	var rider := _u("rider", 0, Vector2.ZERO)
	rider.vs = { rng = 1.3, mage = 1.3 } # a light rider's block
	T.near(
		Combat.hit_multiplier(rider, _u("hunter", 1, Vector2.ZERO)),
		GameData.ADV * 1.3,
		0.0001,
		"vs rng 1.3 on top of the counter",
	)
	var mage := _u("hunter", 1, Vector2.ZERO)
	mage.cls = "mage"
	T.near(Combat.hit_multiplier(rider, mage), GameData.ADV * 1.3, 0.0001, "vs mage 1.3")
	T.near(
		Combat.hit_multiplier(rider, _u("recruit", 1, Vector2.ZERO)),
		GameData.DISADV,
		0.0001,
		"against infantry: the old malus",
	)
	var squire := _u("squire", 1, Vector2(2.0, 0.0))
	squire.facing = Vector2.LEFT # faces the Spearman: a front hit
	var damage := Combat.damage(spear, squire)
	T.near(damage, spear.dmg * GameData.ADV * 1.325, 0.0001, "the hit's damage carries it")


func test_own_armour_adds_to_the_smithys() -> void:
	var t := _u("recruit", 0, Vector2.ZERO)
	var a := _u("recruit", 1, Vector2(1.0, 0.0))
	t.armour = 1 # its own block's armour ...
	t.armour += 2 # ... plus a smithy of 2, as BattleSim.spawn adds it
	T.near(
		Combat.damage(a, t),
		Combat.damage(a, _u("recruit", 0, Vector2.ZERO)) * (1.0 - 3 * GameData.ARMOUR_STEP),
		0.0001,
		"armour 3 in all",
	)
	a.pierce = 2
	T.near(
		Combat.damage(a, t),
		Combat.damage(a, _u("recruit", 0, Vector2.ZERO)) * (1.0 - 1 * GameData.ARMOUR_STEP),
		0.0001,
		"pierce 2 takes two away",
	)
	var sim := BattleSim.new(Presets.make("mirror", 1))
	sim.sides[0].smithy = 2
	var u := sim.spawn("spearman", 0, Vector2(50.0, 50.0))
	T.eq(u.armour, GameData.UNITS.spearman.get("armour", 0) + 2, "spawn: the block's armour plus the smithy")


## `arc` is data: the bows of the Humans shoot over a wall, the Hexer's bolts do not (the wall rule itself is in test_siege).
func test_arc_is_the_shooters_field() -> void:
	T.ok(SimUnit.from_data("archer", 0, Vector2.ZERO, 0).arc, "an archer arcs")
	T.ok(SimUnit.from_data("hunter", 0, Vector2.ZERO, 0).arc, "a hunter arcs")
	T.ok(not SimUnit.from_data("shooter", 1, Vector2.ZERO, 0).arc, "a Hexer shoots flat")
