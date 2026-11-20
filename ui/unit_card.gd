class_name UnitCard
extends Button
## A troop as the UI shows it everywhere (docs/plans/ui-design-pass.md "Shapes"): a small upright parchment card with an
## iron frame, the troop's ink icon (GameData.UNITS[k].icon), a faction-colour strip on top, its count (20 px) and a
## thin strength bar (living / start). `set_loss(n)` adds a blood-red "-n" line under the bar (the result panels);
## the card grows by LOSS_H and nothing else moves; `set_price(n, ok)` does the same with a coin and a price (the
## recruit cards of the town: red when it cannot be paid). The frame turns amber while the troops waver and red while they run or crumble;
## a gold outline marks a selected card, or a card the pad or keys have focused (only where the caller gives it a focus
## mode; the battle cards have none). No text but the count; the caller sets the tooltip. `shift` tells whether the
## last click held Shift (set by the press), for callers that add on Shift. `compact` is the 48 x 64 card of the map panel.

const SIZE := Vector2(72, 96)
const COMPACT_SIZE := Vector2(48, 64) # the map panel's cards: icon, count and bar only
const STEADY := Color("#55585c") # iron
const AMBER := Color("#d98b1c")
const RED := Color("#b3261a")
const BORDER := 3.0
const STRIP := 7.0 # the faction colour along the top
const COUNT_FONT := 20
const COIN := 20.0 # the coin of the price line
const LOSS_H := 28.0 # the extra height of the loss line, and of the price line
const TAB := Vector2(26, 26) # the control-group tab in the top-left corner
const TAB_FONT := 18

var kind := "" # the ink icon (Button already has an `icon`)
var count := 0
var strength := 1.0 # 0..1
var state := 0 # 0 steady, 1 wavering, 2 routed or crumbling
var colour := Color.GRAY # the faction's
var selected := false:
	set(v):
		if v != selected:
			selected = v
			queue_redraw()
## The control-group number (1-9) of a command bar card, in a dark tab top left; 0 (the default) shows no tab.
var group_number := 0:
	set(v):
		group_number = v
		if _tab != null:
			_tab.text = str(v) if v > 0 else ""
			_tab.visible = v > 0
		queue_redraw()
var shift := false # Shift was down when the current click began
var hover_light := true # the card brightens under the mouse; off for a card that does nothing on a click
## The small card of the map panel (48 x 64): the same drawing at a smaller scale. Set it before the loss or price line.
var compact := false:
	set(v):
		if v != compact:
			compact = v
			_layout()

var _count: Label
var _loss: Label
var _price: Label
var _priced := false
var _tab: Label


func _init() -> void:
	custom_minimum_size = SIZE
	focus_mode = Control.FOCUS_NONE # the keys and the pad never land on a card: number keys select the groups
	for s in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled", &"focus"]:
		add_theme_stylebox_override(s, StyleBoxEmpty.new())
	_count = Label.new()
	_count.name = "Count"
	_count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_count.add_theme_font_override("font", UiTheme.font("bold"))
	_count.add_theme_font_size_override("font_size", COUNT_FONT)
	_count.add_theme_color_override("font_color", UiTheme.INK)
	add_child(_count)
	_tab = Label.new()
	_tab.name = "GroupTab"
	_tab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tab.visible = false
	_tab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_tab.position = Vector2(BORDER, BORDER)
	_tab.size = TAB
	_tab.add_theme_font_override("font", UiTheme.font("bold"))
	_tab.add_theme_font_size_override("font_size", TAB_FONT)
	_tab.add_theme_color_override("font_color", UiTheme.TEXT)
	add_child(_tab)
	_layout()
	focus_entered.connect(queue_redraw)
	focus_exited.connect(
		func() -> void:
			shift = false
			queue_redraw(),
	)
	gui_input.connect(_on_gui_input)


## `shift` comes from the press only. A release that is not a click (off the card, or on a disabled card) forgets it, so
## it never outlives the click it belongs to and a later key or pad press is a plain one.
func _on_gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		var m := e as InputEventMouseButton
		if m.pressed:
			shift = m.shift_pressed
		elif disabled or not Rect2(Vector2.ZERO, size).has_point(m.position):
			shift = false


## Shows `n` troops of ink icon `icon_kind` at `share` of their start, in `st` (0 steady, 1 wavering, 2 routed or
## crumbling), with faction colour `col`. Redraws only when something changed.
func set_troop(icon_kind: String, n: int, share: float, st: int, col: Color) -> void:
	share = clampf(share, 0.0, 1.0)
	if (
		icon_kind == kind and n == count and is_equal_approx(share, strength)
		and st == state and col == colour
	):
		return
	kind = icon_kind
	count = n
	strength = share
	state = st
	colour = col
	_count.text = str(n)
	queue_redraw()


## Shows the loss line "-n" (n >= 0; "-0" reads as nothing lost); a negative `n` hides it and the card is its plain size.
func set_loss(n: int) -> void:
	if _loss == null:
		_loss = Label.new()
		_loss.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_loss.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_loss.add_theme_font_override("font", UiTheme.font("bold"))
		_loss.add_theme_font_size_override("font_size", COUNT_FONT)
		add_child(_loss)
	_loss.visible = n >= 0
	_loss.text = "-%d" % n if n > 0 else "" # no line for a troop that lost none
	_loss.add_theme_color_override("font_color", UiTheme.BLOOD if n > 0 else UiTheme.INK_DIM)
	_layout()
	queue_redraw()


## Shows a coin and the price `n` under the bar (`ok` false: in blood red, it cannot be paid); a negative `n` hides it.
func set_price(n: int, ok := true) -> void:
	if _price == null:
		_price = Label.new()
		_price.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_price.add_theme_font_override("font", UiTheme.font("bold"))
		_price.add_theme_font_size_override("font_size", COUNT_FONT)
		add_child(_price)
	_priced = n >= 0
	_price.visible = _priced
	_price.text = str(n) if _priced else ""
	_price.add_theme_color_override("font_color", UiTheme.INK if ok else UiTheme.BLOOD)
	_layout()
	queue_redraw()


func _base() -> Vector2:
	return COMPACT_SIZE if compact else SIZE


## Sizes the card and puts its labels where the card's scale says (the loss and price lines sit under the bar).
func _layout() -> void:
	var b := _base()
	var extra := LOSS_H if (_loss != null and _loss.visible) or _priced else 0.0
	custom_minimum_size = b + Vector2(0, extra)
	_count.position = Vector2(0, 31 if compact else 54)
	_count.size = Vector2(b.x, 26 if compact else 28)
	if _loss != null:
		_loss.position = Vector2(0, b.y - 2)
		_loss.size = Vector2(b.x, LOSS_H)
	if _price != null:
		_price.position = Vector2(COIN + 6, b.y - 2)
		_price.size = Vector2(b.x - COIN - 8, LOSS_H)
	queue_redraw()


func price_text() -> String:
	return "" if _price == null else _price.text


func loss_text() -> String:
	return "" if _loss == null else _loss.text


func count_text() -> String:
	return _count.text


func count_label() -> Label:
	return _count


func group_tab_text() -> String:
	return _tab.text


func border_colour() -> Color:
	return [STEADY, AMBER, RED][clampi(state, 0, 2)]


func outline_colour() -> Color:
	return UiTheme.GOLD if selected or has_focus() else Color.TRANSPARENT


func _draw() -> void:
	var b := _base()
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r, Ink.PAPER.lightened(0.12) if hover_light and is_hovered() else Ink.PAPER)
	var strip := 5.0 if compact else STRIP
	draw_rect(Rect2(0, 0, size.x, strip), colour)
	var icon := Rect2(10, strip + 3, 28, 28) if compact else Rect2(14, STRIP + 4, 44, 44)
	InkIcons.draw(self, icon, kind, colour) # the colour tints a banner or a pennant
	var bar := Rect2(6, b.y - 8, size.x - 12, 4) if compact else Rect2(9, b.y - 14, size.x - 18, 6)
	draw_rect(bar, Ink.PAPER_DARK)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * strength, bar.size.y)), Ink.INK)
	draw_rect(r.grow(-BORDER / 2.0), border_colour(), false, BORDER)
	if group_number > 0:
		draw_rect(Rect2(BORDER, BORDER, TAB.x, TAB.y), Ink.INK)
	if _priced:
		Ink.symbol(self, Rect2(5, b.y + 2, COIN, COIN), "coin")
	if selected or has_focus():
		draw_rect(r.grow(BORDER / 2.0 + 1.0), outline_colour(), false, BORDER)
