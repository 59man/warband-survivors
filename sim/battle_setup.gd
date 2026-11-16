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
const TOWER_SIZE := CityLayouts.TOWER_SIZE
const TERRAIN_FROM_CITY := 10.0 # no terrain feature this close to a city's walls

var seed := 0
var arena := Rect2(Vector2.ZERO, GameData.ARENA_BASE)
var terrain: Array[Dictionary] = []
var sides: Array[Dictionary] = []
var waves: Array[Dictionary] = []
var blocks: Array[Dictionary] = []
var size := 1.0 # the battle size multiplier the counts were scaled by (see scale_units)
## Siege (see add_city). kind "field" or "siege"; gate {rect, hp} (empty = none); keep {pos, r}, the yard in front of
## the keep; defender the side index that holds the city; inner the ground inside the walls (the town: everything east
## of the wall).
var kind := "field"
var gate := { }
var keep := { }
var defender := -1
var inner := Rect2()
var towers: Array[Vector2] = [] # centres of the defender's towers (a block "tower" each, see add_city)
var ladder_spots := PackedVector2Array() # where a ladder can stand, on the wall's outer face (see add_city)
var ladders := 0 # ladders the besieger built: the first min(ladders, ladder_spots.size()) spots get one
var _city_rect := Rect2() # everything the city is built of, for dropping terrain near it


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


## The arena for a battle of `units`: the base arena, grown in area in proportion to the units above the base, and for
## a field battle (`field`) FIELD_ARENA_SCALE times as long and wide. A siege passes false and add_city grows it.
static func arena_for(units: int, field := false) -> Rect2:
	var k := maxf(1.0, sqrt(units / float(GameData.ARENA_BASE_UNITS)))
	if field:
		k *= GameData.FIELD_ARENA_SCALE
	return Rect2(Vector2.ZERO, GameData.ARENA_BASE * k)


## `count` terrain features for a field battle's arena (see arena_for): as many per area as on the unscaled arena.
static func field_terrain_count(count: int) -> int:
	return roundi(count * GameData.FIELD_ARENA_SCALE * GameData.FIELD_ARENA_SCALE)


## Turns this setup into a siege of the city `layout` (a CityLayouts entry) held by side `defender`: the arena grows to
## at least layout.min_arena; the wall runs north-south across the whole arena, its inner face layout.depth metres
## (rounded up to the nav grid, so the wall fills whole cells) in from the east edge, and everything east of it is
## `inner`, the town. Buildings and the keep always block; the wall, the gate, the first `tower_count` of the layout's
## tower places and the ladder spots only from `wall_level` 1. The defender starts inside at layout.defend_at, every
## other side at layout.attack_at. Terrain near the city is dropped (again with drop_terrain_near_city after terrain
## is made).
func add_city(
	layout: Dictionary,
	defender_side: int,
	wall_level: int,
	gate_hp: float,
	tower_count := 0,
) -> void:
	kind = "siege"
	defender = defender_side
	arena.size = arena.size.max(layout.min_arena)
	var face: float = layout.wall_x + CityLayouts.WALL_T / 2.0 # the wall's inner face, from the city centre
	var c := Vector2(
		floorf((arena.end.x - layout.depth - face) / NavGrid.CELL) * NavGrid.CELL,
		snappedf(arena.get_center().y, NavGrid.CELL),
	)
	inner = Rect2(c.x + face, arena.position.y, arena.end.x - c.x - face, arena.size.y)
	if wall_level >= 1:
		for r in CityLayouts.wall_rects(layout, arena.position.y - c.y, arena.end.y - c.y):
			_block(r, c, "wall")
		var g := CityLayouts.gate_rect(layout)
		_block(g, c, "gate")
		gate = { rect = Rect2(g.position + c, g.size), hp = gate_hp }
		for y: float in layout.towers.slice(0, tower_count): # a tower stands on a wall: none without one
			var t := CityLayouts.tower_rect(layout, y)
			_block(t, c, "tower")
			towers.append(c + t.get_center())
		for y: float in layout.ladders:
			ladder_spots.append(c + Vector2(g.position.x, y))
	for b: Dictionary in layout.buildings:
		_block(b.rect, c, b.piece)
	_block(layout.keep.rect, c, "keep")
	keep = { pos = c + layout.keep.zone, r = layout.keep.r }
	_city_rect = Rect2()
	for b: Dictionary in blocks:
		_city_rect = b.rect if _city_rect.size == Vector2.ZERO else _city_rect.merge(b.rect)
	for i in sides.size():
		sides[i].at = c + (layout.defend_at if i == defender else layout.attack_at)
	drop_terrain_near_city()


## Removes terrain features that come within TERRAIN_FROM_CITY metres of anything the city is built of.
func drop_terrain_near_city() -> void:
	var near := _city_rect.grow(TERRAIN_FROM_CITY)
	terrain = terrain.filter(
		func(f: Dictionary) -> bool:
			return not near.grow(f.r).has_point(f.pos),
	)


func _block(r: Rect2, offset: Vector2, piece: String) -> void:
	blocks.append({ rect = Rect2(r.position + offset, r.size), piece = piece })


## Round features that neither overlap each other nor cover `keep_clear`, until there are `count` of them or they cover `share`
## of the arena. Without `weights` the kinds cycle through GameData.TERRAIN; with them ({kind: weight}) each feature's kind is
## drawn by weight (a ground, see CampaignData.GROUND).
static func random_terrain(
	rng: RandomNumberGenerator,
	arena: Rect2,
	count: int,
	keep_clear: Vector2,
	weights := { },
	share := 1.0,
) -> Array[Dictionary]:
	var kinds: Array = GameData.TERRAIN.keys()
	var total := 0.0
	for w: float in weights.values():
		total += w
	var goal := share * arena.size.x * arena.size.y
	var covered := 0.0
	var out: Array[Dictionary] = []
	var tries := 0
	while out.size() < count and covered < goal and tries < 3000:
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
		var kind: String = kinds[out.size() % kinds.size()]
		if total > 0.0:
			var pick := rng.randf() * total
			for k: String in weights:
				kind = k
				pick -= weights[k]
				if pick < 0.0:
					break
		out.append({ kind = kind, pos = p, r = r })
		covered += PI * r * r
	return out
