class_name CampaignState
extends RefCounted
## Everything a campaign is, as plain data, so it saves as one Dictionary. No rules here (see Campaign).
## factions: {key (GameData.FACTIONS), controller ("human"|"ai"), gold, home (map node), alive, bones (phase 8 Part 2,
##   0 for a faction whose economy does not run on bones and for a save from before it), meat (phase 8 Part 3 Task 2, the
##   Beasts' second store, 0 for a faction whose economy does not run on meat and for a save from before it), converts (phase 8
##   Part 4 Task 1, the Cult's pool of men waiting to be placed, 0 for any other economy and for a save from before it)}. Only while
##   there is something in them: news (lines not read yet), told (lines read this turn), seen (foes in sight at the end of its last turn).
## difficulty: a CampaignData.AI_LEVELS key (phase 8 Part 1), the level the computer decides at ("normal" by default).
## cities: {node (map node), cell (Vector2i on the land grid), owner (factions index, -1 = nobody), size, buildings (key to level), gate_hp (gate hit points,
##   kept between battles, repaired each round),
##   slots (building key to the index of its place in CityLayouts places, given when first asked: Campaign.place_of),
##   building ({key, turns_left} or {}), garrison_regiments (regiments {id, key, men}, phase E), food (rounds of food left, CampaignData.FOOD at most),
##   ruin (true for a town a horde burned: a neutral ruin no buildings stand in, Campaign._burn, phase 8 Part 3 Task 2),
##   raided_by (the factions index that raided this town this turn, -1 = none: its income is cut, Campaign.raid),
##   siege ({} or {faction, armies (ids of the besieging armies, all standing on the city's cell), turns, ladder_points, men (the besiegers' strength when it began)}),
##   sally_turn (the round the city last sallied, -1 = never: one sally per round)}.
## armies: {id, faction (factions index), hero (the champion's unit key), champion (a Heroes record), regiments (regiments
##   {id, key, men}, phase E: men of one troop key, at most Regiments.size_of), cell, points (movement points left this
##   turn), target (Vector2i, Campaign.NO_CELL = none), target_army (id, -1 = none),
##   camp ({level, buildings (key to level), growth, encamped, building ({key, turns_left})} for an army of a faction whose
##   economy runs a horde (Campaign.is_horde); { } for every other army: phase 8 Part 3 Task 1)}.
## next_regiment: the id the next new regiment gets (ids are unique over every army and garrison).
## camps: the neutral camps (phase D Part 2 Task 4), {id, cell, regiments ({id, key, men}), loot, beaten}: built from the
##   map's `camps` on a new campaign and never moved. known_camps: per faction, a camp index to Campaign.camp_seen as last
##   in sight (Campaign.update_sight), like known_cities.
## seen / known_cities / last_seen: the fog of war per faction (Campaign.update_sight; phase D Task 4).
## map: the fixed CampaignData.MAP for now (nodes with pos / city / ground, roads, seed); a save from before it existed loads
##   with it, because a missing key keeps this default.
## Every script variable is saved: to_dict and from_dict walk them, so a new one is saved without more code.

var turn := 1
var seed := 0
var rng_state := 0 # state of the campaign's RandomNumberGenerator, kept so a loaded campaign goes on the same way
var current := 0 # factions index whose turn it is
## weather (phase 10 Part 3, save version 12): { now: Array of GameData.WEATHER keys, next: the same } one per weather region
## (CampaignData.WEATHER_REGION cells square, row by row); { } = not rolled yet (a save of version 11, a new state), Campaign
## opens it clear with the forecast rolled. `next` becomes `now` at each round's start and a new `next` is rolled.
var weather := { }
var difficulty := "normal" # a CampaignData.AI_LEVELS key: how the computer decides (phase 8 Part 1; never more resources)
var factions: Array[Dictionary] = []
var cities: Array[Dictionary] = []
var armies: Array[Dictionary] = []
var next_army_id := 0
var next_regiment := 1
var map: Dictionary = CampaignData.MAP.duplicate(true)
var pending_battle := { }
## Armies whose multi-turn march has not yet run this round change, in order: a battle that stops the round change
## leaves the rest here, and Campaign.advance() lets them march once it is resolved (BUG-05). Empty between rounds.
var march_queue: Array[int] = []
var move_log: Array[Dictionary] = [] # {army, faction, cells, end}: the walks since the last take_moves, for the view only (never saved)
## Fog of war (phase D Task 4), one entry per faction: `seen` has one byte per grid cell (1 = seen before),
## `known_cities` maps a city index to Campaign.city_seen as last in sight, `known_camps` a camp index to Campaign.camp_seen,
## and `last_seen` maps a foe army id to Campaign.army_seen as last in sight. Filled and refreshed by Campaign.update_sight.
var seen: Array[PackedByteArray] = []
var known_cities: Array[Dictionary] = []
var known_camps: Array[Dictionary] = []
var last_seen: Array[Dictionary] = []
## The neutral camps (phase D Part 2 Task 4): {id, cell, regiments, loot, beaten}. Built from the map on a new campaign.
var camps: Array[Dictionary] = []


## A new campaign from CampaignData.START.
static func create(campaign_seed: int) -> CampaignState:
	var s := CampaignState.new()
	s.seed = campaign_seed
	var rng := RandomNumberGenerator.new()
	rng.seed = campaign_seed
	s.rng_state = rng.state
	for f: Dictionary in CampaignData.START.factions:
		s.factions.append(f.merged({ alive = true, bones = CampaignData.start_bones(String(f.key)), meat = 0, converts = 0, coal = CampaignData.start_coal(String(f.key)) }))
	var grid := MapGrid.of(s.map)
	for c: Dictionary in CampaignData.START.cities:
		s.add_city(c, grid)
	for a: Dictionary in CampaignData.START.armies:
		s.add_army(a.merged({ main = true }), grid) # the start armies' heroes are their factions' main heroes
	return s


## Adds a city from {node, owner, size, buildings, garrison (unit key to count)} with the fields every city starts with;
## the garrison becomes its regiments. `grid` gives the city its cell; without one the cell comes from the map itself.
## `hire_offer` is the hero types this city's owner was offered this turn (Campaign.hire_offer), { } until it is asked for.
func add_city(c: Dictionary, grid: MapGrid = null) -> void:
	var owner: int = c.get("owner", -1)
	var kind: String = factions[owner].key if owner >= 0 and owner < factions.size() else ""
	var gate_hp: float = CampaignData.building(kind, "wall").gate_hp[c.buildings.get("wall", 0)]
	var city := c.duplicate(true)
	if not city.has("cell"):
		var g := grid if grid != null else MapGrid.of(map)
		city.cell = g.town_cell(map, int(city.node))
	city.garrison_regiments = new_regiments(city.get("garrison", { }))
	city.erase("garrison")
	cities.append(
		city.merged(
			{
				building = { },
				slots = { },
				gate_hp = gate_hp,
				food = CampaignData.FOOD[c.size],
				ruin = false,
				raided_by = -1,
				siege = { },
				sally_turn = -1,
				hire_offer = { },
			}
		)
	)


## Adds an army from {faction, hero, cell, units (unit key to count)} (and `name` for the champion, and a ready-made
## `champion` record) with the fields every army starts with; the units become its regiments and every army gets a
## champion (a Heroes record, the faction's first hero type when none is given). A `node` instead of a `cell` is
## converted with `grid`.
func add_army(a: Dictionary, grid: MapGrid = null) -> void:
	var fresh := {
		id = next_army_id,
		hero = "",
		points = CampaignData.ARMY_POINTS,
		target = Vector2i(-1, -1),
		target_army = -1,
	}
	var army := fresh.merged(a.duplicate(true), true)
	if army.has("node"):
		if not army.has("cell"):
			var g := grid if grid != null else MapGrid.of(map)
			army.cell = g.town_cell(map, int(army.node))
		army.erase("node")
	army.champion = _champion_of(army)
	army.hero = army.champion.get("type", "")
	army.erase("name")
	army.erase("main")
	army.regiments = new_regiments(army.get("units", { }))
	army.erase("units")
	if not army.has("camp"): # a horde faction's army carries its camp (phase 8 Part 3); no other does
		army.camp = _default_camp(int(army.faction))
	armies.append(army)
	next_army_id += 1


## The camp record an army of `faction` starts with: a horde faction's armies carry one (level 1, its core building, no
## growth, not encamped); every other faction's armies carry none. Phase 8 Part 3 Task 1. `kind` and the core's key come
## from the faction's data, never a literal.
func _default_camp(faction: int) -> Dictionary:
	if faction < 0 or faction >= factions.size():
		return { }
	var kind: String = factions[faction].key
	if not CampaignData.economy(kind).get("horde", false):
		return { }
	var camp := { level = 1, buildings = { }, growth = 0, encamped = false, building = { } }
	var core := CampaignData.camp_core(kind)
	if core != "":
		camp.buildings[core] = 1
	return camp


## The champion record of an army being added: the one it already carries, else a new one of `hero`'s type (the faction's
## first hero type when it is not one of them) named `name`, else the faction's next free CAPTAIN_NAMES entry (the hero
## type's own name for a faction with none). { } for a faction with no hero types at all.
func _champion_of(a: Dictionary) -> Dictionary:
	var given: Variant = a.get("champion", { })
	if given is Dictionary and not given.is_empty():
		return given.duplicate(true)
	var key: String = factions[a.faction].key
	if not GameData.FACTIONS.has(key):
		return { }
	var heroes: Array = GameData.FACTIONS[key].heroes
	var type: String = a.get("hero", "")
	if type == "" or not type in heroes:
		type = heroes[0] if not heroes.is_empty() else ""
	if type == "":
		return { }
	var name: String = a.get("name", "")
	if name == "":
		var names: Array = CampaignData.CAPTAIN_NAMES.get(key, [])
		name = names[next_army_id % names.size()] if not names.is_empty() else GameData.UNITS[type].name
	var rec := Heroes.new_record(type, name)
	rec.main = bool(a.get("main", false))
	return rec


## The neutral camps from a map's `camps` list (phase D Part 2 Task 4): {id, cell, regiments, loot, beaten}, the camps'
## guards cut into new regiments. Called for a new campaign; a loaded save keeps its own camps.
func add_camps(map: Dictionary) -> void:
	for camp: Dictionary in map.get("camps", []):
		camps.append(
			{
				id = camps.size(),
				cell = camp.get("cell", Vector2i(-1, -1)),
				regiments = new_regiments(camp.get("units", { })),
				loot = (camp.get("loot", { }) as Dictionary).duplicate(true),
				beaten = false,
			}
		)


## `counts` (unit key to men) as new regiments (Regiments.from_counts), each with the next free id.
func new_regiments(counts: Dictionary) -> Array[Dictionary]:
	var regs := Regiments.from_counts(counts)
	for r in regs:
		r.id = next_regiment
		next_regiment += 1
	return regs


func to_dict() -> Dictionary:
	var d := { }
	for k in _fields():
		if k == "move_log": # the view's own log, rebuilt every turn: never saved
			continue
		var v: Variant = get(k)
		d[k] = v.duplicate(true) if v is Array or v is Dictionary else v
	return d


## Missing keys keep their defaults; so do army fields added since CampaignData.SAVE_OLDEST (SaveGame itself loads from SAVE_LOADABLE only). A state from before
## regiments (save version 6 and older) is converted first (migrate_regiments, in `d` itself).
static func from_dict(d: Dictionary) -> CampaignState:
	migrate_regiments(d)
	var s := CampaignState.new()
	for k in s._fields():
		if k == "move_log" or not d.has(k):
			continue
		var v: Variant = d[k]
		if v is Array:
			(s.get(k) as Array).assign(v.duplicate(true)) # keeps the typed array
		else:
			s.set(k, v.duplicate(true) if v is Dictionary else v)
	var mains := { } # factions that have a main hero already (a version 11 save), else the lowest army id gets it
	for a in s.armies:
		var rec: Variant = a.get("champion", { })
		if not (rec is Dictionary) or rec.is_empty():
			a.champion = s._champion_of(a)
			a.hero = a.champion.get("type", "")
		if a.champion.get("main", false):
			mains[a.faction] = true
		if not a.has("camp"): # a save from before the horde: give the army its camp (or none) again
			a.camp = s._default_camp(int(a.faction))
	var by_id := s.armies.duplicate() # the lowest army id of a faction becomes its main hero, whatever the array order
	by_id.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return int(x.id) < int(y.id))
	for a in by_id: # version 10 and older: the part 2 hero fields (phase 9 Part 2 Task 1)
		var rec: Dictionary = a.champion
		if rec.is_empty():
			continue
		var fresh := Heroes.new_record(rec.type, "")
		fresh.main = not mains.has(a.faction)
		if not rec.has("main"):
			mains[a.faction] = true
		rec.merge(fresh) # only what is missing: a field already there wins
	for f: Dictionary in s.factions:
		f.bones = int(f.get("bones", 0)) # a save from before the Dead's economy (phase 8 Part 2): no bones
		f.meat = int(f.get("meat", 0)) # a save from before the Beasts' plunder (phase 8 Part 3 Task 2): no meat
		f.converts = int(f.get("converts", 0)) # a save from before the Cult's converts (phase 8 Part 4 Task 1): none
		f.coal = int(f.get("coal", 0)) # a save from before the Crown's coal (note 72): none
	for c: Dictionary in s.cities:
		c.ruin = bool(c.get("ruin", false)) # a save from before the burn (phase 8 Part 3 Task 2): not a ruin
		c.raided_by = int(c.get("raided_by", -1)) # ... and not raided
	if s.camps.is_empty() and s.map.has("camps"): # a save from before the camps: fill them from the map
		s.add_camps(s.map)
	return s


## Converts a whole saved state Dictionary (as to_dict makes and SaveGame._read returns) from the old unit-count maps
## to regiments: every army's `units` becomes `regiments`, every city's `garrison` becomes `garrison_regiments`, each
## regiment `{id, key, men}` from Regiments.from_counts, ids counted once over the armies then the cities. Erases the
## old key and sets `d.next_regiment` to the next free id (1 when there are none). An entry that already has its new
## key is left as it is, so running this again on a converted state changes nothing.
static func migrate_regiments(d: Dictionary) -> void:
	var next_id: int = d.get("next_regiment", 1)
	for a: Dictionary in d.get("armies", []):
		next_id = _to_regiments(a, "units", "regiments", next_id)
	for c: Dictionary in d.get("cities", []):
		next_id = _to_regiments(c, "garrison", "garrison_regiments", next_id)
	d.next_regiment = next_id


## Gives `entry` the new key built from the old one (only when the old key is there and the new one is not), numbering
## its regiments from `next_id` on; returns the new next free id.
static func _to_regiments(entry: Dictionary, old_key: String, new_key: String, next_id: int) -> int:
	if not entry.has(old_key):
		return next_id
	if entry.has(new_key):
		entry.erase(old_key)
		return next_id
	var regs: Array[Dictionary] = Regiments.from_counts(entry[old_key])
	for r: Dictionary in regs:
		r.id = next_id
		next_id += 1
	entry[new_key] = regs
	entry.erase(old_key)
	return next_id


## The cities index at a map node, -1 if none.
func city_at(node: int) -> int:
	for i in cities.size():
		if cities[i].node == node:
			return i
	return -1


## The index of the city standing on a land cell, -1 if none.
func city_at_cell(cell: Vector2i) -> int:
	for i in cities.size():
		if cities[i].cell == cell:
			return i
	return -1


## The ids (not indices) of the armies standing on a land cell.
func armies_on(cell: Vector2i) -> Array[int]:
	var ids: Array[int] = []
	for a in armies:
		if a.cell == cell:
			ids.append(a.id)
	return ids


func _fields() -> Array[String]:
	var names: Array[String] = []
	for p in get_property_list():
		if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			names.append(p.name)
	return names
