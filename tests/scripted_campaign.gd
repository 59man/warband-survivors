extends SceneTree
## godot --headless --path . -s tests/scripted_campaign.gd -- --seed=1 [--turns=80]
## A bot plays every "human" faction (hires with all its gold; from turn 6, every 6 turns, marches its army at the
## nearest city it does not own; a besieging army storms the city whenever it can, else waits); the computer plays the rest (CampaignAI: builds, picks its fights by odds, defends). A battle with a person is calculated when the odds
## are AUTO_RESOLVE_ODDS or better, else fought by BattleSim at size 0.25 with every side "ai". Prints a CAMPAIGN line (winner, battles, cities taken, troops hired per faction).

const SIZE := 0.25
const BATTLE_CAP := 20.0 * 60.0 # sim seconds


func _initialize() -> void:
	var seed := 1
	var max_turns := 80
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			seed = int(a.substr(7))
		elif a.begins_with("--turns="):
			max_turns = int(a.substr(8))
	var c := Campaign.create(seed)
	var fought := 0
	var calculated := 0
	var result := "none"
	var winner := -1
	var changes := 0
	var taken := { } # faction -> cities it took (a neutral city entered counts)
	var shared := 0 # rounds in which two hostile armies stood on one node that is not a city (a siege is such a node)
	var owners_seen: Array[int] = []
	for city in c.state.cities:
		owners_seen.append(city.owner)
	while true:
		var r := c.advance()
		for i in c.state.cities.size():
			if c.state.cities[i].owner != owners_seen[i]:
				changes += 1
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
		elif r.kind == "turn":
			if c.state.turn > max_turns:
				break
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
		"CAMPAIGN seed=%d turns=%d result=%s battles=%d fought=%d calculated=%d cities=%s winner=%d changes=%d took=%s recruited=%s"
		% [
			seed, c.state.turn, result, fought + calculated, fought, calculated, ",".join(owners),
			winner, changes, ",".join(took), ",".join(hired),
		]
	)
	print("CAMPAIGN_NODES seed=%d hostile_shared=%d field=%d" % [seed, shared, c.stats.fields])
	print(
		"CAMPAIGN_SIEGE seed=%d sieges=%d assaults=%d sallies=%d starved=%d"
		% [seed, c.stats.sieges, c.stats.assaults, c.stats.sallies, c.stats.starved]
	)
	quit(0)


## How many nodes without a city hold armies of two factions at the start of a round (beaten armies retreat, so none).
func _hostile_on_one_node(c: Campaign) -> int:
	var n := 0
	var seen := { } # node -> faction of the first army there
	for a: Dictionary in c.state.armies:
		if c.state.city_at(a.node) < 0 and seen.get(a.node, a.faction) != a.faction:
			n += 1
		seen[a.node] = a.faction
	return n


func _bot_turn(c: Campaign, faction: int) -> void:
	CampaignAI.recruit(c, faction)
	for a: Dictionary in c.state.armies:
		var besieged := c.besieged_city(a.id)
		if a.faction == faction and besieged >= 0: # a besieger storms when it can, else waits
			c.assault(besieged)
			return
	var t := c.state.turn - 6
	if t < 0 or t % 6 != 0:
		return
	for a: Dictionary in c.state.armies:
		if a.faction == faction:
			var target := CampaignAI.target_city(c, faction, a.node)
			if target >= 0:
				c.move_army(a.id, c.state.cities[target].node)
			return
