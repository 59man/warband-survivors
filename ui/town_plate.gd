class_name TownPlate
extends Control
## The plate hung over a town on the campaign map (phase 9 UI Task 4): the owner's colour and the town's name, under it
## the garrison (a foe's as last seen, "~" and rounded), the wall and the towers. While an army is selected and the mouse
## is over the town, a hint row shows what a right click does ("siege": mouse, arrow, ladder). MapScreen places it each
## frame over the town; it never takes the mouse.

const GLYPH := 20.0

var _box: PanelContainer
var _swatch: ColorRect
var _name: Label
var _garrison_row: HBoxContainer
var _garrison: Label
var _wall: Control
var _towers_icon: Control
var _towers: Label
var _hint: HBoxContainer
var _hint_text: Label

## What the plate shows, for the tests: the garrison text ("" when nothing is known), the wall and tower marks.
var garrison_text := ""
var has_wall := false
var tower_count := 0
var hint_kind := ""


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box = PanelContainer.new()
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_theme_stylebox_override("panel", _plate_box())
	add_child(_box)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(col)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(head)
	_swatch = ColorRect.new()
	_swatch.custom_minimum_size = Vector2(14, 18)
	_swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(_swatch)
	_name = UiTheme.label(head, "", 18, UiTheme.TEXT)
	_name.add_theme_font_override("font", UiTheme.font("head"))
	_garrison_row = HBoxContainer.new()
	_garrison_row.add_theme_constant_override("separation", 6)
	_garrison_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_garrison_row)
	_garrison_row.add_child(Ink.Symbol.new("helm", UiTheme.TEXT, GLYPH))
	_garrison = UiTheme.label(_garrison_row, "", 18, UiTheme.TEXT)
	_wall = Glyph.new("wall")
	_garrison_row.add_child(_wall)
	_towers_icon = Glyph.new("tower")
	_garrison_row.add_child(_towers_icon)
	_towers = UiTheme.label(_garrison_row, "", 18, UiTheme.TEXT)
	_hint = HBoxContainer.new()
	_hint.add_theme_constant_override("separation", 6)
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.add_child(Glyph.new("mouse"))
	_hint.add_child(Ink.Symbol.new("ladder", UiTheme.TEXT, GLYPH))
	_hint_text = UiTheme.label(_hint, "", 18, UiTheme.TEXT)
	col.add_child(_hint)
	_hint.visible = false


## Fills the plate. `garrison` is "" when the viewer knows nothing of it ("~480" for a foe's, "230" for its own).
func show_town(town_name: String, colour: Color, garrison: String, wall: bool, towers: int) -> void:
	_swatch.color = colour
	_name.text = town_name
	garrison_text = garrison
	has_wall = wall
	tower_count = towers
	_garrison.text = garrison
	_garrison_row.get_child(0).visible = garrison != ""
	_garrison.visible = garrison != ""
	_wall.visible = wall
	_towers_icon.visible = towers > 0
	_towers.visible = towers > 0
	_towers.text = str(towers)
	_garrison_row.visible = garrison != "" or wall or towers > 0
	_fit()


## The right-click hint under the plate: "siege" (mouse, arrow, ladder; "attack" without the ladder where no wall is known)
## or "" for none.
func set_hint(kind: String) -> void:
	hint_kind = kind
	_hint.visible = kind != ""
	_hint.get_child(1).visible = has_wall
	_hint_text.text = kind if has_wall else "attack"
	_fit()


## The plate hangs centred above `p` (a screen point): its bottom edge sits `lift` px above it.
func hang_at(p: Vector2, lift: float) -> void:
	position = (p - Vector2(size.x * 0.5, size.y + lift)).round()


func _fit() -> void:
	_box.reset_size()
	size = _box.get_combined_minimum_size()
	_box.size = size


static func _plate_box() -> StyleBoxFlat:
	var sb := UiTheme.box(Color(UiTheme.PANEL, 0.92), UiTheme.INK_DIM, 2)
	sb.set_content_margin_all(5.0)
	sb.set_corner_radius_all(3)
	return sb


## A small hand-drawn mark: "wall" (a run of wall with merlons), "tower" (a tall tower), "mouse" (a mouse, right button
## lit, then an arrow: the hint is a right click).
class Glyph:
	extends Control
	var kind := ""


	## The mouse outline, and its lit button: the right one (a right click besieges).
	static func mouse_body() -> Rect2:
		return Rect2(2.0, 1.0, 14.0, GLYPH - 2.0)


	static func lit_button() -> Rect2:
		var m := mouse_body()
		return Rect2(m.end.x - 7.0, m.position.y + 1.0, 6.0, 7.0)


	func _init(k := "") -> void:
		kind = k
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(36.0, GLYPH) if k == "mouse" else Vector2(GLYPH, GLYPH)


	func _draw() -> void:
		var ink := UiTheme.TEXT
		match kind:
			"wall":
				ci_merlons(Rect2(1.0, 8.0, GLYPH - 2.0, 10.0), 4, ink)
			"tower":
				ci_merlons(Rect2(5.0, 3.0, GLYPH - 10.0, 15.0), 3, ink)
			"mouse":
				draw_rect(mouse_body(), ink, false, 2.0)
				draw_rect(lit_button(), ink) # the right button, lit
				draw_line(Vector2(19.0, GLYPH * 0.5), Vector2(32.0, GLYPH * 0.5), ink, 2.0)
				draw_colored_polygon(
					PackedVector2Array([Vector2(35.0, GLYPH * 0.5), Vector2(29.0, GLYPH * 0.5 - 4.0), Vector2(29.0, GLYPH * 0.5 + 4.0)]),
					ink,
				)


	func ci_merlons(body: Rect2, n: int, col: Color) -> void:
		draw_rect(body, col.darkened(0.25))
		var w := body.size.x / float(n * 2 - 1)
		for i in n:
			draw_rect(Rect2(body.position.x + i * 2.0 * w, body.position.y - 3.0, w, 3.0), col.darkened(0.25))
		draw_rect(body, col, false, 1.5)
