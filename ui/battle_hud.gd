class_name BattleHud
extends CanvasLayer
## Top bar (TopBar), command bar (bottom centre, CommandBar: control groups as unit cards, order plates), help and pause
## panel, result panel. Built in code, reads the Battle it is given; it never touches the sim. The top bar has no
## focus and no mouse; the command bar takes clicks only on its cards and plates, so the rest reach the battlefield.
## The panels (pause, result, garrison) are UiTheme parchment in iron and take the focus while shown, so the D-pad, A
## and the mouse work: the pause panel has Continue and Leave buttons, the result panel a Back button, the deployment
## panel (show_deploy, bottom centre, above the cards) its Start button.
## Also draws the selection box.

signal deploy_done

const FONT := 18 # body text, readable at 1280x800
const TITLE_FONT := 26
const GOLD := UiTheme.GOLD
const DIM := UiTheme.DIM
const RESULT_W := 840 # the result panel's card rows wrap at this width
const REFRESH := 0.25 # seconds between text updates (the command bar follows the Battle's slow tick: refresh_bar)
const CAPTAIN_W := 220.0 # the Captain card, bottom left
const CAPTAIN_H := 150.0
const MINIMAP_W := 200.0 # the battle minimap, bottom right
const MINIMAP_H := 200.0
const PICK := 44.0 # a button that selects one kind of troop, in the row over the minimap

## The command bar; the Battle connects its signals.
var bar: CommandBar

var _battle: Battle
var top_bar: TopBar
var _box: Panel
var _stats: UnitStats
var _pointed: PanelContainer # show_pointed
var _result_rows: VBoxContainer
var _result_side_cards: Array[Array] = []
var _captain: HeroCard # battle mode: the Captain card
var _picks: HBoxContainer # the buttons that select the army or one kind of troop (owner note 62)
var _captain_shown := false # show_captain runs once, at the first refresh
var _minimap: Minimap # the field: both sides' bands and the camera's view
var _deploy_up := 0.0 # how far the deployment panel is lifted over the bar
var _cross: Label
var _notice: Label # a few large words across the field that fade after some seconds: the Captain has fallen
var _fallen := false
var _theme: Theme
var _help: Control
var _help_page := 0
var _help_continue: Button
var _options: OptionsScreen # the Options screen over the pause panel, while it is open
var _leave_ask: ConfirmDialog # "Leave the battle?" over the pause panel
var _result: Control
var _result_head: Label
var _result_label: Label
var _result_back: Button
var end_banner: EndBanner # over the field before the result panel shows (note 31); freed when it has gone
var _deploy: Control
var _deploy_start: Button
var _deploy_hint: Label
var _pad := false
var _minimap_ground_set := false
var _minimap_cam := Transform3D()
var _since := REFRESH


func setup(battle: Battle) -> void:
	_battle = battle
	_theme = UiTheme.make()
	var colours: Array[Color] = []
	for i in battle.sim.sides.size():
		colours.append(battle.view.side_colour(i))
	top_bar = TopBar.new(colours)
	add_child(top_bar)
	top_bar.pause_requested.connect(func() -> void: _battle.set_tactical(true))
	top_bar.play_requested.connect(func() -> void: _battle.set_speed(1.0))
	top_bar.fast_requested.connect(func() -> void: _battle.set_speed(2.0))
	bar = CommandBar.new()
	bar.theme = _theme
	if battle.human >= 0:
		bar.colour = battle.view.side_colour(battle.human)
	add_child(bar)
	bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bar.offset_bottom = -CommandBar.MARGIN
	# the Captain card keeps the left end and the minimap the right end of the bottom edge
	bar.reserved_left = CAPTAIN_W + 8.0
	bar.reserved_right = MINIMAP_W + 8.0
	_captain = HeroCard.new()
	_captain.custom_minimum_size = Vector2(CAPTAIN_W, CAPTAIN_H)
	_captain.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_captain.offset_bottom = -CommandBar.MARGIN
	_captain.offset_left = CommandBar.MARGIN
	_captain.offset_right = CommandBar.MARGIN + CAPTAIN_W
	_captain.offset_top = -CommandBar.MARGIN - CAPTAIN_H
	_captain.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_captain.auto_pressed.connect(func() -> void: _battle.run_order(&"hero_auto"))
	_captain.face_pressed.connect(func(add: bool) -> void: _battle.select_captain(add))
	_captain.ability_pressed.connect(func(i: int) -> void: _battle.run_order([&"ability", &"ability_2"][i]))
	add_child(_captain)
	_minimap = Minimap.new()
	_minimap.custom_minimum_size = Vector2(MINIMAP_W, MINIMAP_H)
	_minimap.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_minimap.offset_bottom = -CommandBar.MARGIN
	_minimap.offset_right = -CommandBar.MARGIN
	_minimap.offset_left = -CommandBar.MARGIN - MINIMAP_W
	_minimap.offset_top = -CommandBar.MARGIN - MINIMAP_H
	_minimap.jump.connect(func(p: Vector2) -> void: _battle.camera.focus = p)
	add_child(_minimap)
	_picks = HBoxContainer.new()
	_picks.theme = _theme
	_picks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picks.add_theme_constant_override("separation", 4)
	_picks.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_picks.offset_right = -CommandBar.MARGIN
	_picks.offset_bottom = -CommandBar.MARGIN - MINIMAP_H - 6.0
	_picks.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_picks.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(_picks)
	for c: String in ["all"] + GameData.CLASSES.keys():
		var p := CommandBar.Plate.new("banner" if c == "all" else GameData.CLASSES[c].icon)
		p.custom_minimum_size = Vector2.ONE * PICK
		p.paper = true
		var what: String = "the whole army" if c == "all" else "all " + GameData.CLASSES[c].name.to_lower()
		p.tooltip_text = "Select %s (%s), with Shift add them" % [what, UiTheme.key_name(Controls.pick_action(c))]
		p.pressed.connect(func() -> void: _battle.pick_kind(c, Input.is_key_pressed(KEY_SHIFT)))
		p.set_meta(&"class", c)
		_picks.add_child(p)
	_stats = UnitStats.new()
	add_child(_stats)
	_pointed = UnitCard.name_plate()
	_pointed.visible = false
	add_child(_pointed)
	_box = Panel.new()
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.visible = false
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(GOLD, 0.12)
	sb.border_color = GOLD
	sb.set_border_width_all(2)
	_box.add_theme_stylebox_override("panel", sb)
	add_child(_box)
	_notice = _label(self, 44)
	_notice.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_notice.offset_top = 130.0
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_notice.visible = false
	_cross = _label(self, 32)
	_cross.text = "+"
	_cross.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT) # the "+" centred on the screen, not its corner
	_cross.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cross.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cross.visible = false
	_build_help()
	show_help_page(0)
	_build_result()
	refresh()


## Call every frame; texts are rebuilt a few times a second.
func refresh(dt := 0.0) -> void:
	_since += dt
	if _pointed.visible:
		_place_pointed(_battle._pointer) # each frame, or it lags behind the mouse
	if _battle.camera != null and _battle.camera.camera.global_transform != _minimap_cam:
		_minimap_cam = _battle.camera.camera.global_transform # the view box follows the camera every frame (PLAY-15)
		_minimap.set_view(_battle.camera.view_corners())
	if _since < REFRESH:
		return
	_since = 0.0
	top_bar.update(top_info())
	var h := _battle.human
	if h >= 0 and not _fallen and _battle.sim.sides[h].hero != null and _battle.sim.sides[h].hero.dead:
		_fallen = true
		_notice.text = "Your %s has fallen" % GameData.UNITS[_battle.sim.sides[h].hero.key].name
		_notice.visible = true
		var fade := create_tween()
		fade.tween_property(_notice, "modulate:a", 0.0, 1.5).set_delay(5.0)
		fade.tween_callback(_notice.hide)
	bar.visible = h >= 0 and not _battle.paused and not _battle.over
	_minimap.visible = bar.visible
	_picks.visible = bar.visible
	_captain.visible = bar.visible and _captain.has_captain()
	_cross.visible = _pad and h >= 0 and not _battle.paused and not _battle.over
	if _deploy != null and _deploy.visible == _battle.paused: # hidden under the help, back after it
		_deploy.visible = not _battle.paused
		if _deploy.visible:
			_deploy_start.grab_focus()


## The command bar's cards and plates from the battle now; the Battle calls it on its slow tick and after each
## selection or order, so a press shows at once.
func refresh_bar() -> void:
	var h := _battle.human
	if h < 0:
		return
	bar.refresh(cards(), waiting_cards(), _battle.deploying)
	_place_deploy()
	if not _captain_shown:
		_captain_shown = true
		_captain.show_captain(_battle, h)
	_captain.refresh_captain()
	for p in _picks.get_children(): # a button for every kind of troop that still stands
		p.visible = not _battle.sim.group_ids(h, p.get_meta(&"class"), true).is_empty()
	_refresh_minimap()
	var s := _battle.sim.sides[h]
	bar.set_orders(
		not _battle.selection.is_empty(),
		_holds_selected() or _battle.deploying, # placing: a shape halts them there, and with nothing selected shapes the whole army
		-1.0 if s.hero == null or s.hero.dead else _battle.sim.ability_wait(h, 0),
		_battle.deploying, # in deployment the cards select and the formations work, the other orders wait for Start
		_ability(h, 0),
		-1.0 if s.hero == null or s.hero.dead else _battle.sim.ability_wait(h, 1),
		_ability(h, 1),
	)
	bar.set_blades(_battle.blades_of(_battle.selection))


## Ability `k` of side `h`'s Captain (a GameData.ABILITIES block; empty with no Captain or no such ability). The side's
## `abilities` list holds the type's own and its skill-granted ones (`Campaign._hero_abilities`); with none the type's own
## list is used, the same rule as BattleSim.use_ability.
func _ability(h: int, k := 0) -> Dictionary:
	var hero := _battle.sim.sides[h].hero
	if hero == null:
		return { }
	var keys: Array = (
		_battle.sim.sides[h].abilities
		if not _battle.sim.sides[h].abilities.is_empty()
		else GameData.UNITS[hero.key].get("abilities", [])
	)
	if k < 0 or k >= keys.size():
		return { }
	return GameData.ABILITIES[keys[k]]


## One dict per regiment of the person's side: {band, key, icon, men, full, morale, state, selected, name, group}, in
## army order; group 0 = none, else the saved control group slot (1..9) the regiment belongs to. A regiment is a band of
## the person's side with a living man: men = its living, full = the men it started with, morale = its share of its top
## morale, state 0 steady / 1 wavering / 2 routing (BattleSim.Morale), selected = all its living men are.
func cards() -> Array[Dictionary]:
	var sim := _battle.sim
	var h := _battle.human
	var out: Array[Dictionary] = []
	if h < 0:
		return out
	var picked := { }
	for id in _battle.selection:
		picked[id] = true
	var bands := { } # band id to {key, cls, men, sel}
	for u in sim.units:
		if u.side == h and u.band >= 0 and not u.dead:
			var d: Dictionary = bands.get(u.band, { key = u.key, cls = u.cls, men = 0, sel = 0, hp = 0.0, max_hp = 0.0, fx = { } })
			d.men += 1
			d.hp += u.hp
			d.max_hp += u.max_hp
			for k: String in u.fx:
				d.fx[k] = d.fx.get(k, 0) + 1
			d.sel += 1 if picked.has(u.id) else 0
			bands[u.band] = d
	var band_group := { } # band id to the saved control group slot it belongs to, 0 = none; the highest slot wins
	for slot in range(1, Controls.GROUP_SLOTS + 1):
		var g: Variant = _battle.group_slots.get(slot)
		if g is Array:
			for id: int in g:
				var u: SimUnit = sim.units[id]
				if not u.dead and u.band >= 0:
					band_group[u.band] = slot
		elif g is String and g != "all": # a class slot: every regiment of that class
			for b: int in bands:
				if bands[b].cls == g:
					band_group[b] = slot
	for b: int in sim.sides[h].bands: # a regiment with nobody left keeps its place, so the cards beside it never move under the pointer
		var bd: Dictionary = sim.sides[h].bands[b]
		if not bands.has(b) and not bd.men.is_empty() and not GameData.UNITS[bd.key].get("summoned", false): # called troops come and go
			bands[b] = { key = bd.key, cls = GameData.UNITS[bd.key].cls, men = 0, sel = 0, hp = 0.0, max_hp = 0.0, fx = { } }
	var ids: Array = bands.keys()
	ids.sort()
	for b: int in ids:
		var d: Dictionary = bands[b]
		var bd: Dictionary = sim.sides[h].bands[b]
		var st: int = sim.band_state(h, b)
		var info: Dictionary = _battle.band_info.get(h * BattleSim.BAND_KEY + b, { })
		out.append(
			{
				band = b,
				key = d.key,
				icon = d.key,
				men = d.men,
				hp = d.hp,
				max_hp = d.max_hp,
				fx = d.fx,
				full = maxi(bd.men0, d.men),
				morale = bd.morale / bd.max_morale if bd.max_morale > 0.0 else 1.0,
				state = 0 if st == BattleSim.Morale.STEADY else (1 if st == BattleSim.Morale.WAVERING else 2),
				spell_sum = _battle.spell_sums.get(h * BattleSim.BAND_KEY + b, []),
				marks = _order_marks(bd) if d.men > 0 else [] as Array[String],
				doing = info.get("doing", ""),
				edge = info.get("edge", 0),
				selected = d.sel > 0 and d.sel == d.men,
				name = GameData.UNITS[d.key].name,
				group = band_group.get(b, 0),
			}
		)
	return out


## PLAY-18: the little pictures on a regiment card that say what it was told: its order, its formation if not the line, and
## a run on the march (hold with run on, the way a double right click sends it).
func _order_marks(bd: Dictionary) -> Array[String]:
	var hero: SimUnit = _battle.sim.sides[_battle.human].hero
	var led := hero != null and not hero.dead # with nobody to follow a regiment holds
	var out: Array[String] = ["charge" if bd.order == BattleSim.Order.CHARGE else ("follow" if bd.order == BattleSim.Order.FOLLOW and led else "hold")]
	if bd.shape != "line":
		out.append("shape_" + bd.shape)
	if bd.run and bd.order == BattleSim.Order.HOLD:
		out.append("march")
	if bd.men.any(func(u: SimUnit) -> bool: return not u.bow.is_empty()): # shooters told to use their blades
		out.append("sword")
	return out


## The person's waiting regiments for the bar, in the order they enter: [{icon, men, full, name}].
func waiting_cards() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _battle.human >= 0:
		for w in _battle.sim.waiting(_battle.human):
			out.append({ icon = w.key, men = w.men, full = w.men, name = GameData.UNITS[w.key].name })
	return out


## True when the selection has a living, unrouted unit whose band holds: the formation plates need one.
func _holds_selected() -> bool:
	var sim := _battle.sim
	for id in _battle.selection:
		var u := sim.units[id]
		if not u.dead and not u.routed and u.band != -1:
			if sim.sides[u.side].bands[u.band].order == BattleSim.Order.HOLD:
				return true
	return false


func status_text() -> String:
	return top_bar.text()


## Shows the Space stat cards: the troop card of type `troop` (empty: none) of side `side` with `picked` of its men
## selected (-1: alive / start), and the Captain's card of side `captain_side` (-1: none; none either when he is dead).
## With neither it hides.
func show_stats(troop: String, side: int, picked: int, captain_side: int, hp := -1.0) -> void:
	_stats.offset_bottom = -(bar_height() + 8.0) # clear of the bar, whatever the army made it
	_stats.show_cards(troop, side, picked, captain_side, _battle.sim, _battle.view.side_colour(side if troop != "" else captain_side), hp)


## The name panel beside the pointer at screen point `at`: the troop of the regiment with band_key `key` and its men left
## (-1: none). A strange foe's flag and shape say little by themselves.
func show_pointed(key: int, at: Vector2) -> void:
	var info: Dictionary = _battle.band_info.get(key, { })
	_pointed.visible = not info.is_empty()
	if info.is_empty():
		return
	UnitCard.write_plate(_pointed, "%s: %d men" % [GameData.UNITS[info.troop].name, info.count], [[["shape_line", "%d men" % info.count, UiTheme.INK]], CommandBar.class_row(info.troop)])
	_place_pointed(at)


func _place_pointed(at: Vector2) -> void:
	var room := get_viewport().get_visible_rect().size - _pointed.size - Vector2(4, 4)
	_pointed.position = (at + Vector2(28, 20)).clamp(Vector2(4, 4), room.max(Vector2(4, 4)))


func hide_stats() -> void:
	_stats.hide_cards()


func stats_visible() -> bool:
	return _stats.visible


func stats_keys() -> Array[String]:
	return _stats.keys()


func stats_panel() -> UnitStats:
	return _stats


## The selection box on screen, in viewport pixels.
func show_box(rect: Rect2) -> void:
	_box.position = rect.position
	_box.size = rect.size
	_box.visible = true


func hide_box() -> void:
	_box.visible = false


func box_visible() -> bool:
	return _box.visible


## How tall the command bar stands now: the cards' deck (as high as the army needs), the plates and the gaps.
func bar_height() -> float:
	return bar.deck_height() + CommandBar.MARGIN


## Both sides' bands as minimap marks and the camera's view polygon; redrawn on the Battle's slow tick.
func _refresh_minimap() -> void:
	var sim := _battle.sim
	if not _minimap_ground_set: # terrain, river and walls do not change: baked once (PLAY-15)
		_minimap_ground_set = true
		_minimap.set_ground(_minimap_ground(sim))
	_minimap.set_world(sim.arena)
	var acc := { } # band key to {sum of positions, n, side}
	for u in sim.units:
		if u.band < 0 or u.dead:
			continue
		var k := BattleSim.band_key(u)
		if not acc.has(k):
			acc[k] = { sum = Vector2.ZERO, n = 0, side = u.side, routed = sim.band_state(u.side, u.band) >= BattleSim.Morale.ROUTING }
		var a: Dictionary = acc[k]
		a.sum += u.pos
		a.n += 1
	var marks: Array[Dictionary] = []
	for k in acc:
		var a: Dictionary = acc[k]
		var col: Color = _battle.view.side_colour(a.side)
		if a.routed: # a broken regiment shows red and flashes
			col = col.lerp(Color(0.9, 0.12, 0.1), 0.75)
		marks.append({ pos = a.sum / a.n, colour = col, size = 4.0, pulse = a.routed })
	if sim.kind == "siege" and not sim.keep.is_empty():
		marks.append({ pos = sim.keep.pos, colour = _battle.view.side_colour(sim.keep_by if sim.keep_hold > 0.0 else sim.defender), flag = true, pulse = sim.keep_hold > 0.0 or sim.keep_contested })
	_minimap.set_marks(marks)
	_minimap.set_view(_battle.camera.view_corners())


const MINIMAP_CELL := 2.0 # metres per pixel of the minimap's ground picture
const MINIMAP_GROUND := {
	"": Color("#8a8466"),
	"hill": Color("#b0a070"),
	"forest": Color("#4f6040"),
	"marsh": Color("#4a6a66"),
	"river": Color("#4f7a90"),
	"wall": Color("#2c2a28"),
}


## The field as a small picture: ground, hills, forests, marshes, the river and the town's walls and buildings.
func _minimap_ground(sim: BattleSim) -> Image:
	var w := maxi(int(sim.arena.size.x / MINIMAP_CELL), 1)
	var h := maxi(int(sim.arena.size.y / MINIMAP_CELL), 1)
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(MINIMAP_GROUND[""])
	for y in h:
		for x in w:
			var p := sim.arena.position + (Vector2(x, y) + Vector2(0.5, 0.5)) * MINIMAP_CELL
			var kind := sim.terrain_at(p)
			if kind != "":
				img.set_pixel(x, y, MINIMAP_GROUND[kind] if MINIMAP_GROUND.has(kind) else MINIMAP_GROUND[""])
	for b: Dictionary in sim.blocks:
		var r: Rect2 = b.rect
		var col: Color = MINIMAP_GROUND["river" if b.piece == "river" else "wall"]
		var x0 := clampi(int((r.position.x - sim.arena.position.x) / MINIMAP_CELL), 0, w - 1)
		var x1 := clampi(ceili((r.end.x - sim.arena.position.x) / MINIMAP_CELL), 0, w)
		var y0 := clampi(int((r.position.y - sim.arena.position.y) / MINIMAP_CELL), 0, h - 1)
		var y1 := clampi(ceili((r.end.y - sim.arena.position.y) / MINIMAP_CELL), 0, h)
		for y in range(y0, y1):
			for x in range(x0, x1):
				img.set_pixel(x, y, col)
	return img


## Lifts the deployment panel over the command bar as it is now: its deck of cards is as tall as the army needs.
func _place_deploy() -> void:
	_stats.offset_bottom = -(bar_height() + 8.0)
	if _deploy == null:
		return
	var up := bar_height()
	if not is_equal_approx(up, _deploy_up):
		_deploy.offset_top += _deploy_up - up
		_deploy.offset_bottom += _deploy_up - up
		_deploy_up = up


## The deployment panel of a person's army: a title and a Start button (it emits deploy_done), which takes the focus.
func show_deploy() -> void:
	hide_deploy()
	var p := PanelContainer.new()
	p.theme = _theme
	var v := VBoxContainer.new()
	p.add_child(v)
	_deploy_hint = UiTheme.label(v, "Drag to place a group; start when ready", FONT, UiTheme.INK)
	_deploy_start = UiTheme.button(v, "Start the battle") # not "Start": that is the pad button's name
	_deploy_start.pressed.connect(deploy_done.emit)
	add_child(p)
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 12)
	# above the command bar's cards (they select in deployment too) and its formation plates (they work there too)
	_deploy_up = 0.0
	_deploy = p
	_place_deploy()
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_deploy_start.grab_focus()
	call_deferred("_deploy_tip") # a frame later: the button has no place before the panel has been laid out


func _deploy_tip() -> void:
	if is_instance_valid(_deploy_start) and _deploy_start.is_inside_tree():
		Tips.show(self, "deploy", _deploy.get_global_rect()) # above the whole panel, not over its hint line


func hide_deploy() -> void:
	if _deploy != null:
		_deploy.queue_free()
		_deploy.get_parent().remove_child(_deploy) # gone at once: tests and the next show_deploy look again
	_deploy = null
	_deploy_start = null
	_deploy_hint = null


## The first group is placed: the hint line has done its job (the Start button stays).
func deploy_placed() -> void:
	if _deploy_hint != null and _deploy_hint.visible:
		_deploy_hint.visible = false
		_deploy.offset_top = _deploy.offset_bottom # as low as its words need: no empty strip where the hint was


func deploy_hint_visible() -> bool:
	return _deploy_hint != null and _deploy_hint.visible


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
	var tip := get_node_or_null("Tip") as Control
	if tip != null: # not over the help; back after it
		tip.visible = not on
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
	var tables := help_tables()
	var buttons: Array[Node] = _help.get_meta("tabs").find_children("*", "Button", false, false)
	for b in buttons.size():
		buttons[b].set_pressed_no_signal(b == _help_page)
	_help.get_meta("title").text = buttons[_help_page].tooltip_text
	var tiles: Array[Array] = [] # [icon, short name, chips, the text it shows when pointed at]
	if _help_page < tables.size():
		var t := tables[_help_page]
		for r: Array in t.rows:
			tiles.append([r[3], r[4], r[5], "%s: %s" % [r[0], r[1]]])
		tiles.append(["trinket", "More", [], str(t.note).replace("\n", " ")])
	else:
		for r in rule_tiles(pages[_help_page], RULE_ICONS[_help_page - tables.size()]):
			tiles.append([r[0], r[1], [], r[2]])
	_fill_tiles(tiles)


## A rules page cut into its rules: [icon, name, text] for each line that starts with a name ("FACING: ...", "Hill: ..."),
## the lines after it included. A troop or a terrain has its own icon, a rule word one from RULE_WORDS, else `icon`.
static func rule_tiles(page: String, icon: String) -> Array[Array]:
	var head := RegEx.create_from_string("^([A-Z][A-Za-z' \\-]{2,28}?)( \\([^)]*\\))?(:| {3})\\s*(.*)$")
	var out: Array[Array] = []
	var lines := page.split("\n")
	for i in lines.size():
		var m := head.search(lines[i])
		if i == 0 and m != null: # the page's own title, which its tab shows: only what follows it counts
			var rest := m.get_string(4)
			m = head.search(rest)
			if m == null:
				if rest.length() > 40:
					out.append([icon, "In short", rest])
				continue
		if m != null:
			var title := m.get_string(1)
			if title == title.to_upper():
				title = title[0] + title.substr(1).to_lower()
			out.append([_rule_icon(title, icon), title, (m.get_string(2) + " " + m.get_string(4)).strip_edges()])
		elif i > 0 and out.is_empty():
			out.append([icon, "In short", lines[i]])
		elif not out.is_empty():
			out[-1][2] += " " + lines[i].strip_edges()
	return out


static func _page_title(page: String) -> String:
	var line := page.get_slice("\n", 0).get_slice("   ", 0)
	return line[0] + line.substr(1).to_lower()


static func _rule_icon(title: String, icon: String) -> String:
	for u: Dictionary in GameData.UNITS.values():
		if u.name == title and u.has("icon"):
			return u.icon
	for word: String in RULE_WORDS:
		if title.to_lower().contains(word):
			return RULE_WORDS[word]
	return icon


const TILES_OF_THREE := 18


## The page's tiles, three a row (four on a page of over TILES_OF_THREE, which would push the strip out of sight), and under them the strip that tells about the one under the mouse. The strip is as
## high as the page's longest text, so nothing moves while the mouse goes over the tiles.
func _fill_tiles(tiles: Array[Array]) -> void:
	var table: VBoxContainer = _help.get_meta("table")
	for ch in table.get_children():
		table.remove_child(ch)
		ch.queue_free()
	var grid := GridContainer.new()
	grid.columns = 3 if tiles.size() <= TILES_OF_THREE else 4
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 8)
	table.add_child(grid)
	var about: Label = _help.get_meta("about")
	about.text = ABOUT
	var tall := 0.0
	for r in tiles:
		var tile := _help_tile(r, about)
		tile.custom_minimum_size.x = (HELP_WIDTH - 12.0 * (grid.columns - 1)) / grid.columns
		grid.add_child(tile)
		tall = maxf(tall, about.get_theme_font(&"font").get_multiline_string_size(r[3], HORIZONTAL_ALIGNMENT_LEFT, HELP_WIDTH - 10.0, FONT).y)
	about.custom_minimum_size = Vector2(HELP_WIDTH, tall * 1.12 + 8.0)


## One tile: its icon, a short name, and for a control the keys and mouse buttons as pictures.
func _help_tile(r: Array, about: Label) -> Control:
	var tile := PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Color(UiTheme.INK, 0.07)
	box.set_corner_radius_all(6)
	box.set_content_margin_all(6)
	tile.add_theme_stylebox_override("panel", box)
	tile.custom_minimum_size = Vector2(0, 50) # its width is the grid's
	tile.mouse_entered.connect(
		func() -> void:
			box.bg_color = Color(UiTheme.BLOOD, 0.18)
			about.text = r[3]
	)
	tile.mouse_exited.connect(func() -> void: box.bg_color = Color(UiTheme.INK, 0.07))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(row)
	var icon := UnitStats.Icon.new(r[0], UiTheme.INK, 36.0)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var l := UiTheme.label(row, r[1], FONT, UiTheme.INK)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for c: String in r[2]:
		row.add_child(InputChip.new(c))
	return tile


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
	_result_head.text = head
	_result_label.text = t
	if not Battle.in_campaign(): # the campaign's own panel comes next, with the regiments, the plunder and the experience
		_fill_result_cards(r)
	_result_back.text = "Back to the campaign" if Battle.in_campaign() else "Back to the menu"
	_result.visible = true
	_result.modulate.a = 1.0
	_result_back.grab_focus() # Enter / A press it; the battle's own lock ignores a stray press at first
	if h >= 0 and r.winner >= 0: # a draw and a watched battle have no side to unroll a standard for
		_unroll_banner(r.winner == h)


## The side's standard first, then the panel: it is there already (result_visible), only not seen or pressed yet.
func _unroll_banner(won: bool) -> void:
	Tips.clear(self) # a first-time tip would lie over the standard and the losses; it shows again another time
	_result.modulate.a = 0.0
	var h := _battle.human
	end_banner = EndBanner.new(_battle.sim.sides[h].faction, _battle.view.side_colour(h), won)
	end_banner.done.connect(
		func() -> void:
			_result.modulate.a = 1.0
			_result_back.grab_focus(),
	)
	add_child(end_banner)


## Per side a name and one row of unit cards, one card per troop type that fought (its icon, the survivors, and "-n" for
## the ones lost; a fled or routed man survives, as in the result), in the order of GameData.UNITS.
func _fill_result_cards(r: BattleResult) -> void:
	for c in _result_rows.get_children():
		_result_rows.remove_child(c)
		c.queue_free()
	_result_side_cards.clear()
	var kinds := 0 # a side with many troop types gets the small cards, so the panel stays on a 1280 x 800 screen
	for i in r.survivors.size():
		kinds = maxi(kinds, GameData.UNITS.keys().filter(func(k: String) -> bool: return r.survivors[i].get(k, 0) + (r.losses[i].get(k, 0) if i < r.losses.size() else 0) > 0).size())
	var crowded := kinds > 9
	for i in r.survivors.size():
		UiTheme.label(_result_rows, _faction_name(i), FONT)
		var flow := HFlowContainer.new()
		flow.custom_minimum_size.x = RESULT_W
		flow.add_theme_constant_override("h_separation", 6)
		flow.add_theme_constant_override("v_separation", 6)
		_result_rows.add_child(flow)
		var cards: Array[UnitCard] = []
		for k: String in GameData.UNITS:
			var alive: int = r.survivors[i].get(k, 0)
			var lost: int = r.losses[i].get(k, 0) if i < r.losses.size() else 0
			if alive + lost == 0:
				continue
			var c := UnitCard.new()
			c.compact = crowded
			c.hover_light = false
			c.mouse_filter = Control.MOUSE_FILTER_IGNORE
			c.set_troop(k, alive, float(alive) / (alive + lost), 0, _battle.view.side_colour(i))
			c.set_loss(lost)
			c.tooltip_text = "%s: %d left, %d lost" % [GameData.UNITS[k].name, alive, lost]
			flow.add_child(c)
			cards.append(c)
		_result_side_cards.append(cards)


## The unit cards of side `side` in the result panel, for tests.
func result_cards(side: int) -> Array[UnitCard]:
	return _result_side_cards[side]


## What the result panel says now, for tests.
func result_text() -> String:
	return "%s\n%s\n%s" % [_result_head.text, _result_label.text, _result_back.text]


## What the top bar shows now, for TopBar.update (see there for the keys).
func top_info() -> Dictionary:
	var sim := _battle.sim
	var names: Array[String] = []
	var counts: Array[int] = []
	for i in sim.sides.size():
		names.append(_faction_name(i))
		counts.append(0)
	for u in sim.units:
		if not u.dead and not u.structure:
			counts[u.side] += 1
	var d := {
		names = names, counts = counts, time = "t %s" % _clock(sim.time), captain = "", cry = -1.0,
		selected = _battle.selection.size(), mode = "", fps = Engine.get_frames_per_second(), siege = siege_text(),
		weather = "", weather_desc = "",
	}
	if sim.weather_key != "clear": # the weather's name and, as its tooltip, what it does
		d.weather = sim.weather.name
		d.weather_desc = "%s: %s" % [sim.weather.name, sim.weather.desc]
	var h := _battle.human
	if h < 0:
		d.mode = "Watching"
		return d
	var s := sim.sides[h]
	if s.hero == null:
		d.captain = "No hero"
	elif s.hero.dead:
		d.captain = "%s fallen" % GameData.UNITS[s.hero.key].name
	else:
		d.captain = "%s %d/%d" % [GameData.UNITS[s.hero.key].name, ceili(maxf(s.hero.hp, 0.0)), ceili(s.hero.max_hp)]
		d.cry = maxf(_battle.sim.ability_wait(h, 0), 0.0)
		d.ability = _ability(h)
	d.mode = "%s mode" % _battle.mode.capitalize()
	if _battle.paused:
		d.mode += "    PAUSED"
	return d


func _gate_text(sim: BattleSim, k: int, whole: String) -> String:
	if not sim.gates[k].dead:
		return whole
	return "open" if sim.gate_opened[k] == 1 else "broken"


## The siege line, "" in a field battle: the gate's strength, the time left and the keep clock
## while it runs.
func siege_text() -> String:
	var sim := _battle.sim
	if sim.kind != "siege":
		return ""
	var t := "Open town"
	if sim.gates.size() == 1:
		t = "Gate " + _gate_text(sim, 0, "%d/%d" % [ceili(sim.gate.hp / GameData.GATE_HP_SCALE), int(sim.gate.max_hp / GameData.GATE_HP_SCALE)]) # campaign units, as the help and the town
	elif not sim.gates.is_empty():
		var each: Array[String] = []
		for k in sim.gates.size():
			var side := CityLayouts.SIDE_NAMES[CityLayouts.side_at(sim.inner, sim.gates[k].pos)]
			each.append(side + " " + _gate_text(sim, k, "%d %%" % ceili(100.0 * sim.gates[k].hp / sim.gates[k].max_hp)))
		t = "Gates: " + ", ".join(each)
	t += "    Time left %s" % clock_text(GameData.SIEGE_TIME_LIMIT - sim.time)
	if sim.keep_hold > 0.0:
		t += "    Main square: %s taking it %d/%d s" % [
			_faction_name(sim.keep_by),
			floori(sim.keep_hold),
			int(GameData.KEEP_TAKE_TIME),
		]
	return t


## Seconds as m:ss, rounded up, never below 0:00.
static func clock_text(seconds: float) -> String:
	var n := ceili(maxf(seconds, 0.0))
	return "%d:%02d" % [n / 60, n % 60]


## The side's own name if it has one, else the faction's as the person knows it (GameData.FACTIONS name); "<name> 1" / "<name> 2" when two sides share one.
func _faction_name(i: int) -> String:
	if _battle.sim.sides[i].title != "": # the campaign's own name for the side (a rival, an unclaimed city)
		return _battle.sim.sides[i].title
	var f: String = _battle.sim.sides[i].faction
	var n: String = GameData.FACTIONS[f].name if GameData.FACTIONS.has(f) else f.capitalize()
	for j in _battle.sim.sides.size():
		if j != i and _battle.sim.sides[j].faction == f:
			return "%s %d" % [n, i + 1]
	return n


func _clock(seconds: float) -> String:
	return "%d:%02d" % [floori(seconds / 60.0), int(seconds) % 60]


## What the war-cry key (k = 0) or the second-ability key (k = 1) does: the name of every Captain's k-th ability, once each.
static func _ability_names(k: int) -> String:
	var names: Array[String] = []
	for u: String in GameData.UNITS:
		if GameData.UNITS[u].cls == "hero":
			var list := GameData.abilities_of(u)
			if list.size() > k and not names.has(list[k].name):
				names.append(list[k].name)
	if names.is_empty():
		return "Second ability (a Captain's skill grants it)" if k > 0 else "Ability"
	return " / ".join(names)


## The help pages: the controls as tables (action | keys, mouse, pad), one page each for Camera, Select, Orders,
## Formations and the Captain, then the rules as text pages. Every page fits the panel at 1280x800 with the 18 px font.
## Keys come from the InputMap, numbers and terrain rules from GameData: the text follows the rules.
static func help_pages() -> Array[String]:
	var pages: Array[String] = []
	for t in help_tables():
		var s: String = t.title.to_upper() + "\n"
		for r: Array in t.rows:
			s += "%s: %s\n" % [r[0], r[1]]
		pages.append((s + t.note).strip_edges())
	pages.append_array(
		[
			_counters_help(),
			_mages_help(),
			_spells_help(),
			_traits_help().strip_edges(),
			_terrain_help(),
			_regiments_help(),
			_field_help(),
			_field_help2(),
			_siege_help().strip_edges(),
			_siege_help2().strip_edges(),
		]
	)
	return pages


const RULE_ICONS: Array[String] = ["sword", "candle", "flame", "shield", "forest", "banner", "plain", "hills", "town", "ladder"] # the rule pages' tabs, in help_pages' order
const RULE_WORDS := { # a word in a rule's name to its icon (rule_tiles)
	"hill": "hills", "forest": "forest", "marsh": "marsh", "ford": "river", "river": "river", "bridge": "river", "rain": "rain", "storm": "storm",
	"fog": "fog", "charge": "charge", "morale": "banner", "rank": "shape_line", "arrow": "arrows", "over the wall": "arrows", "armour": "armour",
	"shield wall": "shape_wall", "loose": "shape_loose", "square": "shape_square", "circle": "shape_circle", "ring": "shape_circle", "wedge": "shape_wedge",
	"line": "shape_line", "shape": "shape_square", "fear": "skull", "raising": "skull", "facing": "eye", "counter": "sword", "before": "clock", "time": "clock",
	"ladder": "ladder", "climb": "ladder", "stair": "ladder", "gate": "town", "keep": "crown", "wall": "town", "engine": "ram", "called": "skull",
	"card": "shape_square", "mage": "candle", "casting": "flame", "computer": "helm",
}
const HELP_WIDTH := 960.0 # of the pause panel's tiles and text
const ABOUT := "Point at a picture to read about it."


## The control pages as data: { title, icon, rows: [[what, keys and mouse and pad, [Controls actions it covers], icon, short
## name, [InputChip kinds]]], note }. The pause menu shows icon, short name and chips; the long texts are its tooltips.
## A test checks that every battle action of Controls is in some row.
static func help_tables() -> Array[Dictionary]:
	Controls.ensure()
	var k := UiTheme.key_name
	var h := UiTheme.hint
	var wasd := " ".join(
		[k.call(&"move_up"), k.call(&"move_left"), k.call(&"move_down"), k.call(&"move_right")]
	)
	var camera: Array = [
		[
			"Move the Captain (Captain mode)",
			"%s · arrows · %s" % [wasd, UiTheme.pad_name(&"move_left")],
			[&"move_left", &"move_right", &"move_up", &"move_down"], "boots", "Move the hero", wasd.split(" ")],
		[
			"Move the camera (Command mode)",
			"%s · arrows · mouse at the screen edge · %s" % [wasd, UiTheme.pad_name(&"move_left")],
			[], "plain", "Move the camera", wasd.split(" ")],
		[
			"Turn the camera",
			"%s %s · middle-mouse drag · %s left-right"
			% [k.call(&"cam_left"), k.call(&"cam_right"), UiTheme.pad_name(&"cam_left")],
			[&"cam_left", &"cam_right"], "follow", "Turn", [k.call(&"cam_left"), k.call(&"cam_right"), "middle_drag"]],
		["Zoom", "mouse wheel · %s up-down" % UiTheme.pad_name(&"cam_in"), [&"cam_in", &"cam_out"], "eye", "Zoom", ["wheel"]],
		[
			"Show how far shooters reach",
			"hold %s (keyboard only)" % k.call(&"show_range"),
			[&"show_range"], "reach", "Show ranges", [k.call(&"show_range")]],
	]
	var pick := UiTheme.pad_name(&"pick")
	var select: Array = [
		["Select a regiment", "left click · %s" % pick, [&"pick"], "helm", "Select", ["left"]],
		[
			"Add a regiment to the selection",
			"Shift + left click · %s" % UiTheme.pad_name(&"pick_add"),
			[&"pick_add"], "helm", "Add", ["Shift", "left"]],
		["Select with a box", "left drag (a man in the box picks his regiment) · hold %s and move the camera" % pick, [], "shape_square", "Box", ["left_drag"]],
		[
			"Select the whole army",
			UiTheme.key_name(Controls.pick_action("all")) + " · the first button over the small map; Shift adds",
			[Controls.pick_action("all")], "banner", "All", ["Ctrl", "A"]],
		[
			"Select all of one kind",
			", ".join(GameData.CLASSES.keys().map(func(c: String) -> String: return "%s %s" % [UiTheme.key_name(Controls.pick_action(c)), GameData.CLASSES[c].name.to_lower()])) + " · the buttons over the small map; Shift adds",
			GameData.CLASSES.keys().map(func(c: String) -> StringName: return Controls.pick_action(c)), "helm", "One kind", ["Ctrl", "I"]],
		[
			"Select a group",
			"keys 1 to 9 · the D-pad for the first four",
			Controls.SELECT.duplicate(), "banner", "Group", ["1", "9"]],
		[
			"Save the selection as a group",
			"Ctrl + 1 to 9 (with nothing selected: empties it)",
			Controls.GROUP_SET.duplicate(), "banner", "Save group", ["Ctrl", "1", "9"]],
		["Camera over a group", "press its number twice quickly", [], "eye", "Look at group", ["1", "1"]],
		["Camera over a regiment or the Captain", "double click it or its card, his portrait (the zoom stays)", [], "eye", "Look at troops", ["left_twice"]],
		[
			"Clear the selection",
			"click empty ground · %s" % UiTheme.pad_name(&"clear_pick"),
			[&"clear_pick"], "shape_loose", "Select none", ["left"]],
	]
	var shapes: Array = []
	var sh: Dictionary = GameData.SHAPES
	var shape_note: String
	for key: String in sh:
		shapes.append(
			[
				sh[key].name,
				k.call(Controls.shape_action(key)) + " (keyboard only)",
				[Controls.shape_action(key)], "shape_" + key, sh[key].name, [k.call(Controls.shape_action(key))]]
		)
	shape_note = "A band that holds stands in a shape; troops that do not hold are halted first. A unit whose type cannot take the shape\n"
	shape_note += "stays in line, so a mixed selection changes only what can. Follow, Charge or Halt puts the band back in a line (a wedge\n"
	shape_note += "keeps its shape in a Charge); a new Hold order (moving the band) keeps its shape. The plates above the cards set it too.\n"
	shape_note += "The numbers of each shape are on the field rules page."
	var abilities := GameData.hero_abilities() # the first one is the key's
	var captain: Array = [
		["Switch Captain mode and Command mode", h.call(&"mode"), [&"mode"], "crown", "Hero or command", [k.call(&"mode")]],
		[_ability_names(0), h.call(&"ability"), [&"ability"], "war_cry", "First ability", [k.call(&"ability")]],
		[_ability_names(1), h.call(&"ability_2"), [&"ability_2"], "flame", "Second ability", [k.call(&"ability_2")]],
		["The Captain fights by himself and uses his abilities, on and off; the move keys still steer him", "the button on his card · %s" % k.call(&"hero_auto"), [&"hero_auto"], "sword", "Hero fights alone", [k.call(&"hero_auto")]],
		["Stop the clock; orders, selection and the camera still work", "the Pause button · %s" % k.call(&"tactical_pause"), [&"tactical_pause"], "pause", "Stop the clock", [k.call(&"tactical_pause")]],
		["Twice the speed, and back", "the Fast button · %s" % k.call(&"fast"), [&"fast"], "fast", "Double speed", [k.call(&"fast")]],
		["This menu and its help", h.call(&"pause"), [&"pause"], "town", "This menu", [k.call(&"pause")]],
		[
			"Leave the battle",
			"the Leave button · after the battle: %s · %s, or the Back button"
			% [k.call(&"pause"), UiTheme.pad_name(&"leave")],
			[&"leave"], "march", "Leave after battle", [k.call(&"pause")]],
		[
			"Turn the help pages while paused",
			"next: %s or %s; previous: Shift + %s or %s; or the page buttons"
			% [
				k.call(&"help_next"),
				UiTheme.pad_name(&"help_next"),
				k.call(&"help_prev"),
				UiTheme.pad_name(&"help_prev"),
			],
			[&"help_next", &"help_prev"], "trinket", "Next page", [k.call(&"help_next")]],
	]
	var cry := ""
	for a in abilities:
		cry += "%s: %s\n" % [a.name, a.desc]
	cry += "Enter never goes back, it only presses the focused button (Continue is focused while paused)."
	return [
		{
			title = "Camera", icon = "eye",
			rows = camera,
			note = "In Captain mode the camera follows the Captain; in Command mode you move the camera yourself. Holding %s tints the\nground inside how far your shooters and towers reach (the selected troops, or all when none are) and rings its edge, the foe's darker; the war cry is a ring.\nIt also shows the stats of one troop type (under the pointer, else your most numerous selected) and of the Captain."
			% k.call(&"show_range"),
		},
		{
			title = "Select troops", icon = "helm",
			rows = select,
			note = "Groups start empty in every battle: Ctrl + a number saves the selection as that group. A group is a box of cards at the\nbottom under its number (the rest are Ungrouped): click a card to select it, Shift + click adds. Orders go to the selection.",
		},
		{
			title = "Orders", icon = "march",
			rows = [
				[
					"Hold position at the pointer",
					"%s · right click on the ground" % k.call(&"hold"),
					[&"hold"], "hold", "Go and hold", ["right"]],
				["Run there", "right click twice quickly · %s walks or runs" % k.call(&"run"), [&"run"], "boots", "Run there", ["right_twice"]],
				["Bows or blades", "%s · the plate beside the orders (shooters selected)" % k.call(&"blades"), [&"blades"], "sword", "Bow or blade", [k.call(&"blades")]],
				["Keep the formation", "Alt + right click (the regiments keep their places to each other and move together)", [], "shape_line", "Keep formation", ["Alt", "right"]],
				["Add a waypoint", "Shift + right click (the selection walks the points in order, a line on the ground shows them)", [], "banner", "Waypoint", ["Shift", "right"]],
				["Walk a drawn route", "Ctrl + right drag (the line you draw; Alt too keeps the formation)", [], "march", "Draw a route", ["Ctrl", "right_drag"]],
				["Face a foe regiment, no charge", "Ctrl + right click on it (they stand up to it and wait)", [], "shield", "Face a foe", ["Ctrl", "right"]],
				["Attack a foe regiment", "right click on it (shooters shoot it, those on your wall from up there)", [], "sword", "Attack", ["right"]],
				["Aim engines at a tower, wall section or gate", "right click on it with engines selected", [], "ram", "Aim engines", ["right"]],
				[
					"Hold along a line",
					"right drag (each regiment takes a share of the line; held, the button shows every man's place)",
					[], "shape_line", "Form a line", ["right_drag"]],
				["Follow me", h.call(&"follow"), [&"follow"], "follow", "Follow me", [k.call(&"follow")]],
				["Charge", h.call(&"charge"), [&"charge"], "charge", "Charge", [k.call(&"charge")]],
				["Halt where they stand", h.call(&"halt"), [&"halt"], "halt", "Halt", [k.call(&"halt")]],
			],
			note = "The oak plates above the group cards give the same orders (the Hold plate holds at the screen centre).\nAn order moves whole regiments. Hold: they walk there in ranks and wheel to face the nearest foe; a long line wheels slower. The pale arrow on the ground is the place they hold and the way they face.\nFollow: march in formation around the Captain (no Captain: stand still).\nCharge: run in ranks at the nearest foe regiment; where they meet, the front breaks into melee.",
		},
		{ title = "Formations", icon = "shape_line", rows = shapes, note = shape_note },
		{ title = "The Captain and the pause", icon = "crown", rows = captain, note = cry },
	]


## Counters, the charge bonus and the deployment, from GameData.
static func _counters_help() -> String:
	var o := "COUNTERS, CHARGES AND THE START\n"
	var chain: Array[String] = [] # the first of each BEATS list makes one cycle: follow it round once
	var g: String = GameData.BEATS.keys()[0]
	while chain.size() < 2 or chain[0] != chain[-1]:
		chain.append(GameData.GROUP_NAMES[g])
		g = GameData.BEATS[g][0]
	var also: Array[String] = [] # the rest of each list: "Cavalry also beats Mages and Siege"
	for c: String in GameData.BEATS:
		var more: Array[String] = []
		for t: String in GameData.BEATS[c].slice(1):
			more.append(GameData.GROUP_NAMES[t])
		if not more.is_empty():
			also.append("%s also beats %s" % [GameData.GROUP_NAMES[c], " and ".join(more)])
	o += "COUNTERS   %s%s: x%.2f damage, and x%.2f the other way.\n" % [
		" beats ".join(chain),
		"; " + "; ".join(also) if not also.is_empty() else "",
		GameData.ADV,
		GameData.DISADV,
	]
	o += "Cavalry prefers ranged targets and mages, on every side.\n"
	var best_cav_charge := 0.0
	for k: String in GameData.UNITS:
		if GameData.UNITS[k].cls == "cav":
			best_cav_charge = maxf(best_cav_charge, GameData.UNITS[k].get("charge", 0.0))
	o += "CHARGE BONUS: a melee unit that has run %d+ m and hit nothing for %d s hits much harder on impact (a cavalry charge's first hit: up to %d normal hits).\n" % [
		GameData.CHARGE_RUN,
		GameData.CHARGE_REST,
		roundi(1.0 + (best_cav_charge - 1.0) * GameData.BATTLE_PACE * GameData.CHARGE_MIGHT),
	]
	o += "A golden mark over a regiment's banner and a heavy crash tell that its charge has landed.\n"
	o += "No bonus against spears hit from the front, a standing square or ring, or in forest or marsh. Pull back, then charge again.\n"
	o += "Riders whose charge lands throw men back, break ranks and spread over the whole foe regiment.\n"
	o += "Riders in a melee break off when you send them away (%d m or more) or at another regiment.\n" % roundi(GameData.BREAK_OFF_R)
	o += "BEFORE THE BATTLE: it starts paused, the zone where you may stand is outlined. Select troops, then right click to place\n"
	o += "them at the point or right drag a line to place them along it (marks show each man's place); the formation keys and plates work too (with nothing\n"
	o += "selected they shape the whole army). Start begins the battle. Defending a town: a line that starts on a wall or tower\n"
	var wall_names: Array[String] = []
	for wg: String in GameData.WALL_GROUPS:
		wall_names.append(GameData.GROUP_NAMES[wg].to_lower())
	o += "puts %s on it, the rest stand inside behind it. In battle the same orders take them up and\n" % (
		(", ".join(wall_names.slice(0, -1)) + " and " + wall_names[-1]) if wall_names.size() > 1 else wall_names[0]
	)
	o += "down by the stair doors (see the siege page)."
	return o


## The classes and mages (phase 7 Ruling 10) from GameData: how bands stand, how mages cast and move, called troops
## (Task 13d), and what beats mages. The spells themselves are the next page (_spells_help).
static func _mages_help() -> String:
	var o := "CLASSES AND MAGES\n"
	var stand: Array[String] = [] # one clause per class, from CLASSES: where its band stands when the army forms up
	for c: String in GameData.CLASSES:
		stand.append("%s %s" % [GameData.CLASSES[c].name, GameData.CLASSES[c].place])
	o += _wrap(
		"Places: bands stand by class (front, back, flank, rear), " + ", ".join(stand)
		+ ". Hold %s over a band for its tier, kind, traits and spell." % UiTheme.key_name(&"show_range")
	)
	var shooter := 0.0
	var called: Array[String] = [] # the troops a summon calls
	for k: String in GameData.UNITS:
		if GameData.UNITS[k].has("spell"):
			shooter = GameData.UNITS[k].get("min_reach", 0.0)
		if GameData.UNITS[k].get("summoned", false):
			called.append(GameData.UNITS[k].name)
	o += _wrap(
		(
			"Casting: a mage casts its spell at its attack time when it has a target in reach, instead of shooting; with nothing to cast it stabs a foe within %d m. A blast or a curse never passes a standing wall."
			% roundi(shooter)
		)
		+ " Spells pass armour and the class counters, but forest, a wall-top, loose order and a shield wall's front blunt them as"
		+ " they blunt arrows. Holding, mages stand behind the shooters; in a Charge a mage that hurts walks into reach, a healer"
		+ " or a support mage follows the fight at half its reach and never charges."
	)
	if not called.is_empty():
		o += _wrap(
			"Called troops: these (%s) appear beside their summoner and fight with the infantry; their blows shake no regiment's morale (only a charge's impact does), they never rout, never count as losses or join an army, and vanish when only called troops of their side are left: that side is beaten."
			% ", ".join(called)
		)
	o += _wrap(
		"Against mages: cavalry (x%.2f, and they are soft; riders go for them as for shooters), loose order and forest against a blast, the Captain kept back from a curse."
		% GameData.ADV
	)
	return o.strip_edges()


## One line per spell troop (its name, its spell's name and power, its `desc`), from GameData.
static func _spells_help() -> String:
	var o := "SPELLS\n"
	for k: String in GameData.UNITS:
		if GameData.UNITS[k].has("spell"):
			var sp: Dictionary = GameData.SPELLS[GameData.UNITS[k].spell]
			var power := GameData.dmg_of(GameData.UNITS[k])
			o += _wrap(
				"%s (%s%s): %s"
				% [GameData.UNITS[k].name, sp.name, ", power %s" % ("%d" % power if power == floorf(power) else "%.1f" % power) if power > 0.0 else "", sp.desc]
			)
	return o.strip_edges()


## `text` broken into lines of at most `width` characters at spaces (the help body does not wrap by itself), with a
## final newline.
static func _wrap(text: String, width := 125) -> String:
	var out := ""
	var line := ""
	for w in text.split(" "):
		if line != "" and line.length() + 1 + w.length() > width:
			out += line + "\n"
			line = w
		else:
			line = w if line == "" else line + " " + w
	return out + line + "\n"


## One line a troop type with a trait (brace, shield, vs, cleave, a mounted shooter, martyr, summoned), from GameData.UNITS: what it does that the others do not.
static func _traits_help() -> String:
	var o := ""
	for k: String in GameData.UNITS:
		var d: Dictionary = GameData.UNITS[k]
		var parts: Array[String] = []
		if d.get("brace", false):
			parts.append("braced against a charge into its front even while walking")
		if d.get("shield", false):
			parts.append("arrows into its front do x%.1f damage (not stacked with a shield wall)" % GameData.SHIELD_RANGED_IN)
		for c: String in d.get("vs", { }):
			parts.append("x%.2f damage against %s" % [d.vs[c], GameData.GROUP_NAMES[c]])
		if d.get("cleave", 1) > 1:
			parts.append("each blow hits up to %d foes in front of it" % d.cleave)
		if GameData.place_of(d.cls) == "flank" and d.reach >= GameData.RANGED_REACH:
			parts.append("a mounted shooter: shoots as a shooter, rides as cavalry (the computer's ride out and shoot at once)")
			if d.get("kite", 0.0) > 0.0:
				parts.append("rides off from close foes on Charge")
		if d.get("salvo", false):
			parts.append("fires rank by rank: a deep block shoots all the time, a thin one in bursts")
		if d.has("volley"):
			parts.append("fires %d balls at once in a fan: deadly to a deep block, weak against a thin line; it cannot shoot over its own men, so give it a free side" % d.volley.barrels)
		if d.get("martyr", false):
			parts.append("an Ember Mother's heal takes its share from it")
		if d.get("summoned", false):
			parts.append("called by a summoner, never routs (it crumbles)")
		if not parts.is_empty():
			o += _wrap("%s: %s." % [d.name, ", ".join(parts)])
	return ("TRAITS   " + o) if o != "" else ""


static func _terrain_help() -> String:
	var t := "TERRAIN   works the same for every side\n"
	for k: String in GameData.TERRAIN:
		t += "%s: %s\n" % [GameData.TERRAIN[k].name, GameData.TERRAIN[k].desc]
	t += "WEATHER   a battle's weather is the same for every side\n"
	for k: String in GameData.WEATHER:
		if k != "clear":
			t += _wrap("%s: %s" % [GameData.WEATHER[k].name, GameData.WEATHER[k].desc], 110)
	return t.strip_edges()


## All the pages as one text.
static func help_text() -> String:
	return "\n".join(help_pages())


## The regiment page (phase E): what a card is, how a regiment fights and what the numbers on it mean.
static func _regiments_help() -> String:
	var m: Dictionary = GameData.MORALE
	var t := "REGIMENTS   the cards at the bottom\n"
	t += "An army is regiments of up to a few dozen men of one kind (fewer for engines and mages). A card shows its icon, its men over\n"
	t += "the men it started with, a bar of men and a bar of morale (green steady, amber wavering below %d%%, red routing); its frame\n" % roundi(m.waver_at * 100.0)
	t += "goes amber, then red, with it, and it shows the same signs as the banner: an exclamation mark, a torn white flag, cracks. In its corner a sword means it fights (green: it wins, red: it loses its melee), arrows that it\n"
	t += "shoots, a boot that it marches. Pointing at a card or at a regiment on the field lights its men up: gold yours, red a foe.\n"
	t += "Cards: they stand in one bar in army order: click a card for that regiment, Shift + click adds one. A regiment in a\n"
	t += "saved control group (Ctrl + number) shows its number as a badge on its card; press its number for the whole group.\n"
	t += "Regiments that do not fit on the field yet wait in the last strip and march in from your back edge, one a second,\n"
	t += "as men fall; in deployment drag a waiting card to change the order.\n"
	t += "RANKS: a regiment marches in ranks and stops where it meets a foe regiment. Then the men with a foe within %d m (a giant: %d m) of their\n" % [roundi(GameData.MELEE_ENGAGE_R), roundi(GameData.GIANT_ENGAGE_R)]
	t += "place break ranks and fight man to man, and the rest come up into the gaps and round the ends of the fight; when no foe is near they form up again.\n"
	t += "A shield wall, square, ring or wedge that holds its place keeps its ranks (only its front strikes, spears the second rank too); sent to attack, it breaks ranks at contact like a line.\n"
	t += "A hit is front, flank or rear by the regiment's facing: the front is the way it faces, so take the foe on\n"
	t += "the flank (x%.2f) or from behind (x%.2f) with a second regiment while the first holds it.\n" % [GameData.FLANK_DMG, GameData.REAR_DMG]
	t += "CHARGE: a Charge orders the regiment in ranks at the nearest foe regiment. The first blow gets the charge bonus only after a\n"
	t += "run of %d m and in proportion to the speed it hits at: a regiment that has to walk, or is stopped, strikes as if standing.\n" % roundi(GameData.CHARGE_RUN)
	t += "A walking regiment moves at x%.1f of its speed; double right click runs there. Only spears, and a square or\n" % GameData.WALK_MULT
	t += "ring that stands still, stop a charge from the front; riders fall on the whole of any other regiment, out of ranks.\n"
	t += "MORALE: a regiment that breaks runs, and every regiment of its side near it loses morale too (a rout spreads). It rallies\n"
	t += "once if it still has half its men; breaking twice, or with under half its men, it is shattered and leaves the field.\n"
	return t.strip_edges()


## The field rules page, numbers from GameData. Page 4 is full at 18 px: later rules go on `_field_help2`.
static func _field_help() -> String:
	var shooter: Dictionary = { } # every shooter has the same close-in rule: the first one tells its numbers
	for k: String in GameData.UNITS:
		if GameData.UNITS[k].has("min_reach"):
			shooter = GameData.UNITS[k]
			break
	var t := "FIELD RULES   the same for every side\n"
	t += "FACING: a melee hit from within %d degrees of the front of the target is a front hit. From the sides (up to %d degrees round) it\n" % [
		roundi(rad_to_deg(acos(GameData.FLANK_COS))),
		roundi(rad_to_deg(acos(GameData.REAR_COS))),
	]
	t += "does x%.2f damage, from behind x%.2f. Arrows and hits on gates are always front hits. A unit faces the way it last moved or\n" % [
		GameData.FLANK_DMG,
		GameData.REAR_DMG,
	]
	t += "fought; a man in a regiment's ranks is hit front, side or back by his regiment's facing (two regiments locked\n"
	t += "face to face stay a front fight however their men mix). A man fighting a foe in reach keeps\n"
	t += "fighting it: a new foe at his side or back is not met until that fight ends. Spears stop a charge from the front\n"
	t += "only: a charge into their side or back gets the full bonus. A shooter with a foe within %d m draws a sword or an axe and fights hand to hand (x%.1f damage,\n" % [
		roundi(shooter.min_reach),
		shooter.melee_dmg / shooter.dmg,
	]
	t += "the sides count, no charge); farther off it shoots as usual.\n"
	t += "Shooters with their blades ordered (%s) fight as weak infantry: a blow every %.1f s, no shots, until you order the bows again.\n" % [UiTheme.key_name(&"blades"), GameData.BLADE_TIME]
	var m: Dictionary = GameData.MORALE
	t += "MORALE: each regiment has one morale (the Captain has none and never routs). It falls as the regiment loses men, when its men are\n"
	t += "hit from the side or behind, when a charge lands on it, when %d or more foes stand round its men and outnumber their friends %s to 1,\n" % [
		m.outnumber_min,
		str(snappedf(m.outnumber_ratio, 0.1)),
	]
	t += "and when the Captain falls. It recovers with no foe within %d m of its men, and near the Captain. At zero the whole regiment routs\n" % roundi(m.calm_r)
	t += "at once: it ignores orders, runs from the foe at x%.1f speed and is cut down from behind. A routing regiment rallies once a battle,\n" % m.rout_speed
	t += "after %d s with no foe within %d m, if it still has half its men; one that breaks again, or with under half its men, is shattered:\n" % [
		roundi(m.rally_time),
		roundi(m.rally_safe),
	]
	t += "it runs off the field and never comes back. Men who reach the edge of the field have fled and survive. A rout spreads: every\n"
	t += "regiment of its side within %d m of one that breaks loses morale, so a shaken line can collapse.\n" % roundi(m.ally_rout_r)
	var crumblers: Array[String] = [] # the factions whose units do not run (UNITS `breaks`)
	for k: String in GameData.UNITS:
		var u: Dictionary = GameData.UNITS[k]
		if (
			u.get("breaks", "rout") == "crumble" and not u.get("summoned", false) # called troops: the mages page says they crumble
			and GameData.FACTIONS.has(u.get("faction", ""))
		):
			var fname: String = GameData.FACTIONS[u.faction].name
			if not crumblers.has(fname):
				crumblers.append(fname)
	if not crumblers.is_empty():
		t += "%s do not run: at zero their regiments crumble, fighting on at their order while they lose %.1f%% of their hit points a\n" % [
			" and ".join(crumblers),
			m.crumble_rate / GameData.BATTLE_PACE * 6000.0, # per minute, at the battle pace
		]
		t += "minute, until their morale is back above %d%% (their banner is red too); they neither spread a rout nor take one.\n" % roundi(
			m.waver_at * 100.0
		)
	t += "BANNERS: each band has a banner over it (its troop's picture on its side's colour). An amber sign with an exclamation mark: the band\n"
	t += "wavers (morale low). A torn white flag that flashes: it runs. Cracks: it crumbles. A gold frame: you have it selected; the Captain, alone, gets a gold ring. Under it one bar\n"
	t += "shows the men left, a second (yours only) the morale. A red line runs from a selected band to the foe it was sent at. A group's card has an amber frame\n"
	t += "when a third of it wavers, red when a third runs or crumbles. A battle ends when a side has nobody left fighting: armies are beaten, not\n"
	t += "killed. Every side follows these rules; units differ in their numbers and in how they break (run or crumble)."
	return t


## The second field rules page (phase 3: SHAPES here, the river and the ford after it), numbers from GameData.
static func _field_help2() -> String:
	var t := "FIELD RULES (continued)\n"
	var sh: Dictionary = GameData.SHAPES
	var ff: Dictionary = GameData.FRIENDLY_FIRE
	t += "ARROWS: a shooter has a limited store (the troop card shows its shots); empty, it fights as a weak melee man.\n"
	t += "A siege's defenders never run out. Friends within %d m of the target spoil a shot: %d%% of its damage each, up to %d%%\n" % [
		roundi(ff.radius),
		roundi(ff.per_man * 100.0),
		roundi(ff.max * 100.0),
	]
	t += "(an arcing bow loses x%.1f of that). A mounted shooter on Charge rides away from a foe inside half its reach.\n" % ff.arc
	t += "SHAPES: a band that holds stands in a shape (the Formations page tells how to set one).\n"
	t += "%s: %.1f m between files, %.1f m between ranks.\n" % [
		sh.line.name,
		sh.line.file,
		sh.line.row,
	]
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
	var who := func(k: String) -> String: # "infantry and ranged"
		var names: Array[String] = []
		for c: String in sh[k].classes:
			names.append(GameData.GROUP_NAMES[c].to_lower())
		return " and ".join(names)
	t += "\n%s and %s (%s): men on the edge of a hollow figure, facing out. Every hit on them is a front hit: no flank or rear damage,\n" % [
		sh.square.name,
		sh.circle.name,
		who.call("square"),
	]
	t += "braced all round. The square walks at x%.1f speed and takes x%.1f of a charge bonus; the ring walks at x%.1f speed and takes x%.1f.\n" % [
		sh.square.speed,
		sh.square.charge_taken,
		sh.circle.speed,
		sh.circle.charge_taken,
	]
	t += "%s (%s): a triangle, point first, at x%.1f speed. Its charge bonus is x%.2f, flank hits on it do x%.1f; it keeps its shape in a Charge." % [
		sh.wedge.name,
		who.call("wedge"),
		sh.wedge.speed,
		sh.wedge.charge_out,
		sh.wedge.flank_taken,
	]
	t += "\nARMOUR: each point of a troop's armour above the attacker's pierce takes %d %% off a hit on it, but a hit always keeps %d %%. In a campaign a faction's best\n" % [
		roundi(GameData.ARMOUR_STEP * 100.0),
		roundi(GameData.ARMOUR_MIN_FACTOR * 100.0),
	]
	for key: String in CampaignData.buildings_of(""):
		var b: Dictionary = CampaignData.buildings_of("")[key]
		if b.has("armour"):
			t += "%s adds %s armour at its levels to all its troops and its Captain." % [
				String(b.name).to_lower(),
				" / ".join(b.armour.slice(1).map(str)),
			]
	var rv: Dictionary = GameData.RIVER
	t += "\n%s: %s\nIt is %d m wide, the bridge %d m, the ford %d m. A band held in the water stands on the nearest bank." % [
		rv.name.to_upper(),
		rv.desc,
		roundi(rv.width),
		roundi(rv.bridge_w),
		roundi(rv.ford_w),
	]
	t += "\nREINFORCEMENTS: regiments past the battle limit wait and march in from your edge as room frees."
	var fearers: Array[String] = [] # phase 8 Part 2: the factions whose troops carry `fear` and `raise` (from data)
	var raisers: Array[String] = []
	for k: String in GameData.UNITS:
		var u: Dictionary = GameData.UNITS[k]
		var fac: String = u.get("faction", "")
		if fac == "" or not GameData.FACTIONS.has(fac):
			continue
		if float(u.get("fear", 0.0)) > 0.0 and not fearers.has(GameData.FACTIONS[fac].name):
			fearers.append(GameData.FACTIONS[fac].name)
		if not (u.get("raise", { }) as Dictionary).is_empty() and not raisers.has(GameData.FACTIONS[fac].name):
			raisers.append(GameData.FACTIONS[fac].name)
	if not fearers.is_empty():
		t += "\nFEAR: a troop with `fear` takes that much morale a second from each foe regiment with a man within %d m of one\n" % roundi(GameData.FEAR_RADIUS)
		t += "of its men (scaled like every morale loss); undead troops, called troops and engines feel none. %s cause it.\n" % " and ".join(fearers)
	if not raisers.is_empty():
		t += "RAISING: a troop with `raise` turns men of either side that fall within its radius into a new regiment of its\n"
		t += "side's risen troop, %d s later, with a %d %% chance, up to its max a battle. %s raise the fallen." % [
			roundi(GameData.RAISE_DELAY),
			roundi(GameData.RAISE_CHANCE * 100.0),
			" and ".join(raisers),
		]
	return t


## The siege rules, from the numbers in GameData; the same for the side that attacks and the side that holds the town.
static func _siege_help() -> String:
	var gate: Dictionary = GameData.UNITS.gate
	var t := "SIEGE   Walls, gates and buildings block everyone; the computer plays attackers or defenders alike.\n"
	t += "The wall runs all round the town. A village has %d gate, a town %d, a city %d. The attacker may set up on any side and strike at several at once; his ladders stand where his foot does.\n" % [
		CityLayouts.VILLAGE.gates.size(),
		CityLayouts.TOWN.gates.size(),
		CityLayouts.CITY.gates.size(),
	]
	var levels: Array[String] = [] # "30000 hit points at wall level 1", "60000 at level 2", ...
	var hp: Array = CampaignData.building("", "wall").gate_hp
	for n in range(1, hp.size()):
		levels.append(
			("%d hit points at wall level %d" if n == 1 else "%d at level %d") % [hp[n], n]
		)
	t += "Gate: each has %s (times the battle size) and breaks for good.\n" % ", ".join(levels)
	t += "Your own troops can pass your gates; the enemy must break one or open it from inside.\n"
	t += "Melee troops batter it, arrows do only %d %% damage and cavalry %d %%.\n" % [
		roundi(gate.ranged_in * 100.0),
		roundi(gate.cav_in * 100.0),
	]
	t += _siege_troops_help()
	t += "%s: %s.\n" % [GameData.WALL_TOP.name, GameData.WALL_TOP.desc]
	var arcs: Array[String] = []
	for k: String in GameData.UNITS:
		if GameData.UNITS[k].get("arc", false):
			var nm: String = GameData.UNITS[k].name
			arcs.append(nm.trim_suffix("man") + "men" if nm.ends_with("man") else nm + "s")
	t += _wrap( # the list grows with the rosters
		"Over the wall: %s shoot over walls for %d %% damage; other shooters need a clear line (from or at the wall-top, towers always shoot)." % [
			(", ".join(arcs.slice(0, -1)) + " and " + arcs[-1]) if arcs.size() > 1 else ", ".join(arcs),
			roundi(GameData.ARC_DMG * 100.0),
		]
	)
	var tower: Dictionary = GameData.UNITS.tower
	t += _wrap(
		"Towers on the wall shoot the nearest enemy within %d m, %d damage every %s s; only an engine that shoots breaks one: it shoots no more, its men stay, and it stands whole again after the battle, as the walls do."
		% [
			tower.reach,
			tower.dmg,
			str(tower.attack_time),
		]
	)
	t += "Main square: the ring with the flag. The town falls when attackers of one side alone stand in it for %d s (the ring fills, the flags change), or when the defenders are all dead.\n" % GameData.KEEP_TAKE_TIME
	t += "Time limit: a siege not decided after %d minutes ends with the defenders as winners.\n" % roundi(
		GameData.SIEGE_TIME_LIMIT / 60.0
	)
	return t


## The siege class (phase 7 Ruling 12), from GameData.UNITS: engines and the troops whose blows count more on a gate.
static func _siege_troops_help() -> String:
	var engines: Array[String] = []
	var sappers: Array[String] = []
	var throwers: Array[String] = []
	for k: String in GameData.UNITS:
		var d: Dictionary = GameData.UNITS[k]
		if d.get("engine", false):
			engines.append("%s (arrows x%s)" % [d.name, String.num(d.get("ranged_in", 1.0))])
			if d.reach >= GameData.RANGED_REACH:
				throwers.append("%s (%d m)" % [d.name, d.reach])
		elif d.get("gate_mult", 1.0) != 1.0:
			sappers.append("%s x%s" % [d.name, String.num(d.gate_mult)])
	var t := ""
	if not engines.is_empty():
		t += "Engines: %s hit only towers, walls and gates and do not fight: a side with only engines left is beaten and loses them. " % ", ".join(engines)
	if not throwers.is_empty():
		t += "Shooting engines, %s: the nearest tower first, then the wall section nearest them, then the gate; under Charge they stand just beyond a tower's reach. " % ", ".join(throwers)
		t += "A broken section is a breach, a way in for both sides like an open gate: men on it drop into the rubble and lose %d %% of their health, a ladder on it falls. " % roundi(GameData.BREACH_FALL * 100.0)
	if not sappers.is_empty():
		t += "Blows on the gate: %s. " % ", ".join(sappers)
	return _wrap(t + "Under Charge siege troops go for the standing gate first; then engines stand still, and defending engines hold the keep.")


## The siege's way up the wall: stair doors for the defenders, ladders for the attackers (numbers from GameData).
static func _siege_help2() -> String:
	var t := "SIEGE: STAIRS AND LADDERS\n"
	t += "Stair doors inside the wall: when you defend, right click or drag on the wall-top with troops selected.\n"
	t += "The selected ranged troops and infantry walk to the nearest door, climb for %d s and take the places nearest the point (the rest wait by the door).\n" % roundi(
		GameData.STAIR_TIME
	)
	t += "Follow, Charge or a Hold on the ground bring troops on the wall down by the nearest door; Halt keeps them up. Nobody passes a door with a foe standing on it.\n"
	t += "The Captain uses the doors too: in Captain mode the same right click takes him up, and stopping him in a door's spot (on the wall-top, its top) for %s s climbs it.\n" % String.num(
		GameData.STAIR_ENTER
	)
	var climbers: Array[String] = []
	for g: String in GameData.CLIMB_GROUPS:
		climbers.append(GameData.GROUP_NAMES.get(g, "the hero").to_lower())
	t += "Ladders: the attacker's %s climb them, %d s up, %d at once, fight on the wall-top, then go down a stair door into the town.\n" % [
		" and ".join(climbers),
		roundi(GameData.CLIMB_TIME),
		GameData.LADDER_CLIMBERS,
	]
	t += "Pushing ladders off: infantry on the wall within %d m of a ladder's top throw it over: the more push (up to %d), the sooner, after %d s on average with that many, but now and then a few get up first. Those on it fall and lose %d %% of their health. %d men at its foot raise it again in %d s. At its %drd fall it breaks, and its men go to the gate.\n" % [
		roundi(GameData.LADDER_PUSH_R),
		GameData.LADDER_PUSH_MEN,
		roundi(GameData.LADDER_PUSH_WORK / GameData.LADDER_PUSH_MEN),
		roundi(GameData.LADDER_FALL * 100.0),
		GameData.LADDER_RAISERS,
		roundi(GameData.LADDER_RAISE_TIME),
		GameData.LADDER_FALLS,
	]
	t += "Climbers: on a Charge while the gate stands %d %% of the infantry (up to %d a ladder) wait in a file at the ladders and climb in turn.\n" % [
		roundi(GameData.AI_LADDER_SHARE * 100.0),
		GameData.AI_LADDER_COLUMN,
	]
	t += "Right click on a ladder: all the foot you picked go up that one in turn, none to the gate.\n"
	t += "Defending, a red mark over your wall shows each ladder with foes on it, and the gate while they strike it.\n"
	t += "The rest batter the gate; when it falls, the men still waiting at a ladder go through it. The computer charges so too.\n"
	t += "A charging man cut off from his foe goes to the nearer of the gate and a ladder with a free place; once the gate is down only such a man climbs.\n"
	t += "Computer defenders: holding a town, the computer sends %d infantry up the stairs to a ladder with foes at its foot.\n" % GameData.AI_LADDER_HELP
	t += "Opening the gate: %d climbers in the town who stand at the inner gate for %d s with no defender there open it for good.\n" % [
		GameData.GATE_OPENERS,
		roundi(GameData.GATE_OPEN_TIME),
	]
	t += "Cavalry and ranged troops never climb. Infantry on a wall fights there within %d m and climbers in their last %d s up.\n" % [
		roundi(GameData.WALL_FIGHT_R),
		roundi(GameData.CLIMB_EXPOSED),
	]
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


## A hidden full-screen centring container holding a parchment panel (UiTheme) with a VBox, which is its meta "box".
func _centred_panel() -> Control:
	var dim := ColorRect.new() # the battle shows dimmed behind the panel
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.visible = false
	add_child(dim)
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.visible = false
	c.visibility_changed.connect(func() -> void: dim.visible = c.visible)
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
	var scroll := FitScroll.new() # a long page scrolls on a small screen; the buttons below stay in view
	scroll.max_share = 0.6
	scroll.fixed = true # the tabs and the buttons stay under the mouse from page to page
	v.add_child(scroll)
	var pagebox := VBoxContainer.new()
	pagebox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(pagebox)
	var table := VBoxContainer.new() # the control pages: a title, action | keys rows, a note
	table.add_theme_constant_override("separation", 8)
	pagebox.add_child(table)
	_help.set_meta("table", table)
	var about := UiTheme.label(pagebox, ABOUT, FONT, UiTheme.INK) # the text of the tile under the mouse
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	about.custom_minimum_size.x = HELP_WIDTH
	_help.set_meta("about", about)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	v.add_child(row)
	_help_continue = UiTheme.button(row, "Continue", Vector2(320, 48))
	var leave := UiTheme.button(
		row,
		"Leave unfought" if Battle.in_campaign() else "Leave the battle",
		Vector2(340, 48),
	)
	var options := UiTheme.button(row, "Options", Vector2(200, 48))
	row.move_child(options, 1) # Continue, Options, Leave
	var tabs := HBoxContainer.new() # one icon per page: the controls, then the rules
	tabs.add_theme_constant_override("separation", 6)
	v.add_child(tabs)
	v.move_child(tabs, page.get_index())
	_help.set_meta("tabs", tabs)
	var controls := help_tables()
	var pages := help_pages()
	for i in pages.size():
		if i == controls.size():
			tabs.add_child(VSeparator.new())
		var tip: String = controls[i].title if i < controls.size() else _page_title(pages[i])
		var tab := UiTheme.button(tabs, "", Vector2(52, 52), tip)
		tab.toggle_mode = true
		for state: String in ["normal", "hover", "pressed", "hover_pressed"]: # parchment: the ink icons need a light ground
			var face := StyleBoxFlat.new()
			face.bg_color = Color("#e8d3a0") if state == "normal" else Color("#f8ecca")
			face.border_color = UiTheme.BLOOD if state.contains("pressed") else UiTheme.INK_DIM
			face.set_border_width_all(3 if state.contains("pressed") else 1)
			face.set_corner_radius_all(5)
			tab.add_theme_stylebox_override(state, face)
		tab.focus_mode = Control.FOCUS_NONE
		var icon := UnitStats.Icon.new(controls[i].icon if i < controls.size() else RULE_ICONS[i - controls.size()], UiTheme.INK)
		icon.position = Vector2(8, 8)
		tab.add_child(icon)
		tab.pressed.connect(show_help_page.bind(i))
	_help_continue.pressed.connect(_battle.set_paused.bind(false))
	options.pressed.connect(_open_options)
	_leave_ask = ConfirmDialog.new()
	_leave_ask.theme = _theme
	add_child(_leave_ask)
	leave.pressed.connect(
		_leave_ask.open.bind(
			"Leave the battle?",
			"The battle is dropped" + (" unfought; the campaign takes it as not fought." if Battle.in_campaign() else "."),
			"Leave",
			"No",
			_battle.leave,
			true,
		),
	)
	_leave_ask.closed.connect(func() -> void: _help_continue.grab_focus())


## True while a panel over the pause panel (Options, the Leave question) owns the keys: Esc and Start must not unpause.
func modal_open() -> bool:
	return _options != null or (_leave_ask != null and _leave_ask.is_open)


## The Options screen over the paused battle (phase 9 UI Task 1); closing it shows the pause panel again.
func _open_options() -> void:
	var o := OptionsScreen.new()
	_options = o
	o.closed.connect(
		func() -> void:
			_options = null
			o.queue_free()
			bar.write_tips() # the keys may be others now
			show_help_page(_help_page)
			_help.visible = true
			_help_continue.grab_focus()
	)
	_help.visible = false
	add_child(o)


func _build_result() -> void:
	_result = _centred_panel()
	var v: VBoxContainer = _result.get_meta("box")
	_result_head = UiTheme.heading(v, "")
	_result_label = UiTheme.label(v, "", FONT + 2)
	_result_rows = VBoxContainer.new()
	_result_rows.add_theme_constant_override("separation", 6)
	_result_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var rscroll := FitScroll.new()
	rscroll.max_share = 0.6
	v.add_child(rscroll)
	rscroll.add_child(_result_rows)
	_result_back = UiTheme.button(v, "Back", Vector2(0, 52))
	_result_back.pressed.connect(_battle.leave)
