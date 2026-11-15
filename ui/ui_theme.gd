class_name UiTheme
extends RefCounted
## One look for the menu and campaign screens: dark buttons, a gold border on the focused one (the gamepad cursor must
## be easy to see), text 20 px (never under 18), titles 26 px.

const FONT := 20
const TITLE := 26
const GOLD := Color("#e0b84a")
const TEXT := Color("#e8e4d4")
const DIM := Color("#a8a592")
const PANEL := Color("#23261c")


static func box(bg: Color, border: Color, width := 2, draw_center := true) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.draw_center = draw_center
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(4)
	s.set_content_margin_all(8)
	return s


static func make() -> Theme:
	var t := Theme.new()
	t.default_font_size = FONT
	t.set_color(&"font_color", &"Label", TEXT)
	for c in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color"]:
		t.set_color(c, &"Button", TEXT)
	t.set_color(&"font_disabled_color", &"Button", Color("#7d7b6c"))
	t.set_stylebox(&"normal", &"Button", box(Color("#2c3023"), Color("#4c503b")))
	t.set_stylebox(&"hover", &"Button", box(Color("#383d2c"), Color("#6a6f52")))
	t.set_stylebox(&"pressed", &"Button", box(Color("#434a33"), GOLD))
	t.set_stylebox(&"disabled", &"Button", box(Color("#22251c"), Color("#34372a")))
	t.set_stylebox(&"focus", &"Button", box(Color.TRANSPARENT, GOLD, 3, false))
	t.set_stylebox(&"panel", &"PanelContainer", box(PANEL, Color("#4c503b")))
	return t


static func label(parent: Node, text: String, size := FONT, colour := TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", colour)
	parent.add_child(l)
	return l


static func button(parent: Node, text: String, min_size := Vector2(0, 48)) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	parent.add_child(b)
	return b
