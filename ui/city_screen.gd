class_name CityScreen
extends Control
## The town screen: the faction's painted town over the whole screen (TownPicture), a plate of iron on top (name, gold,
## upkeep) and three buttons below. A click on a building, or on the plot where one can be built, opens its panel over the
## picture: what it is, what its next level gives, price and turns, a Build button that asks before it spends. "Buildings"
## opens the same panel with the list of them all (picture, name, level pips, cost and turns of the next level, or a lock and
## what it needs), which also holds what has no place in the picture yet (a wall, a village's fourth building). The arrows
## move between the buildings with Godot's focus; the one pointed at or focused is lit and named.
## "Garrison and recruits" opens the big panel (phase C Task 10): recruit cards with their price on top, under them the
## garrison strip (left) and the army strip (right) of own troops standing here, all UnitCards, one per regiment.
## A click on a recruit card hires a regiment; a click on a strip card moves that regiment to the other side, Shift-click
## every regiment of its type; a small Promote plate under a garrison card promotes it, a Merge plate joins two. The "Raise an
## army" plate raises a new, empty army here (Campaign.raise_army), and with several own armies here a picker chooses which one
## the strip shows. A horde's camp is the same screen (open_camp) with its recruits in a panel of their own.
## Esc closes a panel, then the screen (signal `closed`; the scene around it hides it).
## It changes the campaign only through Campaign's city actions. The scene calls MapScreen.refresh() on `closed`.

signal closed

const SIDE_W := 432.0
const EDGE := 16.0 # between a panel and the edge of the screen
const TOP := 68.0 # below the plate on top
const FOOT := 76.0 # above the buttons below
const CAMP_W := 800.0
const ROW_PICTURE := 44.0 # the rows are text-bound; the list scrolls when they do not all fit (_list)
const DETAIL_PICTURE := 120.0
const DETAIL_HEIGHT := 176.0 # name, two lines of effect, a line of reason and the Build button
const RED := Color("#a3150c") # a cost the faction cannot pay, what a building needs: red ink readable on parchment
const STRIP_MIN := 140.0 # a troop strip is as tall as its cards (and a Promote plate), up to STRIP_MAX, then it scrolls
const STRIP_MAX := 280.0
const PANEL_W := 1160.0
const CELL_W := 156.0 # a garrison cell: wide enough for the widest Promote plate (a choice shows its target's name, "Crossbowman"), every card centred in one
const STRIP_PAD := 6 # room inside the scroll area for the focus outline of a card at its edge
const DIM := Color(1, 1, 1, 0.55) # a card that cannot be used now

var c: Campaign
var city := -1
var panel_open := false
var _help: CampaignHelp
var _confirm: ConfirmDialog

var _picture: TownPicture
var _drawn := "" # what the picture was laid out for: it is laid out again only when a building changes
var _plate: PanelContainer # the name of the building pointed at
var _plate_name: Label
var _plate_pips: Label
var _buildings: Button # opens the list of them all
var _tools: HBoxContainer # the buttons below
var _recruits: Control # a camp's own panel of recruits
var _rows := { } # building key to its row (a PanelContainer) in the list at the side
var _side: PanelContainer # the side panel: it must not change size with the focused building
var _list: ScrollContainer # holds the rows: nine (smithy since phase 4) no longer fit with the detail at 1280x800
var _big: TextureRect # the focused building's picture under the list
var _d_name: Label
var _d_effect: Label
var _d_build: Button
var _said := false # _msg shows a message of say(), not the reason the focused building cannot be built
var _focus_key := ""
var _back: Button
var _bar_name: Label
var _bar_gold: Label
var _bar_bones: Label
var _bar_bone_icon: Ink.Symbol
var _bar_converts: Label # a converts faction's pool (the Cult, phase 8 Part 4); hidden for the others
var _bar_converts_icon: Ink.Symbol
var _place: Button # "Place converts" in the panel head: the pool becomes zealots in this town's garrison
var _bar_upkeep: Label
var _summary: Label
var _msg: Label # under the effect: why the focused building cannot be built, or the message of the last action
var _troops: Button
var _panel: Control
var _panel_box: VBoxContainer
var _panel_gold: Label
var _panel_msg: Label
var _recruit := { } # unit key to its UnitCard (the price line shows the cost of a regiment)
var _gar_cards := { } # regiment id to its UnitCard in the garrison strip
var _army_cards := { } # the same in the army strip
var _promote := { } # "id>target" to the small Promote plate under the garrison card of regiment `id`, one per choice
var _merge := { } # regiment id to the small Merge plate under its card (shown while it has a mate to take)
var _gar_strip: HFlowContainer
var _army_strip: HFlowContainer
var _army_head: Label
var _refill: Button # "Refill: on" / "off", the place's `no_refill`
var _camp_flow: HFlowContainer # the cards of the camp's own regiments
var _raise: Button # the "Raise an army" plate beside the army heading
var _hire: Control # the hire panel: 2-3 hero cards to choose from when raising an army (phase D Part 2 Task 7)
var _hire_row: HFlowContainer
var _hire_title: Label
var _hire_cards := { } # hero type key to its Button
var _hire_offer: Array[String] = []
var _picker: OptionButton # which own army the strip shows, when several stand here
var _army_pick := -1 # the army id the picker chose (-1: the first one here)
var camp_army := -1 # the army whose horde camp this screen shows (phase 8 Part 3 Task 4); -1 = a town


## Show city `idx` of campaign `camp`. Focus goes to the keep.
func open(camp: Campaign, idx: int) -> void:
	c = camp
	city = idx
	camp_army = -1
	panel_open = false
	_army_pick = -1
	_focus_key = "keep"
	_build()
	refresh()
	_focus_place()


## Show the horde camp of army `army` (phase 8 Part 3 Task 4): the Beasts hold no towns, so this is the one screen where a
## camp builds its buildings and hires its troops (the same list, from Campaign.camp_of, and the same actions a town has).
func open_camp(camp: Campaign, army: int) -> void:
	c = camp
	city = -1
	camp_army = army
	panel_open = false
	_army_pick = -1
	var core := CampaignData.camp_core(_kind())
	_focus_key = core if core != "" else String(_building_set().keys()[0])
	_build()
	refresh()
	_focus_place()


## Whether this screen shows a horde camp rather than a town.
func is_camp() -> bool:
	return camp_army >= 0


## The place this screen is about: a town's record, or the camp of the army shown (its live record, so a build in progress
## is seen and set the same way).
func _ct() -> Dictionary:
	if is_camp():
		return c.state.armies[c.army_index(camp_army)].camp
	return c.state.cities[city]


## The faction index the place belongs to (a camp's army, a town's owner).
func _owner() -> int:
	if is_camp():
		return c.state.armies[c.army_index(camp_army)].faction
	return c.state.cities[city].owner


## The building set of the place's owner (Campaign.kind_of for a town, the faction kind for a camp; "" for an unowned
## town, the base set). Phase 8 Part 1 and Part 3.
func _kind() -> String:
	if c == null:
		return ""
	if is_camp():
		var i := c.army_index(camp_army)
		return "" if i < 0 else c.faction_kind(c.state.armies[i].faction)
	return c.kind_of(city) if city >= 0 else ""


## The title line: a town's name and size, or the camp army's name.
func _place_title() -> String:
	if is_camp():
		return "%s  (camp)" % c.army_name(camp_army)
	var ct: Dictionary = c.state.cities[city]
	return "%s  (%s)" % [c.map().nodes[ct.node].city, ct.size]


## "" when the focused place may start this building, else the reason: a town through Campaign.can_build, a camp through
## Campaign.can_build_camp (phase 8 Part 3). The one dispatch the build rows and the detail use.
func _can_build(key: String) -> String:
	return c.can_build_camp(camp_army, key) if is_camp() else c.can_build(city, key)


## Starts this building (a town through Campaign.start_build, a camp through Campaign.start_build_camp).
func _do_build(key: String) -> bool:
	return c.start_build_camp(camp_army, key) if is_camp() else c.start_build(city, key)


## "" when the place may hire at least some men of `key`, else the reason: a town or a camp (Campaign.can_recruit_camp).
func _can_recruit(key: String) -> String:
	var men := _hire_men(key)
	return c.can_recruit_camp(camp_army, key, men) if is_camp() else c.can_recruit(city, key, men)


## The men a click on `key` hires here (Campaign.hire_men); the full regiment when it can hire none, for the price shown.
func _hire_men(key: String) -> int:
	var n := c.hire_men_camp(camp_army, key) if is_camp() else c.hire_men(city, key)
	return n if n > 0 else Regiments.size_of(key)


## Hires `men` of `key` as one regiment (a town or a camp, Campaign.recruit_camp).
func _do_recruit(key: String, men: int) -> bool:
	return c.recruit_camp(camp_army, key, men) if is_camp() else c.recruit(city, key, men)


func _building_set() -> Dictionary:
	return CampaignData.buildings_of(_kind())


## Redraw everything from the campaign state.
func refresh() -> void:
	if c == null:
		return
	if is_camp():
		_refresh_camp()
		return
	var ct: Dictionary = c.state.cities[city]
	_bar_name.text = _place_title()
	_bar_gold.text = "Gold %d" % _gold()
	var bones := _bones()
	_bar_bone_icon.visible = bones >= 0
	_bar_bones.visible = bones >= 0
	_bar_bones.text = "Bones %d" % bones if bones >= 0 else ""
	if _burns_coal(): # the Crown's machines (note 72): the same place on the bar
		_bar_bone_icon.kind = "coal"
		_bar_bone_icon.visible = true
		_bar_bones.visible = true
		_bar_bones.text = "Coal %d" % c.coal(_owner())
		_bar_upkeep.get_parent().move_child(_bar_upkeep, _bar_gold.get_index() + 1) # it is the gold's figure, not the coal's
	var converts := _converts()
	_bar_converts_icon.visible = converts >= 0
	_bar_converts.visible = converts >= 0
	_bar_converts.text = "Converts %d" % converts if converts >= 0 else ""
	_bar_upkeep.text = _upkeep_text()
	for key: String in _rows:
		_update_row(key, ct, ct.buildings.get(key, 0))
	var garrison := Regiments.men(ct.garrison_regiments)
	var army := _army_here()
	_summary.text = "Garrison: %d" % garrison + (
		"" if army < 0 else "     Army here: %d" % Regiments.men(c.state.armies[c.army_index(army)].regiments)
	)
	_lay_out()
	_style_rows()
	_update_detail()
	if panel_open:
		_update_panel()


## The text of a building's row as plain words (the row's tooltip): name and level, then the next level (cost, turns)
## with the reason it cannot be started, or the build in progress with turns left.
func row_text(key: String) -> String:
	var info: Dictionary = CampaignData.building(_kind(), key)
	var ct: Dictionary = _ct()
	var level: int = ct.buildings.get(key, 0)
	var head := "%s   level %d of %d" % [info.name, level, info.levels.size()]
	if _gate_line(key, ct, level) != "":
		head += "\n" + _gate_line(key, ct, level)
	if ct.building.get("key", "") == key:
		return head + "\nBuilding: " + _turns(ct.building.turns_left)
	if level >= info.levels.size():
		return head + "\nHighest level"
	var step: Dictionary = info.levels[level]
	var reason := _can_build(key)
	return head + "\nNext: %d g, %s - %s" % [
		step.cost,
		_turns(step.turns),
		"can be built" if reason == "" else reason,
	]


## "Gate 1200 / 30000, repairs 5000 per turn" for a damaged gate, else "".
func _gate_line(key: String, ct: Dictionary, level: int) -> String:
	var hp: Array = CampaignData.building(_kind(), "wall").get("gate_hp", [])
	if key != "wall" or hp.is_empty() or ct.get("gate_hp", 0.0) >= hp[level]:
		return ""
	return "Gate %d / %d, repairs %d per turn" % [ceili(ct.gate_hp), int(hp[level]), int(CampaignData.GATE_REPAIR)]


## The building key of the place that has the cursor, "" if none.
func focused_key() -> String:
	return _focus_key


## The Button over building `key` in the picture (its plot when it is not built), null when nothing of it is drawn.
func build_button(key: String) -> Button:
	return _picture.spots.get(key)


## The back button at the side (Esc, B).
func back_button() -> Button:
	return _back


func recruit_card(key: String) -> UnitCard:
	return _recruit.get(key)


## The card of regiment `rid` in either strip, null when it shows none.
func regiment_card(rid: int) -> UnitCard:
	return _gar_cards.get(rid, _army_cards.get(rid))


## The card of the first garrison regiment of `key` (null when there is none).
func garrison_card(key: String) -> UnitCard:
	return _gar_cards.get(_first_regiment(c.state.cities[city].garrison_regiments, key).get("id", -1))


## The card of the first regiment of `key` in the army the strip shows (null when there is none).
func army_card(key: String) -> UnitCard:
	var id := _army_here()
	return null if id < 0 else _army_cards.get(_first_regiment(c.state.armies[c.army_index(id)].regiments, key).get("id", -1))


## The Promote plate under garrison regiment `rid`; null when it has none (no next type, or the barracks is under every
## tier). `to` names the choice, "" the first one.
func promote_plate_of(rid: int, to := "") -> Button:
	var key: String = _regiment(rid).get("key", "")
	var choices: Array = GameData.UNITS[key].get("next", []) if key != "" else []
	return _promote.get("%d>%s" % [rid, to if to != "" else (choices[0] if not choices.is_empty() else "")])


## The same for the first garrison regiment of `key`.
func promote_plate(key: String, to := "") -> Button:
	return promote_plate_of(_first_regiment(c.state.cities[city].garrison_regiments, key).get("id", -1), to)


## The Merge plate under regiment `rid` (visible while a mate of its type waits in the same strip and it is below full).
func merge_plate(rid: int) -> Button:
	return _merge.get(rid)


func garrison_count(key: String) -> int:
	return Regiments.counts(c.state.cities[city].garrison_regiments).get(key, 0)


## The "Raise an army" plate of the panel (null while it is closed).
func raise_plate() -> Button:
	return _raise


## The picker of the army the strip shows (hidden with fewer than two own armies here).
func army_picker() -> OptionButton:
	return _picker


## The id of the own army the strip shows, -1 if none stands here.
func shown_army() -> int:
	return _army_here()


func army_count(key: String) -> int:
	var id := _army_here()
	return 0 if id < 0 else Regiments.counts(c.state.armies[c.army_index(id)].regiments).get(key, 0)


func open_panel() -> void:
	if panel_open or is_camp(): # a camp shows its recruits on the screen itself: no town panel
		return
	panel_open = true
	_set_plan_focus(false)
	_build_panel_body()
	_panel.visible = true
	_update_panel()
	var first: Control = null
	for b: UnitCard in _recruit.values():
		if not b.disabled:
			first = b
			break
	if first == null:
		first = _panel_box.get_node("Close") as Button
	first.grab_focus()


func close_panel() -> void:
	if not panel_open:
		return
	panel_open = false
	_panel.visible = false
	_set_plan_focus(true)
	_focus_place()


func say(text: String) -> void:
	_said = true
	_msg.text = text
	if _panel_msg != null:
		_panel_msg.text = text

# ---- input ----


func _unhandled_input(e: InputEvent) -> void:
	if c == null or not is_visible_in_tree() or _confirm.is_open: # the dialog closes itself on Esc
		return
	if e.is_action_pressed(&"campaign_help", false):
		_help.open()
	elif _hire != null and _hire.visible and (
		e.is_action_pressed(&"ui_cancel", false) or e.is_action_pressed(&"pause", false)
	):
		close_hire()
	elif e.is_action_pressed(&"ui_cancel", false) or e.is_action_pressed(&"pause", false):
		if panel_open:
			close_panel()
		elif _recruits != null and _recruits.visible:
			_recruits.visible = false
		elif _side.visible:
			close_side()
		else:
			closed.emit()
	elif e.is_action_pressed(&"city_panel", false):
		if panel_open:
			close_panel()
		else:
			open_panel()
	else:
		return
	get_viewport().set_input_as_handled()


## Scroll the list so the focused building's row is in view. Only once the list has its size (before it, a list of
## height 0 would scroll to the row's bottom).
func _show_row() -> void:
	if _list != null and _list.size.y > 0.0 and _rows.has(_focus_key):
		_list.ensure_control_visible(_rows[_focus_key])


func _on_place_focus(key: String) -> void:
	_focus_key = key
	_said = false
	_style_rows()
	_show_row.call_deferred()
	_update_detail()
	_name_plate(key)


## The cursor on the focused building in the picture, or on the buttons below when it has no place there.
func _focus_place() -> void:
	var b := build_button(_focus_key)
	if b != null:
		b.grab_focus()
	else:
		_buildings.grab_focus()


## A click on a building opens its panel, on the side of the picture where it does not cover the building.
func _open_building(key: String) -> void:
	_on_place_focus(key)
	_open_side(false)
	_d_build.grab_focus()


## The panel of the focused building; `all`: with the list of every building over it.
func _open_side(all: bool) -> void:
	_list.visible = all
	var left := not all and _picture.rect_of(_focus_key).get_center().x > size.x * 0.55
	_side.anchor_left = 0.0 if left else 1.0
	_side.anchor_right = _side.anchor_left
	_side.offset_left = EDGE if left else -EDGE - SIDE_W
	_side.offset_right = _side.offset_left + SIDE_W
	_side.anchor_top = 0.0 if all else 1.0
	_side.offset_top = TOP if all else -FOOT
	_side.anchor_bottom = 1.0
	_side.offset_bottom = -FOOT
	_side.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_side.visible = true
	_show_row.call_deferred()


func close_side() -> void:
	_side.visible = false
	_focus_place()


func _toggle_list() -> void:
	if _side.visible and _list.visible:
		close_side()
	else:
		_open_side(true)


## The name and level of a building over its picture ("" hides it).
func _name_plate(key: String) -> void:
	var at := _picture.rect_of(key)
	_plate.visible = key != "" and at.has_area() and not panel_open
	if not _plate.visible:
		return
	var level: int = _ct().buildings.get(key, 0)
	_plate_name.text = CampaignData.building(_kind(), key).name
	_plate_pips.text = "Level %d" % level if level > 0 else "Not built"
	_plate.reset_size()
	var want := Vector2(at.get_center().x - _plate.size.x * 0.5, at.position.y - _plate.size.y - 6.0)
	_plate.position = want.clamp(Vector2(EDGE, TOP), size - _plate.size - Vector2(EDGE, FOOT)).round()


func _hovered(key: String) -> void:
	_name_plate(key if key != "" else _focus_key)


## The Build button asks first (one click spends gold); a building that cannot be started says why.
func _build_pressed(key: String) -> void:
	var name: String = CampaignData.building(_kind(), key).name
	var reason := _can_build(key)
	if reason != "":
		say("%s: %s" % [name, reason])
		refresh()
		return
	var level: int = _ct().buildings.get(key, 0)
	var step: Dictionary = CampaignData.building(_kind(), key).levels[level]
	_confirm.open(
		"Build %s level %d?" % [name, level + 1],
		"%d gold, %s." % [step.cost, _turns(step.turns)],
		"Build",
		"Cancel",
		_start_build.bind(key),
		true,
	)


func _start_build(key: String) -> void:
	var name: String = CampaignData.building(_kind(), key).name
	if _do_build(key):
		say("Started %s." % name)
	else:
		say("%s: %s" % [name, _can_build(key)])
	refresh()


func _confirm_closed() -> void:
	if panel_open:
		return
	_set_plan_focus(true)
	if _side.visible:
		_d_build.grab_focus()
	else:
		_focus_place()


func _set_plan_focus(on: bool) -> void:
	var mode := Control.FOCUS_ALL if on else Control.FOCUS_NONE
	for b: Button in _picture.spots.values() + [_buildings, _troops, _back, _d_build]:
		b.focus_mode = mode

# ---- building the screen ----


func _build() -> void:
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()
	_rows.clear()
	_recruit.clear()
	_panel_msg = null
	_recruits = null
	_drawn = ""
	theme = UiTheme.make()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT) # a CanvasLayer parent gives no size by itself
	_picture = TownPicture.new()
	_picture.hour = TownPicture.START_HOURS[int(c.state.turn) % TownPicture.START_HOURS.size()]
	_picture.hovered.connect(_hovered)
	add_child(_picture)
	_plate = PanelContainer.new()
	_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plate.add_theme_stylebox_override("panel", TownPlate._plate_box())
	add_child(_plate)
	var names := VBoxContainer.new()
	names.add_theme_constant_override("separation", 0)
	names.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plate.add_child(names)
	_plate_name = UiTheme.label(names, "", 22, UiTheme.TEXT)
	_plate_name.add_theme_font_override("font", UiTheme.font("head"))
	_plate_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_plate_pips = UiTheme.label(names, "", UiTheme.FONT, UiTheme.DIM)
	_plate_pips.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var bar := UiTheme.top_bar(self, MapScreen.TOP_RECT) # the same iron plate as the map's
	_bar_name = UiTheme.label(bar, "", UiTheme.TITLE, UiTheme.TEXT)
	_bar_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_summary = UiTheme.label(bar, "", UiTheme.FONT, UiTheme.TEXT) # garrison and army here
	bar.add_child(Ink.Symbol.new("coin", UiTheme.TEXT, 26.0))
	_bar_gold = UiTheme.label(bar, "", 22, UiTheme.TEXT)
	_bar_bone_icon = Ink.Symbol.new("bone", UiTheme.TEXT, 26.0)
	bar.add_child(_bar_bone_icon)
	_bar_bones = UiTheme.label(bar, "", 22, UiTheme.TEXT) # a bones faction's store (phase 8 Part 2); hidden for the others
	_bar_upkeep = UiTheme.label(bar, "", UiTheme.FONT, UiTheme.DIM) # after gold or bones, whose figure it is, never after converts
	_bar_upkeep.mouse_filter = Control.MOUSE_FILTER_STOP # a Label ignores the pointer, and then shows no tooltip
	_bar_converts_icon = Ink.Symbol.new("convert", UiTheme.TEXT, 26.0)
	bar.add_child(_bar_converts_icon)
	_bar_converts = UiTheme.label(bar, "", 22, UiTheme.TEXT)
	var help := UiTheme.button(bar, "Help", Vector2(96, 40))
	help.name = "Help"
	help.focus_mode = Control.FOCUS_NONE # the picture keeps the focus; H opens it too
	_build_tools()
	_build_side()
	if is_camp():
		_add_camp_recruits()
	else:
		_build_panel()
		_build_hire()
	_confirm = ConfirmDialog.new()
	_confirm.opened.connect(_set_plan_focus.bind(false))
	_confirm.closed.connect(_confirm_closed)
	add_child(_confirm)
	_help = CampaignHelp.new(_kind()) # last: over everything
	add_child(_help)
	help.pressed.connect(_help.open)


## The three buttons under the picture.
func _build_tools() -> void:
	_tools = HBoxContainer.new()
	_tools.add_theme_constant_override("separation", 12)
	_tools.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_tools.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_tools.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_tools.offset_bottom = -EDGE
	_tools.offset_top = -EDGE
	add_child(_tools)
	_buildings = UiTheme.button(_tools, "Buildings", Vector2(200, 48))
	_buildings.pressed.connect(_toggle_list)
	_troops = UiTheme.button(_tools, "Recruits" if is_camp() else "Garrison and recruits", Vector2(260, 48))
	_troops.pressed.connect(_toggle_recruits if is_camp() else open_panel)
	_back = UiTheme.button(_tools, "Back to the map", Vector2(200, 48))
	_back.pressed.connect(closed.emit)


func _toggle_recruits() -> void:
	_recruits.visible = not _recruits.visible


## Lays the picture out for what stands here, when that changed.
func _lay_out() -> void:
	var ct := _ct()
	var kind := _kind()
	var size_class: String = "city" if is_camp() else ct.size
	var plots := true
	if not is_camp():
		var taken := 0
		for key: String in _building_set():
			if CampaignData.needs_place(key, kind) and (ct.buildings.get(key, 0) > 0 or ct.building.get("key", "") == key):
				taken += 1
		plots = taken < CityLayouts.BY_SIZE[ct.size].places.size()
	var now := str([kind, size_class, ct.buildings, ct.building, plots])
	if now != _drawn:
		_drawn = now
		var focused := get_viewport().gui_get_focus_owner() is TownPicture.Spot
		var work: String = ct.building.get("key", "")
		var turns := 1
		if work != "":
			turns = CampaignData.building(kind, work).levels[int(ct.buildings.get(work, 0))].turns
		_picture.colour = c.faction_colour(_owner()) if _owner() >= 0 else Color("#6b6a5c")
		_picture.lay_out(kind, size_class, ct.buildings, ct.building, turns, plots)
		for key: String in _picture.spots:
			var b: Button = _picture.spots[key]
			b.pressed.connect(_open_building.bind(key))
			b.focus_entered.connect(_on_place_focus.bind(key))
		if focused:
			_focus_place()
	var cell: Vector2i = c.state.armies[c.army_index(camp_army)].cell if is_camp() else ct.cell
	_picture.set_weather(c.weather_at(cell), c.season() == "winter")


## The camp's recruits: a card per troop of the faction's recruit list (hired through Campaign.recruit_camp, `_recruit_pressed`),
## and the horde's own regiments below.
func _add_camp_recruits() -> void:
	var p := PanelContainer.new()
	p.anchor_bottom = 1.0
	p.offset_left = EDGE
	p.offset_right = EDGE + CAMP_W
	p.offset_top = TOP
	p.offset_bottom = -FOOT
	p.visible = false
	add_child(p)
	_recruits = p
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	p.add_child(box)
	UiTheme.heading(box, "The horde: recruits")
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 8)
	box.add_child(flow)
	var fac: Color = c.faction_colour(_owner())
	for tier: Array in GameData.FACTIONS[_kind()].recruits:
		for key: String in tier:
			var card := _card(key, fac)
			card.count_label().text = "+%d" % Regiments.size_of(key)
			card.pressed.connect(_recruit_pressed.bind(key))
			flow.add_child(card)
			_recruit[key] = card
	var own := HBoxContainer.new()
	box.add_child(own)
	UiTheme.heading(own, "Its regiments").size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_add_refill_button(own)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(sc)
	var armyflow := HFlowContainer.new()
	armyflow.add_theme_constant_override("h_separation", 8)
	armyflow.size_flags_horizontal = Control.SIZE_EXPAND_FILL # else the cards stand in one column
	sc.add_child(armyflow)
	armyflow.name = "Regiments"
	_camp_flow = armyflow


## The switch "Refill: on / off" of this place, a town's or a camp's `no_refill`.
func _add_refill_button(parent: Control) -> void:
	_refill = UiTheme.button(parent, "", Vector2(0, 40))
	_refill.name = "Refill"
	_refill.pressed.connect(
		func() -> void:
			_ct().no_refill = not _ct().get("no_refill", false)
			refresh()
	)


func _update_refill() -> void:
	var stopped: bool = _ct().get("no_refill", false)
	_refill.text = "Refill: off" if stopped else "Refill: on"
	_refill.tooltip_text = (
		"Regiments here stay as they are and cost only their upkeep. Click to fill them up again."
		if stopped
		else "Regiments here below full gain up to %d %% of their size a turn, for the hire price a man%s. Click to keep the gold."
		% [roundi(CampaignData.REFILL_SHARE * 100.0), ", while the army is encamped" if is_camp() else ""]
	)


## The camp army's regiments (the horde itself).
func _camp_army_regs() -> Array:
	var i := c.army_index(camp_army)
	return [] if i < 0 else c.state.armies[i].regiments


## Redraw the camp screen from the state: the bar (meat and whether the camp is encamped), the building rows, the detail
## and the recruit cards' reasons.
func _refresh_camp() -> void:
	var ct: Dictionary = _ct()
	_bar_name.text = _place_title()
	_bar_gold.text = "Gold %d" % _gold()
	_bar_bone_icon.visible = false
	_bar_bones.visible = false
	_bar_upkeep.text = _upkeep_text()
	_summary.text = "Meat %d     %s" % [
		c.meat(_owner()),
		"encamped" if ct.get("encamped", false) else "on the march",
	]
	for key: String in _rows:
		_update_row(key, ct, int(ct.buildings.get(key, 0)))
	_lay_out()
	_style_rows()
	_update_detail()
	_update_refill()
	for card in _camp_flow.get_children():
		_camp_flow.remove_child(card)
		card.queue_free()
	var refills := c.refill_forecast(_owner())
	for r: Dictionary in _camp_army_regs(): # the men change by the turn and by a hire
		var card := _card(r.key, c.faction_colour(_owner()))
		var full := Regiments.size_of(r.key)
		card.set_troop(r.key, r.men, r.men / float(full), 0, card.colour)
		card.tooltip_text = "%s: %d of %d men" % [GameData.UNITS[r.key].name, r.men, full]
		card.set_refill(refills.get(r.id, { }))
		card.disabled = true
		_camp_flow.add_child(card)
	for key: String in _recruit:
		var card: UnitCard = _recruit[key]
		var reason := _can_recruit(key)
		var men := _hire_men(key)
		var price: int = GameData.UNITS[key].cost * men
		card.set_hire(men)
		card.set_price(price, _gold() >= price)
		card.disabled = reason != ""
		card.modulate = DIM if reason != "" else Color.WHITE
		card.tooltip_text = "%s: %s\n%s" % [
			GameData.UNITS[key].name,
			reason if reason != "" else "hire %s" % _hired_words(key, men, "%d g" % price),
			UnitStats.facts(key),
		]


func _build_side() -> void:
	var p := PanelContainer.new()
	_side = p
	p.visible = false
	var frame: StyleBox = theme.get_stylebox(&"panel", &"PanelContainer").duplicate() # less paper above and below: eight rows (farm since phase 4) and the detail need the room
	frame.content_margin_top = 14.0
	frame.content_margin_bottom = 10.0
	p.add_theme_stylebox_override(&"panel", frame)
	add_child(p)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	p.add_child(box)
	_list = ScrollContainer.new() # the rows take the height the detail and the buttons leave; more rows scroll
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_list.resized.connect(_show_row.call_deferred) # the first layout: the focused row in view
	box.add_child(_list)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 2)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_child(list)
	for key: String in _building_set():
		_make_row(list, key)
	_build_detail(box)


## A row of the list: the picture of the level, name, pips, then the next level's cost and turns (or what blocks it).
## The tests find the widgets by name; _update_row fills them.
func _make_row(parent: Node, key: String) -> void:
	var row := PanelContainer.new()
	row.name = key
	row.mouse_filter = Control.MOUSE_FILTER_PASS # clicks reach _row_input, the wheel goes on to the list
	row.gui_input.connect(_row_input.bind(key))
	parent.add_child(row)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	row.add_child(h)
	var pic := picture_rect(ROW_PICTURE)
	pic.name = "Picture"
	h.add_child(pic)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 0)
	h.add_child(col)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	col.add_child(top)
	var name_l := UiTheme.label(top, CampaignData.building(_kind(), key).name, UiTheme.FONT, Ink.INK)
	name_l.add_theme_font_override("font", UiTheme.font("bold"))
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_l.clip_text = true
	_part(top, "Lock", Ink.Symbol.new("lock", RED, 22.0))
	_part(top, "Note", UiTheme.label(top, "", 18, RED))
	_part(top, "Coin", Ink.Symbol.new("coin", Ink.INK, 22.0))
	_part(top, "Cost", UiTheme.label(top, "", 18, Ink.INK))
	_part(top, "Glass", Ink.Symbol.new("hourglass", Ink.INK, 22.0))
	_part(top, "Turns", UiTheme.label(top, "", 18, Ink.INK))
	var low := HBoxContainer.new()
	low.add_theme_constant_override("separation", 8)
	col.add_child(low)
	_part(low, "Pips", Ink.Pips.new(CampaignData.building(_kind(), key).levels.size()))
	var effect := UiTheme.label(low, "", 18, UiTheme.INK_DIM)
	effect.name = "Effect"
	effect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	effect.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS # the detail below has the whole line
	_rows[key] = row


## Name a widget of a row and add it to `parent` if it is not there yet.
func _part(parent: Node, part_name: String, node: Node) -> void:
	if node.get_parent() == null:
		parent.add_child(node)
	node.name = part_name


static func picture_rect(side: float) -> TextureRect:
	var t := TextureRect.new()
	t.custom_minimum_size = Vector2.ONE * side
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


## The painted picture of a building at a level (0: its plot; what has no plot shows its first level); a level above the
## highest shows the highest.
static func picture(key: String, level: int, kind := "") -> Texture2D:
	var lv := clampi(level, 0, CampaignData.building(kind, key).levels.size())
	var t := TownPicture.picture(kind, key, lv)
	return t if t != null else TownPicture.picture(kind, key, 1)


## The focused building under the list: the picture of its next level, what that level gives, why it cannot be built.
func _build_detail(parent: Node) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	h.custom_minimum_size.y = DETAIL_HEIGHT # room for the longest text, so the panel never resizes
	parent.add_child(h)
	_big = picture_rect(DETAIL_PICTURE)
	_big.name = "Big"
	h.add_child(_big)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 2)
	h.add_child(col)
	_d_name = UiTheme.heading(col, "")
	_d_effect = _wrapped(col, UiTheme.INK, 240.0)
	_msg = _wrapped(col, RED, 240.0)
	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(fill)
	_d_build = UiTheme.button(col, "Build", Vector2(0, 48))
	_d_build.pressed.connect(
		func() -> void:
			_build_pressed(_focus_key),
	)


## Fill a row from the state: picture and pips of the level, then the right side by what the building can do next.
func _update_row(key: String, ct: Dictionary, level: int) -> void:
	var info: Dictionary = CampaignData.building(_kind(), key)
	var row: Control = _rows[key]
	var top: int = info.levels.size()
	var reason := _can_build(key)
	var needs := reason.begins_with("Needs")
	var done := level >= top
	var pic := row.find_child("Picture", true, false) as TextureRect
	var note := row.find_child("Note", true, false) as Label
	var cost := row.find_child("Cost", true, false) as Label
	var turns := row.find_child("Turns", true, false) as Label
	row.tooltip_text = row_text(key)
	pic.texture = picture(key, level, _kind())
	pic.modulate = Color(1, 1, 1, 0.6) if needs or level == 0 else Color.WHITE
	(row.find_child("Pips", true, false) as Ink.Pips).built = level
	(row.find_child("Effect", true, false) as Label).text = CampaignData.effect_text(
		key,
		level if done else level + 1,
		_kind(),
	)
	var shown := { Lock = needs, Note = needs or done, Coin = false, Cost = false, Glass = false, Turns = false }
	cost.add_theme_color_override("font_color", Ink.INK)
	if done:
		note.text = "Complete"
		note.add_theme_color_override("font_color", UiTheme.INK_DIM)
	elif needs:
		note.text = reason.get_slice(":", 0).replace(" level ", " ") # the detail below says the rest
		note.add_theme_color_override("font_color", RED)
	elif ct.building.get("key", "") == key:
		shown.Glass = true
		shown.Turns = true
		turns.text = "%d left" % ct.building.turns_left
	else:
		var step: Dictionary = info.levels[level]
		shown.Coin = true
		shown.Cost = true
		shown.Glass = true
		shown.Turns = true
		cost.text = str(step.cost)
		cost.add_theme_color_override("font_color", RED if _gold() < step.cost else Ink.INK)
		turns.text = _turns(step.turns)
	for n: String in shown:
		(row.find_child(n, true, false) as Control).visible = shown[n]


func _style_rows() -> void:
	for key: String in _rows:
		var sel: bool = key == _focus_key
		var st := UiTheme.box(
			Color(Ink.FRESH, 0.12) if sel else Color(Ink.INK, 0.07),
			Ink.FRESH if sel else Ink.INK_SOFT,
			3 if sel else 1,
		)
		st.content_margin_left = 4
		st.content_margin_right = 8
		st.content_margin_top = 2
		st.content_margin_bottom = 2
		(_rows[key] as PanelContainer).add_theme_stylebox_override("panel", st)


## The focused building: the picture of its next level (of its last if complete), what it gives, the Build button.
func _update_detail() -> void:
	if c == null or not _rows.has(_focus_key):
		return
	var ct: Dictionary = _ct()
	var info: Dictionary = CampaignData.building(_kind(), _focus_key)
	var level: int = ct.buildings.get(_focus_key, 0)
	var top: int = info.levels.size()
	var next := mini(level + 1, top)
	var reason := _can_build(_focus_key)
	var done := level >= top
	var gate := _gate_line(_focus_key, ct, level)
	_big.texture = picture(_focus_key, next, _kind())
	_d_name.text = info.name
	_d_effect.text = (
		("Complete. " if done else "Next level: ")
		+ CampaignData.effect_text(_focus_key, next, _kind())
		+ ("" if gate == "" else "\n" + gate)
	)
	if not _said:
		_msg.text = "" if done else reason
	_d_build.disabled = reason != ""
	_d_build.text = (
		"Complete" if done
		else "Building..." if ct.building.get("key", "") == _focus_key
		else "Build level %d" % next
	)


func _row_input(e: InputEvent, key: String) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and not panel_open:
		_on_place_focus(key)
		get_viewport().set_input_as_handled()


func _wrapped(parent: Node, colour: Color, width := 400.0) -> Label:
	var l := UiTheme.label(parent, "", UiTheme.FONT, colour)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = width
	return l

# ---- the panel ----


func _build_panel() -> void:
	_panel = ColorRect.new()
	(_panel as ColorRect).color = Color(0, 0, 0, 0.75)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.visible = false
	add_child(_panel)
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.add_child(centre)
	var p := PanelContainer.new()
	centre.add_child(p)
	_panel_box = VBoxContainer.new()
	_panel_box.add_theme_constant_override("separation", 8)
	p.add_child(_panel_box)


## The panel: recruit cards on top, the garrison strip on the left and the army strip on the right. The strips are
## filled by `_update_panel` (a card per regiment); a strip scrolls when it is taller than STRIP_MAX.
func _build_panel_body() -> void:
	for ch in _panel_box.get_children():
		_panel_box.remove_child(ch)
		ch.queue_free()
	for d: Dictionary in [_recruit, _gar_cards, _army_cards, _promote]:
		d.clear()
	var ct: Dictionary = c.state.cities[city]
	_panel_box.custom_minimum_size.x = PANEL_W
	var head := HBoxContainer.new()
	_panel_box.add_child(head)
	var title := UiTheme.heading(
		head,
		"%s: garrison and recruits" % c.map().nodes[ct.node].city,
	)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_panel_gold = UiTheme.label(head, "", 22)
	_place = UiTheme.button(head, "Place converts", Vector2(0, 40))
	_place.name = "PlaceConverts"
	_place.pressed.connect(_place_pressed)
	_add_refill_button(head)
	UiTheme.label(
		_panel_box,
		"Recruit (a regiment, or as many of it as your gold pays for)",
		UiTheme.FONT,
		UiTheme.INK_DIM,
	)
	var recruits := HFlowContainer.new()
	recruits.add_theme_constant_override("h_separation", 8)
	_panel_box.add_child(recruits)
	if ct.owner >= 0:
		var fac: Dictionary = GameData.FACTIONS[c.state.factions[ct.owner].key]
		for tier: Array in fac.recruits:
			for key: String in tier:
				var card := _card(key, c.faction_colour(ct.owner))
				card.count_label().text = "+%d" % Regiments.size_of(key)
				card.pressed.connect(_recruit_pressed.bind(key))
				recruits.add_child(card)
				_recruit[key] = card
	var strips := HBoxContainer.new()
	strips.name = "Strips"
	strips.add_theme_constant_override("separation", 24)
	_panel_box.add_child(strips)
	_gar_strip = _strip_column(strips, "Garrison")
	_army_strip = _strip_column(strips, "Army")
	_panel_msg = _wrapped(_panel_box, UiTheme.WARN)
	_panel_msg.custom_minimum_size.x = PANEL_W
	var close := UiTheme.button(_panel_box, "Close", Vector2(0, 48))
	close.name = "Close"
	close.pressed.connect(close_panel)


## A UnitCard of troop `key` in faction colour `col` that the pad and keys can focus (battle cards cannot).
func _card(key: String, col: Color) -> UnitCard:
	var card := UnitCard.new()
	card.focus_mode = Control.FOCUS_ALL
	card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN # a flow row must not stretch it to the tallest cell
	card.set_troop(key, 0, 1.0, 0, col)
	return card


## A heading and under it a flow of cards in a scroll area that grows with its cards up to STRIP_MAX.
func _strip_column(parent: Control, title: String) -> HFlowContainer:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_stretch_ratio = 1.5 if title == "Garrison" else 1.0 # its cells are wider (Promote plates) and there are more of them
	parent.add_child(col)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	col.add_child(row)
	var h := UiTheme.label(row, title, UiTheme.FONT, UiTheme.INK_DIM)
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if title == "Army":
		_army_head = h
		_picker = OptionButton.new()
		_picker.add_theme_font_size_override("font_size", UiTheme.FONT)
		_picker.get_popup().add_theme_font_size_override("font_size", UiTheme.FONT) # its list too
		_picker.custom_minimum_size = Vector2(0, 40)
		_picker.item_selected.connect(_army_picked)
		row.add_child(_picker)
		_raise = UiTheme.button(row, "Raise an army  %d g" % CampaignData.CAPTAIN_COST, Vector2(0, 40))
		_raise.pressed.connect(_raise_pressed)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.follow_focus = true
	col.add_child(sc)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "top", "right", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, STRIP_PAD)
	sc.add_child(pad)
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 8)
	pad.add_child(flow)
	pad.minimum_size_changed.connect(
		func() -> void:
			sc.custom_minimum_size.y = clampf(pad.get_combined_minimum_size().y, STRIP_MIN, STRIP_MAX),
	)
	sc.custom_minimum_size.y = STRIP_MIN
	return flow


## Brings a strip in line with the regiments `regs`: a card per regiment in their order (a Merge plate under it, and in
## the garrison strip a Promote plate per choice where the barracks allows); cards of regiments that are gone, or that
## were promoted to another type, are freed, and focus that was on one of them moves to the first card left (or Close).
func _sync_strip(strip: HFlowContainer, cards: Dictionary, regs: Array, garrison: bool) -> void:
	var fac: Color = c.faction_colour(c.state.cities[city].owner) if c.state.cities[city].owner >= 0 else Color.GRAY
	var lost_focus := false
	var focus := get_viewport().gui_get_focus_owner()
	# tier 2 is the lowest promotion; the faction's own promoting building decides (not a fixed "barracks")
	var promotion: bool = garrison and c.state.cities[city].buildings.get(CampaignData.promotes_key(_kind()), 0) >= 2
	var keys := { } # regiment id to its key
	for r: Dictionary in regs:
		keys[r.id] = r.key
	for rid: int in cards.keys():
		var card: UnitCard = cards[rid]
		# a card whose cell was built for the other promotion state (the building just reached level 2) is rebuilt
		if keys.get(rid, "") == card.get_meta("key") and card.get_meta("promotion", false) == promotion:
			continue
		var cell := _cell(card, strip)
		lost_focus = lost_focus or (focus != null and (cell == focus or cell.is_ancestor_of(focus)))
		strip.remove_child(cell)
		cell.queue_free()
		cards.erase(rid)
		# a regiment that crossed to the other strip already has its new plates there: drop only this cell's own
		if _merge.get(rid) != null and _merge[rid].get_parent() == cell:
			_merge.erase(rid)
		for to: String in GameData.UNITS[card.get_meta("key")].get("next", []):
			var plate: Button = _promote.get("%d>%s" % [rid, to])
			if plate != null and plate.get_parent() == cell:
				_promote.erase("%d>%s" % [rid, to])
	for i in regs.size():
		var r: Dictionary = regs[i]
		if not cards.has(r.id):
			var card := _card(r.key, fac)
			card.set_meta("key", r.key)
			card.set_meta("promotion", promotion)
			card.pressed.connect(_card_pressed.bind(r.id, garrison, card))
			cards[r.id] = card
			# where promotion is open every garrison cell is as wide as the plate, so the gaps stay even
			var cell := VBoxContainer.new()
			cell.custom_minimum_size.x = CELL_W if promotion else UnitCard.SIZE.x + 8.0
			cell.add_theme_constant_override("separation", 4)
			card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			cell.add_child(card)
			var merge := UiTheme.button(cell, "Merge", Vector2(0, 40))
			merge.pressed.connect(_merge_pressed.bind(r.id))
			_merge[r.id] = merge
			if promotion:
				var choices: Array = GameData.UNITS[r.key].get("next", [])
				for to: String in choices:
					var label: String = "Promote" if choices.size() == 1 else GameData.UNITS[to].name
					var plate := UiTheme.button(cell, label, Vector2(CELL_W, 40))
					plate.pressed.connect(_promote_pressed.bind(r.id, to))
					_promote["%d>%s" % [r.id, to]] = plate
			strip.add_child(cell)
		strip.move_child(_cell(cards[r.id], strip), i)
	if lost_focus:
		var next: Control = null
		if not cards.is_empty():
			next = cards[regs[0].id]
		else:
			next = _panel_box.get_node("Close")
		next.grab_focus()


## What sits in the strip for a card: the card itself, or the box that holds it and its Promote plate.
func _cell(card: UnitCard, strip: Control) -> Control:
	return card if card.get_parent() == strip else card.get_parent()


func _update_panel() -> void:
	var ct: Dictionary = c.state.cities[city]
	_panel_gold.text = "Gold %d" % _gold()
	_update_place()
	_update_refill()
	var refills := c.refill_forecast(ct.owner) if ct.owner >= 0 else { }
	var army := _army_here()
	for key: String in _recruit:
		var card: UnitCard = _recruit[key]
		var reason := _can_recruit(key)
		var batch := _hire_men(key)
		card.set_hire(batch)
		var price: int = GameData.UNITS[key].cost * batch
		var bones: int = c.bone_price(key, batch) if _bones() >= 0 else -1 # the bones a regiment of it costs a bones faction
		if bones <= 0:
			bones = -1
		var nm: String = GameData.UNITS[key].name
		var burnt: int = c.coal_price(_owner(), key, batch) if _owner() >= 0 else 0
		if burnt > 0:
			card.set_price(price, _gold() >= price and c.coal(_owner()) >= burnt, burnt, "coal")
		else:
			card.set_price(price, _gold() >= price, bones)
		card.disabled = reason != ""
		card.modulate = DIM if reason != "" else Color.WHITE
		if reason != "":
			card.tooltip_text = "%s: %s" % [nm, reason]
		elif bones >= 0:
			card.tooltip_text = "%s: hire %s (no upkeep)" % [nm, _hired_words(key, batch, "%d bones and %d g" % [bones, price])]
		else:
			card.tooltip_text = (
				"%s: hire %s (upkeep %.1f g a turn per ten)"
				% [nm, _hired_words(key, batch, "%d g" % price if burnt <= 0 else "%d g and %d coal" % [price, burnt]), GameData.UNITS[key].get("upkeep", 0.0)]
			)
		card.tooltip_text += "\n" + UnitStats.facts(key)
	var army_regs: Array = [] if army < 0 else c.state.armies[c.army_index(army)].regiments
	_army_head.text = "Army here" if army >= 0 else "Army: none of yours stands here"
	var reason := c.can_raise_army(city)
	_raise.disabled = reason != ""
	_raise.tooltip_text = (
		"Raise an army here for %d g: a captain leads it, move troops into it below. It disbands at the end of the "
		% CampaignData.CAPTAIN_COST
		+ "turn if it has nobody in it."
	)
	if reason != "":
		_raise.tooltip_text = "Raise an army (%d g): %s" % [CampaignData.CAPTAIN_COST, reason]
	var here := _armies_here()
	_picker.visible = here.size() > 1
	_picker.clear()
	for id in here:
		_picker.add_item(
			"%s (%d)" % [c.army_name(id), Regiments.men(c.state.armies[c.army_index(id)].regiments)],
			id,
		)
	if army >= 0:
		_picker.select(here.find(army))
	_sync_strip(_gar_strip, _gar_cards, ct.garrison_regiments, true)
	_sync_strip(_army_strip, _army_cards, army_regs, false)
	for r: Dictionary in ct.garrison_regiments:
		_set_troop_card(_gar_cards[r.id], r, army >= 0, true)
		_gar_cards[r.id].set_refill(refills.get(r.id, { }))
		_update_merge(r, ct.garrison_regiments)
	for r: Dictionary in army_regs:
		_set_troop_card(_army_cards[r.id], r, true, false)
		_army_cards[r.id].set_refill(refills.get(r.id, { }))
		_update_merge(r, army_regs)
	var by_id := { } # regiment id -> regiment, once for all the plates (OPT-36)
	for r: Dictionary in ct.garrison_regiments:
		by_id[r.id] = r
	for r: Dictionary in army_regs:
		by_id[r.id] = r
	for id: String in _promote:
		var reg: Dictionary = by_id.get(int(id.get_slice(">", 0)), { })
		var key: String = reg.key
		var to := id.get_slice(">", 1)
		var n: int = reg.men
		var price: int = GameData.UNITS[key].up * n # the whole regiment, up a man
		var plate: Button = _promote[id]
		var tier: int = GameData.UNITS[to].tier
		var promoter := CampaignData.promotes_key(_kind())
		var low: bool = ct.buildings.get(promoter, 0) < tier # tier t needs that building at level t
		plate.disabled = n <= 0 or _gold() < price or low
		plate.tooltip_text = "Promote a regiment of %d %s to %s: %d g" % [n, GameData.UNITS[key].name, GameData.UNITS[to].name, price]
		if low:
			plate.tooltip_text += " (needs %s level %d)" % [String(CampaignData.building(_kind(), promoter).get("name", "barracks")).to_lower(), tier]
		elif n > 0 and _gold() < price:
			plate.tooltip_text += " (not enough gold)"


## Men, the bar (men over a full regiment) and the tooltip of a strip card. `can` false: no army to move to or from, the
## card is dimmed and disabled and its tooltip says so.
func _set_troop_card(card: UnitCard, r: Dictionary, can: bool, garrison: bool) -> void:
	var full := Regiments.size_of(r.key)
	card.set_troop(r.key, r.men, r.men / float(full), 0, card.colour)
	card.disabled = not can
	card.modulate = Color.WHITE if can else DIM
	var to := "the army" if garrison else "the garrison"
	card.tooltip_text = "%s: %d of %d men, in the %s" % [GameData.UNITS[r.key].name, r.men, full, "garrison" if garrison else "army"]
	card.tooltip_text += (
		". Click: move this regiment to %s. Shift-click: move every %s regiment." % [to, GameData.UNITS[r.key].name] if can
		else ". No army of yours stands here to join."
	)


## The mate a Merge plate under `r` takes in: the smallest other regiment of its type in `regs`, { } when `r` is full or
## has none.
func _merge_mate(r: Dictionary, regs: Array) -> Dictionary:
	var mate := { }
	if r.men >= Regiments.size_of(r.key):
		return mate
	for o: Dictionary in regs:
		if o.id != r.id and o.key == r.key and (mate.is_empty() or o.men < mate.men):
			mate = o
	return mate


func _update_merge(r: Dictionary, regs: Array) -> void:
	var plate: Button = _merge[r.id]
	var mate := _merge_mate(r, regs)
	plate.visible = not mate.is_empty()
	if not mate.is_empty():
		var moved := mini(mate.men, Regiments.size_of(r.key) - r.men)
		plate.tooltip_text = "Merge: take %d men of a %d-man %s regiment into this one" % [moved, mate.men, GameData.UNITS[r.key].name]


## The pool of converts the place's owner holds; -1 when its economy has none (phase 8 Part 4 Task 2).
func _converts() -> int:
	var owner: int = _owner()
	if owner < 0 or not CampaignData.economy(c.faction_kind(owner)).get("converts", false):
		return -1
	return c.converts_of(owner)


## The Place converts plate: only for a converts faction, enabled while the pool holds a regiment and the town is free of siege.
func _update_place() -> void:
	var pool := _converts()
	_place.visible = pool >= 0
	if pool < 0:
		return
	var eco := CampaignData.economy(c.faction_kind(_owner()))
	var size := Regiments.size_of(String(eco.convert_unit))
	var besieged: bool = not c.state.cities[city].siege.is_empty()
	_place.disabled = pool < size or besieged
	_place.text = "Place converts" if pool >= size else "Converts %d / %d" % [pool, size]
	_place.tooltip_text = (
		"Converts cannot join a town under siege"
		if besieged
		else (
			"Place %d converts as zealots in this garrison" % (pool / size * size)
			if pool >= size
			else "Converts wait in the pool until there are %d" % size
		)
	)


func place_plate() -> Button:
	return _place


func _place_pressed() -> void:
	var n := c.place_converts({ city = city }, _converts())
	say("%d converts join the garrison as zealots." % n if n > 0 else "No converts could be placed here.")
	refresh()


func _hired_words(key: String, men: int, price: String) -> String:
	var full := Regiments.size_of(key)
	if men >= full:
		return "a regiment of %d for %s" % [full, price]
	return "%d men of a regiment of %d for %s, the rest join turn by turn for gold" % [men, full, price]


func _recruit_pressed(key: String) -> void:
	var name: String = GameData.UNITS[key].name
	var men := _hire_men(key)
	if _do_recruit(key, men):
		say("Hired %d %s." % [men, name])
	else:
		say("%s: %s" % [name, _can_recruit(key)])
	refresh()


## A click on a strip card moves its regiment to the other side, a Shift-click every regiment of its type from that
## side; the pad's A moves one regiment.
func _card_pressed(rid: int, garrison: bool, card: UnitCard) -> void:
	var all := card.shift
	card.shift = false
	var regs: Array = (
		c.state.cities[city].garrison_regiments if garrison else c.state.armies[c.army_index(_army_here())].regiments
	)
	var first := _regiment(rid)
	var n := 0
	for g: Dictionary in regs.filter(func(r: Dictionary) -> bool: return r.id == rid or (all and r.key == first.key)):
		if c.transfer(_army_here(), g.id, garrison):
			n += g.men
	say(
		"Moved %d %s %s."
		% [n, GameData.UNITS[first.key].name, "to the army" if garrison else "to the garrison"]
	)
	refresh()


func _raise_pressed() -> void:
	if c.can_raise_army(city) != "":
		say("Raise an army: %s" % c.can_raise_army(city))
		refresh()
		return
	open_hire()


## The hire panel (phase D Part 2 Task 7): the 2-3 hero types Campaign.hire_offer offers this city this turn (stable within
## the turn, so reopening shows the same offer), each a card with the type's icon, name and starting numbers.
func _build_hire() -> void:
	_hire = ColorRect.new()
	(_hire as ColorRect).color = Color(0, 0, 0, 0.78)
	_hire.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hire.visible = false
	add_child(_hire)
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hire.add_child(centre)
	var p := PanelContainer.new()
	centre.add_child(p)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	p.add_child(box)
	_hire_title = UiTheme.heading(box, "")
	_hire_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hire_row = HFlowContainer.new()
	_hire_row.add_theme_constant_override("h_separation", 14)
	_hire_row.add_theme_constant_override("v_separation", 14)
	_hire_row.custom_minimum_size.x = 3 * 300.0 + 2 * 14.0 # three cards side by side
	_hire_row.alignment = FlowContainer.ALIGNMENT_CENTER
	box.add_child(_hire_row)
	var cancel := UiTheme.button(box, "Cancel", Vector2(0, 48))
	cancel.pressed.connect(close_hire)


func open_hire() -> void:
	_hire_offer = c.hire_offer(city)
	if _hire_offer.is_empty():
		say("Raise an army: %s" % c.can_raise_army(city))
		refresh()
		return
	_fill_hire()
	_hire.visible = true
	if not _hire_cards.is_empty():
		(_hire_cards.values()[0] as Button).grab_focus()


func close_hire() -> void:
	if _hire != null:
		_hire.visible = false


func hire_panel_open() -> bool:
	return _hire != null and _hire.visible


## The hero types the panel offers now (empty until open_hire).
func hire_offer() -> Array[String]:
	return _hire_offer.duplicate()


## The card of hero type `key` (null when the panel shows none).
func hire_card(key: String) -> Button:
	return _hire_cards.get(key)


func _fill_hire() -> void:
	_hire_cards.clear()
	for ch in _hire_row.get_children():
		_hire_row.remove_child(ch)
		ch.queue_free()
	_hire_title.text = "Raise an army: choose a hero (%d gold)" % CampaignData.CAPTAIN_COST
	for type: String in _hire_offer:
		var card := VBoxContainer.new()
		card.add_theme_constant_override("separation", 4)
		_hire_row.add_child(card)
		var sym := Ink.Symbol.new(String(GameData.UNITS[type].get("icon", "banner")), Ink.INK, 48.0)
		sym.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		card.add_child(sym)
		var words: String = HeroPanel.start_text(type)
		var b := UiTheme.button(card, "%s\n%s" % [GameData.UNITS[type].name, words], Vector2(300, 150))
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.tooltip_text = "%s: %s. Raises an army here for %d gold." % [
			GameData.UNITS[type].name,
			words,
			CampaignData.CAPTAIN_COST,
		]
		b.pressed.connect(_hire_pick.bind(type))
		_hire_cards[type] = b


## Picks the hero type: the army is raised with that champion (Campaign.raise_army), or the reason is said.
func _hire_pick(type: String) -> void:
	var id := c.raise_army(city, type)
	if id >= 0:
		_army_pick = id
		say("%s raises an army here." % c.army_name(id))
	else:
		say("Raise an army: %s" % c.can_raise_army(city))
	close_hire()
	refresh()


func _army_picked(index: int) -> void:
	_army_pick = _picker.get_item_id(index)
	refresh()


func _promote_pressed(rid: int, to: String) -> void:
	var reg := _regiment(rid)
	var from: String = GameData.UNITS[reg.key].name
	var n: int = reg.men if c.promote(city, rid, to) else 0
	say("Promoted %d %s to %s." % [n, from, GameData.UNITS[to].name])
	refresh()


## Merge: the smallest mate of its type in the same strip pours its men into regiment `rid`.
func _merge_pressed(rid: int) -> void:
	var r := _regiment(rid)
	var regs: Array = c.state.cities[city].garrison_regiments
	if not _gar_cards.has(rid): # it stands in the army the strip shows
		regs = c.state.armies[c.army_index(_army_here())].regiments
	var mate := _merge_mate(r, regs)
	var before: int = r.men
	if not mate.is_empty() and c.merge(rid, mate.id):
		say("Merged %d men into the %s regiment." % [r.men - before, GameData.UNITS[r.key].name])
	refresh()


# ---- helpers ----


## What the bar says after the gold: income less upkeep, red when the gold and income cannot pay it (the troops will desert), or
## for a bones faction (phase 8 Part 2) the men its buildings bind, red at the cap (nothing new can be hired there).
func _upkeep_text() -> String:
	var owner: int = _owner()
	if owner < 0:
		return ""
	_bar_upkeep.tooltip_text = UiTheme.upkeep_tip(c, owner)
	if _bones() >= 0:
		_bar_upkeep.add_theme_color_override(
			"font_color",
			UiTheme.BAR_WARN if c.bound(owner) >= c.binding(owner) else UiTheme.DIM,
		)
		return "binding %d / %d" % [c.bound(owner), c.binding(owner)]
	var up := c.upkeep(owner)
	_bar_upkeep.add_theme_color_override("font_color", UiTheme.BAR_WARN if _gold() + c.income(owner) < up else UiTheme.DIM)
	return "%+d a turn" % (c.income(owner) - up) # the figure of the map's bar


func _gold() -> int:
	var owner: int = _owner()
	return c.state.factions[owner].gold if owner >= 0 else 0


## Whether the place's owner has machines that need coal (the Crown, note 72).
func _burns_coal() -> bool:
	return _owner() >= 0 and CampaignData.economy(c.faction_kind(_owner())).get("coal", false)


## The bones the place's owner holds; -1 when its economy has none (its bar shows gold and upkeep alone). Phase 8 Part 2.
func _bones() -> int:
	var owner: int = _owner()
	if owner < 0 or not CampaignData.economy(c.faction_kind(owner)).get("bones", false):
		return -1
	return c.bones(owner)


## The id of the army of the city's owner standing in the city that the panel shows: the one the picker chose, else
## the first; -1 if none.
func _army_here() -> int:
	var here := _armies_here()
	if _army_pick in here:
		return _army_pick
	return here[0] if not here.is_empty() else -1


## The ids of the city owner's armies standing in the city.
func _armies_here() -> Array[int]:
	var ct: Dictionary = c.state.cities[city]
	var out: Array[int] = []
	for a: Dictionary in c.state.armies:
		if a.cell == ct.cell and a.faction == ct.owner:
			out.append(a.id)
	return out


## Regiment `rid` of the city's garrison or of the army the strip shows ({ } when it is neither).
func _regiment(rid: int) -> Dictionary:
	var regs: Array = c.state.cities[city].garrison_regiments.duplicate()
	var id := _army_here()
	if id >= 0:
		regs.append_array(c.state.armies[c.army_index(id)].regiments)
	for g: Dictionary in regs:
		if g.id == rid:
			return g
	return { }


## The first regiment of `key` in `regs`, { } when there is none.
static func _first_regiment(regs: Array, key: String) -> Dictionary:
	for g: Dictionary in regs:
		if g.key == key:
			return g
	return { }


func _turns(n: int) -> String:
	return UiTheme.turns(n)

# ---- drawing ----
