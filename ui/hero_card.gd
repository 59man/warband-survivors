class_name HeroCard
extends PanelContainer
## The bottom-left card of the campaign screen: the selected army's hero (face, name, type and level, xp, moves bar) and a
## gold mark when a skill pick waits. `open_hero` is emitted when the person asks for the full hero panel (skills, gear,
## dismiss). An army without a hero shows nothing here. Until Task 5's portraits exist the face is a helm symbol.

signal open_hero

const FACE := 72.0 # the face picture
const STAR := 18.0 # the gold mark of a pending level pick

var _c: Campaign
var _id := -1

var _face: TextureRect
var _face_icon: Ink.Symbol # shown while the hero type has no portrait
var _name: Label
var _type: Label
var _xp: Label
var _moves: ProgressBar
var _moves_text: Label
var _star: Ink.Symbol
var _hero_button: Button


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
	_face = TextureRect.new()
	_face.set_anchors_preset(Control.PRESET_FULL_RECT)
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.add_child(_face)
	_face_icon = Ink.Symbol.new("helm", UiTheme.DIM, FACE - 20.0)
	_face_icon.position = Vector2(10, 10)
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
	var moves_row := HBoxContainer.new()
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
	var type_key := String(rec.get("type", ""))
	_name.text = String(rec.get("name", ""))
	_type.text = "%s, level %d" % [String(GameData.UNITS[type_key].get("name", "")), int(rec.get("level", 1))]
	_xp.text = _xp_text(rec)
	var tex: Texture2D = _portrait(type_key)
	_face.texture = tex
	_face_icon.visible = tex == null
	_star.visible = int(rec.get("pending", 0)) > 0
	var a: Dictionary = _c.state.armies[_c.army_index(id)]
	var max_pts := _c.army_points(a)
	var pts := float(a.get("points", 0.0))
	_moves.value = clampf(pts / max_pts, 0.0, 1.0) if max_pts > 0.0 else 0.0
	_moves_text.text = "%d / %d" % [floori(pts), floori(max_pts)]


## The hero's face picture (Task 5's portrait) or null when none exists yet.
func _portrait(type_key: String) -> Texture2D:
	var path := "res://assets/ui/portraits/%s.png" % type_key
	if FileAccess.file_exists(path):
		return load(path)
	return null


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


func hero_button() -> Button:
	return _hero_button
