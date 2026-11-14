class_name BattleSetup
extends RefCounted
## What goes into a battle. Metres and seconds.
## terrain: {kind, pos, r}. sides: {faction, controller ("human"|"ai"), hero (unit key or ""), units (key to count), at}.
## waves: {side, at_time, units (key to count), from_angle}.

# Random terrain shape (legacy px / 20): radius range, clear zone around keep_clear, gap between features.
const TERRAIN_R_MIN := 6.5
const TERRAIN_R_MAX := 12.0
const TERRAIN_CLEAR := 11.0
const TERRAIN_GAP := 2.0

var seed := 0
var arena := Rect2(0, 0, 160, 100)
var terrain: Array[Dictionary] = []
var sides: Array[Dictionary] = []
var waves: Array[Dictionary] = []


## Up to `count` round features that neither overlap each other nor cover `keep_clear`; kinds cycle through GameData.TERRAIN.
static func random_terrain(
	rng: RandomNumberGenerator,
	arena: Rect2,
	count: int,
	keep_clear: Vector2,
) -> Array[Dictionary]:
	var kinds: Array = GameData.TERRAIN.keys()
	var out: Array[Dictionary] = []
	var tries := 0
	while out.size() < count and tries < 300:
		tries += 1
		var r := rng.randf_range(TERRAIN_R_MIN, TERRAIN_R_MAX)
		var p := Vector2(
			rng.randf_range(arena.position.x + r, arena.end.x - r),
			rng.randf_range(arena.position.y + r, arena.end.y - r),
		)
		if p.distance_to(keep_clear) < r + TERRAIN_CLEAR:
			continue
		if out.any(
			func(f: Dictionary) -> bool:
				return f.pos.distance_to(p) < f.r + r + TERRAIN_GAP,
		):
			continue
		out.append({ kind = kinds[out.size() % kinds.size()], pos = p, r = r })
	return out
