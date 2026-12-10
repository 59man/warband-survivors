extends RefCounted
## CampaignState.migrate_regiments turns the old unit-count maps of a save (`units`, `garrison`) into regiments, with
## the ids and next_regiment a converted state keeps when it is migrated again. The old save files themselves are
## refused by SaveGame now (before the living map), so the old shapes are made from a current state here.


func _old_state() -> Dictionary:
	var d := CampaignState.create(1).to_dict()
	d.erase("next_regiment")
	for a: Dictionary in d.armies:
		a.units = Regiments.counts(a.regiments)
		a.erase("regiments")
	for c: Dictionary in d.cities:
		c.garrison = Regiments.counts(c.garrison_regiments)
		c.erase("garrison_regiments")
	return d


func test_old_saves_become_regiments() -> void:
	var d := _old_state()
	var old_armies: Array = []
	for a: Dictionary in d.get("armies", []):
		old_armies.append(a.get("units", { }).duplicate(true))
	var old_cities: Array = []
	for c: Dictionary in d.get("cities", []):
		old_cities.append(c.get("garrison", { }).duplicate(true))

	CampaignState.migrate_regiments(d)

	var ids: Array = []
	for i in d.get("armies", []).size():
		_check_entry("army %d" % i, d.armies[i], "units", "regiments", old_armies[i], ids)
	for i in d.get("cities", []).size():
		_check_entry("city %d" % i, d.cities[i], "garrison", "garrison_regiments", old_cities[i], ids)

	var seen := { }
	for id: int in ids:
		T.ok(not seen.has(id), "regiment id %d is not repeated" % id)
		seen[id] = true
	ids.sort()
	T.eq(ids, range(1, ids.size() + 1), "ids are 1..n")
	T.eq(d.get("next_regiment", 0), ids.size() + 1, "next_regiment is n + 1")


func test_migrate_twice_is_same() -> void:
	var d := _old_state()
	CampaignState.migrate_regiments(d)
	var once := d.duplicate(true)
	CampaignState.migrate_regiments(d)
	T.eq(d, once, "migrating a converted state changes nothing")


func _check_entry(
	label: String, entry: Dictionary, old_key: String, new_key: String, old: Dictionary, ids: Array
) -> void:
	T.ok(not entry.has(old_key), "%s has no %s" % [label, old_key])
	T.ok(entry.has(new_key), "%s has %s" % [label, new_key])
	var regs: Array = entry.get(new_key, [])
	T.eq(Regiments.counts(regs), _without_zero(old), "%s men match the old counts" % label)
	for r: Dictionary in regs:
		T.ok(r.men >= 1, "%s regiment %s has men" % [label, r.key])
		T.ok(r.men <= Regiments.size_of(r.key), "%s regiment %s fits one regiment" % [label, r.key])
		ids.append(r.id)


func _without_zero(counts: Dictionary) -> Dictionary:
	var out := { }
	for k: String in counts:
		if counts[k] > 0:
			out[k] = counts[k]
	return out