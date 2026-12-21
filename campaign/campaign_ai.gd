class_name CampaignAI
extends RefCounted
## The computer's campaign turn for any faction (the Humans too): build, hire troops, plan and march every army it has
## (_plan: defend a threatened city, else the best target, best_target / best_camp), and on CampaignData.AI's schedule raise
## an army (Campaign.raise_army, the same price and limit as a person) in its biggest garrison and send it at its best
## target. It hires the hero type its plan wants (pick_hire), picks its level-up skills by weight (pick_skill) and wears
## its better gear (equip). Every other faction is a foe, computer or person alike. Its plan is the army's `target` (saved;
## the map shows it).
## Its only advantage is the income pressure from AI.pressure_turn on (Campaign.pressure); otherwise the same gold,
## buildings and battles as a person (it does read the other side's garrison counts, as the town plan shows them too).
## Its economy is `economy`: the building order is by need, read from the data fields of the buildings.


static func take_turn(c: Campaign, faction: int) -> void:
	c.update_sight(faction) # what it sees as the turn opens (advance does this too; it is cached)
	for a: Dictionary in c.state.armies:
		if a.faction == faction:
			equip(c, a.id) # a person equips in the army panel (Task 7); the computer swaps its pack in at once
	if c.is_horde(faction): # a horde holds no towns: it grows its army's camp, raids foe land and burns what it beats
		if not c.state.pending_battle.is_empty():
			return
		_choose_stories(c, faction)
		_horde_turn(c, faction)
		return
	place_converts(c, faction)
	economy(c, faction)
	_sally(c, faction)
	if not c.state.pending_battle.is_empty():
		return # a person is needed: nothing else may move this turn
	_choose_stories(c, faction) # a due story: the computer picks the higher-value choice
	_exchange(c, faction) # regiments move from the weaker hero's army to the stronger one's
	var ids: Array[int] = []
	for a: Dictionary in c.state.armies:
		if a.faction == faction:
			ids.append(a.id)
	var guard := _home_guard(c, faction, ids) # one army stays home while there are two or more
	var stormed: Array[int] = [] # cities assaulted this turn
	for id in ids:
		var i := c.army_index(id)
		if i < 0:
			continue # lost in a calculated battle earlier this turn
		var a: Dictionary = c.state.armies[i]
		if c.besieged_city(id) < 0:
			_order(c, id, a, guard)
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


# ---- the horde (phase 8 Part 3 Task 4, a faction whose economy has the `horde` switch) ----


## A horde faction's turn: no cities to build or hire in, so every army decides for itself (encamp to grow, build and hire;
## march at a known target; raid foe land; burn what it beats). Reads CampaignData.economy(kind).horde, never the faction key.
static func _horde_turn(c: Campaign, faction: int) -> void:
	var stormed: Array[int] = [] # foe towns assaulted this turn
	for a: Dictionary in c.state.armies.duplicate():
		if not c.state.pending_battle.is_empty():
			return
		if a.faction != faction or c.army_index(a.id) < 0:
			continue
		equip(c, a.id) # a camp chief equips in the army panel (Task 7); the computer swaps its pack in at once
		var besieged := c.besieged_city(a.id)
		if besieged >= 0:
			_besiege(c, a.id, besieged, stormed) # a horde storms a town it can (the win burns it: Campaign._burn)
			if not c.state.pending_battle.is_empty():
				return
			continue
		_horde_order(c, faction, a.id, a)


## One horde army's order: raid when it stands in foe land it knows; feed (march for foe land) when its meat runs low;
## march at a target near enough; else encamp to grow, build and hire. A far target is left until the camp has nothing
## more to raise (nothing affordable to build or hire).
static func _horde_order(c: Campaign, faction: int, id: int, a: Dictionary) -> void:
	var target := _best_dest(c, faction, a.cell, Regiments.counts(a.regiments), a.hero)
	if target != Campaign.NO_CELL and _turns(c, faction, a.cell, target) <= CampaignData.HORDE_NEAR:
		a.target = target
		c.move_army(id, target) # in reach: march at it (a town it beats is burned on the way in)
		return
	if _horde_raid(c, faction, a):
		return # standing in foe land of a town it knows: take its gold and meat
	if c.meat(faction) < CampaignData.HORDE_MEAT_LOW: # feed: get to foe land, where the horde eats free and raids
		_move_or_explore(c, id, a, target)
		return
	c.encamp(id)
	var did := _horde_build(c, faction, a)
	did = _horde_recruit(c, faction, a) or did
	if did or _camp_wants(c, faction, a) or not a.camp.get("building", { }).is_empty():
		return # the camp stays planted: a building is going up, or there is one to start or a recruit to buy
	_move_or_explore(c, id, a, target)


## Sends army `id` at `target` (a cell) when there is one, else explores; used when a horde marches out of its camp.
static func _move_or_explore(c: Campaign, id: int, a: Dictionary, target: Vector2i) -> void:
	if target != Campaign.NO_CELL:
		a.target = target
		c.move_army(id, target)
		return
	var cell := explore(c, a)
	a.target = cell
	if cell != Campaign.NO_CELL:
		c.move_army(id, cell)


## Whether the horde army `a` raids now: it must stand in foe land of a town it has seen (Campaign.in_foe_land, which the
## turn's sight fills in) and a raid must happen. Fog: a town the faction has never seen is no raid target.
static func _horde_raid(c: Campaign, faction: int, a: Dictionary) -> bool:
	if not c.in_foe_land(a.id) or _known_foe_town_near(c, faction, a.cell) < 0:
		return false
	return not c.raid(a.id).is_empty()


## The first foe town the faction knows within CampaignData.RAID_REACH cells of `cell`, -1 when none: the AI's raid
## target, read through the fog (Campaign.known_city), never off the true map.
static func _known_foe_town_near(c: Campaign, faction: int, cell: Vector2i) -> int:
	for i in c.state.cities.size():
		var ct: Dictionary = c.state.cities[i]
		if ct.owner == faction or c.known_city(faction, i).is_empty():
			continue
		if Campaign._cheb(cell, ct.cell) <= CampaignData.RAID_REACH:
			return i
	return -1


## Starts one building the camp wants (its own set by need, _wanted, then its core as the camp grows). Returns whether one
## was started. One at a time: a camp under construction can start nothing else.
static func _horde_build(c: Campaign, faction: int, a: Dictionary) -> bool:
	for key: String in _wanted(c, faction):
		if c.start_build_camp(a.id, key):
			return true
	var core := CampaignData.camp_core(c.faction_kind(faction))
	return core != "" and c.start_build_camp(a.id, core)


## Hires one regiment of any troop the camp may raise (its whole recruit list, first tier first). Returns whether it hired.
static func _horde_recruit(c: Campaign, faction: int, a: Dictionary) -> bool:
	var did := false
	for tier: Array in GameData.FACTIONS[c.faction_kind(faction)].recruits:
		for k: String in tier:
			if c.recruit_camp(a.id, k): # BUG-28: every troop it can pay for this turn, not one hire
				did = true
	return did


## Whether the camp has anything more to raise right now: a building it can start or a troop it can hire. False when it can
## neither build nor hire (the horde marches out to raid for gold and foe land).
static func _camp_wants(c: Campaign, faction: int, a: Dictionary) -> bool:
	for key: String in _wanted(c, faction):
		if c.can_build_camp(a.id, key) == "":
			return true
	var core := CampaignData.camp_core(c.faction_kind(faction))
	if core != "" and c.can_build_camp(a.id, core) == "":
		return true
	for tier: Array in GameData.FACTIONS[c.faction_kind(faction)].recruits:
		for k: String in tier:
			if c.can_recruit_camp(a.id, k) == "":
				return true
	return false


## Phase D Part 2 Task 5: the skill a computer hero picks on a level-up: of the skills on offer (Campaign.level_offer)
## the one the hero type's `skill_weights` gives the highest weight to (an equal weight keeps the offer's order); "" when
## it has no level pending.
static func pick_skill(c: Campaign, army: int) -> String:
	var offer := c.level_offer(army)
	var i := c.army_index(army)
	if offer.is_empty() or i < 0:
		return ""
	var weights: Dictionary = GameData.UNITS[c.state.armies[i].hero].get("skill_weights", { })
	var fit: bool = bool(CampaignData.ai_level(c.state).get("fit_skills", false))
	var best := offer[0]
	var best_w := _skill_weight(weights, best, fit)
	for key: String in offer:
		var w := _skill_weight(weights, key, fit)
		if w > best_w:
			best = key
			best_w = w
	return best


## A skill's weight on offer: the hero type's own `skill_weights` (fit_skills off), or that plus what the army values of
## its effect (`_fit_worth`, the AI's hire_weights), so the pick fits the army and not only the hero type.
static func _skill_weight(weights: Dictionary, key: String, fit: bool) -> float:
	var w := _weight(weights, key)
	if not fit:
		return w
	return w + _fit_worth(GameData.HERO_SKILLS[key].get("effect", { }))


## The weight a skill `key` carries for a hero type (`skill_weights`, -1 when the type does not list it: a skill it does
## not want is picked only when nothing else is offered).
static func _weight(weights: Dictionary, key: String) -> float:
	return float(weights.get(key, -1.0))


## What an effect block is worth to the computer's army (phase 8 Part 1 Task 3, fit_skills): the sum of the army effect
## kinds it grants times AI.hire_weights, the same scale the hero hire uses; an `ability` (a string) counts nothing.
static func _fit_worth(effect: Dictionary) -> float:
	var worth := 0.0
	for k: String in effect:
		if effect[k] is float or effect[k] is int:
			worth += float(CampaignData.AI.hire_weights.get(k, 0.0)) * absf(float(effect[k]))
	return worth


## Phase D Part 2 Task 5: the hero type a computer faction raises from `city`'s offer (Campaign.hire_offer), so the type
## fits the faction's plan: of the `start` effects of the offered types, the one CampaignData.AI.hire_weights values most
## (an effect kind to its weight; the effect's size counts too, so a bigger bonus at the same kind wins). The offer's
## order breaks a tie; "" when the city offers no type.
static func pick_hire(c: Campaign, city: int) -> String:
	var offer := c.hire_offer(city)
	var best := ""
	var best_score := -INF
	for t: String in offer:
		var score := 0.0
		var start: Dictionary = GameData.UNITS[t].get("start", { })
		for k: String in start:
			score += float(CampaignData.AI.hire_weights.get(k, 0.0)) * absf(float(start[k]))
		if score > best_score:
			best = t
			best_score = score
	return best


## Phase D Part 2 Task 5: the computer wears its hero's better gear (a person does it in the army panel, Task 7). For
## every item in the army's pack, if its slot is empty or the item is worth more than the one worn (GameData.ITEMS[].value),
## it goes on and the worn item drops back into the pack.
static func equip(c: Campaign, army: int) -> void:
	var i := c.army_index(army)
	if i < 0:
		return
	var rec: Dictionary = c.state.armies[i].get("champion", { })
	if rec.is_empty():
		return
	var fit: bool = bool(CampaignData.ai_level(c.state).get("fit_skills", false))
	var pack: Array = rec.get("pack", [])
	for item: String in pack.duplicate():
		var slot: String = GameData.ITEMS[item].slot
		var worn: String = rec.gear.get(slot, "")
		if worn == "" or _item_worth(item, fit) > _item_worth(worn, fit):
			rec.pack.erase(item)
			if worn != "":
				rec.pack.append(worn)
			rec.gear[slot] = item


## What an item is worth to the computer (fit_skills off: its `value`). With fit_skills the army's needs decide: the item's
## effect kinds (`_fit_worth`) come first, its `value` only breaking a tie (so gear with no effect is never worn).
static func _item_worth(item: String, fit: bool) -> float:
	if not fit:
		return float(GameData.ITEMS[item].value)
	return _fit_worth(GameData.ITEMS[item].get("effect", { })) * 100.0 + float(GameData.ITEMS[item].value)


## How much the computer likes story choice `e`: a trait's numbers summed as fractions (a point of army armour counts
## as STORY_ARMOUR, `upkeep` is a discount so it adds as it is), a skill STORY_SKILL, gold, xp and an item's value
## per STORY_GOLD. Costs (negative numbers) subtract, so a choice with the better gain-for-cost wins.
const STORY_ARMOUR := 0.05
const STORY_SKILL := 0.1
const STORY_GOLD := 1000.0 # gold, xp and item value are divided by this to compare with trait fractions
static func _story_gain(_rec: Dictionary, e: Dictionary) -> float:
	var g := 0.0
	var t: Dictionary = e.get("trait", { })
	for k: String in t:
		if t[k] is float or t[k] is int:
			g += float(t[k]) * (STORY_ARMOUR if k == "army_armour" else 1.0)
	if e.has("skill"):
		g += STORY_SKILL
	g += (float(e.get("gold", 0)) + float(e.get("xp", 0))) / STORY_GOLD
	if e.has("item"):
		g += float(GameData.ITEMS[e.item].value) / STORY_GOLD
	return g


## For every army of `faction` whose hero has a story due this turn, the computer picks the choice whose effect gives the
## higher Heroes.value gain (the first on a tie). One moment per hero per turn (choose_story enforces it). A wounded
## hero's story still comes up: a story is a choice, not a march.
static func _choose_stories(c: Campaign, faction: int) -> void:
	for a: Dictionary in c.state.armies:
		if a.faction != faction:
			continue
		var i := c.army_index(a.id)
		if i < 0:
			continue
		var m := c.story_due(a.id)
		if m.is_empty():
			continue
		var rec: Dictionary = a.get("champion", { })
		if rec.is_empty():
			continue
		var best: int = 0
		var best_gain: float = _story_gain(rec, m.choices[0].effect)
		for k in range(1, m.choices.size()):
			var g: float = _story_gain(rec, m.choices[k].effect)
			if g > best_gain:
				best_gain = g
				best = k
		c.choose_story(a.id, best)


## The computer exchanges regiments between its own armies side by side: of two armies on neighbouring cells (or in one
## town) that both have an unwounded hero, the weaker hero's regiments move to the stronger hero's army until that army
## holds CampaignData.ARMY_CAP regiments. A wounded army neither gives nor is reinforced here - it stays put.
## An army that is in use and must keep its men: it besieges a town, marches on a target, or stands in an own town
## that is under siege.
static func _busy(c: Campaign, a: Dictionary) -> bool:
	if c.besieged_city(a.id) >= 0 or a.get("target", Campaign.NO_CELL) != Campaign.NO_CELL or int(a.get("target_army", -1)) >= 0:
		return true
	var city := c.state.city_at_cell(a.cell)
	return city >= 0 and not c.siege_of(city).is_empty()


static func _exchange(c: Campaign, faction: int) -> void:
	var ids: Array[int] = []
	for a: Dictionary in c.state.armies:
		if a.faction == faction:
			ids.append(a.id)
	for i in ids.size():
		var ai := c.army_index(ids[i])
		if ai < 0:
			continue
		var A: Dictionary = c.state.armies[ai]
		var recA: Dictionary = A.get("champion", { })
		if recA.is_empty() or int(recA.get("wounded", 0)) > 0:
			continue
		if A.regiments.is_empty():
			continue
		var va: float = Heroes.value(recA)
		for j in range(i + 1, ids.size()):
			var bi := c.army_index(ids[j])
			if bi < 0:
				continue
			var B: Dictionary = c.state.armies[bi]
			var recB: Dictionary = B.get("champion", { })
			if recB.is_empty() or int(recB.get("wounded", 0)) > 0:
				continue
			if B.regiments.size() >= CampaignData.ARMY_CAP:
				continue
			if c.can_exchange(A.id, B.id) != "":
				continue
			var vb: float = Heroes.value(recB)
			var giver: Dictionary
			var taker: Dictionary
			if va >= vb:
				giver = B
				taker = A
			else:
				giver = A
				taker = B
			if _busy(c, giver):
				continue # a besieging, marching or besieged army keeps its men
			while taker.regiments.size() < CampaignData.ARMY_CAP and not giver.regiments.is_empty():
				var g: Dictionary = giver.regiments[0]
				if not c.exchange(giver.id, g.id, taker.id):
					break


## The order for one army this turn: answer a foe besieging an own city (attack it), else defend a threatened city or
## take the best known target (_plan: a town, or a seen camp when it is worth more), else explore (an army with nothing
## better to do), else the home guard goes to its muster. Everything is read through the fog (only what the faction
## knows).
static func _order(c: Campaign, id: int, a: Dictionary, guard: int) -> void:
	var foe := _relief(c, a.faction)
	if foe >= 0 and id != guard and not _holds_back(c, a, foe) and _relief_odds(c, a, foe):
		a.target_army = foe
		c.attack_army(id, foe)
		return
	var dest := _plan(c, a)
	if dest != Campaign.NO_CELL:
		var ci := c.state.city_at_cell(dest)
		if dest == a.cell and ci >= 0 and c.state.cities[ci].owner == a.faction:
			a.target = Campaign.NO_CELL # already at the city it would defend: it holds
		else:
			a.target = dest
			c.move_army(id, dest)
		return
	if id != guard:
		var cell := explore(c, a)
		a.target = cell
		if cell != Campaign.NO_CELL:
			c.move_army(id, cell)
		return
	a.target = Campaign.NO_CELL
	var home := muster(c, a.faction)
	if home < 0:
		home = _nearest_own_city(c, a.faction, a.cell)
	if home >= 0 and c.node_cell(c.state.cities[home].node) != a.cell:
		a.target = c.node_cell(c.state.cities[home].node)
		c.move_to_node(id, c.state.cities[home].node)


## The one army a faction keeps home while it has two or more: the one nearest its home city (ties: the lower id), so
## the rest may explore. -1 when it has fewer than two armies.
static func _home_guard(c: Campaign, faction: int, ids: Array[int]) -> int:
	if ids.size() < 2:
		return -1
	var home: Vector2i = c.node_cell(c.state.factions[faction].home)
	var best := -1
	var best_d := 1 << 30
	for id: int in ids:
		var a: Dictionary = c.state.armies[c.army_index(id)]
		var d := maxi(absi(a.cell.x - home.x), absi(a.cell.y - home.y))
		if d < best_d:
			best = id
			best_d = d
	return best


## A foe army this faction sees now standing on one of its own cities (a besieger or raider), -1 when none: a free army
## marches at it. Only a foe it sees now: an attack order follows a foe it can watch.
static func _relief(c: Campaign, faction: int) -> int:
	for ct: Dictionary in c.state.cities:
		if ct.owner != faction:
			continue
		for id in c.state.armies_on(ct.cell):
			var f: Dictionary = c.state.armies[c.army_index(id)]
			if f.faction != faction and c.sees_army(faction, id):
				return id
	return -1


## A converts faction's pool (CampaignData.economy(kind).converts) is placed first every turn, before it builds and hires:
## into the muster town's garrison, else the first own town that is not under siege. Only a remainder under one regiment
## stays in the pool, so it never grows past one army's worth (phase 8 Part 4 Task 2, Review Focus 5).
static func place_converts(c: Campaign, faction: int) -> void:
	if not CampaignData.economy(c.faction_kind(faction)).get("converts", false) or c.converts_of(faction) <= 0:
		return
	var at: Array[int] = [muster(c, faction)]
	for i in c.state.cities.size():
		at.append(i)
	for i in at:
		if i >= 0 and c.state.cities[i].owner == faction and c.place_converts({ city = i }, c.converts_of(faction)) > 0:
			return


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


## The cell an army should march to this turn: the cell of an own city under threat (_defend, it holds there), else the
## best target (_best_dest: the best foe town, best_target, or the best seen camp, best_camp, whichever scores higher).
## Campaign.NO_CELL when there is neither. Fog: only what the faction knows counts (_known_cell, known_city, known_camp).
static func _plan(c: Campaign, a: Dictionary) -> Vector2i:
	if c.can_march(a.id) != "":
		return Campaign.NO_CELL
	var to := _defend(c, a)
	if to >= 0:
		return c.state.cities[to].cell
	var ai: Dictionary = CampaignData.ai_level(c.state)
	if ai.get("defend", false): # hard: an army turns home for a town a known foe can reach next turn
		var home := _home_threat(c, a)
		if home >= 0:
			return c.state.cities[home].cell
	if ai.get("gather", false): # hard: wait for a second army before a target stronger than one alone
		var gather := _gather(c, a)
		if gather != Campaign.NO_CELL:
			return gather
	return _best_dest(c, a.faction, a.cell, Regiments.counts(a.regiments), a.hero)


## The best cell for `faction`'s army at `from` (its `units`, its `hero`) to march at: the best city it knows (best_target)
## or the best seen camp it can beat (best_camp), whichever scores higher; Campaign.NO_CELL when neither is worth it. The
## loot a camp guards can outbid a far or small town (phase D Part 2 Task 5).
static func _best_dest(
	c: Campaign,
	faction: int,
	from: Vector2i,
	units: Dictionary,
	hero: String,
) -> Vector2i:
	var city := best_target(c, faction, from, units, hero)
	var camp := best_camp(c, faction, from, units, hero)
	var city_score := _city_target(c, faction, from, units, hero, city) if city >= 0 else 0.0
	var camp_score := _camp_target(c, faction, from, units, hero, camp) if camp >= 0 else 0.0
	if camp >= 0 and camp_score > city_score:
		return c.state.camps[camp].cell
	if city >= 0:
		return c.state.cities[city].cell
	return Campaign.NO_CELL


# ---- fog: what a computer faction knows (phase D Task 5) ----


## The cells `faction` has seen (one byte per grid cell, 1 = seen; Campaign.update_sight). Empty when the fog has not been
## worked out yet, which reads as every cell unknown.
static func _seen(c: Campaign, faction: int) -> PackedByteArray:
	var n := c.grid.size.x * c.grid.size.y
	if faction >= 0 and faction < c.state.seen.size() and c.state.seen[faction].size() == n:
		return c.state.seen[faction]
	var out := PackedByteArray()
	out.resize(n)
	return out


## What a cell costs a faction that has `seen` the land: plain where it has not (it knows neither the ground nor a river).
static func _known_cost(c: Campaign, seen: PackedByteArray, cell: Vector2i) -> float:
	if seen.size() == c.grid.size.x * c.grid.size.y and seen[c.grid.idx(cell)] == 0:
		return float(CampaignData.MAP_TERRAIN.plain.cost)
	return c.grid.cost(cell)


## Turns of march over the land `faction` knows (unknown cells cost plain and may be passed), -1 when no way leads there.
static func _turns(c: Campaign, faction: int, from: Vector2i, to: Vector2i) -> int:
	var seen := _seen(c, faction)
	return _turns_on(c, seen, c.grid.path(from, to, { }, seen))


## OPT-16: whether `to` is more than `turns` turns from `from` even on a road all the way (0.6, the cheapest cell, a
## step): no search can bring it nearer, so the caller skips it.
static func _too_far(from: Vector2i, to: Vector2i, turns: int) -> bool:
	return maxi(absi(from.x - to.x), absi(from.y - to.y)) * float(CampaignData.MAP_TERRAIN.road.cost) > turns * CampaignData.ARMY_POINTS


## _turns over a path already found (OPT-13: _city_target needs the path and its turns from one search).
static func _turns_on(c: Campaign, seen: PackedByteArray, cells: Array[Vector2i]) -> int:
	if cells.is_empty():
		return -1
	var cost := 0.0
	for i in range(1, cells.size()):
		var step := cells[i] - cells[i - 1]
		var k := MapGrid.DIAGONAL if step.x != 0 and step.y != 0 else 1.0
		cost += _known_cost(c, seen, cells[i]) * k
	return ceili(cost / CampaignData.ARMY_POINTS)


## Whether `faction` still has army `id` in mind: it sees it now, or saw it within CampaignData.AI_MEMORY turns.
static func _remembered(c: Campaign, faction: int, id: int) -> bool:
	if faction < 0 or faction >= c.state.last_seen.size():
		return false
	var last: Dictionary = c.state.last_seen[faction]
	if not last.has(id):
		return false
	return c.state.turn - int(last[id].turn) <= CampaignData.AI_MEMORY


## Where `faction` believes army `a` is: its cell when it sees it, the cell it was last seen on while it remembers it,
## NO_CELL when it knows nothing of it. Never reads the true cell of a foe it cannot see.
static func _known_cell(c: Campaign, faction: int, a: Dictionary) -> Vector2i:
	return _known_army(c, faction, a).get("cell", Campaign.NO_CELL)


## What the faction knows of foe army `a` (Campaign.army_seen: cell, units, hero): as it stands when in sight, as last
## seen within AI_MEMORY turns, else { }.
static func _known_army(c: Campaign, faction: int, a: Dictionary) -> Dictionary:
	if c.sees_army(faction, a.id):
		return c.army_seen(a)
	if _remembered(c, faction, a.id):
		return c.state.last_seen[faction][a.id]
	return { }


## Chebyshev cells to turns of marching: a cheap estimate for ranking explore candidates before a real path is run.
static func _cheb_turns(from: Vector2i, to: Vector2i) -> float:
	return maxf(absi(from.x - to.x), absi(from.y - to.y)) / CampaignData.ARMY_POINTS


## The seen cells with at least one unseen 8-neighbour: the edge of the land the faction has explored.
static func _frontier(c: Campaign, seen: PackedByteArray) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in c.grid.size.y:
		for x in c.grid.size.x:
			var cell := Vector2i(x, y)
			if seen[c.grid.idx(cell)] == 0:
				continue
			var edge := false
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					if dx == 0 and dy == 0:
						continue
					var o := cell + Vector2i(dx, dy)
					if c.grid.inside(o) and seen[c.grid.idx(o)] == 0:
						edge = true
						break
				if edge:
					break
			if edge:
				out.append(cell)
	return out


## The unseen cells within `radius` of `cell`.
static func _unseen_in(c: Campaign, seen: PackedByteArray, cell: Vector2i, radius: float) -> int:
	var n := 0 # OPT-11: no cell list, the same disc (MapGrid.circle) counted in place
	var reach := ceili(maxf(radius, 0.0))
	var r2 := radius * radius + 0.0001
	var w := c.grid.size.x
	for y in range(maxi(cell.y - reach, 0), mini(cell.y + reach, c.grid.size.y - 1) + 1):
		for x in range(maxi(cell.x - reach, 0), mini(cell.x + reach, w - 1) + 1):
			if float((x - cell.x) * (x - cell.x) + (y - cell.y) * (y - cell.y)) <= r2 and seen[y * w + x] == 0:
				n += 1
	return n


## The cell an army with no target worth taking and no threat to answer should march to: of the seen cells, the one whose
## sight circle holds the most unseen land, less AI_EXPLORE_COST per turn of the walk there (a cheap Chebyshev estimate
## first, a real path only for the best few); ties by the lower index. NO_CELL when the faction has nothing left to explore.
static func explore(c: Campaign, a: Dictionary) -> Vector2i:
	var faction: int = a.faction
	var seen := _seen(c, faction)
	if seen.size() != c.grid.size.x * c.grid.size.y:
		return Campaign.NO_CELL
	var candidates := _frontier(c, seen)
	if candidates.is_empty():
		return Campaign.NO_CELL
	var radius := float(CampaignData.SIGHT.army)
	var best_few: Array[Vector2i] = []
	var best_few_score: Array[float] = []
	for cell: Vector2i in candidates:
		var score := float(_unseen_in(c, seen, cell, radius)) - CampaignData.AI_EXPLORE_COST * _cheb_turns(a.cell, cell)
		if best_few.size() < 8:
			best_few.append(cell)
			best_few_score.append(score)
			continue
		var low := 0
		for j in range(1, best_few.size()):
			if best_few_score[j] < best_few_score[low]:
				low = j
		if score > best_few_score[low]:
			best_few[low] = cell
			best_few_score[low] = score
	var best := Campaign.NO_CELL
	var best_score := -INF
	for cell: Vector2i in best_few:
		var turns := _turns(c, faction, a.cell, cell)
		if turns < 0:
			continue
		var score := float(_unseen_in(c, seen, cell, radius)) - CampaignData.AI_EXPLORE_COST * turns
		if score > best_score:
			best = cell
			best_score = score
	return best



## The city the faction's army (units, hero) at `from` should attack, -1 when none: of every city it knows (known_city;
## a city never seen is no target) that it does not own (neutral, or any other faction's) only those at AI.attack_odds or
## better (sortie_odds) and with no defended foe city on the way (_in_the_way: the march would fight that one first, and
## it is a target of its own), the best by AI.city_value of its size as last seen x the odds (up to AI.odds_cap) /
## (1 + turns over known land) ^ AI.step_power: a weak near city before a far strong one. A tie: the lower index.
static func best_target(
	c: Campaign,
	faction: int,
	from: Vector2i,
	units: Dictionary,
	hero := "",
) -> int:
	var best := -1
	var best_score := 0.0
	for i in c.state.cities.size():
		var score := _city_target(c, faction, from, units, hero, i)
		if score > best_score:
			best = i
			best_score = score
	return best


## The score of city `i` as a target for `faction`'s army at `from` (its `units`, its `hero`), 0.0 when it is no target
## (its own, never seen, too strong, or a defended foe city on the way). AI.city_value of its size as last seen x the
## odds (sortie_odds, up to AI.odds_cap) / (1 + turns over known land) ^ AI.step_power. Fog: only towns the faction knows.
static func _city_target(
	c: Campaign,
	faction: int,
	from: Vector2i,
	units: Dictionary,
	hero: String,
	i: int,
) -> float:
	var ai: Dictionary = CampaignData.AI
	var ct: Dictionary = c.state.cities[i]
	if ct.owner == faction:
		return 0.0
	var known := c.known_city(faction, i)
	if known.is_empty():
		return 0.0 # never seen: not a target
	var way := c.grid.path(from, ct.cell, { }, _seen(c, faction))
	var steps := _turns_on(c, _seen(c, faction), way)
	if steps < 0 or _in_the_way(c, faction, way):
		return 0.0
	var odds := sortie_odds(c, faction, units, i, hero)
	var level := CampaignData.ai_level(c.state)
	if odds < float(level.attack_odds):
		return 0.0
	var worth := minf(odds, ai.odds_cap)
	var bias := float(level.get("weak_bias", 0.0))
	if bias > 0.0: # hard: the weakest seen town counts for more (odds ^ (1 + bias)); 0 leaves today's score
		worth = pow(worth, 1.0 + bias)
	return ai.city_value[known.get("size", ct.size)] * worth / pow(1.0 + steps, ai.step_power)


## The camp `faction`'s army (units, hero) at `from` should attack, -1 when none (phase D Part 2 Task 5): of the camps it
## has seen (known_camp; a camp never seen is no target) whose odds of beating the guards in the field (camp_odds) are
## AI.attack_odds or better, the best by the loot its prize is known to be worth (AI.camp_worth per kind of `loot_kinds`)
## x the odds (up to AI.odds_cap) / (1 + turns over known land) ^ AI.step_power, as a city is scored. A tie: the lower
## index.
static func best_camp(c: Campaign, faction: int, from: Vector2i, units: Dictionary, hero := "") -> int:
	var best := -1
	var best_score := 0.0
	for i in c.state.camps.size():
		var score := _camp_target(c, faction, from, units, hero, i)
		if score > best_score:
			best = i
			best_score = score
	return best


## The score of camp `i` as a target for `faction`'s army at `from` (its `units`, its `hero`), 0.0 when it is no target
## (beaten, never seen, or its guards are too strong). `known` is a known_camp record; the prize's worth is the loot
## kinds it is known to guard, never the item's key (fog).
static func _camp_target(
	c: Campaign,
	faction: int,
	from: Vector2i,
	units: Dictionary,
	hero: String,
	i: int,
) -> float:
	var ai: Dictionary = CampaignData.AI
	if not CampaignData.ai_level(c.state).get("camp_raids", true):
		return 0.0 # easy: it does not raid camps
	var known := c.known_camp(faction, i)
	if known.is_empty():
		return 0.0 # never seen: not a target
	var steps := _turns(c, faction, from, known.cell)
	if steps < 0:
		return 0.0
	var odds := camp_odds(c, faction, units, hero, known)
	if odds < float(CampaignData.ai_level(c.state).attack_odds):
		return 0.0
	var worth := 0.0
	for kind: String in known.get("loot_kinds", []):
		worth += float(ai.camp_worth.get(kind, 0.0))
	return worth * minf(odds, ai.odds_cap) / pow(1.0 + steps, ai.step_power)


## Odds of `faction`'s army (`units` and its `hero`) beating a seen camp's guards in a field battle: the army's strength
## over the camp's, the army with its faction's smithy armour (AutoResolve.side_strength, as sortie_odds is for a town).
## INF when the camp has no guards. `known` is a known_camp record, so the odds are of the guards as last seen (fog).
static func camp_odds(c: Campaign, faction: int, units: Dictionary, hero: String, known: Dictionary) -> float:
	var st := BattleSetup.new()
	st.sides = [
		{ units = units, hero = hero, smithy = c.armour(faction) },
		{ units = known.get("guards", { }) },
	]
	var other := AutoResolve.side_strength(st, 1)
	return INF if other <= 0.0 else AutoResolve.side_strength(st, 0) / other


## Whether a march along `way` (land cells) meets a defended city of another faction or a neutral one (a garrison or an
## army of another faction on its cell) before its last cell: move_army would stop and fight there. Fog: only a city the
## faction knows counts, and only a foe army it sees now or remembers.
static func _in_the_way(c: Campaign, faction: int, way: Array[Vector2i]) -> bool:
	for n in range(1, way.size() - 1):
		var cell: Vector2i = way[n]
		var ci := c.state.city_at_cell(cell)
		if ci < 0:
			continue
		var known := c.known_city(faction, ci)
		if known.is_empty() or known.get("owner", -1) == faction:
			continue
		if not known.get("garrison", { }).is_empty():
			return true
		for id in c.state.armies_on(cell):
			var foe: Dictionary = c.state.armies[c.army_index(id)]
			if foe.faction != faction and _known_cell(c, faction, foe) == cell:
				return true
	return false


## The faction's threatened city (_threat_steps) with a garrison nearest the army that it reaches no later than the
## threatening foe (it moves first: each needs its plan's turns), -1 when none. A city with no garrison
## is not held: the troops gather at the muster (an army standing guard in an empty village is no sortie).
static func _defend(c: Campaign, a: Dictionary) -> int:
	var best := -1
	var best_steps := 1 << 30
	for ci in c.state.cities.size():
		if c.state.cities[ci].owner != a.faction or c.state.cities[ci].garrison_regiments.is_empty():
			continue
		var foe := _threat_steps(c, ci, a.faction)
		var steps := _turns(c, a.faction, a.cell, c.state.cities[ci].cell)
		if foe < 0 or steps < 0 or steps >= best_steps:
			continue
		if steps <= foe:
			best = ci
			best_steps = steps
	return best


## Phase 8 Part 1 Task 3 (AI_LEVELS.defend): the own city nearest the army that a known foe army can reach next turn
## (_threat_soon), whether or not the army can arrive in time, -1 when none. Where _defend is a race the army might win,
## this is the hard computer's plain "get home": it moves even arriving a turn late.
static func _home_threat(c: Campaign, a: Dictionary) -> int:
	var best := -1
	var best_steps := 1 << 30
	for ci in c.state.cities.size():
		if c.state.cities[ci].owner != a.faction or not _threat_soon(c, ci, a.faction):
			continue
		var steps := _turns(c, a.faction, a.cell, c.state.cities[ci].cell)
		if steps >= 0 and steps < best_steps:
			best = ci
			best_steps = steps
	return best


## Whether a foe army `faction` knows (sees now or remembers) can reach city `city` next turn (one turn of march or
## less, _turns).
static func _threat_soon(c: Campaign, city: int, faction: int) -> bool:
	for a: Dictionary in c.state.armies:
		if a.faction == faction:
			continue
		var seen := _known_army(c, faction, a)
		if seen.is_empty() or _too_far(seen.cell, c.state.cities[city].cell, 1):
			continue
		var steps := _turns(c, faction, seen.cell, c.state.cities[city].cell)
		if steps >= 0 and steps <= 1:
			return true
	return false


## The nearest other army of the faction with troops in it (BUG-28: not the first listed), -1 for none.
static func _partner(c: Campaign, a: Dictionary) -> int:
	var partner := -1
	var near := 1 << 30
	for b: Dictionary in c.state.armies:
		if b.faction == a.faction and b.id != a.id and not b.regiments.is_empty():
			var d := maxi(absi(b.cell.x - a.cell.x), absi(b.cell.y - a.cell.y))
			if d < near:
				near = d
				partner = b.id
	return partner


## Phase 8 Part 1 Task 3 (AI_LEVELS.gather): the cell of the faction's other army to gather on, NO_CELL when there is no
## such need or no other army. A need is a known foe town this army alone would lose against (odds under 1) but two of
## its armies together could take (CampaignData.AI.attack_odds): it waits for the second army instead of attacking alone.
static func _gather(c: Campaign, a: Dictionary) -> Vector2i:
	var partner := _partner(c, a)
	if partner < 0 or c.state.armies[c.army_index(partner)].cell == a.cell: # gathered already: the pair attacks
		return Campaign.NO_CELL
	var mine := Regiments.counts(a.regiments)
	var both := _pool(c, [a.id, partner])
	for i in c.state.cities.size():
		if c.state.cities[i].owner == a.faction or c.known_city(a.faction, i).is_empty():
			continue
		var alone := sortie_odds(c, a.faction, mine, i, a.hero)
		var together := sortie_odds(c, a.faction, both, i, _hero(c, [a.id, partner]))
		if alone < 1.0 and together >= float(CampaignData.AI.attack_odds):
			return c.state.armies[c.army_index(partner)].cell
	return Campaign.NO_CELL


## Phase 8 Part 1 Task 3 (AI_LEVELS.retreat_hero): whether the army holds its champion back from a relief attack on foe
## army `foe`. At `retreat_hero` a hero of level RETREAT_HERO_LEVEL or higher refuses an attack whose odds are under the
## level's floor, so the army keeps its level rather than trading it away cheaply. False when the knob is 0 (normal).
static func _holds_back(c: Campaign, a: Dictionary, foe: int) -> bool:
	var floor := float(CampaignData.ai_level(c.state).get("retreat_hero", 0.0))
	if floor <= 0.0:
		return false
	var rec: Dictionary = a.get("champion", { })
	if rec.is_empty() or int(rec.get("level", 1)) < RETREAT_HERO_LEVEL:
		return false
	var seen := _known_army(c, a.faction, c.state.armies[c.army_index(foe)])
	if seen.is_empty():
		return false
	return _army_odds(c, a, seen) < floor


## BUG-28: a free army answers a besieger or raider only at odds of RELIEF_ODDS or better (a tiny army no longer marches
## to certain death); an army seen too little to weigh (no record) goes as before.
const RELIEF_ODDS := 0.7


static func _relief_odds(c: Campaign, a: Dictionary, foe: int) -> bool:
	var seen := _known_army(c, a.faction, c.state.armies[c.army_index(foe)])
	return seen.is_empty() or _army_odds(c, a, seen) >= RELIEF_ODDS


## The level a hero must reach before it counts as worth keeping (AI_LEVELS.retreat_hero).
const RETREAT_HERO_LEVEL := 3


## Odds of army `a` beating a foe army as `seen` (a known_army record: units, hero, armour): its strength over the foe's,
## each with its own smithy's armour (AutoResolve.side_strength, as sortie_odds and camp_odds). Fog: the foe only as seen.
static func _army_odds(c: Campaign, a: Dictionary, seen: Dictionary) -> float:
	var st := BattleSetup.new()
	st.sides = [
		{ units = Regiments.counts(a.regiments), hero = a.hero, smithy = c.armour(a.faction) },
		{ units = seen.get("units", { }), hero = seen.get("hero", ""), smithy = int(seen.get("armour", 0)) },
	]
	var other := AutoResolve.side_strength(st, 1)
	return INF if other <= 0.0 else AutoResolve.side_strength(st, 0) / other


## PLAY-12: how many rounds a besieger sits before it gives up: a supplied one (own town near, or a horde) waits for the food.
static func _siege_turns(c: Campaign, a: Dictionary) -> int:
	var supplied := c.is_horde(a.faction) or c.own_town_near(a.cell, a.faction) >= 0
	return CampaignData.AI.siege_max_turns_supplied if supplied else CampaignData.AI.siege_max_turns


## A besieging army: lifts the siege when the besiegers are worn down, else storms when it can (ladders, or Chargers)
## and the odds are assault_odds or better, else waits (the ladders grow, the city starves, so the odds improve).
static func _besiege(c: Campaign, id: int, city: int, stormed: Array[int]) -> void:
	var s := c.siege_of(city)
	var a: Dictionary = c.state.armies[c.army_index(id)]
	var units := _pool(c, s.armies)
	if (
		Campaign.men(units) < s.get("men", 0) * CampaignData.AI.give_up_share
		or int(s.get("turns", 0)) >= _siege_turns(c, a)
	):
		var home := _nearest_own_city(c, a.faction, a.cell)
		if home >= 0 and a.points > 0.0:
			c.move_to_node(id, c.state.cities[home].node)
		if c.besieged_city(id) >= 0 and c.can_assault(city) and city not in stormed:
			# Held ground blocked the retreat (a foe army beside the city), so the worn army cannot march off: it storms to
			# end the siege rather than sit out a stall (phase D Task 8).
			stormed.append(city)
			c.assault(city)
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


## The nearest city (cells of march over known land) the faction owns, -1 if none.
static func _nearest_own_city(c: Campaign, faction: int, from: Vector2i) -> int:
	var best := -1
	var best_steps := 1 << 30
	var seen := _seen(c, faction)
	for i in c.state.cities.size():
		if c.state.cities[i].owner != faction:
			continue
		var cells := c.grid.path(from, c.state.cities[i].cell, { }, seen)
		var steps := cells.size()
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
		c.state.armies_on(c.state.cities[ci].cell).filter(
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
					.building(c.state.factions[faction].key, want) \
					.levels[c.state.cities[ci].buildings.get(want, 0)] \
					.cost
			if c.state.factions[faction].gold - cost >= keep + (saved if saved > 0 else batch): # saved already holds a batch (BUG-28)
				c.start_build(ci, want)
			elif saved == 0:
				saved = cost + batch
	return saved


## The building keys in order of need, read from the data: those that hire a troop of the faction, then those with an
## `income` list, a `bones_income` list (a graveyard: the Dead's own income), a `support` list (farms), an `armour` list
## (smithy), a `gate_hp` list (wall); the farms go before the market once the troops weigh `AI.farm_near` of the support
## (a village has only three places). _needed says per city whether one is wanted now.
static func _wanted(c: Campaign, faction: int) -> Array[String]:
	var keys: Array[String] = []
	for tier: Array in GameData.FACTIONS[c.state.factions[faction].key].recruits:
		for k: String in tier:
			var b: String = GameData.UNITS[k].get("recruit", { }).get("building", "")
			if b != "" and b not in keys:
				keys.append(b)
	var fields: Array[String] = ["income", "bones_income", "support", "armour", "gate_hp"]
	if _near_support(c, faction):
		fields = ["support", "income", "bones_income", "armour", "gate_hp"]
	var set := CampaignData.buildings_of(c.state.factions[faction].key)
	for field: String in fields:
		for key: String in set:
			if set[key].has(field) and key not in keys:
				keys.append(key)
	return keys


## Whether the faction wants (the next level of) building `key` in city `ci` now. A building that hires, and a wall: only
## in the muster city (it hires there and its troops stand there; muster), or anywhere while the faction has no muster
## (no barracks left: it must be able to build one again), a building that hires up to the level its
## troops need. A farm: once the troops weigh `AI.farm_near` of the support, one at a time. A graveyard: one at a time
## (its bones pay for the troops and it binds more). A smithy: while its
## armour beats the faction's best (the armour is faction-wide), one at a time. Everything else (market, wall): always.
static func _needed(c: Campaign, faction: int, ci: int, key: String) -> bool:
	var b: Dictionary = CampaignData.building(c.state.factions[faction].key, key)
	if b.is_empty(): # not in this faction's set (the Dead have no farm)
		return false
	var level: int = c.state.cities[ci].buildings.get(key, 0)
	var hired := _hired_level(c, faction, key)
	var m := muster(c, faction)
	if (hired > 0 or b.has("gate_hp")) and m >= 0 and ci != m:
		return false
	if hired > 0:
		return level < hired
	if b.has("support") or b.has("armour") or b.has("bones_income"):
		for ct: Dictionary in c.state.cities:
			if ct.owner == faction and ct.building.get("key", "") == key:
				return false
	if b.has("support"):
		return _near_support(c, faction)
	if b.has("armour"):
		return b.armour[mini(level + 1, b.armour.size() - 1)] > c.armour(faction)
	return true


## The faction's troops weigh AI.farm_near of its support or more. A faction whose economy has no food rule never wants a
## farm: its troops are fed by something else (the Dead's bones, phase 8 Part 2).
static func _near_support(c: Campaign, faction: int) -> bool:
	if not CampaignData.economy(c.faction_kind(faction)).get("food", true):
		return false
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
			if key == CampaignData.promotes_key(c.state.factions[faction].key) and not GameData.UNITS[k].get("next", []).is_empty():
				level = maxi(level, 2) # the first promotion (Campaign.promote: tier t needs the promoting building t); level 3 is not chased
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
	var income := c.income(faction) # OPT-14: buying troops changes no income, so once for the whole loop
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
				var size := Regiments.size_of(key)
				var price: int = GameData.UNITS[key].cost * size
				var bones: int = c.bone_price(key, size)
				if (
					c.state.factions[faction].gold - price >= keep
					and c.bones(faction) - bones >= 0
					and not _capped(c, faction, ci, key)
					and _affordable_upkeep(c, faction, key, income)
					and c.can_recruit(ci, key) == "" # the buildings, the binding cap and the gold: the rest is held back above
					and c.recruit(ci, key)
				):
					bought = true
					break


## Whether the upkeep after one more batch of `key` stays within the share of the income the computer allows itself.
static func _affordable_upkeep(c: Campaign, faction: int, key: String, income := -1) -> bool:
	var after := c.upkeep(faction, { key: Regiments.size_of(key) })
	return after <= (income if income >= 0 else c.income(faction)) * CampaignData.AI.upkeep_share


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
		var held := 0 # this kind of engine in the faction's armies and this garrison, so a field army's rams count too (BUG-28)
		for g: Dictionary in c.state.cities[city].garrison_regiments:
			held += g.men if g.key == key else 0
		for a: Dictionary in c.state.armies:
			if a.faction == faction:
				for g: Dictionary in a.regiments:
					held += g.men if g.key == key else 0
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
			if c.promote(city, g.id, to):
				done += n
				again = true
				break # the counts changed: choose afresh
	return done


## The choice of `key`'s `next` that the faction has the fewest men of among those `city`'s barracks allows, "" when none.
static func _thinnest(c: Campaign, faction: int, city: int, key: String) -> String:
	var best := ""
	var fewest := 1 << 30
	var all := c.troops(faction)
	var promotes := CampaignData.promotes_key(c.state.factions[faction].key)
	for to: String in GameData.UNITS[key].get("next", []):
		if c.state.cities[city].buildings.get(promotes, 0) >= GameData.UNITS[to].tier and all.get(to, 0) < fewest:
			best = to
			fewest = all.get(to, 0)
	return best


## The troops a city may hire: first entry three times, then every other unlocked entry once. A reason that is about the
## price (gold, a bones faction's bones) or its binding cap keeps the key in the cycle: the per-batch check refuses it
## while it cannot be paid, and the AI hires it again once it can.
static func _cycle(c: Campaign, city: int) -> Array[String]:
	var keys: Array[String] = []
	for tier: Array in GameData.FACTIONS[c.state.factions[c.state.cities[city].owner].key].recruits:
		for k: String in tier:
			if c.can_recruit(city, k) in ["", "Not enough gold", "Not enough bones", "Binding full"]:
				keys.append(k)
	if not keys.is_empty():
		keys.insert(0, keys[0])
		keys.insert(0, keys[0])
	return keys


## The nearest city (turns of march over known land from a cell) the faction knows and does not own; a human faction's
## city wins a tie, then the lower index. -1 if there is none. Fog: a city never seen is no target.
static func target_city(c: Campaign, faction: int, from: Vector2i) -> int:
	var best := -1
	var best_key := Vector2i(1 << 30, 0)
	for i in c.state.cities.size():
		var owner: int = c.state.cities[i].owner
		if owner == faction:
			continue
		var known := c.known_city(faction, i)
		if known.is_empty():
			continue
		var steps := _turns(c, faction, from, c.state.cities[i].cell)
		if steps < 0:
			continue
		var kowner: int = known.get("owner", owner)
		var human: bool = kowner >= 0 and c.state.factions[kowner].controller == "human"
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
	var city := c.state.city_at_cell(a.cell)
	if a.target != Campaign.NO_CELL or a.hero != "" or city < 0 or c.state.cities[city].owner != a.faction:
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
## Fog: the town is weighed as `viewer` (default: the attacker) last saw it (Campaign.known_city: garrison, wall, towers,
## gate), and only a defending army `viewer` sees counts. A town it has never seen: INF (best_target never asks about one).
## `armour` is the attacker's gear as `viewer` knows it (-1: the attacker's own, when it is the viewer).
static func sortie_odds(
	c: Campaign,
	faction: int,
	units: Dictionary,
	city: int,
	hero := "",
	viewer := -1,
	armour := -1,
) -> float:
	viewer = faction if viewer < 0 else viewer
	armour = c.armour(faction) if armour < 0 else armour
	var ct: Dictionary = c.state.cities[city]
	var known := c.known_city(viewer, city)
	if known.is_empty():
		return INF
	var st := BattleSetup.new()
	st.defender = 1
	var held: Dictionary = known.get("garrison", { }).duplicate()
	var held_hero := ""
	for a: Dictionary in c.state.armies:
		if a.cell == ct.cell and a.faction != faction and c.sees_army(viewer, a.id):
			for g: Dictionary in a.regiments:
				held[g.key] = held.get(g.key, 0) + g.men
			held_hero = held_hero if held_hero != "" else a.hero
	st.sides = [
		{ units = units, hero = hero, smithy = armour },
		{ units = held, hero = held_hero, smithy = int(known.get("armour", 0)) },
	]
	var wall: int = known.get("wall", 0)
	if wall > 0 and known.owner >= 0:
		st.gate = { hp = known.get("gate_hp", ct.gate_hp) }
		st.towers.resize(CampaignData.buildings_of(c.state.factions[known.owner].key).towers.count[known.get("towers", 0)])
		st.ladder_spots.resize(CityLayouts.BY_SIZE[known.size].ladders.size())
		if c.siege_of(city).get("faction", -1) == faction: # already besieging: its ladders count
			st.ladders = c.ladders(city)
	if ct.food <= 0 and c.siege_of(city).get("faction", -1) == faction: # a besieger knows the town starves
		st.sides[1].hungry = true
	var other := AutoResolve.side_strength(st, 1)
	return INF if other <= 0.0 else AutoResolve.side_strength(st, 0) / other


## Road steps of the nearest foe army (any other faction) within AI.threat_steps of the city whose odds against it
## (sortie_odds: the city's defence as it stands, armies in it included) are AI.threat_odds or better; -1 when none.
## Fog: only a foe army the faction sees now or saw within AI_MEMORY turns counts, at the cell it was last seen on.
static func _threat_steps(c: Campaign, city: int, faction: int) -> int:
	var nearest := -1
	for a: Dictionary in c.state.armies:
		if a.faction == faction:
			continue
		var seen := _known_army(c, faction, a)
		if seen.is_empty() or _too_far(seen.cell, c.state.cities[city].cell, CampaignData.AI.threat_steps):
			continue
		var steps := _turns(c, faction, seen.cell, c.state.cities[city].cell)
		if steps < 0 or steps > CampaignData.AI.threat_steps or (nearest >= 0 and steps >= nearest):
			continue
		var odds := sortie_odds(
			c, a.faction, seen.get("units", { }), city, String(seen.get("hero", "")), faction, int(seen.get("armour", 0))
		)
		if odds >= CampaignData.AI.threat_odds:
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
		if total[g.key] == g.men or counts[g.key] - g.men > home - g.men / 2.0: # a key of one regiment goes at any keep_home (BUG-28)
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
## goes at the best target of those troops (_best_dest: a city or a seen camp) if there is one, and marches at once. The
## army's hero is the type pick_hire chooses. It is the turn's last move.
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
	var dest := _best_dest(c, faction, c.state.cities[from].cell, all, hero)
	if dest == Campaign.NO_CELL:
		return
	if id < 0:
		id = c.raise_army(from, pick_hire(c, from))
	if id < 0:
		return # cannot happen: `from` was picked by can_raise_army and nothing was spent since
	for g: Dictionary in sent:
		c.transfer(id, g.id, true)
	c.move_army(id, dest)


## An army of the city's owner that stands in the city with no plan (target -1), -1 when none: a sortie fills it
## instead of raising a new one.
static func _idle_army(c: Campaign, city: int) -> int:
	for id in c.state.armies_on(c.state.cities[city].cell):
		var a: Dictionary = c.state.armies[c.army_index(id)]
		if a.faction == c.state.cities[city].owner and a.target == Campaign.NO_CELL \
				and int(a.get("champion", { }).get("wounded", 0)) == 0: # a wounded hero cannot march out
			return id
	return -1


## The faction's muster city, where it gathers its strength: of its cities with barracks (where an army can be raised)
## the one with the largest garrison, the lower index on a tie; -1 when it has none. The computer hires there first
## (recruit) and its idle armies go there (_plan), so its sorties come out of one large garrison (square law: one
## stack of 2n is worth two of n twice over).
static func muster(c: Campaign, faction: int) -> int:
	var best := -1
	var most := -1
	var promotes := CampaignData.promotes_key(c.state.factions[faction].key)
	for i in c.state.cities.size():
		var ct: Dictionary = c.state.cities[i]
		if ct.owner == faction and ct.buildings.get(promotes, 0) >= 1 and Regiments.men(ct.garrison_regiments) > most:
			best = i
			most = Regiments.men(ct.garrison_regiments)
	return best
