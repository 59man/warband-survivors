class_name CampaignHelp
extends Control
## The campaign's help page, over the map or the town: what the keys and the mouse do there. The controls are listed here
## and in the battle help pages only; no button or hint line elsewhere carries a key. Closes on Back, Esc or the Close button.

var _close: Button
var _body: Label
const FIRST_PICTURE := 96.0 # px, a picture on the first page
var _page := 0
var _page_line: Label
var _first: VBoxContainer # page 1, "Your first turns": a picture beside each step
var _scroll: FitScroll
var kind := "" # the building set the town pages describe (Campaign.kind_of; "" the base set). Phase 8 Part 1.


func _init(k := "") -> void:
	kind = k
	theme = UiTheme.make() # top left, sized to the window in open()
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT) # a ColorRect stops the mouse by default
	add_child(dim)
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(centre)
	var p := PanelContainer.new()
	centre.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	UiTheme.heading(v, "Help: the map and the towns")
	_page_line = UiTheme.label(v, "", UiTheme.FONT, UiTheme.INK_DIM)
	_scroll = FitScroll.new()
	_scroll.max_share = 0.62
	_scroll.fixed = true # the buttons stay under the mouse from page to page
	v.add_child(_scroll)
	var inner := VBoxContainer.new()
	_scroll.add_child(inner)
	_first = VBoxContainer.new()
	_first.add_theme_constant_override("separation", 14)
	inner.add_child(_first)
	_fill_first()
	_body = UiTheme.label(inner, "", UiTheme.FONT)
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.custom_minimum_size.x = 1100
	UiTheme.label(v, footer(), UiTheme.FONT, UiTheme.INK_DIM)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	v.add_child(row)
	var prev := UiTheme.button(row, "Previous page", Vector2(260, 48))
	var next := UiTheme.button(row, "Next page", Vector2(260, 48))
	_close = UiTheme.button(row, "Close", Vector2(260, 48))
	prev.pressed.connect(show_page.bind(-1, true))
	next.pressed.connect(show_page.bind(1, true))
	_close.pressed.connect(close)
	show_page(0)


func page() -> int:
	return _page


## Page `i`, or the page `i` steps from this one (`step`), wrapping round.
func show_page(i: int, step := false) -> void:
	_page = posmod(_page + i if step else i, pages(kind).size())
	_body.text = pages(kind)[_page]
	_first.visible = _page == 0
	_body.visible = _page > 0
	_scroll.scroll_vertical = 0
	_page_line.text = "Page %d / %d" % [_page + 1, pages(kind).size()]


func open() -> void:
	show_page(0)
	visible = true
	top_level = true # the screen that owns it may be smaller than the window
	position = Vector2.ZERO
	size = get_viewport_rect().size
	_close.grab_focus()


func close() -> void:
	visible = false


## While open it takes every key press, so the screen below never reacts to one.
func _unhandled_input(e: InputEvent) -> void:
	if not visible:
		return
	if e.is_action_pressed(&"ui_cancel", false) or e.is_action_pressed(&"pause", false) or e.is_action_pressed(&"campaign_help", false):
		close()
	if e is InputEventKey or e is InputEventJoypadButton:
		get_viewport().set_input_as_handled()


## The help is eight pages (the map, the map's fog and panel, the sieges, the town, the garrison, the heroes and camps, the heroes in the field, the seasons and weather), each
## short enough for the panel at 1280x800. Keyboard keys and the mouse only (the pad comes in phase 11), built from the
## InputMap so it follows the bindings.
## The steps of the first turns: the map's own first tips (Tips.TIPS), so the two never differ.
static func _first_steps(kind: String) -> Array[String]:
	var eco := CampaignData.economy(kind)
	var out: Array[String] = ["select_army", "march", "camp" if eco.get("horde", false) else "town", "end_turn"]
	if eco.get("converts", false):
		out.append("converts")
	return out


static func _first_page(kind: String) -> String:
	var t := "YOUR FIRST TURNS\n"
	for k in _first_steps(kind):
		t += "%s: %s\n" % [Tips.TIPS[k].title, " ".join(PackedStringArray(Tips.TIPS[k].lines))]
	return t


## A row per step: its hero, a first recruit, the keep (a horde's second recruit) or the hourglass, then title and words.
func _fill_first() -> void:
	UiTheme.label(_first, "YOUR FIRST TURNS", UiTheme.FONT)
	var f: Dictionary = GameData.FACTIONS[kind if kind != "" else "humans"]
	var steps := _first_steps(kind)
	var side := minf(FIRST_PICTURE, 4.0 * FIRST_PICTURE / steps.size() - 8.0 * (steps.size() - 4)) # a fifth step fits the page too
	for k in steps:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 20)
		_first.add_child(row)
		if k == "end_turn":
			row.add_child(Ink.Symbol.new("hourglass", UiTheme.INK, side))
		else:
			var pic := CityScreen.picture_rect(side)
			match k:
				"select_army":
					pic.texture = UnitCard.portrait_of(f.heroes[0])
				"march":
					pic.texture = UnitCard.portrait_of(f.recruits[0][0])
				"camp":
					pic.texture = UnitCard.portrait_of(f.recruits[1][0])
				"converts":
					pic.texture = UnitCard.portrait_of(CampaignData.economy(kind).convert_unit)
				_:
					pic.texture = CityScreen.picture("keep", 1, kind)
			row.add_child(pic)
		var words := VBoxContainer.new()
		words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(words)
		UiTheme.label(words, Tips.TIPS[k].title, UiTheme.FONT + 4)
		UiTheme.label(words, " ".join(PackedStringArray(Tips.TIPS[k].lines)), UiTheme.FONT)


static func pages(kind := "") -> Array[String]:
	var k := UiTheme.key_name
	var t := "THE MAP\n"
	t += "The campaign is played on a 3D landscape; the camera looks down on it at a tilt. Left click selects: one of your armies, a town (a double click opens your own), or nothing. Right click orders the selected army with one click: on the land or a town it marches there (green up to the end of this turn, red beyond; the march shows when the mouse rests over a place), on a foe army you can see it attacks (your army follows it and fights in the field as soon as it stands beside it). Esc clears the selection. A double click on empty land centres the view. The wheel zooms and a drag on the land pans the view.\n"
	t += "An army has %s movement points a turn. Every cell it enters costs points: a road %s, plain %s, hills %s, forest %s, marsh %s, a ford %s. A river can be crossed only at a bridge or a ford; the rest of it cannot be crossed. A mark shows where each turn's march ends; an order longer than a turn waits at the start of your next turn: March on goes on with it, Cancel march drops it.\n" % [
		_cost(CampaignData.ARMY_POINTS),
		_cost(CampaignData.MAP_TERRAIN.road.cost),
		_cost(CampaignData.MAP_TERRAIN.plain.cost),
		_cost(CampaignData.MAP_TERRAIN.hills.cost),
		_cost(CampaignData.MAP_TERRAIN.forest.cost),
		_cost(CampaignData.MAP_TERRAIN.marsh.cost),
		_cost(CampaignData.MAP_TERRAIN.ford.cost),
	]
	t += "An army holds the ground round it: a march never enters a cell beside a foe army your faction can see, and it stops (the order waits) when a new foe comes into sight. Every army of either side within %d cells of a field battle joins it.\n" % CampaignData.JOIN_REACH
	t += "A battle in the open is fought on the ground of the cell where the armies meet: plain, hills, forest or marsh; a river within three cells gives a river battle with the crossing that is there. A sally is fought on the city's ground.\n"
	var map := t
	t = "THE MAP: FOG AND THE PANEL\n"
	t += "Fog of war: land you have never seen is dark; land you have seen before is grey, and a town there shows the owner and size it had when you last saw it; land in sight now is clear. Foe armies show only in sight. Hills see farther, forests less.\n"
	t += "The strip on the left lists the battles you can start this turn (your men, theirs, and your share of the strength; a click asks before the attack goes out, and an attack ends that army's day), then your heroes and towns: a click selects and shows one, a double click opens the town. %s and the arrow keys move the camera. Range (%s) shows how far the selected army can go this turn.\n" % ["".join([&"move_up", &"move_left", &"move_down", &"move_right"].map(func(a: StringName) -> String: return k.call(a))), k.call(&"map_range")]
	t += "Several of your armies on one cell: click it again to step to the next. %s opens the city at the cursor. %s ends the turn (it asks first). %s opens the menu (save, load).\n" % [k.call(&"map_city"), k.call(&"map_end_turn"), k.call(&"pause")]
	t += "The bottom panel tells about the place you click: its army or garrison, and a siege. The top bar shows the turn, your gold and beside it what a turn adds after the upkeep (red when you cannot pay). Regiments below full refill in your towns for gold, a horde's in its camp; the +N on a card is what it gets next turn.\n"
	t += "After a battle in the open the beaten army, if any troops are left, retreats to its faction's home city (or the first city it holds) and cannot march until the next turn; the winner keeps the ground.\n"
	t += "With two people on one machine a plain \"Pass to <faction>\" screen comes between turns, so neither sees the other's fog.\n"
	t += "Before any battle, siege or field, the panel offers Auto-resolve: the game calculates the result instead of fighting it (even odds included).\n"
	var fog := t
	t = "SIEGES AND MARCHES\n"
	t += "An army that marches onto a walled enemy city camps before it (the panel shows the siege). Each turn the siege builds ladders (the more troops besiege, the faster: the panel shows the rate and when the next one is done), the city eats its food (the garrison starves when it runs out) and the besiegers lose men.\n"
	t += "Click the besieged city: the panel shows the turns of the siege, the food left and the ladders built over the ladders needed. Assault storms the walls once the ladders are ready, or at once with an army that breaks walls; End turn keeps waiting.\n"
	t += _siege_units()
	t += "An unclaimed town keeps a garrison that fights the harder the farther it lies from the homes. An enemy or unclaimed city with no garrison and no army is taken on arrival, walled or not; one with no men and no defending army falls at the next round. An unwalled city with defenders is attacked at once. Marching the last besieging army away ends the siege and loses its ladders; the game asks first (Leave or Stay). A second army that stays keeps the siege. A city you take keeps its buildings and the damage to its gate.\n"
	t += "A besieged city of yours has Sally out: a battle in the open against the besiegers, once per turn. If you destroy them the siege ends.\n"
	t += "A tag of one to five dots under each banner is the army's strength against the median army on the map (three dots the median; strength grows with the square of the men). A red arrow along the road from a foe's banner shows an army marching on a place within %d turns of one of your cities, and at the start of your turn the panel Marching on you lists each, with its dots and the turns it needs (Close or %s dismisses it).\n" % [CampaignData.ATTACK_WARN_TURNS, k.call(&"ui_cancel")]
	var sieges := t
	t = "THE TOWN\n"
	t += "Arrows choose a building. %s (or a click) opens its panel: what its next level gives, the cost and the turns; Build asks once more before it spends the gold. A staked plot is a free place, \"Buildings\" lists everything. %s opens the garrison and recruits, %s goes back to the map.\n" % [
		k.call(&"ui_accept"),
		k.call(&"city_panel"),
		k.call(&"ui_cancel"),
	]
	t += "A town has a set number of building places (a village %d, a town %d, a city %d; a city's last place has no building of its own yet, it is room for later ones); the keep, the wall and the towers take none. A new building needs a free place (shown as an empty plot, a building that cannot start says \"No free place\"), upgrading one that stands does not. A building keeps its place.\n" % [
		CityLayouts.VILLAGE.places.size(),
		CityLayouts.TOWN.places.size(),
		CityLayouts.CITY.places.size(),
	]
	var light := ""
	var weights := { } # how many troops one man of a type counts as, to the names of this faction's types that do
	for u: String in GameData.UNITS:
		if GameData.UNITS[u].has("food") and GameData.UNITS[u].get("faction", "") == kind:
			weights.get_or_add(GameData.UNITS[u].food, []).append(GameData.UNITS[u].name)
	for w: float in weights:
		light += " Counts as %s troops: %s." % [String.num(w), ", ".join(weights[w])]
	var gives := ""
	for key: String in CampaignData.buildings_of(kind):
		var b: Dictionary = CampaignData.buildings_of(kind)[key]
		if b.has("support"):
			var levels: Array = b.support.slice(1)
			gives += " A %s adds %s troops at its levels." % [b.name, " / ".join(levels.map(str))]
	var rule := (
		"Upkeep: every troop costs gold each turn, the hero none. Each city supports %d troops.%s Troops above that cost %d times as much.%s If you cannot pay, your gold falls to 0 and every army and garrison loses %d %% of each troop type a turn."
		% [
			CampaignData.SUPPORT_BASE,
			gives,
			CampaignData.OVER_SUPPORT_UPKEEP,
			light,
			roundi(CampaignData.DESERT_SHARE * 100),
		]
	)
	if CampaignData.economy(kind).get("bones", false): # a faction that pays no upkeep plays by its own rule (phase 8 Part 2)
		rule = _bones_rule(kind)
	if CampaignData.economy(kind).get("coal", false):
		rule += "\n" + _coal_rule(kind)
	t += rule + "\n"
	t += "Waiting is not safe: from turn %d computer income grows %d %% a turn, up to %s times on Hard, %s on Normal.\n" % [
		CampaignData.AI.pressure_turn,
		roundi(CampaignData.AI.pressure_rate * 100),
		("%.1f" % CampaignData.ai_level("hard").pressure_cap).trim_suffix(".0"),
		("%.1f" % CampaignData.ai_level("normal").pressure_cap).trim_suffix(".0"),
	]
	for key: String in CampaignData.buildings_of(kind):
		var b: Dictionary = CampaignData.buildings_of(kind)[key]
		if b.has("armour"):
			var levels: Array = b.armour.slice(1)
			t += "A %s adds %s armour at its levels to every troop and the Captain of its faction in battle (the faction's best counts); each point takes %d %% off a hit (a hit always keeps %d %%).\n" % [
				b.name,
				" / ".join(levels.map(str)),
				roundi(GameData.ARMOUR_STEP * 100.0),
				roundi(GameData.ARMOUR_MIN_FACTOR * 100.0),
			]
	var town := t
	t = "THE GARRISON\n"
	var hires: Array[String] = [] # "the barracks hires infantry troops", from the units' `recruit`
	for key: String in CampaignData.buildings_of(kind):
		var classes: Array[String] = []
		for u: Dictionary in GameData.UNITS.values():
			var cls: String = GameData.GROUP_NAMES.get(u.cls, "").to_lower()
			if u.get("recruit", { }).get("building", "") == key and cls != "" and cls not in classes:
				classes.append(cls)
		if not classes.is_empty():
			hires.append("the %s hires %s troops" % [String(CampaignData.buildings_of(kind)[key].name).to_lower(), " and ".join(classes)])
	t += "The garrison panel: the cards on top hire a regiment of that type for the price shown, or as many tens of men as your gold pays for, the hire price a man (%s; a card that cannot be hired says why when you hover it: %s; each at the level the reason names). Under them the garrison is on the left and the army standing here on the right, one card per regiment: its men are the number and the bar shows how full it is. Click a card to move that regiment to the other side, Shift-click to move every regiment of that type. A mauled regiment in a town that has the building which hires its type gets men back at the start of each of your turns, %d %% of a full regiment, at the hire price a man while the gold lasts (not in a besieged town). The sign on its card shows how many come next turn, for example +15; a grey +0 means none, and pointing at the card says why. A Merge plate under a regiment that is not full, when another of its type stands in the same list, pours the smallest other one into it, so half-empty regiments become one. A Promote plate under a garrison card turns that whole regiment into the type above it, at its promotion price a man; a type with two choices has a plate for each, named after its target, at the same price (it is in the tooltip), so you choose how the army grows. %s Raise an army (%d gold, a city with barracks) puts a new army led by a captain in the town: move troops into it (it cannot march empty), or it disbands when your turn ends. A faction may have one army more than the cities it holds; every faction, the computer too, raises armies by the same rule. With several of your armies in the town, the list beside the Army heading picks the one shown. Without the mouse: arrows choose a card, %s uses it (one regiment), %s or %s closes the panel.\n" % [
		_regiments(kind),
		", ".join(hires),
		roundi(CampaignData.REFILL_SHARE * 100.0),
		_tiers(),
		CampaignData.CAPTAIN_COST,
		k.call(&"ui_accept"),
		k.call(&"city_panel"),
		k.call(&"ui_cancel"),
	]
	var heroes := "HEROES AND CAMPS\n"
	heroes += "Every army is led by a hero: his type sets what he starts with, and his level, skills and gear add to him and his troops. Raising an army offers %d of your faction's hero types for %d gold in a city with barracks: pick one in the hire panel. An army of a hero and no troops is never disbanded: it marches and pays %d gold a turn.\n" % [
		CampaignData.HERO_HIRE,
		CampaignData.CAPTAIN_COST,
		roundi(CampaignData.HERO_UPKEEP),
	]
	heroes += "A won battle gives the hero experience from the beaten side's strength (split by the winners' men); a loss gives none. Levels need %s experience, up to level %d, and each offers %d skills to pick one of; the computer picks its own at once. A pick that is waiting shows as a gold dot on his card and survives a save.\n" % [
		", ".join(CampaignData.HERO_XP.map(str)),
		CampaignData.HERO_XP.size(),
		CampaignData.HERO_OFFER,
	]
	heroes += "A hero wears one item in each of the %d slots (%s) and carries up to %d more in his pack; an item won goes on if its slot is empty, else to the pack. Click a pack item to wear it (it swaps with the worn one), click a worn item to take it off, or drag one between a slot and the pack. What his type, skills and gear add (damage, health, armour, speed, morale, movement points, sight, upkeep, loot) is written in numbers on his card.\n" % [
		Heroes.SLOTS.size(),
		", ".join(Heroes.SLOTS),
		CampaignData.HERO_PACK,
	]
	heroes += "Neutral camps guard a spot (a small map %d, a medium map %d, a large map %d) and never move. A faction sees a camp's guards and which kinds of loot it guards (gold, experience, an item, recruits) only after it has seen the cell, and the item it guards only after the camp is beaten. Order an army onto the camp's cell to fight its guards in the open: winning gives the loot (gold, experience, the item to the hero, recruits as new regiments while the army has room).\n" % [
		CampaignData.CAMPS.small.count,
		CampaignData.CAMPS.medium.count,
		CampaignData.CAMPS.large.count,
	]
	var field := "HEROES IN THE FIELD\n"
	field += "A hero whose army is wiped out loses his gear to the winner and dies with a %d%% chance (your main hero and a hero with the Hard to kill skill never die). Otherwise he escapes to the nearest own town that is not under siege with no troops, keeps his level and skills and is wounded for %d turns: he cannot march, and he gives no regiments in an exchange, but he can still receive them; with no such town he is lost.\n" % [
		roundi(CampaignData.HERO_DEATH_CHANCE * 100.0),
		CampaignData.HERO_WOUND_TURNS,
	]
	field += "Exchange: two of your armies side by side, or in one town, swap regiments. Pick an army, press Exchange and click a regiment to move it to the other army (Shift-click moves every regiment of its type); an army holds at most %d regiments.\n" % CampaignData.ARMY_CAP
	field += "A hero's story: from time to time a moment comes up at the start of your turn (once he reaches a level, wins battles or takes a town) with choices that give or cost gold, experience, a skill, an item or a lasting trait, written in numbers. One moment a turn; a trait is listed on his card.\n"
	var horde := ""
	if CampaignData.economy(kind).get("horde", false): # a faction that holds no towns plays by its own rules (phase 8 Part 3)
		horde = _horde_page(kind)
	var out: Array[String] = [
		_first_page(kind).strip_edges(),
		map.strip_edges(),
		fog.strip_edges(),
		sieges.strip_edges(),
		town.strip_edges(),
		t.strip_edges(),
		heroes.strip_edges(),
		field.strip_edges(),
		_weather_page().strip_edges(),
	]
	if horde != "":
		out.append(horde.strip_edges())
	if CampaignData.economy(kind).get("converts", false): # a faction that wins men over (phase 8 Part 4)
		out.append(_converts_page(kind).strip_edges())
	return out


## The seasons and weather page (phase 10 Part 3), built from CampaignData.SEASONS and GameData.WEATHER so the numbers cannot drift.
static func _weather_page() -> String:
	var seasons: Array[String] = []
	for k in CampaignData.SEASONS:
		seasons.append(k.capitalize())
	var t := "SEASONS AND WEATHER\n"
	t += "The year runs %s, %d turns each, from spring at turn 1; the top bar shows the season and the turn in it. The map is cut into regions, each with its own weather. Today's weather and tomorrow's (the forecast) show when the mouse rests on the land. Each region's weather is drawn from the season and its commonest ground, so summer is the clearest season and marsh the foggiest ground.\n" % [", ".join(seasons), CampaignData.TURNS_PER_SEASON]
	t += "A battle is fought in the weather of the ground it stands on, and the panel before it names it.\n"
	for k in GameData.WEATHER:
		var w: Dictionary = GameData.WEATHER[k]
		t += "%s: %s\n" % [w.name, w.desc]
	return t


## The converts page (the Cult, phase 8 Part 4), built from the data (CONVERT_SHARE, CONVERT_TOWN, convert_unit) so the
## numbers cannot drift.
static func _converts_page(kind: String) -> String:
	var unit: String = CampaignData.economy(kind).convert_unit
	var size := Regiments.size_of(unit)
	var t := "CONVERTS\n"
	t += (
		"This faction wins men over instead of only hiring them. A won battle gives %d%% of the beaten living men (not the dead, summoned troops or engines) to the Converts pool in the top bar, and a taken town gives %d (village), %d (town) or %d (city).\n"
		% [
			roundi(CampaignData.CONVERT_SHARE * 100.0),
			CampaignData.CONVERT_TOWN.village,
			CampaignData.CONVERT_TOWN.town,
			CampaignData.CONVERT_TOWN.city,
		]
	)
	t += (
		"Converts cost nothing and are placed as free %s regiments of %d men: choose an own army standing in your own land, or an own town, and press Place converts (the plate in the army or town panel, and the garrison panel). A remainder under %d men waits in the pool. An army in foe land, a full army and a besieged town take none. The computer places its converts every turn.\n"
		% [GameData.UNITS[unit].name.to_lower(), size, size]
	)
	return t


## The town page's rule paragraph for a horde faction (the Beasts, phase 8 Part 3), built from the data (the camp set,
## RAID_*, BURN_*, HORDE_EAT, HORDE_STARVE) so the numbers cannot drift.
static func _horde_page(kind: String) -> String:
	var names: Array[String] = []
	for key: String in CampaignData.buildings_of(kind):
		names.append(String(CampaignData.buildings_of(kind)[key].name).to_lower())
	var t := "THE HORDE\n"
	t += (
		"This faction holds no towns: every army carries its own camp. Its camp has its own buildings (%s); the Encamp order lets the army raise them while it stays put (a march pauses the work), and %s opens the camp screen. The camp grows while its army is encamped (the core building rises, then the rest to its level) and hires its own troops for gold, a whole regiment at a time. While the army is encamped its regiments below full refill there too, for the hire price a man, if the camp has the building that hires them.\n"
		% [", ".join(names), UiTheme.key_name(&"map_city")]
	)
	t += (
		"Gold and meat come from the land: a horde standing in foe land (within %d cells of a foe town) eats free and may Raid for %d gold and %d meat a turn, cutting that town's income by %d%%; the nearest town is the one raided, and the map marks this land in red round every town you know while a horde army is selected. Beating a town burns it: %d%% of its worth in gold and %d meat, and the town becomes a ruin any other faction may take and rebuild (a horde never holds one).\n"
		% [
			CampaignData.RAID_REACH,
			CampaignData.RAID_GOLD,
			CampaignData.RAID_MEAT,
			roundi(CampaignData.RAID_INCOME_CUT * 100.0),
			roundi(CampaignData.BURN_SHARE * 100.0),
			CampaignData.BURN_MEAT,
		]
	)
	t += (
		"Away from foe land the horde lives on its meat: it eats about %s meat per hundred men a turn, and with none in store it loses %d%% of each troop type (never its last man) until it reaches foe land again. A horde is out only when its last army is gone.\n"
		% [_cost(CampaignData.HORDE_EAT), roundi(CampaignData.HORDE_STARVE * 100.0)]
	)
	return t


static func footer() -> String:
	return "This help: the Help button, or %s. %s closes it." % [
		UiTheme.key_name(&"campaign_help"),
		UiTheme.key_name(&"ui_cancel"),
	]


## All the pages as one text.
static func text(kind := "") -> String:
	return "\n".join(pages(kind)) + "\n" + footer()


## True when troop block `d` belongs to a faction of the campaign (GameData.campaign_factions; a quick-battle-only
## faction such as the Cult stays out of the campaign help), or to none.
static func _in_campaign(d: Dictionary) -> bool:
	return GameData.FACTIONS.get(d.get("faction", ""), { }).get("campaign", true)


## A number as the help writes it: one decimal, a whole number without the ".0" ("1", "0.6", "2.5").
static func _cost(v: float) -> String:
	return String.num(v, 1).trim_suffix(".0")


## The troops that change a siege on the map (phase 7 Ruling 12), from GameData.UNITS: those that break walls, those
## whose ladder work counts more than one man's, and the shooting engines that breach walls in battle (Task 14b).
static func _siege_units() -> String:
	var walls: Array[String] = []
	var work: Array[String] = []
	var shoot: Array[String] = []
	for k: String in GameData.UNITS:
		var d: Dictionary = GameData.UNITS[k]
		if not _in_campaign(d):
			continue
		if d.get("breaks_walls", false):
			walls.append(d.name)
		if d.get("engine", false) and d.reach >= GameData.RANGED_REACH and not d.get("breaks_walls", false):
			shoot.append(d.name) # a wall-breaker that shoots is named once, under "break walls"
		if d.get("ladder_work", 1.0) != 1.0:
			work.append("%s %s" % [d.name, String.num(d.ladder_work).trim_suffix(".0")])
	var t := "Troops that break walls: %s." % ", ".join(walls) if not walls.is_empty() else ""
	if not shoot.is_empty():
		t += " In battle also %s (a breach)." % ", ".join(shoot)
	if not work.is_empty():
		t += " Ladder work in men: %s." % ", ".join(work)
	return t + "\n" if t != "" else ""


## The men in a regiment of each hired type (Regiments.size_of): "men a regiment: Recruit 60, ..., Ram 1".
static func _regiments(kind := "") -> String:
	var mine := kind if kind != "" else "humans" # the page of one faction lists that faction's hires (all four would not fit a page)
	var parts: Array[String] = []
	for k: String in GameData.UNITS:
		if GameData.UNITS[k].has("recruit") and GameData.UNITS[k].get("faction", mine) == mine:
			parts.append("%s %d" % [GameData.UNITS[k].name, Regiments.size_of(k)])
	return "men a regiment: " + ", ".join(parts)


## The tier rule (phase 7 Ruling 6): a promotion to tier t needs a barracks of level t.
static func _tiers() -> String:
	var top := 1
	for u: Dictionary in GameData.UNITS.values():
		if _in_campaign(u):
			top = maxi(top, u.get("tier", 1))
	var lvl: Array[String] = []
	for t in range(2, top + 1):
		lvl.append("level %d for the %s tier" % [t, ["", "first", "second", "third"][t]])
	return "A promotion needs the barracks at the level of the new type's tier: %s." % ", ".join(lvl)


## The Crown's coal (note 72), from the data.
static func _coal_rule(kind: String) -> String:
	var machines: Array[String] = []
	for key: String in GameData.UNITS:
		var u: Dictionary = GameData.UNITS[key]
		if u.get("coal", 0) > 0:
			machines.append("a %s costs %d and burns %d a turn" % [u.name, u.coal, u.burn])
	var mine: Dictionary = CampaignData.building(kind, "coal_mine")
	return "Coal: a %s gives %s coal a turn at its levels (and some gold), and the campaign starts with %d. Machines need it: %s, only in a turn in which their army marches. With less in store than all your machines in armies burn, armies with machines march at half speed. They fight as well without it." % [
		mine.name, " / ".join(mine.coal_income.slice(1).map(str)), CampaignData.START_COAL, ", ".join(machines),
	]


## The town page's rule paragraph for a faction whose economy runs on bones (the Dead, phase 8 Part 2), built from the
## data (BONES_PER_MAN, START_BONES, a graveyard's `bones_income`, every `binding` list) so the numbers cannot drift.
static func _bones_rule(kind: String) -> String:
	var gives := ""
	var binds: Array[String] = []
	for key: String in CampaignData.buildings_of(kind):
		var b: Dictionary = CampaignData.buildings_of(kind)[key]
		if b.has("bones_income"):
			gives = " A %s gives %s bones a turn at its levels." % [
				b.name,
				" / ".join(b.bones_income.slice(1).map(str)),
			]
		if b.has("binding"):
			binds.append("A %s binds up to %d men" % [b.name, int(b.binding[b.binding.size() - 1])])
	return (
		"Bones: a battle pays this faction %s bones for each man of either side that fell (rounded down), each of its cities gives %d bones a turn, and its graveyards give more.%s It starts a campaign with %d bones. Bones are its coin beside gold: a troop costs its own bones a man (in the unit's data) and a little gold, and the hire cards of its towns show both prices. It pays no upkeep and needs no food, so its troops never desert and its cities never starve. Binding: its buildings bind the men it may hold (%s); while its troops fill that cap nothing new can be hired, and nothing over it is ever taken away: the dead never desert or disband."
		% [
			_cost(CampaignData.BONES_PER_MAN),
			CampaignData.CITY_BONES,
			gives,
			CampaignData.START_BONES,
			", ".join(binds) + ".",
		]
	)
