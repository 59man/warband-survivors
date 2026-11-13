class_name GameData
## All balance numbers, in metres and seconds (legacy pixel values / 20). Change stats only here.
## cls: hero / inf / rng / cav. charge = first-hit multiplier after a run of CHARGE_RUN metres.
## cost = hire price, up = promotion price, next = unit it promotes to.

const UNITS := {
	"hero": {name = "Captain", faction = "humans", cls = "hero", hp = 700.0, dmg = 22.0, reach = 6.5, attack_time = 0.4, speed = 9.5, radius = 0.65},
	"recruit": {name = "Recruit", faction = "humans", cls = "inf", hp = 70.0, dmg = 8.0, reach = 1.5, attack_time = 0.8, speed = 8.75, radius = 0.45, cost = 20, up = 30, next = "spearman", charge = 1.3},
	"spearman": {name = "Spearman", faction = "humans", cls = "inf", hp = 130.0, dmg = 15.0, reach = 2.0, attack_time = 0.75, speed = 8.75, radius = 0.5, charge = 1.4},
	"hunter": {name = "Hunter", faction = "humans", cls = "rng", hp = 35.0, dmg = 7.0, reach = 12.5, attack_time = 1.1, speed = 8.75, radius = 0.4, cost = 25, up = 35, next = "archer"},
	"archer": {name = "Archer", faction = "humans", cls = "rng", hp = 50.0, dmg = 13.0, reach = 15.5, attack_time = 1.0, speed = 8.75, radius = 0.45},
	"squire": {name = "Squire", faction = "humans", cls = "cav", hp = 60.0, dmg = 10.0, reach = 1.5, attack_time = 0.6, speed = 14.0, radius = 0.45, cost = 30, up = 40, next = "rider", charge = 2.2},
	"rider": {name = "Rider", faction = "humans", cls = "cav", hp = 100.0, dmg = 17.0, reach = 1.6, attack_time = 0.5, speed = 15.5, radius = 0.5, charge = 2.6},
	"swarm": {name = "Ghoul", faction = "dead", cls = "inf", hp = 18.0, dmg = 4.0, reach = 1.0, attack_time = 0.8, speed = 4.75, radius = 0.35},
	"charger": {name = "Charger", faction = "dead", cls = "cav", hp = 50.0, dmg = 14.0, reach = 1.2, attack_time = 1.0, speed = 10.75, radius = 0.5, charge = 2.0},
	"shooter": {name = "Hexer", faction = "dead", cls = "rng", hp = 26.0, dmg = 6.0, reach = 11.5, attack_time = 1.5, speed = 4.5, radius = 0.4},
}

## Rock-paper-scissors: key class beats value class. Same rule for every side.
const BEATS := {"inf": "cav", "cav": "rng", "rng": "inf"}
const ADV := 1.5  # damage multiplier with advantage
const DISADV := 0.7  # damage multiplier against your counter

## A melee unit that ran at least this many metres without stopping multiplies its first hit by its charge stat.
const CHARGE_RUN := 6.0
## A unit with reach >= this is ranged.
const RANGED_REACH := 5.0

## Terrain modifiers, same for every side. Missing key = no effect. All values are multipliers or flags.
## speed: everyone moves at this factor. cav_speed / cav_dmg: extra factor for cavalry.
## range: ranged units shoot this much further. high_dmg: damage dealt to anyone not on a hill.
## ranged_in: ranged damage taken by units standing here. no_charge: no charge bonus for attackers here.
## desc is shown in the help screen; keep it in step with the numbers.
const TERRAIN := {
	"hill": {name = "Hill", speed = 0.85, range = 1.3, high_dmg = 1.25,
		desc = "ranged +30 % range, +25 % damage to anyone below, movement -15 %"},
	"forest": {name = "Forest", speed = 0.8, cav_speed = 0.55, cav_dmg = 0.75, ranged_in = 0.5, no_charge = true,
		desc = "half damage from arrows, cavalry slow and -25 % damage, no charge bonus, movement -20 %"},
	"marsh": {name = "Marsh", speed = 0.55, no_charge = true,
		desc = "everyone moves at about half speed, no charge bonus"},
}
