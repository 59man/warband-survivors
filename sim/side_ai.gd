class_name SideAI
extends RefCounted
## The computer playing a side. BattleSim.step() calls think() for every "ai" side at t = 0 and then once per second,
## and also at once when a unit spawns for it (_ai_due), so wave units get orders without waiting.
## Attacker and defender are roles of a siege, not kinds of side: the computer plays either.

const GATE_INFANTRY := 8.0 # metres inside the gate where defending infantry holds
const GATE_RANGED := 16.0 # and defending ranged units


## Field battle: every group charges. Siege: see _defend and _attack. Heroes are not steered; they keep the default
## behaviour.
static func think(sim: BattleSim, side: int) -> void:
	if sim.kind != "siege":
		sim.give_order(side, "all", BattleSim.Order.CHARGE)
	elif side == sim.defender:
		_defend(sim, side)
	else:
		_attack(sim, side)


## Infantry holds 8 m inside the gate, ranged 16 m, cavalry in the keep's yard, all facing the nearest foe (the gate
## side at the start). With no gate, or once it is broken or an attacker is inside the walls, every group charges
## (a hold line outside the range of a few lingering archers would never end the battle).
static func _defend(sim: BattleSim, side: int) -> void:
	if sim.gate == null or sim.gate.dead or _attacker_inside(sim):
		sim.give_order(side, "all", BattleSim.Order.CHARGE)
		return
	_hold(sim, side, "inf", sim.gate_inside(GATE_INFANTRY))
	_hold(sim, side, "rng", sim.gate_inside(GATE_RANGED))
	_hold(sim, side, "cav", sim.keep.pos)


## Ranged and cavalry charge. Infantry charges until the gate is broken (or there is none), then holds the keep's yard
## and walks there through the gap.
static func _attack(sim: BattleSim, side: int) -> void:
	sim.give_order(side, "rng", BattleSim.Order.CHARGE)
	sim.give_order(side, "cav", BattleSim.Order.CHARGE)
	if sim.gate == null or sim.gate.dead:
		_hold(sim, side, "inf", sim.keep.pos)
	else:
		sim.give_order(side, "inf", BattleSim.Order.CHARGE)


## HOLD at `point` once: a repeated HOLD would make a new band, and every unit would re-think, each second.
static func _hold(sim: BattleSim, side: int, group: String, point: Vector2) -> void:
	if sim.group_count(side, group) > 0 and sim.anchor_of(side, group).distance_to(point) > 0.5:
		sim.give_order(side, group, BattleSim.Order.HOLD, point)


static func _attacker_inside(sim: BattleSim) -> bool:
	for u in sim.units:
		if u.side != sim.defender and not u.dead and not u.structure and sim.inner.has_point(u.pos):
			return true
	return false
