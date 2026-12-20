extends RefCounted
## Phase 9 Part 2 Task 4: a hero's story moments. A moment is due when its trigger (level, won, took) is met; the person
## or the computer picks one of its choices, whose effect (trait, skill, item, gold, xp) lands on the record; one moment
## per hero per turn; a dead hero's story ends.

const KNOWN := ["trait", "skill", "item", "gold", "xp"]


## A campaign whose stories are the given list for the Humans' hero type (so every effect kind can be tried).
func _with(moments: Array) -> Campaign:
	var c := Campaign.create(1)
	c.stories = { hero = moments }
	return c


func _moment(trigger: Dictionary, effects: Array) -> Dictionary:
	var choices := []
	for e: Dictionary in effects:
		choices.append({ label = "pick", effect = e })
	return { trigger = trigger, title = "T", text = "x", choices = choices }


func test_not_due_before_trigger() -> void:
	var c := _with([_moment({ level = 2 }, [{ gold = 1 }, { gold = 2 }])])
	T.eq(c.story_due(0), { }, "level 1: nothing due")
	c.state.armies[0].champion.level = 2
	T.ok(not c.story_due(0).is_empty(), "level 2: due")
	var w := _with([_moment({ won = 2 }, [{ gold = 1 }])])
	w.state.armies[0].champion.won = 1
	T.eq(w.story_due(0), { }, "one win of two: nothing due")
	w.state.armies[0].champion.won = 2
	T.ok(not w.story_due(0).is_empty(), "two wins: due")
	var t := _with([_moment({ took = 1 }, [{ gold = 1 }])])
	T.eq(t.story_due(0), { }, "no town taken: nothing due")
	t.state.armies[0].champion.took = 1
	T.ok(not t.story_due(0).is_empty(), "a town taken: due")


func test_choice_effects() -> void:
	var c := _with(
		[
			_moment({ }, [{ "trait": { army_dmg = 0.1, army_morale = -0.05 } }, { skill = "hardened" }]),
			_moment({ }, [{ item = "rusted_falchion" }, { gold = 50, xp = 1000 }]),
		],
	)
	var rec: Dictionary = c.state.armies[0].champion
	T.ok(c.choose_story(0, 0), "the trait choice")
	T.eq(rec.traits, [{ army_dmg = 0.1, army_morale = -0.05 }], "the trait is on the record")
	T.eq(int(rec.story), 1, "story moves on")
	T.ok(not c.choose_story(0, 0), "one moment per turn")
	c.state.turn += 1
	rec.gear["weapon"] = "rusted_falchion" # the slot is taken, so the new item goes to the pack
	var gold: int = c.state.factions[c.state.armies[0].faction].gold
	T.ok(c.choose_story(0, 1), "the gold and xp choice")
	T.eq(int(c.state.factions[c.state.armies[0].faction].gold), gold + 50, "gold to the faction")
	T.ok(int(rec.xp) >= 1000 and int(rec.level) >= 2 and int(rec.pending) >= 1, "xp through the level rules")
	T.eq(int(rec.story), 2, "story at 2")
	var d := _with([_moment({ }, [{ skill = "hardened" }, { item = "rusted_falchion" }])])
	var r2: Dictionary = d.state.armies[0].champion
	r2.gear["weapon"] = "rusted_falchion"
	T.ok(d.choose_story(0, 1), "the item choice")
	T.eq(r2.pack, ["rusted_falchion"], "the item is in the pack")
	var e := _with([_moment({ }, [{ skill = "hardened" }]), _moment({ }, [{ skill = "hardened" }])])
	var maxn: int = GameData.HERO_SKILLS.hardened.max
	var r3: Dictionary = e.state.armies[0].champion
	for _i in maxn:
		r3.skills.append("hardened")
	T.ok(e.choose_story(0, 0), "the skill choice at its max still counts")
	T.eq(r3.skills.count("hardened"), maxn, "but the skill stays within its max")


func test_one_per_turn_and_next_moment() -> void:
	var c := _with([_moment({ }, [{ gold = 1 }]), _moment({ level = 3 }, [{ gold = 1 }])])
	T.ok(c.choose_story(0, 0), "first")
	T.eq(c.story_due(0), { }, "nothing more this turn")
	c.state.turn += 1
	T.eq(c.story_due(0), { }, "next turn: the second needs level 3")
	c.state.armies[0].champion.level = 3
	T.ok(not c.story_due(0).is_empty(), "then due")
	T.ok(not c.choose_story(0, 5), "a bad choice index")
	c.choose_story(0, 0)
	T.eq(c.story_due(0), { }, "stories used up")


func test_dead_hero_story_ends() -> void:
	var c := _with([_moment({ }, [{ gold = 1 }])])
	T.ok(not c.story_due(0).is_empty(), "due while alive")
	c.state.armies.remove_at(0)
	T.eq(c.story_due(0), { }, "no army, no story")
	T.ok(not c.choose_story(0, 0), "and no choice")


func test_data_is_valid() -> void:
	for type: String in GameData.UNITS:
		if GameData.UNITS[type].get("cls", "") == "hero":
			T.ok(GameData.HERO_STORIES.get(type, []).size() >= 1, "%s has a story" % type)
	for type: String in GameData.HERO_STORIES:
		T.ok(GameData.UNITS.has(type), "%s is a hero type" % type)
		for m: Dictionary in GameData.HERO_STORIES[type]:
			for k: String in m.trigger:
				T.ok(k in ["level", "won", "took"], "%s trigger %s" % [type, k])
			T.ok(m.choices.size() >= 2, "%s: two choices" % type)
			for ch: Dictionary in m.choices:
				for k: String in ch.effect:
					T.ok(k in KNOWN, "%s effect %s" % [type, k])
				for k: String in ch.effect.get("trait", { }):
					T.ok(k in Heroes.EFFECT_KEYS, "%s trait key %s" % [type, k])
				if ch.effect.has("skill"):
					T.ok(GameData.HERO_SKILLS.has(ch.effect.skill), "%s skill" % type)
				if ch.effect.has("item"):
					T.ok(GameData.ITEMS.has(ch.effect.item), "%s item" % type)
