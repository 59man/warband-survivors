class_name TerrainShape
extends RefCounted
## The outline of a terrain feature {kind, pos, r} (phase 10 Part 4): `r` is its farthest edge, the outline between is
## long rather than round and runs in lobes and bays (owner 2026-12-23: Total War's woods and ridges, no discs), made from the feature's position, so the sim, the view and an old save agree without storing it.

const STEPS := 96 # outline points
const DEPTH := 0.38 # how far the deepest bay cuts in, share of the edge there
const LONG_MIN := 1.2 # a feature is this many times as long as wide, up to LONG_MAX, lying in any direction
const LONG_MAX := 3.0
const WAVES: Array[int] = [2, 3, 5, 7, 11]
const WEIGHTS: Array[float] = [0.9, 1.0, 0.6, 0.35, 0.15] # each times 0.3 to 1.0, drawn per feature: no two alike


## The outline as STEPS radii (metres), even angles from +x. A ford stays a full circle: the river's crossing is drawn
## and walked as one, and a bay would leave a dry hole in it.
static func outline(f: Dictionary) -> PackedFloat32Array:
	if f.kind == "ford":
		var circle := PackedFloat32Array()
		circle.resize(STEPS)
		circle.fill(f.r)
		return circle
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(roundi(f.pos.x * 100.0), roundi(f.pos.y * 100.0))) + 17
	var phases: Array[float] = []
	var weights: Array[float] = []
	for k in WAVES.size():
		phases.append(rng.randf() * TAU)
		weights.append(WEIGHTS[k] * rng.randf_range(0.3, 1.0))
	var long := rng.randf_range(LONG_MIN, LONG_MAX)
	var heading := rng.randf() * PI
	var raw := PackedFloat32Array()
	var lo := INF
	var hi := -INF
	for i in STEPS:
		var a := TAU * i / STEPS
		var v := 0.0
		for k in WAVES.size():
			v += weights[k] * sin(a * WAVES[k] + phases[k])
		raw.append(v)
		lo = minf(lo, v)
		hi = maxf(hi, v)
	var far := 0.0
	for i in STEPS: # an ellipse with the waves cut into it, then sized so that its farthest point is r
		var a := TAU * i / STEPS - heading
		raw[i] = (1.0 - DEPTH * (hi - raw[i]) / (hi - lo)) / Vector2(cos(a), sin(a) * long).length()
		far = maxf(far, raw[i])
	for i in STEPS:
		raw[i] *= f.r / far
	return raw


## The radius of `edge` (an outline) in the direction of `off` (a point relative to the feature's middle).
static func radius(edge: PackedFloat32Array, off: Vector2) -> float:
	var x := fposmod(off.angle() / TAU, 1.0) * STEPS
	var i := int(x) % STEPS
	return lerpf(edge[i], edge[(i + 1) % STEPS], x - floorf(x))


## The outline as points of the field.
static func polygon(f: Dictionary) -> PackedVector2Array:
	var out := PackedVector2Array()
	var edge := outline(f)
	for i in STEPS:
		out.append(f.pos + Vector2.from_angle(TAU * i / STEPS) * edge[i])
	return out


## Square metres inside the outline; with `arena` only those on the field (a wood may run off its edge).
static func area(f: Dictionary, arena := Rect2()) -> float:
	var parts: Array[PackedVector2Array] = [polygon(f)]
	if arena.has_area():
		var a := arena.position
		var b := arena.end
		parts = Geometry2D.intersect_polygons(parts[0], PackedVector2Array([a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)]))
	var sum := 0.0
	for p in parts:
		for i in p.size():
			sum += p[i].cross(p[(i + 1) % p.size()]) * 0.5
	return absf(sum)
