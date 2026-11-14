extends SceneTree
## godot --headless --path . -s tests/scripted_battle.gd -- --preset=last_stand --seed=1
## Plays a preset with every side computer-controlled and prints one BATTLE line.

const CAP := 20.0 * 60.0 # sim seconds


func _initialize() -> void:
	var preset := "last_stand"
	var seed := 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--preset="):
			preset = a.substr(9)
		elif a.begins_with("--seed="):
			seed = int(a.substr(7))
	if not Presets.names().has(preset):
		printerr("unknown preset ", preset)
		quit(1)
		return
	var p := Presets.play(preset, seed, CAP)
	var r: BattleResult = p.result
	var parts: Array[String] = []
	for i in r.survivors.size():
		var kv: Array[String] = []
		for k in r.survivors[i]:
			kv.append("%s:%d" % [k, r.survivors[i][k]])
		parts.append("%d{%s}" % [i, ",".join(kv)])
	print(
		"BATTLE preset=%s winner=%d time=%.1f survivors=%s step_avg=%.2f step_max=%.2f peak_units=%d"
		% [preset, r.winner, r.duration, ";".join(parts), p.step_avg, p.step_max, p.peak]
	)
	quit(0)
