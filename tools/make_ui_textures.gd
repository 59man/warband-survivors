extends SceneTree
## Writes the 9-slice UI textures into assets/ui/: panel.png (stained parchment inside a riveted iron frame) and
## iron_<state>.png (button plates). Deterministic (fixed noise seeds), so a rerun gives the same files.
## godot --headless --path . -s tools/make_ui_textures.gd   (then: godot --headless --path . --import)

const OUT := "res://assets/ui/"
const PANEL_SIZE := 192
const FRAME := 14 # iron frame thickness
const BURN := 22 # darkened paper edge inside the frame
const PLATE := Vector2i(96, 56)
const PLATES := { # state: [brightness, edge colour]
	"normal": [1.0, Color("#6a655b")],
	"hover": [1.35, Color("#9a9382")],
	"pressed": [0.7, Color("#8a2418")],
	"disabled": [0.65, Color("#3b3a37")],
}


func _initialize() -> void:
	_panel()
	for state: String in PLATES:
		_plate(state, PLATES[state][0], PLATES[state][1])
	quit()


func _noise(seed_: int, freq: float, octaves := 4) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = seed_
	n.frequency = freq
	n.fractal_octaves = octaves
	return n


func _panel() -> void:
	var s := PANEL_SIZE
	var img := Image.create_empty(s, s, false, Image.FORMAT_RGBA8)
	var stain := _noise(11, 0.018)
	var tide := _noise(23, 0.03, 2)
	var grain := _noise(5, 0.9, 1)
	var iron := _noise(9, 0.35, 3)
	var paper := Color("#cdb88a")
	for y in s:
		for x in s:
			var d := mini(mini(x, y), mini(s - 1 - x, s - 1 - y)) # distance to the nearest edge
			var c: Color
			if d < FRAME:
				var k := float(d) / FRAME # 0 outside .. 1 inside
				var v := 0.16 + 0.07 * iron.get_noise_2d(x, y) + 0.10 * maxf(1.0 - absf(k - 0.15) * 4.0, 0.0) - 0.06 * k
				c = Color(v, v * 0.97, v * 0.92)
			else:
				var t := 1.0 + 0.16 * stain.get_noise_2d(x, y) + 0.04 * grain.get_noise_2d(x, y)
				var ring := tide.get_noise_2d(x, y)
				t -= 0.06 * smoothstep(0.0, 0.05, 0.07 - absf(ring - 0.15)) # a tide line of an old water stain
				var burn := 1.0 - clampf(float(d - FRAME) / BURN, 0.0, 1.0)
				t *= 1.0 - 0.38 * burn * burn
				c = Color(paper.r * t, paper.g * t * 0.98, paper.b * t * 0.93)
			img.set_pixel(x, y, c)
	for p in [Vector2(7, 7), Vector2(s - 8, 7), Vector2(7, s - 8), Vector2(s - 8, s - 8)]:
		_rivet(img, p)
	img.save_png(OUT + "panel.png")


func _rivet(img: Image, centre: Vector2) -> void:
	for y in range(int(centre.y) - 4, int(centre.y) + 5):
		for x in range(int(centre.x) - 4, int(centre.x) + 5):
			var d := Vector2(x, y).distance_to(centre)
			if d <= 3.6:
				var lit := 0.30 + 0.22 * (1.0 - (Vector2(x, y) - centre + Vector2(1.2, 1.2)).length() / 4.0)
				img.set_pixel(x, y, Color(lit, lit * 0.97, lit * 0.9))
			elif d <= 4.5:
				img.set_pixel(x, y, Color(0.05, 0.05, 0.05))


func _plate(state: String, bright: float, edge: Color) -> void:
	var w := PLATE.x
	var h := PLATE.y
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	var brushed := _noise(31, 0.5, 2)
	var pits := _noise(41, 0.25, 3)
	for y in h:
		for x in w:
			var d := mini(mini(x, y), mini(w - 1 - x, h - 1 - y))
			var v := 0.17 + 0.03 * brushed.get_noise_2d(x * 0.15, y * 1.8) + 0.04 * pits.get_noise_2d(x, y)
			v *= bright
			v *= 1.12 - 0.24 * float(y) / h # lit from above
			var c := Color(v, v * 0.98, v * 0.94)
			if d < 2:
				c = edge if y < h / 2 or d == 0 else edge.darkened(0.45)
			elif d < 3:
				c = c.darkened(0.35)
			img.set_pixel(x, y, c)
	img.save_png(OUT + "iron_%s.png" % state)
