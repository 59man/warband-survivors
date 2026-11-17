class_name SideAI
extends RefCounted
## The computer playing a side. BattleSim.step() calls think() for every "ai" side at t = 0 and then once per second,
## and also at once when a unit spawns for it (_ai_due), so wave units get orders without waiting.
## Attacker and defender are roles of a siege, not kinds of side: the computer plays either.

const GATE_INFANTRY := 8.0 # metres inside the gate where the defenders' gate post holds
const GATE_PLUG := 3.0 # and once the gate is broken, so the gap stays plugged
const CAV_WAIT := 40.0 # metres outside the gate where attacking cavalry waits while the gate stands
const RANGE_FRACTION := 0.8 # attacking ranged troops stand at this share of their reach from the gate


## Field battle without waves: _field (line, shoot first, good ground). A wave battle: every group charges. Siege: see
## _defend and _attack. Heroes are not steered; they keep the default behaviour.
static func think(sim: BattleSim, side: int) -> void:
	if sim.kind != "siege":
		if sim.morale_on:
			_field(sim, side)
		else:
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


## Lanchester strength of `side` (the auto-resolve weights, CampaignData.AUTO_FIELD_CLASS_DPS): summed damage per second
## times summed hit points of its fighting units (not dead, routed, fled or a structure). 0 with none.
static func power(sim: BattleSim, side: int) -> float:
	var dps := 0.0
	var hp := 0.0
	for u in sim.units:
		if u.side == side and not u.dead and not u.routed and not u.structure:
			dps += _dps(u)
			hp += u.hp
	return dps * hp


## One unit's damage per second times its class weight (CampaignData.AUTO_FIELD_CLASS_DPS).
static func _dps(u: SimUnit) -> float:
	return u.dmg / u.attack_time * CampaignData.AUTO_FIELD_CLASS_DPS.get(u.cls, 1.0)


## `side`'s power over every other side's; INF against nobody (0 for a side with no power).
static func odds(sim: BattleSim, side: int) -> float:
	var own := power(sim, side)
	var foes := 0.0
	for o in sim.sides:
		if o.index != side:
			foes += power(sim, o.index)
	if own <= 0.0:
		return 0.0
	return own / foes if foes > 0.0 else INF


## The field plan, once a second, kept in SimSide.plan {stance, anchor, axis, since, hill}. Stances (see _stance):
## charge (every group; final), engage (the infantry and riders charge, the ranged keep pace behind them and shoot),
## advance (the infantry's anchor steps towards the foe, the line forms as it goes), hold (stand on the anchor). A weak side
## (odds < AI_HILL_ODDS) holds unless it is outshot (its foes' ranged damage per second is greater than its own: then it
## advances, standing still would only be shot at); a strong side advances unless it is the holder (it waits, or advances
## only against a foe whose ranged troops outreach its own).
## In hold and advance the infantry stand in a line at the anchor facing the foe (a shield wall while weak and the foe
## shoots), the ranged group AI_RANGED_BEHIND behind its rear rank on the axis, the riders in two wings AI_WING_BEHIND
## behind the front outside its ends. The anchor is the side's start, or the front edge of a hill (good ground: the
## holder's, or any weak side's, within AI_HILL_REACH and nearer to it than to the foe).
static func _field(sim: BattleSim, side: int) -> void:
	var own_n := 0
	var own_c := Vector2.ZERO
	var melee := 0
	var own_reach := 0.0
	var own_shots := 0.0 # ranged damage per second, the auto-resolve weights (as in power)
	var foe_n := 0
	var foe_c := Vector2.ZERO
	var foe_reach := 0.0
	var foe_shots := 0.0
	for u in sim.units:
		if u.dead or u.routed or u.structure:
			continue
		if u.side == side:
			if u.cls in GameData.GROUPS:
				own_n += 1
				own_c += u.pos
				if u.ranged:
					own_reach = maxf(own_reach, u.reach)
					own_shots += _dps(u)
				elif u.cls == "inf": # riders alone cannot hold a line: with no infantry the side charges
					melee += 1
		else:
			foe_n += 1
			foe_c += u.pos
			if u.ranged:
				foe_reach = maxf(foe_reach, u.reach)
				foe_shots += _dps(u)
	if own_n == 0:
		return # nobody to steer (the hero is not)
	var s := sim.sides[side]
	if s.plan.is_empty():
		s.plan = { stance = "hold", anchor = s.start, axis = Vector2.ZERO, since = sim.time, hill = false }
	var plan := s.plan
	var stance: String = plan.stance
	var strength := odds(sim, side)
	if foe_n == 0:
		stance = "charge" # nobody in sight to wait for
	else:
		own_c /= own_n
		foe_c /= foe_n
		stance = _stance(
			sim,
			side,
			plan,
			melee,
			foe_reach > own_reach,
			foe_shots > own_shots,
			strength,
		)
	if stance != plan.stance:
		plan.stance = stance
		plan.since = sim.time
	if stance == "charge":
		sim.give_order(side, "all", BattleSim.Order.CHARGE)
		return
	var weak := strength < GameData.AI_HILL_ODDS
	if plan.axis == Vector2.ZERO:
		plan.axis = own_c.direction_to(foe_c)
	if stance == "hold" and not plan.hill and (weak or sim.holder == side):
		var best := _hill(sim, own_c, foe_c)
		if not best.is_empty():
			plan.hill = true
			plan.axis = best.pos.direction_to(foe_c)
			plan.anchor = best.pos + plan.axis * 0.5 * best.r
	var inf := sim.group_ids(side, "inf")
	var shape := "wall" if weak and foe_reach > 0.0 and stance == "hold" else "line"
	var depth := _depth(inf.size(), shape)
	if stance == "advance" and not inf.is_empty():
		var c := _centre(sim, inf)
		var near := sim.nearest_enemy(side, c)
		if near.pos.distance_to(c) <= GameData.AI_CHARGE_RANGE + depth:
			plan.stance = "engage"
			plan.since = sim.time
			stance = "engage"
		else:
			var from: Vector2 = plan.anchor
			near = sim.nearest_enemy(side, from)
			if near.pos.distance_to(from) > GameData.AI_CHARGE_RANGE:
				plan.axis = from.direction_to(near.pos)
				plan.anchor = from + plan.axis * GameData.AI_ADVANCE_STEP
	var axis: Vector2 = plan.axis
	var rear: Vector2 = plan.anchor - axis * (depth + GameData.AI_RANGED_BEHIND)
	if stance == "engage":
		sim.give_order(side, "inf", BattleSim.Order.CHARGE)
		sim.give_order(side, "cav", BattleSim.Order.CHARGE)
		if not inf.is_empty(): # the ranged keep pace, behind the foremost of the infantry
			var front := plan.anchor as Vector2
			var best := -INF
			for id in inf:
				var d: float = (sim.units[id].pos - plan.anchor).dot(axis)
				if d > best:
					best = d
					front = sim.units[id].pos
			rear = front - axis * GameData.AI_RANGED_BEHIND
		_hold_ids(sim, side, sim.group_ids(side, "rng"), rear, axis)
		return
	_hold_ids(sim, side, inf, plan.anchor, axis)
	if sim.shape_of(side, "inf") != shape and not inf.is_empty():
		sim.set_shape(side, inf, shape)
	_hold_ids(sim, side, sim.group_ids(side, "rng"), rear, axis)
	_wings(sim, side, plan, inf.size(), shape)


## The next stance of the field plan (see _field). Charge is final: a line that closed does not form again.
static func _stance(
	sim: BattleSim,
	side: int,
	plan: Dictionary,
	melee: int,
	outranged: bool,
	outshot: bool,
	strength: float,
) -> String:
	if plan.stance == "charge":
		return "charge"
	var broken := true
	for o in sim.sides:
		if o.index != side:
			broken = (
				broken
				and (sim.fighting(o.index) == 0 or sim.routed_share(o.index) >= GameData.AI_BROKEN)
			)
	if broken or melee == 0 or sim.time - sim.last_death >= GameData.AI_STALL:
		return "charge" # a broken foe, no infantry left (riders and shooters alone), or two sides that both wait
	if strength >= GameData.AI_CHARGE_ODDS:
		return "charge" if sim.time >= GameData.AI_FORM_TIME else "advance"
	if plan.stance == "engage":
		return "engage"
	if strength < GameData.AI_HILL_ODDS: # weak: waits for the foe on good ground unless it would only be shot at
		return "advance" if outshot else "hold"
	return "advance" if sim.holder != side or outranged else "hold" # strong: the holder waits, the attacker comes


## The hill of `sim.terrain` nearest `own` that lies within AI_HILL_REACH of it and nearer to it than to `foe`; {} if none.
static func _hill(sim: BattleSim, own: Vector2, foe: Vector2) -> Dictionary:
	var best := { }
	var best_d := INF
	for f in sim.terrain:
		if f.kind != "hill":
			continue
		var d := own.distance_to(f.pos)
		if d <= GameData.AI_HILL_REACH and d < foe.distance_to(f.pos) and d < best_d:
			best = f
			best_d = d
	return best


static func _centre(sim: BattleSim, ids: Array[int]) -> Vector2:
	var sum := Vector2.ZERO
	for id in ids:
		sum += sim.units[id].pos
	return sum / ids.size()


## Metres from the front rank to the rear one of `n` infantry holding in `shape`.
static func _depth(n: int, shape: String) -> float:
	if n == 0:
		return 0.0
	return (ceili(n / float(Formations.rank_width(n))) - 1) * GameData.SHAPES[shape].row


## The riders hold as two wings, split by the side of the line they stand on, outside the line's ends
## and AI_WING_BEHIND behind its front.
static func _wings(sim: BattleSim, side: int, plan: Dictionary, inf_n: int, shape: String) -> void:
	var cav := sim.group_ids(side, "cav")
	if cav.is_empty():
		return
	var axis: Vector2 = plan.axis
	var across := axis.orthogonal()
	var wings: Array[Array] = [[], []]
	for id in cav:
		wings[0 if (sim.units[id].pos - plan.anchor).dot(across) >= 0.0 else 1].append(id)
	var half: float = minf(inf_n, Formations.rank_width(inf_n)) * GameData.SHAPES[shape].file * 0.5
	for w in 2:
		if wings[w].is_empty():
			continue
		var n: int = wings[w].size()
		var wide := minf(n, Formations.rank_width(n)) * GameData.FORMATION_FILE * 0.5
		var out: float = half + GameData.FLANK_MARGIN + wide
		var ids: Array[int] = []
		ids.assign(wings[w])
		_hold_ids(
			sim,
			side,
			ids,
			plan.anchor - axis * GameData.AI_WING_BEHIND + across * (out if w == 0 else -out),
			axis,
		)


## HOLD `ids` at `point` facing `facing`, unless every one of them already holds there (a repeated HOLD would make a new
## band and every unit would re-think, each second).
static func _hold_ids(
	sim: BattleSim,
	side: int,
	ids: Array[int],
	point: Vector2,
	facing: Vector2,
) -> void:
	if ids.is_empty():
		return
	var m := Vector2(GameData.HOLD_MARGIN, GameData.HOLD_MARGIN)
	var p := point.clamp(sim.arena.position + m, sim.arena.end - m)
	var bands := sim.sides[side].bands
	for id in ids:
		var b: Dictionary = bands[sim.units[id].band]
		if b.order != BattleSim.Order.HOLD or b.anchor.distance_to(p) > 0.5:
			sim.order_units(side, ids, BattleSim.Order.HOLD, point, facing)
			return
