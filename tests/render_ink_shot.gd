extends SceneTree
## Dev picture of the ink kit, not a test: every symbol on the parchment shader. Run on a virtual display:
## xvfb-run -a -s "-screen 0 1280x800x24" godot --path . -s tests/render_ink_shot.gd -- [--out=build/shots/t2/ink_kit.png] [--glyphs]

var _canvas: Control
var _glyphs := false # `--glyphs`: only the InkIcons kinds, at 48 px and at 18 px (what the stat panel and the cards use)


func _initialize() -> void:
	var out := "build/shots/t2/ink_kit.png"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.get_slice("=", 1)
		if a == "--glyphs":
			_glyphs = true
	root.add_child(Ink.parchment(Rect2(0, 0, 1280, 800), 3))
	_canvas = Control.new()
	_canvas.size = Vector2(1280, 800)
	_canvas.draw.connect(_paint)
	root.add_child(_canvas)
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(out.get_base_dir())
	print("SHOT ", out, " err=", root.get_texture().get_image().save_png(out))
	quit()


func _paint() -> void:
	var ci := _canvas
	var font := UiTheme.font("head")
	if _glyphs:
		var small := UiTheme.font("body")
		for i in InkIcons.KINDS.size():
			var k: String = InkIcons.KINDS[i]
			var at := Vector2(30 + (i % 12) * 100, 40 + (i / 12) * 150)
			InkIcons.draw(ci, Rect2(at, Vector2(48, 48)), k)
			InkIcons.draw(ci, Rect2(at + Vector2(54, 15), Vector2(18, 18)), k)
			ci.draw_string(small, at + Vector2(0, 76), k, HORIZONTAL_ALIGNMENT_LEFT, 96, 15, Ink.INK)
		return
	var blue := Color("#27365a")
	var red := Color("#62191a")
	ci.draw_string(font, Vector2(40, 50), "Ink kit", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Ink.BLOOD)
	Ink.dotted(
		ci,
		PackedVector2Array([Vector2(40, 100), Vector2(300, 130), Vector2(560, 90)]),
		Ink.FADED,
		1,
	)
	Ink.line(
		ci,
		PackedVector2Array([Vector2(40, 150), Vector2(300, 180), Vector2(560, 140)]),
		4.0,
		Ink.FRESH,
		2,
	)
	Ink.line(ci, PackedVector2Array([Vector2(40, 190), Vector2(560, 200)]), 2.0, Ink.INK, 3)
	for k in 4:
		Ink.mountain(ci, Vector2(660 + k * 120, 190), 22.0 + k * 6.0, 10 + k)
	for k in 5:
		Ink.tree(ci, Vector2(70 + k * 40, 300), 9.0, 20 + k)
	Ink.forest(ci, Vector2(400, 290), 50.0, 7)
	Ink.forest(ci, Vector2(560, 290), 30.0, 8)
	for level in range(1, 5):
		var base := Vector2(720 + (level - 1) * 140, 330)
		Ink.castle(ci, base, level, blue if level % 2 == 1 else red, level)
		ci.draw_string(
			font,
			base + Vector2(-40, 30),
			"keep %d" % level,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			20,
			Ink.INK,
		)
	Ink.banner_pin(ci, Vector2(80, 470), blue, "230", UiTheme.font("bold"))
	Ink.banner_pin(ci, Vector2(220, 470), blue, "1900", UiTheme.font("bold"), 18, true)
	Ink.banner_pin(ci, Vector2(380, 470), red, "about 700", UiTheme.font("bold"))
	Ink.ring(ci, Vector2(600, 450), 18.0, Ink.FRESH, 3.0, 4)
	var kinds := ["keep", "barracks", "market", "wall", "towers", "sanctum", "workshop"]
	for k in kinds.size():
		for level in 3:
			var r := Rect2(40 + k * 176 + level * 56, 560, 50, 60)
			Ink.building(ci, r, kinds[k], level, Ink.PAPER_DARK, k * 10 + level)
		ci.draw_string(
			font,
			Vector2(40 + k * 176, 670),
			kinds[k] + " 0-2",
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			20,
			Ink.INK,
		)
