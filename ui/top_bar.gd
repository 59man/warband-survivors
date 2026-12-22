class_name TopBar
extends PanelContainer
## The battle top bar (docs/plans/ui-design-pass.md fix 2) on a dark iron plate, top centre: each side's colour swatch, faction
## display name and living count with a slim strength-balance bar between the first two; below it time, Captain health, the war
## cry as an icon with its cooldown, the selection count, the mode and FPS; and the siege line when there is one. At the top
## right, pause / play / fast-forward. Made once; the HUD calls update() a few times a second and only changed text is written.
## It takes no clicks (the selection count has a tooltip and so passes them on).

signal pause_requested
signal play_requested
signal fast_requested

const FONT := 20
const ACTIVE := Color(1.0, 0.82, 0.35) # the lit speed button
const IRON := Color("#1b1d17")
const IRON_EDGE := Color("#55574a")

var _names: Array[Label] = []
var _counts: Array[Label] = []
var _swatches: Array[ColorRect] = []
var _balance: Balance
var _time: Label
var _weather: Label
var _captain: Label
var _cry: Glyph
var _cry_text: Label
var _sel: HBoxContainer
var _sel_text: Label
var _mode: Label
var _fps: Label
var _siege: Label
var _speed_pause: Button
var _speed_play: Button
var _speed_fast: Button


## The strength-balance bar: one segment per side in its colour, as wide as its share.
class Balance:
	extends Control
	var shares: Array[float] = []
	var colours: Array[Color] = []


	func _init() -> void:
		custom_minimum_size = Vector2(160, 10)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE


	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color.BLACK)
		var x := 1.0
		for i in shares.size():
			var w := (size.x - 2.0) * shares[i]
			draw_rect(Rect2(x, 1, w, size.y - 2), colours[i])
			x += w
		draw_line(Vector2(size.x / 2.0, 0), Vector2(size.x / 2.0, size.y), Color(UiTheme.TEXT, 0.7), 2.0)


## A small ink icon (the war cry horn, the banner), dimmed while `dim`.
class Glyph:
	extends Control
	var kind := ""
	var dim := false


	func _init(k: String) -> void:
		kind = k
		custom_minimum_size = Vector2(26, 26)
		mouse_filter = Control.MOUSE_FILTER_IGNORE


	func _draw() -> void:
		InkIcons.draw(self, Rect2(Vector2.ZERO, size), kind, Color(UiTheme.TEXT, 0.4 if dim else 1.0))


## `colours` one per side, in side order.
func _init(colours: Array[Color] = []) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	offset_top = 8
	add_theme_stylebox_override("panel", UiTheme.box(Color(IRON, 0.92), IRON_EDGE))
	var rows := VBoxContainer.new()
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows.add_theme_constant_override("separation", 2)
	add_child(rows)
	var top := _row(rows, 14)
	_balance = Balance.new()
	_balance.colours = colours
	for i in colours.size():
		var side := _row(top, 6)
		var sw := ColorRect.new()
		sw.color = colours[i]
		sw.custom_minimum_size = Vector2(14, 14)
		sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sw.mouse_filter = Control.MOUSE_FILTER_IGNORE
		side.add_child(sw)
		_swatches.append(sw)
		_names.append(_label(side, true))
		_counts.append(_label(side, true))
		if i == 0:
			top.add_child(_balance)
	if colours.size() < 2:
		top.add_child(_balance)
	var info := _row(rows, 18)
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	_time = _label(info)
	_weather = _label(info)
	_weather.mouse_filter = Control.MOUSE_FILTER_PASS # for its tooltip
	_captain = _label(info)
	var cry := _row(info, 4)
	cry.mouse_filter = Control.MOUSE_FILTER_PASS # for its tooltip; clicks still reach the battle
	var first := GameData.hero_abilities()[0] # until a Captain's own is known (update)
	cry.tooltip_text = first.name
	_cry = Glyph.new(first.icon)
	cry.add_child(_cry)
	_cry_text = _label(cry)
	_cry_text.custom_minimum_size.x = 56 # "ready" and "12 s" take the same room: the row does not jump
	_sel = _row(info, 4)
	_sel.mouse_filter = Control.MOUSE_FILTER_PASS
	_sel.tooltip_text = "Troops selected"
	_sel.add_child(Glyph.new("banner"))
	_sel_text = _label(_sel)
	_mode = _label(info)
	_fps = _label(info)
	_fps.custom_minimum_size.x = 76
	var speed := _row(info, 4)
	speed.alignment = BoxContainer.ALIGNMENT_CENTER
	_speed_pause = _speed_button(speed, "pause", &"pause_requested")
	_speed_play = _speed_button(speed, "play", &"play_requested")
	_speed_fast = _speed_button(speed, "fast", &"fast_requested")
	_speed_pause.tooltip_text = "Pause the clock: orders, selection and the camera still work"
	_speed_play.tooltip_text = "Normal speed"
	_speed_fast.tooltip_text = "Twice the speed"
	set_speed(1.0, false)
	for c in _counts:
		c.custom_minimum_size.x = 48
		c.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_siege = _label(rows)
	_siege.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _row(parent: Control, gap: int) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_theme_constant_override("separation", gap)
	parent.add_child(r)
	return r


func _label(parent: Control, bold := false) -> Label:
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", UiTheme.font("bold" if bold else "body"))
	l.add_theme_font_size_override("font_size", FONT)
	l.add_theme_color_override("font_color", UiTheme.TEXT)
	parent.add_child(l)
	return l


static func _put(l: Label, t: String) -> void:
	if l.text != t:
		l.text = t


## Lights the button of the running speed: Pause while the clock is stopped, else Play (1x) or Fast (2x).
func set_speed(scale: float, stopped: bool) -> void:
	_speed_pause.modulate = ACTIVE if stopped else Color.WHITE
	_speed_play.modulate = ACTIVE if not stopped and scale <= 1.0 else Color.WHITE
	_speed_fast.modulate = ACTIVE if not stopped and scale > 1.0 else Color.WHITE


func _speed_button(parent: Control, icon: String, sig: StringName) -> Button:
	var b := UiTheme.button(parent, "", Vector2(56, 34))
	var mark := Ink.Symbol.new(icon, InkIcons.BONE, 22.0)
	b.add_child(mark)
	mark.set_anchors_preset(Control.PRESET_CENTER)
	mark.offset_left = -11.0
	mark.offset_right = 11.0
	mark.offset_top = -11.0
	mark.offset_bottom = 11.0
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func() -> void: emit_signal(sig))
	return b


## `d`: names, counts (Arrays by side), time, captain (""= none to show), cry (seconds left, 0 ready, -1 no Captain),
## ability (the Captain's first ability block: its icon and name), selected (count), mode (""= watching), fps, siege ("" in a field battle).
func update(d: Dictionary) -> void:
	var total := 0
	for c: int in d.counts:
		total += c
	var shares: Array[float] = []
	for i in _names.size():
		_put(_names[i], d.names[i])
		_put(_counts[i], str(d.counts[i]))
		shares.append(float(d.counts[i]) / total if total > 0 else 1.0 / _names.size())
	if shares != _balance.shares:
		_balance.shares = shares
		_balance.queue_redraw()
	_put(_time, d.time)
	_put(_weather, d.get("weather", ""))
	_weather.visible = d.get("weather", "") != ""
	_weather.tooltip_text = d.get("weather_desc", "")
	_put(_captain, d.captain)
	_captain.visible = d.captain != ""
	var cry: float = d.cry
	_cry.get_parent().visible = cry >= 0.0
	var a: Dictionary = d.get("ability", { })
	if not a.is_empty() and _cry.kind != a.icon: # the Captain's own ability
		_cry.kind = a.icon
		_cry.get_parent().tooltip_text = a.name
		_cry.queue_redraw()
	_put(_cry_text, "ready" if cry <= 0.0 else "%d s" % ceili(cry))
	if _cry.dim != (cry > 0.0):
		_cry.dim = cry > 0.0
		_cry.queue_redraw()
	_sel.visible = d.selected > 0
	_put(_sel_text, str(d.selected))
	_put(_mode, d.mode)
	_mode.visible = d.mode != ""
	_fps.visible = Settings.show_fps
	_put(_fps, "FPS %d" % d.fps if Settings.show_fps else "")
	_put(_siege, d.siege)
	_siege.visible = d.siege != ""


func count_text(side: int) -> String:
	return _counts[side].text


## Side's share of the balance bar, 0..1.
func share(side: int) -> float:
	return _balance.shares[side]


func selection_visible() -> bool:
	return _sel.visible


func selection_text() -> String:
	return _sel_text.text


## Everything the bar says, one line per row, for tests.
func text() -> String:
	var t := ""
	for i in _names.size():
		t += "%s %s    " % [_names[i].text, _counts[i].text]
	t += "\n%s    %s    %s %s    %s    %s    %s\n%s" % [
		_time.text + ("  " + _weather.text if _weather.visible else ""), _captain.text, _cry.get_parent().tooltip_text if _cry.get_parent().visible else "", _cry_text.text,
		_sel_text.text if _sel.visible else "", _mode.text, _fps.text, _siege.text,
	]
	return t
