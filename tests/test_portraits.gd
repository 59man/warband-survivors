extends RefCounted
## Phase 9 Task 5: every troop has a picture made from its model (tools/make_portraits.gd), and a card draws it by unit key;
## a structure (the gate, the towers) has none and the card falls back to its ink icon.


static func troop_keys() -> Array[String]:
	var out: Array[String] = []
	for k: String in GameData.UNITS:
		if GameData.UNITS[k].cls != "structure":
			out.append(k)
	return out


static func structure_keys() -> Array[String]:
	var out: Array[String] = []
	for k: String in GameData.UNITS:
		if GameData.UNITS[k].cls == "structure":
			out.append(k)
	return out


func test_every_troop_has_a_picture() -> void:
	for k in troop_keys():
		T.ok(FileAccess.file_exists("res://assets/ui/portraits/%s.png" % k), "portrait file of " + k)
		T.ok(UnitCard.portrait_of(k) != null, "portrait loads for " + k)


func test_card_draws_the_picture() -> void:
	var c := UnitCard.new()
	c.set_troop("swordsman", 10, 1.0, 0, Color.RED)
	T.ok(c.portrait != null, "a troop key shows its picture")
	T.eq(c.portrait, UnitCard.portrait_of("swordsman"), "the cached texture")
	c.free()


func test_structure_and_plain_icon_fall_back() -> void:
	var keys := structure_keys()
	T.ok(not keys.is_empty(), "the data has structures")
	for k in keys:
		T.ok(UnitCard.portrait_of(k) == null, "no picture for " + k)
		var c := UnitCard.new()
		c.set_troop(k, 1, 1.0, 0, Color.RED)
		T.ok(c.portrait == null, "card of %s has no picture" % k)
		T.eq(c.ink_icon(), GameData.UNITS[k].get("icon", k), "ink icon of " + k)
		c.free()
	var c2 := UnitCard.new()
	c2.set_troop("sword", 1, 1.0, 0, Color.RED) # an ink icon name, not a unit key
	T.ok(c2.portrait == null, "an ink icon name has no picture")
	T.eq(c2.ink_icon(), "sword", "the ink icon as given")
	c2.free()
	T.ok(UnitCard.portrait_of("no_such_unit") == null, "a missing key gives null")
