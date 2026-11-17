extends RefCounted
## The ink kit: the same seed gives the same drawing, another seed another one; castles grow with the keep level;
## dashes split a line; the banner pin's flag fits its text.


func test_same_seed_same_points() -> void:
	var line := PackedVector2Array([Vector2(0, 0), Vector2(100, 40), Vector2(180, 10)])
	var a := Ink.wobble(line, 42)
	var b := Ink.wobble(line, 42)
	T.eq(a, b, "same seed, same points")
	T.ok(a != Ink.wobble(line, 43), "another seed, other points")
	T.ok(a.size() > line.size(), "the line is cut into steps")
	T.eq(a[0], line[0], "starts where it should")
	T.eq(a[a.size() - 1], line[2], "ends where it should")
	for p in a:
		T.ok(p.y > -3.0 and p.y < 43.0, "wobble stays small: %s" % p)
	T.eq(
		Ink.circle_points(Vector2.ZERO, 10, 5),
		Ink.circle_points(Vector2.ZERO, 10, 5),
		"rings too",
	)


func test_castle_grows_with_level() -> void:
	var last := Vector2.ZERO
	var last_parts := 0
	for level in range(1, 4):
		var s := Ink.castle_size(level)
		var parts := Ink.castle_parts(Vector2(100, 100), level)
		T.ok(s.x > last.x and s.y > last.y, "level %d bigger: %s > %s" % [level, s, last])
		T.ok(parts.size() > last_parts, "level %d has more parts: %d" % [level, parts.size()])
		for p in parts:
			T.ok(p.end.y <= 100.0 + 0.01, "stands on its base")
		last = s
		last_parts = parts.size()
	T.eq(Ink.castle_size(9), Ink.castle_size(Ink.KEEP_MAX), "stops growing at KEEP_MAX")


func test_dashes() -> void:
	var d := Ink.dashes(PackedVector2Array([Vector2.ZERO, Vector2(100, 0)]), 10.0, 5.0)
	T.eq(d.size(), 7, "100 px of 10 on, 5 off: 7 dashes")
	T.near(d[0][d[0].size() - 1].x, 10.0, 0.01, "first dash 10 px")
	T.near(d[1][0].x, 15.0, 0.01, "then a 5 px gap")


func test_banner_fits_text() -> void:
	var r := Ink.banner_rect(Vector2(50, 200), 60.0)
	T.ok(r.size.x > 60.0, "flag wider than its text")
	T.ok(r.end.y < 200.0, "flag above the pin")
	T.ok(r.size.y >= 26.0, "room for 18 px text")


func test_river_banks() -> void:
	var a: Array = Ink.river_banks(Vector2(300, 200), Vector2.DOWN, 80.0, 5)
	T.eq(a, Ink.river_banks(Vector2(300, 200), Vector2.DOWN, 80.0, 5), "same seed, same banks")
	T.ok(
		a != Ink.river_banks(Vector2(300, 200), Vector2.DOWN, 80.0, 6),
		"another seed, other banks",
	)
	T.eq(a.size(), 2, "two banks")
	for bank in a:
		T.near(bank[0].y, 160.0, 0.01, "starts at the near end")
		T.near(bank[bank.size() - 1].y, 240.0, 0.01, "ends at the far end")
	T.ok(absf(a[0][3].x - a[1][3].x) > 8.0, "the banks stand apart")
	T.ok(a[0][3].x != a[1][3].x or a[0][2] != a[1][2], "they are not the same line")
