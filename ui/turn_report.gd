class_name TurnReport
extends PanelContainer
## What has happened since the faction last looked at the map (Campaign.take_news): a symbol and a line each. A click on a line
## goes to its place. Stays until it is closed or the map opens again.

signal picked(cell: Vector2i)

const WIDTH := 400.0
const ROW_H := 34.0

var _title: Label
var _rows: VBoxContainer


func _init() -> void:
	name = "TurnReport"
	visible = false
	add_theme_stylebox_override("panel", UiTheme.box(Color(UiTheme.PANEL, 0.92), UiTheme.INK_DIM, 1))
	var v := VBoxContainer.new()
	add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	_title = UiTheme.label(head, "", 18, UiTheme.GOLD)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var close := UiTheme.button(head, "Close", Vector2(80, 32))
	close.name = "Close"
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(hide)
	var scroll := FitScroll.new()
	scroll.max_share = 0.4
	v.add_child(scroll)
	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 2)
	scroll.add_child(_rows)


## Lists `news` ({text, cell, icon} each); nothing to tell hides the panel.
func show_news(news: Array, title := "Since you last looked") -> void:
	_title.text = title
	for r in _rows.get_children():
		_rows.remove_child(r)
		r.queue_free()
	visible = not news.is_empty()
	for n: Dictionary in news:
		var b := Button.new()
		b.custom_minimum_size = Vector2(0, ROW_H)
		b.focus_mode = Control.FOCUS_NONE
		b.tooltip_text = n.text # a long line is cut
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b.text = n.text
		b.add_theme_font_size_override("font_size", 18)
		var flat := UiTheme.box(Color(UiTheme.PANEL, 0.0), Color(UiTheme.PANEL, 0.0), 1)
		var lit := UiTheme.box(UiTheme.PANEL, UiTheme.GOLD, 1)
		for s: StyleBox in [flat, lit]:
			s.content_margin_left = ROW_H + 4.0
		b.add_theme_stylebox_override("normal", flat)
		b.add_theme_stylebox_override("hover", flat if n.cell == Campaign.NO_CELL else lit)
		b.add_theme_stylebox_override("pressed", flat if n.cell == Campaign.NO_CELL else lit)
		var sym := Ink.Symbol.new(n.icon, UiTheme.TEXT, ROW_H - 10.0)
		sym.position = Vector2(5.0, 5.0)
		b.add_child(sym)
		if n.cell != Campaign.NO_CELL:
			b.pressed.connect(func() -> void: picked.emit(n.cell))
		_rows.add_child(b)
