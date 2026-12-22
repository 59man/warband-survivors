extends RefCounted
## The person's Captain who fights by himself (SimSide.hero_auto): off he stands, on he hits foes near him and uses his
## abilities, he never runs at a far foe alone, he joins his troops' fight, and steering still moves him.


## Side 0 a person's Captain with `own` men, side 1 a computer's spearmen; the Captain stands `gap` m from the foe.
func field(auto: bool, gap: float, own := 8) -> BattleSim:
	var st := BattleSetup.new()
	st.seed = 3
	st.sides = [
		{ faction = "humans", controller = "human", hero = "hero", units = { spearman = own } if own > 0 else { } },
		{ faction = "dead", controller = "human", hero = "", units = { spearman = 8 } },
	]
	var s := BattleSim.new(st)
	s.sides[0].hero_auto = auto
	var foe: SimUnit = null
	for u in s.units:
		if u.side == 1:
			foe = u
			break
	var h := s.sides[0].hero
	s._teleport(h, foe.pos + foe.pos.direction_to(h.pos) * gap)
	return s


func run(s: BattleSim, seconds: float) -> void:
	for i in int(seconds / BattleSim.STEP):
		s.step()


func foe_hp(s: BattleSim) -> float:
	var sum := 0.0
	for u in s.units:
		if u.side == 1:
			sum += maxf(u.hp, 0.0)
	return sum


func test_off_he_stands() -> void:
	var s := field(false, 20.0)
	var at := s.sides[0].hero.pos
	run(s, 2.0)
	T.ok(s.sides[0].hero.pos.distance_to(at) < 1.0, "a steered Captain waits for the person")


func test_on_he_attacks_and_uses_his_ability() -> void:
	var s := field(true, 20.0)
	var hp := foe_hp(s)
	run(s, 8.0)
	T.ok(foe_hp(s) < hp, "he walked to the foe and hit him")
	T.ok(s.ability_wait(0, 0) > 0.0, "he used his ability")


func test_a_far_foe_does_not_draw_him() -> void:
	var s := field(true, GameData.HERO_AUTO_R + 25.0, 0)
	var at := s.sides[0].hero.pos
	run(s, 2.0)
	T.ok(s.sides[0].hero.pos.distance_to(at) < 1.0, "he does not run at the foe alone")


func test_he_joins_his_troops() -> void:
	var s := field(true, GameData.HERO_AUTO_R + 25.0)
	var foe: SimUnit = null
	var man: SimUnit = null
	for u in s.units:
		if u.side == 1 and foe == null:
			foe = u
		elif u.side == 0 and u != s.sides[0].hero and man == null:
			man = u
	s._teleport(man, foe.pos + Vector2(2.0, 0.0))
	man.target = foe
	T.eq(s._auto_target(s.sides[0].hero), foe, "his man's foe is his")


func test_steering_still_moves_him() -> void:
	var s := field(true, GameData.HERO_AUTO_R + 25.0, 0)
	var at := s.sides[0].hero.pos
	s.set_hero_move(0, Vector2.DOWN)
	run(s, 2.0)
	T.ok(s.sides[0].hero.pos.y > at.y + 2.0, "the move keys steer him")
	s.set_hero_move(0, Vector2.ZERO)
	run(s, 0.5)
	T.ok(not s._steered(s.sides[0].hero), "then he is on his own again")
