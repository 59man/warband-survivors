extends RefCounted
## Part 2 review finding 3: a rival faction fights under its own name and colour (Ruling 9), not its kind's; an unclaimed
## city's garrison reads "Unclaimed" as on the map; a quick battle or preset (no name or colour on a side) keeps the kind's.
## Large map, seed 5, six factions: 0 the person's Humans, 1 the Dead, 2 the Beasts, 3 the Cult, 4 the Crown, 5 a second Dead-kind faction (a rival).
## The battle is faction 1's army on faction 5's (FIGHTERS).

var tree: SceneTree
var vp: SubViewport
const FIGHTERS := [1, 5] # battle side i is campaign faction FIGHTERS[i]


func needs_tree() -> bool:
	return true


func setup() -> void:
	Controls.ensure()
	vp = SubViewport.new()
	vp.size = Vector2i(1280, 800)
	tree.root.add_child(vp)


func teardown() -> void:
	vp.free()


## A field battle of faction 1's army on faction 5's, queued as production does but not auto-resolved.
func _rivals() -> Campaign:
	var c := Campaign.from_state(Campaign.generated(5, "large", "humans", 6))
	var a := c.add_army(1, 4, { spearman = 30 })
	var d := c.add_army(5, 4, { swarm = 30 })
	c.state.pending_battle = {
		kind = "field",
		node = 4,
		city = -1,
		attacker = a,
		attacker_faction = 1,
		attacker_armies = [a],
		defender_faction = 5,
		defender_armies = [d],
	}
	return c


func _battle(setup: BattleSetup) -> Battle:
	var b: Battle = load("res://game/battle.tscn").instantiate()
	vp.add_child(b)
	b.start(setup)
	return b


func test_setup_carries_rival_names_and_colours() -> void:
	var c := _rivals()
	var st := c.battle_setup(1.0)
	for i in 2:
		var f: int = FIGHTERS[i]
		T.eq(st.sides[i].name, c.faction_name(f), "side %d carries the rival's name" % i)
		T.eq(st.sides[i].colour, c.faction_colour(f), "side %d carries the rival's colour" % i)
	T.ok(st.sides[1].name != GameData.FACTIONS[st.sides[1].faction].name, "the Dead rival is not 'The Hollow Host'")


func test_hud_and_view_use_them() -> void:
	var c := _rivals()
	var b := _battle(c.battle_setup(1.0))
	var hud: BattleHud = b.hud
	for i in 2:
		T.eq(hud._faction_name(i), c.faction_name(FIGHTERS[i]), "the HUD names side %d as the rival" % i)
		T.eq(b.view.side_colour(i), c.faction_colour(FIGHTERS[i]), "the view colours side %d as the rival" % i)
	T.ok(hud.top_info().names == [c.faction_name(FIGHTERS[0]), c.faction_name(FIGHTERS[1])], "the top bar shows the rivals")
	b.sim.sides[0].hero = null
	var r := BattleResult.new()
	r.winner = 1
	r.survivors = [{ }, { swarm = 3 }]
	hud.show_result(r)
	T.ok(hud.result_text().contains("%s win" % c.faction_name(FIGHTERS[1])), "the result names the rival who won")
	T.ok(not hud.result_text().contains(" 1"), "and no side-index suffix (both sides are Dead-kind)")
	b.queue_free()


func test_unclaimed_city_reads_as_on_the_map() -> void:
	var c := Campaign.from_state(Campaign.generated(5, "medium", "humans", 3))
	var a := c.add_army(0, 4, { spearman = 30 })
	var city := -1
	for i in c.state.cities.size():
		if c.state.cities[i].owner < 0:
			city = i
			break
	T.ok(city >= 0, "the map has an unclaimed city")
	c.state.pending_battle = {
		kind = "siege",
		node = c.state.cities[city].node,
		city = city,
		attacker = a,
		attacker_faction = 0,
		attacker_armies = [a],
		defender_faction = -1,
		defender_armies = [],
	}
	var st := c.battle_setup(1.0)
	T.eq(st.sides[1].name, "Unclaimed", "the garrison is Unclaimed, as on the map")
	T.eq(st.sides[1].colour, CampaignData.UNOWNED, "in the map's unclaimed colour")


func test_preset_keeps_the_kinds_names() -> void:
	var b := _battle(Presets.make("skirmish", 1))
	var hud: BattleHud = b.hud
	var f: String = b.sim.sides[0].faction
	T.eq(hud._faction_name(0), GameData.FACTIONS[f].name, "a preset side is named by its kind")
	T.eq(b.view.side_colour(0), GameData.FACTIONS[f].colour, "and coloured by it")
	b.queue_free()
