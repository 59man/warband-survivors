class_name Campaign
extends RefCounted
## The campaign rules on a CampaignState: city actions, map movement, the turn loop, win and loss.
## No drawing. Every faction is played by a person or the computer ("human" / "ai"); nothing here assumes one human.
## Cities, armies and factions are addressed by index (cities, factions) or id (armies: armies_at returns ids).

const NO_CELL := Vector2i(-1, -1) # no target
const FORECASTS := 50 # throws of the dice behind forecast()

var state: CampaignState
var grid: MapGrid # the land cells built from state.map (never saved)
var rng := RandomNumberGenerator.new() # state kept in state.rng_state; call sync_rng() after drawing
var stories: Dictionary = GameData.HERO_STORIES # hero type -> its moments (a test may swap it)
var recruited := { } # faction -> troops hired in this session (a measure for tests/scripted_campaign.gd, not saved)
var stats := { sieges = 0, assaults = 0, sallies = 0, starved = 0, fields = 0, deserted = { }, attacks = [] } # sieges begun, assaults, sallies, cities that fell to hunger, field battles queued (sallies too), rounds a faction's troops deserted (faction index to count), attacks on another faction's defended city ({turn, by, on}: a siege begun or a battle at an unwalled city) (same use, not saved)
var _sight: Dictionary = { } # faction -> its in-sight cells (PackedByteArray), the fog cache (Campaign.in_sight)
var _region_ground: Array[String] = [] # the commonest ground of each weather region (_region_grounds)
var _sight_sign: Dictionary = { } # faction -> the viewer cells (PackedInt32Array) the cache was worked out from


static func create(campaign_seed: int) -> Campaign:
	return from_state(CampaignState.create(campaign_seed))


static func from_state(s: CampaignState) -> Campaign:
	var c := Campaign.new()
	c.state = s
	c.grid = MapGrid.of(s.map)
	for city: Dictionary in s.cities: # the map is the authority on where a town stands
		city.cell = c.grid.town_cell(s.map, city.node)
	if s.camps.is_empty() and s.map.has("camps"): # a state built without them (an old save, a hand-made one)
		s.add_camps(s.map)
	c.rng.seed = s.seed
	c.rng.state = s.rng_state
	c.assign_places()
	c._ensure_weather()
	for i in s.factions.size(): # every faction opens the campaign knowing the land round its armies and towns
		c.update_sight(i)
	return c


## A new campaign from a plan (phase 8 Part 1 Task 2): `plan` lists one entry per home the map makes, in home order,
## each {key (a GameData.FACTIONS key), controller ("human"|"ai"|"absent"), hero (a hero type key, "" for the kind's
## first)}. A "human" or "ai" entry becomes a faction in a town (its kind's CampaignData.HOME, with its gold, its bones
## (CampaignData.start_bones), buildings, garrison and one army; the army's champion is the plan's hero when it is a hero
## type of the kind); any other
## controller is an absent faction: no faction, no city, no army, only its home slot is reserved and left empty. The
## map is MapGen.make(seed, size, plan.size()) (its size's range clamps the count) and the campaign's generator starts
## from `seed`; every other city is neutral (owner -1) and its size and garrison grow with its road steps from the
## nearest home (CampaignData.NEUTRAL_GARRISON). Normal difficulty is the computer's today (CampaignData.AI_LEVELS).
static func setup(seed: int, size: String, plan: Array[Dictionary], difficulty: String) -> CampaignState:
	var m := MapGen.make(seed, size, plan.size())
	var s := CampaignState.new()
	s.seed = seed
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	s.rng_state = rng.state
	s.difficulty = difficulty
	s.map = m
	var grid := MapGrid.of(m)
	for i in mini(plan.size(), m.homes.size()):
		var entry: Dictionary = plan[i]
		var controller: String = entry.get("controller", "ai")
		if controller != "human" and controller != "ai":
			continue # absent: no faction, no city, no army; the home slot stays empty
		var key: String = entry.key
		var start: Dictionary = CampaignData.HOME[key]
		var faction := s.factions.size()
		var f := {
			key = key,
			controller = controller,
			gold = start.gold,
			home = m.homes[i],
			alive = true,
			bones = CampaignData.start_bones(key),
			meat = int(start.get("meat", 0)), # the Beasts' second store (phase 8 Part 3 Task 2): taken by raiding and burning
			converts = 0, # the Cult's pool (phase 8 Part 4 Task 1)
			coal = CampaignData.start_coal(key), # the Crown's machines (note 72)
		}
		if entry.has("name"):
			f.merge({ name = entry.name, colour = entry.colour })
		s.factions.append(f)
		if start.get("town", true): # a horde (the Beasts) holds no town: its army alone (phase 8 Part 3)
			s.add_city({ node = f.home, owner = faction, size = "town", buildings = start.buildings, garrison = start.garrison }, grid)
		s.add_army({ faction = faction, node = f.home, units = start.army, hero = entry.get("hero", ""), main = true }, grid)
	var near := { } # neutral city index -> cells to the nearest home
	for node in m.nodes.size():
		if m.nodes[node].city == "" or node in m.homes:
			continue
		var d := 1 << 30
		for h: int in m.homes:
			var way := grid.path(grid.town_cell(m, node), grid.town_cell(m, h))
			if not way.is_empty(): # BUG-39: no way is not a distance of -1
				d = mini(d, way.size() - 1)
		near[node] = d
	var reach: Array = near.values().filter(func(d: int) -> bool: return d < 1 << 30)
	var lo: int = reach.min() if not reach.is_empty() else 0
	var hi: int = reach.max() if not reach.is_empty() else 0 # a town with no way to any home is in the farthest tier
	var sizes := CampaignData.NEUTRAL_GARRISON.keys() # village, town, city: nearest third to the farthest
	for node: int in near: # (cities come first among the nodes, so the order is the map's)
		var tier := sizes.size() - 1 if near[node] >= 1 << 30 else floori(float((near[node] - lo) * sizes.size()) / (hi - lo + 1))
		s.add_city({ node = node, owner = -1, size = sizes[tier], buildings = CampaignData.NEUTRAL_BUILDINGS, garrison = CampaignData.NEUTRAL_GARRISON[sizes[tier]] }, grid)
	s.add_camps(m) # the neutral camps (phase D Part 2 Task 4)
	return s


## A new campaign on a generated map (Ruling 9, 10): MapGen.make(seed, size, count) and one faction per home. The first
## faction is the person's (`kind`, a GameData.FACTIONS key); the others are computer-played. The wrapper around
## Campaign.setup (phase 8 Part 1 Task 2) at difficulty "normal": the person's kind first as "human", the rest as
## Campaign.faction_kinds gives them, "ai", each at its kind's first hero.
static func generated(seed: int, size: String, kind: String, count: int) -> CampaignState:
	var m := MapGen.make(seed, size, count)
	var kinds := faction_kinds(kind, m.homes.size())
	var plan: Array[Dictionary] = []
	for i in kinds.size():
		var entry: Dictionary = kinds[i].duplicate()
		entry.controller = "human" if i == 0 else "ai"
		entry.hero = ""
		plan.append(entry)
	return setup(seed, size, plan, "normal")


## The factions of a generated campaign, `count` of them: {key} for the person's kind first, then each other kind (a kind
## with a full roster is every GameData.campaign_factions() entry); more are rivals {key, name, colour} drawn in turn from every kind's
## `rivals` (the other kinds first, the person's own last), each kind's first rival before any kind's second.
static func faction_kinds(kind: String, count: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = [{ key = kind }]
	var others: Array = GameData.campaign_factions().filter(func(k: String) -> bool: return k != kind)
	for k: String in others:
		out.append({ key = k })
	out.resize(mini(count, out.size()))
	var order := others + [kind]
	for n in 8: # rivals of each kind in turn; it ends when the count is met or the rivals are used up
		for k: String in order:
			var rivals: Array = GameData.FACTIONS[k].rivals
			if out.size() < count and n < rivals.size():
				out.append({ key = k, name = rivals[n].name, colour = rivals[n].colour })
	return out


## The faction's name as the person reads it: a rival's own, else its kind's; "Unclaimed" for no faction (-1).
func faction_name(faction: int) -> String:
	if faction < 0:
		return "Unclaimed"
	var f: Dictionary = state.factions[faction]
	return f.get("name", GameData.FACTIONS[f.key].name)


func faction_colour(faction: int) -> Color:
	if faction < 0:
		return CampaignData.UNOWNED
	var f: Dictionary = state.factions[faction]
	return f.get("colour", GameData.FACTIONS[f.key].colour)


## Whether a person plays the faction (-1, nobody's, is not).
func is_human(faction: int) -> bool:
	return faction >= 0 and state.factions[faction].controller == "human"


## City `city` passes to `faction`: the buildings its new owner's set lacks (a Dead graveyard, a Humans farm) are torn
## down with their places, so no ghost building holds a place (phase 8 Part 2 review).
func _take_city(city: int, faction: int) -> void:
	var c: Dictionary = state.cities[city]
	c.owner = faction
	c.ruin = false # a faction that takes a burned town holds it: it is a town again, ready to rebuild (phase 8 Part 3 Task 2)
	var set := CampaignData.buildings_of(faction_kind(faction))
	for key: String in c.buildings.keys():
		if not set.has(key):
			c.buildings.erase(key)
			c.get("slots", { }).erase(key)
	if not c.building.is_empty() and not set.has(String(c.building.get("key", ""))):
		c.building = { }
	if faction >= 0 and CampaignData.economy(faction_kind(faction)).get("converts", false):
		state.factions[faction].converts = converts_of(faction) + int(CampaignData.CONVERT_TOWN.get(c.size, 0)) # the town's people (phase 8 Part 4 Task 1)


## City `city` passes to `faction`: a horde burns it (it never holds a town), any other faction takes it. The one place a
## town changes hands on an army entering it, in a siege win and in a battle result (phase 8 Part 3 Task 2).
func _claim(city: int, faction: int) -> void:
	var ct: Dictionary = state.cities[city]
	if ct.owner >= 0 and ct.owner != faction:
		_tell(ct.owner, "%s is lost to %s." % [map().nodes[ct.node].city, faction_name(faction)], ct.cell, "skull")
	if is_horde(faction):
		_burn(city, faction)
	else:
		_take_city(city, faction)


## A horde's win over a town: it plunders instead of holding it (design D). The faction takes BURN_SHARE of the town's
## building worth as gold and BURN_MEAT meat; the town is left a neutral ruin (no buildings, no garrison, no gate) that
## any faction (never a horde, which burns again) may take and rebuild. A ruin already burnt yields nothing.
func _burn(city: int, faction: int) -> void:
	var ct: Dictionary = state.cities[city]
	var first: bool = not ct.get("ruin", false)
	if first and faction >= 0:
		var gold := roundi(city_worth(city) * CampaignData.BURN_SHARE)
		var spoils := "%d gold" % gold
		state.factions[faction].gold += gold
		state.factions[faction].burnt = int(state.factions[faction].get("burnt", 0)) + 1
		if CampaignData.economy(faction_kind(faction)).get("meat", false):
			state.factions[faction].meat = meat(faction) + CampaignData.BURN_MEAT
			spoils += " and %d meat" % CampaignData.BURN_MEAT
		_tell(faction, "%s is burnt: %s. A horde holds no town." % [map().nodes[ct.node].city, spoils], ct.cell, "flame")
	ct.owner = -1
	ct.ruin = true
	ct.buildings = { }
	ct.slots = { }
	ct.building = { }
	ct.garrison_regiments.assign([])
	ct.gate_hp = 0.0
	ct.siege = { }


## What a town's buildings are worth: the gold cost of every level built of every standing building (the sum of the level
## costs up to its level). 0 for a town with no buildings (a ruin). A horde takes BURN_SHARE of this when it burns the
## town (Campaign._burn), phase 8 Part 3 Task 2.
func city_worth(city: int) -> int:
	var ct: Dictionary = state.cities[city]
	var set := CampaignData.buildings_of(kind_of(city))
	var worth := 0
	for key: String in ct.buildings:
		if not set.has(key):
			continue
		var levels: Array = set[key].levels
		for i in mini(int(ct.buildings[key]), levels.size()):
			worth += int(levels[i].cost)
	return worth


## The faction kind of the city's owner: the key its building set and economy come from ("" for a town nobody holds,
## which uses the base set). Phase 8 Part 1.
func kind_of(city: int) -> String:
	return faction_kind(state.cities[city].owner)


## The kind of a faction: the key its building set and economy come from ("" for no faction, -1).
func faction_kind(faction: int) -> String:
	return state.factions[faction].key if faction >= 0 else ""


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


## A new army on a map node's cell with `units` (unit key to men) cut into new regiments; returns its id. Its hero is
## `type` (a hero type key; "" the faction's first) named `name` ("" a captain's name from CAPTAIN_NAMES), and it may
## march this turn.
func add_army(faction: int, node: int, units: Dictionary, type := "", name := "") -> int:
	var id := state.next_army_id
	state.add_army({ faction = faction, cell = node_cell(node), units = units, hero = type, name = name })
	state.armies[army_index(id)].points = army_points(state.armies[army_index(id)])
	return id


## How many armies a faction may have before it can raise no more: 1 + the cities it holds.
func army_limit(faction: int) -> int:
	return 1 + state.cities.filter(
		func(ct: Dictionary) -> bool:
			return ct.owner == faction,
	).size()


## "" when the city's owner may raise an army here, else the reason to show.
func can_raise_army(city: int) -> String:
	var owner: int = state.cities[city].owner
	if owner < 0:
		return "Not available here"
	var kind := kind_of(city)
	var promotes := CampaignData.promotes_key(kind)
	if promotes == "" or state.cities[city].buildings.get(promotes, 0) < 1:
		return "Needs %s level 1" % String(CampaignData.building(kind, promotes).name).to_lower()
	var limit := army_limit(owner)
	var have := state.armies.filter(
		func(a: Dictionary) -> bool:
			return a.faction == owner,
	).size()
	if have >= limit:
		return "At most %d armies (1 + cities held)" % limit
	if state.factions[owner].gold < CampaignData.CAPTAIN_COST:
		return "Not enough gold"
	return ""


## The city's owner pays CAPTAIN_COST for a new army on the city's node: its hero is `type` (a hero type of the faction;
## "" the first of Campaign.hire_offer), named from CAPTAIN_NAMES, with no troops (they move in from the garrison).
## Returns its id, -1 when not allowed (can_raise_army says why) or when `type` is no hero of the faction.
func raise_army(city: int, type := "") -> int:
	if can_raise_army(city) != "":
		return -1
	var owner: int = state.cities[city].owner
	var key: String = state.factions[owner].key
	var heroes: Array = GameData.FACTIONS[key].heroes if GameData.FACTIONS.has(key) else []
	var hero := type # BUG-39: an explicit type rolls no offer (hire_offer draws the rng)
	if hero == "":
		var offer := hire_offer(city)
		hero = offer[0] if not offer.is_empty() else ""
	if hero != "" and not hero in heroes:
		return -1
	state.factions[owner].gold -= CampaignData.CAPTAIN_COST
	var names: Array = CampaignData.CAPTAIN_NAMES.get(key, [])
	var taken := state.armies.map(
		func(a: Dictionary) -> String:
			return String(a.get("champion", { }).get("name", "")) if a.faction == owner else "",
	)
	var name := "" # a faction with no names is called by its faction (army_name)
	if not names.is_empty():
		name = names[state.next_army_id % names.size()]
		for n: String in names:
			if not n in taken:
				name = n
				break
	return add_army(owner, state.cities[city].node, { }, hero, name)


## The hero types the city's owner may raise this turn: up to CampaignData.HERO_HIRE of its faction's `heroes` (all of
## them when it has no more), drawn with the campaign's generator once per city per turn and kept on the city, so
## reopening the screen shows the same offer. Empty for a city nobody holds.
func hire_offer(city: int) -> Array[String]:
	var ct: Dictionary = state.cities[city]
	var out: Array[String] = []
	if ct.owner < 0:
		return out
	var offer: Dictionary = ct.get("hire_offer", { })
	if offer.get("turn", -1) != state.turn or offer.get("owner", -2) != ct.owner:
		var key: String = state.factions[ct.owner].key
		var heroes: Array = GameData.FACTIONS[key].heroes if GameData.FACTIONS.has(key) else []
		offer = { turn = state.turn, owner = ct.owner, types = _draw_hire(heroes) }
		ct.hire_offer = offer
	out.assign(offer.types)
	return out


## Up to CampaignData.HERO_HIRE of `types` in a random order, drawn with the campaign's generator (deterministic from the
## campaign's seed; every type when the faction has no more).
func _draw_hire(types: Array) -> Array[String]:
	var pool: Array[String] = []
	for t: String in types:
		pool.append(t)
	var out: Array[String] = []
	for _i in mini(CampaignData.HERO_HIRE, pool.size()):
		var at := rng.randi_range(0, pool.size() - 1)
		out.append(pool[at])
		pool.remove_at(at)
	sync_rng()
	return out


## Dismisses the hero of army `army` (his level, skills and gear are lost with him): the whole army goes, so it must have
## no troops. False for an army that still has troops (every army keeps its hero) or that is not there.
func dismiss_hero(army: int) -> bool:
	var i := army_index(army)
	if i < 0 or not state.armies[i].regiments.is_empty():
		return false
	if bool(state.armies[i].get("champion", { }).get("main", false)): # the faction's main hero stays
		return false
	state.armies.remove_at(i)
	return true


## A beaten hero's way home (called where a hero's army is wiped out): his army becomes a troop-less one on the nearest
## own town that is not under siege (his level, xp and skills kept), and his gear is stripped off and returned for the
## winner to take. With no such town the army is removed (the main hero stays where he fell) and only its gear comes back.
## Returns the stripped gear.
func hero_escape(army: int) -> Array[String]:
	var i := army_index(army)
	var gear: Array[String] = []
	if i < 0:
		return gear
	var a: Dictionary = state.armies[i]
	var rec: Dictionary = a.get("champion", { })
	if rec.is_empty():
		state.armies.remove_at(i)
		return gear
	for item: String in rec.gear.values():
		gear.append(item)
	rec.gear = { }
	# BUG-39: his pack stays with him: only what he wore is taken (a hero who dies takes the pack with him)
	a.regiments.clear()
	# a hero already wounded was out of the fight: no second death roll, he only goes home again
	if int(rec.get("wounded", 0)) == 0 and _dies(rec):
		state.armies.remove_at(i)
		return gear
	var city := _nearest_own_town(a.faction, a.cell)
	if city < 0 and not bool(rec.get("main", false)):
		state.armies.remove_at(i)
		return gear
	if city >= 0:
		a.cell = state.cities[city].cell
	else: # the main hero with no town to go to (a horde, every town besieged, the last town taken) stays near where he fell
		a.cell = _free_cell_near(a.cell, a.faction)
	a.points = 0.0
	a.target = NO_CELL
	a.target_army = -1
	rec.wounded = CampaignData.HERO_WOUND_TURNS
	rec.wound_turn = state.turn # the turn he was hurt counts as counted down (see _wound_step)
	return gear


## Whether a beaten hero dies instead of going home wounded: the main hero and a deathless hero
## never die, else the campaign's generator rolls HERO_DEATH_CHANCE (the same seed gives the same roll).
func _dies(rec: Dictionary) -> bool:
	if bool(rec.get("main", false)):
		return false
	if bool(Heroes.effect(rec).get("deathless", 0)):
		return false
	var roll := rng.randf()
	sync_rng() # the roll is part of the saved state
	return roll < CampaignData.HERO_DEATH_CHANCE


## The index of the nearest city of `faction` that is not under siege, -1 when it holds none (a hero with no such town is
## lost). Chebyshev distance between cells, ties to the lower index.
func _nearest_own_town(faction: int, cell: Vector2i) -> int:
	_sync_sieges()
	var best := -1
	var best_d := 1 << 30
	for i in state.cities.size():
		var ct: Dictionary = state.cities[i]
		if ct.owner != faction or not ct.siege.is_empty():
			continue
		var d := _cheb(cell, ct.cell)
		if d < best_d:
			best_d = d
			best = i
	return best


## The movement points an army has each turn: CampaignData.ARMY_POINTS plus its champion's `points` effect.
func army_points(a: Dictionary) -> float:
	var n: float = CampaignData.ARMY_POINTS
	if not a.get("champion", { }).is_empty():
		n += float(Heroes.effect(a.champion).get("points", 0.0))
	return n * 0.5 if short_of_coal(a.faction) and _burn_of(a) > 0 else n


## The coal a coal faction (the Crown, note 72) has in store; 0 for any other.
func coal(faction: int) -> int:
	return int(state.factions[faction].get("coal", 0)) if faction >= 0 else 0


## The coal its mines give a coal faction each round.
func coal_income(faction: int) -> int:
	var kind := faction_kind(faction)
	if not CampaignData.economy(kind).get("coal", false):
		return 0
	var n := 0
	for c: Dictionary in state.cities:
		if c.owner == faction:
			n += int(CampaignData.building(kind, "coal_mine").coal_income[c.buildings.get("coal_mine", 0)])
	return n


## The coal the machines of army `a` burn in a turn on the march.
static func _burn_of(a: Dictionary) -> int:
	var n := 0
	for g: Dictionary in a.regiments:
		n += int(GameData.UNITS[g.key].get("burn", 0)) * int(g.men)
	return n


## What all machines in the faction's armies burn if every one of them marches: with less in store they march at half speed (army_points).
func coal_need(faction: int) -> int:
	var n := 0
	for a: Dictionary in state.armies:
		if a.faction == faction:
			n += _burn_of(a)
	return n


func short_of_coal(faction: int) -> bool:
	return faction >= 0 and CampaignData.economy(faction_kind(faction)).get("coal", false) and coal(faction) < coal_need(faction)


## The coal `men` machines of `key` cost: 0 for troops, and for a faction that has no coal rule.
func coal_price(faction: int, key: String, men: int) -> int:
	return int(GameData.UNITS[key].get("coal", 0)) * men if CampaignData.economy(faction_kind(faction)).get("coal", false) else 0


## A round's coal: what the armies that marched have burnt, then what the mines give.
func _coal_round(faction: int) -> void:
	if not CampaignData.economy(faction_kind(faction)).get("coal", false):
		return
	var burnt := 0
	for a: Dictionary in state.armies:
		if a.faction == faction and a.points < army_points(a):
			burnt += _burn_of(a)
	state.factions[faction].coal = maxi(coal(faction) - burnt, 0) + coal_income(faction)


## The cells an army's champion adds to its sight (the `sight` effect), 0 without a hero.
func army_sight(a: Dictionary) -> float:
	if a.get("champion", { }).is_empty():
		return 0.0
	return float(Heroes.effect(a.champion).get("sight", 0.0))


## Gold army `a`'s hero adds to (or saves from) its faction's upkeep: a hero with no troops pays HERO_UPKEEP, and the
## `upkeep` effect takes that share off the army's own troops' upkeep.
func hero_upkeep(a: Dictionary) -> float:
	var rec: Dictionary = a.get("champion", { })
	if rec.is_empty():
		return 0.0
	var cut := float(Heroes.effect(rec).get("upkeep", 0.0))
	if a.regiments.is_empty():
		return CampaignData.HERO_UPKEEP * (1.0 - cut)
	var counts := Regiments.counts(a.regiments)
	var share := 0.0
	for k: String in counts:
		share += ceili(counts[k] / 10.0) * float(GameData.UNITS[k].get("upkeep", 0.0))
	return -share * cut


## "" when the army may march, else the reason. Every army has a hero, so an army with no troops still marches (a lone
## hero crosses the land); a wounded hero cannot march until his count reaches 0.
func can_march(id: int) -> String:
	var i := army_index(id)
	if i < 0:
		return "No such army"
	var rec: Dictionary = state.armies[i].get("champion", { })
	if not rec.is_empty() and int(rec.get("wounded", 0)) > 0:
		return "His hero is wounded"
	return ""


## What an army is called: its hero's name, else its faction's army.
func army_name(id: int) -> String:
	var a: Dictionary = state.armies[army_index(id)]
	var name: String = String(a.get("champion", { }).get("name", ""))
	if name != "":
		return name
	return "%s army" % faction_name(a.faction)

# ---- city actions ----


## "" when the building may be started, else the reason to show.
func can_build(city: int, key: String) -> String:
	var c: Dictionary = state.cities[city]
	var kind := kind_of(city)
	var set := CampaignData.buildings_of(kind)
	if not set.has(key):
		return "Unknown building"
	if not c.building.is_empty():
		return "Already building"
	var levels: Array = set[key].levels
	var next: int = c.buildings.get(key, 0) + 1
	if next > levels.size():
		return "Highest level"
	if key != "keep" and next > c.buildings.get("keep", 0):
		return "Needs keep level %d" % next
	var requires: Dictionary = set[key].get("requires", { })
	for need: String in requires:
		if c.buildings.get(need, 0) < requires[need]:
			return "Needs %s level %d" % [CampaignData.building(kind, need).name, requires[need]]
	if next == 1 and CampaignData.needs_place(key, kind) and free_places(city) <= 0:
		return "No free place"
	if c.owner < 0 or state.factions[c.owner].gold < levels[next - 1].cost:
		return "Not enough gold"
	return ""


## How many of the city's building places hold no building. A city with more buildings than places (an old save) has 0.
func free_places(city: int) -> int:
	var kind := kind_of(city)
	var built := 0
	for key: String in CampaignData.buildings_of(kind):
		if CampaignData.needs_place(key, kind) and state.cities[city].buildings.get(key, 0) > 0:
			built += 1
	return maxi(0, CityLayouts.BY_SIZE[state.cities[city].size].places.size() - built)


## The index in CityLayouts places of the place building `key` stands on, -1 when it is not built, has no place (a city
## with more buildings than places: an old save keeps the building) or its slot is past the layout. Read only: slots are
## filled by assign_places (a new campaign, a loaded one, a finished build).
func place_of(city: int, key: String) -> int:
	var c: Dictionary = state.cities[city]
	var i: int = c.get("slots", { }).get(key, -1)
	return i if i < CityLayouts.BY_SIZE[c.size].places.size() else -1


## The buildings of the city that stand on a place, building key to place index: what the siege battle draws and blocks.
func standing_in(city: int) -> Dictionary:
	var kind := kind_of(city)
	var out := { }
	for key: String in CampaignData.buildings_of(kind):
		if CampaignData.needs_place(key, kind) and state.cities[city].buildings.get(key, 0) > 0 and place_of(city, key) >= 0:
			out[key] = place_of(city, key)
	return out


## Gives every built building that needs a place the first free place of its city and keeps it there, so nothing moves
## when another one is built. A slot of a building that is not built, past the city's places or already taken is dropped.
## Called for every city by from_state and by a finished build; a test that sets `buildings` calls it too.
func assign_places() -> void:
	for c: Dictionary in state.cities:
		var slots: Dictionary = c.get_or_add("slots", { }) # saves before version 5 have none
		var kind: String = state.factions[c.owner].key if c.owner >= 0 else ""
		var n: int = CityLayouts.BY_SIZE[c.size].places.size()
		var taken := []
		for key: String in slots.keys():
			if c.buildings.get(key, 0) <= 0 or slots[key] < 0 or slots[key] >= n or slots[key] in taken:
				slots.erase(key)
			else:
				taken.append(slots[key])
		for key: String in CampaignData.buildings_of(kind):
			if not CampaignData.needs_place(key, kind) or c.buildings.get(key, 0) <= 0 or slots.has(key):
				continue
			for i in n:
				if not i in taken:
					slots[key] = i
					taken.append(i)
					break


func start_build(city: int, key: String) -> bool:
	if can_build(city, key) != "":
		return false
	var c: Dictionary = state.cities[city]
	var step: Dictionary = CampaignData.building(kind_of(city), key).levels[c.buildings.get(key, 0)]
	state.factions[c.owner].gold -= step.cost
	c.building = { key = key, turns_left = step.turns }
	return true


## Troops the quick battle's army builder buys at once: the unit block's `batch` (mages 2, engines 1), else
## CampaignData.RECRUIT_BATCH. The campaign hires whole regiments (recruit). ponytail: Task 16 makes the builder buy
## regiments too, then this goes.
static func batch(key: String) -> int:
	return GameData.UNITS[key].get("batch", CampaignData.RECRUIT_BATCH)


## "" when the city hires this troop (its faction recruits it and a standing building is level enough), else the reason;
## the gold is checked by can_recruit and paid per man by refill.
func _hires(city: int, key: String) -> String:
	var c: Dictionary = state.cities[city]
	if c.owner < 0:
		return "Not available here"
	return _hires_in(faction_kind(c.owner), c.buildings, key)


## "" when a faction of `kind` whose `buildings` stand may hire `key` (the faction's recruits list holds it and the
## building it needs is level enough), else the reason. Shared by a town (can_recruit) and a horde's camp (can_recruit_camp).
func _hires_in(kind: String, buildings: Dictionary, key: String) -> String:
	var hired := false
	for tier: Array in GameData.FACTIONS[kind].recruits:
		hired = hired or key in tier
	var need: Dictionary = GameData.UNITS[key].get("recruit", { })
	if not hired or need.is_empty():
		return "Not available here"
	if int(buildings.get(need.building, 0)) < need.level:
		return "Needs %s level %d" % [
			String(CampaignData.building(kind, need.building).name).to_lower(),
			need.level,
		]
	return ""


## "" when one regiment of this troop may be hired here, else the reason: the buildings, then a bones faction's bones
## (its `bones` a man x the regiment, Campaign.bone_price) and its `binding` cap (its `bound` men plus the new ones), then
## the gold. `men`: that many of them, 0 the full regiment.
func can_recruit(city: int, key: String, men := 0) -> String:
	var why := _hires(city, key)
	if why != "":
		return why
	var c: Dictionary = state.cities[city]
	var n := men if men > 0 else Regiments.size_of(key)
	var eco := CampaignData.economy(faction_kind(c.owner))
	if eco.get("bones", false):
		if bones(c.owner) < bone_price(key, n):
			return "Not enough bones"
		if eco.get("binding", false) and bound(c.owner) + n > binding(c.owner):
			return "Binding full"
	if coal(c.owner) < coal_price(c.owner, key, n):
		return "Not enough coal"
	if state.factions[c.owner].gold < GameData.UNITS[key].cost * n:
		return "Not enough gold"
	return ""


## The men a click on `key` hires: a full regiment, or as many tens (CampaignData.HIRE_STEP) as the owner can pay now, so
## that a small purse buys something too (playtest A, 2026-12); the refill completes it. 0: not even ten.
func hire_men(city: int, key: String) -> int:
	return _most_men(key, func(n: int) -> bool: return can_recruit(city, key, n) == "")


## As hire_men, for a camp.
func hire_men_camp(army: int, key: String) -> int:
	return _most_men(key, func(n: int) -> bool: return can_recruit_camp(army, key, n) == "")


static func _most_men(key: String, may: Callable) -> int:
	var n := Regiments.size_of(key)
	while n > 0 and not may.call(n):
		@warning_ignore("integer_division")
		n = (n - 1) / CampaignData.HIRE_STEP * CampaignData.HIRE_STEP
	return n


## Hires a regiment of `key` into the city's garrison at the hire price a man (a bones faction pays its `bones` a man as
## well): a full one, or `men` of it.
func recruit(city: int, key: String, men := 0) -> bool:
	if can_recruit(city, key, men) != "":
		return false
	var c: Dictionary = state.cities[city]
	var n := men if men > 0 else Regiments.size_of(key)
	state.factions[c.owner].gold -= GameData.UNITS[key].cost * n
	if CampaignData.economy(faction_kind(c.owner)).get("bones", false):
		state.factions[c.owner].bones = bones(c.owner) - bone_price(key, n)
	state.factions[c.owner].coal = coal(c.owner) - coal_price(c.owner, key, n)
	c.garrison_regiments.append_array(state.new_regiments({ key: n }))
	recruited[c.owner] = recruited.get(c.owner, 0) + n
	return true


## The garrison regiment `rid` becomes the unit `to`, one of its `next` choices (the first when `to` is ""), `up` gold a
## man whichever choice, the whole regiment or nothing. The target's tier needs a level of the faction's promoting
## building (`promotes`, Ruling 6). Men
## over the target's regiment size are cut into the fewest regiments that hold them (Regiments.split); the first keeps
## the id.
func promote(city: int, rid: int, to := "") -> bool:
	var c: Dictionary = state.cities[city]
	var i := _regiment_index(c.garrison_regiments, rid)
	if c.owner < 0 or i < 0:
		return false
	var reg: Dictionary = c.garrison_regiments[i]
	var choices: Array = GameData.UNITS[reg.key].get("next", [])
	if not _own_troop(c.owner, reg.key): # a foreign regiment is not promoted at home (phase D Part 2)
		return false
	var next: String = to if to != "" else (choices[0] if not choices.is_empty() else "")
	var promotes := CampaignData.promotes_key(kind_of(city))
	if next not in choices or promotes == "" or c.buildings.get(promotes, 0) < GameData.UNITS[next].tier:
		return false
	var price: int = GameData.UNITS[reg.key].up * reg.men
	if state.factions[c.owner].gold < price:
		return false
	state.factions[c.owner].gold -= price
	var parts := Regiments.split(next, reg.men)
	reg.key = next
	reg.men = parts[0].men
	for j in range(1, parts.size()):
		c.garrison_regiments.insert(i + j, state.new_regiments({ next: parts[j].men })[0])
	return true


## Moves regiment `rid` between an army and the garrison of the city it stands in (its own faction's).
func transfer(army: int, rid: int, to_army: bool) -> bool:
	var a: Dictionary = state.armies[army_index(army)]
	var city := state.city_at_cell(a.cell)
	if city < 0 or state.cities[city].owner != a.faction:
		return false
	if to_army and int(a.get("champion", { }).get("wounded", 0)) > 0: # a wounded hero takes no regiments out
		return false
	var from: Array = state.cities[city].garrison_regiments if to_army else a.regiments
	var i := _regiment_index(from, rid)
	if i < 0:
		return false
	(a.regiments if to_army else state.cities[city].garrison_regiments).append(from.pop_at(i))
	return true


## Merges regiment `rid_b` into `rid_a` when both exist, share a key and stand in the same army or city garrison: b's men
## fill a up to its full size and the rest stays in b, which is removed at 0. False and nothing changed when any
## condition fails or the ids are equal.
func merge(rid_a: int, rid_b: int) -> bool:
	if rid_a == rid_b:
		return false
	var home_a := _regiment_home(rid_a)
	var home_b := _regiment_home(rid_b)
	if home_a.is_empty() or home_b.is_empty() or not is_same(home_a.regs, home_b.regs):
		return false
	var a: Dictionary = home_a.regs[home_a.index]
	var b: Dictionary = home_b.regs[home_b.index]
	if a.key != b.key:
		return false
	var moved := mini(b.men, maxi(0, Regiments.size_of(a.key) - a.men))
	a.men += moved
	b.men -= moved
	if b.men <= 0:
		home_b.regs.remove_at(home_b.index)
	return true


## "" when regiment `rid` may move from army `a` to army `b` of the same faction, else the reason: both armies stand
## on neighbouring cells (Chebyshev 1) or in the same town, the target has room under `CampaignData.ARMY_CAP`, and
## the giver's hero is not wounded. A wounded army may receive regiments but not give them.
func can_exchange(a: int, b: int) -> String:
	var ai := army_index(a)
	var bi := army_index(b)
	if ai < 0 or bi < 0:
		return "No such army"
	if ai == bi:
		return "The same army"
	var A: Dictionary = state.armies[ai]
	var B: Dictionary = state.armies[bi]
	if A.faction != B.faction:
		return "Different factions"
	var town_a: int = state.city_at_cell(A.cell)
	var town_b: int = state.city_at_cell(B.cell)
	if town_a < 0 or town_a != town_b:
		if _cheb(A.cell, B.cell) > 1:
			return "Too far apart"
	if B.regiments.size() >= CampaignData.ARMY_CAP:
		return "The other army is full"
	var rec: Dictionary = A.get("champion", { })
	if int(rec.get("wounded", 0)) > 0:
		return "The giver's hero is wounded"
	return ""


## Moves regiment `rid` from army `a` to army `b` (can_exchange's rules): the regiment keeps its id and its men.
## False and nothing changes when not allowed or `rid` is not in `a`. Moving the last regiment leaves `a` with its
## hero and no troops.
func exchange(a: int, rid: int, b: int) -> bool:
	if can_exchange(a, b) != "":
		return false
	var ai := army_index(a)
	var regs: Array = state.armies[ai].regiments
	var i := _regiment_index(regs, rid)
	if i < 0:
		return false
	var reg: Dictionary = regs.pop_at(i)
	state.armies[army_index(b)].regiments.append(reg)
	return true


# ---- horde camps (phase 8 Part 3 Task 1, the Beasts) ----


## Whether a faction's economy runs a horde (CampaignData.economy(kind).horde): it holds no towns and each of its armies
## carries its own camp. One rule switch in data, read here, never a faction key.
func is_horde(faction: int) -> bool:
	return faction >= 0 and CampaignData.economy(faction_kind(faction)).get("horde", false)


## An army's camp record ({level, buildings, growth, encamped, building}; CampaignState._default_camp), { } for an army
## that carries none (a faction whose economy has no horde rule).
func camp_of(army: int) -> Dictionary:
	var i := army_index(army)
	return state.armies[i].get("camp", { }) if i >= 0 else { }


## The army encamps: an order that ends its movement for this turn, so its camp may grow, build and recruit (a march
## breaks it, _walk). False when the army carries no camp.
func encamp(army: int) -> bool:
	var i := army_index(army)
	if i < 0:
		return false
	var camp: Dictionary = state.armies[i].get("camp", { })
	if camp.is_empty():
		return false
	camp.encamped = true
	state.armies[i].points = 0.0
	state.armies[i].target = NO_CELL # a standing march order would walk it off next round
	state.armies[i].target_army = -1
	return true


## "" when the camp may hire one regiment of `key`, else the reason: it must be encamped, its own building at the troop's
## level, room under the army's regiment limit, and the gold (a camp pays gold, as a town recruit; no bones).
func can_recruit_camp(army: int, key: String, men := 0) -> String:
	var i := army_index(army)
	if i < 0:
		return "No such army"
	var a: Dictionary = state.armies[i]
	var camp: Dictionary = a.get("camp", { })
	if camp.is_empty():
		return "Not a camp"
	if not camp.get("encamped", false):
		return "Encamp first"
	var why := _hires_in(faction_kind(a.faction), camp.buildings, key)
	if why != "":
		return why
	if a.regiments.size() >= CampaignData.ARMY_LIMIT:
		return "The camp is full"
	if state.factions[a.faction].gold < GameData.UNITS[key].cost * (men if men > 0 else Regiments.size_of(key)):
		return "Not enough gold"
	return ""


## Hires a regiment of `key` into the camp's army at the hire price (a camp pays gold, as a town recruit): a full one, or
## `men` of it.
func recruit_camp(army: int, key: String, men := 0) -> bool:
	if can_recruit_camp(army, key, men) != "":
		return false
	var a: Dictionary = state.armies[army_index(army)]
	var n := men if men > 0 else Regiments.size_of(key)
	state.factions[a.faction].gold -= GameData.UNITS[key].cost * n
	a.regiments.append_array(state.new_regiments({ key: n }))
	recruited[a.faction] = recruited.get(a.faction, 0) + n
	return true


## "" when the camp may start this building, else the reason: the camp must be encamped and free, `key` one of the
## faction's own buildings, its level under what its core building (the Den, `core`) allows and the gold enough. The core
## itself is capped by the camp's level, what its growth has raised it to (CampaignData.CAMP_LEVELS).
func can_build_camp(army: int, key: String) -> String:
	var i := army_index(army)
	if i < 0:
		return "No such army"
	var camp: Dictionary = state.armies[i].get("camp", { })
	if camp.is_empty():
		return "Not a camp"
	if not camp.get("encamped", false):
		return "Encamp first"
	var kind := faction_kind(state.armies[i].faction)
	var set := CampaignData.buildings_of(kind)
	if not set.has(key):
		return "Unknown building"
	if not (camp.get("building", { }) as Dictionary).is_empty():
		return "Already building"
	var levels: Array = set[key].levels
	var next: int = int(camp.buildings.get(key, 0)) + 1
	if next > levels.size():
		return "Highest level"
	var core := CampaignData.camp_core(kind)
	if core == "":
		return "Not a camp"
	if key == core:
		if next > int(camp.get("level", 1)):
			return "Needs camp level %d: a camp grows each turn it stays encamped" % next
	elif int(camp.buildings.get(core, 0)) < next:
		return "Needs %s level %d" % [String(set[core].name).to_lower(), next]
	if state.factions[state.armies[i].faction].gold < levels[next - 1].cost:
		return "Not enough gold"
	return ""


## Starts a camp building: the gold is paid and it takes its turns only while the army stays encamped (a march pauses it,
## _new_round).
func start_build_camp(army: int, key: String) -> bool:
	if can_build_camp(army, key) != "":
		return false
	var a: Dictionary = state.armies[army_index(army)]
	var step: Dictionary = CampaignData.building(faction_kind(a.faction), key).levels[int(a.camp.buildings.get(key, 0))]
	state.factions[a.faction].gold -= step.cost
	a.camp.building = { key = key, turns_left = step.turns }
	return true


# ---- raiding and burning (phase 8 Part 3 Task 2, the Beasts' plunder) ----


## The nearest town of another faction within `reach` cells (Chebyshev) of `cell`, -1 when none: a horde's foe land, where it raids that
## town and eats free. A ruin has nothing left to raid or eat.
func foe_town_near(cell: Vector2i, faction: int, reach := CampaignData.RAID_REACH) -> int:
	var best := -1
	for i in state.cities.size():
		var ct: Dictionary = state.cities[i]
		if ct.owner == faction or ct.get("ruin", false) or _cheb(cell, ct.cell) > reach:
			continue
		if best < 0 or (cell - ct.cell).length_squared() < (cell - state.cities[best].cell).length_squared():
			best = i
	return best


## The first standing town of `faction` within CampaignData.LAND_REACH cells (Chebyshev) of `cell`, -1 when none: the
## faction's own land (Campaign.place_converts). Phase 8 Part 4 Task 1.
func own_town_near(cell: Vector2i, faction: int) -> int:
	for i in state.cities.size():
		var ct: Dictionary = state.cities[i]
		if ct.owner == faction and not ct.get("ruin", false) and _cheb(cell, ct.cell) <= CampaignData.LAND_REACH:
			return i
	return -1


## Whether army `army` stands in foe land (within CampaignData.RAID_REACH of a town of another faction): it may raid
## (Campaign.raid) and eats free there (Campaign._eat). Phase 8 Part 3 Task 2.
func in_foe_land(army: int) -> bool:
	var i := army_index(army)
	if i < 0:
		return false
	return foe_town_near(state.armies[i].cell, state.armies[i].faction) >= 0


## A horde's raid: an order that must stand in foe land (Campaign.in_foe_land). The faction takes RAID_GOLD gold and
## RAID_MEAT meat, the town is marked `raided_by` this turn (its income cut, Campaign.income) and the army's movement is
## spent. Returns { city, gold, meat } on the raid, { } when the army is not a horde, not in foe land or has no movement
## left. Phase 8 Part 3 Task 2.
func raid(army: int) -> Dictionary:
	var i := army_index(army)
	if i < 0:
		return { }
	var a: Dictionary = state.armies[i]
	if not CampaignData.economy(faction_kind(a.faction)).get("meat", false):
		return { } # only a faction that lives off the land raids
	if a.points <= 0.0:
		return { } # the turn is already spent
	var city := foe_town_near(a.cell, a.faction)
	if city < 0:
		return { }
	state.factions[a.faction].gold += CampaignData.RAID_GOLD
	state.factions[a.faction].meat = meat(a.faction) + CampaignData.RAID_MEAT
	state.cities[city].raided_by = a.faction
	_tell(state.cities[city].owner, "%s is raided by %s." % [map().nodes[state.cities[city].node].city, faction_name(a.faction)], state.cities[city].cell, "flame")
	a.points = 0.0
	return { army = a.id, city = city, gold = CampaignData.RAID_GOLD, meat = CampaignData.RAID_MEAT }


## The array that holds regiment `rid` and its index there ({regs, index}); { } when it is nowhere.
func _regiment_home(rid: int) -> Dictionary:
	for a: Dictionary in state.armies:
		var i := _regiment_index(a.regiments, rid)
		if i >= 0:
			return { regs = a.regiments, index = i }
	for c: Dictionary in state.cities:
		var i := _regiment_index(c.garrison_regiments, rid)
		if i >= 0:
			return { regs = c.garrison_regiments, index = i }
	return { }


## Whether `key` is a troop of `faction`'s own kind: a regiment of another faction's troop refills and promotes only in a
## town of its own faction (phase D Part 2 mixed armies), so a captured regiment wears down over time.
func _own_troop(faction: int, key: String) -> bool:
	return String(GameData.UNITS.get(key, { }).get("faction", "")) == state.factions[faction].key


## Phase E Task 14, Ruling 11, and owner note 28: each round a regiment below full gains a quarter of its full size where it can be hired: in an own town
## with the building (a garrison, or an army standing there) and, for a horde, in the camp of its own encamped army. What it
## gains and pays is refill_plan's; the regiments' signs read the same plan (refill_forecast).
func refill(faction: int) -> void:
	var joined := 0
	var paid := 0
	var plan := refill_plan(faction, state.factions[faction].gold, bones(faction))
	for id: int in plan:
		var row: Dictionary = plan[id]
		row.reg.men += row.men
		joined += row.men
		paid += row.gold
		state.factions[faction].gold -= row.gold
		if row.bones > 0:
			state.factions[faction].bones = bones(faction) - row.bones
	if joined > 0:
		_tell(faction, "%d men join your regiments%s." % [joined, ": %d gold" % paid if paid > 0 else ""], NO_CELL, "up")


## What refill would do with `gold` and `bone_store` in hand, for every regiment of `faction` below full: id -> { reg, men, gold, bones (what it
## gains and pays), turns (until it is full at this pace), why ("" or the reason it gains nothing) }. The oldest regiment is served first:
## ceil(full x REFILL_SHARE) men at the hire price a man while the gold lasts; a bones faction also pays bones and stays under its binding cap.
func refill_plan(faction: int, gold: int, bone_store: int) -> Dictionary:
	var rows: Array[Dictionary] = []
	for a: Dictionary in state.armies:
		if a.faction == faction:
			for reg: Dictionary in a.regiments:
				rows.append({ reg = reg, why = _refill_in_army(a, reg.key) })
	for city in state.cities.size():
		if state.cities[city].owner == faction:
			for reg: Dictionary in state.cities[city].garrison_regiments:
				rows.append({ reg = reg, why = _refill_in_town(city, reg.key) })
	rows.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x.reg.id < y.reg.id)
	var needs_bones: bool = CampaignData.economy(faction_kind(faction)).get("bones", false)
	var room := binding(faction) - bound(faction) if needs_bones else 1 << 30
	var out := { }
	for row in rows:
		var reg: Dictionary = row.reg
		var full := Regiments.size_of(reg.key)
		if reg.men >= full:
			continue
		var share := ceili(full * CampaignData.REFILL_SHARE)
		row.men = 0
		row.gold = 0
		row.bones = 0
		row.turns = ceili((full - reg.men) / float(share))
		out[reg.id] = row
		if row.why == "" and not _own_troop(faction, reg.key):
			row.why = "Troops of another faction do not refill"
		if row.why != "":
			continue
		var price: int = GameData.UNITS[reg.key].cost
		var bone: int = int(GameData.UNITS[reg.key].get("bones", 0)) if needs_bones else 0
		var men := mini(share, full - reg.men)
		if price > 0 and gold / price < men:
			men = gold / price
			row.why = "Not enough gold"
		if bone > 0 and bone_store / bone < men:
			men = bone_store / bone
			row.why = "Not enough bones"
		if room < men:
			men = maxi(room, 0)
			row.why = "The binding is at its limit"
		if men > 0:
			row.why = ""
		row.men = men
		row.gold = men * price
		row.bones = men * bone
		gold -= row.gold
		bone_store -= row.bones
		room -= men
	return out


## refill_plan as the next round will find the purse if nothing else is bought: today's gold and bones and what the round adds to them.
func refill_forecast(faction: int) -> Dictionary:
	return refill_plan(faction, maxi(state.factions[faction].gold + income(faction) - upkeep(faction), 0), bones(faction) + bones_income(faction))


## "" when a regiment of `key` in the garrison of `city` (or in an own army there) refills, else the reason.
func _refill_in_town(city: int, key: String) -> String:
	var ct: Dictionary = state.cities[city]
	if ct.get("no_refill", false):
		return "Refilling is switched off here"
	if not ct.siege.is_empty():
		return "The town is under siege"
	return _hires(city, key)


## "" when a regiment of `key` in army `a` refills where the army stands, else the reason.
func _refill_in_army(a: Dictionary, key: String) -> String:
	var city := state.city_at_cell(a.cell)
	if city >= 0 and state.cities[city].owner == a.faction:
		return _refill_in_town(city, key)
	var camp: Dictionary = a.get("camp", { })
	if camp.is_empty():
		return "Refills only in a town of yours that hires it"
	if not camp.get("encamped", false):
		return "Encamp to refill"
	if camp.get("no_refill", false):
		return "Refilling is switched off here"
	return _hires_in(faction_kind(a.faction), camp.buildings, key)


## Notes something for faction `f` to read when it next looks at the map (take_news): where it was (NO_CELL: nowhere) and its
## symbol. Nobody (-1) is told nothing.
func _tell(f: int, text: String, cell := NO_CELL, icon := "banner") -> void:
	if f >= 0:
		state.factions[f].get_or_add("news", []).append({ text = text, cell = cell, icon = icon })


## The opening of a new campaign for each person in it (playtest choice B): the goal, the rivals and the nearest unclaimed town,
## which shows through the fog as a scout would report it.
func open_campaign() -> void:
	for f in state.factions.size():
		if not is_human(f):
			continue
		_tell(f, "Goal: beat every other faction.", NO_CELL, "crown")
		for r in state.factions.size():
			if r != f:
				_tell(f, "Rival: %s." % faction_name(r), NO_CELL, "skull")
		var from: Vector2i = state.armies.filter(func(a: Dictionary) -> bool: return a.faction == f)[0].cell
		var best := -1
		var turns := 0
		for ci in state.cities.size():
			var way := turns_between(from, state.cities[ci].cell) if state.cities[ci].owner < 0 else -1
			if way >= 0 and (best < 0 or way < turns):
				best = ci
				turns = way
		if best < 0:
			continue
		var ct: Dictionary = state.cities[best]
		_ensure_fog(f)
		for y in range(-CampaignData.TOLD_ROUND, CampaignData.TOLD_ROUND + 1):
			for x in range(-CampaignData.TOLD_ROUND, CampaignData.TOLD_ROUND + 1):
				var cell: Vector2i = ct.cell + Vector2i(x, y)
				if grid.inside(cell) and Vector2(x, y).length() <= CampaignData.TOLD_ROUND + 0.5:
					state.seen[f][grid.idx(cell)] = 1
		state.known_cities[f][best] = city_seen(ct)
		_tell(f, "Unclaimed town: %s, %d turn%s away." % [state.map.nodes[ct.node].city, turns, "" if turns == 1 else "s"], ct.cell, "banner")


## What has happened to faction `f` since it last asked ({text, cell, icon} each): built, refilled, plundered, lost, besieged,
## and the foes that came into sight since its last turn ended. Asking empties the list; its lines stay in the faction's `told`
## until its turn ends, for a campaign loaded in the middle of a turn.
func take_news(f: int) -> Array:
	var known: Variant = state.factions[f].get("seen")
	state.factions[f].erase("seen")
	if known != null:
		var near: Array[int] = [] # the foes beside a town of his, told every turn they stand there
		for i in state.cities.size():
			var foe := foe_near(i) if state.cities[i].owner == f else -1
			if foe >= 0 and state.cities[i].siege.is_empty():
				near.append(foe)
				_tell(f, "Foe at %s: %s." % [state.map.nodes[state.cities[i].node].city, army_name(foe)], state.armies[army_index(foe)].cell, "sword")
		for id in _foes_in_sight(f):
			if id not in known and id not in near:
				_tell(f, "In sight: %s, %s." % [army_name(id), faction_name(state.armies[army_index(id)].faction)], state.armies[army_index(id)].cell, "eye")
	var news: Array = state.factions[f].get("news", []).map(func(n: Variant) -> Dictionary: return n if n is Dictionary else { text = str(n), cell = NO_CELL, icon = "banner" }) # saves before 2026-12-23 hold plain lines
	state.factions[f].erase("news")
	state.factions[f].get_or_add("told", []).append_array(news)
	return news


## The army of another faction that stands within JOIN_REACH of city `i`, in its owner's sight; -1 for none.
func foe_near(i: int) -> int:
	var owner: int = state.cities[i].owner
	for a: Dictionary in state.armies:
		if owner >= 0 and a.faction != owner and _cheb(a.cell, state.cities[i].cell) <= CampaignData.JOIN_REACH and sees_army(owner, a.id):
			return a.id
	return -1


func _foes_in_sight(f: int) -> Array:
	return state.armies.filter(func(a: Dictionary) -> bool: return a.faction != f and sees_cell(f, a.cell)).map(func(a: Dictionary) -> int: return a.id)


## The index of regiment `rid` in `regs`, -1 if it is not there.
static func _regiment_index(regs: Array, rid: int) -> int:
	for i in regs.size():
		if regs[i].id == rid:
			return i
	return -1


## Soldiers in a unit-count dictionary.
static func men(units: Dictionary) -> int:
	var n := 0
	for v: int in units.values():
		n += v
	return n


## Adds to a count, dropping the key at zero.
func _add(counts: Dictionary, key: String, n: int) -> void:
	counts[key] = counts.get(key, 0) + n
	if counts[key] <= 0:
		counts.erase(key)

# ---- the map ----


## The campaign's map: nodes, roads, seed (state.map).
func map() -> Dictionary:
	return state.map


## The nodes joined to this one by a road, lowest index first.
func _neighbours(node: int) -> Array[int]:
	var out: Array[int] = []
	for r: Array in state.map.roads:
		if r[0] == node:
			out.append(r[1])
		elif r[1] == node:
			out.append(r[0])
	out.sort()
	return out


## The land cell a map node stands on.
func node_cell(node: int) -> Vector2i:
	return grid.town_cell(state.map, node)


# ---- fog of war (phase D Task 4) ----


## The cells `faction` sees now, one byte per grid cell (1 = in sight): the union of the sight circles of its armies
## (CampaignData.SIGHT.army) and its cities (SIGHT.town), each widened by the ground the viewer stands on
## (Fog.circle). Cached per faction: the cache is used again only while the faction's own viewers stand where they did,
## so it drops on any army move, a city changing hands, an army or city added or removed, and on a new turn
## (Campaign._drop_sight).
func in_sight(faction: int) -> PackedByteArray:
	var sign := _viewer_sign(faction)
	if _sight_sign.get(faction) == sign:
		return _sight[faction]
	var armies: Array[Dictionary] = []
	var town_cells: Array[Vector2i] = []
	for a: Dictionary in state.armies:
		if a.faction == faction:
			armies.append({ cell = a.cell, bonus = army_sight(a) })
	for ct: Dictionary in state.cities:
		if ct.owner == faction:
			town_cells.append(ct.cell)
	var cells := Fog.sight(grid, armies, town_cells)
	_sight[faction] = cells
	_sight_sign[faction] = sign
	return cells


## The viewer cells `in_sight` is worked out from (a faction's own armies and their sight bonuses, and cities), so the
## cache can tell whether they have moved or changed.
func _viewer_sign(faction: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for a: Dictionary in state.armies:
		if a.faction == faction:
			out.append(a.cell.x)
			out.append(a.cell.y)
			out.append(int(army_sight(a)))
	for ct: Dictionary in state.cities:
		if ct.owner == faction:
			out.append(ct.cell.x)
			out.append(ct.cell.y)
	return out


## Forgets every faction's sight, so the next in_sight works it out again. Called on every walk step, a city changing
## hands and a new round (Campaign.in_sight is cached otherwise).
func _drop_sight() -> void:
	_sight.clear()
	_sight_sign.clear()


## A walk step of `faction`: its sight may have changed, so drop the cache and mark what it sees now.
func _sight_step(faction: int) -> void:
	_sight.erase(faction) # OPT-12: only this faction's viewers moved (the others' cache is signed by their own viewers)
	_sight_sign.erase(faction)
	update_sight(faction)


## Gives `faction` its fog arrays: one `seen` byte per grid cell and an entry in `known_cities`, `known_camps` and `last_seen`.
func _ensure_fog(faction: int) -> void:
	while state.seen.size() <= faction:
		state.seen.append(PackedByteArray())
	while state.known_cities.size() <= faction:
		state.known_cities.append({ })
	while state.known_camps.size() <= faction:
		state.known_camps.append({ })
	while state.last_seen.size() <= faction:
		state.last_seen.append({ })
	var n := grid.size.x * grid.size.y
	var seen: PackedByteArray = state.seen[faction]
	if seen.size() != n: # an old save (v8 before the fog fields) or another grid: resize, keeping what was there
		seen.resize(n)
		state.seen[faction] = seen


## Marks what `faction` sees now into its `seen`, refreshes the cities in sight in `known_cities` and the foe armies in
## sight in `last_seen`. Called after every step of a walk (Campaign._walk) and at the start of each of the faction's
## turns (Campaign.advance).
func update_sight(faction: int) -> void:
	if faction < 0 or faction >= state.factions.size():
		return
	_ensure_fog(faction)
	var sight := in_sight(faction)
	var seen: PackedByteArray = state.seen[faction]
	for i in sight.size():
		if sight[i] != 0:
			seen[i] = 1
	state.seen[faction] = seen
	var known: Dictionary = state.known_cities[faction]
	for ci in state.cities.size():
		var ct: Dictionary = state.cities[ci]
		if grid.inside(ct.cell) and sight[grid.idx(ct.cell)] != 0:
			known[ci] = city_seen(ct)
	var known_camps: Dictionary = state.known_camps[faction]
	for ci in state.camps.size():
		var camp: Dictionary = state.camps[ci]
		if camp.get("beaten", false):
			known_camps.erase(ci) # a beaten camp is gone: nothing left to know
			continue
		if grid.inside(camp.cell) and sight[grid.idx(camp.cell)] != 0:
			known_camps[ci] = camp_seen(camp)
	var last: Dictionary = state.last_seen[faction]
	for a: Dictionary in state.armies:
		if a.faction != faction and grid.inside(a.cell) and sight[grid.idx(a.cell)] != 0:
			last[a.id] = army_seen(a)
	for id: int in last.keys(): # BUG-24: a remembered army whose cell is in sight with nobody there (or that is gone) is forgotten
		var at: Vector2i = last[id].cell
		if grid.inside(at) and sight[grid.idx(at)] != 0:
			var k := army_index(id)
			if k < 0 or state.armies[k].cell != at:
				last.erase(id)


## A foe army as a faction in sight of it sees it: {cell, turn, units (troop key -> men), hero, armour (its gear)}. The computer weighs an
## army it no longer sees by this.
func army_seen(a: Dictionary) -> Dictionary:
	return {
		cell = a.cell,
		turn = state.turn,
		units = Regiments.counts(a.regiments),
		hero = a.hero,
		armour = armour(a.faction),
	}


## A city as a faction in sight of it sees it: {owner, size, turn, garrison (troop key -> men), wall, towers, gate_hp,
## armour (the owner's smithy armour, the gear its men wear)}.
## The computer weighs a town it cannot see now by this, never by the town as it stands.
func city_seen(ct: Dictionary) -> Dictionary:
	return {
		owner = ct.owner,
		size = ct.size,
		ruin = ct.get("ruin", false), # a horde-burnt town reads as a ruin to whoever saw it (phase 8 Part 3)
		turn = state.turn,
		garrison = Regiments.counts(ct.garrison_regiments),
		wall = ct.buildings.get("wall", 0),
		towers = ct.buildings.get("towers", 0),
		gate_hp = ct.gate_hp,
		armour = armour(ct.owner),
	}


## Whether `faction` sees the cell `c` now.
func sees_cell(faction: int, c: Vector2i) -> bool:
	return grid.inside(c) and in_sight(faction)[grid.idx(c)] != 0


## Whether `faction` has ever seen the cell `c`.
func has_seen(faction: int, c: Vector2i) -> bool:
	if not grid.inside(c):
		return false
	_ensure_fog(faction)
	return state.seen[faction][grid.idx(c)] != 0


## What `faction` knows of the city `city` (city_seen): its own cities live, another faction's as last seen, and { }
## when it has never seen it. A town it lost out of sight: it knows who holds it now, nothing else newer than its last
## look (the snapshot from when it was its own would otherwise still say its own).
func known_city(faction: int, city: int) -> Dictionary:
	var ct: Dictionary = state.cities[city]
	if ct.owner == faction:
		return city_seen(ct)
	_ensure_fog(faction)
	var known: Dictionary = state.known_cities[faction].get(city, { })
	if not known.is_empty() and known.owner == faction:
		known = known.duplicate()
		known.owner = ct.owner
	return known


## The camp standing on a land cell, -1 when none (a beaten camp is gone). Camps never move, so this is the whole of
## "which camp is here"; an army ordered onto a camp's cell fights it (Campaign._walk).
func camp_at(cell: Vector2i) -> int:
	for i in state.camps.size():
		var camp: Dictionary = state.camps[i]
		if camp.cell == cell and not camp.get("beaten", false):
			return i
	return -1


## What `faction` knows of the camp `camp`: { } when it has never seen it or it is beaten, else {cell, guards (troop key ->
## men, as last seen), loot_kinds (which of "item", "gold", "xp", "recruits" the camp guards, never the item's key)}.
## A camp in sight now is known live; one out of sight as last seen.
func known_camp(faction: int, camp: int) -> Dictionary:
	if faction < 0 or camp < 0 or camp >= state.camps.size():
		return { }
	var ct: Dictionary = state.camps[camp]
	if ct.get("beaten", false):
		return { }
	_ensure_fog(faction)
	var known: Dictionary = state.known_camps[faction].get(camp, { })
	if known.is_empty() and sees_cell(faction, ct.cell):
		return camp_seen(ct)
	return known


## A camp as a faction in sight of it sees it: {cell, guards (troop key -> men), loot_kinds (the kinds of loot it guards,
## never the item's key: the prize itself shows only once the camp is beaten)}.
func camp_seen(ct: Dictionary) -> Dictionary:
	return {
		cell = ct.cell,
		guards = Regiments.counts(ct.regiments),
		loot_kinds = _loot_kinds(ct.get("loot", { })),
	}


## The kinds of loot a camp guards, as their names, in a fixed order: "item", "gold", "xp", "recruits".
static func _loot_kinds(loot: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if String(loot.get("item", "")) != "":
		out.append("item")
	if int(loot.get("gold", 0)) > 0:
		out.append("gold")
	if int(loot.get("xp", 0)) > 0:
		out.append("xp")
	if not (loot.get("recruits", { }) as Dictionary).is_empty():
		out.append("recruits")
	return out


## Whether `faction` sees the army `id`: its own armies always, another faction's when it stands on a cell `faction`
## sees now (Campaign.in_sight). Every rule that "sees" a foe calls this.
func sees_army(faction: int, id: int) -> bool:
	var i := army_index(id)
	if i < 0:
		return false
	var a: Dictionary = state.armies[i]
	return a.faction == faction or sees_cell(faction, a.cell)


## Chebyshev (king-move) distance between two cells.
static func _cheb(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))


## The three-by-three block of cells within Chebyshev 1 of `c`.
static func _ring(c: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			out.append(c + Vector2i(dx, dy))
	return out


## The cells of `faction` that see this army now, as a set of ids.
func _seen_foes(faction: int) -> Dictionary:
	var out := { }
	for a: Dictionary in state.armies:
		if a.faction != faction and sees_army(faction, a.id):
			out[a.id] = true
	return out


## The cells a march by `a` may not enter: every cell within Chebyshev 1 of a foe army the mover's faction sees, except
## the cells round its own `target_army` and round a foe army standing on the destination cell `to` (the order's targets).
func _avoid(a: Dictionary, to: Vector2i) -> Dictionary:
	var avoid := { }
	for foe: Dictionary in state.armies:
		if foe.faction == a.faction or foe.id == a.target_army or foe.cell == to:
			continue
		if not sees_army(a.faction, foe.id):
			continue
		for c: Vector2i in _ring(foe.cell):
			if c != a.cell:
				avoid[c] = true
	return avoid


## The march of army `army` to cell `to`: {cells (both ends included), ends (the index in cells where each turn's march
## ends, the first this turn), reason ("" or why it cannot go)}. A foe army's held ground round it is never entered.
func plan(army: int, to: Vector2i) -> Dictionary:
	var a: Dictionary = state.armies[army_index(army)]
	var cells := grid.path(a.cell, to, _avoid(a, to))
	if cells.is_empty():
		var reason := "No way there."
		if not grid.path(a.cell, to).is_empty():
			reason = "Enemy armies hold the way."
		return { cells = [] as Array[Vector2i], ends = [] as Array[int], reason = reason }
	var ends: Array[int] = []
	var budget: float = a.points
	var i := 1
	while i < cells.size():
		while i < cells.size():
			var step := grid.path_cost([cells[i - 1], cells[i]])
			if step > budget + 0.0001:
				break
			budget -= step
			i += 1
		ends.append(i - 1)
		budget = army_points(a)
	return { cells = cells, ends = ends, reason = "" }


# ---- seeing an attack coming ----


## The Lanchester strength (AutoResolve.strength) of the median army on the map now: every faction's armies, troops and
## hero, sorted; the middle one, or the mean of the middle two when there are an even number. 0 with no army.
func median_strength() -> float:
	var all: Array[float] = []
	for a: Dictionary in state.armies:
		all.append(AutoResolve.strength(Regiments.counts(a.regiments), a.hero))
	if all.is_empty():
		return 0.0
	all.sort()
	var mid := all.size() >> 1
	return all[mid] if all.size() % 2 == 1 else (all[mid - 1] + all[mid]) / 2.0


## 1 to 5 pips for a strength over the median's (CampaignData.PIP_EDGES): one, and one more at each edge it reaches.
static func pips_for(ratio: float) -> int:
	var pips := 1
	for edge: float in CampaignData.PIP_EDGES:
		if ratio >= edge:
			pips += 1
	return pips


## The strength mark of an army (by id): 1 to 5 pips, 3 for the median army. Strength is squared in the troops, so 5 is
## about 1.7 times the median's men and 1 is under 0.6 of them. With no army to compare (all of them empty) it is 3.
func strength_pips(army: int, median := -1.0) -> int:
	var a: Dictionary = state.armies[army_index(army)]
	if median < 0.0:
		median = median_strength() # attack_marks passes it in (OPT-15): one sort per call, not per army
	return pips_for(AutoResolve.strength(Regiments.counts(a.regiments), a.hero) / median if median > 0.0 else 1.0)


## The foe armies marching on `viewer`'s cities, soonest first: every army of another faction (a computer's or a
## person's) with a `target` (the plan it marches to, kept until it arrives) at most CampaignData.ATTACK_WARN_TURNS
## turns from one of the viewer's cities. Each is {army (id), faction, target (cell), city (the target's name, "the
## road" for a cell with none), path (cells, from the army to the target: the way it marches), pips, turns (turns to
## get there)}. A march to one of its own cities is no attack.
func attack_marks(viewer: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var median := -1.0
	for a: Dictionary in state.armies:
		if a.faction == viewer or a.target == NO_CELL:
			continue
		if not sees_army(viewer, a.id):
			continue # a foe army the viewer cannot see is not drawn or reported
		var own := state.city_at_cell(a.target)
		if own >= 0 and state.cities[own].owner == a.faction:
			continue # a march to one of its own cities is no attack
		var road := grid.path(a.cell, a.target)
		if road.size() < 2:
			continue # it is there, or no way leads there
		var near := false
		for ct: Dictionary in state.cities:
			if ct.owner != viewer:
				continue
			if _cheb(a.target, ct.cell) * float(CampaignData.MAP_TERRAIN.road.cost) / CampaignData.ARMY_POINTS > CampaignData.ATTACK_WARN_TURNS:
				continue # OPT-15: the road is the cheapest cell: too far even on a road, no search needed
			var turns := turns_between(a.target, ct.cell)
			if turns >= 0 and turns <= CampaignData.ATTACK_WARN_TURNS:
				near = true
				break
		if near:
			if median < 0.0:
				median = median_strength()
			var city := state.city_at_cell(a.target)
			out.append(
				{
					army = a.id,
					faction = a.faction,
					target = a.target,
					city = state.map.nodes[state.cities[city].node].city if city >= 0 else "the road",
					path = road,
					pips = strength_pips(a.id, median),
					turns = ceili(grid.path_cost(road) / CampaignData.ARMY_POINTS),
				},
			)
	out.sort_custom(
		func(x: Dictionary, y: Dictionary) -> bool:
			return x.turns < y.turns or (x.turns == y.turns and x.army < y.army),
	)
	return out


## Turns of marching from one cell to another, -1 when no way leads there.
func turns_between(from: Vector2i, to: Vector2i) -> int:
	var cells := grid.path(from, to)
	if cells.is_empty():
		return -1
	return ceili(grid.path_cost(cells) / CampaignData.ARMY_POINTS)


## The start-of-turn report for `viewer`: one line a foe army marching on it ("<faction> (<pips>) marches on <city>,
## about N turns"), soonest first. Empty when none.
func turn_report(viewer: int) -> Array[String]:
	var out: Array[String] = []
	for m: Dictionary in attack_marks(viewer):
		out.append(
			"%s (%d) marches on %s, about %d %s"
			% [faction_name(m.faction), m.pips, m.city, m.turns, "turn" if m.turns == 1 else "turns"],
		)
	return out


## Walks an army along its plan, cell by cell, while it has the points. A foe army's held ground round it is never
## entered (CampaignData._avoid), so it stops next to a foe it was sent at and fights it in the field. Onto a walled
## enemy city's cell it stops and besieges it (returns {kind = "siege_started"|"siege_joined", city}, no battle); the
## siege is advanced by _new_round and fought by assault(). An enemy city with no garrison and no defending army on its
## cell is taken on arrival, walled or not; an unwalled one with defenders is attacked at once. An army of a third
## faction (or the owner's relief army) meets the besiegers in a field battle before anything else. An empty unowned
## city it enters is taken. The march stops (the order and the points kept) when a foe army comes into sight that was
## not seen when the step began. Returns { } or the battle, also put in state.pending_battle: {kind ("field"|"siege"),
## cell, node (the city's node for a siege or a sally, -1 for a field battle), city (-1 for field), attacker (army id),
## attacker_armies (ids), defender_faction, defender_armies (ids)}. An army that has not arrived keeps `target`; arrival
## clears it. An army that may not march (can_march) does not move at all. Every walk appends one state.move_log entry.
func move_army(army: int, to: Vector2i) -> Dictionary:
	var i := army_index(army)
	if i >= 0:
		state.armies[i].target_army = -1 # an order to a place drops any attack order
	return _walk(army, to, -1)


## Orders an attack on the army `foe`: sets target_army and follows it, re-planning to its current cell every step and
## (through _continue_marches) every turn. A field battle starts as soon as the mover stands within Chebyshev 1 of it.
## Returns { } or the battle, as move_army.
func attack_army(army: int, foe: int) -> Dictionary:
	var i := army_index(army)
	if i < 0:
		return { }
	state.armies[i].target_army = foe
	return _walk(army, NO_CELL, foe)


## The walk shared by move_army (foe -1, to a cell) and attack_army (foe an army, following it). Re-plans to the
## destination each step, so a foe that is the order's target is followed; every step's new sight can stop the march.
func _walk(army: int, to: Vector2i, foe: int) -> Dictionary:
	var i := army_index(army)
	if i < 0:
		return { }
	var a: Dictionary = state.armies[i]
	if not state.pending_battle.is_empty() or can_march(army) != "":
		return { }
	_sync_sieges()
	var follow := foe != -1
	if follow and army_index(foe) < 0:
		a.target_army = -1 # the target is gone: the order clears, the army stays
		a.target = NO_CELL
		return { }
	var seen := _seen_foes(a.faction)
	var walked: Array[Vector2i] = [a.cell]
	var budget: float = a.points
	var end := ""
	var took := false
	var out := { }
	while true:
		var dest := to
		if follow:
			var fi := army_index(foe)
			if fi < 0:
				a.target_army = -1
				a.target = NO_CELL
				break
			dest = state.armies[fi].cell
			if sees_army(a.faction, foe):
				a.target = dest # the last cell it was seen on (the order's fallback)
			elif a.target != NO_CELL:
				dest = a.target # BUG-24: out of sight, it marches to where it last saw the foe, not to its true cell
		else:
			a.target = to
		var hit := _contact(a, dest, foe, follow)
		if hit >= 0:
			a.points = budget
			a.target = NO_CELL
			a.target_army = -1
			out = _field_battle(a, hit)
			end = "battle"
			break
		var cells := grid.path(a.cell, dest, _avoid(a, dest))
		if cells.is_empty() or cells[0] != a.cell:
			break # no way there (held ground or a river): the order is kept
		var at := cells.size() == 1
		var cell: Vector2i = cells[0] if at else cells[1]
		var step := 0.0 if at else grid.path_cost([a.cell, cell])
		if step > budget + 0.0001:
			break # out of points: the order is kept
		var city := state.city_at_cell(cell)
		var hostile: Array[int] = []
		for id in state.armies_on(cell):
			if state.armies[army_index(id)].faction != a.faction:
				hostile.append(id)
		var owner: int = state.cities[city].owner if city >= 0 else -1
		var enemy_city: bool = ( # a neutral city is one only while a garrison holds it: an empty one is taken on entering
			city >= 0 and owner != a.faction and (owner >= 0 or not state.cities[city].garrison_regiments.is_empty())
		)
		if enemy_city:
			var foes: Array[int] = [] # who meets it in the field: in an enemy city not the owner's own armies, they defend it
			foes.assign(
				hostile.filter(
					func(id: int) -> bool:
						return state.armies[army_index(id)].faction != owner,
				)
			)
			if (
				foes.is_empty()
				and not (state.cities[city].garrison_regiments.is_empty() and hostile.is_empty())
			):
				a.points = budget # it fights from where it stands; a walled city's _approach_city moves it in
				a.target = NO_CELL
				a.target_army = -1
				out = _approach_city(a, cell, city, hostile)
				_sight_step(a.faction)
				end = "siege"
				break
			if not foes.is_empty():
				a.cell = cell
				a.points = budget
				a.target = NO_CELL
				a.target_army = -1
				_sight_step(a.faction)
				out = _field_battle(a, foes[0])
				end = "battle"
				break
		if not hostile.is_empty(): # the order's target itself, reached
			a.cell = cell
			a.points = budget
			a.target = NO_CELL
			a.target_army = -1
			_sight_step(a.faction)
			out = _field_battle(a, hostile[0])
			end = "battle"
			break
		if not follow and cell == to: # a camp ordered onto: its guards hold the spot (phase D Part 2 Task 4)
			var camp := camp_at(cell)
			if camp >= 0:
				a.cell = cell
				a.points = budget
				a.target = NO_CELL
				a.target_army = -1
				_sight_step(a.faction)
				out = _camp_battle(a, camp)
				end = "battle"
				break
		var from: Vector2i = a.cell
		a.cell = cell
		budget -= step
		if a.cell != from:
			walked.append(a.cell)
		if city >= 0 and (owner < 0 or enemy_city): # empty, so taken (a horde burns it: _claim)
			_claim(city, a.faction)
			state.cities[city].siege = { }
			took = true
			var rec: Dictionary = a.get("champion", { })
			if not rec.is_empty():
				rec.took = int(rec.get("took", 0)) + 1 # his army took a town
		if a.cell != from or took:
			_sight_step(a.faction)
		if at:
			break
		var now := _seen_foes(a.faction)
		var fresh := false
		for nid in now:
			if seen.has(nid) or nid == foe or state.armies[army_index(nid)].cell == dest:
				continue # the order's target and the destination's defenders do not stop the march
			fresh = true
			break
		if fresh: # a foe that was not seen when the step began stops the march
			end = "sighted"
			break
		seen = now
	a.points = 0.0 if end == "battle" or end == "siege" else budget # an attack ends his day, as for the armies that join (_queue_battle)
	if not follow and a.cell == to:
		a.target = NO_CELL
	if end == "" and took:
		end = "taken"
	if (walked.size() > 1 or end == "battle") and a.has("camp") and not a.camp.is_empty():
		a.camp.encamped = false # a march breaks a horde camp's stay (phase 8 Part 3); an order with no step does not
	state.move_log.append({ army = a.id, faction = a.faction, cells = walked, end = end })
	_sync_sieges()
	return out


## The foe army id that starts a field battle this step, -1 for none: the mover stands within Chebyshev 1 of its
## `target_army` (a following order), or of a foe army standing on the destination cell (a plain cell; a city is entered
## to besiege it, not met in the field).
func _contact(a: Dictionary, dest: Vector2i, foe: int, follow: bool) -> int:
	if follow and army_index(foe) >= 0 and _cheb(a.cell, state.armies[army_index(foe)].cell) <= 1:
		return foe
	if state.city_at_cell(dest) >= 0:
		return -1
	for id in state.armies_on(dest):
		var f: Dictionary = state.armies[army_index(id)]
		if f.faction != a.faction and _cheb(a.cell, f.cell) <= 1:
			return id
	return -1


## A field battle between `mover` and the army `foe_id`, with every army of either faction within
## CampaignData.JOIN_REACH (Chebyshev) of either cell. The mover stands where it is; the battle's cell is its own.
func _field_battle(mover: Dictionary, foe_id: int) -> Dictionary:
	var fi := army_index(foe_id)
	if fi < 0:
		return { }
	var foe: Dictionary = state.armies[fi]
	var cells: Array[Vector2i] = [mover.cell, foe.cell]
	var attackers := _joiners(mover.faction, cells, mover.id)
	var defenders := _joiners(foe.faction, cells, foe_id)
	return _start_battle("field", mover.cell, -1, attackers, foe.faction, defenders)


## The camp `camp`'s guards defend their spot (phase D Part 2 Task 4): a field battle at the camp's cell, the camp as
## side 1 (no faction, no hero, the field plan held). Nearby friendly armies join the attacker like any field battle; a
## camp never joins another battle. Also put in state.pending_battle.
func _camp_battle(mover: Dictionary, camp: int) -> Dictionary:
	return _queue_battle(
		{
			kind = "field",
			node = -1,
			cell = mover.cell,
			city = -1,
			camp = camp,
			attacker = mover.id,
			attacker_faction = mover.faction,
			attacker_armies = _joiners(mover.faction, [mover.cell], mover.id),
			defender_faction = -1,
			defender_armies = [],
		},
	)


## The army ids of `faction` that join a battle at `cells`: the `first` one always, then every other within
## CampaignData.JOIN_REACH (Chebyshev) of any of `cells`.
func _joiners(faction: int, cells: Array[Vector2i], first: int) -> Array[int]:
	var out: Array[int] = [first]
	for a: Dictionary in state.armies:
		if a.faction != faction or a.id == first or int(a.get("champion", { }).get("wounded", 0)) > 0:
			continue # a wounded hero joins no battle
		for c: Vector2i in cells:
			if _cheb(a.cell, c) <= CampaignData.JOIN_REACH:
				out.append(a.id)
				break
	return out


## The walks since the last call, and clears the log (the view plays them back; the rules never wait for it).
func take_moves() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.assign(state.move_log)
	state.move_log.clear()
	return out


## Moves an army to a map node's cell (the way the computer and the tests order a march).
func move_to_node(army: int, node: int) -> Dictionary:
	return move_army(army, node_cell(node))


## An army reaches an enemy city that has defenders (a garrison or armies on its cell). Unwalled: a battle at once,
## from outside the city. Walled: it stops on the city's cell and begins or joins the siege.
func _approach_city(a: Dictionary, cell: Vector2i, city: int, defenders: Array[int]) -> Dictionary:
	var ct: Dictionary = state.cities[city]
	if ct.owner >= 0:
		stats.attacks.append({ turn = state.turn, by = a.faction, on = ct.owner })
	a.points = 0.0
	a.target = NO_CELL
	if ct.buildings.get("wall", 0) <= 0: # BUG-39: friends near the town join; the army stays outside (a beaten one is not left in the town)
		return _start_battle("siege", cell, city, _joiners(a.faction, [cell], a.id), ct.owner, defenders)
	a.cell = cell
	if not ct.siege.is_empty():
		if a.id in ct.siege.armies: # already besieging: nothing to add
			return { }
		ct.siege.armies.append(a.id)
		ct.siege.men += Regiments.men(a.regiments)
		return { kind = "siege_joined", city = city }
	stats.sieges += 1
	_tell(ct.owner, "%s is besieged by %s." % [map().nodes[ct.node].city, faction_name(a.faction)], ct.cell, "ladder")
	ct.siege = {
		faction = a.faction,
		armies = [a.id],
		turns = 0,
		ladder_points = 0.0,
		men = Regiments.men(a.regiments),
	}
	return { kind = "siege_started", city = city }


## A battle of these armies (several attackers allowed) via _queue_battle.
func _start_battle(
	kind: String,
	cell: Vector2i,
	city: int,
	attackers: Array[int],
	defender: int,
	defenders: Array[int],
) -> Dictionary:
	var faction: int = state.armies[army_index(attackers[0])].faction
	return _queue_battle(
		{
			kind = kind,
			node = state.cities[city].node if city >= 0 else -1,
			cell = cell,
			city = city,
			attacker = attackers[0],
			attacker_faction = faction,
			attacker_armies = attackers,
			defender_faction = defender,
			defender_armies = defenders,
		},
	)


## Stops the attacking armies and puts the battle in pending_battle; with no human faction in it, it is calculated at
## once (and nothing is pending). Returns state.pending_battle.
func _queue_battle(pb: Dictionary) -> Dictionary:
	for id: int in pb.attacker_armies:
		state.armies[army_index(id)].points = 0.0
	state.pending_battle = pb
	if pb.kind == "field":
		stats.fields += 1
	if not is_human(pb.attacker_faction) and not is_human(pb.defender_faction):
		auto_resolve()
	return state.pending_battle


## True while the pending battle is a person's own attack: they may still call it off.
func can_withdraw() -> bool:
	return not state.pending_battle.is_empty() and is_human(state.pending_battle.attacker_faction)


## Calls the pending attack off before a man has fought (playtest C, 2026-12). The attackers keep their ground, a siege goes
## on, and what the attack cost is spent: their moves this turn, a town's sally.
func withdraw() -> bool:
	if not can_withdraw():
		return false
	for id: int in state.pending_battle.attacker_armies:
		var a: Dictionary = state.armies[army_index(id)]
		a.target = NO_CELL # or the order would attack again next turn by itself
		a.target_army = -1
	state.pending_battle = { }
	return true

# ---- sieges ----


## The siege of a city: {faction, armies (ids), turns, ladder_points, men (what the besiegers came with)}, or { }
## when it is not besieged.
func siege_of(city: int) -> Dictionary:
	_sync_sieges()
	return state.cities[city].siege


## The city this army besieges, -1 if none.
func besieged_city(army_id: int) -> int:
	_sync_sieges()
	for i in state.cities.size():
		if army_id in state.cities[i].siege.get("armies", []):
			return i
	return -1


## Ladders the besiegers have built: points over LADDER_COST, at most as many as the city's layout allows (ladders_max).
func ladders(city: int) -> int:
	var s := siege_of(city)
	if s.is_empty():
		return 0
	return mini(
		floori(s.ladder_points / CampaignData.LADDER_COST),
		CityLayouts.BY_SIZE[state.cities[city].size].ladders_max,
	)


## When the next ladder comes: `per_turn` ladders a round (the besiegers' troops now x LADDER_POINTS over LADDER_COST,
## the same sum `_siege_round` adds) and `turns` rounds until the next one is built, with the siege attrition of each
## round; -1 when none are coming (no siege, no men, or every ladder spot of the layout has one).
func ladder_eta(city: int) -> Dictionary:
	var s := siege_of(city)
	if s.is_empty():
		return { per_turn = 0.0, turns = -1 }
	var men := 0.0
	for id: int in s.armies:
		men += ladder_men(Regiments.counts(state.armies[army_index(id)].regiments))
	var points := men * CampaignData.LADDER_POINTS
	var spots: int = CityLayouts.BY_SIZE[state.cities[city].size].ladders_max
	var done := floori(s.ladder_points / CampaignData.LADDER_COST)
	if points <= 0.0 or done >= spots:
		return { per_turn = points / CampaignData.LADDER_COST, turns = -1 }
	# The rounds as _siege_round plays them: count the men, then attrition takes its share.
	var forces: Array[Dictionary] = []
	for id: int in s.armies:
		forces.append(Regiments.counts(state.armies[army_index(id)].regiments))
	var got: float = s.ladder_points
	var turns := 0
	while floori(got / CampaignData.LADDER_COST) <= done:
		var n := 0.0
		for f in forces:
			n += ladder_men(f)
			for key: String in f.keys():
				_add(f, key, -roundi(f[key] * CampaignData.SIEGE_ATTRITION))
		if n <= 0.0:
			return { per_turn = points / CampaignData.LADDER_COST, turns = -1 }
		got += n * CampaignData.LADDER_POINTS
		turns += 1
	return { per_turn = points / CampaignData.LADDER_COST, turns = turns }


## The men `units` count for the ladder work: each troop its `ladder_work` (a Gravedigger 3, phase 7 Ruling 12), else 1.
static func ladder_men(units: Dictionary) -> float:
	var n := 0.0
	for key: String in units:
		n += units[key] * GameData.UNITS[key].get("ladder_work", 1.0)
	return n


## The besiegers may assault: enough ladders, or a unit that breaks walls with men or a Captain beside it (also on the
## arrival turn).
func can_assault(city: int) -> bool:
	var s := siege_of(city)
	if s.is_empty() or not state.pending_battle.is_empty():
		return false
	if ladders(city) >= CampaignData.LADDERS_TO_ASSAULT:
		return true
	var ram := false
	var men := false # someone to fight beside it: alone, an engine is lost at once (BattleSim._sides_in_play)
	for id: int in s.armies:
		var a: Dictionary = state.armies[army_index(id)]
		men = men or a.get("hero", "") != ""
		for r: Dictionary in a.regiments:
			ram = ram or GameData.UNITS[r.key].get("breaks_walls", false)
			men = men or not GameData.UNITS[r.key].get("engine", false)
	return ram and men


## The besiegers storm the city: a pending "siege" battle with the besieging armies as attackers (calculated at once
## when no person is in it). Returns it, or { } when the siege may not assault.
func assault(city: int) -> Dictionary:
	if not can_assault(city):
		return { }
	stats.assaults += 1
	var s := siege_of(city)
	var attackers: Array[int] = []
	attackers.assign(s.armies)
	return _start_battle(
		"siege",
		state.cities[city].cell,
		city,
		attackers,
		state.cities[city].owner,
		_owner_armies(city),
	)


## The city's owner may sally: the city is besieged, it is the owner's turn, no battle is pending and there are men
## inside (a garrison or an army of the owner on the node). A city sallies at most once per round.
func can_sally(city: int) -> bool:
	var s := siege_of(city)
	if (
		s.is_empty() or not state.pending_battle.is_empty()
		or state.current != state.cities[city].owner
		or state.cities[city].get("sally_turn", -1) == state.turn
	):
		return false
	return not (state.cities[city].garrison_regiments.is_empty() and _owner_armies(city).is_empty())


## The sally: a pending "field" battle (sally = true, city, attacker = -1) on open ground. Side 0 is the city's owner:
## its armies on the node and the garrison (the last pool); side 1 the besiegers. Returns the pending battle, or { }
## when the owner may not sally or when no person is in it (it is calculated at once). A win that destroys the
## besiegers ends the siege (see _sync_sieges); a loss keeps it and the losses; wiping out everyone inside lets the
## city fall at the next round.
func sally(city: int) -> Dictionary:
	if not can_sally(city):
		return { }
	var ct: Dictionary = state.cities[city]
	var besiegers: Array[int] = []
	besiegers.assign(ct.siege.armies)
	ct.sally_turn = state.turn
	stats.sallies += 1
	return _queue_battle(
		{
			kind = "field",
			sally = true,
			node = ct.node,
			cell = ct.cell,
			city = city,
			attacker = -1,
			attacker_faction = ct.owner,
			attacker_armies = _owner_armies(city),
			defender_faction = ct.siege.faction,
			defender_armies = besiegers,
		},
	)


## Ids of the armies on the city's cell that are the city owner's (the ones that defend it).
func _owner_armies(city: int) -> Array[int]:
	var out: Array[int] = []
	for id in state.armies_on(state.cities[city].cell):
		if state.armies[army_index(id)].faction == state.cities[city].owner:
			out.append(id)
	return out


## A siege holds only armies that still exist, stand on the city's cell and are the besieger's faction; with none
## left (marched away, destroyed) or the city taken it is over and its ladders are gone.
func _sync_sieges() -> void:
	for c: Dictionary in state.cities:
		if c.siege.is_empty():
			continue
		var held := []
		for id: int in c.siege.armies:
			var i := army_index(id)
			if (
				i >= 0 and state.armies[i].cell == c.cell
				and state.armies[i].faction == c.siege.faction
			):
				held.append(id)
		c.siege.armies = held
		if held.is_empty() or c.owner == c.siege.faction:
			c.siege = { }


## One round of every siege: a city with no garrison and no defending army falls; else the siege's turn count and
## ladder points grow, food drops by one (at 0 the garrison starves), the besiegers wear down. Cities without a siege
## refill their food by one.
func _siege_round() -> void:
	_sync_sieges()
	var wiped: Array[int] = [] # besieging armies with nobody left
	for c: Dictionary in state.cities:
		var s: Dictionary = c.siege
		if s.is_empty():
			c.food = mini(c.food + 1, CampaignData.FOOD[c.size])
			continue
		var defended: bool = not c.garrison_regiments.is_empty()
		for id in state.armies_on(c.cell): # only the owner's armies defend it, not a third faction's
			defended = defended or state.armies[army_index(id)].faction == c.owner
		if not defended:
			if c.food <= 0: # the food ran out first, hunger emptied it
				stats.starved += 1
			_claim(state.cities.find(c), s.faction)
			c.siege = { }
			_drop_sight() # a city changed hands: the viewers changed
			continue
		var troops := 0 # BUG-23: a siege held only by troop-less heroes starves nobody and builds nothing
		for id: int in s.armies:
			troops += Regiments.men(state.armies[army_index(id)].regiments)
		if troops == 0:
			continue
		s.turns += 1
		var men := 0.0
		for id: int in s.armies:
			var a: Dictionary = state.armies[army_index(id)]
			var counts := Regiments.counts(a.regiments)
			men += ladder_men(counts)
			for key: String in counts:
				Regiments.take_losses(a.regiments, key, roundi(counts[key] * CampaignData.SIEGE_ATTRITION))
			if a.regiments.is_empty() and a.hero == "":
				wiped.append(id)
		s.ladder_points += men * CampaignData.LADDER_POINTS
		if not CampaignData.economy(faction_kind(c.owner)).get("food", true):
			pass # the town's owner eats nothing (the Dead): its siege never starves it
		elif c.food > 0:
			c.food -= 1
		else:
			var counts := Regiments.counts(c.garrison_regiments)
			for key: String in counts:
				Regiments.take_losses(c.garrison_regiments, key, maxi(1, roundi(counts[key] * CampaignData.STARVE_SHARE)))
	for id in wiped:
		state.armies.remove_at(army_index(id))
	_sync_sieges()

# ---- battles: the pending battle into a BattleSetup, a BattleResult back ----

const NO_CAP := 1 << 30 # scale_units cap that never lowers the size
## The effect keys a hero's record passes to a battle (BattleSetup side `bonus`); the campaign keys (`points`, `sight`,
## `upkeep`, `loot`, `ability`) never reach the sim.
const BATTLE_BONUS_KEYS: Array[String] = [
	"hero_hp", "hero_dmg", "army_dmg", "army_armour", "army_speed", "army_morale", "spell_power", "summon_max",
]


## The CampaignData.GROUND entry a field battle at `cell` is fought on: the most common MAP_TERRAIN `battle` over
## grid.circle(cell, 3) (ties broken plain, hills, forest, marsh), or the "river" ground when any cell of the circle holds
## a MapGrid.RIVER (a river between the armies gives a river battle with the crossing that is there).
func battle_ground(cell: Vector2i) -> Dictionary:
	return CampaignData.GROUND[battle_ground_key(cell)].duplicate(true)


## The CampaignData.GROUND key a field battle at `cell` is fought on (the view shows this one).
func battle_ground_key(cell: Vector2i) -> String:
	var counts := { }
	for c: Vector2i in grid.circle(cell, 3.0):
		if grid.has(c, MapGrid.RIVER):
			return "river"
		var key := String(CampaignData.MAP_TERRAIN[grid.ground_at(c)].get("battle", "plain"))
		counts[key] = counts.get(key, 0) + 1
	var best := "plain"
	var top := -1
	for key: String in ["plain", "hills", "forest", "marsh"]: # ties in plain, hills, forest, marsh order
		if counts.get(key, 0) > top:
			top = counts.get(key, 0)
			best = key
	return best


## The pending battle at battle size `size`; at most `cap` men stand on the field, the regiments past it wait and march in as
## room frees (BattleSetup.cap, phase E Ruling 9), so no count is shrunk for the cap. Side 0 is the
## attacking army, side 1 the defender: its armies on the node, in a siege also the city's garrison; the hero of the
## first defending army that has one. In a sally side 0 is the city's owner (its armies and the garrison) and side 1
## the besiegers. Counts and a siege's gate hp are the campaign's times the size (apply_result
## maps them back).
func battle_setup(size: float, cap := GameData.MAX_BATTLE_UNITS) -> BattleSetup:
	var st := _base_setup(size, cap)
	st.seed = next_seed()
	var terrain_rng := RandomNumberGenerator.new()
	terrain_rng.seed = st.seed
	if st.kind == "siege":
		st.terrain = BattleSetup.random_terrain(
			terrain_rng,
			st.arena,
			CampaignData.BATTLE_TERRAIN,
			st.sides[0].at,
			[] as Array[Rect2],
			CampaignData.BATTLE_TERRAIN_GROW,
		)
	else: # a field battle (a sally too: it is fought at the city) takes the ground it is fought on
		var cell: Vector2i = state.pending_battle.get("cell", NO_CELL)
		var g: Dictionary = CampaignData.GROUND["plain"]
		if state.pending_battle.get("sally", false): # a sally is fought at the city: its own ground
			g = CampaignData.GROUND[String(state.map.nodes[state.pending_battle.node].ground)]
		elif grid.inside(cell):
			g = battle_ground(cell)
		var clear := st.start_zones()
		if g.get("river", false) and not state.pending_battle.get("sally", false): # a sally is a field too, but fought at the city: the river is on the open road
			st.add_river(terrain_rng)
			clear.append_array(st.river_clear())
		st.terrain = BattleSetup.ground_terrain(terrain_rng, st.arena, g, clear)
	if st.kind == "siege":
		st.drop_terrain_near_city()
	return st


## battle_setup without seed and terrain (no draw from the campaign's generator).
func _base_setup(size: float, cap: int) -> BattleSetup:
	var pb := state.pending_battle
	var st := BattleSetup.new()
	for p in _battle_sides():
		var regs := _side_regiments(p.pools)
		var camp: bool = p.get("camp", false)
		var kind: String = String(state.factions[p.faction].key) if p.faction >= 0 else CampaignData.NEUTRAL_KEY
		st.sides.append(
			{
				faction = kind,
				raise_key = GameData.FACTIONS.get(kind, { }).get("raise_key", ""), # its raisers bring the fallen back as this troop
				name = "Camp" if camp else faction_name(p.faction), # as on the map: a rival's own, "Unclaimed" for no faction
				colour = CampaignData.CAMP_COLOUR if camp else faction_colour(p.faction),
				controller = "ai" if camp else ("human" if is_human(p.faction) else "ai"),
				ai_level = CampaignData.ai_level(state), # the campaign's difficulty, the computer's knobs in battle
				hero = p.hero,
				units = Regiments.counts(regs),
				regiments = regs, # with the campaign ids: the losses come back per regiment (apply_result)
				at = Vector2.ZERO,
				smithy = armour(p.faction),
				bonus = _hero_bonus(p.champion),
				abilities = _hero_abilities(p.champion),
			}
		)
	st.weather = pending_weather()
	st.holder = 1 if pb.kind != "siege" else -1 # a field battle: the army that stood on the node waits for the other
	st.scale_units(size, NO_CAP)
	st.cap = cap
	st.arena = BattleSetup.arena_for(st.field_units(), pb.kind != "siege")
	if pb.kind == "siege":
		var c: Dictionary = state.cities[pb.city]
		var kind := kind_of(pb.city)
		var wall: int = c.buildings.get("wall", 0)
		var wall_block: Dictionary = CampaignData.building(kind, "wall")
		st.add_city(
			CityLayouts.BY_SIZE[c.size],
			1,
			wall,
			c.gate_hp * st.size, # the gate scales with the troops, so it holds as long at every battle size
			CampaignData.building(kind, "towers").count[c.buildings.get("towers", 0)],
			standing_in(pb.city),
			kind,
			wall_block.gate_hp[wall] * st.size,
		)
		st.ladders = ladders(pb.city)
		st.fronts = true
		st.sides[1].hungry = (
			c.food <= 0 and not siege_of(pb.city).is_empty()
			and CampaignData.economy(kind_of(pb.city)).get("food", true)
		)
	else:
		st.sides[0].at = Vector2(0.3 * st.arena.size.x, st.arena.size.y / 2.0)
		st.sides[1].at = Vector2(0.7 * st.arena.size.x, st.arena.size.y / 2.0)
	return st


## The `army_*` and `hero_*` effect keys of a champion's record (BattleSetup side `bonus`); { } without a hero. The
## campaign keys (`points`, `sight`, `upkeep`, `loot`, `ability`) stay in the campaign.
func _hero_bonus(champion: Dictionary) -> Dictionary:
	var out := { }
	if champion.is_empty():
		return out
	var eff := Heroes.effect(champion)
	for k: String in BATTLE_BONUS_KEYS:
		if eff.has(k):
			out[k] = eff[k]
	return out


## The ability keys a champion grants (BattleSetup side `abilities`): its type's `abilities` then the `ability` keys of its
## skills and gear; [ ] without a hero (BattleSim.use_ability falls back to the hero block's own list).
func _hero_abilities(champion: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if champion.is_empty():
		return out
	for k: String in GameData.UNITS[champion.type].get("abilities", []):
		out.append(k)
	for k: String in Heroes.effect(champion).get("ability", []):
		out.append(k)
	return out


## The faction that attacks in the pending battle (in a sally the city's owner, whose armies may be none).
func attacker_faction() -> int:
	var pb := state.pending_battle
	return pb.get("attacker_faction", state.armies[army_index(pb.attacker)].faction)


## What each side of the pending battle brings, as {unit key: count} (side 0 attacks): its armies and the garrison that
## fights with it, merged per type; the hero is not in it.
func battle_units() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p in _battle_sides():
		out.append(Regiments.counts(_side_regiments(p.pools)))
	return out


## What each side of the pending battle brings, regiment by regiment ({id, key, men}, side 0 attacks), in order.
func battle_regiments() -> Array[Array]:
	var out: Array[Array] = []
	for p in _battle_sides():
		out.append(_side_regiments(p.pools))
	return out


## Copies of the regiments of `pools` (regiment lists), in order.
static func _side_regiments(pools: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for pool: Array in pools:
		for g: Dictionary in pool:
			out.append(g.duplicate())
	return out


## The unit dictionaries `pools` added up per type.
static func _merged(pools: Array) -> Dictionary:
	var units := { }
	for pool: Dictionary in pools:
		for k: String in pool:
			units[k] = units.get(k, 0) + pool[k]
	return units


## The two sides of the pending battle as campaign pieces: {faction (index), hero, hero_army (id), champion (the hero's
## Heroes record, { } when none), armies (ids), pools (the regiment lists in the state, by reference; a siege defender's
## garrison is its last pool)}. A camp battle's side 1 is the camp (`camp` true, its guards its pool, no hero).
## The hero is that of the first army that has one.
func _battle_sides() -> Array[Dictionary]:
	var pb := state.pending_battle
	var attackers: Array = pb.get("attacker_armies", [pb.attacker])
	var out: Array[Dictionary] = [
		{
			faction = attacker_faction(),
			hero = "",
			hero_army = -1,
			champion = { },
			armies = attackers.duplicate(),
			pools = [],
		},
		{
			faction = pb.defender_faction,
			hero = "",
			hero_army = -1,
			champion = { },
			armies = pb.defender_armies.duplicate(),
			pools = [],
		},
	]
	for p: Dictionary in out:
		for id: int in p.armies:
			var a: Dictionary = state.armies[army_index(id)]
			p.pools.append(a.regiments)
			if p.hero == "" and a.hero != "" and int(a.champion.get("wounded", 0)) == 0: # a wounded hero does not lead
				p.hero = a.hero
				p.hero_army = id
				p.champion = a.champion
	if pb.has("camp"): # the camp's guards hold the spot; no faction, no hero
		out[1].pools.append(state.camps[int(pb.camp)].regiments)
		out[1].camp = true
	elif pb.kind == "siege":
		out[1].pools.append(state.cities[pb.city].garrison_regiments)
	elif pb.get("sally", false):
		out[0].pools.append(state.cities[pb.city].garrison_regiments)
	return out


## Hands a battle's result back to the campaign and clears pending_battle. Per regiment (by its id) the men come back
## as went_in x (shown - shown lost) / shown (shown = its men in the setup at the battle size, shown lost =
## r.regiment_losses, or the per-key losses spread with Regiments.losses_of when the result has none), clamped to
## went_in, so they never exceed what went in and an all-alive result is exact at any size. A regiment at 0 is gone, and
## an army that went in with men and is left with nobody (or a city's defenders when it is taken) calls Campaign.hero_escape:
## its hero goes home with no troops and his gear comes off. A hero-only army (raised with no troops) keeps its champion and
## gear unless its side is beaten. An assault won takes the city: owner changes,
## garrison and defending armies go (their troops count as lost), the attacker moves in. The winner gets LOOT_SHARE
## of the gold value of the loser's losses. A won battle's heroes gain experience (`_award_heroes`): a level reached offers a
## skill, a beaten hero's gear goes to the winning hero. A faction in the battle whose economy runs on bones takes
## CampaignData.BONES_PER_MAN bones for every man either side lost (phase 8 Part 2). Returns {winner_faction (-1 = nobody), lost: [{key: n}, {key: n}],
## regiments (per side {id, key, men (went in), lost} in order), city_taken, winner_side (0 attacks, -1 a draw; a neutral garrison's win is winner_faction -1 with side 1)}. After a field battle the loser's armies retreat (_retreat).
func apply_result(setup: BattleSetup, r: BattleResult) -> Dictionary:
	var pb := state.pending_battle
	var parts := _battle_sides()
	var winner_faction: int = parts[r.winner].faction if r.winner >= 0 else -1
	if winner_faction >= 0: # what the end of the campaign tells (EndingScreen)
		state.factions[winner_faction].won = int(state.factions[winner_faction].get("won", 0)) + 1
	var stores := [converts_of(winner_faction), bones(winner_faction)] # before the battle, for the winner's gains
	# which armies went in with troops: a hero-only army that wins keeps its champion and gear (its side was not beaten)
	var had_men := { } # army id -> it had regiments before the losses came back
	for i in 2:
		for id: int in parts[i].armies:
			had_men[id] = not state.armies[army_index(id)].regiments.is_empty()
	# a siege is taken only by an attacker that keeps a man: with none left both sides' losses stand
	var taken: bool = pb.kind == "siege" and r.winner == 0 and not r.survivors[0].is_empty()
	# what the beaten side was worth, at campaign scale and before the losses land (phase D Part 2 Task 3)
	var lost: Array[Dictionary] = [{ }, { }]
	var rows: Array = [[], []] # per side the regiments that went in, {id, key, men, lost} (phase E Task 16: the result cards)
	for i in 2:
		var p: Dictionary = parts[i]
		var shown := { } # regiment id to its men in the setup
		var regs := BattleSetup.regiments_of(setup.sides[i])
		for g: Dictionary in regs:
			shown[g.id] = g.men
		var gone: Dictionary = (
			r.regiment_losses[i] if i < r.regiment_losses.size() else Regiments.losses_of(regs, r.survivors[i])
		)
		for pool: Array in p.pools: # in place: these are the state's own regiment lists
			var kept := []
			for g: Dictionary in pool:
				var back: int = g.men
				if taken and i == 1:
					back = 0
				elif shown.get(g.id, 0) > 0:
					back = clampi(roundi(g.men * float(shown[g.id] - gone.get(g.id, 0)) / shown[g.id]), 0, g.men)
				elif g.men > 0 and not shown.has(g.id):
					push_error("apply_result: regiment %d (%s) is not in the battle setup; its losses are lost" % [g.id, g.key])
				if back < g.men:
					lost[i][g.key] = lost[i].get(g.key, 0) + g.men - back
				rows[i].append({ id = g.id, key = g.key, men = g.men, lost = g.men - back })
				g.men = back
				if back > 0:
					kept.append(g)
			pool.assign(kept)
	# The bones of the fallen (phase 8 Part 2): every faction in the battle whose economy runs on bones takes
	# BONES_PER_MAN bones for each man either side lost (rounded down), so a won or lost battle both leave it bones.
	var fallen := 0
	for i in 2:
		for key: String in lost[i]:
			fallen += int(lost[i][key])
	if fallen > 0:
		for i in 2:
			var fac: int = parts[i].faction
			if fac >= 0 and CampaignData.economy(faction_kind(fac)).get("bones", false):
				state.factions[fac].bones = bones(fac) + floori(fallen * CampaignData.BONES_PER_MAN)
	# The converts (phase 8 Part 4 Task 1): the winner, when its economy converts, takes CONVERT_SHARE of the beaten living men.
	if r.winner >= 0:
		var win_fac: int = parts[r.winner].faction
		if win_fac >= 0 and CampaignData.economy(faction_kind(win_fac)).get("converts", false):
			state.factions[win_fac].converts = converts_of(win_fac) + floori(convert_worth(lost[1 - r.winner]) * CampaignData.CONVERT_SHARE)
	# The raised (phase 8 Part 2): the winner's still-living risen men fill the partial regiments of its faction's
	# `raise_key` first, the rest join as new regiments (Regiments.split) while its first army has room (ARMY_LIMIT) and
	# the faction's `binding` cap holds; with no army (a garrison's sally or defence) they join the town's garrison. A
	# beaten side's raised are lost with the rest of it, and so are the men over a limit (BUG-21).
	if r.winner >= 0 and r.winner < r.raised.size() and r.raised[r.winner] > 0:
		var rfac: int = parts[r.winner].faction
		var rkey: String = GameData.FACTIONS.get(faction_kind(rfac), { }).get("raise_key", "") if rfac >= 0 else ""
		var pool: Array = []
		var limit := -1 # regiments the pool may hold, -1 no limit (a garrison)
		var has_pool := false
		if not parts[r.winner].armies.is_empty():
			pool = state.armies[army_index(parts[r.winner].armies[0])].regiments
			limit = CampaignData.ARMY_LIMIT
			has_pool = true
		elif pb.get("city", -1) >= 0 and (pb.kind == "siege" and r.winner == 1 or pb.get("sally", false) and r.winner == 0):
			pool = state.cities[pb.city].garrison_regiments
			has_pool = true
		if rkey != "" and has_pool:
			var n: int = r.raised[r.winner]
			if CampaignData.economy(faction_kind(rfac)).get("binding", false):
				n = clampi(binding(rfac) - bound(rfac), 0, n)
			_add_raised(pool, rkey, n, limit)
	if pb.kind == "siege" and r.gate_hp >= 0.0: # back from the battle size, like the troops
		var ct: Dictionary = state.cities[pb.city]
		ct.gate_hp = clampf(
			r.gate_hp / setup.size,
			0.0,
			CampaignData.building(kind_of(pb.city), "wall").gate_hp[ct.buildings.get("wall", 0)],
		)
	if taken:
		_claim(pb.city, parts[0].faction)
		state.cities[pb.city].siege = { }
		_drop_sight() # a city changed hands: the viewers changed
		for id: int in parts[0].armies:
			var at := army_index(id)
			state.armies[at].cell = pb.cell
			var rec: Dictionary = state.armies[at].get("champion", { })
			if not rec.is_empty():
				rec.took = int(rec.get("took", 0)) + 1 # his army took a town
	var spoils: Array[String] = [] # the gear of beaten heroes, for the winner (phase D Part 2 Task 3)
	for i in 2:
		for id: int in parts[i].armies:
			var a: Dictionary = state.armies[army_index(id)]
			# the hero escapes when his side is beaten and his army is wiped, or (in a siege) the city is taken; a
			# hero-only army that won keeps its champion and gear (it went in with no men)
			if (
				(taken and i == 1)
				or (had_men.get(id, false) and a.regiments.is_empty())
				or (r.winner != i and a.regiments.is_empty())
			):
				spoils.append_array(hero_escape(id)) # the hero goes home with no troops (his gear comes off), or the army is removed
	if pb.has("camp") and r.winner != 0: # a camp left with no guards (a draw, both sides routed): beaten, no loot
		var camp_ct: Dictionary = state.camps[int(pb.camp)]
		if Regiments.men(camp_ct.regiments) == 0:
			camp_ct.beaten = true
			camp_ct.beaten_by = -1
	if pb.kind == "field":
		for i in 2: # the loser; in a draw (both sides routed off the field) every survivor, or two foes would stand on one node
			if r.winner != i:
				_retreat(parts[i].armies)
	var gains: Array[String] = [] # what the winner has of it, for the result panel
	if winner_faction >= 0 and not pb.has("camp"): # a camp's gold is its rolled loot, not the loser's losses
		var value := 0
		for key: String in lost[1 - r.winner]:
			value += lost[1 - r.winner][key] * unit_value(key)
		state.factions[winner_faction].gold += floori(value * CampaignData.LOOT_SHARE)
		if value * CampaignData.LOOT_SHARE >= 1.0:
			gains.append("Plunder: %d gold." % floori(value * CampaignData.LOOT_SHARE))
	var beaten_men := 0 # the beaten side's men lost: the winners' experience (Task 8: linear, not the squared strength)
	if r.winner >= 0:
		for key: String in lost[1 - r.winner]:
			beaten_men += int(lost[1 - r.winner][key])
	gains.append_array(_award_heroes(parts, r.winner, beaten_men, spoils))
	if converts_of(winner_faction) > stores[0]:
		gains.append("%d converts: Place converts, in your own land." % (converts_of(winner_faction) - stores[0]))
	if bones(winner_faction) > stores[1]:
		gains.append("Bones: %d." % (bones(winner_faction) - stores[1]))
	var loot: Array[String] = []
	if pb.has("camp"):
		loot = _camp_loot(parts, int(pb.camp), r.winner)
	state.pending_battle = { }
	_sync_sieges()
	return {
		winner_faction = winner_faction,
		winner_side = r.winner,
		lost = lost,
		regiments = rows,
		city_taken = taken,
		loot = loot,
		gains = gains,
	}


## BUG-21: `n` men of `key` into a regiment list: first the partial regiments of that key up to Regiments.size_of, then new
## regiments (the fewest, Regiments.split) while the list holds fewer than `limit` (-1 = no limit); the rest are lost.
func _add_raised(pool: Array, key: String, n: int, limit: int) -> void:
	var full := Regiments.size_of(key)
	for reg: Dictionary in pool:
		if n > 0 and reg.key == key and int(reg.men) < full:
			var add := mini(n, full - int(reg.men))
			reg.men = int(reg.men) + add
			n -= add
	for part: Dictionary in Regiments.split(key, n):
		if limit >= 0 and pool.size() >= limit:
			break
		part.id = state.next_regiment
		state.next_regiment += 1
		pool.append(part)


## Phase D Part 2 Task 4: a won camp's loot. The camp is beaten; its rolled loot goes to the winning army: gold to its
## faction (times `1 + loot`), experience and the item to its hero (Heroes.wear), the recruits as new regiments while the
## army has room (CampaignData.ARMY_LIMIT; the rest are lost). A camp that held keeps its loot (nothing happens).
func _camp_loot(parts: Array[Dictionary], camp: int, winner: int) -> Array[String]:
	var lines: Array[String] = []
	if winner != 0:
		return lines
	var ct: Dictionary = state.camps[camp]
	if ct.get("beaten", false):
		return lines
	ct.beaten = true
	var loot: Dictionary = ct.get("loot", { })
	# the loot goes to the first winning army that has a hero, else the first (a hero-less mover still takes the gold)
	var army_id: int = -1
	for id: int in parts[0].armies:
		if army_id < 0:
			army_id = id
		if not state.armies[army_index(id)].get("champion", { }).is_empty():
			army_id = id
			break
	var at := army_index(army_id)
	ct.beaten_by = int(state.armies[at].faction) if at >= 0 else -1 # who beat it (scripted campaign counts)
	var rec: Dictionary = state.armies[at].get("champion", { }) if at >= 0 else { }
	var bonus := float(Heroes.effect(rec).get("loot", 0.0)) if not rec.is_empty() else 0.0
	var gold := roundi(float(loot.get("gold", 0)) * (1.0 + bonus))
	if gold > 0 and parts[0].faction >= 0:
		state.factions[parts[0].faction].gold += gold
		lines.append("Gold: +%d" % gold)
	if parts[0].faction >= 0 and CampaignData.economy(faction_kind(parts[0].faction)).get("meat", false):
		state.factions[parts[0].faction].meat = meat(parts[0].faction) + CampaignData.CAMP_MEAT # a horde takes the camp's meat too
		lines.append("Meat: +%d" % CampaignData.CAMP_MEAT)
	if not rec.is_empty():
		var xp := int(loot.get("xp", 0))
		_hero_xp(rec, float(xp))
		if xp > 0:
			lines.append("Experience: +%d" % xp)
		var item: String = String(loot.get("item", ""))
		if item != "":
			Heroes.wear(rec, item)
			lines.append("Item: %s" % GameData.ITEMS[item].name)
		_level_up(army_id, rec)
	var recruits: Dictionary = loot.get("recruits", { })
	var got := _camp_recruits(army_id, recruits)
	if got > 0:
		lines.append("Recruits: %d %s" % [got, GameData.UNITS[String(recruits.get("key", ""))].name])
	return lines


## The recruits a beaten camp yields as new regiments of the winning army, while it has room (CampaignData.ARMY_LIMIT):
## men over the room are lost, and the men actually taken are returned (the result panel's loot line). The recruits may be
## any faction's troop (a mixed army, phase D Part 2).
func _camp_recruits(army: int, recruits: Dictionary) -> int:
	var key := String(recruits.get("key", ""))
	var men := int(recruits.get("men", 0))
	if key == "" or men <= 0 or not GameData.UNITS.has(key):
		return 0
	var at := army_index(army)
	if at < 0:
		return 0
	var a: Dictionary = state.armies[at]
	var parts := Regiments.split(key, men)
	var room := maxi(CampaignData.ARMY_LIMIT - a.regiments.size(), 0)
	var got := 0
	for i in mini(parts.size(), room):
		var reg: Dictionary = parts[i]
		reg.id = state.next_regiment
		state.next_regiment += 1
		a.regiments.append(reg)
		got += int(reg.men)
	return got


## Phase D Part 2 Task 3: a won battle's experience and gear. Each winning army's hero gains HERO_XP_PER_MAN x the
## men the beaten side lost (`beaten_men`), split by the winners' men (equal shares when the winners have none); a level reached
## adds to `champion.pending`. A human hero keeps its offer for the level-up panel (Campaign.level_offer), a computer hero
## picks at once (CampaignAI.pick_skill). A beaten hero's gear (`spoils`) goes to the winning hero (Heroes.wear; no
## winning hero, or a full pack, loses it).
func _award_heroes(parts: Array[Dictionary], winner: int, beaten_men: int, spoils: Array[String]) -> Array[String]:
	var said: Array[String] = []
	if winner < 0:
		return said
	var armies: Array = parts[winner].armies
	var men := 0
	for id: int in armies:
		var i := army_index(id)
		if i >= 0:
			men += Regiments.men(state.armies[i].regiments)
	for id: int in armies:
		var at := army_index(id)
		if at < 0:
			continue
		var rec: Dictionary = state.armies[at].get("champion", { })
		if rec.is_empty() or int(rec.get("wounded", 0)) > 0: # a wounded hero sat it out
			continue
		rec.won = int(rec.get("won", 0)) + 1 # a won battle for each winning hero
		var mine: float = float(Regiments.men(state.armies[at].regiments)) / men if men > 0 else 1.0 / maxi(armies.size(), 1)
		var before := int(rec.get("xp", 0))
		_hero_xp(rec, CampaignData.HERO_XP_PER_MAN * beaten_men * mine)
		if int(rec.get("xp", 0)) > before:
			said.append("%s: %d experience." % [army_name(id), int(rec.xp) - before])
		_level_up(id, rec)
	if spoils.is_empty():
		return said
	var hero_army: int = parts[winner].hero_army
	var w := army_index(hero_army) if hero_army >= 0 else -1
	if w >= 0 and state.armies[w].regiments.is_empty() and armies.size() > 1:
		# BUG-39: a winning hero whose army was wiped went home (hero_escape): the spoils go to a winner still standing
		for id: int in armies:
			var at := army_index(id)
			if at >= 0 and not state.armies[at].regiments.is_empty() and not state.armies[at].get("champion", { }).is_empty():
				w = at
				break
	var wrec: Dictionary = state.armies[w].get("champion", { }) if w >= 0 else { }
	if wrec.is_empty():
		return said # a winner with no hero (a camp, a town's garrison): the gear is lost
	for item: String in spoils:
		Heroes.wear(wrec, item)
	return said


## A hero with a level pending: a person's keeps its offer for the level-up panel (level_offer draws and stores it, so it
## survives a save), a computer's picks at once. Called after experience is added (Campaign._award_heroes, _camp_loot).
func _level_up(army: int, rec: Dictionary) -> void:
	if int(rec.get("pending", 0)) <= 0:
		return
	var at := army_index(army)
	if at < 0:
		return
	if is_human(state.armies[at].faction):
		level_offer(army)
	else:
		while int(rec.get("pending", 0)) > 0:
			var key := CampaignAI.pick_skill(self, army)
			if key == "" or not choose_skill(army, key):
				break


## Adds `gain` experience to a champion record; every level the table reaches adds one to its pending picks.
func _hero_xp(rec: Dictionary, gain: float) -> void:
	if gain <= 0.0:
		return
	rec.xp = int(rec.get("xp", 0)) + roundi(gain)
	var level := Heroes.level_for(int(rec.xp))
	while int(rec.level) < level:
		rec.level = int(rec.level) + 1
		rec.pending = int(rec.get("pending", 0)) + 1


## The skill keys army `army`'s hero may pick now (CampaignData.HERO_OFFER at most), [ ] when it has no level pending or
## the skill pool is used up (then any pending pick is cleared). The
## offer is drawn once with the campaign's rng and kept on the record (`champion.offer`), so it survives a save and a
## reopened panel shows the same choices (Review Focus 4).
func level_offer(army: int) -> Array[String]:
	var out: Array[String] = []
	var i := army_index(army)
	if i < 0:
		return out
	var rec: Dictionary = state.armies[i].get("champion", { })
	if rec.is_empty() or int(rec.get("pending", 0)) <= 0:
		return out
	if not rec.has("offer") or (rec["offer"] as Array).is_empty():
		rec["offer"] = Heroes.offer(rec, rng)
		sync_rng()
	if (rec["offer"] as Array).is_empty():
		rec.pending = 0 # the skill pool is used up: no offer, so no pick is left pending
	out.assign(rec["offer"])
	return out


## The hero of army `army` picks skill `key` from its current offer (Campaign.level_offer): it is added to the record's
## skills and one pending pick is spent. False when the army has no pending pick or `key` is not on offer.
func choose_skill(army: int, key: String) -> bool:
	var i := army_index(army)
	if i < 0:
		return false
	var rec: Dictionary = state.armies[i].get("champion", { })
	if rec.is_empty() or int(rec.get("pending", 0)) <= 0:
		return false
	if not key in level_offer(army):
		return false
	rec.skills.append(key)
	rec.pending = int(rec.pending) - 1
	rec.offer = [] # the next level (or the next pending pick) draws a fresh offer
	return true


## The story moment army `army`'s hero is due now ({ } when none): the next of its type's HERO_STORIES (the record's `story` counts
## those done) once its trigger (level, won, took) is met, and at most one a turn (`story_turn`). A gone army has no story.
func story_due(army: int) -> Dictionary:
	var i := army_index(army)
	if i < 0:
		return { }
	var rec: Dictionary = state.armies[i].get("champion", { })
	if rec.is_empty() or int(rec.get("story_turn", -1)) == state.turn:
		return { }
	var list: Array = stories.get(rec.type, [])
	if int(rec.story) >= list.size():
		return { }
	var m: Dictionary = list[int(rec.story)]
	for k: String in m.trigger:
		if int(rec.get(k, 0)) < int(m.trigger[k]):
			return { }
	return m


## Whether faction `faction` can pay story effect `e`'s gold cost (a gain or no gold always can).
func can_pay_story(faction: int, e: Dictionary) -> bool:
	return int(e.get("gold", 0)) >= 0 or int(state.factions[faction].gold) >= -int(e.gold)


## The hero of army `army` takes choice `i` of the moment that is due: its effect lands on the record (a skill past its max is
## not added), `story` +1 and no other moment this turn. False when none is due or `i` is no choice.
func choose_story(army: int, i: int) -> bool:
	var m := story_due(army)
	if m.is_empty() or i < 0 or i >= m.choices.size():
		return false
	var a: Dictionary = state.armies[army_index(army)]
	var rec: Dictionary = a.champion
	var e: Dictionary = m.choices[i].effect
	if not can_pay_story(a.faction, e):
		return false
	if e.has("trait"):
		rec.traits.append(e.trait.duplicate())
	if e.has("skill") and rec.skills.count(e.skill) < int(GameData.HERO_SKILLS[e.skill].get("max", 1)):
		rec.skills.append(e.skill)
	if e.has("item"):
		Heroes.wear(rec, e.item)
	if e.has("gold"):
		state.factions[a.faction].gold = int(state.factions[a.faction].gold) + int(e.gold)
	rec.story = int(rec.story) + 1
	rec.story_turn = state.turn
	if e.has("xp"):
		_hero_xp(rec, float(e.xp))
		_level_up(army, rec)
	return true


## The hero of army `army` puts the pack item at index `from_pack` into gear slot `slot` (phase D Part 2 Task 7; the hero
## panel calls it on a click or a drag). The item must belong to that slot. A worn item of the same slot goes back into
## the pack where the new one stood (a swap); with the slot empty the pack shrinks by one. False for an army with no hero,
## a bad index or an item of another slot.
func equip(army: int, from_pack: int, slot: String) -> bool:
	var i := army_index(army)
	if i < 0 or not slot in Heroes.SLOTS:
		return false
	var rec: Dictionary = state.armies[i].get("champion", { })
	if rec.is_empty():
		return false
	var pack: Array = rec.get("pack", [])
	if from_pack < 0 or from_pack >= pack.size():
		return false
	var item: String = pack[from_pack]
	if String(GameData.ITEMS[item].slot) != slot:
		return false
	var worn: String = String(rec.gear.get(slot, ""))
	if worn != "":
		pack[from_pack] = worn # the swap: the old item takes the new one's place in the pack
	else:
		pack.remove_at(from_pack)
	rec.gear[slot] = item
	return true


## The hero of army `army` takes the item in gear slot `slot` off and puts it into his pack. False for an army with no
## hero, an empty slot, or a full pack (Heroes.wear drops the lowest when a won item arrives, but taking one off never
## throws one away).
func unequip(army: int, slot: String) -> bool:
	var i := army_index(army)
	if i < 0 or not slot in Heroes.SLOTS:
		return false
	var rec: Dictionary = state.armies[i].get("champion", { })
	if rec.is_empty() or not rec.gear.has(slot):
		return false
	var pack: Array = rec.get("pack", [])
	if pack.size() >= CampaignData.HERO_PACK:
		return false
	pack.append(rec.gear[slot])
	rec.gear.erase(slot)
	return true


## The nearest walkable cell to `at` (at itself first) that is no town and holds no other faction's army, for an army
## that must stand somewhere with no town to go to; `at` when none is found within 6 cells.
func _free_cell_near(at: Vector2i, faction: int) -> Vector2i:
	for r in 7:
		var ring := grid.circle(at, float(r))
		ring.sort_custom(func(x: Vector2i, y: Vector2i) -> bool: return (x - at).length_squared() < (y - at).length_squared())
		for cell: Vector2i in ring:
			if grid.cost(cell) == INF or state.city_at_cell(cell) >= 0:
				continue
			var foe := false
			for id: int in state.armies_on(cell):
				if state.armies[army_index(id)].faction != faction:
					foe = true
			if not foe:
				return cell
	return at


## The beaten armies of a field battle (both sides after a draw) that are still there go to their faction's rally city and have no moves left
## this round (routing leaves survivors, and two hostile armies left on one node would fight again at once). One
## already standing on a city of its own faction stays as it is (a sally that failed, a besieger's relief).
func _retreat(ids: Array) -> void:
	for id: int in ids:
		var i := army_index(id)
		if i < 0:
			continue
		var a: Dictionary = state.armies[i]
		var city := state.city_at_cell(a.cell)
		if city >= 0 and state.cities[city].owner == a.faction:
			continue
		var rally := _rally_node(a.faction)
		if rally >= 0: # a horde holds no town: it stays where it broke
			a.cell = node_cell(rally)
		a.points = 0.0
		a.target = NO_CELL


## Gold a troop is worth: its hire price, or for a promoted type the value of the type below plus the promotion (the
## parent is the unit that lists it in its `next`).
static func unit_value(key: String) -> int:
	var u: Dictionary = GameData.UNITS[key]
	if u.has("cost"):
		return u.cost
	for k: String in GameData.UNITS:
		if key in GameData.UNITS[k].get("next", []):
			return unit_value(k) + GameData.UNITS[k].up
	return 0


## The strength of the person's side over the other's (AutoResolve.side_strength, campaign counts, gate included), a
## ratio of squared (Lanchester) strengths: 4 x the troops is odds 16. The panel always offers auto_resolve; AUTO_RESOLVE_ODDS is only the scripted bot's threshold. The person's side is the human faction in the battle;
## with two human factions (or none) it is the attacker's. INF when the other side has no strength.
func odds() -> float:
	var st := _base_setup(1.0, NO_CAP)
	var mine := _my_side()
	var other := AutoResolve.side_strength(st, 1 - mine)
	return INF if other <= 0.0 else AutoResolve.side_strength(st, mine) / other


## The person's side of the pending battle (0 attacks): see odds.
func _my_side() -> int:
	return 1 if is_human(state.pending_battle.defender_faction) and not is_human(attacker_faction()) else 0


## What calculating the pending battle would bring the person's side: {win (0 to 1), lost ([few, many] men, the middle 80 %)},
## from FORECASTS throws of dice of its own, so asking changes nothing.
func forecast() -> Dictionary:
	var st := _base_setup(1.0, NO_CAP)
	var mine := _my_side()
	var dice := RandomNumberGenerator.new()
	dice.seed = 1
	var won := 0
	var lost: Array[int] = []
	for i in FORECASTS:
		var r := AutoResolve.resolve(st, dice)
		won += int(r.winner == mine)
		var n := 0
		for key: String in r.losses[mine]:
			n += int(r.losses[mine][key]) if GameData.UNITS[key].cls != "hero" else 0
		lost.append(n)
	lost.sort()
	return { win = float(won) / FORECASTS, lost = [lost[FORECASTS / 10], lost[FORECASTS - 1 - FORECASTS / 10]] }


## Calculates the pending battle (AutoResolve at size 1, the campaign's generator) and applies it.
func auto_resolve() -> Dictionary:
	var st := battle_setup(1.0, NO_CAP)
	var r := AutoResolve.resolve(st, rng)
	sync_rng()
	return apply_result(st, r)

## The battles the current faction can start this turn (phase 9 Part 3 Task 2), best odds first: {kind ("army" | "camp" |
## "city" | "assault" | "sally"), army (id, -1 for a sally or an assault), target (foe army id, or city or camp index), cell, odds (as
## odds()), men ([mine, theirs])}. Only foes in sight count. Each attack is tried on a copy of the campaign, so the march, joining
## and siege rules are the real ones and nothing here changes.
func battle_options() -> Array[Dictionary]:
	var me := state.current
	var out: Array[Dictionary] = []
	if not is_human(me) or not state.pending_battle.is_empty():
		return out
	for city in state.cities.size():
		var s := siege_of(city)
		if not s.is_empty() and int(s.faction) == me and can_assault(city):
			_try_battle(out, "assault", -1, city, state.cities[city].cell)
		elif can_sally(city):
			_try_battle(out, "sally", -1, city, state.cities[city].cell)
	for a: Dictionary in state.armies:
		if a.faction != me or a.points <= 0.0 or can_march(a.id) != "" or besieged_city(a.id) >= 0:
			continue
		for f: Dictionary in state.armies:
			if f.faction != me and sees_army(me, f.id) and state.city_at_cell(f.cell) < 0 and _may_reach(a, f.cell):
				_try_battle(out, "army", a.id, f.id, f.cell)
		for i in state.camps.size():
			var cell: Vector2i = state.camps[i].cell
			if camp_at(cell) == i and sees_cell(me, cell) and _may_reach(a, cell):
				_try_battle(out, "camp", a.id, i, cell)
		for i in state.cities.size():
			var ct: Dictionary = state.cities[i]
			if ct.owner != me and sees_cell(me, ct.cell) and int(ct.buildings.get("wall", 0)) <= 0 and _may_reach(a, ct.cell):
				_try_battle(out, "city", a.id, i, ct.cell)
	out.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x.odds > y.odds)
	return out


## Whether army `a` might get next to `cell` this turn: a cheap test before the real one.
func _may_reach(a: Dictionary, cell: Vector2i) -> bool:
	if _cheb(a.cell, cell) <= 1:
		return true
	var cells := grid.path(a.cell, cell)
	return not cells.is_empty() and grid.path_cost(cells.slice(0, -1)) <= a.points + 0.0001


## Orders one attack of battle_options on this campaign. Returns the battle, { } when none came of it.
func start_option(o: Dictionary) -> Dictionary:
	match String(o.kind):
		"assault":
			assault(o.target)
		"sally":
			sally(o.target)
		"army":
			attack_army(o.army, o.target)
		_:
			move_army(o.army, o.cell)
	return state.pending_battle


## A copy to try an order on: its own state, the same map and grid (no order changes them).
func _trial() -> Campaign:
	var d := state.to_dict()
	d.erase("map")
	var c := Campaign.new()
	c.state = CampaignState.from_dict(d.duplicate(true))
	c.state.map = state.map
	c.grid = grid
	c.rng.state = rng.state
	return c


## What the list calls an option: "Storm Harrow", "Attack the camp".
func option_name(o: Dictionary) -> String:
	match String(o.kind):
		"army":
			return "Attack %s" % army_name(o.target)
		"camp":
			return "Attack the camp"
	var town: String = state.map.nodes[state.cities[o.target].node].city
	return { assault = "Storm %s", sally = "Sally from %s", city = "Attack %s" }[o.kind] % town


func _try_battle(out: Array[Dictionary], kind: String, army: int, target: int, cell: Vector2i) -> void:
	var o := { kind = kind, army = army, target = target, cell = cell }
	var c := _trial()
	if c.start_option(o).is_empty():
		return
	var mine := 0 if c.attacker_faction() == state.current else 1
	var men: Array[int] = []
	for side: Dictionary in c.battle_units():
		var n := 0
		for k: String in side:
			n += int(side[k])
		men.append(n)
	o.odds = c.odds()
	o.forecast = c.forecast()
	o.men = [men[mine], men[1 - mine]]
	out.append(o)


# ---- the turn loop ----


## The current faction is done: its armies with nobody in them (no troops and no champion) disband.
func end_turn() -> void:
	var towns := state.cities.filter(func(c: Dictionary) -> bool: return c.owner == state.current).size()
	state.factions[state.current].peak_towns = maxi(towns, int(state.factions[state.current].get("peak_towns", 0)))
	_disband_empty(state.current)
	state.factions[state.current].erase("told")
	if is_human(state.current):
		state.factions[state.current].seen = _foes_in_sight(state.current)
	else:
		state.factions[state.current].erase("news") # nobody reads the computer's
	state.current += 1


## The faction's armies with nobody in them (no troops and no champion) disband. Every army raised has a champion, so a
## hero-only army is not disbanded.
func _disband_empty(faction: int) -> void:
	state.armies.assign(
		state.armies.filter(
			func(a: Dictionary) -> bool:
				return a.faction != faction or not (a.regiments.is_empty() and a.hero == ""),
		)
	)


## At the start of faction `faction`'s turn every wounded hero counts down by one; at 0 he
## marches again (Campaign.hero_escape sets HERO_WOUND_TURNS).
func _wound_step(faction: int) -> void:
	for a: Dictionary in state.armies:
		if a.faction != faction:
			continue
		var rec: Dictionary = a.get("champion", { })
		if rec.is_empty():
			continue
		var w := int(rec.get("wounded", 0))
		if w > 0 and int(rec.get("wound_turn", -1)) != state.turn: # once a turn, however often advance() runs
			rec.wounded = w - 1
			rec.wound_turn = state.turn


## Runs until a person is needed: { kind = "battle", battle }, { kind = "turn", faction }, { kind = "over", winner }.
## With no human faction left to wait for it returns { kind = "round", turn } after each finished round instead.
func advance() -> Dictionary:
	while true:
		if not state.pending_battle.is_empty():
			return { kind = "battle", battle = state.pending_battle }
		if not state.march_queue.is_empty(): # a battle stopped the round change: the other armies march on (BUG-05)
			_continue_marches(false)
			continue
		var over := _check_over()
		if not over.is_empty():
			return over
		if state.current >= state.factions.size():
			_new_round()
			over = _check_over() # a city that fell in the round change: no turn for a faction that lost its last
			if not over.is_empty():
				return over
			if not state.factions.any(
				func(f):
					return f.alive and f.controller == "human",
			):
				return { kind = "round", turn = state.turn }
		var f: Dictionary = state.factions[state.current]
		if not f.alive:
			end_turn()
		else:
			_wound_step(state.current) # the wounded count down at the start of their faction's turn
			update_sight(state.current) # the faction opens its turn knowing what its armies and towns see
			if f.controller == "human":
				return { kind = "turn", faction = state.current }
			if f.controller != "idle": # the campaign lesson's foe (Tutorial) takes no turns
				CampaignAI.take_turn(self, state.current)
			end_turn()
	return { } # unreachable, keeps the parser content


## Gold a faction earns at the start of each round: every owned city and its buildings with an `income` list (the
## market), times its `pressure`.
func income(faction: int) -> int:
	var gold := 0
	var kind: String = state.factions[faction].key if faction >= 0 else ""
	var set := CampaignData.buildings_of(kind)
	for c: Dictionary in state.cities:
		if c.owner == faction:
			var city_gold := CampaignData.CITY_INCOME
			for key: String in set:
				var b: Dictionary = set[key]
				if b.has("income"):
					city_gold += int(b.income[c.buildings.get(key, 0)])
			if int(c.get("raided_by", -1)) >= 0: # a raided town pays its raider (phase 8 Part 3 Task 2)
				city_gold = floori(city_gold * (1.0 - CampaignData.RAID_INCOME_CUT))
			gold += city_gold
	return roundi(gold * pressure(faction))


## The computer's income factor (Ruling 11, design 8): 1 for a person's faction and before AI.pressure_turn, then
## AI.pressure_rate more each turn from that turn on, at most the difficulty's pressure_cap (AI_LEVELS, PLAY-12).
func pressure(faction: int) -> float:
	var ai: Dictionary = CampaignData.AI
	if faction < 0 or is_human(faction) or state.turn < ai.pressure_turn:
		return 1.0
	return minf(1.0 + ai.pressure_rate * (state.turn - ai.pressure_turn + 1), CampaignData.ai_level(state).pressure_cap)


## Troops of a faction: unit key to count, over all its armies and garrisons (heroes are not in the counts), plus the
## `extra` ones (what the computer asks "what would the upkeep be if I hired these").
func troops(faction: int, extra := { }) -> Dictionary:
	var regs := []
	for a: Dictionary in state.armies:
		if a.faction == faction:
			regs.append_array(a.regiments)
	for c: Dictionary in state.cities:
		if c.owner == faction:
			regs.append_array(c.garrison_regiments)
	return _merged([extra, Regiments.counts(regs)])


## How many troops a faction's cities support at the normal upkeep: SUPPORT_BASE each plus what its buildings with a
## `support` list give at their levels.
func support(faction: int) -> int:
	var n := 0
	var kind: String = state.factions[faction].key if faction >= 0 else ""
	var set := CampaignData.buildings_of(kind)
	for c: Dictionary in state.cities:
		if c.owner == faction:
			n += CampaignData.SUPPORT_BASE
			for key: String in set:
				var b: Dictionary = set[key]
				if b.has("support"):
					n += int(b.support[c.buildings.get(key, 0)])
	return n


## Bones a bones faction earns each round: every owned city and what its buildings with a `bones_income` list (a
## graveyard) give at their levels. 0 for a faction whose economy does not run on bones.
func bones_income(faction: int) -> int:
	var n := 0
	var kind := faction_kind(faction)
	if not CampaignData.economy(kind).get("bones", false):
		return 0
	var set := CampaignData.buildings_of(kind)
	for c: Dictionary in state.cities:
		if c.owner == faction:
			n += CampaignData.CITY_BONES
			for key: String in set:
				var b: Dictionary = set[key]
				if b.has("bones_income"):
					n += int(b.bones_income[c.buildings.get(key, 0)])
	return n


## The faction's bone store: what it has left to raise troops with (0 for a faction whose economy does not run on bones,
## and for a save from before the Dead's economy).
func bones(faction: int) -> int:
	return int(state.factions[faction].get("bones", 0)) if faction >= 0 else 0


## The faction's converts: men waiting in its pool to be placed (0 for a faction whose economy does not convert, and for a
## save from before the Cult: phase 8 Part 4 Task 1).
func converts_of(faction: int) -> int:
	return int(state.factions[faction].get("converts", 0)) if faction >= 0 else 0


## The men of `lost` (unit key to men) that can turn: living ones only, so no troop that breaks by crumbling (the Dead), no
## summoned one and no engine (read from the unit block, never a faction key).
static func convert_worth(lost: Dictionary) -> int:
	var n := 0
	for key: String in lost:
		var u: Dictionary = GameData.UNITS.get(key, { })
		if u.get("breaks", "") != "crumble" and not u.get("summoned", false) and not u.get("engine", false):
			n += int(lost[key])
	return n


## Places up to `n` of the faction's converts as free full regiments of its `convert_unit` (one regiment of
## Regiments.size_of at a time; a remainder stays in the pool) in `where`: {army = id} or {city = i}. Refused (0) for an
## army within LAND_REACH of a foe town or one with no room (CampaignData.ARMY_LIMIT regiments), a town under siege or not the
## faction's own, and a faction whose economy does not convert. Returns the men placed (phase 8 Part 4 Task 1).
func place_converts(where: Dictionary, n: int) -> int:
	var regs: Array
	var faction: int
	var room := 1 << 30
	if where.has("army"):
		var i := army_index(int(where.army))
		if i < 0 or foe_town_near(state.armies[i].cell, state.armies[i].faction, CampaignData.LAND_REACH) >= 0 or besieged_city(int(where.army)) >= 0:
			return 0
		faction = state.armies[i].faction
		if own_town_near(state.armies[i].cell, faction) < 0:
			return 0 # open country is no one's land: converts join an army near an own town
		regs = state.armies[i].regiments
		room = maxi(CampaignData.ARMY_LIMIT - regs.size(), 0)
	elif where.has("city"):
		var ct: Dictionary = state.cities[int(where.city)]
		if ct.owner < 0 or not ct.siege.is_empty():
			return 0
		faction = ct.owner
		regs = ct.garrison_regiments
	else:
		return 0
	var eco := CampaignData.economy(faction_kind(faction))
	if not eco.get("converts", false):
		return 0
	var unit: String = eco.convert_unit
	var size := Regiments.size_of(unit)
	var men := mini(floori(float(mini(n, converts_of(faction))) / size), room) * size
	if men <= 0:
		return 0
	regs.append_array(state.new_regiments({ unit: men }))
	state.factions[faction].converts = converts_of(faction) - men
	return men


## The faction's meat store: what a horde has to feed its troops with (0 for a faction whose economy does not run on meat,
## and for a save from before the Beasts' plunder: phase 8 Part 3 Task 2).
func meat(faction: int) -> int:
	return int(state.factions[faction].get("meat", 0)) if faction >= 0 else 0


## The bones one regiment of `key` of `men` men costs a bones faction: its `bones` price a man (GameData.UNITS).
func bone_price(key: String, men: int) -> int:
	return int(GameData.UNITS[key].get("bones", 0)) * men


## The men a faction's `binding` buildings let it hold: every owned city and what its buildings with a `binding` list (the
## Dead's keep and graveyards) give at their levels. 0 for a faction whose economy has no binding rule.
func binding(faction: int) -> int:
	var n := 0
	var kind := faction_kind(faction)
	if not CampaignData.economy(kind).get("binding", false):
		return 0
	var set := CampaignData.buildings_of(kind)
	for c: Dictionary in state.cities:
		if c.owner == faction:
			for key: String in set:
				var b: Dictionary = set[key]
				if b.has("binding"):
					n += int(b.binding[c.buildings.get(key, 0)])
	return n


## The faction's troops, all men of its armies and garrisons together (heroes are not troops and do not count): the men a
## bones faction's `binding` cap is measured against (Campaign.can_recruit).
func bound(faction: int) -> int:
	return men(troops(faction))


## The armour a faction's buildings add to its troops in battle: the highest, over its cities, of what its buildings with
## an `armour` list give at their levels (faction-wide, Ruling 14). 0 for no faction (-1).
func armour(faction: int) -> int:
	var best := 0
	if faction < 0: # an unowned city: no faction, no smithy
		return 0
	var set := CampaignData.buildings_of(state.factions[faction].key)
	for c: Dictionary in state.cities:
		if c.owner == faction:
			var n := 0
			for key: String in set:
				var b: Dictionary = set[key]
				if b.has("armour"):
					n += int(b.armour[c.buildings.get(key, 0)])
			best = maxi(best, n)
	return best


## What the faction's troops weigh against `support`: each counts its unit's `food` (default 1). 0 for a faction whose
## economy has no food rule (the Dead eat bones, not bread: phase 8 Part 2), so nothing ever starves its troops.
func feed(faction: int, extra := { }, counts := { }) -> float:
	if not CampaignData.economy(faction_kind(faction)).get("food", true):
		return 0.0
	var f := 0.0
	var all := counts if not counts.is_empty() else troops(faction, extra) # `counts`: troops() already made (OPT-14)
	for k: String in all:
		f += all[k] * float(GameData.UNITS[k].get("food", 1.0))
	return f


## The meat faction `faction` eats this round as its armies stand now (see _eat); 0 for one whose economy has no meat rule.
func meat_due(faction: int) -> int:
	if faction < 0 or not CampaignData.economy(faction_kind(faction)).get("meat", false):
		return 0
	var men := 0
	for a: Dictionary in state.armies:
		if a.faction == faction and not in_foe_land(a.id):
			men += Regiments.men(a.regiments)
	return ceili(men * CampaignData.HORDE_EAT / 100.0)


## A meat faction's horde eats each round (phase 8 Part 3 Task 2): an army in foe land eats free (Campaign.in_foe_land),
## any other costs HORDE_EAT meat per 100 men. When the store covers it the meat is spent; when it does not the store is
## emptied and every hungry army loses HORDE_STARVE of each troop type (at least one man a type stays, so one starve tick
## never wipes an army: Review Focus 2). Nothing for a faction whose economy has no meat rule.
func _eat(faction: int) -> void:
	var cost := meat_due(faction)
	if cost == 0:
		return
	if meat(faction) >= cost:
		state.factions[faction].meat = meat(faction) - cost
		return
	state.factions[faction].meat = 0
	for a: Dictionary in state.armies:
		if a.faction != faction or in_foe_land(a.id):
			continue
		var counts := Regiments.counts(a.regiments)
		for key: String in counts:
			var full := int(counts[key])
			if full <= 1:
				continue # a lone man is left: a starve tick never wipes a stack
			Regiments.take_losses(a.regiments, key, clampi(ceili(full * CampaignData.HORDE_STARVE), 1, full - 1))


## Gold a faction pays each round. Per troop type over the whole faction, ceil(count / 10) tens pay the type's `upkeep`;
## what `feed` weighs above `support` pays OVER_SUPPORT_UPKEEP times (the types share the excess in proportion, rounded up in all).
## Each army's hero adds its own part (Campaign.hero_upkeep): a hero with no troops pays HERO_UPKEEP, and the `upkeep`
## effect takes that share off the army's own troops' upkeep. A faction whose economy has `upkeep = false` (the Dead)
## pays nothing for its troops, its heroes' own upkeep alone.
func upkeep(faction: int, extra := { }) -> int:
	var total := 0.0
	if CampaignData.economy(faction_kind(faction)).get("upkeep", true):
		var all := troops(faction, extra)
		var load := feed(faction, extra, all)
		if load > 0.0:
			var base := 0.0
			for k: String in all:
				base += ceili(all[k] / 10.0) * float(GameData.UNITS[k].get("upkeep", 0.0))
			var over := maxf(0.0, load - support(faction))
			total = base * (load + (CampaignData.OVER_SUPPORT_UPKEEP - 1) * over) / load
	for a: Dictionary in state.armies:
		if a.faction == faction:
			total += hero_upkeep(a)
	return maxi(0, ceili(total - 0.000001))


## One army's own upkeep a turn: its regiments at the base rate and its hero (the faction's total adds the
## over-support cost on top, see upkeep). 0 for a faction whose economy pays no upkeep, apart from the hero.
func army_upkeep(id: int) -> int:
	var a: Dictionary = state.armies[army_index(id)]
	var total := hero_upkeep(a)
	if CampaignData.economy(faction_kind(a.faction)).get("upkeep", true):
		var all := Regiments.counts(a.regiments)
		for k: String in all:
			total += ceili(all[k] / 10.0) * float(GameData.UNITS[k].get("upkeep", 0.0))
	return maxi(0, ceili(total - 0.000001))


## Pays the round's upkeep from gold plus income. Short of it, gold goes to 0 and the troops desert (a faction whose
## economy has no upkeep never deserts: its troops are the faction's bones, not hired men).
func _pay(faction: int) -> void:
	var f: Dictionary = state.factions[faction]
	f.gold += income(faction) - upkeep(faction)
	if f.gold < 0:
		f.gold = 0
		if CampaignData.economy(faction_kind(faction)).get("upkeep", true):
			_desert(faction)


## Every army and garrison of the faction loses DESERT_SHARE of each troop type, rounded up (at least one troop of a
## type that has any, so a small stack is not immortal; a stack of 20 or fewer loses one). Heroes are not in the counts.
func _desert(faction: int) -> void:
	stats.deserted[faction] = stats.deserted.get(faction, 0) + 1
	var stacks: Array = []
	for a: Dictionary in state.armies:
		if a.faction == faction:
			stacks.append(a.regiments)
	for c: Dictionary in state.cities:
		if c.owner == faction:
			stacks.append(c.garrison_regiments)
	for regs: Array in stacks:
		var counts := Regiments.counts(regs)
		for k: String in counts:
			Regiments.take_losses(regs, k, ceili(counts[k] * CampaignData.DESERT_SHARE))
	_disband_empty(faction) # an army deserted empty is no defender or besieger this round


## The weather the pending battle is fought in: a siege or a sally takes the town's region, a field battle its cell.
func pending_weather() -> String:
	var pb: Dictionary = state.pending_battle
	return weather_at(state.cities[pb.city].cell if pb.get("city", -1) >= 0 else pb.get("cell", NO_CELL))


## The season of the current round: CampaignData.SEASONS in turn, TURNS_PER_SEASON rounds each, spring at turn 1 (phase 10 Part 3).
func season(turn := -1) -> String:
	var t := state.turn if turn < 0 else turn
	return CampaignData.SEASONS[((t - 1) / CampaignData.TURNS_PER_SEASON) % CampaignData.SEASONS.size()]


## The GameData.WEATHER key on `cell` this round ("clear" off the map).
func weather_at(cell: Vector2i) -> String:
	return grid.weather_at(cell)


## The key the next round brings on `cell`: the forecast every faction can read.
func forecast_at(cell: Vector2i) -> String:
	var next: Array = state.weather.get("next", [])
	return String(next[grid.region_of(cell)]) if grid.inside(cell) and not next.is_empty() else "clear"


## A new campaign (or a save from before weather) opens clear with the forecast rolled; a saved weather is used as it is.
func _ensure_weather() -> void:
	var n := grid.regions(CampaignData.WEATHER_REGION)
	if state.weather.get("now", []).size() != n.x * n.y or state.weather.get("next", []).size() != n.x * n.y:
		var now: Array[String] = []
		now.resize(n.x * n.y)
		now.fill("clear")
		state.weather = { now = now, next = _roll_weather(state.turn + 1) }
	_set_grid_weather()


## A round starts: the forecast is the weather and a new forecast is rolled.
func _turn_weather() -> void:
	state.weather = { now = state.weather.next, next = _roll_weather(state.turn + 1) }
	_set_grid_weather()


func _set_grid_weather() -> void:
	var now: Array[String] = []
	now.assign(state.weather.now)
	grid.set_weather(CampaignData.WEATHER_REGION, now)


## The weather of every region in round `turn`: a weighted draw from CampaignData.WEATHER_ODDS[season][the region's commonest
## ground]. It uses its own generator seeded from the campaign seed and the round, so the same seed gives the same skies
## and the campaign's own rng (heroes, battles) is not moved.
func _roll_weather(turn: int) -> Array[String]:
	var r := RandomNumberGenerator.new()
	r.seed = hash([state.seed, turn])
	var odds: Dictionary = CampaignData.WEATHER_ODDS[season(turn)]
	var out: Array[String] = []
	for ground: String in _region_grounds():
		var table: Dictionary = odds.get(ground, odds.plain)
		var total := 0.0
		for k: String in table:
			total += float(table[k])
		var pick := r.randf() * total
		var kind := "clear"
		for k: String in table:
			kind = k
			pick -= float(table[k])
			if pick < 0.0:
				break
		out.append(kind)
	return out


## The commonest MAP_TERRAIN ground of each weather region (never saved: the land does not change).
func _region_grounds() -> Array[String]:
	if not _region_ground.is_empty():
		return _region_ground
	var side := CampaignData.WEATHER_REGION
	var n := grid.regions(side)
	for ry in n.y:
		for rx in n.x:
			var seen := { }
			for y in range(ry * side, mini((ry + 1) * side, grid.size.y)):
				for x in range(rx * side, mini((rx + 1) * side, grid.size.x)):
					var g := grid.ground_at(Vector2i(x, y))
					seen[g] = int(seen.get(g, 0)) + 1
			var best := "plain"
			var most := -1
			for g: String in seen:
				if int(seen[g]) > most:
					best = g
					most = int(seen[g])
			_region_ground.append(best)
	return _region_ground


func _new_round() -> void:
	_sync_sieges()
	state.turn += 1
	state.current = 0
	_turn_weather()
	_drop_sight() # a new turn: the fog cache is worked out afresh
	for i in state.factions.size():
		if state.factions[i].alive:
			_pay(i)
			var earned := bones_income(i) # a bones faction's graveyards (phase 8 Part 2): nothing for the others
			if earned > 0:
				state.factions[i].bones = bones(i) + earned
			_coal_round(i) # what the Crown's machines burnt and its mines gave (note 72)
			refill(i)
			_eat(i) # a horde feeds on its meat, free in foe land (phase 8 Part 3 Task 2)
	for c: Dictionary in state.cities:
		var kind: String = state.factions[c.owner].key if c.owner >= 0 else ""
		var gate_max: float = CampaignData.building(kind, "wall").gate_hp[c.buildings.get("wall", 0)]
		if c.siege.is_empty() and not c.get("ruin", false): # no repair under siege; a ruin has no gate
			c.gate_hp = minf(c.gate_hp + CampaignData.GATE_REPAIR, gate_max)
		if c.building.is_empty():
			continue
		c.building.turns_left -= 1
		if c.building.turns_left <= 0:
			c.buildings[c.building.key] = c.buildings.get(c.building.key, 0) + 1
			if c.owner >= 0:
				_tell(c.owner, "%s: %s level %d built." % [map().nodes[c.node].city, CampaignData.building(kind, c.building.key).name, c.buildings[c.building.key]], c.cell, "town")
			if c.building.key == "wall": # a new gate at the new level's full strength
				c.gate_hp = CampaignData.building(kind, "wall").gate_hp[c.buildings.wall]
			c.building = { }
			assign_places()
	for c: Dictionary in state.cities: # a raid marks a town for the one turn it pays off, then it is forgotten
		c.raided_by = -1
	for a: Dictionary in state.armies: # a horde camp grows and builds only while its army stays encamped (phase 8 Part 3)
		var camp: Dictionary = a.get("camp", { })
		if camp.is_empty() or not camp.get("encamped", false):
			continue
		camp.growth = int(camp.get("growth", 0)) + CampaignData.CAMP_GROWTH
		camp.level = CampaignData.camp_level(int(camp.growth))
		var build: Dictionary = camp.get("building", { })
		if not build.is_empty():
			build.turns_left -= 1
			if build.turns_left <= 0:
				camp.buildings[build.key] = int(camp.buildings.get(build.key, 0)) + 1
				camp.building = { }
	_siege_round()
	for a: Dictionary in state.armies:
		a.points = army_points(a)
	# a person confirms his own standing marches in his turn (march_on; owner 2026-12-22)
	state.march_queue.assign(
		state.armies.filter(func(a: Dictionary) -> bool: return not is_human(a.faction)).map(func(a: Dictionary) -> int: return a.id)
	)
	_continue_marches(false)


## Whether army `id` has a march or attack order from before that it has not finished.
func has_order(id: int) -> bool:
	var a: Dictionary = state.armies[army_index(id)]
	return a.target != NO_CELL or a.target_army != -1


## Whether army `id` has such an order and can go on with it now: the points left pay for the next step, or its foe stands
## beside it. Less than a whole step can be left over, which the screens show as 0 moves.
func can_march_on(id: int) -> bool:
	var a: Dictionary = state.armies[army_index(id)]
	if not has_order(id) or a.points <= 0.0:
		return false
	var fi := army_index(a.target_army) if a.target_army != -1 else -1
	var to: Vector2i = state.armies[fi].cell if fi >= 0 and sees_army(a.faction, a.target_army) else a.target
	if to == NO_CELL:
		return false
	if _contact(a, to, a.target_army, fi >= 0) >= 0:
		return true
	var ends: Array[int] = plan(id, to).ends
	return not ends.is_empty() and ends[0] > 0


## The person confirms army `id`'s standing order: it goes on with this turn's points.
func march_on(id: int) -> void:
	state.march_queue.assign([id])
	_continue_marches(false)


## Army `id` drops its standing order and stays.
func cancel_march(id: int) -> void:
	var a: Dictionary = state.armies[army_index(id)]
	a.target = NO_CELL
	a.target_army = -1


## A computer army's order longer than one turn goes on by itself (a person's through march_on): every army with a target (or an attack order) marches on until a
## battle is pending. An attack order follows its foe while it is in sight, marches to the last cell it was seen on and
## clears once out of sight, and clears at once when the foe is gone.
func _continue_marches(fresh := true) -> void:
	if fresh:
		state.march_queue.assign(state.armies.map(func(a: Dictionary) -> int: return a.id))
	while not state.march_queue.is_empty():
		if not state.pending_battle.is_empty():
			return # the rest of the queue waits: advance() resumes it when the battle is resolved (BUG-05)
		var id: int = state.march_queue.pop_front()
		var i := army_index(id)
		if i < 0:
			continue
		var a: Dictionary = state.armies[i]
		if a.target_army != -1:
			if army_index(a.target_army) < 0:
				a.target_army = -1
				a.target = NO_CELL
				continue
			if sees_army(a.faction, a.target_army):
				attack_army(id, a.target_army)
			elif a.target != NO_CELL: # out of sight: march to the last cell it was seen on, then clear
				_walk(id, a.target, -1)
				if a.target == NO_CELL:
					a.target_army = -1
			else:
				a.target_army = -1
		elif a.target != NO_CELL:
			_walk(id, a.target, -1)


## A fallen hero's way back: his faction's home city, or its first city if another holds the home.
func _rally_node(faction: int) -> int:
	var home: int = state.factions[faction].home
	var at := state.city_at(home)
	if at >= 0 and state.cities[at].owner == faction:
		return home
	for c: Dictionary in state.cities:
		if c.owner == faction:
			return c.node
	return -1 # no town of its own (a horde): nowhere to fall back to


## Marks factions without a city dead (their armies go) -- but a horde lives while any of its armies stands, town or none
## (phase 8 Part 3) -- then looks for a loss (a human faction is out: no town left, or a horde's last army is gone; its
## home town alone does not count) or a win (the last faction alive). Returns { kind = "over", winner } or { }.
func _check_over() -> Dictionary:
	var owned := { }
	for c: Dictionary in state.cities:
		owned[c.owner] = true
	for i in state.factions.size():
		if state.factions[i].alive and not owned.has(i):
			if is_horde(i) and _has_army(i):
				continue # a horde with no town is out only when its last army is (Review Focus 1)
			state.factions[i].alive = false
			state.armies.assign(
				state.armies.filter(
					func(a):
						return a.faction != i,
				)
			)
	for i in state.factions.size():
		var f: Dictionary = state.factions[i]
		if f.controller != "human":
			continue
		if not f.alive: # owner rule (BUG-03): out only with no town left (a horde: no army), a lost home alone is not the end
			return { kind = "over", winner = _strongest() }
	for i in state.factions.size():
		if not state.factions[i].alive:
			continue
		var others := false # another alive faction still fights: only the last one standing wins
		for j in state.factions.size():
			if j != i and state.factions[j].alive:
				others = true
				break
		if others:
			continue
		if is_horde(i) or (owned.has(i) and owned.keys().all(
				func(k):
					return k == i or k == -1,
			)):
			return { kind = "over", winner = i }
	return { }


## Whether any army of `faction` with troops stands on the map (a horde lives while one does; its main hero alone,
## beaten and wounded, does not).
func _has_army(faction: int) -> bool:
	for a: Dictionary in state.armies:
		if a.faction == faction and not a.regiments.is_empty(): # a beaten main hero alone does not keep a horde alive
			return true
	return false


## The alive faction holding the most towns, -1 when none: the winner named when a person's horde is out with no town to
## name its conqueror.
func _strongest() -> int:
	var best := -1
	var best_n := -1
	for i in state.factions.size():
		if not state.factions[i].alive:
			continue
		var n := 0
		for c: Dictionary in state.cities:
			n += 1 if c.owner == i else 0
		if n > best_n:
			best_n = n
			best = i
	return best
