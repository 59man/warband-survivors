extends RefCounted
## Phase D Part 2 Task 1: a hero's record and the numbers its type, skills and gear add up to (campaign/heroes.gd), and
## the data behind them (GameData.UNITS hero types, GameData.HERO_SKILLS, GameData.ITEMS, CampaignData's hero numbers).


## A generator seeded for the offer tests (the campaign seeds its own).
func _rng(seed: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	return rng


func _unique(a: Array) -> Array:
	var out := []
	for x in a:
		if not out.has(x):
			out.append(x)
	return out


func test_new_record_shape() -> void:
	T.eq(
		Heroes.new_record("hero", "Aldric Vane"),
		{ type = "hero", name = "Aldric Vane", level = 1, xp = 0, skills = [], gear = { }, pack = [], pending = 0, main = false, wounded = 0, won = 0, took = 0, story = 0, traits = [] },
		"a fresh record"
	)


func test_effect_sums_start_skills_gear() -> void:
	var rec := Heroes.new_record("hero", "Aldric Vane")
	T.near(Heroes.effect(rec).get("hero_dmg", 0.0), GameData.UNITS.hero.start.hero_dmg, 0.0001, "the type's start alone")
	rec.skills = ["blade_master", "hardened"]
	rec.gear = { weapon = "rusted_falchion" }
	var e := Heroes.effect(rec)
	var want: float = (
		GameData.UNITS.hero.start.hero_dmg
		+ GameData.HERO_SKILLS.blade_master.effect.hero_dmg
		+ GameData.ITEMS.rusted_falchion.effect.hero_dmg
	)
	T.near(e.hero_dmg, want, 0.0001, "start + skill + item hero_dmg")
	T.near(e.hero_hp, GameData.HERO_SKILLS.hardened.effect.hero_hp, 0.0001, "the skill's own key")
	T.ok(not e.has("army_armour"), "a key nobody sets is absent")
	rec.gear.helmet = "death_mask"
	rec.pack = ["oathbreaker_axe"]
	T.ok(not Heroes.effect(rec).has("sight"), "a packed item is not worn")
	rec.skills.append("iron_resolve")
	T.eq(Heroes.effect(rec).ability, ["hold_the_line"], "a skill's ability collects into the list")
	var warden := Heroes.new_record("grave_warden", "Grael")
	warden.skills = ["shield_drill", "shield_drill"]
	T.eq(Heroes.effect(warden).army_armour, 3, "the type's 1 + two picks, added like the smithy")


func test_level_for_follows_the_table() -> void:
	T.eq(Heroes.level_for(0), 1, "0 xp is level 1")
	T.eq(Heroes.level_for(CampaignData.HERO_XP[1]), 2, "the second row is level 2")
	T.eq(Heroes.level_for(CampaignData.HERO_XP[1] - 1), 1, "one short stays level 1")
	T.eq(Heroes.level_for(CampaignData.HERO_XP[2]), 3, "the third row is level 3")
	T.eq(Heroes.level_for(999999999), CampaignData.HERO_XP.size(), "beyond the table is the cap")


func test_offer_skips_maxed_and_is_seeded() -> void:
	var rec := Heroes.new_record("hero", "A")
	var a := Heroes.offer(rec, _rng(7))
	var b := Heroes.offer(rec, _rng(7))
	T.eq(a, b, "the same rng state gives the same offer")
	T.ok(a.size() > 0 and a.size() <= CampaignData.HERO_OFFER, "some, at most HERO_OFFER")
	T.eq(a.size(), _unique(a).size(), "no skill twice in one offer")
	for k: String in a:
		T.ok(GameData.UNITS.hero.skill_weights.has(k), "only a weighted skill is offered: " + k)
		T.ok(GameData.HERO_SKILLS.has(k), "a known skill: " + k)
	var maxed := Heroes.new_record("hero", "B")
	for _i in GameData.HERO_SKILLS.blade_master.max:
		maxed.skills.append("blade_master")
	for seed in 20:
		T.ok(not ("blade_master" in Heroes.offer(maxed, _rng(seed))), "a maxed skill is skipped (seed %d)" % seed)


func test_wear_fills_slot_then_pack_then_drops_lowest() -> void:
	var rec := Heroes.new_record("hero", "D")
	T.eq(Heroes.wear(rec, "rusted_falchion"), "", "an empty weapon slot takes it")
	T.eq(rec.gear.weapon, "rusted_falchion", "worn")
	T.eq(Heroes.wear(rec, "warden_glaive"), "", "the weapon is taken: the pack has room")
	T.eq(rec.pack, ["warden_glaive"], "in the pack")
	rec.pack = ["oaken_targe", "iron_helm", "bone_charm"]
	T.eq(Heroes.wear(rec, "oathbreaker_axe"), "", "the last free pack place")
	T.eq(rec.pack.size(), CampaignData.HERO_PACK, "the pack is full")
	T.eq(Heroes.wear(rec, "rusted_falchion"), "bone_charm", "a full pack drops the lowest value (Bone Charm, 80)")
	T.ok(not ("bone_charm" in rec.pack) and "rusted_falchion" in rec.pack, "the dropped item is gone, the new one stays")
	rec.gear.helmet = "crowned_helm"
	var before: Array = rec.pack.duplicate()
	T.eq(Heroes.wear(rec, "iron_helm"), "iron_helm", "the new item ties the lowest: it is the one dropped")
	T.eq(rec.pack, before, "a dropped new item changes nothing")
	var full := Heroes.new_record("hero", "E")
	full.pack = ["oaken_targe", "iron_helm", "bone_charm", "lodestone"]
	T.eq(Heroes.wear(full, "torn_standard"), "", "an empty slot takes it though the pack is full")
	T.eq(full.gear.banner, "torn_standard", "worn")
	T.eq(full.pack.size(), CampaignData.HERO_PACK, "the pack is untouched")


func test_value_counts_level_and_items() -> void:
	var rec := Heroes.new_record("hero", "F")
	var base := Heroes.value(rec)
	rec.level = 3
	T.ok(Heroes.value(rec) > base, "a higher level is worth more")
	rec.gear.weapon = "oathbreaker_axe"
	rec.pack = ["bone_charm"]
	T.near(Heroes.value(rec), 2.0 * 100.0 + 350 + 80, 0.001, "level and items")


func test_every_faction_has_four_hero_types() -> void:
	T.ok(GameData.campaign_factions().has("humans"), "the Humans fight in campaigns")
	T.ok(GameData.campaign_factions().has("dead"), "the Hollow Host fights in campaigns")
	for f: String in GameData.campaign_factions():
		var fac: Dictionary = GameData.FACTIONS[f]
		var heroes: Array = fac.heroes
		T.eq(heroes.size(), 4, "%s: four hero types" % f)
		T.eq(fac.hero, "" if fac.hero == "" else heroes[0], "%s: a set hero field is the first of them" % f)
		for h: String in heroes:
			T.ok(GameData.UNITS.has(h), "%s: %s is a unit" % [f, h])
			T.eq(GameData.UNITS[h].cls, "hero", "%s: %s is a hero" % [f, h])
			T.eq(GameData.UNITS[h].faction, f, "%s: %s is of the faction" % [f, h])
			T.ok(GameData.UNITS[h].has("start"), "%s: %s has a start" % [f, h])
			T.ok(GameData.UNITS[h].has("skill_weights"), "%s: %s has skill weights" % [f, h])
			for sk: String in GameData.UNITS[h].skill_weights:
				T.ok(GameData.HERO_SKILLS.has(sk), "%s: %s weights a known skill %s" % [f, h, sk])
				T.ok(GameData.UNITS[h].skill_weights[sk] > 0, "%s: %s weights %s above 0" % [f, h, sk])
	T.eq(GameData.FACTIONS.humans.hero, "hero", "the Humans keep the Captain as their first")
	for h in ["hero", "marshal", "ranger"]:
		T.ok(h in GameData.FACTIONS.humans.heroes, "the Humans' %s" % h)


func test_every_hero_ability_and_its_effect_exist() -> void:
	for f: String in GameData.FACTIONS:
		for h: String in GameData.FACTIONS[f].get("heroes", []):
			for a: String in GameData.UNITS[h].abilities:
				T.ok(GameData.ABILITIES.has(a), "%s: ability %s" % [h, a])
				T.ok(GameData.EFFECTS.has(GameData.ABILITIES[a].effect), "%s: its effect" % a)


func test_the_bone_reeve_raises_most_and_strikes_least() -> void:
	var reeve: Dictionary = GameData.UNITS.bone_reeve
	for h: String in GameData.FACTIONS.dead.heroes:
		if h != "bone_reeve":
			T.ok(reeve.raise.max > GameData.UNITS[h].raise.max and reeve.raise.radius > GameData.UNITS[h].raise.radius, "raises more than %s" % h)
			T.ok(reeve.dmg < GameData.UNITS[h].dmg, "strikes less than %s" % h)


func test_every_skill_and_item_effect_key_is_known() -> void:
	var known: Array[String] = Heroes.EFFECT_KEYS
	for k: String in GameData.HERO_SKILLS:
		var s: Dictionary = GameData.HERO_SKILLS[k]
		for field in ["name", "icon", "desc", "effect", "max"]:
			T.ok(s.has(field), "skill %s has %s" % [k, field])
		T.ok(int(s.max) >= 1, "skill %s may be picked at least once" % k)
		for e: String in s.effect:
			T.ok(e in known, "skill %s: effect key %s is known" % [k, e])
		if s.effect.has("ability"):
			T.ok(GameData.ABILITIES.has(s.effect.ability), "skill %s grants a real ability" % k)
	for k: String in GameData.ITEMS:
		var it: Dictionary = GameData.ITEMS[k]
		for field in ["name", "icon", "slot", "value", "desc", "effect"]:
			T.ok(it.has(field), "item %s has %s" % [k, field])
		T.ok(it.slot in Heroes.SLOTS, "item %s sits in a known slot" % k)
		T.ok(int(it.value) > 0, "item %s is worth something" % k)
		for e: String in it.effect:
			T.ok(e in known, "item %s: effect key %s is known" % [k, e])
		if it.effect.has("ability"):
			T.ok(GameData.ABILITIES.has(it.effect.ability), "item %s grants a real ability" % k)
	for slot: String in Heroes.SLOTS:
		var n := 0
		for k: String in GameData.ITEMS:
			if GameData.ITEMS[k].slot == slot:
				n += 1
		T.eq(n, 3, "three items for the %s slot" % slot)
	T.eq(known.size(), 14, "the eleven effect kinds of the plan, the Cult's spell_power and summon_max (phase 8 Part 4) and deathless (phase 9 Part 2)")
