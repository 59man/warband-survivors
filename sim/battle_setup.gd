class_name BattleSetup
extends RefCounted
## What goes into a battle. Metres and seconds.
## terrain: {kind, pos, r}. sides: {faction, controller ("human"|"ai"), hero (unit key or ""), units (key to count), at}.
## waves: {side, at_time, units (key to count), from_angle}.
## blocks: {rect: Rect2, piece: String}, ground nobody enters (walls, gate, buildings); piece names a kit model for the view.

# Random terrain shape (legacy px / 20): radius range, clear zone around keep_clear, gap between features.
const TERRAIN_R_MIN := 6.5
const TERRAIN_R_MAX := 12.0
const TERRAIN_CLEAR := 11.0
const TERRAIN_GAP := 2.0

var seed := 0
var arena := Rect2(Vector2.ZERO, GameData.ARENA_BASE)
var terrain: Array[Dictionary] = []
var sides: Array[Dictionary] = []
var waves: Array[Dictionary] = []
var blocks: Array[Dictionary] = []
var size := 1.0 # the battle size multiplier the counts were scaled by (see scale_units)


## Every unit on the field once all waves have spawned: side units, heroes and wave units.
func total_units() -> int:
	var n := 0
	for d in sides:
		n += 1 if d.get("hero", "") != "" else 0
		for c: int in d.get("units", { }).values():
			n += c
	for w in waves:
		for c: int in w.units.values():
			n += c
	return n


## Multiplies every count in `sides` and `waves` by min(want, cap / total_units()); a count never drops under 1 and
## heroes are never scaled. Stores and returns the multiplier used.
func scale_units(want: float, cap: int) -> float:
	var s := minf(want, cap / float(maxi(total_units(), 1)))
	for d in sides:
		if d.has("units"):
			d.units = _scaled(d.units, s) # new dictionaries: a preset's constants are read-only and shared
	for w in waves:
		w.units = _scaled(w.units, s)
	size = s
	return s


static func _scaled(units: Dictionary, s: float) -> Dictionary:
	var out := { }
	for k: String in units:
		out[k] = maxi(1, floori(units[k] * s)) if units[k] > 0 else units[k]
	return out


## The arena for a battle of `units`: the base arena, grown in area in proportion to the units above the base.
static func arena_for(units: int) -> Rect2:
	var k := maxf(1.0, sqrt(units / float(GameData.ARENA_BASE_UNITS)))
	return Rect2(Vector2.ZERO, GameData.ARENA_BASE * k)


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
