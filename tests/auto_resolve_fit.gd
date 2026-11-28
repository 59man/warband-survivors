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
## Phase 7 Task 11: `-- --roster` (or after the field grid) searches the mage and siege class weights and AUTO_RAM_GATE over
## the 8 roster setups (matchups 80 to 87, the only ones with mages, sappers or rams), calculated by AutoResolve.resolve itself
## (its `tune`), so it scores exactly as the report; `ROSTER_CHECK` is the current values.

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
const MAGE := [0.0, 0.25, 0.5, 1.0, 1.5, 2.0, 3.0, 4.0, 6.0, 8.0]
const SIEGE := [0.25, 0.5, 1.0, 2.0, 4.0, 8.0]
const RAM_GATE := [0.0, 0.1, 0.15, 0.2, 0.25, 0.3, 0.375]


func _initialize() -> void:
	var top := 12
	var roster_only := false
	for a in OS.get_cmdline_user_args():
		if a == "--roster":
			roster_only = true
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
	if roster_only:
		_fit_roster(fought, top)
		quit(0)
		return
	var cases: Array[Dictionary] = [] # one per field matchup: its fought summary and the raw sums per seed
	var all: Array[Dictionary] = Check.matchups()
	for m in all.size():
		var mm: Dictionary = all[m]
		if mm.kind != "field" or mm.get("roster", false): # the roster setups have their own search (_fit_roster)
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
	_fit_roster(fought, top)
	quit(0)


## Phase 7 Task 11. The field `mage` weight over the roster's field setups (the only field ones with mages; the field `siege`
## weight has no setup to fit it, no sappers there, and stays). Then the siege knobs over every siege setup (the 12 fitted, 16
## held-out, 24 ladder and hunger, 4 roster ones), in two stages: the old knobs (rng, cav, gate, tower, wall) with the new ones
## at their data values, then mage, siege and ram_gate for the best old sets. A row passes when the siege part keeps AUTO and
## AUTO_HOLDOUT at their targets (the field part fixed: 12/12 and 15/16 now, so sieges >= 8/12 and >= 13/16). Order: passing,
## roster agreements, all agreements, the summed winner loss error. `ROSTER_CHECK` is the current values.
func _fit_roster(fought: Dictionary, top: int) -> void:
	var all: Array[Dictionary] = Check.matchups()
	var field_cases := []
	var siege_cases := []
	for m in all.size():
		var mm: Dictionary = all[m]
		var roster: bool = mm.get("roster", false)
		if mm.kind == "field" and not roster:
			continue
		var g: int = 3 if roster else (
			2 if mm.get("siege_set", false) else (1 if mm.held_out else 0)
		)
		(field_cases if mm.kind == "field" else siege_cases).append(
			{
				m = m,
				g = g,
				label = mm.label,
				field = mm.kind == "field",
				fought = fought[str(m)],
				setups = SEEDS.map(
					func(sd: int) -> BattleSetup:
						return Check.setup(mm, sd),
				),
			},
		)
	print("ROSTER_FIELD_MAGE")
	for fm: float in MAGE:
		var w := CampaignData.AUTO_FIELD_CLASS_DPS.duplicate()
		w.mage = fm
		_print_siege(_score_cases(field_cases, { weights = w }), "field_mage=%.2f" % fm)
	var cur: Dictionary = _siege_tune()
	var rows := []
	for rg: float in SIEGE_RNG:
		for cv: float in SIEGE_CAV:
			for gt: float in GATE:
				for tw: float in TOWER:
					for wl: float in WALL:
						var t := cur.duplicate(true)
						t.weights.rng = rg
						t.weights.cav = cv
						t.gate = gt
						t.tower = tw
						t.wall = wl
						rows.append(_score_cases(siege_cases, t))
	rows.sort_custom(_better)
	var rows2 := []
	var bases: Array = [cur] # the data's old knobs first: the new ones fitted with nothing else moved
	for i in mini(20, rows.size()):
		if rows[i].tune != cur:
			bases.append(rows[i].tune)
	var same := [] # rows2 entries built on `cur`
	for b: Dictionary in bases:
		for mg: float in MAGE:
			for sg: float in SIEGE:
				for rgate: float in RAM_GATE:
					var t: Dictionary = b.duplicate(true)
					t.weights.mage = mg
					t.weights.siege = sg
					t.ram_gate = rgate
					rows2.append(_score_cases(siege_cases, t))
					if b == cur:
						same.append(rows2[-1])
	rows2.sort_custom(_better)
	same.sort_custom(_better)
	print("SIEGE_BEST_WITH_CURRENT_OLD_KNOBS (only mage, siege and ram_gate move)")
	for i in mini(top, same.size()):
		_print_siege(same[i], "")
	print("SIEGE_BEST")
	for i in mini(top, rows2.size()):
		_print_siege(rows2[i], "")
	print("SIEGE_BEST_ROSTER (most roster agreements, AUTO and AUTO_HOLDOUT targets ignored)")
	var by_roster := rows + rows2
	by_roster.sort_custom(
		func(a: Dictionary, b: Dictionary) -> bool:
			return a.agree[3] > b.agree[3] or (a.agree[3] == b.agree[3] and _better(a, b)),
	)
	for i in mini(5, by_roster.size()):
		_print_siege(by_roster[i], "")
	var now := _score_cases(siege_cases, cur)
	print("ROSTER_CHECK (current values, sieges)")
	_print_siege(now, "")
	for c: Dictionary in siege_cases + field_cases:
		if c.g == 3:
			print("  %s %s" % [c.label, _score_cases([c], cur if not c.field else { }).rows[0]])


const SIEGE_RNG := [1.0, 2.0, 4.0, 8.0, 16.0]
const SIEGE_CAV := [0.5, 1.0, 2.0]
const GATE := [0.0, 0.5, 1.0, 2.0, 4.0]
const TOWER := [0.0, 1.0, 2.0, 4.0, 8.0]
const WALL := [0.0, 0.15, 0.5, 1.0]


## The data's siege values as a `tune`.
static func _siege_tune() -> Dictionary:
	return {
		weights = CampaignData.AUTO_CLASS_DPS.duplicate(),
		ram_gate = CampaignData.AUTO_RAM_GATE,
		gate = CampaignData.AUTO_GATE_WEIGHT,
		tower = CampaignData.AUTO_TOWER_WEIGHT,
		wall = CampaignData.AUTO_WALL_WEIGHT,
	}


static func _passes(r: Dictionary) -> bool:
	return r.agree[0] >= 8 and r.agree[1] >= 13


static func _better(a: Dictionary, b: Dictionary) -> bool:
	if _passes(a) != _passes(b):
		return _passes(a)
	if a.agree[3] != b.agree[3]:
		return a.agree[3] > b.agree[3]
	var ta: int = a.agree[0] + a.agree[1] + a.agree[2] + a.agree[3]
	var tb: int = b.agree[0] + b.agree[1] + b.agree[2] + b.agree[3]
	if ta != tb:
		return ta > tb
	return a.err_sum < b.err_sum


func _print_siege(r: Dictionary, head: String) -> void:
	var t: Dictionary = r.tune
	if head == "":
		head = (
			"rng=%.1f cav=%.2f gate=%.2f tower=%.1f wall=%.2f mage=%.2f siege=%.2f ram_gate=%.3f"
			% [
				t.weights.rng,
				t.weights.cav,
				t.gate,
				t.tower,
				t.wall,
				t.weights.mage,
				t.weights.siege,
				t.ram_gate,
			]
		)
	var parts := []
	for g in 4:
		if r.n[g] > 0:
			parts.append(
				"%s=%d/%d (%.3f)"
				% [["fit", "held", "siege", "roster"][g], r.agree[g], r.n[g], r.err[g] / r.n[g]]
			)
	print(
		"%s  %s%s"
		% [head, " ".join(parts), "" if _passes(r) or r.n[0] == 0 else "  (fails AUTO/HOLDOUT)"]
	)


## Agreements and winner loss errors per group (0 fitted, 1 held-out, 2 ladder/hunger, 3 roster) with `tune` passed to
## AutoResolve.resolve.
func _score_cases(cases: Array, tune: Dictionary) -> Dictionary:
	var agree := [0, 0, 0, 0]
	var err := [0.0, 0.0, 0.0, 0.0]
	var n := [0, 0, 0, 0]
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
	var e := 0.0
	for x: float in err:
		e += x
	return { tune = tune, agree = agree, err = err, n = n, err_sum = e, rows = rows }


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
