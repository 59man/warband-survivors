extends RefCounted
## Test and dev-shot helper (not a test): a campaign on a generated map, built by hand from MapGen.make until the
## campaign itself can start on one. Every city gets a village's start; the first `factions` homes hold one faction
## each (the START factions in turn), each with an army; the other cities are neutral.


static func campaign(seed: int, size: String, factions: int) -> Campaign:
	var s := CampaignState.create(seed)
	var m := MapGen.make(seed, size, factions)
	s.map = m
	var start_factions: Array = CampaignData.START.factions
	s.factions.clear()
	s.cities.clear()
	s.armies.clear()
	s.next_army_id = 0
	for i in m.homes.size():
		var f: Dictionary = start_factions[i % start_factions.size()].duplicate(true)
		f.home = m.homes[i]
		s.factions.append(f.merged({ alive = true }))
	var template: Dictionary = CampaignData.START.cities[1]
	for n in m.nodes.size():
		if m.nodes[n].city == "":
			continue
		var owner: int = m.homes.find(n)
		var city: Dictionary = (CampaignData.START.cities[0] if owner >= 0 else template).duplicate(
			true
		)
		city.node = n
		city.owner = owner
		var gate_hp: float = CampaignData.BUILDINGS.wall.gate_hp[city.buildings.get("wall", 0)]
		s.cities.append(
			city.merged(
				{
					building = { },
					slots = { },
					gate_hp = gate_hp,
					food = CampaignData.FOOD[city.size],
					siege = { },
					sally_turn = -1,
				},
			),
		)
	for i in m.homes.size():
		s.armies.append(
			{
				id = s.next_army_id,
				faction = i,
				hero = "hero",
				node = m.homes[i],
				units = { spearman = 60, recruit = 60, archer = 40 },
				hero_back = 0,
				moves_left = CampaignData.ARMY_MOVES,
				target = -1,
				leader = "",
			},
		)
		s.next_army_id += 1
	return Campaign.from_state(s)
