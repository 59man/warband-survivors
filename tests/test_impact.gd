extends RefCounted


func u(key: String) -> SimUnit:
	return SimUnit.from_data(key, 0, Vector2.ZERO, 0)


## A `key` unit 10 m to the flank of a `target` facing +x, ready to charge (run at CHARGE_RUN, fresh).
func charging(key: String, target: String) -> Array[SimUnit]:
	var t := u(target)
	t.facing = Vector2.RIGHT
	var a := u(key)
	a.pos = Vector2.DOWN * 10.0 # +y of the target: a flank hit (Combat.FLANK)
	a.run = GameData.CHARGE_RUN
	return [a, t]


func test_impact_scales_with_speed():
	var f := charging("rider", "recruit")
	var a := f[0]
	var t := f[1]
	T.ok(Combat.charge_applies(a, t), "a fresh run into an unbraced flank charges")
	var full: float = a.dmg * GameData.IMPACT_DMG * GameData.CLASSES.cav.impact
	a.speed_now = GameData.IMPACT_MIN
	T.near(Combat.impact(a, t), 0.0, 0.0001, "IMPACT_MIN is no impact")
	a.speed_now = a.speed
	T.near(Combat.impact(a, t), full, 0.01, "top speed is the full impact")
	a.speed_now = (a.speed + GameData.IMPACT_MIN) * 0.5
	T.near(Combat.impact(a, t), full * 0.5, 0.01, "half way is half the impact")


func test_braced_front_no_impact():
	var t := u("recruit") # standing infantry (no brace, run 0): braced from the front
	t.facing = Vector2.RIGHT
	var a := u("rider")
	a.pos = Vector2.RIGHT * 10.0 # in front of the target
	a.run = GameData.CHARGE_RUN
	a.speed_now = a.speed
	T.eq(Combat.hit_side(a, t), Combat.FRONT, "the rider is in front")
	T.near(Combat.impact(a, t), 0.0, 0.0001, "no impact into a braced front")
	var shooter := charging("archer", "recruit") # a ranged unit never charges
	shooter[0].speed_now = shooter[0].speed
	T.near(Combat.impact(shooter[0], shooter[1]), 0.0, 0.0001, "a shooter has no impact")
