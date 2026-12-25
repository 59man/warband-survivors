class_name UnitIcons
extends RefCounted
## One ink picture per troop type (phase E Task 9b, owner: every unit its own icon, a promotion line recognisable as one
## family). An icon id is "<base>_<detail>" (GameData.UNITS[k].icon): the base is the line's picture (a helm, a bow, a horse
## head, a cowl, a staff ...), the detail what this step adds to it (a club, a second spear, a gold plume ...). A promotion
## and the troop it comes from always share the base (tests/test_icons.gd). Mages are a staff with their own topper, so
## the mages of every faction read as one kind. Drawn by InkIcons.draw, in the same pen. Unit coordinates run 0..1.
## BASES is the whole table: the glyph names say what is drawn, never which troop (the data names the glyph).

const BASES := {
	"helm": ["cap", "spear", "sword", "halberd"], # Humans, foot: a helmed head with its weapon behind
	"bow": ["short", "quiver", "long", "cross"], # Humans, shooters
	"hat": ["pike", "musket", "sword", "grenade", "plume", "goggles", "ring"], # the Crown, foot and heroes: a comb helmet with its weapon behind
	"horse": ["plain", "javelin", "lance", "barded", "pistol", "cuirass", "pennon"], # Humans and Crown, riders: a horse head
	"skull": ["ghoul", "shield", "spear", "guard"], # the Dead, foot
	"bonehorse": ["bare", "lance", "hound", "doom"], # the Dead, riders
	"ribbow": ["hex", "tall", "cross", "wight"], # the Dead, shooters
	"spade": ["grave"], # the Dead, sappers
	"boar": ["plain", "horned", "thorn", "chief"], # the Beasts, foot
	"hound": ["war"],
	"centaur": ["javelin", "lance", "bow", "banner"],
	"horn": ["blast", "mother"],
	"giant": ["horned", "seer"],
	"cowl": ["torch", "scourge", "shield", "pyre", "sling", "cross", "marshal", "mother", "chain"], # the Cult, foot and shooters
	"staff": ["lamp", "candle", "grave", "rot", "veil", "brazier", "ember", "fiend", "binder", "prophet", "wrench", "linstock"], # every mage
	"imp": ["ash", "bound"], # summoned
	"engine": ["ram", "catapult", "martyr", "bone", "rock", "ribauldequin", "cannon"],
}
const WOOD := Color("#6a4a2a")
const LEATHER := Color("#8a6a45")
const IRON := Color("#6d6a62")
const BONE := Color("#e6dcc0")
const GOLD := Color("#c79b3b")
const FLAME := Color("#c4501c")
const ASH := Color("#5a4a44")
const HIDE := Color("#5a4030")
const GRAVE_GREEN := Color("#7fa05a")
const VIOLET := Color("#6a2a8a")
const HEX := Color("#8fc42f")
const W := 2.2


## The base picture of an icon id ("helm_spear" -> "helm").
static func base_of(icon: String) -> String:
	return icon.get_slice("_", 0)


static func has(icon: String) -> bool:
	return BASES.has(base_of(icon)) and icon.get_slice("_", 1) in BASES[base_of(icon)]


## Every icon id, in table order.
static func all() -> Array[String]:
	var out: Array[String] = []
	for b: String in BASES:
		for d: String in BASES[b]:
			out.append("%s_%s" % [b, d])
	return out


static func draw(ci: CanvasItem, rect: Rect2, icon: String, colour := Ink.INK, seed := 5) -> void:
	var g := G.new(ci, rect, colour, seed)
	var d := icon.get_slice("_", 1)
	match base_of(icon):
		"helm":
			_helm(g, d)
		"bow":
			_bow(g, d)
		"hat":
			_hat(g, d)
		"horse":
			_horse(g, d)
		"skull":
			_skull(g, d)
		"bonehorse":
			_bonehorse(g, d)
		"ribbow":
			_ribbow(g, d)
		"spade":
			_spade(g)
		"boar":
			_boar(g, d)
		"hound":
			_hound(g)
		"centaur":
			_centaur(g, d)
		"horn":
			_horn(g, d)
		"giant":
			_giant(g, d)
		"cowl":
			_cowl(g, d)
		"staff":
			_staff(g, d)
		"imp":
			_imp(g, d)
		"engine":
			_engine(g, d)


## The pen: unit coordinates to pixels, wobbled lines, outlined polygons.
class G:
	var ci: CanvasItem
	var o: Vector2
	var s: float
	var seed: int
	var tint: Color


	func _init(c: CanvasItem, rect: Rect2, colour: Color, sd: int) -> void:
		ci = c
		s = minf(rect.size.x, rect.size.y)
		o = rect.get_center() - Vector2(s, s) / 2.0
		tint = colour
		seed = sd


	func p(x: float, y: float) -> Vector2:
		return o + Vector2(x, y) * s


	func pv(pts: Array) -> PackedVector2Array:
		var v := PackedVector2Array()
		for q: Vector2 in pts:
			v.append(p(q.x, q.y))
		return v


	func ln(pts: Array, col := Ink.INK, w := W) -> void:
		Ink.line(ci, pv(pts), w, col, seed, 0.35)


	func poly(pts: Array, fill: Color) -> void:
		var v := pv(pts)
		ci.draw_colored_polygon(v, fill)
		Ink.outline(ci, v, 1.8, Ink.INK, seed)


	## An ellipse as a polygon.
	func ell(cx: float, cy: float, rx: float, ry: float, fill: Color, a0 := 0.0, a1 := TAU) -> void:
		var pts: Array = []
		var n := 14
		for k in n + 1:
			var a := a0 + (a1 - a0) * k / float(n)
			pts.append(Vector2(cx + rx * cos(a), cy + ry * sin(a)))
		if absf(a1 - a0 - TAU) < 0.01:
			pts.pop_back()
		poly(pts, fill)


	func dot(x: float, y: float, r: float, col: Color) -> void:
		ci.draw_circle(p(x, y), r * s, col, true, -1.0, true)


	func arc(x: float, y: float, r: float, a0: float, a1: float, col: Color, w := W) -> void:
		ci.draw_arc(p(x, y), r * s, a0, a1, 14, col, w, true)


	## A pole from a to b with a leaf head at b.
	func spear(ax: float, ay: float, bx: float, by: float, head := 0.18, wid := 0.06, col := IRON) -> void:
		ln([Vector2(ax, ay), Vector2(bx, by)], LEATHER if col == IRON else Ink.FADED, W + 0.6)
		var d := Vector2(bx - ax, by - ay).normalized()
		var n := Vector2(-d.y, d.x)
		var t := Vector2(bx, by) + d * 0.04
		poly([t, t - d * head + n * wid, t - d * head - n * wid], col)


	## A tapering curved horn / tusk along `pts`, `w0` wide at the first point and `w1` at the last, filled and outlined.
	func tube(pts: Array, w0: float, w1: float, fill: Color) -> void:
		var left: Array = []
		var right: Array = []
		for i in pts.size():
			var a: Vector2 = pts[maxi(i - 1, 0)]
			var b: Vector2 = pts[mini(i + 1, pts.size() - 1)]
			var n := (b - a).normalized().orthogonal()
			var w := lerpf(w0, w1, i / float(pts.size() - 1)) * 0.5
			left.append(pts[i] + n * w)
			right.append(pts[i] - n * w)
		right.reverse()
		poly(left + right, fill)


	## A flame polygon with its foot at (x, y), height h.
	func flame(x: float, y: float, h: float, col := FLAME, inner := GOLD) -> void:
		var w := h * 0.38
		poly([Vector2(x, y - h), Vector2(x + w, y - h * 0.4), Vector2(x + w * 0.7, y), Vector2(x - w * 0.7, y), Vector2(x - w, y - h * 0.4), Vector2(x - w * 0.2, y - h * 0.55)], col)
		poly([Vector2(x, y - h * 0.5), Vector2(x + w * 0.4, y - h * 0.2), Vector2(x, y), Vector2(x - w * 0.4, y - h * 0.2)], inner)


# ---- Humans ----


static func _helm(g: G, d: String) -> void:
	match d:
		"cap": # a levy: a leather cap and a club
			g.ln([Vector2(0.14, 0.96), Vector2(0.78, 0.22)], WOOD, W + 2.0)
			g.dot(0.8, 0.2, 0.09, WOOD)
		"spear":
			g.spear(0.86, 0.98, 0.86, 0.1)
		"sword": # a blade behind, a round shield before
			g.poly([Vector2(0.14, 0.0), Vector2(0.2, 0.1), Vector2(0.2, 0.62), Vector2(0.08, 0.62), Vector2(0.08, 0.1)], IRON)
			g.ln([Vector2(0.0, 0.64), Vector2(0.28, 0.64)], Ink.INK, W + 0.8)
		"halberd": # a shaft with an axe blade and a spike
			g.ln([Vector2(0.86, 0.98), Vector2(0.86, 0.06)], LEATHER, W + 0.6)
			g.poly([Vector2(0.84, 0.1), Vector2(0.98, 0.14), Vector2(0.98, 0.42), Vector2(0.84, 0.36)], IRON)
			g.poly([Vector2(0.82, 0.12), Vector2(0.86, 0.0), Vector2(0.9, 0.12)], IRON)
	var dome: Array = []
	for k in 9:
		var a := PI + PI * k / 8.0
		dome.append(Vector2(0.48 + 0.3 * cos(a), 0.68 + 0.32 * sin(a)))
	dome.append(Vector2(0.78, 0.94))
	dome.append(Vector2(0.18, 0.94))
	g.poly(dome, LEATHER if d == "cap" else IRON)
	g.ln([Vector2(0.18, 0.7), Vector2(0.78, 0.7)], Ink.INK, W + 0.4)
	if d != "cap":
		g.ln([Vector2(0.48, 0.7), Vector2(0.48, 0.94)], Ink.INK, W)
	if d == "halberd": # a gold plume
		g.poly([Vector2(0.48, 0.4), Vector2(0.56, 0.26), Vector2(0.66, 0.4)], GOLD)
	if d == "sword":
		g.ell(0.72, 0.78, 0.22, 0.2, LEATHER)
		g.ell(0.72, 0.78, 0.07, 0.07, IRON)


static func _hat(g: G, d: String) -> void:
	match d:
		"goggles": # a leather cap over two brass-rimmed glasses
			g.poly([Vector2(0.16, 0.56), Vector2(0.2, 0.28), Vector2(0.5, 0.1), Vector2(0.8, 0.28), Vector2(0.84, 0.56)], LEATHER)
			g.ln([Vector2(0.1, 0.56), Vector2(0.9, 0.56)], Ink.INK, W + 1.4)
			for x: float in [0.31, 0.69]:
				g.dot(x, 0.66, 0.17, GOLD)
				g.dot(x, 0.66, 0.1, ASH)
			return
		"ring": # a wide felt hat over a star ring
			g.arc(0.5, 0.72, 0.22, 0.0, TAU, GOLD, W + 1.6)
			g.ln([Vector2(0.28, 0.8), Vector2(0.72, 0.64)], GOLD, W + 0.4)
			g.poly([Vector2(0.28, 0.36), Vector2(0.32, 0.1), Vector2(0.68, 0.1), Vector2(0.72, 0.36)], HIDE)
			g.poly([Vector2(0.02, 0.32), Vector2(0.28, 0.36), Vector2(0.72, 0.36), Vector2(0.98, 0.32), Vector2(0.76, 0.46), Vector2(0.24, 0.46)], HIDE)
			return
		"musket": # a long barrel on its stock, the puff at its muzzle
			g.ln([Vector2(0.06, 0.96), Vector2(0.4, 0.6)], WOOD, W + 3.0)
			g.ln([Vector2(0.16, 0.86), Vector2(0.84, 0.14)], IRON, W + 0.8)
			for p: Vector2 in [Vector2(0.9, 0.07), Vector2(0.98, 0.14), Vector2(0.8, 0.03)]:
				g.arc(p.x, p.y, 0.05, 0.0, TAU, Ink.FADED, 1.6)
		"plume": # the Captain-General's feathers
			for k in 3:
				g.ln([Vector2(0.46, 0.2), Vector2(0.24 - k * 0.06, 0.02 + k * 0.1), Vector2(0.08 - k * 0.02, 0.14 + k * 0.12)], g.tint if g.tint != Ink.INK else Ink.FRESH, W + 1.8)
		"pike":
			g.ln([Vector2(0.1, 0.98), Vector2(0.92, 0.08)], LEATHER, W + 0.6)
			g.poly([Vector2(0.99, 0.0), Vector2(0.84, 0.1), Vector2(0.92, 0.18)], IRON)
		"sword":
			g.poly([Vector2(0.14, 0.0), Vector2(0.2, 0.1), Vector2(0.2, 0.66), Vector2(0.08, 0.66), Vector2(0.08, 0.1)], IRON)
			g.ln([Vector2(0.0, 0.68), Vector2(0.28, 0.68)], Ink.INK, W + 0.8)
	g.poly([Vector2(0.24, 0.66), Vector2(0.28, 0.36), Vector2(0.5, 0.12), Vector2(0.72, 0.36), Vector2(0.76, 0.66)], IRON) # the comb and bowl
	g.poly([Vector2(0.06, 0.56), Vector2(0.24, 0.66), Vector2(0.76, 0.66), Vector2(0.94, 0.56), Vector2(0.78, 0.78), Vector2(0.22, 0.78)], IRON) # the brim, turned up at its ends
	g.ln([Vector2(0.28, 0.4), Vector2(0.72, 0.4)], Ink.INK, 1.6)
	if d == "plume":
		g.dot(0.5, 0.56, 0.08, GOLD)
	if d == "grenade": # a black ball with a burning fuse
		g.dot(0.76, 0.76, 0.18, ASH)
		g.ln([Vector2(0.8, 0.58), Vector2(0.88, 0.46)], Ink.INK, W)
		g.dot(0.9, 0.42, 0.06, FLAME)
	if d == "sword":
		g.ell(0.74, 0.8, 0.2, 0.18, LEATHER)
		g.ell(0.74, 0.8, 0.06, 0.06, IRON)


static func _bow(g: G, d: String) -> void:
	var long := d == "long"
	var cx := 0.12 if long else 0.22
	var r := 0.66 if long else 0.5
	var lim := deg_to_rad(48.0 if long else 55.0)
	var sx := cx + r * cos(lim) # the string
	var sy := r * sin(lim)
	if d == "quiver":
		g.poly([Vector2(0.04, 0.66), Vector2(0.18, 0.58), Vector2(0.3, 0.9), Vector2(0.16, 0.98)], LEATHER)
		for x: float in [0.06, 0.12, 0.18]:
			g.ln([Vector2(x, 0.66 - (x - 0.06) * 0.6), Vector2(x - 0.02, 0.5 - (x - 0.06) * 0.6)], Ink.FADED, 1.6)
	if d == "cross": # a stock with the bow across its front and a bolt laid on it
		g.ln([Vector2(0.04, 0.5), Vector2(0.9, 0.5)], WOOD, W + 1.8)
		g.arc(0.4, 0.5, 0.34, -deg_to_rad(70.0), deg_to_rad(70.0), Ink.FADED, W + 1.0)
		g.ln([Vector2(0.52, 0.18), Vector2(0.52, 0.82)], Ink.INK, 1.4)
		g.ln([Vector2(0.3, 0.46), Vector2(0.9, 0.46)], Ink.INK, 1.2)
		g.poly([Vector2(0.99, 0.46), Vector2(0.86, 0.38), Vector2(0.86, 0.54)], IRON)
		return
	g.arc(cx, 0.5, r, -lim, lim, Ink.FADED, W + 0.8)
	g.ln([Vector2(sx, 0.5 - sy), Vector2(sx, 0.5 + sy)], Ink.INK, 1.4)
	g.ln([Vector2(sx, 0.5), Vector2(0.92, 0.5)], Ink.FADED, W - 0.2)
	g.poly([Vector2(0.99, 0.5), Vector2(0.84, 0.42), Vector2(0.84, 0.58)], GOLD if long else IRON)
	g.ln([Vector2(sx, 0.5), Vector2(sx - 0.07, 0.42)], Ink.INK, 1.4)
	g.ln([Vector2(sx, 0.5), Vector2(sx - 0.07, 0.58)], Ink.INK, 1.4)


## A horse head in profile facing right; `col` is the coat.
static func _horse_head(g: G, col: Color) -> void:
	g.poly(
		[
			Vector2(0.06, 0.98), Vector2(0.14, 0.52), Vector2(0.26, 0.16), Vector2(0.36, 0.06), Vector2(0.44, 0.2),
			Vector2(0.8, 0.5), Vector2(0.94, 0.6), Vector2(0.92, 0.74), Vector2(0.74, 0.78), Vector2(0.6, 0.7), Vector2(0.52, 0.98),
		],
		col,
	)
	g.ln([Vector2(0.34, 0.1), Vector2(0.14, 0.52), Vector2(0.08, 0.9)], Ink.INK, W + 1.4) # the mane
	g.dot(0.5, 0.34, 0.04, Ink.INK)
	g.ln([Vector2(0.78, 0.5), Vector2(0.76, 0.76)], Ink.INK, 1.6) # the noseband


static func _horse(g: G, d: String) -> void:
	match d:
		"javelin": # two thin darts across behind the head
			for k in 2:
				g.ln([Vector2(0.0, 0.7 + k * 0.1), Vector2(0.96, 0.18 + k * 0.1)], Ink.FADED, W)
				g.poly([Vector2(0.99, 0.15 + k * 0.1), Vector2(0.86, 0.14 + k * 0.1), Vector2(0.9, 0.24 + k * 0.1)], IRON)
		"lance", "barded": # a long lance with its pennant
			g.ln([Vector2(0.04, 0.98), Vector2(0.86, 0.1)], Ink.FADED, W + 0.8)
			g.poly([Vector2(0.84, 0.14), Vector2(0.99, 0.28), Vector2(0.66, 0.3)], g.tint if g.tint != Ink.INK else Ink.FRESH)
			g.poly([Vector2(0.96, 0.0), Vector2(0.82, 0.08), Vector2(0.9, 0.18)], IRON)
		"pennon": # a lance with a swallow-tailed pennon and the sun on it
			g.ln([Vector2(0.04, 0.98), Vector2(0.72, 0.04)], Ink.FADED, W + 0.8)
			g.poly([Vector2(0.7, 0.04), Vector2(0.99, 0.08), Vector2(0.88, 0.18), Vector2(0.99, 0.3), Vector2(0.56, 0.26)], g.tint if g.tint != Ink.INK else Ink.FRESH)
			g.dot(0.74, 0.16, 0.05, GOLD)
		"cuirass": # a long straight sword
			g.ln([Vector2(0.06, 0.9), Vector2(0.9, 0.06)], IRON, W + 2.0)
			g.ln([Vector2(0.62, 0.2), Vector2(0.78, 0.36)], Ink.INK, W)
	_horse_head(g, IRON if d == "barded" else LEATHER)
	if d == "pistol":
		g.poly([Vector2(0.44, 0.86), Vector2(0.56, 0.78), Vector2(0.96, 0.78), Vector2(0.96, 0.86), Vector2(0.62, 0.88), Vector2(0.54, 0.99), Vector2(0.44, 0.99)], IRON)
	if d == "barded": # plate on the face and a gold plume
		g.poly([Vector2(0.4, 0.16), Vector2(0.5, 0.2), Vector2(0.78, 0.5), Vector2(0.72, 0.58), Vector2(0.46, 0.42)], Color("#a9a597"))
		g.poly([Vector2(0.3, 0.14), Vector2(0.34, 0.0), Vector2(0.44, 0.12)], GOLD)


# ---- the Dead ----


static func _skull(g: G, d: String) -> void:
	g.dot(0.5, 0.4, 0.32, BONE)
	Ink.ring(g.ci, g.p(0.5, 0.4), 0.32 * g.s, Ink.INK, 1.8, g.seed)
	g.poly([Vector2(0.3, 0.6), Vector2(0.7, 0.6), Vector2(0.66, 0.9), Vector2(0.34, 0.9)], BONE)
	g.dot(0.37, 0.4, 0.09, Ink.INK)
	g.dot(0.63, 0.4, 0.09, Ink.INK)
	g.ln([Vector2(0.5, 0.5), Vector2(0.5, 0.58)], Ink.INK, 1.6)
	for x: float in [0.42, 0.5, 0.58]:
		g.ln([Vector2(x, 0.76), Vector2(x, 0.9)], Ink.INK, 1.4)
	match d:
		"ghoul": # clawing hands at both sides, glowing eyes
			for side: float in [-1.0, 1.0]:
				for k in 3: # three crooked claws a side
					var x := 0.5 + side * (0.34 + k * 0.08)
					g.poly([Vector2(x - 0.04, 0.98), Vector2(x + 0.04, 0.98), Vector2(x - side * 0.08, 0.6)], BONE.darkened(0.3))
			g.dot(0.37, 0.4, 0.04, GRAVE_GREEN)
			g.dot(0.63, 0.4, 0.04, GRAVE_GREEN)
		"shield": # an iron brow and a round shield
			g.poly([Vector2(0.2, 0.22), Vector2(0.5, 0.1), Vector2(0.8, 0.22), Vector2(0.78, 0.3), Vector2(0.5, 0.2), Vector2(0.22, 0.3)], IRON)
			g.ell(0.7, 0.74, 0.27, 0.24, BONE.darkened(0.12))
			g.ell(0.7, 0.74, 0.08, 0.08, IRON)
		"spear": # a bone spear raised behind the skull, a rib before it
			g.ln([Vector2(0.86, 0.98), Vector2(0.86, 0.06)], BONE.darkened(0.15), W + 1.6)
			g.poly([Vector2(0.86, 0.06), Vector2(0.77, 0.22), Vector2(0.95, 0.22)], BONE)
			g.poly([Vector2(0.14, 0.98), Vector2(0.24, 0.98), Vector2(0.24, 0.68), Vector2(0.14, 0.68)], BONE.darkened(0.3))
		"guard": # a heavier brow and a great bone shield
			g.poly([Vector2(0.16, 0.2), Vector2(0.5, 0.05), Vector2(0.84, 0.2), Vector2(0.82, 0.33), Vector2(0.5, 0.17), Vector2(0.18, 0.33)], IRON)
			g.ell(0.72, 0.74, 0.32, 0.29, BONE.darkened(0.1))
			g.ell(0.72, 0.74, 0.11, 0.11, IRON)
			for x: float in [0.52, 0.62, 0.72, 0.82, 0.92]:
				g.dot(x, 0.9, 0.02, IRON)


## A horse skull in profile facing right.
static func _bonehorse(g: G, d: String) -> void:
	if d == "lance" or d == "doom":
		g.ln([Vector2(0.04, 0.98), Vector2(0.86, 0.1)], Ink.FADED, W + 0.8)
		g.poly([Vector2(0.84, 0.14), Vector2(0.99, 0.28), Vector2(0.66, 0.3)], GRAVE_GREEN)
		g.poly([Vector2(0.96, 0.0), Vector2(0.82, 0.08), Vector2(0.9, 0.18)], IRON)
	g.poly(
		[
			Vector2(0.1, 0.98), Vector2(0.14, 0.6), Vector2(0.26, 0.2), Vector2(0.4, 0.1), Vector2(0.48, 0.24),
			Vector2(0.82, 0.5), Vector2(0.94, 0.58), Vector2(0.92, 0.72), Vector2(0.74, 0.76), Vector2(0.6, 0.66), Vector2(0.5, 0.98),
		],
		BONE,
	)
	g.dot(0.48, 0.36, 0.08, Ink.INK)
	g.dot(0.48, 0.36, 0.035, GRAVE_GREEN)
	g.dot(0.86, 0.58, 0.02, Ink.INK)
	for x: float in [0.64, 0.7, 0.76, 0.82]:
		g.ln([Vector2(x, 0.7), Vector2(x, 0.76)], Ink.INK, 1.4)
	g.ln([Vector2(0.3, 0.3), Vector2(0.3, 0.8)], Ink.INK, 1.4) # a cracked brow
	if d == "lance": # a rusted half-helm over the brow
		g.poly([Vector2(0.28, 0.16), Vector2(0.42, 0.1), Vector2(0.62, 0.36), Vector2(0.52, 0.42)], IRON)
	elif d == "doom": # the same, with two bone horns
		g.poly([Vector2(0.26, 0.16), Vector2(0.44, 0.08), Vector2(0.66, 0.38), Vector2(0.54, 0.44)], IRON)
		for side: float in [-1.0, 1.0]:
			g.ln([Vector2(0.36 + side * 0.04, 0.12), Vector2(0.34 + side * 0.18, 0.0)], BONE, W + 1.4)
	elif d == "hound": # a dead hound's skull: fangs and a spiked collar
		for x: float in [0.66, 0.74, 0.82]:
			g.poly([Vector2(x - 0.03, 0.66), Vector2(x + 0.03, 0.66), Vector2(x, 0.78)], BONE)
		g.poly([Vector2(0.08, 0.82), Vector2(0.52, 0.82), Vector2(0.52, 0.96), Vector2(0.08, 0.96)], IRON)
		for x: float in [0.16, 0.3, 0.44]:
			g.poly([Vector2(x - 0.04, 0.82), Vector2(x + 0.04, 0.82), Vector2(x, 0.7)], IRON)


static func _ribbow(g: G, d: String) -> void:
	if d == "cross": # a bone stock with the bow across its front and a bolt laid on it
		g.ln([Vector2(0.06, 0.5), Vector2(0.86, 0.5)], BONE.darkened(0.15), W + 1.8)
		g.arc(0.44, 0.5, 0.34, -deg_to_rad(70.0), deg_to_rad(70.0), BONE, W + 1.0)
		g.ln([Vector2(0.56, 0.18), Vector2(0.56, 0.82)], Ink.INK, 1.4)
		g.ln([Vector2(0.34, 0.46), Vector2(0.94, 0.46)], Ink.INK, 1.2)
		g.poly([Vector2(0.99, 0.46), Vector2(0.86, 0.38), Vector2(0.86, 0.54)], IRON)
		return
	if d == "hex": # no bow: a staff whose claws hold a green glow, and a hex flying from it
		g.ln([Vector2(0.14, 0.98), Vector2(0.4, 0.34)], WOOD, W + 1.4)
		for side: float in [-1.0, 1.0]:
			g.ln([Vector2(0.4, 0.34), Vector2(0.44 + side * 0.13, 0.24 + side * 0.04), Vector2(0.48 + side * 0.08, 0.08 + side * 0.03)], BONE.darkened(0.15), W + 1.0)
		g.dot(0.46, 0.2, 0.09, HEX)
		g.poly([Vector2(0.56, 0.42), Vector2(0.78, 0.56), Vector2(0.7, 0.66)], HEX.darkened(0.25))
		g.dot(0.8, 0.66, 0.1, HEX)
		return
	var cx := 0.12
	var r := 0.66
	var lim := deg_to_rad(48.0)
	var sx := cx + r * cos(lim)
	var sy := r * sin(lim)
	g.arc(cx, 0.5, r, -lim, lim, BONE.darkened(0.15), W + 2.2)
	g.arc(cx, 0.5, r, -lim, lim, Ink.INK, 1.2)
	g.ln([Vector2(sx, 0.5 - sy), Vector2(sx, 0.5 + sy)], Ink.INK, 1.4)
	g.ln([Vector2(sx, 0.5), Vector2(0.9, 0.5)], Ink.FADED, W - 0.2)
	# a skull on the upper limb
	g.dot(sx, 0.5 - sy - 0.04, 0.09, BONE)
	g.dot(sx - 0.03, 0.5 - sy - 0.05, 0.025, Ink.INK)
	g.dot(sx + 0.03, 0.5 - sy - 0.05, 0.025, Ink.INK)
	g.poly([Vector2(0.99, 0.5), Vector2(0.84, 0.42), Vector2(0.84, 0.58)], IRON)
	if d == "wight": # a pair of grave arrows behind the bow
		for k in 2:
			g.ln([Vector2(0.03 + k * 0.06, 0.98), Vector2(0.44 + k * 0.06, 0.1)], Ink.FADED, W)
			g.poly([Vector2(0.46 + k * 0.06, 0.06), Vector2(0.32 + k * 0.06, 0.1), Vector2(0.4 + k * 0.06, 0.22)], IRON)


static func _spade(g: G) -> void:
	g.poly([Vector2(0.04, 0.98), Vector2(0.12, 0.84), Vector2(0.3, 0.74), Vector2(0.5, 0.8), Vector2(0.7, 0.74), Vector2(0.88, 0.84), Vector2(0.96, 0.98)], WOOD.lightened(0.1))
	g.ln([Vector2(0.64, 0.84), Vector2(0.3, 0.12)], Ink.FADED, W + 0.8)
	g.ln([Vector2(0.2, 0.08), Vector2(0.4, 0.16)], Ink.INK, W + 0.8)
	g.poly([Vector2(0.54, 0.62), Vector2(0.74, 0.7), Vector2(0.7, 0.9), Vector2(0.62, 0.9), Vector2(0.48, 0.74)], IRON)
	g.ln([Vector2(0.84, 0.76), Vector2(0.84, 0.46)], Ink.INK, W + 0.4) # a cross in the mound
	g.ln([Vector2(0.76, 0.54), Vector2(0.92, 0.54)], Ink.INK, W + 0.4)


# ---- the Beasts ----


static func _boar(g: G, d: String) -> void:
	if d == "horned": # great horns lowered over the head
		for side: float in [-1.0, 1.0]:
			g.tube([Vector2(0.5 + side * 0.3, 0.3), Vector2(0.5 + side * 0.44, 0.28), Vector2(0.5 + side * 0.48, 0.14), Vector2(0.5 + side * 0.44, 0.0)], 0.12, 0.02, BONE)
	if d == "thorn": # a ring of bramble spikes
		for k in 9:
			var a := PI + PI * k / 8.0
			var b := Vector2(0.5 + 0.34 * cos(a), 0.5 + 0.3 * sin(a))
			g.ln([b, b + Vector2(cos(a), sin(a)) * 0.16], Color("#4a5a2a"), W + 0.4)
		for side: float in [-1.0, 1.0]:
			g.ln([Vector2(0.5 + side * 0.4, 0.5), Vector2(0.5 + side * 0.56, 0.46)], Color("#4a5a2a"), W + 0.4)
	g.poly(
		[Vector2(0.14, 0.32), Vector2(0.3, 0.18), Vector2(0.7, 0.18), Vector2(0.86, 0.32), Vector2(0.82, 0.62), Vector2(0.68, 0.88), Vector2(0.32, 0.88), Vector2(0.18, 0.62)],
		HIDE,
	)
	g.poly([Vector2(0.3, 0.18), Vector2(0.26, 0.04), Vector2(0.42, 0.18)], HIDE) # ears
	g.poly([Vector2(0.7, 0.18), Vector2(0.74, 0.04), Vector2(0.58, 0.18)], HIDE)
	g.ell(0.5, 0.7, 0.2, 0.13, LEATHER)
	g.dot(0.43, 0.7, 0.025, Ink.INK)
	g.dot(0.57, 0.7, 0.025, Ink.INK)
	var eye := Ink.FRESH if d == "horned" else BONE
	g.dot(0.34, 0.42, 0.045, eye)
	g.dot(0.66, 0.42, 0.045, eye)
	g.ln([Vector2(0.3, 0.34), Vector2(0.4, 0.38)], Ink.INK, 1.8) # a scowl
	g.ln([Vector2(0.7, 0.34), Vector2(0.6, 0.38)], Ink.INK, 1.8)
	if d == "chief": # a team war-crest on a pole behind the head
		g.ln([Vector2(0.88, 0.98), Vector2(0.88, 0.1)], WOOD, W + 0.6)
		g.poly([Vector2(0.88, 0.1), Vector2(0.66, 0.16), Vector2(0.72, 0.3), Vector2(0.66, 0.44), Vector2(0.88, 0.42)], g.tint if g.tint != Ink.INK else Ink.FRESH)
	for side: float in [-1.0, 1.0]: # the tusks curling up
		var pts: Array = [Vector2(0.5 + side * 0.17, 0.8), Vector2(0.5 + side * 0.3, 0.94), Vector2(0.5 + side * 0.4, 0.76), Vector2(0.5 + side * 0.38, 0.56)]
		g.tube(pts, 0.1, 0.02, BONE)


static func _hound(g: G) -> void:
	g.poly([Vector2(0.08, 0.84), Vector2(0.1, 0.4), Vector2(0.2, 0.2), Vector2(0.3, 0.0), Vector2(0.4, 0.2), Vector2(0.6, 0.28), Vector2(0.94, 0.42), Vector2(0.94, 0.52), Vector2(0.62, 0.56), Vector2(0.5, 0.6)], HIDE)
	g.poly([Vector2(0.5, 0.6), Vector2(0.62, 0.56), Vector2(0.92, 0.6), Vector2(0.84, 0.74), Vector2(0.6, 0.78), Vector2(0.46, 0.8)], HIDE.darkened(0.15))
	for x: float in [0.68, 0.76, 0.84]: # fangs
		g.poly([Vector2(x - 0.03, 0.56), Vector2(x + 0.03, 0.56), Vector2(x, 0.66)], BONE)
	g.dot(0.46, 0.34, 0.04, Ink.FRESH)
	g.ln([Vector2(0.34, 0.24), Vector2(0.52, 0.32)], Ink.INK, 1.8)
	g.poly([Vector2(0.04, 0.84), Vector2(0.58, 0.84), Vector2(0.58, 0.96), Vector2(0.04, 0.96)], IRON) # a spiked collar
	for x: float in [0.12, 0.26, 0.4, 0.54]:
		g.poly([Vector2(x - 0.04, 0.84), Vector2(x + 0.04, 0.84), Vector2(x, 0.72)], IRON)


## A centaur in side view facing right.
static func _centaur(g: G, d: String) -> void:
	match d:
		"javelin":
			g.ln([Vector2(0.5, 0.46), Vector2(0.98, 0.04)], Ink.FADED, W)
			g.poly([Vector2(0.99, 0.03), Vector2(0.86, 0.04), Vector2(0.95, 0.16)], IRON)
		"lance":
			g.ln([Vector2(0.18, 0.54), Vector2(0.96, 0.24)], Ink.FADED, W + 0.8)
			g.poly([Vector2(0.98, 0.2), Vector2(0.84, 0.2), Vector2(0.9, 0.32)], IRON)
			g.poly([Vector2(0.4, 0.46), Vector2(0.62, 0.34), Vector2(0.6, 0.5)], g.tint if g.tint != Ink.INK else Ink.FRESH)
		"banner":
			g.ln([Vector2(0.24, 0.62), Vector2(0.24, 0.0)], Ink.INK, W + 0.6)
			g.poly([Vector2(0.24, 0.02), Vector2(0.58, 0.02), Vector2(0.5, 0.14), Vector2(0.58, 0.26), Vector2(0.24, 0.26)], g.tint if g.tint != Ink.INK else Ink.FRESH)
	g.poly([Vector2(0.14, 0.58), Vector2(0.3, 0.52), Vector2(0.62, 0.54), Vector2(0.7, 0.64), Vector2(0.62, 0.8), Vector2(0.2, 0.8), Vector2(0.12, 0.7)], HIDE)
	for x: float in [0.2, 0.3, 0.54, 0.64]: # legs
		g.ln([Vector2(x, 0.78), Vector2(x - 0.02, 0.98)], HIDE.darkened(0.2), W + 1.0)
	g.ln([Vector2(0.14, 0.62), Vector2(0.04, 0.76), Vector2(0.08, 0.92)], Ink.INK, W) # tail
	g.poly([Vector2(0.58, 0.64), Vector2(0.6, 0.32), Vector2(0.78, 0.32), Vector2(0.78, 0.64)], LEATHER) # torso
	g.dot(0.69, 0.22, 0.1, LEATHER)
	g.dot(0.7, 0.21, 0.02, Ink.INK)
	if d == "bow":
		g.arc(0.58, 0.4, 0.34, deg_to_rad(-62.0), deg_to_rad(62.0), Ink.FADED, W + 0.8)
		g.ln([Vector2(0.58 + 0.34 * cos(deg_to_rad(62.0)), 0.4 - 0.3), Vector2(0.58 + 0.34 * cos(deg_to_rad(62.0)), 0.4 + 0.3)], Ink.INK, 1.4)
	if d == "banner": # a gold crest
		g.poly([Vector2(0.62, 0.14), Vector2(0.7, 0.0), Vector2(0.78, 0.14)], GOLD)


static func _horn(g: G, d: String) -> void:
	g.tube([Vector2(0.1, 0.92), Vector2(0.26, 0.86), Vector2(0.46, 0.7), Vector2(0.62, 0.48), Vector2(0.72, 0.24)], 0.07, 0.3, BONE)
	g.ln([Vector2(0.04, 0.96), Vector2(0.12, 0.9)], IRON, W + 2.4)
	g.ell(0.76, 0.12, 0.15, 0.06, HIDE)
	if d == "mother": # a second, smaller horn beside the first: the mother and her young
		g.tube([Vector2(0.18, 0.98), Vector2(0.3, 0.9), Vector2(0.44, 0.8), Vector2(0.52, 0.66)], 0.05, 0.02, BONE)
		g.ell(0.9, 0.9, 0.12, 0.08, HIDE)
	for k in 3: # the blast
		g.arc(0.78, 0.2, 0.2 + 0.1 * k, deg_to_rad(-60.0), deg_to_rad(20.0), Ink.INK, W - 0.3)


static func _giant(g: G, d: String) -> void:
	g.poly([Vector2(0.04, 0.98), Vector2(0.14, 0.62), Vector2(0.36, 0.52), Vector2(0.64, 0.52), Vector2(0.86, 0.62), Vector2(0.96, 0.98)], HIDE)
	g.ell(0.5, 0.38, 0.15, 0.16, LEATHER)
	for side: float in [-1.0, 1.0]: # the great horns
		var pts: Array = [Vector2(0.5 + side * 0.13, 0.3), Vector2(0.5 + side * 0.36, 0.3), Vector2(0.5 + side * 0.44, 0.1), Vector2(0.5 + side * 0.32, 0.0)]
		g.tube(pts, 0.12, 0.02, BONE)
	g.dot(0.44, 0.36, 0.035, Ink.FRESH)
	g.dot(0.56, 0.36, 0.035, Ink.FRESH)
	g.ln([Vector2(0.42, 0.46), Vector2(0.58, 0.46)], Ink.INK, 2.0)
	g.ln([Vector2(0.5, 0.64), Vector2(0.5, 0.96)], Ink.INK, 1.6)
	if d == "seer": # a horned boulder hurled overhead
		g.ell(0.82, 0.16, 0.14, 0.13, IRON)
		for side: float in [-1.0, 1.0]:
			g.ln([Vector2(0.82 + side * 0.08, 0.1), Vector2(0.82 + side * 0.2, 0.0)], BONE, W)
		g.ln([Vector2(0.24, 0.7), Vector2(0.66, 0.28)], LEATHER, W + 0.6) # the casting arm


# ---- the Cult ----


static func _cowl(g: G, d: String) -> void:
	if d == "pyre": # a pole with a brazier, behind the hood
		g.ln([Vector2(0.86, 0.98), Vector2(0.86, 0.3)], LEATHER, W + 0.6)
		g.poly([Vector2(0.76, 0.3), Vector2(0.96, 0.3), Vector2(0.9, 0.4), Vector2(0.82, 0.4)], IRON)
		g.flame(0.86, 0.3, 0.3)
	if d == "marshal": # a pole with a torn banner, behind the hood
		g.ln([Vector2(0.86, 0.98), Vector2(0.86, 0.08)], LEATHER, W + 0.6)
		g.poly([Vector2(0.86, 0.1), Vector2(1.0, 0.16), Vector2(0.94, 0.24), Vector2(1.0, 0.32), Vector2(0.86, 0.36)], Ink.FRESH)
	g.poly([Vector2(0.5, 0.04), Vector2(0.66, 0.3), Vector2(0.8, 0.62), Vector2(0.88, 0.96), Vector2(0.12, 0.96), Vector2(0.2, 0.62), Vector2(0.34, 0.3)], ASH)
	g.ell(0.5, 0.4, 0.11, 0.14, Ink.INK)
	g.dot(0.45, 0.4, 0.028, FLAME)
	g.dot(0.55, 0.4, 0.028, FLAME)
	match d:
		"torch":
			g.ln([Vector2(0.9, 0.98), Vector2(0.9, 0.42)], WOOD, W + 1.0)
			g.flame(0.9, 0.42, 0.34)
		"scourge": # three lashes
			g.ln([Vector2(0.82, 0.96), Vector2(0.84, 0.72)], WOOD, W + 1.2)
			for k in 3:
				g.ln([Vector2(0.84, 0.72), Vector2(0.9 + k * 0.04, 0.5 - k * 0.04), Vector2(0.84 + k * 0.07, 0.3 - k * 0.04)], Ink.FRESH, W)
				g.dot(0.84 + k * 0.07, 0.3 - k * 0.04, 0.025, IRON)
		"shield":
			g.ell(0.5, 0.76, 0.26, 0.23, IRON)
			g.ell(0.5, 0.76, 0.2, 0.17, ASH.darkened(0.3))
			g.flame(0.5, 0.86, 0.22)
		"pyre":
			g.ln([Vector2(0.5, 0.04), Vector2(0.66, 0.3), Vector2(0.8, 0.62)], GOLD, W + 0.8)
			g.ln([Vector2(0.5, 0.04), Vector2(0.34, 0.3), Vector2(0.2, 0.62)], GOLD, W + 0.8)
		"marshal": # a gold circlet on the brow and a gold clasp
			g.ln([Vector2(0.36, 0.26), Vector2(0.43, 0.2), Vector2(0.5, 0.26), Vector2(0.57, 0.2), Vector2(0.64, 0.26)], GOLD, W + 0.8)
			g.dot(0.5, 0.74, 0.05, GOLD)
		"mother": # a hanging veil over the face, and a lamp
			g.poly([Vector2(0.36, 0.32), Vector2(0.64, 0.32), Vector2(0.7, 0.7), Vector2(0.5, 0.62), Vector2(0.3, 0.7)], Color("#3a3a52", 0.9))
			g.dot(0.5, 0.2, 0.04, GOLD)
		"sling": # a cord whirling a stone
			g.ln([Vector2(0.76, 0.76), Vector2(0.9, 0.44)], WOOD, W)
			g.arc(0.9, 0.28, 0.16, 0.0, TAU, Ink.FADED, W)
			g.dot(0.9, 0.12, 0.05, IRON)
		"chain": # a chain of four links across the chest
			for k in 4:
				g.arc(0.29 + k * 0.14, 0.72 + 0.05 * absf(k - 1.5), 0.085, 0.0, TAU, IRON, W + 1.0)
		"cross": # a crossbow held across the front
			g.ln([Vector2(0.12, 0.78), Vector2(0.9, 0.78)], WOOD, W + 1.6)
			g.arc(0.9, 0.78, 0.3, deg_to_rad(110.0), deg_to_rad(250.0), Ink.INK, W + 0.8)
			g.ln([Vector2(0.78, 0.58), Vector2(0.78, 0.98)], Ink.INK, 1.4)
			g.poly([Vector2(0.99, 0.78), Vector2(0.84, 0.7), Vector2(0.84, 0.86)], IRON)


static func _staff(g: G, d: String) -> void:
	g.ln([Vector2(0.5, 0.98), Vector2(0.5, 0.46)], WOOD, W + 1.6)
	match d:
		"lamp": # a lantern with its roof, glass and light
			g.arc(0.5, 0.06, 0.06, 0.0, TAU, Ink.INK, W)
			g.poly([Vector2(0.28, 0.24), Vector2(0.5, 0.1), Vector2(0.72, 0.24)], IRON)
			g.poly([Vector2(0.32, 0.24), Vector2(0.68, 0.24), Vector2(0.68, 0.56), Vector2(0.32, 0.56)], GOLD)
			g.ln([Vector2(0.5, 0.24), Vector2(0.5, 0.56)], Ink.INK, 1.4)
			g.poly([Vector2(0.26, 0.56), Vector2(0.74, 0.56), Vector2(0.7, 0.64), Vector2(0.3, 0.64)], IRON)
		"wrench": # an open jaw on an iron bar
			g.ln([Vector2(0.5, 0.96), Vector2(0.5, 0.4)], IRON, W + 5.0)
			g.poly([Vector2(0.3, 0.06), Vector2(0.42, 0.04), Vector2(0.42, 0.24), Vector2(0.58, 0.24), Vector2(0.58, 0.04), Vector2(0.7, 0.06), Vector2(0.74, 0.3), Vector2(0.6, 0.46), Vector2(0.4, 0.46), Vector2(0.26, 0.3)], IRON)
		"linstock": # a fork with a burning match
			g.ln([Vector2(0.24, 0.16), Vector2(0.36, 0.4), Vector2(0.64, 0.4), Vector2(0.76, 0.16)], IRON, W + 1.2)
			g.poly([Vector2(0.42, 0.42), Vector2(0.5, 0.1), Vector2(0.58, 0.42)], IRON)
			g.dot(0.24, 0.12, 0.1, FLAME)
			g.dot(0.24, 0.13, 0.05, GOLD)
		"candle": # a candle in a cup
			g.poly([Vector2(0.4, 0.3), Vector2(0.6, 0.3), Vector2(0.6, 0.5), Vector2(0.4, 0.5)], BONE)
			g.flame(0.5, 0.3, 0.28, GOLD, Color("#f0dc9a"))
			g.poly([Vector2(0.24, 0.5), Vector2(0.76, 0.5), Vector2(0.66, 0.6), Vector2(0.34, 0.6)], IRON)
		"grave": # a pale green flame on a bone fork
			g.ln([Vector2(0.32, 0.4), Vector2(0.36, 0.52), Vector2(0.5, 0.56), Vector2(0.64, 0.52), Vector2(0.68, 0.4)], BONE, W + 2.0)
			g.flame(0.5, 0.52, 0.5, GRAVE_GREEN, Color("#d8ecb8"))
		"rot": # a violet eye in claws
			g.ln([Vector2(0.28, 0.46), Vector2(0.3, 0.3)], BONE.darkened(0.2), W + 1.2)
			g.ln([Vector2(0.72, 0.46), Vector2(0.7, 0.3)], BONE.darkened(0.2), W + 1.2)
			g.ell(0.5, 0.28, 0.22, 0.2, Color("#cbb5dc"))
			g.dot(0.5, 0.28, 0.1, VIOLET)
			g.ln([Vector2(0.5, 0.2), Vector2(0.5, 0.36)], Ink.INK, 2.0)
			g.ln([Vector2(0.34, 0.5), Vector2(0.34, 0.62)], VIOLET, W + 0.4)
			g.ln([Vector2(0.66, 0.5), Vector2(0.66, 0.66)], VIOLET, W + 0.4)
		"prophet": # a crescent of ash round a coal
			g.arc(0.5, 0.28, 0.22, deg_to_rad(40.0), deg_to_rad(320.0), ASH, W + 2.4)
			g.flame(0.5, 0.36, 0.3, FLAME, GOLD)
		"veil": # an eye behind a hanging veil
			g.ell(0.5, 0.26, 0.24, 0.17, BONE)
			g.dot(0.5, 0.26, 0.08, Ink.FRESH)
			g.poly([Vector2(0.24, 0.28), Vector2(0.76, 0.28), Vector2(0.84, 0.62), Vector2(0.5, 0.52), Vector2(0.16, 0.62)], Color("#3a3a52", 0.9))
		"brazier": # a bowl of fire shedding embers
			g.poly([Vector2(0.24, 0.36), Vector2(0.76, 0.36), Vector2(0.66, 0.52), Vector2(0.34, 0.52)], IRON)
			g.flame(0.5, 0.36, 0.34)
			g.dot(0.22, 0.12, 0.03, FLAME)
			g.dot(0.8, 0.08, 0.03, FLAME)
			g.dot(0.7, 0.2, 0.025, GOLD)
		"ember": # a heart of embers in a cradle
			g.ln([Vector2(0.28, 0.2), Vector2(0.3, 0.46), Vector2(0.5, 0.52), Vector2(0.7, 0.46), Vector2(0.72, 0.2)], IRON, W + 1.0)
			var pts: Array = []
			for k in 20:
				var t := TAU * k / 20.0
				var hx := 16.0 * pow(sin(t), 3)
				var hy := 13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t)
				pts.append(Vector2(0.5 + hx / 70.0, 0.28 - hy / 70.0))
			g.poly(pts, FLAME)
		"fiend": # a horned imp's head
			g.dot(0.5, 0.28, 0.17, Color("#a2381c"))
			Ink.ring(g.ci, g.p(0.5, 0.28), 0.17 * g.s, Ink.INK, 1.6, g.seed)
			for side: float in [-1.0, 1.0]:
				g.ln([Vector2(0.5 + side * 0.12, 0.16), Vector2(0.5 + side * 0.26, 0.04)], BONE, W + 1.6)
			g.dot(0.44, 0.26, 0.025, GOLD)
			g.dot(0.56, 0.26, 0.025, GOLD)
			g.ln([Vector2(0.42, 0.36), Vector2(0.5, 0.4), Vector2(0.58, 0.36)], Ink.INK, 1.4)
		"binder": # an iron ring with a chain
			Ink.ring(g.ci, g.p(0.5, 0.26), 0.2 * g.s, IRON.darkened(0.2), 4.4, g.seed)
			g.dot(0.5, 0.26, 0.07, VIOLET)
			g.ln([Vector2(0.3, 0.3), Vector2(0.2, 0.5), Vector2(0.34, 0.62)], IRON, W)
			g.ln([Vector2(0.7, 0.3), Vector2(0.8, 0.5), Vector2(0.66, 0.62)], IRON, W)


static func _imp(g: G, d: String) -> void:
	if d == "ash": # a small horned head with a burning brow
		for side: float in [-1.0, 1.0]:
			g.ln([Vector2(0.5 + side * 0.2, 0.3), Vector2(0.5 + side * 0.36, 0.12), Vector2(0.5 + side * 0.3, 0.0)], BONE, W + 1.8)
		g.flame(0.5, 0.26, 0.22)
		g.poly([Vector2(0.18, 0.5), Vector2(0.3, 0.3), Vector2(0.7, 0.3), Vector2(0.82, 0.5), Vector2(0.74, 0.88), Vector2(0.26, 0.88)], Color("#a2381c"))
		g.dot(0.38, 0.5, 0.04, GOLD)
		g.dot(0.62, 0.5, 0.04, GOLD)
		g.ln([Vector2(0.32, 0.7), Vector2(0.4, 0.78), Vector2(0.5, 0.7), Vector2(0.6, 0.78), Vector2(0.68, 0.7)], Ink.INK, 1.8)
	else: # a bound horror: a vast head, many eyes, a chain at the throat
		g.poly([Vector2(0.06, 0.52), Vector2(0.2, 0.18), Vector2(0.5, 0.06), Vector2(0.8, 0.18), Vector2(0.94, 0.52), Vector2(0.82, 0.86), Vector2(0.18, 0.86)], Color("#4a2a5a"))
		for q: Vector2 in [Vector2(0.34, 0.3), Vector2(0.66, 0.3), Vector2(0.5, 0.42), Vector2(0.24, 0.5), Vector2(0.76, 0.5)]:
			g.dot(q.x, q.y, 0.06, Color("#cbb5dc"))
			g.dot(q.x, q.y, 0.025, Ink.INK)
		g.ln([Vector2(0.24, 0.68), Vector2(0.38, 0.78), Vector2(0.5, 0.68), Vector2(0.62, 0.78), Vector2(0.76, 0.68)], BONE, W + 0.6)
		for k in 4:
			Ink.ring(g.ci, g.p(0.2 + k * 0.2, 0.94), 0.06 * g.s, IRON, 2.0, g.seed)


static func _engine(g: G, d: String) -> void:
	var wood := WOOD
	match d:
		"ram": # a roofed frame on wheels, a log with an iron head under it
			g.poly([Vector2(0.1, 0.4), Vector2(0.5, 0.08), Vector2(0.9, 0.4)], wood)
			g.poly([Vector2(0.06, 0.54), Vector2(0.72, 0.54), Vector2(0.72, 0.68), Vector2(0.06, 0.68)], wood)
			g.poly([Vector2(0.72, 0.48), Vector2(0.97, 0.61), Vector2(0.72, 0.74)], IRON)
		"martyr": # the same, burning, with a powder keg
			g.flame(0.5, 0.26, 0.26)
			g.poly([Vector2(0.14, 0.52), Vector2(0.5, 0.26), Vector2(0.86, 0.52)], ASH)
			g.poly([Vector2(0.06, 0.58), Vector2(0.72, 0.58), Vector2(0.72, 0.7), Vector2(0.06, 0.7)], ASH)
			g.poly([Vector2(0.72, 0.52), Vector2(0.97, 0.64), Vector2(0.72, 0.76)], IRON)
			g.ell(0.3, 0.5, 0.1, 0.08, wood)
		"catapult": # a frame, a throwing arm and its bucket with a stone
			g.poly([Vector2(0.08, 0.7), Vector2(0.92, 0.7), Vector2(0.92, 0.8), Vector2(0.08, 0.8)], wood)
			g.poly([Vector2(0.34, 0.7), Vector2(0.5, 0.34), Vector2(0.66, 0.7)], wood.darkened(0.1))
			g.ln([Vector2(0.14, 0.76), Vector2(0.74, 0.1)], LEATHER, W + 1.8)
			g.poly([Vector2(0.62, 0.06), Vector2(0.9, 0.06), Vector2(0.84, 0.2), Vector2(0.68, 0.2)], wood)
			g.dot(0.76, 0.03, 0.06, IRON)
		"bone": # the Dead's catapult: a bone frame, a bone arm and a skull for its stone
			g.poly([Vector2(0.08, 0.7), Vector2(0.92, 0.7), Vector2(0.92, 0.8), Vector2(0.08, 0.8)], BONE.darkened(0.2))
			g.poly([Vector2(0.34, 0.7), Vector2(0.5, 0.34), Vector2(0.66, 0.7)], BONE.darkened(0.32))
			g.ln([Vector2(0.14, 0.76), Vector2(0.74, 0.1)], BONE, W + 1.8)
			g.poly([Vector2(0.62, 0.06), Vector2(0.9, 0.06), Vector2(0.84, 0.2), Vector2(0.68, 0.2)], BONE)
			g.dot(0.76, 0.04, 0.05, BONE.darkened(0.1))
			g.dot(0.745, 0.035, 0.014, Ink.INK)
			g.dot(0.775, 0.035, 0.014, Ink.INK)
		"cannon": # a bronze barrel on its carriage
			g.poly([Vector2(0.04, 0.8), Vector2(0.36, 0.46), Vector2(0.62, 0.46), Vector2(0.62, 0.62), Vector2(0.44, 0.64), Vector2(0.16, 0.86)], wood)
			g.poly([Vector2(0.2, 0.3), Vector2(0.96, 0.18), Vector2(0.98, 0.32), Vector2(0.24, 0.52)], GOLD)
			g.dot(0.17, 0.42, 0.05, GOLD)
		"ribauldequin": # the Crown's steam cart: a boiler with its chimney, the row of barrels in front
			g.poly([Vector2(0.06, 0.7), Vector2(0.94, 0.7), Vector2(0.94, 0.79), Vector2(0.06, 0.79)], wood)
			g.poly([Vector2(0.08, 0.4), Vector2(0.5, 0.4), Vector2(0.5, 0.7), Vector2(0.08, 0.7)], LEATHER)
			g.poly([Vector2(0.34, 0.1), Vector2(0.46, 0.1), Vector2(0.44, 0.4), Vector2(0.36, 0.4)], IRON.darkened(0.2))
			for y: float in [0.42, 0.51, 0.6]:
				g.ln([Vector2(0.52, y), Vector2(0.97, y - 0.03)], IRON, W + 0.6)
		"rock": # the Beasts' rock thrower: a frame and arm hurling a big horned boulder
			g.poly([Vector2(0.08, 0.7), Vector2(0.92, 0.7), Vector2(0.92, 0.8), Vector2(0.08, 0.8)], wood)
			g.poly([Vector2(0.34, 0.7), Vector2(0.5, 0.34), Vector2(0.66, 0.7)], wood.darkened(0.1))
			g.ln([Vector2(0.16, 0.76), Vector2(0.72, 0.16)], LEATHER, W + 1.8)
			g.ln([Vector2(0.68, 0.03), Vector2(0.62, 0.13)], BONE, W)
			g.ln([Vector2(0.84, 0.03), Vector2(0.9, 0.13)], BONE, W)
			g.dot(0.76, 0.1, 0.13, IRON)
	for x: float in ([0.22, 0.78] if d in ["catapult", "bone", "rock", "ribauldequin"] else [0.24, 0.56]):
		g.dot(x, 0.88, 0.09, Ink.INK)
