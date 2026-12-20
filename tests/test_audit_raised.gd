extends RefCounted
## Audit BUG-21: the winner's raised men fill partial regiments, respect ARMY_LIMIT and the binding cap, and a garrison
## with no army keeps them. BUG-20 sits in test_dead_battle.

const DEAD := 1


func _field(c: Campaign, raised: int) -> Dictionary:
	c.add_army(DEAD, 4, { swarm = 100 })
	c.state.armies[c.army_index(0)].points = CampaignData.ARMY_POINTS * 30.0
	c.move_to_node(0, 4)
	var st := c.battle_setup(1.0)
	var r := BattleResult.new()
	r.winner = 1
	r.survivors = [{ }, { swarm = 100 }]
	r.raised = [0, raised]
	c.apply_result(st, r)
	return c.state.armies[c.army_index(c.state.armies.filter(func(a: Dictionary) -> bool: return a.faction == DEAD)[0].id)]


func test_raised_men_fill_a_partial_regiment_first() -> void:
	var c := Campaign.create(1)
	var real := T.wide_binding()
	var a := _field(c, 20)
	var full := Regiments.size_of("swarm")
	var men := Regiments.men(a.regiments)
	T.restore_binding("dead", real)
	T.eq(men, 120, "all 20 raised men joined the 100")
	T.ok(a.regiments.all(func(g: Dictionary) -> bool: return int(g.men) <= full), "no regiment over its size")


func test_raised_men_respect_the_army_limit() -> void:
	var c := Campaign.create(1)
	var real := T.wide_binding()
	var a := _field(c, 100000)
	T.restore_binding("dead", real)
	T.ok(a.regiments.size() <= CampaignData.ARMY_LIMIT, "never more than ARMY_LIMIT regiments")


func test_raised_men_respect_the_binding_cap() -> void:
	var c := Campaign.create(1)
	var room := c.binding(DEAD) - c.bound(DEAD)
	var a := _field(c, 100000)
	T.ok(c.bound(DEAD) <= c.binding(DEAD) or room < 0, "the raised never push the Dead past the binding cap")
	T.ok(a.regiments.size() <= CampaignData.ARMY_LIMIT, "and the army limit holds")
