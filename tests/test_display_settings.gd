extends RefCounted
## Display settings (phase 9 UI Task 1): first-start defaults, the saved round trip, the interface size from the screen
## height and the fall-back to the native size when a saved monitor or resolution is gone (Steam Deck, unplugged screen).

const PATH := "user://test_settings.cfg"

var tree: SceneTree
var vp: SubViewport
var _saved_size := 1.0


func needs_tree() -> bool:
	return true


func setup() -> void:
	vp = SubViewport.new()
	vp.size = Vector2i(1280, 800)
	tree.root.add_child(vp)
	_saved_size = Settings.battle_size


func teardown() -> void:
	vp.free()
	DirAccess.remove_absolute(PATH)
	Settings.reset_display()
	Settings.battle_size = _saved_size


func _options() -> OptionsScreen:
	var o := OptionsScreen.new()
	o.settings_path = PATH
	vp.add_child(o)
	return o


func test_defaults_on_first_start() -> void:
	DirAccess.remove_absolute(PATH)
	Settings.reset_display()
	Settings.load_settings(PATH)
	T.eq(Settings.window_mode, DisplayServer.WINDOW_MODE_FULLSCREEN, "borderless fullscreen")
	T.eq(Settings.resolution, Vector2i.ZERO, "native resolution")
	T.eq(Settings.monitor, 0, "first monitor")
	T.eq(Settings.max_fps, 0, "monitor rate")
	T.near(Settings.ui_scale, 0.0, 0.0001, "interface size automatic")
	T.near(Settings.render_scale, 1.0, 0.0001, "full 3D sharpness")
	T.ok(Settings.vsync, "v-sync on")
	T.ok(Settings.tips, "tips on")
	T.ok(Settings.hover_names, "hover names on")
	T.eq(Settings.seen_tips.size(), 0, "no tip seen")


func test_round_trip() -> void:
	Settings.battle_size = 2.0
	Settings.window_mode = DisplayServer.WINDOW_MODE_WINDOWED
	Settings.resolution = Vector2i(1600, 900)
	Settings.monitor = 1
	Settings.max_fps = 60
	Settings.ui_scale = 1.25
	Settings.render_scale = 0.75
	Settings.vsync = false
	Settings.tips = false
	Settings.hover_names = false
	Settings.multimesh_units = false
	Settings.seen_tips = PackedStringArray(["a", "b"])
	Settings.save_settings(PATH)
	var old := ConfigFile.new() # a settings file from before phase 10 Part 2 may say batch drawing is off
	old.load(PATH)
	old.set_value("game", "multimesh_units", false)
	old.save(PATH)
	Settings.reset_display()
	Settings.battle_size = GameData.BATTLE_SIZE_DEFAULT
	Settings.load_settings(PATH)
	T.near(Settings.battle_size, 2.0, 0.001, "battle size")
	T.eq(Settings.window_mode, DisplayServer.WINDOW_MODE_WINDOWED, "mode")
	T.eq(Settings.resolution, Vector2i(1600, 900), "resolution")
	T.eq(Settings.monitor, 1, "monitor")
	T.eq(Settings.max_fps, 60, "frame limit")
	T.near(Settings.ui_scale, 1.25, 0.0001, "interface size")
	T.near(Settings.render_scale, 0.75, 0.0001, "3D sharpness")
	T.ok(not Settings.vsync, "v-sync")
	T.ok(not Settings.tips, "tips")
	T.ok(not Settings.hover_names, "hover names")
	T.ok(Settings.multimesh_units, "batch drawing stays on: units animate only there, an old saved 'off' is ignored")
	T.eq(Settings.seen_tips, PackedStringArray(["a", "b"]), "seen tips")
	Settings.battle_size = GameData.BATTLE_SIZE_DEFAULT


func test_auto_ui_scale() -> void:
	T.near(Settings.auto_ui_scale(Vector2i(1280, 800)), 1.0, 0.0001, "800 high")
	T.near(Settings.auto_ui_scale(Vector2i(1920, 1080)), 1.35, 0.0001, "1080 high")
	T.near(Settings.auto_ui_scale(Vector2i(2560, 1440)), 1.8, 0.0001, "1440 high")
	T.near(Settings.auto_ui_scale(Vector2i(1024, 600)), 1.0, 0.0001, "smaller than the base stays 1")
	T.near(Settings.auto_ui_scale(Vector2i(7680, 4320)), 2.5, 0.0001, "capped")


func test_missing_monitor_falls_back() -> void:
	var screen := Vector2i(1280, 800)
	Settings.monitor = 7
	Settings.resolution = Vector2i(9999, 9999)
	T.eq(Settings.effective_resolution(screen, 1), screen, "monitor and size both gone: the native size of screen 0")
	Settings.monitor = 0
	T.eq(Settings.effective_resolution(screen, 1), screen, "a size larger than the screen: native")
	Settings.resolution = Vector2i(1024, 600)
	T.eq(Settings.effective_resolution(screen, 1), Vector2i(1024, 600), "a size that fits is kept")
	Settings.resolution = Vector2i.ZERO
	T.eq(Settings.effective_resolution(screen, 1), screen, "(0, 0) is native")
	Settings.monitor = 1
	Settings.resolution = Vector2i(1024, 600)
	T.eq(Settings.effective_monitor(2), 1, "a monitor that exists is kept")
	T.eq(Settings.effective_monitor(1), 0, "a monitor that is gone: screen 0")


func test_battle_size_still_loads() -> void:
	var cf := ConfigFile.new()
	cf.set_value("game", "battle_size", 1.5)
	cf.save(PATH)
	Settings.reset_display()
	Settings.battle_size = GameData.BATTLE_SIZE_DEFAULT
	Settings.load_settings(PATH)
	T.near(Settings.battle_size, 1.5, 0.001, "battle size from an old file")
	T.eq(Settings.window_mode, DisplayServer.WINDOW_MODE_FULLSCREEN, "display fields default")
	T.eq(Settings.resolution, Vector2i.ZERO, "resolution default")
	Settings.battle_size = GameData.BATTLE_SIZE_DEFAULT


func test_content_factor_is_what_the_stretch_does_not_give() -> void:
	T.near(Settings.content_factor(0.0, Vector2i(1920, 1080)), 1.0, 0.0001, "auto at 1080 is the stretch alone")
	T.near(Settings.content_factor(0.0, Vector2i(1280, 800)), 1.0, 0.0001, "auto at the base size")
	T.near(Settings.content_factor(2.7, Vector2i(1920, 1080)), 2.0, 0.0001, "twice the stretch")
	T.near(Settings.content_factor(1.0, Vector2i(2560, 1440)), 1.0 / 1.8, 0.0001, "smaller than the stretch")


func test_options_screen_apply_saves_and_sets_settings() -> void:
	DirAccess.remove_absolute(PATH)
	Settings.reset_display()
	var o := _options()
	var tips := o.control("tips") as CheckBox
	var fps := o.control("fps") as OptionButton
	var size := o.control("size") as OptionButton
	T.ok(tips.button_pressed, "tips on at first")
	tips.button_pressed = false
	fps.select(2) # 60
	size.select(size.item_count - 1)
	o.apply()
	T.ok(not Settings.tips, "tips off")
	T.eq(Settings.max_fps, 60, "frame limit")
	T.near(Settings.battle_size, GameData.BATTLE_SIZES[GameData.BATTLE_SIZES.size() - 1], 0.001, "battle size")
	T.ok(not o.keep_visible(), "no question for a change that cannot lock the screen")
	var cf := ConfigFile.new()
	cf.load(PATH)
	T.ok(not bool(cf.get_value("game", "tips", true)), "saved")
	T.eq(int(cf.get_value("display", "max_fps", -1)), 60, "saved frame limit")


func test_mode_change_asks_and_goes_back_when_nobody_answers() -> void:
	DirAccess.remove_absolute(PATH)
	Settings.reset_display()
	var o := _options()
	var mode := o.control("screen") as OptionButton
	mode.select(2) # windowed
	o.apply()
	T.ok(o.keep_visible(), "Keep this resolution? is asked")
	T.eq(Settings.window_mode, DisplayServer.WINDOW_MODE_WINDOWED, "the new mode is on")
	T.ok(not FileAccess.file_exists(PATH), "nothing saved until Keep")
	for i in OptionsScreen.KEEP_SECONDS - 1:
		o._tick()
	T.ok(o.keep_visible(), "still asking one second before the end")
	o._tick()
	T.ok(not o.keep_visible(), "the bar is gone")
	T.eq(Settings.window_mode, DisplayServer.WINDOW_MODE_FULLSCREEN, "the old mode is back")


func test_keep_saves_the_new_mode() -> void:
	DirAccess.remove_absolute(PATH)
	Settings.reset_display()
	var o := _options()
	(o.control("screen") as OptionButton).select(2)
	o.apply()
	o.keep()
	T.ok(not o.keep_visible(), "answered")
	var cf := ConfigFile.new()
	cf.load(PATH)
	T.eq(int(cf.get_value("display", "window_mode", -1)), DisplayServer.WINDOW_MODE_WINDOWED, "saved")


func test_back_closes_without_applying() -> void:
	Settings.reset_display()
	var o := _options()
	var n := [0]
	o.closed.connect(func() -> void: n[0] += 1)
	(o.control("tips") as CheckBox).button_pressed = false
	o.close()
	T.eq(n[0], 1, "closed once")
	T.ok(Settings.tips, "nothing applied")


func test_sound_tab_volumes_persist_and_move_the_buses() -> void:
	DirAccess.remove_absolute(PATH)
	Settings.reset_display()
	var o := _options()
	var master := o.control("master") as HSlider
	var music := o.control("music") as HSlider
	T.ok(not (o._pages["Sound"] as Control).visible, "Display is shown first")
	o.show_tab("Sound")
	T.ok((o._pages["Sound"] as Control).visible and not (o._pages["Display"] as Control).visible, "the Sound tab shows its rows")
	master.value = 0.5
	music.value = 0.0
	T.near(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Master")), linear_to_db(0.5), 0.01, "master gain moves at once")
	T.ok(AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")), "zero mutes the music")
	o.apply()
	var cf := ConfigFile.new()
	cf.load(PATH)
	T.near(float(cf.get_value("audio", "master", -1.0)), 0.5, 0.001, "master saved")
	T.near(float(cf.get_value("audio", "music", -1.0)), 0.0, 0.001, "music saved")
	Settings.reset_display()
	Settings.load_settings(PATH)
	T.near(Settings.master_vol, 0.5, 0.001, "master loaded again")
	# a volume moved but not applied goes back when the screen closes
	master.value = 0.9
	o.close()
	T.near(Settings.master_vol, 0.5, 0.001, "Back puts the applied volume back")
	Settings.reset_display()
	Settings.apply_audio()


func test_revert_button_and_battle_size_revert() -> void:
	DirAccess.remove_absolute(PATH)
	Settings.reset_display()
	var o := _options()
	T.eq((o._revert as Button).text, "Revert", "the two buttons are told apart")
	var before := Settings.battle_size
	var d := Settings.display_values()
	T.ok(d.has("battle_size"), "the snapshot holds the battle size")
	Settings.battle_size = 0.5
	Settings.set_display_values(d)
	T.near(Settings.battle_size, before, 0.001, "revert brings the battle size back")


## Phase 10 Part 7: a preset fills the rows, a changed row makes it Custom, Apply saves them and reaches a running battle.
func test_graphics_quality() -> void:
	Settings.reset_display()
	T.eq(Settings.quality_of(Settings.shadows, Settings.msaa, Settings.detail), "High", "the first start")
	var view := BattleView.new()
	vp.add_child(view)
	view.setup(BattleSim.new(Presets.make("skirmish", 1)), [Color.BLUE, Color.RED] as Array[Color])
	var o := _options()
	o.show_tab("Graphics")
	var quality: OptionButton = o.control("quality")
	var pick := func(b: OptionButton, i: int) -> void:
		b.select(i)
		b.item_selected.emit(i)
	pick.call(quality, 0)
	T.eq(o.control("shadows").selected, 0, "Low turns shadows off")
	o.apply()
	T.eq([Settings.shadows, Settings.msaa, Settings.detail], [0, 0, 0], "Low applied")
	T.ok(not (view.get_node("Sun") as DirectionalLight3D).shadow_enabled, "the running battle lost its shadows")
	T.eq((view.get_node("Grass") as MultiMeshInstance3D).multimesh.visible_instance_count, 0, "and its grass")
	pick.call(o.control("shadows"), 3)
	T.eq(quality.get_item_text(quality.selected), "Custom", "a row of its own")
	o.apply()
	Settings.reset_display()
	Settings.load_settings(PATH)
	T.eq([Settings.shadows, Settings.msaa, Settings.detail], [3, 0, 0], "saved")
	Settings.reset_display()
	Settings.apply(tree.root)
	T.ok((view.get_node("Sun") as DirectionalLight3D).shadow_enabled, "back on")
	view.free()
	o.free()


func _press(o: OptionsScreen, key: Key) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = key
	e.pressed = true
	o._input(e)


func _pressed_by(action: StringName, key: Key) -> bool:
	var e := InputEventKey.new()
	e.physical_keycode = key
	e.pressed = true
	return e.is_action_pressed(action)


## Owner 2026-12-23: the keys can be changed in Options.
func test_controls_tab_changes_a_key_and_saves_it() -> void:
	Controls.ensure()
	var o := _options()
	o.show_tab("Controls")
	o._key_buttons[&"charge"].pressed.emit()
	_press(o, KEY_V)
	T.ok(_pressed_by(&"charge", KEY_V) and not _pressed_by(&"charge", KEY_F3), "V charges, F3 does not")
	T.eq(o._key_buttons[&"charge"].text, "V", "the button shows it")
	T.ok(BattleHud.help_text().contains("Charge: V"), "the help names the new key")
	o._key_buttons[&"halt"].pressed.emit()
	_press(o, KEY_V)
	T.eq([Controls.key_of(&"halt"), Controls.key_of(&"charge")], [KEY_V, KEY_F4], "a key in use changes places")
	o._key_buttons[&"halt"].pressed.emit()
	_press(o, KEY_1)
	_press(o, KEY_B)
	T.eq(Controls.key_of(&"halt"), KEY_V, "a group number is refused and the next key is not taken for an answer")
	o._key_buttons[&"halt"].pressed.emit()
	_press(o, KEY_ESCAPE)
	T.eq(Controls.key_of(&"halt"), KEY_V, "Esc keeps the key")
	o.apply()
	o.free()
	Settings.reset_display()
	T.eq(Controls.key_of(&"halt"), KEY_F4, "the default again")
	Settings.load_settings(PATH)
	T.eq([Controls.key_of(&"halt"), Controls.key_of(&"charge")], [KEY_V, KEY_F4], "the saved keys come back")


func test_back_puts_the_old_keys_back() -> void:
	Controls.ensure()
	var o := _options()
	o._key_buttons[&"run"].pressed.emit()
	_press(o, KEY_V)
	o.close()
	T.eq(Controls.key_of(&"run"), KEY_F12, "not applied, not kept")
	o.free()


func test_no_two_actions_of_one_screen_share_a_key() -> void:
	Controls.ensure()
	for rows: Array in Controls.bindable().values():
		for r: Array in rows:
			for b in Controls._rivals(r[0]):
				T.ok(Controls.key_of(r[0]) != Controls.key_of(b), "%s and %s" % [r[0], b])
	T.ok(Controls.rebind(&"map_city", KEY_G), "a battle key is free on the map")
	T.eq(Controls.key_of(&"ability"), KEY_G, "and the battle keeps it")
	T.ok(not Controls.rebind(&"ability", KEY_W), "W would give the map's town key to Forward")
	T.eq(Controls.key_of(&"move_up"), KEY_W, "nothing changed")
