extends SceneTree
## godot --headless --path . -s tests/scripted_campaign.gd -- --seed=1 [--turns=80]
## A bot plays every "human" faction (hires with all its gold; from turn 6, every 6 turns, marches its army at the
## nearest city it does not own); the computer plays the rest. A battle with a person is calculated when the odds
## are AUTO_RESOLVE_ODDS or better, else fought by BattleSim at size 0.25 with every side "ai". Prints one CAMPAIGN line.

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
	while true:
		var r := c.advance()
		if r.kind == "over":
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
			_bot_turn(c, r.faction)
			c.end_turn()
	var owners: Array[String] = []
	for city in c.state.cities:
		owners.append(str(city.owner))
	print(
		"CAMPAIGN seed=%d turns=%d result=%s battles=%d fought=%d calculated=%d cities=%s"
		% [seed, c.state.turn, result, fought + calculated, fought, calculated, ",".join(owners)]
	)
	quit(0)


func _bot_turn(c: Campaign, faction: int) -> void:
	CampaignAI.recruit(c, faction)
	var t := c.state.turn - 6
	if t < 0 or t % 6 != 0:
		return
	for a: Dictionary in c.state.armies:
		if a.faction == faction:
			var target := CampaignAI.target_city(c, faction, a.node)
			if target >= 0:
				c.move_army(a.id, c.state.cities[target].node)
			return
