class_name Formations
extends RefCounted
## Slot positions for a side's groups. FOLLOW: around the hero, turned towards the hero's nearest enemy.
## HOLD: around the group's anchor, turned as ordered. CHARGE: no slots. Call once per think cycle, not per unit.


## Units per rank for a block of `n`: about sqrt(n x aspect) wide, never narrower than a phase 0 rank (12).
static func rank_width(n: int) -> int:
	return clampi(
		ceili(sqrt(n * GameData.FORMATION_ASPECT)),
		GameData.FORMATION_RANK,
		GameData.FORMATION_RANK_MAX,
	)


static func assign(sim: BattleSim, side: SimSide) -> void:
	var lists := { }
	for g: String in GameData.GROUPS:
		lists[g] = []
	for u in sim.units:
		if u.side == side.index and not u.dead and lists.has(u.cls):
			lists[u.cls].append(u)
	var hero := side.hero
	var hero_alive := hero != null and not hero.dead
	var following := false
	for g: String in GameData.GROUPS:
		if lists[g].is_empty():
			continue
		if side.orders[g] == BattleSim.Order.FOLLOW and not hero_alive:
			sim.halt(side.index, g) # nobody to follow: hold where it stands
		following = following or side.orders[g] == BattleSim.Order.FOLLOW
	if following:
		var t := sim.nearest_enemy(side.index, hero.pos)
		if t != null:
			var f := side.facing.lerp(hero.pos.direction_to(t.pos), GameData.FORMATION_TURN)
			if f != Vector2.ZERO:
				side.facing = f.normalized()
	var half_w := 0.0 # half the width of the widest rank; flank groups stand outside it
	for g: String in GameData.GROUPS:
		if not GameData.FORMATION[g].get("flank", false):
			half_w = maxf(
				half_w,
				minf(lists[g].size(), rank_width(lists[g].size())) * GameData.FORMATION_FILE * 0.5,
			)
	half_w += GameData.FLANK_MARGIN
	for g: String in GameData.GROUPS:
		var list: Array = lists[g]
		var order: int = side.orders[g]
		if list.is_empty() or order == BattleSim.Order.CHARGE:
			continue
		var hold := order == BattleSim.Order.HOLD
		var f: Vector2 = side.facings[g] if hold else side.facing
		var across := f.orthogonal()
		var c: Vector2 = side.anchors[g] if hold else hero.pos + f * GameData.FORMATION[g].offset
		if GameData.FORMATION[g].get("flank", false) and (side.cav_flank or not hold):
			for i in list.size():
				var j := i >> 1
				var lr := 1.0 if i % 2 == 0 else -1.0
				list[i].slot = c + across * lr * (
					half_w + (j % GameData.FLANK_FILES) * GameData.FLANK_STEP
				) - f * floori(j / float(GameData.FLANK_FILES)) * GameData.FLANK_STEP
		else:
			var rw := rank_width(list.size())
			for i in list.size():
				var rank := floori(i / float(rw))
				var count := mini(rw, list.size() - rank * rw)
				list[i].slot = c + across * ((i % rw) - (count - 1) / 2.0) * GameData.FORMATION_FILE - f * rank * GameData.FORMATION_ROW
