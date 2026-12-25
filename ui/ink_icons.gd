class_name InkIcons
extends RefCounted
## Small ink icons for the campaign map's side panel: one per kind of troop (GameData.UNITS[key].icon), plus food,
## bone (the Dead's coin, phase 8 Part 2), ladder, banner (tinted by `colour`), the phase 7 troop glyphs (crossbow, halberd, lantern, candle, roteye, ram, shovel), march and the five grounds (plain, hills, forest, marsh, river). Drawn on a CanvasItem inside a square `rect`, in the same pen as
## Ink.symbol (which hands any kind it does not know to draw()). Unit coordinates run 0..1 over the square.
## The stat panel's row symbols: heart (health), shield (armour), boots (speed), reach, clock (attack time), flame (morale),
## pierce (armour piercing), up / down (a damage bonus / malus); the damage rows use sword and bow, charge and the shapes the orders' icons.
## The battle orders (hold, follow, charge, halt, shape_<GameData.SHAPES key>, split, war_cry) sit on dark oak plates: they are
## drawn in `colour` as the pen (ORDERS).

const KINDS: Array[String] = [
	"pause", "play", "fast", "town",
	"crown",
	"sword",
	"spear",
	"bow",
	"arrows",
	"helm",
	"lance",
	"skull",
	"tusks",
	"eye",
	"crossbow",
	"halberd",
	"lantern",
	"candle",
	"roteye",
	"ram",
	"shovel",
	"food",
	"bone",
	"meat",
	"coal",
	"convert",
	"ladder",
	"banner",
	"march",
	"plain",
	"hills",
	"forest",
	"marsh",
	"river",
	"clear",
	"rain",
	"fog",
	"storm",
	"rout",
	"crumble",
	"waver",
	"hold",
	"follow",
	"charge",
	"halt",
	"shape_line",
	"shape_wall",
	"shape_loose",
	"shape_square",
	"shape_circle",
	"shape_wedge",
	"war_cry",
	"heart",
	"shield",
	"boots",
	"reach",
	"clock",
	"flame",
	"pierce",
	"up",
	"down",
	"armour",
	"trinket",
]
## The picture of each hero gear slot (Heroes.SLOTS; phase D Part 2 Task 6).
const SLOT_ICONS := { weapon = "sword", armour = "armour", helmet = "helm", shield = "shield", banner = "banner", trinket = "trinket" }
const ORDERS: Array[String] = [
	"hold",
	"follow",
	"charge",
	"halt",
	"shape_line",
	"shape_wall",
	"shape_loose",
	"shape_square",
	"shape_circle",
	"shape_wedge",
	"war_cry",
]
const GOLD := Color("#c79b3b")
const STEEL := Color("#8d8a7c")
const BONE := Color("#e6dcc0")
const MEAT := Color("#9a4436") # the Beasts' own coin: a haunch of meat (phase 8 Part 3)
const W := 2.2 # pen width at 28 px


static func has(kind: String) -> bool:
	return kind in KINDS or UnitIcons.has(kind)


## The base picture of a troop icon id ("helm_spear" -> "helm"): a promotion line shares one (UnitIcons).
static func base_of(kind: String) -> String:
	return UnitIcons.base_of(kind)


## The sign of a regiment of troop `key` in morale state `state` (0 steady, 1 wavering, 2 broken): "" while it is steady.
static func morale_sign(state: int, key: String) -> String:
	if state <= 0:
		return ""
	if state == 1:
		return "waver"
	return "crumble" if GameData.UNITS.get(key, { }).get("breaks", "") == "crumble" else "rout"


## Draws `kind` inside `rect`. `colour` tints the banner, and is the pen of the order icons (ORDERS).
static func draw(ci: CanvasItem, rect: Rect2, kind: String, colour := Ink.INK, seed := 5) -> void:
	if UnitIcons.has(kind): # the troop icons "<base>_<detail>"
		UnitIcons.draw(ci, rect, kind, colour, seed)
		return
	var s := minf(rect.size.x, rect.size.y)
	var o := rect.get_center() - Vector2(s, s) / 2.0
	var p := func(x: float, y: float) -> Vector2:
		return o + Vector2(x, y) * s
	var ln := func(pts: Array, col := Ink.INK, w := W) -> void:
		var v := PackedVector2Array()
		for q: Vector2 in pts:
			v.append(q)
		Ink.line(ci, v, w, col, seed, 0.35)
	var poly := func(pts: Array, fill: Color) -> void:
		var v := PackedVector2Array()
		for q: Vector2 in pts:
			v.append(q)
		ci.draw_colored_polygon(v, fill)
		Ink.outline(ci, v, 1.8, Ink.INK, seed)
	var pen := colour
	var dot := func(x: float, y: float, r: float) -> void:
		ci.draw_circle(p.call(x, y), r * s, pen, true, -1.0, true)
	match kind:
		"rout": # a torn white flag: the regiment runs
			ln.call([p.call(0.16, 0.04), p.call(0.16, 0.98)], Ink.INK, W + 2.0)
			var cloth := [
				p.call(0.16, 0.08), p.call(0.5, 0.13), p.call(0.93, 0.06), p.call(0.8, 0.19), p.call(0.95, 0.28), p.call(0.74, 0.35),
				p.call(0.9, 0.47), p.call(0.7, 0.5), p.call(0.76, 0.66), p.call(0.55, 0.52), p.call(0.47, 0.67), p.call(0.36, 0.55), p.call(0.16, 0.62),
			]
			poly.call(cloth, Color.WHITE)
			poly.call([p.call(0.36, 0.22), p.call(0.53, 0.27), p.call(0.42, 0.4)], Ink.INK) # a hole
		"crumble": # cracks across the whole picture: the Dead fall apart where they stand
			for crack: Array in [
				[p.call(0.42, 0.0), p.call(0.54, 0.2), p.call(0.4, 0.36), p.call(0.6, 0.58), p.call(0.46, 0.74), p.call(0.56, 1.0)],
				[p.call(0.4, 0.36), p.call(0.2, 0.42), p.call(0.0, 0.32)],
				[p.call(0.6, 0.58), p.call(0.8, 0.52), p.call(1.0, 0.68)],
			]:
				ln.call(crack, Color.WHITE, W + 5.0)
				ln.call(crack, Ink.INK, W + 1.5)
		"waver": # an exclamation mark in an amber triangle
			poly.call([p.call(0.5, 0.02), p.call(0.98, 0.9), p.call(0.02, 0.9)], Color("#f2a51f"))
			ln.call([p.call(0.5, 0.32), p.call(0.5, 0.6)], Ink.INK, W + 2.5)
			ci.draw_circle(p.call(0.5, 0.75), 0.06 * s, Ink.INK, true, -1.0, true)
		"hold": # an arrow down onto a cross on the ground: stand there
			ln.call([p.call(0.1, 0.9), p.call(0.9, 0.9)], pen, W)
			ln.call([p.call(0.5, 0.08), p.call(0.5, 0.56)], pen, W + 1.0)
			ln.call([p.call(0.32, 0.4), p.call(0.5, 0.6), p.call(0.68, 0.4)], pen, W + 1.0)
			ln.call([p.call(0.38, 0.7), p.call(0.62, 0.84)], pen, W)
			ln.call([p.call(0.62, 0.7), p.call(0.38, 0.84)], pen, W)
		"follow": # the Captain (a ring) with two chevrons behind him
			Ink.ring(ci, p.call(0.5, 0.18), 0.12 * s, pen, W, seed)
			for y in [0.5, 0.78]:
				ln.call(
					[p.call(0.2, y + 0.14), p.call(0.5, y - 0.08), p.call(0.8, y + 0.14)],
					pen,
					W + 1.0,
				)
		"charge": # a thick arrow with speed lines
			ln.call([p.call(0.3, 0.5), p.call(0.82, 0.5)], pen, W + 2.0)
			ln.call([p.call(0.6, 0.26), p.call(0.88, 0.5), p.call(0.6, 0.74)], pen, W + 2.0)
			for y in [0.3, 0.5, 0.7]:
				ln.call([p.call(0.06, y), p.call(0.22, y)], pen, W)
		"halt": # a raised hand's flat stop: a ring with a bar across
			Ink.ring(ci, p.call(0.5, 0.5), 0.38 * s, pen, W + 0.6, seed)
			ln.call([p.call(0.28, 0.5), p.call(0.72, 0.5)], pen, W + 2.0)
		"shape_line": # two even ranks
			for y in [0.38, 0.62]:
				for x in [0.14, 0.32, 0.5, 0.68, 0.86]:
					dot.call(x, y, 0.065)
		"shape_wall": # shields edge to edge, a second rank close behind
			for x in [0.14, 0.32, 0.5, 0.68, 0.86]:
				ci.draw_rect(Rect2(p.call(x - 0.085, 0.3), Vector2(0.17, 0.26) * s), pen)
				dot.call(x, 0.7, 0.06)
		"shape_loose": # few men, far apart, staggered
			for q: Vector2 in [
				Vector2(0.14, 0.26),
				Vector2(0.5, 0.26),
				Vector2(0.86, 0.26),
				Vector2(0.32, 0.74),
				Vector2(0.68, 0.74),
			]:
				dot.call(q.x, q.y, 0.065)
		"shape_square": # men on the four sides of an empty square
			for q: Vector2 in [
				Vector2(0.16, 0.16),
				Vector2(0.5, 0.16),
				Vector2(0.84, 0.16),
				Vector2(0.84, 0.5),
				Vector2(0.84, 0.84),
				Vector2(0.5, 0.84),
				Vector2(0.16, 0.84),
				Vector2(0.16, 0.5),
			]:
				dot.call(q.x, q.y, 0.065)
		"shape_circle": # men round an empty ring
			for k in 8:
				var q := Vector2(0.5, 0.5) + Vector2.from_angle(k * TAU / 8.0) * 0.36
				dot.call(q.x, q.y, 0.065)
		"shape_wedge": # one man at the point, each rank behind one wider
			for r in 4:
				for j in r + 1:
					dot.call(0.5 + (j - r / 2.0) * 0.24, 0.16 + r * 0.22, 0.065)
		"war_cry": # a horn with its blast
			poly.call([p.call(0.08, 0.62), p.call(0.46, 0.4), p.call(0.46, 0.84)], pen)
			for k in 3:
				ci.draw_arc(p.call(0.46, 0.62), (0.16 + 0.15 * k) * s, -0.9, 0.9, 10, pen, W, true)
		"heart":
			var pts: Array = []
			for k in 24:
				var t := TAU * k / 24.0
				var hx := 16.0 * pow(sin(t), 3)
				var hy := 13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t)
				pts.append(p.call(0.5 + hx / 36.0, 0.46 - hy / 36.0))
			poly.call(pts, Ink.BLOOD)
		"shield":
			var sh: Array = [p.call(0.14, 0.1), p.call(0.86, 0.1), p.call(0.86, 0.5), p.call(0.5, 0.94), p.call(0.14, 0.5)]
			poly.call(sh, STEEL)
			ln.call([p.call(0.5, 0.16), p.call(0.5, 0.84)], Ink.INK, 1.6)
			ln.call([p.call(0.2, 0.4), p.call(0.8, 0.4)], Ink.INK, 1.6)
		"boots":
			poly.call(
				[p.call(0.28, 0.08), p.call(0.6, 0.08), p.call(0.6, 0.5), p.call(0.92, 0.68), p.call(0.92, 0.92), p.call(0.28, 0.92)],
				Ink.FADED,
			)
			ln.call([p.call(0.28, 0.76), p.call(0.92, 0.76)], Ink.INK, 1.6)
		"reach":
			ln.call([p.call(0.12, 0.5), p.call(0.88, 0.5)], Ink.INK, W + 0.4)
			for x in [0.1, 0.9]:
				ln.call([p.call(x, 0.28), p.call(x, 0.72)], Ink.INK, W + 0.4)
			ln.call([p.call(0.3, 0.34), p.call(0.12, 0.5), p.call(0.3, 0.66)], Ink.INK, W)
			ln.call([p.call(0.7, 0.34), p.call(0.88, 0.5), p.call(0.7, 0.66)], Ink.INK, W)
		"clock":
			Ink.ring(ci, p.call(0.5, 0.5), 0.4 * s, Ink.INK, W, seed)
			ln.call([p.call(0.5, 0.5), p.call(0.5, 0.22)], Ink.INK, W + 0.4)
			ln.call([p.call(0.5, 0.5), p.call(0.7, 0.6)], Ink.INK, W + 0.4)
		"flame":
			poly.call(
				[p.call(0.5, 0.04), p.call(0.74, 0.38), p.call(0.84, 0.64), p.call(0.7, 0.9), p.call(0.3, 0.9), p.call(0.16, 0.64), p.call(0.3, 0.46), p.call(0.4, 0.56)],
				Ink.BLOOD,
			)
			poly.call([p.call(0.5, 0.5), p.call(0.62, 0.72), p.call(0.5, 0.88), p.call(0.38, 0.72)], GOLD)
		"pierce": # a head going through a plate
			ci.draw_rect(Rect2(p.call(0.58, 0.14), Vector2(0.14, 0.72) * s), STEEL)
			ln.call([p.call(0.06, 0.5), p.call(0.7, 0.5)], Ink.INK, W + 0.4)
			poly.call([p.call(0.96, 0.5), p.call(0.66, 0.32), p.call(0.66, 0.68)], Ink.INK)
		"up", "down":
			var dir := -1.0 if kind == "up" else 1.0
			var col := Color("#3a5a1e") if kind == "up" else Ink.BLOOD
			ln.call([p.call(0.5, 0.5 - dir * 0.36), p.call(0.5, 0.5 + dir * 0.3)], col, W + 1.6)
			ln.call([p.call(0.24, 0.5 + dir * 0.04), p.call(0.5, 0.5 + dir * 0.34), p.call(0.76, 0.5 + dir * 0.04)], col, W + 1.6)
		"armour": # a breastplate: a body shape with a centre ridge and two straps
			poly.call(
				[p.call(0.3, 0.08), p.call(0.7, 0.08), p.call(0.92, 0.26), p.call(0.8, 0.46), p.call(0.74, 0.92), p.call(0.26, 0.92), p.call(0.2, 0.46), p.call(0.08, 0.26)],
				STEEL,
			)
			ln.call([p.call(0.5, 0.14), p.call(0.5, 0.86)], Ink.INK, 1.6)
			ln.call([p.call(0.24, 0.5), p.call(0.76, 0.5)], Ink.INK, 1.6)
		"trinket": # a ring with a gem
			Ink.ring(ci, p.call(0.5, 0.62), 0.26 * s, GOLD, W + 0.6, seed)
			poly.call([p.call(0.5, 0.06), p.call(0.64, 0.24), p.call(0.5, 0.38), p.call(0.36, 0.24)], Ink.BLOOD)
		"crown":
			poly.call(
				[
					p.call(0.12, 0.8),
					p.call(0.1, 0.3),
					p.call(0.32, 0.55),
					p.call(0.5, 0.18),
					p.call(0.68, 0.55),
					p.call(0.9, 0.3),
					p.call(0.88, 0.8),
				],
				GOLD,
			)
			ln.call([p.call(0.12, 0.88), p.call(0.88, 0.88)])
		"sword":
			poly.call(
				[
					p.call(0.5, 0.04),
					p.call(0.6, 0.2),
					p.call(0.6, 0.7),
					p.call(0.4, 0.7),
					p.call(0.4, 0.2),
				],
				STEEL,
			)
			ln.call([p.call(0.22, 0.72), p.call(0.78, 0.72)], Ink.INK, W + 0.8)
			ln.call([p.call(0.5, 0.74), p.call(0.5, 0.94)], Ink.BLOOD, W + 1.0)
		"spear":
			ln.call([p.call(0.14, 0.94), p.call(0.72, 0.3)], Ink.FADED, W + 0.6)
			poly.call([p.call(0.9, 0.06), p.call(0.62, 0.22), p.call(0.78, 0.38)], STEEL)
		"bow":
			ci.draw_arc(
				p.call(0.78, 0.5),
				0.5 * s,
				deg_to_rad(125.0),
				deg_to_rad(235.0),
				14,
				Ink.FADED,
				W + 0.8,
				true,
			)
			ln.call([p.call(0.46, 0.14), p.call(0.46, 0.86)], Ink.INK, 1.4)
			ln.call([p.call(0.46, 0.5), p.call(0.92, 0.5)])
			poly.call([p.call(0.96, 0.5), p.call(0.8, 0.42), p.call(0.8, 0.58)], STEEL)
		"arrows":
			for k in 3:
				var dx := (k - 1) * 0.26
				var top: Vector2 = p.call(0.5 + dx * 1.1, 0.12)
				var foot: Vector2 = p.call(0.5 - dx * 0.5, 0.94)
				ln.call([foot, top], Ink.FADED, W)
				poly.call(
					[
						top + Vector2(0, -0.06 * s),
						top + Vector2(-0.09 * s, 0.12 * s),
						top + Vector2(0.09 * s, 0.12 * s),
					],
					STEEL,
				)
				ln.call([foot, foot + Vector2(-0.08 * s, -0.12 * s)], Ink.INK, 1.5)
				ln.call([foot, foot + Vector2(0.08 * s, -0.12 * s)], Ink.INK, 1.5)
		"helm":
			var dome: Array = []
			for k in 9:
				var a := PI + PI * k / 8.0
				dome.append(p.call(0.5 + 0.38 * cos(a), 0.5 + 0.4 * sin(a)))
			dome.append(p.call(0.88, 0.9))
			dome.append(p.call(0.12, 0.9))
			poly.call(dome, STEEL)
			ln.call([p.call(0.14, 0.58), p.call(0.86, 0.58)], Ink.INK, W + 0.6)
			ln.call([p.call(0.5, 0.58), p.call(0.5, 0.9)])
		"lance":
			ln.call([p.call(0.1, 0.94), p.call(0.82, 0.16)], Ink.FADED, W + 0.6)
			poly.call(
				[p.call(0.8, 0.2), p.call(0.96, 0.34), p.call(0.62, 0.4)],
				colour if colour != Ink.INK else Ink.FRESH,
			)
			poly.call([p.call(0.92, 0.06), p.call(0.78, 0.14), p.call(0.86, 0.22)], STEEL)
		"skull":
			ci.draw_circle(p.call(0.5, 0.42), 0.34 * s, BONE, true, -1.0, true)
			Ink.ring(ci, p.call(0.5, 0.42), 0.34 * s, Ink.INK, 1.8, seed)
			poly.call(
				[p.call(0.3, 0.62), p.call(0.7, 0.62), p.call(0.66, 0.92), p.call(0.34, 0.92)],
				BONE,
			)
			ci.draw_circle(p.call(0.37, 0.42), 0.09 * s, Ink.INK, true, -1.0, true)
			ci.draw_circle(p.call(0.63, 0.42), 0.09 * s, Ink.INK, true, -1.0, true)
			ln.call([p.call(0.5, 0.52), p.call(0.5, 0.6)], Ink.INK, 1.6)
			ln.call([p.call(0.42, 0.78), p.call(0.42, 0.9)], Ink.INK, 1.4)
			ln.call([p.call(0.58, 0.78), p.call(0.58, 0.9)], Ink.INK, 1.4)
		"tusks":
			ln.call(
				[p.call(0.14, 0.1), p.call(0.2, 0.5), p.call(0.4, 0.78), p.call(0.66, 0.9)],
				BONE.darkened(0.1),
				W + 2.4,
			)
			ln.call(
				[p.call(0.86, 0.1), p.call(0.8, 0.5), p.call(0.6, 0.78), p.call(0.34, 0.9)],
				BONE.darkened(0.1),
				W + 2.4,
			)
			ln.call(
				[p.call(0.14, 0.1), p.call(0.2, 0.5), p.call(0.4, 0.78), p.call(0.66, 0.9)],
				Ink.INK,
				1.2,
			)
			ln.call(
				[p.call(0.86, 0.1), p.call(0.8, 0.5), p.call(0.6, 0.78), p.call(0.34, 0.9)],
				Ink.INK,
				1.2,
			)
		"eye":
			var lens: Array = []
			for k in 9:
				var t := k / 8.0
				lens.append(p.call(0.06 + 0.88 * t, 0.5 - 0.3 * sin(PI * t)))
			for k in range(7, 0, -1):
				var t := k / 8.0
				lens.append(p.call(0.06 + 0.88 * t, 0.5 + 0.3 * sin(PI * t)))
			poly.call(lens, BONE)
			ci.draw_circle(p.call(0.5, 0.5), 0.15 * s, Ink.BLOOD, true, -1.0, true)
			ci.draw_circle(p.call(0.5, 0.5), 0.06 * s, Ink.INK, true, -1.0, true)
		"crossbow": # a stock with the bow across its front and a bolt laid on it
			ln.call([p.call(0.06, 0.5), p.call(0.82, 0.5)], Ink.FADED, W + 1.4)
			ln.call([p.call(0.5, 0.1), p.call(0.76, 0.3), p.call(0.76, 0.7), p.call(0.5, 0.9)], Ink.INK, W + 0.6)
			ln.call([p.call(0.5, 0.1), p.call(0.5, 0.9)], Ink.INK, 1.4)
			poly.call([p.call(0.98, 0.5), p.call(0.8, 0.4), p.call(0.8, 0.6)], STEEL)
		"halberd": # a long shaft with an axe blade and a spike
			ln.call([p.call(0.14, 0.96), p.call(0.66, 0.2)], Ink.FADED, W + 0.6)
			poly.call([p.call(0.6, 0.16), p.call(0.96, 0.2), p.call(0.9, 0.52), p.call(0.64, 0.36)], STEEL)
			poly.call([p.call(0.66, 0.2), p.call(0.56, 0.02), p.call(0.5, 0.2)], STEEL)
		"lantern": # a ring handle, a glass case and its light
			ci.draw_arc(p.call(0.5, 0.3), 0.18 * s, PI, TAU, 10, Ink.INK, W, true)
			poly.call([p.call(0.28, 0.3), p.call(0.72, 0.3), p.call(0.78, 0.84), p.call(0.22, 0.84)], STEEL)
			poly.call([p.call(0.5, 0.4), p.call(0.62, 0.6), p.call(0.5, 0.78), p.call(0.38, 0.6)], GOLD)
			ln.call([p.call(0.2, 0.9), p.call(0.8, 0.9)], Ink.INK, W + 0.6)
		"candle": # a stub of wax with its flame
			poly.call([p.call(0.34, 0.42), p.call(0.66, 0.42), p.call(0.66, 0.92), p.call(0.34, 0.92)], BONE)
			ln.call([p.call(0.5, 0.42), p.call(0.5, 0.34)], Ink.INK, 1.6)
			poly.call([p.call(0.5, 0.04), p.call(0.62, 0.2), p.call(0.5, 0.36), p.call(0.38, 0.2)], GOLD)
			ln.call([p.call(0.42, 0.52), p.call(0.42, 0.66)], Ink.FADED, 1.4)
		"roteye": # an eye with a slit pupil and rot dripping from it
			var lens: Array = []
			for k in 9:
				var t := k / 8.0
				lens.append(p.call(0.06 + 0.88 * t, 0.36 - 0.26 * sin(PI * t)))
			for k in range(7, 0, -1):
				var t := k / 8.0
				lens.append(p.call(0.06 + 0.88 * t, 0.36 + 0.26 * sin(PI * t)))
			poly.call(lens, Color("#cbb5dc"))
			ci.draw_circle(p.call(0.5, 0.36), 0.13 * s, Color("#6a2a8a"), true, -1.0, true)
			ln.call([p.call(0.5, 0.26), p.call(0.5, 0.46)], Ink.INK, 2.0)
			for x in [0.3, 0.5, 0.7]:
				ln.call([p.call(x, 0.66), p.call(x, 0.76 + 0.1 * absf(x - 0.5) * 2.0 + 0.1)], Color("#6a2a8a"), W + 0.6)
				ci.draw_circle(p.call(x, 0.9), 0.05 * s, Color("#6a2a8a"), true, -1.0, true)
		"ram": # a roofed frame on wheels, a log with an iron head under it
			var wood := Color("#6a4a2a")
			poly.call([p.call(0.1, 0.4), p.call(0.5, 0.08), p.call(0.9, 0.4)], wood)
			poly.call([p.call(0.06, 0.54), p.call(0.72, 0.54), p.call(0.72, 0.68), p.call(0.06, 0.68)], wood)
			poly.call([p.call(0.72, 0.48), p.call(0.97, 0.61), p.call(0.72, 0.74)], STEEL)
			for x in [0.24, 0.56]:
				ci.draw_circle(p.call(x, 0.86), 0.09 * s, Ink.INK, true, -1.0, true)
		"shovel": # a spade with a grip
			ln.call([p.call(0.5, 0.1), p.call(0.5, 0.6)], Ink.FADED, W + 0.8)
			ln.call([p.call(0.36, 0.1), p.call(0.64, 0.1)], Ink.INK, W + 0.8)
			poly.call([p.call(0.3, 0.58), p.call(0.7, 0.58), p.call(0.64, 0.9), p.call(0.5, 0.98), p.call(0.36, 0.9)], STEEL)
		"food":
			ln.call([p.call(0.5, 0.96), p.call(0.5, 0.2)], Ink.FADED, W)
			for k in 4:
				var y := 0.28 + k * 0.17
				for side in [-1.0, 1.0]:
					poly.call(
						[
							p.call(0.5, y + 0.1),
							p.call(0.5 + side * 0.3, y - 0.06),
							p.call(0.5 + side * 0.12, y + 0.0),
						],
						GOLD,
					)
			ci.draw_circle(p.call(0.5, 0.1), 0.07 * s, GOLD, true, -1.0, true)
		"bone": # a bone: a shaft with a knob at each end (the Dead's coin, phase 8 Part 2)
			var a: Vector2 = p.call(0.22, 0.78)
			var b: Vector2 = p.call(0.78, 0.22)
			var dir := (b - a).normalized()
			var across := Vector2(-dir.y, dir.x)
			poly.call([a + across * 0.075 * s, b + across * 0.075 * s, b - across * 0.075 * s, a - across * 0.075 * s], BONE)
			for e: Vector2 in [a, b]:
				for side: float in [-1.0, 1.0]:
					var knob: Vector2 = e + across * 0.13 * s * side
					ci.draw_circle(knob, 0.12 * s, BONE, true, -1.0, true)
					Ink.ring(ci, knob, 0.12 * s, Ink.INK, 1.8, seed)
		"coal": # two black lumps and a third on top, one edge glowing
			for q: Array in [[0.3, 0.68, 0.2], [0.68, 0.7, 0.19], [0.5, 0.4, 0.2]]:
				var r: float = q[2]
				poly.call([p.call(q[0] - r, q[1] + r * 0.3), p.call(q[0] - r * 0.5, q[1] - r * 0.9), p.call(q[0] + r * 0.6, q[1] - r * 0.8), p.call(q[0] + r, q[1] + r * 0.2), p.call(q[0] + r * 0.4, q[1] + r * 0.9), p.call(q[0] - r * 0.6, q[1] + r * 0.9)], Color("#3a3632"))
			ci.draw_line(p.call(0.42, 0.5), p.call(0.6, 0.5), Color("#c4501c"), 2.4, true)
		"meat": # a haunch of meat on the bone (the Beasts' own coin, phase 8 Part 3)
			poly.call(
				[
					p.call(0.36, 0.26),
					p.call(0.66, 0.26),
					p.call(0.84, 0.46),
					p.call(0.80, 0.70),
					p.call(0.54, 0.84),
					p.call(0.34, 0.70),
					p.call(0.30, 0.44),
				],
				MEAT,
			)
			ln.call([p.call(0.32, 0.30), p.call(0.62, 0.28), p.call(0.80, 0.46)], Ink.INK, 1.6)
			ln.call([p.call(0.34, 0.68), p.call(0.10, 0.92)], BONE, W + 1.6) # the bone the haunch hangs on
			ci.draw_circle(p.call(0.08, 0.94), 0.09 * s, BONE, true, -1.0, true)
		"convert": # a hooded figure under a small flame (the Cult's converts, phase 8 Part 4)
			poly.call([p.call(0.5, 0.3), p.call(0.72, 0.56), p.call(0.82, 0.94), p.call(0.18, 0.94), p.call(0.28, 0.56)], Color("#6a4a5a"))
			ci.draw_circle(p.call(0.5, 0.5), 0.1 * s, Ink.INK, true, -1.0, true)
			poly.call([p.call(0.5, 0.02), p.call(0.6, 0.16), p.call(0.5, 0.3), p.call(0.4, 0.16)], GOLD)
		"pause": # the clock's buttons (TopBar)
			for x in [0.2, 0.58]:
				ci.draw_colored_polygon(PackedVector2Array([p.call(x, 0.16), p.call(x + 0.22, 0.16), p.call(x + 0.22, 0.84), p.call(x, 0.84)]), colour)
		"town": # a wall between two towers
			var wall := PackedVector2Array()
			for q: Array in [[0.06, 0.9], [0.06, 0.2], [0.32, 0.2], [0.32, 0.45], [0.68, 0.45], [0.68, 0.2], [0.94, 0.2], [0.94, 0.9], [0.62, 0.9], [0.62, 0.66], [0.38, 0.66], [0.38, 0.9]]:
				wall.append(p.call(q[0], q[1]))
			ci.draw_colored_polygon(wall, colour)
		"play":
			ci.draw_colored_polygon(PackedVector2Array([p.call(0.26, 0.14), p.call(0.86, 0.5), p.call(0.26, 0.86)]), colour)
		"fast":
			for x in [0.08, 0.5]:
				ci.draw_colored_polygon(PackedVector2Array([p.call(x, 0.18), p.call(x + 0.42, 0.5), p.call(x, 0.82)]), colour)
		"ladder":
			ln.call([p.call(0.28, 0.96), p.call(0.4, 0.04)], Ink.FADED, W + 0.8)
			ln.call([p.call(0.72, 0.96), p.call(0.6, 0.04)], Ink.FADED, W + 0.8)
			for k in 5:
				var y := 0.84 - k * 0.18
				var lean := 0.12 * (0.96 - y) / 0.92 # the rails lean in towards the top
				ln.call([p.call(0.28 + lean, y), p.call(0.72 - lean, y)], Ink.INK, 1.8)
		"banner":
			ln.call([p.call(0.2, 0.96), p.call(0.2, 0.06)], Ink.INK, W + 0.6)
			poly.call(
				[
					p.call(0.2, 0.1),
					p.call(0.92, 0.1),
					p.call(0.78, 0.34),
					p.call(0.92, 0.58),
					p.call(0.2, 0.58),
				],
				colour,
			)
		"march":
			ln.call([p.call(0.08, 0.5), p.call(0.72, 0.5)], Ink.INK, W + 0.6)
			poly.call([p.call(0.96, 0.5), p.call(0.66, 0.26), p.call(0.66, 0.74)], Ink.INK)
		"plain": # a flat horizon with grass tufts
			ln.call([p.call(0.04, 0.68), p.call(0.96, 0.68)], Ink.INK, W)
			for x in [0.24, 0.52, 0.8]:
				ln.call([p.call(x, 0.68), p.call(x - 0.07, 0.46)], Ink.INK, 1.8)
				ln.call([p.call(x, 0.68), p.call(x, 0.4)], Ink.INK, 1.8)
				ln.call([p.call(x, 0.68), p.call(x + 0.07, 0.46)], Ink.INK, 1.8)
		"hills": # two humps with hatching
			var hump := func(cx: float, w: float, h: float) -> void:
				var pts: Array = []
				for k in 9:
					var t := k / 8.0
					pts.append(p.call(cx - w + 2.0 * w * t, 0.82 - h * sin(PI * t)))
				poly.call(pts, Color(Ink.PAPER_DARK.darkened(0.12), 0.9))
			hump.call(0.3, 0.3, 0.42)
			hump.call(0.68, 0.3, 0.3)
			ln.call([p.call(0.36, 0.62), p.call(0.3, 0.72)], Ink.FADED, 1.6)
			ln.call([p.call(0.74, 0.66), p.call(0.68, 0.74)], Ink.FADED, 1.6)
		"forest": # a dark pine
			poly.call(
				[
					p.call(0.5, 0.06),
					p.call(0.8, 0.4),
					p.call(0.64, 0.4),
					p.call(0.88, 0.72),
					p.call(0.12, 0.72),
					p.call(0.36, 0.4),
					p.call(0.2, 0.4),
				],
				Color("#2b2a1a", 0.85),
			)
			ln.call([p.call(0.5, 0.72), p.call(0.5, 0.94)], Ink.INK, W + 0.6)
		"clear": # the weather sun: a disc with short rays
			Ink.ring(ci, p.call(0.5, 0.5), 0.2 * s, Ink.INK, W, seed)
			for k in 8:
				var d := Vector2.from_angle(k * TAU / 8.0)
				ln.call([p.call(0.5, 0.5) + d * 0.32 * s - o, p.call(0.5, 0.5) + d * 0.44 * s - o], Ink.INK, W)
		"rain", "storm": # a cloud with falling strokes; the storm's cloud carries a bolt
			var cloud := [p.call(0.12, 0.5), p.call(0.2, 0.28), p.call(0.4, 0.2), p.call(0.55, 0.3), p.call(0.72, 0.24), p.call(0.88, 0.5), p.call(0.12, 0.5)]
			ln.call(cloud, Ink.INK, W)
			if kind == "rain":
				for x in [0.28, 0.5, 0.72]:
					ln.call([p.call(x, 0.62), p.call(x - 0.07, 0.86)], Ink.FADED, W)
			else:
				ln.call([p.call(0.56, 0.54), p.call(0.4, 0.74), p.call(0.54, 0.74), p.call(0.42, 0.96)], Ink.INK, W + 0.6)
				ln.call([p.call(0.74, 0.62), p.call(0.68, 0.82)], Ink.FADED, W)
		"fog": # three wavering banks
			for y in [0.3, 0.5, 0.7]:
				ln.call([p.call(0.1, y), p.call(0.3, y - 0.05), p.call(0.5, y + 0.05), p.call(0.7, y - 0.05), p.call(0.9, y)], Ink.INK, W)
		"river": # two wavering banks with a ripple between
			for x in [0.3, 0.7]:
				ln.call(
					[
						p.call(x + 0.08, 0.06),
						p.call(x - 0.08, 0.34),
						p.call(x + 0.08, 0.64),
						p.call(x - 0.04, 0.94),
					],
					Ink.INK,
					W,
				)
			ln.call([p.call(0.42, 0.3), p.call(0.58, 0.3)], Ink.FADED, 1.6)
			ln.call([p.call(0.44, 0.62), p.call(0.56, 0.62)], Ink.FADED, 1.6)
		"marsh": # reeds standing in water
			ln.call([p.call(0.06, 0.78), p.call(0.94, 0.78)], Ink.FADED, W)
			ln.call([p.call(0.2, 0.9), p.call(0.8, 0.9)], Ink.FADED, 1.6)
			for x in [0.3, 0.5, 0.7]:
				ln.call([p.call(x, 0.78), p.call(x + (x - 0.5) * 0.4, 0.2)], Ink.INK, 1.8)
				poly.call(
					[
						p.call(x + (x - 0.5) * 0.4 - 0.04, 0.3),
						p.call(x + (x - 0.5) * 0.4 + 0.04, 0.3),
						p.call(x + (x - 0.5) * 0.4, 0.12),
					],
					Ink.INK,
				)
