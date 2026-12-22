extends SceneTree
## Phase 3 Task 11: grid search of the field knobs of AutoResolve against the fought battles saved by
## tests/auto_resolve_check.gd (run its --fight shards first). Not part of the test run or selfcheck.
##   godot --headless --path . -s tests/auto_resolve_fit.gd [-- --top=12]
## Searches AUTO_FIELD_CLASS_DPS.rng and .cav (inf stays 1), AUTO_FIELD_LOSS, AUTO_ROUT_KEEP, AUTO_JITTER and
## AUTO_MORALE_POWER (a troop's hit points count (morale / MORALE.default) to this power; 0 = the plain formula) over the field
## matchups (fitted and held-out: sieges do not use these knobs), calculating with the same seeds and random draws as
## AutoResolve.resolve. Score = agreements (the same side wins most of the 3 seeds) first, then the summed errors of the
## winner's and the loser's loss share. Prints the best combinations; the last line `FIT_CHECK` is the current
## CampaignData values scored the same way, to compare with the real report (they must agree).
## `-- --siege` (or after the field grid): a random search with a fixed seed over the class weights and AUTO_SIEGE on every
## siege setup, calculated by AutoResolve.resolve itself (its `tune`), so it scores exactly as the report; `SIEGE_CHECK` is
## the current values. About a minute (`--tries=N`).

const Check := preload("res://tests/auto_resolve_check.gd")
const SEEDS := [1, 2, 3]
const RNG := [2.0, 4.0, 6.0, 8.0, 10.0, 12.0, 14.0, 16.0, 20.0, 24.0, 30.0, 40.0, 60.0]
const CAV := [0.25, 0.35, 0.5, 0.7, 1.0, 1.5, 2.0, 3.0]
const LOSS := [0.5, 0.6, 0.7, 0.8, 0.9, 1.0, 1.2, 1.5, 2.0]
const KEEP := [0.15, 0.2, 0.25, 0.3, 0.35]
const POWER := [0.0, 1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0]
var _rngs: Array = RNG
var _cavs: Array = CAV
var _powers: Array = POWER
const JITTER := [0.1, 0.2, 0.3]


func _initialize() -> void:
	var top := 12
	var siege_only := false
	for a in OS.get_cmdline_user_args():
		if a == "--siege":
			siege_only = true
		elif a.begins_with("--tries="):
			_tries = int(a.substr(8))
		elif a.begins_with("--top="):
			top = int(a.substr(6))
		elif a.begins_with("--weights="): # --weights=10,0.5 : search only with these class weights (the computer's odds do not move)
			_rngs = [float(a.get_slice("=", 1).get_slice(",", 0))]
			_cavs = [float(a.get_slice("=", 1).get_slice(",", 1))]
		elif a.begins_with("--powers="): # --powers=4,4.5,5
			_powers = Array(a.get_slice("=", 1).split(","))
			_powers = _powers.map(
				func(x):
					return float(x),
			)
	var fought := { }
	for i in 64:
		var path := "build/auto_fought_%d.json" % i
		if not FileAccess.file_exists(path):
			break
		fought.merge(JSON.parse_string(FileAccess.get_file_as_string(path)))
	if siege_only:
		_fit_siege(fought)
		quit(0)
		return
	var cases: Array[Dictionary] = [] # one per field matchup: its fought summary and the raw sums per seed
	var all: Array[Dictionary] = Check.matchups()
	for m in all.size():
		var mm: Dictionary = all[m]
		if mm.kind != "field" or mm.get("roster", false): # the roster setups are scored in the report only
			continue
		var per_seed := []
		for s: int in SEEDS:
			var rng := RandomNumberGenerator.new()
			rng.seed = s
			per_seed.append({ r0 = rng.randf(), r1 = rng.randf() })
		cases.append(
			{
				m = m,
				held = mm.held_out,
				fought = fought[str(m)],
				units = [mm.att_units, mm.def_units],
				draws = per_seed,
				raw = { }, # power -> [raw sums of side 0, of side 1]
			},
		)
	var rows := []
	for pw: float in _powers + [CampaignData.AUTO_MORALE_POWER]:
		for c in cases:
			c.raw[pw] = [_raw(all[c.m].att_units, pw), _raw(all[c.m].def_units, pw)]
	for pw: float in _powers:
		for rg: float in _rngs:
			for cv: float in _cavs:
				for ls: float in LOSS:
					for kp: float in KEEP:
						for jt: float in JITTER:
							rows.append(
								_score(
									cases,
									{ rng = rg, cav = cv, loss = ls, keep = kp, jit = jt, pw = pw },
								)
							)
	rows.sort_custom(
		func(a: Dictionary, b: Dictionary) -> bool:
			return a.agree > b.agree or (a.agree == b.agree and a.err < b.err),
	)
	for i in mini(top, rows.size()):
		_print(rows[i])
	for pw: float in _powers: # the best of each power, to see what the morale term buys
		var best_pw: Dictionary = { }
		for r in rows:
			if r.p.pw == pw:
				best_pw = r
				break
		print("BEST_AT_POWER_", pw)
		_print(best_pw)
	print("CROSS_CHECK (fitted on the 12 main-mix matchups only, scored on the 16 held-out ones)")
	var cv: Dictionary = rows[0]
	for r in rows:
		if r.fit_agree > cv.fit_agree or (r.fit_agree == cv.fit_agree and r.w_fit < cv.w_fit):
			cv = r
	_print(cv)
	for part in ["fit_agree", "held_agree"]: # the best each part can do alone (the targets need 9/12 and 15/16 here, see decisions.md)
		var best: Dictionary = rows[0]
		for r in rows:
			if r[part] > best[part] or (r[part] == best[part] and r.err < best.err):
				best = r
		print("BEST_OF_", part)
		_print(best)
	var same: Array = rows.filter(
		# the best that keeps the class weights, so SideAI.power (the computer's odds) does not move
		func(r: Dictionary) -> bool:
			return (
				r.p.rng == CampaignData.AUTO_FIELD_CLASS_DPS.rng
				and r.p.cav == CampaignData.AUTO_FIELD_CLASS_DPS.cav
				and r.p.pw == CampaignData.AUTO_MORALE_POWER
			),
	)
	print("BEST_WITH_CURRENT_CLASS_WEIGHTS_AND_POWER")
	for i in mini(5, same.size()):
		_print(same[i])
	var cur := _score(
		cases,
		{
			rng = CampaignData.AUTO_FIELD_CLASS_DPS.rng,
			cav = CampaignData.AUTO_FIELD_CLASS_DPS.cav,
			loss = CampaignData.AUTO_FIELD_LOSS,
			keep = CampaignData.AUTO_ROUT_KEEP,
			jit = CampaignData.AUTO_JITTER,
			pw = CampaignData.AUTO_MORALE_POWER,
		},
	)
	print("FIT_CHECK (current values)")
	_print(cur)
	_fit_siege(fought)
	quit(0)


## [lowest, highest] of each number the siege search may try: class weights, then AUTO_SIEGE.
const SIEGE_RANGE := {
	weights = { rng = [1.0, 10.0], cav = [0.3, 3.0], mage = [0.5, 6.0], siege = [0.5, 4.0] },
	siege = { shots = [0.02, 3.0], tower = [0.3, 12.0], men = [0.02, 3.0], climb = [10.0, 900.0] },
}
var _tries := 3000


func _fit_siege(fought: Dictionary) -> void:
	var all: Array[Dictionary] = Check.matchups()
	var cases := []
	for m in all.size():
		var mm: Dictionary = all[m]
		if mm.kind == "field":
			continue
		var g: int = 4 if mm.get("mangonel_set", false) else (3 if mm.get("roster", false) else (
			2 if mm.get("siege_set", false) else (1 if mm.held_out else 0)
		))
		cases.append({ g = g, label = mm.label, fought = fought[str(m)], setups = SEEDS.map(func(sd: int) -> BattleSetup: return Check.setup(mm, sd)) })
	var cur := { weights = CampaignData.AUTO_CLASS_DPS.duplicate(), siege = CampaignData.AUTO_SIEGE.duplicate() }
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var best: Array = [_score_cases(cases, cur)]
	_print_siege(best[0], "SIEGE_CHECK")
	for i in _tries:
		var r := _score_cases(cases, _vary(best[i % best.size()].tune if i % 3 > 0 else { }, cur, rng))
		best.append(r)
		best.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.score > b.score)
		best.resize(mini(best.size(), 6))
	for r: Dictionary in best:
		_print_siege(r, "SIEGE_BEST")
	for i in cases.size():
		print("  %s %s" % [cases[i].label, best[0].rows[i]])


## A new set of numbers: half of `from`'s moved by about a third, or all of them drawn anew when `from` is empty.
func _vary(from: Dictionary, cur: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var t: Dictionary = (cur if from.is_empty() else from).duplicate(true)
	for part: String in SIEGE_RANGE:
		for k: String in SIEGE_RANGE[part]:
			var lo: float = SIEGE_RANGE[part][k][0]
			var hi: float = SIEGE_RANGE[part][k][1]
			if from.is_empty():
				t[part][k] = exp(rng.randf_range(log(lo), log(hi)))
			elif rng.randf() < 0.5:
				t[part][k] = clampf(t[part][k] * exp(rng.randfn(0.0, 0.35)), lo, hi)
	return t


func _print_siege(r: Dictionary, head: String) -> void:
	var parts := []
	for g in 5:
		if r.n[g] > 0:
			parts.append("%s=%d/%d (%.3f)" % [["fit", "held", "siege", "roster", "mangonel"][g], r.agree[g], r.n[g], r.err[g] / r.n[g]])
	print("%s %s  %s %s" % [head, " ".join(parts), r.tune.weights, r.tune.siege])


## Agreements and winner loss errors per group (0 fitted, 1 held-out, 2 ladder/hunger, 3 roster, 4 mangonel) with `tune` passed to
## AutoResolve.resolve.
func _score_cases(cases: Array, tune: Dictionary) -> Dictionary:
	var agree := [0, 0, 0, 0, 0]
	var err := [0.0, 0.0, 0.0, 0.0, 0.0]
	var n := [0, 0, 0, 0, 0]
	var rows := []
	for c: Dictionary in cases:
		var calc := []
		for k in SEEDS.size():
			var rng := RandomNumberGenerator.new()
			rng.seed = SEEDS[k]
			var st: BattleSetup = c.setups[k]
			calc.append(Check._summary(st, AutoResolve.resolve(st, rng, tune)))
		var fw := Check._att_wins(c.fought)
		var cw := Check._att_wins(calc)
		agree[c.g] += 1 if (fw * 2 > SEEDS.size()) == (cw * 2 > SEEDS.size()) else 0
		var fl := Check._winner_loss(c.fought)
		var cl := Check._winner_loss(calc)
		err[c.g] += absf(fl - cl)
		n[c.g] += 1
		rows.append("fought=%d/3 %.2f calc=%d/3 %.2f" % [fw, fl, cw, cl])
	var score: float = -err.reduce(func(a: float, b: float) -> float: return a + b, 0.0) / cases.size() # agreements first, then the mean error
	for k: int in agree:
		score += k
	return { tune = tune, agree = agree, err = err, n = n, score = score, rows = rows }


func _print(r: Dictionary) -> void:
	var p: Dictionary = r.p
	print(
		"power=%.1f rng=%.2f cav=%.2f loss=%.2f keep=%.2f jit=%.2f  agree fit=%d/12 held=%d/16  winner_err fit=%.3f held=%.3f  loser_err=%.3f"
		% [
			p.pw,
			p.rng,
			p.cav,
			p.loss,
			p.keep,
			p.jit,
			r.fit_agree,
			r.held_agree,
			r.w_fit,
			r.w_held,
			r.l_err,
		]
	)


## Per class sums of dmg / attack_time and the hit points of an army (no hero in the check).
static func _raw(units: Dictionary, power: float) -> Dictionary:
	var t := { inf = 0.0, rng = 0.0, cav = 0.0, hp = 0.0 }
	for key: String in units:
		var u: Dictionary = GameData.UNITS[key]
		t[u.cls] += units[key] * u.dmg / u.attack_time
		t.hp += units[key] * u.hp * pow(
			u.get("morale", GameData.MORALE.default) / GameData.MORALE.default,
			power,
		)
	return t


func _score(cases: Array[Dictionary], p: Dictionary) -> Dictionary:
	var fit_agree := 0
	var held_agree := 0
	var w_fit := 0.0
	var w_held := 0.0
	var l_err := 0.0
	var n_fit := 0
	var n_held := 0
	for c in cases:
		var calc_wins := 0
		var w_sum := 0.0
		var l_sum := 0.0
		var f_w := 0.0
		var f_l := 0.0
		for k in SEEDS.size():
			var s := [0.0, 0.0]
			for i in 2:
				var r: Dictionary = c.raw[p.pw][i]
				var dps: float = r.inf + r.rng * p.rng + r.cav * p.cav
				var r01: float = c.draws[k].r0 if i == 0 else c.draws[k].r1
				s[i] = dps * r.hp * (1.0 + (-p.jit + r01 * 2.0 * p.jit))
			var win := 0 if s[0] >= s[1] else 1
			var share := 1.0 - sqrt(1.0 - s[1 - win] / maxf(s[win], 0.001))
			share = pow(share, p.loss)
			var brought := 0
			var lost_w := 0
			var lost_l := 0
			var brought_l := 0
			for key: String in c.units[win]:
				brought += c.units[win][key]
				lost_w += floori(c.units[win][key] * share)
			for key: String in c.units[1 - win]:
				brought_l += c.units[1 - win][key]
				lost_l += c.units[1 - win][key] - floori(c.units[1 - win][key] * p.keep)
			calc_wins += 1 if win == 0 else 0
			w_sum += float(lost_w) / maxf(brought, 1.0)
			l_sum += float(lost_l) / maxf(brought_l, 1.0)
			var f: Dictionary = c.fought[k]
			var fw := int(f.winner)
			f_w += f.loss[fw] if fw >= 0 else 1.0
			f_l += f.loss[1 - fw] if fw >= 0 else 1.0
		var fought_wins := 0
		for f: Dictionary in c.fought:
			fought_wins += 1 if int(f.winner) == 0 else 0
		var ok := (fought_wins * 2 > SEEDS.size()) == (calc_wins * 2 > SEEDS.size())
		var n := float(SEEDS.size())
		var we := absf(w_sum / n - f_w / n)
		l_err += absf(l_sum / n - f_l / n)
		if c.held:
			held_agree += 1 if ok else 0
			w_held += we
			n_held += 1
		else:
			fit_agree += 1 if ok else 0
			w_fit += we
			n_fit += 1
	var agree := fit_agree + held_agree
	var err := w_fit + w_held + l_err
	return {
		p = p,
		agree = agree,
		err = err,
		fit_agree = fit_agree,
		held_agree = held_agree,
		w_fit = w_fit / maxf(n_fit, 1),
		w_held = w_held / maxf(n_held, 1),
		l_err = l_err / maxf(n_fit + n_held, 1),
	}
