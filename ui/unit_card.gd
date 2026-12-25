class_name UnitCard
extends Button
## A troop as the UI shows it everywhere: a small upright parchment card with an
## iron frame, the troop's picture (assets/ui/portraits, made from its model; else GameData.UNITS[k].icon, an ink icon), a faction-colour strip on top, its count (20 px) and a
## thin strength bar (living / start). `set_loss(n)` adds a blood-red "-n" line under the bar (the result panels);
## the card grows by LOSS_H and nothing else moves; `set_price(n, ok, bones)` does the same with a coin and a price (the
## recruit cards of the town: red when it cannot be paid), and under it a bone and the bones it costs (phase 8 Part 2).
## The frame turns amber while the troops waver and red while they run or crumble;
## a gold outline marks a selected card, or a card the pad or keys have focused (only where the caller gives it a focus
## mode; the battle cards have none). No text but the count; the caller sets the tooltip. `shift` tells whether the
## last click held Shift (set by the press), for callers that add on Shift. `compact` is the 48 x 64 card of the map panel.

const SIZE := Vector2(72, 96)
const PRICED_SIZE := Vector2(88, 96) # with the price line under it: room for "Crossbowman"
const COMPACT_SIZE := Vector2(48, 64) # the map panel's cards: icon, count and bar only
const DOING_ICONS := { fight = "sword", shoot = "arrows", march = "boots" }
const STEADY := Color("#55585c") # iron
const AMBER := Color("#d98b1c")
const RED := Color("#b3261a")
const GOOD := Color("#4e7a3a") # a steady regiment's morale bar
const BORDER := 3.0
const STRIP := 7.0 # the faction colour along the top
const COUNT_FONT := 20
const TITLE_FONT := 14 # the one text under 18: a name under its picture, "Crossbowman" on a card six to a row (16 px at 1600x900)
const COIN := 20.0 # the coin of the price line
const LOSS_H := 28.0 # the extra height of the loss line, and of the price line
const TAB := Vector2(26, 26) # the control-group tab in the top-left corner
const TAB_FONT := 18

## A unit key (its portrait, `portrait_of`) or an ink icon name (`InkIcons`); a key with no portrait (a structure) draws
## its block's ink icon. (Button already has an `icon`.)
var kind := "":
	set(v):
		if v == kind:
			return
		kind = v
		portrait = portrait_of(v, colour == CampaignData.UNOWNED)
		queue_redraw()
var portrait: Texture2D # the unit's picture, null when there is none
var count := 0
var strength := 1.0 # 0..1
var state := 0 # 0 steady, 1 wavering, 2 routed or crumbling
var colour := Color.GRAY: # the faction's
	set(v):
		if v != colour:
			colour = v
			portrait = portrait_of(kind, v == CampaignData.UNOWNED)
			queue_redraw()
var selected := false:
	set(v):
		if v != selected:
			selected = v
			queue_redraw()
## The control-group number (1-9) of a command bar card, in a dark tab top left; 0 (the default) shows no tab.
var group_number := 0:
	set(v):
		if v == group_number:
			return
		group_number = v
		if _tab != null:
			_tab.text = str(v) if v > 0 else ""
			_tab.visible = v > 0
		queue_redraw()
## A regiment card of the battle bar (phase E Task 9, `set_regiment`): the count reads "men/full", a second bar shows the
## regiment's morale, and the card is drawn to its own size (full 74 x 100, small 50 x 78) instead of SIZE.
var regiment := false
var men := 0
var full := 0
var marks: Array = [] # ink icon kinds of the orders given to a regiment card (set_marks)
var doing := "" # what the regiment is at: "fight", "shoot", "march" or "" (set_doing)
var edge := 0 # its melee: 1 it wins, -1 it loses
var morale := 1.0 # 0..1 of the regiment's top morale
var small := false:
	set(v):
		if v != small:
			small = v
			_layout()
var panel_rows: Array = [] # the name panel as icons (write_plate) in place of the words of tooltip_text; empty: the words
var _name_panel: PanelContainer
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
var _bone: Label # the bone price line of a bones faction's card (phase 8 Part 2)
var _priced := false
var _title: Label # a priced card has the troop's name where the others have the bar of men
var _boned := false
var _store := "bone" # the icon of the second price: "bone" or "coal"
var _tab: Label
var _refill: Label # "+30": the men it gains next turn (set_refill)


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
	mouse_entered.connect(_show_name)
	mouse_exited.connect(_hide_name)
	visibility_changed.connect(_hide_name)
	set_process(false)


## The name panel (owner 2026-12-22): pointing at a card shows at once what its tooltip_text says, the name on top in
## bold and the rest under it. It takes the place of the slow system tooltip and follows the text while it is up.
func _show_name() -> void:
	if tooltip_text == "" or _name_panel != null:
		return
	_name_panel = name_plate()
	add_child(_name_panel)
	set_process(true)
	_process(0.0)


## An empty name panel: write_plate fills it. The battle uses one beside the pointer too (BattleHud.show_pointed).
static func name_plate() -> PanelContainer:
	var plate := PanelContainer.new()
	plate.name = "NamePanel"
	plate.top_level = true
	plate.z_index = 100
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := StyleBoxFlat.new()
	box.bg_color = Color("#f3e6c4")
	box.border_color = UiTheme.INK
	box.set_border_width_all(2)
	box.set_corner_radius_all(4)
	box.set_content_margin_all(8)
	plate.add_theme_stylebox_override("panel", box)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	plate.add_child(v)
	UiTheme.label(v, "", 22, UiTheme.INK).add_theme_font_override("font", UiTheme.font("bold"))
	UiTheme.label(v, "", 18, UiTheme.INK_DIM)
	var icons := VBoxContainer.new()
	icons.name = "Icons"
	icons.add_theme_constant_override("separation", 2)
	v.add_child(icons)
	return plate


## Writes `text` on a name panel: what stands before the first ": " on top in bold, the rest under it. With `rows` they take
## the place of the rest (owner 2026-12-23): a row is a list of [ink icon or "", words, colour]. Every item
## stands on its own line, those after the first of a row a little in, so the panel stays narrow.
static func write_plate(plate: PanelContainer, text: String, rows: Array = []) -> void:
	var parts := text.split(": ", true, 1)
	var lines := plate.get_child(0)
	lines.get_child(0).text = parts[0]
	lines.get_child(1).text = parts[1] if parts.size() > 1 else ""
	lines.get_child(1).visible = parts.size() > 1 and rows.is_empty()
	var icons: VBoxContainer = lines.get_child(2)
	icons.visible = not rows.is_empty()
	if icons.get_meta(&"rows", []) != rows: # rebuilt only when it says something new: a card writes it every frame
		icons.set_meta(&"rows", rows.duplicate(true))
		for c in icons.get_children():
			icons.remove_child(c)
			c.queue_free()
		for row: Array in rows:
			for item: Array in row:
				var line := HBoxContainer.new()
				line.add_theme_constant_override("separation", 5)
				icons.add_child(line)
				if item != row[0]:
					var step := Control.new()
					step.custom_minimum_size.x = 14.0
					line.add_child(step)
				if item[0] != "":
					line.add_child(Ink.Symbol.new(item[0], item[2], 24.0))
				if item[1] != "":
					UiTheme.label(line, item[1], 18, item[2]).add_theme_font_override("font", UiTheme.font())
	plate.reset_size()


func _hide_name() -> void:
	if _name_panel != null:
		_name_panel.queue_free()
		_name_panel = null
		set_process(false)


func _process(_dt: float) -> void:
	if _name_panel == null:
		return
	write_plate(_name_panel, tooltip_text, panel_rows)
	var at := get_global_rect()
	var up := at.position.y - _name_panel.size.y - 6.0
	_name_panel.position = Vector2(
		clampf(at.get_center().x - _name_panel.size.x / 2.0, 4.0, maxf(4.0, get_viewport_rect().size.x - _name_panel.size.x - 4.0)),
		up if up >= 4.0 else at.end.y + 6.0,
	)


func _get_tooltip(_at: Vector2) -> String:
	return "" # the name panel tells it


## `shift` comes from the press only. A release that is not a click (off the card, or on a disabled card) forgets it, so
## it never outlives the click it belongs to and a later key or pad press is a plain one.
func _on_gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		var m := e as InputEventMouseButton
		if m.pressed:
			shift = m.shift_pressed
		elif disabled or not Rect2(Vector2.ZERO, size).has_point(m.position):
			shift = false


static var _portraits := { }


## The picture of unit `key` (assets/ui/portraits/<key>.png, made by tools/make_portraits.gd); cached; null when missing.
## `plain`: without the cloth's colour, for troops of no faction (the pictures are painted in their faction's colour).
static func portrait_of(key: String, plain := false) -> Texture2D:
	var id := key + ("/plain" if plain else "")
	if not _portraits.has(id):
		var path := "res://assets/ui/portraits/%s.png" % key
		var tex: Texture2D = load(path) if GameData.UNITS.has(key) and ResourceLoader.exists(path) else null
		if plain and tex != null:
			var img := tex.get_image()
			if img.is_compressed():
				img.decompress()
			img.adjust_bcs(1.0, 1.0, 0.15)
			tex = ImageTexture.create_from_image(img)
		_portraits[id] = tex
	return _portraits[id]


## The ink icon `kind` stands for: a unit key's block `icon`, else `kind` itself.
func ink_icon() -> String:
	return String(GameData.UNITS[kind].get("icon", kind)) if GameData.UNITS.has(kind) else kind


## Draws the unit's picture in `r`, else its ink icon.
func _draw_picture(r: Rect2) -> void:
	if portrait != null:
		draw_texture_rect(portrait, r, false)
	else:
		InkIcons.draw(self, r, ink_icon(), colour) # the colour tints a banner or a pennant


## Shows `n` troops of unit key (or ink icon) `icon_kind` at `share` of their start, in `st` (0 steady, 1 wavering, 2 routed or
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


## The men a click on a recruit card hires, "+n" in its corner (with set_price, which lays the card out).
func set_hire(n: int) -> void:
	count = n
	_count.text = "+%d" % n


## Makes this a regiment card: `men` living of `full` (the men it started with), `morale` 0..1 of its top morale, `st` the
## band's state as set_troop (0 steady, 1 wavering, 2 broken). The icon and faction colour are `kind` and `colour`, set
## before. Redraws only when something changed.
func set_regiment(n_men: int, n_full: int, morale_share: float, st: int) -> void:
	morale_share = clampf(morale_share, 0.0, 1.0)
	if regiment and n_men == men and n_full == full and is_equal_approx(morale_share, morale) and st == state:
		return
	regiment = true
	men = n_men
	full = n_full
	morale = morale_share
	state = st
	count = n_men
	strength = clampf(float(n_men) / maxf(n_full, 1.0), 0.0, 1.0)
	_count.text = str(n_men) if small else "%d/%d" % [n_men, n_full]
	_layout() # ends with queue_redraw


## PLAY-18: the ink icon kinds drawn small along the foot of the picture (the order, the formation, a run).
func set_marks(kinds: Array) -> void:
	if kinds == marks:
		return
	marks = kinds.duplicate()
	queue_redraw()


## What the regiment is doing, drawn in the picture's top right corner: a sword (on green while it wins its melee, on red
## while it loses), arrows while it shoots, a boot on the march; nothing while it stands.
func set_doing(what: String, winning: int) -> void:
	if what == doing and winning == edge:
		return
	doing = what
	edge = winning
	queue_redraw()


func morale_share() -> float:
	return morale


## The sign in the picture's lower right corner (owner note 28): the men this regiment gains next turn, green; a grey "+0" when it gains none, and the
## tooltip says why. `row` is its entry of Campaign.refill_forecast; { } (a full regiment) shows no sign.
func set_refill(row: Dictionary) -> void:
	if _refill == null:
		if row.is_empty():
			return
		_refill = Label.new()
		_refill.name = "Refill"
		_refill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_refill.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_refill.add_theme_font_override("font", UiTheme.font("bold"))
		_refill.add_theme_font_size_override("font_size", 18)
		_refill.add_theme_color_override("font_color", Color.WHITE)
		add_child(_refill)
	_refill.visible = not row.is_empty()
	if row.is_empty():
		return
	_refill.text = "+%d" % row.men
	var box := StyleBoxFlat.new()
	box.bg_color = GOOD if row.men > 0 else STEADY
	box.set_corner_radius_all(3)
	box.content_margin_left = 3.0
	box.content_margin_right = 3.0
	_refill.add_theme_stylebox_override("normal", box)
	_refill.anchor_left = 1.0 # against the card's right edge, growing to the left with the number
	_refill.anchor_right = 1.0
	_refill.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_refill.offset_left = -4.0
	_refill.offset_right = -4.0
	_refill.offset_top = 9.0 if compact else 30.0
	_refill.offset_bottom = _refill.offset_top
	tooltip_text += "\n" + refill_words(row)


## A refill row in words, for the tooltip.
static func refill_words(row: Dictionary) -> String:
	if row.men <= 0:
		return "No new men next turn: %s." % row.why
	var price: String = "%d gold" % row.gold if row.gold > 0 else "no gold"
	if row.bones > 0:
		price += " and %d bones" % row.bones
	return "Next turn +%d men for %s, full in %d %s." % [row.men, price, row.turns, "turn" if row.turns == 1 else "turns"]


func refill_text() -> String:
	return _refill.text if _refill != null and _refill.visible else ""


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
	_layout() # ends with queue_redraw


## Shows a coin and the price `n` under the bar (`ok` false: in blood red, it cannot be paid); a negative `n` hides it.
## `bones` >= 0 (a bones faction's troop, phase 8 Part 2) adds a second line under it: a bone and the bones it costs; `store` is
## the icon of that second price (the Crown's machines: "coal").
func set_price(n: int, ok := true, bones := -1, store := "bone") -> void:
	_store = store
	if _price == null:
		_price = Label.new()
		_price.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_price.add_theme_font_override("font", UiTheme.font("bold"))
		_price.add_theme_font_size_override("font_size", COUNT_FONT)
		add_child(_price)
	if _bone == null:
		_bone = Label.new()
		_bone.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bone.add_theme_font_override("font", UiTheme.font("bold"))
		_bone.add_theme_font_size_override("font_size", COUNT_FONT)
		add_child(_bone)
	if _title == null:
		_title = Label.new()
		_title.name = "Title"
		_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_title.autowrap_mode = TextServer.AUTOWRAP_WORD
		_title.add_theme_font_override("font", UiTheme.font("bold"))
		_title.add_theme_font_size_override("font_size", TITLE_FONT)
		_title.add_theme_constant_override("line_spacing", -5)
		_title.add_theme_color_override("font_color", UiTheme.INK)
		add_child(_title)
	_priced = n >= 0
	_title.visible = _priced
	_title.text = GameData.UNITS[kind].name if GameData.UNITS.has(kind) else ""
	_price.visible = _priced
	_price.text = str(n) if _priced else ""
	_price.add_theme_color_override("font_color", UiTheme.INK if ok else UiTheme.BLOOD)
	_boned = bones >= 0
	_bone.visible = _boned
	_bone.text = str(bones) if _boned else ""
	_bone.add_theme_color_override("font_color", UiTheme.INK if ok else UiTheme.BLOOD)
	_layout() # ends with queue_redraw


const REG_FONT := 18
const REG_FULL := Vector2(74, 100)
const REG_SMALL := Vector2(50, 78)


## The size of a regiment card (CommandBar.CARD_W x CARD_H, SMALL_W x SMALL_H).
func size_px() -> Vector2:
	return REG_SMALL if small else REG_FULL


func _base() -> Vector2:
	return COMPACT_SIZE if compact else PRICED_SIZE if _priced else SIZE


## Sizes the card and puts its labels where the card's scale says (the loss and price lines sit under the bar).
func _layout() -> void:
	if regiment:
		_count.add_theme_font_size_override("font_size", REG_FONT)
		_count.text = str(men) if small else "%d/%d" % [men, full]
		_count.position = Vector2(0, size_px().y - 38.0)
		_count.size = Vector2(size_px().x, 24)
		custom_minimum_size = size_px()
		queue_redraw()
		return
	var b := _base()
	var extra := LOSS_H if (_loss != null and _loss.visible) or _priced else 0.0
	if _boned: # the bone price has a line of its own under the coin's
		extra += LOSS_H
	custom_minimum_size = b + Vector2(0, extra)
	_count.position = Vector2(0, 31 if compact else 54)
	_count.size = Vector2(b.x, 26 if compact else 28)
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if _priced: # the name stands where the count was: it goes to the corner, once there is something to count
		_count.position = Vector2(0, STRIP - 2)
		_count.size = Vector2(b.x - 6, 26)
		_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_count.visible = not _priced or count > 0
	if _loss != null:
		_loss.position = Vector2(0, b.y - 2)
		_loss.size = Vector2(b.x, LOSS_H)
	if _title != null:
		_title.position = Vector2(2, 56)
		_title.size = Vector2(b.x - 4, b.y - 58)
	if _price != null:
		_price.position = Vector2(COIN + 6, b.y - 2)
		_price.size = Vector2(b.x - COIN - 8, LOSS_H)
	if _bone != null:
		_bone.position = Vector2(COIN + 6, b.y - 2 + LOSS_H)
		_bone.size = Vector2(b.x - COIN - 8, LOSS_H)
	queue_redraw()


func price_text() -> String:
	return "" if _price == null else _price.text


## The bones price line ("" when the card shows none: a faction whose economy has no bones).
func bones_text() -> String:
	return "" if _bone == null else _bone.text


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
	if regiment:
		_draw_regiment()
		return
	var b := _base()
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r, Ink.PAPER.lightened(0.12) if hover_light and is_hovered() else Ink.PAPER)
	var strip := 5.0 if compact else STRIP
	draw_rect(Rect2(0, 0, size.x, strip), colour)
	var icon := Rect2(10, strip + 3, 28, 28) if compact else Rect2((b.x - 44.0) / 2.0, STRIP + 4, 44, 44)
	_draw_picture(icon)
	var bar := Rect2(6, b.y - 8, size.x - 12, 4) if compact else Rect2(9, b.y - 14, size.x - 18, 6)
	if not _priced:
		draw_rect(bar, Ink.PAPER_DARK)
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * strength, bar.size.y)), Ink.INK)
	draw_rect(r.grow(-BORDER / 2.0), border_colour(), false, BORDER)
	if group_number > 0:
		draw_rect(Rect2(BORDER, BORDER, TAB.x, TAB.y), Ink.INK)
	if _priced:
		Ink.symbol(self, Rect2(5, b.y + 2, COIN, COIN), "coin")
	if _boned:
		Ink.symbol(self, Rect2(5, b.y + 2 + LOSS_H, COIN, COIN), _store)
	if selected or has_focus():
		draw_rect(r.grow(BORDER / 2.0 + 1.0), outline_colour(), false, BORDER)


## The regiment card: strip, icon, "men/full", a bar of men over full and a bar of morale (green, amber under the waver
## line, red when broken), in the frame of its state.
func _draw_regiment() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r, Ink.PAPER.lightened(0.12) if hover_light and is_hovered() else Ink.PAPER)
	draw_rect(Rect2(0, 0, size.x, 5.0), colour)
	var side := minf(size.x - 12.0, size.y - 46.0) # the picture ends where the count line begins
	_draw_picture(Rect2((size.x - side) / 2.0, 8.0, side, side))
	var sign := InkIcons.morale_sign(state, kind)
	if sign == "waver": # its own shape, not only a colour (owner note 23)
		InkIcons.draw(self, Rect2((size.x - side) / 2.0, 8.0, side * 0.42, side * 0.42), sign)
	elif sign != "":
		if sign == "rout":
			draw_rect(Rect2(2.0, 5.0, size.x - 4.0, side + 5.0), Color(RED, 0.55))
		InkIcons.draw(self, Rect2((size.x - side) / 2.0, 8.0, side, side), sign)
	var mark := minf(side * 0.3, 18.0) # the order icons stand on the picture's lower left, on a paper chip
	for i in marks.size():
		var m := Rect2((size.x - side) / 2.0 + i * mark, 8.0 + side - mark, mark, mark)
		draw_rect(m, Color(Ink.PAPER, 0.85))
		InkIcons.draw(self, m.grow(-1.0), marks[i], Ink.INK)
	if doing != "":
		var c := Rect2((size.x + side) / 2.0 - mark - 4.0, 8.0, mark + 4.0, mark + 4.0)
		draw_rect(c, GOOD.lightened(0.3) if edge > 0 else (RED.lightened(0.15) if edge < 0 else Color(Ink.PAPER, 0.9)))
		InkIcons.draw(self, c.grow(-1.0), DOING_ICONS[doing], Ink.INK)
	var men_bar := Rect2(6, size.y - 14, size.x - 12, 5)
	draw_rect(men_bar, Ink.PAPER_DARK)
	draw_rect(Rect2(men_bar.position, Vector2(men_bar.size.x * strength, men_bar.size.y)), Ink.INK)
	var mor_bar := Rect2(6, size.y - 8, size.x - 12, 4)
	draw_rect(mor_bar, Ink.PAPER_DARK)
	var pen := RED if state >= 2 else (AMBER if state == 1 else GOOD)
	draw_rect(Rect2(mor_bar.position, Vector2(mor_bar.size.x * morale, mor_bar.size.y)), pen)
	draw_rect(r.grow(-BORDER / 2.0), border_colour(), false, BORDER)
	if group_number > 0:
		draw_rect(Rect2(BORDER, BORDER, TAB.x, TAB.y), Ink.INK)
	if selected:
		draw_rect(r.grow(BORDER / 2.0 + 1.0), outline_colour(), false, BORDER)
