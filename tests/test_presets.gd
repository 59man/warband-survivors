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
