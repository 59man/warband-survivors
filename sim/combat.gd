class_name Combat
extends RefCounted
## Pure hit rules. No state, no randomness.


static func hit_multiplier(a: SimUnit, t: SimUnit) -> float:
	var m := 1.0
	if GameData.BEATS.get(a.cls) == t.cls:
		m *= GameData.ADV
	elif GameData.BEATS.get(t.cls) == a.cls:
		m *= GameData.DISADV
	if not t.mods.has("high_dmg"):
		m *= a.mods.get("high_dmg", 1.0)
	if a.cls == "cav":
		m *= a.mods.get("cav_dmg", 1.0) * t.mods.get("cav_in", 1.0)
	if a.ranged:
		m *= t.mods.get("ranged_in", 1.0)
	return m


static func charge_applies(a: SimUnit, t: SimUnit) -> bool:
	if a.ranged or a.charge <= 1.0 or a.run < GameData.CHARGE_RUN or a.mods.has("no_charge"):
		return false
	return not (t.cls == "inf" and t.run == 0.0) # standing infantry is braced


static func damage(a: SimUnit, t: SimUnit) -> float:
	var d := a.dmg * hit_multiplier(a, t)
	return d * a.charge if charge_applies(a, t) else d
