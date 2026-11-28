extends SceneTree
## Dev picture of UnitRenderer, not a test. Run on a virtual display (never on the desktop):
## xvfb-run -a -s "-screen 0 1280x800x24" godot --path . -s tests/render_units_shot.gd -- --out=build/shots/units.png [--action]
## Default: 60 units, all ten kinds, side 0 blue facing +X (left), side 1 red facing -X (right).
## Models of NEW_MODELS that GameData.UNITS does not know yet (phase 7 until Task 6) are drawn too, from a stand-in unit
## of the same class. With more than ten kinds the picture has two columns and four units per kind.
## --action: a few units mid-lunge, flashing and mid-death, plus selection rings.
## --keys=a,b,c: only these kinds, one row each (a key whose model exists but that is not in GameData.UNITS yet is
## drawn with the Recruit's numbers).


## model key to the GameData.UNITS key whose stats stand in for it until the data has the new key
const NEW_MODELS := {
	swordsman = "recruit", halberdier = "spearman", crossbowman = "hunter", longbowman = "archer", outrider = "squire",
	knight = "rider", lamp_sister = "hunter", chaplain = "hunter", ram = "spearman",
}
## The Beasts' ten models (phase 7 Task 13b), drawn only with --keys=... until their data blocks arrive (Task 13)
const BEASTS := {
	brute = "recruit", gorehorn = "recruit", bramblehide = "spearman", colossus = "spearman", horn_caller = "recruit",
	centaur = "squire", centaur_lancer = "rider", centaur_bow = "squire", stampede_lord = "rider", war_hound = "squire",
}
const PER_COLUMN := 10


func _initialize() -> void:
	var out := "build/shots/units.png"
	var action := false
	var only: PackedStringArray = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.get_slice("=", 1)
		elif a == "--action":
			action = true
		elif a.begins_with("--keys="):
			only = a.get_slice("=", 1).split(",")
	var cam := Camera3D.new()
	cam.fov = 55.0
	cam.rotation_degrees = Vector3(-55, 0, 0)
	cam.position = Vector3(0, 25.0 * sin(deg_to_rad(55)), 25.0 * cos(deg_to_rad(55)))
	root.add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.shadow_enabled = true
	root.add_child(sun)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(160, 100)
	ground.mesh = plane
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color("#3a4a2a")
	ground.material_override = gm
	root.add_child(ground)
	var r := UnitRenderer.new()
	root.add_child(r)
	r.setup([Color("#27365a"), Color("#62191a")] as Array[Color])
	var units: Array[SimUnit] = []
	var keys: Array = GameData.UNITS.keys().filter(func(k: String) -> bool: return not GameData.UNITS[k].get("structure", false))
	for k in NEW_MODELS:
		if not GameData.UNITS.has(k):
			keys.append(k)
	if not only.is_empty():
		keys = Array(only)
	var wide := keys.size() > PER_COLUMN
	var id := 0
	for k in keys.size():
		var col := k / PER_COLUMN
		for i in 6:
			var side := i / 3
			var x := (-9.0 + i * 2.0) if side == 0 else (9.0 - (5 - i) * 2.0)
			var y := (k % PER_COLUMN - 4.5) * 2.2
			if wide: # two blue and two red per kind (the others wait far off the picture), a wide engine only one per side
				x = (-6.0 if i == 0 else -4.0 if i == 1 else 4.0 if i == 3 else 6.0 if i == 4 else 500.0) + (col - 0.5) * 17.0
				if keys[k] in ["ram", "martyr_ram"] and (i == 1 or i == 4):
					x = 500.0
				if keys[k] in ["ram", "martyr_ram"]:
					x += -1.0 if i == 0 else 1.0
			if keys[k] == "colossus" and not wide and i % 3 != 0: # one huge creature per side, not three on top of each other
				x = 500.0
			var stat: String = NEW_MODELS.get(keys[k], BEASTS.get(keys[k], keys[k]))
			if not GameData.UNITS.has(stat): # a new key with no stand-in yet: the Recruit's numbers
				stat = "recruit"
			var u := SimUnit.from_data(stat, side, Vector2(x, y), id)
			u.key = keys[k]
			u.facing = Vector2.RIGHT if side == 0 else Vector2.LEFT
			units.append(u)
			id += 1
	r.sync(units, 1.0, 1.0 / 60.0, 0.0)
	if action:
		var sel: Array[int] = [0, 1, 2]
		r.set_selected(sel)
		r.play({ kind = "hit", attacker = 6, target = 9, ranged = false, charged = false }) # recruit 6..8 side 0, 9 is side 1
		r.play({ kind = "hit", attacker = 12, target = 3, ranged = false, charged = false })
		for i in [30, 31, 32, 33, 34, 35, 36, 37, 38, 39]:
			r.play({ kind = "death", id = i })
			units[i].dead = true
		r.sync(units, 1.0, 0.0, 0.0)
		for i in 5: # 0.25 s into the fall
			await process_frame
			r.sync(units, 1.0, 0.05, 0.0)
		r.play({ kind = "hit", attacker = 6, target = 9, ranged = false, charged = false }) # restart the lunge so it is mid-way when shot
		await process_frame
		r.sync(units, 1.0, 0.05, 0.0)
	else:
		for i in 3:
			await process_frame
			r.sync(units, 1.0, 1.0 / 60.0, 0.0)
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(out.get_base_dir())
	var err := root.get_texture().get_image().save_png(out)
	print("SHOT ", out, " err=", err, " units=", r.visible_count())
	r.queue_free()
	await process_frame
	quit()
