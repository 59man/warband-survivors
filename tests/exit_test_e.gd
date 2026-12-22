extends SceneTree
## Phase E exit stand-in (Ruling 13), about 2 min: godot --headless --path . -s tests/exit_test_e.gd [-- --seeds=N]
## 1. Two equal Humans armies (a swordsman regiment and a rider regiment each) fight on open ground, plans scripted with
##    BattleSim.attack / order_units. Side 1 always sends both regiments at side 0's foot. Side 0's foot does the same; its
##    riders either charge that foot head on ("frontal", the mirror of side 1) or first ride round to a point behind its
##    wing and charge from there ("flank"). Target over 12 seeds: flank wins >= 9, frontal <= 6.
##    Line: `EXIT_E flank=a/12 frontal=b/12`.
## 2. 40 riders charge 60 walking recruits from 30 m and from 5 m (tests/test_impact.gd's battle): the recruits' hit points
##    lost in the 3 s after the first rider blow, seeds 1 to 3 summed (nobody dies in 3 s, Task 4 notes), long over short.
##    Target >= 1.5. Line: `EXIT_E charge_ratio=x long=.. short=..`.

const ARMY := { swordsman = 60, rider = 40 }
const LIMIT := 600.0 # s; a battle still going then is no win
const ROUND_AHEAD := 30.0 # m the flank point lies past the foe foot's centre (towards side 0's riders' wing)
const ROUND_BEHIND := 25.0 # m the flank point lies behind the foe foot's centre
const ROUND_NEAR := 8.0 # m from the flank point at which the riders turn and charge


func _initialize() -> void:
	var seeds := 12
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seeds="):
			seeds = int(a.substr(8))
	var wins := { flank = 0, frontal = 0 }
	for plan: String in wins:
		for s in range(1, seeds + 1):
			var r := battle(s, plan)
			print("EXIT_E_BATTLE plan=%s seed=%d winner=%d time=%.1f" % [plan, s, r[0], r[1]])
			if r[0] == 0:
				wins[plan] += 1
	print("EXIT_E flank=%d/%d frontal=%d/%d" % [wins.flank, seeds, wins.frontal, seeds])
	var long_hp := 0.0
	var short_hp := 0.0
	for s in [1, 2, 3]:
		long_hp += maxf(hp_lost_after_first_rider_hit(charge_battle(30.0, s), 3.0), 0.0)
		short_hp += maxf(hp_lost_after_first_rider_hit(charge_battle(5.0, s), 3.0), 0.0)
	print("EXIT_E charge_ratio=%.2f long=%.0f short=%.0f" % [long_hp / maxf(short_hp, 1.0), long_hp, short_hp])
	quit(0)


## One battle: [winner (-1 none by LIMIT), time].
func battle(seed_n: int, plan: String) -> Array:
	var st := BattleSetup.new()
	st.seed = seed_n
	st.sides = [side_of(), side_of()]
	st.arena = BattleSetup.arena_for(st.total_units(), true)
	st.sides[0].at = Vector2(0.3 * st.arena.size.x, st.arena.size.y / 2.0)
	st.sides[1].at = Vector2(0.7 * st.arena.size.x, st.arena.size.y / 2.0)
	var sim := BattleSim.new(st)
	var foot := [band_of(sim, 0, "inf"), band_of(sim, 1, "inf")]
	sim.attack(1, sim.group_ids(1, "all"), foot[0])
	sim.attack(0, sim.group_ids(0, "inf"), foot[1])
	var riding := plan == "flank"
	var round := round_point(sim)
	if riding:
		sim.order_units(0, sim.group_ids(0, "cav"), BattleSim.Order.HOLD, round)
	else:
		sim.attack(0, sim.group_ids(0, "cav"), foot[1])
	while not sim.over() and sim.time < LIMIT:
		sim.step()
		if riding:
			var cav := sim.group_ids(0, "cav")
			if cav.is_empty() or centre(sim, cav).distance_to(round) <= ROUND_NEAR:
				riding = false
				var busy := SideAI.engaged_riders(sim, 0, centre(sim, cav)) # as the computer's riders do (SideAI._flank)
				if not sim.attack(0, cav, busy if busy >= 0 else foot[1]):
					sim.give_order(0, "cav", BattleSim.Order.CHARGE)
	return [sim.winner(), sim.time]


func side_of() -> Dictionary:
	return { faction = "humans", controller = "human", hero = "", units = ARMY, at = Vector2.ZERO }


## The band_key of `side`'s first band of class `cls`.
func band_of(sim: BattleSim, side: int, cls: String) -> int:
	return BattleSim.band_key(sim.units[sim.group_ids(side, cls)[0]])


func centre(sim: BattleSim, ids: Array[int]) -> Vector2:
	var sum := Vector2.ZERO
	for id in ids:
		sum += sim.units[id].pos
	return sum / maxf(ids.size(), 1)


## Behind side 1's foot, past its wing on side 0's riders' side: where the flank plan's riders ride before they charge.
func round_point(sim: BattleSim) -> Vector2:
	var foe := sim.group_ids(1, "inf")
	var c := centre(sim, foe) if not foe.is_empty() else sim.arena.get_center()
	var back := centre(sim, sim.group_ids(0, "inf")).direction_to(c)
	var wing := signf(centre(sim, sim.group_ids(0, "cav")).y - c.y)
	var p := c + back * ROUND_BEHIND + Vector2(0.0, (wing if wing != 0.0 else 1.0) * ROUND_AHEAD)
	return p.clamp(sim.arena.position + Vector2(10, 10), sim.arena.end - Vector2(10, 10))


## tests/test_impact.gd's charge: 40 riders against 60 walking recruits `gap` m apart, both charging.
func charge_battle(gap: float, seed_n: int) -> BattleSim:
	var st := BattleSetup.new()
	st.seed = seed_n
	st.arena = Rect2(Vector2.ZERO, Vector2(200, 120))
	st.sides = [
		{ faction = "humans", controller = "human", hero = "", units = { rider = 40 }, at = Vector2(40, 60) },
		{ faction = "humans", controller = "human", hero = "", units = { recruit = 60 }, at = Vector2(40 + gap, 60) },
	]
	var s := BattleSim.new(st)
	s.give_order(0, "all", BattleSim.Order.CHARGE)
	s.give_order(1, "all", BattleSim.Order.CHARGE)
	return s


## Recruit hp lost in the `secs` seconds after the first rider blow; -1.0 if none lands.
func hp_lost_after_first_rider_hit(s: BattleSim, secs: float) -> float:
	var t0 := -1.0
	var before := 0.0
	while t0 < 0.0 and s.time < 100.0:
		var hp_before := recruit_hp(s)
		s.step()
		for e in s.events:
			if e.kind == "hit" and s.units[e.attacker].key == "rider":
				t0 = s.time
				before = hp_before
				break
	if t0 < 0.0:
		return -1.0
	while s.time < t0 + secs:
		s.step()
	return before - recruit_hp(s)


func recruit_hp(s: BattleSim) -> float:
	var sum := 0.0
	for u in s.units:
		if u.key == "recruit":
			sum += maxf(u.hp, 0.0)
	return sum
