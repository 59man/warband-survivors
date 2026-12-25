class_name EndBanner
extends Control
## The end of a battle over the field (owner note 31): the side's standard unrolls with VICTORY or DEFEAT while the
## winners cheer behind it. It goes after SHOWN_S, or at a click, Enter or Esc; `done` then shows the losses. It never
## moves the camera, and it takes only that click or key, so the camera keys and the wheel still work.

signal done

const SHOWN_S := 3.0
const UNROLL_S := 0.9
const FADE_S := 0.3
const BAR_PX := 175.0 # picture pixels from the finial to under the bar: what shows before the cloth unrolls
const SKIP_KEYS: Array[StringName] = [&"ui_accept", &"ui_cancel", &"pause", &"leave"]

var won := false
var banner: WarBanner
var roll: Control # clips the standard; its height grows
var word: Label
var _tween: Tween
var _gone := false


func _init(kind: String, colour: Color, has_won: bool) -> void:
	won = has_won
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	banner = WarBanner.new(kind, colour, not won, false)
	roll = Control.new()
	roll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	roll.clip_contents = true
	roll.size = Vector2(banner.size.x, BAR_PX)
	roll.add_child(banner)
	add_child(roll)


func _ready() -> void:
	word = UiTheme.label(self, "VICTORY" if won else "DEFEAT", 96, UiTheme.GOLD if won else Color("#e0604a"))
	word.add_theme_font_override("font", UiTheme.font("head"))
	word.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	word.add_theme_constant_override("outline_size", 14)
	word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	resized.connect(_fit)
	_fit()
	_tween = create_tween().set_ignore_time_scale(true) # the battle may run at double speed
	_tween.tween_property(roll, "size:y", banner.size.y, UNROLL_S).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tween.tween_interval(SHOWN_S - UNROLL_S - FADE_S)
	_tween.tween_property(self, "modulate:a", 0.0, FADE_S)
	_tween.tween_callback(skip)


## The standard under the top bar, the word low: the middle of the window stays free for the winners' cheer.
func _fit() -> void:
	var view := get_viewport_rect().size
	var k := view.y * 0.34 / banner.size.y
	roll.scale = Vector2.ONE * k
	roll.position = Vector2((view.x - banner.size.x * k) * 0.5, view.y * 0.1)
	word.position = Vector2(0, view.y * 0.74)
	word.size.x = view.x


func skip() -> void:
	if _gone:
		return
	_gone = true
	_tween.kill()
	visible = false
	queue_free()
	done.emit()


func _input(e: InputEvent) -> void:
	if _gone:
		return
	var click: bool = e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]
	if click or SKIP_KEYS.any(func(a: StringName) -> bool: return InputMap.has_action(a) and e.is_action_pressed(a)):
		get_viewport().set_input_as_handled()
		skip()
