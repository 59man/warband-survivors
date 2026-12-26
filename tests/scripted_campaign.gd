extends SceneTree
## godot --headless --path . -s tests/scripted_campaign.gd -- --seed=1 [--turns=80] [--size=small|medium|large [--map-seed=N]]
##   [--faction=<kind>] [--rival=<kind> (the one computer faction, instead of the size's default ones)] [--difficulty=easy|normal|hard]
## It plays a generated map (Campaign.generated, the size's default number of factions, the bot's faction the kind
## --faction names: the Humans by default) from --map-seed (default --seed); --size picks the size (default small);
## --seed then seeds the campaign. (Pass --size=fixed for the old fixed hand-made map.)
## A bot plays every "human" faction: it builds and hires as the computer does (CampaignAI.economy); from turn 6, every
## 6 turns, it raises an army where it may and marches every army at the nearest city it does not own; a besieging army
## storms the city whenever it can, else waits. The computer plays the rest (CampaignAI: builds, picks its fights by
## odds, defends). A battle with a person is calculated when the odds are AUTO_RESOLVE_ODDS or better, else fought by
## BattleSim at size 0.25 with every side "ai". Prints a CAMPAIGN line (winner, battles, cities taken, troops hired per
## faction) and a CAMPAIGN_MAP line (cities each faction holds at turn 30 and at the end, "-1" for unclaimed; unclaimed
## cities at turns 30, 40 and 60, the first turn a computer faction took a city, the first turn a computer faction
## attacked or took another faction's city, the median turns a siege lasted, cities that
## changed hands after turn 30, the first turn a faction was out).

const SIZE := 0.25
const BATTLE_CAP := 20.0 * 60.0 # sim seconds
const HOME_GUARD := 200 # men the bot keeps in a city's garrison when it raises an army there


func _initialize() -> void:
	var seed := 1
	var max_turns := 80
	var size := "small" # a generated map by default; --size picks another
	var map_seed := -1
	var difficulty := "normal" # --difficulty picks a CampaignData.AI_LEVELS key (phase 8 Part 1)
	var rival := ""
	var faction := "humans" # --faction picks the kind the person (and so the bot) plays (phase 8 Part 2)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			seed = int(a.substr(7))
		elif a.begins_with("--turns="):
			max_turns = int(a.substr(8))
		elif a.begins_with("--size="):
			size = a.substr(7)
		elif a.begins_with("--map-seed="):
			map_seed = int(a.substr(11))
		elif a.begins_with("--difficulty="):
			difficulty = a.substr(13)
		elif a.begins_with("--rival="):
			rival = a.substr(8)
		elif a.begins_with("--faction="):
			faction = a.substr(10)
	var c := Campaign.create(seed)
	c.state.difficulty = difficulty
	if size != "fixed": # --size=fixed keeps the old fixed hand-made map
		map_seed = seed if map_seed < 0 else map_seed
		var s: CampaignState
		if rival == "":
			s = Campaign.generated(map_seed, size, faction, CampaignData.MAP_SIZES[size].factions[2])
		else:
			var plan: Array[Dictionary] = [{ key = faction, controller = "human", hero = "" }, { key = rival, controller = "ai", hero = "" }]
			s = Campaign.setup(map_seed, size, plan, "normal")
		s.seed = seed
		s.difficulty = difficulty
		var rng := RandomNumberGenerator.new()
		rng.seed = seed
		s.rng_state = rng.state
		c = Campaign.from_state(s)
	var at30 := "" # cities per faction when turn 30 begins
	var neutral := { } # turn (30, 40, 60) -> unclaimed cities when it begins
	var first_attack := -1 # first turn a computer faction attacked (Campaign.stats.attacks) or took another faction's city
	var first_take := -1 # first turn a computer faction took a city (from any owner, neutral included)
	var siege_seen := { } # city -> the siege's last seen turn count (siege.turns)
	var siege_durs: Array[int] = [] # siege rounds each finished siege lasted
	var late := 0 # cities that changed hands after turn 30
	var first_out := -1 # first turn a faction was out (no city)
	var fought := 0
	var calculated := 0
	var result := "none"
	var winner := -1
	var changes := 0
	var taken := { } # faction -> cities it took (a neutral city entered counts)
	var shared := 0 # rounds in which two hostile armies stood on one node that is not a city (a siege is such a node)
	var hero_levels := { } # faction -> the highest level any of its heroes has reached (phase D Part 2 Task 5)
	var owners_seen: Array[int] = []
	for city in c.state.cities:
		owners_seen.append(city.owner)
	var empty: Array[String] = [] # factions stuck alive with no troops: a failure (see below)
	var was_empty := { } # faction -> true when it had no troops at the last 10-turn sample
	var troops := [] # "turn:humans/dead" men (armies and garrisons) every 10 turns, to see whether upkeep bleeds a side dry
	var army_ids := { } # faction -> {army id: true}, every army it had
	var peak := { } # faction -> most armies at once
	var peak30 := { } # the same up to turn 30
	var ids30 := { } # faction -> all armies it had up to turn 30
	while true:
		var r := c.advance()
		_sample_sieges(c, siege_seen, siege_durs)
		if at30 == "" and c.state.turn >= 30:
			at30 = _held(c)
		for t: int in [30, 40, 60]:
			if not neutral.has(t) and c.state.turn >= t:
				neutral[t] = c.state.cities.filter(func(ct: Dictionary) -> bool: return ct.owner < 0).size()
		for at: Dictionary in c.stats.attacks:
			if first_attack < 0 and not c.is_human(at.by):
				first_attack = at.turn
		if first_out < 0 and c.state.factions.any(func(f: Dictionary) -> bool: return not f.alive):
			first_out = c.state.turn
		var now := { }
		for a: Dictionary in c.state.armies:
			if not army_ids.has(a.faction):
				army_ids[a.faction] = { }
			army_ids[a.faction][a.id] = true
			now[a.faction] = now.get(a.faction, 0) + 1
			if c.state.turn <= 30:
				ids30[a.faction] = ids30.get(a.faction, { })
				ids30[a.faction][a.id] = true
		for f: int in now:
			peak[f] = maxi(peak.get(f, 0), now[f])
			if c.state.turn <= 30:
				peak30[f] = maxi(peak30.get(f, 0), now[f])
		for i in c.state.cities.size():
			if c.state.cities[i].owner != owners_seen[i]:
				changes += 1
				late += 1 if c.state.turn > 30 else 0
				if first_take < 0 and c.state.cities[i].owner >= 0 and not c.is_human(c.state.cities[i].owner):
					first_take = c.state.turn
				if (
					first_attack < 0 and owners_seen[i] >= 0 and c.state.cities[i].owner >= 0
					and not c.is_human(c.state.cities[i].owner)
				):
					first_attack = c.state.turn
				taken[c.state.cities[i].owner] = taken.get(c.state.cities[i].owner, 0) + 1
				owners_seen[i] = c.state.cities[i].owner
		if r.kind == "over":
			winner = r.winner
			result = "win" if c.state.factions[r.winner].controller == "human" else "loss"
			break
		if r.kind == "battle":
			if c.odds() >= CampaignData.AUTO_RESOLVE_ODDS:
				c.auto_resolve()
				calculated += 1
			else:
				var st := c.battle_setup(SIZE)
				for d in st.sides:
					d.controller = "ai"
				var sim := BattleSim.new(st)
				while not sim.over() and sim.time < BATTLE_CAP:
					sim.step()
				c.apply_result(st, sim.result())
				fought += 1
			_sample_heroes(c, hero_levels)
		elif r.kind == "turn":
			_sample_heroes(c, hero_levels)
			if c.state.turn > max_turns:
				break
			if r.faction == 0 and c.state.turn % 10 == 0:
				var by: Array[String] = []
				for f in c.state.factions.size():
					by.append(str(Campaign.men(c.troops(f))))
					# Stuck: alive with no troops at two samples in a row from turn 20 on. One sample is a faction that lost
					# its garrison and its barracks and is building and hiring again.
					var none: bool = c.state.factions[f].alive and Campaign.men(c.troops(f)) == 0
					if c.state.turn >= 20 and none and was_empty.get(f, false):
						empty.append("%s at turn %d" % [c.state.factions[f].key, c.state.turn])
					was_empty[f] = none
				troops.append("%d:%s" % [c.state.turn, "/".join(by)])
			if r.faction == 0:
				shared += _hostile_on_one_node(c)
			_bot_turn(c, r.faction)
			c.end_turn()
	var owners: Array[String] = []
	for city in c.state.cities:
		owners.append(str(city.owner))
	var hired: Array[String] = []
	var took: Array[String] = []
	for f in c.state.factions.size():
		hired.append("%s:%d" % [c.state.factions[f].key, c.recruited.get(f, 0)])
		took.append("%s:%d" % [c.state.factions[f].key, taken.get(f, 0)])
	print(
		"CAMPAIGN seed=%d difficulty=%s turns=%d result=%s battles=%d fought=%d calculated=%d cities=%s winner=%d changes=%d took=%s recruited=%s"
		% [
			seed, c.state.difficulty, c.state.turn, result, fought + calculated, fought, calculated, ",".join(owners),
			winner, changes, ",".join(took), ",".join(hired),
		]
	)
	var levels: Array[String] = []
	var camps: Array[String] = []
	var camps_beaten := { } # faction -> the camps it beat (Campaign._camp_loot sets beaten_by, for computer and person alike)
	for ct: Dictionary in c.state.camps:
		if ct.get("beaten", false):
			camps_beaten[int(ct.get("beaten_by", -1))] = int(camps_beaten.get(int(ct.get("beaten_by", -1)), 0)) + 1
	for f in c.state.factions.size():
		levels.append("%s:%d" % [c.state.factions[f].key, int(hero_levels.get(f, 0))])
		camps.append("%s:%d" % [c.state.factions[f].key, int(camps_beaten.get(f, 0))])
	print(
		"CAMPAIGN_HEROES seed=%d hero_levels=%s camps_beaten=%s (highest hero level, camps each faction beat)"
		% [seed, ",".join(levels), ",".join(camps)]
	)
	var armies: Array[String] = []
	var by30: Array[String] = []
	for f in c.state.factions.size():
		armies.append(
			"%s:%d/%d" % [c.state.factions[f].key, army_ids.get(f, { }).size(), peak.get(f, 0)],
		)
		by30.append("%s:%d/%d" % [c.state.factions[f].key, ids30.get(f, { }).size(), peak30.get(f, 0)])
	print(
		"CAMPAIGN_ARMIES seed=%d armies=%s by_turn_30=%s (all armies / most at once)"
		% [seed, ",".join(armies), ",".join(by30)]
	)
	print("CAMPAIGN_TROOPS seed=%d troops=%s (turn:men of each faction)" % [seed, " ".join(troops)])
	print(
		(
			"CAMPAIGN_MAP seed=%d size=%s map_seed=%d factions=%d turn=%d winner=%d cities_turn30=%s cities_end=%s"
			+ " neutral_t30=%s neutral_t40=%s neutral_t60=%s first_take=%d first_attack=%d siege_median=%d siege_max=%d sieges=%d"
			+ " changes_after30=%d first_out=%d"
		)
		% [
			seed,
			size if size != "" else "fixed",
			map_seed,
			c.state.factions.size(),
			c.state.turn,
			winner,
			at30 if at30 != "" else "-",
			_held(c),
			neutral.get(30, "-"),
			neutral.get(40, "-"),
			neutral.get(60, "-"),
			first_take,
			first_attack,
			_median_int(siege_durs),
			_max_int(siege_durs),
			siege_durs.size(),
			late,
			first_out,
		]
	)
	var dry: Array[String] = []
	for f in c.state.factions.size():
		dry.append("%s:%d" % [c.state.factions[f].key, c.stats.deserted.get(f, 0)])
	print("CAMPAIGN_DESERT seed=%d rounds_with_desertion=%s" % [seed, ",".join(dry)])
	print("CAMPAIGN_NODES seed=%d hostile_shared=%d field=%d" % [seed, shared, c.stats.fields])
	print(
		"CAMPAIGN_SIEGE seed=%d sieges=%d assaults=%d sallies=%d starved=%d"
		% [seed, c.stats.sieges, c.stats.assaults, c.stats.sallies, c.stats.starved]
	)
	for f in c.state.factions.size():
		# The person's faction that just lost its home (result loss) may hold a city with no troops: that is how it lost.
		var lost: bool = result == "loss" and c.state.factions[f].controller == "human"
		if c.state.factions[f].alive and Campaign.men(c.troops(f)) == 0 and not lost:
			empty.append("%s at the end" % c.state.factions[f].key)
	if not empty.is_empty():
		print("FAIL scripted campaign: a faction is alive with no troops anywhere: ", ", ".join(empty))
		quit(1)
		return
	quit(0)


## Tracks siege lengths: records the siege's own turn count (siege.turns) once the siege is gone, or when a new siege
## begins on the same city between samples (its turns drop back). A length is in siege rounds, so a lift-and-return
## counts as separate short sieges, not one long one.
func _sample_sieges(c: Campaign, seen: Dictionary, durs: Array[int]) -> void:
	for ci in c.state.cities.size():
		var s: Dictionary = c.state.cities[ci].siege
		if not s.is_empty():
			var t := int(s.get("turns", 0))
			if seen.has(ci) and t < int(seen[ci]):
				durs.append(int(seen[ci]))
			seen[ci] = t
		elif seen.has(ci):
			durs.append(int(seen[ci]))
			seen.erase(ci)


## Records the highest hero level each faction has reached so far (a hero that later falls keeps its level on the record
## while it lives; the line reports the best reached, phase D Part 2 Task 5).
func _sample_heroes(c: Campaign, levels: Dictionary) -> void:
	for a: Dictionary in c.state.armies:
		var rec: Dictionary = a.get("champion", { })
		if not rec.is_empty():
			levels[a.faction] = maxi(int(levels.get(a.faction, 0)), int(rec.level))


func _median_int(values: Array[int]) -> int:
	if values.is_empty():
		return -1
	var sorted := values.duplicate()
	sorted.sort()
	return sorted[sorted.size() / 2]


func _max_int(values: Array[int]) -> int:
	if values.is_empty():
		return -1
	return values.max()


## Cities each faction holds, "f0:2,f1:3,-1:4" (-1: unclaimed).
func _held(c: Campaign) -> String:
	var out: Array[String] = []
	for f in range(-1, c.state.factions.size()):
		var n := c.state.cities.filter(
			func(ct: Dictionary) -> bool:
				return ct.owner == f,
		).size()
		out.append("%s:%d" % ["-1" if f < 0 else "f%d" % f, n])
	return ",".join(out)


## How many cells without a city hold armies of two factions at the start of a round (beaten armies retreat, so none).
func _hostile_on_one_node(c: Campaign) -> int:
	var n := 0
	var seen := { } # cell -> faction of the first army there
	for a: Dictionary in c.state.armies:
		if c.state.city_at_cell(a.cell) < 0 and seen.get(a.cell, a.faction) != a.faction:
			n += 1
		seen[a.cell] = a.faction
	return n


## On a march turn the bot first raises an army in every city that may (Campaign.raise_army) and holds at least
## 2 x HOME_GUARD men, and fills it after hiring with the garrison above HOME_GUARD men; then every army of its marches.
func _bot_turn(c: Campaign, faction: int) -> void:
	if c.is_horde(faction): # a horde has no towns to raise armies in: the bot plays it as the computer does (phase 8)
		CampaignAI.take_turn(c, faction)
		return
	var t := c.state.turn - 6
	var march := t >= 0 and t % 6 == 0
	var raised: Array[int] = []
	for ci in c.state.cities.size():
		var garrison: Array = c.state.cities[ci].garrison_regiments
		if (
			march and c.state.cities[ci].owner == faction and Regiments.men(garrison) >= 2 * HOME_GUARD
			and c.raise_army(ci) >= 0
		):
			raised.append(c.state.armies[-1].id)
	CampaignAI.place_converts(c, faction) # a converts faction places its pool as the computer does (phase 8 Part 4)
	CampaignAI.economy(c, faction)
	for id in raised:
		var garrison: Array = c.state.cities[c.state.city_at_cell(c.state.armies[c.army_index(id)].cell)].garrison_regiments
		var left := Regiments.men(garrison)
		for g: Dictionary in garrison.duplicate(): # whole regiments while HOME_GUARD men stay
			if left - g.men >= HOME_GUARD and c.transfer(id, g.id, true):
				left -= g.men
	for a: Dictionary in c.state.armies:
		var besieged := c.besieged_city(a.id)
		if a.faction == faction and besieged >= 0: # a besieger storms when it can, else waits
			c.assault(besieged)
			return
	for a: Dictionary in c.state.armies.duplicate(): # a person confirms his marches of earlier turns
		if a.faction == faction and c.army_index(a.id) >= 0 and c.has_order(a.id):
			c.march_on(a.id)
			if not c.state.pending_battle.is_empty():
				return
	if not march:
		return
	for a: Dictionary in c.state.armies.duplicate():
		if a.faction == faction and c.army_index(a.id) >= 0:
			var target := CampaignAI.target_city(c, faction, a.cell)
			if target >= 0:
				c.move_to_node(a.id, c.state.cities[target].node)
			if not c.state.pending_battle.is_empty():
				return
