class_name HeroCard
extends PanelContainer
## The bottom-left card of the campaign screen: the selected army's hero (face, name, type and level, xp, moves bar) and a
## gold mark when a skill pick waits. `open_hero` is emitted when the person asks for the full hero panel (skills, gear,
## dismiss). An army without a hero shows nothing here.
## In battle mode (the Captain card, bottom left of the battle HUD) it shows the human side's Captain: his face, a health
## bar and his ability buttons (a ready / waiting ring on each). `ability_pressed` emits the ability index the person
## pressed. The face is the hero type's picture (`UnitCard.portrait_of`), a helm symbol when it has none.

signal open_hero
signal auto_pressed # battle mode: the person switched "fights by himself" on or off
signal face_pressed(add: bool) # battle mode: a left click on the portrait, `add` with Shift held
signal ability_pressed(index: int) # battle mode: the person pressed this Captain ability

const FACE := 72.0 # the face picture
const STAR := 18.0 # the gold mark of a pending level pick
const ABILITY := 40.0 # an ability button, round

var _c: Campaign
var _id := -1
var _battle: Battle # battle mode: the battle the Captain belongs to
var _side := -1 # battle mode: the human side

var _portrait: Panel # takes the clicks of battle mode
var _face: TextureRect
var _face_icon: Ink.Symbol # shown while the hero type has no portrait
var _name: Label
var _type: Label
var _xp: Label
var _moves: ProgressBar
var _moves_text: Label
var _wound: Label
var _star: Ink.Symbol
var _hero_button: Button
# battle mode
var _hp: ProgressBar
var _moves_row: HBoxContainer
var _hp_row: HBoxContainer
var _hp_text: Label
var _ability_row: HBoxContainer
var _auto: Button
var _ability_buttons: Array[AbilityButton] = []


func _init() -> void:
	theme = UiTheme.make()
	add_theme_stylebox_override("panel", UiTheme.box(UiTheme.PANEL, UiTheme.INK_DIM, 2)) # dark iron, as the mockup
	var col := VBoxContainer.new() # a PanelContainer stacks its children, so the rows go in one box
	col.add_theme_constant_override("separation", 6)
	add_child(col)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	col.add_child(head)
	var face := Panel.new()
	face.custom_minimum_size = Vector2(FACE, FACE)
	face.add_theme_stylebox_override("panel", UiTheme.box(Color("#15170f"), UiTheme.INK_DIM, 2))
	head.add_child(face)
	face.gui_input.connect(
		func(e: InputEvent) -> void:
			if _battle != null and e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed:
				face_pressed.emit(e.shift_pressed)
				face.accept_event()
	)
	_portrait = face
	_face = TextureRect.new()
	_face.set_anchors_preset(Control.PRESET_FULL_RECT)
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.add_child(_face)
	_face_icon = Ink.Symbol.new("helm", UiTheme.DIM, FACE - 20.0)
	_face_icon.position = Vector2(10, 10)
	_face_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.add_child(_face_icon)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 0)
	head.add_child(words)
	var name_row := HBoxContainer.new()
	words.add_child(name_row)
	_name = UiTheme.label(name_row, "", 22, UiTheme.TEXT)
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_star = Ink.Symbol.new("war_cry", UiTheme.GOLD, STAR)
	_star.name = "Star"
	_star.tooltip_text = "A skill pick waits"
	_star.visible = false
	name_row.add_child(_star)
	_type = UiTheme.label(words, "", 18, UiTheme.DIM)
	_type.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_xp = UiTheme.label(words, "", 18, UiTheme.DIM)
	_wound = UiTheme.label(words, "", 18, UiTheme.BLOOD.lightened(0.35))
	_wound.name = "Wound"
	_wound.visible = false
	var moves_row := HBoxContainer.new()
	_moves_row = moves_row
	moves_row.add_theme_constant_override("separation", 8)
	col.add_child(moves_row)
	UiTheme.label(moves_row, "Moves", 18, UiTheme.TEXT)
	_moves = ProgressBar.new()
	_moves.show_percentage = false
	_moves.min_value = 0.0
	_moves.max_value = 1.0
	_moves.custom_minimum_size = Vector2(0, 12)
	_moves.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_moves.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_moves.add_theme_stylebox_override("background", UiTheme.box(Color(0, 0, 0, 0.5), UiTheme.INK_DIM, 1))
	_moves.add_theme_stylebox_override("fill", UiTheme.box(UiTheme.INCOME, UiTheme.INCOME, 0))
	moves_row.add_child(_moves)
	_moves_text = UiTheme.label(moves_row, "", 18, UiTheme.TEXT)
	_hero_button = UiTheme.button(col, "Hero panel", Vector2(0, 34))
	_hero_button.focus_mode = Control.FOCUS_NONE
	_hero_button.tooltip_text = "The hero: skills, gear and pack"
	_hero_button.pressed.connect(func() -> void: open_hero.emit())
	# battle mode (the Captain card): health bar and ability buttons, built hidden
	var hp_row := HBoxContainer.new()
	_hp_row = hp_row
	hp_row.add_theme_constant_override("separation", 8)
	col.add_child(hp_row)
	UiTheme.label(hp_row, "Health", 18, UiTheme.TEXT)
	_hp = ProgressBar.new()
	_hp.show_percentage = false
	_hp.min_value = 0.0
	_hp.max_value = 1.0
	_hp.custom_minimum_size = Vector2(0, 10)
	_hp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_hp.add_theme_stylebox_override("background", UiTheme.box(Color(0, 0, 0, 0.5), UiTheme.INK_DIM, 1))
	_hp.add_theme_stylebox_override("fill", UiTheme.box(UiTheme.BLOOD, UiTheme.BLOOD, 0))
	hp_row.add_child(_hp)
	_hp_text = UiTheme.label(hp_row, "", 18, UiTheme.TEXT)
	_ability_row = HBoxContainer.new()
	_ability_row.add_theme_constant_override("separation", 8)
	col.add_child(_ability_row)
	_auto = UiTheme.button(col, "Fights by himself", Vector2(0, 34), "The Captain fights and uses his abilities by himself, on and off")
	_auto.name = "Auto"
	_auto.toggle_mode = true
	_auto.focus_mode = Control.FOCUS_NONE
	_auto.pressed.connect(func() -> void: auto_pressed.emit())
	visible = false


## Shows the hero of army `id` of campaign `camp` (nothing when it has no champion).
func show_hero(camp: Campaign, id: int) -> void:
	_c = camp
	_id = id
	var rec := _hero_rec()
	if rec.is_empty():
		visible = false
		return
	visible = true
	_set_mode(false)
	var type_key := String(rec.get("type", ""))
	_name.text = String(rec.get("name", ""))
	_type.text = "%s, level %d" % [String(GameData.UNITS[type_key].get("name", "")), int(rec.get("level", 1))]
	_xp.text = _xp_text(rec)
	var tex: Texture2D = UnitCard.portrait_of(type_key)
	_face.texture = tex
	_face_icon.visible = tex == null
	_star.visible = int(rec.get("pending", 0)) > 0
	var hurt := int(rec.get("wounded", 0))
	_wound.text = "Wounded %d" % hurt
	_wound.tooltip_text = "Cannot march for %s, and gives no regiments" % UiTheme.turns(hurt)
	_wound.visible = hurt > 0
	var a: Dictionary = _c.state.armies[_c.army_index(id)]
	var max_pts := _c.army_points(a)
	var pts := 0.0 if hurt > 0 else float(a.get("points", 0.0)) # a wounded hero cannot march
	_moves.value = clampf(floorf(pts) / max_pts, 0.0, 1.0) if max_pts > 0.0 else 0.0 # whole moves, as the number beside it
	_moves_text.text = "%d / %d" % [floori(pts), floori(max_pts)]


## Campaign rows (moves, hero panel, skill star) or battle rows (health, abilities).
func _set_mode(battle: bool) -> void:
	_moves_row.visible = not battle
	_hero_button.visible = not battle
	_hp_row.visible = battle
	_ability_row.visible = battle
	_auto.visible = battle
	if battle:
		_star.visible = false


## The champion record of the selected army, { } when it has none.
func _hero_rec() -> Dictionary:
	if _c == null or _id < 0:
		return { }
	var i := _c.army_index(_id)
	if i < 0:
		return { }
	return _c.state.armies[i].get("champion", { })


func _xp_text(rec: Dictionary) -> String:
	var lvl := int(rec.get("level", 1))
	var top := CampaignData.HERO_XP.size()
	var lo := int(CampaignData.HERO_XP[mini(lvl - 1, top - 1)])
	var hi := int(CampaignData.HERO_XP[mini(lvl, top - 1)])
	if hi <= lo:
		return "Max level"
	return "xp %d / %d" % [int(rec.get("xp", 0)), hi]


## "Wounded n" while the hero is hurt, else "".
func wound_text() -> String:
	return _wound.text if _wound.visible else ""


func hero_button() -> Button:
	return _hero_button


## Battle mode: show the human side's Captain (face, health bar, ability buttons). Nothing when the side has no
## living Captain. `refresh` keeps the health bar and the ability cooldowns in step with the Battle.
func show_captain(battle: Battle, side: int) -> void:
	_battle = battle
	_side = side
	var hero := battle.sim.sides[side].hero
	if hero == null or hero.dead:
		visible = false
		return
	visible = true
	_set_mode(true)
	var key := hero.key
	var tex := UnitCard.portrait_of(key)
	_face.texture = tex
	_face_icon.visible = tex == null
	_portrait.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_name.text = GameData.UNITS[key].name
	_type.text = ""
	_xp.text = ""
	var hp := ceili(maxf(hero.hp, 0.0))
	var mhp := ceili(maxf(hero.max_hp, 0.0))
	_hp.max_value = mhp
	_hp.value = hp
	_hp_text.text = "%d / %d" % [hp, mhp]
	# ability buttons: one per ability of the Captain's type or his skill-granted list
	for b in _ability_buttons:
		b.queue_free()
	_ability_buttons.clear()
	for ch in _ability_row.get_children():
		_ability_row.remove_child(ch)
		ch.queue_free()
	var keys := _ability_keys(battle, side, key)
	for k in range(keys.size()):
		var ab: Dictionary = GameData.ABILITIES[keys[k]]
		var btn := AbilityButton.new(ab.icon)
		btn.tooltip_text = ab.name
		var cb := func(i: int): ability_pressed.emit(i)
		btn.pressed.connect(cb.bind(k))
		_ability_row.add_child(btn)
		_ability_buttons.append(btn)
	_refresh_ability_buttons()


## Whether the card has a living Captain to show (the HUD hides it while paused or after the battle).
func has_captain() -> bool:
	if _battle == null or _side < 0:
		return false
	var hero := _battle.sim.sides[_side].hero
	return hero != null and not hero.dead


## Call every refresh while the Captain card shows: health and ability cooldowns follow the Battle.
func refresh_captain() -> void:
	if not visible or _battle == null or _side < 0:
		return
	var hero := _battle.sim.sides[_side].hero
	if hero == null or hero.dead:
		visible = false
		return
	visible = true
	var hp := ceili(maxf(hero.hp, 0.0))
	var mhp := ceili(maxf(hero.max_hp, 0.0))
	if not is_equal_approx(_hp.max_value, mhp):
		_hp.max_value = mhp
	_hp.value = hp
	_hp_text.text = "%d / %d" % [hp, mhp]
	_refresh_ability_buttons()


## The Captain's ability keys: the side's own list (type plus skills) or his type's.
func _ability_keys(battle: Battle, side: int, key: String) -> Array:
	var own: Array = battle.sim.sides[side].abilities
	return own if not own.is_empty() else GameData.UNITS[key].get("abilities", [])


func _refresh_ability_buttons() -> void:
	if _battle == null:
		return
	_auto.set_pressed_no_signal(_battle.sim.sides[_side].hero_auto)
	var hero := _battle.sim.sides[_side].hero
	var keys := _ability_keys(_battle, _side, hero.key)
	for i in _ability_buttons.size():
		var btn := _ability_buttons[i]
		var ab: Dictionary = GameData.ABILITIES[keys[i]]
		var wait := _battle.sim.ability_wait(_side, i)
		btn.disabled = wait > 0.0
		btn.wait = wait
		btn.wait_total = ab.wait
		btn.seconds.text = str(ceili(wait)) if wait > 0.0 else ""
		btn.tooltip_text = ab.name if wait <= 0.0 else "%s (%d s)" % [ab.name, ceili(wait)]
		btn.queue_redraw()


## A round ability button: its ink icon and a ready / waiting ring; the seconds left show while it waits.
class AbilityButton:
	extends Button
	var kind := ""
	var wait := -1.0
	var wait_total := 1.0
	var seconds: Label


	## The angle in radians the cooldown arc covers at `share` (0..1) of the wait left (BUG-08, QA-04: never more than TAU).
	static func sweep(share: float) -> float:
		return TAU * clampf(share, 0.0, 1.0)


	func _init(k: String) -> void:
		kind = k
		custom_minimum_size = Vector2.ONE * ABILITY
		focus_mode = Control.FOCUS_NONE
		seconds = Label.new()
		seconds.mouse_filter = Control.MOUSE_FILTER_IGNORE
		seconds.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		seconds.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		seconds.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		seconds.add_theme_font_override("font", UiTheme.font("bold"))
		seconds.add_theme_font_size_override("font_size", 16)
		seconds.add_theme_color_override("font_color", UiTheme.TEXT)
		seconds.add_theme_color_override("font_outline_color", Color.BLACK)
		seconds.add_theme_constant_override("outline_size", 4)
		add_child(seconds)


	func _draw() -> void:
		var s := size
		var centre := s * 0.5
		var r := minf(s.x, s.y) * 0.5 - 6.0
		if r <= 0.0:
			return
		var pen := UiTheme.TEXT if not disabled else Color(UiTheme.TEXT, 0.35)
		InkIcons.draw(self, Rect2(centre - Vector2(r, r), Vector2(r * 2.0, r * 2.0)), kind, pen)
		if wait > 0.0:
			var share := clampf(wait / wait_total, 0.0, 1.0)
			draw_arc(centre, r, -PI * 0.5, -PI * 0.5 + sweep(share), 32, Color(UiTheme.TEXT, 0.7), 4.0, true)
