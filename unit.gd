class_name Unit
extends Node2D
## One script for hero, troops and enemies. Behaviour differs only by stats and line.

var main
var team := 0  # 0 = your side, 1 = enemy
var kind := ""
var line := ""
var s: Dictionary
var hp := 1.0
var cd := 0.0
var slot := Vector2.ZERO  # formation position, set by main every frame
var waves := 0  # waves survived since recruit or last promotion
var buff_t := 0.0
var dead := false
var _push := Vector2.ZERO
var _push_t := 0.0
var _shot := Vector2.ZERO
var _shot_t := 0.0
var _hit_t := 0.0


func setup(m, k: String, pos: Vector2) -> Unit:
	main = m
	position = pos
	_push_t = randf() * 0.15
	become(k)
	team = 1 if line == "foe" else 0
	return self


func become(k: String) -> void:
	kind = k
	s = Data.UNITS[k]
	line = s.line
	hp = s.hp
	waves = 0


func _process(delta: float) -> void:
	if dead:
		return
	cd -= delta
	buff_t -= delta
	_shot_t -= delta
	_hit_t -= delta
	var foes: Array = main.enemies if team == 0 else main.friends
	var vel := Vector2.ZERO
	var target: Unit = null
	var reach: float = s.range
	if kind == "hero":
		vel = main.hero_dir() * s.speed
		target = nearest(foes, position, reach)
	elif team == 1 or main.order == main.CHARGE:
		target = nearest(foes, position, INF)
		if target and position.distance_to(target.position) > reach * 0.9:
			vel = position.direction_to(target.position) * s.speed
	else:
		# Formation: fight only what comes near own slot, otherwise keep the slot.
		target = nearest(foes, slot, maxf(reach, 130.0))
		if target and reach < 100.0:
			if position.distance_to(target.position) > reach * 0.9:
				vel = position.direction_to(target.position) * s.speed
		elif position.distance_to(slot) > 6.0:
			vel = position.direction_to(slot) * s.speed

	if target and cd <= 0.0 and position.distance_to(target.position) <= reach + target.s.r:
		cd = s.cd * (0.5 if buff_t > 0.0 else 1.0)
		_shot = target.position
		_shot_t = 0.08
		target.hurt(s.dmg * (2.0 if Data.BONUS.get(line) == target.kind else 1.0))

	# ponytail: O(n^2) same-team separation on a 0.15 s tick, fine to ~300 units; spatial grid if more.
	_push_t -= delta
	if _push_t <= 0.0:
		_push_t = 0.15
		_push = Vector2.ZERO
		var mates: Array = main.friends if team == 0 else main.enemies
		for o: Unit in mates:
			if o == self:
				continue
			var d := position - o.position
			var m: float = s.r + o.s.r
			if d.length_squared() < m * m:
				_push += d.normalized() if d != Vector2.ZERO else Vector2.RIGHT.rotated(randf() * TAU)
	position += (vel + _push * 60.0) * delta
	position = position.clamp(main.ARENA.position, main.ARENA.end)
	queue_redraw()


func nearest(list: Array, from: Vector2, maxd: float) -> Unit:
	var best: Unit = null
	var bd := maxd * maxd
	for o: Unit in list:
		if o.dead:
			continue
		var d := from.distance_squared_to(o.position)
		if line == "cav" and o.kind == "shooter":
			d *= 0.2  # cavalry hunts shooters first
		if d < bd:
			bd = d
			best = o
	return best


func hurt(d: float) -> void:
	if dead:
		return
	hp -= d
	_hit_t = 0.1
	if hp <= 0.0:
		dead = true
		main.on_death(self)


func _draw() -> void:
	var c: Color = Color.WHITE if _hit_t > 0.0 else s.col
	var r: float = s.r
	match line:
		"inf":
			draw_rect(Rect2(-r, -r, r * 2, r * 2), c)
		"rng":
			draw_colored_polygon(PackedVector2Array([Vector2(0, -r * 1.3), Vector2(r * 1.1, r), Vector2(-r * 1.1, r)]), c)
		"cav":
			draw_colored_polygon(PackedVector2Array([Vector2(0, -r * 1.4), Vector2(r, 0), Vector2(0, r * 1.4), Vector2(-r, 0)]), c)
		_:
			draw_circle(Vector2.ZERO, r, c)
	if kind == "hero":
		draw_arc(Vector2.ZERO, r + 3, 0, TAU, 24, Color.GOLD, 2.0)
	if buff_t > 0.0:
		draw_arc(Vector2.ZERO, r + 6, 0, TAU, 16, Color(1, 0.9, 0.3, 0.6), 1.5)
	if team == 0 and kind != "hero" and waves >= Data.PROMOTE_AFTER_WAVES and s.has("next"):
		draw_circle(Vector2(0, -r - 7), 3, Color.GOLD)  # ready for promotion
	if _shot_t > 0.0 and s.range > 100.0:
		draw_line(Vector2.ZERO, _shot - position, Color(1, 1, 0.6, 0.7), 1.5)
	if hp < s.hp:
		draw_rect(Rect2(-r, r + 4, r * 2, 3), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(-r, r + 4, r * 2 * maxf(hp, 0.0) / s.hp, 3), Color(0.3, 0.9, 0.3) if team == 0 else Color(0.9, 0.3, 0.3))
