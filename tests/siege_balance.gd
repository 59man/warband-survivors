extends SceneTree
## godot --headless --path . -s tests/siege_balance.gd -- [--seeds=5] [--cases=walls_hold,no_walls,assault,rams] [--ladders=N] [--rams=N]
## Phase 2 Task 9: do walls matter? The Humans hold a town with their phase 1 mix, the Dead attack with theirs, scaled
## so the attacker's linear strength (`_linear`, troops only; what AutoResolve.strength was before phase A Task 11) is the case's multiple of the defender's. Every side
## computer-played, battle size 1. One line per case:
## SIEGE case=<name> wins=<defender wins>/<seeds> gate_break_s=<median over all seeds, a gate
## that held = never; - when that is never> time_s=<median> breaks=<n> lost_whole=<defender losses
## with the gate whole> attackers=<count> ratio=<x> target="<the case's target>"
## gate_time is the walls_hold battles read for their gate break time (not run twice). Targets: docs/plans/phase-2-sieges.md;
## the assault with --ladders above 0: LADDER_ASSAULT_TARGET (phase 4 Ruling 8). rams (only with --rams above 0, phase 7 Ruling 12):
## walls_hold's town and 1.5 x attacker with N Rams on top; breaks_600 counts the gates broken within 600 s.

# About 105 units, so the assault's 2.5 x Dead army keeps the battle within GameData.MAX_BATTLE_UNITS, like a real one.
# String keys, not `spearman = 21`: BattleSim._expand sorts the keys, and StringName keys sort by address, so the
# placement order (and every result) would shift with unrelated code changes.
const DEFENDER := { "spearman": 21, "recruit": 28, "archer": 21, "hunter": 21, "squire": 14 }
const ATTACKER_MIX := { "swarm": 15.0, "charger": 1.5, "shooter": 1.0 } # the DEFENCE_DEAD proportions
const CASES := {
	walls_hold = { wall = 2, towers = 4, ratio = 1.5, target = "defender wins >= 3/5" },
	# The plan's <= 1/5 was dropped: no siege number takes part in a battle without walls (docs/decisions.md).
	no_walls = {
		wall = 0,
		towers = 0,
		ratio = 1.5,
		target = "defender wins >= 2 fewer than walls_hold",
	},
	assault = { wall = 1, towers = 2, ratio = 2.5, target = "defender wins <= 1/5, lost_whole=0" },
	rams = { wall = 2, towers = 4, ratio = 1.5, rams = true, target = "breaks_600 >= 3/5" },
}
const GATE_TIME_TARGET := "gate_break_s 30 to 120"
# Phase 4 Ruling 8: with ladders the assault may also be won over the wall, so lost_whole is not asked; breaks counts a
# gate opened from inside by climbers as well as one battered down.
const LADDER_ASSAULT_TARGET := "defender wins <= 1/5, breaks >= 2"

static var ladders := 0 # the attacker's ladders in every case (--ladders)
static var rams := 0 # Rams added to the attacker of the rams case (--rams; the case runs only with some)


func _initialize() -> void:
	var seeds := 5
	var only: Array = CASES.keys()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seeds="):
			seeds = int(a.substr(8))
		elif a.begins_with("--cases="):
			only = a.substr(8).split(",")
		elif a.begins_with("--ladders="):
			ladders = int(a.substr(10))
		elif a.begins_with("--rams="):
			rams = int(a.substr(7))
	var t0 := Time.get_ticks_msec()
	for name: String in CASES:
		if not only.has(name) or (name == "rams" and rams <= 0):
			continue
		var runs: Array[Dictionary] = []
		var tc := Time.get_ticks_msec()
		for s in range(1, seeds + 1):
			runs.append(_run(CASES[name], s))
		var target: String = CASES[name].target
		if name == "assault" and ladders > 0:
			target = LADDER_ASSAULT_TARGET
		_print(name, runs, CASES[name], target)
		print(
			"SIEGE_WALLCLOCK case=%s s_per_battle=%.1f"
			% [name, (Time.get_ticks_msec() - tc) / 1000.0 / seeds]
		)
		if name == "walls_hold":
			_print("gate_time", runs, CASES[name], GATE_TIME_TARGET)
	print("SIEGE_RUNTIME s=%.1f" % ((Time.get_ticks_msec() - t0) / 1000.0))
	quit(0)


## The attacker's troop counts: ATTACKER_MIX times k, k chosen so its strength is `ratio` x the defender's.
static func attacker(ratio: float) -> Dictionary:
	var k := ratio * _linear(DEFENDER, "") / _linear(ATTACKER_MIX, "")
	var out := { }
	for key: String in ATTACKER_MIX:
		out[key] = roundi(ATTACKER_MIX[key] * k)
	return out


static func _with_rams(units: Dictionary, n: int) -> Dictionary:
	if n > 0:
		units["ram"] = n
	return units


## Sum of count x hp x dmg / attack_time, the rule AutoResolve used until phase A Task 11 (the ratios below are in it).
static func _linear(units: Dictionary, _hero: String) -> float:
	var s := 0.0
	for key: String in units:
		var u: Dictionary = GameData.UNITS[key]
		s += units[key] * u.hp * u.dmg / u.attack_time
	return s


## One battle: {defender_won, gate_break (seconds, -1 = never), time}.
static func _run(c: Dictionary, seed: int) -> Dictionary:
	var st := BattleSetup.new()
	st.seed = seed
	st.sides = [
		{
			faction = "humans",
			controller = "ai",
			hero = "",
			units = DEFENDER.duplicate(),
			at = Vector2.ZERO,
		},
		{
			faction = "dead",
			controller = "ai",
			hero = "",
			units = _with_rams(attacker(c.ratio), rams if c.get("rams", false) else 0),
			at = Vector2.ZERO,
		},
	]
	if st.total_units() > GameData.MAX_BATTLE_UNITS:
		push_error("SCRIPT ERROR: %d units, more than MAX_BATTLE_UNITS" % st.total_units())
	st.arena = BattleSetup.arena_for(st.total_units())
	st.add_city(CityLayouts.TOWN, 0, c.wall, CampaignData.BUILDINGS.wall.gate_hp[c.wall], c.towers)
	st.ladders = ladders
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	st.terrain = BattleSetup.random_terrain(rng, st.arena, 12, st.sides[0].at)
	st.drop_terrain_near_city()
	var sim := BattleSim.new(st)
	var broke := -1.0
	while not sim.over():
		sim.step()
		if broke < 0.0 and sim.gate != null and sim.gate.dead:
			broke = sim.time
	return { defender_won = sim.winner() == 0, gate_break = broke, time = sim.time }


static func _print(name: String, runs: Array[Dictionary], c: Dictionary, target: String) -> void:
	var wins := 0
	var breaks: Array[float] = []
	var times: Array[float] = []
	var n_broke := 0
	var by600 := 0
	var lost_whole := 0 # defender losses with the gate never broken
	for r in runs:
		wins += 1 if r.defender_won else 0
		lost_whole += 1 if not r.defender_won and r.gate_break < 0.0 else 0
		breaks.append(r.gate_break if r.gate_break >= 0.0 else INF) # a gate that held counts as never
		n_broke += 1 if r.gate_break >= 0.0 else 0
		by600 += 1 if r.gate_break >= 0.0 and r.gate_break <= 600.0 else 0
		times.append(r.time)
	var att := attacker(c.ratio)
	var n := 0
	for v: int in att.values():
		n += v
	print(
		"SIEGE ladders=%d rams=%d case=%s wins=%d/%d gate_break_s=%s time_s=%.1f breaks=%d breaks_600=%d lost_whole=%d attackers=%d ratio=%.2f target=\"%s\""
		% [
			ladders,
			rams if c.get("rams", false) else 0,
			name,
			wins,
			runs.size(),
			"-" if _median(breaks) == INF else "%.1f" % _median(breaks),
			_median(times),
			n_broke,
			by600,
			lost_whole,
			n,
			_linear(att, "") / _linear(DEFENDER, ""),
			target,
		]
	)


static func _median(a: Array[float]) -> float:
	a.sort()
	var m := a.size() / 2
	return a[m] if a.size() % 2 == 1 else (a[m - 1] + a[m]) / 2.0
