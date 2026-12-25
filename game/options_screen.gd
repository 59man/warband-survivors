class_name OptionsScreen
extends Control
## The Options screen (phase 9 UI Task 1): a full-screen panel over whatever opened it (main menu, the campaign's game menu,
## the battle's pause panel). Four tabs: Display, Graphics (a quality preset and its rows), Sound (volumes move the audio buses at once; Back puts the saved ones
## back) and Controls (a key per action: click it, press the new key; Back puts the saved ones back too). The rows sit in a scroll box, so a big interface size never pushes a row off the screen. Apply puts the values on the
## window and saves them; a change of screen mode, resolution or monitor first asks "Keep this resolution?" for KEEP_SECONDS and
## goes back to the old values when nobody answers, so a mode the screen cannot show never locks the owner out. Back closes
## without applying. Mouse and keyboard only (Esc = Back); gamepad deferred to phase 11.

signal closed

const KEEP_SECONDS := 12
const MODES := [
	[DisplayServer.WINDOW_MODE_FULLSCREEN, "Fullscreen (borderless)"],
	[DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN, "Fullscreen (exclusive)"],
	[DisplayServer.WINDOW_MODE_WINDOWED, "Windowed"],
]
const RESOLUTIONS: Array[Vector2i] = [
	Vector2i(1280, 800), Vector2i(1366, 768), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440),
	Vector2i(3440, 1440),
]
const ROW_LABEL := 170
const ROW_WIDTH := 260

var settings_path := "" # "" = Settings.file (user://settings.cfg; the test runner points it elsewhere)
var _mode: OptionButton
var _res: OptionButton
var _monitor: OptionButton
var _fps: OptionButton
var _ui: HSlider
var _ui_text: Label
var _sharp: HSlider
var _sharp_text: Label
var _master: HSlider
var _sfx: HSlider
var _music: HSlider
var _pages := { } # tab name -> its rows
var _tab_buttons := { }
var _heading: Label
var _audio_saved := { }
var _keys_saved := { }
var _key_buttons := { } # action -> its button on the Controls tab
var _key_text: Label
var _waiting := &"" # the action whose new key is awaited
var _vsync: CheckBox
var _tips: CheckBox
var _names: CheckBox
var _show_fps: CheckBox
var _size: OptionButton
var _apply: Button
var _back: Button
var _quality: OptionButton
var _shadows: OptionButton
var _msaa: OptionButton
var _detail: OptionButton
var _keep_bar: PanelContainer
var _keep_text: Label
var _keep: Button
var _revert: Button
var _timer: Timer
var _left := 0
var _old := { }
var _controls := { }


func _ready() -> void:
	Controls.ensure()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT) # with offsets: anchors alone keep the size it has, none
	theme = _make_theme()
	UiTheme.backdrop(self)
	var left := VBoxContainer.new()
	left.position = Vector2(60, 56)
	left.add_theme_constant_override("separation", 8)
	add_child(left)
	UiTheme.label(left, GameData.TITLE, 32, UiTheme.GOLD)
	var gap := Control.new()
	gap.custom_minimum_size.y = 150
	left.add_child(gap)
	UiTheme.label(left, "Options", 32, UiTheme.GOLD)
	for name in ["Display", "Graphics", "Sound", "Controls"]:
		var tb := UiTheme.button(left, name, Vector2(170, 40))
		tb.pressed.connect(show_tab.bind(name))
		_tab_buttons[name] = tb
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiTheme.box(Color(0.11, 0.11, 0.09, 0.94), Color("#6b6652"), 2))
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.offset_left = 300
	panel.offset_right = -30
	panel.offset_top = 30
	panel.offset_bottom = -30
	add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	panel.add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	margin.add_child(col)
	_heading = UiTheme.label(col, "Display", 34, UiTheme.TEXT)
	var scroll := FitScroll.new() # the rows scroll when a big interface size makes them taller than the screen
	scroll.max_share = 0.7
	col.add_child(scroll)
	var pages := VBoxContainer.new()
	pages.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(pages)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 24)
	pages.add_child(body)
	_pages["Display"] = body
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 10)
	body.add_child(rows)
	_mode = _dropdown(rows, "Screen", "screen")
	_res = _dropdown(rows, "Resolution", "resolution")
	_monitor = _dropdown(rows, "Monitor", "monitor")
	_fps = _dropdown(rows, "Frame limit", "fps")
	_ui = _slider(rows, "Interface size", 0.75, Settings.UI_SCALE_MAX, 0.05, "ui")
	_ui_text = _ui.get_meta("text")
	var gfx := VBoxContainer.new()
	gfx.add_theme_constant_override("separation", 10)
	gfx.visible = false
	pages.add_child(gfx)
	_pages["Graphics"] = gfx
	_quality = _dropdown(gfx, "Quality", "quality")
	_shadows = _dropdown(gfx, "Shadows", "shadows")
	_msaa = _dropdown(gfx, "Edge smoothing", "msaa")
	_detail = _dropdown(gfx, "Grass and dust", "detail")
	_sharp = _slider(gfx, "3D sharpness", 0.5, 1.0, 0.05, "sharp")
	_sharp_text = _sharp.get_meta("text")
	_sharp.get_parent().visible = RenderingServer.get_current_rendering_method() != "gl_compatibility" # it ignores the scale
	_vsync = _check(gfx, "V-sync", "vsync")
	_tips = _check(rows, "Show first-time tips", "tips")
	_names = _check(rows, "Hover names on buttons", "names")
	_show_fps = _check(rows, "Show FPS in battle", "show_fps")
	_size = _dropdown(rows, "Battle size", "size")
	var sample := PanelContainer.new()
	sample.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	sample.custom_minimum_size = Vector2(250, 0)
	body.add_child(sample)
	var sv := VBoxContainer.new()
	sample.add_child(sv)
	UiTheme.heading(sv, "Text sample", UiTheme.FONT + 2)
	UiTheme.label(sv, "Spearmen  120/120")
	UiTheme.label(sv, "Upkeep -45 gold per turn")
	var small := UiTheme.label(sv, "Interface size changes all text and buttons.", UiTheme.FONT - 4)
	small.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	small.custom_minimum_size.x = 210
	var sound := VBoxContainer.new()
	sound.add_theme_constant_override("separation", 10)
	sound.visible = false
	pages.add_child(sound)
	_pages["Sound"] = sound
	_master = _slider(sound, "Master volume", 0.0, 1.0, 0.05, "master")
	_sfx = _slider(sound, "Sound effects", 0.0, 1.0, 0.05, "sfx")
	_music = _slider(sound, "Music", 0.0, 1.0, 0.05, "music")
	for sl in [_master, _sfx, _music]:
		sl.value_changed.connect(_on_volume)
	pages.add_child(_key_page())
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 16)
	col.add_child(bottom)
	_keep_bar = PanelContainer.new()
	_keep_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_keep_bar.add_theme_stylebox_override("panel", UiTheme.box(Color("#e6d6ae"), UiTheme.GOLD, 2))
	_keep_bar.visible = false
	bottom.add_child(_keep_bar)
	var kb := HBoxContainer.new()
	kb.add_theme_constant_override("separation", 12)
	_keep_bar.add_child(kb)
	_keep_text = UiTheme.label(kb, "")
	_keep_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_keep = UiTheme.button(kb, "Keep", Vector2(110, 40))
	_revert = UiTheme.button(kb, "Revert", Vector2(110, 40))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(spacer)
	_apply = UiTheme.button(bottom, "Apply", Vector2(130, 48))
	_back = UiTheme.button(bottom, "Back", Vector2(130, 48))
	_timer = Timer.new()
	_timer.wait_time = 1.0
	add_child(_timer)
	_timer.timeout.connect(_tick)
	_apply.pressed.connect(apply)
	_back.pressed.connect(close)
	_keep.pressed.connect(keep)
	_revert.pressed.connect(revert)
	_mode.item_selected.connect(_on_mode)
	_monitor.item_selected.connect(_on_monitor)
	_ui.value_changed.connect(_on_ui)
	_sharp.value_changed.connect(_on_sharp)
	_quality.item_selected.connect(_on_quality)
	for o: OptionButton in [_shadows, _msaa, _detail]:
		o.item_selected.connect(func(_i: int) -> void: _show_quality())
	_audio_saved = _audio_values()
	_keys_saved = Settings.keys.duplicate()
	_fill()
	show_tab("Display")
	_apply.grab_focus()


## A preset sets the three rows under it; "Custom" leaves them.
func _on_quality(i: int) -> void:
	var q: Dictionary = Settings.QUALITY.get(_quality.get_item_text(i), { })
	if q.is_empty():
		return
	_shadows.select(q.shadows)
	_msaa.select(q.msaa)
	_detail.select(q.detail)


func _show_quality() -> void:
	var name := Settings.quality_of(_shadows.selected, _msaa.selected, _detail.selected)
	_quality.select((Settings.QUALITY.keys() + ["Custom"]).find(name))


## Shows the rows of tab `name` (a key of _pages); the other tab's button stays plain.
func show_tab(name: String) -> void:
	_await_key(&"")
	for n: String in _pages:
		_pages[n].visible = n == name
		_tab_buttons[n].modulate = Color.WHITE if n == name else Color(1, 1, 1, 0.6)
	_heading.text = name


## The Controls tab: two columns of Controls.bindable(), a button with its key for every action.
func _key_page() -> Control:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 10)
	page.visible = false
	_pages["Controls"] = page
	_key_text = UiTheme.label(page, "", UiTheme.FONT, UiTheme.TEXT)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 40)
	page.add_child(columns)
	var col: VBoxContainer
	for title: String in Controls.bindable():
		if title in ["Moving", "Orders", "Select"]: # each starts a column
			col = VBoxContainer.new()
			columns.add_child(col)
		UiTheme.label(col, title, UiTheme.FONT + 6, UiTheme.GOLD)
		for r: Array in Controls.bindable()[title]:
			var row := _row(col, r[1])
			row.get_child(0).custom_minimum_size.x = 230
			var b := UiTheme.button(row, "", Vector2(130, 36), "Click, then press the new key")
			b.pressed.connect(_await_key.bind(r[0]))
			_key_buttons[r[0]] = b
	var reset := UiTheme.button(page, "Default keys", Vector2(170, 40), "All keys back to how the game came")
	reset.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	reset.pressed.connect(
		func() -> void:
			Settings.keys = { }
			Controls.apply_keys()
			_await_key(&"")
	)
	return page


## Waits for the new key of `action` (&"" for none) and shows every key as it is now.
func _await_key(action: StringName, text := "Click a key to change it. The numbers 1 to 9, Esc and the mouse are fixed.") -> void:
	_waiting = action
	for a: StringName in _key_buttons:
		_key_buttons[a].text = "Press a key" if a == action else UiTheme.key_name(a)
	_key_text.text = "Press the new key, or Esc to keep the old one." if action != &"" else text


func _input(e: InputEvent) -> void:
	if _waiting == &"":
		return
	if e is InputEventMouseButton and e.pressed:
		_await_key(&"")
	if not (e is InputEventKey):
		return
	get_viewport().set_input_as_handled() # no key reaches the game or a button now
	if not e.pressed or e.echo:
		return
	var key: Key = e.physical_keycode
	var before := { }
	for a: StringName in _key_buttons:
		before[a] = Controls.key_of(a)
	var text := "%s cannot be used here: the game needs it for something else." % OS.get_keycode_string(key)
	if key == KEY_ESCAPE:
		text = "Nothing changed."
	elif Controls.rebind(_waiting, key):
		text = "Changed. Apply saves it."
		for a: StringName in before:
			if a != _waiting and Controls.key_of(a) != before[a]:
				text = "%s was in use, so the two actions changed keys. Apply saves it." % OS.get_keycode_string(key)
	_await_key(&"", text)


func _audio_values() -> Dictionary:
	return { master = Settings.master_vol, sfx = Settings.sfx_vol, music = Settings.music_vol }


func _on_volume(_v: float) -> void:
	Settings.master_vol = _master.value
	Settings.sfx_vol = _sfx.value
	Settings.music_vol = _music.value
	Settings.apply_audio()
	_show_texts()


func control(key: String) -> Control:
	return _controls[key]


func keep_visible() -> bool:
	return _keep_bar.visible


func seconds_left() -> int:
	return _left


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed(&"ui_cancel", false):
		if _keep_bar.visible:
			revert()
		else:
			close()
		get_viewport().set_input_as_handled()


func _make_theme() -> Theme:
	var t := UiTheme.make()
	var none := StyleBoxEmpty.new()
	for s in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]:
		t.set_stylebox(s, &"CheckBox", none) # a check box is a Button too, but not on an oak plate
	t.set_stylebox(&"focus", &"CheckBox", t.get_stylebox(&"focus", &"Button"))
	t.set_color(&"font_color", &"Label", UiTheme.TEXT)
	for c in [&"font_color", &"font_hover_color", &"font_focus_color", &"font_pressed_color", &"font_hover_pressed_color"]:
		t.set_color(c, &"CheckBox", UiTheme.TEXT)
	t.set_stylebox(&"slider", &"HSlider", UiTheme.box(Color("#3b372b"), Color("#3b372b"), 0))
	var fill := UiTheme.box(UiTheme.GOLD, UiTheme.GOLD, 0)
	t.set_stylebox(&"grabber_area", &"HSlider", fill)
	t.set_stylebox(&"grabber_area_highlight", &"HSlider", fill)
	for s in [&"slider", &"grabber_area", &"grabber_area_highlight"]:
		t.get_stylebox(s, &"HSlider").set_content_margin_all(3)
	return t


func _row(parent: Node, text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)
	var l := UiTheme.label(row, text, UiTheme.FONT + 2, UiTheme.TEXT)
	l.custom_minimum_size = Vector2(ROW_LABEL, 0)
	return row


func _dropdown(parent: Node, text: String, key: String) -> OptionButton:
	var o := OptionButton.new()
	o.custom_minimum_size = Vector2(ROW_WIDTH, 40)
	o.fit_to_longest_item = false
	o.clip_text = true
	_row(parent, text).add_child(o)
	_controls[key] = o
	return o


func _slider(parent: Node, text: String, lo: float, hi: float, step: float, key: String) -> HSlider:
	var row := _row(parent, text)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.custom_minimum_size = Vector2(ROW_WIDTH, 40)
	row.add_child(s)
	s.set_meta("text", UiTheme.label(row, "", UiTheme.FONT, UiTheme.DIM))
	_controls[key] = s
	return s


func _check(parent: Node, text: String, key: String) -> CheckBox:
	var c := CheckBox.new()
	c.text = text
	c.custom_minimum_size = Vector2(0, 40)
	c.add_theme_font_size_override("font_size", UiTheme.FONT + 2)
	parent.add_child(c)
	_controls[key] = c
	return c


## Every widget from Settings and from the machine (screens, native sizes).
func _fill() -> void:
	_mode.clear()
	for m in MODES:
		_mode.add_item(m[1])
		_mode.set_item_metadata(_mode.item_count - 1, m[0])
	_select_meta(_mode, Settings.window_mode)
	_monitor.clear()
	for i in maxi(1, DisplayServer.get_screen_count()): # headless has none
		var s := DisplayServer.screen_get_size(i)
		_monitor.add_item("%d: %d x %d" % [i + 1, s.x, s.y])
	_monitor.select(Settings.effective_monitor())
	_fill_resolutions()
	_fps.clear()
	for f in Settings.FRAME_LIMITS:
		var hz := DisplayServer.screen_get_refresh_rate(Settings.effective_monitor())
		_fps.add_item(("Monitor rate (%d)" % roundi(hz) if hz > 0.0 else "Monitor rate") if f == 0 else "%d" % f)
		_fps.set_item_metadata(_fps.item_count - 1, f)
	_select_meta(_fps, Settings.max_fps)
	for p: Array in [[_quality, Settings.QUALITY.keys() + ["Custom"]], [_shadows, Settings.SHADOWS], [_msaa, Settings.MSAA], [_detail, Settings.DETAIL]]:
		p[0].clear()
		for text: String in p[1]:
			p[0].add_item(text)
	_shadows.select(Settings.shadows)
	_msaa.select(Settings.msaa)
	_detail.select(Settings.detail)
	_show_quality()
	_ui.set_value_no_signal(_ui_total())
	_sharp.set_value_no_signal(Settings.render_scale)
	_master.set_value_no_signal(Settings.master_vol)
	_sfx.set_value_no_signal(Settings.sfx_vol)
	_music.set_value_no_signal(Settings.music_vol)
	_vsync.button_pressed = Settings.vsync
	_tips.button_pressed = Settings.tips
	_names.button_pressed = Settings.hover_names
	_show_fps.button_pressed = Settings.show_fps
	_size.clear()
	for s in GameData.BATTLE_SIZES:
		_size.add_item("x%s" % str(s))
		_size.set_item_metadata(_size.item_count - 1, s)
	for i in _size.item_count:
		if is_equal_approx(_size.get_item_metadata(i), Settings.battle_size):
			_size.select(i)
	_show_texts()
	_show_res_enabled()


## Native first, then the standard sizes that fit the chosen monitor (and the saved one, if it is none of them).
func _fill_resolutions() -> void:
	var native := DisplayServer.screen_get_size(_monitor.selected if _monitor.selected >= 0 else 0)
	_res.clear()
	_res.add_item("Native: %d x %d" % [native.x, native.y])
	_res.set_item_metadata(0, Vector2i.ZERO)
	var list: Array[Vector2i] = []
	for r in RESOLUTIONS:
		if r.x <= native.x and r.y <= native.y and r != native:
			list.append(r)
	if Settings.resolution != Vector2i.ZERO and Settings.resolution != native and not list.has(Settings.resolution):
		list.append(Settings.resolution)
	for r in list:
		_res.add_item("%d x %d" % [r.x, r.y])
		_res.set_item_metadata(_res.item_count - 1, r)
	_select_meta(_res, Settings.resolution)


func _select_meta(o: OptionButton, value: Variant) -> void:
	for i in o.item_count:
		if o.get_item_metadata(i) == value:
			o.select(i)
			return
	o.select(0)


## The slider value of the interface size: the saved one, or the automatic size of the screen it will be on.
func _ui_total() -> float:
	return Settings.ui_scale if Settings.ui_scale > 0.0 else Settings.auto_ui_scale(_shown_size())


func _shown_size() -> Vector2i:
	var native := DisplayServer.screen_get_size(_monitor.selected if _monitor.selected >= 0 else 0)
	var r: Vector2i = _res.get_item_metadata(_res.selected) if _res.selected >= 0 else Vector2i.ZERO
	return native if r == Vector2i.ZERO or _mode.get_item_metadata(_mode.selected) == DisplayServer.WINDOW_MODE_FULLSCREEN else r


func _show_texts() -> void:
	var auto := is_equal_approx(_ui.value, Settings.auto_ui_scale(_shown_size()))
	_ui_text.text = "%d %%%s" % [roundi(_ui.value * 100.0), "  auto" if auto else ""]
	_sharp_text.text = "%d %%" % roundi(_sharp.value * 100.0)
	for sl: HSlider in [_master, _sfx, _music]:
		sl.get_meta("text").text = "%d %%" % roundi(sl.value * 100.0)


func _show_res_enabled() -> void:
	_res.disabled = _mode.get_item_metadata(_mode.selected) == DisplayServer.WINDOW_MODE_FULLSCREEN # borderless always covers the screen


func _on_mode(_i: int) -> void:
	_show_res_enabled()
	_show_texts()


func _on_monitor(_i: int) -> void:
	_fill_resolutions()
	_show_texts()


func _on_ui(_v: float) -> void:
	_show_texts()


func _on_sharp(_v: float) -> void:
	_show_texts()


## Takes the widgets into Settings, applies them and saves. A new mode, resolution or monitor waits for Keep.
func apply() -> void:
	var before := Settings.display_values()
	Settings.window_mode = _mode.get_item_metadata(_mode.selected)
	Settings.resolution = _res.get_item_metadata(_res.selected)
	Settings.monitor = _monitor.selected
	Settings.max_fps = _fps.get_item_metadata(_fps.selected)
	Settings.ui_scale = 0.0 if is_equal_approx(_ui.value, Settings.auto_ui_scale(_shown_size())) else snappedf(_ui.value, 0.05)
	Settings.render_scale = _sharp.value
	Settings.vsync = _vsync.button_pressed
	Settings.shadows = _shadows.selected
	Settings.msaa = _msaa.selected
	Settings.detail = _detail.selected
	Settings.tips = _tips.button_pressed
	Settings.hover_names = _names.button_pressed
	Settings.show_fps = _show_fps.button_pressed
	Settings.battle_size = _size.get_item_metadata(_size.selected)
	_on_volume(0.0)
	_audio_saved = _audio_values()
	_keys_saved = Settings.keys.duplicate()
	var risky: bool = (
		before.window_mode != Settings.window_mode
		or before.resolution != Settings.resolution
		or before.monitor != Settings.monitor
	)
	if get_window() != null:
		Settings.apply(get_window())
	if risky:
		_old = before
		_left = KEEP_SECONDS
		_show_keep()
		_timer.start()
	else:
		Settings.save_settings(settings_path)


func _show_keep() -> void:
	_keep_text.text = "Keep this resolution?  Going back in %d s" % _left
	_keep_bar.visible = true
	_apply.disabled = true
	_keep.grab_focus()


func _tick() -> void:
	_left -= 1
	if _left <= 0:
		revert()
	else:
		_show_keep()


func keep() -> void:
	_end_keep()
	Settings.save_settings(settings_path)
	_apply.grab_focus()


## Nobody answered (or Back): the values from before Apply, on the window again.
func revert() -> void:
	_end_keep()
	Settings.set_display_values(_old)
	if get_window() != null:
		Settings.apply(get_window())
	Settings.save_settings(settings_path)
	_fill()
	_apply.grab_focus()


func _end_keep() -> void:
	_timer.stop()
	_keep_bar.visible = false
	_apply.disabled = false


## Back: the screen closes, nothing is applied (a pending Keep question counts as Back to the old values).
func close() -> void:
	if _keep_bar.visible:
		revert()
	Settings.master_vol = _audio_saved.master # volumes not applied go back
	Settings.sfx_vol = _audio_saved.sfx
	Settings.music_vol = _audio_saved.music
	Settings.apply_audio()
	Settings.keys = _keys_saved
	Controls.apply_keys()
	closed.emit()
