class_name UnitStats
extends PanelContainer
## The Space stat panel of a battle (phase 6 Task 3, owner 2026-11-22: "like when you click a unit in Total War"): one
## shared label column and a narrow value column per troop type (at most four), a parchment card with an iron frame at
## the left edge, above the command bar, so the middle of the battlefield stays clear. `rows` is the data (what
## applies in battle: the scaled hit points and damage of GameData.hp_of / dmg_of, the side's smithy in the armour, the
## band's formation), built only from GameData.UNITS and the sim, so a new troop type shows with no code. The panel only
## draws it. Mouse-transparent; text 18 px and up (the values bold).

const MAX_COLUMNS := 4
const LABEL_W := 134.0
const VALUE_W := 84.0
const FONT := 18
const HEAD_FONT := 20
const ALPHA := 0.88 # the parchment lets the ground show a little
const BOTTOM := 190 # the panel ends this far above the screen's bottom: clear of the command bar's plates and cards
const LEFT := 8

var _grid: GridContainer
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
		custom_minimum_size = Vector2(36, 36)
		mouse_filter = Control.MOUSE_FILTER_IGNORE


	func _draw() -> void:
		InkIcons.draw(self, Rect2(Vector2.ZERO, size), kind, colour)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	var sb := UiTheme.box(Ink.PAPER, UnitCard.STEADY, 3)
	sb.bg_color.a = ALPHA
	sb.set_content_margin_all(10)
	add_theme_stylebox_override("panel", sb)
	_grid = GridContainer.new()
	_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 0)
	add_child(_grid)
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	offset_left = LEFT
	offset_bottom = -BOTTOM
	grow_horizontal = Control.GROW_DIRECTION_END
	grow_vertical = Control.GROW_DIRECTION_BEGIN


## The [label, value] pairs for troop type `key` of side `side` in `sim`: what applies in battle, no drawing. The first
## row is the men: "Selected / army" (`selected` of them picked, of those alive) when `selected` is 0 or more, else
## "Alive / start" (the men alive over the men the side started with). The formation row is there for a type that
## stands in a band.
static func rows(key: String, side: int, sim: BattleSim, selected := -1) -> Array:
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
	var out: Array = [["Selected / army", "%d / %d" % [selected, alive]]] if selected >= 0 else [["Alive / start", "%d / %d" % [alive, total]]]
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


## Shows one column per entry of `keys` (troop type keys of `side`), `colour` the side's colour for the icon. `picked`
## (type key to men selected) turns the men row into "selected / in army"; empty (the hovered type) shows alive / start.
## Rebuilds only when what it would show changed. An empty list hides the panel.
func show_columns(keys: Array[String], side: int, sim: BattleSim, colour: Color, picked := { }) -> void:
	if keys.is_empty():
		hide_columns()
		return
	var all: Array = []
	for k in keys:
		all.append(rows(k, side, sim, picked.get(k, 0) if not picked.is_empty() else -1))
	var sig := "%d %s %s" % [side, keys, all]
	_keys = keys.duplicate()
	visible = true
	if sig == _signature:
		return
	_signature = sig
	for c in _grid.get_children():
		_grid.remove_child(c)
		c.queue_free()
	_grid.columns = keys.size() + 1
	_grid.add_child(Control.new()) # the corner above the label column
	for k in keys:
		_grid.add_child(_head(k, colour))
	var labels: Array[String] = [] # the union of the rows' labels, in the order they first appear
	for r: Array in all:
		for row: Array in r:
			if not labels.has(row[0]):
				labels.append(row[0])
	for l in labels:
		var lab := _text(l, FONT, UiTheme.INK_DIM)
		lab.custom_minimum_size = Vector2(LABEL_W, 0)
		_grid.add_child(lab)
		for r: Array in all:
			var v := "-"
			for row: Array in r:
				if row[0] == l:
					v = _short(row[1])
			var cell := _text(v, FONT, UiTheme.INK, "bold")
			cell.custom_minimum_size = Vector2(VALUE_W, 0)
			_grid.add_child(cell)


func hide_columns() -> void:
	visible = false
	_signature = ""
	_keys.clear()


## The troop type keys of the shown columns, left to right.
func keys() -> Array[String]:
	return _keys


## "75.0 m, min 4.0" as "75 m, min 4": the panel is narrow.
static func _short(v: String) -> String:
	var re := RegEx.create_from_string("(\\d)\\.0(?!\\d)")
	return re.sub(v, "$1", true)


func _head(key: String, colour: Color) -> Control:
	var d: Dictionary = GameData.UNITS[key]
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 0)
	var icon := Icon.new(d.get("icon", ""), colour)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(icon)
	var n := _text(d.name, HEAD_FONT, UiTheme.BLOOD, "head")
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(n)
	return col


func _text(s: String, size: int, colour: Color, font := "body") -> Label:
	var l := Label.new()
	l.text = s
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", UiTheme.font(font))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", colour)
	return l
