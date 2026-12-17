class_name HeroCard
extends PanelContainer
## The bottom-left card of the campaign screen: the selected army's hero (face, name, type, level, xp, moves bar) and a
## gold star when a skill pick waits. `open_hero` is emitted when the person asks for the hero panel. An army without a
## hero shows nothing here.

signal open_hero

const FACE := 64.0 # the face picture
const STAR := 14.0 # the gold star that marks a pending level pick
const BAR_H := 6.0

var _c: Campaign
var _id := -1

var _face: TextureRect
var _name: Label
var _type: Label
var _level: Label
var _xp: Label
var _bar_bg: ColorRect
var _bar: ColorRect
var _star: TextureRect # the gold star texture, shown when a pick waits
var _hero_button: Button


func _init() -> void:
	theme = UiTheme.make()
	add_theme_constant_override("separation", 6)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	add_child(head)
	_face = TextureRect.new()
	_face.custom_minimum_size = Vector2(FACE, FACE)
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	head.add_child(_face)
	_name = UiTheme.heading(head, "")
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_star = TextureRect.new()
	_star.custom_minimum_size = Vector2(STAR, STAR)
	_star.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_star.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_star.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	head.add_child(_star)
	_type = UiTheme.label(self, "", 18, UiTheme.INK_DIM)
	_level = UiTheme.label(self, "", 18, UiTheme.BLOOD)
	_level.add_theme_font_override("font", UiTheme.font("bold"))
	_xp = UiTheme.label(self, "", 18, UiTheme.INK_DIM)
	var bar_row := Control.new()
	bar_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar_row.custom_minimum_size = Vector2(0, BAR_H)
	add_child(bar_row)
	_bar_bg = ColorRect.new()
	_bar_bg.color = Ink.PAPER_DARK
	_bar_bg.custom_minimum_size = Vector2(0, BAR_H)
	_bar_bg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar_row.add_child(_bar_bg)
	_bar = ColorRect.new()
	_bar.color = Ink.INK
	_bar.custom_minimum_size = Vector2(0, BAR_H)
	_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar_row.add_child(_bar)
	var acts := HBoxContainer.new()
	acts.add_theme_constant_override("separation", 8)
	add_child(acts)
	_hero_button = UiTheme.button(acts, "Hero panel", Vector2(0, 36))
	_hero_button.focus_mode = Control.FOCUS_NONE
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
	_type.text = String(GameData.UNITS[type_key].get("name", ""))
	_level.text = "Level %d" % int(rec.get("level", 1))
	_xp.text = _xp_text(rec)
	var tex: Texture2D = _portrait(type_key)
	_face.texture = tex
	if tex == null:
		_face.modulate = _c.faction_colour(_c.state.current)
	else:
		_face.modulate = Color.WHITE
	var lvl := int(rec.get("level", 1))
	var top := CampaignData.HERO_XP.size()
	var lo := int(CampaignData.HERO_XP[mini(lvl - 1, top - 1)])
	var hi := int(CampaignData.HERO_XP[mini(lvl, top - 1)])
	var share := 1.0 if hi <= lo else clampf(float(int(rec.get("xp", 0)) - lo) / float(hi - lo), 0.0, 1.0)
	_bar.custom_minimum_size = Vector2(0, BAR_H)
	# the fill width is set via modulate-free scale: use the rect size fraction
	_star.visible = int(rec.get("pending", 0)) > 0
	# moves bar: the army's points left
	var a: Dictionary = _c.state.armies[_c.army_index(id)]
	var pts := float(a.get("points", 0.0))
	var max_pts := _c.army_points(a)
	share = clampf(max_pts <= 0.0 and 1.0 or pts / max_pts, 0.0, 1.0)
	_bar.size = Vector2(bar_row_size().x * share, BAR_H)
	_star.texture = _star_texture()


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
	return "%d / %d xp" % [int(rec.get("xp", 0)), hi]


## The width available for the moves bar fill.
func bar_row_size() -> Vector2:
	var row: Control = _bar.get_parent() as Control
	return row.size


## The gold star texture (rendered once and cached).
func _star_texture() -> Texture2D:
	if _star_cache != null:
		return _star_cache
	var img := Image.create(STAR, STAR, true, Image.FORMAT_RGBA8)
	var centre := Vector2(STAR * 0.5, STAR * 0.5)
	var r := STAR * 0.4
	for y in range(STAR):
		for x in range(STAR):
			var p := Vector2(x, y)
			if p.distance_to(centre) <= r:
				img.set_pixel(x, y, UiTheme.GOLD)
	var tex := ImageTexture.create_from_image(img)
	_star_cache = tex
	return tex


# ---- button accessors (tests) ----

func hero_button() -> Button:
	return _hero_button


var _star_cache: Texture2D = null
