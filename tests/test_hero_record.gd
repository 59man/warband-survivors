extends RefCounted
## Phase D Part 2 Task 2: the hero record on armies. Every army carries a `champion` (a Heroes record) whose type is the
## army's `hero`; raising an army offers the faction's hero types; a beaten hero escapes to the nearest own town with no
## troops (or is lost when it holds none); a hero-only army lives, marches and pays HERO_UPKEEP; and the record survives
## a save (version 9; every older file is refused).

const DIR := "user://test_hero_record_saves"


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	for f in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR.path_join(f))


## The id of the first regiment of `key` in `regs`, -1 when there is none.
func _rid(regs: Array, key: String) -> int:
	for g: Dictionary in regs:
		if g.key == key:
			return g.id
	return -1


## Sends an army to a map node's cell with a whole turn's points and more (the tests are about what happens on arrival).
func _send(c: Campaign, id: int, node: int) -> Dictionary:
	c.state.armies[c.army_index(id)].points = CampaignData.ARMY_POINTS * 30.0
	return c.move_to_node(id, node)


## The army with this id in a state, { } when it is gone.
func _army(s: CampaignState, id: int) -> Dictionary:
	for a: Dictionary in s.armies:
		if a.id == id:
			return a
	return { }


func test_every_army_has_a_champion() -> void:
	var c := Campaign.create(1)
	T.ok(c.state.armies.size() > 0, "the start has an army")
	for a: Dictionary in c.state.armies:
		T.ok(not a.champion.is_empty(), "a start army has a champion")
		T.eq(a.hero, a.champion.type, "its hero is the champion's type")
		T.eq(a.champion.level, 1, "level 1")
		T.eq(a.champion.xp, 0, "no experience")
		T.ok(a.champion.name != "", "it has a name")
	# add_army: the faction's first hero type
	var id := c.add_army(0, 5, { spearman = 10 })
	T.eq(c.state.armies[c.army_index(id)].champion.type, GameData.FACTIONS.humans.heroes[0], "the Humans' first type")
	var dead := c.add_army(1, 5, { swarm = 10 })
	T.eq(c.state.armies[c.army_index(dead)].champion.type, GameData.FACTIONS.dead.heroes[0], "the Dead's first type")
	# a generated campaign: one army a faction, each with its kind's first hero type
	var g := Campaign.from_state(Campaign.generated(7, "small", "humans", 2))
	for a: Dictionary in g.state.armies:
		T.ok(not a.champion.is_empty(), "a generated army has a champion")
		T.eq(
			a.champion.type,
			GameData.FACTIONS[g.state.factions[a.faction].key].heroes[0],
			"the kind's first hero type",
		)


func test_hire_offer_is_stable_within_a_turn() -> void:
	var c := Campaign.create(1)
	var first := c.hire_offer(0)
	T.eq(first.size(), CampaignData.HERO_HIRE, "HERO_HIRE types are offered")
	var seen := { }
	for t: String in first:
		T.ok(t in GameData.FACTIONS.humans.heroes, "an offered type is the faction's: " + t)
		seen[t] = true
	T.eq(seen.size(), first.size(), "no type is offered twice")
	T.eq(c.hire_offer(0), first, "the same offer within the turn")
	# the draw is deterministic from the campaign's seed
	var d := Campaign.create(1)
	T.eq(d.hire_offer(0), first, "the same seed, the same offer")
	c.state.turn += 1
	var again := c.hire_offer(0)
	T.eq(again.size(), CampaignData.HERO_HIRE, "a new turn draws again")
	T.eq(c.hire_offer(0), again, "and keeps that one for the turn")
	T.eq(c.hire_offer(1), [] as Array[String], "a city nobody holds has no offer")


func test_raise_army_with_a_chosen_type() -> void:
	var c := Campaign.create(1)
	c.state.factions[0].gold = 1000
	var id := c.raise_army(0, "ranger")
	T.ok(id >= 0, "raised")
	T.eq(c.state.factions[0].gold, 1000 - CampaignData.CAPTAIN_COST, "paid CAPTAIN_COST")
	var a: Dictionary = c.state.armies[c.army_index(id)]
	T.eq(a.champion.type, "ranger", "the chosen type")
	T.eq(a.hero, "ranger", "its hero is the type")
	T.ok(a.champion.name in CampaignData.CAPTAIN_NAMES.humans, "named from CAPTAIN_NAMES")
	T.eq(c.army_name(id), a.champion.name, "called by its hero's name")
	T.ok(a.regiments.is_empty(), "no troops")
	T.eq(a.cell, c.state.cities[0].cell, "on the city's cell")
	T.near(a.points, CampaignData.ARMY_POINTS + GameData.UNITS.ranger.start.points, 0.001, "the ranger's points effect")
	# an empty type takes the first of the turn's offer
	c.state.cities[1].owner = 0 # room for another army
	var b := c.raise_army(0)
	T.eq(c.state.armies[c.army_index(b)].champion.type, c.hire_offer(0)[0], "empty type: the offer's first")
	# a type that is no hero of the faction is refused, and nothing is paid
	var gold: int = c.state.factions[0].gold
	T.eq(c.raise_army(0, "cairn_lord"), -1, "another faction's hero is refused")
	T.eq(c.state.factions[0].gold, gold, "nothing paid")


func test_hero_escapes_to_nearest_own_town() -> void:
	var c := Campaign.create(1)
	c.state.cities[1].owner = 0 # the ruin, a second Human town
	var foe := c.add_army(1, 4, { swarm = 300 })
	_send(c, foe, 0) # Harrowgate besieged
	T.ok(not c.siege_of(0).is_empty(), "the nearest town is under siege")
	var id := c.add_army(0, 4, { spearman = 10 }, "ranger")
	var a: Dictionary = c.state.armies[c.army_index(id)]
	a.champion.level = 4
	a.champion.xp = 500
	a.champion.skills = ["forced_march", "scout_eyes"]
	a.champion.gear = { weapon = "rusted_falchion", banner = "torn_standard" }
	a.points = 0.0
	var gear := c.hero_escape(id)
	var back: Dictionary = c.state.armies[c.army_index(id)]
	T.ok(c.army_index(id) >= 0, "the hero's army is back")
	T.eq(back.cell, c.state.cities[1].cell, "at the nearest own town not under siege")
	T.ok(back.regiments.is_empty(), "with no regiments")
	T.eq(back.champion.level, 4, "his level is kept")
	T.eq(back.champion.skills, ["forced_march", "scout_eyes"], "his skills are kept")
	T.eq(back.champion.type, "ranger", "still the ranger")
	T.eq(back.champion.gear, { }, "his gear is stripped")
	T.eq(gear.size(), 2, "the gear came back")
	T.ok("rusted_falchion" in gear and "torn_standard" in gear, "the worn items: %s" % [gear])
	T.eq(back.hero, "ranger", "his hero key stays")


## A hero-only army (raised with no troops) that wins keeps its champion and gear: it did not lose, so it never escapes
## (phase D2 review fix; apply_result used to strip the gear of any army with no regiments, win or lose).
func test_hero_only_army_that_wins_keeps_its_gear() -> void:
	var c := Campaign.create(1)
	c.state.armies[0].regiments = [] # a freshly raised army has no troops
	c.state.armies[0].champion.gear = { weapon = "rusted_falchion" }
	c.add_army(1, 4, { swarm = 100 })
	_send(c, 0, 4)
	var st := c.battle_setup(1.0)
	c.apply_result(st, _win(st, 0))
	var home: Dictionary = c.state.armies[c.army_index(0)]
	T.eq(home.champion.gear.get("weapon", ""), "rusted_falchion", "it keeps its gear")
	T.eq(home.champion.type, "hero", "and its champion")
	# a hero-only army on the losing side still escapes (it lost)
	var d := Campaign.create(1)
	d.state.armies[0].regiments = []
	d.state.armies[0].champion.gear = { weapon = "rusted_falchion" }
	d.add_army(1, 4, { swarm = 100 })
	_send(d, 0, 4)
	var dst := d.battle_setup(1.0)
	d.apply_result(dst, _win(dst, 1))
	var lost: Dictionary = d.state.armies[d.army_index(0)]
	T.eq(lost.champion.gear, { }, "a beaten hero-only army still loses its gear")


## A result in which side `winner` keeps everything and the other falls (test_hero_levels' _all_alive).
func _win(st: BattleSetup, winner: int) -> BattleResult:
	var r := BattleResult.new()
	r.winner = winner
	for i in st.sides.size():
		var d: Dictionary = st.sides[i]
		var s: Dictionary = d.units.duplicate() if i == winner else { }
		if d.get("hero", "") != "" and i == winner:
			s[d.hero] = 1
		r.survivors.append(s)
		r.losses.append({ })
	return r


func test_hero_lost_without_an_own_town() -> void:
	# every own town foe-held
	var c := Campaign.create(1)
	c.state.cities[0].owner = 1
	var id := c.add_army(0, 5, { spearman = 10 })
	c.state.armies[c.army_index(id)].champion.gear = { weapon = "rusted_falchion" }
	var gear := c.hero_escape(id)
	T.eq(c.army_index(id), -1, "no own town: the army is gone")
	T.eq(gear, ["rusted_falchion"] as Array[String], "its gear came back")
	# every own town under siege
	var d := Campaign.create(1)
	var foe := d.add_army(1, 4, { swarm = 300 })
	_send(d, foe, 0)
	T.ok(not d.siege_of(0).is_empty(), "the only own town is under siege")
	var id2 := d.add_army(0, 5, { spearman = 10 })
	d.hero_escape(id2)
	T.eq(d.army_index(id2), -1, "a besieged town is no refuge")


func test_hero_only_army_survives_turns() -> void:
	var c := Campaign.create(1)
	c.state.armies.clear()
	c.state.cities[0].garrison_regiments = [] # the Humans' only troops are the lone hero
	var id := c.add_army(0, 9, { })
	T.eq(c.upkeep(0), ceili(CampaignData.HERO_UPKEEP), "a hero-only army pays HERO_UPKEEP")
	T.eq(_send(c, id, 3).get("kind", ""), "siege_started", "the lone hero besieges Duskhallow")
	for i in 10:
		c._desert(0) # the troops desert (there are none of his)
		c._new_round()
		T.ok(c.army_index(id) >= 0, "round %d: the hero-only army is not disbanded" % i)
		T.eq(c.state.armies[c.army_index(id)].hero, "hero", "round %d: its champion stays" % i)
		T.ok(c.state.armies[c.army_index(id)].regiments.is_empty(), "round %d: still no troops" % i)
	T.eq(c.upkeep(0), ceili(CampaignData.HERO_UPKEEP), "still HERO_UPKEEP after ten rounds")


func test_dismiss_hero_only_when_empty() -> void:
	var c := Campaign.create(1)
	c.state.factions[0].gold = 1000
	var id := c.raise_army(0, "marshal")
	T.eq(c.dismiss_hero(id), true, "a hero-only army is dismissed")
	T.eq(c.army_index(id), -1, "the army is gone")
	var kept := c.raise_army(0, "hero")
	c.transfer(kept, _rid(c.state.cities[0].garrison_regiments, "recruit"), true)
	T.ok(not c.state.armies[c.army_index(kept)].regiments.is_empty(), "it has troops")
	T.eq(c.dismiss_hero(kept), false, "a hero with troops is not dismissed")
	T.ok(c.army_index(kept) >= 0, "the army stays")
	T.eq(c.dismiss_hero(999), false, "no such army")


func test_points_and_sight_follow_the_effect() -> void:
	var c := Campaign.create(1)
	c.state.armies.clear()
	var ranger := c.add_army(0, 9, { spearman = 10 }, "ranger")
	var plain := c.add_army(0, 5, { spearman = 10 }, "hero")
	T.near(
		c.state.armies[c.army_index(ranger)].points,
		CampaignData.ARMY_POINTS + GameData.UNITS.ranger.start.points,
		0.001,
		"the ranger's points effect on its turn points",
	)
	T.eq(c.state.armies[c.army_index(plain)].points, CampaignData.ARMY_POINTS, "a plain hero has the plain points")
	c._new_round()
	T.near(
		c.state.armies[c.army_index(ranger)].points,
		CampaignData.ARMY_POINTS + GameData.UNITS.ranger.start.points,
		0.001,
		"and it comes back each round",
	)
	# sight: from the same far cell, the ranger sees a cell a plain hero does not
	var a := Campaign.create(1)
	a.state.armies.clear()
	a.add_army(0, 5, { }, "ranger")
	var b := Campaign.create(1)
	b.state.armies.clear()
	b.add_army(0, 5, { }, "hero")
	var cell: Vector2i = a.state.armies[0].cell
	var base := Fog.radius(a.grid, cell, CampaignData.SIGHT.army)
	var far := cell + Vector2i(ceili(base) + 1, 0)
	T.ok(a.grid.inside(far), "the test cell is on the map")
	T.eq(a.sees_cell(0, far), true, "the ranger's sight reaches %d cells" % (ceili(base) + 1))
	T.eq(b.sees_cell(0, far), false, "a plain hero's sight does not")


func test_save_v9_round_trip() -> void:
	T.ok(CampaignData.SAVE_VERSION >= 9, "the save version was raised for the champion")
	var c := Campaign.create(1)
	c.state.factions[0].gold = 1000
	var id := c.raise_army(0, "ranger")
	var a: Dictionary = c.state.armies[c.army_index(id)]
	a.champion.level = 3
	a.champion.xp = 260
	a.champion.skills = ["scout_eyes"]
	a.champion.gear = { weapon = "rusted_falchion" }
	a.champion.pack = ["bone_charm"]
	a.champion.pending = 1
	T.eq(SaveGame.save(c.state, "slot1", DIR), OK, "saved")
	var got := SaveGame.load_slot("slot1", DIR)
	T.eq(got.error, "", "it loads")
	T.ok(got.state != null, "it gives a state")
	if got.state == null:
		return
	T.eq(got.state.to_dict(), c.state.to_dict(), "the same state back")
	var back := _army(got.state, id)
	T.eq(back.champion.gear, { weapon = "rusted_falchion" }, "the gear survives")
	T.eq(back.champion.level, 3, "the level survives")
	T.eq(back.champion.skills, ["scout_eyes"], "the skills survive")
	T.eq(back.champion.pending, 1, "a pending pick survives")


func test_save_v8_refused() -> void:
	T.eq(SaveGame.write_file(DIR.path_join("v8.save"), 8, { version = 8, saved_at = 1.0, turn = 1, state = { } }), OK, "a version 8 file")
	var got := SaveGame.load_slot("v8", DIR)
	T.eq(got.state, null, "version 8 gives no state")
	T.eq(got.error, "old_version", "version 8 is refused")
	T.eq(
		SaveGame.message(got.error),
		"This save is from an older version of the game and cannot be loaded.",
		"its plain message",
	)


## Phase 9 Part 2 Task 1: the new record fields, the traits in the effect, and the main hero of each faction.
func test_new_record_has_the_part_2_fields() -> void:
	var rec := Heroes.new_record(GameData.FACTIONS.humans.heroes[0], "Aldric")
	T.eq(rec.main, false, "not a main hero")
	for k: String in ["wounded", "won", "took", "story"]:
		T.eq(rec[k], 0, "%s starts at 0" % k)
	T.eq(rec.traits, [], "no traits")


func test_traits_add_to_the_effect() -> void:
	var rec := Heroes.new_record(GameData.FACTIONS.humans.heroes[0], "Aldric")
	var before: float = Heroes.effect(rec).get("army_dmg", 0.0)
	rec.traits = [{ army_dmg = 0.1 }]
	T.near(Heroes.effect(rec).army_dmg, before + 0.1, 0.0001, "a trait adds to the effect")


func test_start_armies_are_main_and_later_ones_are_not() -> void:
	var c := Campaign.create(1)
	for a: Dictionary in c.state.armies:
		T.eq(a.champion.main, true, "a starting army's hero is the main hero")
	var g := Campaign.from_state(Campaign.generated(7, "small", "humans", 2))
	for f in g.state.factions.size():
		var mine := g.state.armies.filter(func(a: Dictionary) -> bool: return a.faction == f)
		T.eq(mine.size(), 1, "one army a faction at the start")
		T.eq(mine[0].champion.main, true, "a generated start army is main")
	c.state.factions[0].gold = 1000
	var id := c.raise_army(0, "ranger")
	T.eq(c.state.armies[c.army_index(id)].champion.main, false, "a raised army's hero is not")


## A state from version 10 (no new fields): the defaults, and the lowest-id army of each faction is its main hero.
func test_old_champions_get_the_defaults() -> void:
	var c := Campaign.create(1)
	c.state.factions[0].gold = 1000
	c.raise_army(0, "ranger")
	var d := c.state.to_dict()
	for a: Dictionary in d.armies:
		for k: String in ["main", "wounded", "won", "took", "story", "traits"]:
			a.champion.erase(k)
	var back := CampaignState.from_dict(d)
	var seen := { }
	for a: Dictionary in back.armies:
		T.eq(a.champion.traits, [], "traits default")
		T.eq(a.champion.wounded, 0, "wounded default")
		T.eq(a.champion.story, 0, "story default")
		T.eq(a.champion.main, not seen.has(a.faction), "main only the first army of a faction")
		seen[a.faction] = true
	T.eq(CampaignState.from_dict(back.to_dict()).to_dict(), back.to_dict(), "a second load changes nothing")
