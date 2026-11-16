class_name Campaign
extends RefCounted
## The campaign rules on a CampaignState: city actions, map movement, the turn loop, win and loss.
## No drawing. Every faction is played by a person or the computer ("human" / "ai"); nothing here assumes one human.
## Cities, armies and factions are addressed by index (cities, factions) or id (armies: armies_at returns ids).

var state: CampaignState
var rng := RandomNumberGenerator.new() # state kept in state.rng_state; call sync_rng() after drawing
var recruited := { } # faction -> troops hired in this session (a measure for tests/scripted_campaign.gd, not saved)


static func create(campaign_seed: int) -> Campaign:
	return from_state(CampaignState.create(campaign_seed))


static func from_state(s: CampaignState) -> Campaign:
	var c := Campaign.new()
	c.state = s
	c.rng.seed = s.seed
	c.rng.state = s.rng_state
	return c


func sync_rng() -> void:
	state.rng_state = rng.state


## A fresh number from the campaign's generator, state saved.
func next_seed() -> int:
	var v := rng.randi()
	sync_rng()
	return v

# ---- armies ----


## The index in state.armies of the army with this id, -1 if none.
func army_index(id: int) -> int:
	for i in state.armies.size():
		if state.armies[i].id == id:
			return i
	return -1


## A new army on a node; returns its id.
func add_army(faction: int, node: int, units: Dictionary, hero := "") -> int:
	var id := state.next_army_id
	state.next_army_id += 1
	state.armies.append(
		{
			id = id,
			faction = faction,
			hero = hero,
			hero_back = 0,
			units = units.duplicate(),
			node = node,
			moves_left = CampaignData.ARMY_MOVES,
			target = -1,
		},
	)
	return id

# ---- city actions ----


## "" when the building may be started, else the reason to show.
func can_build(city: int, key: String) -> String:
	var c: Dictionary = state.cities[city]
	if not CampaignData.BUILDINGS.has(key):
		return "Unknown building"
	if not c.building.is_empty():
		return "Already building"
	var levels: Array = CampaignData.BUILDINGS[key].levels
	var next: int = c.buildings.get(key, 0) + 1
	if next > levels.size():
		return "Highest level"
	if key != "keep" and next > c.buildings.get("keep", 0):
		return "Needs keep level %d" % next
	var requires: Dictionary = CampaignData.BUILDINGS[key].get("requires", { })
	for need: String in requires:
		if c.buildings.get(need, 0) < requires[need]:
			return "Needs %s level %d" % [CampaignData.BUILDINGS[need].name, requires[need]]
	if c.owner < 0 or state.factions[c.owner].gold < levels[next - 1].cost:
		return "Not enough gold"
	return ""


func start_build(city: int, key: String) -> bool:
	if can_build(city, key) != "":
		return false
	var c: Dictionary = state.cities[city]
	var step: Dictionary = CampaignData.BUILDINGS[key].levels[c.buildings.get(key, 0)]
	state.factions[c.owner].gold -= step.cost
	c.building = { key = key, turns_left = step.turns }
	return true


## "" when one batch of this troop may be hired here, else the reason.
func can_recruit(city: int, key: String) -> String:
	var c: Dictionary = state.cities[city]
	if c.owner < 0:
		return "Not available here"
	var lists: Array = GameData.FACTIONS[state.factions[c.owner].key].recruits
	for i in lists.size():
		if key in lists[i]:
			if c.buildings.get("barracks", 0) < i + 1:
				return "Needs barracks level %d" % (i + 1)
			if state.factions[c.owner].gold < GameData.UNITS[key].cost * CampaignData.RECRUIT_BATCH:
				return "Not enough gold"
			return ""
	return "Not available here"


func recruit(city: int, key: String) -> bool:
	if can_recruit(city, key) != "":
		return false
	var c: Dictionary = state.cities[city]
	state.factions[c.owner].gold -= GameData.UNITS[key].cost * CampaignData.RECRUIT_BATCH
	_add(c.garrison, key, CampaignData.RECRUIT_BATCH)
	recruited[c.owner] = recruited.get(c.owner, 0) + CampaignData.RECRUIT_BATCH
	return true


## Garrison troops of a type become the next type up, `up` gold each. Returns how many were promoted.
func promote(city: int, key: String, count: int) -> int:
	var c: Dictionary = state.cities[city]
	var next: String = GameData.UNITS[key].get("next", "")
	if c.owner < 0 or next == "" or c.buildings.get("barracks", 0) < CampaignData.PROMOTE_BARRACKS:
		return 0
	var price: int = GameData.UNITS[key].up
	var affordable := floori(state.factions[c.owner].gold / float(price))
	var n := mini(mini(count, c.garrison.get(key, 0)), affordable)
	if n <= 0:
		return 0
	state.factions[c.owner].gold -= n * price
	_add(c.garrison, key, -n)
	_add(c.garrison, next, n)
	return n


## Move troops between an army and the garrison of the city it stands in (its own faction's). Returns how many moved.
func transfer(army: int, key: String, count: int, to_army: bool) -> int:
	var a: Dictionary = state.armies[army_index(army)]
	var city := state.city_at(a.node)
	if city < 0 or state.cities[city].owner != a.faction:
		return 0
	var from: Dictionary = state.cities[city].garrison if to_army else a.units
	var to: Dictionary = a.units if to_army else state.cities[city].garrison
	var n := mini(count, from.get(key, 0))
	if n <= 0:
		return 0
	_add(from, key, -n)
	_add(to, key, n)
	return n


## Adds to a count, dropping the key at zero.
func _add(counts: Dictionary, key: String, n: int) -> void:
	counts[key] = counts.get(key, 0) + n
	if counts[key] <= 0:
		counts.erase(key)

# ---- the map ----


## The nodes joined to this one by a road, lowest index first.
func _neighbours(node: int) -> Array[int]:
	var out: Array[int] = []
	for r: Array in CampaignData.MAP.roads:
		if r[0] == node:
			out.append(r[1])
		elif r[1] == node:
			out.append(r[0])
	out.sort()
	return out


## Fewest road steps from one node to another, both included; ties go to the lower node index. [] if no road.
func path(from_node: int, to_node: int) -> Array[int]:
	var parent := { from_node: -1 }
	var queue: Array[int] = [from_node]
	while not queue.is_empty() and not parent.has(to_node):
		var n: int = queue.pop_front()
		for m in _neighbours(n):
			if not parent.has(m):
				parent[m] = n
				queue.append(m)
	var out: Array[int] = []
	if not parent.has(to_node):
		return out
	var n := to_node
	while n != -1:
		out.push_front(n)
		n = parent[n]
	return out


## Walks an army up to its moves_left steps towards a node. Stops on a hostile army (field battle) or before a
## hostile city (siege); an empty unowned city it enters is taken. Returns { } or the battle, also put in
## state.pending_battle: {kind ("field"|"siege"), node, city (-1 for field), attacker (army id), defender_faction,
## defender_armies (ids)}. An army that has not arrived keeps `target`; arrival clears it.
func move_army(army: int, to_node: int) -> Dictionary:
	var a: Dictionary = state.armies[army_index(army)]
	if not state.pending_battle.is_empty():
		return { }
	var steps := path(a.node, to_node)
	a.target = to_node
	for i in range(1, steps.size()):
		if a.moves_left <= 0:
			break
		var node := steps[i]
		var city := state.city_at(node)
		var hostile: Array[int] = []
		for id in state.armies_at(node):
			if state.armies[army_index(id)].faction != a.faction:
				hostile.append(id)
		if city >= 0 and state.cities[city].owner >= 0 and state.cities[city].owner != a.faction:
			return _battle(a, "siege", node, city, state.cities[city].owner, hostile)
		if not hostile.is_empty():
			a.node = node
			return _battle(
				a,
				"field",
				node,
				-1,
				state.armies[army_index(hostile[0])].faction,
				hostile,
			)
		a.node = node
		a.moves_left -= 1
		if city >= 0 and state.cities[city].owner < 0:
			state.cities[city].owner = a.faction
	if a.node == to_node:
		a.target = -1
	return { }


## Puts the battle in pending_battle; with no human faction in it, it is calculated at once (and nothing is pending).
func _battle(
	a: Dictionary,
	kind: String,
	node: int,
	city: int,
	defender: int,
	defenders: Array[int],
) -> Dictionary:
	a.moves_left = 0
	state.pending_battle = {
		kind = kind,
		node = node,
		city = city,
		attacker = a.id,
		defender_faction = defender,
		defender_armies = defenders,
	}
	if (
		state.factions[a.faction].controller != "human"
		and state.factions[defender].controller != "human"
	):
		auto_resolve()
	return state.pending_battle

# ---- battles: the pending battle into a BattleSetup, a BattleResult back ----

const NO_CAP := 1 << 30 # scale_units cap that never lowers the size


## The pending battle at battle size `size` (lowered so the battle stays at or under `cap` units). Side 0 is the
## attacking army, side 1 the defender: its armies on the node, in a siege also the city's garrison; the hero of the
## first defending army that has one. Counts and a siege's gate hp are the campaign's times the size (apply_result
## maps them back).
func battle_setup(size: float, cap := GameData.MAX_BATTLE_UNITS) -> BattleSetup:
	var st := _base_setup(size, cap)
	st.seed = next_seed()
	var terrain_rng := RandomNumberGenerator.new()
	terrain_rng.seed = st.seed
	st.terrain = BattleSetup.random_terrain(
		terrain_rng,
		st.arena,
		(
			CampaignData.BATTLE_TERRAIN
			if st.kind == "siege"
			else BattleSetup.field_terrain_count(CampaignData.BATTLE_TERRAIN)
		),
		st.sides[0].at,
	)
	if st.kind == "siege":
		st.drop_terrain_near_city()
	return st


## battle_setup without seed and terrain (no draw from the campaign's generator).
func _base_setup(size: float, cap: int) -> BattleSetup:
	var pb := state.pending_battle
	var st := BattleSetup.new()
	for p in _battle_sides():
		var f: Dictionary = state.factions[p.faction]
		var units := { }
		for pool: Dictionary in p.pools:
			for k: String in pool:
				units[k] = units.get(k, 0) + pool[k]
		st.sides.append(
			{
				faction = f.key,
				controller = f.controller,
				hero = p.hero,
				units = units,
				at = Vector2.ZERO,
			}
		)
	st.scale_units(size, cap)
	st.arena = BattleSetup.arena_for(st.total_units(), pb.kind != "siege")
	if pb.kind == "siege":
		var c: Dictionary = state.cities[pb.city]
		var wall: int = c.buildings.get("wall", 0)
		st.add_city(
			CityLayouts.BY_SIZE[c.size],
			1,
			wall,
			c.gate_hp * st.size, # the gate scales with the troops, so it holds as long at every battle size
			CampaignData.BUILDINGS.towers.count[c.buildings.get("towers", 0)],
		)
		if not st.gate.is_empty():
			st.gate.max_hp = CampaignData.BUILDINGS.wall.gate_hp[wall] * st.size
	else:
		st.sides[0].at = Vector2(0.3 * st.arena.size.x, st.arena.size.y / 2.0)
		st.sides[1].at = Vector2(0.7 * st.arena.size.x, st.arena.size.y / 2.0)
	return st


## The two sides of the pending battle as campaign pieces: {faction (index), hero, hero_army (id), armies (ids),
## pools (the unit dictionaries in the state, by reference; a siege defender's garrison is its last pool)}.
func _battle_sides() -> Array[Dictionary]:
	var pb := state.pending_battle
	var att: Dictionary = state.armies[army_index(pb.attacker)]
	var out: Array[Dictionary] = [
		{
			faction = att.faction,
			hero = att.hero,
			hero_army = att.id,
			armies = [att.id],
			pools = [att.units],
		},
		{
			faction = pb.defender_faction,
			hero = "",
			hero_army = -1,
			armies = pb.defender_armies.duplicate(),
			pools = [],
		},
	]
	for id: int in pb.defender_armies:
		var a: Dictionary = state.armies[army_index(id)]
		out[1].pools.append(a.units)
		if out[1].hero == "" and a.hero != "":
			out[1].hero = a.hero
			out[1].hero_army = id
	if pb.kind == "siege":
		out[1].pools.append(state.cities[pb.city].garrison)
	return out


## Hands a battle's result back to the campaign and clears pending_battle. Per side and troop type the survivors
## come back as went_in x shown survivors / shown (shown = the setup's scaled count), clamped to went_in, so they
## never exceed what went in and an all-alive result is exact at any size. A defender's survivors are shared out in
## proportion to what each army and the garrison brought (the last pool, the garrison in a siege, takes the
## rounding remainder). An army with nobody left goes. A fallen hero is out for HERO_OUT_TURNS: he rejoins his army,
## or comes back in a new army at his faction's home city if it is gone. An assault won takes the city: owner changes,
## garrison and defending armies go (their troops count as lost), the attacker moves in. The winner gets LOOT_SHARE
## of the gold value of the loser's losses. Returns {winner_faction (-1 = nobody), lost: [{key: n}, {key: n}],
## city_taken}.
func apply_result(setup: BattleSetup, r: BattleResult) -> Dictionary:
	var pb := state.pending_battle
	var parts := _battle_sides()
	var taken: bool = pb.kind == "siege" and r.winner == 0
	var lost: Array[Dictionary] = [{ }, { }]
	for i in 2:
		var p: Dictionary = parts[i]
		var went := { }
		var brought: Array[Dictionary] = []
		for pool: Dictionary in p.pools:
			brought.append(pool.duplicate())
			for k: String in pool:
				went[k] = went.get(k, 0) + pool[k]
			pool.clear() # in place: these are the state's own dictionaries
		for key: String in went:
			var back := 0
			if not (taken and i == 1):
				var shown: int = maxi(setup.sides[i].units.get(key, 0), 1)
				back = clampi(roundi(went[key] * r.survivors[i].get(key, 0) / float(shown)), 0, went[
						key
					])
			if back < went[key]:
				lost[i][key] = went[key] - back
			var left := back
			for j in p.pools.size():
				var n := (
					left
					if j == p.pools.size() - 1
					else floori(back * brought[j].get(key, 0) / float(went[key]))
				)
				left -= n
				if n > 0:
					p.pools[j][key] = n
		if p.hero != "" and r.losses[i].has(p.hero):
			var a: Dictionary = state.armies[army_index(p.hero_army)]
			a.hero = ""
			a.hero_back = state.turn + CampaignData.HERO_OUT_TURNS
	if pb.kind == "siege" and r.gate_hp >= 0.0: # back from the battle size, like the troops
		var ct: Dictionary = state.cities[pb.city]
		ct.gate_hp = clampf(
			r.gate_hp / setup.size,
			0.0,
			CampaignData.BUILDINGS.wall.gate_hp[ct.buildings.get("wall", 0)],
		)
	if taken:
		state.cities[pb.city].owner = parts[0].faction
		state.armies[army_index(pb.attacker)].node = pb.node
	for i in 2:
		for id: int in parts[i].armies:
			var a: Dictionary = state.armies[army_index(id)]
			if (taken and i == 1) or (a.units.is_empty() and a.hero == ""):
				if a.hero != "" or a.hero_back > 0:
					var back: int = a.hero_back if a.hero_back > 0 else state.turn + CampaignData.HERO_OUT_TURNS
					var hero: String = GameData.FACTIONS[state.factions[a.faction].key].hero
					state.heroes_out.append({ faction = a.faction, hero = hero, back = back })
				state.armies.remove_at(army_index(id))
	var winner_faction: int = parts[r.winner].faction if r.winner >= 0 else -1
	if winner_faction >= 0:
		var value := 0
		for key: String in lost[1 - r.winner]:
			value += lost[1 - r.winner][key] * unit_value(key)
		state.factions[winner_faction].gold += floori(value * CampaignData.LOOT_SHARE)
	state.pending_battle = { }
	return { winner_faction = winner_faction, lost = lost, city_taken = taken }


## Gold a troop is worth: its hire price, or for a promoted type the value of the type below plus the promotion.
static func unit_value(key: String) -> int:
	var u: Dictionary = GameData.UNITS[key]
	if u.has("cost"):
		return u.cost
	for k: String in GameData.UNITS:
		if GameData.UNITS[k].get("next", "") == key:
			return unit_value(k) + GameData.UNITS[k].up
	return 0


## The strength of the person's side over the other's (AutoResolve.side_strength, campaign counts, gate included), a
## ratio of squared (Lanchester) strengths: 4 x the troops is odds 16. The UI offers auto_resolve at AUTO_RESOLVE_ODDS or more. The person's side is the human faction in the battle;
## with two human factions (or none) it is the attacker's. INF when the other side has no strength.
func odds() -> float:
	var st := _base_setup(1.0, NO_CAP)
	var pb := state.pending_battle
	var attacker_faction: int = state.armies[army_index(pb.attacker)].faction
	var human := func(f: int) -> bool:
		return state.factions[f].controller == "human"
	var mine := 1 if human.call(pb.defender_faction) and not human.call(attacker_faction) else 0
	var other := AutoResolve.side_strength(st, 1 - mine)
	return INF if other <= 0.0 else AutoResolve.side_strength(st, mine) / other


## Calculates the pending battle (AutoResolve at size 1, the campaign's generator) and applies it.
func auto_resolve() -> Dictionary:
	var st := battle_setup(1.0, NO_CAP)
	var r := AutoResolve.resolve(st, rng)
	sync_rng()
	return apply_result(st, r)

# ---- the turn loop ----


## The current faction is done.
func end_turn() -> void:
	state.current += 1


## Runs until a person is needed: { kind = "battle", battle }, { kind = "turn", faction }, { kind = "over", winner }.
## With no human faction left to wait for it returns { kind = "round", turn } after each finished round instead.
func advance() -> Dictionary:
	while true:
		if not state.pending_battle.is_empty():
			return { kind = "battle", battle = state.pending_battle }
		var over := _check_over()
		if not over.is_empty():
			return over
		if state.current >= state.factions.size():
			_new_round()
			if not state.factions.any(
				func(f):
					return f.alive and f.controller == "human",
			):
				return { kind = "round", turn = state.turn }
		var f: Dictionary = state.factions[state.current]
		if not f.alive:
			end_turn()
		elif f.controller == "human":
			return { kind = "turn", faction = state.current }
		else:
			CampaignAI.take_turn(self, state.current)
			end_turn()
	return { } # unreachable, keeps the parser content


## Gold a faction earns at the start of each round: every owned city and its market.
func income(faction: int) -> int:
	var gold := 0
	for c: Dictionary in state.cities:
		if c.owner == faction:
			var market: int = c.buildings.get("market", 0)
			gold += CampaignData.CITY_INCOME + CampaignData.BUILDINGS.market.income[market]
	return gold


func _new_round() -> void:
	state.turn += 1
	state.current = 0
	for i in state.factions.size():
		if state.factions[i].alive:
			state.factions[i].gold += income(i)
	for c: Dictionary in state.cities:
		var gate_max: float = CampaignData.BUILDINGS.wall.gate_hp[c.buildings.get("wall", 0)]
		c.gate_hp = minf(c.gate_hp + CampaignData.GATE_REPAIR, gate_max)
		if c.building.is_empty():
			continue
		c.building.turns_left -= 1
		if c.building.turns_left <= 0:
			c.buildings[c.building.key] = c.buildings.get(c.building.key, 0) + 1
			if c.building.key == "wall": # a new gate at the new level's full strength
				c.gate_hp = CampaignData.BUILDINGS.wall.gate_hp[c.buildings.wall]
			c.building = { }
	for a: Dictionary in state.armies:
		a.moves_left = CampaignData.ARMY_MOVES
		if a.hero == "" and a.hero_back > 0 and state.turn >= a.hero_back:
			a.hero = GameData.FACTIONS[state.factions[a.faction].key].hero
			a.hero_back = 0
	for h: Dictionary in state.heroes_out.duplicate():
		if state.turn >= h.back:
			state.heroes_out.erase(h)
			if state.factions[h.faction].alive:
				add_army(h.faction, _rally_node(h.faction), { }, h.hero)


## A fallen hero's way back: his faction's home city, or its first city if another holds the home.
func _rally_node(faction: int) -> int:
	var home: int = state.factions[faction].home
	if state.cities[state.city_at(home)].owner == faction:
		return home
	for c: Dictionary in state.cities:
		if c.owner == faction:
			return c.node
	return home


## Marks factions without a city dead (their armies go), then looks for a loss (a human faction's home city is
## held by another) or a win (nobody else owns a city). Returns { kind = "over", winner } or { }.
func _check_over() -> Dictionary:
	var owned := { }
	for c: Dictionary in state.cities:
		owned[c.owner] = true
	for i in state.factions.size():
		if state.factions[i].alive and not owned.has(i):
			state.factions[i].alive = false
			state.armies.assign(
				state.armies.filter(
					func(a):
						return a.faction != i,
				)
			)
	for i in state.factions.size():
		var f: Dictionary = state.factions[i]
		var holder: int = state.cities[state.city_at(f.home)].owner
		if f.controller == "human" and holder != i:
			return { kind = "over", winner = holder }
	for i in state.factions.size():
		if owned.has(i) and owned.keys().all(
				func(k):
					return k == i or k == -1,
			):
			return { kind = "over", winner = i }
	return { }
