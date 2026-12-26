class_name SideAI
extends RefCounted
## The computer playing a side. BattleSim.step() calls think() for every "ai" side at t = 0 and then once per second,
## and also at once when a unit spawns for it (_ai_due), so wave units get orders without waiting.
## Attacker and defender are roles of a siege, not kinds of side: the computer plays either.

const GATE_INFANTRY := 8.0 # metres inside the gate where the defenders' gate post holds
const GATE_PLUG := 3.0 # and once the gate is broken, so the gap stays plugged
const CAV_WAIT := GameData.UNITS.tower.reach + 10.0 # PLAY-01: metres outside the gate where attacking cavalry waits while the gate stands, past tower fire
const RANGE_FRACTION := 0.8 # attacking ranged troops stand at this share of their reach from the gate
const LINE: Array[String] = ["front", "back"] # the places a melee band aims for (_aim): the foe's foot and shooters, not riders


## The difficulty knobs `side` decides at (CampaignData.AI_LEVELS, phase 8 Part 1 Task 3): the setup side's `ai_level`, or
## normal when it carries none (a hand-made battle, a preset). `flank`, `reserve` and `focus` are the yellow ones read here.
static func knobs(sim: BattleSim, side: int) -> Dictionary:
	var level: Dictionary = sim.sides[side].ai_level
	return level if not level.is_empty() else CampaignData.ai_level("normal")


## Field battle without waves: _field (line, shoot first, good ground). A wave battle: every group charges. Siege: see
## _defend and _attack. Heroes are not steered; they keep the default behaviour.
static func think(sim: BattleSim, side: int) -> void:
	_blades(sim, side)
	if sim.kind != "siege":
		if sim.morale_on:
			_field(sim, side)
		else:
			sim.give_order(side, "all", BattleSim.Order.CHARGE)
	elif side == sim.defender:
		_defend(sim, side)
	else:
		_attack(sim, side)


## Bow or blade for each regiment of shooters on the ground (GameData.BLADES_CLOSE, BLADES_FAR).
static func _blades(sim: BattleSim, side: int) -> void:
	var bands := { } # band to {ids, shots, close, blades}
	for u in sim.units:
		if u.side == side and not u.dead and not u.routed and not u.on_wall and BattleSim.has_blade(u):
			var b: Dictionary = bands.get_or_add(u.band, { ids = [] as Array[int], shots = false, close = 0, blades = false, sum = Vector2.ZERO })
			b.ids.append(u.id)
			b.shots = b.shots or u.ammo != 0
			b.close += 1 if u.ranged and u.brawl else 0
			b.blades = not u.ranged
			b.sum += u.pos
	for k: int in bands:
		var b: Dictionary = bands[k]
		if not b.blades:
			if not b.shots or b.close >= b.ids.size() * GameData.BLADES_CLOSE:
				sim.set_blades(side, b.ids, true)
		elif b.shots:
			var foe := _nearest_foe(sim, side, b.sum / b.ids.size())
			if foe == null or foe.pos.distance_to(b.sum / b.ids.size()) > GameData.BLADES_FAR:
				sim.set_blades(side, b.ids, false)


static func _nearest_foe(sim: BattleSim, side: int, p: Vector2) -> SimUnit:
	var best: SimUnit = null
	for u in sim.units:
		if u.side != side and not u.dead and not u.routed and not u.structure and (best == null or p.distance_squared_to(u.pos) < p.distance_squared_to(best.pos)):
			best = u
	return best


## Behind walls the defenders never charge out. The computer leaves its wall posts alone; every ground group follows its post
## (GameData.DEFAULT_POSTS): the keep post holds the main square, any other a gate post, just inside a gate (GATE_PLUG
## once it is broken); with several gates the regiments share the posts by the attackers before each (garrison_posts), and once
## a way in is open the open ways are the posts. When the attackers inside the walls outnumber the ground defenders, or already hold the
## keep's yard (the clock runs), every group holds the keep's yard. Without walls everybody charges. While the town is shut, infantry goes up the stairs to a ladder with
## attackers at its foot (_help_ladders).
## The keep fall-back has hysteresis: it is left only when the ground defenders outnumber the attackers inside by a quarter.
static func _defend(sim: BattleSim, side: int) -> void:
	if sim.gate == null and sim.wall_spots.is_empty():
		sim.give_order(side, "all", BattleSim.Order.CHARGE)
		return
	var ground := 0
	var inner := 0
	for u in sim.units:
		if u.dead or u.routed or u.structure or u.engine: # an engine at the keep holds no ground; a routed man none (BUG-25)
			continue
		if u.side == side:
			ground += 0 if u.on_wall else 1
		elif sim.inner.has_point(u.pos):
			inner += 1
	var fall_back := inner > ground or sim.keep_hold > 0.0 # or attackers stand alone in the yard, the keep clock running
	var pl: Dictionary = sim.sides[side].plan
	if not fall_back and pl.get("fell_back", false): # hysteresis (BUG-25): back out of the keep only when clearly ahead
		fall_back = ground < inner * 1.25
	pl.fell_back = fall_back
	var posts := _gate_posts(sim)
	var to_posts: Array[int] = []
	for g: String in GameData.GROUPS:
		if fall_back or GameData.DEFAULT_POSTS.get(g, "gate") == "keep":
			_hold(sim, side, g, sim.keep.pos)
		elif posts.size() == 1:
			_hold(sim, side, g, posts[0].at)
		else:
			to_posts.append_array(sim.group_ids(side, g))
	if fall_back:
		pl.erase("post") # shared out anew when they come back out
	elif not to_posts.is_empty():
		garrison_posts(sim, side, to_posts)
	if not fall_back and sim.gates.size() > 1:
		_shift_walls(sim, side)
	if int(knobs(sim, side).get("ability_bands", 0)) > 0:
		use_abilities(sim, side, int(knobs(sim, side).ability_bands))
	if not fall_back and sim.town_shut():
		_help_ladders(sim, side)


## Where the garrison's ground regiments stand: {key, at, weight}. Every open way in (a broken or opened gate, a breach), or, while the town is
## shut, every gate. The weight is the attackers on that side of the town, shared by the posts there.
static func _gate_posts(sim: BattleSim) -> Array[Dictionary]:
	var open: Array[Dictionary] = []
	var shut: Array[Dictionary] = []
	for k in sim.gates.size():
		var dead: bool = sim.gates[k].dead
		(open if dead else shut).append({ key = k, at = sim.gate_inside(GATE_PLUG if dead else GATE_INFANTRY, k) })
	for i in sim.breaches.size():
		var c := sim.breaches[i].get_center()
		open.append({ key = 100 + i, at = c - sim.out_at(c) * (CityLayouts.WALL_T * 0.5 + GATE_PLUG) })
	var out := open if not open.is_empty() else shut
	var men := _before_walls(sim)
	var here := PackedInt32Array([0, 0, 0, 0])
	for p in out:
		here[CityLayouts.side_at(sim.inner, p.at)] += 1
	for p in out:
		var s := CityLayouts.side_at(sim.inner, p.at)
		p.weight = 1.0 + float(men[s]) / here[s]
	return out


## Per side of the town, the attackers on the ground before its wall (or on its ladders).
static func _before_walls(sim: BattleSim) -> PackedInt32Array:
	var out := PackedInt32Array([0, 0, 0, 0])
	var near := sim.inner.grow(GameData.AI_SIEGE_NEAR)
	for u in sim.units:
		if u.side != sim.defender and not u.dead and not u.routed and not u.structure and near.has_point(u.pos) and not sim.inner.has_point(u.pos):
			out[CityLayouts.side_at(sim.inner, u.pos)] += 1
	return out


## The regiments of `ids` share the posts (_gate_posts) by their weights; one keeps its post while that post is due a regiment.
## False, and nothing changes, when there is no post.
static func garrison_posts(sim: BattleSim, side: int, ids: Array[int]) -> bool:
	var posts := _gate_posts(sim)
	if posts.is_empty():
		return false
	var bands := _by_band(sim, ids)
	var due := { } # post key to the regiments it is still due
	for p in posts:
		due[p.key] = 0
	for i in bands.size(): # one after the other to the post with the most weight for each regiment
		var best: Dictionary = posts[0]
		for p in posts:
			if p.weight / (due[p.key] + 1) > best.weight / (due[best.key] + 1):
				best = p
		due[best.key] += 1
	var plan: Dictionary = sim.sides[side].plan
	var had: Dictionary = plan.get_or_add("post", { })
	var now := { }
	for b: int in bands:
		if due.get(had.get(b, -1), 0) > 0:
			now[b] = had[b]
			due[had[b]] -= 1
	for b: int in bands:
		if not now.has(b):
			for p in posts:
				if due[p.key] > 0:
					now[b] = p.key
					due[p.key] -= 1
					break
	plan.post = now
	for p in posts:
		var men: Array[int] = []
		for b: int in bands:
			if now[b] == p.key:
				men.append_array(bands[b])
		_hold_at(sim, side, men, p.at)
	return true


## `ids` by their regiment, in the order of the regiments' numbers: band to its ids.
static func _by_band(sim: BattleSim, ids: Array[int]) -> Dictionary:
	var out := { }
	for id in ids:
		(out.get_or_add(sim.units[id].band, [] as Array[int]) as Array[int]).append(id)
	out.sort()
	return out


## The regiments of `ids` hold side by side at `point`; the order is given again only when one of them is not under it.
static func _hold_at(sim: BattleSim, side: int, ids: Array[int], point: Vector2) -> void:
	var plan: Dictionary = sim.sides[side].plan
	var held: Dictionary = plan.get_or_add("held", { }) # band to the point it was sent to
	var bands := _by_band(sim, ids)
	if bands.keys().all(func(b: int) -> bool: return held.get(b, Vector2.INF) == point and sim.sides[side].bands[b].order == BattleSim.Order.HOLD):
		return
	for b: int in bands:
		held[b] = point
	ids.sort()
	sim.order_units(side, ids, BattleSim.Order.HOLD, point)


## Shooters on a wall with no attacker before it go along the wall-top to the side with the fewest shooters for each attacker
## there: one regiment's men on quiet walls at a time (a regiment may stand on two sides), each at most every AI_WALL_SHIFT seconds.
static func _shift_walls(sim: BattleSim, side: int) -> void:
	var foes := _before_walls(sim)
	var men := PackedInt32Array([0, 0, 0, 0])
	var up: Array[int] = []
	for u in sim.units:
		if u.side == side and not u.dead and u.on_wall and u.ranged and u.band >= 0:
			var at := CityLayouts.side_at(sim.inner, u.slot)
			men[at] += 1
			if foes[at] == 0:
				up.append(u.id)
	var to := -1
	for s in 4:
		if foes[s] >= GameData.AI_WALL_FOES and (to < 0 or foes[s] * (men[to] + 1) > foes[to] * (men[s] + 1)):
			to = s
	if to < 0:
		return
	var moved: Dictionary = sim.sides[side].plan.get_or_add("moved", { })
	var bands := _by_band(sim, up)
	for b: int in bands:
		if sim.time < moved.get(b, -INF) + GameData.AI_WALL_SHIFT:
			continue
		moved[b] = sim.time
		var mid := _before(sim, to, 0.0) - CityLayouts.OUT[to] * CityLayouts.WALL_T * 0.5
		var along := CityLayouts.OUT[to].orthogonal() * 20.0
		var from_gate := along.normalized() * CityLayouts.GATE_W # a wall order starts on a wall block, not over the gate
		sim.wall_order(side, bands[b], mid + from_gate, mid + along)
		return


## `d` metres outside the wall of side `s` of the town, before its gate, or before its middle when it has none.
static func _before(sim: BattleSim, s: int, d: float) -> Vector2:
	for k in sim.gates.size():
		if CityLayouts.side_at(sim.inner, sim.gates[k].pos) == s:
			return sim.gate_outside(d, k)
	var h := sim.inner.size * 0.5 + Vector2.ONE * (CityLayouts.WALL_T + d)
	return sim.inner.get_center() + CityLayouts.OUT[s] * h


## Before the battle a computer-played besieger spreads his regiments over the town's sides: one side for each GameData.AI_FRONT_MEN
## of his infantry, as many as his level dares (AI_LEVELS siege_fronts), the sides with a gate first. The main gate's side, where he stands,
## keeps the first regiment of every kind and the bigger share; the others march round before the first step (deploy_line).
## `plan.front`: band to its side of the town.
static func deploy_siege(sim: BattleSim, side: int) -> void:
	var inf := sim.place_ids(side, "front")
	var n := clampi(inf.size() / GameData.AI_FRONT_MEN, 1, int(knobs(sim, side).get("siege_fronts", 1)))
	var at: Array[int] = []
	for g in sim.gates:
		at.append(CityLayouts.side_at(sim.inner, g.pos))
	at.resize(mini(at.size(), n))
	if at.size() < 2:
		return
	var front := { }
	for place: String in ["front", "back", "flank", "rear"]:
		var bands := _by_band(sim, sim.place_ids(side, place))
		var men: Array[float] = []
		men.resize(at.size())
		men.fill(0.0)
		var sent: Array = at.map(func(_s: int) -> Array[int]: return [] as Array[int])
		for b: int in bands:
			var to := 0
			for i in range(1, at.size()):
				if men[i] < men[to] / GameData.AI_MAIN_FRONT:
					to = i
			men[to] += bands[b].size()
			front[b] = at[to]
			sent[to].append_array(bands[b])
		for i in range(1, at.size()): # the main front stays where it is
			if sent[i].is_empty():
				continue
			var depth: float = GameData.DEPLOY_WALL_GAP + 4.0 + { front = 8.0, back = 16.0, flank = 24.0, rear = 0.0 }[place]
			var mid := _before(sim, at[i], depth)
			var half := CityLayouts.OUT[at[i]].orthogonal() * minf(sent[i].size() / 4.0 * BattleSim.SPACING, 30.0) * 0.5
			sim.deploy_line(side, sent[i], mid - half, mid + half)
	sim.sides[side].plan = { front = front }


## When an attacker stands on the ground within AI_LADDER_ALERT of a ladder's foot and no earlier helpers of it still
## stand: whole regiments of the ground infantry (the highest bands first, until AI_LADDER_HELP men) go up the stairs to
## the places nearest its top (BattleSim.wall_order, as a person's wall order). The lowest band, the gate post's
## (anchor_of reads the lowest id), always stays below (BUG-25: a second wave comes when the first has fallen).
static func _help_ladders(sim: BattleSim, side: int) -> void:
	var s := sim.sides[side]
	s.plan.get_or_add("helped", { })
	var r2 := GameData.AI_LADDER_ALERT * GameData.AI_LADDER_ALERT
	for k in sim.ladder_spots.size():
		if s.plan.helped.has(k) and s.plan.helped[k].any(func(id: int) -> bool: return not sim.units[id].dead and not sim.units[id].routed):
			continue
		var foot := sim._foot(k)
		var threat := false
		for u in sim.units:
			if (
				u.side != side and not u.dead and not u.structure
				and not u.on_wall and u.pos.distance_squared_to(foot) <= r2
			):
				threat = true
				break
		if not threat:
			continue
		var by_band := { } # band -> its ground infantry ids
		for id in sim.place_ids(side, "front"):
			if not sim.units[id].on_wall and not sim.units[id].routed:
				by_band.get_or_add(sim.units[id].band, [] as Array[int]).append(id)
		var bands := by_band.keys()
		bands.sort()
		var go: Array[int] = []
		while bands.size() > 1 and go.size() < GameData.AI_LADDER_HELP: # the lowest band stays at the gate
			go.append_array(by_band[bands.pop_back()])
		if bands.size() == 1 and go.is_empty(): # a lone regiment: AI_LADDER_HELP of its highest ids go, the rest hold the gate
			var ids: Array[int] = by_band[bands[0]]
			go.assign(ids.slice(ids.size() - mini(GameData.AI_LADDER_HELP, ids.size() - 1)))
		if go.is_empty():
			return
		s.plan.helped[k] = go
		sim.wall_order(side, go, sim._top(k), sim._top(k))


## While the gate stands: the infantry charges, which with ladders puts column_men of it in a file at each ladder's
## foot to climb (BattleSim._ladder_columns, refilled every second); the rest batters the gate (BattleSim._ladder_for),
## ranged troops hold outside at a share of their reach from the gate and shoot the wall, cavalry waits CAV_WAIT metres out (with no infantry left outside the walls it batters the gate itself). Once it is broken, a breach is open or there is
## none: infantry and cavalry charge (through the gap) while defenders stand on the ground, then hold the keep's yard
## (holding it beside the defenders' own hold stalled a 2000-man siege for 15 minutes); ranged troops charge. With no
## melee troops left the ranged troops charge too. Siege troops (place "rear") charge from the start: they go for the standing
## gate first (BattleSim._think), the engines stop when it is down (phase 7 Ruling 12).
static func _attack(sim: BattleSim, side: int) -> void:
	_order_place(sim, side, "rear", BattleSim.Order.CHARGE)
	if int(knobs(sim, side).get("ability_bands", 0)) > 0:
		use_abilities(sim, side, int(knobs(sim, side).ability_bands))
	var melee := 0
	var reach := { } # class to the shortest reach of its units, for the classes that stand back (the ranged, the mages)
	var ground := 0 # living defenders not on a wall
	for u in sim.units:
		if u.dead or u.structure:
			continue
		if u.side == side:
			if GameData.place_of(u.cls) == "back":
				reach[u.cls] = minf(reach.get(u.cls, INF), u.reach)
			elif u.cls != "hero" and not u.engine:
				melee += 1
		elif u.side == sim.defender and not u.on_wall:
			ground += 1
	if not sim.town_shut(): # no gate, or it is down, or a breach is open
		for g: String in GameData.class_of_place("front") + GameData.class_of_place("flank"):
			if ground > 0:
				sim.give_order(side, g, BattleSim.Order.CHARGE)
			else:
				_hold(sim, side, g, sim.keep.pos)
		_order_place(sim, side, "back", BattleSim.Order.CHARGE)
	else:
		# the ladder columns and the rest at the gate: the same split as a person's Charge (BattleSim._ladder_columns)
		var inf := sim.place_ids(side, "front")
		sim.order_units(side, inf, BattleSim.Order.CHARGE)
		var outside := 0 # infantry that can still batter the gate: not on a wall, not come down into the town
		for id in inf:
			outside += 0 if sim.units[id].went_down else 1
		if outside > 0:
			for g: String in GameData.class_of_place("flank"):
				_hold_before(sim, side, g, CAV_WAIT)
		else: # nobody left outside to batter the gate (climbers in the town too few to open it): the riders do it
			_order_place(sim, side, "flank", BattleSim.Order.CHARGE)
		if melee == 0:
			_order_place(sim, side, "back", BattleSim.Order.CHARGE)
		else:
			for g: String in reach: # each class at a share of its own reach (to the wall-top, the middle of the wall)
				_hold_before(sim, side, g, maxf(0.0, RANGE_FRACTION * reach[g] - CityLayouts.WALL_T * 0.5)) # BUG-25: never inside the wall


## Class `group` of a besieger holds `d` metres before the gates, each regiment on its own side of the town (deploy_siege).
static func _hold_before(sim: BattleSim, side: int, group: String, d: float) -> void:
	var front: Dictionary = sim.sides[side].plan.get("front", { })
	if front.is_empty():
		_hold(sim, side, group, sim.gate_outside(d))
		return
	var main := CityLayouts.side_at(sim.inner, sim.gates[0].pos)
	var by_side := { }
	for id in sim.group_ids(side, group):
		(by_side.get_or_add(front.get(sim.units[id].band, main), [] as Array[int]) as Array[int]).append(id)
	for s: int in by_side:
		_hold_at(sim, side, by_side[s], _before(sim, s, d))


## Men the ladder columns of `ladders` ladders take out of `inf` infantry on the ground: AI_LADDER_SHARE of them, at most
## AI_LADDER_COLUMN a ladder (a ladder feeds about one man every 2 s; a longer column only waits under fire).
static func column_men(ladders: int, inf: int) -> int:
	return mini(roundi(GameData.AI_LADDER_SHARE * inf), ladders * GameData.AI_LADDER_COLUMN)


## HOLD at `point` once: a repeated HOLD would lay the bands out again, and every unit would re-think, each second.
static func _hold(sim: BattleSim, side: int, group: String, point: Vector2) -> void:
	if sim.group_count(side, group) > 0 and sim.anchor_of(side, group).distance_to(point) > 0.5:
		sim.give_order(side, group, BattleSim.Order.HOLD, point)


## Every class of `place` (GameData.class_of_place) gets `order` as its own group.
static func _order_place(sim: BattleSim, side: int, place: String, order: int) -> void:
	for g: String in GameData.class_of_place(place):
		sim.give_order(side, g, order)


## `ids` without the carts that fire a fan (GameData.UNITS `volley`).
static func _not_carts(sim: BattleSim, ids: Array[int]) -> Array[int]:
	return ids.filter(func(id: int) -> bool: return sim.units[id].volley.is_empty())


## A cart that fires a fan of balls cannot shoot over its own men: the carts stand at both ends of the foot's line, level with its front.
## One that has a foe in reach stays where it is, since it turns and drives slowly. With no foot left they charge with the rest (_charge_all).
static func _carts(sim: BattleSim, side: int, plan: Dictionary) -> void:
	var foot := sim.place_ids(side, "front")
	if foot.is_empty():
		return
	var axis: Vector2 = plan.axis if plan.axis != Vector2.ZERO else sim.sides[side].facing
	var mid := _centre(sim, foot)
	var front := -INF
	var half := 0.0
	for id in foot:
		var off := sim.units[id].pos - mid
		front = maxf(front, off.dot(axis))
		half = maxf(half, absf(off.dot(axis.orthogonal())))
	var wing := 0
	for b: int in sim.sides[side].bands:
		var ids: Array[int] = []
		for id: int in sim.sides[side].bands[b].ranks:
			if not sim.units[id].dead and not sim.units[id].volley.is_empty():
				ids.append(id)
		if ids.is_empty():
			continue
		var out := (half + GameData.AI_CART_GAP * (1.0 + floori(wing / 2.0))) * (1.0 if wing % 2 == 0 else -1.0)
		wing += 1
		var u := sim.units[ids[0]]
		var foe := sim.nearest_enemy(side, u.pos)
		if sim.sides[side].bands[b].order == BattleSim.Order.HOLD and foe != null and foe.pos.distance_to(u.pos) < u.reach:
			continue
		_hold_ids(sim, side, ids, mid + axis * front + axis.orthogonal() * out, axis)


## Every class that stands behind the line (places "back" and "rear") holds at `point` facing `facing`, each class its own
## band `behind` metres (GameData.CLASSES) further back: the ranged at the point, mages and engines behind them.
static func _hold_back(sim: BattleSim, side: int, point: Vector2, facing: Vector2) -> void:
	for g: String in GameData.class_of_place("back") + GameData.class_of_place("rear"):
		var behind: float = GameData.CLASSES[g].get("behind", 0.0)
		_hold_ids(sim, side, _not_carts(sim, sim.group_ids(side, g)), point - facing * behind, facing)


## Lanchester strength of `side` (the class weights GameData.AI_CLASS_DPS): summed damage per second
## times summed hit points of its fighting units (not dead, routed, fled, a structure or an engine). 0 with none.
static func power(sim: BattleSim, side: int) -> float:
	var dps := 0.0
	var hp := 0.0
	for u in sim.units:
		if u.side == side and not u.dead and not u.routed and not u.structure and not u.engine:
			dps += _dps(u)
			hp += u.hp
	return dps * hp


## One unit's damage per second times its class weight (GameData.AI_CLASS_DPS); a mage counts its spell's `ai_dps`, a
## mounted shooter the ranged weight.
static func _dps(u: SimUnit) -> float:
	var dps: float = GameData.SPELLS[u.spell].ai_dps if u.mage else u.dmg * GameData.shots_weight(u.volley, u.salvo) / u.attack_time
	var cls := u.cls
	if u.ranged and not u.mage and GameData.place_of(cls) == "flank":
		cls = "rng" # a mounted shooter (a centaur) counts as the shooter it is
	return dps * GameData.AI_CLASS_DPS.get(cls, 1.0)


## One unit's ranged damage per second for the outshot rule: a heal or a buff (BattleSim.OWN_SPELLS) hurts nobody.
static func _shots(u: SimUnit) -> float:
	return 0.0 if u.mage and GameData.SPELLS[u.spell].kind in BattleSim.OWN_SPELLS else _dps(u)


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


## The field plan, once a second, kept in SimSide.plan {stance, anchor, axis, since, hill, wing, flank, posts, bank, rest, cross}. Stances (see _stance):
## charge (every group; final), engage (the infantry and riders charge, the ranged keep pace behind them and shoot),
## advance (the infantry's anchor steps towards the foe, the line forms as it goes), hold (stand on the anchor). A weak side
## (odds < AI_HILL_ODDS) holds unless it is outshot (its foes' ranged damage per second is greater than its own: then it
## advances, standing still would only be shot at); a strong side advances unless it is the holder (it waits, or advances
## only against a foe whose ranged troops outreach its own).
## In hold and advance the infantry stand in a line at the anchor facing the foe (a shield wall while weak and the foe
## shoots), the ranged group AI_RANGED_BEHIND behind its rear rank on the axis, the riders at the wing point beside the
## foe's line (_wing_point, _flank), where they wait for the infantry to be engaged and then charge; with no free wing they
## hold in two wings AI_WING_BEHIND behind the front (_wings). The anchor is the side's start, or the front edge of a hill (good ground: the
## holder's, or any weak side's, within AI_HILL_REACH and nearer to it than to the foe).
## With a river between the sides and a crossing in it, the river plan replaces all this: its stances are hold, force and
## charge (see _river_stance and _river).
static func _field(sim: BattleSim, side: int) -> void:
	var own_n := 0
	var own_c := Vector2.ZERO
	var melee := 0
	var own_reach := 0.0
	var own_shots := 0.0 # ranged damage per second, the auto-resolve weights (as in power)
	var guns := 0.0 # the part of it that is powder
	var foe_n := 0
	var foe_c := Vector2.ZERO
	var foe_reach := 0.0
	var foe_shots := 0.0
	for u in sim.units:
		if u.dead or u.routed or u.structure or u.engine: # engines are no line and no target of the plan (Ruling 12)
			continue
		if u.side == side:
			if u.cls in GameData.GROUPS:
				own_n += 1
				own_c += u.pos
				if u.ranged:
					own_reach = maxf(own_reach, u.reach)
					own_shots += _shots(u)
					guns += _shots(u) if u.powder else 0.0
				elif GameData.place_of(u.cls) == "front": # riders alone cannot hold a line: with no infantry the side charges
					melee += 1
		else:
			foe_n += 1
			foe_c += u.pos
			if u.ranged:
				foe_reach = maxf(foe_reach, u.reach)
				foe_shots += _shots(u)
	if own_n == 0:
		return # nobody to steer (the hero is not)
	var ai := knobs(sim, side)
	var reserve_share := float(ai.get("reserve", 0.0))
	var s := sim.sides[side]
	if int(ai.get("ability_bands", 0)) > 0:
		use_abilities(sim, side, int(ai.ability_bands))
	if s.plan.is_empty():
		s.plan = {
			stance = "hold",
			anchor = s.start,
			axis = Vector2.ZERO,
			since = sim.time,
			hill = false,
			wing = Vector2.INF,
			flank = false,
			posts = [], # a river: the infantry's share of each crossing, {k, ids}
			bank = Vector2.INF, # a river: where the archers stand on the bank
			rest = Vector2.INF, # a river: where the holder's riders wait
			cross = { }, # a river: the forcing side's groups that cross, {groups: [{k, ids, d, done}]}
			braced = { }, # spear bands turned to face riders, out of the line (_brace)
		}
	var plan := s.plan
	var stance: String = plan.stance
	var strength := odds(sim, side)
	var river := false # a river between the sides, with a crossing: the river plan (_river)
	if foe_n == 0:
		stance = "charge" # nobody in sight to wait for
	else:
		own_c /= own_n
		foe_c /= foe_n
		river = (
			sim.river.has_area() and not sim.crossings.is_empty()
			and sim.bank_of(own_c) != sim.bank_of(foe_c)
		)
		if river:
			stance = _river_stance(sim, side, plan, melee, strength)
		else:
			stance = _stance(
				sim,
				side,
				plan,
				melee,
				foe_reach > own_reach,
				foe_shots > own_shots,
				strength,
				guns > own_shots * 0.5,
			)
	if stance != plan.stance:
		plan.stance = stance
		plan.since = sim.time
	plan.hero_at = Vector2.INF
	if stance == "charge":
		_charge_all(sim, side)
		_carts(sim, side, plan)
		return
	if river:
		_river(sim, side, plan, own_c, own_reach)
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
	var inf := sim.place_ids(side, "front")
	if not inf.is_empty() and stance != "engage": # his hero waits behind the foot's centre, he does not walk at the foe alone
		plan.hero_at = _centre(sim, inf) - plan.axis * GameData.AI_RANGED_BEHIND
	var shape := "wall" if weak and foe_reach > 0.0 and stance == "hold" else "line"
	var depth := _depth(inf.size(), shape)
	if stance == "advance" and not inf.is_empty():
		var c := _centre(sim, inf)
		var near := _nearest_line(sim, side, c)
		if near.pos.distance_to(c) <= GameData.AI_CHARGE_RANGE + depth:
			plan.stance = "engage"
			plan.since = sim.time
			stance = "engage"
			plan.hero_at = Vector2.INF
		else:
			var from: Vector2 = plan.anchor
			near = _nearest_line(sim, side, from)
			if near.pos.distance_to(from) > GameData.AI_CHARGE_RANGE:
				plan.axis = from.direction_to(near.pos)
				plan.anchor = from + plan.axis * GameData.AI_ADVANCE_STEP
	var axis: Vector2 = plan.axis
	var rear: Vector2 = plan.anchor - axis * (depth + GameData.AI_RANGED_BEHIND)
	if stance == "engage":
		var committed: Array[int] = inf
		var kept: Array[int] = []
		if not plan.get("reserve_out", false):
			kept = _reserve_ids(sim, inf, reserve_share)
		if not kept.is_empty(): # BUG-38: a hard reserve joins when half the line is in contact or after AI_RESERVE_WAIT, not at once
			var touching := 0
			committed = [] as Array[int]
			for id in inf:
				if id in kept:
					continue
				committed.append(id)
				var t := sim.units[id].target
				if t != null and not t.dead:
					var gap: float = sim.units[id].pos.distance_to(t.pos) - sim.units[id].radius - t.radius
					touching += 1 if gap <= GameData.AI_ENGAGED_GAP else 0
			if touching * 2 >= committed.size() or sim.time - plan.since >= GameData.AI_RESERVE_WAIT:
				plan.reserve_out = true
				committed = inf
			else:
				_hold_ids(sim, side, kept, plan.anchor - axis * (depth + GameData.AI_RANGED_BEHIND + GameData.AI_RESERVE_BEHIND), axis)
		_aim(sim, side, committed, LINE)
		_flank(sim, side, plan, inf, shape)
		if not inf.is_empty(): # the ranged keep pace, behind the foremost of the infantry
			var front := plan.anchor as Vector2
			var best := -INF
			for id in inf:
				var d: float = (sim.units[id].pos - plan.anchor).dot(axis)
				if d > best:
					best = d
					front = sim.units[id].pos
			rear = front - axis * GameData.AI_RANGED_BEHIND
		_hold_back(sim, side, rear, axis)
		_carts(sim, side, plan)
		return
	var line := _brace(sim, side, plan, inf)
	var held: Array[int] = []
	var keep := _reserve_ids(sim, line, reserve_share)
	if not keep.is_empty():
		var front: Array[int] = []
		for id in line:
			if id in keep:
				held.append(id)
			else:
				front.append(id)
		line = front
	_hold_ids(sim, side, line, plan.anchor, axis)
	if not held.is_empty(): # hard: a reserve waits AI_RESERVE_BEHIND behind the line until the line engages (_charge_all)
		_hold_ids(sim, side, held, plan.anchor - axis * (depth + GameData.AI_RANGED_BEHIND + GameData.AI_RESERVE_BEHIND), axis)
	for g: String in GameData.class_of_place("front"):
		var ids := sim.group_ids(side, g)
		if sim.shape_of(side, g) != shape and not ids.is_empty():
			sim.set_shape(side, ids, shape)
	_hold_back(sim, side, rear, axis)
	_carts(sim, side, plan)
	_flank(sim, side, plan, inf, shape)


## Phase 8 Part 5 Task 3 (AI_LEVELS.ability_bands): the side's hero uses each ready ability once `bands` or more foe bands are
## within AI_ABILITY_NEAR of it (a war cry is wasted on an empty field). Nothing when the hero is dead or there is none.
static func use_abilities(sim: BattleSim, side: int, bands: int) -> void:
	var h := sim.sides[side].hero
	if h == null or h.dead:
		return
	var near := { }
	for u in sim.units:
		if u.side != side and not u.dead and u.band >= 0 and u.pos.distance_to(h.pos) <= GameData.AI_ABILITY_NEAR:
			near[BattleSim.band_key(u)] = true
	if near.size() < bands:
		return
	var keys: Array = sim.sides[side].abilities if not sim.sides[side].abilities.is_empty() else GameData.UNITS[h.key].get("abilities", [])
	for k in keys.size():
		sim.use_ability(side, k)


## The ids of the front bands held back as a reserve (`share` of them, the last bands by id, at least one, never all): []
## when the share is 0 or there is nothing to split. The line keeps whole bands (phase E: an order moves a regiment).
static func _reserve_ids(sim: BattleSim, line: Array[int], share: float) -> Array[int]:
	if share <= 0.0:
		return []
	var bands: Array[int] = []
	for id in line:
		var b := sim.units[id].band
		if b >= 0 and b not in bands:
			bands.append(b)
	bands.sort()
	var n := roundi(bands.size() * share)
	if n <= 0 or n >= bands.size():
		return []
	var held: Array[int] = []
	for id in line:
		if sim.units[id].band >= bands[bands.size() - n]:
			held.append(id)
	return held


## The foe nearest `p` that is not a rider (a foe's riders wait on its wings for the flank charge and are no reason to
## march at them or to close with the line); a rider only when the foe has nothing else.
static func _nearest_line(sim: BattleSim, side: int, p: Vector2) -> SimUnit:
	var best: SimUnit = null
	var best_d := INF
	var rider: SimUnit = null
	var rider_d := INF
	for u in sim.units:
		if u.dead or u.side == side or u.structure or u.engine:
			continue
		var d := p.distance_squared_to(u.pos)
		if GameData.place_of(u.cls) == "flank":
			if d < rider_d:
				rider = u
				rider_d = d
		elif d < best_d:
			best = u
			best_d = d
	return best if best != null else rider


## The charge stance: every melee regiment attacks a band of the foe's line (_aim); shooters, mages and engines charge as a
## group order does (BattleSim._aim gives each its nearest band; a mage or an engine picks its own marks).
static func _charge_all(sim: BattleSim, side: int) -> void:
	var melee: Array[int] = []
	var rest: Array[int] = []
	var foot := not sim.place_ids(side, "front").is_empty()
	for id in sim.group_ids(side, "all"):
		var u := sim.units[id]
		if foot and not u.volley.is_empty(): # it holds beside the foot (_carts)
			continue
		if u.ranged or u.mage or u.engine:
			rest.append(id)
		else:
			melee.append(id)
	sim.order_units(side, rest, BattleSim.Order.CHARGE)
	_aim(sim, side, melee, LINE)


## Each band of `ids` attacks one foe band (BattleSim.attack), as a person picks a target per regiment. A band keeps a target
## that still stands; the others take, in band id order, the nearest living, unrouted foe band of a troop class at one of
## `places` (any foe band when none of those stands or `places` is empty), a band that k own bands already attack counting
## (1 + AI_TARGET_SHARE x k) times further away: a line meets the foe's line band by band, not all one band. Engines and called troops are no
## target; with none left the bands charge (BattleSim picks).
static func _aim(sim: BattleSim, side: int, ids: Array[int], places: Array) -> void:
	if ids.is_empty():
		return
	var foes := { } # band_key to [centre sum, men, of `places`], in unit id order
	var preferred := false
	for u in sim.units:
		if u.side != side and not u.dead and not u.routed and u.band >= 0 and not u.structure and not u.engine and not u.summoned: # called troops are no regiment to aim at (phase E Task 11)
			var k := BattleSim.band_key(u)
			if not foes.has(k):
				foes[k] = [Vector2.ZERO, 0, places.is_empty() or GameData.place_of(u.cls) in places]
				preferred = preferred or foes[k][2]
			foes[k][0] += u.pos
			foes[k][1] += 1
	if foes.is_empty():
		sim.order_units(side, ids, BattleSim.Order.CHARGE)
		return
	var mine := { } # own band to [centre sum, men, ids]
	for id in ids:
		var b := sim.units[id].band
		if not mine.has(b):
			var none: Array[int] = []
			mine[b] = [Vector2.ZERO, 0, none]
		mine[b][0] += sim.units[id].pos
		mine[b][1] += 1
		mine[b][2].append(id)
	var order: Array = mine.keys()
	order.sort()
	var bands := sim.sides[side].bands
	var taken := { } # foe band_key to own bands attacking it
	var free: Array[int] = []
	for b: int in order:
		if bands[b].order == BattleSim.Order.CHARGE and foes.has(bands[b].target):
			taken[bands[b].target] = taken.get(bands[b].target, 0) + 1
		else:
			free.append(b)
	var focus := bool(knobs(sim, side).get("focus", false))
	var chosen := -1 # focus: the first free band's target, taken by every other
	for b in free:
		var c: Vector2 = mine[b][0] / mine[b][1]
		var best := -1
		if focus and chosen >= 0:
			best = chosen
		else:
			var best_d := INF
			for k: int in foes:
				if preferred and not foes[k][2]:
					continue
				var d: float = c.distance_to(foes[k][0] / foes[k][1]) * (1.0 + GameData.AI_TARGET_SHARE * taken.get(k, 0))
				if d < best_d:
					best = k
					best_d = d
			if focus:
				chosen = best
		sim.attack(side, mine[b][2], best)
		taken[best] = taken.get(best, 0) + 1


## Holding foot bands of `inf` whose troop is braced (`brace`, spears) against foe riders (a band of the flank place that does
## not shoot) within AI_BRACE_RANGE of the band's centre and nearer than any other foe band (a band the foe's foot comes at
## keeps facing it), outside AI_BRACE_TURN of its ordered facing: it holds where it stands, turned to face them (a person's
## hold order with a facing), and stays out of the line (`plan.braced`) until that no longer holds, then rejoins it.
## Returns `inf` without the braced bands' men (the line's HOLD).
## ponytail: the line closes up round a braced band (lay_bands centres the rest); keep its slot if the gap matters.
static func _brace(sim: BattleSim, side: int, plan: Dictionary, inf: Array[int]) -> Array[int]:
	var riders: Array[Vector2] = []
	var others: Array[Vector2] = []
	var sum := { } # foe band_key to [centre sum, men, riders]
	for u in sim.units:
		if u.side != side and not u.dead and not u.routed and u.band >= 0 and not u.structure and not u.engine:
			var k := BattleSim.band_key(u)
			if not sum.has(k):
				sum[k] = [Vector2.ZERO, 0, not u.ranged and GameData.place_of(u.cls) == "flank"]
			sum[k][0] += u.pos
			sum[k][1] += 1
	for k: int in sum:
		(riders if sum[k][2] else others).append(sum[k][0] / sum[k][1])
	var braced: Dictionary = plan.get("braced", { })
	plan.braced = braced
	if riders.is_empty() and braced.is_empty():
		return inf
	var mine := { } # own band to [centre sum, men, ids]
	for id in inf:
		var b := sim.units[id].band
		if not mine.has(b):
			var none: Array[int] = []
			mine[b] = [Vector2.ZERO, 0, none]
		mine[b][0] += sim.units[id].pos
		mine[b][1] += 1
		mine[b][2].append(id)
	var line: Array[int] = []
	for b: int in mine:
		var band: Dictionary = sim.sides[side].bands[b]
		var c: Vector2 = mine[b][0] / mine[b][1]
		var near := Vector2.INF
		if GameData.UNITS[band.key].get("brace", false):
			for r in riders:
				if c.distance_to(r) <= GameData.AI_BRACE_RANGE and c.distance_to(r) < c.distance_to(near):
					near = r
			for o in others:
				if c.distance_to(o) <= c.distance_to(near):
					near = Vector2.INF
					break
		var dir := c.direction_to(near) if near != Vector2.INF else Vector2.ZERO
		var turn: bool = near != Vector2.INF and band.goal_facing.dot(dir) < GameData.AI_BRACE_TURN
		if near == Vector2.INF or not (turn or braced.has(b)):
			braced.erase(b)
			line.append_array(mine[b][2])
			continue
		braced[b] = true
		if turn:
			sim.order_units(side, mine[b][2], BattleSim.Order.HOLD, c, dir)
	line.sort()
	return line


## The next stance of the field plan (see _field). Charge is final: a line that closed does not form again.
static func _stance(
	sim: BattleSim,
	side: int,
	plan: Dictionary,
	melee: int,
	outranged: bool,
	outshot: bool,
	strength: float,
	guns := false,
) -> String:
	if plan.stance == "charge":
		return "charge"
	if _broken(sim, side) or melee == 0 or sim.stalled(GameData.AI_STALL * sim.weather.ai_stall_mult, side):
		return "charge" # a broken foe, no infantry left (riders and shooters alone), or two sides that both wait
	if guns and not outranged and plan.stance == "hold": # muskets need time and a still line: it lets the foe come, also when it is ahead
		return "hold"
	if strength >= GameData.AI_CHARGE_ODDS:
		return "charge" if sim.time >= GameData.AI_FORM_TIME else "advance"
	if plan.stance == "engage":
		return "engage"
	if strength < GameData.AI_HILL_ODDS: # weak: waits for the foe on good ground unless it would only be shot at
		return "advance" if outshot else "hold"
	if knobs(sim, side).get("patient", false) and not outranged:
		return "hold" # hard: at even odds the attacker does not walk into the holder's line, it waits (and shoots) until the stall rule closes
	return "advance" if sim.holder != side or outranged else "hold" # strong: the holder waits, the attacker comes


## True when every foe of `side` is broken: nobody fighting, or a routed share of AI_BROKEN or more.
static func _broken(sim: BattleSim, side: int) -> bool:
	for o in sim.sides:
		if (
			o.index != side and sim.fighting(o.index) > 0
			and sim.routed_share(o.index) < GameData.AI_BROKEN
		):
			return false
	return true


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


## Where `side`'s riders wait to take the foe in the flank (the wing point W): the foes' front centre moved sideways, across
## the line from our side to theirs, by half the foes' infantry width plus AI_FLANK_MARGIN, and far enough out that no foe
## ranged unit reaches it; kept HOLD_MARGIN inside the arena. A wing counts only on free ground (no terrain on it) that our
## line reaches over unblocked ground (no river or wall between).
## Of two free wings the one with fewer foe riders within AI_FLANK_FOE_CAV wins; a tie keeps the wing the riders already
## hold (`plan.wing`), else the lower y. Vector2.INF when neither wing is free.
static func _wing_point(sim: BattleSim, side: int) -> Vector2:
	var own := Vector2.ZERO
	var own_n := 0
	var foe_inf: Array[Vector2] = []
	var foe_all: Array[Vector2] = []
	var foe_rng: Array[SimUnit] = []
	var foe_cav: Array[Vector2] = []
	var reach := 0.0
	for u in sim.units:
		if u.dead or u.routed or u.structure or u.engine:
			continue
		if u.side == side:
			var own_place := GameData.place_of(u.cls)
			if own_place != "" and own_place != "flank":
				own += u.pos
				own_n += 1
			continue
		foe_all.append(u.pos)
		var place := GameData.place_of(u.cls)
		if place == "front":
			foe_inf.append(u.pos)
		elif place == "flank":
			foe_cav.append(u.pos)
		if u.ranged:
			foe_rng.append(u)
			reach = maxf(reach, u.reach)
	if foe_all.is_empty() or own_n == 0:
		return Vector2.INF
	var line := foe_inf if not foe_inf.is_empty() else foe_all
	var mid := Vector2.ZERO
	for p in line:
		mid += p
	mid /= line.size()
	var from := own / own_n
	var axis := from.direction_to(mid) # from our side to theirs
	if axis == Vector2.ZERO:
		axis = Vector2.RIGHT
	var across := axis.orthogonal()
	var front := INF
	var lo := INF
	var hi := -INF
	for p in line:
		front = minf(front, p.dot(axis))
		lo = minf(lo, p.dot(across))
		hi = maxf(hi, p.dot(across))
	var centre := axis * front + across * (lo + hi) * 0.5
	var m := Vector2(GameData.HOLD_MARGIN, GameData.HOLD_MARGIN)
	var plan := sim.sides[side].plan
	var prev: Vector2 = plan.get("wing", Vector2.INF)
	var best := Vector2.INF
	var best_cav := 0
	for sg in [-1.0, 1.0]:
		var out := (hi - lo) * 0.5 + GameData.AI_FLANK_MARGIN
		for f in foe_rng: # no foe archer may reach the wing
			var along := absf((f.pos - centre).dot(axis))
			if along < reach:
				out = maxf(
					out,
					sg * (f.pos - centre).dot(across) + sqrt(reach * reach - along * along),
				)
		var w: Vector2 = (centre + across * sg * out).clamp(
			sim.arena.position + m,
			sim.arena.end - m,
		)
		if sim.terrain_at(w) != "" or (sim.nav != null and not sim.nav.line_clear(from, w)):
			continue # (a river between is no wing either: the riders would cross alone, ahead of the line)
		var shot := false
		for f in foe_rng:
			shot = shot or f.pos.distance_to(w) < reach - 0.5 # a wing squeezed against the edge may still be in reach
		if shot:
			continue
		var cav := 0
		for c in foe_cav:
			cav += 1 if c.distance_to(w) <= GameData.AI_FLANK_FOE_CAV else 0
		var tie := best_cav == cav and best != Vector2.INF
		var better := best == Vector2.INF or cav < best_cav
		if tie: # keep the wing the riders hold (a first choice: the lower y)
			better = prev != Vector2.INF and w.distance_to(prev) < best.distance_to(prev)
			better = better or (prev == Vector2.INF and w.y < best.y)
		if better:
			best = w
			best_cav = cav
	return best


## True when the nearest foe to the riders' centre is within AI_FLANK_CONTACT plus their spread (one scan; a loose bound on
## "a foe within AI_FLANK_CONTACT of some rider", so riders spread out on the march may charge a closing mass a little early): a
## foe that charges the wing first must meet charging riders, not riders standing to be ridden down.
static func _foe_near(sim: BattleSim, side: int, cav: Array[int]) -> bool:
	var c := _centre(sim, cav)
	var spread := 0.0
	for id in cav:
		spread = maxf(spread, sim.units[id].pos.distance_to(c))
	var near := sim.nearest_enemy(side, c)
	return near != null and near.pos.distance_to(c) - spread <= GameData.AI_FLANK_CONTACT


## The riders of `side` in hold, advance or engage (see _field): mounted shooters skirmish (_skirmish); the others wait at the wing point W, facing the foe, until
## AI_FLANK_ENGAGED of the infantry (`inf`) has a foe in contact (then they charge, and keep charging); W is only sent
## again once it has moved AI_FLANK_STEADY. With no free wing they hold behind the line (_wings), in engage they charge.
## `rest` (the river plan): they wait there instead of at a wing point.
static func _flank(
	sim: BattleSim,
	side: int,
	plan: Dictionary,
	inf: Array[int],
	shape: String,
	rest := Vector2.INF,
) -> void:
	var cav := _skirmish(sim, side, sim.place_ids(side, "flank")) # BUG-38: on a river map too
	if cav.is_empty():
		return
	if not plan.flank:
		var touching := 0
		for id in inf:
			var t := sim.units[id].target
			if t != null and not t.dead:
				var gap: float = sim.units[id].pos.distance_to(t.pos) - sim.units[id].radius - t.radius
				touching += 1 if gap <= GameData.AI_ENGAGED_GAP else 0
		var share := float(knobs(sim, side).get("flank_engaged", GameData.AI_FLANK_ENGAGED))
		plan.flank = touching >= share * inf.size() or _foe_near(sim, side, cav)
	if plan.flank: # into the foe's line (its end band, from the wing: a flank), or the foe riders that came at them
		var busy := engaged_riders(sim, side, _centre(sim, cav))
		if busy >= 0: # first the foe riders that fight our men: they stand in the way and turn their flank to us
			sim.attack(side, cav, busy)
		else:
			_aim(sim, side, cav, [] if _foe_near(sim, side, cav) else LINE)
		return
	if rest != Vector2.INF: # a river: no wing across the water, the riders wait where they are told
		_hold_ids(sim, side, cav, rest, plan.axis)
		return
	if not knobs(sim, side).get("flank", true): # easy: no wing point, the riders hold behind the line (they still charge when the foe is on them, above)
		plan.wing = Vector2.INF
		if plan.stance == "engage":
			_aim(sim, side, cav, LINE)
		else:
			_wings(sim, side, plan, cav, inf.size(), shape)
		return
	var w := _wing_point(sim, side)
	if w == Vector2.INF:
		plan.wing = Vector2.INF
		if plan.stance == "engage":
			_aim(sim, side, cav, LINE)
		else:
			_wings(sim, side, plan, cav, inf.size(), shape)
		return
	var prev: Vector2 = plan.wing
	if prev != Vector2.INF and w.distance_to(prev) <= GameData.AI_FLANK_STEADY:
		w = prev
	plan.wing = w
	sim.set_run(side, cav, true) # phase E: bands walk by default; the riders ride round to the wing
	var via := _ride_round(sim, side, _centre(sim, cav), w) # no band rides through another (melee at contact): round it
	var was: Vector2 = plan.get("via", Vector2.INF)
	if via != Vector2.INF:
		if was == Vector2.INF or via.distance_to(was) > GameData.AI_FLANK_STEADY or w != prev:
			sim.move_route(side, cav, PackedVector2Array([via, w]), true)
			plan.via = via
		return
	plan.via = Vector2.INF
	_hold_ids(sim, side, cav, w, w.direction_to(sim.nearest_enemy(side, w).pos))


## Melee at contact (owner 2026-12-22: no band walks through another, so riders cannot ride through foe riders to the foe's
## foot): the band_key of the foe's melee rider band (flank place) with a man fighting one of `side`'s men (AI_ENGAGED_GAP),
## the one nearest `from`; -1 with none. Our riders charge it before the foe's line: it is busy, so their blow lands in its
## flank or rear. The person's flank plan of tests/exit_test_e.gd asks the same.
static func engaged_riders(sim: BattleSim, side: int, from: Vector2) -> int:
	var best := -1
	var best_d := INF
	for u in sim.units:
		if u.side == side or u.dead or u.routed or u.band < 0 or u.ranged or GameData.place_of(u.cls) != "flank":
			continue
		var t := u.target
		if t == null or t.dead or t.side != side or u.pos.distance_to(t.pos) - u.radius - t.radius > GameData.AI_ENGAGED_GAP:
			continue
		var d := u.pos.distance_to(from)
		if d < best_d:
			best_d = d
			best = BattleSim.band_key(u)
	return best


## A waypoint round the foe band nearest the straight way from `from` to `to` when one of its men stands within
## AI_ROUND_CLEAR of that way: its centre moved off the way, on the side the way passes it, by its spread plus
## AI_ROUND_CLEAR (kept HOLD_MARGIN inside the arena); Vector2.INF when the way is clear.
static func _ride_round(sim: BattleSim, side: int, from: Vector2, to: Vector2) -> Vector2:
	var seg := to - from
	var len2 := seg.length_squared()
	if len2 < 1.0:
		return Vector2.INF
	var near := GameData.AI_ROUND_CLEAR
	var hit: SimUnit = null
	for u in sim.units:
		if u.side == side or u.dead or u.routed or u.band < 0 or u.structure:
			continue
		var q := from + seg * clampf((u.pos - from).dot(seg) / len2, 0.0, 1.0)
		var d := u.pos.distance_to(q)
		if d < near:
			near = d
			hit = u
	if hit == null:
		return Vector2.INF
	var c := Vector2.ZERO
	var n := 0
	for u in sim.units:
		if u.side == hit.side and u.band == hit.band and not u.dead and not u.routed:
			c += u.pos
			n += 1
	c /= n
	var spread := 0.0
	for u in sim.units:
		if u.side == hit.side and u.band == hit.band and not u.dead and not u.routed:
			spread = maxf(spread, u.pos.distance_to(c))
	var q := from + seg * clampf((c - from).dot(seg) / len2, 0.0, 1.0)
	var off := c.direction_to(q)
	if off == Vector2.ZERO:
		off = seg.normalized().orthogonal()
	var m := Vector2(GameData.HOLD_MARGIN, GameData.HOLD_MARGIN)
	return (c + off * (spread + GameData.AI_ROUND_CLEAR)).clamp(sim.arena.position + m, sim.arena.end - m)


## Mounted shooters (ranged troops of the flank place: centaurs) do not wait at the wing: they charge from the first second,
## and a shooter's Charge rides until its target is in reach and shoots from there (Ruling 1b: shooting first). Returns
## the other riders of `cav`, for the wing plan.
static func _skirmish(sim: BattleSim, side: int, cav: Array[int]) -> Array[int]:
	var riders: Array[int] = []
	var shooters: Array[int] = []
	for id in cav:
		if sim.units[id].ranged:
			shooters.append(id)
		else:
			riders.append(id)
	if not shooters.is_empty():
		sim.order_units(side, shooters, BattleSim.Order.CHARGE) # a repeat to the same band does nothing
	return riders


## No free wing point: the riders hold as two wings, split by the side of the line they stand on, outside the line's ends
## and AI_WING_BEHIND behind its front.
static func _wings(sim: BattleSim, side: int, plan: Dictionary, cav: Array[int], inf_n: int, shape: String) -> void:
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


## HOLD `ids` at `point` facing `facing`, unless every one of them already holds there (a repeated HOLD would lay the
## bands out again and every unit would re-think, each second).
static func _hold_ids(
	sim: BattleSim,
	side: int,
	ids: Array[int],
	point: Vector2,
	facing: Vector2,
	width := 0,
) -> void:
	if ids.is_empty():
		return
	var m := Vector2(GameData.HOLD_MARGIN, GameData.HOLD_MARGIN)
	var p := point.clamp(sim.arena.position + m, sim.arena.end - m)
	var bands := sim.sides[side].bands
	for id in ids:
		var b: Dictionary = bands[sim.units[id].band]
		if b.order != BattleSim.Order.HOLD or b.point.distance_to(p) > 0.5:
			sim.order_units(side, ids, BattleSim.Order.HOLD, point, facing, width)
			return


## The next stance of the river plan (a river with a crossing between the sides): charge (final), hold or force. A side holds
## when it is the holder or weak (odds < AI_HILL_ODDS), and forces (sticky) otherwise. It charges when the foe is broken, it
## has no infantry, or almost none of its foes died for AI_STALL (BattleSim.stalled), except a strong holder, which waits on its bank for the foe to come.
static func _river_stance(
	sim: BattleSim,
	side: int,
	plan: Dictionary,
	melee: int,
	strength: float,
) -> String:
	if plan.stance == "charge" or _broken(sim, side) or melee == 0:
		return "charge"
	var holds := sim.holder == side or strength < GameData.AI_HILL_ODDS
	var strong_holder := sim.holder == side and strength >= GameData.AI_HILL_ODDS
	var stall: float = (GameData.AI_HOLDER_STALL if strong_holder else GameData.AI_STALL) * sim.weather.ai_stall_mult
	if sim.stalled(stall, side):
		return "charge"
	if plan.stance == "force" or not holds:
		return "force"
	return "hold"


## The river plan, in hold and force (see _river_stance). `b` is the bank the side stands on, -1 west or +1 east, and the
## river lies `toward` it. Holding (and the first AI_COVER_TIME of forcing): the infantry hold a block in front of every crossing
## on dry ground AI_BRIDGE_STANDOFF from its edge, as wide as the crossing, shared by the crossings' widths; the archers stand on
## the bank beside the first crossing, as far back as 0.8 x their reach from the foe (never in the water); the riders wait
## AI_BRIDGE_CAV_BACK behind the infantry and charge as in _flank while a foe stands on their bank (never across the water,
## owner's slower bows 2026-11-21 showed them chasing over). Forcing after the cover time: _river_cross.
static func _river(
	sim: BattleSim,
	side: int,
	plan: Dictionary,
	own_c: Vector2,
	reach: float,
) -> void:
	var b := sim.bank_of(own_c)
	var toward := Vector2(-b, 0.0)
	plan.axis = toward
	var inf := sim.place_ids(side, "front")
	var posts := _posts(sim, plan, b, inf)
	if plan.bank == Vector2.INF:
		_bank_points(sim, side, plan, b, reach)
	if plan.stance == "force" and sim.time - plan.since >= GameData.AI_COVER_TIME:
		_river_cross(sim, side, plan, b, inf)
		return
	var live := { }
	for id in inf:
		live[id] = true
	for p: Dictionary in posts:
		var ids: Array[int] = []
		for id: int in p.ids:
			if live.has(id):
				ids.append(id)
		var gap: Rect2 = sim.crossings[p.k].rect
		_hold_ids(
			sim,
			side,
			ids,
			sim.crossing_mouth(p.k, b, GameData.AI_BRIDGE_STANDOFF),
			toward,
			maxi(1, floori(gap.size.y / GameData.SHAPES.line.file)),
		)
	_hold_back(sim, side, plan.bank, toward)
	if plan.stance == "force": # phase E: bands walk by default; the archers run to the bank to cover the crossing in time
		sim.set_run(side, sim.place_ids(side, "back"), true)
	if _foe_on_bank(sim, side, b):
		_flank(sim, side, plan, inf, "line", plan.rest)
	else: # nobody has come over: the riders never chase across the water, they go back to wait
		plan.flank = false
		var cav := sim.place_ids(side, "flank")
		if not cav.is_empty():
			_hold_ids(sim, side, cav, plan.rest, toward)


## True when a living foe of `side` (not a structure) stands on the dry ground of bank `b` (-1 west, +1 east of the river).
static func _foe_on_bank(sim: BattleSim, side: int, b: int) -> bool:
	for u in sim.units:
		if u.side != side and not u.dead and not u.structure:
			if (u.pos.x < sim.river.position.x) if b < 0 else (u.pos.x > sim.river.end.x):
				return true
	return false


## The infantry's share of each crossing, {k, ids}, made once: the infantry sorted by y and cut into runs as long as the
## crossings are wide (the crossings are sorted by y), so each crossing gets the troops that stand nearest it. A forcing side
## shares it as _force_posts says.
static func _posts(sim: BattleSim, plan: Dictionary, b: int, inf: Array[int]) -> Array:
	var force: bool = plan.stance == "force"
	if not plan.posts.is_empty() and force != plan.get("posts_force", false):
		plan.posts.clear() # BUG-38: the stance went hold -> force, the shares are made again (AI_FORD_SHARE)
	if not plan.posts.is_empty() or inf.is_empty():
		return plan.posts
	plan.posts_force = force
	if force:
		return _force_posts(sim, plan, b, inf)
	var total := 0.0
	for c: Dictionary in sim.crossings:
		total += c.rect.size.y
	var sorted := inf.duplicate()
	sorted.sort_custom(
		func(a: int, b: int) -> bool:
			var ya: float = sim.units[a].pos.y
			var yb: float = sim.units[b].pos.y
			return ya < yb or (ya == yb and a < b),
	)
	var from := 0
	var acc := 0.0
	for k in sim.crossings.size():
		acc += sim.crossings[k].rect.size.y
		var to := sorted.size() if k == sim.crossings.size() - 1 else roundi(
			sorted.size() * acc / total
		)
		plan.posts.append({ k = k, ids = sorted.slice(from, to) })
		from = to
	_whole_bands(sim, plan.posts)
	return plan.posts


## Phase E: an order moves whole regiments, so each band goes wholly to the post ({k, ids}) that drew most of its men (the
## first on a tie); a post may end up with none. ponytail: Task 7 gives the computer its regiment plans.
static func _whole_bands(sim: BattleSim, posts: Array) -> void:
	var count := { } # band to [men per post]
	for i in posts.size():
		for id: int in posts[i].ids:
			var b := sim.units[id].band
			if not count.has(b):
				count[b] = []
				count[b].resize(posts.size())
				count[b].fill(0)
			count[b][i] += 1
	var post_of := { }
	for b: int in count:
		var best := 0
		for i in posts.size():
			if count[b][i] > count[b][best]:
				best = i
		post_of[b] = best
	var all: Array[int] = []
	for p: Dictionary in posts:
		all.append_array(p.ids)
	all.sort()
	for i in posts.size():
		var ids: Array[int] = []
		for id in all:
			if post_of[sim.units[id].band] == i:
				ids.append(id)
		posts[i].ids = ids


## `plan.bank` (the archers' block) and `plan.rest` (the riders), made once. The archers stand 0.8 x `reach` back from the
## foe's nearest line (the far edge of the river while holding), but never nearer the water than AI_BANK_EDGE: a river as wide as
## an archer's reach puts them at the bank. Their y is beside the narrowest crossing's infantry block, on the side with more room
## from the other crossings; the riders stand AI_BRIDGE_CAV_BACK behind the infantry post, level with that crossing.
## ponytail: fixed at the first think; a side whose ranged troops die keeps the spot.
static func _bank_points(sim: BattleSim, side: int, plan: Dictionary, b: int, reach: float) -> void:
	var toward := -float(b)
	var near_x := sim.river.position.x if b < 0 else sim.river.end.x
	var far_x := sim.river.end.x if b < 0 else sim.river.position.x
	var target := far_x
	if plan.stance == "force":
		target = _nearest_line(sim, side, Vector2(near_x, sim.arena.get_center().y)).pos.x
	var x := minf(target * toward - RANGE_FRACTION * reach, near_x * toward - GameData.AI_BANK_EDGE) * toward
	var ref := 0
	for k in sim.crossings.size():
		if sim.crossings[k].rect.size.y < sim.crossings[ref].rect.size.y:
			ref = k
	var gap: Rect2 = sim.crossings[ref].rect
	var n := 0 # the block that stands back
	for g: String in GameData.class_of_place("back"):
		n += sim.group_count(side, g)
	var half_rng := minf(n, Formations.rank_width(n)) * GameData.FORMATION_FILE * 0.5
	var off := gap.size.y * 0.5 + half_rng + 2.0
	var y := gap.get_center().y
	var best := -INF
	for sg in [-1.0, 1.0]:
		var yy: float = gap.get_center().y + sg * off
		if (
			yy - half_rng < sim.arena.position.y + GameData.HOLD_MARGIN
			or yy + half_rng > sim.arena.end.y - GameData.HOLD_MARGIN
		):
			continue
		var room := INF
		for k in sim.crossings.size():
			if k != ref:
				var o: Rect2 = sim.crossings[k].rect
				room = minf(room, absf(yy - o.get_center().y) - o.size.y * 0.5)
		if room > best:
			best = room
			y = yy
	plan.bank = Vector2(x, y)
	var rest_y := gap.get_center().y
	if plan.stance == "force": # the riders will take a ford: they wait level with it
		for c: Dictionary in sim.crossings:
			if c.kind == "ford":
				rest_y = c.rect.get_center().y
				break
	plan.rest = Vector2(
		(near_x * toward - GameData.AI_BRIDGE_STANDOFF - GameData.AI_BRIDGE_CAV_BACK) * toward,
		rest_y,
	)


## Forcing, after the cover time: two groups cross, each by its own crossing. The ford group (the riders and AI_FORD_SHARE of the
## infantry, the ones nearest the ford) takes the ford, the rest of the infantry the bridge. A group HOLDs just past its crossing's
## far end, so it takes that crossing and not the nearest one, and each unit charges once it stands on the far bank. With no ford the
## bridge group is everybody, with no bridge the ford group is. The archers keep their bank until the foremost infantryman stands
## across, then follow him (6 m behind, as in engage).
static func _river_cross(
	sim: BattleSim,
	side: int,
	plan: Dictionary,
	b: int,
	inf: Array[int],
) -> void:
	var toward := Vector2(-b, 0.0)
	var cav := sim.place_ids(side, "flank")
	if plan.cross.is_empty():
		plan.cross = { groups = _cross_groups(sim, plan, cav) }
	var live := { }
	for id in inf:
		live[id] = true
	for id in cav:
		live[id] = true
	for g: Dictionary in plan.cross.groups:
		var going: Array[int] = []
		var over: Array[int] = []
		var wet := { } # phase E: a band (a regiment) is over once most of its men are; band to men across minus not
		for id: int in g.ids:
			if live.has(id) and not g.done.has(id):
				var bd := sim.units[id].band
				wet[bd] = wet.get(bd, 0) + (1 if _across(sim, sim.units[id], b) else -1)
		for id: int in g.ids:
			if live.has(id) and not g.done.has(id):
				if wet[sim.units[id].band] > 0:
					g.done[id] = true
					over.append(id)
				else:
					going.append(id)
		_aim(sim, side, over, LINE)
		_hold_ids(sim, side, going, sim.crossing_mouth(g.k, -b, g.d), toward)
	var point: Vector2 = plan.bank
	var front: SimUnit = null # the foremost infantryman, once across: the archers follow 6 m behind him over dry ground
	for id in inf:
		if front == null or sim.units[id].pos.x * toward.x > front.pos.x * toward.x:
			front = sim.units[id]
	if front != null and _across(sim, front, b):
		var rear := front.pos - toward * GameData.AI_RANGED_BEHIND
		if not sim.river.grow(1.0).has_point(rear):
			point = rear
	_hold_back(sim, side, point, toward)


## The forcing side's posts: the AI_FORD_SHARE of the infantry that stands nearest the ford holds at the ford's mouth, the rest at
## the bridge's (the nearest crossing of each kind). Without a ford (or a bridge) all hold at the one there is.
static func _force_posts(sim: BattleSim, plan: Dictionary, b: int, inf: Array[int]) -> Array:
	var c: Vector2 = _centre(sim, inf)
	var k_ford := -1
	var k_bridge := -1
	for k in sim.crossings.size():
		var near := absf(sim.crossings[k].rect.get_center().y - c.y)
		if sim.crossings[k].kind == "ford":
			if k_ford == -1 or near < absf(sim.crossings[k_ford].rect.get_center().y - c.y):
				k_ford = k
		elif k_bridge == -1 or near < absf(sim.crossings[k_bridge].rect.get_center().y - c.y):
			k_bridge = k
	if k_ford == -1 or k_bridge == -1:
		plan.posts.append({ k = maxi(k_ford, k_bridge), ids = inf })
		return plan.posts
	var mouth := sim.crossing_mouth(k_ford, b, GameData.AI_BRIDGE_STANDOFF)
	var sorted := inf.duplicate()
	sorted.sort_custom(
		func(x: int, y: int) -> bool:
			var dx: float = sim.units[x].pos.distance_squared_to(mouth)
			var dy: float = sim.units[y].pos.distance_squared_to(mouth)
			return dx < dy or (dx == dy and x < y),
	)
	var n := floori(inf.size() * GameData.AI_FORD_SHARE)
	plan.posts.append({ k = k_ford, ids = sorted.slice(0, n) })
	plan.posts.append({ k = k_bridge, ids = sorted.slice(n) })
	_whole_bands(sim, plan.posts)
	return plan.posts


## The groups that cross, made once from the posts: each post's infantry crosses by its own crossing, and the riders join the ford's
## post (the first post when there is no ford). {k (the crossing), ids, d (metres past its far end where the group holds: its depth
## and 3 m), done (the ids already across)}.
static func _cross_groups(sim: BattleSim, plan: Dictionary, cav: Array[int]) -> Array:
	var with_cav := 0
	for i in plan.posts.size():
		if sim.crossings[plan.posts[i].k].kind == "ford":
			with_cav = i
			break
	var out := []
	for i in plan.posts.size():
		var ids: Array[int] = []
		ids.assign(plan.posts[i].ids)
		if i == with_cav:
			ids.append_array(cav)
		if not ids.is_empty():
			out.append(
				{ k = plan.posts[i].k, ids = ids, d = _depth(ids.size(), "line") + 3.0, done = { } }
			)
	return out


## True when `u` stands on the dry bank across the river from bank `b`.
static func _across(sim: BattleSim, u: SimUnit, b: int) -> bool:
	return u.pos.x >= sim.river.end.x if b < 0 else u.pos.x <= sim.river.position.x
