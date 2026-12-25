class_name ArmyBuilder
extends Control
## The quick battle builder (phase 7 Ruling 20), opened from the quick battle menu: each of two sides picks a faction (all of
## them), who plays it (a person on one side at most, or the computer) and spends its own gold budget on troop cards. A click
## buys one whole regiment (Regiments.size_of men) at Campaign.unit_value a man; a right click (or Delete on a
## focused card) sells one. Ground is a CampaignData.GROUND kind or a siege: the second side holds a town and pays its wall
## and towers (the defender faction's CampaignData.building levels), the first pays its ladders (QUICK_LADDER_PRICE). A battle holds at most
## GameData.MAX_BATTLE_UNITS men (a Captain counts). The state and its rules are plain members, the screen follows them.
## Mouse and keyboard only (docs/decisions.md "Gamepad deferred to phase 11").

const MAIN_MENU := "res://game/main_menu.tscn" # owner 2026-12-21: quick battle is this builder, the ready battles are dev-only
const BATTLE_SCENE := "res://game/battle.tscn"
const GROUNDS: Array[String] = ["plain", "hills", "forest", "marsh", "river", "siege"]
const ATTACKER := 0 # in a siege: this side brings the ladders,
const DEFENDER := 1 # and this one holds the town and pays its wall and towers
const SIDE_W := 612.0
const STEP_W := 48.0

var sides: Array[Dictionary] = [
	{ faction = "", controller = "human", units = { }, hero = "" },
	{ faction = "", controller = "ai", units = { }, hero = "" },
]
var budget := CampaignData.QUICK_BUDGET_DEFAULT # gold each
var ground := "plain"
var weather := "clear" # a GameData.WEATHER key (quick battles only; a campaign battle takes the map's)
var wall := 0 # wall level of the town (a siege only; 0 = none), its tower level and the ladders brought
var towers := 0
var ladders := 0
var seed_value := 1

var _built := false
var _ui: Array[Dictionary] = [{ }, { }] # per side: head, faction, who, gold, flow, cards (key to UnitCard)
var _siege_rows: Array[Control] = []
var _wall_l: Label
var _towers_l: Label
var _ladders_l: Label
var _ground_b: Button
var _weather_b: Button
var _budget_b: Button
var _seed_b: Button
var _msg: Label
var _ask_dlg: ConfirmDialog # "Start this army again?" before a click on faction or budget drops bought regiments
var _info: Label # what the card under the pointer (or focus) is
var _pointed := [] # that card's [side, key]
var _rng := RandomNumberGenerator.new() # the Random buttons; randomized, each click a new army
## The choices of the last battle started here, so the builder opens with them again after it (empty at first).
static var last := { }


func _init() -> void:
	_rng.randomize()
	var keys := factions()
	sides[0].faction = keys[0]
	sides[1].faction = keys[1 % keys.size()]
	for d in sides: # each side starts with its faction's `hero` type (none for a faction without one, such as the Beasts)
		d.hero = GameData.FACTIONS[d.faction].hero
	for k: String in last: # back from a battle: the same armies and ground again
		set(k, last[k].duplicate(true) if last[k] is Array else last[k])

	for k: String in last:
		set(k, last[k].duplicate(true) if last[k] is Array else last[k])

func _ready() -> void:
	UiSound.ensure(self, "menu_music")
	Controls.ensure()
	seed_value = randi() % 100000 # menu only; the sim has its own seeded generator
	build_ui()


# ---- prices, pure ----

## Every faction the builder offers: all of them, those without a campaign too.
static func factions() -> Array:
	return GameData.FACTIONS.keys()


## What `faction` can buy: the types it hires and, down each one's `next`, what they are promoted to. Never a called
## (summoned) troop, never the Captain.
static func buyable(faction: String) -> Array[String]:
	var out: Array[String] = []
	for tier: Array in GameData.FACTIONS[faction].recruits:
		for k: String in tier:
			_add_line(k, out)
	return out


static func _add_line(key: String, out: Array[String]) -> void:
	if key in out:
		return
	out.append(key)
	for n: String in GameData.UNITS[key].get("next", []):
		_add_line(n, out)


## Gold of an army: Campaign.unit_value (hire plus promotions) for every troop.
static func price(units: Dictionary) -> int:
	var n := 0
	for k: String in units:
		n += Campaign.unit_value(k) * units[k]
	return n


## One click: a whole regiment of `key`.
static func regiment_price(key: String) -> int:
	return Campaign.unit_value(key) * Regiments.size_of(key)


## The defender's wall of level `wall` and towers of level `towers`: every level up to it in faction `faction`'s set
## ("" the base set). A faction whose set has no wall or towers pays nothing for them (the Beasts, phase 8 Part 3).
static func wall_price(wall_level: int, tower_level: int, faction := "") -> int:
	var n := 0
	var wall: Dictionary = CampaignData.building(faction, "wall")
	var towers: Dictionary = CampaignData.building(faction, "towers")
	var wall_levels: Array = wall.get("levels", [])
	var tower_levels: Array = towers.get("levels", [])
	for i in wall_level:
		if i < wall_levels.size():
			n += wall_levels[i].cost
	for i in tower_level:
		if i < tower_levels.size():
			n += tower_levels[i].cost
	return n


static func siege_price(wall_level: int, tower_level: int, ladder_count: int, faction := "") -> int:
	return wall_price(wall_level, tower_level, faction) + ladder_count * CampaignData.QUICK_LADDER_PRICE


# ---- the state ----

## Men in the battle, both sides, each side's hero counted.
func men() -> int:
	var n := 0
	for d in sides:
		n += 1 if d.hero != "" else 0
		for c: int in d.units.values():
			n += c
	return n


func troops(side: int) -> int:
	var n := 0
	for c: int in sides[side].units.values():
		n += c
	return n


## Gold `side` has left: its budget less its troops and, in a siege, what it pays for the town (the defender) or the ladders.
func left(side: int) -> int:
	var n := budget - price(sides[side].units)
	if ground == "siege":
		n -= wall_price(wall, towers, sides[DEFENDER].faction) if side == DEFENDER else ladders * CampaignData.QUICK_LADDER_PRICE
	return n


## "" when it bought one regiment of `key` for `side`, else why not.
func buy(side: int, key: String) -> String:
	var cost := regiment_price(key)
	if cost > left(side):
		return "Not enough gold: %d g for a regiment of %s." % [cost, GameData.UNITS[key].name]
	if men() + Regiments.size_of(key) > GameData.MAX_BATTLE_UNITS:
		return "A battle holds %d troops at most." % GameData.MAX_BATTLE_UNITS
	var units: Dictionary = sides[side].units
	units[key] = units.get(key, 0) + Regiments.size_of(key)
	_refresh()
	return ""


## How often Random picks a troop of each place: a line first, then shooters, then riders. Engines ("rear") only for the
## attacker of a siege, mages (a troop with a spell) seldom.
const RANDOM_WEIGHT := { front = 3.0, back = 2.0, flank = 1.5, rear = 0.0 }
const RANDOM_ENGINE := 0.4
const RANDOM_MAGE := 0.3


## Drops `side`'s regiments and buys a random mix of its faction's troops (RANDOM_WEIGHT) until no regiment fits the gold
## or the battle's cap. The hero choice stays.
func randomize_army(side: int, rng: RandomNumberGenerator) -> void:
	sides[side].units = { }
	var keys := buyable(sides[side].faction)
	while true:
		var pick: Array[String] = []
		var weights := PackedFloat32Array()
		for k in keys:
			var u: Dictionary = GameData.UNITS[k]
			var w: float = RANDOM_WEIGHT.get(GameData.place_of(u.cls), 1.0)
			if GameData.place_of(u.cls) == "rear" and ground == "siege" and side != DEFENDER:
				w = RANDOM_ENGINE
			if u.has("spell"):
				w = minf(w, RANDOM_MAGE)
			if w > 0.0 and regiment_price(k) <= left(side) and men() + Regiments.size_of(k) <= GameData.MAX_BATTLE_UNITS:
				pick.append(k)
				weights.append(w)
		if pick.is_empty():
			break
		var key := pick[rng.rand_weighted(weights)]
		sides[side].units[key] = sides[side].units.get(key, 0) + Regiments.size_of(key)
	_refresh()


## Drops all of `side`'s regiments, the gold comes back; the hero choice stays (owner note 64).
func clear_army(side: int) -> void:
	sides[side].units = { }
	_refresh()


## Sells one regiment of `key` back; false when the side has none.
func sell(side: int, key: String) -> bool:
	var units: Dictionary = sides[side].units
	if units.get(key, 0) <= 0:
		return false
	units[key] = maxi(units[key] - Regiments.size_of(key), 0)
	if units[key] == 0:
		units.erase(key)
	_refresh()
	return true


func set_faction(side: int, key: String) -> void:
	if sides[side].faction == key:
		return
	sides[side].faction = key
	sides[side].hero = GameData.FACTIONS[key].hero
	sides[side].units = { }
	if _built:
		_rebuild_cards(side)
		_rebuild_heroes(side)
	_refresh()


## The hero type `side` brings (a GameData.UNITS key with cls "hero", one of its faction's `heroes`): level 1, no skills,
## no gear. An unknown type of the faction is refused.
func set_hero(side: int, key: String) -> void:
	if not key in GameData.FACTIONS[sides[side].faction].heroes:
		return
	sides[side].hero = key
	_refresh()


## "human" (a person plays it) or "ai". A person plays one side at most: giving it to a side takes it from the other.
func set_controller(side: int, controller: String) -> void:
	sides[side].controller = controller
	if controller == "human":
		for i in sides.size():
			if i != side and sides[i].controller == "human":
				sides[i].controller = "ai"
	_refresh()


## A new budget starts both armies empty (and a siege at its defaults).
func set_budget(gold: int) -> void:
	budget = gold
	for d in sides:
		d.units = { }
	_siege_defaults()
	_refresh()


## The weather row: the next GameData.WEATHER key in order (Clear, Rain, Fog, Storm).
func next_weather() -> void:
	var keys: Array = GameData.WEATHER.keys()
	weather = keys[(keys.find(weather) + 1) % keys.size()]
	_refresh()


func set_ground(g: String) -> void:
	ground = g
	_siege_defaults()
	_refresh()


## A siege starts with the wall at level 1 and Presets.SIEGE_LADDERS ladders, as far as the gold goes.
func _siege_defaults() -> void:
	wall = 0
	towers = 0
	ladders = 0
	if ground == "siege":
		step_wall(1)
		for i in Presets.SIEGE_LADDERS:
			step_ladders(1)


## "" when the wall of the town moved `d` levels; no wall takes the towers and the ladders with it.
func step_wall(d: int) -> String:
	var to := wall + d
	var levels: Array = CampaignData.building(sides[DEFENDER].faction, "wall").levels
	if ground != "siege" or to < 0 or to > levels.size():
		return "No such wall."
	if d > 0 and levels[wall].cost > left(DEFENDER):
		return "Not enough gold for the wall."
	wall = to
	if wall == 0:
		towers = 0
		ladders = 0
	_refresh()
	return ""


func step_towers(d: int) -> String:
	var to := towers + d
	var towers_block: Dictionary = CampaignData.building(sides[DEFENDER].faction, "towers")
	if ground != "siege" or to < 0 or to > towers_block.levels.size():
		return "No such tower level."
	if d > 0 and wall < towers_block.requires.wall:
		return "Towers stand on a wall."
	if d > 0 and towers_block.levels[towers].cost > left(DEFENDER):
		return "Not enough gold for the towers."
	towers = to
	_refresh()
	return ""


func step_ladders(d: int) -> String:
	var to := ladders + d
	if ground != "siege" or to < 0 or to > CityLayouts.BY_SIZE.town.ladders_max:
		return "No room for more ladders."
	if d > 0 and wall == 0:
		return "A ladder needs a wall."
	if d > 0 and CampaignData.QUICK_LADDER_PRICE > left(ATTACKER):
		return "Not enough gold for a ladder."
	ladders = to
	_refresh()
	return ""


func make_setup(seed: int) -> BattleSetup:
	return Presets.built(sides, ground, { wall = wall, towers = towers, ladders = ladders }, seed, weather)


# ---- the screen ----

func build_ui() -> void:
	theme = UiTheme.make()
	UiTheme.backdrop(self)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for m in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + m, 10)
	add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	margin.add_child(col)
	var scroll := FitScroll.new() # the two sides scroll when a big interface size makes them taller than the screen
	scroll.max_share = 0.78
	col.add_child(scroll)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(row)
	for i in sides.size():
		_build_side(row, i)
	_info = UiTheme.label(col, "Click a troop to hire a regiment, right click to sell one.\nPoint at one to read what it does.", UiTheme.FONT, UiTheme.TEXT)
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_msg = UiTheme.label(col, " ", UiTheme.FONT, UiTheme.BAR_WARN)
	_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 10)
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(bottom)
	_ground_b = UiTheme.button(bottom, "", Vector2(250, 48))
	_ground_b.pressed.connect(func() -> void: set_ground(GROUNDS[(GROUNDS.find(ground) + 1) % GROUNDS.size()]))
	_weather_b = UiTheme.button(bottom, "", Vector2(200, 48))
	_weather_b.pressed.connect(next_weather)
	_budget_b = UiTheme.button(bottom, "", Vector2(250, 48))
	_budget_b.pressed.connect(_next_budget)
	_seed_b = UiTheme.button(bottom, "", Vector2(250, 48))
	_seed_b.pressed.connect(
		func() -> void:
			seed_value = randi() % 100000
			_refresh(),
	)
	var go := UiTheme.button(bottom, "Fight", Vector2(150, 48))
	go.pressed.connect(_start)
	var back := UiTheme.button(bottom, "Back", Vector2(110, 48))
	back.pressed.connect(func() -> void: get_tree().change_scene_to_file(MAIN_MENU))
	_ask_dlg = ConfirmDialog.new()
	add_child(_ask_dlg)
	_built = true
	_refresh()
	go.grab_focus.call_deferred()


func _build_side(parent: Control, side: int) -> void:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = SIDE_W
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	parent.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)
	var ui: Dictionary = _ui[side]
	ui.head = UiTheme.heading(box, "")
	var pick := HBoxContainer.new()
	pick.add_theme_constant_override("separation", 8)
	box.add_child(pick)
	ui.faction = UiTheme.button(pick, "", Vector2(0, 44))
	ui.faction.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui.faction.tooltip_text = "Click for the next faction. Its army starts again."
	ui.faction.pressed.connect(
		func() -> void:
			var keys := factions()
			var next: String = keys[(keys.find(sides[side].faction) + 1) % keys.size()]
			_ask_wipe(not sides[side].units.is_empty(), "Change faction?", set_faction.bind(side, next)),
	)
	ui.who = UiTheme.button(pick, "", Vector2(130, 44))
	ui.who.tooltip_text = "Who plays this side: a person (one side at most) or the computer."
	ui.who.pressed.connect(func() -> void: set_controller(side, "ai" if sides[side].controller == "human" else "human"))
	ui.random = UiTheme.button(pick, "Random", Vector2(100, 44))
	ui.random.tooltip_text = "Fill this army for its gold with a random mix of its faction's troops."
	ui.random.pressed.connect(
		func() -> void:
			_ask_wipe(not sides[side].units.is_empty(), "Random army?", randomize_army.bind(side, _rng)),
	)
	ui.clear = UiTheme.button(pick, "Clear", Vector2(76, 44))
	ui.clear.tooltip_text = "Take every regiment out of this army. The hero stays."
	ui.clear.pressed.connect(clear_army.bind(side))
	ui.hero_row = HFlowContainer.new() # long names take a second line instead of widening the panel
	ui.hero_row.add_theme_constant_override("h_separation", 6)
	box.add_child(ui.hero_row)
	ui.hero_buttons = { }
	_rebuild_heroes(side)
	ui.gold = UiTheme.label(box, "", UiTheme.FONT, UiTheme.INK)
	ui.flow = HFlowContainer.new()
	ui.flow.add_theme_constant_override("h_separation", 6)
	ui.flow.add_theme_constant_override("v_separation", 6)
	ui.flow.custom_minimum_size.y = 3 * (UnitCard.SIZE.y + UnitCard.LOSS_H + 6)
	box.add_child(ui.flow)
	ui.cards = { }
	_rebuild_cards(side)
	var siege := HBoxContainer.new()
	siege.add_theme_constant_override("separation", 6)
	box.add_child(siege)
	if side == DEFENDER:
		_wall_l = _stepper(siege, step_wall, 150)
		_towers_l = _stepper(siege, step_towers, 150)
	else:
		_ladders_l = _stepper(siege, step_ladders, 280)
	_siege_rows.append(siege)


## [-] text [+] in `row`: the buttons call `step` with -1 and 1 and show what it refuses; returns the text.
func _stepper(row: Control, step: Callable, text_w: float) -> Label:
	var minus := UiTheme.button(row, "-", Vector2(STEP_W, 44))
	minus.pressed.connect(func() -> void: _say(step.call(-1)))
	var l := UiTheme.label(row, "", UiTheme.FONT, UiTheme.INK)
	l.custom_minimum_size.x = text_w
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var plus := UiTheme.button(row, "+", Vector2(STEP_W, 44))
	plus.pressed.connect(func() -> void: _say(step.call(1)))
	return l


func _rebuild_cards(side: int) -> void:
	var ui: Dictionary = _ui[side]
	_pointed = []
	for c in ui.flow.get_children():
		c.queue_free()
		ui.flow.remove_child(c)
	ui.cards = { }
	var col: Color = GameData.FACTIONS[sides[side].faction].colour
	for key in buyable(sides[side].faction):
		var card := UnitCard.new()
		card.focus_mode = Control.FOCUS_ALL
		card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN # a flow row must not stretch it to the tallest card
		card.set_troop(key, 0, 1.0, 0, col)
		card.pressed.connect(func() -> void: _say(buy(side, key)))
		card.mouse_entered.connect(_describe.bind(side, key))
		card.focus_entered.connect(_describe.bind(side, key))
		card.gui_input.connect(_card_input.bind(side, key, card))
		ui.flow.add_child(card)
		ui.cards[key] = card


## The hero-type buttons of `side`, one per type of its faction (a faction with no hero types, such as the Beasts, gets
## none). The chosen one stays pressed; a click sets it (set_hero).
func _rebuild_heroes(side: int) -> void:
	var ui: Dictionary = _ui[side]
	var row: HFlowContainer = ui.get("hero_row")
	if row == null:
		return
	for ch in row.get_children():
		row.remove_child(ch)
		ch.queue_free()
	ui.hero_buttons = { }
	UiTheme.label(row, "Hero:", UiTheme.FONT, UiTheme.INK_DIM)
	var heroes: Array = GameData.FACTIONS[sides[side].faction].heroes
	if heroes.is_empty():
		UiTheme.label(row, "none", UiTheme.FONT, UiTheme.INK_DIM)
		return
	for key: String in heroes:
		var b := UiTheme.button(row, String(GameData.UNITS[key].name), Vector2(0, 40))
		b.toggle_mode = true
		b.button_pressed = key == sides[side].hero
		b.tooltip_text = "%s: %s. Level 1, no skills, no gear." % [GameData.UNITS[key].name, HeroPanel.start_text(key)]
		b.pressed.connect(_hero_pressed.bind(side, key))
		ui.hero_buttons[key] = b


func _hero_pressed(side: int, key: String) -> void:
	set_hero(side, key)


## The hero-type button of `side` (null when the faction offers none).
func hero_button(side: int, key: String) -> Button:
	return _ui[side].get("hero_buttons", { }).get(key)


## A right click or Delete on a card sells one regiment.
func _card_input(e: InputEvent, side: int, key: String, c: UnitCard) -> void:
	var sells := false
	if e is InputEventMouseButton:
		var m := e as InputEventMouseButton
		sells = m.pressed and m.button_index == MOUSE_BUTTON_RIGHT
	elif e is InputEventKey:
		var k := e as InputEventKey
		sells = k.pressed and (k.physical_keycode in [KEY_DELETE, KEY_BACKSPACE] or k.keycode in [KEY_DELETE, KEY_BACKSPACE])
	if sells:
		_say("" if sell(side, key) else "No %s to sell." % GameData.UNITS[key].name)
		c.accept_event()


## The card of `key` on `side`, and how many cards that side shows.
func card(side: int, key: String) -> UnitCard:
	return _ui[side].cards[key]


func card_count(side: int) -> int:
	return _ui[side].cards.size()


func _say(text: String) -> void:
	if _msg != null:
		_msg.text = text if text != "" else " "


## The info line: the troop's name and class, one regiment and its price, how many are bought.
func _describe(side: int, key: String) -> void:
	_pointed = [side, key]
	var u: Dictionary = GameData.UNITS[key]
	_info.text = "%s, %s tier %d: one regiment of %d for %d g (%d g each), %d bought. Right click sells one regiment.\n%s." % [
		u.name, GameData.CLASSES[u.cls].name.to_lower(), u.get("tier", 1), Regiments.size_of(key), regiment_price(key),
		Campaign.unit_value(key), sides[side].units.get(key, 0), UnitStats.facts(key),
	]


func _next_budget() -> void:
	var list := CampaignData.QUICK_BUDGETS
	var any := sides.any(func(d: Dictionary) -> bool: return not d.units.is_empty())
	_ask_wipe(any, "Change the budget?", set_budget.bind(list[(list.find(budget) + 1) % list.size()]))


## Runs `go` at once, or after a yes when an army would be dropped (the clicks only; set_faction / set_budget stay plain).
func _ask_wipe(armies_bought: bool, title: String, go: Callable) -> void:
	if not armies_bought or _ask_dlg == null:
		go.call()
		return
	var from := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	_ask_dlg.open(title, "The regiments bought so far are dropped.", "Change", "No", go, true)
	_ask_dlg.closed.connect(
		func() -> void:
			if from != null and from.is_visible_in_tree():
				from.grab_focus(),
		CONNECT_ONE_SHOT,
	)


func _refresh() -> void:
	if not _built:
		return
	var siege := ground == "siege"
	for i in sides.size():
		var d: Dictionary = sides[i]
		var f: Dictionary = GameData.FACTIONS[d.faction]
		var ui: Dictionary = _ui[i]
		var role := ("Left army" if i == 0 else "Right army") if not siege else ("Attacks the town" if i == ATTACKER else "Holds the town")
		ui.head.text = role
		ui.faction.text = f.name
		ui.who.text = "Person" if d.controller == "human" else "Computer"
		var gold := left(i)
		var hero := ", a hero: %s" % GameData.UNITS[d.hero].name if d.hero != "" else ""
		ui.gold.text = "Gold left %d of %d, %d troops%s" % [gold, budget, troops(i), hero]
		for key: String in ui.get("hero_buttons", { }):
			(ui.hero_buttons[key] as Button).button_pressed = key == d.hero
		for key: String in ui.cards:
			var c: UnitCard = ui.cards[key]
			var cost := regiment_price(key)
			var n: int = d.units.get(key, 0)
			var ok := cost <= gold and men() + Regiments.size_of(key) <= GameData.MAX_BATTLE_UNITS
			c.set_troop(key, n, 1.0, 0, f.colour)
			c.set_price(cost, ok)
		(ui.clear as Button).disabled = d.units.is_empty()
	if not _pointed.is_empty():
		_describe(_pointed[0], _pointed[1])
	for row in _siege_rows:
		row.visible = siege
	if siege:
		var wall_cap: Array = CampaignData.building(sides[DEFENDER].faction, "towers").count
		_wall_l.text = "Wall: " + (str("level ", wall) if wall > 0 else "none")
		_towers_l.text = "Towers: %d" % wall_cap[towers]
		_ladders_l.text = "Ladders: %d (%d g each)" % [ladders, CampaignData.QUICK_LADDER_PRICE]
	_ground_b.text = "Ground: " + ("Siege of a town" if siege else CampaignData.GROUND[ground].name)
	_weather_b.text = "Weather: " + GameData.weather(weather).name
	_weather_b.tooltip_text = GameData.weather(weather).desc
	_budget_b.text = "Gold each: %d" % budget
	_seed_b.text = "New map (seed %d)" % seed_value


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed(&"ui_cancel", false):
		get_viewport().set_input_as_handled() # BUG-56
		get_tree().change_scene_to_file(MAIN_MENU)


## Why the battle cannot start yet, or "": each side needs a troop that fights (engines do not), and both armies with
## their Captains must fit GameData.MAX_BATTLE_UNITS (a faction picked after the other side filled up can bring one more).
func start_problem() -> String:
	for i in sides.size():
		var fighting := 0
		for k: String in sides[i].units:
			fighting += 0 if GameData.UNITS[k].get("engine", false) else int(sides[i].units[k])
		if fighting == 0:
			return "The %s army has no fighting troops yet." % ("left" if i == 0 else "right")
	if men() > GameData.MAX_BATTLE_UNITS:
		return "A battle holds %d troops at most." % GameData.MAX_BATTLE_UNITS
	return ""


## Keeps the choices in `last`, so the builder opens with them again after the battle.
func remember() -> void:
	last = { sides = sides.duplicate(true), budget = budget, ground = ground, weather = weather, wall = wall, towers = towers, ladders = ladders }


func _start() -> void:
	var why := start_problem()
	if why != "":
		_say(why)
		return
	remember()
	Battle.pending = make_setup(seed_value)
	get_tree().change_scene_to_file(BATTLE_SCENE)
