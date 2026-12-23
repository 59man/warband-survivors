class_name CityScreen
extends Control
## The city screen: the town as an inked plan on stained parchment (ui/ink.gd; the same look as the campaign map). The
## fixed layout from CityLayouts is drawn in ink: the wall across the plan, gate and towers (dashed before they are
## built), the keep and every building by kind and level (Ink.building), scenery houses. A building stands on one of the
## city's building places (CityLayouts places; Campaign.place_of), a free place is an empty plot ("Free place"). Each
## building of the faction is a Button on the plan (it draws nothing but its name and level, over the building's picture of its level; the focused
## place gets a red ink outline), so the D-pad moves between places with Godot's focus. At the side the buildings are a
## list of rows (the picture of its level, name, level pips, coin and cost and hourglass and turns of the next level, or a
## lock and what it needs, or "Complete") and under it the focused building: its next level's picture, what that level
## gives, a Build button. A on a place builds its next level (a place that cannot be built is disabled but still takes
## the cursor, so its reason can be read). A row can be clicked to put the cursor on its place.
## X opens the panel (phase C Task 10): recruit cards with their price on top, under them the garrison strip (left) and the
## army strip (right) of own troops standing here, all UnitCards, one per regiment (men over a full regiment on the bar).
## A click on a recruit card hires a regiment; a click on a strip card moves that regiment to the other side, Shift-click
## every regiment of its type (mouse only; the pad's A moves one regiment); a small Promote plate under a garrison card
## promotes that regiment (price in its tooltip; one plate per choice of the type's `next`, named after the target when
## there are several); a Merge plate under a regiment below full that has a mate of its type in the same strip pours the
## smallest mate into it (Campaign.merge). Beside the army heading a "Raise an
## army" plate raises a new, empty army here (Campaign.raise_army; price on it, the reason in its tooltip when it
## cannot), and with several own armies here a picker chooses which one the strip shows (mouse only). B / Esc / Start closes the panel, then the screen (signal `closed`; the scene around it hides it).
## It changes the campaign only through Campaign's city actions. The scene calls MapScreen.refresh() on `closed`.

signal closed

const PLAN_RECT := Rect2(16, 68, 800, 716) # the town of any layout fits in it, at plan_scale
const SIDE_RECT := Rect2(832, 68, 432, 716)
const MAX_SCALE := 10.0 # pixels per metre; a bigger city is drawn smaller (plan_scale)
const PLAN_MARGIN := 30.0 # the burnt edge of the parchment: the walls stay inside it
const PLACE_SIZE := Vector2(180, 124)
const NAME_WIDTH := 150.0 # a structure (wall, gate, towers) is only a name this wide
const LABEL_GAP := 10.0 # at least this much paper between two name bands
const PICTURE_PLAN := 164.0 # the picture on the plan is a square this big at most; it reaches up over the ground above its place
const PICTURES_STYLE := "res://assets/ui/buildings/%s/%s_%d.png" # a faction's own version of a building (GameData.town_style), tried first
const PICTURES := "res://assets/ui/buildings/%s_%d.png" # per building key and level, level 0 = the empty plot (tools/blender/buildings.py)
const PICTURE_WASH := Color(0.86, 0.8, 0.74) # the light wash of the pictures is darkened a little to stand out on the parchment
const PICTURE_CROP := Rect2(24, 24, 464, 464) # of the 512 px picture: the sixteen drawings fit in it
const PLAN_WASH := Color(0.72, 0.64, 0.56) # darker still on the plan, where the pictures stand on stained paper
const ROW_PICTURE := 44.0 # the rows are text-bound; the list scrolls when they do not all fit (_list)
const DETAIL_PICTURE := 120.0
const DETAIL_HEIGHT := 176.0 # name, two lines of effect, a line of reason and the Build button
const RED := Color("#a3150c") # a cost the faction cannot pay, what a building needs: red ink readable on parchment
const LABEL_H := 48.0 # the band at the bottom of a place that holds its name and level
const FOOT_UP := 64.0 # how much of a picture's top two places keep clear of each other (see _clear_of_places)
const MIN_PICTURE := 120.0 # a picture on the plan is at least this tall (see _fits)
const NAME_FONT := 18
const BACKDROP := Color("#14160f")
const GHOST_COLOURS := [
	"font_color",
	"font_hover_color",
	"font_focus_color",
	"font_pressed_color",
	"font_hover_pressed_color",
	"font_disabled_color",
	"font_outline_color",
]
const STRIP_MIN := 140.0 # a troop strip is as tall as its cards (and a Promote plate), up to STRIP_MAX, then it scrolls
const STRIP_MAX := 280.0
const PANEL_W := 1160.0
const CELL_W := 156.0 # a garrison cell: wide enough for the widest Promote plate (a choice shows its target's name, "Crossbowman"), every card centred in one
const STRIP_PAD := 6 # room inside the scroll area for the focus outline of a card at its edge
const DIM := Color(1, 1, 1, 0.55) # a card that cannot be used now
const UNOWNED := Color("#6b6a5c")
const WALL_FILL := Color("#8f7a55") # stone on the plan: a little darker than the paper

var c: Campaign
var city := -1
var panel_open := false
var _help: CampaignHelp
var _confirm: ConfirmDialog

var _places := { } # building key to its Button on the plan
var _plots: Array[Button] = [] # the Buttons of the free building places (empty plots, no building yet)
var _rows := { } # building key to its row (a PanelContainer) in the list at the side
var _side: PanelContainer # the side panel: it must not change size with the focused building
var _list: ScrollContainer # holds the rows: nine (smithy since phase 4) no longer fit with the detail at 1280x800
var _big: TextureRect # the focused building's picture under the list
var _d_name: Label
var _d_effect: Label
var _d_build: Button
var _said := false # _msg shows a message of say(), not the reason the focused building cannot be built
var _focus_key := ""
var _scale := MAX_SCALE # pixels per metre of the open city's plan
var _metres := { } # building key to the layout rect (metres) its place stands for
var _seed := 0
var _ink: Control # the plan's ink: walls, buildings (redrawn on refresh)
var _top: Control # the red focus outline (redrawn when focus moves)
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
var _refill: Button # "Refill: on" / "off", the town's `no_refill`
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
	_build()
	_focus_key = "keep"
	refresh()
	_places[_focus_key].grab_focus()


## Show the horde camp of army `army` (phase 8 Part 3 Task 4): the Beasts hold no towns, so this is the one screen where a
## camp builds its buildings and hires its troops (the same list, from Campaign.camp_of, and the same actions a town has).
func open_camp(camp: Campaign, army: int) -> void:
	c = camp
	city = -1
	camp_army = army
	panel_open = false
	_army_pick = -1
	_build()
	var core := CampaignData.camp_core(_kind())
	_focus_key = core if core != "" else _rows.keys()[0]
	refresh()
	_d_build.grab_focus() # a camp has no plan buttons: the focused row's Build plate takes the focus (rows cannot)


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
	var converts := _converts()
	_bar_converts_icon.visible = converts >= 0
	_bar_converts.visible = converts >= 0
	_bar_converts.text = "Converts %d" % converts if converts >= 0 else ""
	_bar_upkeep.text = _upkeep_text()
	for key: String in _places:
		var level: int = ct.buildings.get(key, 0)
		var b: Button = _places[key]
		b.text = "%s\nLevel %d%s" % [
			CampaignData.building(_kind(), key).name,
			level,
			" > %d" % (level + 1) if ct.building.get("key", "") == key else "",
		]
		b.disabled = _can_build(key) != ""
		_update_row(key, ct, level)
	var garrison := Regiments.men(ct.garrison_regiments)
	var army := _army_here()
	_summary.text = "Garrison: %d" % garrison + (
		"" if army < 0 else "     Army here: %d" % Regiments.men(c.state.armies[c.army_index(army)].regiments)
	)
	_style_rows()
	_update_detail()
	if _ink != null:
		_ink.queue_redraw()
		_top.queue_redraw()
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


func build_button(key: String) -> Button:
	return _places.get(key)


## The back button at the side (Esc, B).
func back_button() -> Button:
	return _back


## The rects (screen pixels) the red ink outline is drawn around: the focused place, and for the wall and towers also
## the gate and the tower blocks they stand for. A building that is not built yet has the first free plot outlined
## (where it would stand). Empty when no place has the cursor.
func focus_outlines() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if is_camp():
		return out # a camp has no town plan to outline
	if not _places.has(_focus_key) or _is_ghost(_focus_key) and _plots.is_empty():
		return out # a building with no place and no free plot to show it on
	var b: Button = _places[_focus_key]
	var own := Rect2(b.position, b.size)
	if not _is_structure(_focus_key):
		own = own.merge(_picture_px(b)) # the outline holds the picture too
	out.append(own.grow(3.0))
	var layout: Dictionary = CityLayouts.BY_SIZE[c.state.cities[city].size]
	if _focus_key == "wall":
		out.append(_px(CityLayouts.gate_rect(layout)).grow(4.0))
	elif _focus_key == "towers":
		for y: float in layout.towers:
			out.append(_px(CityLayouts.tower_rect(layout, y)).grow(3.0))
	return out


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
	_places[_focus_key if _focus_key != "" else "keep"].grab_focus()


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
	if _top != null:
		_top.queue_redraw()


## The Build button and a click on a place ask first (one click spends gold); a building that cannot be started says why.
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
	if _places.has(_focus_key):
		_places[_focus_key].grab_focus()
	elif _rows.has(_focus_key):
		(_rows[_focus_key] as Control).grab_focus()


func _set_plan_focus(on: bool) -> void:
	var mode := Control.FOCUS_ALL if on else Control.FOCUS_NONE
	for b: Button in _places.values():
		b.focus_mode = mode
	if _troops != null: # a camp has no "Garrison and recruits" plate
		_troops.focus_mode = mode
	_back.focus_mode = mode
	_d_build.focus_mode = mode

# ---- building the plan ----


func _build() -> void:
	if is_camp():
		_build_camp()
		return
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()
	_places.clear()
	_plots.clear()
	_metres.clear()
	_rows.clear()
	_recruit.clear()
	_panel_msg = null
	theme = UiTheme.make()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT) # a CanvasLayer parent gives no size by itself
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
	help.focus_mode = Control.FOCUS_NONE # the plan keeps the focus; H opens it too
	var layout: Dictionary = CityLayouts.BY_SIZE[c.state.cities[city].size]
	_scale = plan_scale(layout)
	_seed = int(c.state.cities[city].node) * 31 + 7
	add_child(Ink.parchment(PLAN_RECT, _seed))
	_ink = _layer(_draw_ink)
	_ink.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS # the 512 px pictures are drawn at about 100 px
	for key: String in _building_set(): # the wall and towers stand where they stand, the buildings give way to them
		if _is_structure(key):
			_add_place(key, layout)
	_add_place("keep", layout)
	_add_building_places(layout)
	_top = _layer(_draw_top)
	_build_side()
	_build_panel()
	_build_hire()
	_confirm = ConfirmDialog.new()
	_confirm.opened.connect(_set_plan_focus.bind(false))
	_confirm.closed.connect(_confirm_closed)
	add_child(_confirm)
	_help = CampaignHelp.new(_kind()) # last: over everything
	add_child(_help)
	help.pressed.connect(_help.open)


## The horde camp screen (phase 8 Part 3 Task 4): the army's name, its camp's buildings (the same rows as a town, no wall or
## towers: a camp has none) and its recruits from the camp's own set. Its actions go through Campaign.can_build_camp /
## start_build_camp / can_recruit_camp / recruit_camp (`_can_build`, `_do_build`, `_can_recruit`, `_do_recruit`).
func _build_camp() -> void:
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()
	_places.clear()
	_plots.clear()
	_metres.clear()
	_rows.clear()
	_recruit.clear()
	_panel_msg = null
	_ink = null # no town plan here: the ink layers and the side panel's plates are a town's
	_top = null
	_troops = null
	_picker = null
	theme = UiTheme.make()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bar := UiTheme.top_bar(self, MapScreen.TOP_RECT)
	_bar_name = UiTheme.label(bar, "", UiTheme.TITLE, UiTheme.TEXT)
	_bar_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_summary = UiTheme.label(bar, "", UiTheme.FONT, UiTheme.TEXT)
	bar.add_child(Ink.Symbol.new("coin", UiTheme.TEXT, 26.0))
	_bar_gold = UiTheme.label(bar, "", 22, UiTheme.TEXT)
	_bar_bone_icon = Ink.Symbol.new("bone", UiTheme.TEXT, 26.0) # hidden for a camp: a horde has no bones
	bar.add_child(_bar_bone_icon)
	_bar_bones = UiTheme.label(bar, "", 22, UiTheme.TEXT)
	_bar_upkeep = UiTheme.label(bar, "", UiTheme.FONT, UiTheme.DIM)
	_bar_upkeep.mouse_filter = Control.MOUSE_FILTER_STOP # a Label ignores the pointer, and then shows no tooltip
	var help := UiTheme.button(bar, "Help", Vector2(96, 40))
	help.name = "Help"
	help.focus_mode = Control.FOCUS_NONE
	_add_camp_buildings()
	_add_camp_recruits()
	_confirm = ConfirmDialog.new()
	_confirm.opened.connect(_set_plan_focus.bind(false))
	_confirm.closed.connect(_confirm_closed)
	add_child(_confirm)
	_help = CampaignHelp.new(_kind()) # last: over everything
	add_child(_help)
	help.pressed.connect(_help.open)


## The camp's buildings: a row per building of the faction's own camp set (no wall or towers: a camp has none), the detail
## under them and the Back plate. `_make_row` and `_build_detail` are the town screen's, read through `_can_build`.
func _add_camp_buildings() -> void:
	var p := PanelContainer.new()
	_fill_right(p)
	add_child(p)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	p.add_child(box)
	UiTheme.heading(box, "Camp")
	_list = ScrollContainer.new()
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(_list)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 2)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_child(list)
	for key: String in _building_set():
		_make_row(list, key)
	_build_detail(box)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	box.add_child(buttons)
	_back = UiTheme.button(buttons, "Back to the map", Vector2(0, 48))
	_back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_back.pressed.connect(closed.emit)


## The camp's recruits: a card per troop of the faction's recruit list (hired through Campaign.recruit_camp, `_recruit_pressed`),
## and the horde's own regiments below.
func _add_camp_recruits() -> void:
	var p := PanelContainer.new()
	p.position = PLAN_RECT.position
	p.custom_minimum_size = PLAN_RECT.size
	p.size = PLAN_RECT.size
	add_child(p)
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
	UiTheme.heading(box, "Its regiments")
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(sc)
	var armyflow := HFlowContainer.new()
	armyflow.add_theme_constant_override("h_separation", 8)
	armyflow.size_flags_horizontal = Control.SIZE_EXPAND_FILL # else the cards stand in one column
	sc.add_child(armyflow)
	for r: Dictionary in _camp_army_regs():
		var card := _card(r.key, fac)
		card.set_troop(r.key, r.men, r.men / float(Regiments.size_of(r.key)), 0, fac)
		card.disabled = true
		armyflow.add_child(card)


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
	_style_rows()
	_update_detail()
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


## The places of the buildings on the plan: every place of the layout is the Button of the building that stands on it,
## or an empty plot (a free place). A building with no place (not built yet, or over the limit of an old save) gets a
## ghost Button on the first free plot, so the cursor, the D-pad and the build confirm work for it as before: it draws
## nothing and takes no mouse click, the rows at the side start it.
func _add_building_places(layout: Dictionary) -> void:
	var by_place := { }
	for key: String in _building_set():
		if CampaignData.needs_place(key, _kind()) and c.place_of(city, key) >= 0:
			by_place[c.place_of(city, key)] = key
	for i in layout.places.size():
		if by_place.has(i):
			_add_place(by_place[i], layout)
		else:
			_add_plot(layout.places[i])
	for key: String in _building_set():
		if CampaignData.needs_place(key, _kind()) and c.place_of(city, key) < 0:
			_add_place(key, layout)


## The place of a building on the plan: the keep, the gate (the wall and gate building), the first tower place, the
## place a building stands on, or (a ghost) the first free plot.
func _add_place(key: String, layout: Dictionary) -> void:
	var metres := Rect2()
	var slot := c.place_of(city, key) if CampaignData.needs_place(key, _kind()) else -1
	var ghost := CampaignData.needs_place(key, _kind()) and slot < 0
	if key == "keep":
		metres = layout.keep.rect
	elif key == "wall":
		metres = CityLayouts.gate_rect(layout)
	elif key == "towers": # the tower place nearest the gate
		metres = CityLayouts.tower_rect(layout, layout.towers[0])
	elif slot >= 0 and slot < layout.places.size():
		metres = layout.places[slot]
	var size := PLACE_SIZE.max(metres.size * _scale)
	if _is_structure(key): # only a name: the walls, gate and tower blocks are drawn where they stand
		size = Vector2(NAME_WIDTH, LABEL_H)
	var pos := PLAN_RECT.get_center() + metres.get_center() * _scale - size / 2.0
	if key == "wall" or key == "towers": # thin on the wall line: the button stands just inside it
		pos.x = PLAN_RECT.get_center().x + metres.end.x * _scale
	if key == "towers" and _places.has("wall"): # the gate's button stands on the same side: stack them
		pos.y = _places.wall.position.y - size.y - LABEL_GAP
	pos = _clear_of_places(pos.clamp(PLAN_RECT.position, PLAN_RECT.end - size), size)
	if ghost: # on the first free plot, else on the keep's place (a full city: nothing is drawn for it anyway)
		var spot: Button = _plots[0] if not _plots.is_empty() else _places.keep
		pos = spot.position
		size = spot.size
	var b := _new_place_button(pos, size)
	if ghost:
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for col in GHOST_COLOURS:
			b.add_theme_color_override(col, Color(0, 0, 0, 0))
	b.pressed.connect(_build_pressed.bind(key))
	b.focus_entered.connect(_on_place_focus.bind(key))
	_places[key] = b
	_metres[key] = metres


## A free building place: an empty plot with the words "Free place". A click only says what to do.
func _add_plot(metres: Rect2) -> void:
	var size := PLACE_SIZE.max(metres.size * _scale)
	var pos := PLAN_RECT.get_center() + metres.get_center() * _scale - size / 2.0
	pos = _clear_of_places(pos.clamp(PLAN_RECT.position, PLAN_RECT.end - size), size)
	var b := _new_place_button(pos, size)
	b.text = "Free place"
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(say.bind("A free place: pick a building in the list to build on it."))
	_plots.append(b)


## A Button over the plan that draws nothing but its name at the bottom (the pictures and the focus are drawn by the ink
## layers), added to the screen.
func _new_place_button(pos: Vector2, size: Vector2) -> Button:
	var b := Button.new()
	b.size = size
	b.custom_minimum_size = size
	b.position = pos
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_theme_font_size_override("font_size", NAME_FONT)
	for col in [
		"font_color",
		"font_hover_color",
		"font_focus_color",
		"font_pressed_color",
		"font_hover_pressed_color",
	]:
		b.add_theme_color_override(col, Ink.INK)
	b.add_theme_color_override("font_disabled_color", Ink.INK.lerp(UiTheme.INK_DIM, 0.45))
	b.add_theme_color_override("font_outline_color", Color(Ink.PAPER, 0.85))
	b.add_theme_constant_override("outline_size", 5)
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		var e := StyleBoxEmpty.new() # the name sits at the bottom, under the drawing; the focus is drawn by _top
		e.content_margin_top = maxf(0.0, size.y - LABEL_H)
		e.content_margin_bottom = 2.0
		b.add_theme_stylebox_override(st, e)
	add_child(b)
	return b


## The name band of a place (its button's bottom LABEL_H), in plan pixels.
static func label_rect(pos: Vector2, size: Vector2) -> Rect2:
	return Rect2(pos.x, pos.y + size.y - LABEL_H, size.x, LABEL_H)


## Every place's name band by building key (a test hook: no two meet).
func label_rects() -> Dictionary:
	var out := { }
	for key: String in _places:
		var b: Button = _places[key]
		if not _is_ghost(key):
			out[key] = label_rect(b.position, b.size)
	for i in _plots.size():
		out["plot%d" % i] = label_rect(_plots[i].position, _plots[i].size)
	return out


## `pos` moved up or down, the least that clears every earlier place by LABEL_GAP (so no two name bands meet); in a
## crowded plan, when no spot straight above or below is free, the nearest free spot on an 8 px grid. The tops of the
## pictures are kept clear too (FOOT_UP) unless the plan is too crowded for that, then only the buttons are.
func _clear_of_places(pos: Vector2, size: Vector2) -> Vector2:
	for up in [FOOT_UP, 0.0]:
		for i in 80:
			for dir in [1.0, -1.0]:
				var p := pos + Vector2(0.0, dir * 8.0 * i)
				if _fits(p, size) and not _hits(p, size, up):
					return p
		var best := Vector2.INF
		var best_d := INF
		var inside := PLAN_RECT.position.x # town side of the wall: no place stands outside it
		if _places.has("wall"):
			inside = maxf(inside, (_places.wall as Button).position.x)
		var xs := range(int(inside), int(PLAN_RECT.end.x - size.x), 8)
		xs.append(int(PLAN_RECT.end.x - size.x)) # the grid reaches the plan's edge too
		for x in xs:
			for y in range(int(PLAN_RECT.position.y), int(PLAN_RECT.end.y - size.y) + 1, 8):
				var d := Vector2(x, y).distance_squared_to(pos)
				if d < best_d and _fits(Vector2(x, y), size) and not _hits(Vector2(x, y), size, up):
					best = Vector2(x, y)
					best_d = d
		if best.is_finite():
			return best
	return pos


## The ground a place keeps free: its button, and for a building place `up` px of the top of its picture, which reaches
## up over the ground above the button (the empty top of the drawing may lie under the name of the place above).
func _footprint(r: Rect2, up: float) -> Rect2:
	if r.size.y <= LABEL_H:
		return r
	return Rect2(r.position.x, r.position.y - up, r.size.x, r.size.y + up)


## The place is inside the plan and, for a building place, its picture is not squeezed small by the burnt edge.
func _fits(pos: Vector2, size: Vector2) -> bool:
	var room := pos.y + size.y - LABEL_H + 14.0 - (PLAN_RECT.position.y + PLAN_MARGIN) # the picture's height there
	return PLAN_RECT.encloses(Rect2(pos, size)) and (size.y <= LABEL_H or room >= MIN_PICTURE)


## A place at `pos` runs into an earlier one (names and pictures; sideways they may touch, the buttons are wider than the drawing).
func _hits(pos: Vector2, size: Vector2, up: float) -> bool:
	var gap := LABEL_GAP / 2.0
	var mine := _footprint(Rect2(pos, size), up).grow_individual(0.0, gap, 0.0, gap)
	for b: Button in _places.values() + _plots:
		if mine.intersects(_footprint(b.get_rect(), up).grow_individual(0.0, gap, 0.0, gap)):
			return true
	return false


## A plain Control over the plan that only draws (the parchment is a child, so the ink must be one after it).
func _layer(painter: Callable) -> Control:
	var l := Control.new()
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.draw.connect(painter)
	add_child(l)
	return l


## Lays panel `p` on SIDE_RECT, its right edge as far from the screen's as SIDE_RECT's is at 1280: a wider window gives it the room.
func _fill_right(p: Control) -> void:
	p.custom_minimum_size = SIDE_RECT.size
	p.anchor_right = 1.0
	p.offset_left = SIDE_RECT.position.x
	p.offset_right = SIDE_RECT.end.x - 1280.0
	p.offset_top = SIDE_RECT.position.y
	p.offset_bottom = SIDE_RECT.end.y


func _build_side() -> void:
	var p := PanelContainer.new()
	_side = p
	_fill_right(p)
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
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	box.add_child(buttons)
	_troops = UiTheme.button(buttons, "Garrison and recruits", Vector2(0, 48))
	_troops.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_troops.pressed.connect(open_panel)
	_back = UiTheme.button(buttons, "Back to the map", Vector2(0, 48))
	_back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_back.pressed.connect(closed.emit)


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
	t.modulate = PICTURE_WASH
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


## The empty plot a free place shows: every building's level 0 is the same drawing.
static func plot_picture() -> Texture2D:
	return picture("barracks", 0)


## The picture of a building at a level (0 = the empty plot); a level above the highest shows the highest. Kept in
## `_pictures`: a draw command holds only the texture's RID, so an AtlasTexture that nobody keeps is freed after
## the call and its picture draws as a flat square.
static var _pictures := { }


static func picture(key: String, level: int, kind := "") -> Texture2D:
	var lv := clampi(level, 0, CampaignData.building(kind, key).levels.size())
	var path := PICTURES % [key, lv]
	var style := GameData.town_style(kind)
	if style != "" and ResourceLoader.exists(PICTURES_STYLE % [style, key, lv]):
		path = PICTURES_STYLE % [style, key, lv]
	if not _pictures.has(path):
		var t := AtlasTexture.new() # without the empty border all sixteen pictures share
		t.atlas = load(path)
		t.region = PICTURE_CROP
		_pictures[path] = t
	return _pictures[path]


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
	pic.modulate = Color(PICTURE_WASH, 0.7) if needs else PICTURE_WASH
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
		if is_camp(): # no plan, so no place to focus
			_on_place_focus(key)
		else:
			_places[key].grab_focus()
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
	_refill = UiTheme.button(head, "", Vector2(0, 40))
	_refill.pressed.connect(
		func() -> void:
			c.state.cities[city].no_refill = not c.state.cities[city].get("no_refill", false)
			_update_panel()
	)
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
	var stopped: bool = ct.get("no_refill", false)
	_refill.text = "Refill: off" if stopped else "Refill: on"
	_refill.tooltip_text = (
		"Regiments here stay as they are and cost only their upkeep. Click to fill them up again."
		if stopped
		else "Regiments here below full gain up to %d %% of their size a turn, for the hire price a man. Click to keep the gold."
		% roundi(CampaignData.REFILL_SHARE * 100.0)
	)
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
				% [nm, _hired_words(key, batch, "%d g" % price), GameData.UNITS[key].get("upkeep", 0.0)]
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
		_update_merge(r, ct.garrison_regiments)
	for r: Dictionary in army_regs:
		_set_troop_card(_army_cards[r.id], r, true, false)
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


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BACKDROP)


## The plan's ink: the road, scenery houses, the walls, gate and towers, then every building at its place.
func _draw_ink() -> void:
	if c == null or city < 0:
		return
	var ct: Dictionary = c.state.cities[city]
	var layout: Dictionary = CityLayouts.BY_SIZE[ct.size]
	_scale = plan_scale(layout)
	var wall_level: int = ct.buildings.get("wall", 0)
	var col: Color = c.faction_colour(ct.owner) if ct.owner >= 0 else UNOWNED
	var gate := _px(CityLayouts.gate_rect(layout))
	var kp := _px(layout.keep.rect)
	var road_from: float = gate.end.x # the road runs from the gate to the keep, past the wall's name
	if _places.has("wall"):
		road_from = (_places.wall as Button).get_rect().end.x + 10.0
	Ink.dotted(
		_ink,
		PackedVector2Array(
			[Vector2(road_from, gate.get_center().y), Vector2(kp.position.x, gate.get_center().y)]
		),
		Ink.FADED,
		_seed,
		3.0,
		8.0,
		7.0,
	)
	for i in layout.buildings.size(): # scenery: the houses (the buildings stand on the places)
		var b: Dictionary = layout.buildings[i]
		var px := _px(b.rect)
		if _building_set().has(b.piece) or _hits(px.position, px.size, FOOT_UP):
			continue
		Ink.building(_ink, _px(b.rect), b.piece, 1, Ink.PAPER_DARK, _seed + i)
	var reach := (PLAN_RECT.size.y / 2.0 - PLAN_MARGIN) / _scale # the wall runs across the whole plan, as across the field
	var walls := CityLayouts.wall_rects(layout, -reach, reach)
	for i in walls.size():
		_draw_wall(_px(walls[i]), wall_level, _seed + 100 + i)
	_draw_gate(gate, wall_level)
	var built: int = _tower_count(ct)
	for i in layout.towers.size():
		_draw_tower(_px(CityLayouts.tower_rect(layout, layout.towers[i])), i < built, _seed + 200 + i)
	for b in _plots: # the free places: the empty plot
		_ink.draw_texture_rect(plot_picture(), _picture_px(b), false, PLAN_WASH)
	for key: String in _places:
		if _is_structure(key) or _is_ghost(key):
			continue
		var pic := _picture_px(_places[key])
		var side := pic.size.x
		_ink.draw_texture_rect(picture(key, ct.buildings.get(key, 0), _kind()), pic, false, PLAN_WASH)
		if key == "keep": # the faction's pennant on the keep, as the plan's colour mark
			var pole := Vector2(pic.get_center().x + side * 0.12, pic.position.y + side * 0.06)
			Ink.line(_ink, PackedVector2Array([pole, pole + Vector2(0, 26)]), 2.0, Ink.INK, _seed + 300)
			var flag := PackedVector2Array([pole, pole + Vector2(22, 6), pole + Vector2(0, 14)])
			_ink.draw_colored_polygon(flag, col)
			Ink.outline(_ink, flag, 1.5, Ink.INK, _seed + 301)


## Where a place's picture is drawn: a square over the place, reaching up over the ground above it (not past the plan's
## edge) and a little into its name band, where the drawing's own foot is empty.
func _picture_px(b: Button) -> Rect2:
	var foot := b.position.y + b.size.y - LABEL_H + 14.0
	var head := maxf(PLAN_RECT.position.y + PLAN_MARGIN, foot - PICTURE_PLAN)
	var side := minf(foot - head, b.size.x)
	return Rect2(Vector2(b.position.x + (b.size.x - side) / 2.0, foot - side), Vector2.ONE * side)


## A place that is no building of the layout (the wall and the towers): drawn as walls, gate and tower blocks.
func _is_structure(key: String) -> bool:
	return key != "keep" and not CampaignData.needs_place(key, _kind())


## A building with no place of its own on the plan (not built, or an old save's building over the places): its Button
## only carries the cursor.
func _is_ghost(key: String) -> bool:
	return CampaignData.needs_place(key, _kind()) and c.place_of(city, key) < 0


func _tower_count(ct: Dictionary) -> int:
	var counts: Array = CampaignData.buildings_of(_kind()).get("towers", { }).get("count", [0])
	return int(counts[mini(ct.buildings.get("towers", 0), counts.size() - 1)])


func _rect_points(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array(
		[
			r.position,
			Vector2(r.end.x, r.position.y),
			r.end,
			Vector2(r.position.x, r.end.y),
			r.position,
		]
	)


## A wall piece is solid ink once the city has a wall (a second course line from level 2); before that only its
## dashed outline shows where it would stand.
func _draw_wall(r: Rect2, level: int, seed: int) -> void:
	if level < 1:
		Ink.dotted(_ink, _rect_points(r), Ink.INK_SOFT, seed, 2.0, 8.0, 6.0)
		return
	_ink.draw_rect(r, WALL_FILL)
	Ink.outline(_ink, _rect_points(r).slice(0, 4), 2.5, Ink.INK, seed)
	if level >= 2:
		Ink.outline(_ink, _rect_points(r.grow(-4.0)).slice(0, 4), 1.2, Ink.FADED, seed + 1)


func _draw_gate(r: Rect2, level: int) -> void:
	if level < 1:
		Ink.dotted(_ink, _rect_points(r), Ink.INK_SOFT, _seed + 150, 2.0, 8.0, 6.0)
		return
	_ink.draw_rect(r, Ink.FADED)
	Ink.outline(_ink, _rect_points(r).slice(0, 4), 2.5, Ink.INK, _seed + 150)
	var mid := r.get_center()
	Ink.line(
		_ink,
		PackedVector2Array([Vector2(r.position.x, mid.y), Vector2(r.end.x, mid.y)]),
		2.0,
		Ink.INK,
		_seed + 151,
	)
	Ink.line(
		_ink,
		PackedVector2Array([Vector2(mid.x, r.position.y), Vector2(mid.x, r.end.y)]),
		2.0,
		Ink.INK,
		_seed + 152,
	)


func _draw_tower(r: Rect2, solid: bool, seed: int) -> void:
	if not solid:
		Ink.dotted(_ink, _rect_points(r), Ink.INK_SOFT, seed, 2.0, 8.0, 6.0)
		return
	_ink.draw_rect(r, WALL_FILL.darkened(0.15))
	Ink.outline(_ink, _rect_points(r).slice(0, 4), 3.0, Ink.INK, seed)
	var m := r.get_center()
	var d := r.size.x * 0.22
	Ink.line(
		_ink,
		PackedVector2Array([m - Vector2(d, d), m + Vector2(d, d)]),
		2.0,
		Ink.INK,
		seed + 1,
	)
	Ink.line(
		_ink,
		PackedVector2Array([m + Vector2(-d, d), m + Vector2(d, -d)]),
		2.0,
		Ink.INK,
		seed + 2,
	)


## The cursor: a red ink outline round the focused place (and its gate or towers), on a pale halo so it shows on stains.
func _draw_top() -> void:
	if c == null or city < 0:
		return
	var rects := focus_outlines()
	for i in rects.size():
		var r := rects[i]
		_top.draw_rect(r, Color(Ink.FRESH, 0.10))
		var pts := _rect_points(r).slice(0, 4)
		Ink.outline(_top, pts, 9.0, Color(Ink.PAPER, 0.8), _seed + 400 + i)
		Ink.outline(_top, pts, 4.5, Ink.FRESH, _seed + 500 + i)


func _px(metres: Rect2) -> Rect2:
	return Rect2(PLAN_RECT.get_center() + metres.position * _scale, metres.size * _scale)


## Pixels per metre that put the layout's gate, towers, keep and buildings (centred on the plan) inside PLAN_RECT, at
## most MAX_SCALE. The wall runs on past them to the plan's edge.
static func plan_scale(layout: Dictionary) -> float:
	var rects: Array[Rect2] = [CityLayouts.gate_rect(layout), layout.keep.rect]
	for y: float in layout.towers:
		rects.append(CityLayouts.tower_rect(layout, y))
	for b: Dictionary in layout.buildings:
		rects.append(b.rect)
	rects.append_array(layout.places)
	var half := Vector2.ZERO
	for r in rects:
		half = half.max(r.position.abs()).max(r.end.abs())
	var room := PLAN_RECT.size / 2.0 - Vector2.ONE * PLAN_MARGIN
	return minf(MAX_SCALE, minf(room.x / half.x, room.y / half.y))


## A rect of the layout, in metres, as the plan draws it (a test hook).
static func plan_px(layout: Dictionary, metres: Rect2) -> Rect2:
	var k := plan_scale(layout)
	return Rect2(PLAN_RECT.get_center() + metres.position * k, metres.size * k)
