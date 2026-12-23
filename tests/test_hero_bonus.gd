extends RefCounted
## Phase D Part 2 Task 3: a hero's skill and gear effects in battle. `BattleSetup` side `bonus` and `abilities` reach the
## sim once at spawn (`BattleSim.spawn`, `use_ability`), and `AutoResolve.side_strength` counts `army_dmg`, `army_morale`
## and `army_armour`; absent, a battle is today's.


## A side that carries the hero effects under test (both sides need `at`, or they spawn on one another).
func _side(d: Dictionary, faction: String, at: Vector2) -> Dictionary:
	var out := {
		faction = faction,
		controller = "ai",
		hero = "",
		units = { spearman = 4 },
		at = at,
	}
	return out.merged(d, true)


func _setup(a: Dictionary, b: Dictionary) -> BattleSetup:
	var st := BattleSetup.new()
	st.seed = 1
	st.sides = [_side(a, "humans", Vector2(40, 50)), _side(b, "dead", Vector2(120, 50))]
	return st


## No `bonus` on a preset side: the field battle is exactly what it was before this task (the hash test_sim_core pins).
func test_bonus_absent_is_todays_battle() -> void:
	var s := BattleSim.new(Presets.make("field", 1, 1.0))
	for i in 900:
		s.step()
	T.eq(s.state_hash(), 35259191, "the field preset, no bonus, is unchanged") # owner notes 2026-12-23 (men engage at 6 m, a landed cavalry charge breaks ranks, larger woods and ridges) changed it on purpose: 3465998697 -> 35259191; 2143159033 before TROOP_HP_SCALE 6.375 (owner 2026-12-22)


## `army_dmg` multiplies every troop's damage, `hero_dmg` the hero's own; `army_speed` the troops' speed.
func test_army_dmg_raises_damage() -> void:
	var st := _setup(
		{
			hero = "hero",
			units = { spearman = 4 },
			bonus = { army_dmg = 0.5, hero_dmg = 0.25, army_speed = 0.2 },
		},
		{ },
	)
	var s := BattleSim.new(st)
	for u in s.units:
		if u.side != 0:
			continue
		var base: float = GameData.dmg_of(GameData.UNITS[u.key])
		if u.cls == "hero":
			T.near(u.dmg, base * 1.25, 0.0001, "the hero's own blow (hero_dmg)")
		else:
			T.near(u.dmg, base * 1.5, 0.0001, "%s: army_dmg on the troops" % u.key)
			T.near(u.speed, GameData.UNITS[u.key].speed * 1.2, 0.0001, "%s: army_speed" % u.key)
	for u in s.units:
		if u.side == 1:
			T.eq(u.dmg, GameData.dmg_of(GameData.UNITS[u.key]), "the other side is untouched")


## `army_armour` is added like the smithy (to every troop and the hero), and AutoResolve counts the two the same way.
func test_army_armour_adds_like_smithy() -> void:
	var st := _setup(
		{ hero = "grave_warden", units = { spearman = 4 }, bonus = { army_armour = 2 }, smithy = 1 },
		{ },
	)
	var s := BattleSim.new(st)
	for u in s.units:
		if u.side != 0:
			continue
		T.eq(u.armour, int(GameData.UNITS[u.key].get("armour", 0)) + 3, "%s: smithy 1 + army_armour 2"
			% u.key)
	var by_bonus := _setup(
		{ units = { spearman = 10 }, bonus = { army_armour = 2 } },
		{ units = { swarm = 10 } },
	)
	var by_smithy := _setup({ units = { spearman = 10 }, smithy = 2 }, { units = { swarm = 10 } })
	T.near(
		AutoResolve.side_strength(by_bonus, 0),
		AutoResolve.side_strength(by_smithy, 0),
		0.0001,
		"army_armour counts like the smithy",
	)


## A skill's `ability` key is usable through the side's `abilities`; with none listed, `use_ability` falls back to the
## hero block's own list.
func test_skill_ability_usable_in_battle() -> void:
	var st := _setup(
		{ hero = "hero", units = { spearman = 4 }, abilities = ["war_cry", "hold_the_line"] },
		{ },
	)
	var s := BattleSim.new(st)
	var near: SimUnit = s.alive(0)[1]
	T.ok(s.use_ability(0, 1), "the skill's ability (index 1) is usable")
	T.ok(near.fx.has("steadfast"), "hold_the_line's effect landed on the near troop")
	T.ok(not s.use_ability(0, 2), "there is no third ability")
	var plain := BattleSim.new(_setup({ hero = "hero", units = { spearman = 4 } }, { }))
	T.ok(plain.use_ability(0, 0), "no `abilities`: the hero block's own war_cry")
	T.ok(not plain.use_ability(0, 1), "and nothing more")


## `AutoResolve.side_strength` multiplies by (1 + AUTO_HERO_DMG x army_dmg) and (1 + AUTO_HERO_MORALE x army_morale).
func test_auto_resolve_counts_bonus() -> void:
	var plain := _setup({ units = { spearman = 10 } }, { units = { swarm = 10 } })
	var base := AutoResolve.side_strength(plain, 0)
	var dmg := _setup(
		{ units = { spearman = 10 }, bonus = { army_dmg = 0.5 } },
		{ units = { swarm = 10 } },
	)
	var morale := _setup(
		{ units = { spearman = 10 }, bonus = { army_morale = 0.5 } },
		{ units = { swarm = 10 } },
	)
	T.ok(AutoResolve.side_strength(dmg, 0) > base, "army_dmg raises the strength")
	T.ok(AutoResolve.side_strength(morale, 0) > base, "army_morale too")
	T.near(
		AutoResolve.side_strength(dmg, 0),
		base * (1.0 + CampaignData.AUTO_HERO_DMG * 0.5),
		0.0001,
		"x (1 + AUTO_HERO_DMG x army_dmg)",
	)
	T.near(
		AutoResolve.side_strength(morale, 0),
		base * (1.0 + CampaignData.AUTO_HERO_MORALE * 0.5),
		0.0001,
		"x (1 + AUTO_HERO_MORALE x army_morale)",
	)
	T.near(
		AutoResolve.side_strength(dmg, 1),
		AutoResolve.side_strength(plain, 1),
		0.0001,
		"the other side is untouched",
	)
