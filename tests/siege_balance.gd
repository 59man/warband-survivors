extends SceneTree
## godot --headless --path . -s tests/siege_balance.gd -- [--seeds=5] [--cases=walls_hold,no_walls,assault,rams,mangonels] [--ladders=N] [--rams=N] [--mangonels=N] [--jobs=6] [--gate-scale=X]
## Each battle runs in its own Godot process, --jobs at a time (phase 7 Task 14: walls_hold runs to the 900 s siege limit
## with 1115 units, about 6.5 min a battle, so one process took over an hour; now about 12 min). A child is started with
## `--run=<case>:<seed>` and writes build/siege_runs/<case>_<seed>.json.
## --gate-scale=X measures the gate and the wall sections as if GameData.GATE_HP_SCALE were X.
## Phase 2 Task 9: do walls matter? The Humans hold a town with their phase 1 mix, the Dead attack with theirs, scaled
## so the attacker's linear strength (`_linear`, troops only; what AutoResolve.strength was before phase A Task 11) is the case's multiple of the defender's. Every side
## computer-played, battle size 1. One line per case:
## SIEGE case=<name> wins=<defender wins>/<seeds> gate_break_s=<median over all seeds, a gate
## that held = never; - when that is never> time_s=<median> breaks=<n> lost_whole=<defender losses
## with the gate whole> attackers=<count> ratio=<x> target="<the case's target>"
## gate_time is the walls_hold battles read for their gate break time (not run twice). Targets: walls_hold 3 of 5 or more, no_walls 1 of 5 or fewer, assault 4 of 5 lost, gate_time 30 to 120 s;
## the assault with --ladders above 0: LADDER_ASSAULT_TARGET (phase 4 Ruling 8). rams (only with --rams above 0, phase 7 Ruling 12):
## walls_hold's town and 1.5 x attacker with N Rams on top; breaks_600 counts the gates broken within 600 s. mangonels (only
## with --mangonels above 0, Ruling 13): the same with N Mangonels on top; towers_down = towers broken (all seeds),
## towers_s = median time the last tower fell (a battle that kept one counts as never; - when that is the median).
## Task 14b: breaches = battles with a wall section broken, breach_s = median time of the first one (never as above).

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
	mangonels = { wall = 2, towers = 4, ratio = 1.5, mangonels = true, target = "measured: towers_down, towers_s, breach_s" },
}
const GATE_TIME_TARGET := "gate_break_s 30 to 120"
# Phase 4 Ruling 8: with ladders the assault may also be won over the wall, so lost_whole is not asked; breaks counts a
# gate opened from inside by climbers as well as one battered down.
const LADDER_ASSAULT_TARGET := "defender wins <= 1/5, breaks >= 2"

static var ladders := 0 # the attacker's ladders in every case (--ladders)
static var rams := 0 # Rams added to the attacker of the rams case (--rams; the case runs only with some)
static var mangonels := 0 # Mangonels added to the attacker of the mangonels case (--mangonels; the case runs only with some)
static var gate_share := 1.0 # --gate-scale over GameData.GATE_HP_SCALE
const RUNS := "build/siege_runs"


func _initialize() -> void:
	var seeds := 5
	var jobs := 6
	var run := ""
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
		elif a.begins_with("--mangonels="):
			mangonels = int(a.substr(12))
		elif a.begins_with("--gate-scale="):
			gate_share = float(a.substr(13)) / GameData.GATE_HP_SCALE
		elif a.begins_with("--jobs="):
			jobs = maxi(1, int(a.substr(7)))
		elif a.begins_with("--run="):
			run = a.substr(6)
	DirAccess.make_dir_recursive_absolute(RUNS)
	if run != "": # a child: one battle, its result to a file
		var name := run.get_slice(":", 0)
		var seed := int(run.get_slice(":", 1))
		var f := FileAccess.open(_file(name, seed), FileAccess.WRITE)
		f.store_string(JSON.stringify(_run(CASES[name], seed)))
		f.close()
		quit(0)
		return
	var t0 := Time.get_ticks_msec()
	var todo: Array[String] = [] # "case:seed", the longest cases first (CASES order)
	for name: String in CASES:
		if not only.has(name) or (name == "rams" and rams <= 0) or (name == "mangonels" and mangonels <= 0):
			continue
		for s in range(1, seeds + 1):
			DirAccess.remove_absolute(_file(name, s))
			todo.append("%s:%d" % [name, s])
	_run_all(todo, jobs)
	for name: String in CASES:
		if not todo.has(name + ":1"):
			continue
		var runs: Array[Dictionary] = []
		for s in range(1, seeds + 1):
			var txt := FileAccess.get_file_as_string(_file(name, s))
			if txt == "":
				push_error("SCRIPT ERROR: no result for %s seed %d" % [name, s])
				quit(1)
				return
			runs.append(JSON.parse_string(txt))
		var target: String = CASES[name].target
		if name == "assault" and ladders > 0:
			target = LADDER_ASSAULT_TARGET
		_print(name, runs, CASES[name], target)
		if name == "walls_hold":
			_print("gate_time", runs, CASES[name], GATE_TIME_TARGET)
	print("SIEGE_RUNTIME s=%.1f jobs=%d" % [(Time.get_ticks_msec() - t0) / 1000.0, jobs])
	quit(0)


## Named by the engines and ladders too: two measurements at once in one checkout must not write over each other's results.
func _file(name: String, seed: int) -> String:
	return "%s/%s_%d_%d_%d_%.3f_%d.json" % [RUNS, name, ladders, rams, mangonels, gate_share, seed]


## Runs each "case:seed" of `todo` as a child process of this script, at most `jobs` at once, and waits for all.
func _run_all(todo: Array[String], jobs: int) -> void:
	var base := PackedStringArray(
		[
			"--headless",
			"--path",
			ProjectSettings.globalize_path("res://"),
			"-s",
			"tests/siege_balance.gd",
			"--",
			"--ladders=%d" % ladders,
			"--rams=%d" % rams,
			"--mangonels=%d" % mangonels,
			"--gate-scale=%f" % (gate_share * GameData.GATE_HP_SCALE),
		]
	)
	var running: Array[int] = []
	var next := 0
	while next < todo.size() or not running.is_empty():
		running = running.filter(func(pid: int) -> bool: return OS.is_process_running(pid))
		while running.size() < jobs and next < todo.size():
			var args := base.duplicate()
			args.append("--run=" + todo[next])
			running.append(OS.create_process(OS.get_executable_path(), args))
			next += 1
		OS.delay_msec(500)


## The attacker's troop counts: ATTACKER_MIX times k, k chosen so its strength is `ratio` x the defender's.
static func attacker(ratio: float) -> Dictionary:
	var k := ratio * _linear(DEFENDER, "") / _linear(ATTACKER_MIX, "")
	var out := { }
	for key: String in ATTACKER_MIX:
		out[key] = roundi(ATTACKER_MIX[key] * k)
	return out


static func _with(units: Dictionary, key: String, n: int) -> Dictionary:
	if n > 0:
		units[key] = n
	return units


## Sum of count x hp x dmg / attack_time, the rule AutoResolve used until phase A Task 11 (the ratios below are in it).
static func _linear(units: Dictionary, _hero: String) -> float:
	var s := 0.0
	for key: String in units:
		var u: Dictionary = GameData.UNITS[key]
		s += units[key] * u.hp * u.dmg / u.attack_time
	return s


## One battle: {defender_won, gate_break (seconds, -1 = never), time, towers_down, towers_s (the last tower's fall, -1 =
## some stood), breach (the first wall section's fall, -1 = never)}.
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
			units = _with(
				_with(attacker(c.ratio), "ram", rams if c.get("rams", false) else 0),
				"mangonel",
				mangonels if c.get("mangonels", false) else 0,
			),
			at = Vector2.ZERO,
		},
	]
	if st.total_units() > GameData.MAX_BATTLE_UNITS:
		push_error("SCRIPT ERROR: %d units, more than MAX_BATTLE_UNITS" % st.total_units())
	st.add_city(CityLayouts.TOWN, 0, c.wall, CampaignData.BUILDINGS.wall.gate_hp[c.wall] * gate_share, c.towers)
	st.section_hp *= gate_share
	st.ladders = ladders
	st.fronts = true # as the campaign: the computer attacks several sides (SideAI.deploy_siege)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	st.terrain = BattleSetup.random_terrain(rng, st.arena, 12, st.sides[0].at)
	st.drop_terrain_near_city()
	var sim := BattleSim.new(st)
	var broke := -1.0
	var down := 0
	var all_down := -1.0
	var breach := -1.0
	while not sim.over():
		sim.step()
		if broke < 0.0 and sim.gates.any(func(g: SimUnit) -> bool: return g.dead): # any of them: the attacker comes at several sides (note 12c)
			broke = sim.time
		for e in sim.events:
			if e.kind == "tower_break":
				down += 1
				all_down = sim.time if down == sim.towers.size() else -1.0
			elif e.kind == "wall_break" and breach < 0.0:
				breach = sim.time
	return {
		defender_won = sim.winner() == 0,
		gate_break = broke,
		time = sim.time,
		towers_down = down,
		towers_s = all_down,
		breach = breach,
	}


static func _print(name: String, runs: Array[Dictionary], c: Dictionary, target: String) -> void:
	var wins := 0
	var breaks: Array[float] = []
	var times: Array[float] = []
	var n_broke := 0
	var by600 := 0
	var lost_whole := 0 # defender losses with the gate never broken
	var towers_down := 0
	var towers_s: Array[float] = []
	var breaches := 0
	var breach_s: Array[float] = []
	for r in runs:
		breaches += 1 if r.get("breach", -1.0) >= 0.0 else 0
		breach_s.append(r.breach if r.get("breach", -1.0) >= 0.0 else INF)
		towers_down += int(r.towers_down)
		towers_s.append(r.towers_s if r.towers_s >= 0.0 else INF)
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
		"SIEGE gate_scale=%.2f ladders=%d rams=%d mangonels=%d case=%s wins=%d/%d gate_break_s=%s time_s=%.1f breaks=%d breaks_600=%d lost_whole=%d towers_down=%d towers_s=%s breaches=%d breach_s=%s attackers=%d ratio=%.2f target=\"%s\""
		% [
			gate_share * GameData.GATE_HP_SCALE,
			ladders,
			rams if c.get("rams", false) else 0,
			mangonels if c.get("mangonels", false) else 0,
			name,
			wins,
			runs.size(),
			"-" if _median(breaks) == INF else "%.1f" % _median(breaks),
			_median(times),
			n_broke,
			by600,
			lost_whole,
			towers_down,
			"-" if _median(towers_s) == INF else "%.1f" % _median(towers_s),
			breaches,
			"-" if _median(breach_s) == INF else "%.1f" % _median(breach_s),
			n,
			_linear(att, "") / _linear(DEFENDER, ""),
			target,
		]
	)


static func _median(a: Array[float]) -> float:
	a.sort()
	var m := a.size() / 2
	return a[m] if a.size() % 2 == 1 else (a[m - 1] + a[m]) / 2.0
