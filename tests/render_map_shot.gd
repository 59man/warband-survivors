extends SceneTree
## Dev picture of the campaign war map, not a test. Run on a virtual display (never on the desktop):
## xvfb-run -a -s "-screen 0 1280x800x24" godot --path . -s tests/render_map_shot.gd -- --out=build/shots/m.png [--size=fixed|small|medium|large] [--seed=N] [--factions=N] [--zoom=F] [--pan=X,Y] [--select] [--attack]
## `fixed` is the hand-made map of a new campaign; the others are Campaign.generated maps with the Humans as faction 0. --zoom=F zooms
## about the middle of the map frame by F, --pan=X,Y drags the map by X,Y pixels, --select selects the first army and
## puts the cursor on the farthest place. --attack sends every other faction's army (the first one twice as strong, the second
## half as strong) at the viewer's home from 4 or 5 road steps off, so the arrows, pips and the turn report show.


func _initialize() -> void:
	var out := "build/shots/m.png"
	var size := "fixed"
	var map_seed := 1
	var factions := 3
	var zoom := 1.0
	var pan := Vector2.ZERO
	var select := false
	var attack := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.get_slice("=", 1)
		elif a.begins_with("--size="):
			size = a.get_slice("=", 1)
		elif a.begins_with("--seed="):
			map_seed = int(a.get_slice("=", 1))
		elif a.begins_with("--factions="):
			factions = int(a.get_slice("=", 1))
		elif a.begins_with("--zoom="):
			zoom = float(a.get_slice("=", 1))
		elif a.begins_with("--pan="):
			pan = Vector2(float(a.get_slice(",", 0).get_slice("=", 1)), float(a.get_slice(",", 1)))
		elif a == "--select":
			select = true
		elif a == "--attack":
			attack = true
	await process_frame
	Controls.ensure()
	var camp: Campaign = (
		Campaign.create(map_seed)
		if size == "fixed"
		else Campaign.from_state(Campaign.generated(map_seed, size, "humans", factions))
	)
	if attack:
		_send_foes(camp)
	var m := MapScreen.new()
	root.add_child(m)
	m.open(camp)
	for i in 3:
		await process_frame
	if zoom != 1.0:
		m.zoom_at(MapScreen.MAP_RECT.get_center(), zoom)
	if pan != Vector2.ZERO:
		m.pan_by(pan)
	if select:
		m.army_pin(camp.state.armies[0].id).pressed.emit()
		m.node_buttons[m.node_buttons.size() - 1].grab_focus()
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(out.get_base_dir())
	print("SHOT ", out, " err=", root.get_texture().get_image().save_png(out))
	quit()


## Every faction but the viewer's (0) sends its first army at the viewer's home, standing 4 or 5 road steps from it (the
## target is what the computer stores: the home's cell); the first army has twice the men, the second half.
func _send_foes(camp: Campaign) -> void:
	var home: int = camp.state.factions[0].home
	var starts: Array[int] = []
	for n in camp.map().nodes.size():
		var steps := _hops(camp, n, home)
		if steps == 4 or steps == 5:
			starts.append(n)
	if starts.is_empty(): # a map with no node that far: the first place that is not the home itself
		for n in camp.map().nodes.size():
			if n != home:
				starts.append(n)
	var k := 0
	for a: Dictionary in camp.state.armies:
		if a.faction == 0:
			continue
		a.cell = camp.node_cell(starts[(k * 2) % starts.size()])
		a.target = camp.node_cell(home)
		var counts := Regiments.counts(a.regiments)
		for u: String in counts:
			counts[u] = roundi(counts[u] * (2.0 if k == 0 else 0.5))
		a.regiments = camp.state.new_regiments(counts)
		k += 1


## Road steps between two map nodes: the roads' graph hops.
func _hops(camp: Campaign, a: int, b: int) -> int:
	var adj := { }
	for r: Array in camp.map().roads:
		if not adj.has(r[0]):
			adj[r[0]] = []
		if not adj.has(r[1]):
			adj[r[1]] = []
		adj[r[0]].append(r[1])
		adj[r[1]].append(r[0])
	var d := { a: 0 }
	var queue: Array[int] = [a]
	var head := 0
	while head < queue.size():
		var n: int = queue[head]
		head += 1
		for o: int in adj.get(n, []):
			if not d.has(o):
				d[o] = d[n] + 1
				queue.append(o)
	return d.get(b, -1)
