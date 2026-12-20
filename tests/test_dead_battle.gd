extends RefCounted
## Phase 8 Part 2 Task 2: the Dead in battle. Fear: a unit block's `fear` is morale a second taken from each living foe
## band with a man within GameData.FEAR_RADIUS of one of its men; undead troops, called troops and engines feel none.
## Raising: a block's `raise` turns men of either side that die within its radius into its side's `raise_key` troop, by
## chance through the sim's seeded rng, and the winner's risen men come back to the campaign as a new regiment.
## Every rule is data (unit fields `fear`, `undead`, `raise`; FACTIONS `raise_key`), read by shared code.


func side(faction: String, units: Dictionary, at: Vector2, hero := "", raise_key := "") -> Dictionary:
	return { faction = faction, controller = "ai", hero = hero, units = units, at = at, raise_key = raise_key }


## A field battle (no waves, so morale is on). The sides start empty: tests spawn the units they want where they want.
func field(a: Dictionary, b: Dictionary, seed := 3, arena := Rect2(0, 0, 400, 400)) -> BattleSim:
	var st := BattleSetup.new()
	st.seed = seed
	st.arena = arena
	st.sides.append(a)
	st.sides.append(b)
	var s := BattleSim.new(st)
	T.ok(s.morale_on, "a field battle without waves has morale")
	return s


## A lone `key` of `side` at `p`: a band of its own.
func lone(s: BattleSim, key: String, side_i: int, p: Vector2) -> SimUnit:
	var u := s.spawn(key, side_i, p)
	s._teleport(u, p)
	return u


## No blows land and nobody moves: the test sees morale (and raising) alone.
func freeze(s: BattleSim) -> void:
	for u in s.units:
		u.dmg = 0.0
		u.speed = 0.0


func kill(s: BattleSim, u: SimUnit) -> void:
	u.hp = 0.0
	s._die(u)


## A field battle with a Rot Cantor raiser (raise radius 15 m, max 30) and `kills` Humans falling round it; the sim runs
## past GameData.RAISE_DELAY so the risen take the field. Same seed, same battle.
func raise_battle(seed: int, kills: int) -> BattleSim:
	var s := field(
		side("humans", { }, Vector2(300, 100)),
		side("dead", { }, Vector2(100, 100), "", "swarm"),
		seed,
	)
	lone(s, "rot_cantor", 1, Vector2(100, 100))
	var foes: Array[SimUnit] = []
	for i in kills:
		foes.append(lone(s, "spearman", 0, Vector2(100 + (i % 5) * 2.0, 100 + (i / 5) * 2.0)))
	freeze(s)
	for f in foes:
		kill(s, f)
	for i in ceili(GameData.RAISE_DELAY / BattleSim.STEP) + 3:
		s.step()
	return s


## The data: every Dead troop is undead, its infantry and heroes cause fear, its Rot Cantor and heroes raise the fallen.
func test_the_dead_fields_are_data() -> void:
	T.eq(GameData.FACTIONS.dead.raise_key, "swarm", "the Dead bring the fallen back as Swarm")
	for k: String in GameData.UNITS:
		var u: Dictionary = GameData.UNITS[k]
		if u.get("faction", "") != "dead" or u.get("cls", "") in ["structure"]:
			continue
		T.ok(u.get("undead", false), "%s is undead (immune to fear)" % k)
		if u.cls == "inf" or u.cls == "hero":
			T.ok(float(u.get("fear", 0.0)) > 0.0, "%s causes fear" % k)
	T.ok(GameData.UNITS.rot_cantor.raise.radius > 0.0 and GameData.UNITS.rot_cantor.raise.max > 0, "the Rot Cantor raises")
	for k in ["cairn_lord", "pale_herald", "grave_warden"]:
		T.ok(GameData.UNITS[k].raise.max > 0, "%s raises" % k)
	T.ok(GameData.fear_immune({ undead = true }), "undead are immune")
	T.ok(GameData.fear_immune({ summoned = true }), "called troops are immune")
	T.ok(GameData.fear_immune({ engine = true }), "engines are immune")
	T.ok(not GameData.fear_immune({ cls = "inf" }), "an ordinary troop is not")


## A band next to Ghouls loses morale; the same band next to Humans does not (the Ghouls' `fear`, the Humans' none).
func test_fear_drains_a_foe_band() -> void:
	var s := field(side("humans", { }, Vector2(100, 100)), side("dead", { }, Vector2(300, 100)))
	var near_dead := lone(s, "spearman", 0, Vector2(100, 100))
	var near_human := lone(s, "spearman", 0, Vector2(300, 100))
	lone(s, "swarm", 1, Vector2(108, 100)) # 8 m: inside FEAR_RADIUS
	lone(s, "spearman", 1, Vector2(308, 100)) # a Humans band: no fear
	freeze(s)
	for i in 60: # 2 s: ten morale steps
		s.step()
	var dead_band: Dictionary = s.sides[0].bands[near_dead.band]
	var human_band: Dictionary = s.sides[0].bands[near_human.band]
	T.ok(dead_band.morale < dead_band.max_morale, "the band by the Ghouls lost morale")
	T.eq(human_band.morale, human_band.max_morale, "the band by the Humans lost none")
	T.ok(dead_band.morale < human_band.morale, "fear drains faster than no fear")
	T.near(
		dead_band.max_morale - dead_band.morale,
		10 * GameData.UNITS.swarm.fear * BattleSim.THINK_EVERY * BattleSim.STEP * GameData.MORALE.loss_scale,
		0.01,
		"fear x the ten morale steps of 2 s x MORALE.loss_scale (BUG-20)",
	)


## A Dead band next to a Dead band takes no fear: the undead feel none (design Ruling 5).
func test_a_dead_band_takes_no_fear() -> void:
	var s := field(side("dead", { }, Vector2(100, 100)), side("dead", { }, Vector2(300, 100)))
	lone(s, "swarm", 0, Vector2(100, 100))
	var foe := lone(s, "swarm", 1, Vector2(108, 100))
	freeze(s)
	for i in 60:
		s.step()
	var bd: Dictionary = s.sides[1].bands[foe.band]
	T.eq(bd.morale, bd.max_morale, "an undead band feels no fear from another")


## A Rot Cantor near the dying brings some of them back as Swarm, no more than its `raise.max`.
func test_a_raiser_brings_the_fallen_back_as_swarm() -> void:
	var s := raise_battle(7, 20)
	var raised := s.result().raised[1]
	T.ok(raised > 0, "some of the fallen rose (%d of 20)" % raised)
	T.ok(raised <= int(GameData.UNITS.rot_cantor.raise.max), "at most the raiser's max (%d)" % raised)
	T.eq(s.result().raised[0], 0, "the Humans raised none")
	var risen := 0
	for u in s.units:
		if u.raised:
			T.eq(u.key, "swarm", "a risen man is the raise_key troop")
			risen += 1 if not u.dead else 0
	T.eq(risen, raised, "the raised are the living Swarm")


## The sim stays deterministic: the same seed raises the same men (through the sim's own rng).
func test_the_same_seed_raises_the_same() -> void:
	var a := raise_battle(11, 20)
	var b := raise_battle(11, 20)
	T.ok(a.result().raised[1] > 0, "the seed raises someone")
	T.eq(a.result().raised[1], b.result().raised[1], "same seed, same raised count")
	T.eq(a.state_hash(), b.state_hash(), "same seed, same state")


## A battle the Dead win hands the risen men to the winner's first army; the loser's raised are lost.
func test_the_campaign_adds_the_winners_raised_not_the_losers() -> void:
	var c := Campaign.create(1)
	var humans_id := 0 # the Humans' start army (CampaignData.START)
	var dead_id := c.add_army(1, 4, { swarm = 100 }) # the Dead hold the road stop
	c.state.armies[c.army_index(humans_id)].points = CampaignData.ARMY_POINTS * 30.0
	T.eq(c.move_to_node(humans_id, 4).get("kind"), "field", "the march starts a field battle")
	var st := c.battle_setup(1.0)
	var r := BattleResult.new()
	r.winner = 1 # the Dead hold (side 1 is the defender)
	r.survivors = [{ spearman = 40 }, { swarm = 100 }]
	r.losses = [{ }, { }]
	r.regiment_losses = [{ }, { }]
	r.raised = [7, 12] # the Humans raised 7 too: the loser's are lost
	var h := c.state.armies[c.army_index(humans_id)]
	var d := c.state.armies[c.army_index(dead_id)]
	var h_before := Regiments.counts(h.regiments)
	var d_before := Regiments.counts(d.regiments)
	c.apply_result(st, r)
	T.eq(Regiments.counts(d.regiments).get("swarm", 0) - d_before.get("swarm", 0), 12, "the winner gained the raised")
	T.eq(Regiments.counts(h.regiments), h_before, "the loser gained none")


## The setup carries the faction's raise_key to the sim (Campaign._base_setup), so a campaign battle can raise.
func test_the_campaign_setup_carries_the_raise_key() -> void:
	var c := Campaign.create(1)
	c.add_army(1, 4, { swarm = 100 })
	c.state.armies[c.army_index(0)].points = CampaignData.ARMY_POINTS * 30.0
	c.move_to_node(0, 4)
	var st := c.battle_setup(1.0)
	T.eq(st.sides[1].get("raise_key", ""), "swarm", "the Dead side's raise_key")
	T.eq(st.sides[0].get("raise_key", ""), "", "the Humans' none")


## Audit BUG-27: a destroyed engine or a fallen hero is never raised.
func test_no_engine_or_hero_rises() -> void:
	var s := field(
		side("humans", { }, Vector2(300, 100)),
		side("dead", { }, Vector2(100, 100), "", "swarm"),
		7,
	)
	lone(s, "rot_cantor", 1, Vector2(100, 100))
	var dead: Array[SimUnit] = [lone(s, "mangonel", 0, Vector2(102, 100)), lone(s, "ram", 0, Vector2(104, 100))]
	freeze(s)
	for u in dead:
		kill(s, u)
	T.eq(s._raises.size(), 0, "nothing queued to rise")
	T.eq(s.result().raised[1], 0, "none raised")


## Audit BUG-27: with the side's hero dead or absent the risen fight (charge) instead of idling in a Follow band.
func test_the_risen_charge_when_no_hero_lives() -> void:
	var s := raise_battle(7, 20)
	var bands := { }
	for u in s.units:
		if u.raised and not u.dead:
			bands[u.band] = s.sides[1].bands[u.band].order
	T.ok(not bands.is_empty(), "setup: some rose")
	for b in bands:
		T.eq(bands[b], BattleSim.Order.CHARGE, "band %d charges" % b)
