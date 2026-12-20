extends SceneTree
## godot --headless --path . -s tests/run.gd [-- --only=test_siege]
## Runs every res://tests/test_*.gd (sorted), each test_* method on a fresh instance.
## A runtime script error during a test (Godot logs it and aborts the method) fails that test.


class ErrorCounter extends Logger:
	var count := 0
	var last := ""


	func _log_error(
		function: String,
		file: String,
		line: int,
		code: String,
		rationale: String,
		editor_notify: bool,
		error_type: int,
		script_backtraces: Array[ScriptBacktrace],
	) -> void:
		count += 1
		last = rationale if rationale != "" else code


func _initialize() -> void:
	Settings.file = "user://test_runner_settings.cfg" # never the owner's settings
	await process_frame # root is only inside the tree from the first frame on; tests that need it rely on this
	var errors := ErrorCounter.new()
	OS.add_logger(errors)
	var only := "" # --only=name: just the test files whose name contains it
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.get_slice("=", 1)
	var files: Array = []
	for f in DirAccess.get_files_at("res://tests"):
		if f.begins_with("test_") and f.ends_with(".gd") and (only == "" or f.contains(only)):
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
			# every test starts with no tips (a box would take its clicks; test_tips turns them on) and no saved file
			Settings.tips = false
			Settings.seen_tips = PackedStringArray()
			DirAccess.remove_absolute(Settings.file)
			var inst = script.new()
			var with_tree: bool = inst.has_method("needs_tree") and inst.needs_tree()
			if with_tree:
				inst.tree = self
				if inst.has_method("setup"):
					inst.setup()
			await inst.call(m) # a test may await frames (layout settles on the next one)
			if with_tree and inst.has_method("teardown"):
				inst.teardown()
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
	# real time, not frames: the audio thread drops the playbacks of freed players only then, and quitting at once
	# reports them as leaked resources at exit (BUG-06)
	await create_timer(0.3).timeout
	OS.remove_logger(errors)
	quit(1 if failed > 0 else 0)
