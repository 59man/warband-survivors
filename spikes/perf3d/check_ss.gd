extends SceneTree


# Throwaway: proves every *_ss.glb imports as 1 surface with a colour array, and counts team-marked vertices.
func _init() -> void:
	for k in [
		"swarm",
		"spearman",
		"archer",
		"rider",
		"charger",
		"hero",
		"hunter",
		"recruit",
		"shooter",
		"squire",
	]:
		var n: Node = (load("res://assets/models/%s_ss.glb" % k) as PackedScene).instantiate()
		var mi: MeshInstance3D = _find(n)
		var arr := mi.mesh.surface_get_arrays(0)
		var col: PackedColorArray = arr[Mesh.ARRAY_COLOR]
		var team := 0
		for c in col:
			if c.a > 0.5:
				team += 1
		print(
			"%-9s surfaces=%d colors=%d team_alpha1=%d verts=%d"
			% [k, mi.mesh.get_surface_count(), col.size(), team, arr[Mesh.ARRAY_VERTEX].size()]
		)
		n.free()
	quit()


func _find(n: Node) -> MeshInstance3D:
	if n is MeshInstance3D:
		return n
	for c in n.get_children():
		var r := _find(c)
		if r:
			return r
	return null
