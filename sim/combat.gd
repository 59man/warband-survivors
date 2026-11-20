class_name Combat
extends RefCounted
## Pure hit rules. No state, no randomness.


const FRONT := 0
const FLANK := 1
const REAR := 2


## Where `a`'s hit lands on `t`: FRONT, FLANK or REAR (GameData.FLANK_COS / REAR_COS). Always FRONT for a shot (a
## ranged attacker that is not `melee`: its target is inside min_reach, BattleSim.hits_melee), a structure or a target
## in an `all_round` shape (a hollow square or ring: every side is a front).
static func hit_side(a: SimUnit, t: SimUnit, melee := false) -> int:
	if (a.ranged and not melee) or t.structure:
		return FRONT
	if t.shape != "line" and GameData.SHAPES[t.shape].get("all_round", false):
		return FRONT
	var d := t.facing.dot(t.pos.direction_to(a.pos))
	if d > GameData.FLANK_COS:
		return FRONT
	return REAR if d < GameData.REAR_COS else FLANK


## The shape of `t` when its protection counts against a hit from `side` (-1: worked out here), else the line's: a
## `front_only` shape protects against the front arc only (GameData.SHAPES).
static func _guard(a: SimUnit, t: SimUnit, side: int) -> Dictionary:
	var sh: Dictionary = GameData.SHAPES[t.shape]
	if sh.get("front_only", false) and (side if side >= 0 else hit_side(a, t)) != FRONT:
		return GameData.SHAPES.line
	return sh


## `side` and `melee` as in damage().
static func hit_multiplier(a: SimUnit, t: SimUnit, side := -1, melee := false) -> float:
	var m := 1.0
	if GameData.BEATS.get(a.cls) == t.cls:
		m *= GameData.ADV
	elif GameData.BEATS.get(t.cls) == a.cls:
		m *= GameData.DISADV
	if not t.mods.has("high_dmg"):
		m *= a.mods.get("high_dmg", 1.0)
	if a.cls == "cav":
		m *= a.mods.get("cav_dmg", 1.0) * t.mods.get("cav_in", 1.0)
	if a.ranged and not melee:
		m *= t.mods.get("ranged_in", 1.0)
		if t.shape != "line":
			m *= _guard(a, t, side).get("ranged_in", 1.0)
	else:
		m *= a.mods.get("dmg_out", 1.0) # wading
		if a.shape != "line":
			m *= GameData.SHAPES[a.shape].get("dmg_out", 1.0)
	return m


## `side` is hit_side(a, t) when the caller has it already (-1: worked out here).
static func charge_applies(a: SimUnit, t: SimUnit, side := -1) -> bool:
	if a.ranged or a.charge <= 1.0 or a.run < GameData.CHARGE_RUN or a.mods.has("no_charge"):
		return false
	if t.cls != "inf" or t.run != 0.0:
		return true
	return (side if side >= 0 else hit_side(a, t)) != FRONT # standing infantry is braced from the front


## `melee`: a ranged attacker hitting a foe inside its min_reach does `melee_dmg` as a melee unit (flank and rear
## rules, no charge); `side` is hit_side(a, t, melee) when the caller has it already (-1: worked out here).
static func damage(a: SimUnit, t: SimUnit, side := -1, melee := false) -> float:
	var s := side if side >= 0 else hit_side(a, t, melee)
	var d := (a.melee_dmg if melee else a.dmg) * hit_multiplier(a, t, s, melee)
	if melee or not a.ranged:
		if s == FLANK:
			d *= GameData.FLANK_DMG
			if t.shape != "line":
				d *= GameData.SHAPES[t.shape].get("flank_taken", 1.0) # a wedge's open sides
		elif s == REAR:
			d *= GameData.REAR_DMG
	if charge_applies(a, t, s):
		var c := a.charge
		if a.shape != "line":
			c *= GameData.SHAPES[a.shape].get("charge_out", 1.0) # a wedge hits harder
		d *= maxf(1.0, c * _guard(a, t, s).get("charge_taken", 1.0)) # a wall's front takes half of it
	return d * armour_factor(t.armour, a.pierce)


## What a hit keeps of its damage against `armour` by an attacker with `pierce`: 1 - ARMOUR_STEP per point of armour
## above the pierce, exactly 1 at none (floats: AutoResolve passes a side's mean pierce).
static func armour_factor(armour: float, pierce: float) -> float:
	return 1.0 - GameData.ARMOUR_STEP * maxf(0.0, armour - pierce)
