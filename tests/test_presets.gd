extends RefCounted


func test_every_preset_has_units() -> void:
	for n in Presets.names():
		var st := Presets.make(n, 1)
		T.ok(not st.terrain.is_empty(), n + " terrain")
		for i in st.sides.size():
			var count := 0
			for k in st.sides[i].units:
				count += st.sides[i].units[k]
			for w in st.waves:
				if w.side == i:
					for k in w.units:
						count += w.units[k]
			T.ok(count > 0, "%s side %d has units" % [n, i])


func test_last_stand_peaks_above_300_for_every_seed() -> void:
	var lowest := 100000
	for seed in range(1, 6):
		lowest = mini(lowest, Presets.play("last_stand", seed).peak)
	T.ok(lowest > 300, "lowest peak %d" % lowest)


func test_mirror_is_deterministic() -> void:
	var hs: Array[int] = []
	for r in 2:
		var s := BattleSim.new(Presets.make("mirror", 5))
		for i in 600:
			s.step()
		hs.append(s.state_hash())
	T.eq(hs[0], hs[1], "same hash")


func test_mirror_ends_with_the_loser_routed_not_killed() -> void:
	var s := BattleSim.new(Presets.make("mirror", 1))
	while not s.over() and s.time < 600.0: # 143 s (phase 6 Task 5; 187 s at the battle pace)
		s.step()
	T.ok(s.over(), "the battle ended")
	var loser := 1 - s.winner()
	# Survivors that ran: routed on the field or fled off it (a rout that spreads empties the field before the end).
	var ran := 0
	var kept := 0
	for u in s.units:
		if u.side == loser and u.max_morale > 0.0 and (u.fled or not u.dead):
			if u.fled or u.routed:
				ran += 1
			else:
				kept += 1
	T.ok(ran > kept, "the loser's survivors ran: %d ran, %d did not" % [ran, kept])
	T.ok(not s.result().survivors[loser].is_empty(), "the loser has survivors")
	T.eq(s.fighting(loser), 0, "none of them fighting")
