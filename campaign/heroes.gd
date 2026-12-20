class_name Heroes
extends RefCounted
## Phase D Part 2 Task 1: a hero's record and the numbers its type, skills and gear add up to. Pure helpers over
## GameData and CampaignData; campaign/, game/ and ui/ may all use them. The record:
## {type, name, level, xp, skills: [keys], gear: {slot: item key}, pack: [item keys], pending: int, main: bool (the
## faction's main hero), wounded: int (turns left), won / took: int (battles won, towns taken), story: int (moments done),
## traits: [effect dicts] (summed by `effect` like a skill's)}.

## The effect keys a hero type's `start`, a skill or an item may set (the plan's Global Constraints). Summed by `effect`
## except `ability`, which collects the ABILITIES keys the hero gains.
const EFFECT_KEYS: Array[String] = [
	"hero_hp", "hero_dmg", "army_dmg", "army_armour", "army_speed", "army_morale", "spell_power", "summon_max", "points", "sight", "upkeep", "loot", "ability", "deathless",
]
## The gear slots, one item each (phase D Part 2).
const SLOTS: Array[String] = ["weapon", "armour", "helmet", "shield", "banner", "trinket"]


## A new record of hero type `type` (a GameData.UNITS key with cls "hero") and the person's chosen `name`.
static func new_record(type: String, name: String) -> Dictionary:
	return {
		type = type,
		name = name,
		level = 1,
		xp = 0,
		skills = [],
		gear = { },
		pack = [],
		pending = 0,
		main = false,
		wounded = 0,
		won = 0,
		took = 0,
		story = 0,
		traits = [],
	}


## The summed effect of the type's `start`, every picked skill, every worn item and every trait. Numeric keys add (army_armour as the
## smithy does, the rest fractions on the hero's or his troops' stats); `ability` is the distinct ABILITIES keys the
## record grants (an Array, absent when none).
static func effect(rec: Dictionary) -> Dictionary:
	var out := { }
	_merge(out, GameData.UNITS[rec.type].get("start", { }))
	for s: String in rec.skills:
		_merge(out, GameData.HERO_SKILLS[s].effect)
	for slot: String in rec.gear:
		_merge(out, GameData.ITEMS[rec.gear[slot]].effect)
	for t: Dictionary in rec.get("traits", []):
		_merge(out, t)
	return out


## The level `xp` reaches: 1 at 0, i + 1 at CampaignData.HERO_XP[i], the table's size at its cap.
static func level_for(xp: int) -> int:
	var lvl := 1
	for i in CampaignData.HERO_XP.size():
		if xp >= CampaignData.HERO_XP[i]:
			lvl = i + 1
	return lvl


## Up to CampaignData.HERO_OFFER skill keys, drawn without replacement from the type's `skill_weights` and never a skill
## the record has at its `max`. The same `rng` state gives the same offer (deterministic from the campaign seed).
static func offer(rec: Dictionary, rng: RandomNumberGenerator) -> Array[String]:
	var picked := { }
	for s: String in rec.skills:
		picked[s] = picked.get(s, 0) + 1
	var pool: Array[String] = []
	var weights: Array[float] = []
	var w: Dictionary = GameData.UNITS[rec.type].get("skill_weights", { })
	for k: String in w:
		if not GameData.HERO_SKILLS.has(k) or w[k] <= 0.0:
			continue
		if picked.get(k, 0) >= int(GameData.HERO_SKILLS[k].get("max", 1)):
			continue
		pool.append(k)
		weights.append(float(w[k]))
	var out: Array[String] = []
	for _i in mini(CampaignData.HERO_OFFER, pool.size()):
		var total := 0.0
		for x in weights:
			total += x
		var r := rng.randf() * total
		var at := 0
		for i in weights.size():
			r -= weights[i]
			if r <= 0.0:
				at = i
				break
		out.append(pool[at])
		pool.remove_at(at)
		weights.remove_at(at)
	return out


## Puts `item` on the record: into its empty slot, else its pack. Returns the item dropped ("" when none): a full pack
## drops the lowest `value`; on a tie it keeps what it already holds, so the new item may be the one dropped.
static func wear(rec: Dictionary, item: String) -> String:
	var slot: String = GameData.ITEMS[item].slot
	if not rec.gear.has(slot):
		rec.gear[slot] = item
		return ""
	var pack: Array = rec.pack
	if pack.size() < CampaignData.HERO_PACK:
		pack.append(item)
		return ""
	var drop := item
	var low: int = GameData.ITEMS[item].value
	for k: String in pack:
		if GameData.ITEMS[k].value < low:
			low = GameData.ITEMS[k].value
			drop = k
	if drop == item:
		return item
	pack.erase(drop)
	pack.append(item)
	return drop


## A rough worth of the record for the computer: a little for each level over the first, plus the value of every item it
## wears or carries.
static func value(rec: Dictionary) -> float:
	var v := float(rec.level - 1) * 100.0
	for item: String in rec.gear.values():
		v += GameData.ITEMS[item].value
	for item: String in rec.pack:
		v += GameData.ITEMS[item].value
	return v


## Adds effect `e` into `out`: numeric keys add, `ability` (a key or a list of them) collects into a distinct Array.
static func _merge(out: Dictionary, e: Dictionary) -> void:
	for k: String in e:
		if k == "ability":
			if not out.has("ability"):
				out["ability"] = []
			var got: Array = out["ability"]
			var keys: Array = e[k] if e[k] is Array else [e[k]]
			for x: String in keys:
				if not got.has(x):
					got.append(x)
		else:
			out[k] = out.get(k, 0) + e[k]
