extends RefCounted
## Phase E Task 9: the regiment card bar (layout B), the help, the end panel cards and the health bar of the stat card.
## The battle cases are built the way the game builds them: Presets.make for the armies, the sim's own _die and
## _set_morale for the damage, Battle._slow_tick for the refresh, BattleHud.show_result with the sim's result().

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


## The first band of the person's side with at least `n` living men: its id.
func band_with(b: Battle, n: int) -> int:
	var men := { }
	for u in b.sim.units:
		if u.side == b.human and u.band >= 0 and not u.dead:
			men[u.band] = men.get(u.band, 0) + 1
	for band: int in men:
		if men[band] >= n:
			return band
	return -1


func living(b: Battle, band: int) -> Array[SimUnit]:
	var out: Array[SimUnit] = []
	for u in b.sim.units:
		if u.side == b.human and u.band == band and not u.dead:
			out.append(u)
	return out


func test_layout_one_row() -> void:
	var cards: Array[Dictionary] = []
	for i in 1:
		cards.append({box = "hero"})
	for i in 4:
		cards.append({box = "inf"})
	for i in 3:
		cards.append({box = "rng"})
	for i in 2:
		cards.append({box = "cav"})
	var out := CommandBar.layout(cards, 1280.0)
	T.eq(out.size(), 10, "one result per card")
	for r: Dictionary in out:
		T.eq(r.w, CommandBar.CARD_W, "full card width")
		T.eq(r.h, CommandBar.CARD_H, "full card height")
		T.eq(r.y, CommandBar.BOX_PAD, "one row, at the top pad")
	for i in range(1, out.size()):
		T.ok(out[i].x > out[i - 1].x, "cards laid left to right")
	T.ok(out[0].x >= 0.0, "the first card is on screen")
	T.ok(out[-1].x + out[-1].w <= 1280.0, "the last card is on screen")
	var gap: float = out[5].x - (out[4].x + out[4].w) # last inf (index 4) to first rng (index 5)
	T.ok(gap > CommandBar.CARD_GAP, "a box gap between classes")


func test_layout_wraps_big_army() -> void:
	var cards: Array[Dictionary] = []
	for i in 1:
		cards.append({box = "hero"})
	for i in 10:
		cards.append({box = "inf"})
	for i in 8:
		cards.append({box = "rng"})
	for i in 5:
		cards.append({box = "cav"})
	var out := CommandBar.layout(cards, 1280.0)
	T.eq(out.size(), 24, "one result per card")
	var max_y := 0.0
	for r: Dictionary in out:
		T.eq(r.w, CommandBar.SMALL_W, "small card width")
		T.ok(r.x >= 0.0 and r.x + r.w <= 1280.0, "the card is on screen")
		T.ok(
			r.y + r.h <= 3.0 * (CommandBar.SMALL_H + CommandBar.CARD_GAP) + CommandBar.BOX_PAD,
			"at most three rows",
		)
		max_y = maxf(max_y, r.y)
	T.ok(max_y > CommandBar.BOX_PAD, "more than one row")
	for i in out.size():
		for j in range(i + 1, out.size()):
			var a: Dictionary = out[i]
			var b: Dictionary = out[j]
			T.ok(
				not Rect2(a.x, a.y, a.w, a.h).intersects(Rect2(b.x, b.y, b.w, b.h)),
				"cards do not overlap",
			)


func test_layout_empty() -> void:
	var cards: Array[Dictionary] = []
	T.eq(CommandBar.layout(cards, 1280.0).size(), 0, "no cards, no layout")


func test_card_shows_men_and_morale() -> void:
	var c := UnitCard.new()
	vp.add_child(c)
	c.set_troop("sword", 60, 0.7, 0, Color.RED)
	c.set_regiment(41, 60, 0.4, 1)
	T.eq(c.count_text(), "41/60", "a regiment card says men over full")
	T.ok(is_equal_approx(c.morale_share(), 0.4), "and holds its morale share")
	T.eq(c.border_colour(), UnitCard.AMBER, "wavering: amber")
	# the same through the game: cut a regiment down, shake it, break it
	var b := start()
	var band := band_with(b, 10)
	T.ok(band >= 0, "the person's side has a regiment")
	var full: int = b.sim.sides[b.human].bands[band].men0
	for i in 5:
		var u := living(b, band)[0]
		u.hp = 0.0
		b.sim._die(u)
	var bd: Dictionary = b.sim.sides[b.human].bands[band]
	b.sim._set_morale(b.human, band, bd.max_morale * 0.2)
	b._slow_tick()
	var card := b.hud.bar.regiment_card(band)
	T.ok(card != null and card.is_visible_in_tree(), "the regiment has a card")
	T.eq(card.count_text(), "%d/%d" % [full - 5, full], "men over the men it started with")
	T.ok(is_equal_approx(card.morale_share(), 0.2), "its morale")
	T.eq(card.border_colour(), UnitCard.AMBER, "wavering below the waver line")
	b.sim._set_morale(b.human, band, 0.0)
	b._slow_tick()
	T.eq(card.border_colour(), UnitCard.RED, "a broken regiment is red")


func test_card_click_selects_the_regiment() -> void:
	var b := start()
	var band := band_with(b, 10)
	b._slow_tick()
	var card := b.hud.bar.regiment_card(band)
	card.pressed.emit()
	var ids: Array[int] = []
	for u in living(b, band):
		ids.append(u.id)
	ids.sort()
	T.eq(b.selection, ids, "a click on a card selects that regiment")
	T.ok(card.selected, "and its card shows gold")


func test_boxes_have_a_heading_with_the_group_number_and_the_rest_are_ungrouped() -> void:
	var b := start()
	b._slow_tick()
	T.eq(b.hud.bar.head(0).text, "Ungrouped", "a new battle: every card is Ungrouped")
	for slot in range(1, Controls.GROUP_SLOTS + 1):
		T.ok(not b.hud.bar.head(slot).visible, "no group %d box yet" % slot)
	b.select_group("inf") # Ctrl + 2 saves the infantry as group 2: its box is numbered, the others stay Ungrouped
	b.save_group(2)
	b._slow_tick()
	T.ok(b.hud.bar.head(2).visible and b.hud.bar.head(2).text.begins_with("2"), "the heading of box 2 begins with its number: %s" % b.hud.bar.head(2).text)
	T.ok(not b.hud.bar.head(1).visible, "a group nobody made has no box")


func test_waiting_cards_and_the_reorder_drag() -> void:
	var b: Battle = load("res://game/battle.tscn").instantiate()
	vp.add_child(b)
	b.start(load("res://tests/test_reinforcements.gd").new().setup(8, 60, 300)) # the creator the cap tests use
	T.ok(b.deploying, "in deployment")
	b._slow_tick()
	var w: Array[Dictionary] = b.sim.waiting(b.human)
	T.ok(w.size() >= 2, "regiments wait")
	T.eq(b.hud.bar.waiting_cards().size(), w.size(), "a card for each waiting regiment")
	var first: int = w[0].id
	b.hud.bar.drop_waiting(0, w.size() - 1) # what dropping the first card on the last does
	T.eq(b.sim.waiting(b.human)[w.size() - 1].id, first, "the first now enters last")
	T.eq(b.hud.bar.waiting_cards().size(), w.size(), "still a card for each")
	b._deploy_done()
	b.hud.bar.drop_waiting(0, 1)
	T.eq(b.sim.waiting(b.human)[0].id, w[1].id, "after Start a drop changes nothing")


func test_help_mentions_flank_front() -> void:
	var t := BattleHud.help_text()
	for word in ["REGIMENTS", "ranks", "front", "flank", "charge", "rallies", "shattered", "waiting", "card"]:
		T.ok(t.contains(word), "the help says '%s'" % word)
	var low := t.to_lower()
	T.ok(low.contains("facing") and low.contains("side or back"), "the flank rule is by the regiment's facing")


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
	T.ok(hp.size() > 3 and is_equal_approx(hp[3], 0.5), "the bar's share")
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
