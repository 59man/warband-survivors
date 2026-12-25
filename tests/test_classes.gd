extends RefCounted
## Phase 7 Task 1 (Rulings 3, 4): troop classes as data (GameData.CLASSES) and counters as lists (GameData.BEATS). The
## refactor changes nothing for today's troops: every preset's state hash after 600 steps equals the Task 0 value.

## BattleSim.state_hash() after 600 steps of Presets.make(name, 1), taken before Task 1 of phase 7.
## Task 3 moved two of them on purpose (the Spearman's `vs cav 1.25` and `brace`: last_stand and mirror have cavalry meeting
## Spearmen inside 20 s; was last_stand 2598739633, mirror 1487702040); the others have no Spearman hit by then, or no Spearman.
## Task 14 gave towers hit points (Ruling 13): siege and defence moved only by the towers' hp in the hash (with the old hp
## written back both give the same value before and after); were siege 1262627781, defence 154240179.
## Phase E Task 2 (regiments: a band per regiment at spawn, ranks that march and wheel, Hold walks) changed every one on
## purpose; they were skirmish 1801860059, last_stand 3239453484, mirror 3381193736, field 1497786011, siege 485202619,
## defence 3417787678, crossing 1077944523.
## Phase E Task 3 (rigid melee: men in ranks strike from their slots, only the front ranks; a Charge attacks the nearest
## band in ranks) moved three on purpose; they were skirmish 2160148354, last_stand 2320565347, mirror 2264181111.
## Phase E Task 4 (charge impact by speed) moved mirror on purpose; it was 139101345.
## Audit PLAY-07 (arrow ammunition, shots spoiled by allies round the target, riding away) moved skirmish, last_stand, mirror and defence on purpose;
## they were skirmish 1503574147, last_stand 424132138, mirror 3755329911, defence 2870118630.
## Audit task 8 (PLAY-08 riders stop wider, PLAY-09/10/11 reinforcements, deploy line, routed men) moved last_stand, mirror and
## defence again on purpose (merged after PLAY-07); they were last_stand 1486526955, mirror 3261893378, defence 3528188392.
## Owner 2026-12-22 (TROOP_HP_SCALE 8.5 -> 6.375, 25 % less health) moved all seven on purpose; they were skirmish 1888619441,
## last_stand 3098834130, mirror 2243775386, field 3612095543, siege 3782221037, defence 2846690696, crossing 2844477419.
## Melee at contact, Total War style (owner 2026-12-22, BattleSim._brawl_target, _close_foe), moved the fighting ones on purpose.
## Owner notes 2026-12-23 (men engage at 6 m, a landed cavalry charge breaks ranks, larger woods and ridges) changed it on purpose:
## with those three switched off every preset gave its old number again.
## 2026-12-25, on purpose: sieges by the ladder and gate rules (52e7ff3, 26c82f1, GATE_HP_SCALE 2.75 in 11daebb), mirror by "bow or blade" (9edc512), and
## last_stand and mirror by the stronger charge (CHARGE_MIGHT, note 65); with that factor at 1.0 last_stand gave its old number again.
const HASHES := {
	skirmish = 670945378,
	last_stand = 2177716381, # owner notes 37 to 39, 2026-12-24 (riders who meet a foe under any order break ranks, and break off when sent away) changed it on purpose
	mirror = 2868213387,
	field = 2621383067,
	siege = 1906380299, # without the unfinished ladder and gate rules (2026-12-25, was 1100193228); walls all round and the square field (note 12, 2026-12-24) changed it on purpose, from 3424374685
	defence = 99035458, # the same (was 2795023074); the same change, from 1323634096
	crossing = 1127780903,
}


func test_every_troop_class_is_a_class() -> void:
	for k: String in GameData.UNITS:
		var c: String = GameData.UNITS[k].cls
		if c == "hero" or c == "structure":
			continue
		T.ok(GameData.CLASSES.has(c), "%s: class %s is in CLASSES" % [k, c])


func test_every_class_has_its_fields() -> void:
	for c: String in GameData.CLASSES:
		var d: Dictionary = GameData.CLASSES[c]
		for f in ["name", "place", "offset", "post"]:
			T.ok(d.has(f), "%s has %s" % [c, f])
		T.ok(d.place in ["front", "back", "flank", "rear"], c + " place")
		T.ok(d.post in ["walls", "gate", "keep"], c + " post")


## Ruling 3's table: the place and siege post of each class (phase D2 Task 9: no default control groups any more).
func test_class_table() -> void:
	var want := {
		"inf": ["front", "gate"],
		"rng": ["back", "walls"],
		"cav": ["flank", "keep"],
		"mage": ["back", "walls"],
		"siege": ["rear", "keep"],
	}
	T.eq(GameData.CLASSES.keys(), want.keys(), "the classes, old ones first")
	for c: String in want:
		var d: Dictionary = GameData.CLASSES[c]
		T.eq([d.place, d.post], want[c], c)
	T.eq(GameData.CLASSES.mage.behind, GameData.AI_MAGE_BEHIND, "mages behind the ranged")
	T.eq(GameData.CLASSES.siege.behind, GameData.AI_SIEGE_BEHIND, "engines behind the line")


## The constants built from CLASSES hold what the old literals held for the old classes.
func test_derived_constants_keep_the_old_classes() -> void:
	T.eq(GameData.GROUPS, GameData.CLASSES.keys(), "GROUPS are the classes")
	T.eq(GameData.GROUPS.slice(0, 3), ["inf", "rng", "cav"], "old order first")
	var names := { "inf": "Infantry", "rng": "Ranged", "cav": "Cavalry", "all": "All groups" }
	for g: String in names:
		T.eq(GameData.GROUP_NAMES[g], names[g], "name of " + g)
	var posts := { rng = "walls", inf = "gate", cav = "keep" }
	for g: String in posts:
		T.eq(GameData.DEFAULT_POSTS[g], posts[g], "post of " + g)
	for g in ["rng", "inf"]:
		T.ok(g in GameData.WALL_GROUPS, g + " may stand on walls")
		T.ok(g in GameData.STAIR_GROUPS, g + " takes the stairs")
	T.ok(
		not ("cav" in GameData.WALL_GROUPS) and not ("cav" in GameData.STAIR_GROUPS),
		"riders stay off the walls",
	)
	T.ok(
		"hero" in GameData.STAIR_GROUPS and not ("hero" in GameData.WALL_GROUPS),
		"the Captain takes the stairs",
	)
	for g in ["inf", "hero"]:
		T.ok(g in GameData.CLIMB_GROUPS, g + " climbs")
	for g in ["rng", "cav", "mage", "siege"]:
		T.ok(not (g in GameData.CLIMB_GROUPS), g + " does not climb")
	T.eq(GameData.CLASSES.inf.offset, 3.5, "infantry ahead of the Captain")
	T.eq(GameData.CLASSES.rng.offset, -3.0, "ranged behind")
	T.eq(
		[GameData.CLASSES.cav.offset, GameData.CLASSES.cav.get("flank", false)],
		[0.0, true],
		"riders on the flanks",
	)


func test_class_of_place() -> void:
	T.eq(GameData.class_of_place("front"), ["inf"], "front")
	T.eq(GameData.class_of_place("back"), ["rng", "mage"], "back")
	T.eq(GameData.class_of_place("flank"), ["cav"], "flank")
	T.eq(GameData.class_of_place("rear"), ["siege"], "rear")
	T.eq(GameData.class_of_place("nowhere"), [], "none")


## Ruling 4: infantry beats cavalry; cavalry beats ranged, mages and siege; ranged beats infantry; mages and siege beat
## nobody. x ADV with the advantage, x DISADV against your counter, 1 otherwise; the hero has no class counter.
func test_hit_multiplier_for_every_class_pair() -> void:
	var wins := {
		"inf>cav": true,
		"cav>rng": true,
		"cav>mage": true,
		"cav>siege": true,
		"rng>inf": true,
	}
	var classes: Array = GameData.CLASSES.keys() + ["hero"]
	for a: String in classes:
		for t: String in classes:
			var want := 1.0
			if wins.has(a + ">" + t):
				want = GameData.ADV
			elif wins.has(t + ">" + a):
				want = GameData.DISADV
			T.near(Combat.hit_multiplier(_unit(a), _unit(t)), want, 0.0001, "%s hits %s" % [a, t])


## The refactor changes nothing for today's troops (Ruling 3).
func test_presets_unchanged() -> void:
	for p: String in HASHES:
		var sim := BattleSim.new(Presets.make(p, 1))
		for i in 600:
			sim.step()
		T.eq(sim.state_hash(), HASHES[p], p + " state after 600 steps")


## A bare unit of class `c`: a melee troop (so no ranged protection enters the multiplier) with that class.
func _unit(c: String) -> SimUnit:
	var u := SimUnit.from_data("recruit", 0, Vector2.ZERO, 0) # no traits
	u.cls = c
	return u
