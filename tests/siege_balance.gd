extends SceneTree
## godot --headless --path . -s tests/siege_balance.gd -- [--seeds=5] [--cases=walls_hold,no_walls,assault]
## Phase 2 Task 9: do walls matter? The Humans hold a town with their phase 1 mix, the Dead attack with theirs, scaled
## so the attacker's AutoResolve.strength (troops only) is the case's multiple of the defender's. Every side
## computer-played, battle size 1. One line per case:
## SIEGE case=<name> wins=<defender wins>/<seeds> gate_break_s=<median or -> time_s=<median> breaks=<n> lost_whole=<defender losses
## with the gate whole> attackers=<count> ratio=<x>
## gate_time is the walls_hold battles read for their gate break time (not run twice). Targets: docs/plans/phase-2-sieges.md.

const DEFENDER := { spearman = 60, recruit = 80, archer = 60, hunter = 60, squire = 40 }
const ATTACKER_MIX := { swarm = 15.0, charger = 1.5, shooter = 1.0 } # the DEFENCE_DEAD proportions
const CASES := {
	walls_hold = { wall = 2, towers = 4, ratio = 1.5 },
	no_walls = { wall = 0, towers = 0, ratio = 1.5 },
	assault = { wall = 1, towers = 2, ratio = 2.5 },
}


func _initialize() -> void:
	var seeds := 5
	var only: Array = CASES.keys()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seeds="):
			seeds = int(a.substr(8))
		elif a.begins_with("--cases="):
			only = a.substr(8).split(",")
	var t0 := Time.get_ticks_msec()
	for name: String in CASES:
		if not only.has(name):
			continue
		var runs: Array[Dictionary] = []
		for s in range(1, seeds + 1):
			runs.append(_run(CASES[name], s))
		_print(name, runs, CASES[name])
		if name == "walls_hold":
			_print("gate_time", runs, CASES[name])
	print("SIEGE_RUNTIME s=%.1f" % ((Time.get_ticks_msec() - t0) / 1000.0))
	quit(0)


## The attacker's troop counts: ATTACKER_MIX times k, k chosen so its strength is `ratio` x the defender's.
static func attacker(ratio: float) -> Dictionary:
	var k := ratio * AutoResolve.strength(DEFENDER, "") / AutoResolve.strength(ATTACKER_MIX, "")
	var out := { }
	for key: String in ATTACKER_MIX:
		out[key] = roundi(ATTACKER_MIX[key] * k)
	return out


## One battle: {defender_won, gate_break (seconds, -1 = never), time}.
static func _run(c: Dictionary, seed: int) -> Dictionary:
	var st := BattleSetup.new()
	st.seed = seed
	st.sides = [
		{ faction = "humans", controller = "ai", hero = "", units = DEFENDER.duplicate(), at = Vector2.ZERO },
		{ faction = "dead", controller = "ai", hero = "", units = attacker(c.ratio), at = Vector2.ZERO },
	]
	st.arena = BattleSetup.arena_for(st.total_units())
	st.add_city(CityLayouts.TOWN, 0, c.wall, CampaignData.BUILDINGS.wall.gate_hp[c.wall], c.towers)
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


static func _print(name: String, runs: Array[Dictionary], c: Dictionary) -> void:
	var wins := 0
	var breaks: Array[float] = []
	var times: Array[float] = []
	var lost_whole := 0 # defender losses with the gate never broken
	for r in runs:
		wins += 1 if r.defender_won else 0
		lost_whole += 1 if not r.defender_won and r.gate_break < 0.0 else 0
		if r.gate_break >= 0.0:
			breaks.append(r.gate_break)
		times.append(r.time)
	var att := attacker(c.ratio)
	var n := 0
	for v: int in att.values():
		n += v
	print(
		"SIEGE case=%s wins=%d/%d gate_break_s=%s time_s=%.1f breaks=%d lost_whole=%d attackers=%d ratio=%.2f"
		% [
			name,
			wins,
			runs.size(),
			"-" if breaks.is_empty() else "%.1f" % _median(breaks),
			_median(times),
			breaks.size(),
			lost_whole,
			n,
			AutoResolve.strength(att, "") / AutoResolve.strength(DEFENDER, ""),
		]
	)


static func _median(a: Array[float]) -> float:
	a.sort()
	var m := a.size() / 2
	return a[m] if a.size() % 2 == 1 else (a[m - 1] + a[m]) / 2.0
