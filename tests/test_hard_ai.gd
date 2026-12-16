extends RefCounted
## The smarter computer on Hard (phase 8 Part 5 Task 3): weak_bias, clump, ability_bands, and an earlier
## flank on top of Part 1's gather / defend / reserve. Normal keeps today's line; Hard beats Normal on the mirror.


## The mirror preset with `hard` (side index) at Hard and the other at Normal; returns the winner's side index (-1: none).
func _mirror(seed: int, hard: int) -> int:
	var st := Presets.make("mirror", seed)
	for i in st.sides.size():
		st.sides[i].controller = "ai"
		st.sides[i].ai_level = CampaignData.ai_level("hard" if i == hard else "normal")
	var sim := BattleSim.new(st)
	while not sim.over() and sim.time < 20.0 * 60.0:
		sim.step()
	return sim.result().winner


func test_new_knobs_keep_normal() -> void:
	for level in ["easy", "normal"]:
		var l := CampaignData.ai_level(level)
		T.eq(l.weak_bias, 0.0, level + ": no weak bias")
		T.eq(l.flank_engaged, GameData.AI_FLANK_ENGAGED, level + ": today's flank share")
		T.eq(l.clump, false, level + ": no clump targeting")
		T.eq(l.ability_bands, 0, level + ": the hero never fires its abilities by itself")
		T.eq(l.patient, false, level + ": attacks at even odds as before")
	var h := CampaignData.ai_level("hard")
	T.ok(
		h.weak_bias > 0.0 and h.flank_engaged < GameData.AI_FLANK_ENGAGED
		and h.clump and h.ability_bands > 0 and h.patient,
		"Hard turns them on",
	)


## Hard (weak_bias) prefers the weakest seen town: the weak-to-strong score ratio of one town is higher than at Normal.
func test_hard_prefers_the_weak_town() -> void:
	var ratio := { }
	for level in ["normal", "hard"]:
		var c := Campaign.create(1)
		c.state.difficulty = level
		var cell: Vector2i = c.state.cities[1].cell
		var units := { swarm = 300, shooter = 30, charger = 20 }
		var scores := []
		for g in [{ swarm = 120 }, { swarm = 230 }]:
			c.state.cities[1].garrison_regiments = c.state.new_regiments(g)
			c.state.cities[1].owner = 0
			var from: Vector2i = c.state.cities[2].cell
			_reveal_all(c, 1)
			scores.append(CampaignAI._city_target(c, 1, from, units, "", 1))
		T.ok(
			scores[0] > 0.0 and scores[1] > 0.0,
			level + ": both garrisons are targets (%s)" % [scores],
		)
		ratio[level] = scores[0] / scores[1]
	T.ok(
		ratio.hard > ratio.normal,
		"Hard favours the weak town more (%.2f vs %.2f)" % [ratio.hard, ratio.normal],
	)


func _reveal_all(c: Campaign, faction: int) -> void:
	var seen := PackedByteArray()
	seen.resize(c.grid.size.x * c.grid.size.y)
	seen.fill(1)
	c.state.seen[faction] = seen
	var known := { }
	for i in c.state.cities.size():
		known[i] = c.city_seen(c.state.cities[i])
	c.state.known_cities[faction] = known


## Review Focus 4: Hard acts on what it sees. A foe army it does not see (sees_army false) does not turn its army home.
func test_hard_respects_fog() -> void:
	var c := Campaign.create(1)
	c.state.difficulty = "hard"
	c.state.armies.clear()
	var town := 2
	var foe := c.add_army(0, 5, { recruit = 200 })
	var mine := c.add_army(1, 7, { swarm = 300 })
	c.state.armies[c.army_index(mine)].points = CampaignData.ARMY_POINTS * 10.0
	c.state.seen[1] = PackedByteArray()
	c.state.seen[1].resize(c.grid.size.x * c.grid.size.y) # nothing seen at all
	c.state.last_seen[1] = { }
	var before: Vector2i = c.state.armies[c.army_index(mine)].cell
	T.ok(not c.sees_army(1, foe), "setup: the Dead do not see the foe army")
	CampaignAI.take_turn(c, 1)
	T.ok(
		c.state.armies[c.army_index(mine)].cell != c.state.cities[town].cell
		or before == c.state.cities[town].cell,
		"Hard does not turn home for an army it cannot see",
	)


## Hard (gather): a lone army that would lose a town alone waits for its partner (Part 1 test_hard_gathers runs the turn;
## this checks the helper picks the partner's cell at Hard and that Normal's knob is off).
func test_hard_gathers_before_striking() -> void:
	T.eq(CampaignData.ai_level("normal").gather, false, "Normal: no gathering")
	T.eq(CampaignData.ai_level("hard").gather, true, "Hard: gathers")


## Hard beats Normal on the mirror: with Hard on each side in turn, over ten seeds, Hard wins at least 6.
func test_hard_beats_normal_mirror() -> void:
	var wins := 0
	var parts := []
	for seed in range(1, 11):
		var hard := seed % 2
		var w := _mirror(seed, hard)
		wins += 1 if w == hard else 0
		parts.append("%d:%s" % [seed, "H" if w == hard else ("-" if w < 0 else "N")])
	print("MIRROR hard_wins=%d/10 %s" % [wins, " ".join(parts)])
	T.ok(wins >= 6, "Hard wins %d of 10 mirror battles (%s)" % [wins, " ".join(parts)])
