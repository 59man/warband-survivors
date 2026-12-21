class_name LevelUpPanel
extends Control
## The level-up panel (phase D Part 2 Task 7): after a battle a hero with a pick waiting offers 2-3 skill cards
## (CampaignData.HERO_OFFER of Campaign.level_offer, drawn once and stored so it survives a save); the person picks one and
## the panel offers the next while picks remain. Each card is the skill's name, its icon and its numbers, read from
## GameData.HERO_SKILLS. `done` fires when no pick is left.

signal done

const CARD_W := 320.0
const CARD_H := 168.0
const ICON := 44.0

var c: Campaign
var army := -1

var _title: Label
var _note: Label
var _cards: HFlowContainer
var _open := false
var _buttons: Array[Button] = []


func _init() -> void:
	theme = UiTheme.make()
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT) # a ColorRect stops the mouse by default
	add_child(dim)
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(centre)
	var p := PanelContainer.new()
	centre.add_child(p)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	var scroll := FitScroll.new()
	p.add_child(scroll)
	scroll.add_child(box)
	_title = UiTheme.heading(box, "Level up")
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note = UiTheme.label(box, "Pick one", UiTheme.FONT, UiTheme.INK_DIM)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cards = HFlowContainer.new()
	_cards.add_theme_constant_override("h_separation", 12)
	_cards.add_theme_constant_override("v_separation", 12)
	_cards.custom_minimum_size.x = 3 * CARD_W + 2 * 12.0 # three cards side by side
	_cards.alignment = FlowContainer.ALIGNMENT_CENTER
	box.add_child(_cards)


## Opens on army `id` of `camp` with its current offer. Nothing (and no signal) when it has no pick pending.
func open(camp: Campaign, id: int) -> void:
	c = camp
	army = id
	if c.level_offer(army).is_empty():
		_open = false
		visible = false
		return
	_open = true
	visible = true
	_fill()


func is_open() -> bool:
	return _open


## The skill keys on offer now.
func offer() -> Array[String]:
	return c.level_offer(army) if c != null and army >= 0 else [] as Array[String]


## Gives the first card the keyboard focus (after the game menu that opened over the panel closes).
func focus_first() -> void:
	if not _buttons.is_empty():
		_buttons[0].grab_focus()


func cards() -> Array[Button]:
	return _buttons.duplicate()


func title_text() -> String:
	return _title.text


## Picks `key` (the same call the cards make); offers the next pick or fires `done`.
func pick(key: String) -> bool:
	if c == null or army < 0 or not c.choose_skill(army, key):
		return false
	if c.level_offer(army).is_empty():
		_open = false
		visible = false
		done.emit()
	else:
		_fill()
	return true


func _fill() -> void:
	for ch in _cards.get_children():
		_cards.remove_child(ch)
		ch.queue_free()
	_buttons.clear()
	var rec: Dictionary = c.state.armies[c.army_index(army)].get("champion", { })
	_title.text = "Level %d: %s" % [int(rec.get("level", 1)), String(rec.get("name", ""))]
	_note.text = "Pick a skill%s" % (" (one of each level)" if int(rec.get("pending", 0)) > 1 else "")
	for key: String in offer():
		var s: Dictionary = GameData.HERO_SKILLS[key]
		var card := UiTheme.button(_cards, "%s\n%s" % [s.name, s.desc], Vector2(CARD_W, CARD_H))
		card.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var icon := Ink.Symbol.new(String(s.icon), Ink.PAPER, ICON) # the skill's icon, as on the hero card
		icon.position = Vector2(CARD_W - ICON - 10.0, 10.0)
		card.add_child(icon)
		card.pressed.connect(pick.bind(key))
		card.set_meta("skill", key)
		_buttons.append(card)
	if not _buttons.is_empty():
		_buttons[0].grab_focus()


## The panel takes every key press while it is open, so nothing under it reacts.
func _unhandled_input(e: InputEvent) -> void:
	if not _open:
		return
	if e.is_action(&"pause") or e.is_action(&"ui_cancel"): # the scene's game menu (and its Options) opens over the panel
		return
	if e is InputEventKey or e is InputEventJoypadButton:
		get_viewport().set_input_as_handled()
