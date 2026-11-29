class_name CommandBar
extends Control
## The battle command bar (Total War style, docs/plans/ui-design-pass.md fix 1), bottom centre: a row of square iron
## order plates (Hold, Follow, Charge, Halt, one per formation shape of GameData.SHAPES, Split, War cry) above a row of unit
## cards, one per filled control group. A card click emits group_pressed (Shift: add), a plate emits order_pressed with
## its Controls action; the Battle runs both through the same code as the keys. Every node is made once (nine cards,
## the plates) and only updated, a few times a second, by the HUD. The bar itself and its rows let clicks through to the
## battlefield; only the cards and plates take them. Mouse and keyboard only: cards and plates take no focus.

signal group_pressed(slot: int, add: bool)
signal order_pressed(action: StringName)

const PLATE := 56.0
const GAP := 6
const MARGIN := 12 # from the bottom of the screen
const CARD_W := 74.0 # phase E Task 9: a regiment card, full size
const CARD_H := 100.0
const SMALL_W := 50.0 # the small card of a big army
const SMALL_H := 70.0
const CARD_GAP := 4.0 # between cards in a box
const BOX_GAP := 18.0 # between class boxes
const BOX_PAD := 3.0 # inside a box's frame, each side
const MAX_ROWS := 3


## Phase E Task 9 (layout B): regiment cards grouped in boxes by class. `cards` are dictionaries with at least
## `box` (the class box they belong to, any value; cards of one box are consecutive, boxes in the order they first appear).
## Returns, in the same order as `cards`, one {box, x, y, w, h} per card: x and y are the card's top-left within the bar,
## the boxes laid left to right centred in `width`. One row of full cards while it fits; else small cards that wrap
## inside their box into the fewest rows (up to MAX_ROWS) that fit, each box using ceil(n / rows) columns.
static func layout(cards: Array[Dictionary], width: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if cards.is_empty():
		return out
	var keys: Array = []
	var counts: Array[int] = []
	for card in cards:
		var k: Variant = card.get("box")
		if not keys.is_empty() and keys[-1] == k:
			counts[-1] += 1
		else:
			keys.append(k)
			counts.append(1)
	var w := CARD_W
	var h := CARD_H
	var cols: Array[int] = []
	var total := 0.0
	for i in counts.size():
		cols.append(counts[i])
		total += cols[i] * w + (cols[i] - 1) * CARD_GAP + 2.0 * BOX_PAD
	total += BOX_GAP * (counts.size() - 1)
	if total > width:
		w = SMALL_W
		h = SMALL_H
		var rows := MAX_ROWS
		for r in range(1, MAX_ROWS + 1):
			var t := 0.0
			for i in counts.size():
				var c := maxi(1, ceili(counts[i] / float(r)))
				t += c * w + (c - 1) * CARD_GAP + 2.0 * BOX_PAD
			t += BOX_GAP * (counts.size() - 1)
			if t <= width:
				rows = r
				break
		cols.clear()
		total = 0.0
		for i in counts.size():
			var c := maxi(1, ceili(counts[i] / float(rows)))
			cols.append(c)
			total += c * w + (c - 1) * CARD_GAP + 2.0 * BOX_PAD
		total += BOX_GAP * (counts.size() - 1)
	var left := (width - total) / 2.0
	for i in counts.size():
		var c: int = cols[i]
		for k in counts[i]:
			out.append({
				box = keys[i],
				x = left + BOX_PAD + (k % c) * (w + CARD_GAP),
				y = BOX_PAD + (k / c) * (h + CARD_GAP),
				w = w,
				h = h,
			})
		left += c * w + (c - 1) * CARD_GAP + 2.0 * BOX_PAD + BOX_GAP
	return out


## The faction colour of the cards' top strip.
var colour := Color.GRAY

var _cards: Array[UnitCard] = []
var _plates := { } # action to Plate
var _plate_row: HBoxContainer


## A square iron order plate with its ink icon; `wait` (0..1) darkens it from the top, `seconds` is written over it.
class Plate:
	extends Button
	var kind := ""
	var wait := 0.0
	var seconds: Label


	func _init(k: String) -> void:
		kind = k
		custom_minimum_size = Vector2.ONE * PLATE
		focus_mode = Control.FOCUS_NONE
		seconds = Label.new()
		seconds.mouse_filter = Control.MOUSE_FILTER_IGNORE
		seconds.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		seconds.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		seconds.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		seconds.add_theme_font_override("font", UiTheme.font("bold"))
		seconds.add_theme_font_size_override("font_size", 20)
		seconds.add_theme_color_override("font_color", UiTheme.TEXT)
		seconds.add_theme_color_override("font_outline_color", Color.BLACK)
		seconds.add_theme_constant_override("outline_size", 6)
		add_child(seconds)


	func _draw() -> void:
		var pen := UiTheme.TEXT if not disabled else Color(UiTheme.TEXT, 0.35)
		InkIcons.draw(self, Rect2(Vector2.ONE * 10.0, size - Vector2.ONE * 20.0), kind, pen)
		if wait > 0.0:
			draw_rect(Rect2(0, 0, size.x, size.y * wait), Color(0, 0, 0, 0.55))


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.alignment = BoxContainer.ALIGNMENT_END
	box.add_theme_constant_override("separation", GAP + 2)
	add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_bottom = -MARGIN
	_plate_row = _row(box)
	var orders: Array = [
		[&"hold", "hold", "Hold at the screen centre", "at the pointer"],
		[&"follow", "follow", "Follow the Captain", ""],
		[&"charge", "charge", "Charge", ""],
		[&"halt", "halt", "Halt where they stand", ""],
		[], # a gap: the shapes and the war cry each stand in their own group
	]
	for k: String in GameData.SHAPES:
		orders.append([Controls.shape_action(k), "shape_" + k, GameData.SHAPES[k].name, ""])
	var first := GameData.hero_abilities()[0] # until a Captain's own is known (set_orders)
	orders.append_array([[], [&"split", "split", "Split the group by troop type", ""], [], [&"ability", first.icon, first.name, ""]])
	for o: Array in orders:
		if o.is_empty():
			_gap(_plate_row)
			continue
		var p := Plate.new(o[1])
		var key := UiTheme.key_name(o[0])
		p.tooltip_text = o[2] if key == "" else "%s (%s%s)" % [
			o[2],
			key,
			" " + o[3] if o[3] != "" else "",
		]
		p.pressed.connect(order_pressed.emit.bind(o[0]))
		_plate_row.add_child(p)
		_plates[o[0]] = p
	var cards := _row(box)
	for i in Controls.GROUP_SLOTS:
		var c := UnitCard.new()
		c.group_number = i + 1
		c.visible = false
		c.pressed.connect(
			func() -> void:
				group_pressed.emit(i + 1, c.shift),
		)
		cards.add_child(c)
		_cards.append(c)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _row(parent: Control) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	r.add_theme_constant_override("separation", GAP)
	parent.add_child(r)
	return r


func _gap(row: HBoxContainer) -> void:
	var g := Control.new()
	g.custom_minimum_size = Vector2(PLATE / 3.0, 0)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(g)


## One card per dict {slot, icon, count, strength, state, selected} (and an optional `name` for the tooltip); the
## cards of other slots are hidden.
func refresh(groups: Array[Dictionary]) -> void:
	var shown := { }
	for g in groups:
		var c := _cards[g.slot - 1]
		c.set_troop(g.icon, g.count, g.strength, g.state, colour)
		c.selected = g.selected
		var key := UiTheme.key_name(Controls.SELECT[g.slot - 1])
		c.tooltip_text = "%s: %d (%s selects, Ctrl+%s saves the selection here; Shift+click adds)" % [
			g.get("name", "Group %d" % g.slot),
			g.count,
			key,
			key,
		]
		shown[g.slot] = true
	for i in _cards.size():
		_cards[i].visible = shown.has(i + 1)


## Orders on or off: `orders` (anything selected), `shapes` (held troops selected, as the shape keys), `cry` the war
## cry's seconds left (0 ready, -1 no Captain to cry); `ability` the Captain's ability block (GameData.ABILITIES). `deploying` shows only the formation plates (the other orders
## wait for Start).
func set_orders(orders: bool, shapes: bool, cry: float, deploying := false, ability := { }) -> void:
	for c in _plate_row.get_children(): # the gaps too: in deployment the formation plates stand as one group
		c.visible = not deploying
	for a: StringName in _plates:
		if String(a).begins_with("shape_"):
			_plates[a].visible = true
	for a: StringName in _plates:
		var p: Plate = _plates[a]
		var on := orders
		if a == &"ability":
			on = cry == 0.0
		elif String(a).begins_with("shape_"):
			on = shapes
		if p.disabled == on:
			p.disabled = not on
			p.queue_redraw()
	var cp: Plate = _plates[&"ability"]
	if not ability.is_empty() and cp.kind != ability.icon: # the Captain's own ability: its icon and name
		cp.kind = ability.icon
		var key := UiTheme.key_name(&"ability")
		cp.tooltip_text = ability.name if key == "" else "%s (%s)" % [ability.name, key]
		cp.queue_redraw()
	var w := clampf(cry / ability.get("wait", 1.0), 0.0, 1.0)
	var t := str(ceili(cry)) if cry > 0.0 else ""
	if not is_equal_approx(w, cp.wait) or cp.seconds.text != t:
		cp.wait = w
		cp.seconds.text = t
		cp.queue_redraw()


func card(slot: int) -> UnitCard:
	return _cards[slot - 1]


func plate(action: StringName) -> Button:
	return _plates[action]


func plates() -> Array[Button]:
	var out: Array[Button] = []
	for a: StringName in _plates:
		out.append(_plates[a])
	return out


## The war cry plate's seconds, "" when ready.
func cooldown_text() -> String:
	return (_plates[&"ability"] as Plate).seconds.text
