extends RefCounted
## Phase 7 Task 13 (Ruling 1b): the Beasts (The Briarhorn Kin). Their roster as data, mounted shooters (a `cav` troop with
## a ranged weapon shoots as a shooter and rides as cavalry), `cleave` (a blow hits up to N foes in front), the Horn-Caller's
## war horn, the computer's centaurs skirmishing from the start. Phase 8 Part 3 Task 4 made them a campaign faction (a
## horde) and gave them three heroes and their siege engine, the rock thrower.

const KEYS := [
	"brute",
	"gorehorn",
	"bramblehide",
	"colossus",
	"rock_thrower",
	"centaur",
	"centaur_lancer",
	"centaur_bow",
	"stampede_lord",
	"war_hound",
	"horn_caller",
	"brood_chief",
	"stone_seer",
	"howl_mother",
	"sky_reader",
]


## An empty field battle; tests spawn what they need. Both sides are "human" so no computer orders.
func _sim() -> BattleSim:
	var st := BattleSetup.new()
	st.seed = 1
	st.arena = Rect2(0, 0, 320, 200)
	st.sides = [
		{ faction = "beasts", controller = "human", hero = "", units = { }, at = Vector2(40, 100) },
		{ faction = "humans", controller = "human", hero = "", units = { }, at = Vector2(280, 100) },
	]
	return BattleSim.new(st)


func _run(s: BattleSim, t: float) -> void:
	while s.time < t and not s.over():
		s.step()


func test_the_roster_is_data() -> void:
	var f: Dictionary = GameData.FACTIONS.beasts
	T.eq(f.name, "The Briarhorn Kin", "name")
	T.eq(f.get("campaign", true), true, "a campaign faction now (phase 8 Part 3 Task 4)")
	T.eq(
		f.recruits,
		[["brute", "war_hound"], ["centaur"], ["horn_caller"], ["colossus", "rock_thrower"]],
		"hired lists (Ruling 1b, the rock thrower phase 8 Part 3 Task 3)",
	)
	var mine: Array[String] = []
	for k: String in GameData.UNITS:
		if GameData.UNITS[k].get("faction", "") == "beasts":
			mine.append(k)
	mine.sort()
	var want: Array[String] = []
	want.assign(KEYS)
	want.sort()
	T.eq(mine, want, "the fourteen types")
	for k: String in KEYS:
		var d: Dictionary = GameData.UNITS[k]
		T.ok(
			not d.has("spell") or k == "horn_caller",
			"%s: no mages (the Horn-Caller is no mage)" % k,
		)
		T.ok(d.cls != "mage", "%s: no mage class (the rock thrower is the Beasts' one siege engine)" % k)


func test_promotion_lists_resolve() -> void:
	for k: String in KEYS:
		var d: Dictionary = GameData.UNITS[k]
		for n: String in d.get("next", []):
			T.ok(GameData.UNITS.has(n), "%s -> %s exists" % [k, n])
			T.eq(GameData.UNITS[n].faction, "beasts", "%s: same faction" % n)
			T.eq(GameData.UNITS[n].tier, d.tier + 1, "%s: one tier up from %s" % [n, k])
			T.ok(d.get("up", 0) > 0, "%s has a promotion price" % k)
	var want := {
		brute = 25,
		gorehorn = 60,
		bramblehide = 60,
		colossus = 300,
		centaur = 45,
		centaur_lancer = 105,
		centaur_bow = 105,
		stampede_lord = 185,
		war_hound = 12,
		horn_caller = 70,
	}
	for k: String in want:
		T.eq(Campaign.unit_value(k), want[k], "%s value" % k)


func test_a_centaur_shoots_while_it_keeps_riding_range() -> void:
	var s := _sim()
	var c := s.spawn("centaur", 0, Vector2(40, 100))
	var foe := s.spawn("recruit", 1, Vector2(140, 100))
	T.eq(c.cls, "cav", "a rider")
	T.ok(c.ranged, "that shoots")
	s.order_units(1, [foe.id], BattleSim.Order.HOLD, foe.pos)
	s.give_order(0, "cav", BattleSim.Order.CHARGE)
	_run(s, 2.0)
	T.ok(
		c.pos.x - 40.0 > 0.85 * 2.0 * GameData.UNITS.centaur.speed,
		"rides at horse speed (%.1f m in 2 s)" % (c.pos.x - 40.0),
	)
	var shots := 0
	var closest := INF
	var hp := foe.hp
	while s.time < 20.0 and not foe.dead:
		s.step()
		closest = minf(closest, c.pos.distance_to(foe.pos))
		for e in s.events:
			if e.kind == "hit" and e.attacker == c.id:
				T.ok(e.ranged, "every hit a shot")
				shots += 1
	T.ok(shots >= 3, "it shoots (%d shots)" % shots)
	T.ok(foe.hp < hp or foe.dead, "and hurts")
	T.ok(closest > 0.8 * c.reach, "it stays at its reach (closest %.1f m)" % closest)


## Three recruits in front of a Colossus (one its target), a fourth a little further, one behind it.
func test_cleave_hits_at_most_n_foes_in_front_never_one_behind() -> void:
	var s := _sim()
	var col := s.spawn("colossus", 0, Vector2(50, 100))
	T.eq(col.cleave, 3, "cleave 3")
	var t := s.spawn("recruit", 1, Vector2(52, 100))
	var a := s.spawn("recruit", 1, Vector2(52, 101.5))
	var b := s.spawn("recruit", 1, Vector2(52, 98.5))
	var far := s.spawn("recruit", 1, Vector2(51.8, 101.9))
	var behind := s.spawn("recruit", 1, Vector2(48.5, 100))
	var hp := t.hp
	s._build_grids()
	s._hit(col, t)
	T.ok(t.hp < hp, "the target is hit")
	T.ok(a.hp < hp and b.hp < hp, "the two nearest beside it too")
	T.eq(far.hp, hp, "no more than three")
	T.eq(behind.hp, hp, "never one behind")
	var hits := 0
	for e in s.events:
		hits += 1 if e.kind == "hit" and e.attacker == col.id else 0
	T.eq(hits, 3, "one hit event each")
	# only foes behind: the target alone
	var s2 := _sim()
	var c2 := s2.spawn("colossus", 0, Vector2(50, 100))
	var t2 := s2.spawn("recruit", 1, Vector2(52, 100))
	var back := s2.spawn("recruit", 1, Vector2(48.5, 100.5))
	var own := s2.spawn("brute", 0, Vector2(52, 101.5))
	s2._build_grids()
	s2._hit(c2, t2)
	T.eq(back.hp, back.max_hp, "the one behind is untouched")
	T.eq(own.hp, own.max_hp, "an own troop in front is untouched")
	T.ok(t2.hp < t2.max_hp, "the target is hit")


func test_a_troop_without_cleave_hits_one() -> void:
	var s := _sim()
	var g := s.spawn("gorehorn", 0, Vector2(50, 100))
	T.eq(g.cleave, 1, "no cleave")
	var t := s.spawn("recruit", 1, Vector2(51, 100))
	var a := s.spawn("recruit", 1, Vector2(51, 100.9))
	s._build_grids()
	s._hit(g, t)
	T.ok(t.hp < t.max_hp, "target hit")
	T.eq(a.hp, a.max_hp, "the next one not")


func test_the_war_horn_drives_the_troops_near_the_foe() -> void:
	var s := _sim()
	var h := s.spawn("horn_caller", 0, Vector2(50, 100))
	T.eq(h.cls, "inf", "the Horn-Caller stands with the infantry")
	var near := s.spawn("brute", 0, Vector2(62, 100))
	var beside := s.spawn("brute", 0, Vector2(62, 107))
	var back := s.spawn("brute", 0, Vector2(45, 100))
	s.spawn("recruit", 1, Vector2(70, 100))
	s._build_grids()
	T.ok(s._cast(h), "it blows")
	for u: SimUnit in [near, beside]:
		T.ok(u.fx.has("frenzy"), "frenzy within 10 m of the troop nearest the foe")
		T.near(u.fx_speed, GameData.EFFECTS.frenzy.speed, 0.0001, "faster")
		T.near(u.fx_dmg, GameData.EFFECTS.frenzy.dmg, 0.0001, "harder")
	T.ok(not back.fx.has("frenzy"), "not 17 m away")


## Side 0 (brutes and centaurs) against spearmen and archers, every side computer-played: the centaurs ride out and shoot
## before the brutes reach the foe's line.
func test_the_computers_centaurs_shoot_first() -> void:
	var st := BattleSetup.new()
	st.seed = 2
	st.arena = Rect2(0, 0, 320, 200)
	st.sides = [
		{
			faction = "beasts",
			controller = "ai",
			hero = "",
			units = { brute = 60, centaur = 20 },
			at = Vector2(40, 100),
		},
		{
			faction = "humans",
			controller = "ai",
			hero = "",
			units = { spearman = 60, archer = 20 },
			at = Vector2(280, 100),
		},
	]
	var s := BattleSim.new(st)
	var first_shot := -1.0
	var first_melee := -1.0
	while s.time < 90.0 and not s.over() and (first_shot < 0.0 or first_melee < 0.0):
		s.step()
		for e in s.events:
			if e.kind != "hit" or s.units[e.attacker].side != 0:
				continue
			var a := s.units[e.attacker]
			if a.key == "centaur" and e.ranged and first_shot < 0.0:
				first_shot = s.time
			elif a.key == "brute" and first_melee < 0.0:
				first_melee = s.time
	T.ok(first_shot > 0.0, "the centaurs shot (at %.1f s)" % first_shot)
	T.ok(
		first_melee < 0.0 or first_shot < first_melee,
		"before the brutes struck (%.1f s)" % first_melee,
	)


func test_the_beasts_are_a_campaign_faction_now() -> void:
	T.ok("beasts" in GameData.campaign_factions(), "the Beasts may be in a campaign (phase 8 Part 3 Task 4)")
	T.ok("cult" in GameData.campaign_factions(), "the Cult is one too (phase 8 Part 4 Task 2)")
	T.ok(
		"humans" in GameData.campaign_factions() and "dead" in GameData.campaign_factions(),
		"the two are",
	)
	for kind: String in GameData.campaign_factions():
		for n in range(1, 7):
			for f: Dictionary in Campaign.faction_kinds(kind, n):
				T.ok(
					GameData.FACTIONS[f.key].get("campaign", true),
					"%s %d: %s may be in a campaign" % [kind, n, f.key],
				)
