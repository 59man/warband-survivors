extends SceneTree
## Every clip of GameData.ANIM as moving pictures for a page (tools/anim_page.sh cuts the sheets up and writes the page): all clips
## in one grid, one picture of the whole sheet per frame, drawn by the game's own shader and models.
## xvfb-run -a -s "-screen 0 1920x1920x24" godot --path . --resolution 1920x1920 -s tools/anim_page.gd -- --out=DIR [--speed=0.5]
## Writes DIR/f_000.png ..., DIR/cells.txt (clip, frames, x, y; tab separated) and the page, DIR/index.md. A shot is shown whole: the
## draw before it (ANIM `aim`) and what follows it (`then`) are in its picture, not in one of their own.

const FPS := 20
const COLS := 8
const CELL := Vector2i(240, 240) # px
const WORLD := 4.0 # metres a cell is wide and high; a bigger model is drawn smaller
const REST := 0.4 # s a blow waits before it comes round again
const SHOWN_BY := { man = "swordsman", mount = "knight", rider = "squire", beast = "war_hound", giant = "colossus", engine = "mangonel" }
const SHOWN_BY_CLIP := { switch = "archer", rider_switch = "centaur_bow", engine_push = "ram", cleave = "hero", cleave_2 = "hero" }


func _initialize() -> void:
	_run.call_deferred()


## The troop that shows clip `clip`: one whose own blow it is, else the usual one of its rig.
func _troop(clip: String) -> String:
	if SHOWN_BY_CLIP.has(clip):
		return SHOWN_BY_CLIP[clip]
	var rig: String = GameData.ANIM[clip].rig
	for key: String in [SHOWN_BY[rig]] + GameData.UNITS.keys():
		if GameData.UNITS[key].get("cls", "") != "hero" and GameData.rig_of(key) == rig:
			var c := GameData.clip_for(rig, GameData.attack_clip_of(key))
			if c == clip or (c != "" and GameData.ANIM[c].get("alts", []).has(clip)):
				return key
	return SHOWN_BY[rig]


## The clips one picture shows one after the other, none for a clip that is part of another's picture.
func _parts(clip: String) -> Array[String]:
	for other: String in GameData.ANIM:
		var o: Dictionary = GameData.ANIM[other]
		if o.get("aim", "") == clip or (o.get("then", "") == clip and not GameData.ANIM[clip].get("rest", false)):
			return []
	var a: Dictionary = GameData.ANIM[clip]
	var out: Array[String] = [clip]
	if a.has("aim"):
		out.push_front(a.aim)
	if a.has("then") and not GameData.ANIM[a.then].get("rest", false):
		out.append(a.then)
	return out


## Whom a clip belongs to: "Humans: Archer, Hunter; Beasts: ..." of the troops whose own blow or shot it is, "" when it is every troop's of the rig
## or another way to do a blow (`alts`, named with the first).
func _users(clip: String) -> String:
	var by := { }
	for key: String in GameData.UNITS:
		var u: Dictionary = GameData.UNITS[key]
		if GameData.clip_for(GameData.rig_of(key), GameData.attack_clip_of(key)) == clip:
			_add(by, u)
	return _named(by)


func _add(by: Dictionary, u: Dictionary) -> void:
	var f: String = GameData.FACTIONS[u.faction].name if GameData.FACTIONS.has(u.get("faction", "")) else "All"
	if not by.has(f):
		by[f] = PackedStringArray()
	if not by[f].has(u.name):
		by[f].append(u.name)


func _named(by: Dictionary) -> String:
	return "; ".join(by.keys().map(func(f: String) -> String: return "%s: %s" % [f, ", ".join(by[f])]))


## The page: a table of pictures per rig, and who uses what.
func _page(cells: Array, speed: String) -> String:
	var md := "# Animations\n\nSpeed: %s (1 = as in the game). Every clip of `GameData.ANIM`, written by `tools/anim_page.sh`.\n\n" % speed
	md += "All factions share the same few skeletons, so these are all the animations there are; one troop shows each, and under every table is the list of who else moves like that. "
	md += "The arrow or stone that flies away is drawn by the battle, not here: on this page it only leaves the hand.\n"
	for rig: String in SHOWN_BY:
		var mine := cells.filter(func(c: Dictionary) -> bool: return c.rig == rig)
		md += "\n## %s\n\n| | | | |\n|---|---|---|---|\n" % rig
		for at in range(0, mine.size(), 4):
			var row := mine.slice(at, at + 4)
			md += "| " + " | ".join(row.map(func(c: Dictionary) -> String: return "![%s](%s.gif)" % [c.clip, c.clip])) + " |\n"
			md += "| " + " | ".join(row.map(func(c: Dictionary) -> String: return "**%s**, %s s, %s" % [c.clip, snappedf(c.length, 0.01), c.troop])) + " |\n"
		var by := { }
		for key: String in GameData.UNITS:
			if GameData.rig_of(key) == rig or (rig == "mount" and GameData.rig_of(key) in ["rider", "beast"]):
				_add(by, GameData.UNITS[key])
		md += "\nThis skeleton: %s.\n" % _named(by)
		for c: Dictionary in mine:
			if _users(c.clip) != "":
				md += "\n- **%s**: %s" % [", ".join([c.clip] + GameData.ANIM[c.clip].get("alts", [])), _users(c.clip)]
		md += "\n"
	return md


func _run() -> void:
	var args := { out = "build/animations", speed = "1" }
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1]
	var speed := float(args.speed)
	var renderer := UnitRenderer.new()
	root.add_child(renderer)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://view/team_colour_mm.gdshader")
	mat.set_shader_parameter("clip_tex", renderer.anim_tables().texture)
	mat.set_shader_parameter("side_color", Color("#3f6fc4"))
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = WORLD * root.size.y / CELL.y
	cam.far = 200.0
	root.add_child(cam)
	cam.look_at_from_position(Vector3(0, 12, 60), Vector3.ZERO)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.7, 0)
	root.add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#8d9182")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.6
	root.add_child(env)
	var list := FileAccess.open(args.out + "/cells.txt", FileAccess.WRITE)
	var shown: Array[MultiMesh] = []
	var frames := 0
	var i := 0
	var cells := []
	for clip: String in GameData.ANIM:
		var a: Dictionary = GameData.ANIM[clip]
		var parts := _parts(clip)
		if parts.is_empty():
			continue
		var length := 0.0
		for p in parts:
			length += GameData.ANIM[p].length
		var key := _troop(clip)
		var mesh: Mesh = load("res://assets/models/%s_ss.glb" % GameData.model_of(key)).instantiate().find_children("*", "MeshInstance3D", true, false)[0].mesh
		var box := mesh.get_aabb()
		var small := minf(1.0, WORLD * 0.62 / maxf(box.size.y, maxf(box.size.x, box.size.z) * 0.8))
		var px := Vector2i(i % COLS, i / COLS) * CELL
		var mid := (Vector2(px) + Vector2(CELL) * Vector2(0.5, 0.88) - Vector2(root.size) / 2.0) * WORLD / CELL.y
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.use_colors = true
		mm.mesh = mesh
		mm.instance_count = 1
		var turned := Basis(Vector3.UP, deg_to_rad(65)).scaled(Vector3.ONE * small)
		var middle := turned * (box.get_center() * Vector3(1, 0, 1))
		mm.set_instance_transform(0, Transform3D(turned, cam.basis * Vector3(mid.x, -mid.y, 0) - Vector3(middle.x, 0, 0)))
		mm.set_instance_color(0, Color.WHITE)
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		node.material_override = mat
		node.custom_aabb = AABB(Vector3.ONE * -500, Vector3.ONE * 1000)
		root.add_child(node)
		shown.append(mm)
		var n := ceili((length + (0.0 if a.loop else REST)) / speed * FPS)
		frames = maxi(frames, n)
		list.store_line("\t".join([clip, str(n), str(px.x), str(px.y)]))
		cells.append({ clip = clip, rig = a.rig, troop = GameData.UNITS[key].name, length = length, parts = parts })
		i += 1
	list.close()
	FileAccess.open(args.out + "/index.md", FileAccess.WRITE).store_string(_page(cells, args.speed))
	if ceili(float(i) / COLS) * CELL.y > root.size.y: # not an assert: that would leave the program running for ever
		print("ANIM_PAGE FAILED: %d clips do not fit, raise the height in tools/anim_page.sh" % i)
		quit(1)
		return
	for f in frames:
		i = 0
		for c: Dictionary in cells:
			var t := float(f) / FPS * speed
			var k := 0
			while k < c.parts.size() - 1 and t >= GameData.ANIM[c.parts[k]].length:
				t -= GameData.ANIM[c.parts[k]].length
				k += 1
			shown[i].set_instance_custom_data(0, Color(0, 2, GameData.ANIM[c.parts[k]].id, t))
			i += 1
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/f_%03d.png" % [args.out, f])
	print("ANIM_PAGE clips=%d frames=%d" % [shown.size(), frames])
	quit()
