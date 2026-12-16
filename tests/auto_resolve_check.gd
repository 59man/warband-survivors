extends SceneTree
## Phase A Task 11: does a calculated battle (AutoResolve) match a fought one? Not part of the test run or selfcheck.
##   godot --headless --path . -s tests/auto_resolve_check.gd -- --fight=I/N     fights shard I of N (0-based) and
##       writes build/auto_fought_I.json; run the N shards as parallel processes (a siege takes 10 to 20 s);
##       with --only=mangonel it re-fights only the mangonel set into the shard files already there (phase 7 Task 14b);
##       with --only=field it fights only the field matchups (no siege: about a quarter of the time; used to trace a drift)
##   godot --headless --path . -s tests/auto_resolve_check.gd                     reads those files, auto-resolves
##       the same matchups with the same seeds, prints one MATCH line each and `AUTO agree=N/24 loss_err=X`
## Phase B Task 5: 24 more siege matchups (56 to 79), `AUTO_SIEGE agree=N/24 loss_err=X`: village (180 Dead) and town
## (600 Dead) x who attacks x the attacker 1 or 2 times stronger x three states: no ladders, every ladder spot
## taken, every ladder and a starving defender (`hungry`: damage x GameData.HUNGRY_DMG in the sim and calculated).
## Task 11 (phase 3): the field setups are the campaign's (a river ground gets a river, the defender is the `holder`),
## and `AUTO_LOSER` is the mean over the 28 field matchups of |calculated - fought| for the beaten side's loss share
## (AUTO_ROUT_KEEP: the loser keeps the rest).
## Then a held-out set (never used to fit the AUTO_* weights) of other unit mixes (archer-heavy, rider-heavy, an
## infantry-only Humans army against a Dead army with many shooters and chargers, and an even Dead mix): field and siege
## x who attacks x the attacker 1 or 2 times stronger x a Dead army of 300 (a town), 32 matchups, printed as
## `AUTO_HOLDOUT agree=N/32 loss_err=X`. Matchups 0 to 23 are the fitted ones, 24 on the held-out.
## The calculated side is cheap, so tune the AUTO_* numbers against the saved fights.
## 24 matchups: field and siege x who attacks (Humans or Dead) x Dead army of 180 or 600 troops x the attacker stronger
## by 1, 1.5 or 3 times the old strength (hp x dmg / attack_time, kept here as `_old_strength`). Both armies without
## hero, side 0 attacks, side 1 defends (a siege: wall level 1, two towers, a village for the small army, a town for
## the big one). Every side computer-played, 3 seeds. agree = the same side wins most of the 3 seeds in both.
## loss_err = mean over matchups of |calculated - fought| winner loss share (troops lost / troops brought, averaged
## over the seeds, the winner of each seed).

const SEEDS := [1, 2, 3]
const SIZES := [180, 600] # the Dead army's troop count; the 180 army's siege is a village, the others a town (60 would leave the Humans one or two troops at 3:1)
const RATIOS := [1.0, 1.5, 3.0]
const HUMANS := { "spearman": 21, "recruit": 28, "archer": 21, "hunter": 21, "squire": 14 }
const DEAD := { "swarm": 15.0, "charger": 1.5, "shooter": 1.0 }
# Held out: other unit mixes, never used to fit the AUTO_* weights. Rider is the promoted Squire (the campaign has both).
const HELD_OUT_MIXES := [
	{ name = "archers", humans = { "archer": 40, "hunter": 20, "spearman": 10 }, dead = DEAD },
	{ name = "riders", humans = { "rider": 20, "squire": 20, "recruit": 10 }, dead = DEAD },
	{
		name = "infantry",
		humans = { "spearman": 30, "recruit": 40 },
		dead = { "swarm": 6.0, "charger": 3.0, "shooter": 4.0 },
	},
	{
		name = "mixed-dead",
		humans = HUMANS,
		dead = { "swarm": 4.0, "charger": 4.0, "shooter": 4.0 },
	},
]
# Phase 7 Task 11 (Ruling 18): 8 roster setups (matchups 80 to 87), `AUTO_ROSTER agree=N/8 loss_err=X`. Each mix attacks
# the other faction's main mix (a Dead army of 300, a town in a siege), field and siege; in the siege the attacker brings
# `extra` (two rams or twenty gravediggers, as CampaignData.AI.rams batches) on top of the mix, which the sizing ignores.
const ROSTER_MIXES := [
	{
		name = "h-new",
		att = "humans",
		ratio = 3.0,
		units = {
			"swordsman": 20,
			"halberdier": 10,
			"crossbowman": 15,
			"longbowman": 15,
			"outrider": 10,
			"knight": 5,
		},
		extra = { "ram": 2 },
	},
	{
		name = "h-mages",
		att = "humans",
		ratio = 3.0,
		units = {
			"spearman": 21,
			"recruit": 28,
			"archer": 21,
			"hunter": 21,
			"squire": 14,
			"lamp_sister": 6,
			"chaplain": 4,
		},
		extra = { "ram": 2 },
	},
	{
		name = "d-mages",
		att = "dead",
		ratio = 1.0,
		units = {
			"swarm": 15.0,
			"charger": 1.5,
			"shooter": 1.0,
			"corpse_candle": 0.5,
			"rot_cantor": 0.5,
		},
		extra = { "gravedigger": 20 },
	},
	{
		name = "d-tier2",
		att = "dead",
		ratio = 1.0,
		units = { "ossuary_guard": 6.0, "gravebow": 3.0, "barrow_rider": 1.5 },
		extra = { "gravedigger": 20 },
	},
]
# Phase 7 Task 14 (Ruling 13): 4 mangonel setups (matchups 88 to 91), `AUTO_MANGONEL agree=N/4 loss_err=X`: the main Humans mix
# attacks a Dead town of 300 with four towers at 1 and 1.5 x, each without and with two Mangonels (which the sizing ignores);
# `AUTO_MANGONEL_FIT` lines score other AUTO_MANGONEL_TOWER values on them (AutoResolve's `tune`).
const MANGONEL_TOWERS := 4
const MANGONEL_EXTRA := { "mangonel": 2 }
const MANGONEL_FIT := [0.0, 0.125, 0.25, 0.375, 0.5]
## Task 14b: `AUTO_MANGONEL_WALL_FIT` lines score AUTO_MANGONEL_WALL values on the same set (the mangonels breach the wall).
const MANGONEL_WALL_FIT := [0.0, 0.125, 0.25, 0.5, 1.0]
const HELD_OUT_SIZES := [300]
const HELD_OUT_RATIOS := [1.0, 2.0]
const CAP := 20.0 * 60.0 * 60.0 # sim seconds
const WALL := 1
const TOWERS := 2


func _initialize() -> void:
	var fight := ""
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--fight="):
			fight = a.substr(8)
		elif a.begins_with("--only="):
			only = a.substr(7)
	DirAccess.make_dir_recursive_absolute("build")
	if fight != "":
		var i := int(fight.get_slice("/", 0))
		var n := int(fight.get_slice("/", 1))
		var out := { }
		var path := "build/auto_fought_%d.json" % i
		if only == "mangonel" and FileAccess.file_exists(path): # re-fight only the mangonel set, keep the rest of the shard
			out = JSON.parse_string(FileAccess.get_file_as_string(path))
		var all := matchups()
		for m in all.size():
			if m % n != i or (only == "mangonel" and not all[m].get("mangonel_set", false)) or (only == "field" and all[m].kind != "field"):
				continue
			var t0 := Time.get_ticks_msec()
			out[str(m)] = SEEDS.map(
				func(s: int) -> Dictionary:
					return _fight(all[m], s),
			)
			print(
				"fought %d %s (%.1f s)" % [m, all[m].label, (Time.get_ticks_msec() - t0) / 1000.0]
			)
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string(JSON.stringify(out))
		f.close()
		quit(0)
		return
	_report()
	quit(0)


## The 24 fitted matchups, then the held-out ones: { label, kind, att (faction key), city, ratio, held_out, att_units,
## def_units }.
static func matchups() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.append_array(_build([{ humans = HUMANS, dead = DEAD }], SIZES, RATIOS, false))
	out.append_array(_build(HELD_OUT_MIXES, HELD_OUT_SIZES, HELD_OUT_RATIOS, true))
	out.append_array(_siege_variants())
	out.append_array(_roster())
	out.append_array(_mangonel_set())
	return out


## Phase 7 Task 14: the mangonel setups (see MANGONEL_TOWERS).
static func _mangonel_set() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for m: Dictionary in _build([{ humans = HUMANS, dead = DEAD }], HELD_OUT_SIZES, [1.0, 1.5], true):
		if m.kind != "siege" or m.att != "humans":
			continue
		for with in [false, true]:
			var x := m.duplicate(true)
			x.mangonel_set = true
			x.towers = MANGONEL_TOWERS
			x.label = "%s towers=%d%s" % [m.label, MANGONEL_TOWERS, " +mangonel" if with else ""]
			if with:
				x.att_units.merge(MANGONEL_EXTRA)
			out.append(x)
	return out


## Phase 7 Task 11: the roster setups (see ROSTER_MIXES), each field and siege, the mix attacking.
static func _roster() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for kind in ["field", "siege"]:
		for r: Dictionary in ROSTER_MIXES:
			var mix := { name = r.name, humans = HUMANS, dead = DEAD }
			mix[r.att] = r.units
			var m: Dictionary = _build([mix], HELD_OUT_SIZES, [r.ratio], true).filter(
				func(x: Dictionary) -> bool:
					return x.kind == kind and x.att == r.att,
			)[0]
			if kind == "siege":
				m.att_units.merge(r.extra)
			m.roster = true
			m.label = "%s +%s" % [m.label, ",".join(r.extra.keys())] if kind == "siege" else m.label
			out.append(m)
	return out


## Phase B Task 5: the main mix's sieges with ladders and hunger (see the header).
static func _siege_variants() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for m in _build([{ humans = HUMANS, dead = DEAD }], SIZES, [1.0, 2.0], false):
		if m.kind != "siege":
			continue
		var spots: int = CityLayouts.BY_SIZE[m.city].ladders.size()
		for v in [[0, false], [spots, false], [spots, true]]:
			var w := m.duplicate()
			w.ladders = v[0]
			w.hungry = v[1]
			w.siege_set = true
			w.label = "%s ladders=%d%s" % [m.label, v[0], " hungry" if v[1] else ""]
			out.append(w)
	return out


static func _build(mixes: Array, sizes: Array, ratios: Array, held_out: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for kind in ["field", "siege"]:
		for mix: Dictionary in mixes:
			for att in ["humans", "dead"]:
				for n_dead: int in sizes:
					for ratio: float in ratios:
						var share := 0.0
						for w: float in mix.dead.values():
							share += w
						var dead := { }
						for k: String in mix.dead:
							if roundi(mix.dead[k] * n_dead / share) > 0:
								dead[k] = roundi(mix.dead[k] * n_dead / share)
						# Humans scaled so the attacker is `ratio` x stronger (Humans attack) or weaker by it (Dead attack).
						var want := ratio if att == "humans" else 1.0 / ratio
						var k := want * _old_strength(dead) / _old_strength(mix.humans)
						var humans := { }
						for key: String in mix.humans:
							if roundi(mix.humans[key] * k) > 0:
								humans[key] = roundi(mix.humans[key] * k)
						if humans.is_empty():
							humans.spearman = 1
						out.append(
							{
								label = "%s %s-attacks %s dead=%d x%.1f"
								% [kind, att, mix.get("name", "main"), n_dead, ratio],
								kind = kind,
								att = att,
								city = "village" if n_dead == SIZES[0] else "town",
								ratio = ratio,
								held_out = held_out,
								att_units = humans if att == "humans" else dead,
								def_units = dead if att == "humans" else humans,
							},
						)
	return out


## What AutoResolve.strength was before this task: the sum of count x hp x dmg / attack_time.
static func _old_strength(units: Dictionary) -> float:
	var s := 0.0
	for key: String in units:
		var u: Dictionary = GameData.UNITS[key]
		if not u.get("engine", false): # a ram's dmg is on the gate only
			s += units[key] * u.hp * u.dmg / u.attack_time
	return s


static func setup(m: Dictionary, seed: int) -> BattleSetup:
	var st := BattleSetup.new()
	st.seed = seed
	st.sides = [
		{
			faction = m.att,
			controller = "ai",
			hero = "",
			units = m.att_units.duplicate(),
			at = Vector2.ZERO,
		},
		{
			faction = "dead" if m.att == "humans" else "humans",
			controller = "ai",
			hero = "",
			units = m.def_units.duplicate(),
			at = Vector2.ZERO,
		},
	]
	st.arena = BattleSetup.arena_for(st.total_units(), m.kind != "siege")
	if m.kind == "siege":
		var wall_hp: float = CampaignData.BUILDINGS.wall.gate_hp[WALL]
		st.add_city(CityLayouts.BY_SIZE[m.city], 1, WALL, wall_hp, m.get("towers", TOWERS))
		st.ladders = m.get("ladders", 0)
		st.sides[1].hungry = m.get("hungry", false)
	else:
		st.sides[0].at = Vector2(0.3 * st.arena.size.x, st.arena.size.y / 2.0)
		st.sides[1].at = Vector2(0.7 * st.arena.size.x, st.arena.size.y / 2.0)
		st.holder = 1 # as Campaign: the defender stood on the ground and waits for the attacker (the computer's plan reads it)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	if m.kind == "siege":
		st.terrain = BattleSetup.random_terrain(
			rng,
			st.arena,
			CampaignData.BATTLE_TERRAIN,
			st.sides[1].at,
		)
	else: # a field battle is fought on a ground (the seeds take turns, as the campaign's nodes do)
		var g: Dictionary = CampaignData.GROUND[
			CampaignData.GROUND.keys()[seed % CampaignData.GROUND.size()]
		]
		var clear := st.start_zones()
		if g.get("river", false): # as Campaign.battle_setup: a river ground is fought across a river (Task 11)
			st.add_river(rng)
			clear.append_array(st.river_clear())
		st.terrain = BattleSetup.ground_terrain(rng, st.arena, g, clear)
	if m.kind == "siege":
		st.drop_terrain_near_city()
	return st


## One fought battle: { winner, loss: [side 0 share, side 1 share], time }.
static func _fight(m: Dictionary, seed: int) -> Dictionary:
	var st := setup(m, seed)
	var sim := BattleSim.new(st)
	while not sim.over() and sim.time < CAP:
		sim.step()
	return _summary(st, sim.result())


static func _summary(st: BattleSetup, r: BattleResult) -> Dictionary:
	var loss := []
	for i in 2:
		var brought := 0
		for c: int in st.sides[i].units.values():
			brought += c
		var lost := 0
		for c: int in r.losses[i].values():
			lost += c
		loss.append(float(lost) / maxf(brought, 1.0))
	return { winner = r.winner, loss = loss, time = r.duration }


func _report() -> void:
	var fought := { }
	for i in 64:
		var path := "build/auto_fought_%d.json" % i
		if not FileAccess.file_exists(path):
			break
		fought.merge(JSON.parse_string(FileAccess.get_file_as_string(path)))
	var all := matchups()
	var agree := [0, 0, 0, 0, 0] # fitted, held out, siege variants, roster (phase 7), mangonel (Task 14)
	var err := [0.0, 0.0, 0.0, 0.0, 0.0]
	var n := [0, 0, 0, 0, 0]
	var fit := { } # AUTO_MANGONEL_TOWER candidate -> [agreements, summed winner loss error] over the mangonel set
	var fit_wall := { } # the same for AUTO_MANGONEL_WALL
	var loser := { err = 0.0, fought = 0.0, calc = 0.0, n = 0 } # the beaten side of the field battles (Task 11)
	for m in all.size():
		if not fought.has(str(m)):
			printerr("no fought result for matchup %d: run the --fight shards first" % m)
			quit(1)
			return
		var f: Array = fought[str(m)]
		var c: Array[Dictionary] = []
		for s: int in SEEDS:
			var st := setup(all[m], s)
			var rng := RandomNumberGenerator.new()
			rng.seed = s
			c.append(_summary(st, AutoResolve.resolve(st, rng)))
		var fw := _att_wins(f)
		var cw := _att_wins(c)
		var ok := (fw * 2 > SEEDS.size()) == (cw * 2 > SEEDS.size())
		var fl := _winner_loss(f)
		var cl := _winner_loss(c)
		var g: int = 4 if all[m].get("mangonel_set", false) else (3 if all[m].get("roster", false) else (
			2 if all[m].get("siege_set", false) else (1 if all[m].held_out else 0)
		))
		if g == 4:
			for w: float in MANGONEL_FIT:
				var cw2: Array[Dictionary] = []
				for s: int in SEEDS:
					var rng2 := RandomNumberGenerator.new()
					rng2.seed = s
					var st2 := setup(all[m], s)
					cw2.append(_summary(st2, AutoResolve.resolve(st2, rng2, { mangonel_tower = w })))
				var r: Array = fit.get(w, [0, 0.0])
				r[0] += 1 if (fw * 2 > SEEDS.size()) == (_att_wins(cw2) * 2 > SEEDS.size()) else 0
				r[1] += absf(fl - _winner_loss(cw2))
				fit[w] = r
			for w: float in MANGONEL_WALL_FIT:
				var cw3: Array[Dictionary] = []
				for s: int in SEEDS:
					var rng3 := RandomNumberGenerator.new()
					rng3.seed = s
					var st3 := setup(all[m], s)
					cw3.append(_summary(st3, AutoResolve.resolve(st3, rng3, { mangonel_wall = w })))
				var r: Array = fit_wall.get(w, [0, 0.0])
				r[0] += 1 if (fw * 2 > SEEDS.size()) == (_att_wins(cw3) * 2 > SEEDS.size()) else 0
				r[1] += absf(fl - _winner_loss(cw3))
				fit_wall[w] = r
		agree[g] += 1 if ok else 0
		err[g] += absf(fl - cl)
		n[g] += 1
		if all[m].kind == "field" and g < 3: # AUTO_LOSER stays over the 28 field matchups it was made for
			var fl2 := _loser_loss(f)
			var cl2 := _loser_loss(c)
			loser.err += absf(fl2 - cl2)
			loser.fought += fl2
			loser.calc += cl2
			loser.n += 1
		var st0 := setup(all[m], 1)
		print(
			(
				"MATCH %2d %-46s units=%d/%d att_wins fought=%d/3 calc=%d/3 winner_loss fought=%.2f calc=%.2f %s"
				% [
					m,
					all[m].label,
					_count(st0, 0),
					_count(st0, 1),
					fw,
					cw,
					fl,
					cl,
					"ok" if ok else "DIFF",
				]
			)
		)
	print("AUTO agree=%d/%d loss_err=%.3f" % [agree[0], n[0], err[0] / n[0]])
	print("AUTO_HOLDOUT agree=%d/%d loss_err=%.3f" % [agree[1], n[1], err[1] / n[1]])
	print("AUTO_SIEGE agree=%d/%d loss_err=%.3f" % [agree[2], n[2], err[2] / n[2]])
	print("AUTO_ROSTER agree=%d/%d loss_err=%.3f" % [agree[3], n[3], err[3] / n[3]])
	print("AUTO_MANGONEL agree=%d/%d loss_err=%.3f" % [agree[4], n[4], err[4] / n[4]])
	for w: float in MANGONEL_FIT:
		print("AUTO_MANGONEL_FIT mangonel_tower=%.3f agree=%d/%d loss_err=%.3f" % [w, fit[w][0], n[4], fit[w][1] / n[4]])
	for w: float in MANGONEL_WALL_FIT:
		print(
			"AUTO_MANGONEL_WALL_FIT mangonel_wall=%.3f agree=%d/%d loss_err=%.3f"
			% [w, fit_wall[w][0], n[4], fit_wall[w][1] / n[4]]
		)
	print(
		"AUTO_LOSER loser_err=%.3f fought_loss=%.3f calc_loss=%.3f n=%d"
		% [loser.err / loser.n, loser.fought / loser.n, loser.calc / loser.n, loser.n]
	)


static func _count(st: BattleSetup, side: int) -> int:
	var n := 0
	for c: int in st.sides[side].units.values():
		n += c
	return n


static func _att_wins(runs: Array) -> int:
	var n := 0
	for r: Dictionary in runs:
		n += 1 if int(r.winner) == 0 else 0
	return n


## The share of troops the beaten side lost, averaged over the seeds (a battle with no winner counts 1).
static func _loser_loss(runs: Array) -> float:
	var s := 0.0
	for r: Dictionary in runs:
		s += r.loss[1 - int(r.winner)] if int(r.winner) >= 0 else 1.0
	return s / runs.size()


static func _winner_loss(runs: Array) -> float:
	var s := 0.0
	for r: Dictionary in runs:
		s += r.loss[int(r.winner)] if int(r.winner) >= 0 else 1.0
	return s / runs.size()
