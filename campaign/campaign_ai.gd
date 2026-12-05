class_name CampaignAI
extends RefCounted
## The computer's campaign turn for any faction (the Humans too): build, hire troops, plan and march every army it has
## (_plan: defend a threatened city, else the best target, best_target), and on CampaignData.AI's schedule raise an army
## (Campaign.raise_army, the same price and limit as a person) in its biggest garrison and send it at its best target.
## Every other faction is a foe, computer or person alike. Its plan is the army's `target` (saved; the map shows it).
## Its only advantage is the income pressure from AI.pressure_turn on (Campaign.pressure); otherwise the same gold,
## buildings and battles as a person (it does read the other side's garrison counts, as the town plan shows them too).
## Its economy is `economy`: the building order is by need, read from the data fields of the buildings.


static func take_turn(c: Campaign, faction: int) -> void:
	economy(c, faction)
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
		if c.besieged_city(id) < 0:
			var to := _plan(c, a)
			a.target = to # -1: it holds where it stands (move_army sets it again and clears it on arrival)
			if to >= 0:
				c.move_army(id, to)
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


## Builds and hires with the gold, in this order: the captain's price stays back while an army may still be raised, the
## buildings it needs are started (`build`), the gold for the next one it cannot pay yet is held back, regiments that fit
## into one are merged (`merge_regiments`), the rest hires whole regiments (a regiment is saved for: the gold stays until
## the price is there; Campaign.refill tops the mauled ones up), and what is left above AI.promote_keep promotes the muster
## city's regiments (`promote`).
static func economy(c: Campaign, faction: int) -> void:
	# The captain's price stays locked in the gold for as long as an army may still be raised (limit, barracks): the
	# computer holds a war chest on purpose, so the schedule's due turn always has it.
	var reserve := CampaignData.CAPTAIN_COST if _may_raise(c, faction) else 0
	var saved := build(c, faction, reserve)
	merge_regiments(c, faction)
	recruit(c, faction, reserve + saved)
	var m := muster(c, faction)
	if m >= 0:
		promote(c, faction, m, reserve + saved + CampaignData.AI.promote_keep)


## Where an army that is not besieging goes this turn, planned afresh each turn, -1 to hold where it stands (Ruling 11):
## an own city under threat that it reaches no later than the foe (_defend), else its best target (best_target), else its
## nearest own city (where an army with no hero then joins the garrison, _garrison_if_home).
static func _plan(c: Campaign, a: Dictionary) -> int:
	if c.can_march(a.id) != "":
		return -1
	var to := _defend(c, a)
	if to < 0:
		to = best_target(c, a.faction, a.node, Regiments.counts(a.regiments), a.hero)
	if to < 0:
		to = muster(c, a.faction)
	if to < 0:
		to = _nearest_own_city(c, a.faction, a.node)
	if to < 0:
		return -1
	var node: int = c.state.cities[to].node
	return -1 if node == a.node and c.state.cities[to].owner == a.faction else node


## The city the faction's army (units, hero) at `from_node` should attack, -1 when none: of every city the faction does
## not own (neutral, or any other faction's: the person's is no better a target than a computer's) only those at
## AI.attack_odds or better (sortie_odds) and with no defended foe city on the way (_in_the_way: the march would fight
## that one first, and it is a target of its own), the best by AI.city_value of its size x the odds (up to
## AI.odds_cap) / (1 + road steps) ^ AI.step_power: a weak near city before a far strong one. A tie: the lower index.
static func best_target(
	c: Campaign,
	faction: int,
	from_node: int,
	units: Dictionary,
	hero := "",
) -> int:
	var ai: Dictionary = CampaignData.AI
	var best := -1
	var best_score := 0.0
	for i in c.state.cities.size():
		var ct: Dictionary = c.state.cities[i]
		var way := c.path(from_node, ct.node)
		var steps := way.size() - 1
		if ct.owner == faction or steps < 0 or _in_the_way(c, faction, way):
			continue
		var odds := sortie_odds(c, faction, units, i, hero)
		if odds < ai.attack_odds:
			continue
		var score: float = ai.city_value[ct.size] * minf(odds, ai.odds_cap) / pow(
			1.0 + steps,
			ai.step_power,
		)
		if score > best_score:
			best = i
			best_score = score
	return best


## Whether a march along `way` (Campaign.path) meets a defended city of another faction or a neutral one (a garrison or
## an army of another faction on its node) before its last node: move_army would stop and fight there.
static func _in_the_way(c: Campaign, faction: int, way: Array[int]) -> bool:
	for n in range(1, way.size() - 1):
		var ci := c.state.city_at(way[n])
		if ci < 0 or c.state.cities[ci].owner == faction:
			continue
		if not c.state.cities[ci].garrison_regiments.is_empty():
			return true
		for id in c.state.armies_at(way[n]):
			if c.state.armies[c.army_index(id)].faction != faction:
				return true
	return false


## The faction's threatened city (_threat_steps) with a garrison nearest the army that it reaches no later than the
## threatening foe (it moves first: each needs ceil(steps / ARMY_MOVES) turns), -1 when none. A city with no garrison
## is not held: the troops gather at the muster (an army standing guard in an empty village is no sortie).
static func _defend(c: Campaign, a: Dictionary) -> int:
	var best := -1
	var best_steps := 1 << 30
	for ci in c.state.cities.size():
		if c.state.cities[ci].owner != a.faction or c.state.cities[ci].garrison_regiments.is_empty():
			continue
		var foe := _threat_steps(c, ci, a.faction)
		var steps := c.path(a.node, c.state.cities[ci].node).size() - 1
		if foe < 0 or steps < 0 or steps >= best_steps:
			continue
		if ceili(steps / float(CampaignData.ARMY_MOVES)) <= ceili(
			foe / float(CampaignData.ARMY_MOVES)
		):
			best = ci
			best_steps = steps
	return best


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
		for g: Dictionary in c.state.armies[c.army_index(id)].regiments:
			units[g.key] = units.get(g.key, 0) + g.men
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
			units = _pool(c, inside, Regiments.counts(c.state.cities[ci].garrison_regiments)),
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


## Starts the buildings the faction needs (_wanted, every city that can) when the gold left after it still pays for one
## batch of the cheapest troop and `keep`. A wanted building that waits for a higher keep starts that keep instead (on
## the same terms). Returns the gold to hold back for the first wanted building it could not pay yet (its price and a
## batch), 0 when there is none; once something is saved for, no lower building starts out of that gold. Only what
## `can_build` allows counts (a full city, a highest level), so there is never anything to wait for forever.
static func build(c: Campaign, faction: int, keep := 0) -> int:
	var batch := _cheapest_batch(faction, c)
	var saved := 0
	for key in _wanted(c, faction):
		for ci in c.state.cities.size():
			if c.state.cities[ci].owner != faction or not _needed(c, faction, ci, key):
				continue
			var want: String = key
			if c.can_build(ci, key).begins_with("Needs keep"):
				want = "keep"
			if c.can_build(ci, want) not in ["", "Not enough gold"]:
				continue
			var cost: int = CampaignData \
					.BUILDINGS[want] \
					.levels[c.state.cities[ci].buildings.get(want, 0)] \
					.cost
			if c.state.factions[faction].gold - cost >= batch + keep + saved:
				c.start_build(ci, want)
			elif saved == 0:
				saved = cost + batch
	return saved


## The building keys in order of need, read from the data: those that hire a troop of the faction, then those with an
## `income` list, a `support` list (farms), an `armour` list (smithy), a `gate_hp` list (wall); the farms go before the
## market once the troops weigh `AI.farm_near` of the support (a village has only three places). _needed says per city
## whether one is wanted now.
static func _wanted(c: Campaign, faction: int) -> Array[String]:
	var keys: Array[String] = []
	for tier: Array in GameData.FACTIONS[c.state.factions[faction].key].recruits:
		for k: String in tier:
			var b: String = GameData.UNITS[k].get("recruit", { }).get("building", "")
			if b != "" and b not in keys:
				keys.append(b)
	var fields: Array[String] = ["income", "support", "armour", "gate_hp"]
	if _near_support(c, faction):
		fields = ["support", "income", "armour", "gate_hp"]
	for field: String in fields:
		for key: String in CampaignData.BUILDINGS:
			if CampaignData.BUILDINGS[key].has(field) and key not in keys:
				keys.append(key)
	return keys


## Whether the faction wants (the next level of) building `key` in city `ci` now. A building that hires, and a wall: only
## in the muster city (it hires there and its troops stand there; muster), or anywhere while the faction has no muster
## (no barracks left: it must be able to build one again), a building that hires up to the level its
## troops need. A farm: once the troops weigh `AI.farm_near` of the support, one at a time. A smithy: while its
## armour beats the faction's best (the armour is faction-wide), one at a time. Everything else (market, wall): always.
static func _needed(c: Campaign, faction: int, ci: int, key: String) -> bool:
	var b: Dictionary = CampaignData.BUILDINGS[key]
	var level: int = c.state.cities[ci].buildings.get(key, 0)
	var hired := _hired_level(c, faction, key)
	var m := muster(c, faction)
	if (hired > 0 or b.has("gate_hp")) and m >= 0 and ci != m:
		return false
	if hired > 0:
		return level < hired
	if b.has("support") or b.has("armour"):
		for ct: Dictionary in c.state.cities:
			if ct.owner == faction and ct.building.get("key", "") == key:
				return false
	if b.has("support"):
		return _near_support(c, faction)
	if b.has("armour"):
		return b.armour[mini(level + 1, b.armour.size() - 1)] > c.armour(faction)
	return true


## The faction's troops weigh AI.farm_near of its support or more.
static func _near_support(c: Campaign, faction: int) -> bool:
	return c.feed(faction) >= CampaignData.AI.farm_near * c.support(faction)


## The highest level of building `key` that a troop the faction hires needs, 0 when none does; the barracks at least 2
## when a troop it hires can be promoted.
static func _hired_level(c: Campaign, faction: int, key: String) -> int:
	var level := 0
	for tier: Array in GameData.FACTIONS[c.state.factions[faction].key].recruits:
		for k: String in tier:
			var need: Dictionary = GameData.UNITS[k].get("recruit", { })
			if need.get("building", "") == key:
				level = maxi(level, need.level)
			if key == "barracks" and not GameData.UNITS[k].get("next", []).is_empty():
				level = maxi(level, 2) # the first promotion (Campaign.promote: tier t needs barracks t); level 3 is not chased
	return level


## What one batch of the faction's cheapest basic troop costs: RECRUIT_BATCH men (a small regiment: its whole size), not a
## whole regiment. A whole regiment is 40 to 120 men (up to 1200 gold): held back before every building it would starve
## the buildings for turns, and the gold gathers for a regiment anyway once the wanted buildings stand (phase E Task 15).
static func _cheapest_batch(faction: int, c: Campaign) -> int:
	var cheapest := 1 << 30
	for key: String in GameData.FACTIONS[c.state.factions[faction].key].recruits[0]:
		cheapest = mini(cheapest, GameData.UNITS[key].cost * mini(Regiments.size_of(key), CampaignData.RECRUIT_BATCH))
	return cheapest


## Merges the faction's regiments that fit into one (two of 20 and 30 men of a 60-man troop become 50): in every own
## garrison and every own army, the two smallest of a key while their men together do not pass a full regiment
## (Campaign.merge). A merge that only moves men between two regiments saves nothing (upkeep and refill count men), so it
## does not do those. Returns how many merges happened.
static func merge_regiments(c: Campaign, faction: int) -> int:
	var places: Array = []
	for ct: Dictionary in c.state.cities:
		if ct.owner == faction:
			places.append(ct.garrison_regiments)
	for a: Dictionary in c.state.armies:
		if a.faction == faction:
			places.append(a.regiments)
	var done := 0
	for regs: Array in places:
		var again := true
		while again:
			again = false
			var by_key := { }
			for g: Dictionary in regs:
				var list: Array = by_key.get(g.key, [])
				list.append(g)
				by_key[g.key] = list
			for key: String in by_key:
				var list: Array = by_key[key]
				list.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x.men < y.men or (x.men == y.men and x.id < y.id))
				if list.size() >= 2 and list[0].men + list[1].men <= Regiments.size_of(key) and c.merge(list[1].id, list[0].id):
					done += 1
					again = true
					break
	return done


## Spends the faction's gold down to `keep` on batches, one city after another, each city cycling through its unlocked
## troops (the first three times, then each other once), until no city can afford any. It hires no batch that would put
## the upkeep above CampaignData.AI.upkeep_share of the income.
static func recruit(c: Campaign, faction: int, keep := 0) -> void:
	var next := { } # city -> how many batches it has hired
	var cities: Array = range(c.state.cities.size())
	var m := muster(c, faction)
	for pass_cities: Array in ([[m], cities] if m >= 0 else [cities]):
		_recruit_in(c, faction, keep, pass_cities, next)


## recruit's loop over these cities (indices; those of other owners are skipped).
static func _recruit_in(c: Campaign, faction: int, keep: int, cities: Array, next: Dictionary) -> void:
	var bought := true
	while bought:
		bought = false
		for ci: int in cities:
			if c.state.cities[ci].owner != faction:
				continue
			var keys := _cycle(c, ci)
			for _try in keys.size():
				var n: int = next.get(ci, 0)
				next[ci] = n + 1
				var key := keys[n % keys.size()]
				var price: int = GameData.UNITS[key].cost * Regiments.size_of(key)
				if (
					c.state.factions[faction].gold - price >= keep
					and not _capped(c, faction, ci, key)
					and _affordable_upkeep(c, faction, key) and c.recruit(ci, key)
				):
					bought = true
					break


## Whether the upkeep after one more batch of `key` stays within the share of the income the computer allows itself.
static func _affordable_upkeep(c: Campaign, faction: int, key: String) -> bool:
	var after := c.upkeep(faction, { key: Regiments.size_of(key) })
	return after <= c.income(faction) * CampaignData.AI.upkeep_share


## Whether one more batch of `key` is more than the faction wants: mages (a troop with a spell) stop at AI.mage_share of
## its men, siege troops at AI.rams regiments (one ram, a regiment of sappers) in the city's garrison (Ruling 15).
static func _capped(c: Campaign, faction: int, city: int, key: String) -> bool:
	var u: Dictionary = GameData.UNITS[key]
	if u.has("spell"):
		var all := c.troops(faction)
		var mages := 0
		for k: String in all:
			mages += all[k] if GameData.UNITS[k].has("spell") else 0
		return mages + Regiments.size_of(key) > CampaignData.AI.mage_share * Campaign.men(all)
	if GameData.place_of(u.cls) == "rear": # the siege class
		var held := 0
		for g: Dictionary in c.state.cities[city].garrison_regiments:
			held += g.men if GameData.place_of(GameData.UNITS[g.key].cls) == "rear" else 0
		return held >= CampaignData.AI.rams * Regiments.size_of(key)
	return false


## Promotes regiments of the garrison of `city` (the muster city), one at a time while the faction's gold stays at `keep`
## or above, each into the choice the faction has the fewest men of (its army stays mixed; the first listed on a tie)
## among those the barracks allows. Returns how many troops were promoted.
static func promote(c: Campaign, faction: int, city: int, keep: int) -> int:
	var done := 0
	var again := true
	while again:
		again = false
		for g: Dictionary in c.state.cities[city].garrison_regiments:
			var to := _thinnest(c, faction, city, g.key)
			if to == "" or c.state.factions[faction].gold - g.men * GameData.UNITS[g.key].up < keep:
				continue
			var n: int = g.men
			again = c.promote(city, g.id, to)
			if again:
				done += n
				break # the counts changed: choose afresh
	return done


## The choice of `key`'s `next` that the faction has the fewest men of among those `city`'s barracks allows, "" when none.
static func _thinnest(c: Campaign, faction: int, city: int, key: String) -> String:
	var best := ""
	var fewest := 1 << 30
	var all := c.troops(faction)
	for to: String in GameData.UNITS[key].get("next", []):
		if c.state.cities[city].buildings.get("barracks", 0) >= GameData.UNITS[to].tier and all.get(to, 0) < fewest:
			best = to
			fewest = all.get(to, 0)
	return best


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


## An army with no hero that stands idle in its faction's muster city joins the garrison (its troops go out again with
## the next sortie); one that stays to defend a threatened city (_threat_steps) stays an army, and so does one in any
## other city (a village it has just taken, say: a garrison without barracks never sends a sortie, so the army would be
## stranded there; next turn _plan marches it on to the muster). While the faction has no muster (no barracks) it joins
## any own city, as before.
static func _garrison_if_home(c: Campaign, id: int) -> void:
	var i := c.army_index(id)
	if i < 0:
		return
	var a: Dictionary = c.state.armies[i]
	var city := c.state.city_at(a.node)
	if a.target >= 0 or a.hero != "" or city < 0 or c.state.cities[city].owner != a.faction:
		return
	if _threat_steps(c, city, a.faction) >= 0:
		return
	var m := muster(c, a.faction)
	if m >= 0 and city != m:
		return
	for g: Dictionary in a.regiments.duplicate():
		c.transfer(id, g.id, false)
	c.state.armies.remove_at(i)


## Odds of an army (unit counts, its hero) attacking a city: the strength of the army over that of the city's garrison
## and the armies standing in it, with gate and towers (AutoResolve.side_strength, as Campaign.odds). INF when it has none.
static func sortie_odds(
	c: Campaign,
	faction: int,
	units: Dictionary,
	city: int,
	hero := "",
) -> float:
	var ct: Dictionary = c.state.cities[city]
	var st := BattleSetup.new()
	st.defender = 1
	var held := Regiments.counts(ct.garrison_regiments)
	var held_hero := ""
	for a: Dictionary in c.state.armies:
		if a.node == ct.node and a.faction != faction:
			for g: Dictionary in a.regiments:
				held[g.key] = held.get(g.key, 0) + g.men
			held_hero = held_hero if held_hero != "" else a.hero
	st.sides = [
		{ units = units, hero = hero, smithy = c.armour(faction) },
		{ units = held, hero = held_hero, smithy = c.armour(ct.owner) },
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


## Road steps of the nearest foe army (any other faction) within AI.threat_steps of the city whose odds against it
## (sortie_odds: the city's defence as it stands, armies in it included) are AI.threat_odds or better; -1 when none.
static func _threat_steps(c: Campaign, city: int, faction: int) -> int:
	var nearest := -1
	for a: Dictionary in c.state.armies:
		if a.faction == faction:
			continue
		var steps := c.path(a.node, c.state.cities[city].node).size() - 1
		if steps < 0 or steps > CampaignData.AI.threat_steps or (nearest >= 0 and steps >= nearest):
			continue
		if sortie_odds(c, a.faction, Regiments.counts(a.regiments), city, a.hero) >= CampaignData.AI.threat_odds:
			nearest = steps
	return nearest


## The regiments a sortie from this garrison takes: all but keep_home of every key, in whole regiments: one goes while
## the men of its key left at home stay above keep_home less half that regiment (the home share rounds to the nearest
## regiment, so a key of one regiment goes, as one of four leaves one).
static func _sortie_regiments(garrison: Array) -> Array[Dictionary]:
	var counts := Regiments.counts(garrison)
	var total := counts.duplicate()
	var out: Array[Dictionary] = []
	for g: Dictionary in garrison:
		var home := 0 if GameData.place_of(GameData.UNITS[g.key].cls) == "rear" else roundi(total[g.key] * CampaignData.AI.keep_home) # engines and sappers go with the army
		if counts[g.key] - g.men > home - g.men / 2.0:
			counts[g.key] -= g.men
			out.append(g)
	return out


## An army may still be raised: the faction is under its limit and a city of it could raise one (barracks; gold aside,
## as the price is what `economy` keeps back for it).
static func _may_raise(c: Campaign, faction: int) -> bool:
	var n := 0
	for a: Dictionary in c.state.armies:
		n += 1 if a.faction == faction else 0
	if n >= c.army_limit(faction):
		return false
	for i in c.state.cities.size():
		if c.state.cities[i].owner == faction and c.can_raise_army(i) in ["", "Not enough gold"]:
			return true
	return false


## A sortie is due: it is a turn of the schedule and an army may still be raised (armies already in the field do not
## stop a second one).
static func _sortie_due(c: Campaign, faction: int) -> bool:
	var t: int = c.state.turn - CampaignData.AI.first_attack_turn
	return t >= 0 and t % CampaignData.AI.attack_every == 0


## When a sortie is due: the largest garrison among the faction's cities that may raise an army (Campaign.raise_army),
## hold AI.min_garrison men and are not threatened (_threat_steps) sends all but keep_home of every key as a new army. It
## goes at the best target of those troops (best_target) if there is one, and marches at once. It is the turn's last move.
static func _sortie(c: Campaign, faction: int) -> void:
	if not _sortie_due(c, faction) or not c.state.pending_battle.is_empty():
		return
	var from := -1
	var most: int = CampaignData.AI.min_garrison - 1
	for i in c.state.cities.size():
		var n := Regiments.men(c.state.cities[i].garrison_regiments)
		if (
			c.state.cities[i].owner == faction and n > most
			and (_idle_army(c, i) >= 0 or c.can_raise_army(i) == "") and _threat_steps(c, i, faction) < 0
		):
			from = i
			most = n
	if from < 0:
		return
	var id := _idle_army(c, from)
	var sent := _sortie_regiments(c.state.cities[from].garrison_regiments)
	var units := Regiments.counts(sent)
	var hero := ""
	var all := units.duplicate()
	if id >= 0:
		hero = c.state.armies[c.army_index(id)].hero
		all = _pool(c, [id], units)
	var target := best_target(c, faction, c.state.cities[from].node, all, hero)
	if target < 0:
		return
	if id < 0:
		id = c.raise_army(from)
	if id < 0:
		return # cannot happen: `from` was picked by can_raise_army and nothing was spent since
	for g: Dictionary in sent:
		c.transfer(id, g.id, true)
	c.move_army(id, c.state.cities[target].node)


## An army of the city's owner that stands in the city with no plan (target -1), -1 when none: a sortie fills it
## instead of raising a new one.
static func _idle_army(c: Campaign, city: int) -> int:
	for id in c.state.armies_at(c.state.cities[city].node):
		var a: Dictionary = c.state.armies[c.army_index(id)]
		if a.faction == c.state.cities[city].owner and a.target < 0:
			return id
	return -1


## The faction's muster city, where it gathers its strength: of its cities with barracks (where an army can be raised)
## the one with the largest garrison, the lower index on a tie; -1 when it has none. The computer hires there first
## (recruit) and its idle armies go there (_plan), so its sorties come out of one large garrison (square law: one
## stack of 2n is worth two of n twice over).
static func muster(c: Campaign, faction: int) -> int:
	var best := -1
	var most := -1
	for i in c.state.cities.size():
		var ct: Dictionary = c.state.cities[i]
		if ct.owner == faction and ct.buildings.get("barracks", 0) >= 1 and Regiments.men(ct.garrison_regiments) > most:
			best = i
			most = Regiments.men(ct.garrison_regiments)
	return best
