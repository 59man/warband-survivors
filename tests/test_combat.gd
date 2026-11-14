extends RefCounted


func u(key: String) -> SimUnit:
	return SimUnit.from_data(key, 0, Vector2.ZERO, 0)


func on(key: String, terrain: String) -> SimUnit:
	var x := u(key)
	x.terrain = terrain
	x.mods = GameData.TERRAIN[terrain]
	return x


func test_counter_advantage():
	T.near(Combat.hit_multiplier(u("spearman"), u("charger")), 1.5, 0.001, "inf beats cav")


func test_counter_disadvantage():
	T.near(Combat.hit_multiplier(u("charger"), u("spearman")), 0.7, 0.001, "cav into inf")


func test_same_class_and_hero_neutral():
	T.near(Combat.hit_multiplier(u("recruit"), u("swarm")), 1.0, 0.001, "inf vs inf")
	T.near(Combat.hit_multiplier(u("hero"), u("swarm")), 1.0, 0.001, "hero")


func test_hill_bonus_only_downhill():
	T.near(Combat.hit_multiplier(on("archer", "hill"), u("swarm")), 1.875, 0.001, "downhill")
	T.near(
		Combat.hit_multiplier(on("archer", "hill"), on("swarm", "hill")),
		1.5,
		0.001,
		"both on hill",
	)


func test_forest_halves_ranged_only():
	T.near(
		Combat.hit_multiplier(u("archer"), on("swarm", "forest")),
		0.75,
		0.001,
		"arrow into forest",
	)
	T.near(
		Combat.hit_multiplier(u("recruit"), on("swarm", "forest")),
		1.0,
		0.001,
		"melee into forest",
	)


func test_cavalry_weaker_in_forest():
	T.near(
		Combat.hit_multiplier(on("rider", "forest"), u("shooter")),
		1.125,
		0.001,
		"cav in forest",
	)


func test_charge_needs_run():
	var r := u("rider")
	r.run = 5.9
	T.ok(not Combat.charge_applies(r, u("shooter")), "short run")
	r.run = 6.0
	T.ok(Combat.charge_applies(r, u("shooter")), "full run")


func test_braced_infantry_ignores_charge():
	var r := u("rider")
	r.run = 10.0
	var s := u("spearman")
	s.run = 0.0
	T.ok(not Combat.charge_applies(r, s), "standing infantry")
	s.run = 1.0
	T.ok(Combat.charge_applies(r, s), "moving infantry")


func test_no_charge_from_forest_or_marsh():
	var r := on("rider", "marsh")
	r.run = 10.0
	T.ok(not Combat.charge_applies(r, u("shooter")), "marsh")


func test_ranged_never_charges():
	var a := u("archer")
	a.run = 10.0
	T.ok(not Combat.charge_applies(a, u("swarm")), "no charge stat")


func test_damage_with_charge():
	var r := u("rider")
	r.run = 10.0
	T.near(Combat.damage(r, u("shooter")), 66.3, 0.01, "charged hit")
