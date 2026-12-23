extends RefCounted
## Task 6: the one regiment card bar (no class boxes, group badges, waiting strip at the end).
## The battle is built the way the game does: Presets.make, Battle.start, BattleHud.cards(). The bar layout is tested
## directly against CommandBar.layout with 20 regiments and 4 waiting at 1280 wide.

var tree: SceneTree
var vp: SubViewport


func needs_tree() -> bool:
	return true


func setup() -> void:
	Controls.ensure()
	vp = SubViewport.new()
	vp.size = Vector2i(1280, 800)
	tree.root.add_child(vp)


func teardown() -> void:
	vp.free()


func start(preset := "skirmish") -> Battle:
	var b: Battle = load("res://game/battle.tscn").instantiate()
	vp.add_child(b)
	b.start(Presets.make(preset, 1))
	b._deploy_done()
	return b


func living(b: Battle, band: int) -> Array[SimUnit]:
	var out: Array[SimUnit] = []
	for u in b.sim.units:
		if u.side == b.human and u.band == band and not u.dead:
			out.append(u)
	return out


func band_with(b: Battle, n: int) -> int:
	var men := { }
	for u in b.sim.units:
		if u.side == b.human and u.band >= 0 and not u.dead:
			men[u.band] = men.get(u.band, 0) + 1
	for band: int in men:
		if men[band] >= n:
			return band
	return -1


## No class boxes, no headings: one flat card per regiment in army order, each with a group field (0 = none).
func test_cards_are_flat_in_army_order_with_a_group_field() -> void:
	var b := start()
	b._slow_tick()
	var cards := b.hud.cards()
	T.ok(cards.size() > 0, "the person's side has regiments")
	var last := -1
	for c: Dictionary in cards:
		T.ok(c.has("band") and c.has("key") and c.has("icon") and c.has("men")
			and c.has("full") and c.has("morale") and c.has("state")
			and c.has("selected") and c.has("name") and c.has("group"), "card has every field: " + str(c))
		T.ok(c.group == 0 or (c.group >= 1 and c.group <= Controls.GROUP_SLOTS), "group is 0 or a slot: " + str(c.group))
		T.ok(c.band > last, "army order, bands ascending")
		last = c.band
		T.ok(c.men <= c.full and c.men > 0, "men over full, at least one man")
		T.ok(c.morale >= 0.0 and c.morale <= 1.0, "morale 0..1")
		T.ok(c.state >= 0 and c.state <= 2, "state 0 steady / 1 wavering / 2 routing")


## A regiment in saved group 3 shows badge "3" on its card.
func test_a_group_three_card_shows_badge_three() -> void:
	var b := start("skirmish")
	b.select_group("inf")
	b.save_group(3)
	b._slow_tick()
	var band := band_with(b, 5)
	T.ok(band >= 0, "the person's side has a regiment")
	var card := b.hud.bar.regiment_card(band)
	T.ok(card != null, "the regiment has a card")
	T.eq(card.group_number, 3, "badge 3 on a group-3 card: " + str(card.group_number))


## Clicking a card selects that regiment, as today.
func test_card_click_selects_the_regiment() -> void:
	var b := start()
	var band := band_with(b, 10)
	T.ok(band >= 0, "the person's side has a regiment")
	b._slow_tick()
	var card := b.hud.bar.regiment_card(band)
	T.ok(card != null, "the regiment has a card")
	card.pressed.emit()
	var ids: Array[int] = []
	for u in living(b, band):
		ids.append(u.id)
	ids.sort()
	T.eq(b.selection, ids, "a click on a card selects that regiment")
	T.ok(card.selected, "and its card shows gold")


## Cards shrink to 70 % then wrap to a second row, and never overlap.
func test_layout_shrinks_and_wraps() -> void:
	var cards: Array[Dictionary] = []
	for i in 20:
		cards.append({})
	var out := CommandBar.layout(cards, 1280.0)
	T.eq(out.size(), 20, "one result per card")
	var small := 0
	for r: Rect2 in out:
		if r.size.x < CommandBar.CARD_W:
			small += 1
		T.ok(r.position.x >= 0.0 and r.position.x + r.size.x <= 1280.0, "the card is on screen")
		T.ok(r.size.y == CommandBar.CARD_H or r.size.y == CommandBar.SMALL_H, "full or shrunken height")
	T.ok(small > 0, "cards shrank to 70 %")
	for i in out.size():
		for j in range(i + 1, out.size()):
			T.ok(not out[i].intersects(out[j]), "cards do not overlap")


## Review Focus 5: 20 regiments plus 4 waiting at 1280 fit without overlapping the Captain card or the minimap.
func test_twenty_regiments_plus_four_waiting_fit_1280() -> void:
	var cards: Array[Dictionary] = []
	for i in 20:
		cards.append({band = i, key = "spearman", icon = "spear", men = 40, full = 60, morale = 0.8, state = 0, selected = i == 0, name = "Spearmen", group = 0})
	var waiting: Array[Dictionary] = []
	for i in 4:
		waiting.append({icon = "spear", men = 60, full = 60, name = "Spearmen"})
	var bar := CommandBar.new()
	bar.theme = UiTheme.make()
	bar.colour = Color("#3f5f9e")
	bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bar.offset_bottom = -CommandBar.MARGIN
	# reserve the Captain card's end and the minimap's end of the bottom edge, as the battle HUD does
	bar.reserved_left = BattleHud.CAPTAIN_W + 8.0
	bar.reserved_right = BattleHud.MINIMAP_W + 8.0
	vp.add_child(bar)
	await tree.process_frame
	bar.refresh(cards, waiting, false)
	await tree.process_frame
	var screen := Rect2(0, 0, 1280, 800)
	var captain := Rect2(0, 800 - CommandBar.MARGIN - BattleHud.CAPTAIN_H, BattleHud.CAPTAIN_W, BattleHud.CAPTAIN_H)
	var minimap := Rect2(1280 - CommandBar.MARGIN - BattleHud.MINIMAP_W, 800 - CommandBar.MARGIN - BattleHud.MINIMAP_H, BattleHud.MINIMAP_W, BattleHud.MINIMAP_H)
	var rects: Array[Rect2] = []
	var n := 0
	for ch in bar.get_children():
		_collect_rects(ch, rects)
	T.eq(rects.size(), 24, "a card for every regiment and every waiting regiment")
	for r: Rect2 in rects:
		T.ok(screen.encloses(r), "on screen: " + str(r))
		T.ok(not r.intersects(captain), "clear of the Captain card: " + str(r))
		T.ok(not r.intersects(minimap), "clear of the minimap: " + str(r))
	for i in rects.size():
		for j in range(i + 1, rects.size()):
			T.ok(not rects[i].intersects(rects[j]), "no overlap: %s %s" % [rects[i], rects[j]])


func _collect_rects(node: Node, out: Array[Rect2]) -> void:
	for ch in node.get_children():
		if ch is UnitCard:
			out.append(ch.get_global_rect())
		_collect_rects(ch, out)


## The waiting strip shows a card for each waiting regiment.
func test_waiting_strip_shows_each_waiting_regiment() -> void:
	var waiting: Array[Dictionary] = []
	for i in 4:
		waiting.append({icon = "spear", men = 60, full = 60, name = "Spearmen"})
	var bar := CommandBar.new()
	bar.theme = UiTheme.make()
	vp.add_child(bar)
	await tree.process_frame
	var empty: Array[Dictionary] = []
	bar.refresh(empty, waiting, false)
	await tree.process_frame
	T.eq(bar.waiting_cards().size(), 4, "a waiting card for each waiting regiment")


func test_end_panel_cards() -> void:
	var b := start()
	for i in 4: # a few dead of each side so there are losses to show
		for side in 2:
			for u in b.sim.units:
				if u.side == side and u.band >= 0 and not u.dead:
					u.hp = 0.0
					b.sim._die(u)
					break
	var r := b.sim.result()
	b.hud.show_result(r)
	T.ok(not b.hud.result_text().contains("survivors"), "no survivor sentence any more")
	for side in r.survivors.size():
		var keys: Array[String] = []
		for k: String in GameData.UNITS:
			if r.survivors[side].has(k) or r.losses[side].has(k):
				keys.append(k)
		var cards := b.hud.result_cards(side)
		T.eq(cards.size(), keys.size(), "side %d: a card per troop type" % side)
		for i in mini(cards.size(), keys.size()):
			var k := keys[i]
			T.eq(cards[i].ink_icon(), GameData.UNITS[k].icon, "the card's icon is its troop's")
			T.eq(cards[i].count_text(), str(r.survivors[side].get(k, 0)), "survivors of %s" % k)
			var lost: int = r.losses[side].get(k, 0)
			T.eq(cards[i].loss_text(), "-%d" % lost if lost > 0 else "", "losses of %s (no line when none)" % k)


func test_health_bar_current() -> void:
	var b := start()
	var key := ""
	for u in b.sim.units:
		if u.side == b.human and u.band >= 0 and not u.dead:
			key = u.key
			break
	var mine: Array[SimUnit] = []
	for u in b.sim.units:
		if u.side == b.human and u.key == key and not u.dead:
			mine.append(u)
	var full := roundi(mine[0].max_hp)
	# the values: with the average current health known, "current / full" and the share
	var rows := UnitStats.rows(key, b.human, b.sim, mine.size(), full * 0.5)
	var hp: Array = rows.filter(func(r: Array) -> bool: return r[0] == "Health")[0]
	T.eq(hp[1], "%d / %d" % [roundi(full * 0.5), full], "current over full")
	T.ok(hp.size() > 3 and absf(hp[3] - 0.5) < 0.01, "the bar's share") # full is rounded, max_hp is not
	var plain: Array = UnitStats.rows(key, b.human, b.sim).filter(func(r: Array) -> bool: return r[0] == "Health")[0]
	T.eq(plain[1], str(full), "with no current health known it is the full number, as before")
	# the panel through the game: hurt every man of the type to a third, select them, hold Space
	for u in mine:
		u.hp = u.max_hp / 3.0
	b.selection.assign(mine.map(func(u: SimUnit) -> int: return u.id))
	b.ranges_held = true
	b._refresh_stats()
	var bars := bars_in(b.hud.stats_panel())
	var found := false
	for bar in bars:
		if bar.text == "%d / %d" % [roundi(full / 3.0), full]:
			found = true
			T.ok(is_equal_approx(bar.share, 1.0 / 3.0), "filled to a third")
	T.ok(found, "the stat card shows the average current health inside the bar")


func bars_in(root: Node, out: Array = []) -> Array:
	for ch in root.get_children():
		if ch is UnitStats.HealthBar:
			out.append(ch)
		bars_in(ch, out)
	return out


## PLAY-18: a card says what its regiment was told: the order, a formation other than the line, a run.
func test_cards_carry_order_marks() -> void:
	var b := start()
	b._slow_tick()
	for c: Dictionary in b.hud.cards():
		T.ok(c.marks.size() >= 1 and c.marks[0] in ["hold", "follow", "charge"], "the first mark is the order")
	var band := -1
	for c: Dictionary in b.hud.cards():
		band = c.band
		break
	b.sim.sides[b.human].bands[band].shape = "wedge"
	var found := false
	for c: Dictionary in b.hud.cards():
		if c.band == band:
			found = "shape_wedge" in c.marks
	T.ok(found, "a wedge shows its formation mark")
	b.sim.sides[b.human].bands[band].order = BattleSim.Order.FOLLOW
	var mark := func() -> String: return b.hud.cards().filter(func(c: Dictionary) -> bool: return c.band == band)[0].marks[0]
	T.eq(mark.call(), "follow", "it follows its hero")
	b.sim.sides[b.human].hero.dead = true
	T.eq(mark.call(), "hold", "with nobody to follow it holds") # playtest round 3: "Follows the Captain" in an army without a hero


## Playtest round 3 (2026-12): a giant's card said "1 of 1 men" and not how hurt he was, nor what he is for.
func test_a_giants_card_tells_his_health_and_his_use() -> void:
	var bar := CommandBar.new()
	vp.add_child(bar)
	bar.set_deferred(&"size", Vector2(1280, 200))
	await tree.process_frame
	var cards: Array[Dictionary] = [
		{ key = "colossus", name = "Horned Colossus", men = 1, full = 1, hp = 1179.5, max_hp = 1800.0 },
		{ key = "brute", name = "Tusk Brute", men = 40, full = 60, hp = 900.0, max_hp = 1000.0 },
	]
	bar.refresh(cards)
	var tip: String = bar._regs[0].tooltip_text
	T.ok("1180 of 1800 health" in tip and "Hits 3 men at a blow, batters gates, too big for ladders" in tip, tip)
	T.ok("40 of 60 men" in bar._regs[1].tooltip_text, bar._regs[1].tooltip_text)
	bar.free()


## The first wording said a ram "breaks walls and towers from afar", and nothing of a Mangonel.
func test_an_engine_says_what_it_hits() -> void:
	T.eq(UnitStats.role_words("ram"), "hits gates only, never men", "at arm's length")
	T.eq(UnitStats.role_words("mangonel"), "hits towers, walls, then gates, never men", "a shooter")
	T.eq(UnitStats.role_words("rock_thrower"), "hits towers, walls, then gates, and the men by them", "its boulder bursts")


## Playtest round 3 (2026-12): a regiment under a spell did not say so, and a mage's card named its spell without what it does.
func test_a_card_tells_the_spells_on_its_regiment() -> void:
	var b := start()
	var u: SimUnit = b.sim.units.filter(func(m: SimUnit) -> bool: return m.side == b.human and m.band >= 0)[0]
	b.sim.apply_effect(u, "steadfast")
	var card: Dictionary = b.hud.cards().filter(func(c: Dictionary) -> bool: return c.band == u.band)[0]
	T.eq(card.fx, { steadfast = 1 }, "one man carries it")
	var bar := CommandBar.new()
	vp.add_child(bar)
	var cards: Array[Dictionary] = [card, { key = "lamp_sister", name = "Lamp Sister", men = 4, full = 4 }]
	bar.refresh(cards)
	T.ok("Steadfast on 1: +2 armour, x0.5 morale lost" in bar._regs[0].tooltip_text, bar._regs[0].tooltip_text)
	T.ok("Heals the worst wounded near it" in bar._regs[1].tooltip_text, bar._regs[1].tooltip_text)
	bar.free()
	for k: String in GameData.EFFECTS:
		T.ok(UnitStats.effect_words(k) != "", k)
	for k: String in GameData.SPELLS:
		T.ok(GameData.SPELLS[k].short != "", k)


## Owner 2026-12-22 (as in Total War): a card shows what its regiment is at, and whether it wins its melee.
func test_a_card_takes_the_state_of_its_regiment() -> void:
	var c := UnitCard.new()
	T.eq(c.doing, "", "standing: no mark")
	c.set_doing("fight", -1)
	T.eq([c.doing, c.edge], ["fight", -1], "a melee it loses")
	for what: String in ["fight", "shoot", "march"]:
		T.ok(InkIcons.KINDS.has(UnitCard.DOING_ICONS[what]), "%s has a picture" % what)
	c.free()


func test_pointing_at_a_card_shows_its_name_at_once() -> void:
	var c := UnitCard.new()
	vp.add_child(c)
	c.position = Vector2(1200, 700)
	c.tooltip_text = "Archer: 20 of 40 men, morale 80%"
	c.mouse_entered.emit()
	var p: Control = c.get_node("NamePanel")
	T.eq(p.get_child(0).get_child(0).text, "Archer", "the name on top")
	T.eq(p.get_child(0).get_child(1).text, "20 of 40 men, morale 80%", "the rest under it")
	T.ok(Rect2(0, 0, 1280, 800).encloses(p.get_global_rect()), "inside the screen: %s" % p.get_global_rect())
	T.ok(p.get_global_rect().end.y <= 700.0, "above the card")
	c.mouse_exited.emit()
	T.ok(p.is_queued_for_deletion(), "gone when the mouse leaves")
	c.free()


## Troops of no faction show without a faction's colour (playtest 2026-12: an unclaimed town's garrison wore the player's blue).
func test_unclaimed_troops_have_a_picture_without_colour() -> void:
	var card := UnitCard.new()
	card.kind = "spearman"
	T.eq(card.portrait, UnitCard.portrait_of("spearman"), "a faction's: the painted one")
	card.colour = CampaignData.UNOWNED
	T.eq(card.portrait, UnitCard.portrait_of("spearman", true), "nobody's: the plain one")
	T.ok(card.portrait != UnitCard.portrait_of("spearman"), "another picture")
	card.free()


## Owner 2026-12-23: the panel over a card says it with icons.
func test_the_card_panel_is_icons() -> void:
	var rows := CommandBar.panel_rows({ key = "recruit", men = 41, full = 60, morale = 0.4, state = 1, doing = "fight", edge = 1, marks = ["charge"], fx = { steadfast = 25 } })
	var flat: Array = rows.map(func(r: Array) -> Array: return r.map(func(i: Array) -> Array: return [i[0], i[1]]))
	T.eq(flat[0], [["shape_line", "41 / 60"], ["flame", "40% wavers"]], "men and morale")
	T.eq(flat[1], [["sword", "fights"], ["up", "wins"], ["charge", "charges"]], "what it does")
	T.eq(flat[2], [["helm", "Infantry"], ["up", "+65% on cavalry"], ["down", "weak to ranged"]], "its class")
	T.eq(flat[3], [["war_cry", "Steadfast 25"], ["armour", "+2"], ["flame", "-50% lost"]], "the spell on it")
	T.eq(rows[3][2][2], UnitCard.GOOD, "less morale lost is good")
	T.ok(UnitStats.effect_icons("rot").all(func(e: Array) -> bool: return not e[2]), "a rot is bad throughout")
	for k: String in GameData.UNITS:
		for r: Array in CommandBar.panel_rows({ key = k, men = 1, full = 2 }):
			for i: Array in r:
				T.ok(i[0] == "" or i[0] in InkIcons.KINDS, "%s: the icon %s" % [k, i[0]])
	T.eq(UnitStats.class_icons("colossus")[0][1], "Giant, counts as infantry", "a giant says it")
	var plate := UnitCard.name_plate()
	vp.add_child(plate)
	UnitCard.write_plate(plate, "Levy: 41 of 60 men", rows)
	T.eq(plate.get_child(0).get_child(2).get_child_count(), 11, "a line for each of the eleven items")
	T.ok(plate.size.x < 260.0, "the panel is narrow: %d" % plate.size.x)
	T.ok(not plate.get_child(0).get_child(1).visible, "no words under the name")
	UnitCard.write_plate(plate, "Levy: 41 of 60 men")
	T.ok(plate.get_child(0).get_child(1).visible and not plate.get_child(0).get_child(2).visible, "words without rows")
	plate.free()


## A regiment that is wiped out keeps its card, greyed and dead to the mouse, so the cards beside it stay where they are.
func test_a_lost_regiment_keeps_its_place() -> void:
	var b := start("field")
	b._slow_tick()
	var before := b.hud.cards().map(func(c: Dictionary) -> int: return c.band)
	var places := b.hud.bar.regiment_cards().map(func(c: UnitCard) -> Rect2: return c.get_rect())
	T.ok(before.size() > 3, "several regiments")
	for u in living(b, before[1]):
		b.sim._die(u)
	b._slow_tick()
	var after := b.hud.cards()
	T.eq(after.map(func(c: Dictionary) -> int: return c.band), before, "the same cards in the same order")
	T.eq(after[1].men, 0, "nobody left")
	T.ok(not after[1].selected and after[1].marks.is_empty(), "not selected, no order")
	T.eq(b.hud.bar.regiment_cards().map(func(c: UnitCard) -> Rect2: return c.get_rect()), places, "nothing moved")
	T.ok(b.hud.bar.regiment_card(before[1]).disabled, "it cannot be clicked")
	T.ok(not b.hud.bar.regiment_card(before[0]).disabled, "its neighbour can")


## Called troops come and go all battle: theirs do not pile up.
func test_a_gone_summoned_regiment_leaves_no_card() -> void:
	var b := start("field")
	var n := b.hud.cards().size()
	var key: String = GameData.UNITS.keys().filter(func(k: String) -> bool: return GameData.UNITS[k].get("summoned", false))[0]
	var band: int = b.hud.cards()[0].band
	b.sim.sides[b.human].bands[band].key = key
	for u in living(b, band):
		b.sim._die(u)
	T.eq(b.hud.cards().size(), n - 1, "its card is gone")
