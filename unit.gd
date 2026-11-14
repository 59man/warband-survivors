class_name Unit
extends Node2D
## One script for hero, troops and enemies. Behaviour differs only by stats, class and side.

const THINK := 0.2 # seconds between target / terrain / crowding checks, staggered per unit

var main
var foe := false
var kind := ""
var cls := "" # hero / inf / rng / cav
var s: Dictionary
var hp := 1.0
var cd := 0.0
var slot := Vector2.ZERO # formation position, set by main every frame
var waves := 0 # waves survived since hire or last promotion
var buff_t := -1.0
var dead := false
var target: Unit = null
var run := 0.0 # px moved without stopping; enough of it = charge bonus on the next hit
var terrain := ""
var _t: Dictionary = { } # modifiers of the terrain this unit stands on
var _think_t := 0.0
var _push := Vector2.ZERO
var _shot := Vector2.ZERO
var _shot_t := -1.0
var _hit_t := -1.0
var _charge_t := -1.0 # flash after landing a charge hit


func setup(m, k: String, pos: Vector2) -> Unit:
	main = m
	position = pos
	_think_t = randf() * THINK
	become(k)
	foe = s.foe
	return self


func become(k: String) -> void:
	kind = k
	s = Data.UNITS[k]
	cls = s.cls
	hp = s.hp
	waves = 0
	queue_redraw()


func reach() -> float:
	return s.range * (_t.get("range", 1.0) if s.range >= 100.0 else 1.0)


## Damage multiplier of this unit attacking o: class counter, then terrain.
func mult_vs(o: Unit) -> float:
	var m := 1.0
	if Data.BEATS.get(cls) == o.cls:
		m *= Data.ADV
	elif Data.BEATS.get(o.cls) == cls:
		m *= Data.DISADV
	if not o._t.has("high_dmg"):
		m *= _t.get("high_dmg", 1.0)
	if cls == "cav":
		m *= _t.get("cav_dmg", 1.0)
	if s.range >= 100.0:
		m *= o._t.get("ranged_in", 1.0)
	return m


func _process(delta: float) -> void:
	if dead:
		return
	cd -= delta
	buff_t -= delta
	_shot_t -= delta
	_hit_t -= delta
	_charge_t -= delta
	if target != null and (not is_instance_valid(target) or target.dead):
		target = null
		_think_t = 0.0
	_think_t -= delta
	if _think_t <= 0.0:
		_think_t = THINK
		_think()

	var rch := reach()
	var speed: float = s.speed * _t.get("speed", 1.0) * (
		_t.get("cav_speed", 1.0) if cls == "cav" else 1.0
	)
	var vel := Vector2.ZERO
	if kind == "hero":
		vel = main.hero_dir() * speed
	else:
		var free: bool = foe or main.orders[cls] == main.CHARGE
		if target != null and (free or s.range < 100.0):
			if position.distance_to(target.position) > rch * 0.9:
				vel = position.direction_to(target.position) * speed
		elif not free and position.distance_to(slot) > 6.0:
			vel = position.direction_to(slot) * speed

	if target != null and cd <= 0.0 and position.distance_to(target.position) <= rch + target.s.r:
		cd = s.cd * (0.5 if buff_t > 0.0 else 1.0)
		_shot = target.position
		_shot_t = 0.08
		var dmg: float = s.dmg * mult_vs(target)
		if run >= Data.CHARGE_RUN and s.has("charge") and not _t.has("no_charge"):
			if target.cls == "inf" and target.run == 0.0:
				main.braced += 1 # standing infantry absorbs the charge
			else:
				dmg *= s.charge
				_charge_t = 0.25
				main.charge_hits += 1
		run = 0.0
		target.hurt(dmg)

	run = run + speed * delta if vel != Vector2.ZERO else 0.0
	position += (vel + _push * 60.0) * delta
	position = position.clamp(main.ARENA.position, main.ARENA.end)
	if _hit_t > -0.1 or _shot_t > -0.1 or buff_t > -0.1 or _charge_t > -0.1:
		queue_redraw() # moving needs no redraw, only visual state changes do


func _think() -> void:
	terrain = main.terrain_at(position)
	_t = Data.TERRAIN.get(terrain, { })
	var foes: Array = main.friends if foe else main.enemies
	if kind == "hero":
		target = nearest(foes, position, reach())
	elif foe or main.orders[cls] == main.CHARGE:
		target = nearest(foes, position, INF)
	else:
		# In formation: fight only what comes near own slot, otherwise keep the slot.
		target = nearest(foes, slot, maxf(reach(), 160.0))
	_push = Vector2.ZERO
	for o: Unit in main.near(position):
		if o == self or o.foe != foe or o.dead:
			continue
		var d := position - o.position
		var m: float = s.r + o.s.r
		if d.length_squared() < m * m:
			_push += d.normalized() if d != Vector2.ZERO else Vector2.RIGHT.rotated(randf() * TAU)


func nearest(list: Array, from: Vector2, maxd: float) -> Unit:
	var best: Unit = null
	var bd := maxd * maxd
	for o: Unit in list:
		if o.dead:
			continue
		var d := from.distance_squared_to(o.position)
		if cls == "cav" and o.cls == "rng":
			d *= 0.2 # cavalry of both sides hunts ranged units first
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
	match cls:
		"inf":
			draw_rect(Rect2(-r, -r, r * 2, r * 2), c)
		"rng":
			draw_colored_polygon(
				PackedVector2Array(
					[Vector2(0, -r * 1.3), Vector2(r * 1.1, r), Vector2(-r * 1.1, r)]
				),
				c,
			)
		"cav":
			draw_colored_polygon(
				PackedVector2Array(
					[Vector2(0, -r * 1.4), Vector2(r, 0), Vector2(0, r * 1.4), Vector2(-r, 0)]
				),
				c,
			)
		_:
			draw_circle(Vector2.ZERO, r, c)
			draw_arc(Vector2.ZERO, r + 3, 0, TAU, 24, Color.GOLD, 2.0)
	if not foe and main.sel == cls:
		draw_arc(Vector2.ZERO, r + 5, 0, TAU, 12, Color(1, 1, 1, 0.55), 1.0) # selected group
	if buff_t > 0.0:
		draw_arc(Vector2.ZERO, r + 7, 0, TAU, 16, Color(1, 0.9, 0.3, 0.6), 1.5)
	if not foe and waves >= Data.PROMOTE_AFTER_WAVES and s.has("next"):
		draw_circle(Vector2(0, -r - 7), 3, Color.GOLD) # ready for promotion
	if _charge_t > 0.0:
		draw_arc(Vector2.ZERO, r + 9, 0, TAU, 16, Color(1, 1, 1, 0.9), 3.0) # charge impact
	if _shot_t > 0.0 and s.range >= 100.0:
		draw_line(Vector2.ZERO, _shot - position, Color(1, 1, 0.6, 0.7), 1.5)
	if hp < s.hp:
		draw_rect(Rect2(-r, r + 4, r * 2, 3), Color(0, 0, 0, 0.6))
		draw_rect(
			Rect2(-r, r + 4, r * 2 * maxf(hp, 0.0) / s.hp, 3),
			Color(0.9, 0.3, 0.3) if foe else Color(0.3, 0.9, 0.3),
		)
