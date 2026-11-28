extends SceneTree
## Phase 7 exit test (Ruling 22): two Humans armies of about 20000 gold, "Shield and shot" (swordsmen, crossbowmen, lamp
## sisters, a chaplain) and "Horse and bow" (knights, outriders, longbowmen, spearmen), each against the same 20000-gold
## Dead army on plain and in forest, seeds 1 to 3, every side computer-played (Presets.built, the quick battle builder's
## path). Not part of the test run or selfcheck; about 10 min.
##   godot --headless --path . -s tests/exit_test_p7.gd [-- --seeds=3]
## Prints one EXIT line per battle (winner, time, Humans and Dead troops left, Humans routed share = troops that fled or
## were routing at the end over the troops it brought) and one EXIT_SUM line per army and ground (means over the seeds).

const ARMIES := {
	"shield_shot": { "swordsman": 200, "crossbowman": 125, "lamp_sister": 30, "chaplain": 7 },
	"horse_bow": { "knight": 60, "outrider": 40, "longbowman": 55, "spearman": 66 },
}
const DEAD := { "swarm": 1000, "charger": 150, "shooter": 200, "corpse_candle": 20, "rot_cantor": 20 }
const GROUNDS := ["plain", "forest"]
const CAP := 20.0 * 60.0


func _initialize() -> void:
	var seeds := 3
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seeds="):
			seeds = int(a.substr(8))
	print("EXIT_GOLD dead=%d %s" % [ArmyBuilder.price(DEAD), " ".join(ARMIES.keys().map(func(k: String) -> String: return "%s=%d" % [k, ArmyBuilder.price(ARMIES[k])]))])
	for army: String in ARMIES:
		for ground: String in GROUNDS:
			var sum := { wins = 0, time = 0.0, left = 0.0, dead_left = 0.0, routed = 0.0 }
			for s in range(1, seeds + 1):
				var r := _fight(ARMIES[army], ground, s)
				print(
					"EXIT army=%s ground=%s seed=%d winner=%d time=%.1f humans_left=%d/%d dead_left=%d/%d routed=%.2f"
					% [army, ground, s, r.winner, r.time, r.left, r.brought, r.dead_left, r.dead_brought, r.routed]
				)
				sum.wins += 1 if r.winner == 0 else 0
				sum.time += r.time / seeds
				sum.left += float(r.left) / r.brought / seeds
				sum.dead_left += float(r.dead_left) / r.dead_brought / seeds
				sum.routed += r.routed / seeds
			print(
				"EXIT_SUM army=%s ground=%s humans_win=%d/%d time=%.1f humans_left=%.2f dead_left=%.2f routed=%.2f"
				% [army, ground, sum.wins, seeds, sum.time, sum.left, sum.dead_left, sum.routed]
			)
	quit(0)


## One battle: {winner, time, left, brought, dead_left, dead_brought, routed}.
static func _fight(humans: Dictionary, ground: String, seed_n: int) -> Dictionary:
	var sides: Array[Dictionary] = [
		{ faction = "humans", controller = "ai", units = humans },
		{ faction = "dead", controller = "ai", units = DEAD },
	]
	var sim := BattleSim.new(Presets.built(sides, ground, { }, seed_n))
	while not sim.over() and sim.time < CAP:
		sim.step()
	var out := { winner = sim.winner(), time = sim.time, left = 0, brought = 0, dead_left = 0, dead_brought = 0, routed = 0.0 }
	var ran := 0
	for u in sim.units:
		if u.structure or u.key == GameData.FACTIONS.humans.hero or u.key == GameData.FACTIONS.dead.get("hero", ""):
			continue
		if u.side == 0:
			out.brought += 1
			out.left += 1 if not u.dead or u.fled else 0
			ran += 1 if u.fled or (u.routed and not u.dead) else 0
		else:
			out.dead_brought += 1
			out.dead_left += 1 if not u.dead or u.fled else 0
	out.routed = float(ran) / maxi(out.brought, 1)
	return out
