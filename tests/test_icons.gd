extends RefCounted
## Phase E Task 9b (owner): every troop type has its own ink icon, and a promotion line keeps one base picture (the
## icon id is "<base>_<detail>", InkIcons.base_of) so the player knows a Spearman's Halberdier from the icon alone.

var tree: SceneTree
var vp: SubViewport


func needs_tree() -> bool:
	return true


func setup() -> void:
	vp = SubViewport.new()
	vp.size = Vector2i(400, 400)
	tree.root.add_child(vp)


func teardown() -> void:
	vp.free()


func _keys() -> Array:
	return GameData.UNITS.keys().filter(func(k: String) -> bool: return GameData.UNITS[k].cls != "structure")


func test_icons_unique() -> void:
	var seen := { }
	for k: String in _keys():
		var icon: String = GameData.UNITS[k].get("icon", "")
		T.ok(icon != "", "%s has an icon" % k)
		T.ok(not seen.has(icon), "%s shares the icon '%s' with %s" % [k, icon, seen.get(icon, "")])
		seen[icon] = k


func test_every_icon_draws() -> void:
	var icons: Array = _keys().map(func(k: String) -> String: return GameData.UNITS[k].icon)
	var c := Control.new()
	c.size = Vector2(400, 400)
	c.draw.connect(
		func() -> void:
			for i in icons.size():
				var at := Vector2(i % 8, i / 8) * 48.0
				InkIcons.draw(c, Rect2(at, Vector2(44, 44)), icons[i])
				InkIcons.draw(c, Rect2(at + Vector2(10, 10), Vector2(28, 28)), icons[i], Color.RED)
	)
	vp.add_child(c)
	await tree.process_frame
	await tree.process_frame
	for icon: String in icons:
		T.ok(InkIcons.has(icon), "InkIcons knows '%s'" % icon)


func test_line_shares_base() -> void:
	for k: String in _keys():
		var base := InkIcons.base_of(GameData.UNITS[k].icon)
		for n: String in GameData.UNITS[k].get("next", []):
			T.eq(InkIcons.base_of(GameData.UNITS[n].icon), base, "%s and its promotion %s share a base" % [k, n])
