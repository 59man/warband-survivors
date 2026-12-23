extends SceneTree
## godot --headless --path . -s tests/run.gd [-- --only=test_siege] [--exclude=a,b] [--fast] [--strict-orphans]
## --fast skips SLOW_FILES (the minutes-long ones), --exclude= skips the files whose name contains one of the parts.
## --test= runs just the test methods whose name contains the part, --no-test= all but those (tools/selfcheck.sh).
## Prints one `FILE name tests=N ms=M` line per file as it ends, `SLOW` for a test over SLOW_MS and `ORPHANS` when a
## test leaves nodes behind (a failure only with --strict-orphans: older tests still leak a few).
## Runs every res://tests/test_*.gd (sorted), each test_* method on a fresh instance.
## A runtime script error during a test (Godot logs it and aborts the method) fails that test.

const SLOW_FILES := ["test_city_layouts", "test_river_ai", "test_presets", "test_armour"]
const SLOW_MS := 2000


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
	CampaignScene.save_dir = "user://test_runner_saves" # nor the owner's saves: a test that opens a campaign writes the autosave
	await process_frame # root is only inside the tree from the first frame on; tests that need it rely on this
	var errors := ErrorCounter.new()
	OS.add_logger(errors)
	var only := "" # --only=name: just the test files whose name contains it
	var skip: Array[String] = []
	var strict_orphans := false
	var test_part := ""
	var no_test := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.get_slice("=", 1)
		elif a.begins_with("--exclude="):
			skip.append_array(a.get_slice("=", 1).split(",", false))
		elif a.begins_with("--test="):
			test_part = a.get_slice("=", 1)
		elif a.begins_with("--no-test="):
			no_test = a.get_slice("=", 1)
		elif a == "--fast":
			skip.append_array(SLOW_FILES)
		elif a == "--strict-orphans":
			strict_orphans = true
	var files: Array = []
	for f in DirAccess.get_files_at("res://tests"):
		if f.begins_with("test_") and f.ends_with(".gd") and (only == "" or f.contains(only)):
			if not skip.any(func(part: String) -> bool: return f.contains(part)):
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
			if m.name.begins_with("test_") and (test_part == "" or test_part in m.name) and (no_test == "" or no_test not in m.name):
				methods.append(m.name)
		methods.sort()
		var file_t0 := Time.get_ticks_msec()
		for m in methods:
			T.current = "%s::%s" % [f, m]
			var t0 := Time.get_ticks_msec()
			var orphans0 := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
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
			var ms := Time.get_ticks_msec() - t0
			if ms > SLOW_MS:
				print("SLOW ", f, "::", m, " ms=", ms)
			var leaked := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) - orphans0)
			if leaked > 0:
				print("ORPHANS ", f, "::", m, " +", leaked)
				if strict_orphans:
					print("FAIL ", f, ".", m, ": left ", leaked, " orphan nodes")
					failed += 1
		print("FILE ", f, " tests=", methods.size(), " ms=", Time.get_ticks_msec() - file_t0)
	if passed + failed == 0:
		print("FAIL no tests discovered")
		failed = 1
	print("TESTS passed=%d failed=%d" % [passed, failed])
	# real time and frames: the audio thread drops the playbacks of freed players only then, and quitting at once reports
	# them as leaked resources at exit (BUG-06); a scene timer alone can run out in one long frame on a busy machine
	for i in 10:
		OS.delay_msec(50)
		await process_frame
	OS.remove_logger(errors)
	quit(1 if failed > 0 else 0)
