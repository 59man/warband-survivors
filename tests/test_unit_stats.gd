extends RefCounted
## Phase 6 Task 3 (owner, 2026-11-22): hold Space and a stat panel stands above the command bar: one troop card and the Captain's
## card (Ruling 3b; UnitStats.rows is the data, the panel draws it). Needs the tree for the panel tests.

var tree: SceneTree
var vp: SubViewport

const LABELS := ["Alive / start", "Health", "Pierce", "Armour", "Reach", "Speed", "Every", "Charge", "Class"]


func needs_tree() -> bool:
	return true


func setup() -> void:
	vp = SubViewport.new()
	vp.size = Vector2i(1280, 800)
	tree.root.add_child(vp)


func teardown() -> void:
	vp.free()


func _sim(smithy := 0) -> BattleSim:
	var st := Presets.make("field", 1)
	st.sides[0].smithy = smithy
	return BattleSim.new(st)


func _row(rows: Array, label: String) -> String:
	for r: Array in rows:
		if r[0] == label:
			return r[1]
	return "<missing %s>" % label


func _labels(rows: Array) -> Array:
	return rows.map(
		func(r: Array) -> String:
			return r[0],
	)


func test_rows_for_every_unit_key_have_every_field() -> void:
	var sim := _sim()
	for k: String in GameData.UNITS:
		var rows := UnitStats.rows(k, 0, sim)
		T.ok(rows.size() > 0, "%s has rows" % k)
		for r: Array in rows:
			T.eq(r.size(), 3, "%s: a [label, value, symbol] row" % k)
			T.ok(
				str(r[0]) != "" and str(r[1]) != "" and not str(r[0]).contains("null")
				and not str(r[1]).contains("null"),
				"%s: row %s has text" % [k, r],
			)
			T.ok(InkIcons.has(r[2]), "%s: row %s has a symbol InkIcons draws" % [k, r[0]])
			T.ok(not str(r[0]).contains("Strong against") and not str(r[0]).contains("Weak against"), "no counter chain text")
		if GameData.UNITS[k].get("structure", false):
			continue
		for l: String in LABELS:
			if GameData.UNITS[k].cls == "hero" and l == "Alive / start":
				continue
			if GameData.UNITS[k].has("spell") and l in ["Pierce", "Charge"]:
				continue # a spell passes armour and the class counters
			T.ok(_labels(rows).has(l), "%s has the row %s" % [k, l])
		T.ok(_labels(rows).has("Melee") or _labels(rows).has("Ranged"), "%s has a damage row" % k)


func test_values_are_what_applies_in_battle() -> void:
	var sim := _sim()
	var d: Dictionary = GameData.UNITS.spearman
	var rows := UnitStats.rows("spearman", 0, sim)
	T.eq(_row(rows, "Health"), str(roundi(GameData.hp_of(d))), "health is the battle one, scaled")
	T.eq(_row(rows, "Melee"), String.num(GameData.dmg_of(d), 1), "damage per hit is the battle one, scaled")
	T.ok(not _labels(rows).has("Ranged"), "a melee unit has no ranged row")
	T.eq(_row(rows, "Pierce"), "0", "no armour piercing")
	T.ok(_row(rows, "Alive / start").begins_with("160 / 160"), "men alive over men at the start (field preset)")
	T.eq(_row(rows, "Class"), "Infantry", "the class by its group name")
	var man: SimUnit = sim.units.filter(func(u: SimUnit) -> bool: return u.key == "spearman")[0]
	var foe: SimUnit = sim.units.filter(func(u: SimUnit) -> bool: return u.side == 1 and u.armour == 0 and not u.brace)[0]
	foe.cls = man.cls # no counter between them
	foe.shape = "line"
	foe.facing = foe.pos.direction_to(man.pos)
	var plain := Combat.damage(man, foe, Combat.FRONT)
	man.run = GameData.CHARGE_RUN
	man.rest = 0.0
	man.speed_now = man.speed
	var extra := Combat.damage(man, foe, Combat.FRONT) + Combat.impact(man, foe, Combat.FRONT) - plain
	T.eq(_row(rows, "Charge"), "+%d on the first hit" % roundi(extra), "what a charge really adds (note 65)")
	var arch := UnitStats.rows("archer", 0, _sim())
	T.ok(_row(arch, "Reach").contains(String.num(GameData.UNITS.archer.reach, 0)), "an archer's reach")
	T.eq(_row(arch, "Ranged"), String.num(GameData.dmg_of(GameData.UNITS.archer), 1), "an archer's shot is the Ranged row")
	var hex := UnitStats.rows("shooter", 1, sim)
	T.ok(_row(hex, "Reach").contains("min 4"), "min reach shown: %s" % _row(hex, "Reach"))
	T.ok(_labels(hex).has("Ranged") and _labels(hex).has("Melee"), "a shooter with a melee damage has both rows")
	T.eq(_row(hex, "Melee"), String.num(GameData.dmg_of(GameData.UNITS.shooter, "melee_dmg"), 1), "its melee damage")


func test_symbols_name_the_stat() -> void:
	var rows := UnitStats.rows("archer", 0, _sim())
	var want := { Melee = "sword", Ranged = "bow" }
	for l: String in want:
		for r: Array in rows:
			if r[0] == l:
				T.eq(r[2], want[l], "%s has the %s symbol" % [l, want[l]])


func test_bonus_rows_from_the_counter_table() -> void:
	var sim := _sim()
	var rows := UnitStats.rows("spearman", 0, sim)
	var dmg := GameData.dmg_of(GameData.UNITS.spearman)
	var up: String = _row(rows, "Dmg vs Cavalry")
	T.eq(up, "+" + String.num(dmg * (GameData.ADV * 1.325 - 1.0), 1), "a Spearman gains ADV x its vs 1.325, less 1, of its damage on cavalry")
	T.eq(_row(UnitStats.rows("recruit", 0, sim), "Dmg vs Cavalry"), "+" + String.num(GameData.dmg_of(GameData.UNITS.recruit) * (GameData.ADV - 1.0), 1), "infantry without the trait: ADV - 1")
	var down: String = _row(rows, "Dmg vs Ranged")
	T.eq(down, "-" + String.num(dmg * (1.0 - GameData.DISADV), 1), "and loses 1 - DISADV to ranged")
	var sym := { }
	for r: Array in rows:
		sym[r[0]] = r[2]
	T.eq(sym["Dmg vs Cavalry"], "up", "the bonus has the up symbol")
	T.eq(sym["Dmg vs Ranged"], "down", "the malus the down symbol")
	var arch := UnitStats.rows("archer", 0, sim) # ranged units use the shot
	T.eq(_row(arch, "Dmg vs Infantry"), "+" + String.num(GameData.dmg_of(GameData.UNITS.archer) * (GameData.ADV - 1.0), 1), "an archer's bonus is on the shot")
	T.ok(not _labels(UnitStats.rows("hero", 0, sim)).any(func(l: String) -> bool: return l.begins_with("Dmg vs")), "no counter for a Captain")


func test_smithy_armour_shows() -> void:
	var plain := UnitStats.rows("spearman", 0, _sim())
	var smith := UnitStats.rows("spearman", 0, _sim(2))
	T.ok(not _row(plain, "Armour").contains("smithy"), "no smithy, no mention")
	T.ok(
		_row(smith, "Armour").contains("smithy") and _row(smith, "Armour").begins_with("2"),
		"smithy 2: %s" % _row(smith, "Armour"),
	)
	T.eq(
		_row(UnitStats.rows("swarm", 1, _sim(2)), "Armour").contains("smithy"),
		false,
		"the other side has no smithy",
	)


func test_a_crumbling_unit_says_so() -> void:
	var sim := _sim()
	T.ok(_row(UnitStats.rows("swarm", 1, sim), "Morale").contains("crumbles"), "the Dead crumble")
	T.ok(
		not _row(UnitStats.rows("spearman", 0, sim), "Morale").contains("crumbles"),
		"the Humans run",
	)
	T.ok(
		_row(UnitStats.rows("spearman", 0, sim), "Morale").begins_with(
			str(int(GameData.UNITS.spearman.morale))
		),
		"morale number",
	)


func test_hero_rows() -> void:
	var rows := UnitStats.rows("hero", 0, _sim())
	var d: Dictionary = GameData.UNITS.hero
	T.eq(_row(rows, "Health"), str(roundi(GameData.hp_of(d))), "hero health")
	T.eq(_row(rows, "Class"), "Hero", "hero class")
	# Playtest round 2 (2026-12): a Veil Mother stood on the card as "Captain" with the Captain's health.
	var sim := _sim()
	sim.sides[0].hero.key = "veil_mother"
	sim.sides[0].hero.max_hp = 4080.0
	var card := UnitStats.new()
	card.show_cards("", 0, -1, 0, sim, Color.RED)
	T.eq(card.keys(), ["veil_mother"], "her own card")
	T.eq(_row(UnitStats.rows("veil_mother", 0, sim), "Health"), "4080", "her own full health")
	card.free()
	T.ok(not _labels(rows).has("Morale"), "the Captain never breaks, no morale row")
	T.ok(not _labels(rows).has("Alive / start"), "no men row for one man")


func test_formation_is_the_bands_current_shape() -> void:
	var sim := _sim()
	T.eq(_row(UnitStats.rows("spearman", 0, sim), "Formation"), "Line", "a band starts in a line")
	var ids := sim.group_ids(0, "inf")
	sim.set_shape(0, ids, "wall")
	T.eq(
		_row(UnitStats.rows("spearman", 0, sim), "Formation"),
		GameData.SHAPES.wall.name,
		"after set_shape",
	)

# ---------- the panel in a battle ----------


func _battle(extra := { }) -> Battle:
	var st := Presets.make("field", 1)
	for k in extra:
		st.sides[0].units[k] = extra[k]
	var b: Battle = load("res://game/battle.tscn").instantiate()
	vp.add_child(b)
	b.start(st)
	b._deploy_done()
	return b


func _hold(key: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = key
	e.keycode = key
	e.pressed = down
	vp.push_input(e, true)


func _pointer_at(p: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = p
	e.global_position = p
	vp.push_input(e, true)


func _screen(b: Battle, u: SimUnit) -> Vector2:
	return b._screen_of(u)


func _foe(b: Battle, key: String) -> SimUnit:
	for u in b.sim.units:
		if u.side == 1 and not u.dead and u.key == key:
			return u
	return null


func _hover(b: Battle, u: SimUnit) -> void:
	b.camera.focus = u.pos
	b._slow_tick()
	_pointer_at(_screen(b, u))
	b._slow_tick()


func test_space_panel_follows_space_and_the_selection() -> void:
	var b := _battle()
	b.select_group("rng")
	T.ok(not b.hud.stats_visible(), "hidden until Space")
	_hold(KEY_SPACE, true)
	T.ok(b.hud.stats_visible(), "Space shows it")
	T.eq(b.hud.stats_keys(), ["hero", "archer"], "the Captain and the archers")
	_hold(KEY_SPACE, false)
	T.ok(not b.hud.stats_visible(), "release hides it")


func test_space_panel_mixed_selection_shows_the_largest_type_only() -> void:
	var b := _battle({ hunter = 4, squire = 6 }) # spearman 160, archer 120, recruit 80, rider 80, squire 6, hunter 4
	b.select_group("all")
	_hold(KEY_SPACE, true)
	T.eq(b.hud.stats_keys(), ["hero", "spearman"], "one troop card: the type with most men, and the Captain")
	T.eq(_row(UnitStats.rows("spearman", 0, b.sim, 160), "Selected / army"), "160 / 160", "the men row")
	_hold(KEY_SPACE, false)


func test_space_panel_hovered_type_wins_over_the_selection() -> void:
	var b := _battle()
	b.select_group("rng")
	_hold(KEY_SPACE, true)
	var foe := _foe(b, "charger")
	_hover(b, foe)
	T.eq(b.hud.stats_keys(), ["charger"], "the hovered foe type (the Dead have no Captain)")
	_pointer_at(Vector2(2, 2))
	b._slow_tick()
	T.eq(b.hud.stats_keys(), ["hero", "archer"], "pointer off: the selection again")
	_hold(KEY_SPACE, false)


func test_captain_card_follows_the_hovered_side() -> void:
	var st := Presets.make("field", 1)
	st.sides[1].hero = "hero" # a foe side with a Captain (the Dead have none in the data)
	var b: Battle = load("res://game/battle.tscn").instantiate()
	vp.add_child(b)
	b.start(st)
	b._deploy_done()
	b.selection.assign([] as Array[int])
	b.selected_group = ""
	_hold(KEY_SPACE, true)
	T.eq(b.hud.stats_keys(), ["hero"], "nothing selected, nothing hovered: the Captain alone")
	T.eq(b.hud.stats_panel().captain_side(), 0, "the own Captain's")
	_hover(b, _foe(b, "charger"))
	T.eq(b.hud.stats_keys(), ["hero", "charger"], "a foe with a Captain: his card and the type's")
	T.eq(b.hud.stats_panel().captain_side(), 1, "the Captain card is the foe's")
	_pointer_at(Vector2(2, 2))
	b._slow_tick()
	T.eq(b.hud.stats_panel().captain_side(), 0, "pointer off: back to the own Captain")
	b.sim.sides[0].hero.dead = true
	b._slow_tick()
	T.eq(b.hud.stats_keys(), [], "no Captain, nothing selected, nothing hovered: no panel")
	T.ok(not b.hud.stats_visible(), "hidden")
	b.select_group("rng")
	b._slow_tick()
	T.eq(b.hud.stats_keys(), ["archer"], "his Captain dead: no Captain card, the troop card stays")
	_hold(KEY_SPACE, false)


func test_the_dead_have_no_captain_card() -> void:
	var b := _battle()
	T.ok(b.sim.sides[1].hero == null, "the Dead have no hero (field preset)")
	b.selection.assign([] as Array[int])
	b.selected_group = ""
	_hold(KEY_SPACE, true)
	_hover(b, _foe(b, "swarm"))
	T.eq(b.hud.stats_keys(), ["swarm"], "a side without a hero: no Captain card")
	_hold(KEY_SPACE, false)


func test_space_panel_hero_hover_is_the_captain_card_only() -> void:
	var b := _battle()
	b.selection.assign([] as Array[int])
	b.selected_group = ""
	_hold(KEY_SPACE, true)
	_hover(b, b.sim.sides[0].hero)
	T.eq(b.hud.stats_keys(), ["hero"], "the Captain under the pointer: his card, no second one")
	_hold(KEY_SPACE, false)


func test_space_panel_hidden_on_pause_and_end() -> void:
	var b := _battle()
	b.select_group("inf")
	_hold(KEY_SPACE, true)
	T.ok(b.hud.stats_visible(), "shown")
	b.set_paused(true)
	T.ok(not b.hud.stats_visible(), "pause hides it")
	_hold(KEY_SPACE, false)
	b.set_paused(false)
	T.ok(not b.hud.stats_visible(), "and it stays hidden after the release")
	_hold(KEY_SPACE, true)
	T.ok(b.hud.stats_visible(), "held again: back")
	b.over = true
	b._slow_tick()
	T.ok(not b.hud.stats_visible(), "the end hides it")
	_hold(KEY_SPACE, false)


func test_space_panel_shows_wall_troops_by_type() -> void:
	var st := Presets.make("defence", 1)
	var b: Battle = load("res://game/battle.tscn").instantiate()
	vp.add_child(b)
	b.start(st)
	b._deploy_done()
	var ids: Array[int] = []
	for u in b.sim.units:
		if u.side == b.human and u.on_wall and not u.dead:
			ids.append(u.id)
	T.ok(ids.size() > 0, "the defender has troops on the wall")
	b.selected_group = ""
	b.selection.assign(ids)
	_hold(KEY_SPACE, true)
	T.ok(b.hud.stats_visible() and b.hud.stats_keys().size() >= 1, "wall troops show by type")
	_hold(KEY_SPACE, false)


func test_panel_is_readable_and_clear_of_the_command_bar() -> void:
	var b := _battle({ hunter = 4, squire = 6 })
	b.select_group("rng") # the archers: the most rows of the troop cards
	_hold(KEY_SPACE, true)
	var p := b.hud.stats_panel()
	await tree.process_frame
	await tree.process_frame
	var r := p.get_global_rect()
	var screen := Rect2(Vector2.ZERO, Vector2(1280, 800))
	T.ok(screen.encloses(r), "the panel is on the screen at 1280x800: %s" % r)
	var plates: Rect2 = b.hud.bar.plates()[0].get_global_rect() # the plates are the top row of the bar
	T.ok(
		r.end.y <= plates.position.y,
		"it ends above the plates and the cards: %s vs %s" % [r, plates],
	)
	T.eq(b.hud.stats_keys(), ["hero", "archer"], "two cards")
	T.ok(r.size.x <= 620.0, "two compact cards, 620 px wide at most: %s" % r.size.x)
	T.ok(r.position.x < 20.0, "at the left edge: %s" % r)
	T.ok(not r.has_point(Vector2(640, 400)), "the centre of the screen stays clear: %s" % r)
	for l: Label in p.find_children("*", "Label", true, false):
		T.ok(l.get_theme_font_size("font_size") >= 18, "text 18 px or more: %s" % l.text)
	_hold(KEY_SPACE, false)


## Phase 7 Task 1: riders beat three classes now (BEATS lists), so theirs is the longest troop card; it still fits.
func test_rider_card_fits_above_the_command_bar() -> void:
	var b := _battle() # the field preset's riders
	b.select_group("cav")
	_hold(KEY_SPACE, true)
	var p := b.hud.stats_panel()
	await tree.process_frame
	await tree.process_frame
	var r := p.get_global_rect()
	T.eq(b.hud.stats_keys(), ["hero", "rider"], "the rider's card")
	T.ok(Rect2(Vector2.ZERO, Vector2(1280, 800)).encloses(r), "on the screen at 1280x800: %s" % r)
	T.ok(r.end.y <= b.hud.bar.plates()[0].get_global_rect().position.y, "above the plates: %s" % r)
	_hold(KEY_SPACE, false)


func test_men_row_says_selected_over_army() -> void:
	var sim := _sim()
	var hover := UnitStats.rows("spearman", 0, sim)
	T.eq(_row(hover, "Alive / start"), "160 / 160", "a hovered type: alive over the start")
	var picked := UnitStats.rows("spearman", 0, sim, 3)
	T.eq(_row(picked, "Selected / army"), "3 / 160", "a selection: selected over the men in the army")
	T.ok(not _labels(picked).has("Alive / start"), "one men row only")


func _texts(n: Node, out: Array) -> Array:
	if n is Label:
		out.append(n.text)
	for ch in n.get_children():
		_texts(ch, out)
	return out


## Part 1 review: hovering an own type that is not in the selection shows the plain "Alive / start" row, not "0 / N".
func test_hovered_own_type_outside_the_selection_shows_alive_over_start() -> void:
	var b := _battle()
	b.select_group("rng") # archers selected
	_hold(KEY_SPACE, true)
	var own: SimUnit = null
	for u in b.sim.units:
		if u.side == 0 and not u.dead and u.key == "spearman":
			own = u
			break
	_hover(b, own)
	T.eq(b.hud.stats_keys(), ["hero", "spearman"], "the Captain and the hovered own type")
	var t := _texts(b.hud.stats_panel(), [])
	T.ok("Alive / start" in t, "alive over start: %s" % [t])
	T.ok(not ("Selected / army" in t), "no selected row for a type outside the selection")
	_hold(KEY_SPACE, false)


# ---------- phase 7 Task 10: tier, subclass, traits, spell, glyphs ----------

const NEW_GLYPHS := ["crossbow", "halberd", "lantern", "candle", "roteye", "ram", "shovel"]


func test_tier_and_subclass_rows_for_every_troop() -> void:
	var sim := _sim()
	for k: String in GameData.UNITS:
		var d: Dictionary = GameData.UNITS[k]
		if d.cls == "hero" or d.cls == "structure":
			continue
		var rows := UnitStats.rows(k, 0, sim)
		T.eq(_row(rows, "Tier"), str(d.tier) + (", called" if d.get("summoned", false) else ", hired" if d.tier == 1 else ", promoted"), "%s: its tier" % k)
		T.eq(_row(rows, "Kind"), String(d.sub).capitalize(), "%s: its subclass" % k)
	T.ok(not _labels(UnitStats.rows("hero", 0, sim)).has("Tier"), "the Captain has no tier")


func test_trait_rows_where_the_block_has_the_trait() -> void:
	var sim := _sim()
	for k: String in GameData.UNITS:
		var d: Dictionary = GameData.UNITS[k]
		if d.cls == "structure":
			continue
		var rows := UnitStats.rows(k, 0, sim)
		T.eq(_labels(rows).has("Brace"), d.get("brace", false), "%s: Brace row iff brace" % k)
		T.eq(_labels(rows).has("Shield"), d.get("shield", false), "%s: Shield row iff shield" % k)
		T.eq(_labels(rows).has("Cleave"), d.get("cleave", 1) > 1, "%s: Cleave row iff cleave" % k)
		T.eq(_labels(rows).has("Called"), d.get("summoned", false), "%s: Called row iff summoned" % k)
		T.eq(_labels(rows).has("Martyr"), d.get("martyr", false), "%s: Martyr row iff martyr" % k)
		T.eq(_labels(rows).has("Spell") or _labels(rows).has("Craft"), d.has("spell"), "%s: Spell (or Craft) row iff spell" % k)
		T.eq(_labels(rows).has("Engine"), d.get("engine", false), "%s: Engine row iff engine" % k)
		T.eq(_labels(rows).has("Gate dmg"), d.get("gate_mult", 1.0) != 1.0, "%s: Gate dmg row iff gate_mult" % k)
		T.eq(_labels(rows).has("Ladders"), d.get("ladder_work", 1.0) != 1.0, "%s: Ladders row iff ladder_work" % k)
		for c: String in d.get("vs", { }):
			var v := _row(rows, "Dmg vs " + GameData.GROUP_NAMES[c])
			T.ok(v.begins_with("+") and v.substr(1).is_valid_float(), "%s: a vs row reads +N (%s)" % [k, v])
	T.eq(_row(UnitStats.rows("halberdier", 0, sim), "Brace"), "also while walking", "plain words for brace")
	T.eq(_row(UnitStats.rows("swordsman", 0, sim), "Shield"), "arrows from the front x%s" % String.num(GameData.SHIELD_RANGED_IN, 1), "plain words for shield")
	T.eq(_row(UnitStats.rows("ram", 0, sim), "Engine"), "hits gates only", "the ram")
	T.eq(_row(UnitStats.rows("mangonel", 0, sim), "Engine"), "hits towers, walls, then gates", "the mangonel")
	T.eq(_row(UnitStats.rows("colossus", 0, sim), "Cleave"), "hits up to 3 foes", "plain words for cleave")
	T.eq(_row(UnitStats.rows("ash_fiend", 0, sim), "Called"), "never a loss, never routs", "plain words for a summoned troop")
	T.eq(_row(UnitStats.rows("zealot", 0, sim), "Martyr"), "heals cost it health", "plain words for a martyr")
	T.eq(_row(UnitStats.rows("ram", 0, sim), "Roof"), "arrows x0.25", "the roof reads its own number")
	T.eq(UnitStats.vs_text("halberdier", sim, "Cavalry"), "+%s dmg vs Cavalry" % _row(UnitStats.rows("halberdier", 0, sim), "Dmg vs Cavalry").substr(1), "the sentence form")


func test_spell_row_and_text_come_from_the_spell() -> void:
	var sim := _sim()
	for k: String in GameData.UNITS:
		var d: Dictionary = GameData.UNITS[k]
		if not d.has("spell"):
			continue
		var sp: Dictionary = GameData.SPELLS[d.spell]
		T.eq(_row(UnitStats.rows(k, 0, sim), "Craft" if sp.get("craft", false) else "Spell"), sp.name, "%s: the spell's name" % k)
		T.ok(UnitStats.spell_text(k).contains(sp.desc), "%s: the spell's words" % k)
		T.ok(not _labels(UnitStats.rows(k, 0, sim)).any(func(l: String) -> bool: return l.begins_with("Dmg vs") or l == "Pierce"), "%s: a spell passes armour and the class counters" % k)
	T.eq(UnitStats.spell_text("spearman"), "", "no spell, no text")


func test_every_unit_icon_is_its_own_glyph_where_the_silhouette_needs_one() -> void:
	var want := { halberdier = "helm_halberd", crossbowman = "bow_cross", lamp_sister = "staff_lamp", chaplain = "staff_candle", rot_cantor = "staff_rot", ram = "engine_ram", gravedigger = "spade_grave", corpse_candle = "staff_grave" } # phase E Task 9b: "<base>_<detail>"
	for k: String in want:
		T.eq(GameData.UNITS[k].icon, want[k], "%s draws %s" % [k, want[k]])
	for k: String in GameData.UNITS:
		if GameData.UNITS[k].cls != "structure":
			T.ok(InkIcons.has(GameData.UNITS[k].get("icon", "")), "%s has an icon" % k)


## Draws every InkIcons kind (headless has no pixels to read: this checks each draw call runs through).
class Sheet:
	extends Control
	var drawn: Array[String] = []


	func _draw() -> void:
		for i in InkIcons.KINDS.size():
			InkIcons.draw(self, Rect2(Vector2(i % 16, i / 16) * 40.0, Vector2(40, 40)), InkIcons.KINDS[i])
			drawn.append(InkIcons.KINDS[i])


func test_every_ink_icon_kind_draws() -> void:
	for g: String in NEW_GLYPHS:
		T.ok(InkIcons.has(g), "kind %s exists" % g)
	var sheet := Sheet.new()
	sheet.size = Vector2(640, 400)
	vp.add_child(sheet)
	await tree.process_frame
	await tree.process_frame
	T.eq(sheet.drawn.size(), InkIcons.KINDS.size(), "every kind drew (see tests/render_ink_shot.gd for the picture)")
	sheet.queue_free()


func test_the_longest_cards_fit_above_the_command_bar() -> void:
	var b := _battle({ crossbowman = 4, lamp_sister = 2 })
	for cls in ["rng", "mage"]:
		b.select_group(cls)
		_hold(KEY_SPACE, true)
		await tree.process_frame
		await tree.process_frame
		var r := b.hud.stats_panel().get_global_rect()
		T.ok(Rect2(Vector2.ZERO, Vector2(1280, 800)).encloses(r), "%s: on the screen: %s" % [cls, r])
		T.ok(r.end.y <= b.hud.bar.plates()[0].get_global_rect().position.y, "%s: above the plates: %s" % [cls, r])
		_hold(KEY_SPACE, false)


## PLAY-18: the longest card is compact and stays clear of the top bar at 1280x800.
func test_the_longest_card_is_compact_and_clear_of_the_top_bar() -> void:
	var b := _battle({ lamp_sister = 2 })
	b.select_group("mage")
	_hold(KEY_SPACE, true)
	await tree.process_frame
	await tree.process_frame
	var r := b.hud.stats_panel().get_global_rect()
	var bar_bottom: float = b.hud.top_bar.get_global_rect().end.y
	T.ok(r.position.y >= bar_bottom, "the panel starts under the top bar: %s vs %s" % [r.position.y, bar_bottom])
	_hold(KEY_SPACE, false)
