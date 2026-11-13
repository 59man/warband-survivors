extends SceneTree
## godot --headless --path . -s tests/run.gd
## Runs every res://tests/test_*.gd (sorted), each test_* method on a fresh instance.

func _init() -> void:
	var files: Array = []
	for f in DirAccess.get_files_at("res://tests"):
		if f.begins_with("test_") and f.ends_with(".gd"):
			files.append(f)
	files.sort()
	var passed := 0
	var failed := 0
	for f in files:
		var script: GDScript = load("res://tests/" + f)
		if script == null or not script.can_instantiate():
			print("FAIL ", f, ": script does not load")
			failed += 1
			continue
		var methods: Array = []
		for m in script.get_script_method_list():
			if m.name.begins_with("test_"):
				methods.append(m.name)
		methods.sort()
		for m in methods:
			T.current = "%s::%s" % [f, m]
			var before := T.failures
			script.new().call(m)
			if T.failures > before:
				failed += 1
			else:
				passed += 1
	print("TESTS passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)
