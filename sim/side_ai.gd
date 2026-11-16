class_name SideAI
extends RefCounted
## The computer playing a side. BattleSim.step() calls think() for every "ai" side at t = 0 and then once per second,
## and also at once when a unit spawns for it (_ai_due), so wave units get orders without waiting.
## Attacker and defender are roles of a siege, not kinds of side: the computer plays either.

const GATE_INFANTRY := 8.0 # metres inside the gate where the defenders' gate post holds
const GATE_PLUG := 3.0 # and once the gate is broken, so the gap stays plugged
const CAV_WAIT := 40.0 # metres outside the gate where attacking cavalry waits while the gate stands
const RANGE_FRACTION := 0.8 # attacking ranged troops stand at this share of their reach from the gate


## Field battle: every group charges. Siege: see _defend and _attack. Heroes are not steered; they keep the default
## behaviour.
static func think(sim: BattleSim, side: int) -> void:
	if sim.kind != "siege":
		sim.give_order(side, "all", BattleSim.Order.CHARGE)
	elif side == sim.defender:
		_defend(sim, side)
	else:
		_attack(sim, side)


## Behind walls the defenders never charge out. Units on the walls take no orders; every ground group follows its post
## (GameData.DEFAULT_POSTS): the keep post holds the keep's yard, any other the gate post, just inside the gate (GATE_PLUG
## once it is broken). When the attackers inside the walls outnumber the ground defenders, or already hold the
## keep's yard (the clock runs), every group holds the keep's yard. Without walls everybody charges.
## ponytail: no hysteresis at the keep fall-back; a fight at parity inside can flip it every second.
static func _defend(sim: BattleSim, side: int) -> void:
	if sim.gate == null and sim.wall_spots.is_empty():
		sim.give_order(side, "all", BattleSim.Order.CHARGE)
		return
	var ground := 0
	var inner := 0
	for u in sim.units:
		if u.dead or u.structure:
			continue
		if u.side == side:
			ground += 0 if u.on_wall else 1
		elif sim.inner.has_point(u.pos):
			inner += 1
	var fall_back := inner > ground or sim.keep_hold > 0.0 # or attackers stand alone in the yard, the keep clock running
	var gate_post := sim.gate_inside(
		GATE_PLUG if sim.gate != null and sim.gate.dead else GATE_INFANTRY
	)
	for g: String in GameData.GROUPS:
		var keep: bool = fall_back or GameData.DEFAULT_POSTS.get(g, "gate") == "keep"
		_hold(sim, side, g, sim.keep.pos if keep else gate_post)


## While the gate stands: infantry charges (cut off, it climbs the ladders or batters the gate, see
## BattleSim._ladder_for), ranged troops hold outside at a share of their reach from the gate and shoot the wall,
## cavalry waits CAV_WAIT metres out (with no infantry left it batters the gate itself). Once it is broken or there is
## none: infantry and cavalry charge (through the gap) while defenders stand on the ground, then hold the keep's yard
## (holding it beside the defenders' own hold stalled a 2000-man siege for 15 minutes); ranged troops charge. With no
## melee troops left the ranged troops charge too.
static func _attack(sim: BattleSim, side: int) -> void:
	var melee := 0
	var reach := INF # the shortest reach in the ranged group
	var ground := 0 # living defenders not on a wall
	for u in sim.units:
		if u.dead or u.structure:
			continue
		if u.side == side:
			if u.cls == "rng":
				reach = minf(reach, u.reach)
			elif u.cls != "hero":
				melee += 1
		elif u.side == sim.defender and not u.on_wall:
			ground += 1
	if sim.gate == null or sim.gate.dead:
		for g: String in ["inf", "cav"]:
			if ground > 0:
				sim.give_order(side, g, BattleSim.Order.CHARGE)
			else:
				_hold(sim, side, g, sim.keep.pos)
		sim.give_order(side, "rng", BattleSim.Order.CHARGE)
	else:
		sim.give_order(side, "inf", BattleSim.Order.CHARGE)
		if sim.group_count(side, "inf") > 0:
			_hold(sim, side, "cav", sim.gate_outside(CAV_WAIT))
		else: # nobody left to batter the gate: the riders do it
			sim.give_order(side, "cav", BattleSim.Order.CHARGE)
		if melee == 0:
			sim.give_order(side, "rng", BattleSim.Order.CHARGE)
		elif reach < INF:
			_hold(
				sim,
				side,
				"rng",
				sim.gate_outside(RANGE_FRACTION * reach - CityLayouts.WALL_T * 0.5),
			) # reach is to the wall-top, the middle of the wall


## HOLD at `point` once: a repeated HOLD would make a new band, and every unit would re-think, each second.
static func _hold(sim: BattleSim, side: int, group: String, point: Vector2) -> void:
	if sim.group_count(side, group) > 0 and sim.anchor_of(side, group).distance_to(point) > 0.5:
		sim.give_order(side, group, BattleSim.Order.HOLD, point)
