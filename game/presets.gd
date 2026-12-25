class_name Presets
extends RefCounted
## Ready-made battle setups. Side 0 is the humans, side 1 the dead (waves only) or, in "mirror", a second human army.
## All randomness comes from the seed, so (name, seed) always gives the same setup.

# last_stand: waves start 6 s apart and overlap on purpose (each spawns over 25 s), so the field peaks at
# 340-490 living units (seeds 1-5, every side computer-played) before the humans fall: the load test.
const WAVE_GAP := 6.0
const SKIRMISH_WAVES: Array[Dictionary] = [{ swarm = 40 }, { swarm = 60 }, { swarm = 80 }]
# Waves 5 to 10 of the removed 2D prototype's wave_mix; the last one is its wave-10 mix.
const LAST_STAND_WAVES: Array[Dictionary] = [
	{ swarm = 130, charger = 18, shooter = 6 },
	{ swarm = 150, charger = 24, shooter = 12 },
	{ swarm = 170, charger = 30, shooter = 18 },
	{ swarm = 190, charger = 36, shooter = 24 },
	{ swarm = 210, charger = 42, shooter = 30 },
	{ swarm = 230, charger = 48, shooter = 36 },
]
const MIRROR_ARMY := { spearman = 20, archer = 20, rider = 20 }
# field: army against army, both in full at t = 0 (owner, 2026-11-14). 1001 units at size 1, the measuring battle.
const FIELD_HUMANS := { spearman = 160, recruit = 80, archer = 120, rider = 80 }
const FIELD_DEAD := { swarm = 460, charger = 60, shooter = 40 }
# roster: every troop type of each side, mages and siege troops too, in the open (phase 7 Tasks 4 and 6; 1001 units at size 1
# with the Captain). The measuring battle for spells (frame time: --preset=roster --size=1.99 --profile).
const ROSTER_HUMANS := {
	recruit = 48, spearman = 60, swordsman = 40, halberdier = 20, hunter = 30, archer = 40, crossbowman = 30, longbowman = 20,
	squire = 20, rider = 30, outrider = 20, knight = 20, lamp_sister = 12, chaplain = 8, ram = 2,
}
const ROSTER_DEAD := {
	swarm = 222, ossuary_guard = 60, bone_spear = 30, deathless_guard = 20, shooter = 40, gravebow = 30, bone_crossbow = 20,
	wight_archer = 15, charger = 40, barrow_rider = 30, ghoul_hound = 30, doom_rider = 15, corpse_candle = 24,
	rot_cantor = 16, gravedigger = 6, bone_catapult = 2,
}
# starters (phase 7 Tasks 13 and 13d, a dev preset, not in the self-check): every type of the Beasts but the Rock
# Thrower, which shoots at walls only (the person's side, no Captain), against every hired type of the Cult but the Martyr
# Ram (a field battle; its summoners call the demons), about the same gold (24330 against 24280, Campaign.unit_value).
const STARTERS_BEASTS := {
	brute = 120, gorehorn = 60, bramblehide = 60, colossus = 2, centaur = 50, centaur_lancer = 30, centaur_bow = 30,
	stampede_lord = 20, war_hound = 60, horn_caller = 8,
}
const STARTERS_FOE := {
	zealot = 200, flagellant = 70, ashguard = 60, pyre_warden = 25, slinger = 80, penitent_xbow = 50, pyre_priest = 12,
	veiled_seer = 10, ember_mother = 12, fiend_caller = 12, horror_binder = 3,
}
# crossing: the humans (200, holding) against 2.1 times as many dead, across a river with a bridge and a ford.
const CROSSING_HUMANS := { spearman = 80, recruit = 40, archer = 60, rider = 20 }
const CROSSING_DEAD := { swarm = 360, charger = 30, shooter = 30 }
# siege and defence: the same dead town (wall level 1) attacked by the humans, or held by them. Side 0 is the humans.
const SIEGE_HUMANS := { spearman = 150, recruit = 100, archer = 100, rider = 50 }
const SIEGE_DEAD := { swarm = 300, shooter = 40, charger = 20 }
const DEFENCE_HUMANS := { spearman = 100, recruit = 60, archer = 80 }
const DEFENCE_DEAD := { swarm = 600, charger = 60, shooter = 40 }
const SIEGE_LADDERS := 2 # the attacker of siege and defence brings this many ladders (phase 4 Ruling 7)
## The Sun-Forged Crown (note 72) as far as it is built: three steam carts behind foot lent by the Humans.
const CROWN_ARMY := { ribauldequin = 3, musketeer = 80, grenadier = 30, pikeman = 60, swordbearer = 40, pistoleer = 24, cuirassier = 24, engineer = 4, powder_master = 2 }
const CROWN_FOE := { swarm = 160, ossuary_guard = 60, bone_spear = 60, barrow_rider = 30 }
const OPEN_FIELD := ["field", "crossing", "roster", "starters", "crown"] # army against army in a field arena, both on open ground
const HUMANS_AT := Vector2(40, 50)
const MIRROR_AT := Vector2(120, 50)


static func names() -> Array[String]:
	return ["skirmish", "last_stand", "mirror", "field", "siege", "defence", "crossing", "roster", "starters", "crown"]


## `size` multiplies every troop count exactly (no ceiling here, the measurement needs that); the game applies
## GameData.MAX_BATTLE_UNITS itself through BattleSetup.scale_units. `city` is the size of the city of a siege
## (a CityLayouts.BY_SIZE key) and `towers` how many of its tower places stand (dev pictures use both). `river` lays a
## river across any field battle (the "crossing" preset always has one; a siege never). `standing` is the town's buildings
## on their places (BattleSetup.add_city; dev pictures give a city all of them).
static func make(
	name: String,
	seed: int,
	size := 1.0,
	city := "town",
	towers := 2,
	river := false,
	standing: Dictionary = CityLayouts.DEFAULT_STANDING,
) -> BattleSetup:
	var st := BattleSetup.new()
	st.seed = seed
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	match name:
		"skirmish":
			st.sides = [
				_side(
					"humans",
					"human",
					"hero",
					{ recruit = 10, hunter = 5, squire = 5 },
					HUMANS_AT,
				),
				_side("dead", "ai", "", { }, MIRROR_AT),
			]
			_add_waves(st, rng, SKIRMISH_WAVES, 20.0)
		"last_stand":
			st.sides = [
				_side(
					"humans",
					"human",
					"hero",
					{ spearman = 20, archer = 20, rider = 20 },
					HUMANS_AT,
				),
				_side("dead", "ai", "", { }, MIRROR_AT),
			]
			_add_waves(st, rng, LAST_STAND_WAVES, WAVE_GAP)
		"mirror":
			st.sides = [
				_side("humans", "ai", "", MIRROR_ARMY, HUMANS_AT),
				_side("humans", "ai", "", MIRROR_ARMY, MIRROR_AT),
			]
		"field":
			st.sides = [
				_side("humans", "human", "hero", FIELD_HUMANS.duplicate(), Vector2.ZERO),
				_side("dead", "ai", "", FIELD_DEAD.duplicate(), Vector2.ZERO),
			]
		"roster":
			st.sides = [
				_side("humans", "human", "hero", ROSTER_HUMANS.duplicate(), Vector2.ZERO),
				_side("dead", "ai", "", ROSTER_DEAD.duplicate(), Vector2.ZERO),
			]
		"starters":
			st.sides = [
				_side("beasts", "human", "", STARTERS_BEASTS.duplicate(), Vector2.ZERO),
				_side("cult", "ai", "", STARTERS_FOE.duplicate(), Vector2.ZERO),
			]
		"crown":
			st.sides = [
				_side("crown", "human", "captain_general", CROWN_ARMY.duplicate(), Vector2.ZERO),
				_side("dead", "ai", "", CROWN_FOE.duplicate(), Vector2.ZERO),
			]
		"crossing":
			st.sides = [
				_side("humans", "human", "hero", CROSSING_HUMANS.duplicate(), Vector2.ZERO),
				_side("dead", "ai", "", CROSSING_DEAD.duplicate(), Vector2.ZERO),
			]
			st.holder = 0
		"siege", "defence":
			var held := name == "defence" # the humans hold the town (side 0) or the dead do (side 1)
			st.sides = [
				_side(
					"humans",
					"human",
					"hero",
					(DEFENCE_HUMANS if held else SIEGE_HUMANS).duplicate(),
					Vector2.ZERO,
				),
				_side(
					"dead",
					"ai",
					"",
					(DEFENCE_DEAD if held else SIEGE_DEAD).duplicate(),
					Vector2.ZERO,
				),
			]
		_:
			push_error("unknown preset: " + name)
	st.scale_units(size, 1000000)
	var keep_clear := HUMANS_AT
	var terrain_count := 12
	if name in OPEN_FIELD:
		st.arena = BattleSetup.arena_for(st.total_units(), true)
		terrain_count = BattleSetup.field_terrain_count(terrain_count)
		st.sides[0].at = Vector2(0.3 * st.arena.size.x, st.arena.size.y / 2.0)
		st.sides[1].at = Vector2(0.7 * st.arena.size.x, st.arena.size.y / 2.0)
		keep_clear = st.sides[0].at
	elif name == "siege" or name == "defence":
		st.arena = BattleSetup.arena_for(st.total_units())
		var defender_side := 0 if name == "defence" else 1
		st.add_city(
			CityLayouts.BY_SIZE[city],
			defender_side,
			1,
			GameData.UNITS.gate.hp * st.size, # scaled with the troops (Campaign._base_setup does the same)
			towers,
			standing,
			st.sides[defender_side].faction,
		)
		st.ladders = SIEGE_LADDERS
		st.fronts = true
		keep_clear = st.sides[0].at
	var clear: Array[Rect2] = []
	if name in OPEN_FIELD: # both armies start on open ground
		clear = st.start_zones()
	if (river or name == "crossing") and st.kind == "field":
		st.add_river(rng)
		clear.append_array(st.river_clear())
	st.terrain = BattleSetup.random_terrain(rng, st.arena, terrain_count, keep_clear, clear)
	if st.kind == "siege":
		st.drop_terrain_near_city()
	return st


## A battle from the quick battle builder (game/army_builder.gd): `sides` are {faction, controller, units} (the first "human"
## one is the person's, any other becomes "ai"; a faction's Captain, if it has one, comes along), `ground` a
## CampaignData.GROUND key or "siege" (the second side holds a "town" with `siege` = {wall, towers, ladders}: the wall level,
## the tower level and the ladders the first side brings, as ArmyBuilder prices them). The counts are used as given: no battle
## size, no cap (the builder keeps to GameData.MAX_BATTLE_UNITS). The terrain is drawn from `seed`.
static func built(sides: Array[Dictionary], ground: String, siege: Dictionary, seed: int, weather := "clear") -> BattleSetup:
	var st := BattleSetup.new()
	st.weather = weather
	st.seed = seed
	var person := false
	for d in sides:
		var human: bool = d.controller == "human" and not person
		person = person or human
		var hero: String = String(d.get("hero", GameData.FACTIONS[d.faction].hero))
		st.sides.append(_side(d.faction, "human" if human else "ai", hero, d.units.duplicate(), Vector2.ZERO))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	if ground == "siege":
		var wall: int = siege.get("wall", 0)
		var defender_kind: String = st.sides[1].faction
		var wall_block: Dictionary = CampaignData.building(defender_kind, "wall")
		var tower_block: Dictionary = CampaignData.building(defender_kind, "towers")
		if not wall_block.has("gate_hp"): # a faction with no wall holds its ground in the open (the Beasts)
			wall = 0
		var gate_hp: float = wall_block.gate_hp[wall] if wall > 0 else 0.0
		var towers: int = siege.get("towers", 0) if tower_block.has("count") else 0
		st.arena = BattleSetup.arena_for(st.total_units())
		st.add_city(
			CityLayouts.BY_SIZE.town,
			1,
			wall,
			gate_hp,
			tower_block.count[towers] if towers > 0 else 0,
			CityLayouts.DEFAULT_STANDING,
			defender_kind,
		)
		st.ladders = siege.get("ladders", 0)
		st.fronts = true
		st.terrain = BattleSetup.random_terrain(rng, st.arena, CampaignData.BATTLE_TERRAIN, st.sides[0].at, [] as Array[Rect2], CampaignData.BATTLE_TERRAIN_GROW)
		st.drop_terrain_near_city()
		return st
	st.arena = BattleSetup.arena_for(st.total_units(), true)
	st.sides[0].at = Vector2(0.3 * st.arena.size.x, st.arena.size.y / 2.0)
	st.sides[1].at = Vector2(0.7 * st.arena.size.x, st.arena.size.y / 2.0)
	st.holder = 1 # the army that stood on the ground waits for the other, as in a campaign field battle
	var g: Dictionary = CampaignData.GROUND[ground]
	var clear := st.start_zones()
	if g.get("river", false):
		st.add_river(rng)
		clear.append_array(st.river_clear())
	st.terrain = BattleSetup.ground_terrain(rng, st.arena, g, clear)
	return st


static func _side(
	faction: String,
	controller: String,
	hero: String,
	units: Dictionary,
	at: Vector2,
) -> Dictionary:
	return {
		faction = faction,
		controller = controller,
		hero = hero,
		units = units,
		at = at,
		raise_key = GameData.FACTIONS.get(faction, { }).get("raise_key", ""),
	}


## Side 1 gets one wave per mix, `gap` seconds apart, each from its own seeded random direction.
static func _add_waves(
	st: BattleSetup,
	rng: RandomNumberGenerator,
	mixes: Array[Dictionary],
	gap: float,
) -> void:
	for i in mixes.size():
		st.waves.append(
			{
				side = 1,
				at_time = 5.0 + i * gap,
				units = mixes[i],
				from_angle = rng.randf_range(0.0, TAU),
			}
		)


## Plays a preset to the end (or `cap` sim seconds) with every side computer-controlled, as the self-check does.
## Returns {result, step_avg, step_max (ms), peak (most living units at once), prof_ms (the BattleSim.prof_us
## phases in ms per step, filled only with `profile`)}. `river` as in make.
static func play(
	name: String,
	seed: int,
	cap := 20.0 * 60.0,
	size := 1.0,
	profile := false,
	river := false,
	city := "town",
) -> Dictionary:
	var st := make(name, seed, size, city, 2, river)
	for d in st.sides:
		d.controller = "ai"
	var sim := BattleSim.new(st)
	sim.profile = profile
	var total := 0.0
	var worst := 0.0
	var steps := 0
	var peak := 0
	while not sim.over() and sim.time < cap:
		var t0 := Time.get_ticks_usec()
		sim.step()
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		total += ms
		worst = maxf(worst, ms)
		steps += 1
		var n := 0
		for u in sim.units:
			if not u.dead and not u.structure:
				n += 1
		peak = maxi(peak, n)
	var prof := { }
	for k: String in sim.prof_us:
		prof[k] = sim.prof_us[k] / 1000.0 / maxi(steps, 1)
	return {
		result = sim.result(),
		step_avg = total / maxi(steps, 1),
		step_max = worst,
		peak = peak,
		prof_ms = prof,
	}
