class_name Data
## All balance numbers live here. Change stats without touching game code.
## cls: hero / inf / rng / cav. Shape on screen shows class, colour shows side.
## charge = first-hit multiplier after a run (see CHARGE_RUN). cost = hire price per unit, up = promotion price, next = unit it promotes to.

const UNITS := {
	"hero": {
		name = "Captain",
		cls = "hero",
		foe = false,
		hp = 700.0,
		dmg = 22.0,
		range = 130.0,
		cd = 0.4,
		speed = 190.0,
		r = 13.0,
		col = Color(0.95, 0.9, 0.7),
	},
	"recruit": {
		name = "Recruit",
		cls = "inf",
		foe = false,
		hp = 70.0,
		dmg = 8.0,
		range = 30.0,
		cd = 0.8,
		speed = 175.0,
		r = 9.0,
		col = Color(0.45, 0.6, 0.85),
		cost = 20,
		up = 30,
		next = "spearman",
		charge = 1.3,
	},
	"spearman": {
		name = "Spearman",
		cls = "inf",
		foe = false,
		hp = 130.0,
		dmg = 15.0,
		range = 40.0,
		cd = 0.75,
		speed = 175.0,
		r = 10.0,
		col = Color(0.3, 0.45, 1.0),
		charge = 1.4,
	},
	"hunter": {
		name = "Hunter",
		cls = "rng",
		foe = false,
		hp = 35.0,
		dmg = 7.0,
		range = 250.0,
		cd = 1.1,
		speed = 175.0,
		r = 8.0,
		col = Color(0.5, 0.8, 0.5),
		cost = 25,
		up = 35,
		next = "archer",
	},
	"archer": {
		name = "Archer",
		cls = "rng",
		foe = false,
		hp = 50.0,
		dmg = 13.0,
		range = 310.0,
		cd = 1.0,
		speed = 175.0,
		r = 9.0,
		col = Color(0.25, 0.9, 0.35),
	},
	"squire": {
		name = "Squire",
		cls = "cav",
		foe = false,
		hp = 60.0,
		dmg = 10.0,
		range = 30.0,
		cd = 0.6,
		speed = 280.0,
		r = 9.0,
		col = Color(0.85, 0.65, 0.4),
		cost = 30,
		up = 40,
		next = "rider",
		charge = 2.2,
	},
	"rider": {
		name = "Rider",
		cls = "cav",
		foe = false,
		hp = 100.0,
		dmg = 17.0,
		range = 32.0,
		cd = 0.5,
		speed = 310.0,
		r = 10.0,
		col = Color(1.0, 0.6, 0.15),
		charge = 2.6,
	},
	"swarm": {
		name = "Ghoul",
		cls = "inf",
		foe = true,
		hp = 18.0,
		dmg = 4.0,
		range = 20.0,
		cd = 0.8,
		speed = 95.0,
		r = 7.0,
		col = Color(0.7, 0.25, 0.25),
		gold = 2,
	},
	"charger": {
		name = "Charger",
		cls = "cav",
		foe = true,
		hp = 50.0,
		dmg = 14.0,
		range = 24.0,
		cd = 1.0,
		speed = 215.0,
		r = 10.0,
		col = Color(0.95, 0.2, 0.5),
		gold = 3,
		charge = 2.0,
	},
	"shooter": {
		name = "Hexer",
		cls = "rng",
		foe = true,
		hp = 26.0,
		dmg = 6.0,
		range = 230.0,
		cd = 1.5,
		speed = 90.0,
		r = 8.0,
		col = Color(0.75, 0.35, 0.95),
		gold = 3,
	},
}

## Rock-paper-scissors: key class beats value class. Same rule for both sides.
const BEATS := { "inf": "cav", "cav": "rng", "rng": "inf" }
const ADV := 1.5 # damage multiplier with advantage
const DISADV := 0.7 # damage multiplier against your counter

## Charge bonus: a melee unit that ran at least CHARGE_RUN px without stopping multiplies its
## first hit by its "charge" stat. Not against infantry that stands still (braced).
const CHARGE_RUN := 120.0

## Terrain modifiers, same for both sides. Missing key = no effect.
## speed: everyone moves at this factor. cav_speed / cav_dmg: extra factor for cavalry.
## range: ranged units shoot this much further. high_dmg: damage dealt to anyone not on a hill.
## ranged_in: ranged damage taken by units standing here.
## no_charge: no charge bonus for attackers standing here.
## desc is shown in the help screen; keep it in step with the numbers.
const TERRAIN := {
	"hill": {
		name = "Hill",
		col = Color(0.3, 0.27, 0.16),
		speed = 0.85,
		range = 1.3,
		high_dmg = 1.25,
		desc = "ranged +30 % range, +25 % damage to anyone below, movement -15 %",
	},
	"forest": {
		name = "Forest",
		col = Color(0.1, 0.22, 0.1),
		speed = 0.8,
		cav_speed = 0.55,
		cav_dmg = 0.75,
		ranged_in = 0.5,
		no_charge = true,
		desc = "half damage from arrows, cavalry slow and -25 % damage, no charge bonus, movement -20 %",
	},
	"marsh": {
		name = "Marsh",
		col = Color(0.13, 0.19, 0.24),
		speed = 0.55,
		no_charge = true,
		desc = "everyone moves at about half speed, no charge bonus",
	},
}

const RECRUITS := ["recruit", "hunter", "squire"]
const SQUAD := 5 # units per hire
const PROMOTE_AFTER_WAVES := 2
const START_GOLD := 300
const START_RECRUITS := 10
const START_LEADERSHIP := 30
const LEADERSHIP_STEP := 5
const PICKUP_RADIUS := 160.0 # the Captain collects gold within this distance


static func wave_mix(n: int) -> Dictionary:
	return {
		"swarm": 30 + 20 * n,
		"charger": maxi(0, 6 * (n - 2)),
		"shooter": maxi(0, 6 * (n - 4)),
	}
