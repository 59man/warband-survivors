class_name TerrainShape
extends RefCounted
## The outline of a terrain feature {kind, pos, r} (phase 10 Part 4): `r` is its farthest edge, the outline between runs in
## lobes and bays, made from the feature's position, so the sim, the view and an old save agree without storing it.

const STEPS := 48 # outline points
const DEPTH := 0.38 # how far the deepest bay cuts in, share of r
const WAVES: Array[int] = [2, 3, 5, 7]
const WEIGHTS: Array[float] = [1.0, 0.8, 0.45, 0.25]
const AREA := 0.66 # about this share of the full circle lies inside an outline (ground_terrain's cover counts with it)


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
	for w in WAVES:
		phases.append(rng.randf() * TAU)
	var raw := PackedFloat32Array()
	var lo := INF
	var hi := -INF
	for i in STEPS:
		var a := TAU * i / STEPS
		var v := 0.0
		for k in WAVES.size():
			v += WEIGHTS[k] * sin(a * WAVES[k] + phases[k])
		raw.append(v)
		lo = minf(lo, v)
		hi = maxf(hi, v)
	for i in STEPS:
		raw[i] = f.r * (1.0 - DEPTH * (hi - raw[i]) / (hi - lo))
	return raw


## The radius of `edge` (an outline) in the direction of `off` (a point relative to the feature's middle).
static func radius(edge: PackedFloat32Array, off: Vector2) -> float:
	var x := fposmod(off.angle() / TAU, 1.0) * STEPS
	var i := int(x) % STEPS
	return lerpf(edge[i], edge[(i + 1) % STEPS], x - floorf(x))
