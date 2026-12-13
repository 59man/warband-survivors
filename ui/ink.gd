class_name Ink
extends RefCounted
## The ink drawing kit: static helpers that draw hand-drawn ink symbols on any CanvasItem (call them from its _draw or
## from a `draw` signal). Lines get a small seeded wobble and width change, so they look drawn by hand; the same seed
## always gives the same drawing (screenshots compare, tests check the points). The pure functions (wobble, dashes,
## castle_parts, banner_rect) hold the geometry; the draw functions only paint it. Used by the campaign map and the
## town plan, over the parchment shader (ui/parchment.gdshader).

const INK := Color("#21160c") # brown-black ink
const INK_SOFT := Color("#21160c", 0.55)
const FADED := Color("#6a4a30") # old ink, faded brown (roads)
const FADED_RED := Color("#8a3a2a")
const BLOOD := Color("#5e0d0b") # dried blood
const FRESH := Color("#9c1a10") # fresh red ink: the selected army and its march
const PAPER := Color("#d9c49a") # light parchment, for text on dark flags and for halos
const PAPER_DARK := Color("#a88d62")
const PARCHMENT_TINT := Color("#b49b6d") # the map's darker, older parchment
const SHADER := "res://ui/parchment.gdshader"
const KEEP_MAX := 4 # castle drawings stop growing here


## A ColorRect with the parchment shader, `rect` in its parent's coordinates. Ignores the mouse.
static func parchment(rect: Rect2, seed := 0, tint := PARCHMENT_TINT, burn := 1.0) -> ColorRect:
	var r := ColorRect.new()
	r.position = rect.position
	r.size = rect.size
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = load(SHADER)
	m.set_shader_parameter(&"seed", float(seed % 997))
	m.set_shader_parameter(&"tint", tint)
	m.set_shader_parameter(&"burn", burn)
	m.set_shader_parameter(&"size", rect.size)
	r.material = m
	return r

# ---- geometry (pure) ----


## The polyline cut into steps of about `step` px, each point pushed sideways by a smooth seeded drift of up to
## `amount` px. The first and the last point stay where they are, so lines still meet.
static func wobble(
	points: PackedVector2Array,
	seed: int,
	amount := 1.2,
	step := 9.0,
) -> PackedVector2Array:
	var out := PackedVector2Array()
	if points.size() < 2:
		return points.duplicate()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var drift := 0.0
	for i in points.size() - 1:
		var a := points[i]
		var b := points[i + 1]
		var n := maxi(1, ceili(a.distance_to(b) / step))
		var normal := (b - a).orthogonal().normalized()
		for k in n:
			drift = clampf(drift * 0.6 + rng.randf_range(-amount, amount), -amount, amount)
			out.append(
				a.lerp(b, float(k) / n) + (normal * drift if out.size() > 0 else Vector2.ZERO)
			)
	out.append(points[points.size() - 1])
	return out


## The pieces of a dashed line along `points`: dash px drawn, gap px left out.
static func dashes(
	points: PackedVector2Array,
	dash: float,
	gap: float,
) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	var cur := PackedVector2Array()
	var on := true
	var left := dash
	for i in points.size() - 1:
		var a := points[i]
		var b := points[i + 1]
		var seg := a.distance_to(b)
		var done := 0.0
		while seg - done > 0.001:
			var take := minf(left, seg - done)
			var p0 := a.lerp(b, done / seg)
			var p1 := a.lerp(b, (done + take) / seg)
			if on:
				if cur.is_empty():
					cur.append(p0)
				cur.append(p1)
			done += take
			left -= take
			if left <= 0.001:
				if on and cur.size() > 1:
					out.append(cur)
				cur = PackedVector2Array()
				on = not on
				left = dash if on else gap
	if on and cur.size() > 1:
		out.append(cur)
	return out


## A wobbled closed ring of `radius` around `centre` (32 points plus the first again).
static func circle_points(
	centre: Vector2,
	radius: float,
	seed: int,
	amount := 1.5,
) -> PackedVector2Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var pts := PackedVector2Array()
	var drift := 0.0
	for k in 32:
		drift = clampf(drift * 0.7 + rng.randf_range(-amount, amount), -amount, amount)
		pts.append(centre + Vector2.from_angle(TAU * k / 32.0) * (radius + drift))
	pts.append(pts[0])
	return pts


## The castle symbol's size (width, height) for a keep level: bigger at every level, up to KEEP_MAX.
static func castle_size(level: int) -> Vector2:
	var parts := castle_parts(Vector2.ZERO, level)
	var r: Rect2 = parts[0]
	for p: Rect2 in parts:
		r = r.merge(p)
	return r.size


## The castle as rectangles, drawn in this order, its bottom centre at `base`: from level 2 a tall keep behind,
## then the curtain wall, then the towers (two, four from level 3). Everything grows with the level.
static func castle_parts(base: Vector2, level: int) -> Array[Rect2]:
	var lv := clampi(level, 1, KEEP_MAX)
	var w := 30.0 + 16.0 * lv
	var wall_h := 13.0 + 3.0 * lv
	var tw := 9.0 + 2.0 * lv
	var th := wall_h + 9.0 + 3.0 * lv
	var parts: Array[Rect2] = []
	if lv >= 2:
		var kw := 12.0 + 4.0 * lv
		var kh := th + 8.0 + 3.0 * lv
		parts.append(Rect2(base.x - kw / 2.0, base.y - kh, kw, kh - 4.0))
	parts.append(Rect2(base.x - w / 2.0, base.y - wall_h, w, wall_h))
	var xs: Array[float] = [-0.5, 0.5]
	if lv >= 3:
		xs = [-0.5, -0.22, 0.22, 0.5]
	for f in xs:
		var h := th if absf(f) == 0.5 else th - 4.0
		parts.append(Rect2(base.x + f * w - tw / 2.0, base.y - h, tw, h))
	return parts


## Where a banner pin's flag sits for a pin stuck in the map at `base`, with text `text_w` px wide.
static func banner_rect(base: Vector2, text_w: float) -> Rect2:
	return Rect2(base.x, base.y - 58.0, text_w + 24.0, 30.0)

# ---- drawing ----


## A hand-drawn ink line: wobbled, its width changing a little along the way.
static func line(
	ci: CanvasItem,
	points: PackedVector2Array,
	width: float,
	colour: Color,
	seed: int,
	amount := 1.2,
) -> void:
	var pts := wobble(points, seed, amount)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed + 7
	var w := width
	for i in pts.size() - 1:
		w = clampf(w + rng.randf_range(-0.25, 0.25) * width, width * 0.7, width * 1.25)
		ci.draw_line(pts[i], pts[i + 1], colour, w, true)
		if w > 2.5:
			ci.draw_circle(pts[i + 1], w * 0.45, colour, true, -1.0, true)


## A closed ink outline of a polygon.
static func outline(
	ci: CanvasItem,
	poly: PackedVector2Array,
	width: float,
	colour: Color,
	seed: int,
) -> void:
	var pts := poly.duplicate()
	pts.append(poly[0])
	line(ci, pts, width, colour, seed, 0.8)


## A dotted (dashed) ink line, for roads.
static func dotted(
	ci: CanvasItem,
	points: PackedVector2Array,
	colour: Color,
	seed: int,
	width := 3.0,
	dash := 7.0,
	gap := 6.0,
) -> void:
	for d in dashes(wobble(points, seed, 1.6), dash, gap):
		ci.draw_polyline(d, colour, width, true)


## A wobbled ink ring, drawn twice a little apart like a quick pen circle.
static func ring(
	ci: CanvasItem,
	centre: Vector2,
	radius: float,
	colour: Color,
	width: float,
	seed: int,
) -> void:
	ci.draw_polyline(circle_points(centre, radius, seed), colour, width, true)
	ci.draw_polyline(
		circle_points(centre, radius + width * 0.6, seed + 1),
		Color(colour, 0.6),
		width * 0.5,
		true,
	)


## A mountain: a jagged peak with a smaller one behind it and hatching on its shadow side. `pos` is the foot centre.
static func mountain(ci: CanvasItem, pos: Vector2, size: float, seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var back := pos + Vector2(size * rng.randf_range(0.35, 0.6), -size * 0.15)
	_peak(ci, back, size * 0.65, rng)
	_peak(ci, pos, size, rng)


static func _peak(ci: CanvasItem, foot: Vector2, size: float, rng: RandomNumberGenerator) -> void:
	var top := foot + Vector2(
		rng.randf_range(-0.15, 0.15) * size,
		-size * rng.randf_range(1.0, 1.3),
	)
	var left := foot + Vector2(-size, 0)
	var right := foot + Vector2(size, 0)
	var shoulder := top.lerp(right, 0.45) + Vector2(size * 0.08, size * 0.06)
	var poly := PackedVector2Array([left, top, shoulder, right])
	ci.draw_colored_polygon(poly, Color(PAPER_DARK.darkened(0.12), 0.7))
	# the shadow side: hatching from the ridge down to the left foot of the right half
	var n := maxi(4, int(size / 3.0))
	for k in n:
		var t := (k + 1.0) / (n + 1.0)
		var a := top.lerp(right, t)
		var b := a + Vector2(-size * 0.28, size * 0.42) * (1.0 - t * 0.5)
		b.y = minf(b.y, foot.y)
		ci.draw_line(a, b, INK_SOFT, 1.8, true)
	line(ci, poly, 2.8, INK, rng.randi(), 0.9)
	# a snow or rock line under the top
	line(
		ci,
		PackedVector2Array([top.lerp(left, 0.25), top.lerp(left, 0.12) + Vector2(4, 3)]),
		1.4,
		INK,
		rng.randi(),
	)


## One dark pine or a dead tree; `pos` is the foot of the trunk.
static func tree(ci: CanvasItem, pos: Vector2, size: float, seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var top := pos + Vector2(0, -size * 1.6)
	if rng.randf() < 0.18: # a dead tree: bare branches
		line(ci, PackedVector2Array([pos, top]), 2.0, INK, rng.randi(), 0.6)
		for k in 3:
			var at := pos.lerp(top, 0.4 + k * 0.2)
			var side := -1.0 if k % 2 == 0 else 1.0
			line(
				ci,
				PackedVector2Array([at, at + Vector2(side * size * 0.5, -size * 0.35)]),
				1.4,
				INK,
				rng.randi(),
			)
		return
	ci.draw_line(pos, pos + Vector2(0, -size * 0.4), INK, 2.0, true)
	var poly := PackedVector2Array()
	var tiers := 3
	poly.append(top)
	for k in tiers: # right side, top to bottom, with a jag at each tier
		var y := top.y + size * 1.25 * (k + 1) / tiers
		var w := size * (0.3 + 0.22 * (k + 1))
		poly.append(Vector2(pos.x + w, y))
		if k < tiers - 1:
			poly.append(Vector2(pos.x + w * 0.45, y - size * 0.05))
	for k in range(tiers - 1, -1, -1): # left side, bottom to top
		var y := top.y + size * 1.25 * (k + 1) / tiers
		var w := size * (0.3 + 0.22 * (k + 1))
		if k < tiers - 1:
			poly.append(Vector2(pos.x - w * 0.45, y - size * 0.05))
		poly.append(Vector2(pos.x - w, y))
	ci.draw_colored_polygon(poly, Color("#2b2a1a", 0.78))
	outline(ci, poly, 1.4, INK, rng.randi())


const RIVER_WIDTH := 17.0 # px between the two banks on the war map
const RIVER_WASH := Color("#6f8c94", 0.5) # pale blue-grey wash between the banks


## The two bank lines of a river, `length` px long through `at`, running along the unit vector `along`: wobbled, each
## about RIVER_WIDTH / 2 px off the middle, a little wider and narrower along the way. Deterministic from `seed`.
static func river_banks(at: Vector2, along: Vector2, length: float, seed: int) -> Array:
	var across := along.orthogonal()
	var out := []
	for side in [-1.0, 1.0]:
		var pts := PackedVector2Array()
		for i in 5:
			var t := i / 4.0
			var swing := sin(t * TAU + seed * 1.7) * 3.0
			pts.append(
				at + along * length * (t - 0.5) + across * (side * RIVER_WIDTH * 0.5 + swing)
			)
		out.append(wobble(pts, seed + (1 if side > 0.0 else 0), 1.6, 8.0))
	return out


## A short ink river across a place on the war map: a pale wash between two wavering banks and a few ripple dashes.
static func river(ci: CanvasItem, at: Vector2, along: Vector2, length: float, seed: int) -> void:
	var banks := river_banks(at, along, length, seed)
	var poly := PackedVector2Array(banks[0])
	var back := PackedVector2Array(banks[1])
	back.reverse()
	poly.append_array(back)
	ci.draw_colored_polygon(poly, RIVER_WASH)
	for k in 2:
		line(ci, banks[k], 2.4, INK, seed + k * 5, 0.5)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var across := along.orthogonal()
	for i in 4:
		var m := at + along * length * 0.2 * (i - 1.5) + across * rng.randf_range(-3.0, 3.0)
		line(
			ci,
			PackedVector2Array([m - across * 3.5, m + across * 3.5]),
			1.5,
			FADED,
			seed + 20 + i,
			0.4,
		)


## A whole river across the war map: a pale wash `width` wide along `points` (screen points, the middle of the
## river) between two wavering banks, and short ripple strokes here and there. Deterministic from `seed`.
static func river_line(ci: CanvasItem, points: PackedVector2Array, seed: int, width := RIVER_WIDTH) -> void:
	if points.size() < 2:
		return
	ci.draw_polyline(points, RIVER_WASH, width, true)
	var banks := [PackedVector2Array(), PackedVector2Array()]
	for i in points.size():
		var tangent := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		var across := tangent.orthogonal() * width * 0.5
		banks[0].append(points[i] - across)
		banks[1].append(points[i] + across)
	for k in 2:
		line(ci, banks[k], 2.4, INK, seed + k * 5, 0.5)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var i := 2
	while i < points.size() - 2:
		var across := (points[i + 1] - points[i - 1]).normalized().orthogonal() * 3.5
		var m := points[i] + across.orthogonal() * rng.randf_range(-3.0, 3.0)
		line(ci, PackedVector2Array([m - across, m + across]), 1.5, FADED, seed + 20 + i, 0.4)
		i += rng.randi_range(3, 5)


## A bridge where a road crosses a river at `at`: two rails running `length` px along the unit vector `road`, planks
## between them, the rails spread along the unit vector `river`.
static func bridge(
	ci: CanvasItem,
	at: Vector2,
	road: Vector2,
	river: Vector2,
	length: float,
	seed: int,
) -> void:
	var side := river * 5.5
	var back := road * length * 0.5
	ci.draw_colored_polygon(
		PackedVector2Array([at - back - side, at + back - side, at + back + side, at - back + side]),
		Color(PAPER, 0.9),
	)
	for sgn in [-1.0, 1.0]:
		var rail := PackedVector2Array([at - back + side * sgn, at + back + side * sgn])
		line(ci, rail, 2.4, INK, seed + int(sgn), 0.4)
	for k in 5:
		var m := at + road * length * (k / 4.0 - 0.5)
		line(ci, PackedVector2Array([m - side, m + side]), 1.6, FADED, seed + 3 + k, 0.3)


## A ford where a road crosses a river at `at`: stepping stones in a row along the unit vector `road`.
static func ford(ci: CanvasItem, at: Vector2, road: Vector2, length: float, seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var side := road.orthogonal()
	for k in 5:
		var m := at + road * length * (k / 4.0 - 0.5) + side * rng.randf_range(-2.5, 2.5)
		var r := rng.randf_range(3.2, 4.6)
		ci.draw_circle(m, r, PAPER, true, -1.0, true)
		ci.draw_arc(m, r, 0.0, TAU, 12, INK, 1.8, true)


## A patch of marsh in a disc of `radius`: a pale wash, a few ripple strokes and reed tufts. `centre` is its middle.
static func marsh(ci: CanvasItem, centre: Vector2, radius: float, seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var poly := PackedVector2Array()
	for i in 14:
		var a := TAU * i / 14.0
		poly.append(centre + Vector2(cos(a), sin(a) * 0.55) * radius * rng.randf_range(0.8, 1.05))
	ci.draw_colored_polygon(poly, Color(RIVER_WASH, 0.38))
	for k in 3:
		var m := centre + Vector2(rng.randf_range(-0.6, 0.6) * radius, rng.randf_range(-0.2, 0.2) * radius)
		line(ci, PackedVector2Array([m - Vector2(7, 0), m + Vector2(7, 0)]), 1.5, FADED, seed + k, 0.4)
	for k in 5:
		var foot := centre + Vector2(rng.randf_range(-0.7, 0.7) * radius, rng.randf_range(-0.25, 0.3) * radius)
		for blade in [-3.0, 0.0, 3.0]:
			line(
				ci,
				PackedVector2Array([foot, foot + Vector2(blade, -rng.randf_range(7.0, 11.0))]),
				1.6,
				INK,
				seed + 10 + k,
				0.3,
			)


## A clump of trees in a disc, drawn back to front.
static func forest(ci: CanvasItem, centre: Vector2, radius: float, seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var spots: Array[Vector2] = []
	for k in maxi(3, int(radius * radius / 50.0)):
		var p := Vector2.from_angle(rng.randf() * TAU) * radius * sqrt(rng.randf())
		spots.append(centre + Vector2(p.x, p.y * 0.7))
	spots.sort_custom(
		func(a: Vector2, b: Vector2) -> bool:
			return a.y < b.y,
	)
	for p in spots:
		tree(ci, p, rng.randf_range(7.0, 10.5), rng.randi())


## A castle by keep level in a faction colour, its bottom centre at `base`. Returns its bounds.
static func castle(ci: CanvasItem, base: Vector2, level: int, colour: Color, seed := 0) -> Rect2:
	var parts := castle_parts(base, level)
	var bounds: Rect2 = parts[0]
	for p: Rect2 in parts:
		bounds = bounds.merge(p)
	ci.draw_set_transform(Vector2(base.x, base.y + 1.0), 0.0, Vector2(1.0, 0.22))
	ci.draw_circle(Vector2.ZERO, bounds.size.x * 0.62, Color(INK, 0.28), true, -1.0, true)
	ci.draw_set_transform(Vector2.ZERO)
	var lv := clampi(level, 1, KEEP_MAX)
	for k in parts.size():
		var p: Rect2 = parts[k]
		var is_keep := lv >= 2 and k == 0
		var fill := colour.darkened(0.25) if is_keep else colour
		ci.draw_rect(p, fill)
		_merlons(ci, p, fill, seed + k)
		var poly := PackedVector2Array(
			[p.position, Vector2(p.end.x, p.position.y), p.end, Vector2(p.position.x, p.end.y)]
		)
		outline(ci, poly, 2.0, INK, seed + 31 * k)
		if p.size.y > p.size.x: # towers and keep: arrow slits
			for s in int(p.size.y / 16.0):
				var c := Vector2(p.get_center().x, p.position.y + 9.0 + s * 14.0)
				ci.draw_line(c, c + Vector2(0, 6), INK, 2.0)
	var wall: Rect2 = parts[1 if lv >= 2 else 0]
	var gw := 8.0 + lv
	var gate := Rect2(base.x - gw / 2.0, base.y - wall.size.y * 0.6, gw, wall.size.y * 0.6)
	ci.draw_rect(gate, INK)
	ci.draw_circle(Vector2(base.x, gate.position.y), gw / 2.0, INK, true, -1.0, true)
	if lv >= 2: # a pennant on the keep
		var top: Vector2 = Vector2(parts[0].get_center().x, parts[0].position.y - 6.0)
		ci.draw_line(top + Vector2(0, 6), top + Vector2(0, -12), INK, 2.0, true)
		var flag := PackedVector2Array(
			[top + Vector2(0, -12), top + Vector2(14, -8), top + Vector2(0, -4)]
		)
		ci.draw_colored_polygon(flag, colour.lightened(0.15))
		outline(ci, flag, 1.2, INK, seed + 99)
	return bounds


## The siege mark: a camp of the besiegers' tents (cloth in `colour`) pitched on both sides of a city's plate (its
## castle and name). Returns the tent bases, so a test can see where they stand.
static func siege_mark(ci: CanvasItem, plate: Rect2, colour: Color, seed := 0) -> PackedVector2Array:
	var bases := PackedVector2Array()
	for side in [-1.0, 1.0]:
		var x: float = plate.position.x - 4.0 if side < 0.0 else plate.end.x + 4.0
		for k in 3:
			var base := Vector2(x + side * (6.0 + (k % 2) * 16.0), plate.end.y - 10.0 - k * 22.0)
			bases.append(base)
			var tent := PackedVector2Array([base + Vector2(-13, 0), base + Vector2(0, -20), base + Vector2(13, 0)])
			ci.draw_colored_polygon(tent, colour.lightened(0.1))
			outline(ci, tent, 2.0, INK, seed + k * 7 + int(side + 2.0))
			ci.draw_colored_polygon(PackedVector2Array([base + Vector2(-4, 0), base + Vector2(0, -9), base + Vector2(4, 0)]), INK)
			line(ci, PackedVector2Array([base + Vector2(0, -20), base + Vector2(0, -27)]), 2.0, INK, seed + k)
	return bases


static func _merlons(ci: CanvasItem, p: Rect2, fill: Color, seed: int) -> void:
	var n := maxi(2, int(p.size.x / 7.0))
	var mw := p.size.x / (2 * n - 1)
	for k in n:
		var m := Rect2(p.position.x + 2 * k * mw, p.position.y - 5.0, mw, 5.0)
		ci.draw_rect(m, fill)
		ci.draw_rect(m, INK, false, 1.5)


## A banner pin stuck in the map at `base`: a dark pin head, a pole and a swallow-tailed flag in `colour` with `text`
## on it. `selected` outlines it in fresh red and rings its foot. Returns the flag's rect.
static func banner_pin(
	ci: CanvasItem,
	base: Vector2,
	colour: Color,
	text: String,
	font: Font,
	font_size := 18,
	selected := false,
	seed := 0,
) -> Rect2:
	var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var r := banner_rect(base, tw)
	var flag := PackedVector2Array(
		[
			r.position,
			Vector2(r.end.x + 8.0, r.position.y),
			Vector2(r.end.x, r.get_center().y),
			Vector2(r.end.x + 8.0, r.end.y),
			Vector2(r.position.x, r.end.y),
		]
	)
	if selected:
		ring(ci, base, 15.0, FRESH, 3.5, seed)
		ci.draw_line(base, Vector2(base.x, r.position.y - 6.0), FRESH, 9.0, true)
		ci.draw_polyline(_closed(flag), FRESH, 9.0, true)
	ci.draw_circle(base + Vector2(2, 2), 5.0, Color(INK, 0.35), true, -1.0, true)
	ci.draw_line(base, Vector2(base.x, r.position.y - 6.0), INK, 3.0, true)
	ci.draw_circle(Vector2(base.x, r.position.y - 7.0), 3.0, INK, true, -1.0, true)
	ci.draw_colored_polygon(flag, colour)
	outline(ci, flag, 2.0, INK, seed + 5)
	ci.draw_circle(base, 5.0, INK, true, -1.0, true)
	ci.draw_circle(base + Vector2(-1.5, -1.5), 1.6, PAPER, true, -1.0, true)
	var y := r.position.y + (r.size.y - font.get_height(font_size)) / 2.0 + font.get_ascent(
		font_size
	)
	var at := Vector2(r.position.x + 12.0, y)
	ci.draw_string_outline(
		font,
		at,
		text,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		font_size,
		4,
		Color(INK, 0.8),
	)
	ci.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, PAPER)
	return r


static func _closed(poly: PackedVector2Array) -> PackedVector2Array:
	var p := poly.duplicate()
	p.append(poly[0])
	return p


## A building of the town plan drawn inside `rect`, growing with `level`; level 0 = not built yet (a dashed plan).
## `kind` adds its mark (keep and towers: a tower; barracks: crossed spears; sanctum: a candle; workshop: a cart wheel;
## market: an awning; wall: battlements); any other
## kind is drawn as a plain house, so a new building needs no new drawing code.
static func building(
	ci: CanvasItem,
	rect: Rect2,
	kind: String,
	level: int,
	colour := PAPER_DARK,
	seed := 0,
) -> void:
	var corners := PackedVector2Array(
		[
			rect.position,
			Vector2(rect.end.x, rect.position.y),
			rect.end,
			Vector2(rect.position.x, rect.end.y),
		]
	)
	if level <= 0:
		for d in dashes(wobble(_closed(corners), seed, 0.8), 8.0, 6.0):
			ci.draw_polyline(d, INK_SOFT, 2.0, true)
		return
	var lv := clampi(level, 1, 4)
	# a house in elevation: walls, a roof, one storey of windows per level
	var body_h := rect.size.y * (0.42 + 0.1 * lv)
	var body := Rect2(
		rect.position.x + rect.size.x * 0.1,
		rect.end.y - body_h,
		rect.size.x * 0.8,
		body_h,
	)
	var roof_top := Vector2(
		body.get_center().x,
		maxf(rect.position.y, body.position.y - rect.size.y * 0.3),
	)
	var roof := PackedVector2Array(
		[
			Vector2(body.position.x - 4.0, body.position.y),
			roof_top,
			Vector2(body.end.x + 4.0, body.position.y),
		]
	)
	ci.draw_rect(body, colour)
	ci.draw_colored_polygon(roof, colour.darkened(0.35))
	outline(
		ci,
		PackedVector2Array(
			[
				body.position,
				Vector2(body.end.x, body.position.y),
				body.end,
				Vector2(body.position.x, body.end.y),
			]
		),
		2.0,
		INK,
		seed,
	)
	outline(ci, roof, 2.0, INK, seed + 1)
	for s in lv: # windows per storey
		var y := body.end.y - body_h * (s + 0.6) / (lv + 0.4)
		for f in [0.25, 0.75]:
			ci.draw_rect(Rect2(body.position.x + body.size.x * f - 3.0, y, 6.0, 7.0), INK)
	var door := Rect2(body.get_center().x - 5.0, body.end.y - 12.0, 10.0, 12.0)
	ci.draw_rect(door, INK)
	match kind:
		"keep", "towers":
			var t := Rect2(
				body.end.x - 16.0,
				roof_top.y - 6.0 * lv,
				14.0,
				body.end.y - roof_top.y + 6.0 * lv,
			)
			ci.draw_rect(t, colour.darkened(0.15))
			_merlons(ci, t, colour.darkened(0.15), seed + 3)
			outline(
				ci,
				PackedVector2Array(
					[
						t.position,
						Vector2(t.end.x, t.position.y),
						t.end,
						Vector2(t.position.x, t.end.y),
					]
				),
				2.0,
				INK,
				seed + 4,
			)
		"barracks":
			var c := Vector2(body.position.x + 12.0, body.position.y + body_h * 0.35)
			line(
				ci,
				PackedVector2Array([c + Vector2(-8, 10), c + Vector2(8, -10)]),
				1.8,
				INK,
				seed + 5,
			)
			line(
				ci,
				PackedVector2Array([c + Vector2(8, 10), c + Vector2(-8, -10)]),
				1.8,
				INK,
				seed + 6,
			)
		"sanctum": # a candle with its flame, on the wall where the barracks has its spears
			var c := Vector2(body.position.x + 12.0, body.position.y + body_h * 0.45)
			ci.draw_rect(Rect2(c.x - 3.0, c.y - 2.0, 6.0, 14.0), PAPER)
			ci.draw_rect(Rect2(c.x - 3.0, c.y - 2.0, 6.0, 14.0), INK, false, 1.5)
			ci.draw_colored_polygon(
				PackedVector2Array([c + Vector2(0, -12), c + Vector2(-4, -5), c + Vector2(0, -2), c + Vector2(4, -5)]),
				Color("#c79b3b"),
			)
			outline(
				ci,
				PackedVector2Array([c + Vector2(0, -12), c + Vector2(-4, -5), c + Vector2(0, -2), c + Vector2(4, -5)]),
				1.4,
				INK,
				seed + 5,
			)
		"workshop": # a cart wheel: a ring with spokes
			var c := Vector2(body.position.x + 12.0, body.position.y + body_h * 0.35)
			ring(ci, c, 9.0, INK, 1.8, seed + 5)
			for a in 3:
				var d := Vector2.from_angle(a * PI / 3.0) * 9.0
				line(ci, PackedVector2Array([c - d, c + d]), 1.4, INK, seed + 6 + a)
		"market":
			var y0 := body.position.y + 6.0
			for k in 5:
				var x := body.position.x + body.size.x * k / 5.0
				var col := FADED_RED if k % 2 == 0 else PAPER
				ci.draw_rect(Rect2(x, y0, body.size.x / 5.0, 8.0), col)
			ci.draw_rect(Rect2(body.position.x, y0, body.size.x, 8.0), INK, false, 1.5)
		"wall":
			var w := Rect2(rect.position.x, rect.end.y - 14.0, rect.size.x, 14.0)
			ci.draw_rect(w, colour.darkened(0.1))
			_merlons(ci, w, colour.darkened(0.1), seed + 7)
			ci.draw_rect(w, INK, false, 2.0)


## A small ink symbol inside `rect` (a square a little over 20 px reads well): "coin", "hourglass" or "lock", else an
## InkIcons kind (troops, food, ladder, banner, march). `colour` is the lock's body, the coin's rim and the banner's
## cloth; the others ignore it.
static func symbol(ci: CanvasItem, rect: Rect2, kind: String, colour := INK, seed := 3) -> void:
	var m := rect.get_center()
	var r := minf(rect.size.x, rect.size.y) * 0.5 - 1.5
	match kind:
		"coin":
			ci.draw_circle(m, r, Color("#c79b3b"))
			ring(ci, m, r, INK, 2.0, seed)
			ring(ci, m, r * 0.6, FADED, 1.2, seed + 1)
		"hourglass":
			var top := m.y - r
			var bot := m.y + r
			var w := r * 0.8
			var pts := PackedVector2Array(
				[Vector2(m.x - w, top), Vector2(m.x + w, top), m, Vector2(m.x + w, bot), Vector2(m.x - w, bot), m]
			)
			ci.draw_colored_polygon(pts.slice(0, 3), Color(PAPER, 0.5))
			ci.draw_colored_polygon(PackedVector2Array([m, Vector2(m.x + w, bot), Vector2(m.x - w, bot)]), Color("#c79b3b"))
			line(ci, pts.slice(0, 5), 2.0, INK, seed)
			line(ci, PackedVector2Array([Vector2(m.x - w, bot), m, Vector2(m.x - w, top)]), 2.0, INK, seed + 1)
			line(ci, PackedVector2Array([Vector2(m.x - w - 2.0, top), Vector2(m.x + w + 2.0, top)]), 2.5, INK, seed + 2)
			line(ci, PackedVector2Array([Vector2(m.x - w - 2.0, bot), Vector2(m.x + w + 2.0, bot)]), 2.5, INK, seed + 3)
		"lock":
			var body := Rect2(m.x - r * 0.75, m.y - r * 0.1, r * 1.5, r * 1.1)
			ci.draw_arc(Vector2(m.x, body.position.y), r * 0.5, PI, TAU, 12, INK, 2.5, true)
			ci.draw_rect(body, colour)
			ci.draw_rect(body, INK, false, 2.0)
			ci.draw_rect(Rect2(m.x - 1.5, body.position.y + r * 0.35, 3.0, r * 0.4), INK)
		_:
			InkIcons.draw(ci, rect, kind, colour, seed)


## A symbol as a Control, for rows of icons and text.
class Symbol:
	extends Control
	var kind := ""
	var colour := Ink.INK


	func _init(k := "", col := Ink.INK, side := 24.0) -> void:
		kind = k
		colour = col
		custom_minimum_size = Vector2.ONE * side
		mouse_filter = Control.MOUSE_FILTER_IGNORE


	func _draw() -> void:
		Ink.symbol(self, Rect2(Vector2.ZERO, size), kind, colour)


## Level pips: `total` ink circles, the first `built` filled, the rest outlined. `step` and `radius` shrink them for a
## narrow place (the map panel).
class Pips:
	extends Control
	var total := 0
	var built := 0:
		set(v):
			built = v
			queue_redraw()
	var step := 20.0
	var radius := 7.0


	func _init(n := 0, step_px := 20.0, r := 7.0) -> void:
		total = n
		step = step_px
		radius = r
		custom_minimum_size = Vector2(step * n, 2.0 * r + 10.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE


	func _draw() -> void:
		for i in total:
			var c := Vector2(step * (i + 0.5), size.y * 0.5)
			if i < built:
				draw_circle(c, radius, Ink.BLOOD)
			Ink.ring(self, c, radius, Ink.INK, 1.8, 11 + i)
