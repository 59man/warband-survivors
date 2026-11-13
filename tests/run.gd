extends SceneTree
## godot --headless --path . -s tests/run.gd
## Runs every res://tests/test_*.gd (sorted), each test_* method on a fresh instance.
## A runtime script error during a test (Godot logs it and aborts the method) fails that test.

class ErrorCounter extends Logger:
	var count := 0
	var last := ""
	func _log_error(function: String, file: String, line: int, code: String, rationale: String, editor_notify: bool, error_type: int, script_backtraces: Array[ScriptBacktrace]) -> void:
		count += 1
		last = rationale if rationale != "" else code

func _init() -> void:
	var errors := ErrorCounter.new()
	OS.add_logger(errors)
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
			var errs_before := errors.count
			script.new().call(m)
			if errors.count > errs_before:
				print("FAIL ", f, ".", m, ": script error: ", errors.last)
				failed += 1
			elif T.failures > before:
				failed += 1
			else:
				passed += 1
	if passed + failed == 0:
		print("FAIL no tests discovered")
		failed = 1
	print("TESTS passed=%d failed=%d" % [passed, failed])
	OS.remove_logger(errors)
	quit(1 if failed > 0 else 0)
