class_name StoryPanel
extends Control
## The story panel (phase 9 Part 2 Task 6): when a hero's story moment is due (Campaign.story_due) it opens over the map with
## the moment's title and text and one plate per choice; a plate shows its label and what it gives and costs as numbers
## ("+10% troop morale, -120 gold", never strong / weak words). A pick goes through Campaign.choose_story; `done` fires when
## no moment is due for any of the faction's heroes. Mouse only, like the level-up panel.

signal done

const WIDTH := 760.0
const PLATE_H := 84.0

var c: Campaign
var army := -1

var _title: Label
var _hero: Label
var _text: Label
var _plates: VBoxContainer
var _buttons: Array[Button] = []
var _open := false


func _init() -> void:
	theme = UiTheme.make()
	name = "StoryPanel"
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(centre)
	var p := PanelContainer.new()
	centre.add_child(p)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = WIDTH
	box.add_theme_constant_override("separation", 12)
	p.add_child(box)
	_title = UiTheme.heading(box, "")
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hero = UiTheme.label(box, "", UiTheme.FONT, UiTheme.INK_DIM)
	_hero.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text = UiTheme.label(box, "", UiTheme.FONT, UiTheme.INK)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_plates = VBoxContainer.new()
	_plates.add_theme_constant_override("separation", 8)
	box.add_child(_plates)


## Opens on the first hero of `faction` with a moment due. False (and nothing shows) when none is.
func open_for(camp: Campaign, faction: int) -> bool:
	c = camp
	for a: Dictionary in c.state.armies:
		if a.faction == faction and not c.story_due(a.id).is_empty():
			army = a.id
			_open = true
			visible = true
			_fill()
			return true
	_open = false
	visible = false
	return false


func is_open() -> bool:
	return _open


func title_text() -> String:
	return _title.text


func choice_buttons() -> Array[Button]:
	return _buttons


## Picks choice `i` of the moment shown (what the plates call); then the next due moment, else `done`.
func pick(i: int) -> bool:
	if c == null or army < 0 or not c.choose_story(army, i):
		return false
	if not open_for(c, c.state.armies[c.army_index(army)].faction):
		done.emit()
	return true


## What a choice's effect gives and costs, as numbers: the trait's words (HeroPanel.effect_words), then skill, item, gold, xp.
static func effect_text(e: Dictionary) -> String:
	var out: Array[String] = []
	if e.has("trait"):
		out.append(HeroPanel.effect_words(e.trait))
	if e.has("skill"):
		out.append("Skill: %s" % GameData.HERO_SKILLS[e.skill].name)
	if e.has("item"):
		out.append("Item: %s" % GameData.ITEMS[e.item].name)
	if e.has("gold"):
		out.append("%+d gold" % int(e.gold))
	if e.has("xp"):
		out.append("%+d xp" % int(e.xp))
	return ", ".join(out)


func _fill() -> void:
	for ch in _plates.get_children():
		_plates.remove_child(ch)
		ch.queue_free()
	_buttons.clear()
	var m := c.story_due(army)
	var rec: Dictionary = c.state.armies[c.army_index(army)].get("champion", { })
	_title.text = String(m.title)
	_hero.text = "%s, level %d" % [String(rec.get("name", "")), int(rec.get("level", 1))]
	_text.text = String(m.text)
	for i in m.choices.size():
		var ch: Dictionary = m.choices[i]
		var b := UiTheme.button(_plates, "%s\n%s" % [ch.label, effect_text(ch.effect)], Vector2(0, PLATE_H))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(pick.bind(i))
		var a: Dictionary = c.state.armies[c.army_index(army)]
		b.disabled = not c.can_pay_story(a.faction, ch.effect)
		if b.disabled:
			b.tooltip_text = "Not enough gold"
		_buttons.append(b)
	focus_first()


## Gives the first plate that can be chosen the keyboard focus (also after the game menu that opened over the panel closes).
func focus_first() -> void:
	for b: Button in _buttons:
		if not b.disabled:
			b.grab_focus()
			break


## The panel takes every key press while it is open, so nothing under it reacts.
func _unhandled_input(e: InputEvent) -> void:
	if e.is_action(&"pause") or e.is_action(&"ui_cancel"): # the scene's game menu (and its Options) opens over the panel
		return
	if _open and (e is InputEventKey or e is InputEventJoypadButton):
		get_viewport().set_input_as_handled()
