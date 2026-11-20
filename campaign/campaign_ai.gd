class_name CampaignAI
extends RefCounted
## The computer's campaign turn for any faction (the Humans too): build, hire troops, march the armies it has, and on
## CampaignData.AI's schedule raise an army (Campaign.raise_army, the same price and limit as a person) in its biggest
## garrison and send it at the city it has the best odds against. It has no advantages: the same gold, buildings and
## battles as a person (it does read the other side's garrison counts, as the town plan shows them to a person too).


static func take_turn(c: Campaign, faction: int) -> void:
	var keep := CampaignData.CAPTAIN_COST if _sortie_due(c, faction) else 0 # the captain's price is kept from spending
	build(c, faction, keep)
	recruit(c, faction, keep)
	_sally(c, faction)
	if not c.state.pending_battle.is_empty():
		return # a person is needed: nothing else may move this turn
	var ids: Array[int] = []
	for a: Dictionary in c.state.armies:
		if a.faction == faction:
			ids.append(a.id)
	var stormed: Array[int] = [] # cities assaulted this turn
	for id in ids:
		var i := c.army_index(id)
		if i < 0:
			continue # lost in a calculated battle earlier this turn
		var a: Dictionary = c.state.armies[i]
		if a.target >= 0 and c.besieged_city(id) < 0:
			c.move_army(id, a.target)
			if not c.state.pending_battle.is_empty():
				return
		var besieged := c.besieged_city(id) # also an army that has just arrived (a Charger army storms at once)
		if besieged >= 0:
			_besiege(c, id, besieged, stormed)
			if not c.state.pending_battle.is_empty():
				return
			continue
		_garrison_if_home(c, id)
	_sortie(c, faction)


## A besieging army: lifts the siege when the besiegers are worn down, else storms when it can (ladders, or Chargers)
## and the odds are assault_odds or better, else waits (the ladders grow, the city starves, so the odds improve).
static func _besiege(c: Campaign, id: int, city: int, stormed: Array[int]) -> void:
	var s := c.siege_of(city)
	var a: Dictionary = c.state.armies[c.army_index(id)]
	var units := _pool(c, s.armies)
	if Campaign.men(units) < s.get("men", 0) * CampaignData.AI.give_up_share:
		var home := _nearest_own_city(c, a.faction, a.node)
		if home >= 0 and a.moves_left > 0:
			c.move_army(id, c.state.cities[home].node)
		return
	if city in stormed or not c.can_assault(city):
		return
	if sortie_odds(c, a.faction, units, city) >= CampaignData.AI.assault_odds:
		stormed.append(city)
		c.assault(city)


## The units of these armies (and of `base`, a garrison) added up.
static func _pool(c: Campaign, ids: Array, base := { }) -> Dictionary:
	var units := base.duplicate()
	for id: int in ids:
		for k: String in c.state.armies[c.army_index(id)].units:
			units[k] = units.get(k, 0) + c.state.armies[c.army_index(id)].units[k]
	return units


## The hero of the first of these armies that has one, "" if none.
static func _hero(c: Campaign, ids: Array) -> String:
	for id: int in ids:
		if c.state.armies[c.army_index(id)].hero != "":
			return c.state.armies[c.army_index(id)].hero
	return ""


## The nearest city (road steps) the faction owns, -1 if none.
static func _nearest_own_city(c: Campaign, faction: int, from_node: int) -> int:
	var best := -1
	var best_steps := 1 << 30
	for i in c.state.cities.size():
		if c.state.cities[i].owner != faction:
			continue
		var steps := c.path(from_node, c.state.cities[i].node).size()
		if steps > 0 and steps < best_steps:
			best = i
			best_steps = steps
	return best


## A besieged city of the faction sallies when its men in the open field (the garrison and its armies inside) against
## the besiegers have sally_odds or better; otherwise it waits behind the walls.
static func _sally(c: Campaign, faction: int) -> void:
	for ci in c.state.cities.size():
		if c.state.cities[ci].owner != faction or not c.can_sally(ci):
			continue
		if sally_odds(c, faction, ci) >= CampaignData.AI.sally_odds:
			c.sally(ci)
			if not c.state.pending_battle.is_empty():
				return


## Odds of a sally from besieged city `ci` of `faction`: its men in the open field (the garrison and its armies inside)
## over the besiegers, each side with its faction's smithy (AutoResolve.side_strength). INF when the besiegers have none.
static func sally_odds(c: Campaign, faction: int, ci: int) -> float:
	var inside: Array[int] = []
	inside.assign(
		c.state.armies_at(c.state.cities[ci].node).filter(
			func(id: int) -> bool:
				return c.state.armies[c.army_index(id)].faction == faction,
		)
	)
	var siege := c.siege_of(ci)
	var st := BattleSetup.new()
	st.sides = [
		{
			units = _pool(c, inside, c.state.cities[ci].garrison),
			hero = _hero(c, inside),
			smithy = c.armour(faction),
		},
		{
			units = _pool(c, siege.armies),
			hero = _hero(c, siege.armies),
			smithy = c.armour(siege.get("faction", -1)),
		},
	]
	var other := AutoResolve.side_strength(st, 1)
	return INF if other <= 0.0 else AutoResolve.side_strength(st, 0) / other


## Starts buildings in this order of priority (_wanted: barracks, range and stable where the faction hires from them, market, wall; every city that can) when the gold left after
## it still pays for one batch of the cheapest troop and `keep`. Walls come last: they pay off only when attacked. A
## wanted building that waits for a higher keep starts that keep instead (on the same terms).
static func build(c: Campaign, faction: int, keep := 0) -> void:
	var batch := _cheapest_batch(faction, c) + keep
	for key in _wanted(c, faction):
		for ci in c.state.cities.size():
			if c.state.cities[ci].owner != faction:
				continue
			var want: String = key
			if c.can_build(ci, key).begins_with("Needs keep"):
				want = "keep"
			if c.can_build(ci, want) != "":
				continue
			var cost: int = CampaignData \
					.BUILDINGS[want] \
					.levels[c.state.cities[ci].buildings.get(want, 0)] \
					.cost
			if c.state.factions[faction].gold - cost >= batch:
				c.start_build(ci, want)


## Barracks first, then the building of each other class the faction hires (range, stable), then market and wall. A
## minimal rule: Task 14 of phase 4 gives the computer real building logic.
static func _wanted(c: Campaign, faction: int) -> Array[String]:
	var keys: Array[String] = ["barracks"]
	for tier: Array in GameData.FACTIONS[c.state.factions[faction].key].recruits:
		for k: String in tier:
			var b: String = GameData.UNITS[k].recruit.building
			if b not in keys:
				keys.append(b)
	keys.append_array(["market", "wall"])
	return keys


## What one batch of the faction's cheapest basic troop costs.
static func _cheapest_batch(faction: int, c: Campaign) -> int:
	var cheapest := 1 << 30
	for key: String in GameData.FACTIONS[c.state.factions[faction].key].recruits[0]:
		cheapest = mini(cheapest, GameData.UNITS[key].cost)
	return cheapest * CampaignData.RECRUIT_BATCH


## Spends the faction's gold down to `keep` on batches, one city after another, each city cycling through its unlocked
## troops (the first three times, then each other once), until no city can afford any.
static func recruit(c: Campaign, faction: int, keep := 0) -> void:
	var next := { } # city -> how many batches it has hired
	var bought := true
	while bought:
		bought = false
		for ci in c.state.cities.size():
			if c.state.cities[ci].owner != faction:
				continue
			var keys := _cycle(c, ci)
			for _try in keys.size():
				var n: int = next.get(ci, 0)
				next[ci] = n + 1
				var key := keys[n % keys.size()]
				var price: int = GameData.UNITS[key].cost * CampaignData.RECRUIT_BATCH
				if c.state.factions[faction].gold - price >= keep and c.recruit(ci, key):
					bought = true
					break


## The troops a city may hire: first entry three times, then every other unlocked entry once.
static func _cycle(c: Campaign, city: int) -> Array[String]:
	var keys: Array[String] = []
	for tier: Array in GameData.FACTIONS[c.state.factions[c.state.cities[city].owner].key].recruits:
		for k: String in tier:
			if c.can_recruit(city, k) in ["", "Not enough gold"]: # the buildings allow it (gold is checked per batch)
				keys.append(k)
	if not keys.is_empty():
		keys.insert(0, keys[0])
		keys.insert(0, keys[0])
	return keys


## The nearest city (road steps from a node) not owned by the faction; a human faction's city wins a tie, then the
## lower index. -1 if there is none.
static func target_city(c: Campaign, faction: int, from_node: int) -> int:
	var best := -1
	var best_key := Vector2i(1 << 30, 0)
	for i in c.state.cities.size():
		var owner: int = c.state.cities[i].owner
		if owner == faction:
			continue
		var steps := c.path(from_node, c.state.cities[i].node).size()
		if steps == 0:
			continue
		var human: bool = owner >= 0 and c.state.factions[owner].controller == "human"
		var key := Vector2i(steps, 0 if human else 1)
		if key < best_key:
			best_key = key
			best = i
	return best


## An army with no hero that stands idle in a city of its faction joins the garrison.
static func _garrison_if_home(c: Campaign, id: int) -> void:
	var i := c.army_index(id)
	if i < 0:
		return
	var a: Dictionary = c.state.armies[i]
	var city := c.state.city_at(a.node)
	if a.target >= 0 or a.hero != "" or city < 0 or c.state.cities[city].owner != a.faction:
		return
	for k: String in a.units.keys():
		c.transfer(id, k, a.units[k], false)
	c.state.armies.remove_at(i)


static func _in_field(c: Campaign, a: Dictionary) -> bool:
	var city := c.state.city_at(a.node)
	return a.target >= 0 or city < 0 or c.state.cities[city].owner != a.faction


## Odds of an army (unit counts) attacking a city: the strength of the army over that of the city's garrison and the
## armies standing in it, with gate and towers (AutoResolve.side_strength, as Campaign.odds). INF when it has none.
static func sortie_odds(c: Campaign, faction: int, units: Dictionary, city: int) -> float:
	var ct: Dictionary = c.state.cities[city]
	var st := BattleSetup.new()
	st.defender = 1
	var held: Dictionary = ct.garrison.duplicate()
	var hero := ""
	for a: Dictionary in c.state.armies:
		if a.node == ct.node and a.faction != faction:
			for k: String in a.units:
				held[k] = held.get(k, 0) + a.units[k]
			hero = hero if hero != "" else a.hero
	st.sides = [
		{ units = units, smithy = c.armour(faction) },
		{ units = held, hero = hero, smithy = c.armour(ct.owner) },
	]
	var wall: int = ct.buildings.get("wall", 0)
	if wall > 0 and ct.owner >= 0:
		st.gate = { hp = ct.gate_hp }
		st.towers.resize(CampaignData.BUILDINGS.towers.count[ct.buildings.get("towers", 0)])
		st.ladder_spots.resize(CityLayouts.BY_SIZE[ct.size].ladders.size())
		if c.siege_of(city).get("faction", -1) == faction: # already besieging: its ladders count
			st.ladders = c.ladders(city)
	if ct.food <= 0 and not c.siege_of(city).is_empty():
		st.sides[1].hungry = true
	var other := AutoResolve.side_strength(st, 1)
	return INF if other <= 0.0 else AutoResolve.side_strength(st, 0) / other


## An enemy army within threat_steps road steps of the city.
static func _threatened(c: Campaign, city: int, faction: int) -> bool:
	for a: Dictionary in c.state.armies:
		if a.faction != faction:
			var steps := c.path(a.node, c.state.cities[city].node).size() - 1
			if steps >= 0 and steps <= CampaignData.AI.threat_steps:
				return true
	return false


## The units a sortie from this garrison takes: all but keep_home of every key.
static func _sortie_units(garrison: Dictionary) -> Dictionary:
	var units := { }
	for k: String in garrison.keys():
		var sent: int = garrison[k] - roundi(garrison[k] * CampaignData.AI.keep_home)
		if sent > 0:
			units[k] = sent
	return units


## A sortie is due: it is a turn of the schedule, no army of the faction is in the field, it may have one more and a
## city of it could raise it (barracks; gold aside, as the price is what take_turn keeps back for it).
static func _sortie_due(c: Campaign, faction: int) -> bool:
	var t: int = c.state.turn - CampaignData.AI.first_attack_turn
	if t < 0 or t % CampaignData.AI.attack_every != 0:
		return false
	var n := 0
	for a: Dictionary in c.state.armies:
		if a.faction == faction:
			if _in_field(c, a):
				return false
			n += 1
	if n >= c.army_limit(faction):
		return false
	for i in c.state.cities.size():
		if c.state.cities[i].owner == faction and c.can_raise_army(i) in ["", "Not enough gold"]:
			return true
	return false


## When a sortie is due: the largest garrison among the faction's cities that may raise an army (Campaign.raise_army)
## and have no enemy army near sends all but keep_home of every key as a new army at the city it has the best odds
## against (the nearer on a tie, then the lower index), if that is attack_odds or better, and it marches at once. It
## is the turn's last move.
static func _sortie(c: Campaign, faction: int) -> void:
	if not _sortie_due(c, faction) or not c.state.pending_battle.is_empty():
		return
	var from := -1
	var most := 0
	for i in c.state.cities.size():
		var n := Campaign.men(c.state.cities[i].garrison)
		if (
			c.state.cities[i].owner == faction and n > most and c.can_raise_army(i) == ""
			and not _threatened(c, i, faction)
		):
			from = i
			most = n
	if from < 0:
		return
	var units := _sortie_units(c.state.cities[from].garrison)
	var target := -1
	var best := CampaignData.AI.attack_odds
	var best_steps := 0
	for i in c.state.cities.size():
		var steps := c.path(c.state.cities[from].node, c.state.cities[i].node).size()
		if c.state.cities[i].owner == faction or steps == 0:
			continue
		var odds := sortie_odds(c, faction, units, i)
		if odds > best or (odds == best and target >= 0 and steps < best_steps):
			target = i
			best = odds
			best_steps = steps
	if target < 0:
		return
	var id := c.raise_army(from)
	if id < 0:
		return # cannot happen: `from` was picked by can_raise_army and nothing was spent since
	for k: String in units:
		c.transfer(id, k, units[k], true)
	c.move_army(id, c.state.cities[target].node)
