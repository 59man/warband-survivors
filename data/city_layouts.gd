class_name CityLayouts
## Where the wall, gate, towers, ladder spots, keep and buildings stand in a city, per city size. Metres, relative to
## the city centre. One straight wall runs north-south across the whole battlefield (BattleSetup.add_city stretches it
## to the arena's height) with one gate in it; the attacker comes from the open west, the town lies east of the wall,
## `depth` metres deep, the keep at the back. The city screen draws this as a plan; the siege battle builds its blocks
## from the same numbers. `piece` of a building is the CampaignData.BUILDINGS key it stands for, or "house" (scenery).
## wall_x: the wall's centre line. gate_y: the gate's middle. towers: tower places as y along the wall, nearest the
## gate first (the campaign builds them in this order). ladders: ladder spots as y on the wall's outer face, nearest the
## gate first. Towers and ladders take turns, evenly spaced along each stretch from the gate to min_arena's edge (a
## tower first), so the towers cover the whole wall, not the gate; each is at least one gate width clear of the gate
## and of the others. Tower centres are odd, so the 6 x 6 m block stays on the 2 m grid.
## places: the building places of the town plan (village 3, town 5, city 7), for every building but the keep, the wall
## and the towers. A place holds one building; which one is the campaign's business (Campaign.place_of). The first two
## of each layout are the barracks and market rects of `buildings`. The siege battle's blocks follow the places
## (BattleSetup.add_city `standing`: a block on the place of every built building); `buildings` keeps the barracks and
## market entries only as legacy plan data (the town plan's scale and tests read them), its houses are the scenery.

## The buildings a siege blocks when it is not told which stand (BattleSetup.add_city `standing`): building key to place index.
const DEFAULT_STANDING := { barracks = 0, market = 1 }

## Thickness of the wall, the gate and the wall-top, metres.
const WALL_T := 8.0 # the owner, 2026-11-16: thick enough to put troops on it (two ranks)
const GATE_W := 6.0 # the gate's width along the wall, like the kit's gate piece
const TOWER_SIZE := 10.0 # metres: a tower's block is a square this wide; wider than WALL_T so it juts out (odd centres: 10 m stays on the 2 m grid)

const VILLAGE := {
	wall_x = -26.0,
	gate_y = 0.0,
	depth = 50.0,
	towers = [-17.0, 17.0],
	ladders = [-45.0, 45.0],
	keep = { rect = Rect2(10, -6, 12, 12), zone = Vector2(5, 0), r = 5.0 },
	buildings = [
		{ piece = "barracks", rect = Rect2(-14, -16, 10, 6) },
		{ piece = "market", rect = Rect2(-14, 10, 10, 6) },
		{ piece = "house", rect = Rect2(0, -16, 6, 4) },
		{ piece = "house", rect = Rect2(0, 12, 6, 4) },
	],
	places = [Rect2(-14, -16, 10, 6), Rect2(-14, 10, 10, 6), Rect2(6, -26, 10, 6)],
	min_arena = Vector2(200, 120),
	defend_at = Vector2(-12, 0),
	attack_at = Vector2(-82, 0),
}

const TOWN := {
	wall_x = -42.0,
	gate_y = 0.0,
	depth = 80.0,
	towers = [-13.0, 13.0, -51.0, 51.0],
	ladders = [-32.0, 32.0, -70.0, 70.0],
	keep = { rect = Rect2(20, -8, 16, 16), zone = Vector2(13, 0), r = 6.0 },
	buildings = [ # barracks and market stand away from the gate: the plan's wall and tower places sit beside it
		{ piece = "barracks", rect = Rect2(-20, -40, 14, 8) },
		{ piece = "market", rect = Rect2(-20, 32, 12, 8) },
		{ piece = "house", rect = Rect2(0, -24, 6, 5) },
		{ piece = "house", rect = Rect2(0, 18, 6, 5) },
		{ piece = "house", rect = Rect2(20, -26, 6, 5) },
		{ piece = "house", rect = Rect2(20, 20, 6, 5) },
	],
	places = [
		Rect2(-20, -40, 14, 8),
		Rect2(-20, 32, 12, 8),
		Rect2(16, -40, 10, 8),
		Rect2(16, 32, 10, 8),
		Rect2(-18, -18, 10, 8),
	],
	min_arena = Vector2(260, 160),
	defend_at = Vector2(-14, 0),
	attack_at = Vector2(-99, 0),
}

const CITY := {
	wall_x = -62.0,
	gate_y = 0.0,
	depth = 120.0,
	towers = [-13.0, 13.0, -43.0, 43.0, -75.0, 75.0],
	ladders = [-27.0, 27.0, -60.0, 60.0, -92.0, 92.0],
	keep = { rect = Rect2(36, -10, 20, 20), zone = Vector2(27, 0), r = 8.0 },
	buildings = [ # as in the town
		{ piece = "barracks", rect = Rect2(-44, -52, 16, 10) },
		{ piece = "market", rect = Rect2(-44, 42, 14, 10) },
		{ piece = "house", rect = Rect2(-8, -38, 6, 6) },
		{ piece = "house", rect = Rect2(8, -38, 6, 6) },
		{ piece = "house", rect = Rect2(24, -38, 6, 6) },
		{ piece = "house", rect = Rect2(40, -38, 6, 6) },
		{ piece = "house", rect = Rect2(-8, 32, 6, 6) },
		{ piece = "house", rect = Rect2(8, 32, 6, 6) },
		{ piece = "house", rect = Rect2(24, 32, 6, 6) },
		{ piece = "house", rect = Rect2(40, 32, 6, 6) },
	],
	places = [
		Rect2(-44, -52, 16, 10),
		Rect2(-44, 42, 14, 10),
		Rect2(32, -52, 12, 10),
		Rect2(32, 42, 12, 10),
		Rect2(-6, -96, 12, 8),
		Rect2(-6, 88, 12, 8),
		Rect2(-18, -6, 12, 10),
	],
	min_arena = Vector2(300, 200),
	defend_at = Vector2(-32, 0),
	attack_at = Vector2(-119, 0),
}

## Stair doors: a door's ground spot stands DOOR_IN metres in front of the wall's inner face (the door is in the face).
## A wall stretch gets two doors when they stand at least DOOR_GAP metres apart, else one.
const DOOR_IN := 1.5
const DOOR_GAP := 6.0


## The stair doors of layout `l`, relative to the city centre: on each side of the gate, every wall stretch between the
## gateway, the tower places and the end of min_arena gets two doors at its thirds (one in its middle when the thirds are
## under DOOR_GAP). Ground spots, DOOR_IN metres inside the wall's inner face (BattleSim: the stairs up and down).
static func stair_spots(l: Dictionary) -> Array[Vector2]:
	var x: float = l.wall_x + WALL_T / 2.0 + DOOR_IN
	var out: Array[Vector2] = []
	for side: float in [-1.0, 1.0]:
		var stops: Array[float] = [] # tower places on this side, as distances from the gate, and the arena's end
		for y: float in l.towers:
			if signf(y - l.gate_y) == side:
				stops.append(absf(y - l.gate_y))
		stops.sort()
		stops.append(l.min_arena.y / 2.0 + TOWER_SIZE / 2.0) # the end, as a tower place half a tower beyond it
		var from := GATE_W / 2.0
		for d: float in stops:
			var to := d - TOWER_SIZE / 2.0
			var n := 2 if (to - from) / 3.0 >= DOOR_GAP else 1
			for i in n:
				out.append(Vector2(x, l.gate_y + side * (from + (to - from) * (i + 1) / (n + 1))))
			from = d + TOWER_SIZE / 2.0
	return out


## The layout for a city size (CampaignData.START cities[].size).
const BY_SIZE := { "village": VILLAGE, "town": TOWN, "city": CITY }


## The gate of layout `l`, relative to the city centre.
static func gate_rect(l: Dictionary) -> Rect2:
	return Rect2(l.wall_x - WALL_T / 2.0, l.gate_y - GATE_W / 2.0, WALL_T, GATE_W)


## The wall of layout `l` from y `top` to y `bottom` (relative to the city centre): the stretch north of the gate and
## the stretch south of it.
static func wall_rects(l: Dictionary, top: float, bottom: float) -> Array[Rect2]:
	var g := gate_rect(l)
	return [
		Rect2(g.position.x, top, WALL_T, g.position.y - top),
		Rect2(g.position.x, g.end.y, WALL_T, bottom - g.end.y),
	]


## The breakable sections of the wall of layout `l` from y `top` to y `bottom` (relative to the city centre, as
## wall_rects), sorted by y (phase 7 Task 14b). Each stretch of wall between the ends, the gate and the blocks of the
## first `tower_count` tower places (only their y extent counts) is cut into maxi(1, roundi(length /
## GameData.WALL_SECTION)) sections of near equal length, the cuts inside a stretch on even metres (the 2 m nav grid).
## A section is as thick as the wall.
static func section_rects(l: Dictionary, top: float, bottom: float, tower_count: int) -> Array[Rect2]:
	var g := gate_rect(l)
	var stops: Array[float] = [top, g.position.y, g.end.y, bottom]
	for y: float in l.towers.slice(0, tower_count):
		stops.append(y - TOWER_SIZE / 2.0)
		stops.append(y + TOWER_SIZE / 2.0)
	stops.sort()
	var out: Array[Rect2] = []
	var i := 0
	while i + 1 < stops.size():
		var a := stops[i]
		var b := stops[i + 1]
		if b - a > 0.0:
			var n := maxi(1, roundi((b - a) / GameData.WALL_SECTION))
			var from := a
			for k in range(1, n):
				var cut := snappedf(a + (b - a) * k / n, 2.0)
				out.append(Rect2(g.position.x, from, WALL_T, cut - from))
				from = cut
			out.append(Rect2(g.position.x, from, WALL_T, b - from))
		i += 2
	return out


## The block of the tower at `y` along the wall of layout `l`: its inner face lines up with the wall's, it juts
## TOWER_SIZE - WALL_T metres out west.
static func tower_rect(l: Dictionary, y: float) -> Rect2:
	var inner_face: float = l.wall_x + WALL_T / 2.0
	return Rect2(inner_face - TOWER_SIZE, y - TOWER_SIZE / 2.0, TOWER_SIZE, TOWER_SIZE)
