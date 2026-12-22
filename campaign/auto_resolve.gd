class_name AutoResolve
extends RefCounted
## Calculated battles: the outcome of a two-sided BattleSetup from strength alone, no simulation.


## Fighting strength of an army by Lanchester's square law: (sum of count x dps) x (sum of count x hp) over its troops
## and hero, so doubling the numbers quadruples it. A troop's dps is dmg / attack_time, times its class's
## AUTO_CLASS_DPS weight (a mage's dps is its spell's `ai_dps`, an engine or a summoned troop counts nothing); its hit points count divided by
## its GameData.armour_factor (armour against no pierce).
static func strength(units: Dictionary, hero: String) -> float:
	var t := _totals(units, hero)
	return t.dps * t.hp


## A side's strength in a setup. A siege defender's gate adds hit points (AUTO_GATE_WEIGHT each) and its towers add
## damage (AUTO_TOWER_WEIGHT x a tower's dps each) to the sums before they are multiplied; its wall multiplies its
## troops' hit points by 1 + AUTO_WALL_WEIGHT x wall_factor. Each of the attacker's rams takes AUTO_RAM_GATE of the
## counted gate (AUTO_RAM_GATE_MAX at most), and a ladder on every spot AUTO_LADDER_GATE of it (who climbs over needs no gate); each of its mangonels AUTO_MANGONEL_TOWER of the counted tower damage (all of it at
## most) and AUTO_MANGONEL_WALL of the wall's worth (all of it at most). A hungry side's whole dps is cut to GameData.HUNGRY_DMG.
## Armour: each troop's and the hero's armour plus the side's `smithy` (and its hero `bonus.army_armour`), against the other side's mean pierce.
## A hero's `army_dmg` multiplies the side's strength by (1 + AUTO_HERO_DMG x army_dmg) and `army_morale` by
## (1 + AUTO_HERO_MORALE x army_morale) (phase D Part 2 Task 3; BattleSetup side `bonus`).
## `tune` is for tests/auto_resolve_fit.gd only: any of { weights (class weights), fear, ram_gate, ladder_gate, mangonel_tower, mangonel_wall, gate, tower, wall } in place of
## the data's AUTO_* values.
static func side_strength(setup: BattleSetup, side: int, tune := { }) -> float:
	var d: Dictionary = setup.sides[side]
	var bonus: Dictionary = d.get("bonus", { })
	var t := _totals(
		d.units,
		d.get("hero", ""),
		_is_field(setup),
		d.get("smithy", 0) + int(bonus.get("army_armour", 0)),
		_pierce(setup.sides[1 - side].units, setup.sides[1 - side].get("hero", "")),
		tune.get("weights", { }),
		bonus,
		GameData.weather(setup.weather),
	)
	if _is_field(setup): # fear (phase 8 Part 5): the foe's aura wears down the men who can feel it, so they count for less
		var f := _fear_of(setup, 1 - side) * _fearful_share(setup, side)
		t.hp /= 1.0 + tune.get("fear", CampaignData.AUTO_FEAR) * f
	if side == setup.defender:
		if not setup.gate.is_empty():
			var rammed := minf(
				CampaignData.AUTO_RAM_GATE_MAX,
				tune.get("ram_gate", CampaignData.AUTO_RAM_GATE)
				* _rams(setup.sides[1 - side].units),
			)
			var breached := minf( # a mangonel breaks the wall too (phase 7 Task 14b)
				1.0,
				tune.get("mangonel_wall", CampaignData.AUTO_MANGONEL_WALL) * _mangonels(setup.sides[1 - side].units),
			)
			t.hp = (
				t.hp * (1.0 + tune.get("wall", CampaignData.AUTO_WALL_WEIGHT) * wall_factor(setup) * (1.0 - breached))
				+ setup.gate.hp * tune.get("gate", CampaignData.AUTO_GATE_WEIGHT) * (1.0 - rammed)
				* (1.0 - tune.get("ladder_gate", CampaignData.AUTO_LADDER_GATE) * ladder_share(setup))
			)
		var tower: Dictionary = GameData.UNITS.tower
		var broken := minf(
			1.0,
			tune.get("mangonel_tower", CampaignData.AUTO_MANGONEL_TOWER) * _mangonels(setup.sides[1 - side].units),
		)
		t.dps += (
			setup.towers.size() * tune.get("tower", CampaignData.AUTO_TOWER_WEIGHT) * tower.dmg / tower.attack_time
			* (1.0 - broken)
		)
	if d.get("hungry", false):
		t.dps *= GameData.HUNGRY_DMG
	var s: float = t.dps * t.hp
	if not bonus.is_empty(): # the hero's army effects on the calculated strength (phase D Part 2 Task 3)
		s *= (
			(1.0 + CampaignData.AUTO_HERO_DMG * float(bonus.get("army_dmg", 0.0)))
			* (1.0 + CampaignData.AUTO_HERO_MORALE * float(bonus.get("army_morale", 0.0)))
		)
	return s


## How many rams are in `units`: engines that break walls in melee (the Charger breaks walls too, but is no engine). A
## shooting engine that breaks walls (the Rock Thrower, phase 8 Part 3 Task 3) counts with the mangonels below, not here:
## it lowers the counted wall, never the counted gate. Read the fields, not the key.
static func _rams(units: Dictionary) -> int:
	var n := 0
	for key: String in units:
		var u: Dictionary = GameData.UNITS[key]
		if u.get("engine", false) and u.get("breaks_walls", false) and u.reach < GameData.RANGED_REACH:
			n += units[key]
	return n


## How many mangonels are in `units`: engines that shoot (phase 7 Ruling 13). The Rock Thrower shoots too, so it counts
## here (its `breaks_walls` does not matter: each of them takes AUTO_MANGONEL_WALL of the wall's worth).
static func _mangonels(units: Dictionary) -> int:
	var n := 0
	for key: String in units:
		var u: Dictionary = GameData.UNITS[key]
		if u.get("engine", false) and u.reach >= GameData.RANGED_REACH:
			n += units[key]
	return n


## A side's mean `fear` (the morale a second a band takes off foes near it) over its fighting men and its hero.
static func _fear_of(setup: BattleSetup, side: int) -> float:
	return _mean_of(setup.sides[side], func(u: Dictionary) -> float: return u.get("fear", 0.0))


## The share of a side's fighting men who can feel fear (not undead, called or engines: GameData.fear_immune).
static func _fearful_share(setup: BattleSetup, side: int) -> float:
	return _mean_of(setup.sides[side], func(u: Dictionary) -> float: return 0.0 if GameData.fear_immune(u) else 1.0)


## The count-weighted mean of `f(unit data)` over a side's troops and hero, engines and called troops left out (_totals).
static func _mean_of(d: Dictionary, f: Callable) -> float:
	var all: Dictionary = d.units.duplicate()
	if d.get("hero", "") != "":
		all[d.hero] = all.get(d.hero, 0) + 1
	var n := 0
	var sum := 0.0
	for key: String in all:
		var u: Dictionary = GameData.UNITS[key]
		if u.get("engine", false) or u.get("summoned", false):
			continue
		n += all[key]
		sum += all[key] * f.call(u)
	return sum / n if n > 0 else 0.0


## What is left of a wall's worth against the ladders put up: 1 with none, 1 - LADDER_WALL_SHARE with every ladder spot taken.
static func wall_factor(setup: BattleSetup) -> float:
	return 1.0 - CampaignData.LADDER_WALL_SHARE * ladder_share(setup)


## The share of the wall's ladder spots with a ladder up, 0 to 1.
static func ladder_share(setup: BattleSetup) -> float:
	var spots := setup.ladder_spots.size()
	return minf(setup.ladders, spots) / spots if spots > 0 else 0.0


## No city is attacked (`add_city` sets the defender).
static func _is_field(setup: BattleSetup) -> bool:
	return setup.defender < 0


## The count-weighted mean pierce of `units` and the hero (0 for none): the hero's hits pierce in battle too.
static func _pierce(units: Dictionary, hero := "") -> float:
	var all := units.duplicate()
	if hero != "":
		all[hero] = all.get(hero, 0) + 1
	var n := 0
	var p := 0.0
	for key: String in all:
		if GameData.UNITS[key].get("engine", false) or GameData.UNITS[key].get("summoned", false):
			continue # engines and summoned troops are no fighters here (_totals)
		n += all[key]
		p += all[key] * GameData.UNITS[key].get("pierce", 0)
	return p / n if n > 0 else 0.0


static func _totals(
	units: Dictionary,
	hero: String,
	field := false,
	smithy := 0,
	pierce := 0.0,
	weights := { },
	bonus := { }, # the hero's battle effects: hero_hp, hero_dmg on the Captain, spell_power on the mages (BUG-29)
	weather := { }, # a GameData.WEATHER block (phase 10 Part 3): shooters, damaging spells and riders count for what the weather leaves them; empty = clear
) -> Dictionary:
	if weights.is_empty():
		weights = CampaignData.AUTO_FIELD_CLASS_DPS if field else CampaignData.AUTO_CLASS_DPS
	var all := units.duplicate()
	if hero != "":
		all[hero] = all.get(hero, 0) + 1
	var t := { dps = 0.0, hp = 0.0 }
	for key: String in all:
		var u: Dictionary = GameData.UNITS[key]
		if u.get("engine", false) or u.get("summoned", false):
			continue # an engine does not fight (phase 7 Ruling 12; a ram lowers the counted gate instead, side_strength), a summoned troop is never in an army (Ruling 1b)
		var dps: float = GameData.SPELLS[u.spell].ai_dps if u.has("spell") else GameData.dmg_of(u) / u.attack_time # a mage: its spell (Ruling 17)
		var hp_mult := 1.0
		if u.cls == "hero":
			dps *= 1.0 + float(bonus.get("hero_dmg", 0.0))
			hp_mult = 1.0 + float(bonus.get("hero_hp", 0.0))
		elif u.has("spell"):
			dps *= 1.0 + float(bonus.get("spell_power", 0.0))
		if not weather.is_empty():
			dps *= _weather_dps(u, weather)
		t.dps += all[key] * dps * weights.get(u.cls, 1.0)
		t.hp += (
			all[key] * GameData.hp_of(u) * hp_mult * (_morale_factor(u) if field else 1.0)
			/ GameData.armour_factor(u.get("armour", 0) + smithy, pierce)
		)
	return t


## The weather's share of a troop's dps, the fought battle's multipliers (BattleSim.apply_weather): a shooter's damage and half
## the share of reach it loses (reach is not damage), a damaging spell's power, a rider's charge. 1.0 in clear weather.
static func _weather_dps(u: Dictionary, w: Dictionary) -> float:
	var f := 1.0
	if u.has("spell"):
		return w.harm_mult if GameData.SPELLS[u.spell].kind == "area" else 1.0
	if u.reach >= GameData.RANGED_REACH:
		var r: float = u.reach * w.reach_mult
		if w.reach_cap > 0.0:
			r = minf(r, w.reach_cap)
		f = w.ranged_dmg_mult * (1.0 - (1.0 - r / u.reach) * CampaignData.AUTO_REACH_SHARE)
	if u.cls == "cav":
		f *= w.impact_mult
	return f


## What the loser of a battle keeps of `n` troops of type `key`: in a field battle AUTO_ROUT_KEEP of them, rounded down
## (the routed army marches off, Campaign._retreat); in a siege none; engines are always lost (BattleSim.result).
static func keep_of(key: String, n: int, field: bool) -> int:
	return floori(n * CampaignData.AUTO_ROUT_KEEP) if field and not GameData.UNITS[key].get("engine", false) else 0


## A troop's hit points count (morale / MORALE.default) to AUTO_MORALE_POWER in a field battle: troops that rout early (the Dead's
## swarm, hunters, shooters) are worth less than their hit points say, steady ones (spearmen, riders) more. The hero has no morale: 1.
static func _morale_factor(u: Dictionary) -> float:
	var steady: float = u.get("morale", GameData.MORALE.default) / GameData.MORALE.default
	return pow(steady, CampaignData.AUTO_MORALE_POWER)


## Each side's strength varies by up to AUTO_JITTER; the stronger wins and, by the square law, keeps
## sqrt(1 - weaker / stronger) of every troop type (the loss rounded down, the hero never lost), the loser of a
## field battle keeps AUTO_ROUT_KEEP of its troops (see keep_of) and loses the hero, the loser of a siege loses
## everything. Two sides only.
static func resolve(setup: BattleSetup, rng: RandomNumberGenerator, tune := { }) -> BattleResult:
	var s: Array[float] = []
	for i in 2:
		s.append(
			side_strength(setup, i, tune)
			* (1.0 + rng.randf_range(-CampaignData.AUTO_JITTER, CampaignData.AUTO_JITTER))
		)
	var r := BattleResult.new()
	r.winner = 0 if s[0] >= s[1] else 1
	var share := 1.0 - sqrt(1.0 - s[1 - r.winner] / maxf(s[r.winner], 0.001))
	if _is_field(setup):
		share = pow(share, CampaignData.AUTO_FIELD_LOSS)
	var field := _is_field(setup)
	for i in 2:
		var d: Dictionary = setup.sides[i]
		var alive := { }
		var dead := { }
		for key: String in d.units:
			var n: int = d.units[key]
			var lost: int = floori(n * share) if i == r.winner else n - keep_of(key, n, field)
			if i == r.winner and n == 1 and not GameData.UNITS[key].get("engine", false): # BUG-29: a lone monster can fall
				lost = 1 if rng.randf() < share else 0
			if lost > 0:
				dead[key] = lost
			if d.units[key] - lost > 0:
				alive[key] = d.units[key] - lost
		if d.get("hero", "") != "":
			(alive if i == r.winner else dead)[d.hero] = 1
		r.survivors.append(alive)
		r.losses.append(dead)
		r.regiment_losses.append(Regiments.losses_of(BattleSetup.regiments_of(d), alive)) # the fullest regiments first
	# The raised (phase 8 Part 2): a rough estimate for a faction whose units have `raise` (GameData.UNITS), never zero
	# for a battle the Dead win (Review Focus 4); the fought sim raises by chance through its own rng.
	for i in 2:
		if i != r.winner: # BUG-29: only the winner's raisers get to raise
			r.raised.append(0)
			continue
		var fallen_foe := 0
		for key: String in r.losses[1 - i]:
			if not GameData.UNITS[key].get("engine", false) and GameData.UNITS[key].cls != "hero": # no engine or hero rises
				fallen_foe += int(r.losses[1 - i][key])
		r.raised.append(
			mini(
				_raise_cap(setup.sides[i].units, setup.sides[i].get("hero", "")),
				floori(fallen_foe * GameData.RAISE_CHANCE * CampaignData.AUTO_RAISE_SHARE),
			)
		)
	if not setup.gate.is_empty():
		r.gate_hp = setup.gate.hp if r.winner == setup.defender else 0.0
	return r


## How many men a side's `raise` units may bring back in a calculated battle: each raiser band its `raise.max` (a hero one
## band; BattleSim caps the fought sim the same way, a band a battle).
static func _raise_cap(units: Dictionary, hero := "") -> int:
	var cap := 0
	for key: String in units:
		var r: Dictionary = GameData.UNITS[key].get("raise", { })
		if r.is_empty() or units[key] <= 0:
			continue
		cap += ceili(units[key] / float(Regiments.size_of(key))) * int(r.get("max", 0))
	if hero != "" and GameData.UNITS[hero].has("raise"):
		cap += int(GameData.UNITS[hero].raise.get("max", 0))
	return cap
