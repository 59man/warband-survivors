extends RefCounted


func u(key: String) -> SimUnit:
	return SimUnit.from_data(key, 0, Vector2.ZERO, 0)


func on(key: String, terrain: String) -> SimUnit:
	var x := u(key)
	x.terrain = terrain
	x.mods = GameData.TERRAIN[terrain]
	return x


func test_counter_advantage():
	T.near(Combat.hit_multiplier(u("recruit"), u("charger")), 1.65, 0.001, "inf beats cav")
	T.near(Combat.hit_multiplier(u("spearman"), u("charger")), 1.65 * 1.325, 0.001, "a Spearman: the counter and its vs cav 1.325")


func test_counter_disadvantage():
	T.near(Combat.hit_multiplier(u("charger"), u("spearman")), 0.7, 0.001, "cav into inf")


func test_same_class_and_hero_neutral():
	T.near(Combat.hit_multiplier(u("recruit"), u("swarm")), 1.0, 0.001, "inf vs inf")
	T.near(Combat.hit_multiplier(u("hero"), u("swarm")), 1.0, 0.001, "hero")


func test_hill_bonus_only_downhill():
	T.near(Combat.hit_multiplier(on("archer", "hill"), u("swarm")), GameData.ADV * 1.25, 0.001, "downhill")
	T.near(
		Combat.hit_multiplier(on("archer", "hill"), on("swarm", "hill")),
		GameData.ADV,
		0.001,
		"both on hill",
	)


func test_forest_halves_ranged_only():
	T.near(
		Combat.hit_multiplier(u("archer"), on("swarm", "forest")),
		GameData.ADV * 0.5,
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
		GameData.ADV * 0.75,
		0.001,
		"cav in forest",
	)


func test_charge_needs_run():
	var r := u("rider")
	r.run = 5.9
	T.ok(not Combat.charge_applies(r, u("shooter")), "short run")
	r.run = 6.0
	T.ok(Combat.charge_applies(r, u("shooter")), "full run")
	r.rest = 0.1 # it hit something less than CHARGE_REST s ago: no fresh charge
	T.ok(not Combat.charge_applies(r, u("shooter")), "no rest since its last hit")

func test_only_spears_stop_a_charge_from_the_front():
	var f := hit_from("rider", 0.0, "spearman")
	var r := f[0]
	var s := f[1]
	r.run = 10.0
	s.run = 0.0
	T.ok(not Combat.charge_applies(r, s), "standing spears")
	f = hit_from("rider", 0.0, "recruit")
	f[0].run = 10.0
	T.ok(Combat.charge_applies(f[0], f[1]), "standing infantry without spears is ridden into (owner 2026-12-22)")


func test_no_charge_from_forest_or_marsh():
	var r := on("rider", "marsh")
	r.run = 10.0
	T.ok(not Combat.charge_applies(r, u("shooter")), "marsh")


func test_ranged_never_charges():
	var a := u("archer")
	a.run = 10.0
	T.ok(not Combat.charge_applies(a, u("swarm")), "no charge stat")


func test_damage_with_charge():
	var f := hit_from("rider", 0.0)
	f[0].run = 10.0
	var s := u("shooter") # a shooter facing the rider: a front hit
	s.facing = Vector2.RIGHT
	# 66.3 before the battle pace = 25.5 x charge 2.6, with the counter at 1.5; now the hit is x TROOP_DMG_SCALE and the charge's extra x BATTLE_PACE
	var c: float = GameData.UNITS.rider.charge
	T.near(
		Combat.damage(f[0], s),
		66.3 / c * GameData.ADV / 1.5 * GameData.TROOP_DMG_SCALE * (1.0 + (c - 1.0) * GameData.BATTLE_PACE * GameData.CHARGE_MIGHT),
		0.01,
		"charged hit",
	)


## A spearman at the origin facing +x and `key` standing `deg` degrees round from its front, 10 m away.
func hit_from(key: String, deg: float, target := "spearman") -> Array[SimUnit]:
	var t := u(target)
	t.facing = Vector2.RIGHT
	var a := u(key)
	a.pos = Vector2.RIGHT.rotated(deg_to_rad(deg)) * 10.0
	return [a, t]


func test_hit_side_front_flank_rear():
	var f := hit_from("spearman", 0.0)
	T.eq(Combat.hit_side(f[0], f[1]), Combat.FRONT, "attacker in front")
	f = hit_from("spearman", 90.0)
	T.eq(Combat.hit_side(f[0], f[1]), Combat.FLANK, "attacker at +y")
	f = hit_from("spearman", -90.0)
	T.eq(Combat.hit_side(f[0], f[1]), Combat.FLANK, "attacker at -y")
	f = hit_from("spearman", 180.0)
	T.eq(Combat.hit_side(f[0], f[1]), Combat.REAR, "attacker behind")


func test_hit_side_edges_at_60_and_120_degrees():
	var f := hit_from("spearman", 59.0)
	T.eq(Combat.hit_side(f[0], f[1]), Combat.FRONT, "59 degrees is front")
	f = hit_from("spearman", 61.0)
	T.eq(Combat.hit_side(f[0], f[1]), Combat.FLANK, "61 degrees is flank")
	f = hit_from("spearman", 119.0)
	T.eq(Combat.hit_side(f[0], f[1]), Combat.FLANK, "119 degrees is flank")
	f = hit_from("spearman", 121.0)
	T.eq(Combat.hit_side(f[0], f[1]), Combat.REAR, "121 degrees is rear")
	f = hit_from("spearman", -121.0)
	T.eq(Combat.hit_side(f[0], f[1]), Combat.REAR, "-121 degrees is rear")


func test_melee_damage_by_side():
	var base := u("spearman").dmg
	var f := hit_from("spearman", 0.0)
	T.near(Combat.damage(f[0], f[1]), base, 0.001, "front x1")
	f = hit_from("spearman", 90.0)
	T.near(Combat.damage(f[0], f[1]), base * GameData.FLANK_DMG, 0.001, "flank")
	T.near(GameData.FLANK_DMG, 1.325, 0.0001, "flank is x1.325 (1.25, its bonus 30 % bigger)")
	f = hit_from("spearman", 180.0)
	T.near(Combat.damage(f[0], f[1]), base * GameData.REAR_DMG, 0.001, "rear")
	T.near(GameData.REAR_DMG, 1.65, 0.0001, "rear is x1.65 (1.5, its bonus 30 % bigger)")


func test_ranged_is_always_front():
	var base := u("archer").dmg
	for deg in [0.0, 90.0, 180.0]:
		var f := hit_from("archer", deg)
		T.eq(Combat.hit_side(f[0], f[1]), Combat.FRONT, "archer from %d is front" % deg)
		T.near(Combat.damage(f[0], f[1]), base * Combat.hit_multiplier(f[0], f[1]), 0.001, "archer x1 from %d" % deg)


func test_structure_target_is_always_front():
	var g := u("gate")
	g.facing = Vector2.RIGHT
	var a := u("spearman")
	a.pos = Vector2(-10, 0)
	T.eq(Combat.hit_side(a, g), Combat.FRONT, "gate hit from behind is front")


func test_charge_is_braced_from_the_front_only():
	for deg in [0.0, 90.0, 180.0]:
		var f := hit_from("rider", deg)
		f[0].run = 10.0
		f[1].run = 0.0
		T.eq(Combat.charge_applies(f[0], f[1]), deg != 0.0, "charge from %d degrees" % deg)


func test_moving_infantry_is_not_braced_unless_it_has_brace():
	var f := hit_from("rider", 0.0, "recruit")
	f[0].run = 10.0
	f[1].run = 1.0
	T.ok(Combat.charge_applies(f[0], f[1]), "moving infantry from the front")
	f = hit_from("rider", 0.0) # the Spearman has brace (Task 3, test_traits)
	f[0].run = 10.0
	f[1].run = 1.0
	T.ok(not Combat.charge_applies(f[0], f[1]), "a moving Spearman from the front is braced")


func test_a_side_given_to_damage_and_charge_changes_nothing():
	for deg in [0.0, 90.0, 180.0]:
		for key in ["rider", "archer"]:
			var f := hit_from(key, deg)
			f[0].run = 10.0
			f[1].run = 0.0
			var side := Combat.hit_side(f[0], f[1])
			T.eq(Combat.damage(f[0], f[1], side), Combat.damage(f[0], f[1]), "damage %s from %d" % [key, deg])
			T.eq(Combat.charge_applies(f[0], f[1], side), Combat.charge_applies(f[0], f[1]), "charge %s from %d" % [key, deg])
