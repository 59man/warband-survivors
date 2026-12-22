extends RefCounted
## Owner 2026-12-22: a shooter with a foe inside his min_reach drops the bow and fights him hand to hand, whoever his
## regiment is ordered to shoot at; with nobody near he shoots.


func field() -> BattleSim:
	var st := BattleSetup.new()
	st.seed = 3
	st.arena = Rect2(0, 0, 160, 100)
	st.sides.append({ faction = "humans", controller = "human", hero = "", units = { archer = 20 }, at = Vector2(50, 50) })
	st.sides.append({ faction = "humans", controller = "human", hero = "", units = { spearman = 20, swordsman = 1 }, at = Vector2(100, 50) })
	return BattleSim.new(st)


func first(s: BattleSim, key: String) -> SimUnit:
	for u in s.units:
		if u.key == key:
			return u
	return null


## The archers told to shoot at the far spearmen.
func shooting() -> BattleSim:
	var s := field()
	s.attack(0, s.band_ids(0, first(s, "archer").id), s.band_key(first(s, "spearman")))
	return s


func test_he_fights_the_foe_beside_him_not_the_far_target() -> void:
	var s := shooting()
	var a := first(s, "archer")
	var near := first(s, "swordsman")
	for i in 10:
		s.step()
	s._teleport(near, a.pos + Vector2(3.0, 0.0))
	near.hp = 100000.0
	var ammo := a.ammo
	for i in int(4.0 / BattleSim.STEP):
		s.step()
	T.eq(a.target, near, "the foe beside him is his target")
	T.ok(s.hits_melee(a, near), "and he hits him hand to hand")
	T.eq(a.ammo, ammo, "no arrow is shot")
	T.ok(near.hp < 100000.0, "the foe is hurt")
	T.ok(a.pos.distance_to(near.pos) <= GameData.SHOOTER_MELEE_REACH + near.radius + GameData.SLOT_SLACK + 0.1, "he stepped up to him")


func test_with_nobody_near_he_shoots() -> void:
	var s := shooting()
	var a := first(s, "archer")
	for i in int(6.0 / BattleSim.STEP):
		s.step()
	T.ok(a.ammo < int(GameData.UNITS.archer.ammo), "he shoots at the far band")
	T.ok(not a.brawl, "and keeps his slot")
