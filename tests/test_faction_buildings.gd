extends RefCounted
## Phase 8 Part 1 Task 1: buildings per faction and the economy block. A faction with no blocks of its own gets the base
## BUILDINGS; a block laid over it replaces the base block of the same key, a new key adds a building (the Dead's
## graveyard, Part 2 Task 1) and `{ removed = true }` takes one away. The city screen, the computer and a promotion read
## the owner's set through CampaignData.buildings_of / building, and Campaign.promote reads the `promotes` field (never
## the key "barracks").

const SRC := "res://campaign/campaign.gd"

var tree: SceneTree
var vp: SubViewport
var _saved := { } # the building blocks the data starts with, put back after every case


func needs_tree() -> bool:
	return true


func setup() -> void:
	Controls.ensure()
	vp = SubViewport.new()
	vp.size = Vector2i(1280, 800)
	tree.root.add_child(vp)
	_saved = CampaignData.FACTION_BUILDINGS.duplicate(true)
	_restore()


func teardown() -> void:
	vp.free()
	_restore()


## The temporary Dead override the tests lay over the Dead's own set: no market, and the farm becomes the Ossuary.
func _override() -> Dictionary:
	return {
		market = { removed = true },
		farm = {
			name = "Ossuary",
			support = [0, 100, 250, 400],
			levels = [
				{ cost = 120, turns = 2, effect = "Supports {support} more troops" },
				{ cost = 200, turns = 3, effect = "Supports {support} more troops" },
				{ cost = 300, turns = 3, effect = "Supports {support} more troops" },
			],
		},
	}


func _apply() -> void:
	var blocks: Dictionary = _saved.get("dead", { }).duplicate(true) # the Dead's own blocks stay under the override
	CampaignData.FACTION_BUILDINGS["dead"] = blocks.merged(_override(), true)
	CampaignData.clear_building_cache()


func _restore() -> void:
	CampaignData.FACTION_BUILDINGS = _saved.duplicate(true)
	CampaignData.clear_building_cache()


func _screen(c: Campaign, city: int) -> CityScreen:
	var s := CityScreen.new()
	vp.add_child(s)
	s.open(c, city)
	return s


## A faction with no blocks of its own uses the base set; the Dead's own set is the base set plus its graveyard.
func test_base_set_for_every_faction() -> void:
	T.eq(CampaignData.buildings_of("humans").keys(), CampaignData.BUILDINGS.keys(), "a faction with no blocks: the base set")
	T.eq(CampaignData.buildings_of("").keys(), CampaignData.BUILDINGS.keys(), "and the base set itself")
	T.eq(CampaignData.building("dead", "market"), CampaignData.BUILDINGS.market, "a block the Dead lays nothing over: the base block")
	T.eq(
		CampaignData.buildings_of("dead").keys(),
		CampaignData.BUILDINGS.keys().filter(func(k: String) -> bool: return k != "farm") + ["graveyard"],
		"the Dead's own set: the base set without the farm, and its graveyard (phase 8 Part 2 Task 1)",
	)


## A laid-over block replaces the base one; `removed` takes one away; every other faction is untouched.
func test_override_replaces_and_removes() -> void:
	var human_keys: Array = CampaignData.buildings_of("humans").keys()
	var human_market: Dictionary = CampaignData.buildings_of("humans").market
	_apply()
	var dead := CampaignData.buildings_of("dead")
	T.ok(not dead.has("market"), "the removed market is gone from the Dead set")
	T.eq(CampaignData.building("dead", "farm").name, "Ossuary", "the laid-over farm is the Ossuary")
	T.eq(dead.farm.support, [0, 100, 250, 400], "with its own numbers")
	T.eq(CampaignData.buildings_of("humans").keys(), human_keys, "the Humans keys are unchanged")
	T.eq(CampaignData.buildings_of("humans").market, human_market, "and the Humans market block too")
	T.eq(CampaignData.buildings_of("").keys(), CampaignData.BUILDINGS.keys(), "the base set too")
	_restore()
	T.eq(
		CampaignData.buildings_of("dead").keys(),
		CampaignData.BUILDINGS.keys().filter(func(k: String) -> bool: return k != "farm") + ["graveyard"],
		"restored after the test",
	)


## The city screen reads the owner's set: a Dead city with the market removed offers no market, and its free places
## count the Dead's buildings.
func test_city_screen_reads_owner_set() -> void:
	_apply()
	var c := Campaign.create(1) # city 2 is the Dead's (CampaignData.START)
	T.eq(c.kind_of(2), "dead", "city 2 is the Dead's")
	T.ok(not c.free_places(2) < 0, "free places is a count")
	var s := _screen(c, 2)
	T.ok(s.build_button("market") == null, "the Dead city offers no market")
	T.ok(s.build_button("farm") != null, "but the farm of the Dead set stands")
	T.ok(s.build_button("barracks") != null, "and the barracks")
	# Harrowgate (city 0) is the Humans': its market still stands
	var h := _screen(c, 0)
	T.ok(h.build_button("market") != null, "the Humans city still offers its market")
	s.free()
	h.free()


## A promotion needs the building marked `promotes` at the target's tier; the code names no building key.
func test_promote_reads_promotes_field() -> void:
	T.eq(CampaignData.promotes_key("humans"), "barracks", "the barracks is the promoting building")
	T.eq(CampaignData.building("humans", "barracks").get("promotes", false), true, "marked promotes")
	var c := Campaign.create(1)
	c.state.cities[0].buildings = { keep = 3, barracks = 1 }
	c.state.factions[0].gold = 100000
	c.state.cities[0].garrison_regiments = c.state.new_regiments({ recruit = Regiments.size_of("recruit") })
	var rid: int = c.state.cities[0].garrison_regiments[0].id
	T.ok(not c.promote(0, rid), "level 1 is under the target's tier")
	c.state.cities[0].buildings.barracks = 2
	T.ok(c.promote(0, rid), "level 2 promotes a tier 2 target")
	var src := FileAccess.get_file_as_string(SRC)
	T.ok(src.length() > 0, "campaign.gd was read")
	T.ok(not src.contains("\"barracks\""), "campaign.gd names no building key literally")
