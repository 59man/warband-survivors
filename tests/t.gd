class_name T
extends RefCounted
## Assertion helpers. Each failure prints one line and bumps `failures`; run.gd reads it per test.

static var failures: int = 0
static var current: String = "" # set by run.gd: "file::method"


static func _fail(msg: String) -> void:
	failures += 1
	print("FAIL ", current, ": ", msg)


## Test helper: the besiegers of `city` have just enough ladders and storm it; returns the pending battle.
static func storm(c: Campaign, city: int) -> Dictionary:
	c.state.cities[city].siege.ladder_points = CampaignData.LADDER_COST * CampaignData.LADDERS_TO_ASSAULT
	return c.assault(city)


static func ok(cond: bool, msg: String) -> void:
	if not cond:
		_fail(msg)


static func eq(a: Variant, b: Variant, msg: String) -> void:
	if a != b:
		_fail("%s (got %s, want %s)" % [msg, str(a), str(b)])


static func near(a: float, b: float, eps: float, msg: String) -> void:
	if absf(a - b) > eps:
		_fail("%s (got %s, want %s +-%s)" % [msg, str(a), str(b), str(eps)])


## Lifts a faction's `binding` cap (phase 8 Part 2 Task 1) for a test file whose fixtures are older than it and whose
## garrisons are far over the Dead's cap. Call in setup and `restore_binding` with the returned blocks in teardown; the
## cap itself, and its refusal, are tested in tests/test_bones.gd.
static func wide_binding(faction := "dead", room := 1000000) -> Dictionary:
	var real: Dictionary = CampaignData.FACTION_BUILDINGS.get(faction, { })
	var wide: Dictionary = real.duplicate(true)
	for key: String in wide:
		var block: Dictionary = wide[key]
		if block.has("binding"):
			block.binding = [0, room, room, room]
	CampaignData.FACTION_BUILDINGS[faction] = wide
	CampaignData.clear_building_cache()
	return real


## Puts a faction's building blocks back as `T.wide_binding` found them.
static func restore_binding(faction: String, blocks: Dictionary) -> void:
	CampaignData.FACTION_BUILDINGS[faction] = blocks
	CampaignData.clear_building_cache()
