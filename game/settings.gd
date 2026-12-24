class_name Settings
extends RefCounted
## Player settings kept between runs in user://settings.cfg (ConfigFile): section "game" (battle_size, tips,
## hover_names, seen_tips) and section "display" (window mode, resolution, monitor, frame limit, interface size,
## 3D sharpness, v-sync, battle size) and section "audio" (master, sfx and music volume 0..1, played on the Master / SFX /
## Music AudioServer buses) and section "keys" (the keys the player changed). The first start has no file: borderless fullscreen at the native size, interface size by the
## screen height, nothing to set up (phase 9 UI Task 1). `apply` puts the display part on a window.

const BASE_SIZE := Vector2i(1280, 800) # project.godot window/size; the interface is 100 % here
const UI_SCALE_MIN := 1.0 # auto_ui_scale range
const UI_SCALE_MAX := 2.5
const FRAME_LIMITS: Array[int] = [0, 30, 60, 120] # 0 = monitor rate
## The Quality row of the Options screen: each sets the three rows below it (phase 10 Part 7). High is the first start.
const QUALITY := {
	"Low": { shadows = 0, msaa = 0, detail = 0 },
	"Medium": { shadows = 2, msaa = 1, detail = 1 },
	"High": { shadows = 3, msaa = 2, detail = 2 },
	"Ultra": { shadows = 4, msaa = 3, detail = 3 },
}
const SHADOWS: Array[String] = ["Off", "Low", "Medium", "High", "Ultra"] # sizes: SHADOW_SIZE, SHADOW_SOFT
const SHADOW_SIZE: Array[int] = [2048, 2048, 4096, 8192, 8192]
const SHADOW_SOFT: Array[int] = [0, 1, 2, 3, 5] # RenderingServer.ShadowQuality
const MSAA: Array[String] = ["Off", "2x", "4x", "8x"] # Viewport.MSAA
const DETAIL: Array[String] = ["Low", "Medium", "High", "Ultra"] # BattleView.GRASS_SHARE, BURST_SHARE

static var battle_size := GameData.BATTLE_SIZE_DEFAULT
## Where load_settings / save_settings read and write by default; the test runner points it at a scratch file.
static var file := "user://settings.cfg"
static var map_range := false # the campaign map shows how far the selected army can go
static var hero_auto := false # the person's Captain fights by himself (the button on the Captain's card)
static var tips := true # first-time tips on (phase 9 UI Task 7)
static var tutorial_offered := false # the main menu has asked once whether to take a lesson
static var hover_names := true # names on hover for buttons
static var multimesh_units := true # not saved, no Options row (phase 10 Part 2: always on for players; tests and --multimesh=off may still turn it off); draw the battle's units by MultiMesh (UnitRenderer.multimesh, audit OPT-27): on since phase 10 Part 2, the clips (GameData.ANIM) exist only there (a node per man would need 2000 instance variables in a siege, over the 4096 limit)
static var show_fps := false # BUG-56: the FPS count in the battle top bar
static var seen_tips := PackedStringArray()
static var window_mode := DisplayServer.WINDOW_MODE_FULLSCREEN # borderless; EXCLUSIVE_FULLSCREEN and WINDOWED the others
static var resolution := Vector2i.ZERO # (0, 0) = the native size of the monitor
static var monitor := 0
static var max_fps := 0 # 0 = monitor rate
static var ui_scale := 0.0 # total interface size, 1.0 = 100 % at 1280 x 800; 0.0 = auto from the screen height
static var render_scale := 1.0 # 3D sharpness (Viewport.scaling_3d_scale; the Compatibility renderer ignores it, so the Options screen hides the slider there)
static var vsync := true
static var shadows := 3 # index in SHADOWS
static var msaa := 2 # index in MSAA
static var detail := 2 # index in DETAIL: grass, dust and blood
static var master_vol := 1.0 # linear 0..1 on the Master bus
static var sfx_vol := 1.0 # the SFX bus: clicks, battle effects, horns
static var music_vol := 1.0 # the Music bus: the battle loop
static var keys := { } # action -> physical keycode, only those the player changed (Controls.rebind)
static var _applied := "" # the last values `apply` put on a window


## The display part back to the first-start values (not the battle size).
static func reset_display() -> void:
	tips = true
	hover_names = true
	multimesh_units = true
	show_fps = false
	seen_tips = PackedStringArray()
	window_mode = DisplayServer.WINDOW_MODE_FULLSCREEN
	resolution = Vector2i.ZERO
	monitor = 0
	max_fps = 0
	ui_scale = 0.0
	render_scale = 1.0
	vsync = true
	set_quality("High")
	master_vol = 1.0
	sfx_vol = 1.0
	music_vol = 1.0
	keys = { }
	Controls.apply_keys()


## The display fields as a Dictionary and back: the Options screen keeps the old ones while "Keep this resolution?" counts down.
static func display_values() -> Dictionary:
	return {
		window_mode = window_mode, resolution = resolution, monitor = monitor, max_fps = max_fps,
		ui_scale = ui_scale, render_scale = render_scale, vsync = vsync, battle_size = battle_size,
		shadows = shadows, msaa = msaa, detail = detail,
	}


static func set_display_values(d: Dictionary) -> void:
	window_mode = d.window_mode
	resolution = d.resolution
	monitor = d.monitor
	max_fps = d.max_fps
	ui_scale = d.ui_scale
	render_scale = d.render_scale
	vsync = d.vsync
	shadows = d.shadows
	msaa = d.msaa
	detail = d.detail
	battle_size = d.battle_size


## Missing or unreadable file, or a size that is not one of GameData.BATTLE_SIZES: the default stays. Display fields
## missing from an older file keep their first-start values.
static func load_settings(path := "") -> void:
	path = path if path != "" else file
	reset_display()
	tutorial_offered = false
	var cf := ConfigFile.new()
	if cf.load(path) != OK:
		return
	var v := float(cf.get_value("game", "battle_size", GameData.BATTLE_SIZE_DEFAULT))
	for s in GameData.BATTLE_SIZES:
		if is_equal_approx(s, v):
			battle_size = s
	tips = bool(cf.get_value("game", "tips", tips))
	tutorial_offered = bool(cf.get_value("game", "tutorial_offered", false))
	map_range = bool(cf.get_value("game", "map_range", map_range))
	hero_auto = bool(cf.get_value("game", "hero_auto", hero_auto))
	hover_names = bool(cf.get_value("game", "hover_names", hover_names))
	show_fps = bool(cf.get_value("game", "show_fps", show_fps))
	seen_tips = PackedStringArray(cf.get_value("game", "seen_tips", seen_tips))
	window_mode = int(cf.get_value("display", "window_mode", window_mode))
	resolution = Vector2i(int(cf.get_value("display", "width", 0)), int(cf.get_value("display", "height", 0)))
	monitor = int(cf.get_value("display", "monitor", monitor))
	max_fps = int(cf.get_value("display", "max_fps", max_fps))
	ui_scale = float(cf.get_value("display", "ui_scale", ui_scale))
	render_scale = clampf(float(cf.get_value("display", "render_scale", render_scale)), 0.5, 1.0)
	vsync = bool(cf.get_value("display", "vsync", vsync))
	shadows = clampi(int(cf.get_value("display", "shadows", shadows)), 0, SHADOWS.size() - 1)
	msaa = clampi(int(cf.get_value("display", "msaa", msaa)), 0, MSAA.size() - 1)
	detail = clampi(int(cf.get_value("display", "detail", detail)), 0, DETAIL.size() - 1)
	master_vol = clampf(float(cf.get_value("audio", "master", master_vol)), 0.0, 1.0)
	sfx_vol = clampf(float(cf.get_value("audio", "sfx", sfx_vol)), 0.0, 1.0)
	music_vol = clampf(float(cf.get_value("audio", "music", music_vol)), 0.0, 1.0)
	for rows: Array in Controls.bindable().values():
		for r: Array in rows:
			var k := int(cf.get_value("keys", r[0], KEY_NONE))
			if Controls.can_bind(k as Key):
				keys[r[0]] = k
	Controls.apply_keys()


static func save_settings(path := "") -> void:
	path = path if path != "" else file
	var cf := ConfigFile.new()
	cf.set_value("game", "battle_size", battle_size)
	cf.set_value("game", "tips", tips)
	cf.set_value("game", "tutorial_offered", tutorial_offered)
	cf.set_value("game", "map_range", map_range)
	cf.set_value("game", "hero_auto", hero_auto)
	cf.set_value("game", "hover_names", hover_names)
	cf.set_value("game", "show_fps", show_fps)
	cf.set_value("game", "seen_tips", seen_tips)
	cf.set_value("display", "window_mode", window_mode)
	cf.set_value("display", "width", resolution.x)
	cf.set_value("display", "height", resolution.y)
	cf.set_value("display", "monitor", monitor)
	cf.set_value("display", "max_fps", max_fps)
	cf.set_value("display", "ui_scale", ui_scale)
	cf.set_value("display", "render_scale", render_scale)
	cf.set_value("display", "vsync", vsync)
	cf.set_value("display", "shadows", shadows)
	cf.set_value("display", "msaa", msaa)
	cf.set_value("display", "detail", detail)
	cf.set_value("audio", "master", master_vol)
	cf.set_value("audio", "sfx", sfx_vol)
	cf.set_value("audio", "music", music_vol)
	for a: StringName in keys:
		cf.set_value("keys", a, keys[a])
	if cf.save(path) != OK:
		push_warning("could not save settings to " + path)


## Sets the graphics rows of a QUALITY preset.
static func set_quality(name: String) -> void:
	shadows = QUALITY[name].shadows
	msaa = QUALITY[name].msaa
	detail = QUALITY[name].detail


## The preset these rows make, "Custom" for none.
static func quality_of(s: int, m: int, d: int) -> String:
	for name: String in QUALITY:
		if QUALITY[name] == { shadows = s, msaa = m, detail = d }:
			return name
	return "Custom"


## Interface size for a screen: its height over 800, so 1280 x 800 is 1.0 and 1080 high is 1.35.
static func auto_ui_scale(screen: Vector2i) -> float:
	return clampf(screen.y / float(BASE_SIZE.y), UI_SCALE_MIN, UI_SCALE_MAX)


## The saved monitor, or screen 0 when that one is gone.
static func effective_monitor(count := -1) -> int:
	if count < 0:
		count = DisplayServer.get_screen_count()
	return monitor if monitor >= 0 and monitor < count else 0


## The window size to use: the saved resolution when its monitor exists and it fits that screen, otherwise the native
## size of screen 0 (a Steam Deck, an unplugged monitor: never a window off screen). `screen0` and `count` stand in for
## the machine in tests.
static func effective_resolution(screen0 := Vector2i.ZERO, count := -1) -> Vector2i:
	if count < 0:
		count = DisplayServer.get_screen_count()
	if screen0 == Vector2i.ZERO:
		screen0 = DisplayServer.screen_get_size(0)
	if monitor < 0 or monitor >= count:
		return screen0
	var native := screen0 if monitor == 0 else DisplayServer.screen_get_size(monitor)
	if resolution.x <= 0 or resolution.y <= 0 or resolution.x > native.x or resolution.y > native.y:
		return native
	return resolution


## `Window.content_scale_factor` for a total interface size on a window of `size`: the project's canvas_items stretch
## already scales the 1280 x 800 base by min(w / 1280, h / 800), so only the part beyond that is the factor. Auto (0.0)
## is the stretch alone.
static func content_factor(scale: float, size: Vector2i) -> float:
	var stretch := minf(size.x / float(BASE_SIZE.x), size.y / float(BASE_SIZE.y))
	var total := scale if scale > 0.0 else auto_ui_scale(size)
	return total / maxf(stretch, 0.01)


## The SFX and Music buses (sending to Master), made once; a bus that exists is left alone.
static func ensure_buses() -> void:
	for n in ["SFX", "Music"]:
		if AudioServer.get_bus_index(n) < 0:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, n)
			AudioServer.set_bus_send(i, "Master")


## The three volumes on their buses (0 is silent, not -80 dB of a half-open gate).
static func apply_audio() -> void:
	ensure_buses()
	for p: Array in [["Master", master_vol], ["SFX", sfx_vol], ["Music", music_vol]]:
		var i := AudioServer.get_bus_index(p[0])
		AudioServer.set_bus_volume_db(i, linear_to_db(p[1]) if p[1] > 0.0 else -80.0)
		AudioServer.set_bus_mute(i, p[1] <= 0.0)


## Puts the display settings on `w` (the root window). No window calls under --headless; the values only change when
## they differ from the last call, so coming back to the main menu does not re-centre a moved window.
static func apply(w: Window) -> void:
	apply_audio()
	if w.is_inside_tree():
		w.get_tree().call_group(&"graphics", &"apply_graphics") # a battle that is running
	# names on hover after the engine's tooltip delay: 0.5 s when hover_names is on, a very long delay (tooltips off)
	# when it is off (phase 9 UI Task 7; BUG-56: here, not in UiTheme.make())
	ProjectSettings.set_setting("gui/timers/tooltip_delay_sec", 0.5 if hover_names else 3600.0)
	if DisplayServer.get_name() == "headless":
		return
	w.msaa_3d = msaa as Viewport.MSAA
	RenderingServer.directional_shadow_atlas_set_size(SHADOW_SIZE[shadows], true)
	RenderingServer.directional_soft_shadow_filter_set_quality(SHADOW_SOFT[shadows] as RenderingServer.ShadowQuality)
	var key := "%s|%s|%s|%s|%s|%s|%s" % [window_mode, resolution, monitor, max_fps, ui_scale, render_scale, vsync]
	if key == _applied:
		return
	_applied = key
	var screen := effective_monitor()
	var native := DisplayServer.screen_get_size(screen)
	var size := effective_resolution()
	w.current_screen = screen
	if window_mode == DisplayServer.WINDOW_MODE_WINDOWED:
		w.mode = Window.MODE_WINDOWED
		w.size = size
		w.position = DisplayServer.screen_get_position(screen) + (native - size) / 2
	else:
		if window_mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
			w.size = size
		w.mode = window_mode as Window.Mode
	var shown := native if window_mode == DisplayServer.WINDOW_MODE_FULLSCREEN else size
	w.content_scale_factor = content_factor(ui_scale, shown)
	w.scaling_3d_scale = render_scale
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = max_fps
