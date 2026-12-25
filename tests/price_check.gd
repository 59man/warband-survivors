extends SceneTree
## Owner note 29: is a troop worth its price? Not part of the test run or selfcheck.
##   godot --headless --path . -s tests/price_check.gd -- [--shard=I/N] [--only=key,key] [--gold=1200] [--bone=N]
## Every troop that fights in the line (no engine, mage, hero or machine without a price) meets each of FOES at equal whole price (hire
## and promotions, Campaign.unit_value, with a bone counted as BONE gold), once from each side, computer-played, morale on. `score` is the
## mean over its fights of (its share of value left - the foe's), -1 to 1: read it against the others of its class only (shooters and riders alone always lose to foot).
## Line: `PRICE key=.. faction=.. cls=.. tier=.. value=.. men=.. upkeep=.. score=.. vs {foe: score}`.

const FOES := ["spearman", "swordsman", "archer", "rider", "swarm", "brute", "zealot"]
const TIME := 90.0

var gold := 1200.0
var bone := 5.0


## The whole price of a man in gold, bones included.
func price(key: String) -> float:
	return Campaign.unit_value(key) + bone * GameData.UNITS[key].get("bones", 0)


func men(key: String) -> int:
	return maxi(roundi(gold / price(key)), 1)


func fight(a: String, b: String, swapped: bool) -> float:
	var st := BattleSetup.new()
	st.seed = 1
	st.arena = Rect2(0, 0, 360, 240)
	var at := [Vector2(135, 120), Vector2(225, 120)]
	st.sides = []
	for k: String in ([b, a] if swapped else [a, b]):
		st.sides.append({ faction = GameData.UNITS[k].faction, controller = "ai", hero = "", units = { k: men(k) }, at = at[st.sides.size()] })
	var s := BattleSim.new(st)
	while s.winner() == -1 and s.time < TIME:
		s.step()
	var left := [0.0, 0.0]
	for u in s.units:
		if not u.dead and u.side < 2:
			left[u.side] += (0.5 if u.routed else 1.0) / men(u.key)
	return left[1] - left[0] if swapped else left[0] - left[1]


func _initialize() -> void:
	var shard := [0, 1]
	var only: PackedStringArray = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shard="):
			shard = [int(a.substr(8).get_slice("/", 0)), int(a.get_slice("/", 1))]
		elif a.begins_with("--only="):
			only = a.substr(7).split(",")
		elif a.begins_with("--gold="):
			gold = float(a.substr(7))
		elif a.begins_with("--bone="):
			bone = float(a.substr(7))
	var n := -1
	for key: String in GameData.UNITS:
		var d: Dictionary = GameData.UNITS[key]
		if d.get("engine", false) or d.get("structure", false) or d.get("mage", false) or d.get("spell", "") != "" or d.get("hero", false) or price(key) <= 0.0:
			continue
		n += 1
		if n % shard[1] != shard[0] or (not only.is_empty() and not key in only):
			continue
		var by := { }
		var sum := 0.0
		for foe: String in FOES:
			if foe == key:
				continue
			by[foe] = snappedf((fight(key, foe, false) + fight(key, foe, true)) * 0.5, 0.01)
			sum += by[foe]
		var score := sum / by.size()
		print("PRICE key=%s faction=%s cls=%s tier=%d value=%.0f men=%d upkeep=%.2f score=%.2f vs %s" % [
			key, d.get("faction", "?"), d.cls, d.get("tier", 1), price(key), men(key), d.get("upkeep", 0.0), score, by])
	quit()
