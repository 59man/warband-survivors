class_name CommandBar
extends Control
## The battle command bar, bottom centre: one row of oak order plates above one
## card bar in army order. No class boxes, no group headings: a regiment in a saved control group (Ctrl + N) shows its
## group number as a small badge on its card. The regiments waiting to march in stay in a waiting strip at the end of
## the bar (they are not on the field). A card click emits regiment_pressed (Shift: add), a plate order_pressed, a
## waiting-card drop waiting_moved; the Battle runs them through the same code as the keys. In deployment a waiting
## card can be dragged onto another. Nodes are pooled and only updated, a few times a second, by the HUD.
## The bar itself and its deck let clicks through to the battlefield; only the cards, the plates and the waiting
## cards take them. Mouse and keyboard only: nothing here takes focus.

signal regiment_pressed(band: int, add: bool)
signal order_pressed(action: StringName)
signal waiting_moved(from: int, to: int) # deployment: the waiting regiment `from` enters at place `to`

const PLATE := 56.0 # an order plate's side, with room
const PLATE_MIN := 40.0 # plates shrink to this to stay clear of the Captain card and the minimap
const GAP := 6
const MARGIN := 12 # from the bottom of the screen
const CARD_W := 74.0 # a regiment card, full size
const CARD_H := 100.0
const SHRINK := 0.7 # cards shrink to 70 % before they wrap to a second row
const SMALL_W := CARD_W * SHRINK
const SMALL_H := 78.0 # tall enough for a 30 px portrait above the count and the bars
const CARD_GAP := 4.0 # between cards in a row
const MAX_WAITING := 10 # waiting cards shown (the waiting strip says how many wait)


## One card's place in a 0..width bar: cards stand at full size in one row, then at SHRINK, then wrap to a second row
## (at SHRINK). Returns one Rect2 per card, its top-left and size within the bar.
static func layout(cards: Array[Dictionary], width: float) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var n := cards.size()
	if n == 0:
		return out
	var full_w := n * CARD_W + (n - 1) * CARD_GAP
	if full_w <= width:
		var x := (width - full_w) / 2.0
		for i in n:
			out.append(Rect2(x + i * (CARD_W + CARD_GAP), 0.0, CARD_W, CARD_H))
		return out
	var small_w := n * SMALL_W + (n - 1) * CARD_GAP
	if small_w <= width:
		var x := (width - small_w) / 2.0
		for i in n:
			out.append(Rect2(x + i * (SMALL_W + CARD_GAP), 0.0, SMALL_W, SMALL_H))
		return out
	# wrap to two rows at SHRINK
	var cols := int(ceilf(n / 2.0))
	var row_w := cols * SMALL_W + (cols - 1) * CARD_GAP
	var x := (width - row_w) / 2.0
	for i in n:
		var r := i % cols
		var row := i / cols # integer division
		out.append(Rect2(x + r * (SMALL_W + CARD_GAP), row * (SMALL_H + CARD_GAP), SMALL_W, SMALL_H))
	return out


## The faction colour of the cards' top strip.
var colour := Color.GRAY
## How many pixels of the bottom edge are reserved for the Captain card (left) and the minimap (right).
## The battle HUD sets these; the bar lays its cards out in the remaining centre width.
var reserved_left := 0.0
var reserved_right := 0.0

var _regs: Array[UnitCard] = [] # pooled regiment cards, in the order of the last refresh
var _waits: Array[WaitCard] = []
var _deck: Control # holds the regiment cards and the waiting strip at absolute positions
var _plate_row: HBoxContainer
var _plate_pad: Control # first in the plate row: keeps the plates clear of the Captain card
var _plates := {} # action to Plate
var _orders: Array = [] # the rows the plates are made from: [action, icon, text, note, effect], [] a gap

## The dark iron frame behind the whole card deck.
class Deck:
	extends Control

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		if r.size.x <= 0.0 or r.size.y <= 0.0:
			return
		draw_rect(r, Color(UiTheme.PANEL, 0.88))
		draw_rect(r, Color("#55574a"), false, 2.0)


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


## A square oak order plate with its ink icon; `wait` (0..1) darkens it from the top, `seconds` is written over it.
class Plate:
	extends Button
	var kind := ""
	var paper := false # a troop's icon is drawn in ink and steel: it needs paper under it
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
		var edge := 10.0
		if paper:
			edge = 9.0
			draw_rect(Rect2(Vector2.ONE * 6.0, size - Vector2.ONE * 12.0), Ink.PAPER)
		InkIcons.draw(self, Rect2(Vector2.ONE * edge, size - Vector2.ONE * edge * 2.0), kind, Ink.INK if paper else pen)
		if wait > 0.0:
			draw_rect(Rect2(0, 0, size.x, size.y * wait), Color(0, 0, 0, 0.55))


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	offset_bottom = -MARGIN
	# the Captain card keeps the left end and the minimap the right end of the bottom edge; the bar fills the rest
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(spacer) # push the plates and the cards to the bottom edge
	_plate_row = _row(box)
	_plate_pad = Control.new()
	_plate_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plate_row.add_child(_plate_pad)
	var orders: Array = [
		[&"hold", "hold", "Hold at the screen centre", "holds at the pointer"],
		[&"follow", "follow", "Follow the hero", ""],
		[&"charge", "charge", "Charge", ""],
		[&"halt", "halt", "Halt where they stand", ""],
		[&"blades", "sword", "Blades or bows for the selected shooters", ""],
		[], # a gap: the shapes and the war cry each stand in their own group
	]
	for k: String in GameData.SHAPES:
		orders.append([Controls.shape_action(k), "shape_" + k, GameData.SHAPES[k].name, "", shape_effect(k)])
	var first := GameData.hero_abilities()[0] # until a Captain's own is known (set_orders)
	orders.append_array([
		[],
		[],
		[&"ability", first.icon, first.name, ""],
		[&"ability_2", first.icon, first.name, ""], # the second hero ability; shown only with two (set_orders)
	])
	for o: Array in orders:
		if o.is_empty():
			_gap(_plate_row)
			continue
		var p := Plate.new(o[1])
		p.pressed.connect(order_pressed.emit.bind(o[0]))
		_plate_row.add_child(p)
		_plates[o[0]] = p
	_orders = orders
	write_tips()
	_deck = Deck.new()
	_deck.size_flags_horizontal = Control.SIZE_FILL
	_deck.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.add_child(_deck)
	add_child(box)


func _ready() -> void:
	pass


## The tooltips of the plates with the keys as they are now (the Options screen can change them in a running battle).
func write_tips() -> void:
	for o: Array in _orders:
		if o.is_empty():
			continue
		var p: Plate = _plates[o[0]]
		var key := UiTheme.key_name(o[0])
		p.tooltip_text = o[2] if key == "" else "%s (%s%s)" % [
			o[2],
			key,
			" " + o[3] if o[3] != "" else "",
		]
		if o.size() > 4 and o[4] != "":
			p.tooltip_text += "\n" + o[4]
		p.set_meta(&"tip", p.tooltip_text)


func _row(parent: Control) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_theme_constant_override("separation", GAP)
	parent.add_child(r)
	return r


func _gap(row: HBoxContainer) -> void:
	var g := Control.new()
	g.custom_minimum_size = Vector2(PLATE / 3.0, 0)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(g)


## Plates square, PLATE wide, or narrower when the visible ones would run past `width` (the room between the Captain
## card and the minimap): 13 of them are wider than the 1280 px screen leaves.
func _fit_plates(width: float) -> void:
	var plates := 0
	var gaps := 0
	for c in _plate_row.get_children():
		if c != _plate_pad and c.visible:
			if c is Plate:
				plates += 1
			else:
				gaps += 1
	if plates == 0:
		return
	var gap_w := PLATE / 3.0
	var room := width - gaps * gap_w - (plates + gaps - 1) * GAP
	var side := clampf(floorf(room / plates), PLATE_MIN, PLATE)
	for p: Plate in _plates.values():
		p.custom_minimum_size = Vector2.ONE * side


## The regiment cards from `cards` (one {band, key, icon, men, full, morale, state, selected, name, group} each, army
## order), the `waiting` regiments [{icon, men, full, name}] in the order they enter, and `can_move` (waiting cards can
## be dragged in deployment). Cards are laid out by `layout`; the waiting strip stands below them at the end of the deck.
func refresh(cards: Array[Dictionary], waiting: Array[Dictionary] = [], can_move := false) -> void:
	_plate_pad.custom_minimum_size.x = reserved_left + MARGIN
	var available := size.x - reserved_left - reserved_right
	var width := available - 2.0 * MARGIN
	if width < 0.0:
		width = 0.0
	_fit_plates(width)
	var rects := layout(cards, width)
	var bottom := 0.0
	for i in rects.size():
		var r: Rect2 = rects[i]
		var card := _reg_card(i)
		var d: Dictionary = cards[i]
		card.kind = d.get("icon", "")
		card.colour = colour
		card.small = r.size.x < CARD_W
		card.set_regiment(d.get("men", 0), d.get("full", 0), d.get("morale", 1.0), d.get("state", 0))
		card.set_marks(d.get("marks", []))
		card.set_doing(d.get("doing", ""), d.get("edge", 0))
		card.selected = d.get("selected", false)
		card.group_number = d.get("group", 0) # the badge: 0 shows none
		card.set_meta(&"band", d.get("band", -1))
		var men := "%d of %d men" % [d.get("men", 0), d.get("full", 0)]
		card.disabled = d.get("men", 0) == 0 # nobody left: the card only keeps its place
		card.modulate = Color(0.55, 0.55, 0.55) if card.disabled else Color.WHITE
		if d.get("full", 0) == 1 and d.has("hp"): # a giant: one man, so how hurt he is
			men = "%d of %d health" % [ceili(d.hp), roundi(d.max_hp)]
		card.tooltip_text = "%s: %s, morale %d%%" % [d.get("name", ""), men, roundi(d.get("morale", 1.0) * 100.0)] + marks_text(d)
		if GameData.UNITS.has(d.get("key", "")):
			var spell: String = GameData.UNITS[d.key].get("spell", "")
			for words: String in [UnitStats.spell_words(d.key), GameData.SPELLS[spell].short if spell != "" else "", UnitStats.spell_done(d.key, d.get("spell_sum", [])), UnitStats.role_words(d.key)]:
				if words != "":
					card.tooltip_text += "\n" + words[0].to_upper() + words.substr(1)
		for k: String in d.get("fx", { }): # what a spell or a hero's call has laid on it
			card.tooltip_text += "\n%s on %d: %s" % [k.capitalize(), d.fx[k], UnitStats.effect_words(k)]
		card.panel_rows = panel_rows(d)
		card.position = Vector2(reserved_left + MARGIN + r.position.x, r.position.y)
		card.size = r.size
		card.visible = true
		bottom = maxf(bottom, r.end.y)
	for i in range(rects.size(), _regs.size()):
		_regs[i].visible = false
	# the waiting strip at the end of the deck, below the regiments
	var wy := bottom + GAP
	var n_wait := mini(waiting.size(), MAX_WAITING)
	var wsize := minf(width, n_wait * SMALL_W + (n_wait - 1) * CARD_GAP) if n_wait > 0 else 0.0
	var wx := (width - wsize) / 2.0 if n_wait > 0 else 0.0
	for i in n_wait:
		var wc := _wait_card(i)
		var w: Dictionary = waiting[i]
		wc.index = i
		wc.draggable = can_move
		wc.kind = w.get("icon", "")
		wc.colour = colour
		wc.small = true
		wc.set_regiment(w.get("men", 0), w.get("full", 0), 1.0, 0)
		wc.selected = false
		wc.tooltip_text = "%s: %d men waiting%s" % [w.get("name", ""), w.get("men", 0), ", drag to change the order" if can_move else ""]
		wc.position = Vector2(reserved_left + MARGIN + wx + i * (SMALL_W + CARD_GAP), wy)
		wc.size = Vector2(SMALL_W, SMALL_H)
		wc.visible = true
		bottom = maxf(bottom, wy + SMALL_H)
	for i in range(n_wait, _waits.size()):
		_waits[i].visible = false
	if not is_equal_approx(_deck.custom_minimum_size.y, bottom): # the deck draws its own height only
		_deck.custom_minimum_size = Vector2(0, bottom)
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


## What dropping waiting card `from` on card `to` asks of the Battle.
func drop_waiting(from: int, to: int) -> void:
	if from != to:
		waiting_moved.emit(from, to)


## Orders on or off: `orders` (anything selected), `shapes` (held troops selected, as the shape keys), `cry` the war
## cry's seconds left (0 ready, -1 no Captain to cry); `ability` the Captain's ability block (GameData.ABILITIES). `cry2` and
## `ability2` are the second ability's wait and block: its plate is shown only when the side has two (`ability2` not empty).
## What formation `k` changes, in numbers from its GameData.SHAPES block: "arrows -50 %, charges against it -50 %, speed -40 %".
static func shape_effect(k: String) -> String:
	var sh: Dictionary = GameData.SHAPES[k]
	var out: Array[String] = []
	for e: Array in [
		["ranged_in", "arrows"],
		["charge_taken", "charges against it"],
		["charge_out", "its charge"],
		["dmg_out", "damage"],
		["flank_taken", "hits on its flanks"],
		["speed", "speed"],
	]:
		var by := roundi((float(sh.get(e[0], 1.0)) - 1.0) * 100.0)
		if by != 0:
			out.append("%s %+d %%" % [e[1], by])
	if sh.get("all_round", false):
		out.append("no open flank")
	return ", ".join(out)


## A row of write_plate: the class of troop `key`, what it is strong and weak against.
static func class_row(key: String) -> Array:
	return UnitStats.class_icons(key).map(func(r: Array) -> Array: return [r[0], r[1], [UiTheme.INK, UnitCard.GOOD, UnitCard.RED][r[2]]])


## The name panel of a regiment card as icons (owner 2026-12-23; UnitCard.write_plate): men and morale; what it does and its
## orders; its spell or use; a row per effect on it, green for a good one, red for a bad one.
static func panel_rows(d: Dictionary) -> Array:
	var state: int = d.get("state", 0)
	var pen := UiTheme.INK
	var mood: Color = [pen, UnitCard.AMBER.darkened(0.25), UnitCard.RED][clampi(state, 0, 2)]
	var men: Array = ["shape_line", "%d / %d" % [d.get("men", 0), d.get("full", 0)], pen]
	if d.get("full", 0) == 1 and d.has("hp"): # a giant: how hurt he is
		men = ["heart", "%d / %d" % [ceili(d.hp), roundi(d.max_hp)], pen]
	var rows: Array = [[men, ["flame", "%d%%" % roundi(d.get("morale", 1.0) * 100.0) + ["", " wavers", " flees"][clampi(state, 0, 2)], mood]]]
	var now: Array = []
	if state != 2 and d.get("doing", "") != "":
		var edge: int = d.get("edge", 0)
		now.append([UnitCard.DOING_ICONS[d.doing], { fight = "fights", shoot = "shoots", march = "marches" }[d.doing], pen])
		if edge != 0:
			now.append(["up" if edge > 0 else "down", "wins" if edge > 0 else "loses", UnitCard.GOOD if edge > 0 else UnitCard.RED])
	for m: String in d.get("marks", []):
		now.append([m, String(GameData.SHAPES[m.trim_prefix("shape_")].name).to_lower() if m.begins_with("shape_") else { hold = "holds", charge = "charges", follow = "follows", march = "runs", sword = "blades" }[m], pen])
	if not now.is_empty():
		rows.append(now)
	var key: String = d.get("key", "")
	if GameData.UNITS.has(key):
		var u: Dictionary = GameData.UNITS[key]
		rows.append(class_row(key))
		if u.has("spell"):
			var sp: Dictionary = GameData.SPELLS[u.spell]
			rows.append([["eye", sp.name, pen], ["clock", "%s s" % String.num(u.attack_time, 1).trim_suffix(".0"), pen]])
			rows.append([["", sp.short, UiTheme.INK_DIM]])
			var did := UnitStats.spell_done(key, d.get("spell_sum", []))
			if did != "":
				rows.append([[{ heal = "heart", area = "flame", summon = "skull" }.get(sp.kind, "up"), did, pen]])
		var use := UnitStats.role_icons(key)
		if not use.is_empty():
			rows.append(use.map(func(r: Array) -> Array: return [r[0], r[1], pen]))
	for k: String in d.get("fx", { }):
		var row: Array = [["war_cry", "%s %d" % [k.capitalize(), d.fx[k]], pen]]
		for e: Array in UnitStats.effect_icons(k):
			row.append([e[0], e[1], UnitCard.GOOD if e[2] else UnitCard.RED])
		rows.append(row)
	return rows


## The marks on a regiment card in words, for its name panel: what it does, how that goes, and what it was told.
static func marks_text(d: Dictionary) -> String:
	var out: Array[String] = []
	if d.get("state", 0) == 2:
		out.append("fleeing")
	elif d.get("doing", "") != "":
		out.append({ fight = "fighting", shoot = "shooting", march = "marching" }[d.doing])
		if d.get("edge", 0) != 0:
			out[0] += ", winning" if d.edge > 0 else ", losing"
	if d.get("state", 0) == 1:
		out.append("wavering")
	for m: String in d.get("marks", []):
		if m.begins_with("shape_"):
			out.append(String(GameData.SHAPES[m.trim_prefix("shape_")].name).to_lower())
		else:
			out.append({ hold = "holds its place", charge = "charges", follow = "follows the hero", march = "runs", sword = "blades drawn" }[m])
	if out.is_empty():
		return ""
	var text := "; ".join(out)
	return "\n" + text[0].to_upper() + text.substr(1)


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
		# set once: a plate hidden and shown again on every tick never gets to show its tooltip
		if c == _plates[&"blades"]: # set_blades
			continue
		c.visible = not deploying or c == _plate_pad or (c is Plate and c.kind.begins_with("shape_"))
	if ability2.is_empty():
		_plates[&"ability_2"].visible = false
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
			if String(a).begins_with("shape_"):
				p.tooltip_text = String(p.get_meta(&"tip")) + ("" if on else "\nOnly for a regiment that holds its place: Hold first")
			p.queue_redraw()
	_set_ability(_plates[&"ability"], &"ability", ability, cry)
	_set_ability(_plates[&"ability_2"], &"ability_2", ability2, cry2)


## The bow or blade plate: only while shooters are selected (`now` 0 bows, 1 blades in hand, -1 none), its picture what a press gives.
func set_blades(now: int) -> void:
	var p: Plate = _plates[&"blades"]
	p.visible = now >= 0
	p.disabled = now < 0
	var kind := "bow" if now == 1 else "sword"
	if p.kind != kind:
		p.kind = kind
		p.queue_redraw()


## The look and wait bar of one ability plate: its block's icon, name and key in the tooltip, and `cry` seconds left.
func _set_ability(cp: Plate, action: StringName, ability: Dictionary, cry: float) -> void:
	if not ability.is_empty(): # the Captain's own ability: its icon and name
		var key := UiTheme.key_name(action)
		cp.tooltip_text = ability.name if key == "" else "%s (%s)" % [ability.name, key]
		if cp.kind != ability.icon:
			cp.kind = ability.icon
			cp.queue_redraw()
	var w := clampf(cry / ability.get("wait", 1.0), 0.0, 1.0)
	var t := str(ceili(cry)) if cry > 0.0 else ""
	if not is_equal_approx(w, cp.wait) or cp.seconds.text != t:
		cp.wait = w
		cp.seconds.text = t
		cp.queue_redraw()


## The regiment card of band `band` (the first, when a saved group shows it again); null when it has none.
func regiment_card(band: int) -> UnitCard:
	for c in _regs:
		if c.visible and c.get_meta(&"band") == band:
			return c
	return null


## The shown regiment cards, in army order.
func regiment_cards() -> Array[UnitCard]:
	var out: Array[UnitCard] = []
	for c in _regs:
		if c.visible:
			out.append(c)
	return out


## The men on the shown cards that carry group badge `group`.
func men_in(group: int) -> int:
	var n := 0
	for c in regiment_cards():
		if c.group_number == group:
			n += c.men
	return n


## The shown waiting cards, in the order the regiments enter.
func waiting_cards() -> Array[WaitCard]:
	var out: Array[WaitCard] = []
	for c in _waits:
		if c.visible:
			out.append(c)
	return out


## The height of the whole bar content (plates, cards and the waiting strip); 0 with nothing.
func deck_height() -> float:
	return PLATE + GAP + _deck.custom_minimum_size.y


## The order plate for `action`.
func plate(action: StringName) -> Button:
	return _plates[action]


## The order plates.
func plates() -> Array[Button]:
	var out: Array[Button] = []
	for a: StringName in _plates:
		out.append(_plates[a])
	return out


## The war cry plate's seconds, "" when ready.
func cooldown_text() -> String:
	return (_plates[&"ability"] as Plate).seconds.text
