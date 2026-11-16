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
