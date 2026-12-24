class_name BattleSetup
extends RefCounted
## What goes into a battle. Metres and seconds.
## terrain: {kind, pos, r}. sides: {faction, controller ("human"|"ai"), hero (unit key or ""), units (key to count), at; optional raise_key (the troop this side's `raise` units turn the fallen into, phase 8 Part 2; "" none), hungry (bool),
## smithy (int: armour added to every troop and the hero, Campaign.armour); optional bonus (a hero's battle effects, phase D
## Part 2 Task 3: {hero_hp, hero_dmg, army_dmg, army_armour, army_speed, army_morale}) and abilities (Array[String]: the hero
## type's plus its skills' ABILITIES keys, BattleSim.use_ability); optional name and colour: what the side is called and
## drawn as when it is not its faction kind's (a campaign rival, an unclaimed city), absent in presets and quick battles;
## optional ai_level (the CampaignData.AI_LEVELS knobs the side's computer decides at, phase 8 Part 1 Task 3; absent
## reads as normal, SideAI.knobs); optional regiments: [{key, men, id}] (phase E; id the campaign regiment's, -1 none),
## used while they hold the men of `units` (regiments_of); without them the sim cuts `units` with Regiments.from_counts}.
## waves: {side, at_time, units (key to count), from_angle; regiments as a side's, set by scale_units}.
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
## The most men a battle holds on the field at once (phase E Ruling 9; Campaign.battle_setup sets it). Each side fields
## its regiments in order while they fit its share (side_cap); the rest wait and march in (BattleSim._reinforce).
var weather := "clear" # a GameData.WEATHER key (phase 10 Part 3): applied to every unit once at spawn (BattleSim.apply_weather); "clear" changes nothing
var cap := 1 << 30
## A river (see add_river): the strip, and the gaps in it as {kind: "bridge" | "ford", rect: Rect2}. Its blocked stretches are
## in `blocks` (piece "river"). holder: the side that waits on its bank for the other to cross (-1: none; read by the computer's plan).
var rivers: Array[Rect2] = []
var crossings: Array[Dictionary] = []
var holder := -1

## Siege (see add_city). kind "field" or "siege"; gates [{rect, hp, max_hp}], the main gate first (empty = none); keep
## {pos, r}, the main square; defender the side index that holds the city; inner the ground inside the walls.
var kind := "field"
var gates: Array[Dictionary] = []
var keep := { }
var defender := -1
var defender_kind := "" # the defender's faction kind: its building set (CampaignData.buildings_of) built the city (add_city)
var inner := Rect2()
var towers: Array[Vector2] = [] # centres of the defender's towers (a block "tower" each, see add_city)
var tower_hp := 0.0 # each tower's hit points, campaign units (CampaignData.building(kind, "towers").tower_hp of the wall level; add_city)
## The wall's breakable sections (CityLayouts.section_rects, add_city) and each one's hit points in campaign units
## (CampaignData.building(kind, "wall").section_hp of the wall level); only a Mangonel breaks one (phase 7 Task 14b).
var sections: Array[Rect2] = []
var section_hp := 0.0
var ladder_spots := PackedVector2Array() # the places where a ladder can stand, on the wall's outer face (see add_city)
var stair_spots := PackedVector2Array() # stair doors' ground spots, inside the wall (CityLayouts.stair_spots, see add_city)
var ladders_max := 0 # as many as the town's size allows (its layout's ladders_max)
var ladders := 0 # ladders the besieger built: BattleSim stands them at the places nearest his climbers
var fronts := false # a computer-played besieger spreads his regiments over the town's sides before the battle (SideAI.deploy_siege); a real battle sets it
var _city_rect := Rect2() # everything the city is built of, for dropping terrain near it


## Every unit on the field once all waves have spawned: side units, heroes and wave units.
func total_units() -> int:
	var n := 0
	for d in sides:
		n += 1 if d.get("hero", "") != "" else 0
		n += Regiments.men(regiments_of(d))
	for w in waves:
		n += Regiments.men(regiments_of(w))
	return n


## Men on the field at the start: the heroes, the regiments that fit each side's share (fit) and every wave.
func field_units() -> int:
	var n := 0
	for i in sides.size():
		n += 1 if sides[i].get("hero", "") != "" else 0
		n += Regiments.men(fit(i)[0])
	for w in waves:
		n += Regiments.men(regiments_of(w))
	return n


## Side `i`'s share of `cap`: cap (less the heroes and the waves) x its men / all sides' men, at least its largest
## regiment; all its men when the battle fits `cap`.
func side_cap(i: int) -> int:
	var room := cap
	var all := 0
	for d in sides:
		room -= 1 if d.get("hero", "") != "" else 0
		all += Regiments.men(regiments_of(d))
	for w in waves:
		room -= Regiments.men(regiments_of(w))
	var regs := regiments_of(sides[i])
	var mine := Regiments.men(regs)
	if all <= room or all <= 0: # no men at all (BUG-33): nothing to divide, and mine is 0
		return mine
	var biggest := 0
	for r in regs:
		biggest = maxi(biggest, r.men)
	return maxi(maxi(room, 0) * mine / all, biggest)


## `[field, waiting]` of side `i`'s regiments: Regiments.fit under side_cap.
func fit(i: int) -> Array:
	return Regiments.fit(regiments_of(sides[i]), side_cap(i))


## Scales every regiment of `sides` and `waves` (a side's `regiments`, else Regiments.from_counts of its `units`) by
## min(want, cap / total_units()): each keeps at least 1 man and the number of regiments never changes (phase E Ruling 10);
## heroes and engines are never scaled (an engine's blow is: BattleSim.spawn, as the gate's hp scales with the size).
## Each side and wave gets its scaled `regiments` and `units` = their counts. Stores and returns the multiplier used.
func scale_units(want: float, cap: int) -> float:
	var s := minf(want, cap / float(maxi(total_units(), 1)))
	for d in sides:
		if d.has("units") or d.has("regiments"):
			d.regiments = _scaled(regiments_of(d), s) # new dictionaries: a preset's constants are read-only and shared
			d.units = Regiments.counts(d.regiments)
	for w in waves:
		w.regiments = _scaled(regiments_of(w), s)
		w.units = Regiments.counts(w.regiments)
	size = s
	return s


## A side's (or wave's) regiments, each {key, men, id}: its `regiments` while they hold the men of its `units` (a caller
## that edits `units` after scale_units gets them cut afresh), else its `units` cut by Regiments.from_counts, id -1.
static func regiments_of(d: Dictionary) -> Array[Dictionary]:
	var units: Dictionary = d.get("units", { })
	var regs: Array = d.get("regiments", [])
	if regs.is_empty() or (d.has("units") and not _same_men(Regiments.counts(regs), units)):
		regs = Regiments.from_counts(units)
	var out: Array[Dictionary] = []
	for r: Dictionary in regs:
		out.append({ key = r.key, men = r.men, id = r.get("id", -1) })
	return out


## True when `a` and `b` (key to men) hold the same men of every key (String and StringName keys alike; 0 = none).
static func _same_men(a: Dictionary, b: Dictionary) -> bool:
	var n := 0
	for k in b:
		if b[k] > 0:
			n += 1
			if a.get(String(k), a.get(StringName(k), 0)) != b[k]:
				return false
	return n == a.size()


static func _scaled(regs: Array[Dictionary], s: float) -> Array[Dictionary]:
	for r in regs:
		if r.men > 0 and not GameData.UNITS.get(r.key, { }).get("engine", false):
			r.men = maxi(1, floori(r.men * s))
	return regs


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


## Where a side standing at `at` may deploy in a field battle: the strip DEPLOY_DEPTH deep (east-west) across the whole
## arena, centred on `at`, cut to the arena (BattleSim.deploy_zone).
static func field_zone(arena: Rect2, at: Vector2) -> Rect2:
	var d := GameData.DEPLOY_DEPTH
	return Rect2(at.x - d / 2.0, arena.position.y, d, arena.size.y).intersection(arena)


## Both sides' field deploy strips: the ground a field battle's terrain keeps clear of.
func start_zones() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for d in sides:
		out.append(field_zone(arena, d.at))
	return out


## Turns this setup into a siege of the city `layout` (a CityLayouts entry) held by side `defender`: the arena becomes a
## square with the town in its middle, open field on all four sides (CityLayouts.arena; the sides must be set before), walls all round it; `inner` is the ground inside them. Buildings and the keep always block; the wall, its corners, the gates, the
## first `tower_count` of the layout's tower places, the wall sections between them (`sections`) and the ladder places only from
## `wall_level` 1. Every gate has `gate_hp` hit points of the `gate_max` it has when whole (0: it is whole). The
## defender starts inside at layout.defend_at, every other side at layout.attack_at. Terrain near the city is dropped
## (again with drop_terrain_near_city after terrain is made).
## `standing` is the town's buildings that hold a place, building key to the index in layout.places (Campaign.place_of);
## each is a block on its place, a building not in it is no block. The default is the barracks and the market on the
## first two places (what presets and balance tools have always had). Houses are scenery from layout.buildings.
## `faction_kind` is the defender's faction kind: its building set gives the tower and wall-section hit points ("" the base set).
func add_city(
	layout: Dictionary,
	defender_side: int,
	wall_level: int,
	gate_hp: float,
	tower_count := 0,
	standing: Dictionary = CityLayouts.DEFAULT_STANDING,
	faction_kind := "",
	gate_max := 0.0,
) -> void:
	kind = "siege"
	defender = defender_side
	defender_kind = faction_kind
	arena = CityLayouts.arena(layout, field_units())
	var half: Vector2 = layout.size * 0.5
	var c := arena.get_center()
	inner = Rect2(c - half, layout.size)
	if wall_level >= 1:
		for r in CityLayouts.wall_rects(layout):
			_block(r, c, "wall")
		for r in CityLayouts.corner_rects(layout):
			_block(r, c, "corner")
		for g in CityLayouts.gate_rects(layout):
			_block(g, c, "gate")
			gates.append({ rect = Rect2(g.position + c, g.size), hp = gate_hp, max_hp = maxf(gate_hp, gate_max) })
		tower_hp = CampaignData.building(faction_kind, "towers").tower_hp[wall_level]
		for t: Vector2 in layout.towers.slice(0, tower_count): # a tower stands on a wall: none without one
			var r := CityLayouts.tower_rect(layout, t)
			_block(r, c, "tower")
			towers.append(c + r.get_center())
		section_hp = CampaignData.building(faction_kind, "wall").section_hp[wall_level]
		for r in CityLayouts.section_rects(layout, towers.size()):
			sections.append(Rect2(r.position + c, r.size))
		ladders_max = layout.ladders_max
		for p in CityLayouts.ladder_places(layout):
			ladder_spots.append(c + p)
		for p in CityLayouts.stair_spots(layout):
			stair_spots.append(c + p)
	for b: Dictionary in layout.buildings:
		_block(b.rect, c, "house")
	for key: String in standing:
		if standing[key] >= 0 and standing[key] < layout.places.size():
			_block(layout.places[standing[key]], c, CampaignData.building(faction_kind, key).get("piece", key))
	_block(layout.keep.rect, c, "keep")
	keep = { pos = c + layout.keep.zone, r = layout.keep.r }
	_city_rect = inner.grow(CityLayouts.TOWER_SIZE if wall_level >= 1 else 0.0)
	for i in sides.size():
		sides[i].at = c + (layout.defend_at if i == defender else layout.attack_at)
	drop_terrain_near_city()


## Lays GameData.RIVER across the field (call after `arena` is set, before terrain): the strip `width` wide at the `at` share of
## the arena's length, its cells on the nav grid, blocked (piece "river") except the crossing gaps, which are whole cells
## wide and as wide as the river: the bridge(s) mid-field with a seeded jitter of 10 % of the height, the ford(s) at a fifth or
## four fifths of it, the first one's side drawn from `rng`. `fords` is how many (a test sets 0 to leave only the bridge).
func add_river(rng: RandomNumberGenerator, fords: int = GameData.RIVER.fords) -> void:
	var rv: Dictionary = GameData.RIVER
	var x := arena.position.x + snappedf(arena.size.x * rv.at, NavGrid.CELL)
	var strip := Rect2(x, arena.position.y, rv.width, arena.size.y)
	rivers.append(strip)
	var gaps: Array[Dictionary] = []
	for i in rv.bridges:
		var mid: float = arena.size.y * (i + 0.5) / rv.bridges + rng.randf_range(-0.1, 0.1) * arena.size.y
		gaps.append({ kind = "bridge", at = mid, w = rv.bridge_w })
	var side := rng.randi() % 2
	for i in fords:
		gaps.append({ kind = "ford", at = arena.size.y * (0.2 if (side + i) % 2 == 0 else 0.8), w = rv.ford_w })
	for g: Dictionary in gaps:
		var y0 := clampf(g.at - g.w / 2.0, 0.0, maxf(arena.size.y - g.w, 0.0))
		y0 = arena.position.y + snappedf(y0, NavGrid.CELL)
		crossings.append({ kind = g.kind, rect = Rect2(x, y0, rv.width, g.w) })
	crossings.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.rect.position.y < b.rect.position.y)
	var y := arena.position.y
	for c: Dictionary in crossings:
		if c.rect.position.y > y:
			_block(Rect2(x, y, rv.width, c.rect.position.y - y), Vector2.ZERO, "river")
		y = maxf(y, c.rect.end.y)
	if y < arena.end.y:
		_block(Rect2(x, y, rv.width, arena.end.y - y), Vector2.ZERO, "river")


## The rects ground terrain keeps out of for the river: the strip grown by RIVER.terrain_gap (pass it as `clear` to
## ground_terrain / random_terrain).
func river_clear() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for r in rivers:
		out.append(r.grow(GameData.RIVER.terrain_gap))
	return out


## Removes terrain features that come within TERRAIN_FROM_CITY metres of anything the city is built of.
func drop_terrain_near_city() -> void:
	var near := _city_rect.grow(TERRAIN_FROM_CITY)
	terrain = terrain.filter(
		func(f: Dictionary) -> bool:
			return not near.has_point(f.pos) and not Array(TerrainShape.polygon(f)).any(near.has_point),
	)


func _block(r: Rect2, offset: Vector2, piece: String) -> void:
	blocks.append({ rect = Rect2(r.position + offset, r.size), piece = piece })


## Round features that neither overlap each other nor cover `keep_clear` (or touch a rect of `clear`), until there are `count`
## of them. The kinds cycle through GameData.TERRAIN (not the `placed` ones, a ford); `grow` makes them that many times as large. A field battle's ground uses `ground_terrain` instead.
static func random_terrain(
	rng: RandomNumberGenerator,
	arena: Rect2,
	count: int,
	keep_clear: Vector2,
	clear: Array[Rect2] = [],
	grow := 1.0,
) -> Array[Dictionary]:
	var kinds: Array = GameData.TERRAIN.keys().filter(func(k: String) -> bool: return not GameData.TERRAIN[k].has("placed"))
	var out: Array[Dictionary] = []
	var tries := 0
	while out.size() < count and tries < 3000:
		tries += 1
		var r := rng.randf_range(TERRAIN_R_MIN, TERRAIN_R_MAX) * grow
		var p := Vector2(
			rng.randf_range(arena.position.x + r, arena.end.x - r),
			rng.randf_range(arena.position.y + r, arena.end.y - r),
		)
		if p.distance_to(keep_clear) < r + TERRAIN_CLEAR or not _fits(p, r, out, clear):
			continue
		out.append({ kind = kinds[out.size() % kinds.size()], pos = p, r = r })
	return out


## True when a feature of radius `r` at `p` overlaps none of `placed` (TERRAIN_GAP apart) and touches none of `clear`.
static func _fits(p: Vector2, r: float, placed: Array[Dictionary], clear: Array[Rect2]) -> bool:
	var f := { kind = "", pos = p, r = r }
	var edge := PackedFloat32Array() # made only when a full circle would touch: the outlines may still pass each other
	for z in clear:
		if p.clamp(z.position, z.end).distance_to(p) < r + TERRAIN_GAP:
			if edge.is_empty():
				edge = TerrainShape.outline(f)
			var keep := z.grow(TERRAIN_GAP)
			if keep.has_point(p):
				return false
			for i in edge.size():
				if keep.has_point(p + Vector2.from_angle(TAU * i / edge.size()) * edge[i]):
					return false
	for o in placed:
		var d: float = o.pos.distance_to(p)
		if d >= o.r + r + TERRAIN_GAP:
			continue
		if edge.is_empty():
			edge = TerrainShape.outline(f)
		if _touch(p, edge, o.pos, TerrainShape.outline(o)) or _touch(o.pos, TerrainShape.outline(o), p, edge):
			return false
	return true


## Whether a point of outline `a` (round `pa`) comes within TERRAIN_GAP of outline `b` (round `pb`).
static func _touch(pa: Vector2, a: PackedFloat32Array, pb: Vector2, b: PackedFloat32Array) -> bool:
	for i in a.size():
		var off := pa + Vector2.from_angle(TAU * i / a.size()) * a[i] - pb
		if off.length() < TerrainShape.radius(b, off) + TERRAIN_GAP:
			return true
	return false


## A field battle's ground (CampaignData.GROUND): `g.clumps` large features, the first of the ground's own kind (its
## heaviest weight) between the armies where there is room, the rest of a kind drawn by `g.weights`, which together cover about `g.main_share` of the
## `g.cover` share of the arena; then smaller copses of the same kind beside them (up to `g.copses` each) fill the rest of the share, in all
## at most CampaignData.GROUND_MAX_FEATURES. Nothing touches a rect of `clear` (the deploy strips), so both armies
## start on open ground and the strips are lanes for the battle lines; the large ones may run off the field's edge. Deterministic from `rng`.
static func ground_terrain(
	rng: RandomNumberGenerator,
	arena: Rect2,
	g: Dictionary,
	clear: Array[Rect2] = [],
) -> Array[Dictionary]:
	var goal: float = g.cover * arena.size.x * arena.size.y
	var total := 0.0
	var own := ""
	var top := 0.0
	for k: String in g.weights:
		total += g.weights[k]
		if g.weights[k] > top:
			top = g.weights[k]
			own = k
	var out: Array[Dictionary] = []
	var mains: Array[Dictionary] = []
	for i in g.clumps:
		var kind := own
		if i > 0:
			var pick := rng.randf() * total
			for k: String in g.weights:
				kind = k
				pick -= g.weights[k]
				if pick < 0.0:
					break
		var want: float = goal * g.main_share / g.clumps * rng.randf_range(0.7, 1.4)
		for attempt in 240: # its shape comes with its place: many tries before a main that finds no room shrinks
			var f := _feature(kind, rng, arena, want)
			if i == 0 and attempt < 160: # the ground's own kind lies where the armies meet
				f.pos.x = arena.position.x + arena.size.x * rng.randf_range(0.4, 0.6)
				f.r = sqrt(want / TerrainShape.area({ kind = kind, pos = f.pos, r = 1.0 })) # its shape comes with its place
			if _fits(f.pos, f.r, out, clear):
				out.append(f)
				mains.append(f)
				break
			if attempt % 40 == 39:
				want *= 0.75
	# copses beside the mains, sized from the area left over, until the share is reached or the cap
	var covered := 0.0
	for f in out:
		covered += TerrainShape.area(f, arena)
	var copse := maxf(goal - covered, 0.0) / maxf(mains.size() * g.copses, 1.0)
	var tries := 0
	while (
		covered < goal
		and out.size() < CampaignData.GROUND_MAX_FEATURES
		and not mains.is_empty()
		and tries < 900
	):
		tries += 1
		var m: Dictionary = mains[tries % mains.size()]
		var f := _feature(m.kind, rng, arena, copse * rng.randf_range(0.5, 1.6) * (1.0 if tries <= 400 else (0.4 if tries <= 700 else 0.16))) # no room: smaller ones
		var dir := Vector2.from_angle(rng.randf() * TAU)
		f.pos = m.pos + dir * (TerrainShape.radius(TerrainShape.outline(m), dir) + f.r + TERRAIN_GAP + rng.randf() * g.copse_reach)
		if not arena.has_point(f.pos) or not _fits(f.pos, f.r, out, clear):
			continue
		out.append(f)
		covered += TerrainShape.area(f, arena)
	return out


## A feature of `kind` somewhere on `arena`, `want` square metres large. It may run off the field's edge.
static func _feature(kind: String, rng: RandomNumberGenerator, arena: Rect2, want: float) -> Dictionary:
	var f := { kind = kind, pos = arena.position + Vector2(rng.randf(), rng.randf()) * arena.size, r = 1.0 }
	f.r = sqrt(want / TerrainShape.area(f))
	return f
