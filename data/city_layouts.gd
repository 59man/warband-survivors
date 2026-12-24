class_name CityLayouts
## Where the walls, gates, towers, ladder places, keep, square and houses of a town stand in a siege, for each city size.
## Metres, relative to the middle of the town. The walls run all round (the owner, 2026-12-24): four sides, WEST (where an
## attacker starts), NORTH, EAST, SOUTH, with a gate in one, two or three of them, so an attacker can come from several sides at
## once. Inside: a main street from each gate to the main square, the keep behind the square, houses in rows wherever nothing
## else stands (`_houses`), and a street along the inside of the wall.
## size: the ground inside the walls. gates, towers, ladders: Vector2(side, at): `at` runs along the wall (y on the west and
## east side, x on the north and south) from its middle. The first gate is the main gate. The campaign builds the towers in
## the order of the list. ladder places: more than there are ladders (ladders_max); BattleSim stands the ladders where the attacker's
## climbers are. Tower places are odd, so the 10 x 10 m block stays on the 2 m grid.
## keep: its rect, and `zone` / `r`, the middle and radius of the main square: who holds it alone takes the town.
## places: the building places (village 3, town 5, city 7), for every building but the keep, the wall and the towers. A place holds
## one building; which one is the campaign's business (Campaign.place_of).

enum { WEST, NORTH, EAST, SOUTH }
const OUT: Array[Vector2] = [Vector2.LEFT, Vector2.UP, Vector2.RIGHT, Vector2.DOWN] # from the town out over each side's wall
const SIDE_NAMES: Array[String] = ["west", "north", "east", "south"]

## Thickness of the wall, the gate and the wall-top, metres.
const WALL_T := 8.0 # the owner, 2026-11-16: thick enough to put troops on it (two ranks)
const GATE_W := 6.0 # the gate's width along the wall, like the kit's gate piece
const TOWER_SIZE := 10.0 # metres: a tower's block is a square this wide; wider than WALL_T so it juts out
const FIELD := 100.0 # metres of open field between the wall and the edge of the arena, the same on every side (more for a big battle: arena())
const FIELD_UNITS := 1000.0 # troops up to which FIELD is room enough
const STREET := 10.0 # metres wide, a gate's street to the square
const WALL_STREET := 6.0 # metres kept free along the inside of the wall
const LANE := 4.0 # metres between houses

static var VILLAGE := _filled(
	{
		size = Vector2(60, 52),
		gates = [Vector2(WEST, 0)],
		towers = [Vector2(WEST, -13), Vector2(WEST, 13), Vector2(NORTH, 1), Vector2(SOUTH, 1)],
		ladders = [
			Vector2(WEST, -22), Vector2(WEST, 22), Vector2(NORTH, -14), Vector2(NORTH, 16), Vector2(SOUTH, -14), Vector2(SOUTH, 16),
			Vector2(EAST, -10), Vector2(EAST, 10),
		],
		ladders_max = 2,
		keep = { rect = Rect2(12, -6, 12, 12), zone = Vector2(2, 0), r = 6.0 },
		places = [Rect2(-20, -12, 10, 6), Rect2(-20, 6, 10, 6), Rect2(-2, -18, 10, 6)],
		defend_at = Vector2(-14, 0),
		attack_at = Vector2(-90, 0),
	},
)

static var TOWN := _filled(
	{
		size = Vector2(84, 76),
		gates = [Vector2(WEST, 0), Vector2(SOUTH, 0)],
		towers = [Vector2(WEST, -13), Vector2(WEST, 13), Vector2(SOUTH, -13), Vector2(SOUTH, 13), Vector2(NORTH, 1), Vector2(EAST, 1)],
		ladders = [
			Vector2(WEST, -24), Vector2(WEST, 24), Vector2(SOUTH, -26), Vector2(SOUTH, 26), Vector2(NORTH, -18), Vector2(NORTH, 20),
			Vector2(EAST, -16), Vector2(EAST, 18), Vector2(WEST, -32), Vector2(WEST, 32),
		],
		ladders_max = 4,
		keep = { rect = Rect2(16, -8, 16, 16), zone = Vector2(2, 0), r = 8.0 },
		places = [
			Rect2(-32, -14, 14, 8), Rect2(-32, 6, 12, 8), Rect2(-10, -28, 10, 8), Rect2(12, 14, 10, 8), Rect2(-20, 18, 10, 8),
		],
		defend_at = Vector2(-20, 0),
		attack_at = Vector2(-106, 0),
	},
)

static var CITY := _filled(
	{
		size = Vector2(116, 100),
		gates = [Vector2(WEST, 0), Vector2(NORTH, 0), Vector2(SOUTH, 0)],
		towers = [Vector2(WEST, -13), Vector2(WEST, 13), Vector2(NORTH, -13), Vector2(SOUTH, -13), Vector2(NORTH, 13), Vector2(SOUTH, 13), Vector2(EAST, 1)],
		ladders = [
			Vector2(WEST, -24), Vector2(WEST, 24), Vector2(NORTH, -26), Vector2(SOUTH, -26), Vector2(NORTH, 26), Vector2(SOUTH, 26),
			Vector2(WEST, -38), Vector2(WEST, 38), Vector2(EAST, -18), Vector2(EAST, 20), Vector2(NORTH, -42), Vector2(SOUTH, -42),
		],
		ladders_max = 6,
		keep = { rect = Rect2(22, -10, 20, 20), zone = Vector2(2, 0), r = 10.0 },
		places = [
			Rect2(-46, -18, 16, 10), Rect2(-46, 8, 14, 10), Rect2(-22, -36, 12, 10), Rect2(10, 24, 12, 10), Rect2(12, -36, 12, 8),
			Rect2(-24, 26, 12, 8), Rect2(-26, -18, 12, 10),
		],
		defend_at = Vector2(-30, 0),
		attack_at = Vector2(-124, 0),
	},
)

## The layout for a city size (CampaignData.START cities[].size).
static var BY_SIZE := { "village": VILLAGE, "town": TOWN, "city": CITY }

## The buildings a siege blocks when it is not told which stand (BattleSetup.add_city `standing`): building key to place index.
const DEFAULT_STANDING := { barracks = 0, market = 1 }

## Stair doors: a door's ground spot stands DOOR_IN metres in front of the wall's inner face (the door is in the face).
## A wall stretch gets two doors when they stand at least DOOR_GAP metres apart, else one.
const DOOR_IN := 1.5
const DOOR_GAP := 6.0


## The side of a walled town (`inner`, the ground inside its walls) that `p` is at: the wall nearest to it from inside, or the one
## it stands before outside.
static func side_at(inner: Rect2, p: Vector2) -> int:
	var d := [inner.position.x - p.x, inner.position.y - p.y, p.x - inner.end.x, p.y - inner.end.y]
	var best := WEST
	for s in range(1, 4):
		if d[s] > d[best]:
			best = s
	return best


## A point of side `s`: `at` along the wall from its middle, `out` metres outwards from the wall's inner face.
static func point(l: Dictionary, s: int, at: float, out := 0.0) -> Vector2:
	var o := OUT[s]
	return o * (l.size * 0.5 + Vector2(out, out)) + Vector2(absf(o.y), absf(o.x)) * at


## Half the length of side `s`'s inner face.
static func half(l: Dictionary, s: int) -> float:
	return (l.size.y if s == WEST or s == EAST else l.size.x) * 0.5


## The wall's strip of side `s` from `a` to `b` along it, `thick` metres out from the inner face.
static func _strip(l: Dictionary, s: int, a: float, b: float, thick := WALL_T) -> Rect2:
	return Rect2(point(l, s, a), Vector2.ZERO).expand(point(l, s, b, thick)).abs()


## The gates, in the order of the layout.
static func gate_rects(l: Dictionary) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for g: Vector2 in l.gates:
		out.append(_strip(l, int(g.x), g.y - GATE_W / 2.0, g.y + GATE_W / 2.0))
	return out


## The wall: each side's stretches between its corners and its gate.
static func wall_rects(l: Dictionary) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for s in 4:
		for r in _stretches(l, s, 0):
			out.append(_strip(l, s, r.x, r.y))
	return out


## The four corner blocks that join the sides.
static func corner_rects(l: Dictionary) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var h: Vector2 = l.size * 0.5
	for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		out.append(Rect2(h * q, Vector2.ZERO).expand((h + Vector2(WALL_T, WALL_T)) * q))
	return out


## Side `s` of the wall cut at its corners, its gate and the first `tower_count` tower places: Vector2(from, to) along it.
static func _stretches(l: Dictionary, s: int, tower_count: int) -> Array[Vector2]:
	var stops: Array[float] = [-half(l, s), half(l, s)]
	for g: Vector2 in l.gates:
		if int(g.x) == s:
			stops.append_array([g.y - GATE_W / 2.0, g.y + GATE_W / 2.0])
	for t: Vector2 in l.towers.slice(0, tower_count):
		if int(t.x) == s:
			stops.append_array([t.y - TOWER_SIZE / 2.0, t.y + TOWER_SIZE / 2.0])
	stops.sort()
	var out: Array[Vector2] = []
	for i in range(0, stops.size(), 2):
		if stops[i + 1] > stops[i]:
			out.append(Vector2(stops[i], stops[i + 1]))
	return out


## The breakable sections of the wall (phase 7 Task 14b): each stretch between the corners, the gates and the blocks of the
## first `tower_count` tower places is cut into maxi(1, roundi(length / GameData.WALL_SECTION)) sections of near equal
## length, the cuts on even metres (the 2 m nav grid). A section is as thick as the wall; a corner is none.
static func section_rects(l: Dictionary, tower_count: int) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for s in 4:
		for r in _stretches(l, s, tower_count):
			var n := maxi(1, roundi((r.y - r.x) / GameData.WALL_SECTION))
			var from := r.x
			for k in range(1, n + 1):
				var cut := r.y if k == n else snappedf(r.x + (r.y - r.x) * k / n, 2.0)
				out.append(_strip(l, s, from, cut))
				from = cut
	return out


## The block of the tower at place `t`: its inner face lines up with the wall's, it juts TOWER_SIZE - WALL_T metres out.
static func tower_rect(l: Dictionary, t: Vector2) -> Rect2:
	return _strip(l, int(t.x), t.y - TOWER_SIZE / 2.0, t.y + TOWER_SIZE / 2.0, TOWER_SIZE)


## The ladder places, on the wall's outer face.
static func ladder_places(l: Dictionary) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for p: Vector2 in l.ladders:
		out.append(point(l, int(p.x), p.y, WALL_T))
	return out


## The stair doors: every wall stretch between the corners, the gates and all tower places gets two doors at its thirds (one in
## its middle when the thirds are under DOOR_GAP). Ground spots, DOOR_IN metres inside the wall's inner face.
static func stair_spots(l: Dictionary) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for s in 4:
		for r in _stretches(l, s, l.towers.size()):
			var n := 2 if (r.y - r.x) / 3.0 >= DOOR_GAP else 1
			for i in n:
				out.append(point(l, s, r.x + (r.y - r.x) * (i + 1) / (n + 1), -DOOR_IN))
	return out


## The streets, each from a gate to the middle of the square: [from, to].
static func streets(l: Dictionary) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for g: Vector2 in l.gates:
		var from := point(l, int(g.x), g.y)
		out.append(PackedVector2Array([from, Vector2(l.keep.zone.x if OUT[int(g.x)].x != 0.0 else from.x, l.keep.zone.y)]))
	return out


## `l` with its `buildings`: rows of houses on all the ground that no street, square, keep, building place or wall street takes.
static func _filled(l: Dictionary) -> Dictionary:
	var clear: Array[Rect2] = [Rect2(l.keep.zone, Vector2.ZERO).grow(l.keep.r + 2.0), (l.keep.rect as Rect2).grow(LANE)]
	for s in streets(l):
		clear.append(Rect2(s[0], Vector2.ZERO).expand(s[1]).grow(STREET * 0.5))
	for p: Rect2 in l.places:
		clear.append(p.grow(LANE))
	var h: Vector2 = l.size * 0.5 - Vector2(WALL_STREET, WALL_STREET)
	var houses: Array[Dictionary] = []
	var y := -h.y
	while y + 6.0 <= h.y:
		var x := -h.x
		var run := 0 # houses side by side
		while x + 6.0 <= h.x:
			var r := Rect2(x, y, minf([8.0, 6.0, 10.0][houses.size() % 3], h.x - x), 6.0)
			var lane := r.grow_individual(0.0, LANE, 0.0, LANE) # behind and before a house runs a lane, beside it stands the next
			if (
				clear.any(func(c: Rect2) -> bool: return c.intersects(r))
				or houses.any(func(o: Dictionary) -> bool: return lane.intersects(o.rect) or o.rect.position.y != y and o.rect.grow(LANE).intersects(r))
			):
				x += 2.0
				run = 0
				continue
			houses.append({ piece = "house", rect = r })
			run += 1
			x += r.size.x + (LANE if run % 3 == 0 else 0.0)
		y += 2.0
	l.buildings = houses
	return l


## The square arena of a siege of `l` with `units` troops: the town stands in its middle with the same open field on all four sides.
static func arena(l: Dictionary, units: float) -> Rect2:
	var room := FIELD * maxf(1.0, sqrt(units / FIELD_UNITS))
	var side := ceilf((maxf(l.size.x, l.size.y) * 0.5 + WALL_T + room) / NavGrid.CELL) * NavGrid.CELL * 2.0
	return Rect2(0.0, 0.0, side, side)
