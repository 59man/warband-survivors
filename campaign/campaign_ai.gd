class_name CampaignAI
extends RefCounted
## The computer's campaign turn for any faction (the Humans too): hire troops, march the armies it has, and on
## CampaignData.AI's schedule send a sortie from its biggest garrison.


static func take_turn(c: Campaign, faction: int) -> void:
	recruit(c, faction)
	var ids: Array[int] = []
	for a: Dictionary in c.state.armies:
		if a.faction == faction:
			ids.append(a.id)
	for id in ids:
		var i := c.army_index(id)
		if i < 0:
			continue # lost in a calculated battle earlier this turn
		var a: Dictionary = c.state.armies[i]
		if a.target >= 0:
			c.move_army(id, a.target)
		if not c.state.pending_battle.is_empty():
			return # a person is needed: nothing else may move this turn
		_garrison_if_home(c, id)
	_sortie(c, faction)


## Spends the faction's gold on batches, one city after another, each city cycling through its unlocked troops (the
## first three times, then each other once), until no city can afford any.
static func recruit(c: Campaign, faction: int) -> void:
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
				if c.recruit(ci, keys[n % keys.size()]):
					bought = true
					break


## The troops a city may hire: first entry three times, then every other unlocked entry once.
static func _cycle(c: Campaign, city: int) -> Array[String]:
	var lists: Array = GameData.FACTIONS[c.state.factions[c.state.cities[city].owner].key].recruits
	var keys: Array[String] = []
	for i in mini(c.state.cities[city].buildings.get("barracks", 0), lists.size()):
		keys.append_array(lists[i])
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


## On the schedule, with no army in the field: the owned city with the largest garrison sends all but keep_home of
## every key as a new army at the nearest city it does not own, and it marches at once. It is the turn's last move.
static func _sortie(c: Campaign, faction: int) -> void:
	var t: int = c.state.turn - CampaignData.AI.first_attack_turn
	if t < 0 or t % CampaignData.AI.attack_every != 0 or not c.state.pending_battle.is_empty():
		return
	for a: Dictionary in c.state.armies:
		if a.faction == faction and _in_field(c, a):
			return
	var from := -1
	var most := 0
	for i in c.state.cities.size():
		var n := 0
		for v: int in c.state.cities[i].garrison.values():
			n += v
		if c.state.cities[i].owner == faction and n > most:
			from = i
			most = n
	if from < 0:
		return
	var target := target_city(c, faction, c.state.cities[from].node)
	if target < 0:
		return
	var garrison: Dictionary = c.state.cities[from].garrison
	var units := { }
	for k: String in garrison.keys():
		var sent: int = garrison[k] - roundi(garrison[k] * CampaignData.AI.keep_home)
		if sent > 0:
			units[k] = sent
			garrison[k] -= sent
			if garrison[k] <= 0:
				garrison.erase(k)
	var id := c.add_army(faction, c.state.cities[from].node, units)
	c.move_army(id, c.state.cities[target].node)
