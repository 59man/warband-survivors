extends SceneTree
## Balance of a faction's newest hero type (phase 9 Part 3 Task 3): two equal armies of one faction in the open field, one
## led by its fourth hero, the other by each of the older three, both sides and each seed. Not part of the self-check.
##   godot --headless --path . -s tests/hero_check.gd -- --faction=humans [--seeds=N]     (one process per faction)
## Line: `HERO faction=.. hero=.. wins=a/n against {older: wins}`; the plan's target is at most 60 %.

const ARMY := {
	humans = { swordsman = 40, archer = 30, rider = 20 },
	dead = { ossuary_guard = 60, gravebow = 30, barrow_rider = 20 },
	beasts = { gorehorn = 40, centaur_bow = 20, centaur_lancer = 20 },
	crown = { pikeman = 40, musketeer = 40, cuirassier = 16, ribauldequin = 1 },
	cult = { ashguard = 40, slinger = 30, fiend_caller = 2 },
}
const LIMIT := 400.0 # s; a battle still going then is nobody's


func _initialize() -> void:
	var seeds := 2
	var faction := "humans"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seeds="):
			seeds = int(a.substr(8))
		elif a.begins_with("--faction="):
			faction = a.substr(10)
	var heroes: Array = GameData.FACTIONS[faction].heroes
	var hero: String = heroes[-1]
	var wins := { }
	var n := 0
	for old: String in heroes.slice(0, -1):
		wins[old] = 0
		for s in range(1, seeds + 1):
			for side in 2:
				n += 1
				wins[old] += 1 if _battle(faction, [hero, old] if side == 0 else [old, hero], s) == side else 0
	var sum: int = wins.values().reduce(func(a: int, b: int) -> int: return a + b, 0)
	print("HERO faction=%s hero=%s wins=%d/%d against %s" % [faction, hero, sum, n, wins])
	quit(0)


## The winning side of one battle, -1 for none.
func _battle(faction: String, heroes: Array, s: int) -> int:
	var st := BattleSetup.new()
	st.seed = s
	for h: String in heroes:
		var bonus := { }
		var eff := Heroes.effect(Heroes.new_record(h, "x")) # its `start`, as Campaign._hero_bonus
		for k: String in Campaign.BATTLE_BONUS_KEYS:
			if eff.has(k):
				bonus[k] = eff[k]
		st.sides.append({ faction = faction, controller = "ai", hero = h, units = ARMY[faction].duplicate(), at = Vector2.ZERO, bonus = bonus })
	st.arena = BattleSetup.arena_for(st.total_units(), true)
	st.sides[0].at = Vector2(0.35 * st.arena.size.x, st.arena.size.y / 2.0)
	st.sides[1].at = Vector2(0.65 * st.arena.size.x, st.arena.size.y / 2.0)
	var sim := BattleSim.new(st)
	while not sim.over() and sim.time < LIMIT:
		sim.step()
	return sim.result().winner if sim.over() else -1
