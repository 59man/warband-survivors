class_name BattleHud
extends CanvasLayer
## Status line, order menu (bottom left), help and pause panel, result panel. Built in code, reads the Battle it is
## given; it never touches the sim. The always-on parts (status text, order menu) are light text on dark and have no
## focus and no mouse, so clicks reach the battlefield. The panels (pause, result, garrison) are UiTheme parchment in
## iron and take the focus while shown, so the D-pad, A and the mouse work: the pause panel has Continue and Leave
## buttons, the result panel a Back button, the deployment panel (show_deploy, bottom centre) its Start button.
## Also draws the selection box.

signal deploy_done

const FONT := 18 # body text, readable at 1280x800
const TITLE_FONT := 26
const GOLD := UiTheme.GOLD
const DIM := UiTheme.DIM
const IRON := Color("#55585c") # frame of the always-on order menu
const REFRESH := 0.25 # seconds between text updates
const ORDER_NAMES := ["Follow", "Hold", "Charge"] # indexed by BattleSim.Order

var _battle: Battle
var _status: Label
var _row_on := { } # group to whether its row is drawn gold
var _rows := { } # group (or "all") to Label
var _sel: Label
var _slots: PanelContainer # the control groups, bottom right: one chip per filled slot
var _slot_chips: Array[Label] = []
var _cmds: Label
var _box: Panel
var _menu: Control
var _cross: Label
var _theme: Theme
var _help: Control
var _help_page := 0
var _help_continue: Button
var _result: Control
var _result_head: Label
var _result_label: Label
var _result_back: Button
var _deploy: Control
var _deploy_start: Button
var _pad := false
var _since := REFRESH


func setup(battle: Battle) -> void:
	_battle = battle
	_theme = UiTheme.make()
	_status = _label(self, FONT)
	_status.position = Vector2(16, 10)
	var panel := _panel()
	_menu = panel
	add_child(panel)
	panel.set_anchors_and_offsets_preset(
		Control.PRESET_BOTTOM_LEFT,
		Control.PRESET_MODE_MINSIZE,
		12,
	)
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(box)
	for g: String in GameData.GROUPS + ["all"]:
		_rows[g] = _label(box, FONT, false)
	_sel = _label(box, FONT, false)
	_cmds = _label(box, FONT, false)
	_slots = _panel()
	add_child(_slots)
	_slots.set_anchors_and_offsets_preset(
		Control.PRESET_BOTTOM_RIGHT,
		Control.PRESET_MODE_MINSIZE,
		12,
	)
	_slots.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_slots.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var chips := HBoxContainer.new()
	chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chips.add_theme_constant_override("separation", 14)
	_slots.add_child(chips)
	for i in Controls.GROUP_SLOTS:
		_slot_chips.append(_label(chips, FONT, false))
	_box = Panel.new()
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.visible = false
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(GOLD, 0.12)
	sb.border_color = GOLD
	sb.set_border_width_all(2)
	_box.add_theme_stylebox_override("panel", sb)
	add_child(_box)
	_cross = _label(self, 32)
	_cross.text = "+"
	_cross.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_cross.visible = false
	_build_help()
	show_help_page(0)
	_build_result()
	refresh()


## Call every frame; texts are rebuilt a few times a second.
func refresh(dt := 0.0) -> void:
	_since += dt
	if _since < REFRESH:
		return
	_since = 0.0
	_status.text = status_text_now()
	var sim := _battle.sim
	var h := _battle.human
	var sel := _battle.selected_group
	for i in _rows.size():
		var g: String = (GameData.GROUPS + ["all"])[i]
		var on := sel == g or sel == "all"
		var l: Label = _rows[g]
		if h < 0:
			l.text = ""
			continue
		if g == "all":
			l.text = "%s  %s" % [">" if on else " ", GameData.GROUP_NAMES[g]]
		else:
			var n := sim.group_count(h, g)
			var o := sim.order_of(h, g) # -1: the group's units have different orders, or there are none
			var shape := sim.shape_of(h, g) if o == BattleSim.Order.HOLD else "" # "Hold, Shield wall"; a line is the plain Hold
			l.text = "%s  %s  %d  -  %s%s%s" % [
				">" if on else " ",
				GameData.GROUP_NAMES[g],
				n,
				ORDER_NAMES[o] if o >= 0 else ("Mixed" if n > 0 else "-"),
				", " + GameData.SHAPES[shape].name if shape not in ["", "line"] else "",
				_morale_text(sim.morale_counts(h, g)),
			]
		if _row_on.get(g) != on: # recolour only when the selection changed
			_row_on[g] = on
			l.add_theme_color_override("font_color", GOLD if on else DIM)
	_refresh_slots()
	_sel.text = selection_text() if h >= 0 else ""
	_cmds.text = menu_commands() if h >= 0 else ""
	_menu.visible = h >= 0 and not _battle.paused and not _battle.deploying
	_cross.visible = _pad and h >= 0 and not _battle.paused
	if _deploy != null and _deploy.visible == _battle.paused: # hidden under the help, back after it
		_deploy.visible = not _battle.paused
		if _deploy.visible:
			_deploy_start.grab_focus()


## Control group chips: the slot number and its living units, gold for the slot the selection came from. Empty slots
## are hidden. The keys are in the help page, not here.
func _refresh_slots() -> void:
	var any := false
	for i in _slot_chips.size():
		var chip := _slot_chips[i]
		chip.visible = _battle.human >= 0 and _battle.group_slots.has(i + 1)
		if chip.visible:
			any = true
			chip.text = "%d - %d" % [i + 1, _battle.slot_ids(i + 1).size()]
			chip.add_theme_color_override(
				"font_color",
				GOLD if _battle.selected_slot == i + 1 else DIM,
			)
	_slots.visible = any and not _battle.paused


## What the group chips show now, for tests: "| 1 - 10 | 5 - 3 |".
func slots_text() -> String:
	var t := "|"
	for chip in _slot_chips:
		if chip.visible:
			t += " %s |" % chip.text
	return t


func status_text() -> String:
	return _status.text


## What the order menu shows now, for tests.
func menu_text() -> String:
	var t := ""
	for g: String in _rows:
		t += _rows[g].text + "\n"
	return t + _sel.text + _cmds.text


## `Formation: Line / Shield wall / Loose`, the shapes the selection can take (the keys are on the help page).
static func _shape_names() -> String:
	var names: Array[String] = []
	for k: String in GameData.SHAPES:
		names.append(GameData.SHAPES[k].name)
	return "Formation: " + " / ".join(names)


## ` (14 wavering, 6 routing)` for the order menu row, empty when none.
func _morale_text(c: Dictionary) -> String:
	var parts: Array[String] = []
	if c.waver > 0:
		parts.append("%d wavering" % c.waver)
	if c.rout > 0:
		parts.append("%d routing" % c.rout)
	return " (%s)" % ", ".join(parts) if not parts.is_empty() else ""


## `Selected: 12 (Infantry 8, Ranged 4)`, the living units of the battle's selection.
func selection_text() -> String:
	var counts := { }
	var n := 0
	for id in _battle.selection:
		var u := _battle.sim.units[id]
		if not u.dead:
			counts[u.cls] = counts.get(u.cls, 0) + 1
			n += 1
	var parts: Array[String] = []
	for g: String in GameData.GROUPS:
		if counts.has(g):
			parts.append("%s %d" % [GameData.GROUP_NAMES[g], counts[g]])
	return "Selected: %d%s" % [n, " (%s)" % ", ".join(parts) if n > 0 else ""]


## The selection box on screen, in viewport pixels.
func show_box(rect: Rect2) -> void:
	_box.position = rect.position
	_box.size = rect.size
	_box.visible = true


func hide_box() -> void:
	_box.visible = false


func box_visible() -> bool:
	return _box.visible


## The deployment panel of a person's army: a title and a Start button (it emits deploy_done), which takes the focus.
func show_deploy() -> void:
	hide_deploy()
	var p := PanelContainer.new()
	p.theme = _theme
	var v := VBoxContainer.new()
	p.add_child(v)
	UiTheme.heading(v, "Deploy your army")
	_deploy_start = UiTheme.button(v, "Start the battle") # not "Start": that is the pad button's name
	_deploy_start.pressed.connect(deploy_done.emit)
	add_child(p)
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 12)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_deploy = p
	_deploy_start.grab_focus()


func hide_deploy() -> void:
	if _deploy != null:
		_deploy.queue_free()
		_deploy.get_parent().remove_child(_deploy) # gone at once: tests and the next show_deploy look again
	_deploy = null
	_deploy_start = null


func deploy_visible() -> bool:
	return _deploy != null and _deploy.visible


func deploy_start_button() -> Button:
	return _deploy_start


func help_visible() -> bool:
	return _help.visible


func result_visible() -> bool:
	return _result.visible


func set_pad(on: bool) -> void:
	if on != _pad:
		_pad = on
		_since = REFRESH
		refresh() # redraw at once


func show_help(on: bool) -> void:
	if on:
		show_help_page(0)
	_help.visible = on
	_since = REFRESH
	refresh()
	if on and not _battle.over:
		_help_continue.grab_focus() # Enter / A resume; leaving is the other button, never the default


func help_page() -> int:
	return _help_page


## Shows page `i` (wraps round) with the pause line and the page line as its title.
func show_help_page(i: int) -> void:
	var pages := help_pages()
	_help_page = posmod(i, pages.size())
	_help.get_meta("body").text = pages[_help_page]
	_help.get_meta("title").text = "Page %d / %d     next page: %s     previous page: Shift+%s" % [
		_help_page + 1,
		pages.size(),
		UiTheme.hint(&"help_next"),
		UiTheme.hint(&"help_prev"),
	]


## Next (+1) or previous (-1) help page.
func turn_help(step: int) -> void:
	show_help_page(_help_page + step)


func show_result(r: BattleResult) -> void:
	var head := ""
	var h := _battle.human
	if r.winner < 0:
		head = "Nobody is left standing"
	elif h < 0:
		head = "%s win" % _faction_name(r.winner)
	else:
		head = "VICTORY" if r.winner == h else "DEFEAT"
	var t := ""
	if _battle.sim.sides.size() == 2:
		t += "%s against %s\n" % [_faction_name(0), _faction_name(1)]
	t += "Battle time %s\n" % _clock(r.duration)
	for i in r.survivors.size():
		var parts: Array[String] = []
		var keys: Array = r.survivors[i].keys()
		keys.sort()
		for k: String in keys:
			parts.append("%s %d" % [GameData.UNITS[k].name, r.survivors[i][k]])
		t += "\n%s survivors: %s" % [
			_faction_name(i),
			", ".join(parts) if not parts.is_empty() else "none",
		]
	_result_head.text = head
	_result_label.text = t
	_result_back.text = "Back to the campaign" if Battle.in_campaign() else "Back to the menu"
	_result.visible = true
	_result_back.grab_focus() # Enter / A press it; the battle's own lock ignores a stray press at first


## What the result panel says now, for tests.
func result_text() -> String:
	return "%s\n%s\n%s" % [_result_head.text, _result_label.text, _result_back.text]


func menu_commands() -> String:
	return "\nLeft click a band, Shift add, drag a box\nClick empty ground: clear\n\nHold position\nFollow me\nCharge\nHalt (hold where they stand)\n" + _shape_names()


func status_text_now() -> String:
	var sim := _battle.sim
	var t := "t %s" % _clock(sim.time)
	for i in sim.sides.size():
		var n := 0
		for u in sim.units:
			if u.side == i and not u.dead and not u.structure:
				n += 1
		t += "    %s %d" % [_faction_name(i), n]
	t += "    FPS %d\n" % Engine.get_frames_per_second()
	t += siege_text()
	var h := _battle.human
	if h < 0:
		return t + "Watching"
	var s := sim.sides[h]
	if s.hero == null:
		t += "No Captain"
	elif s.hero.dead:
		t += "Captain fallen"
	else:
		var cry := "ready" if s.ability_wait <= 0.0 else "%d s" % ceili(s.ability_wait)
		t += "Captain %d/%d    War cry %s" % [ceili(maxf(s.hero.hp, 0.0)), int(s.hero.max_hp), cry]
	t += "    %s mode" % _battle.mode.capitalize()
	if _battle.paused:
		t += "\nPAUSED"
	return t


## The siege line (with its line break), "" in a field battle: the gate's strength, the time left and the keep clock
## while it runs.
func siege_text() -> String:
	var sim := _battle.sim
	if sim.kind != "siege":
		return ""
	var t := "Open town"
	if sim.gate != null:
		t = (
			("Gate open" if sim.gate_opened else "Gate broken")
			if sim.gate.dead
			else "Gate %d/%d" % [ceili(sim.gate.hp), int(sim.gate.max_hp)]
		)
	t += "    Time left %s" % clock_text(GameData.SIEGE_TIME_LIMIT - sim.time)
	if sim.keep_hold > 0.0:
		t += "    Keep: %s taking it %d/%d s" % [
			_faction_name(_keep_holder(sim)),
			floori(sim.keep_hold),
			int(GameData.KEEP_TAKE_TIME),
		]
	return t + "\n"


## Seconds as m:ss, rounded up, never below 0:00.
static func clock_text(seconds: float) -> String:
	var n := ceili(maxf(seconds, 0.0))
	return "%d:%02d" % [n / 60, n % 60]


## The side with units in the keep's yard (the one whose clock runs).
func _keep_holder(sim: BattleSim) -> int:
	for u in sim.units:
		if not u.dead and u.side != sim.defender and u.pos.distance_to(sim.keep.pos) <= sim.keep.r:
			return u.side
	return -1


## The faction's name as the person knows it (GameData.FACTIONS name); "<name> 1" / "<name> 2" when two sides share one.
func _faction_name(i: int) -> String:
	var f: String = _battle.sim.sides[i].faction
	var n: String = GameData.FACTIONS[f].name if GameData.FACTIONS.has(f) else f.capitalize()
	for j in _battle.sim.sides.size():
		if j != i and _battle.sim.sides[j].faction == f:
			return "%s %d" % [n, i + 1]
	return n


func _clock(seconds: float) -> String:
	return "%d:%02d" % [floori(seconds / 60.0), int(seconds) % 60]


## The help in six pages, each short enough for the panel at 1280x800 with the 18 px font. Terrain rules come
## from GameData.TERRAIN, numbers from GameData: the text follows the rules.
static func help_pages() -> Array[String]:
	var c := "CONTROLS   keyboard and mouse  /  gamepad\n"
	c += "Captain mode: WASD / left stick moves the Captain, the camera follows.  Tab / right stick click: switch mode.\n"
	c += "Command mode: WASD or the mouse at the screen edge / left stick moves the camera.\n"
	c += "Camera: Q E or middle-mouse drag / right stick left-right turns, wheel / right stick up-down zooms.\n"
	c += "Hold Space: shows on the ground how far your ranged troops and towers shoot (the selected troops, or all when none are), the\n"
	c += "   enemy's reach darker, and the war cry's circle round the Captain. Keyboard only.\n"
	c += "War cry: G / A. Troops within %d m of the Captain attack twice as fast for %d s (ready again after %d s).\n" % [
		GameData.WAR_CRY_RADIUS,
		GameData.WAR_CRY_TIME,
		GameData.WAR_CRY_WAIT,
	]
	c += "Control groups: 1 Infantry, 2 Ranged, 3 Cavalry, 4 All at the start  /  D-pad left, up, right, down. Keys 1 to 9 select a group;\n"
	c += "   Ctrl + 1 to 9 saves the selected troops as that group (replacing it; Ctrl + number with nothing selected empties it). Press the\n"
	c += "   number twice quickly to move the camera over the group. Groups are shown bottom right with their living troops; keyboard only.\n"
	c += "Select troops: left click a band, Shift + click adds, left drag a box  /  X a band, Y adds, hold X and move the camera for a box.\n"
	c += "Click empty ground / B clears the selection. Orders go to the selection.\n"
	c += "Pause and this help: %s (B also closes it).   Leave the battle: the Leave button (Enter / A press it when focused).\n" % [
		UiTheme.hint(&"pause"),
	]
	c += "After the battle ends: Esc / B, or the Back button. Enter never goes back, it only presses the focused button.\n"
	c += "Help pages, while paused: Tab / RB next page, Shift + Tab / LB previous page."
	var o := "ORDERS to the selection (also listed bottom left):\n"
	o += "   F1 or right click: Hold position at the mouse pointer  /  R1: hold at the crosshair in the screen centre\n"
	o += "   Right drag: Hold along the dragged line, as wide as the line, facing away from it towards the foe\n"
	o += "   F2 Follow me  /  L1        F3 Charge  /  R2        F4 Halt where they stand  /  L2\n"
	o += "Hold = the line stays put, facing the nearest foe. Follow = keep formation around the Captain (no Captain: stand still).\n"
	o += "Charge = attack freely.\n"
	var chain: Array[String] = [] # BEATS is one cycle: follow it round once
	var g: String = GameData.BEATS.keys()[0]
	for i in GameData.BEATS.size() + 1:
		chain.append(GameData.GROUP_NAMES[g])
		g = GameData.BEATS[g]
	o += "COUNTERS   %s: x%.2f damage, and x%.2f the other way.\n" % [
		" beats ".join(chain),
		GameData.ADV,
		GameData.DISADV,
	]
	o += "Cavalry prefers ranged targets, on every side.\n"
	var best_cav_charge := 0.0
	for k: String in GameData.UNITS:
		if GameData.UNITS[k].cls == "cav":
			best_cav_charge = maxf(best_cav_charge, GameData.UNITS[k].get("charge", 0.0))
	o += "CHARGE BONUS: a melee unit that has run %d+ m hits much harder on impact (cavalry up to x%.1f).\n" % [
		GameData.CHARGE_RUN,
		best_cav_charge,
	]
	o += "No bonus against infantry that stands still and is hit from the front (braced), and none in forest or marsh. Pull back and charge again.\n"
	o += "BEFORE THE BATTLE: it starts paused, the zone where you may stand is outlined. Select troops, then right click to place\n"
	o += "them at the point or right drag a line to place them along it; Start begins the battle. Defending a town: a line\n"
	o += "that starts on a wall or tower puts ranged troops and infantry on it, the rest stand inside behind it. In battle the same\n"
	o += "orders take them up and down by the stair doors (siege rules, page 6)."
	var t := "TERRAIN   works the same for every side\n"
	for k: String in GameData.TERRAIN:
		t += "%s: %s\n" % [GameData.TERRAIN[k].name, GameData.TERRAIN[k].desc]
	return [c, o, t.strip_edges(), _field_help(), _field_help2(), _siege_help().strip_edges()]


## All the pages as one text.
static func help_text() -> String:
	return "\n".join(help_pages())


## The field rules page, numbers from GameData. Page 4 is full at 18 px: later rules go on `_field_help2`.
static func _field_help() -> String:
	var t := "FIELD RULES   the same for every side\n"
	t += "FACING: a melee hit from within %d degrees of the front of the target is a front hit. From the sides (up to %d degrees round) it\n" % [
		roundi(rad_to_deg(acos(GameData.FLANK_COS))),
		roundi(rad_to_deg(acos(GameData.REAR_COS))),
	]
	t += "does x%.2f damage, from behind x%.1f. Arrows and hits on gates are always front hits. A unit faces the way it last moved or\n" % [
		GameData.FLANK_DMG,
		GameData.REAR_DMG,
	]
	t += "fought; troops holding a line face the way the line faces. Infantry that stands still braces against a charge from the front\n"
	t += "only: a charge into its side or back gets the full bonus. A bowman with a foe within %d m hits it as weak melee (x%.1f damage,\n" % [
		roundi(GameData.UNITS.archer.min_reach),
		GameData.UNITS.archer.melee_dmg / GameData.UNITS.archer.dmg,
	]
	t += "the sides count, no charge); farther off it shoots as usual.\n"
	var m: Dictionary = GameData.MORALE
	t += "MORALE: every troop has morale (the Captain has none and never routs). It falls when an ally dies within %d m, when it is hit\n" % roundi(m.ally_death_r)
	t += "from the side or behind, when a charge lands on it, when %d or more foes stand round it and outnumber its friends %s to 1, and when\n" % [
		m.outnumber_min,
		str(snappedf(m.outnumber_ratio, 0.1)),
	]
	t += "the Captain falls. It recovers with no foe within %d m, and near the Captain. At zero the unit routs: it ignores orders, runs from\n" % roundi(m.calm_r)
	t += "the foe at x%.1f speed and is cut down from behind. A routed unit with no foe within %d m rallies and takes the order its band has\n" % [
		m.rout_speed,
		roundi(m.rally_safe),
	]
	t += "now; one that reaches the edge of the field has fled and survives. The Dead do not run: at zero they crumble, fighting on\n"
	t += "at their order while they lose %d%% of their hit points a second, until their morale is back above %d%% (their marker is red too).\n" % [
		roundi(m.crumble_rate * 100.0),
		roundi(m.waver_at * 100.0),
	]
	t += "Markers over a band: amber chevron = wavering (morale low), red double chevron =\n"
	t += "routing; the group rows of the order menu count them as \"(n wavering, n routing)\". A battle ends when a side has nobody left fighting: armies are beaten, not\n"
	t += "killed. Humans and the Dead follow the same rules; only their units' numbers differ."
	return t


## The second field rules page (phase 3: SHAPES here, the river and the ford after it), numbers from GameData.
static func _field_help2() -> String:
	var t := "FIELD RULES (continued)\n"
	var sh: Dictionary = GameData.SHAPES
	var keys: Array[String] = []
	var i := 0
	for k: String in sh:
		keys.append("%s %s" % [OS.get_keycode_string(Controls.shape_keycode(i)), sh[k].name])
		i += 1
	t += "SHAPES: a band that holds stands in a shape. %s set the selection's shape (keyboard only; troops that do not hold are halted\n" % ", ".join(keys)
	t += "first). A unit whose type cannot take the shape stays in line, so a mixed selection changes only what can. Follow, Charge or\n"
	t += "Halt puts the band back in a line; a new Hold order (moving the band) keeps its shape.\n"
	t += "%s: %.1f m between files, %.1f m between ranks.\n" % [sh.line.name, sh.line.file, sh.line.row]
	t += "%s (infantry only): %.1f m by %.1f m, walks at x%.1f speed. It takes x%.1f arrow damage and x%.1f of a charge bonus (never\n" % [
		sh.wall.name,
		sh.wall.file,
		sh.wall.row,
		sh.wall.speed,
		sh.wall.ranged_in,
		sh.wall.charge_taken,
	]
	t += "less than x1). Arrows always count as front hits, so a wall always halves them; the charge protection is from the front only: a\n"
	t += "charge into the side or the back finds none. A routed unit leaves its shape until it rallies.\n"
	t += "%s: %.1f m between files, %.1f m between ranks. It takes x%.1f arrow damage and deals x%.1f melee damage." % [
		sh.loose.name,
		sh.loose.file,
		sh.loose.row,
		sh.loose.ranged_in,
		sh.loose.dmg_out,
	]
	var rv: Dictionary = GameData.RIVER
	t += "\n%s: %s\nIt is %d m wide, the bridge %d m, the ford %d m. A band held in the water stands on the nearest bank." % [
		rv.name.to_upper(),
		rv.desc,
		roundi(rv.width),
		roundi(rv.bridge_w),
		roundi(rv.ford_w),
	]
	return t


## The siege rules, from the numbers in GameData; the same for the side that attacks and the side that holds the town.
static func _siege_help() -> String:
	var gate: Dictionary = GameData.UNITS.gate
	var t := "SIEGE   Walls, the gate and buildings block everyone; the computer plays attackers or defenders alike.\n"
	var levels: Array[String] = [] # "30000 hit points at wall level 1", "60000 at level 2", ...
	var hp: Array = CampaignData.BUILDINGS.wall.gate_hp
	for n in range(1, hp.size()):
		levels.append(
			("%d hit points at wall level %d" if n == 1 else "%d at level %d") % [hp[n], n]
		)
	t += "The gate has %s (times the battle size) and breaks for good.\n" % ", ".join(levels)
	t += "Your own troops can pass your gate; the enemy must break it or open it from inside.\n"
	t += "Melee troops batter it, arrows do only %d %% damage and cavalry %d %%.\n" % [
		roundi(gate.ranged_in * 100.0),
		roundi(gate.cav_in * 100.0),
	]
	t += "%s: %s.\n" % [GameData.WALL_TOP.name, GameData.WALL_TOP.desc]
	t += "STAIR DOORS inside the wall: defending, right click or drag on the wall-top with troops selected and its ranged troops and\n"
	t += "infantry walk to the nearest door, climb for %d s and take the places nearest the point (the rest wait by the door). Selected\n" % roundi(GameData.STAIR_TIME)
	t += "wall troops given any other order come down by the nearest door. Nobody passes a door with a foe standing on it.\n"
	var climbers: Array[String] = []
	for g: String in GameData.CLIMB_GROUPS:
		climbers.append(GameData.GROUP_NAMES.get(g, "the hero").to_lower())
	t += "Ladders: the attacker's %s climb them, %d s up, %d at once, fight on the wall-top, then go down a stair door into the town.\n" % [
		" and ".join(climbers),
		roundi(GameData.CLIMB_TIME),
		GameData.LADDER_CLIMBERS,
	]
	t += "A charging one that cannot reach its foe goes to the nearer of the gate and a ladder with a free place; any one at a foot climbs.\n"
	t += "%d climbers in the town who stand at the inner gate for %d s with no defender there open it for good.\n" % [
		GameData.GATE_OPENERS,
		roundi(GameData.GATE_OPEN_TIME),
	]
	t += "Cavalry and ranged troops never climb. Infantry on a wall fights there within %d m and climbers in their last %d s up.\n" % [
		roundi(GameData.WALL_FIGHT_R),
		roundi(GameData.CLIMB_EXPOSED),
	]
	var arcs: Array[String] = []
	for k: String in GameData.UNITS:
		if GameData.UNITS[k].get("arc", false):
			arcs.append(GameData.UNITS[k].name + "s")
	t += "%s shoot over walls for %d %% damage; other shooters need a clear line (from or at the wall-top, towers always shoot).\n" % [
		" and ".join(arcs),
		roundi(GameData.ARC_DMG * 100.0),
	]
	var tower: Dictionary = GameData.UNITS.tower
	t += "Towers on the wall shoot the nearest enemy within %d m, %d damage every %s s; nobody can hit them.\n" % [
		tower.reach,
		tower.dmg,
		str(tower.attack_time),
	]
	t += "The city falls when attackers of one side alone stand in the yard before the keep for %d s, or when the defenders are all dead.\n" % GameData.KEEP_TAKE_TIME
	t += "A siege not decided after %d minutes ends with the defenders as winners.\n" % roundi(
		GameData.SIEGE_TIME_LIMIT / 60.0
	)
	return t


## Light text on the 3D view: the theme's body font, a dark outline to read over any ground.
func _label(parent: Node, size: int, outline := true) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", UiTheme.font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", UiTheme.TEXT)
	if outline:
		l.add_theme_color_override("font_outline_color", Color.BLACK)
		l.add_theme_constant_override("outline_size", 6)
	parent.add_child(l)
	return l


## The always-on order menu: dark iron plate with an iron frame, so the battlefield stays visible behind it.
func _panel(alpha := 0.78) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := UiTheme.box(Color(0.05, 0.05, 0.055, alpha), IRON, 3)
	sb.set_content_margin_all(12)
	p.add_theme_stylebox_override("panel", sb)
	return p


## A hidden full-screen centring container holding a parchment panel (UiTheme) with a VBox, which is its meta "box".
func _centred_panel() -> Control:
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.visible = false
	add_child(c)
	var p := PanelContainer.new()
	p.theme = _theme
	c.add_child(p)
	var v := VBoxContainer.new()
	p.add_child(v)
	c.set_meta("box", v)
	return c


func _build_help() -> void:
	_help = _centred_panel()
	var v: VBoxContainer = _help.get_meta("box")
	UiTheme.heading(v, "Paused")
	var page := UiTheme.label(v, "", FONT, UiTheme.INK_DIM)
	_help.set_meta("title", page)
	var body := UiTheme.label(v, "", FONT)
	_help.set_meta("body", body)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	v.add_child(row)
	_help_continue = UiTheme.button(row, "Continue", Vector2(320, 48))
	var leave := UiTheme.button(
		row,
		"Leave unfought" if Battle.in_campaign() else "Leave the battle",
		Vector2(340, 48),
	)
	_help_continue.pressed.connect(_battle.set_paused.bind(false))
	leave.pressed.connect(_battle.leave)


func _build_result() -> void:
	_result = _centred_panel()
	var v: VBoxContainer = _result.get_meta("box")
	_result_head = UiTheme.heading(v, "")
	_result_label = UiTheme.label(v, "", FONT + 2)
	_result_back = UiTheme.button(v, "Back", Vector2(0, 52))
	_result_back.pressed.connect(_battle.leave)
