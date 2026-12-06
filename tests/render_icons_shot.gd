extends SceneTree
## Dev picture, not a test: a contact sheet of every troop icon, one 1280 px wide PNG per faction, by promotion line, the
## troop's name under each icon, shown at 64 px, at card size (44) and at the compact card's 28. Run on a virtual display:
## xvfb-run -a -s "-screen 0 1280x800x24" godot --path . -s tests/render_icons_shot.gd -- --out=build/shots/e_icons_sheet
## writes <out>_<faction>.png

const CELL := Vector2(150, 118)
const COLS := 8
const HEAD := 52.0


func _initialize() -> void:
	var out := "build/shots/e_icons_sheet"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(out.get_base_dir())
	for f: String in GameData.FACTIONS:
		await _sheet(f, out)
	quit()


## Rows of [title, [keys]] for a faction: every promotion line of two or more on its own row, the single troops by class.
func _rows(faction: String) -> Array:
	var mine: Array = GameData.UNITS.keys().filter(
		func(k: String) -> bool: return GameData.UNITS[k].get("faction", "") == faction and GameData.UNITS[k].cls != "structure",
	)
	var promoted := { }
	for k: String in mine:
		for n: String in GameData.UNITS[k].get("next", []):
			promoted[n] = true
	var rows: Array = []
	var singles := { }
	for k: String in mine:
		if promoted.has(k):
			continue
		var line: Array = [k]
		var i := 0
		while i < line.size():
			for n: String in GameData.UNITS[line[i]].get("next", []):
				if not line.has(n):
					line.append(n)
			i += 1
		if line.size() > 1:
			rows.append(["%s line" % GameData.UNITS[k].name, line])
		else:
			var c: String = GameData.UNITS[k].cls
			singles[c] = singles.get(c, []) + [k]
	for c: String in singles:
		rows.append([{ "mage": "Mages", "siege": "Siege", "inf": "Other foot", "cav": "Other riders", "rng": "Other shooters", "hero": "Captain" }.get(c, c), singles[c]])
	return rows


func _sheet(faction: String, out: String) -> void:
	var rows := _rows(faction)
	var h := HEAD
	for r: Array in rows:
		h += 26.0 + ceilf(r[1].size() / float(COLS)) * CELL.y
	var vp := SubViewport.new()
	vp.size = Vector2i(1280, int(h) + 10)
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var c := Control.new()
	c.size = Vector2(vp.size)
	var fc: Color = GameData.FACTIONS[faction].colour
	c.draw.connect(
		func() -> void:
			var head := UiTheme.font("head")
			var body := UiTheme.font("body")
			c.draw_rect(Rect2(Vector2.ZERO, c.size), Ink.PAPER)
			c.draw_rect(Rect2(0, 0, c.size.x, 6), fc)
			c.draw_string(head, Vector2(20, 38), "%s: troop icons" % GameData.FACTIONS[faction].name, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Ink.BLOOD)
			var y := HEAD
			for r: Array in rows:
				c.draw_string(body, Vector2(20, y + 16), r[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Ink.FADED)
				c.draw_line(Vector2(20, y + 22), Vector2(1260, y + 22), Ink.INK_SOFT, 1.0)
				y += 26.0
				for i in r[1].size():
					var k: String = r[1][i]
					var at := Vector2(20 + (i % COLS) * CELL.x, y + (i / COLS) * CELL.y)
					var icon: String = GameData.UNITS[k].icon
					InkIcons.draw(c, Rect2(at, Vector2(64, 64)), icon, fc)
					InkIcons.draw(c, Rect2(at + Vector2(74, 0), Vector2(44, 44)), icon, fc)
					InkIcons.draw(c, Rect2(at + Vector2(74, 48), Vector2(28, 28)), icon, fc)
					c.draw_string(body, at + Vector2(0, 92), GameData.UNITS[k].name, HORIZONTAL_ALIGNMENT_LEFT, CELL.x - 8, 15, Ink.INK)
					c.draw_string(body, at + Vector2(0, 108), "T%d  %s" % [GameData.UNITS[k].get("tier", 1), icon], HORIZONTAL_ALIGNMENT_LEFT, CELL.x - 8, 11, Ink.FADED)
				y += ceilf(r[1].size() / float(COLS)) * CELL.y
	)
	vp.add_child(c)
	root.add_child(vp)
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var path := "%s_%s.png" % [out, faction]
	print("SHOT ", path, " err=", vp.get_texture().get_image().save_png(path))
	vp.queue_free()
