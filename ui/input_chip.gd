class_name InputChip
extends Control
## One key or mouse gesture as a small picture for the pause menu (owner 2026-12-22: less text): a key cap with its
## letter, or a mouse with the button in use filled in. Kinds: "left", "right", "middle", "wheel", with "_drag" (an arrow
## beside it) or "_twice" (x2) after a button; anything else is a key cap with that text.

const H := 34.0
const PEN := UiTheme.INK
const HOT := UiTheme.BLOOD

var kind := ""
var mouse := false
var extra := "" # "drag", "twice" or ""


func _init(k: String) -> void:
	var parts := k.split("_")
	mouse = parts[0] in ["left", "right", "middle", "wheel"]
	kind = parts[0] if mouse else k
	extra = parts[1] if mouse and parts.size() > 1 else ""
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var w := 26.0 + (22.0 if extra != "" else 0.0)
	if not mouse:
		w = maxf(H, UiTheme.font("bold").get_string_size(k, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 18.0)
	custom_minimum_size = Vector2(w, H)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _draw() -> void:
	if mouse:
		_draw_mouse()
		return
	var cap := StyleBoxFlat.new()
	cap.bg_color = Color("#f3e6c4")
	cap.border_color = PEN
	cap.set_border_width_all(2)
	cap.border_width_bottom = 5
	cap.set_corner_radius_all(5)
	draw_style_box(cap, Rect2(Vector2.ZERO, size))
	draw_string(UiTheme.font("bold"), Vector2(0.0, 21.0), kind, HORIZONTAL_ALIGNMENT_CENTER, size.x, 17, PEN)


func _draw_mouse() -> void:
	var r := Rect2(2, 1, 22, 32)
	var body := StyleBoxFlat.new()
	body.bg_color = Color("#f3e6c4")
	body.border_color = PEN
	body.set_border_width_all(2)
	body.set_corner_radius_all(11)
	draw_style_box(body, r)
	if kind == "left" or kind == "right":
		var b := StyleBoxFlat.new()
		b.bg_color = HOT
		if kind == "left":
			b.corner_radius_top_left = 9
		else:
			b.corner_radius_top_right = 9
		draw_style_box(b, Rect2(4 if kind == "left" else 14, 3, 8, 11))
	draw_line(Vector2(3, 15), Vector2(23, 15), PEN, 1.5)
	draw_line(Vector2(13, 2), Vector2(13, 15), PEN, 1.5)
	if kind == "wheel" or kind == "middle":
		draw_rect(Rect2(10, 4, 6, 9), HOT)
	if kind == "wheel":
		for s: float in [-1.0, 1.0]:
			draw_colored_polygon([Vector2(9, 23 + s * 2), Vector2(17, 23 + s * 2), Vector2(13, 23 + s * 6)], HOT)
	if extra == "drag":
		draw_line(Vector2(28, 17), Vector2(42, 17), HOT, 2.5)
		draw_colored_polygon([Vector2(40, 11), Vector2(48, 17), Vector2(40, 23)], HOT)
	elif extra == "twice":
		draw_string(UiTheme.font("bold"), Vector2(27, 23), "x2", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, HOT)
