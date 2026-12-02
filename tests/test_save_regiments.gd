extends RefCounted
## Phase E Task 13: CampaignState.migrate_regiments turns the old unit-count maps of a save (`units`, `garrison`)
## into regiments, with the ids and next_regiment a converted state keeps when it is migrated again.

const DIR := "res://tests/saves"


func test_old_saves_become_regiments() -> void:
	for file in _save_files():
		var r := SaveGame._read(DIR.path_join(file))
		T.eq(r.error, "", "%s reads without error" % file)
		if r.error != "" or r.data.version >= 7: # version 7 on is saved as regiments
			continue
		var d: Dictionary = r.data.state
		var old_armies: Array = []
		for a: Dictionary in d.get("armies", []):
			old_armies.append(a.get("units", { }).duplicate(true))
		var old_cities: Array = []
		for c: Dictionary in d.get("cities", []):
			old_cities.append(c.get("garrison", { }).duplicate(true))

		CampaignState.migrate_regiments(d)

		var ids: Array = []
		for i in d.get("armies", []).size():
			_check_entry(file, "army %d" % i, d.armies[i], "units", "regiments", old_armies[i], ids)
		for i in d.get("cities", []).size():
			_check_entry(file, "city %d" % i, d.cities[i], "garrison", "garrison_regiments", old_cities[i], ids)

		var seen := { }
		for id: int in ids:
			T.ok(not seen.has(id), "%s regiment id %d is not repeated" % [file, id])
			seen[id] = true
		ids.sort()
		T.eq(ids, range(1, ids.size() + 1), "%s ids are 1..n" % file)
		T.eq(d.get("next_regiment", 0), ids.size() + 1, "%s next_regiment is n + 1" % file)


func test_migrate_twice_is_same() -> void:
	var files := _save_files()
	T.ok(files.size() > 0, "there is a save file to migrate")
	if files.is_empty():
		return
	var d: Dictionary = SaveGame._read(DIR.path_join(files[0])).data.state
	CampaignState.migrate_regiments(d)
	var once := d.duplicate(true)
	CampaignState.migrate_regiments(d)
	T.eq(d, once, "migrating a converted state changes nothing")


func _check_entry(
	file: String, label: String, entry: Dictionary, old_key: String, new_key: String, old: Dictionary, ids: Array
) -> void:
	T.ok(not entry.has(old_key), "%s %s has no %s" % [file, label, old_key])
	T.ok(entry.has(new_key), "%s %s has %s" % [file, label, new_key])
	var regs: Array = entry.get(new_key, [])
	T.eq(Regiments.counts(regs), _without_zero(old), "%s %s men match the old counts" % [file, label])
	for r: Dictionary in regs:
		T.ok(r.men >= 1, "%s %s regiment %s has men" % [file, label, r.key])
		T.ok(r.men <= Regiments.size_of(r.key), "%s %s regiment %s fits one regiment" % [file, label, r.key])
		ids.append(r.id)


func _without_zero(counts: Dictionary) -> Dictionary:
	var out := { }
	for k: String in counts:
		if counts[k] > 0:
			out[k] = counts[k]
	return out


func _save_files() -> Array[String]:
	var out: Array[String] = []
	for f in DirAccess.get_files_at(DIR):
		if f.begins_with("v") and f.ends_with(".save"):
			out.append(f)
	out.sort()
	return out
