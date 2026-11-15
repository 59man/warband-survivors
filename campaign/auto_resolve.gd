class_name AutoResolve
extends RefCounted
## Calculated battles: the outcome of a two-sided BattleSetup from strength alone, no simulation.


## Fighting strength of an army: the sum of count x hp x dmg / attack_time over its troops and hero.
static func strength(units: Dictionary, hero: String) -> float:
	var s := 0.0
	var all := units.duplicate()
	if hero != "":
		all[hero] = all.get(hero, 0) + 1
	for key: String in all:
		var u: Dictionary = GameData.UNITS[key]
		s += all[key] * u.hp * u.dmg / u.attack_time
	return s


## A side's strength in a setup; a siege defender's gate and towers count too.
static func side_strength(setup: BattleSetup, side: int) -> float:
	var d: Dictionary = setup.sides[side]
	var s := strength(d.units, d.get("hero", ""))
	if side == setup.defender and not setup.gate.is_empty():
		s += setup.gate.hp * CampaignData.AUTO_GATE_WEIGHT
	if side == setup.defender:
		s += setup.towers.size() * CampaignData.AUTO_TOWER_WEIGHT
	return s


## Each side's strength varies by up to AUTO_JITTER; the stronger wins and loses 0.5 x weaker / stronger of every
## troop type (rounded down, the hero never), the loser loses everything. Two sides only.
static func resolve(setup: BattleSetup, rng: RandomNumberGenerator) -> BattleResult:
	var s: Array[float] = []
	for i in 2:
		s.append(
			side_strength(setup, i)
			* (1.0 + rng.randf_range(-CampaignData.AUTO_JITTER, CampaignData.AUTO_JITTER))
		)
	var r := BattleResult.new()
	r.winner = 0 if s[0] >= s[1] else 1
	var share := 0.5 * s[1 - r.winner] / maxf(s[r.winner], 0.001)
	for i in 2:
		var d: Dictionary = setup.sides[i]
		var alive := { }
		var dead := { }
		for key: String in d.units:
			var lost: int = d.units[key] if i != r.winner else floori(d.units[key] * share)
			if lost > 0:
				dead[key] = lost
			if d.units[key] - lost > 0:
				alive[key] = d.units[key] - lost
		if d.get("hero", "") != "":
			(alive if i == r.winner else dead)[d.hero] = 1
		r.survivors.append(alive)
		r.losses.append(dead)
	if not setup.gate.is_empty():
		r.gate_hp = setup.gate.hp if r.winner == setup.defender else 0.0
	return r
