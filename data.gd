class_name Data
## All balance numbers live here. Change stats without touching game code.
## line: hero / inf / rng / cav for your side, foe for enemies.
## cost = recruit price, up = promotion price, next = unit it promotes to.

const UNITS := {
	"hero": {name = "Captain", line = "hero", hp = 150.0, dmg = 14.0, range = 130.0, cd = 0.45, speed = 185.0, r = 13.0, col = Color(0.95, 0.9, 0.7)},
	"recruit": {name = "Recruit", line = "inf", hp = 70.0, dmg = 8.0, range = 30.0, cd = 0.8, speed = 175.0, r = 9.0, col = Color(0.45, 0.6, 0.85), cost = 20, up = 30, next = "spearman"},
	"spearman": {name = "Spearman", line = "inf", hp = 130.0, dmg = 15.0, range = 40.0, cd = 0.75, speed = 175.0, r = 10.0, col = Color(0.3, 0.45, 1.0)},
	"hunter": {name = "Hunter", line = "rng", hp = 35.0, dmg = 7.0, range = 250.0, cd = 1.1, speed = 175.0, r = 8.0, col = Color(0.5, 0.8, 0.5), cost = 25, up = 35, next = "archer"},
	"archer": {name = "Archer", line = "rng", hp = 50.0, dmg = 13.0, range = 310.0, cd = 1.0, speed = 175.0, r = 9.0, col = Color(0.25, 0.9, 0.35)},
	"squire": {name = "Squire", line = "cav", hp = 60.0, dmg = 10.0, range = 30.0, cd = 0.6, speed = 280.0, r = 9.0, col = Color(0.85, 0.65, 0.4), cost = 30, up = 40, next = "rider"},
	"rider": {name = "Rider", line = "cav", hp = 100.0, dmg = 17.0, range = 32.0, cd = 0.5, speed = 310.0, r = 10.0, col = Color(1.0, 0.6, 0.15)},
	"swarm": {name = "Ghoul", line = "foe", hp = 18.0, dmg = 4.0, range = 20.0, cd = 0.8, speed = 95.0, r = 7.0, col = Color(0.7, 0.25, 0.25), gold = 1},
	"charger": {name = "Charger", line = "foe", hp = 50.0, dmg = 14.0, range = 24.0, cd = 1.0, speed = 215.0, r = 10.0, col = Color(0.9, 0.2, 0.5), gold = 3},
	"shooter": {name = "Hexer", line = "foe", hp = 26.0, dmg = 6.0, range = 230.0, cd = 1.5, speed = 90.0, r = 8.0, col = Color(0.75, 0.35, 0.9), gold = 3},
}

## Attacker line deals double damage to this enemy kind.
const BONUS := {"inf": "charger", "cav": "shooter"}

const RECRUITS := ["recruit", "hunter", "squire"]
const PROMOTE_AFTER_WAVES := 2


static func wave_mix(n: int) -> Dictionary:
	return {"swarm": 6 + 4 * n, "charger": maxi(0, 2 * (n - 2)), "shooter": maxi(0, 2 * (n - 4))}
