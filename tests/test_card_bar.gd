extends RefCounted
## Phase E Task 9: the regiment card bar layout (layout B).


func test_layout_one_row() -> void:
	var cards: Array[Dictionary] = []
	for i in 1:
		cards.append({box = "hero"})
	for i in 4:
		cards.append({box = "inf"})
	for i in 3:
		cards.append({box = "rng"})
	for i in 2:
		cards.append({box = "cav"})
	var out := CommandBar.layout(cards, 1280.0)
	T.eq(out.size(), 10, "one result per card")
	for r: Dictionary in out:
		T.eq(r.w, CommandBar.CARD_W, "full card width")
		T.eq(r.h, CommandBar.CARD_H, "full card height")
		T.eq(r.y, CommandBar.BOX_PAD, "one row, at the top pad")
	for i in range(1, out.size()):
		T.ok(out[i].x > out[i - 1].x, "cards laid left to right")
	T.ok(out[0].x >= 0.0, "the first card is on screen")
	T.ok(out[-1].x + out[-1].w <= 1280.0, "the last card is on screen")
	var gap: float = out[5].x - (out[4].x + out[4].w) # last inf (index 4) to first rng (index 5)
	T.ok(gap > CommandBar.CARD_GAP, "a box gap between classes")


func test_layout_wraps_big_army() -> void:
	var cards: Array[Dictionary] = []
	for i in 1:
		cards.append({box = "hero"})
	for i in 10:
		cards.append({box = "inf"})
	for i in 8:
		cards.append({box = "rng"})
	for i in 5:
		cards.append({box = "cav"})
	var out := CommandBar.layout(cards, 1280.0)
	T.eq(out.size(), 24, "one result per card")
	var max_y := 0.0
	for r: Dictionary in out:
		T.eq(r.w, CommandBar.SMALL_W, "small card width")
		T.ok(r.x >= 0.0 and r.x + r.w <= 1280.0, "the card is on screen")
		T.ok(
			r.y + r.h <= 3.0 * (CommandBar.SMALL_H + CommandBar.CARD_GAP) + CommandBar.BOX_PAD,
			"at most three rows",
		)
		max_y = maxf(max_y, r.y)
	T.ok(max_y > CommandBar.BOX_PAD, "more than one row")
	for i in out.size():
		for j in range(i + 1, out.size()):
			var a: Dictionary = out[i]
			var b: Dictionary = out[j]
			T.ok(
				not Rect2(a.x, a.y, a.w, a.h).intersects(Rect2(b.x, b.y, b.w, b.h)),
				"cards do not overlap",
			)


func test_layout_empty() -> void:
	var cards: Array[Dictionary] = []
	T.eq(CommandBar.layout(cards, 1280.0).size(), 0, "no cards, no layout")
