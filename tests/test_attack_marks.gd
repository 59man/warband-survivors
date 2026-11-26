extends RefCounted
## Seeing an attack coming (phase 6 Ruling 12, Task 13): every army shows 1 to 5 strength pips (its Lanchester strength
## against the median army on the map), a foe army whose real plan (`target`) ends within 3 road steps of one of the
## viewer's cities gets a red arrow along the road it will march, and the viewer's turn opens with a report line for it.
## Medium map, seed 5, three factions: 0 the person's Humans (the viewer), 1 and 2 the computer's.

const DIR := "user://test_attack_saves"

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


func _made() -> Campaign:
	return Campaign.from_state(Campaign.generated(5, "medium", "humans", 3))


## The map with no armies, so a test sets up exactly the ones it asks about.
func _bare() -> Campaign:
	var c := _made()
	c.state.armies.clear()
	return c


func _men(n: int) -> Dictionary:
	return { spearman = n }


## Road steps from a node to the nearest city of `faction`.
func _near(c: Campaign, n: int, faction: int) -> int:
	var best := 1 << 30
	for ct: Dictionary in c.state.cities:
		if ct.owner == faction:
			best = mini(best, c.path(n, ct.node).size() - 1)
	return best


## A node whose nearest city of the viewer (faction 0) is exactly `steps` away; -1 if the map has none.
func _node_near_home(c: Campaign, steps: int) -> int:
	for n in c.map().nodes.size():
		if _near(c, n, 0) == steps:
			return n
	return -1


## A node far from the foe's own start, to put its army on.
func _far_node(c: Campaign, from: int) -> int:
	var best := from
	for n in c.map().nodes.size():
		if c.path(from, n).size() > c.path(from, best).size():
			best = n
	return best


## A foe army (faction 1) on a far node, marching on `target`; returns its id.
func _foe_marching(c: Campaign, target: int, men := 100) -> int:
	var id := c.add_army(1, _far_node(c, target), _men(men))
	c.state.armies[c.army_index(id)].target = target
	return id


func test_pip_edges() -> void:
	var e: Array = CampaignData.PIP_EDGES
	T.eq(e.size(), 4, "four edges make five pips")
	T.eq(Campaign.pips_for(0.0), 1, "no strength is one pip")
	T.eq(Campaign.pips_for(1.0), 3, "the median is three pips")
	T.eq(Campaign.pips_for(1000.0), 5, "a giant is five")
	for k in e.size():
		T.eq(Campaign.pips_for(e[k] - 0.001), k + 1, "just under edge %d" % k)
		T.eq(Campaign.pips_for(e[k]), k + 2, "at edge %d" % k)


func test_pips_weak_median_strong() -> void:
	var c := _bare()
	var weak := c.add_army(1, 0, _men(20))
	var mid := c.add_army(1, 0, _men(100))
	var strong := c.add_army(2, 0, _men(500))
	T.eq(c.strength_pips(weak), 1, "a fifth of the men is one pip")
	T.eq(c.strength_pips(mid), 3, "the median army is three pips")
	T.eq(c.strength_pips(strong), 5, "five times the men is five pips")
	T.near(
		c.median_strength(),
		AutoResolve.strength(_men(100), ""),
		0.001,
		"the median is the middle army's strength",
	)


func test_median_of_two_and_one() -> void:
	var c := _bare()
	var a := c.add_army(1, 0, _men(100))
	T.eq(c.strength_pips(a), 3, "alone, an army is the median")
	var b := c.add_army(2, 0, _men(200))
	var mean := (AutoResolve.strength(_men(100), "") + AutoResolve.strength(_men(200), "")) / 2.0
	T.near(c.median_strength(), mean, 0.001, "with two armies the median is their mean")
	T.ok(
		c.strength_pips(a) < 3 and c.strength_pips(b) > 3,
		"the weaker is under three, the stronger over",
	)


func test_pips_follow_the_hero() -> void:
	var c := _bare()
	var plain := c.add_army(1, 0, _men(100))
	c.add_army(2, 0, _men(100))
	var led := c.add_army(2, 0, _men(100), "hero")
	T.ok(c.strength_pips(led) >= c.strength_pips(plain), "a hero never makes an army weaker")
	T.ok(
		AutoResolve.strength({ spearman = 100 }, "hero") > AutoResolve.strength({ spearman = 100 }, ""),
		"the hero adds strength",
	)


func test_arrow_only_for_a_foe_army_near_a_viewer_city() -> void:
	var c := _bare()
	var home: int = c.state.factions[0].home
	T.eq(c.attack_marks(0).size(), 0, "no armies, no arrows")
	var foe := _foe_marching(c, home)
	var marks := c.attack_marks(0)
	T.eq(marks.size(), 1, "a foe marching on the viewer's home gets an arrow")
	T.eq(marks[0].army, foe, "it is that army's")
	T.eq(c.attack_marks(1).size(), 0, "the foe's own army is no attack on the foe")
	var three := _node_near_home(c, 3)
	var four := _node_near_home(c, 4)
	T.ok(three >= 0 and four >= 0, "the map has a node 3 and one 4 steps from the viewer's cities")
	c.state.armies[c.army_index(foe)].target = three
	T.eq(c.attack_marks(0).size(), 1, "a target 3 steps from a viewer city counts")
	c.state.armies[c.army_index(foe)].target = four
	T.eq(c.attack_marks(0).size(), 0, "a target 4 steps from every viewer city does not")
	c.state.armies[c.army_index(foe)].target = -1
	T.eq(c.attack_marks(0).size(), 0, "a foe army with no plan has no arrow")
	var own := c.add_army(0, _far_node(c, home), _men(100))
	c.state.armies[c.army_index(own)].target = home
	T.eq(c.attack_marks(0).size(), 0, "the viewer's own army marching home has no arrow")


func test_no_arrow_for_a_march_to_its_own_city() -> void:
	var c := _bare()
	var home: int = c.state.factions[0].home
	var city := -1
	for i in c.state.cities.size():
		if (
			c.state.cities[i].node != home
			and _near(c, c.state.cities[i].node, 0) <= CampaignData.ATTACK_WARN_STEPS
		):
			city = i
			break
	T.ok(city >= 0, "the map has a city within %d steps of the viewer's home" % CampaignData.ATTACK_WARN_STEPS)
	c.state.cities[city].owner = 1
	var target: int = c.state.cities[city].node
	var from := -1
	for n in c.map().nodes.size():
		if c.path(n, target).size() >= 3:
			from = n
			break
	T.ok(from >= 0, "the map has a node 2 or more steps from the city")
	var id := c.add_army(1, from, _men(100))
	c.state.armies[c.army_index(id)].target = target
	T.eq(c.attack_marks(0).size(), 0, "a march to its own city is no attack")
	T.eq(c.turn_report(0), [], "and no report line")
	c.state.cities[city].owner = -1
	var marks := c.attack_marks(0)
	T.eq(marks.size(), 1, "the same march on an unclaimed city is an attack")
	T.eq(marks[0].army, id, "it is that army's")


func test_arrow_for_an_army_that_stands_on_its_target_is_none() -> void:
	var c := _bare()
	var home: int = c.state.factions[0].home
	var foe := c.add_army(1, home, _men(100))
	c.state.armies[c.army_index(foe)].target = home
	T.eq(c.attack_marks(0).size(), 0, "nothing to march, nothing to draw")


func test_arrow_follows_the_real_path() -> void:
	var c := _bare()
	var home: int = c.state.factions[0].home
	var foe := _foe_marching(c, home)
	var a: Dictionary = c.state.armies[c.army_index(foe)]
	var m := c.attack_marks(0)[0]
	T.eq(m.path, c.path(a.node, a.target), "the arrow's nodes are the path the army marches")
	T.eq(m.path[0], a.node, "from the army")
	T.eq(m.path[m.path.size() - 1], home, "to its target")


func test_arrow_when_a_third_faction_is_the_foe() -> void:
	var c := _bare()
	var home: int = c.state.factions[0].home
	var id := c.add_army(2, _far_node(c, home), _men(100))
	c.state.armies[c.army_index(id)].target = home
	T.eq(c.attack_marks(0).size(), 1, "any other faction's army counts, not one in particular")
	T.eq(c.attack_marks(0)[0].faction, 2, "and says whose it is")


func test_report_line_text() -> void:
	var c := _bare()
	var home: int = c.state.factions[0].home
	var foe := _foe_marching(c, home, 100)
	c.add_army(1, 0, _men(100)) # makes the foe army the median of three
	c.add_army(2, 0, _men(500))
	var a: Dictionary = c.state.armies[c.army_index(foe)]
	var steps := c.path(a.node, home).size() - 1
	var turns := ceili(steps / float(CampaignData.ARMY_MOVES))
	var name: String = c.map().nodes[home].city
	var want := "%s (3) marches on %s, about %d %s" % [
		c.faction_name(1),
		name,
		turns,
		"turn" if turns == 1 else "turns",
	]
	T.eq(c.turn_report(0), [want], "the report line")
	T.ok(turns >= 2, "the case is a march of several turns (steps %d)" % steps)
	T.ok(want.ends_with("turns"), "and it reads in turns")


func test_report_line_one_turn() -> void:
	var c := _bare()
	var home: int = c.state.factions[0].home
	var id := c.add_army(1, _node_near_home(c, 1), _men(100))
	c.state.armies[c.army_index(id)].target = home
	var line: String = c.turn_report(0)[0]
	T.ok(line.ends_with("about 1 turn"), "one turn is not 'turns': " + line)


func test_report_nearest_first() -> void:
	var c := _bare()
	var home: int = c.state.factions[0].home
	var far := _foe_marching(c, home)
	var near := c.add_army(2, _node_near_home(c, 1), _men(100))
	c.state.armies[c.army_index(near)].target = home
	var lines := c.turn_report(0)
	T.eq(lines.size(), 2, "one line a marching army")
	T.ok(lines[0].begins_with(c.faction_name(2)), "the sooner one first: " + str(lines))
	T.ok(far >= 0, "both armies exist")


func test_screen_draws_arrows_along_the_path() -> void:
	var c := _bare()
	var home: int = c.state.factions[0].home
	var foe := _foe_marching(c, home)
	var a: Dictionary = c.state.armies[c.army_index(foe)]
	var m := MapScreen.new()
	vp.add_child(m)
	m.open(c)
	var arrows := m.attack_arrows()
	T.eq(arrows.size(), 1, "one arrow")
	var want := PackedVector2Array()
	for n in c.path(a.node, a.target):
		want.append(m.node_pos(n))
	T.eq(arrows[0], want, "its points are the path's nodes on the screen")


func test_screen_report_opens_and_closes() -> void:
	var c := _bare()
	var home: int = c.state.factions[0].home
	_foe_marching(c, home)
	var m := MapScreen.new()
	vp.add_child(m)
	m.open(c)
	T.ok(m.report_open(), "the report is open at the start of the turn")
	T.eq(m.report_lines(), PackedStringArray(c.turn_report(0)), "it lists the report")
	m.report_close_button().pressed.emit()
	T.ok(not m.report_open(), "Close closes it")
	m.open(c)
	T.ok(not m.report_open(), "and it stays closed for the same turn")
	c.state.turn += 1
	m.open(c)
	T.ok(m.report_open(), "a new turn opens it again")


func test_screen_no_report_without_an_attack() -> void:
	var c := _made() # turn 1: no army has a plan yet
	var m := MapScreen.new()
	vp.add_child(m)
	m.open(c)
	T.ok(not m.report_open(), "nothing marches on you, no panel")
	T.eq(m.attack_arrows().size(), 0, "and no arrow")


func test_report_panel_inside_the_frame_and_text_readable() -> void:
	var c := _bare()
	var home: int = c.state.factions[0].home
	_foe_marching(c, home)
	_foe_marching(c, home)
	var m := MapScreen.new()
	vp.add_child(m)
	m.open(c)
	await tree.process_frame
	await tree.process_frame
	var r := m.report_rect()
	T.ok(MapScreen.MAP_RECT.encloses(r), "the panel sits inside the map frame: %s" % str(r))
	for l: Label in m.report_labels():
		T.ok(l.get_theme_font_size("font_size") >= 18, "text of 18 px or more")
