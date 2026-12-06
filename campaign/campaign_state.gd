class_name CampaignState
extends RefCounted
## Everything a campaign is, as plain data, so it saves as one Dictionary. No rules here (see Campaign).
## factions: {key (GameData.FACTIONS), controller ("human"|"ai"), gold, home (map node), alive}.
## cities: {node (map node), owner (factions index, -1 = nobody), size, buildings (key to level), gate_hp (gate hit points,
##   kept between battles, repaired each round),
##   slots (building key to the index of its place in CityLayouts places, given when first asked: Campaign.place_of),
##   building ({key, turns_left} or {}), garrison_regiments (regiments {id, key, men}, phase E), food (rounds of food left, CampaignData.FOOD at most),
##   siege ({} or {faction, armies (ids of the besieging armies, all standing on the city's node), turns, ladder_points, men (the besiegers' strength when it began)}),
##   sally_turn (the round the city last sallied, -1 = never: one sally per round)}.
## armies: {id, faction (factions index), hero (unit key or ""), hero_back (turn the fallen hero returns, 0 = none),
##   regiments (regiments {id, key, men}, phase E: men of one troop key, at most Regiments.size_of), node, moves_left, target (map node, -1 = none),
##   leader (a raised army's captain, "" = none)}.
## next_regiment: the id the next new regiment gets (ids are unique over every army and garrison).
## map: the fixed CampaignData.MAP for now (nodes with pos / city / ground, roads, seed); a save from before it existed loads
##   with it, because a missing key keeps this default.
## Every script variable is saved: to_dict and from_dict walk them, so a new one is saved without more code.

var turn := 1
var seed := 0
var rng_state := 0 # state of the campaign's RandomNumberGenerator, kept so a loaded campaign goes on the same way
var current := 0 # factions index whose turn it is
var factions: Array[Dictionary] = []
var cities: Array[Dictionary] = []
var armies: Array[Dictionary] = []
var next_army_id := 0
var next_regiment := 1
var map: Dictionary = CampaignData.MAP.duplicate(true)
var pending_battle := { }
var heroes_out: Array[Dictionary] = [] # {faction, hero, back}: fallen heroes whose army is gone, back on turn `back`


## A new campaign from CampaignData.START.
static func create(campaign_seed: int) -> CampaignState:
	var s := CampaignState.new()
	s.seed = campaign_seed
	var rng := RandomNumberGenerator.new()
	rng.seed = campaign_seed
	s.rng_state = rng.state
	for f: Dictionary in CampaignData.START.factions:
		s.factions.append(f.merged({ alive = true }))
	for c: Dictionary in CampaignData.START.cities:
		s.add_city(c)
	for a: Dictionary in CampaignData.START.armies:
		s.add_army(a)
	return s


## Adds a city from {node, owner, size, buildings, garrison (unit key to count)} with the fields every city starts with;
## the garrison becomes its regiments.
func add_city(c: Dictionary) -> void:
	var gate_hp: float = CampaignData.BUILDINGS.wall.gate_hp[c.buildings.get("wall", 0)]
	var city := c.duplicate(true)
	city.garrison_regiments = new_regiments(city.get("garrison", { }))
	city.erase("garrison")
	cities.append(
		city.merged(
			{
				building = { },
				slots = { },
				gate_hp = gate_hp,
				food = CampaignData.FOOD[c.size],
				siege = { },
				sally_turn = -1,
			}
		)
	)


## Adds an army from {faction, hero, node, units (unit key to count)} (and `leader` if it has one) with the fields every
## army starts with; the units become its regiments.
func add_army(a: Dictionary) -> void:
	var fresh := {
		id = next_army_id,
		hero_back = 0,
		moves_left = CampaignData.ARMY_MOVES,
		target = -1,
		leader = "",
	}
	var army := fresh.merged(a.duplicate(true), true)
	army.regiments = new_regiments(army.get("units", { }))
	army.erase("units")
	armies.append(army)
	next_army_id += 1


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
		var v: Variant = get(k)
		d[k] = v.duplicate(true) if v is Array or v is Dictionary else v
	return d


## Missing keys keep their defaults; so do army fields added since CampaignData.SAVE_OLDEST. A state from before
## regiments (save version 6 and older) is converted first (migrate_regiments, in `d` itself).
static func from_dict(d: Dictionary) -> CampaignState:
	migrate_regiments(d)
	var s := CampaignState.new()
	for k in s._fields():
		if not d.has(k):
			continue
		var v: Variant = d[k]
		if v is Array:
			(s.get(k) as Array).assign(v.duplicate(true)) # keeps the typed array
		else:
			s.set(k, v.duplicate(true) if v is Dictionary else v)
	for a in s.armies:
		a.merge({ leader = "" }) # version 3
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


## The ids (not indices) of the armies standing on a map node.
func armies_at(node: int) -> Array[int]:
	var ids: Array[int] = []
	for a in armies:
		if a.node == node:
			ids.append(a.id)
	return ids


func _fields() -> Array[String]:
	var names: Array[String] = []
	for p in get_property_list():
		if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			names.append(p.name)
	return names
