class_name ArmyPanel
extends PanelContainer
## The bottom-centre panel of the campaign screen: the selected army's regiments and orders, or a focused town's
## garrison and siege orders. It only reads the campaign and asks for orders through the `action` signal (names:
## "encamp", "raid", "open_camp", "place_converts", "open_town", "assault", "sally", "march_on", "cancel_march", "range"). Splitting and merging regiments
## is the Exchange view and the town screen's Merge plates, not plates here.
## The Exchange plate (phase 9 Part 2 Task 6) shows with an own army beside (Campaign.can_exchange either way): it turns the
## panel into two card strips, the selected army above and the other below; a click on a card asks for that regiment to move
## to the other army, a Shift-click for every regiment of its type, through `exchange_card`.

signal action(name: String)
signal exchange_card(from_army: int, rid: int, to_army: int, all: bool)

var _base_top := NAN # the top offset the screen gave the panel (see _fit_up)
const EXCHANGE_H := 300.0 # the panel grows up to this tall while the two strips are up

var _c: Campaign
var _id := -1 # selected army, -1 when a town is shown
var _city := -1 # focused town, -1 when an army is shown

var _title: Label
var _line: Label
var _cards: HFlowContainer
var _chips: HBoxContainer
var _strip2: HFlowContainer # the partner's regiments, shown while exchanging
var _title2: Label
var _exchange: Button
var _march_on: Button
var _cancel_march: Button
var _range: Button
var _next: Button
var _exchanging := false
var _partner := -1 # the army below the selected one while exchanging
var _encamp: Button
var _raid: Button
var _open_camp: Button
var _place: Button
var _open_town: Button
var _assault: Button
var _sally: Button


func _init() -> void:
	theme = UiTheme.make()
	add_theme_stylebox_override("panel", UiTheme.box(UiTheme.PANEL, UiTheme.INK_DIM, 2)) # dark iron, as the mockup
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	add_child(row)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 4)
	row.add_child(box)
	var head := HBoxContainer.new()
	box.add_child(head)
	_title = UiTheme.label(head, "", 22, UiTheme.TEXT)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_line = UiTheme.label(head, "", 18, UiTheme.DIM)
	_chips = HBoxContainer.new() # the siege: turns, food, ladders (icon and number each)
	_chips.name = "SiegeChips"
	_chips.add_theme_constant_override("separation", 16)
	box.add_child(_chips)
	var scroll := ScrollContainer.new() # a full army (20 regiments) is two rows of cards; more would scroll
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(scroll)
	_cards = HFlowContainer.new()
	_cards.name = "Strip1"
	_cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cards.add_theme_constant_override("h_separation", 6)
	_cards.add_theme_constant_override("v_separation", 4)
	var strips := VBoxContainer.new()
	strips.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	strips.add_theme_constant_override("separation", 4)
	scroll.add_child(strips)
	strips.add_child(_cards)
	_title2 = UiTheme.label(strips, "", 18, UiTheme.TEXT)
	_strip2 = HFlowContainer.new()
	_strip2.name = "Strip2"
	_strip2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_strip2.add_theme_constant_override("h_separation", 6)
	_strip2.add_theme_constant_override("v_separation", 4)
	strips.add_child(_strip2)
	var acts := VBoxContainer.new() # the orders in a column on the right
	acts.add_theme_constant_override("separation", 4)
	acts.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(acts)
	_march_on = _action_button(acts, "March on", "march_on")
	_march_on.tooltip_text = "Go on with the march ordered before"
	_cancel_march = _action_button(acts, "Cancel march", "cancel_march")
	_range = _action_button(acts, "Range", "range")
	_range.toggle_mode = true
	_range.tooltip_text = "Show how far this army can go this turn"
	_exchange = _action_button(acts, "Exchange", "exchange")
	_exchange.pressed.connect(_toggle_exchange)
	_next = _action_button(acts, "Next army", "next")
	_next.pressed.connect(_next_partner)
	_encamp = _action_button(acts, "Encamp", "encamp")
	_raid = _action_button(acts, "Raid", "raid")
	_open_camp = _action_button(acts, "Open camp", "open_camp")
	_place = _action_button(acts, "Place converts", "place_converts")
	_open_town = _action_button(acts, "Open town", "open_town")
	_assault = _action_button(acts, "Assault", "assault")
	_sally = _action_button(acts, "Sally out", "sally")
	clear() # starts empty, every order hidden: a stale tall column would cover the map until the next layout


## Shows army `id` of campaign `camp`. `city` is the town its cell or the focus holds (-1 for none): a siege there
## shows its chips and the Assault / Sally out orders beside the army's own.
func show_army(camp: Campaign, id: int, city := -1) -> void:
	_c = camp
	if id != _id:
		_stop_exchange() # another army: the two strips go
	_id = id
	_city = -1
	var a: Dictionary = _c.state.armies[_c.army_index(id)]
	var me := _c.state.current
	var col := _c.faction_colour(a.faction)
	_title.text = _c.army_name(id)
	var regs: Array = a.regiments as Array
	var n: int = regs.size()
	var men: int = Regiments.men(regs)
	var up: int = _c.army_upkeep(id)
	_line.text = "%d / %d regiments, %d men, %d upkeep" % [n, CampaignData.ARMY_CAP, men, up]
	_fill_cards(regs, col, a.faction if a.faction == me else -1)
	var horde: bool = a.faction == me and _c.is_horde(a.faction)
	_hide_orders()
	_exchange_update(a)
	var order: bool = a.faction == me and _c.has_order(id)
	_march_on.visible = order and _c.can_march_on(id)
	_cancel_march.visible = order
	_range.visible = a.faction == me
	_range.set_pressed_no_signal(Settings.map_range)
	_encamp.visible = horde
	_raid.visible = horde
	_open_camp.visible = horde
	if horde:
		var cm: Dictionary = a.get("camp", { }) as Dictionary
		var encamped: bool = bool(cm.get("encamped", false))
		_encamp.text = "Encamped" if encamped else "Encamp"
		_encamp.disabled = a.points <= 0.0 or encamped
		_encamp.tooltip_text = (
			"The camp is encamped: it grows, builds and hires. It stays until the army marches."
			if encamped
			else "Encamp: end the army's move to grow, build and hire in its camp this turn"
		)
		var can_raid: bool = a.points > 0.0 and _c.in_foe_land(id)
		_raid.disabled = not can_raid
		_raid.tooltip_text = (
			"Raid this foe land: take gold and meat, cut the town's income. It ends the army's move."
			if can_raid
			else "Raid: stand in foe land (within %d cells of a foe town) with a move left" % CampaignData.RAID_REACH
		)
		_open_camp.tooltip_text = "Open the camp: its buildings and recruits"
	_place_update(a)
	_siege(city, me)


## Shows town `city` as `viewer` knows it (`Campaign.known_city`, so fog holds: a foe town is its last-seen strength
## as a rough number, never its men): the garrison as cards for the viewer's own town, `Open town`, and the siege.
func show_town(camp: Campaign, city: int, viewer := -1) -> void:
	_c = camp
	_stop_exchange()
	_id = -1
	_city = city
	var ct: Dictionary = _c.state.cities[city]
	var me := _c.state.current
	var v := me if viewer < 0 else viewer
	var known: Dictionary = _c.known_city(v, city)
	var own: bool = known.get("owner", -1) == v
	_title.text = _c.map().nodes[ct.node].city
	_hide_orders()
	_clear(_cards)
	if own:
		var regs: Array = ct.garrison_regiments as Array
		_line.text = "%d / %d regiments, %d men, garrison" % [regs.size(), CampaignData.ARMY_CAP, Regiments.men(regs)]
		_fill_cards(regs, _c.faction_colour(ct.owner), v)
	elif known.is_empty(): # never seen: neither its owner nor its garrison (fog)
		_line.text = "Not yet seen"
	else:
		var g := 0
		for n: int in (known.get("garrison", { }) as Dictionary).values():
			g += n
		_line.text = "%s%s" % [
			_c.faction_name(known.owner),
			"" if int(known.get("turn", _c.state.turn)) >= _c.state.turn else " (seen on turn %d)" % int(known.turn),
		]
		_chip(_cards, "helm", "about %d" % rough(g), "Garrison, about %d troops" % rough(g), "Troops")
	_open_town.visible = own
	_siege(city, v)


## Shows a camp as `viewer` knows it (`Campaign.known_camp`): its guards as last seen and the kinds of loot it guards,
## never the item itself (phase D Part 2).
func show_camp(camp: Campaign, known: Dictionary) -> void:
	_c = camp
	_stop_exchange()
	_id = -1
	_city = -1
	_title.text = "Camp"
	var kinds := PackedStringArray(known.get("loot_kinds", []))
	_line.text = "Neutral. Loot: " + ("nothing" if kinds.is_empty() else ", ".join(kinds))
	_hide_orders()
	_clear(_cards)
	var guards: Dictionary = known.get("guards", { })
	for key: String in guards:
		var n: int = int(guards[key])
		var card := _regiment_card(key, n, CampaignData.CAMP_COLOUR)
		card.tooltip_text = "%s: about %d guards (as last seen)" % [GameData.UNITS[key].name, n]
		_cards.add_child(card)


## The siege of `city` as `v` may know it: chips for turns, food and ladders, and the Assault / Sally out orders. Fog:
## only the besieger, the town's owner and a faction that sees the town know of the siege.
func _siege(city: int, v: int) -> void:
	_clear(_chips)
	_chips.visible = false
	_assault.visible = false
	_sally.visible = false
	if city < 0:
		return
	var s: Dictionary = _c.siege_of(city)
	var ct: Dictionary = _c.state.cities[city]
	if s.is_empty() or (s.faction != v and ct.owner != v and not _c.sees_cell(v, ct.cell)):
		return
	var me := _c.state.current
	_chips.visible = true
	_chip(_chips, "hourglass", str(s.turns), "Besieged by %s. The siege has lasted %s" % [_c.faction_name(s.faction), UiTheme.turns(s.turns)], "Turns")
	var hungry: bool = ct.food <= 0
	_chip(
		_chips, "food", str(ct.food),
		"Starving: the garrison loses men every turn" if hungry else "Food: %s left" % UiTheme.turns(ct.food),
		"Food", UiTheme.BAR_WARN if hungry else UiTheme.TEXT,
	)
	var built := _c.ladders(city)
	_chip(
		_chips, "ladder", "%d / %d" % [built, CampaignData.LADDERS_TO_ASSAULT],
		"Ladders built: %d. %d are needed to assault, or an army that breaks walls. %s." % [built, CampaignData.LADDERS_TO_ASSAULT, ladder_eta_text(_c, city)],
		"Ladders",
	)
	_assault.visible = s.faction == me
	_sally.visible = ct.owner == me
	if _assault.visible:
		_assault.disabled = not _c.can_assault(city)
		_assault.tooltip_text = (
			"Storm the walls"
			if not _assault.disabled
			else "Build %d ladders first (or bring an army that breaks walls)" % CampaignData.LADDERS_TO_ASSAULT
		)
	if _sally.visible:
		_sally.disabled = not _c.can_sally(city)
		_sally.tooltip_text = (
			"Fall on the besiegers in the open"
			if not _sally.disabled
			else "No sally now: the city sallies once a round and needs men inside"
		)


## "+0.5 per turn, next in 3 turns" for the siege of a city (what is wrong when none is coming).
static func ladder_eta_text(c: Campaign, city: int) -> String:
	var e := c.ladder_eta(city)
	if e.turns < 0:
		return "No more ladders can be built" if e.per_turn > 0.0 else "No troops to build ladders"
	return "+%s per turn, next in %d %s" % [snappedf(e.per_turn, 0.01), e.turns, "turn" if e.turns == 1 else "turns"]


## An icon and a number in a Control named `node_name` (Icon, Count), with a tooltip.
func _chip(parent: Node, kind: String, count: String, tip: String, node_name: String, colour := UiTheme.TEXT) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.name = node_name
	h.tooltip_text = tip
	h.add_theme_constant_override("separation", 4)
	var icon := Ink.Symbol.new(kind, colour, 22.0)
	icon.name = "Icon"
	h.add_child(icon)
	var l := UiTheme.label(h, count, 18, colour)
	l.name = "Count"
	l.add_theme_font_override("font", UiTheme.font("bold"))
	parent.add_child(h)
	return h


## "win 97 %, lose 10 to 20 men": what a calculated battle would bring (Campaign.forecast).
static func forecast_text(f: Dictionary) -> String:
	var few: int = f.lost[0]
	var many: int = f.lost[1]
	return "win %d%%, lose %s" % [roundi(f.win * 100.0), "%d men" % many if few == many else "%d to %d men" % [few, many]]


## Another faction's men as one sees them from afar: to the nearest ten below 200, to the nearest hundred above.
static func rough(n: int) -> int:
	var step := 10 if n < 200 else 100
	return maxi(step, roundi(n / float(step)) * step)


## `own` = the faction whose regiments these are when it is the one playing: its cards show what each gains next turn.
func _fill_cards(regs: Array, col: Color, own := -1) -> void:
	_clear(_cards)
	var refills := _c.refill_forecast(own) if own >= 0 else { }
	for r: Dictionary in regs:
		var card := _regiment_card(r.key, r.men, col)
		card.set_refill(refills.get(r.id, { }))
		_cards.add_child(card)


func _hide_orders() -> void:
	for b: Button in [_march_on, _cancel_march, _range, _exchange, _next, _encamp, _raid, _open_camp, _place, _open_town, _assault, _sally]:
		b.visible = false


func _place_update(a: Dictionary) -> void:
	var me := _c.state.current
	var eco: Dictionary = CampaignData.economy(_c.faction_kind(a.faction))
	var on: bool = eco.get("converts", false) and a.faction == me and _c.own_town_near(a.cell, me) >= 0
	var size: int = Regiments.size_of(String(eco.get("convert_unit", "")))
	var converts: int = _c.converts_of(me)
	var room: int = maxi(CampaignData.ARMY_LIMIT - a.regiments.size(), 0)
	_place.visible = on
	if not on:
		return
	_place.disabled = converts < size or room <= 0
	_place.text = "Place converts" if converts >= size else "Converts %d / %d" % [converts, size]
	_place.tooltip_text = (
		"Place %d converts as zealots here (own land only)" % (converts / size * size)
		if converts >= size and room > 0
		else "Converts wait in the pool until there are %d: win battles and take towns" % size
	)


## Hides everything (nothing selected or focused).
func clear() -> void:
	_c = null
	_id = -1
	_city = -1
	_stop_exchange()
	_title.text = ""
	_line.text = ""
	_clear(_cards)
	_clear(_chips)
	_chips.visible = false
	_hide_orders()


## The order buttons (tests read them).
func assault_button() -> Button:
	return _assault


func sally_button() -> Button:
	return _sally


func place_button() -> Button:
	return _place


func encamp_button() -> Button:
	return _encamp


func raid_button() -> Button:
	return _raid


func open_camp_button() -> Button:
	return _open_camp


func open_town_button() -> Button:
	return _open_town


func exchange_button() -> Button:
	return _exchange


## Whether the two strips are up.
func exchanging() -> bool:
	return _exchanging


## The cards of strip `i` (0 the selected army, 1 the other), empty when the strips are down.
func strip_cards(i: int) -> Array[Node]:
	var out: Array[Node] = []
	if i == 1 and not _exchanging:
		return out
	for ch in (_cards if i == 0 else _strip2).get_children():
		if not ch.is_queued_for_deletion():
			out.append(ch)
	return out


# ---- exchange ----

## The own armies that may swap regiments with the selected one (either way), in army order.
func _partners(a: Dictionary) -> Array[int]:
	var out: Array[int] = []
	if a.faction != _c.state.current:
		return out
	for b: Dictionary in _c.state.armies:
		if b.faction == a.faction and b.id != a.id and (_c.can_exchange(a.id, b.id) == "" or _c.can_exchange(b.id, a.id) == ""):
			out.append(b.id)
	return out


## The Exchange plate for the selected army `a`; keeps the strips in step while they are up (the refresh after a move).
func _exchange_update(a: Dictionary) -> void:
	var partners := _partners(a)
	_exchange.visible = not partners.is_empty()
	if partners.is_empty() or _partner not in partners:
		_stop_exchange()
		if not partners.is_empty():
			_partner = partners[0]
	_exchange.text = "Done" if _exchanging else "Exchange"
	_exchange.tooltip_text = "Swap regiments with %s, beside this army" % _c.army_name(_partner) if _partner >= 0 else ""
	_next.visible = _exchanging and partners.size() > 1
	if _exchanging:
		_fill_exchange(a)
	else:
		_clear(_strip2)
		_title2.visible = false
		_strip2.visible = false


func _toggle_exchange() -> void:
	if _c == null or _id < 0:
		return
	_exchanging = not _exchanging
	custom_minimum_size.y = EXCHANGE_H if _exchanging else 0.0
	show_army(_c, _id)
	_fit_up()


## Keeps the bottom edge where the screen put it and moves the top edge: up while the exchange strips are open,
## back toward the screen's own top (`_base_top`, read the first time) when they close, never shorter than the content.
func _fit_up() -> void:
	if is_nan(_base_top):
		_base_top = offset_top
	offset_top = minf(_base_top, offset_bottom - get_combined_minimum_size().y) # never shorter than its content


func _next_partner() -> void:
	var a: Dictionary = _c.state.armies[_c.army_index(_id)]
	var list := _partners(a)
	if list.is_empty():
		return
	_partner = list[(maxi(list.find(_partner), 0) + 1) % list.size()]
	show_army(_c, _id)


func _stop_exchange() -> void:
	var was := _exchanging
	_exchanging = false
	_partner = -1
	custom_minimum_size.y = 0.0
	if was:
		_fit_up()
	if _strip2 != null:
		_clear(_strip2)
		_title2.text = ""
		_title2.visible = false
		_strip2.visible = false


## Both strips: the selected army's cards (they give to the partner) and the partner's (they give back); a card is dimmed
## and disabled when Campaign.can_exchange refuses, its tooltip says why.
func _fill_exchange(a: Dictionary) -> void:
	var b: Dictionary = _c.state.armies[_c.army_index(_partner)]
	_clear(_cards)
	_clear(_strip2)
	_title2.text = _c.army_name(_partner)
	_title2.visible = true
	_strip2.visible = true
	_line.text = "Exchange with %s" % _c.army_name(_partner)
	_strip(_cards, a, b)
	_strip(_strip2, b, a)


func _strip(box: HFlowContainer, from: Dictionary, to: Dictionary) -> void:
	var why: String = _c.can_exchange(from.id, to.id)
	var col := _c.faction_colour(from.faction)
	for r: Dictionary in from.regiments:
		var card := _regiment_card(r.key, r.men, col)
		card.disabled = why != ""
		card.modulate = Color.WHITE if why == "" else Color(1, 1, 1, 0.45)
		card.tooltip_text += (
			". Click: move it to %s. Shift-click: every %s regiment." % [_c.army_name(to.id), GameData.UNITS[r.key].name]
			if why == "" else ". %s." % why
		)
		var rid: int = r.id
		var fid: int = from.id
		var tid: int = to.id
		card.pressed.connect(
			func() -> void:
				var all := card.shift
				card.shift = false
				exchange_card.emit(fid, rid, tid, all)
		)
		box.add_child(card)


# ---- internals ----

func _action_button(parent: Node, text: String, name: String) -> Button:
	var b := UiTheme.button(parent, text, Vector2(120, 32))
	b.name = name
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func() -> void: action.emit(name))
	return b


func _regiment_card(key: String, n: int, col: Color) -> UnitCard:
	var card := UnitCard.new()
	card.compact = true
	card.hover_light = false
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var full: int = Regiments.size_of(key)
	card.set_troop(key, n, n / float(full), 0, col)
	card.tooltip_text = "%s: %d" % [GameData.UNITS[key].name, n] + (" of %d" % full if full > 1 else "")
	return card


func _clear(box: Node = null) -> void:
	if box == null:
		box = _cards
	for ch in box.get_children():
		box.remove_child(ch)
		ch.queue_free()
