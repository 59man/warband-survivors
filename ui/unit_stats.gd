class_name UnitStats
extends PanelContainer
## The Space stat panel of a battle (phase 6 Task 3, owner 2026-11-22: "like when you click a unit in Total War"): one
## column per troop type, a parchment panel with an iron frame standing above the command bar. `rows` is the data (what
## applies in battle: the scaled hit points and damage of GameData.hp_of / dmg_of, the side's smithy in the armour, the
## band's formation), built only from GameData.UNITS and the sim, so a new troop type shows with no code. The panel only
## draws it. Mouse-transparent; text 18 px and up (the values bold).

const MAX_COLUMNS := 4
const COLUMN_W := 292.0
const LABEL_W := 124.0
const FONT := 18
const HEAD_FONT := 22
const BOTTOM := 190 # the panel ends this far above the screen's bottom: clear of the command bar's plates and cards

var _columns: HBoxContainer
var _signature := ""
var _keys: Array[String] = []


## One Control that draws a troop's ink icon.
class Icon:
	extends Control
	var kind := ""
	var colour := Color.GRAY


	func _init(k: String, c: Color) -> void:
		kind = k
		colour = c
		custom_minimum_size = Vector2(40, 40)
		mouse_filter = Control.MOUSE_FILTER_IGNORE


	func _draw() -> void:
		InkIcons.draw(self, Rect2(Vector2.ZERO, size), kind, colour)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	var sb := UiTheme.box(Ink.PAPER, UnitCard.STEADY, 3)
	sb.set_content_margin_all(12)
	add_theme_stylebox_override("panel", sb)
	_columns = HBoxContainer.new()
	_columns.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_columns.add_theme_constant_override("separation", 20)
	add_child(_columns)
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	offset_top = -BOTTOM
	offset_bottom = -BOTTOM
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BEGIN


## The [label, value] pairs for troop type `key` of side `side` in `sim`: what applies in battle, no drawing. The first
## row is the men alive over the men the side started with; the formation row is there for a type that stands in a band.
static func rows(key: String, side: int, sim: BattleSim) -> Array:
	var d: Dictionary = GameData.UNITS[key]
	var u := SimUnit.from_data(key, side, Vector2.ZERO, 0)
	var smithy: int = sim.sides[side].smithy if not u.structure and side < sim.sides.size() else 0
	var alive := 0
	var total := 0
	var shapes := { }
	for o in sim.units:
		if o.key == key and o.side == side:
			total += 1
			if not o.dead:
				alive += 1
				if o.band != -1:
					shapes[o.shape] = shapes.get(o.shape, 0) + 1
	var out: Array = [["Men", "%d / %d" % [alive, total]]]
	out.append(["Health", str(roundi(u.max_hp))])
	var dmg := _n(u.dmg)
	if u.melee_dmg > 0.0:
		dmg += ", melee " + _n(u.melee_dmg)
	elif u.cls == "rng":
		dmg += " shot"
	out.append(["Damage", dmg])
	out.append(["Attacks every", _n(u.attack_time) + " s"])
	out.append(
		["Reach", _n(u.reach) + " m" + (", min " + _n(u.min_reach) if u.min_reach > 0.0 else "")]
	)
	out.append(["Speed", _n(u.speed) + " m/s"])
	var armour := str(u.armour + smithy) + (" (smithy +%d)" % smithy if smithy > 0 else "")
	out.append(["Armour", armour])
	if u.max_morale > 0.0:
		out.append(
			["Morale", str(roundi(u.max_morale)) + (", crumbles" if u.breaks == "crumble" else "")]
		)
	out.append(["Charge", "x" + _n(u.charge) if u.charge > 1.0 else "none"])
	out.append(["Class", GameData.GROUP_NAMES.get(
				u.cls,
				"Captain" if u.cls == "hero" else u.cls.capitalize(),
			)])
	if GameData.BEATS.has(u.cls):
		out.append(["Strong against", GameData.GROUP_NAMES[GameData.BEATS[u.cls]]])
		out.append(["Weak against", GameData.GROUP_NAMES[GameData.BEATS.find_key(u.cls)]])
	var best := ""
	for s: String in shapes:
		if best == "" or shapes[s] > shapes[best]:
			best = s
	if best != "":
		out.append(["Formation", GameData.SHAPES[best].name])
	return out


static func _n(v: float) -> String:
	return String.num(v, 1)


## Shows one column per entry of `keys` (troop type keys of `side`), `colour` the side's colour for the icon. Rebuilds
## only when what it would show changed. An empty list hides the panel.
func show_columns(keys: Array[String], side: int, sim: BattleSim, colour: Color) -> void:
	if keys.is_empty():
		hide_columns()
		return
	var all: Array = []
	for k in keys:
		all.append(rows(k, side, sim))
	var sig := "%d %s %s" % [side, keys, all]
	_keys = keys.duplicate()
	visible = true
	if sig == _signature:
		return
	_signature = sig
	for c in _columns.get_children():
		_columns.remove_child(c)
		c.queue_free()
	for i in keys.size():
		_columns.add_child(_column(keys[i], all[i], colour))


func hide_columns() -> void:
	visible = false
	_signature = ""
	_keys.clear()


## The troop type keys of the shown columns, left to right.
func keys() -> Array[String]:
	return _keys


func _column(key: String, rows_: Array, colour: Color) -> Control:
	var d: Dictionary = GameData.UNITS[key]
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.custom_minimum_size = Vector2(COLUMN_W, 0)
	col.add_theme_constant_override("separation", 2)
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_theme_constant_override("separation", 8)
	head.add_child(Icon.new(d.get("icon", ""), colour))
	head.add_child(_text(d.name, HEAD_FONT, UiTheme.BLOOD, "head"))
	col.add_child(head)
	var grid := GridContainer.new()
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 0)
	for r: Array in rows_:
		var l := _text(r[0], FONT, UiTheme.INK_DIM)
		l.custom_minimum_size = Vector2(LABEL_W, 0)
		grid.add_child(l)
		grid.add_child(_text(r[1], FONT, UiTheme.INK, "bold"))
	col.add_child(grid)
	return col


func _text(s: String, size: int, colour: Color, font := "body") -> Label:
	var l := Label.new()
	l.text = s
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", UiTheme.font(font))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", colour)
	return l
