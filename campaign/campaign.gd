class_name Campaign
extends RefCounted
## The campaign rules on a CampaignState: city actions, map movement, the turn loop, win and loss.
## No drawing. Every faction is played by a person or the computer ("human" / "ai"); nothing here assumes one human.
## Cities, armies and factions are addressed by index (cities, factions) or id (armies: armies_at returns ids).

var state: CampaignState
var rng := RandomNumberGenerator.new() # state kept in state.rng_state; call sync_rng() after drawing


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
			return _battle(a, "field", node, -1, state.armies[army_index(hostile[0])].faction, hostile)
		a.node = node
		a.moves_left -= 1
		if city >= 0 and state.cities[city].owner < 0:
			state.cities[city].owner = a.faction
	if a.node == to_node:
		a.target = -1
	return { }


func _battle(a: Dictionary, kind: String, node: int, city: int, defender: int, defenders: Array[int]) -> Dictionary:
	a.moves_left = 0
	state.pending_battle = {
		kind = kind,
		node = node,
		city = city,
		attacker = a.id,
		defender_faction = defender,
		defender_armies = defenders,
	}
	return state.pending_battle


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
			if not state.factions.any(func(f): return f.alive and f.controller == "human"):
				return { kind = "round", turn = state.turn }
		var f: Dictionary = state.factions[state.current]
		if not f.alive:
			end_turn()
		elif f.controller == "human":
			return { kind = "turn", faction = state.current }
		else:
			_ai_turn(state.current)
			end_turn()
	return { } # unreachable, keeps the parser content


## The computer's turn for a faction. Replaced by CampaignAI.take_turn in task 14.
func _ai_turn(_faction: int) -> void:
	pass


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
		if c.building.is_empty():
			continue
		c.building.turns_left -= 1
		if c.building.turns_left <= 0:
			c.buildings[c.building.key] = c.buildings.get(c.building.key, 0) + 1
			c.building = { }
	for a: Dictionary in state.armies:
		a.moves_left = CampaignData.ARMY_MOVES
		if a.hero == "" and a.hero_back > 0 and state.turn >= a.hero_back:
			a.hero = GameData.FACTIONS[state.factions[a.faction].key].hero
			a.hero_back = 0


## Marks factions without a city dead (their armies go), then looks for a loss (a human faction's home city is
## held by another) or a win (nobody else owns a city). Returns { kind = "over", winner } or { }.
func _check_over() -> Dictionary:
	var owned := { }
	for c: Dictionary in state.cities:
		owned[c.owner] = true
	for i in state.factions.size():
		if state.factions[i].alive and not owned.has(i):
			state.factions[i].alive = false
			state.armies.assign(state.armies.filter(func(a): return a.faction != i))
	for i in state.factions.size():
		var f: Dictionary = state.factions[i]
		var holder: int = state.cities[state.city_at(f.home)].owner
		if f.controller == "human" and holder != i:
			return { kind = "over", winner = holder }
	for i in state.factions.size():
		if owned.has(i) and owned.keys().all(func(k): return k == i or k == -1):
			return { kind = "over", winner = i }
	return { }
