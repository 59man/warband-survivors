extends SceneTree
## godot --headless --path . -s tests/mage_check.gd [-- --seeds=5] [--only=mend]
## Phase 7 Ruling 10's balance target: for each spell, BASE_N spearmen plus MAGES mages of it against spearmen of the
## same gold (Campaign.unit_value), field, every side computer-played, seeds 1 to 5 (the mage side is side 0 on odd
## seeds, side 1 on even ones): `MAGE spell=... wins=N/5`, target 3 or 4. Then the matchups the ruling names, as `MATCH`
## lines (the same shape: base troops plus mages against base troops of the same gold): area against a Ghoul swarm (curse
## against knights waits for Task 6's Knight). Then per spell what one cast gave on average over every battle
## (`SPELL` lines: damage to foes or health given, divided by the mage's attack_time = the data's `ai_dps`).

const BASE := "spearman"
const BASE_N := 120
const MAGES := 6
const CAP := 20.0 * 60.0
# spell, base troop, base count. Curse against knights waits for Task 6's Knight: riders against riders end at the first
# clash (5 to 110 s, side 0 or 1 by the seed), before a curse can matter.
const MATCHES := [["grave_fire", "swarm", 750]]
# Task 13d: a spell whose side needs more than spearmen: ember_mend takes its heals from Zealot-line troops, so its MAGE line is
# this mix (the spearmen's gold) plus the mothers, against the same mix with the mothers' gold in more spearmen.
const MIX_OF := { "ember_mend": { "spearman": 100, "zealot": 40 } }

var _casts := { } # spell to [casts, amount]


func _initialize() -> void:
	var seeds := 5
	var only := ""
	var base := BASE
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seeds="):
			seeds = int(a.substr(8))
		elif a.begins_with("--only="):
			only = a.substr(7)
		elif a.begins_with("--base="):
			base = a.substr(7)
		elif a == "--control": # the base alone on both sides (--base=): how often side 0 wins an even fight
			var r: Array[String] = []
			for seed in range(1, seeds + 1):
				var army := { }
				army[base] = BASE_N
				var res := _fight(seed, army, army, base)
				r.append("%d:%.0fs" % [res.winner, res.duration])
			print("CONTROL %dx%s each side: %s" % [BASE_N, base, " ".join(r)])
			quit(0)
			return
	for spell: String in GameData.SPELLS:
		if (only == "" or only == spell) and _mage_of(spell) != "":
			if MIX_OF.has(spell):
				_mix_line(spell, MIX_OF[spell], seeds)
			else:
				_line("MAGE", spell, BASE, BASE_N, seeds)
	for m: Array in MATCHES:
		if only == "" or only == m[0]:
			_line("MATCH", m[0], m[1], m[2], seeds)
	for spell: String in _casts:
		var c: Array = _casts[spell]
		var per: float = c[1] / maxf(c[0], 1.0)
		print(
			"SPELL spell=%s casts=%d per_cast=%.2f own_harm=%.2f ai_dps=%.2f (data %.2f)"
			% [
				spell,
				c[0],
				per,
				c[2] / maxf(c[0], 1.0),
				per / GameData.UNITS[_mage_of(spell)].attack_time,
				GameData.SPELLS[spell].ai_dps,
			]
		)
	quit(0)


## The troop that casts `spell` ("" if none yet).
static func _mage_of(spell: String) -> String:
	for k: String in GameData.UNITS:
		if GameData.UNITS[k].get("spell", "") == spell:
			return k
	return ""


func _line(tag: String, spell: String, base: String, n: int, seeds: int) -> void:
	var mage := _mage_of(spell)
	var gold := n * Campaign.unit_value(base) + MAGES * Campaign.unit_value(mage)
	var foe_n := roundi(float(gold) / Campaign.unit_value(base))
	var army := { }
	army[base] = n
	army[mage] = MAGES
	var foe := { }
	foe[base] = foe_n
	var wins := 0
	var times: Array[String] = []
	for seed in range(1, seeds + 1):
		var side := 0 if seed % 2 == 1 else 1
		var r := _fight(seed, army if side == 0 else foe, foe if side == 0 else army, mage)
		wins += 1 if r.winner == side else 0
		times.append("%d:%.0fs" % [r.winner, r.duration])
	print(
		"%s spell=%s army=%dx%s+%dx%s foe=%dx%s wins=%d/%d (%s)"
		% [tag, spell, n, base, MAGES, mage, foe_n, base, wins, seeds, " ".join(times)]
	)


## As _line with a mix of base troops: the foe has the mix plus the mages' gold in more of its first troop.
func _mix_line(spell: String, mix: Dictionary, seeds: int) -> void:
	var mage := _mage_of(spell)
	var army := mix.duplicate()
	army[mage] = MAGES
	var foe := mix.duplicate()
	var first: String = mix.keys()[0]
	foe[first] += roundi(float(MAGES * Campaign.unit_value(mage)) / Campaign.unit_value(first))
	var wins := 0
	var times: Array[String] = []
	for seed in range(1, seeds + 1):
		var side := 0 if seed % 2 == 1 else 1
		var r := _fight(seed, army if side == 0 else foe, foe if side == 0 else army, mage)
		wins += 1 if r.winner == side else 0
		times.append("%d:%.0fs" % [r.winner, r.duration])
	print("MAGE spell=%s army=%s foe=%s wins=%d/%d (%s)" % [spell, str(army), str(foe), wins, seeds, " ".join(times)])


## One field battle (as Presets.make "field" lays it out), every side computer-played; counts the casts.
func _fight(seed: int, a: Dictionary, b: Dictionary, mage: String) -> BattleResult:
	var st := BattleSetup.new()
	st.seed = seed
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var fac: String = GameData.UNITS[mage].faction
	st.sides = [
		{ faction = fac, controller = "ai", hero = "", units = a.duplicate(), regiments = _even_regs(a, b), at = Vector2.ZERO },
		{
			faction = "humans" if fac != "humans" else "dead",
			controller = "ai",
			hero = "",
			units = b.duplicate(),
			regiments = _even_regs(b, a),
			at = Vector2.ZERO,
		},
	]
	st.arena = BattleSetup.arena_for(st.total_units(), true)
	st.sides[0].at = Vector2(0.3 * st.arena.size.x, st.arena.size.y / 2.0)
	st.sides[1].at = Vector2(0.7 * st.arena.size.x, st.arena.size.y / 2.0)
	st.terrain = BattleSetup.random_terrain(
		rng,
		st.arena,
		BattleSetup.field_terrain_count(12),
		st.sides[0].at,
		st.start_zones(),
	)
	var sim := BattleSim.new(st)
	var seen := { } # caster id to the last step it was counted (a heal is one event per mended troop)
	var step := 0
	while not sim.over() and sim.time < CAP:
		sim.step()
		step += 1
		for e in sim.events:
			if e.kind != "spell":
				continue
			if not _casts.has(e.spell):
				_casts[e.spell] = [0, 0.0, 0.0]
			if seen.get(e.caster, -1) != step:
				seen[e.caster] = step
				_casts[e.spell][0] += 1
			_casts[e.spell][1] += e.amount
			_casts[e.spell][2] += e.harm
	return sim.result()


## `units` as regiments, each troop key in no more regiments than `other` has of it (phase E Task 11: the mages' gold
## in spearmen gave the foe one regiment more, and more regiments win on their own; the owner accepts that in play).
static func _even_regs(units: Dictionary, other: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for k: String in units:
		var n := Regiments.split(k, units[k]).size()
		if other.has(k):
			n = mini(n, Regiments.split(k, other[k]).size())
		for i in n:
			out.append({ key = k, men = units[k] / n + (1 if i < units[k] % n else 0) })
	return out
