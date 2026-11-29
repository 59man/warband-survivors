extends RefCounted
## Phase E Task 8: regiment orders.


func test_line_slots_split() -> void:
	var men: Array[int] = [60, 30]
	var a := Vector2(0, 0)
	var b := Vector2(45, 0)
	var slots := Battle.line_slots(men, a, b)
	T.eq(slots.size(), 2, "one slot per regiment")
	T.eq(slots[0].width, 20, "the larger regiment takes two thirds of the line")
	T.eq(slots[1].width, 10, "the smaller one takes one third")
	T.near(slots[0].anchor.x, 15.0, 0.001, "first anchor x")
	T.near(slots[0].anchor.y, 0.0, 0.001, "first anchor y")
	T.near(slots[1].anchor.x, 37.5, 0.001, "second anchor x")
	T.near(slots[1].anchor.y, 0.0, 0.001, "second anchor y")
	var want := (b - a).orthogonal().normalized()
	T.near(slots[0].facing.x, want.x, 0.001, "first facing x")
	T.near(slots[0].facing.y, want.y, 0.001, "first facing y")
	T.near(slots[1].facing.x, want.x, 0.001, "second facing x")
	T.near(slots[1].facing.y, want.y, 0.001, "second facing y")


func test_line_slots_point() -> void:
	var men: Array[int] = [60, 4]
	var p := Vector2(3, 4)
	var slots := Battle.line_slots(men, p, p)
	T.eq(slots.size(), 2, "one slot per regiment")
	for s: Dictionary in slots:
		T.eq(s.anchor, p, "a point: every regiment at it")
		T.eq(s.width, 1, "one rank wide")
		T.eq(s.facing, Vector2.ZERO, "no facing")


func test_line_slots_empty() -> void:
	var men: Array[int] = []
	var slots := Battle.line_slots(men, Vector2(0, 0), Vector2(10, 0))
	T.eq(slots.size(), 0, "no regiments, no slots")
