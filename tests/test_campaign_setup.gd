extends RefCounted
## Campaign.setup (phase 8 Part 1 Task 2): the plan's controllers and starting hero, an absent faction left out with
## its home slot reserved, the difficulty saved, and `generated` unchanged at Normal.

## A map made for 3 homes: two present factions (the Humans a person's, the Dead the computer's) and one absent
## (the Beasts: no faction, no city, no army).
func _three() -> Array[Dictionary]:
	return [
		{ key = "humans", controller = "human", hero = "" },
		{ key = "dead", controller = "ai", hero = "" },
		{ key = "beasts", controller = "absent", hero = "" },
	]


func test_absent_faction_left_out() -> void:
	var s := Campaign.setup(7, "small", _three(), "normal")
	T.eq(s.factions.size(), 2, "two factions in the state")
	for ct: Dictionary in s.cities:
		T.ok(ct.owner in [-1, 0, 1], "no city owned by a third faction")
	for a: Dictionary in s.armies:
		T.ok(a.faction in [0, 1], "no army of a third faction")
	var c := Campaign.from_state(s)
	T.eq(c.advance().kind, "turn", "the person's turn")
	c.end_turn()
	T.eq(c.advance().kind, "turn", "the next round's turn")
	c.end_turn()
	T.eq(c.advance().kind, "turn", "two turns ran without error")


func test_two_people() -> void:
	var plan: Array[Dictionary] = [
		{ key = "humans", controller = "human", hero = "" },
		{ key = "dead", controller = "human", hero = "" },
	]
	var s := Campaign.setup(3, "small", plan, "normal")
	T.eq(s.factions.size(), 2, "two factions")
	for f: Dictionary in s.factions:
		T.eq(f.controller, "human", "each is a person's")
	var c := Campaign.from_state(s)
	T.eq(c.advance().kind, "turn", "the first person's turn")
	c.end_turn()
	T.eq(c.advance().kind, "turn", "the second person's turn (the pass screen comes in the view)")


func test_starting_hero() -> void:
	var plan: Array[Dictionary] = [
		{ key = "humans", controller = "human", hero = "ranger" },
		{ key = "dead", controller = "ai", hero = "" },
	]
	var s := Campaign.setup(7, "small", plan, "normal")
	var armies := s.armies.filter(
		func(a: Dictionary) -> bool:
			return a.faction == 0,
	)
	T.eq(armies.size(), 1, "one Humans army")
	T.eq(armies[0].hero, "ranger", "its champion is the plan's hero type")
	T.eq(armies[0].champion.type, "ranger", "and the champion record says so")


func test_difficulty_saved() -> void:
	var s := Campaign.setup(7, "small", _three(), "hard")
	T.eq(s.difficulty, "hard", "hard")
	var back := CampaignState.from_dict(s.to_dict())
	T.eq(back.difficulty, "hard", "the difficulty survives to_dict / from_dict")
	T.eq(CampaignState.new().difficulty, "normal", "normal by default")


func test_normal_is_unchanged() -> void:
	var kinds := Campaign.faction_kinds("humans", 3)
	var plan: Array[Dictionary] = []
	for i in kinds.size():
		var entry: Dictionary = kinds[i].duplicate()
		entry.controller = "human" if i == 0 else "ai"
		entry.hero = ""
		plan.append(entry)
	T.eq(
		Campaign.generated(7, "small", "humans", 3).to_dict(),
		Campaign.setup(7, "small", plan, "normal").to_dict(),
		"generated is setup at Normal",
	)
