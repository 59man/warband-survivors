class_name UnitStats
extends HBoxContainer
## The Space stat panel of a battle (phase 6 Task 3 and Ruling 3b, owner 2026-11-22: "like when you click a unit in Total War"):
## two parchment cards with iron frames at the left edge, above the command bar, so the middle of the battlefield stays
## clear: the Captain's (the side's hero, while he lives) and the troop card (one type). Each row is an ink symbol, a short
## label and the value. `rows` is the data (what applies in battle: the scaled hit points and damage of GameData.hp_of /
## dmg_of, the side's smithy in the armour, the damage bonuses from GameData.BEATS / ADV / DISADV, the band's
## formation), built only from GameData.UNITS and the sim, so a new troop type or class shows with no code. The panel only
## draws it. Mouse-transparent; text 18 px (the values bold); a long card (LONG_CARD rows) has smaller icons and a tighter line so the panel fits 1280x800.

const FX_ICONS := { # EFFECTS field to its ink icon (effect_icons)
	armour = "armour", dmg = "sword", dmg_taken = "heart", attack_speed = "clock", speed = "boots", reach = "reach", morale_loss = "flame",
}
const FX_WORDS := { # EFFECTS field to its words (effect_words)
	armour = "armour", dmg = "damage", dmg_taken = "damage taken", attack_speed = "attack speed", speed = "speed", reach = "reach", morale_loss = "morale lost",
}
const CARD_W := 300.0
const LABEL_W := 100.0
const ICON := 26.0
const FONT := 18
const HEAD_FONT := 20
const LONG_CARD := 11 # PLAY-18: a card with more rows than this is drawn compact (smaller icons, a tighter line) to fit 1280x800
const ICON_COMPACT := 20.0 # the text stays 18 px (test_panel_is_readable...); the icons and the line gap shrink instead
const GAP_COMPACT := -6 # line spacing of a compact row: 20 px a row instead of 26
const ALPHA := 0.88 # the parchment lets the ground show a little
const BOTTOM := 190 # the panel ends this far above the screen's bottom: clear of the command bar's plates and cards
const LEFT := 8

static var _short_re: RegEx # compiled once
var _signature := 0 # hash of the cards shown (0: none)
var _keys: Array[String] = []
var _captain_side := -1


## One Control that draws an ink icon.
class Icon:
	extends Control
	var kind := ""
	var colour := Color.GRAY


	func _init(k: String, c: Color, px := 36.0) -> void:
		kind = k
		colour = c
		custom_minimum_size = Vector2(px, px)
		mouse_filter = Control.MOUSE_FILTER_IGNORE


	func _draw() -> void:
		InkIcons.draw(self, Rect2(Vector2.ZERO, size), kind, colour)


## A health bar: filled to `share` in blood red on dark parchment, `text` ("current / full") written inside it.
class HealthBar:
	extends Control
	var share := 1.0
	var text := ""


	func _init(s: float, t: String) -> void:
		share = s
		text = t
		custom_minimum_size = Vector2(130, 24)
		mouse_filter = Control.MOUSE_FILTER_IGNORE


	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Ink.PAPER_DARK)
		draw_rect(Rect2(Vector2.ZERO, Vector2(size.x * share, size.y)), Color(UiTheme.BLOOD, 0.75))
		draw_rect(Rect2(Vector2.ZERO, size), Ink.INK, false, 2.0)
		var f := UiTheme.font("bold")
		var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT).x
		draw_string(f, Vector2((size.x - w) / 2.0, size.y - 5.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT, UiTheme.TEXT)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	add_theme_constant_override("separation", 6)
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	offset_left = LEFT
	offset_bottom = -BOTTOM
	grow_horizontal = Control.GROW_DIRECTION_END
	grow_vertical = Control.GROW_DIRECTION_BEGIN


## `hp` (>= 0) is the average current health of the men the card is about (their `hp`, not scaled again): the Health row then
## reads "current / full" and carries the filled share as a 4th entry, which the card draws as a bar.
## The [label, value, symbol] rows for troop type `key` of side `side` in `sim`: what applies in battle, no drawing; the
## symbol is an InkIcons kind. The first row is the men (not for the Captain): "Selected / army" (`selected` of them
## picked, of those alive) when `selected` is 0 or more, else "Alive / start". Melee and ranged damage are separate rows
## (ranged only for a ranged unit), then "Dmg vs <class>" for every class this one beats ("+") or is beaten by ("-"),
## from GameData.BEATS and the unit's own `vs`, on the damage the unit deals (the shot for a ranged unit); then a "Brace",
## a "Shield", a "Cleave", a "Called" (summoned) and a "Martyr" row for a unit with that trait, then "Spell" (a mage), "Engine", "Walls", "Roof", "Gate dmg" and "Ladders"
## rows for a siege troop; "Tier" and "Kind" (its subclass) follow the Class row. The formation row is there for a type
## that stands in a band.
static func rows(key: String, side: int, sim: BattleSim, selected := -1, hp := -1.0) -> Array:
	var u: SimUnit = sim.sides[side].hero if side < sim.sides.size() else null
	if u == null or u.key != key: # else the hero himself, with what his level, skills and gear give
		u = SimUnit.from_data(key, side, Vector2.ZERO, 0)
		sim.apply_weather(u) # the troop as it fights in this battle's weather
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
	var out: Array = []
	if u.cls != "hero":
		out.append(
			["Selected / army", "%d / %d" % [selected, alive], "shape_line"] if selected >= 0
			else ["Alive / start", "%d / %d" % [alive, total], "shape_line"]
		)
	if hp >= 0.0: # the men's average current health: a bar of it over full health, "current / full" inside (4th entry: the share)
		out.append(["Health", "%d / %d" % [roundi(hp), roundi(u.max_hp)], "heart", clampf(hp / u.max_hp, 0.0, 1.0)])
	else:
		out.append(["Health", str(roundi(u.max_hp)), "heart"])
	if u.ranged:
		out.append(["Ranged", _n(u.dmg), "bow"])
		if u.melee_dmg > 0.0:
			out.append(["Melee", _n(u.melee_dmg), "sword"])
	else:
		out.append(["Melee", _n(u.dmg), "sword"])
	var casts: bool = GameData.UNITS[key].has("spell") # a spell passes armour and the class counters: those rows would only mislead, and its words need the room
	if not casts:
		out.append(["Pierce", "pierces %d" % u.pierce if u.pierce > 0 else "0", "pierce"])
	var armour := str(u.armour + smithy) + (" (smithy +%d)" % smithy if smithy > 0 else "")
	out.append(["Armour", armour, "shield"])
	out.append(["Reach", _n(u.reach) + " m" + (", min " + _n(u.min_reach) if u.min_reach > 0.0 else ""), "reach"])
	if u.ammo >= 0:
		out.append(["Shots", str(u.ammo) + " in a battle", "reach"])
	out.append(["Speed", _n(u.speed) + " m/s", "boots"])
	out.append(["Every", _n(u.attack_time) + " s", "clock"])
	if u.max_morale > 0.0:
		out.append(["Morale", str(roundi(u.max_morale)) + (", crumbles" if u.breaks == "crumble" else ""), "flame"])
	if not casts:
		out.append(["Charge", "+%d on the first hit" % roundi(Combat.charge_extra(u)) if Combat.charge_extra(u) > 0.0 else "none", "charge"])
	out.append(["Class", GameData.GROUP_NAMES.get(u.cls, "Hero" if u.cls == "hero" else u.cls.capitalize()), "crown" if u.cls == "hero" else "helm"])
	var d: Dictionary = GameData.UNITS[key]
	if d.has("tier"):
		out.append(["Tier", "%d, %s" % [d.tier, "called" if d.get("summoned", false) else "hired" if d.tier == 1 else "promoted"], "banner"])
		out.append(["Kind", String(d.get("sub", "")).capitalize(), "helm"])
	var vs_rows: Array[String] = []
	vs_rows.assign(GameData.BEATS.get(u.cls, [])) # classes it beats, then the ones that beat it, then the rest of its `vs`
	for c: String in GameData.BEATS:
		if u.cls in GameData.BEATS[c]:
			vs_rows.append(c)
	for c: String in u.vs:
		if not c in vs_rows:
			vs_rows.append(c)
	for c in [] if casts or u.engine else vs_rows: # a spell passes the class counters, an engine hits gates only
		var m: float = GameData.ADV if c in GameData.BEATS.get(u.cls, []) else (GameData.DISADV if u.cls in GameData.BEATS.get(c, []) else 1.0)
		var gain: float = u.dmg * (m * u.vs.get(c, 1.0) - 1.0)
		out.append(["Dmg vs " + GameData.GROUP_NAMES[c], ("+" if gain > 0.0 else "-") + _n(absf(gain)), "up" if gain > 0.0 else "down"])
	if u.brace:
		out.append(["Brace", "also while walking", "hold"])
	if u.shield:
		out.append(["Shield", "arrows from the front x" + _n(GameData.SHIELD_RANGED_IN), "shield"])
	if u.cleave > 1:
		out.append(["Cleave", "hits up to %d foes" % u.cleave, "sword"])
	if u.summoned:
		out.append(["Called", "never a loss, never routs", "skull"])
	if u.martyr:
		out.append(["Martyr", "heals cost it health", "heart"])
	if d.has("spell"):
		out.append(["Craft" if GameData.SPELLS[d.spell].get("craft", false) else "Spell", GameData.SPELLS[d.spell].name, d.get("icon", "flame")])
	if d.get("engine", false):
		out.append(["Engine", engine_words(d), "ram"])
	if d.get("breaks_walls", false):
		out.append(["Walls", "breaks them", "ram"])
	if d.get("ranged_in", 1.0) != 1.0:
		out.append(["Roof", "arrows x" + String.num(d.ranged_in, 2), "shield"])
	if d.get("gate_mult", 1.0) != 1.0:
		out.append(["Gate dmg", "x" + _n(d.gate_mult), "sword"])
	if d.get("ladder_work", 1.0) != 1.0:
		out.append(["Ladders", "counts as %s men" % _n(d.ladder_work), "ladder"])
	var best := ""
	for s: String in shapes:
		if best == "" or shapes[s] > shapes[best]:
			best = s
	if best != "":
		out.append(["Formation", GameData.SHAPES[best].name, "shape_" + best])
	return out


## "casts Ash storm by itself, every 7 s"; "" for a troop with no spell. Nobody aims a spell, so the words say it.
static func spell_words(key: String) -> String:
	var d: Dictionary = GameData.UNITS[key]
	if not d.has("spell"):
		return ""
	var sp: Dictionary = GameData.SPELLS[d.spell]
	return _short("%s %s by itself, every %s s" % ["does" if sp.get("craft", false) else "casts", sp.name, _n(d.attack_time)])


## What an effect (EFFECTS key) does, from its numbers: "+2 armour, x0.5 morale lost".
static func effect_words(key: String) -> String:
	var e: Dictionary = GameData.EFFECTS[key]
	var out: Array[String] = []
	for f: String in FX_WORDS:
		if e.has(f):
			out.append(("+%s armour" % _n(e[f])) if f == "armour" else "x%s %s" % [String.num(e[f], 2), FX_WORDS[f]])
	return _short(", ".join(out))


## The same for the icon panel: [icon, "+2" or "-50% lost", whether it is good for the man] per number.
static func effect_icons(key: String) -> Array:
	var out: Array = []
	for f: String in FX_ICONS:
		var v: float = GameData.EFFECTS[key].get(f, 0.0 if f == "armour" else 1.0)
		var change := v if f == "armour" else (v - 1.0) * 100.0
		if is_zero_approx(change):
			continue
		var harm: bool = f in ["dmg_taken", "morale_loss"] # more of these is worse
		var words := ("%+d" % roundi(change)) + ("" if f == "armour" else "%") + String({ dmg_taken = " taken", morale_loss = " lost" }.get(f, ""))
		out.append([FX_ICONS[f], words, (change > 0.0) != harm])
	return out


## What troop `key` counts as for the bonuses, and which classes it is strong and weak against (owner 2026-12-23: nobody could
## tell for a giant): [icon, words, 1 good / -1 bad / 0] each. A mage's spell and an engine's blow know no classes.
static func class_icons(key: String) -> Array:
	var d: Dictionary = GameData.UNITS[key]
	if not GameData.GROUP_NAMES.has(d.cls):
		return []
	var group: String = GameData.GROUP_NAMES[d.cls]
	var out: Array = [["helm", ("Giant, counts as " + group.to_lower()) if GameData.rig_of(key) == "giant" and not d.get("engine", false) else group, 0]]
	var weak: Array[String] = []
	for c: String in GameData.BEATS:
		var m: float = GameData.ADV if c in GameData.BEATS.get(d.cls, []) else (GameData.DISADV if d.cls in GameData.BEATS[c] else 1.0)
		m *= d.get("vs", { }).get(c, 1.0)
		if m > 1.0 and not d.has("spell") and not d.get("engine", false):
			out.append(["up", "+%d%% on %s" % [roundi((m - 1.0) * 100.0), GameData.GROUP_NAMES[c].to_lower()], 1])
		if d.cls in GameData.BEATS[c]:
			weak.append(GameData.GROUP_NAMES[c].to_lower())
	for w in weak:
		out.append(["down", "weak to " + w, -1])
	return out


## role_words for the icon panel: [icon, words] each.
static func role_icons(key: String) -> Array:
	var d: Dictionary = GameData.UNITS[key]
	var out: Array = []
	if int(d.get("cleave", 1)) > 1:
		out.append(["sword", "hits %d" % d.cleave])
	if d.get("engine", false):
		out.append(["ram", engine_words(d)])
	elif float(d.get("gate_mult", 1.0)) > 1.0:
		out.append(["ram", "batters gates"])
	if d.get("no_climb", false):
		out.append(["ladder", "never"])
	return out


## What the spell of troop `key` has done in this battle, from Battle.spell_sums: "Healed 340 health so far"; "" before the first.
static func spell_done(key: String, sum: Array) -> String:
	if sum.is_empty():
		return ""
	match GameData.SPELLS[GameData.UNITS[key].spell].kind:
		"heal":
			return "Healed %d health so far" % roundi(sum[1])
		"area":
			return "Dealt %d damage so far" % roundi(sum[1])
		"summon":
			return "Called %d so far" % roundi(sum[1])
	return "Cast %d %s so far" % [sum[0], "time" if sum[0] == 1 else "times"]


## What troop `key` does in a few numbers, before any battle: "125 health, 9 damage, 3 armour, 1.2 m reach, 7 m/s, strong
## against Cavalry, weak against Archers" (the counters of BEATS and the unit's own `vs`; not for a mage or an engine).
static func facts(key: String) -> String:
	var u := SimUnit.from_data(key, 0, Vector2.ZERO, 0)
	var d: Dictionary = GameData.UNITS[key]
	var out: Array[String] = [
		"%s health" % _n(roundf(u.max_hp)), "%s damage" % _n(u.dmg), "%d armour" % u.armour,
		"%s m %s" % [_n(u.reach), "range" if u.ranged else "reach"], "%s m/s" % _n(u.speed),
	]
	if d.has("spell"):
		out.append(spell_words(key))
	elif not u.engine:
		for word: String in ["strong", "weak"]:
			var foes: Array[String] = []
			for c: String in GameData.BEATS:
				var m: float = GameData.ADV if c in GameData.BEATS.get(u.cls, []) else (GameData.DISADV if u.cls in GameData.BEATS[c] else 1.0)
				m *= u.vs.get(c, 1.0)
				if (m > 1.0) if word == "strong" else (m < 1.0):
					foes.append(GameData.GROUP_NAMES[c])
			if not foes.is_empty():
				var last: String = foes.pop_back()
				out.append("%s against %s" % [word, last if foes.is_empty() else ", ".join(foes) + " and " + last])
	var role := role_words(key)
	if role != "":
		out.append(role)
	return _short(", ".join(out))


## What an engine of data block `d` hits.
static func engine_words(d: Dictionary) -> String:
	return "hits towers, walls, then gates" if d.reach >= GameData.RANGED_REACH else "hits gates only"


## What sets a troop apart in a fight beyond its numbers, from its data: "hits 3 men at a blow, batters gates, too big for ladders".
static func role_words(key: String) -> String:
	var d: Dictionary = GameData.UNITS[key]
	var out: Array[String] = []
	if d.has("volley"):
		out.append("fires %d barrels at once, not over your own men" % d.volley.barrels)
	if d.get("salvo", false):
		out.append("shoots rank by rank")
	if d.has("splash") and not d.get("engine", false): # an engine says it itself below
		out.append("its shot bursts among them")
	if d.get("powder", false):
		out.append("may misfire in rain")
	if int(d.get("cleave", 1)) > 1:
		out.append("hits %d men at a blow" % d.cleave)
	if float(d.get("gate_mult", 1.0)) > 1.0:
		out.append("batters gates")
	if d.get("engine", false):
		out.append(engine_words(d) + ", never men" if not d.has("splash") else engine_words(d) + ", and the men by them")
	if d.get("no_climb", false):
		out.append("too big for ladders")
	return ", ".join(out)


## "+5.0 dmg vs Cavalry": the "Dmg vs" row of `key` for class name `cls_name` as a sentence ("" when it has none).
static func vs_text(key: String, sim: BattleSim, cls_name: String) -> String:
	for r: Array in rows(key, 0, sim):
		if r[0] == "Dmg vs " + cls_name:
			return "%s%s dmg vs %s" % [r[1].substr(0, 1), r[1].substr(1), cls_name]
	return ""


## The words of the spell of `key` (its SPELLS desc, capitalised), "" for a troop without one: the card prints them under the rows.
static func spell_text(key: String) -> String:
	var sp: String = GameData.UNITS[key].get("spell", "")
	return "" if sp == "" else GameData.SPELLS[sp].name + ": " + GameData.SPELLS[sp].desc


static func _n(v: float) -> String:
	return String.num(v, 1)


## Shows the cards: the troop card for type `troop` of `side` (empty: none; `picked` of its men selected, -1: alive / start)
## and the Captain's card of side `captain_side` while that side's hero lives (-1: none); `colour` is the troop side's
## colour for the icon. Rebuilds only when what it would show changed. With neither card it hides.
func show_cards(troop: String, side: int, picked: int, captain_side: int, sim: BattleSim, colour: Color, troop_hp := -1.0) -> void:
	var hero: SimUnit = sim.sides[captain_side].hero if captain_side >= 0 and captain_side < sim.sides.size() else null
	if hero == null or hero.dead:
		captain_side = -1
	var cards: Array = [] # [key, rows, colour], the Captain first
	if captain_side >= 0:
		cards.append([hero.key, rows(hero.key, captain_side, sim, -1, hero.hp), colour])
	if troop != "":
		cards.append([troop, rows(troop, side, sim, picked, troop_hp), colour])
	if cards.is_empty():
		hide_cards()
		return
	_keys.clear()
	for c: Array in cards:
		_keys.append(c[0])
	_captain_side = captain_side
	visible = true
	var sig := hash(cards) # the values, not their text (OPT-33)
	if sig == _signature:
		return
	_signature = sig
	for c in get_children():
		remove_child(c)
		c.queue_free()
	for c: Array in cards:
		add_child(_card(c[0], c[1], c[2]))


func hide_cards() -> void:
	visible = false
	_signature = 0
	_keys.clear()
	_captain_side = -1


## The keys of the shown cards, left to right (the hero's first).
func keys() -> Array[String]:
	return _keys


## The side whose Captain card is shown, -1 when there is none.
func captain_side() -> int:
	return _captain_side


## "75.0 m, min 4.0" as "75 m, min 4": the cards are narrow.
static func _short(v: String) -> String:
	if _short_re == null:
		_short_re = RegEx.create_from_string("(\\d)\\.0(?!\\d)")
	return _short_re.sub(v, "$1", true)


func _card(key: String, rs: Array, colour: Color) -> Control:
	var card := PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.custom_minimum_size = Vector2(CARD_W, 0)
	card.size_flags_vertical = Control.SIZE_SHRINK_END
	var sb := UiTheme.box(Ink.PAPER, UnitCard.STEADY, 3)
	sb.bg_color.a = ALPHA
	sb.set_content_margin_all(8)
	card.add_theme_stylebox_override("panel", sb)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 0)
	card.add_child(col)
	var compact := rs.size() > LONG_CARD
	var icon_px := ICON_COMPACT if compact else ICON
	var font_px := FONT
	var gap := GAP_COMPACT if compact else 0
	var d: Dictionary = GameData.UNITS[key]
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_theme_constant_override("separation", 8)
	head.add_child(Icon.new(d.get("icon", ""), colour, 30.0 if compact else 36.0))
	var n := _text(d.name, HEAD_FONT, UiTheme.BLOOD, "head")
	n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(n)
	col.add_child(head)
	for r: Array in rs:
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 8)
		var ic := Icon.new(r[2], Ink.INK, icon_px)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(ic)
		var lab := _text(r[0], font_px, UiTheme.INK_DIM, "body", gap)
		lab.custom_minimum_size = Vector2(LABEL_W, 0)
		lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lab)
		if r.size() > 3: # a bar with its words inside
			var bar := HealthBar.new(r[3], r[1])
			bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(bar)
			lab.size_flags_horizontal = Control.SIZE_FILL
		else:
			var val := _text(_short(r[1]), font_px, UiTheme.BLOOD if r[2] == "down" else UiTheme.INK, "bold", gap)
			val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			row.add_child(val)
		col.add_child(row)
	var words := spell_text(key)
	if words != "":
		var w := _text(words, font_px, UiTheme.INK_DIM)
		w.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		w.custom_minimum_size = Vector2(CARD_W - 16.0, 0)
		col.add_child(w)
	return card


func _text(s: String, size: int, colour: Color, font := "body", spacing := 0) -> Label:
	var l := Label.new()
	l.add_theme_constant_override("line_spacing", spacing)
	l.text = s
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", UiTheme.font(font))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", colour)
	return l
