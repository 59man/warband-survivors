class_name Combat
extends RefCounted
## Pure hit rules. No state, no randomness.


const FRONT := 0
const FLANK := 1
const REAR := 2
const NONE: Array = [] # the counters of a unit of no class (the hero, a structure)


## Where `a`'s hit lands on `t`: FRONT, FLANK or REAR (GameData.FLANK_COS / REAR_COS). Always FRONT for a shot (a
## ranged attacker that is not `melee`: its target is inside min_reach, BattleSim.hits_melee), a structure or a target
## in an `all_round` shape (a hollow square or ring: every side is a front).
static func hit_side(a: SimUnit, t: SimUnit, melee := false) -> int:
	if (a.ranged and not melee) or t.structure:
		return FRONT
	return arrival_side(a, t)


## Where `a` stands round `t`, whatever `a` does: the side an arrow from it comes in at (a `shield` guards the front only).
## A man in ranks is judged by his band's facing (`rank_face`, phase E Ruling 6), a loose one by his own. When the two
## regiments face each other and their men have mixed (melee at contact, `brawl`), the side comes from the two men's slots
## (their places in their blocks), so a frontal melee stays a front fight (Total War style); a regiment that came in
## across or behind the target's facing is judged by where its men really stand, as before.
static func arrival_side(a: SimUnit, t: SimUnit) -> int:
	if t.shape != "line" and GameData.SHAPES[t.shape].get("all_round", false):
		return FRONT
	var tp := t.pos
	var ap := a.pos
	if (a.brawl or t.brawl) and a.rank >= 0 and t.rank >= 0 and a.rank_face.dot(t.rank_face) < -GameData.FLANK_COS:
		tp = t.slot # two regiments that met face to face and mixed: still a front fight, however the men stand
		ap = a.slot
	var d := (t.rank_face if t.rank_face != Vector2.ZERO else t.facing).dot(tp.direction_to(ap))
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
	if t.cls in GameData.BEATS.get(a.cls, NONE):
		m *= GameData.ADV
	elif a.cls in GameData.BEATS.get(t.cls, NONE):
		m *= GameData.DISADV
	m *= a.vs.get(t.cls, 1.0)
	if t.structure:
		m *= a.gate_mult # a sapper's blow on a gate (phase 7 Ruling 12)
	if not t.mods.has("high_dmg"):
		m *= a.mods.get("high_dmg", 1.0)
	if a.cls == "cav":
		m *= a.mods.get("cav_dmg", 1.0) * t.mods.get("cav_in", 1.0)
	if a.ranged and not melee:
		m *= t.mods.get("ranged_in", 1.0) * t.ranged_in # the ground's, then its own (a gate, an engine's roof)
		var guard := 1.0
		if t.shape != "line":
			guard = _guard(a, t, side).get("ranged_in", 1.0)
		if t.shield and arrival_side(a, t) == FRONT:
			guard = minf(guard, GameData.SHIELD_RANGED_IN)
		m *= guard
	else:
		m *= a.mods.get("dmg_out", 1.0) # wading
		if a.shape != "line":
			m *= GameData.SHAPES[a.shape].get("dmg_out", 1.0)
	return m


## `side` is hit_side(a, t) when the caller has it already (-1: worked out here).
static func charge_applies(a: SimUnit, t: SimUnit, side := -1) -> bool:
	if a.ranged or a.charge <= 1.0 or a.run < GameData.CHARGE_RUN or a.rest > 0.0 or a.mods.has("no_charge"):
		return false
	var closed: bool = t.cls == "inf" and t.run == 0.0 and GameData.SHAPES[t.shape].get("all_round", false)
	if not t.brace and not closed: # only spears and a closed square or ring stop horses (owner 2026-12-22)
		return true
	return (side if side >= 0 else hit_side(a, t)) != FRONT


## The share of a full impact `a`'s last step earned (phase E Ruling 7): 0.0 at IMPACT_MIN, 1.0 at its run speed
## (`a.speed`), clamped; 0.0 when it cannot run fast enough for any impact. Read by Combat.impact and BattleSim._hit.
static func impact_fraction(a: SimUnit) -> float:
	var top: float = a.speed
	if top <= GameData.IMPACT_MIN:
		return 0.0
	return clampf((a.speed_now - GameData.IMPACT_MIN) / (top - GameData.IMPACT_MIN), 0.0, 1.0)


## The extra damage of `a`'s fresh charge blow on `t` at the speed it moved last step (phase E Ruling 7): 0.0 when
## charge_applies is false (a braced front, a shooter, no fresh run), when the blow is no faster than IMPACT_MIN, or for
## a class of no impact. Else dmg x IMPACT_DMG x CHARGE_MIGHT x impact weight x impact_fraction (scaled from 0 at IMPACT_MIN up to 1 at
## `a.speed`, its run speed). The weight is the troop block's own `impact` if it has one, else its class's (cavalry 1.0,
## infantry 0.25, others 0). `side` as in charge_applies.
static func impact(a: SimUnit, t: SimUnit, side := -1) -> float:
	if not charge_applies(a, t, side):
		return 0.0
	return a.dmg * GameData.IMPACT_DMG * GameData.CHARGE_MIGHT * impact_weight(a) * impact_fraction(a) * a.impact_k


## What a charge adds to `a`'s first blow at full speed on an unarmoured man from the front, counters aside: the unit
## panel's number (owner note 65). 0.0 for a troop without a charge.
static func charge_extra(a: SimUnit) -> float:
	if a.ranged or a.charge <= 1.0:
		return 0.0
	return a.dmg * GameData.CHARGE_MIGHT * ((a.charge - 1.0) * GameData.BATTLE_PACE + GameData.IMPACT_DMG * impact_weight(a) * a.impact_k)


## The weight of `a`'s impact: its troop block's own `impact`, else its class's (cavalry 1.0, infantry 0.25, others 0).
static func impact_weight(a: SimUnit) -> float:
	return GameData.UNITS[a.key].get("impact", GameData.CLASSES[a.cls].impact)


## `melee`: a ranged attacker hitting a foe inside its min_reach does `melee_dmg` as a melee unit (flank and rear
## rules, no charge); `side` is hit_side(a, t, melee) when the caller has it already (-1: worked out here).
static func damage(a: SimUnit, t: SimUnit, side := -1, melee := false) -> float:
	var s := side if side >= 0 else hit_side(a, t, melee)
	var d := (a.melee_dmg if melee else a.dmg) * hit_multiplier(a, t, s, melee) * a.fx_dmg * t.fx_taken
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
		c = maxf(1.0, c * _guard(a, t, s).get("charge_taken", 1.0)) # a wall's front takes half of it
		d *= 1.0 + (c - 1.0) * GameData.BATTLE_PACE * GameData.CHARGE_MIGHT # the extra keeps its share of a target at the battle pace
	return d * GameData.armour_factor(t.armour + t.fx_armour, a.pierce)


## A spell's `power` on `t` from `a` (phase 7 Ruling 4): no class counter, no armour, never a flank or rear hit, but the
## ground and the shape guard as against an arrow from the front (forest, wall-top, loose order, a shield wall), and the
## live effects of both (a rotting caster deals less, a rotting target takes more).
static func spell_damage(a: SimUnit, t: SimUnit, power: float) -> float:
	return (
		power * t.mods.get("ranged_in", 1.0) * _guard(a, t, -1).get("ranged_in", 1.0) * a.fx_dmg * t.fx_taken # BUG-36: a front_only shape guards the front arc only
	)
