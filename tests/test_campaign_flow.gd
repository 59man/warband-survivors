extends RefCounted
## Campaign and battle flow: the pre-battle panel, Fight handing a BattleSetup to Battle, a result applied when the
## campaign scene comes back, auto-resolve only when the odds allow it, a pending battle surviving a save, and the
## end of the campaign. Input goes through the viewport like real input.

const DIR := "user://test_flow_saves"
const SCREEN := Rect2(0, 0, 1280, 800)

var tree: SceneTree
var vp: SubViewport
var _saved_size := 1.0


func needs_tree() -> bool:
	return true


func setup() -> void:
	Controls.ensure()
	vp = SubViewport.new()
	vp.size = Vector2i(1280, 800)
	tree.root.add_child(vp)
	DirAccess.make_dir_recursive_absolute(DIR)
	for f in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR.path_join(f))
	CampaignScene.save_dir = DIR
	_saved_size = Settings.battle_size
	_reset_statics()


func teardown() -> void:
	vp.free()
	CampaignScene.current = null
	CampaignScene.save_dir = "user://test_runner_saves" # never the owner's saves
	Settings.battle_size = _saved_size
	_reset_statics()


func _reset_statics() -> void:
	Battle.pending = null
	Battle.return_scene = Battle.MENU_SCENE
	Battle.last_setup = null
	Battle.last_result = null


## Moves an army with the whole turn (and more) of points: the old two road steps, on cells.
func _go(c: Campaign, id: int, node: int) -> Dictionary:
	c.state.armies[c.army_index(id)].points = CampaignData.ARMY_POINTS * 10.0
	return c.move_to_node(id, node)


## A campaign with the Dead's army attacking Harrowgate, where the army of the Lantern Holds stands.
func _siege() -> Campaign:
	var c := Campaign.create(1)
	var id := c.add_army(1, 4, { swarm = 300 })
	_go(c, id, 0)
	T.storm(c, 0)
	return c


## The human army (100 x `mine` swarm, its Captain) attacks a Dead army of 100 swarm on node 4. Phase D Part 2: both
## armies keep their hero (every army has a champion), so the odds are the two sides' strengths, not the troops alone.
func _field(mine: int) -> Campaign:
	var c := Campaign.create(1)
	c.state.armies[0].regiments = c.state.new_regiments({ swarm = 100 * mine })
	c.add_army(1, 4, { swarm = 100 })
	_go(c, c.state.armies[0].id, 4)
	return c


func _scene(c: Campaign) -> CampaignScene:
	CampaignScene.current = c
	var s: CampaignScene = load("res://game/campaign_scene.tscn").instantiate()
	vp.add_child(s)
	return s


func _key(key: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = key
		e.keycode = key
		e.pressed = down
		vp.push_input(e, true)


func _pad(button: JoyButton) -> void:
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = button
		e.pressed = down
		vp.push_input(e, true)


func _widgets(root: Node, out: Array[Control] = []) -> Array[Control]:
	for ch in root.get_children():
		if (ch is Label or ch is Button) and (ch as Control).is_visible_in_tree():
			out.append(ch)
		_widgets(ch, out)
	return out


func test_the_panel_names_the_battle_and_both_sides() -> void:
	var s := _scene(_siege())
	T.ok(s.flow_visible(), "a pending battle shows the panel")
	var t := s.flow_text()
	T.ok(t.contains("City defence: Harrowgate"), "kind as the person sees it: " + t)
	T.ok(t.contains("The Lantern Holds"), "names the human faction")
	T.ok(t.contains("The Hollow Host"), "names the other faction")
	T.ok(t.contains("300"), "the attacker's troop count")
	T.ok(t.contains("330"), "the defender's: army 230 plus garrison 100")


func test_kinds_of_battle() -> void:
	var c := Campaign.create(1)
	c.state.armies[0].cell = c.node_cell(5) # on the road to the Dead's city
	c.add_army(1, 6, { swarm = 100 })
	_go(c, c.state.armies[0].id, 6)
	T.eq(c.state.pending_battle.kind, "field", "a field battle")
	T.ok(_scene(c).flow_text().contains("Field battle"), "field battle")
	var c2 := Campaign.create(1)
	c2.state.armies[0].cell = c2.node_cell(7)
	_go(c2, c2.state.armies[0].id, 2)
	T.storm(c2, 2)
	T.eq(c2.state.pending_battle.kind, "siege", "a siege")
	T.ok(_scene(c2).flow_text().contains("City assault: Vellmoor"), "city assault")


func test_panel_is_readable_and_on_screen() -> void:
	var s := _scene(_field(4))
	var seen := 0
	for w in _widgets(s):
		seen += 1
		T.ok(w.get_theme_font_size(&"font_size") >= 18, "font size of '%s'" % w.get("text"))
		# the wrapped body label is only laid out after a frame (its height is not known in a test): the screenshot shows it
		if w != s._flow_body:
			T.ok(SCREEN.encloses(w.get_global_rect()), "'%s' inside 1280x800" % w.get("text"))
	T.ok(seen > 0, "has text")
	T.eq(s.flow_a.text, "Fight", "plain label, no key")
	T.eq(s.flow_x.text, "Auto-resolve", "plain label, no key")


func test_fight_hands_a_setup_to_the_battle() -> void:
	var c := _siege()
	var s := _scene(c)
	T.eq(vp.gui_get_focus_owner(), s.flow_a, "focus on Fight, so A presses it")
	Settings.battle_size = 0.5
	_key(KEY_ENTER)
	T.ok(Battle.pending != null, "a setup is waiting for the battle scene")
	T.eq(Battle.pending.kind, "siege", "it is the siege")
	T.eq(Battle.pending.sides[1].faction, "humans", "the defender is the Lantern Holds")
	T.near(Battle.pending.size, 0.5, 0.001, "at the chosen battle size")
	T.eq(Battle.return_scene, "res://game/campaign_scene.tscn", "back to the campaign afterwards")
	var saved := SaveGame.load_slot("auto", DIR)
	T.eq(saved.error, "", "the autosave loads")
	T.eq(saved.state.pending_battle.kind, "siege", "slot auto holds the pending battle")


func test_a_result_is_applied_when_the_scene_comes_back() -> void:
	var c := _siege()
	var setup := c.battle_setup(1.0)
	var r := BattleResult.new()
	r.winner = 1 # the defender: the attacker is wiped out
	r.survivors = [{ }, setup.sides[1].units.duplicate()]
	r.losses = [{ }, { }]
	Battle.last_setup = setup
	Battle.last_result = r
	var s := _scene(c)
	T.ok(c.state.pending_battle.is_empty(), "the battle is no longer pending")
	T.ok(Battle.last_result == null and Battle.last_setup == null, "the statics are cleared")
	T.eq(c.state.armies.size(), 2, "the beaten attacker's hero escapes home, its army is gone")
	var beaten: Dictionary = c.state.armies.filter(func(a: Dictionary) -> bool: return a.faction == 1)[0]
	var home: Vector2i = c.state.cities[c._nearest_own_town(1, c.node_cell(0))].cell
	T.eq(beaten.cell, home, "the beaten hero escapes to the nearest own town")
	T.ok(beaten.regiments.is_empty(), "with no troops")
	T.ok(s.flow_visible(), "the summary is shown")
	var t := s.flow_text()
	T.ok(t.contains("VICTORY"), "the human defended: " + t)
	T.ok(t.contains("The Hollow Host") and t.contains("300"), "losses per side: " + t)
	T.ok(t.contains("Harrowgate"), "the city's fate")
	# the winning hero levelled (Task 8's xp per beaten man): the level panel opens over the summary
	T.ok(s.level_panel.is_open(), "the winning hero's level panel opens over the summary")
	T.ok(s.level_panel.pick(s.level_panel.offer()[0]), "the person picks a skill")
	T.ok(not s.level_panel.is_open(), "the pick closes the level panel")
	T.ok(s.flow_visible(), "the summary waits under it")
	_key(KEY_ENTER)
	T.ok(not s.flow_visible(), "continue closes the summary")
	T.ok(s.story_panel.is_open(), "the level-2 hero's first story moment waits at the start of the turn (phase 9 Part 2)")
	T.ok(s.story_panel.pick(0), "the person chooses")
	T.eq(vp.gui_get_focus_owner(), s.map.map_control(), "and the map has the focus")


func test_a_lost_assault_is_a_defeat_and_a_won_one_takes_the_city() -> void:
	var c := Campaign.create(1)
	c.state.armies[0].cell = c.node_cell(7)
	_go(c, c.state.armies[0].id, 2)
	T.storm(c, 2)
	var setup := c.battle_setup(1.0)
	var r := BattleResult.new()
	r.winner = 0
	r.survivors = [setup.sides[0].units.duplicate(), { }]
	r.losses = [{ }, { }]
	Battle.last_setup = setup
	Battle.last_result = r
	var s := _scene(c)
	T.eq(c.state.cities[2].owner, 0, "Vellmoor is taken")
	T.ok(s.flow_text().contains("Vellmoor"), "the summary names the city")
	T.ok(s.flow_text().contains("VICTORY"), "a victory")


func test_a_stale_result_is_ignored_without_a_pending_battle() -> void:
	var c := Campaign.create(1)
	Battle.last_setup = _siege().battle_setup(1.0)
	Battle.last_result = BattleResult.new()
	var s := _scene(c)
	T.ok(not s.flow_visible(), "no pending battle, no panel")


func test_auto_resolve_offered() -> void:
	var even := _scene(_field(1))
	var even_odds: float = even.current.odds()
	T.ok(even_odds > 0.0, "odds at even numbers: %f" % even_odds)
	T.ok(even.flow_x.visible, "offered at even odds too")
	T.eq(even.flow_x.text, "Auto-resolve", "plain label")
	var siege := _scene(_siege())
	T.eq(siege.current.state.pending_battle.kind, "siege", "a siege battle")
	T.ok(siege.flow_x.visible, "offered for a siege")
	var strong := _scene(_field(4))
	# numbers count quadratically: four times the troops is far more than four times the odds
	T.ok(
		strong.current.odds() > 4.0 * even_odds,
		"four times the troops: odds %f against %f" % [strong.current.odds(), even_odds],
	)
	T.ok(strong.flow_x.visible, "offered with more troops")
	_pad(JOY_BUTTON_X)
	T.ok(strong._ask_dlg.is_open, "X asks first")
	T.ok(not strong.current.state.pending_battle.is_empty(), "and the battle waits")
	strong._ask_dlg.no.pressed.emit()
	T.ok(not strong.current.state.pending_battle.is_empty(), "No leaves it")
	_pad(JOY_BUTTON_X)
	strong._ask_dlg.yes.pressed.emit()
	T.ok(strong.current.state.pending_battle.is_empty(), "X then Yes resolved the battle")
	T.ok(strong.flow_text().contains("VICTORY"), "the stronger side won: " + strong.flow_text())
	T.ok(strong.flow_a.visible and not strong.flow_x.visible, "the summary offers Continue only")


func test_loading_the_autosave_shows_the_panel_again() -> void:
	var s := _scene(Campaign.create(1))
	T.ok(not s.flow_visible(), "a plain turn shows no panel")
	SaveGame.save(_siege().state, "auto", DIR)
	s.open_menu()
	s.menu_button("loadauto").pressed.emit()
	T.ok(s.flow_visible(), "the pending battle's panel is back")
	T.ok(s.flow_text().contains("City defence: Harrowgate"), s.flow_text())
	T.ok(not s.menu_open, "the menu closed")


func test_reading_the_news_is_not_an_unsaved_turn() -> void:
	var c := Campaign.create(1)
	c.state.factions[0].news = [{ text = "Barracks built.", cell = Campaign.NO_CELL, icon = "banner" }]
	var s := _scene(c)
	T.ok(not s._is_dirty(), "the map showed the news, nothing was played")
	c.state.factions[0].gold += 1
	T.ok(s._is_dirty(), "a change of the game counts")


func test_a_lost_home_city_shows_the_defeat_scene_and_a_main_menu_button() -> void:
	var c := Campaign.create(1)
	c.state.cities[0].owner = 1
	var s := _scene(c)
	T.ok(s.ending != null and not s.ending.info.won, "the end opens the scene")
	T.ok(s.ending.texts().contains("DEFEAT"), s.ending.texts())
	T.eq(s.ending.button.text, "Main menu", "the one way out")
	T.ok(not s.flow_visible(), "no plain panel under it")
	T.ok(s.ui_sound._set.has("defeat_music") and not s.ui_sound._set.has("campaign_music"), str(s.ui_sound._set))
	T.ok(s.ending.moving() and s.ending.button.disabled, "it moves first")
	_key(KEY_ESCAPE)
	T.ok(not s.ending.moving() and not s.ending.button.disabled, "a key skips the movement")
	T.ok(not s.menu_open, "and opens no menu")
	_key(KEY_ESCAPE)
	T.ok(not s.menu_open, "nor after it")
	s.ending.button.pressed.emit()
	T.ok(CampaignScene.current == null, "the button leaves the campaign")


## A generated campaign of a `kind` person that the next advance ends: every other faction gone, or the person.
func _ended(kind: String, won: bool) -> Campaign:
	var c := Campaign.from_state(Campaign.generated(1, "small", kind, CampaignData.MAP_SIZES.small.factions[2]))
	var gone: Array = range(1, c.state.factions.size()) if won else [0]
	for city: Dictionary in c.state.cities:
		if city.owner in gone:
			city.owner = 0 if won else 1
	c.state.armies.assign(c.state.armies.filter(func(a: Dictionary) -> bool: return not a.faction in gone))
	return c


func test_every_faction_has_its_own_victory_and_defeat() -> void:
	for kind: String in GameData.FACTIONS:
		for won: bool in [true, false]:
			var s := _scene(_ended(kind, won))
			var what := "%s %s" % [kind, "victory" if won else "defeat"]
			T.ok(s.ending != null and s.ending.info.won == won and s.ending.info.kind == kind, what)
			if s.ending == null:
				continue
			T.eq(WarBanner.art_of(kind), "res://assets/ui/endings/%s/" % kind, what + ": pictures of its own")
			T.ok(s.ending.texts().contains("Turns: ") and s.ending.texts().contains("Battles won: "), s.ending.texts())
			T.eq(s.ending.soldiers.is_empty(), not won, what + ": soldiers cheer a victory only")
			if won:
				T.eq(s.ending._renderer.cheering(), 0, what)
				T.eq(s.ending.soldiers[0].key, GameData.FACTIONS[kind].heroes[0], what + ": the hero in the middle")
			T.ok(s.ui_sound._set.has("victory_music" if won else "defeat_music"), what + " music")
			s.ending.skip()
			T.ok(not s.ending.moving(), what)
			s.free()


func test_taking_every_city_shows_victory() -> void:
	var c := Campaign.create(1)
	c.state.cities[2].owner = 0
	c.state.cities[3].owner = 0
	var s := _scene(c)
	T.ok(s.ending != null and s.ending.info.won, "the victory scene")


func test_the_battle_keeps_its_setup_and_result_for_the_campaign() -> void:
	var setup := Presets.make("skirmish", 1)
	for d in setup.sides:
		d.controller = "ai"
	var b: Battle = load("res://game/battle.gd").new()
	vp.add_child(b)
	Battle.return_scene = "res://game/campaign_scene.tscn"
	b.start(setup)
	T.ok(Battle.last_setup == setup, "start keeps the setup")
	T.ok(Battle.last_result == null, "no result yet")
	# phase E Task 3: in ranks (only the front ranks strike) the skirmish's 20 humans hold the swarm past 900 s, where before
	# they fell by 132 s; side 0 is struck dead, so the battle ends at the next step.
	for u in b.sim.units:
		if u.side == 0:
			u.dead = true
	for i in ceili(400.0 / BattleSim.STEP):
		b._process(BattleSim.STEP)
	T.ok(b.over, "the battle ended")
	T.ok(Battle.last_result != null, "the result is kept")
	T.ok(b.hud.result_text().contains("Back to the campaign"), b.hud.result_text())
	T.ok(b.hud.result_text().contains("The Lantern Holds"), "names the factions: "
		+ b.hud.result_text())
	b._leave_ok_at = 0
	b.leave()
	T.eq(Battle.return_scene, Battle.MENU_SCENE, "the next battle returns to the menu again")


## The Humans besiege Duskhallow with the ladders built: Assault on the map opens the assault panel.
func test_assault_from_the_map_shows_the_assault_panel() -> void:
	var c := Campaign.create(1)
	c.state.armies[0].cell = c.node_cell(9)
	_go(c, 0, 3)
	c.state.cities[3].siege.ladder_points = CampaignData.LADDER_COST * CampaignData.LADDERS_TO_ASSAULT
	var s := _scene(c)
	T.ok(not s.flow_visible(), "a siege waiting is no battle")
	s.map.focus_node(3)
	await tree.process_frame
	s.map.assault_button().pressed.emit()
	T.ok(s.flow_visible(), "the battle panel shows")
	T.ok(s.flow_text().contains("City assault: Duskhallow"), "kind: " + s.flow_text())


## The Dead besiege the Humans' Harrowgate: Sally out on the map opens the sally panel.
func test_sally_from_the_map_shows_the_sally_panel() -> void:
	var c := Campaign.create(1)
	var id := c.add_army(1, 4, { swarm = 300 })
	_go(c, id, 0)
	var s := _scene(c)
	s.map.focus_node(0)
	await tree.process_frame
	s.map.sally_button().pressed.emit()
	T.ok(s.flow_visible(), "the battle panel shows")
	var t := s.flow_text()
	T.ok(t.contains("Sally from Harrowgate"), "kind: " + t)
	T.ok(t.contains("Besiegers"), "names the besiegers: " + t)
	T.ok(t.contains("300"), "their troops: " + t)


## Phase D Part 2 Task 7: a level pick waiting after a battle opens the level-up panel; a pick spends it, and a pick left
## is offered again from the map's hero card (the gold dot / Level up plate), so it is never lost.
func test_a_pending_level_opens_the_panel_and_the_map_offers_it() -> void:
	var c := _field(4) # a pending field battle, the person's army winning
	var setup := c.battle_setup(1.0)
	c.state.armies[0].champion.pending = 1
	var r := BattleResult.new()
	r.winner = 0
	r.survivors = [setup.sides[0].units.duplicate(), { }]
	r.losses = [{ }, { }]
	Battle.last_setup = setup
	Battle.last_result = r
	var s := _scene(c)
	T.ok(s.level_panel.is_open(), "the level-up panel shows after the victory")
	var key := s.level_panel.offer()[0]
	T.ok(s.level_panel.pick(key), "a pick")
	T.ok(not s.level_panel.is_open(), "and the panel closes")
	T.ok(key in c.state.armies[0].champion.skills, "the skill is on the hero")
	c.state.armies[0].champion.pending = 1 # a pick left over (a save made before the person picks)
	s.map.select_army(c.state.armies[0].id)
	s.map.refresh()
	var hero := s.map.hero_panel(c.state.armies[0].id)
	T.ok(hero != null, "the map's hero card")
	T.ok(hero.level_button().visible, "it offers the pick again")
	hero.level_button().pressed.emit()
	T.ok(s.level_panel.is_open(), "and opens the panel")


## A person's army is sallied against by the computer's city: the panel says it is against them.
func test_a_sally_against_the_person_is_named_so() -> void:
	var c := Campaign.create(1)
	c.state.armies[0].cell = c.node_cell(9)
	_go(c, 0, 3) # the Humans (the person) besiege Duskhallow
	c.add_army(1, 3, { swarm = 50 })
	c.state.current = 1 # the Dead's turn; the person is not in the way of the computer
	c.state.factions[1].controller = "ai"
	c.sally(3)
	var s := _scene(c)
	T.ok(s.flow_visible(), "a sally with a person in it is pending")
	T.ok(s.flow_text().contains("Sally against you"), "kind: " + s.flow_text())


## BUG-50: Esc opens the game menu over a level-up panel (the panel used to swallow it), and closing it gives the pick
## back its focus.
func test_esc_opens_the_menu_over_the_level_up_panel() -> void:
	var c := _field(4)
	var setup := c.battle_setup(1.0)
	c.state.armies[0].champion.pending = 1
	var r := BattleResult.new()
	r.winner = 0
	r.survivors = [setup.sides[0].units.duplicate(), { }]
	r.losses = [{ }, { }]
	Battle.last_setup = setup
	Battle.last_result = r
	var s := _scene(c)
	T.ok(s.level_panel.is_open(), "the level-up panel is open")
	_key(KEY_ESCAPE)
	T.ok(s.menu_open, "Esc opened the game menu over the panel")
	_key(KEY_ESCAPE)
	T.ok(not s.menu_open, "Esc closed it again")
	T.ok(s.level_panel.is_open(), "the pick is still waiting")
	T.ok(s.level_panel.cards()[0].has_focus(), "and its first card has the focus")


## Playtest C (2026-12): one's own attack can be called off before the battle; an attack on oneself cannot.
func test_withdraw_calls_off_ones_own_attack() -> void:
	var c := _field(60)
	var s := _scene(c)
	await tree.process_frame
	T.ok(c.can_withdraw() and s.flow_w.visible, "offered to the attacker")
	var ids: Array = c.state.pending_battle.attacker_armies.duplicate()
	var men := Regiments.men(c.state.armies[c.army_index(ids[0])].regiments)
	s.flow_w.pressed.emit()
	await tree.process_frame
	T.ok(c.state.pending_battle.is_empty() and not s._flow.visible, "back on the map, no battle")
	var a: Dictionary = c.state.armies[c.army_index(ids[0])]
	T.eq([Regiments.men(a.regiments), a.points, a.target_army], [men, 0.0, -1], "nobody lost, no moves left, no order to try again")
	var d := _field(60)
	d.state.pending_battle.attacker_faction = d.state.pending_battle.defender_faction
	for f: Dictionary in d.state.factions:
		f.controller = "ai"
	T.ok(not d.can_withdraw() and not d.withdraw(), "not a person's attack")
