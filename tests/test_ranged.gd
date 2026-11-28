extends RefCounted
## Phase C Task 2: bows reach 1.5 x further; a ranged unit with a foe inside `min_reach` hits it as a weak melee unit.


func side(faction: String, units: Dictionary, at: Vector2) -> Dictionary:
	return { faction = faction, controller = "ai", hero = "", units = units, at = at }


func field() -> BattleSim:
	var st := BattleSetup.new()
	st.seed = 3
	st.arena = Rect2(0, 0, 160, 100)
	st.sides.append(side("humans", { spearman = 1, archer = 1 }, Vector2(40, 50)))
	st.sides.append(side("humans", { spearman = 1 }, Vector2(120, 50)))
	return BattleSim.new(st)


func unit_of(s: BattleSim, key: String, side_id: int) -> SimUnit:
	for u in s.units:
		if u.key == key and u.side == side_id:
			return u
	return null


## An archer and a spearman `gap` metres apart; the spearman faces `facing`. Returns [archer, spearman].
func pair(s: BattleSim, gap: float, facing: Vector2) -> Array[SimUnit]:
	var a := unit_of(s, "archer", 0)
	var t := unit_of(s, "spearman", 1)
	s._teleport(a, Vector2(80, 50))
	s._teleport(t, Vector2(80 + gap, 50))
	t.facing = facing
	a.facing = Vector2.RIGHT
	s._build_grids()
	return [a, t]


func test_reach_values() -> void:
	T.eq(GameData.UNITS.hunter.reach, 50.0, "hunter (tier 1)")
	T.eq(GameData.UNITS.shooter.reach, 60.0, "hexer")
	T.eq(GameData.UNITS.archer.reach, 75.0, "archer (tier 2)")
	T.eq(GameData.UNITS.tower.reach, 90.0, "towers (owner 2026-11-28)")


func test_bows_shoot_slowly() -> void: # owner 2026-11-21: slower than phase 4's 2.2 / 2.0
	T.near(GameData.UNITS.hunter.attack_time, 3.3, 0.0001, "hunter")
	T.near(GameData.UNITS.archer.attack_time, 3.0, 0.0001, "archer")
	T.near(GameData.UNITS.shooter.attack_time, 3.0, 0.0001, "hexer")


## Owner 2026-11-28 (phase 7 user task 28 item 9): no shooter outranges a tower; the tier 3 Longbowman ties it.
## Engines are left out: they never shoot troops (the Mangonel outranges a tower on purpose, phase 7 Ruling 13).
func test_tower_outranges_every_bow() -> void:
	for k: String in GameData.UNITS:
		var d: Dictionary = GameData.UNITS[k]
		if not d.get("structure", false) and not d.get("engine", false):
			T.ok(d.get("reach", 0.0) <= GameData.UNITS.tower.reach, "no further than a tower: " + k)
	T.eq(GameData.UNITS.longbowman.reach, GameData.UNITS.tower.reach, "the Longbowman ties a tower")


## No shooter starts inside its reach of a foe: every battle size, and the smallest campaign field battle.
func test_field_starts_out_of_bow_range() -> void:
	for size: float in GameData.BATTLE_SIZES:
		var s2 := BattleSim.new(Presets.make("field", 1, size))
		var near := INF
		for u in s2.units:
			if u.structure or not u.ranged:
				continue
			for f in s2.units:
				if f.side != u.side and not f.structure:
					near = minf(near, u.pos.distance_to(f.pos) - u.reach)
		T.ok(near > 0.0, "size %s: closest shooter-to-foe gap beyond reach is %.1f m" % [size, near])


func test_ranged_units_have_min_reach_and_melee_dmg() -> void:
	for k: String in GameData.UNITS:
		var d: Dictionary = GameData.UNITS[k]
		if d.get("structure", false) or d.cls == "hero" or d.get("engine", false): # the Captain's reach 6.5 is a sweep, not a bow; an engine never shoots a troop
			continue
		var u := SimUnit.from_data(k, 0, Vector2.ZERO, 0)
		if u.ranged:
			T.eq(u.min_reach, 4.0, k + " min_reach")
			if u.spell != "": # a mage's dmg is its spell's power; its melee is a dagger of its own (phase 7 Ruling 8)
				T.ok(u.melee_dmg > 0.0, k + " has a dagger")
			else:
				T.near(u.melee_dmg, 0.4 * GameData.dmg_of(d), 0.0001, k + " melee_dmg is 0.4 x dmg")
		else:
			T.eq(u.min_reach, 0.0, k + " melee has no min_reach")


func test_min_reach_melee() -> void:
	var s := field()
	var p := pair(s, 2.0, Vector2.RIGHT) # the foe faces away: a rear hit
	var a := p[0]
	var t := p[1]
	var hp := t.hp
	s._hit(a, t)
	var m := Combat.hit_multiplier(a, t, Combat.REAR, true) # the class counter
	T.near(hp - t.hp, a.melee_dmg * m * GameData.REAR_DMG, 0.001, "rear hit with melee_dmg x rear")
	var ev: Dictionary = s.events[s.events.size() - 1]
	T.eq(ev.ranged, false, "a melee hit")
	T.eq(ev.side, Combat.REAR, "the flank rule applies")
	t.facing = Vector2.LEFT # the foe faces the archer: a front hit
	hp = t.hp
	s._hit(a, t)
	T.near(hp - t.hp, a.melee_dmg * m, 0.001, "front hit")


func test_shoot_beyond_min() -> void:
	var s := field()
	var p := pair(s, 10.0, Vector2.RIGHT) # facing away, but an arrow is always a front hit
	var a := p[0]
	var t := p[1]
	var hp := t.hp
	s._hit(a, t)
	T.near(hp - t.hp, a.dmg * Combat.hit_multiplier(a, t), 0.001, "an arrow does dmg")
	T.eq(s.events[s.events.size() - 1].ranged, true, "a shot")
	T.eq(s.events[s.events.size() - 1].side, Combat.FRONT, "front")


func test_melee_is_not_charged_and_edge_of_min_reach() -> void:
	var s := field()
	var p := pair(s, 4.0 + 0.5, Vector2.LEFT) # exactly min_reach + the target's radius
	var a := p[0]
	var t := p[1]
	a.run = 100.0
	var hp := t.hp
	s._hit(a, t)
	T.near(hp - t.hp, a.melee_dmg * Combat.hit_multiplier(a, t, Combat.FRONT, true), 0.001, "at the edge: melee, no charge")
	p = pair(s, 4.0 + 0.5 + 0.1, Vector2.LEFT)
	hp = t.hp
	s._hit(a, t)
	T.near(hp - t.hp, a.dmg * Combat.hit_multiplier(a, t), 0.001, "just beyond: a shot")


func test_step_uses_melee_inside_min_reach() -> void:
	var s := field()
	var p := pair(s, 2.0, Vector2.LEFT)
	var a := p[0]
	var t := p[1]
	a.target = t
	a.cooldown = 0.0
	var hp := t.hp
	s._update(a)
	T.ok(t.hp < hp, "the archer hit")
	T.near(hp - t.hp, a.melee_dmg * Combat.hit_multiplier(a, t, Combat.FRONT, true), 0.001, "with the weak melee blow")
