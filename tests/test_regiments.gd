extends RefCounted
## Phase E Task 1: regiments, the men of one troop key split into groups of at most its size (data/regiments.gd).


func test_split_even() -> void:
	T.eq(_men(Regiments.split("recruit", 75)), [38, 37], "75 into two")
	T.eq(_men(Regiments.split("recruit", 120)), [60, 60], "120 into two")
	T.eq(_men(Regiments.split("recruit", 7)), [7], "7 into one")
	T.eq(_men(Regiments.split("recruit", 0)), [], "none")
	T.eq(_men(Regiments.split("recruit", -5)), [], "negative")


func test_size_of_overrides() -> void:
	var want := {
		spearman = 60,
		knight = 30,
		halberdier = 40,
		swarm = 120,
		colossus = 1,
		bound_horror = 1,
		lamp_sister = 4,
		ram = 1,
		hunter = 60,
	}
	for k: String in want:
		T.eq(Regiments.size_of(k), want[k], k)


func test_counts_round_trip() -> void:
	for name: String in Presets.names():
		var st := Presets.make(name, 1)
		for d in st.sides:
			var units: Dictionary = d.get("units", { })
			var want := { }
			for k: String in units:
				if units[k] > 0:
					want[k] = units[k]
			T.eq(
				Regiments.counts(Regiments.from_counts(units)),
				want,
				"%s: %s" % [name, str(d.get("faction", ""))],
			)


func test_take_losses_spreads() -> void:
	var regs := Regiments.from_counts({ recruit = 90 })
	T.eq(_men(regs), [45, 45], "90 into two even")
	Regiments.take_losses(regs, "recruit", 40)
	T.eq(_men(regs), [25, 25], "40 losses spread")
	Regiments.take_losses(regs, "recruit", 90)
	T.eq(_men(regs), [], "all gone")
	var uneven: Array = [{ key = "recruit", men = 60 }, { key = "recruit", men = 30 }]
	Regiments.take_losses(uneven, "recruit", 40)
	T.eq(_men(uneven), [25, 25], "the fullest loses first: [60, 30] minus 40")


func test_fit_first_always() -> void:
	var one := Regiments.from_counts({ recruit = 60 })
	var f := Regiments.fit(one, 10)
	T.eq(_men(f[0]), [60], "the first always fits")
	T.eq(_men(f[1]), [], "nothing waits")
	var three := Regiments.split("knight", 90)
	var g := Regiments.fit(three, 60)
	T.eq(_men(g[0]), [30, 30], "two 30s fit under 60")
	T.eq(_men(g[1]), [30], "the third waits")


## The men of each regiment, in order.
func _men(regs: Array) -> Array:
	var out := []
	for r: Dictionary in regs:
		out.append(r.men)
	return out


## The direct sum in take_losses gives what taking the men one at a time from the fullest gave.
func test_losses_equal_one_man_at_a_time() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for _i in 300:
		var a: Array = []
		for _k in rng.randi_range(1, 7):
			a.append({ key = "spearman" if rng.randf() < 0.7 else "archer", men = rng.randi_range(1, 12) })
		var b: Array = a.duplicate(true)
		var n := rng.randi_range(0, 50)
		Regiments.take_losses(a, "spearman", n)
		for _m in n:
			var best := -1
			for k in b.size():
				if b[k].key == "spearman" and (best < 0 or b[k].men > b[best].men):
					best = k
			if best < 0:
				break
			b[best].men -= 1
			if b[best].men <= 0:
				b.remove_at(best)
		T.eq(a, b, "%d men taken" % n)
