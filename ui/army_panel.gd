class_name ArmyPanel
extends PanelContainer
## The bottom-centre panel of the campaign screen: the selected army's regiments and orders, or a focused town's
## garrison and siege orders. It only reads the campaign and asks for orders through the `action` signal (names:
## "split", "merge", "encamp", "raid", "open_camp", "place_converts", "open_town", "assault", "sally"). Split and
## merge emit but the screen shows "Comes later in phase 9" until those rules exist.

signal action(name: String)

const REGIMENT_CAP := 20 # regiments the "n / 20" line counts against

var _c: Campaign
var _id := -1 # selected army, -1 when a town is shown
var _city := -1 # focused town, -1 when an army is shown

var _title: Label
var _line: Label
var _cards: HFlowContainer
var _split: Button
var _merge: Button
var _encamp: Button
var _raid: Button
var _open_camp: Button
var _place: Button
var _open_town: Button
var _assault: Button
var _sally: Button


func _init() -> void:
	theme = UiTheme.make()
	add_theme_constant_override("separation", 8)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	add_child(box)
	_title = UiTheme.heading(box, "")
	_line = UiTheme.label(box, "", 18, UiTheme.INK_DIM)
	_cards = HFlowContainer.new()
	_cards.add_theme_constant_override("h_separation", 8)
	_cards.add_theme_constant_override("v_separation", 4)
	box.add_child(_cards)
	var acts := HBoxContainer.new()
	acts.add_theme_constant_override("separation", 8)
	acts.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(acts)
	_split = _action_button(acts, "Split", "split")
	_merge = _action_button(acts, "Merge", "merge")
	_encamp = _action_button(acts, "Encamp", "encamp")
	_raid = _action_button(acts, "Raid", "raid")
	_open_camp = _action_button(acts, "Open camp", "open_camp")
	_place = _action_button(acts, "Place converts", "place_converts")
	_open_town = _action_button(acts, "Open town", "open_town")
	_assault = _action_button(acts, "Assault", "assault")
	_sally = _action_button(acts, "Sally out", "sally")
	_clear()


## Shows army `id` of campaign `camp`.
func show_army(camp: Campaign, id: int) -> void:
	_c = camp
	_id = id
	_city = -1
	var a: Dictionary = _c.state.armies[_c.army_index(id)]
	var me := _c.state.current
	var col := _c.faction_colour(a.faction)
	_title.text = _c.army_name(id)
	var regs: Array = a.regiments as Array
	var n: int = regs.size()
	var men: int = Regiments.men(regs)
	var up: int = _c.upkeep(a.faction)
	_line.text = "%d / %d regiments, %d men, %d upkeep" % [n, REGIMENT_CAP, men, up]
	_clear(_cards)
	for r: Dictionary in regs:
		var card := _regiment_card(r.key, r.men, col)
		_cards.add_child(card)
	var horde: bool = a.faction == me and _c.is_horde(a.faction)
	_split.visible = true
	_merge.visible = true
	_encamp.visible = horde
	_raid.visible = horde
	_open_camp.visible = horde
	_open_town.visible = false
	_assault.visible = false
	_sally.visible = false
	if horde:
		var cm: Dictionary = a.get("camp", { }) as Dictionary
		var encamped: bool = bool(cm.get("encamped", false))
		_encamp.disabled = a.points <= 0.0 and not encamped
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


## Shows the garrison of town `city` and its siege orders.
func show_town(camp: Campaign, city: int) -> void:
	_c = camp
	_id = -1
	_city = city
	var ct: Dictionary = _c.state.cities[city]
	var me := _c.state.current
	var col := _c.faction_colour(ct.owner)
	_title.text = _c.map().nodes[ct.node].city
	var regs: Array = ct.garrison_regiments as Array
	var men: int = Regiments.men(regs)
	_line.text = "%d / %d regiments, %d men, garrison" % [regs.size(), REGIMENT_CAP, men]
	_clear(_cards)
	for r: Dictionary in regs:
		var card := _regiment_card(r.key, r.men, col)
		_cards.add_child(card)
	var besieged: Dictionary = _c.siege_of(city)
	_split.visible = false
	_merge.visible = false
	_encamp.visible = false
	_raid.visible = false
	_open_camp.visible = false
	_place.visible = false
	_open_town.visible = ct.owner == me
	_assault.visible = not besieged.is_empty() and besieged.faction == me
	_sally.visible = not besieged.is_empty() and ct.owner == me
	if _assault.visible:
		_assault.disabled = not _c.can_assault(city)
	if _sally.visible:
		_sally.disabled = not _c.can_sally(city)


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
	_title.text = ""
	_line.text = ""
	_clear(_cards)
	_split.visible = false
	_merge.visible = false
	_encamp.visible = false
	_raid.visible = false
	_open_camp.visible = false
	_place.visible = false
	_open_town.visible = false
	_assault.visible = false
	_sally.visible = false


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


func split_button() -> Button:
	return _split


func merge_button() -> Button:
	return _merge


# ---- internals ----

func _action_button(parent: Node, text: String, name: String) -> Button:
	var b := UiTheme.button(parent, text)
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
	card.set_troop(GameData.UNITS[key].icon, n, n / float(full), 0, col)
	card.tooltip_text = "%s: %d" % [GameData.UNITS[key].name, n] + (" of %d" % full if full > 1 else "")
	return card


func _clear(box: Node = null) -> void:
	if box == null:
		box = _cards
	for ch in box.get_children():
		box.remove_child(ch)
		ch.queue_free()
