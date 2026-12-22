extends RefCounted
## The game's own mouse pointers (owner 2026-12-22; Cursors).


func test_every_pointer_is_drawn_and_its_hot_spot_lies_on_it() -> void:
	T.eq(Cursors.ART.keys(), Cursors.HOT.keys(), "each pointer has a hot spot")
	for k: String in Cursors.ART:
		for s: float in [1.0, 1.75, 4.0]:
			var img := Cursors.texture(k, s).get_image()
			T.eq(img.get_width(), roundi(Cursors.SIZE * s), "%s at %.2f: its size" % [k, s])
			T.ok(img.get_width() <= 128, "a hardware pointer is 128 px at most")
			var at := Vector2i(Cursors.HOT[k] * s)
			var near := false
			for x in range(-3, 4):
				for y in range(-3, 4):
					var p := (at + Vector2i(x, y)).clampi(0, img.get_width() - 1)
					near = near or img.get_pixelv(p).a > 0.5
			T.ok(near, "%s at %.2f: the hot spot touches the picture" % [k, s])


func test_use_remembers_the_pointer() -> void:
	Cursors.use("attack")
	T.ok(Cursors.now.begins_with("attack"), "the sword is shown")
	Cursors.use("point")
	T.ok(Cursors.now.begins_with("point"), "and the arrowhead again")
