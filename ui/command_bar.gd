class_name CommandBar
extends Control
## The battle command bar (Total War style, docs/plans/ui-design-pass.md fix 1), bottom centre: a row of square iron
## order plates (Hold, Follow, Charge, Halt, one per formation shape of GameData.SHAPES, Split, War cry) above a row of unit
## cards: phase E Task 9 (layout B) shows one card per regiment, boxed by control group (the class groups, and the groups
## saved with Ctrl+number) under a heading with the group number, and the regiments still waiting to march in in a last
## box. A heading click emits group_pressed (Shift: add), a regiment card regiment_pressed (Shift: add), a plate
## order_pressed with its Controls action; the Battle runs them through the same code as the keys. In deployment a waiting
## card can be dragged onto another (waiting_moved). Nodes are pooled and only updated, a few times a second, by the HUD.
## The bar itself and its deck let clicks through to the battlefield; only the cards, headings and plates take them.
## Mouse and keyboard only: nothing here takes focus.

signal group_pressed(slot: int, add: bool)
signal order_pressed(action: StringName)
signal regiment_pressed(band: int, add: bool)
signal waiting_moved(from: int, to: int) # deployment: the waiting regiment `from` enters at place `to`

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
const HEAD_H := 26.0 # a box's heading, above its cards
const HEAD_FONT := 18
const WAIT := -1 # the box key of the waiting regiments
const UNGROUPED := 0 # the box key of the regiments in no saved group (phase D2 Task 9)
const MAX_WAITING := 10 # ponytail: waiting cards shown (the heading says how many wait); a scroll if 10 is ever too few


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
	var rows := 1
	if _boxes_width(counts, 1, CARD_W) > width:
		w = SMALL_W
		h = SMALL_H
		rows = MAX_ROWS
		for r in range(1, MAX_ROWS + 1):
			if _boxes_width(counts, r, SMALL_W) <= width:
				rows = r
				break
	var total := _boxes_width(counts, rows, w)
	var cols: Array[int] = []
	for n in counts:
		cols.append(maxi(1, ceili(n / float(rows))))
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


## The width of the boxes holding `counts` cards each, in `rows` rows of cards `w` wide (layout).
static func _boxes_width(counts: Array[int], rows: int, w: float) -> float:
	var total := BOX_GAP * (counts.size() - 1)
	for n in counts:
		var c := maxi(1, ceili(n / float(rows)))
		total += c * w + (c - 1) * CARD_GAP + 2.0 * BOX_PAD
	return total


## The faction colour of the cards' top strip.
var colour := Color.GRAY

var _regs: Array[UnitCard] = [] # pooled regiment cards, in the order of the last refresh
var _waits: Array[WaitCard] = []
var _heads := { } # box key (slot, or WAIT) to GroupHead
var _deck: Deck
var _plates := { } # action to Plate
var _plate_row: HBoxContainer


## The dark iron frames of the boxes behind the cards.
class Deck:
	extends Control
	var frames: Array[Rect2] = []

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		for f in frames:
			draw_rect(f, Color(UiTheme.PANEL, 0.88))
			draw_rect(f, Color("#55574a"), false, 2.0)


## A box's heading: the group number and name; a click selects the group (the waiting box's heading is only a label).
class GroupHead:
	extends Button
	var shift := false # Shift was down at the press (a click adds the group)
	var selected := false:
		set(v):
			selected = v
			add_theme_color_override("font_color", UiTheme.GOLD if v else UiTheme.TEXT)
			add_theme_color_override("font_hover_color", UiTheme.GOLD)

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			shift = e.shift_pressed

	func _init() -> void:
		focus_mode = Control.FOCUS_NONE
		flat = true
		clip_text = true
		alignment = HORIZONTAL_ALIGNMENT_LEFT
		add_theme_font_override("font", UiTheme.font("bold"))
		add_theme_font_size_override("font_size", HEAD_FONT)
		add_theme_color_override("font_color", UiTheme.TEXT)
		for st in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled", &"focus"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())


## A waiting regiment's card: in deployment it can be dragged onto another place of the waiting line.
class WaitCard:
	extends UnitCard
	signal moved(from: int, to: int)
	var index := 0
	var draggable := false

	func _get_drag_data(_at: Vector2) -> Variant:
		if not draggable:
			return null
		var p := UnitCard.new()
		p.kind = kind
		p.colour = colour
		p.small = small
		p.set_regiment(men, full, 1.0, 0)
		p.size = p.size_px()
		set_drag_preview(p)
		return { wait = index }

	func _can_drop_data(_at: Vector2, data: Variant) -> bool:
		return draggable and data is Dictionary and data.has("wait")

	func _drop_data(_at: Vector2, data: Variant) -> void:
		moved.emit(data.wait, index)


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
	orders.append_array([
		[],
		[&"split", "split", "Split the group by troop type", ""],
		[],
		[&"ability", first.icon, first.name, ""],
		[&"ability_2", first.icon, first.name, ""], # the second hero ability; shown only with two (set_orders)
	])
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
	_deck = Deck.new()
	_deck.size_flags_horizontal = Control.SIZE_FILL
	box.add_child(_deck)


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


## The boxes and cards from `groups`, one dict per box {slot, name, selected, men (living, for the tooltip), cards: [{band,
## icon, men, full, morale (0..1), state (0 steady, 1 wavering, 2 broken), selected, name}]}, and the `waiting` regiments
## [{icon, men, full, name}] in the order they enter (the first MAX_WAITING get a card). `can_move`: waiting cards can be
## dragged (deployment). Every box is laid out by `layout`; a box of no cards is not shown.
func refresh(groups: Array[Dictionary], waiting: Array[Dictionary] = [], can_move := false) -> void:
	var items: Array[Dictionary] = []
	var data: Array[Dictionary] = []
	for g in groups:
		for c: Dictionary in g.cards:
			items.append({ box = g.slot })
			data.append(c)
	var n_wait := mini(waiting.size(), MAX_WAITING)
	for i in n_wait:
		items.append({ box = WAIT })
	var width := (size.x if size.x > 100.0 else 1280.0) - 2.0 * MARGIN
	var rects := layout(items, width)
	var per_box := { } # box key to its Rect2 (the cards' bounds, y from the top of the deck)
	var bottom := 0.0
	for i in rects.size():
		var r: Dictionary = rects[i]
		var rc := Rect2(r.x + MARGIN, r.y + HEAD_H, r.w, r.h)
		per_box[r.box] = rc if not per_box.has(r.box) else per_box[r.box].merge(rc)
		bottom = maxf(bottom, rc.end.y)
		var card: UnitCard
		if i < data.size():
			card = _reg_card(i)
			var d := data[i]
			card.kind = d.icon
			card.colour = colour
			card.small = r.w < CARD_W
			card.set_regiment(d.men, d.full, d.morale, d.state)
			card.selected = d.selected
			card.set_meta(&"band", d.band)
			card.set_meta(&"slot", r.box)
			card.tooltip_text = "%s: %d of %d men, morale %d%%" % [d.name, d.men, d.full, roundi(d.morale * 100.0)]
		else:
			var w := i - data.size()
			var wc := _wait_card(w)
			card = wc
			wc.index = w
			wc.draggable = can_move
			wc.kind = waiting[w].icon
			wc.colour = colour
			wc.small = r.w < CARD_W
			wc.set_regiment(waiting[w].men, waiting[w].full, 1.0, 0)
			wc.selected = false
			wc.tooltip_text = "%s: %d men waiting%s" % [waiting[w].name, waiting[w].men, ", drag to change the order" if can_move else ""]
		card.position = rc.position
		card.size = rc.size
		card.visible = true
	for i in range(data.size(), _regs.size()):
		_regs[i].visible = false
	for i in range(n_wait, _waits.size()):
		_waits[i].visible = false
	_deck.frames.clear()
	var used := { }
	var order: Array = per_box.keys()
	for k in order:
		var rc: Rect2 = per_box[k]
		var frame := Rect2(rc.position.x - BOX_PAD, 0.0, rc.size.x + 2.0 * BOX_PAD, rc.end.y + BOX_PAD)
		_deck.frames.append(frame)
		var head := head_for(k)
		head.position = frame.position + Vector2(6, 0)
		head.size = Vector2(frame.size.x - 6, HEAD_H)
		var label := ""
		var tip := ""
		if k == WAIT:
			label = "Waiting %d" % waiting.size()
			tip = "Regiments that march in once there is room on the field"
		else:
			var g: Dictionary = groups.filter(func(x: Dictionary) -> bool: return x.slot == k)[0]
			if k == UNGROUPED:
				label = g.name
				tip = "Regiments in no group: select one, then Ctrl + a number saves the selection as that group"
			else:
				label = "%d %s" % [k, g.name]
				var key := UiTheme.key_name(Controls.SELECT[k - 1])
				tip = "%s: %d men (%s selects, Ctrl+%s saves the selection here; Shift+click adds)" % [g.name, g.men, key, key]
			head.selected = g.selected
		head.text = label if frame.size.x >= 100.0 else label.get_slice(" ", 0)
		head.tooltip_text = tip
		head.visible = true
		used[k] = true
	for k in _heads:
		if not used.has(k):
			_heads[k].visible = false
	_deck.custom_minimum_size = Vector2(0, bottom + BOX_PAD if bottom > 0.0 else 0.0)
	_deck.queue_redraw()


func _reg_card(i: int) -> UnitCard:
	while _regs.size() <= i:
		var c := UnitCard.new()
		c.pressed.connect(func() -> void: regiment_pressed.emit(c.get_meta(&"band"), c.shift))
		_deck.add_child(c)
		_regs.append(c)
	return _regs[i]


func _wait_card(i: int) -> WaitCard:
	while _waits.size() <= i:
		var c := WaitCard.new()
		c.moved.connect(drop_waiting)
		_deck.add_child(c)
		_waits.append(c)
	return _waits[i]


## The heading of box `k` (a slot, UNGROUPED or WAIT), made on first use. Only a slot's heading takes clicks.
func head_for(k: int) -> GroupHead:
	if not _heads.has(k):
		var h := GroupHead.new()
		h.visible = false # refresh shows the boxes that have cards
		if k == WAIT or k == UNGROUPED:
			h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		else:
			h.pressed.connect(func() -> void: group_pressed.emit(k, h.shift))
		_deck.add_child(h)
		_heads[k] = h
	return _heads[k]


## What dropping waiting card `from` on card `to` asks of the Battle.
func drop_waiting(from: int, to: int) -> void:
	if from != to:
		waiting_moved.emit(from, to)


## Orders on or off: `orders` (anything selected), `shapes` (held troops selected, as the shape keys), `cry` the war
## cry's seconds left (0 ready, -1 no Captain to cry); `ability` the Captain's ability block (GameData.ABILITIES). `cry2` and
## `ability2` are the second ability's wait and block: its plate is shown only when the side has two (`ability2` not empty).
## `deploying` shows only the formation plates (the other orders wait for Start).
func set_orders(
	orders: bool,
	shapes: bool,
	cry: float,
	deploying := false,
	ability := { },
	cry2 := -1.0,
	ability2 := { },
) -> void:
	for c in _plate_row.get_children(): # the gaps too: in deployment the formation plates stand as one group
		c.visible = not deploying
	for a: StringName in _plates:
		if String(a).begins_with("shape_"):
			_plates[a].visible = true
	_plates[&"ability_2"].visible = _plates[&"ability_2"].visible and not ability2.is_empty()
	for a: StringName in _plates:
		var p: Plate = _plates[a]
		var on := orders
		if a == &"ability":
			on = cry == 0.0
		elif a == &"ability_2":
			on = cry2 == 0.0
		elif String(a).begins_with("shape_"):
			on = shapes
		if p.disabled == on:
			p.disabled = not on
			p.queue_redraw()
	_set_ability(_plates[&"ability"], &"ability", ability, cry)
	_set_ability(_plates[&"ability_2"], &"ability_2", ability2, cry2)


## The look and wait bar of one ability plate: its block's icon, name and key in the tooltip, and `cry` seconds left.
func _set_ability(cp: Plate, action: StringName, ability: Dictionary, cry: float) -> void:
	if not ability.is_empty() and cp.kind != ability.icon: # the Captain's own ability: its icon and name
		cp.kind = ability.icon
		var key := UiTheme.key_name(action)
		cp.tooltip_text = ability.name if key == "" else "%s (%s)" % [ability.name, key]
		cp.queue_redraw()
	var w := clampf(cry / ability.get("wait", 1.0), 0.0, 1.0)
	var t := str(ceili(cry)) if cry > 0.0 else ""
	if not is_equal_approx(w, cp.wait) or cp.seconds.text != t:
		cp.wait = w
		cp.seconds.text = t
		cp.queue_redraw()


## The heading of group `slot`'s box (hidden while it has no regiment).
func head(slot: int) -> GroupHead:
	return head_for(slot)


## The regiment card of band `band` (the first, when a saved group shows it again); null when it has none.
func regiment_card(band: int) -> UnitCard:
	for c in _regs:
		if c.visible and c.get_meta(&"band") == band:
			return c
	return null


## The living men on the shown cards of group `slot`'s box.
func men_in(slot: int) -> int:
	var n := 0
	for c in cards_in(slot):
		n += c.men
	return n


## The shown regiment cards of group `slot`'s box.
func cards_in(slot: int) -> Array[UnitCard]:
	var out: Array[UnitCard] = []
	for c in _regs:
		if c.visible and c.get_meta(&"slot") == slot:
			out.append(c)
	return out


## The shown waiting cards, in the order the regiments enter.
func waiting_cards() -> Array[WaitCard]:
	var out: Array[WaitCard] = []
	for c in _waits:
		if c.visible:
			out.append(c)
	return out


## The height of the cards' deck (headings, cards, frame padding); 0 with no cards.
func deck_height() -> float:
	return _deck.custom_minimum_size.y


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
