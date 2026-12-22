class_name Regiments
extends RefCounted
## Phase E (Rulings 1, 2, 9): the men of one troop key as regiments, `{key, men}` Dictionaries. Pure helpers over
## GameData; sim/, campaign/ and game/ may all use them.


## Men in one regiment of `key`: the unit block's own `regiment`, else its class's, else 1 (the hero, structures).
static func size_of(key: String) -> int:
	var u: Dictionary = GameData.UNITS.get(key, { })
	if u.has("regiment"):
		return maxi(1, u.regiment)
	return maxi(1, GameData.CLASSES.get(u.get("cls", ""), { }).get("regiment", 1))


## `count` men as the fewest regiments that hold them, spread evenly, larger first (75 at 60: 38, 37).
static func split(key: String, count: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if count <= 0:
		return out
	var n := ceili(count / float(size_of(key)))
	for i in n:
		out.append({ key = key, men = count / n + (1 if i < count % n else 0) })
	return out


## `units` (key to men) as regiments, per key in the Dictionary's order.
static func from_counts(units: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for k: String in units:
		out.append_array(split(k, units[k]))
	return out


## Key to total men.
static func counts(regs: Array) -> Dictionary:
	var out := { }
	for r: Dictionary in regs:
		out[r.key] = out.get(r.key, 0) + r.men
	return out


## Total men.
static func men(regs: Array) -> int:
	var n := 0
	for r: Dictionary in regs:
		n += r.men
	return n


## Removes `n` men of `key`, as if one at a time from the fullest regiment of that key (first on a tie); drops a regiment
## at 0. Computed at once: every regiment over a level comes down to it, then the first ones give one man more.
static func take_losses(regs: Array, key: String, n: int) -> void:
	if n <= 0:
		return
	var mine := regs.filter(func(r: Dictionary) -> bool: return r.key == key)
	var over := func(level: int) -> int: # the men above `level`
		var sum := 0
		for r: Dictionary in mine:
			sum += maxi(r.men - level, 0)
		return sum
	var lo := 0
	var hi := 0
	for r: Dictionary in mine:
		hi = maxi(hi, r.men)
	while lo < hi: # the lowest level that `n` men reach
		@warning_ignore("integer_division")
		var mid := (lo + hi) / 2
		if over.call(mid) <= n:
			hi = mid
		else:
			lo = mid + 1
	var rest: int = n - over.call(lo)
	for r: Dictionary in mine:
		if r.men >= lo:
			r.men = lo - (1 if rest > 0 else 0)
			rest -= 1
	for k in range(regs.size() - 1, -1, -1):
		if regs[k].key == key and regs[k].men <= 0:
			regs.remove_at(k)


## Men lost per regiment, id to men, when the men of each key not in `survivors` (key to men) are taken from `regs`
## ({id, key, men}) with take_losses: the fullest first (phase E Task 13: auto-resolve, and a result with no
## regiment_losses).
static func losses_of(regs: Array, survivors: Dictionary) -> Dictionary:
	var left := []
	for i in regs.size():
		var c: Dictionary = regs[i].duplicate()
		c.at = i # take_losses drops emptied ones, and ids of -1 (presets) collide: match by this
		left.append(c)
	var all := counts(regs)
	for k: String in all:
		take_losses(left, k, all[k] - survivors.get(k, 0))
	var kept := { }
	for r: Dictionary in left:
		kept[r.at] = r.men
	var out := { }
	for i in regs.size():
		if regs[i].men > kept.get(i, 0):
			out[regs[i].id] = out.get(regs[i].id, 0) + regs[i].men - kept.get(i, 0)
	return out


## `[field, waiting]`: regiments in order go onto the field while their men fit under `cap`, the first always (Ruling 9).
static func fit(regs: Array, cap: int) -> Array:
	var field := []
	var waiting := []
	var used := 0
	for r: Dictionary in regs:
		if waiting.is_empty() and (field.is_empty() or used + r.men <= cap):
			field.append(r)
			used += r.men
		else:
			waiting.append(r)
	return [field, waiting]
