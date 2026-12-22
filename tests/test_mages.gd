extends RefCounted
## Phase 7 Task 4 (Ruling 10): mages heal, steady, burn and curse (BattleSim._cast), and Review Focus 1 and 2.


## An empty field battle; tests spawn what they need where they need it. Both sides are "human" so no computer orders.
func _sim() -> BattleSim:
	var st := BattleSetup.new()
	st.seed = 1
	st.sides = [
		{ faction = "humans", controller = "human", hero = "", units = { }, at = Vector2(40, 50) },
		{ faction = "dead", controller = "human", hero = "", units = { }, at = Vector2(120, 50) },
	]
	return BattleSim.new(st)


func _at(s: BattleSim, key: String, side: int, x: float, y := 50.0, share := 1.0) -> SimUnit:
	var u := s.spawn(key, side, Vector2(x, y))
	u.hp = u.max_hp * share
	return u


## The grids the spell search reads, as a step builds them first.
func _cast(s: BattleSim, m: SimUnit) -> bool:
	s._build_grids()
	return s._cast(m)


## A number as the descs write it: 8, 3.5, 0.75.
static func _num(x: float) -> String:
	return str(int(x)) if x == floorf(x) else str(x)


func _power(key: String) -> float:
	return GameData.dmg_of(GameData.UNITS[key])


func test_every_spell_is_whole_and_has_its_mage() -> void:
	for k: String in GameData.SPELLS:
		var d: Dictionary = GameData.SPELLS[k]
		for f in ["name", "kind", "targets", "radius", "effect", "friendly", "morale", "colour", "ai_dps", "desc"]:
			T.ok(d.has(f), "%s has %s" % [k, f])
		T.ok(d.kind in ["heal", "buff", "area", "curse", "summon"], "%s kind" % k)
		if d.kind == "summon": # Task 13d: what it calls, how many, how often
			T.ok(GameData.UNITS.get(d.unit, { }).get("summoned", false), "%s calls a summoned troop" % k)
			T.ok(d.count >= 1 and d.max_alive >= d.count and d.uses >= 0 and d.near > 0.0, "%s numbers" % k)
			T.ok(d.desc.contains("%d m" % d.near), "%s desc names its distance" % k)
		T.ok(d.effect == "" or GameData.EFFECTS.has(d.effect), "%s effect exists" % k)
		if d.radius > 0.0:
			T.ok(d.desc.contains("%s m" % _num(d.radius)), "%s desc names its radius" % k)
		if d.effect != "":
			T.ok(d.desc.contains("%d s" % GameData.EFFECTS[d.effect].time), "%s desc names its time" % k)
	for u: String in GameData.UNITS:
		var b: Dictionary = GameData.UNITS[u]
		if b.has("spell"):
			T.ok(GameData.SPELLS.has(b.spell), "%s spell exists" % u)
			T.ok(b.cls == "mage" or b.sub == "horn", "%s is a mage (or the Beasts' Horn-Caller, an infantry troop with a horn)" % u)
	T.ok(GameData.SPELLS.mend.desc.contains("%d " % GameData.SPELLS.mend.targets), "mend desc names its targets")
	T.ok(GameData.SPELLS.grave_fire.desc.contains("x%s" % _num(GameData.SPELLS.grave_fire.friendly)), "own share")
	T.ok(GameData.SPELLS.ash_storm.desc.contains("-%s morale" % _num(GameData.SPELLS.ash_storm.morale)), "morale")
	T.ok(GameData.SPELLS.rot.desc.contains("x%s" % _num(GameData.EFFECTS.rot.dmg)), "rot dmg")
	T.ok(GameData.SPELLS.rot.desc.contains("x%s" % _num(GameData.EFFECTS.rot.dmg_taken)), "rot dmg_taken")


func test_mend_heals_the_three_most_wounded_in_reach_and_caps_at_max() -> void:
	var s := _sim()
	var m := _at(s, "lamp_sister", 0, 50)
	var a := _at(s, "spearman", 0, 55, 50.0, 0.5)
	var b := _at(s, "spearman", 0, 56, 50.0, 0.6)
	var c := _at(s, "spearman", 0, 57, 50.0, 0.7)
	var d := _at(s, "spearman", 0, 58, 50.0, 0.8)
	var e := _at(s, "spearman", 0, 59, 50.0, 0.96) # above 0.95: not wounded enough
	var far := _at(s, "spearman", 0, 50.0 + m.reach + 5.0, 50.0, 0.1)
	var gone := _at(s, "spearman", 0, 52, 50.0, 0.05)
	s._die(gone)
	var gone_hp := gone.hp
	var before := [a.hp, b.hp, c.hp, d.hp, e.hp, far.hp]
	T.ok(_cast(s, m), "cast")
	var p := _power("lamp_sister")
	T.near(a.hp, before[0] + p, 0.001, "the most wounded")
	T.near(b.hp, before[1] + p, 0.001, "the second")
	T.near(c.hp, before[2] + p, 0.001, "the third")
	T.eq(d.hp, before[3], "the fourth waits")
	T.eq(e.hp, before[4], "above 95 %: untouched")
	T.eq(far.hp, before[5], "out of reach")
	T.ok(gone.dead and gone.hp == gone_hp, "the dead stay dead")
	var s2 := _sim()
	var m2 := _at(s2, "lamp_sister", 0, 50)
	var nearly := _at(s2, "spearman", 0, 55)
	nearly.max_hp = _power("lamp_sister") * 10.0 # a small troop, so a wound under 95 % is less than one heal
	nearly.hp = nearly.max_hp * 0.925
	_cast(s2, m2)
	T.eq(nearly.hp, nearly.max_hp, "never above full health")


func test_mend_heals_the_captain_but_never_an_engine() -> void:
	var s := _sim()
	var m := _at(s, "lamp_sister", 0, 50)
	var cap := _at(s, "hero", 0, 55, 50.0, 0.9)
	var eng := _at(s, "spearman", 0, 56, 50.0, 0.1)
	eng.engine = true
	var before := eng.hp
	T.ok(_cast(s, m), "cast")
	T.ok(cap.hp > cap.max_hp * 0.9, "the Captain is mended")
	T.eq(eng.hp, before, "an engine is not")


func test_mend_never_touches_a_structure() -> void:
	var s := BattleSim.new(Presets.make("defence", 1)) # the humans (side 0) hold the gate
	s.gate.hp *= 0.5
	var before := s.gate.hp
	var m := s.spawn("lamp_sister", s.defender, s.gate.pos + Vector2(-6, 0))
	_cast(s, m)
	T.eq(s.gate.hp, before, "the gate is not mended")


func test_a_mage_with_nobody_to_mend_waits_and_looks_again() -> void:
	var s := _sim()
	var m := _at(s, "lamp_sister", 0, 50)
	_at(s, "spearman", 0, 55)
	T.ok(not _cast(s, m), "nobody wounded: no cast")
	T.eq(m.cooldown, GameData.SPELL_WAIT, "looks again after SPELL_WAIT")


func test_steadfast_reaches_only_own_troops_in_the_circle() -> void:
	var s := _sim()
	var m := _at(s, "chaplain", 0, 50)
	var front := _at(s, "spearman", 0, 66) # in reach, nearest the foe
	var mate := _at(s, "spearman", 0, 60) # 6 m from it: in the circle
	var back := _at(s, "spearman", 0, 55) # 11 m from it: outside
	var foe := _at(s, "swarm", 1, 70) # in the circle, but a foe
	_at(s, "swarm", 1, 100)
	T.ok(_cast(s, m), "cast")
	T.ok(front.fx.has("steadfast"), "the troop nearest the foe")
	T.ok(mate.fx.has("steadfast"), "an own troop in the circle")
	T.ok(not back.fx.has("steadfast"), "outside the circle")
	T.ok(not foe.fx.has("steadfast"), "never a foe")
	T.ok(not m.fx.has("steadfast"), "the chaplain is 16 m off")
	T.eq(front.fx_armour, GameData.EFFECTS.steadfast.armour, "+1 armour")
	T.eq(front.fx_morale, GameData.EFFECTS.steadfast.morale_loss, "half the morale loss")
	T.eq(m.cooldown, m.attack_time, "waits its attack time")


func test_grave_fire_hits_both_sides_in_the_circle_own_at_half() -> void:
	var s := _sim()
	var m := _at(s, "corpse_candle", 1, 100)
	var f1 := _at(s, "spearman", 0, 70) # the nearest foe: the blast lands its radius (3.25 m) beyond it, at x 66.75
	var f2 := _at(s, "spearman", 0, 68)
	var f3 := _at(s, "spearman", 0, 69, 52.0)
	var own := _at(s, "swarm", 1, 64.5)
	var out := _at(s, "spearman", 0, 60) # 6.75 m off the centre
	var behind := _at(s, "swarm", 1, 72) # own, between the mage and the foe: outside
	var hp := [f1.hp, f2.hp, f3.hp, own.hp, out.hp, behind.hp]
	var mo: float = s.sides[0].bands[f2.band].morale # phase E Task 5: morale on the band (each lone spearman one)
	T.ok(_cast(s, m), "cast: 1 own against 3 foes")
	var p := _power("corpse_candle")
	T.near(f1.hp, hp[0] - p, 0.001, "the centre burns")
	T.near(f2.hp, hp[1] - p, 0.001, "a foe in the circle")
	T.near(f3.hp, hp[2] - p, 0.001, "another")
	T.near(own.hp, hp[3] - p * GameData.SPELLS.grave_fire.friendly, 0.001, "own troops x0.5")
	T.eq(out.hp, hp[4], "outside the circle")
	T.eq(behind.hp, hp[5], "own men in front of the foe are spared")
	T.near(
		s.sides[0].bands[f2.band].morale,
		mo - GameData.SPELLS.grave_fire.morale * GameData.MORALE.loss_scale,
		0.001,
		"each foe band hit is shaken once",
	)
	T.eq(m.cooldown, m.attack_time, "waits its attack time")


func test_grave_fire_waits_with_as_many_own_troops_as_foes() -> void:
	var s := _sim()
	var m := _at(s, "corpse_candle", 1, 100)
	var f1 := _at(s, "spearman", 0, 70)
	_at(s, "spearman", 0, 69)
	_at(s, "swarm", 1, 66)
	_at(s, "swarm", 1, 66, 51.5)
	var before := f1.hp
	T.ok(not _cast(s, m), "2 own, 2 foes: no cast")
	T.eq(f1.hp, before, "nobody burns")
	T.eq(m.cooldown, GameData.SPELL_WAIT, "waits SPELL_WAIT")


func test_grave_fire_hits_only_the_level_of_its_centre() -> void:
	var s := _sim()
	var m := _at(s, "corpse_candle", 1, 100)
	var ground := _at(s, "spearman", 0, 70)
	var up := _at(s, "spearman", 0, 69) # stands on a wall-top above the blast (farther from the mage: not the centre)
	s._wall[up.id] = 1
	var before := up.hp
	T.ok(_cast(s, m), "cast")
	T.ok(ground.hp < ground.max_hp, "the ground burns")
	T.eq(up.hp, before, "the wall-top over it does not")


func test_spells_ignore_armour_and_counters_but_not_forest_or_loose() -> void:
	var s := _sim()
	var m := _at(s, "rot_cantor", 1, 100)
	var t := _at(s, "rider", 0, 70) # cavalry, armoured: no counter, no armour against a spell
	t.armour = 3
	var before := t.hp
	_cast(s, m)
	T.near(t.hp, before - _power("rot_cantor"), 0.001, "full power through armour 3")
	var s2 := _sim()
	var m2 := _at(s2, "rot_cantor", 1, 100)
	var t2 := _at(s2, "rider", 0, 70)
	t2.mods = GameData.TERRAIN.forest
	t2.shape = "loose"
	before = t2.hp
	_cast(s2, m2)
	T.near(
		t2.hp,
		before - _power("rot_cantor") * GameData.TERRAIN.forest.ranged_in * GameData.SHAPES.loose.ranged_in,
		0.001,
		"forest and loose order blunt it as an arrow",
	)


func test_rot_takes_the_captain_first_then_the_most_health_and_skips_the_rotting() -> void:
	var s := _sim()
	var m := _at(s, "rot_cantor", 1, 100)
	var spear := _at(s, "spearman", 0, 70)
	var rider := _at(s, "rider", 0, 72)
	var cap := _at(s, "hero", 0, 66)
	var p := _power("rot_cantor")
	var hp := cap.hp
	T.ok(_cast(s, m), "first cast")
	T.near(cap.hp, hp - p, 0.001, "the Captain first")
	T.ok(cap.fx.has("rot"), "the Captain rots")
	T.eq(cap.fx_dmg, GameData.EFFECTS.rot.dmg, "deals x0.75")
	T.eq(cap.fx_taken, GameData.EFFECTS.rot.dmg_taken, "takes x1.25")
	_cast(s, m)
	T.ok(spear.fx.has("rot") and not rider.fx.has("rot"), "then the most max health that is not rotting")
	_cast(s, m)
	T.ok(rider.fx.has("rot"), "then the next")
	hp = cap.hp
	T.ok(_cast(s, m), "everyone rots: the best again")
	T.near(cap.hp, hp - p * GameData.EFFECTS.rot.dmg_taken, 0.001, "the Captain, who takes x1.25 now")


func test_a_mage_casts_at_its_attack_time_not_faster() -> void:
	var s := _sim()
	var m := _at(s, "lamp_sister", 0, 50)
	_at(s, "spearman", 0, 55, 50.0, 0.2)
	var at: Array[int] = []
	for i in 200:
		s.step()
		for e in s.events:
			if e.kind == "spell" and e.caster == m.id:
				at.append(i)
	T.ok(at.size() >= 3, "it casts: %s" % [at])
	for k in range(1, at.size()):
		var gap := at[k] - at[k - 1]
		T.ok(gap >= 60 and gap <= 61, "2 s between casts: %d steps" % gap)


func test_a_routed_mage_does_not_cast() -> void:
	var s := _sim()
	var m := _at(s, "lamp_sister", 0, 50)
	_at(s, "spearman", 0, 55, 50.0, 0.2)
	_at(s, "swarm", 1, 120)
	s._build_grids()
	s._rout(m)
	for i in 60:
		s.step()
		for e in s.events:
			T.ok(not (e.kind == "spell" and e.caster == m.id), "a runner casts nothing")


func test_a_mage_on_a_wall_top_casts_from_it() -> void:
	var st := Presets.make("defence", 1) # the humans hold the town: their mages take the wall posts
	st.sides[0].units.lamp_sister = 2
	var s := BattleSim.new(st)
	var m: SimUnit = null
	for u in s.units:
		if u.key == "lamp_sister":
			m = u
			break
	T.ok(m != null and m.on_wall, "a lamp sister on the wall")
	for u in s.units:
		if u.side == s.defender and u.on_wall and u != m and u.pos.distance_to(m.pos) < 10.0:
			u.hp = u.max_hp * 0.5
	var cast := false
	for i in 30:
		s.step()
		for e in s.events:
			cast = cast or (e.kind == "spell" and e.caster == m.id)
	T.ok(cast, "it casts from the wall-top")
	T.ok(m.on_wall, "and stays there")


func test_a_healer_under_charge_follows_the_fight_but_never_charges() -> void:
	var s := _sim()
	var m := _at(s, "lamp_sister", 0, 40)
	var ally := _at(s, "spearman", 0, 70)
	_at(s, "swarm", 1, 90)
	s.give_order(0, "mage", BattleSim.Order.CHARGE)
	s.step()
	T.eq(m.mode, BattleSim.Mode.FORMATION, "walks to a place, not at the foe")
	T.near(m.slot.distance_to(ally.pos), m.reach * 0.5, 0.5, "half its reach from the troop nearest the foe")
	T.ok(m.slot.x < ally.pos.x, "on its own side of it")


func test_cavalry_hunts_mages() -> void:
	var s := _sim()
	var m := _at(s, "lamp_sister", 0, 50)
	var sp := _at(s, "spearman", 0, 50, 60.0)
	T.eq(s._is_rng[m.id], 1, "a mage counts as a shooter for the riders' preference")
	T.eq(s._is_rng[sp.id], 0, "a spearman does not")


func test_the_computer_counts_a_mage_by_its_spell() -> void:
	var s := _sim()
	var m := _at(s, "corpse_candle", 1, 100)
	T.near(SideAI._dps(m), GameData.SPELLS.grave_fire.ai_dps * GameData.AI_CLASS_DPS.mage, 0.0001, "ai_dps")


## Review Focus 1: mages of all four kinds and the war cry in one battle, the same seed twice, the same state.
func test_same_seed_with_every_mage_and_the_cry_is_the_same() -> void:
	var h := []
	for r in 2:
		var sim := BattleSim.new(Presets.make("roster", 1))
		for i in 1500:
			if i == 100 or i == 900:
				sim.use_ability(0)
			sim.step()
		h.append(sim.state_hash())
	T.eq(h[0], h[1], "same seed, same state")


func test_the_roster_battle_casts_every_spell() -> void:
	var sim := BattleSim.new(Presets.make("roster", 1))
	for d in sim.sides:
		d.controller = "ai"
	var seen := { }
	for i in 2400:
		sim.step()
		for e in sim.events:
			if e.kind == "spell":
				seen[e.spell] = true
	var cast := { } # the spells of the troops in the battle (the roster preset holds the Humans and the Dead)
	for u in sim.units:
		if u.mage:
			cast[u.spell] = true
	T.ok(cast.size() >= 4, "the roster's mages: %s" % str(cast.keys()))
	for k: String in cast:
		T.ok(seen.has(k), "%s was cast in 80 s" % k)


func test_a_rotting_unit_that_dies_leaves_the_effect_list() -> void:
	var s := _sim()
	var m := _at(s, "rot_cantor", 1, 100)
	var t := _at(s, "spearman", 0, 70)
	_cast(s, m)
	T.ok(s._fx_units.has(t), "carries rot")
	s._die(t)
	s.step()
	T.ok(not s._fx_units.has(t), "gone after its death")


## Review of Task 4: a foe inside min_reach must not stop a mage's spell (it stabbed for 2 forever before).
func test_a_mage_in_melee_casts_before_it_stabs() -> void:
	var s := _sim()
	var m := _at(s, "rot_cantor", 1, 100)
	var foe := _at(s, "spearman", 0, 102)
	foe.speed = 0.0
	var cast := false
	for i in 30:
		s.step()
		for e in s.events:
			cast = cast or (e.kind == "spell" and e.caster == m.id)
	T.ok(cast, "the cantor curses the man beside it")
	T.ok(foe.fx.has("rot"), "the man rots")


## Review of Task 4: an area or curse spell from the ground never reaches through a standing wall (flat, as a Hexer).
func test_area_and_curse_do_not_pass_a_standing_wall() -> void:
	var siege := preload("res://tests/test_siege.gd")
	for key in ["corpse_candle", "rot_cantor"]:
		var s: BattleSim = siege.new().custom({ key: 1 }, { swarm = 1 }, Vector2.ZERO, Vector2.ZERO)
		var m := s.units[0]
		var t := s.units[1]
		var x := s.inner.position.x
		var y := s.gate_rect.get_center().y - 30.0
		m.pos = Vector2(x - siege.WALL_T - 10.0, y)
		t.pos = Vector2(x + 10.0, y)
		var before := t.hp
		T.ok(s.over_wall(m, t), "%s: the wall stands between them" % key)
		T.ok(not _cast(s, m), "%s does not cast through the wall" % key)
		T.eq(t.hp, before, "%s: the man inside is untouched" % key)


# ---------- phase 7 Task 13d: the Cult (The Sallow Covenant, Ruling 1b) ----------

const CULT := [
	"zealot",
	"flagellant",
	"ashguard",
	"pyre_warden",
	"slinger",
	"penitent_xbow",
	"pyre_priest",
	"veiled_seer",
	"ember_mother",
	"fiend_caller",
	"horror_binder",
	"ash_fiend",
	"bound_horror",
	"martyr_ram",
]


## The summoned troops of `s` alive now that `caster` called.
static func _called(s: BattleSim, caster: SimUnit) -> Array[SimUnit]:
	var out: Array[SimUnit] = []
	for u in s.units:
		if u.summoned and u.summoner == caster.id and not u.dead:
			out.append(u)
	return out


## Casts now and steps once, so the called troops stand on the field (they arrive at the start of the next step).
func _cast_and_step(s: BattleSim, m: SimUnit) -> bool:
	var done := _cast(s, m)
	s.step()
	m.cooldown = 99.0 # the test casts by hand, the sim must not cast again meanwhile
	return done


func test_the_cult_roster_is_data() -> void:
	var f: Dictionary = GameData.FACTIONS.cult
	T.eq(f.name, "The Sallow Covenant", "name")
	T.ok(f.get("campaign", true), "a campaign faction since phase 8 Part 4")
	T.eq(
		f.recruits,
		[["zealot", "slinger"], ["pyre_priest", "veiled_seer", "ember_mother"], ["fiend_caller", "horror_binder"], ["martyr_ram"]],
		"hired lists (Ruling 1b)",
	)
	var mine: Array[String] = []
	for k: String in GameData.UNITS:
		if GameData.UNITS[k].get("faction", "") == "cult" and GameData.UNITS[k].cls != "hero": # the heroes are in `heroes`
			mine.append(k)
	mine.sort()
	var want: Array[String] = []
	want.assign(CULT)
	want.sort()
	T.eq(mine, want, "the fourteen types")
	for k: String in CULT:
		var d: Dictionary = GameData.UNITS[k]
		T.ok(d.cls != "cav", "%s: no cavalry" % k)
		T.eq(d.get("summoned", false), k in ["ash_fiend", "bound_horror"], "%s: summoned only the demons" % k)
		if d.get("summoned", false):
			T.ok(not d.has("recruit") and not d.has("cost"), "%s is never hired" % k)
		for n: String in d.get("next", []):
			T.eq(GameData.UNITS[n].faction, "cult", "%s: same faction" % n)
			T.eq(GameData.UNITS[n].tier, d.tier + 1, "%s: one tier up from %s" % [n, k])
	var value := {
		zealot = 25, flagellant = 60, ashguard = 60, pyre_warden = 120, slinger = 18, penitent_xbow = 48,
		pyre_priest = 90, veiled_seer = 80, ember_mother = 80, fiend_caller = 100, horror_binder = 200, martyr_ram = 130,
	}
	for k: String in value:
		T.eq(Campaign.unit_value(k), value[k], "%s value" % k)
	T.eq(GameData.SPELLS.ash_storm.friendly, 1.0, "the Cult burns its own")
	T.eq(f.heroes, ["pyre_marshal", "ash_prophet", "veil_mother", "chain_warden"], "four heroes, the Marshal first")


func test_a_fiend_caller_never_has_more_than_max_alive_of_its_own() -> void:
	var s := _sim()
	var m := _at(s, "fiend_caller", 0, 50)
	_at(s, "spearman", 1, 100) # 50 m off: within the 60 m a summoner waits for
	var sp: Dictionary = GameData.SPELLS.call_fiends
	T.ok(_cast_and_step(s, m), "first call")
	T.eq(_called(s, m).size(), sp.count, "count fiends")
	for f in _called(s, m):
		T.eq(f.side, 0, "on its side")
		T.eq(f.key, sp.unit, "Ash Fiends")
		T.ok(f.pos.distance_to(m.pos) <= sp.radius + 2.0, "beside the caster")
	T.ok(_cast_and_step(s, m), "second call")
	T.eq(_called(s, m).size(), sp.max_alive, "max_alive")
	T.ok(not _cast_and_step(s, m), "a third call finds max_alive alive: nothing")
	T.eq(_called(s, m).size(), sp.max_alive, "still max_alive")
	s._die(_called(s, m)[0])
	T.ok(_cast_and_step(s, m), "one fell: it calls again")
	T.eq(_called(s, m).size(), sp.max_alive, "back to max_alive, never more")


func test_a_summoner_waits_for_a_foe_within_its_distance() -> void:
	var s := _sim()
	var m := _at(s, "fiend_caller", 0, 20)
	_at(s, "spearman", 1, 20.0 + GameData.SPELLS.call_fiends.near + 10.0)
	T.ok(not _cast_and_step(s, m), "the foe is too far: no call")
	T.eq(_called(s, m).size(), 0, "nobody")


func test_the_horror_binder_casts_once() -> void:
	var s := _sim()
	var m := _at(s, "horror_binder", 0, 50)
	_at(s, "spearman", 1, 100)
	T.ok(_cast_and_step(s, m), "the binding")
	T.eq(_called(s, m).size(), 1, "one Bound Horror")
	T.eq(_called(s, m)[0].key, "bound_horror", "the Horror")
	s._die(_called(s, m)[0])
	T.ok(not _cast_and_step(s, m), "once per battle: never again")
	T.eq(_called(s, m).size(), 0, "no second Horror")


func test_a_side_with_only_demons_left_is_beaten_and_they_vanish() -> void:
	var s := _sim()
	var m := _at(s, "fiend_caller", 0, 50)
	var foe := _at(s, "spearman", 1, 100)
	_cast_and_step(s, m)
	T.ok(not s.over(), "the caller and its fiends fight on")
	s._die(m)
	s.step()
	T.ok(s.over(), "only demons left: the battle is over")
	T.eq(s.winner(), foe.side, "their side is beaten")
	T.eq(_called(s, m).size(), 0, "the demons vanish")
	T.eq(s.fighting(0), 0, "nothing of side 0 fights")


func test_summoned_troops_are_never_losses_or_survivors() -> void:
	var s := _sim()
	var m := _at(s, "fiend_caller", 0, 50)
	_at(s, "spearman", 1, 100)
	_cast_and_step(s, m)
	var fiends := _called(s, m)
	s._die(fiends[0])
	var r := s.result()
	for d: Dictionary in r.losses + r.survivors:
		T.ok(not d.has("ash_fiend"), "no Ash Fiend in the result: %s" % str(d))
	T.eq(r.survivors[0].get("fiend_caller", 0), 1, "the caller counts as ever")
	# the army after the battle is its survivors (Campaign), so no demon joins it; auto-resolve never counts one
	var army := { fiend_caller = 2, ash_fiend = 8 }
	T.eq(AutoResolve.strength(army, ""), AutoResolve.strength({ fiend_caller = 2 }, ""), "auto-resolve skips demons")


func test_ember_mend_takes_its_share_from_the_nearest_zealot_line_troop() -> void:
	var s := _sim()
	var m := _at(s, "ember_mother", 0, 50)
	var hurt := _at(s, "spearman", 0, 55, 50.0, 0.5)
	var near := _at(s, "zealot", 0, 52) # the nearest Zealot-line troop to the mother
	var far := _at(s, "flagellant", 0, 60)
	var other := _at(s, "spearman", 0, 51) # nearer, but not of the Zealot line
	var hp := [hurt.hp, near.hp, far.hp, other.hp]
	T.ok(_cast(s, m), "cast")
	var p := _power("ember_mother")
	var share: float = GameData.SPELLS.ember_mend.sacrifice
	T.near(hurt.hp, hp[0] + p, 0.001, "mended by its power")
	T.near(near.hp, hp[1] - p * share, 0.001, "the nearest zealot gives its share")
	T.eq(far.hp, hp[2], "the far one gives nothing")
	T.eq(other.hp, hp[3], "a spearman is no sacrifice")


func test_ember_mend_never_kills_its_sacrifice() -> void:
	var s := _sim()
	var m := _at(s, "ember_mother", 0, 50)
	var hurt := _at(s, "spearman", 0, 55, 50.0, 0.2)
	var z := _at(s, "zealot", 0, 52)
	z.hp = 0.25 * _power("ember_mother") * GameData.SPELLS.ember_mend.sacrifice # a quarter of one share left
	var hp := hurt.hp
	_cast(s, m)
	T.ok(not z.dead and z.hp > 0.0, "the sacrifice lives: %.3f" % z.hp)
	T.ok(hurt.hp > hp and hurt.hp < hp + _power("ember_mother"), "the heal is as much as it could give")
	var s2 := _sim()
	var m2 := _at(s2, "ember_mother", 0, 50)
	var lone := _at(s2, "spearman", 0, 55, 50.0, 0.2)
	hp = lone.hp
	T.ok(not _cast(s2, m2), "no Zealot-line troop in reach: no heal")
	T.eq(lone.hp, hp, "untouched")


func test_blind_takes_a_shooter_or_mage_first_and_slows_it() -> void:
	var s := _sim()
	var m := _at(s, "veiled_seer", 1, 100)
	var spear := _at(s, "spearman", 0, 80) # nearer
	var archer := _at(s, "archer", 0, 70)
	var rch: float = s._reach[archer.id]
	T.ok(_cast(s, m), "cast")
	T.ok(archer.fx.has("blind") and not spear.fx.has("blind"), "the shooter first")
	T.near(s._reach[archer.id], rch * GameData.EFFECTS.blind.reach, 0.001, "reach x0.6")
	T.near(archer.fx_attack, 1.0 / GameData.EFFECTS.blind.attack_speed, 0.001, "attacks x1.5 slower")
	_cast(s, m)
	T.ok(spear.fx.has("blind"), "the shooter is blind already: the nearest foe next")


## Review Focus 1 with summons: the same seed twice gives the same state.
func test_same_seed_with_summons_is_the_same() -> void:
	var h := []
	var n := []
	for r in 2:
		var st := BattleSetup.new()
		st.seed = 3
		st.sides = [
			{ faction = "cult", controller = "ai", hero = "", units = { zealot = 40, fiend_caller = 4, horror_binder = 1, ember_mother = 2 }, at = Vector2(50, 50) },
			{ faction = "humans", controller = "ai", hero = "", units = { spearman = 40, archer = 10 }, at = Vector2(110, 50) },
		]
		var sim := BattleSim.new(st)
		for i in 900:
			sim.step()
		h.append(sim.state_hash())
		var called := 0
		for u in sim.units:
			called += 1 if u.summoned else 0
		n.append(called)
	T.ok(n[0] > 0, "demons were called: %d" % n[0])
	T.eq(n[0], n[1], "as many both times")
	T.eq(h[0], h[1], "same seed, same state")
