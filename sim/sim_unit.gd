class_name SimUnit
extends RefCounted
## One unit's stats and state. Flat plane, metres, seconds.

var id: int
var key: String
var side: int
var cls: String
var pos: Vector2
var facing := Vector2.RIGHT
var hp: float
var max_hp: float
var dmg: float
var reach: float
var attack_time: float
var speed: float
var radius: float
var charge: float = 1.0
var ranged: bool
var arc := false # shoots high: may shoot over a wall for GameData.ARC_DMG of its damage
var structure := false # a gate: never moves or thinks, not a troop (GameData.UNITS.gate)
var on_wall := false # on a wall-top: GameData.WALL_TOP mods, takes no orders, no band (-1); ranged ones never move
var climb := 0.0 # seconds left on a ladder (a siege attacker climbing, see BattleSim); 0 when not on one
var cooldown := 0.0
var blocked := false # a ranged unit whose shot a wall blocks and that has no other target: walks on towards its target
var run := 0.0 # metres moved without stopping
var dead := false
var target: SimUnit
var slot := Vector2.ZERO
var band := -1 # SimSide.bands id; -1 for the hero
var terrain := ""
var mods := { }
var buff_time := 0.0
var survived := 0
var mode: BattleSim.Mode = BattleSim.Mode.FREE # set when the unit thinks


static func from_data(key: String, side: int, pos: Vector2, id: int) -> SimUnit:
	var d: Dictionary = GameData.UNITS[key]
	var u := SimUnit.new()
	u.id = id
	u.key = key
	u.side = side
	u.pos = pos
	u.cls = d.cls
	u.hp = d.hp
	u.max_hp = d.hp
	u.dmg = d.dmg
	u.reach = d.reach
	u.attack_time = d.attack_time
	u.speed = d.speed
	u.radius = d.radius
	u.charge = d.get("charge", 1.0)
	u.ranged = u.reach >= GameData.RANGED_REACH
	u.arc = d.get("arc", false)
	u.slot = pos
	u.structure = d.get("structure", false)
	if u.structure:
		u.mods = { ranged_in = d.get("ranged_in", 1.0), cav_in = d.get("cav_in", 1.0) } # Combat reads it like a terrain's
	return u
