class_name BattleHud
extends CanvasLayer
## Status line, order menu (bottom left), help and pause panel, result panel. Built in code, reads the Battle it is
## given; it never touches the sim. The always-on parts (status text, order menu) are light text on dark and have no
## focus and no mouse, so clicks reach the battlefield. The panels (pause, result, garrison) are UiTheme parchment in
## iron and take the focus while shown, so the D-pad, A and the mouse work: the pause panel has Continue and Leave
## buttons, the result panel a Back button, the garrison panel (show_deploy, right of the screen) its post buttons
## and a small plan of the town with each group's post marked. Also draws the selection box.

signal deploy_changed(group: String, post: String)
signal deploy_done

const FONT := 18 # body text, readable at 1280x800
const TITLE_FONT := 26
const GOLD := UiTheme.GOLD
const DIM := UiTheme.DIM
const IRON := Color("#55585c") # frame of the always-on order menu
const REFRESH := 0.25 # seconds between text updates
const ORDER_NAMES := ["Follow", "Hold", "Charge"] # indexed by BattleSim.Order
const DEPLOY_BUTTON := Vector2(92, 48)
const PLAN_SIZE := Vector2(440, 170) # the garrison panel's town plan

var _battle: Battle
var _status: Label
var _row_on := { } # group to whether its row is drawn gold
var _rows := { } # group (or "all") to Label
var _sel: Label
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
var _deploy_btns := { } # group to {post: Button}
var _deploy_start: Button
var _deploy_plan: DeployPlan
var _deploy_focus: Button # what gets the focus when the panel comes back after a pause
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
		var key := _hint(Controls.SELECT[i]) if i < Controls.SELECT.size() else "?"
		if g == "all":
			l.text = "%s [%s]  %s" % [">" if on else " ", key, GameData.GROUP_NAMES[g]]
		else:
			var n := sim.group_count(h, g)
			var o := sim.order_of(h, g) # -1: the group's units have different orders, or there are none
			l.text = "%s [%s]  %s  %d  -  %s" % [
				">" if on else " ",
				key,
				GameData.GROUP_NAMES[g],
				n,
				ORDER_NAMES[o] if o >= 0 else ("Mixed" if n > 0 else "-"),
			]
		if _row_on.get(g) != on: # recolour only when the selection changed
			_row_on[g] = on
			l.add_theme_color_override("font_color", GOLD if on else DIM)
	_sel.text = selection_text() if h >= 0 else ""
	_cmds.text = menu_commands() if h >= 0 else ""
	_menu.visible = h >= 0 and not _battle.paused and not _battle.deploying
	_cross.visible = _pad and h >= 0 and not _battle.paused
	if _deploy != null and _deploy.visible == _battle.paused: # hidden under the help, back after it
		_deploy.visible = not _battle.paused
		if _deploy.visible:
			_deploy_focus.grab_focus()


func status_text() -> String:
	return _status.text


## What the order menu shows now, for tests.
func menu_text() -> String:
	var t := ""
	for g: String in _rows:
		t += _rows[g].text + "\n"
	return t + _sel.text + _cmds.text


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


## The garrison panel of a siege's defender. `rows`: one per group, {group, name, count, posts (the buttons, in
## order), current}. Choosing a post emits deploy_changed; the last button emits deploy_done. The focus starts on
## the first row's current post.
func show_deploy(rows: Array[Dictionary]) -> void:
	hide_deploy()
	var p := PanelContainer.new()
	p.theme = _theme
	var v := VBoxContainer.new()
	p.add_child(v)
	UiTheme.heading(v, "Place your garrison")
	_deploy_plan = DeployPlan.new()
	_deploy_plan.sim = _battle.sim
	_deploy_plan.groups = rows.map(
		func(r: Dictionary) -> String:
			return r.group,
	)
	_deploy_plan.custom_minimum_size = PLAN_SIZE
	v.add_child(_deploy_plan)
	var grid := GridContainer.new()
	grid.columns = 2 + GameData.POSTS.size() # name, count, one column per post: a missing one leaves a gap
	v.add_child(grid)
	for r in rows:
		var name := UiTheme.label(grid, r.name)
		name.custom_minimum_size.x = 120
		var n := UiTheme.label(grid, str(r.count), UiTheme.FONT, UiTheme.INK_DIM)
		n.custom_minimum_size.x = 50
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var group := ButtonGroup.new()
		_deploy_btns[r.group] = { }
		for post: String in GameData.POSTS:
			if not post in r.posts:
				var gap := Control.new()
				gap.custom_minimum_size = DEPLOY_BUTTON
				grid.add_child(gap)
				continue
			var b := UiTheme.button(grid, post.capitalize(), DEPLOY_BUTTON)
			b.toggle_mode = true
			b.button_group = group
			b.button_pressed = post == r.current
			b.add_theme_color_override("font_pressed_color", UiTheme.GOLD)
			b.pressed.connect(_deploy_pressed.bind(b, r.group, post))
			_deploy_btns[r.group][post] = b
			if _deploy_focus == null and b.button_pressed:
				_deploy_focus = b
	_deploy_start = UiTheme.button(v, "Start the battle")
	if _deploy_focus == null:
		_deploy_focus = _deploy_start
	_deploy_start.pressed.connect(deploy_done.emit)
	add_child(p)
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_MINSIZE, 12)
	p.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_deploy = p
	_deploy_focus.grab_focus()


func hide_deploy() -> void:
	if _deploy != null:
		_deploy.queue_free()
		_deploy.get_parent().remove_child(_deploy) # gone at once: tests and the next show_deploy look again
	_deploy = null
	_deploy_plan = null
	_deploy_btns = { }
	_deploy_start = null
	_deploy_focus = null


func deploy_visible() -> bool:
	return _deploy != null and _deploy.visible


## The button for `post` on `group`'s row; null where the panel has none.
func deploy_button(group: String, post: String) -> Button:
	return _deploy_btns.get(group, { }).get(post)


func deploy_start_button() -> Button:
	return _deploy_start


func _deploy_pressed(b: Button, group: String, post: String) -> void:
	_deploy_focus = b
	deploy_changed.emit(group, post)
	_deploy_plan.queue_redraw() # the battle has moved the group by now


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
	var pick := (
		"%s pick a band, %s add, hold %s + move: box\n%s clear the selection"
		% [_hint(&"pick"), _hint(&"pick_add"), _hint(&"pick"), _hint(&"clear_pick")]
		if _pad
		else "Left click a band, Shift add, drag a box\nClick empty ground: clear"
	)
	return "\n%s\n\n%s  Hold position at %s\n%s  Follow me\n%s  Charge\n%s  Halt (hold where they stand)" % [
		pick,
		_hint(&"hold"),
		"the crosshair" if _pad else "the mouse pointer (or right click)",
		_hint(&"follow"),
		_hint(&"charge"),
		_hint(&"halt"),
	]


func status_text_now() -> String:
	var sim := _battle.sim
	var t := "t %s" % _clock(sim.time)
	for i in sim.sides.size():
		var n := 0
		for u in sim.units:
			if u.side == i and not u.dead and not u.structure:
				n += 1
		t += "    %s %d" % [_side_name(i), n]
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
		var cry := (
			"ready (%s)" % _hint(&"ability")
			if s.ability_wait <= 0.0
			else "%d s" % ceili(s.ability_wait)
		)
		t += "Captain %d/%d    War cry %s" % [ceili(maxf(s.hero.hp, 0.0)), int(s.hero.max_hp), cry]
	t += "    %s mode (%s: switch)" % [_battle.mode.capitalize(), _hint(&"mode")]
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
			"Gate broken"
			if sim.gate.dead
			else "Gate %d/%d" % [ceili(sim.gate.hp), int(sim.gate.max_hp)]
		)
	t += "    Time left %s" % clock_text(GameData.SIEGE_TIME_LIMIT - sim.time)
	if sim.keep_hold > 0.0:
		t += "    Keep: %s taking it %d/%d s" % [
			_side_name(_keep_holder(sim)),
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


func _side_name(i: int) -> String:
	var f: String = _battle.sim.sides[i].faction
	for j in _battle.sim.sides.size():
		if j != i and _battle.sim.sides[j].faction == f:
			return "%s %d" % [f.capitalize(), i + 1]
	return f.capitalize()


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


## The help in three pages, each short enough for the panel at 1280x800 with the 18 px font. Terrain rules come
## from GameData.TERRAIN, numbers from GameData: the text follows the rules.
static func help_pages() -> Array[String]:
	var c := "CONTROLS   keyboard and mouse  /  gamepad\n"
	c += "Captain mode: WASD / left stick moves the Captain, the camera follows.  Tab / right stick click: switch mode.\n"
	c += "Command mode: WASD or the mouse at the screen edge / left stick moves the camera.\n"
	c += "Camera: Q E or middle-mouse drag / right stick left-right turns, wheel / right stick up-down zooms.\n"
	c += "War cry: Space / A. Troops within %d m of the Captain attack twice as fast for %d s (ready again after %d s).\n" % [
		GameData.WAR_CRY_RADIUS,
		GameData.WAR_CRY_TIME,
		GameData.WAR_CRY_WAIT,
	]
	c += "Select group: 1 Infantry, 2 Ranged, 3 Cavalry, 4 All  /  D-pad left, up, right, down.\n"
	c += "Select troops: left click a band, Shift + click adds, left drag a box  /  X a band, Y adds, hold X and move the camera for a box.\n"
	c += "Click empty ground / B clears the selection. Orders go to the selection.\n"
	c += "Pause and this help: %s (B also closes it).   Leave the battle: the Leave button (Enter / A press it when focused).\n" % [
		UiTheme.hint(&"pause"),
	]
	c += "After the battle ends: Esc / B, or the Back button. Enter never goes back, it only presses the focused button.\n"
	c += "Help pages, while paused: Tab / RB next page, Shift + Tab / LB previous page."
	var o := "ORDERS to the selection (also listed bottom left):\n"
	o += "   F1 or right click: Hold position at the mouse pointer  /  R1: hold at the crosshair in the screen centre\n"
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
	o += "No bonus against infantry that stands still (braced), and none in forest or marsh. Pull back and charge again.\n"
	o += "DEFENDING A TOWN: first place the garrison (mouse, or D-pad and A): Walls (ranged only), Gate or Keep,\n"
	o += "then Start the battle. Troops on the Walls take no orders."
	var t := "TERRAIN   works the same for every side\n"
	for k: String in GameData.TERRAIN:
		t += "%s: %s\n" % [GameData.TERRAIN[k].name, GameData.TERRAIN[k].desc]
	t += _siege_help()
	return [c, o, t.strip_edges()]


## All the pages as one text.
static func help_text() -> String:
	return "\n".join(help_pages())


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
	t += "Your own troops can pass your gate; the enemy must break it.\n"
	t += "Melee troops batter it, arrows do only %d %% damage and cavalry %d %%.\n" % [
		roundi(gate.ranged_in * 100.0),
		roundi(gate.cav_in * 100.0),
	]
	t += "%s: %s.\n" % [GameData.WALL_TOP.name, GameData.WALL_TOP.desc]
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


## The key or the pad button of an action, whichever device was used last (`UiTheme.hint` has both, "key · pad").
func _hint(action: StringName) -> String:
	var parts := UiTheme.hint(action).split(" · ")
	return parts[1] if _pad and parts.size() > 1 else parts[0]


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
	_help_continue = UiTheme.action_button(row, "Continue", &"pause", Vector2(320, 48))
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
	_result_back = UiTheme.action_button(v, "Back", &"pause", Vector2(0, 52))
	_result_back.get_child(0).text = "Esc · B" # the Back button's own keys: Enter never goes back
	_result_back.pressed.connect(_battle.leave)


## The town as a small ink plan for the garrison panel: walls, gate, keep and buildings from the sim's blocks, and a
## badge (the group's first letter) at the post of each group, read live from the sim, so it follows every choice.
class DeployPlan:
	extends Control

	var sim: BattleSim
	var groups: Array = []


	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(UiTheme.INK, 0.07))
		draw_rect(Rect2(Vector2.ZERO, size), UiTheme.INK_DIM, false, 2.0)
		if sim == null or sim.blocks.is_empty():
			return
		var bounds: Rect2 = sim.blocks[0].rect
		for b: Dictionary in sim.blocks:
			bounds = bounds.merge(b.rect)
		bounds = bounds.grow(6.0)
		var k := minf((size.x - 12.0) / bounds.size.x, (size.y - 12.0) / bounds.size.y)
		var origin := size / 2.0 - bounds.get_center() * k
		for b: Dictionary in sim.blocks:
			var r := Rect2(origin + b.rect.position * k, b.rect.size * k)
			match b.piece:
				"wall", "tower":
					draw_rect(r, UiTheme.INK)
				"gate":
					draw_rect(r, UiTheme.WARN)
				"keep":
					draw_rect(r, Color(UiTheme.INK, 0.25))
					draw_rect(r, UiTheme.INK, false, 3.0)
				_:
					draw_rect(r, UiTheme.INK_DIM, false, 1.5)
		var used := { } # post to how many badges stand there already
		for g: String in groups:
			var post := sim.post_of(sim.defender, g)
			var at: Vector2 = sim.keep.pos
			if post == "walls" and not sim.wall_spots.is_empty():
				at = sim.wall_spots[0]
			elif post != "keep":
				at = sim.gate_inside(SideAI.GATE_INFANTRY)
			var n: int = used.get(post, 0)
			used[post] = n + 1
			var c: Vector2 = origin + at * k + Vector2(n * 28.0, 0.0)
			draw_circle(c, 13.0, UiTheme.BLOOD)
			draw_arc(c, 13.0, 0.0, TAU, 24, UiTheme.INK, 2.0)
			var letter: String = GameData.GROUP_NAMES[g].left(1)
			var f := UiTheme.font("bold")
			var w := f.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
			draw_string(
				f,
				c + Vector2(-w / 2.0, 6.0),
				letter,
				HORIZONTAL_ALIGNMENT_LEFT,
				-1,
				18,
				UiTheme.TEXT,
			)
