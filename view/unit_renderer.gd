# Approach B, decided 2026-11-14, see docs/decisions.md "Unit drawing".
class_name UnitRenderer
extends Node3D
## Draws every living sim unit as one MeshInstance3D (shared mesh per key, shared material per side), places it from
## sim state, animates by code. Approach-specific details stay in this file and team_colour.gdshader; the public API
## (setup, sync, play, set_selected) does not change if the drawing approach does.
## With `multimesh` (Settings.multimesh_units, on by default since phase 10 Part 2, audit OPT-27) a troop's look is one MultiMesh instead of one
## node per man: the same poses, written every sync into one buffer per look (team_colour_mm.gdshader), where the clips of GameData.ANIM play too (the rigs of GameData.GAITS: man, rider, beast, giant, engine); a rig without clips keeps bob and lunge.

# View tuning (not rules data).
const HERO_SCALE := 1.15
const BOB_HEIGHT := 0.05 # metres, while moving
const BOB_RATE := 14.0 # radians per second
const SWAY_ANGLE := 0.03 # radians, standing
const SWAY_RATE := 1.6
const LUNGE_DIST := 0.3 # metres toward the target
const LUNGE_TIME := 0.15
const FLASH_TIME := 0.1
const FLASH_ALPHA := 0.5 # fixed for the whole flash, no fade
const DEATH_TIME := 1.0 # tip over for the first part, sink for the rest
const DEATH_TIP := 0.4 # fraction of DEATH_TIME spent tipping
const DEATH_SINK := 0.6 # metres
const FALLBACK_COLOUR := Color(0.5, 0.5, 0.5)
const POINTED := 1024 # added to a man's blend code while the pointer is on his regiment
const POINT_FOE := Color(0.75, 0.08, 0.04)
const POINT_OWN := Color(0.5, 0.38, 0.1)
const RING_COLOUR := Color(1.0, 0.8, 0.2)
## Variety inside a regiment (phase E Task 10, view only): a unit draws look id % count of its troop (<key>_ss.glb, then
## <key>_v1_ss.glb ...), is SIZE_JITTER larger or smaller and TINT_JITTER lighter or darker, all from its id.
const SIZE_JITTER := 0.04 # fraction of its size
const TINT_JITTER := 0.06 # fraction of its brightness
const TINTS := 5 # shared materials per side, evenly from 1 - TINT_JITTER to 1 + TINT_JITTER
const MOVE_EPS := 0.0005 # metres per step that count as moving
## Clips (phase 10 Part 2, GameData.ANIM, view/team_colour_mm.gdshader): the clip a rig plays by the share of its top speed it
## moves at (GameData.GAITS); a loop runs at most MAX_RATE times its normal rate; no sim step for STALL seconds
## (the battle is over or paused) stands everyone still.
const MAX_RATE := 2.5
const STALL := 0.1
const SOUND_LEAD := 0.1 # seconds a blow's sound starts before it lands: the swing is heard first (the clips are cut for it)
const CLOSE_TIME := 2.5 # seconds after his last blow a shooter keeps his side arm in hand


## One look of one troop key drawn as a MultiMesh: its buffer holds MM_STRIDE floats per instance (transform, custom data).
class Group extends RefCounted:
	var side := 0
	var mm: MultiMesh
	var node: MultiMeshInstance3D
	var arm := "" # the GameData.ARMS block its blow leads with (a weapon led by both hands, a drawn bow), for the cheer
	var buf := PackedFloat32Array()
	var n := 0


const ROLL_STEPS := 128 # of a wheel's turn (team_colour_mm.gdshader)
const AIM_WAIT := 0.3 # seconds a shooter keeps his bow drawn when the shot does not come
const FADE_TIME := 0.12 # seconds one clip takes to go over into the next
const MM_STRIDE := 20 # 12 floats of transform, 4 of colour (always white: the model's vertex colour must pass unchanged) and 4 of INSTANCE_CUSTOM


class Slot extends RefCounted:
	var node: MeshInstance3D # null when drawn by a Group
	var group: Group
	var pos := Vector3.ZERO # where it was drawn last (the selection ring follows it)
	var side := 0
	var band := -2 # its band_key, -2 for a man in none (set_pointed)
	var prev_pos := Vector2.ZERO
	var cur_pos := Vector2.ZERO
	var prev_yaw := 0.0
	var cur_yaw := 0.0
	var scale := 1.0
	var tint := TINTS / 2 # index into the side's tint materials
	var phase := 0.0
	var rig := "none" # GameData.rig_of; the rigs of GameData.GAITS have clips
	var shield := false # a man with a shield blocks where another flinches
	var blows := 0 # one-shots played, picks the next way to do it
	var fade := 0.0 # 1 to 0: the share left of last_clip, which stands at last_u
	var last_clip := 0
	var last_u := 0.0
	var under := 0 # the gait that moves the legs under a one-shot (0 = none), at under_u
	var under_u := 0.0
	var roll := 0.0 # turns a wheel has made (an engine rig only), packed into the clip time for the shader
	var attack := "" # the clip its blow plays (GameData.attack_clip_of)
	var aim := "" # a shooter's clip up to the moment of the shot (the ANIM `aim` of his attack clip): draws the bow, whirls the sling
	var speed := 0.0 # metres per second it moved over the last sim step
	var base_speed := 1.0 # its top speed, the walk and run are shares of it
	var clip := 0 # the ANIM id drawn (0 none), see clip_of
	var clip_t := 0.0 # seconds into the looping clip
	var once := "" # a one-shot clip playing (strike, flinch ...) and its seconds so far
	var once_t := 0.0
	var id := -1
	var foe := -1 # whom its last blow went at
	var side_arm := false # a shooter with a second weapon (GameData side_arm)
	var close := -1.0 # the _clock until which it fights hand to hand
	var armed := false # the side arm is drawn
	var seen := -1 # sync stamp
	var lunge := 0.0 # seconds left
	var lunge_dir := Vector2.ZERO
	var flash := 0.0 # seconds left
	var flash_on := false # the overlay is on (a frame hitch longer than FLASH_TIME still shows it for one frame)
	var dying := -1.0 # seconds since death started, -1 = alive
	var radius := 0.5
	var climb_y := -1.0 # height on a ladder or the stairs (the sim's SimUnit.climb, .stair), -1 when not on one
	var on_wall := false # stands on a wall-top: its height is top_height's
	var y := NAN # the height it was drawn at last frame (it eases towards the ground's: GameData.HEIGHT_EASE), NAN before the first


var _colours: Array[Color] = []
var _materials: Array[ShaderMaterial] = [] # side * TINTS + tint
var _flash_material: StandardMaterial3D # shared white overlay for every hit unit
var multimesh := false # set before setup(): draw by MultiMesh (the view takes Settings.multimesh_units)
var struck: Array[Dictionary] = [] # blows about to land, of the last sync: { by, on } unit ids, for the sounds
var held := { } # ids of dead units that stay standing until a `death` event plays (BattleView holds them while their killing missile flies)
var _groups := { } # key, look index and side -> Group
var _mm_shader: Shader
var _meshes := { } # key to Array[Mesh]: the looks of that troop (empty when the model could not be loaded)
var _slots := { } # unit id to Slot
var _free: Array[MeshInstance3D] = []
var _rings := { } # unit id to ring MeshInstance3D, only for selected living units
var _ring_pool: Array[MeshInstance3D] = [] # hidden rings waiting for the next selection
var _ring_mesh: TorusMesh
var _ring_material: StandardMaterial3D
## Ground point (Vector2, sim plane) -> height in metres. BattleView sets it to its terrain shape; flat by default.
## Height of a unit on a wall-top at that point (BattleView: the gatehouse deck is higher than the wall's walkway); the ground's by default.
var top_height := func(p: Vector2) -> float:
	return ground_height.call(p)
var ground_height := func(_p: Vector2) -> float:
	return 0.0
var _pointed := -1 # the band_key of the regiment under the pointer, -1 for none
var _human := -1 # the side the person plays, for the colour of that light
var _selected := { } # unit id to true
var _shader: Shader
var _stamp := 0
var _clock := 0.0
var _last_sim_time := -1.0
var _since_step := 0.0 # seconds of frames since the sim last stepped
var _step_dt := 0.0333 # sim seconds between the last two steps
var _tables: Dictionary # GameData.ANIM packed for the shader (anim_tables)
var _cheers := { } # arm kind to the clip texture whose idle rows cheer (cheer_texture)
var _cheer_side := -1
var _gone: Array[int] = [] # scratch list, reused


func setup(side_colours: Array[Color]) -> void:
	_colours = side_colours
	_materials.clear()
	for g: Group in _groups.values():
		g.node.material_override.set_shader_parameter("side_color", _colour_of(g.side))
	for s: Slot in _slots.values(): # a second setup recolours what is already drawn
		if s.node != null:
			s.node.material_override = _material_of(s.side, s.tint)


## Places every living unit (and every unit whose death animation is still running) between its previous and its
## current sim step by blend (0 to 1). Call every frame. dt is the frame time in seconds and drives every animation;
## sim_time is the sim's current time: a different value than in the last call means a new sim step. O(units), reuses nodes.
func sync(units: Array[SimUnit], blend: float, dt: float, sim_time: float) -> void:
	var new_step := sim_time != _last_sim_time
	if new_step:
		_step_dt = sim_time - _last_sim_time if _last_sim_time >= 0.0 else 0.0
		_since_step = 0.0
	else:
		_since_step += dt
	_last_sim_time = sim_time
	_clock += dt
	_stamp += 1
	var drawn := 0
	struck.clear()
	for g: Group in _groups.values():
		g.n = 0
	for u in units:
		if u.fled: # ran off the field: gone at once, no fall
			if _slots.has(u.id):
				_release(u.id)
			continue
		var s: Slot = _slots.get(u.id)
		if s == null:
			if u.dead or u.structure: # the gate is drawn by the city, not here
				continue
			s = _new_slot(u)
			if s == null:
				continue
		elif not u.dead and new_step:
			s.prev_pos = s.cur_pos
			s.prev_yaw = s.cur_yaw
			s.cur_pos = u.pos
			s.cur_yaw = atan2(u.facing.x, u.facing.y)
			s.speed = s.prev_pos.distance_to(s.cur_pos) / _step_dt if _step_dt > 0.0 else 0.0
			if s.aim != "":
				_aim(s, u)
			s.on_wall = u.on_wall
			s.climb_y = GameData.WALL_HEIGHT * (1.0 - u.climb / GameData.CLIMB_TIME) if u.climb > 0.0 else -1.0
			if u.stair > 0.0 and u.ride_to != Vector2.INF: # a ride on the stairs: carried from the one end to the other
				var k := 1.0 - u.stair / GameData.STAIR_TIME
				s.cur_pos = u.pos.lerp(u.ride_to, k)
				s.climb_y = lerpf(_height(u.pos, u.on_wall), _height(u.ride_to, not u.on_wall), k)
		s.seen = _stamp
		if s.side_arm and ((u.brawl and u.ranged) or not u.bow.is_empty()):
			s.close = _clock + 0.5
		if u.dead and s.dying < 0.0 and not held.has(u.id): # held: a missile in flight still kills it (BattleView)
			_start_dying(s)
		if _pose(s, u.id, blend, dt):
			drawn += 1
	for g: Group in _groups.values():
		_flush(g)
	if drawn != _slots.size(): # some slot's unit left the list
		for id: int in _slots:
			if _slots[id].seen != _stamp:
				_gone.append(id)
		for id in _gone:
			_release(id)
		_gone.clear()
	if not _rings.is_empty(): # rings of units no longer selected or alive go
		for id: int in _rings:
			var s: Slot = _slots.get(id)
			if s == null or s.dying >= 0.0 or not _selected.has(id):
				_gone.append(id)
		for id in _gone:
			_rings[id].visible = false
			_ring_pool.append(_rings[id]) # selection toggling reuses rings (OPT-25)
			_rings.erase(id)
		_gone.clear()
	for id: int in _selected: # rings of selected living units appear and follow
		var s: Slot = _slots.get(id)
		if s == null or s.dying >= 0.0:
			continue
		if not _rings.has(id):
			var ring: MeshInstance3D
			if _ring_pool.is_empty():
				ring = MeshInstance3D.new()
				ring.mesh = _get_ring_mesh()
				ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(ring)
			else:
				ring = _ring_pool.pop_back()
				ring.visible = true
			ring.scale = Vector3(s.radius * 1.4, 1.0, s.radius * 1.4)
			_rings[id] = ring
		var at: Vector3 = s.pos
		_rings[id].position = Vector3(at.x, at.y + 0.03, at.z)


## Reacts to sim events: hit makes the attacker lunge and the target flash, death starts the fall.
## An event for an id that has no slot yet (not synced so far) is ignored.
func play(event: Dictionary) -> void:
	match event.get("kind"):
		"hit":
			var a: Slot = _slots.get(event.attacker)
			var t: Slot = _slots.get(event.target)
			if t != null:
				t.flash = FLASH_TIME
				if (t.once.is_empty() or GameData.ANIM[t.once].get("rest", false)) and t.dying < 0.0: # not in the middle of its own blow
					_play_once(
						t,
						GameData.clip_for(
							t.rig,
							"block" if t.shield and t.rig == "man" else "flinch",
						),
					)
			if a != null and a.dying < 0.0 and a.side != _cheer_side:
				a.foe = event.target
				if a.side_arm:
					a.armed = not event.get("ranged", false) # too late for the change of weapons: it is in hand
					a.close = _clock + CLOSE_TIME if a.armed else -1.0
				_play_once(a, _blow_of(a, event.get("ranged", false)))
			if a != null and t != null and not event.get("ranged", false): # an archer shooting does not lunge
				a.lunge = LUNGE_TIME
				a.lunge_dir = (t.cur_pos - a.cur_pos).normalized()
		"volley", "misfire": # the pan flashes or not, he has to load again
			var v: Slot = _slots.get(event.attacker)
			if v != null and v.dying < 0.0 and v.side != _cheer_side:
				_play_once(v, _blow_of(v, true))
		"spell":
			var c: Slot = _slots.get(event.get("caster", -1))
			if c != null and c.dying < 0.0:
				_play_once(c, GameData.clip_for(c.rig, "cast"))
		"gate_hit": # the ram's swing (a `hit` may come with it: a ram already swinging is left)
			var r: Slot = _slots.get(event.get("attacker", -1))
			if r != null and r.once.is_empty() and r.dying < 0.0:
				_play_once(r, _blow_of(r, false))
		"death":
			var s: Slot = _slots.get(event.id)
			if s != null and s.dying < 0.0:
				_start_dying(s)


## A shooter about to shoot draws his bow (the sim shoots when `cooldown` is over and his target is in reach): the aim clip
## starts so that it ends with the shot, and is dropped when no shot came of it.
func _aim(s: Slot, u: SimUnit) -> void:
	var a: Dictionary = GameData.ANIM[s.aim]
	var due: bool = (
		u.target != null and not u.target.dead and not u.routed and not u.dead and not s.armed
		and u.ammo != 0 and u.cooldown < a.length and u.cooldown > -AIM_WAIT
		and u.climb <= 0.0 and u.stair <= 0.0 and not u.brawl
		and u.pos.distance_to(u.target.pos) <= u.reach + u.target.radius and u.pos.distance_to(
			u.target.pos
		)
		> u.min_reach + u.target.radius
	)
	if s.once == s.aim:
		if not due: # over a clip's length again: he has shot (its event may be of a step that was not drawn)
			s.once = GameData.clip_for(s.rig, s.attack) if u.cooldown > a.length else ""
			s.once_t = 0.0
	elif due and u.cooldown > 0.0 and (s.once.is_empty() or GameData.ANIM[s.once].get("rest", false)):
		s.once = s.aim
		s.once_t = a.length - u.cooldown


## Starts a one-shot clip on a slot ("" = the rig has none: nothing plays).
func _play_once(s: Slot, clip: String) -> void:
	if clip == "":
		return
	var alts: Array = GameData.ANIM[clip].get("alts", [])
	s.blows += 1
	var pick := (s.blows + int(s.phase * 100.0)) % (alts.size() + 1) # each man goes round the ways to do it, from his own start
	s.once = clip if pick == 0 else alts[pick - 1]
	s.once_t = 0.0


## The clip of a blow, in the slot's rig: a shooter's own for a shot, strike for a blow in melee (an archer out of arrows), an
## engine's own (fire, ram) whatever it hits. "" when the rig has none.
func _blow_of(a: Slot, ranged: bool) -> String:
	var base := a.attack if (
		ranged or a.attack in ["strike", "thrust", "chop", "cleave", "lash", "ram", "fire"]
	) else "strike"
	var c := GameData.clip_for(a.rig, base)
	return c if c != "" else GameData.clip_for(a.rig, "strike")


## The ANIM id a slot draws now (0 = none: a rig with no clips, a corpse): a climber climbs, a one-shot plays out, else
## the motion decides (GameData.GAITS: idle, walk, run, or a mount's gaits). View only; the sim already did everything.
func clip_of(s: Slot) -> int:
	if not GameData.GAITS.has(s.rig):
		return 0
	if s.dying >= 0.0:
		return GameData.ANIM[s.once].id if GameData.ANIM.has(s.once) and GameData.ANIM[s.once].get(
				"hold",
				false,
			) else 0
	if s.climb_y >= 0.0:
		return GameData.ANIM.climb.id
	if not s.once.is_empty():
		return GameData.ANIM[s.once].id
	return _gait_of(s)


## The clip of the way it moves now.
func _gait_of(s: Slot) -> int:
	var v := 0.0 if _since_step > STALL else s.speed / s.base_speed
	var gait := ""
	for g: Array in GameData.GAITS[s.rig]: # slowest first: the last one reached plays
		if v >= g[0]:
			gait = g[1]
	return GameData.ANIM[gait].id


## Lights up the men of band `key` (a BattleSim.band_key, -1 for none): red for a foe of side `human`, gold for his own.
func set_pointed(key: int, human: int) -> void:
	_pointed = key
	if human != _human:
		_human = human
		for g: Group in _groups.values():
			g.node.material_override.set_shader_parameter("point_color", _point_colour(g.side))


func _point_colour(side: int) -> Color:
	return POINT_OWN if side == _human else POINT_FOE


## Side `side` has won: its living men throw up their arms until the renderer goes (note 31). View only. All 63 clip ids of the men's page
## are taken, so the winners' looks get a clip texture of their own in which the idle rows are GameData.CHEER.
func cheer(side: int) -> void:
	_cheer_side = side
	for g: Group in _groups.values():
		_dress(g)
	for s: Slot in _slots.values():
		if s.side == side and s.dying < 0.0:
			s.once = ""
			s.aim = ""
			s.armed = false
			s.close = -1.0
			s.lunge = 0.0


func cheering() -> int:
	return _cheer_side


func _dress(g: Group) -> void:
	if g.side == _cheer_side:
		g.node.material_override.set_shader_parameter("clip_tex", cheer_texture(g.arm))


## The clip texture of a winner whose weapon is held by the ARMS block `arm` ("" for a plain arm).
func cheer_texture(arm: String) -> Texture2D:
	if not _cheers.has(arm):
		var over := { }
		for name: String in GameData.CHEER:
			var a: Dictionary = GameData.CHEER[name].duplicate(true)
			a.merge({ id = GameData.ANIM[name].id, rig = GameData.ANIM[name].rig, loop = true, swings = { } })
			if arm == "":
				a.keys.erase("hand_r")
				a.keys.erase("pole")
			else:
				a.arm = arm
				if not GameData.ARMS[arm].has("shaft"):
					a.keys.erase("arm_r") # the hand's path bends the elbow arm: a swing on top would turn it twice
			over[name] = a
		_cheers[arm] = _pack(over).texture
	return _cheers[arm]


func set_selected(ids: Array[int]) -> void:
	_selected.clear()
	for id in ids:
		_selected[id] = true


## Test hook: how many looks (model variants) a troop key has.
func variant_count(key: String) -> int:
	return _meshes_of(key).size()


## Test hook, approach B only: number of unit nodes currently drawn (visible).
func visible_count() -> int:
	var n := 0
	for s: Slot in _slots.values():
		if s.group != null or s.node.visible:
			n += 1
	return n


## Test hook, approach B only: the node drawing a unit, or null.
func node_of(id: int) -> Node3D:
	var s: Slot = _slots.get(id)
	return s.node if s != null else null # null in multimesh mode


## Test hook: where a unit is drawn (node or MultiMesh), Vector3.INF when it is not.
func drawn_at(id: int) -> Vector3:
	var s: Slot = _slots.get(id)
	return s.pos if s != null else Vector3.INF


## Test hook, approach B only: the selection ring of a unit, or null.
func ring_of(id: int) -> Node3D:
	return _rings.get(id)


## The corpse stays where it fell: without this the blend would carry it back to the previous step's place.
func _start_dying(s: Slot) -> void:
	s.dying = 0.0
	s.once = ""
	_play_once(s, GameData.clip_for(s.rig, "die"))
	s.prev_pos = s.cur_pos
	s.prev_yaw = s.cur_yaw


## Positions and poses one slot; returns false when its death animation ended and the slot was released.
func _pose(s: Slot, id: int, blend: float, dt: float) -> bool:
	var p := s.prev_pos.lerp(s.cur_pos, blend)
	var yaw := lerp_angle(s.prev_yaw, s.cur_yaw, blend)
	var y: float = s.climb_y
	if y < 0.0:
		y = _height(p, s.on_wall)
		if not is_nan(s.y): # a step in the geometry (the gatehouse, a tower) is a quick climb, never a pop
			y = move_toward(s.y, y, GameData.HEIGHT_EASE * dt)
	s.y = y
	var sway := 0.0
	var tip := 0.0
	if s.flash > 0.0:
		var first := not s.flash_on
		s.flash = maxf(s.flash - dt, 0.0)
		s.flash_on = s.flash > 0.0 or first
		if s.node != null:
			s.node.material_overlay = _flash_overlay() if s.flash_on else null
	elif s.flash_on:
		s.flash_on = false
		if s.node != null:
			s.node.material_overlay = null
	if s.dying >= 0.0:
		s.dying += dt
		if s.dying >= DEATH_TIME:
			_release(id)
			return false
		var k := s.dying / DEATH_TIME
		tip = smoothstep(0.0, DEATH_TIP, k) * (PI / 2.0)
		y -= DEATH_SINK * smoothstep(DEATH_TIP, 1.0, k)
		if s.group != null:
			_advance(s, dt)
	else:
		if s.group != null and GameData.GAITS.has(s.rig): # the clips replace bob, sway and lunge
			_advance(s, dt)
		else:
			if s.cur_pos.distance_to(s.prev_pos) > MOVE_EPS:
				y += absf(sin(_clock * BOB_RATE + s.phase)) * BOB_HEIGHT
			else:
				sway = sin(_clock * SWAY_RATE + s.phase) * SWAY_ANGLE
			if s.lunge > 0.0:
				s.lunge = maxf(s.lunge - dt, 0.0)
				p += s.lunge_dir * (sin(PI * (1.0 - s.lunge / LUNGE_TIME)) * LUNGE_DIST)
	var b := Basis(Vector3.UP, yaw)
	if tip != 0.0:
		b *= Basis(Vector3.RIGHT.rotated(Vector3.UP, _fall_of(s)), -tip)
	if sway != 0.0:
		b *= Basis(Vector3.FORWARD, sway)
	if s.scale != 1.0:
		b = b.scaled_local(Vector3.ONE * s.scale)
	s.pos = Vector3(p.x, y, p.y)
	if s.group != null:
		_write(s, b)
	else:
		s.node.transform = Transform3D(b, s.pos)
	return true


## Which way a dead man falls, in radians from straight back: men any way, a mount or beast on its side, an engine back.
func _fall_of(s: Slot) -> float:
	match s.rig:
		"man", "giant":
			return s.phase * 0.5 - PI * 0.5 if int(s.phase * 100.0) % 4 != 0 else s.phase # most on the back half, some on the face
		"rider", "beast":
			return PI * 0.5 if s.phase > PI else -PI * 0.5
	return 0.0


## Moves a man's clip on by dt: a one-shot ends after its length, a new clip starts at 0, a walk or run keeps pace with the
## ground it covers (ANIM stride), the others run in real time.
func _advance(s: Slot, dt: float) -> void:
	if s.side_arm and s.dying < 0.0:
		_arm(s)
	if not s.once.is_empty():
		var o: Dictionary = GameData.ANIM[s.once]
		if o.has("land"):
			var at: float = maxf(o.land * o.length - SOUND_LEAD, 0.0)
			if s.once_t <= at and s.once_t + dt > at:
				struck.append({ by = s.id, on = s.foe })
		s.once_t += dt
		if o.get("rest", false) and s.speed > 0.05 * s.base_speed and _since_step <= STALL:
			s.once = "" # a stance is for standing
		elif s.once_t >= o.length and not o.get("hold", false):
			s.once = GameData.ANIM[s.once].get("then", "") # the arm winds back after the shot
			s.once_t = 0.0
	if s.rig == "engine" and _since_step <= STALL: # wheels roll with the ground covered, and only then
		s.roll = fposmod(s.roll + s.speed * dt / GameData.WHEEL_CIRCUMFERENCE, 1.0)
	var c := clip_of(s)
	s.fade = maxf(s.fade - dt / FADE_TIME, 0.0)
	if c != s.clip:
		s.last_clip = s.clip
		s.last_u = minf(_u_of(s), 31.0 / 32.0)
		s.fade = 1.0 if (
			s.clip > 0
			and not (s.aim != "" and s.clip == GameData.ANIM[s.aim].id
			and s.once == GameData.clip_for(s.rig, s.attack))
		) else 0.0 # a shot goes on from the drawn bow
		s.clip = c
		s.clip_t = 0.0
	s.under = 0
	if (
		not s.once.is_empty() and s.dying < 0.0
		and s.speed > 0.05 * s.base_speed and _since_step <= STALL
	):
		s.under = _gait_of(s) # it strikes on the move: the legs go on
		var g: Dictionary = _tables.clips[s.under]
		if g.get("stride", 0.0) > 0.0:
			s.under_u = fposmod(s.under_u + dt * minf(s.speed / g.stride, MAX_RATE / g.length), 1.0)
	var a: Dictionary = _tables.clips[c] if c > 0 else { }
	if a.is_empty():
		return
	if not a.loop:
		s.clip_t = s.once_t
	elif a.get("stride", 0.0) > 0.0:
		s.clip_t = fposmod(
			s.clip_t + dt * minf(s.speed / a.stride, MAX_RATE / a.length) * a.length,
			a.length,
		)
	else:
		s.clip_t = fposmod(s.clip_t + dt, a.length)


## A shooter changes weapons: the switch clip starts when he comes to close quarters or leaves them, and half way through it,
## the hand at the belt, the other pair of arms is drawn.
func _arm(s: Slot) -> void:
	var want := s.close > _clock
	if s.armed == want:
		return
	var clip := GameData.clip_for(s.rig, "switch")
	if s.once == clip:
		if s.once_t >= 0.5 * GameData.ANIM[clip].length:
			s.armed = want
	elif s.once.is_empty() or GameData.ANIM[s.once].get("rest", false):
		_play_once(s, clip)


## How far along its clip a slot is, 0 to 1.
func _u_of(s: Slot) -> float:
	if s.clip == 0:
		return 0.0
	var a: Dictionary = _tables.clips[s.clip]
	var u: float = (s.clip_t + _clip_offset(s)) / a.length
	return fposmod(u, 1.0) if a.loop else clampf(u, 0.0, 1.0)


## The clip number for the shader: the clip, and the time of the one that fades out or moves the legs (unit_anim.gdshaderinc).
func _clip_code(s: Slot) -> int:
	return s.clip % GameData.CLIP_PAGE + 64 * (int((s.under_u if s.under > 0 else s.last_u) * 32.0) % 32)


## The other clip and its share: 15 = it is a gait that moves the legs, 1 to 14 = it fades out.
func _blend_code(s: Slot) -> int:
	if s.clip > 0 and s.under > 0:
		return s.under % GameData.CLIP_PAGE + 64 * 15
	return s.last_clip % GameData.CLIP_PAGE + 64 * ceili(s.fade * 14.0) if s.clip > 0 and s.last_clip > 0 else 0


## Shows every drawn unit at its sim position at once, without the slide from the previous step: for units the sim
## moved between steps (deployment places them before the first step).
func snap(units: Array[SimUnit]) -> void:
	for u in units:
		var s: Slot = _slots.get(u.id)
		if s != null and not u.dead:
			s.cur_pos = u.pos
			s.prev_pos = u.pos
			s.cur_yaw = atan2(u.facing.x, u.facing.y)
			s.prev_yaw = s.cur_yaw
			s.on_wall = u.on_wall
			s.y = NAN # placed, not walked: no ease from where it was


## The height at sim point `p` of a unit on the wall-top (`up`) or on the ground.
func _height(p: Vector2, up: bool) -> float:
	return top_height.call(p) if up else ground_height.call(p)


## Null when the unit's model is missing (reported once, the unit is not drawn).
func _new_slot(u: SimUnit) -> Slot:
	var meshes := _meshes_of(u.key)
	if meshes.is_empty():
		return null
	var s := Slot.new()
	s.id = u.id
	s.side_arm = GameData.UNITS[u.key].get("side_arm", false)
	s.side = u.side
	s.band = BattleSim.band_key(u) if u.band != -1 else -2
	s.prev_pos = u.pos
	s.cur_pos = u.pos
	s.on_wall = u.on_wall
	s.prev_yaw = atan2(u.facing.x, u.facing.y)
	s.cur_yaw = s.prev_yaw
	if u.cls == "hero":
		s.scale = HERO_SCALE
	else:
		s.scale = 1.0 + (_noise(u.id, 1) * 2.0 - 1.0) * SIZE_JITTER
		s.tint = mini(int(_noise(u.id, 2) * TINTS), TINTS - 1)
	s.phase = fmod(u.id * 0.7, TAU)
	s.rig = GameData.rig_of(u.key)
	s.attack = GameData.attack_clip_of(u.key)
	var shot := GameData.clip_for(s.rig, s.attack)
	s.aim = GameData.ANIM[shot].get("aim", "") if u.ranged and shot != "" else ""
	s.shield = GameData.UNITS[u.key].get("shield", false)
	s.blows = 0
	s.fade = 0.0
	s.under = 0
	s.base_speed = maxf(u.speed, 0.1)
	s.radius = u.radius
	if multimesh:
		s.group = _group_of(u.key, u.side, u.id % meshes.size(), meshes[u.id % meshes.size()])
		var blow := GameData.clip_for(s.rig, s.attack)
		s.group.arm = GameData.ANIM[blow].get("arm", "") if blow != "" else ""
		_dress(s.group)
		_slots[u.id] = s
		return s
	var n: MeshInstance3D = _free.pop_back() if not _free.is_empty() else MeshInstance3D.new()
	n.mesh = meshes[u.id % meshes.size()]
	n.material_override = _material_of(u.side, s.tint)
	n.material_overlay = null
	n.visible = true
	if n.get_parent() == null:
		add_child(n)
	s.node = n
	_slots[u.id] = s
	return s


func _release(id: int) -> void:
	var s: Slot = _slots[id]
	if s.node != null:
		s.node.visible = false
		_free.append(s.node)
	_slots.erase(id)


func _exit_tree() -> void:
	for g: Group in _groups.values(): # no MultiMesh outlives the node (they leaked at exit)
		g.node.multimesh = null
		g.mm.mesh = null
	_groups.clear()
	_slots.clear()


func _group_of(key: String, side: int, look: int, mesh: Mesh) -> Group:
	var gk := "%s#%d#%d" % [key, look, side]
	var g: Group = _groups.get(gk)
	if g == null:
		g = Group.new()
		g.mm = MultiMesh.new()
		g.mm.transform_format = MultiMesh.TRANSFORM_3D
		g.mm.use_colors = true
		g.mm.use_custom_data = true
		g.mm.mesh = mesh
		g.mm.custom_aabb = AABB(Vector3(-600, -10, -600), Vector3(1200, 60, 1200)) # units spread over the arena: never culled by the origin
		g.node = MultiMeshInstance3D.new()
		g.node.multimesh = g.mm
		if _mm_shader == null:
			_mm_shader = load("res://view/team_colour_mm.gdshader")
		var m := ShaderMaterial.new()
		m.shader = _mm_shader
		m.set_shader_parameter("clip_tex", anim_tables().texture)
		m.set_shader_parameter("clip_page", GameData.clip_page(GameData.rig_of(key)))
		m.set_shader_parameter("side_color", _colour_of(side))
		m.set_shader_parameter("tint_jitter", TINT_JITTER)
		m.set_shader_parameter("point_color", _point_colour(side))
		g.side = side
		g.node.material_override = m
		add_child(g.node)
		_groups[gk] = g
	return g


func _colour_of(side: int) -> Color:
	return _colours[side] if side < _colours.size() else FALLBACK_COLOUR


## Appends the pose of `s` (basis `b`, position s.pos) to its group's buffer.
func _write(s: Slot, b: Basis) -> void:
	var g := s.group
	var at := g.n * MM_STRIDE
	if at + MM_STRIDE > g.buf.size():
		g.buf.resize(maxi(g.buf.size() * 2, 64 * MM_STRIDE))
	var buf := g.buf
	buf[at] = b.x.x
	buf[at + 1] = b.y.x
	buf[at + 2] = b.z.x
	buf[at + 3] = s.pos.x
	buf[at + 4] = b.x.y
	buf[at + 5] = b.y.y
	buf[at + 6] = b.z.y
	buf[at + 7] = s.pos.y
	buf[at + 8] = b.x.z
	buf[at + 9] = b.y.z
	buf[at + 10] = b.z.z
	buf[at + 11] = s.pos.z
	buf[at + 12] = 1.0
	buf[at + 13] = 1.0
	buf[at + 14] = 1.0
	buf[at + 15] = 1.0
	buf[at + 16] = _blend_code(s) + (POINTED if s.band == _pointed else 0)
	buf[at + 17] = s.tint + (8 if s.flash_on else 0) + 16 * (int(s.roll * ROLL_STEPS) % ROLL_STEPS)
	buf[at + 18] = -_clip_code(s) if s.armed else _clip_code(s)
	buf[at + 19] = s.clip_t + _clip_offset(s)
	g.buf = buf
	g.n += 1


## Where in its loop a man's clip starts: his own random share of the clip's length, so a band is never in step.
func _clip_offset(s: Slot) -> float:
	if s.clip == 0 or not _tables.clips[s.clip].loop:
		return 0.0
	return s.phase / TAU * _tables.clips[s.clip].length


const CLIP_ROWS := 25 # and CLIP_FRAMES: as in unit_anim.gdshaderinc
const CLIP_FRAMES := 32
const HIPS := { man = 0.85, rider = 1.5, mount = 1.5, beast = 9.0, giant = 1.5, engine = 9.0 } # metres: a trunk twists and bows above them


## GameData.ANIM for the shader: `texture` (see unit_anim.gdshaderinc: CLIP_ROWS rows per clip id, sampled poses) and
## `clips[id]` = the clip's block (id 0 is empty), for the renderer's own timing. Built once.
func anim_tables() -> Dictionary:
	if _tables.is_empty():
		_tables = _pack({ })
	return _tables


## GameData.ANIM packed, with the blocks of `over` (by clip name) in place of its own.
static func _pack(over: Dictionary) -> Dictionary:
	var img := Image.create_empty(
		CLIP_FRAMES + 1,
		GameData.ANIM_MAX_CLIPS * CLIP_ROWS,
		false,
		Image.FORMAT_RGBAF,
	)
	var clips: Array[Dictionary] = []
	clips.resize(GameData.ANIM_MAX_CLIPS)
	for name: String in GameData.ANIM:
		var a: Dictionary = over.get(name, GameData.ANIM[name])
		clips[a.id] = a
		var row: int = a.id * CLIP_ROWS
		for x in CLIP_FRAMES + 1:
			var led: bool = a.has("arm") and GameData.ARMS[a.arm].has("shaft")
			img.set_pixel(
				x,
				row,
				Color(
					a.length,
					1.0 if a.loop else 0.0,
					HIPS[a.rig],
					GameData.ARMS[a.arm].hand.y if led else 0.0,
				),
			)
			for part: String in GameData.PARTS:
				if part != "body":
					img.set_pixel(
						x,
						row + GameData.PARTS[part],
						pose_at(a, part, x / float(CLIP_FRAMES)),
					)
			img.set_pixel(x, row + CLIP_ROWS - 1, pose_at(a, "body", x / float(CLIP_FRAMES)))
	return { texture = ImageTexture.create_from_image(img), clips = clips }


## The pose of `part` at u = 0 to 1 along clip block `a`: its swing plus its keys. (pitch, sweep, slide, bend), for "body"
## (lean, twist, bow, rise), for "string" and "load" (up, across, forward, gone), for "weapon" (pitch, sweep), for the halves of the arms, "pole" and "ball" a quaternion.
static func pose_at(a: Dictionary, part: String, u: float) -> Color:
	if part == "spare" or part == "spare_at":
		return _spare(a, part, u)
	var out := Color(0, 0, 0, 0)
	if part == "body":
		out.r = a.get("lean", 0.0) * (1.0 if a.loop else sin(PI * u))
		if a.has("bob"):
			out.a = a.bob[0] * (0.5 + 0.5 * sin(TAU * (u * a.bob[1] + a.bob[2])))
	elif a.swings.has(part):
		var w: Array = a.swings[part]
		var sw := sin(TAU * (u * (w[2] if w.size() > 2 else 1.0) + w[1]))
		out.r = w[0] * sw
		out.b = (w[3] if w.size() > 3 else 0.0) * sw
	if (
		a.has("arm") and GameData.ARMS[a.arm].has("shaft")
		and part in ["hand_r", "fore_r", "upper_r", "pole", "fore_l", "upper_l", "ball"]
	):
		return _wielded(a, part, u)
	if part in ["pole", "fore_l", "upper_l", "ball"]:
		return Color(0, 0, 0, 1)
	if part == "fore_r" or part == "upper_r":
		var turn := Quaternion.IDENTITY
		if a.has("arm"):
			var arm: Dictionary = GameData.ARMS[a.arm]
			var off := pose_at(a, "hand_r", u)
			var to: Vector3 = arm.hand + Vector3(off.g, off.r, off.b)
			turn = _bent(arm, arm.hand, to, part == "upper_r")
		return Color(turn.x, turn.y, turn.z, turn.w)
	if part == "weapon" and a.has("whirl"): # full turns before the pose its keys give, faster and faster
		out.g = -360.0 * a.whirl * (1.0 - pow(u, 1.6))
	var off := _keyed(a, part, u)
	return Color(out.r + off.x, out.g + off.y, out.b + off.z, out.a + off.w)


## What the keys of `part` give at u, eased from key to key.
static func _keyed(a: Dictionary, part: String, u: float) -> Vector4:
	var out := Vector4.ZERO
	var keys: Array = a.get("keys", { }).get(part, [])
	if keys.is_empty():
		return out
	var from: Array = [0.0]
	var to: Array = [1.0]
	for k: Array in keys:
		if k[0] <= u:
			from = k
		else:
			to = k
			break
	var e := 0.0 if to[0] <= from[0] else smoothstep(from[0], to[0], u)
	for i in 4:
		out[i] += lerpf(
			from[i + 1] if from.size() > i + 1 else 0.0,
			to[i + 1] if to.size() > i + 1 else 0.0,
			e,
		)
	return out


## A weapon that leads its arms (an ARMS block with a `shaft`): where the fist, the shaft and the left hand are at u.
## { fist, turn (the shaft's basis), left }: the right hand goes where `hand_r` puts it, as far as the arm reaches, the shaft points where
## `pole` turns it, the left hand holds it `apart` from the right one (`grip_l` slides it along).
static func wield(a: Dictionary, u: float) -> Dictionary:
	var arm: Dictionary = GameData.ARMS[a.arm]
	var to := _keyed(a, "hand_r", u)
	var pole := _keyed(a, "pole", u)
	var fist: Vector3 = _elbow(arm, arm.hand + Vector3(to.y, to.x, to.z))[1]
	var turn := _pointing(arm.shaft.x + pole.x, arm.shaft.y + pole.y, pole.z)
	var along: float = arm.get("apart", 0.0) + _keyed(a, "grip_l", u).x
	if arm.has("left"): # it slides back along the shaft to where the left arm reaches
		var from: Vector3 = fist - arm.left.shoulder
		var near := -from.dot(turn.z)
		var reach: float = arm.left.upper + arm.left.fore - 0.005
		var span := sqrt(maxf(0.0, reach * reach - from.length_squared() + near * near))
		along = clampf(along, near - span, near + span)
	var left := fist + turn.z * along
	var free := _keyed(a, "hand_l", u) # the left hand off the weapon, at a place of its own
	if free.w > 0.0:
		left = _elbow(arm.left, left.lerp(arm.left.shoulder + Vector3(free.y, free.x, free.z) / free.w, free.w))[1]
	return { fist = fist, turn = turn, left = left }


## The arrow or bolt a hand fetches: how it lies in the fist and how far that is from its place at rest (`spare` keys: [u, degrees up from
## level, to the left], seen from the first to the last of them). A led weapon leaves it to the left hand.
static func _spare(a: Dictionary, part: String, u: float) -> Color:
	var keys: Array = a.get("keys", {}).get("spare", [])
	var on: bool = not keys.is_empty() and u >= keys[0][0] and u <= keys[-1][0]
	if part == "spare":
		var k := _keyed(a, "spare", u) if on else Vector4.ZERO
		var q := _pointing(k.x, k.y, 0).get_rotation_quaternion()
		return Color(q.x, q.y, q.z, q.w)
	if not on:
		return Color(0, 0, 0, 0)
	var arm: Dictionary = GameData.ARMS[a.arm]
	var d := Vector3.ZERO
	if arm.has("shaft"):
		d = wield(a, u).left - (arm.hand + _pointing(arm.shaft.x, arm.shaft.y, 0).z * arm.apart)
	else:
		var to := _keyed(a, "hand_r", u)
		d = _elbow(arm, arm.hand + Vector3(to.y, to.x, to.z))[1] - arm.hand
	return Color(d.y, d.x, d.z, 1)


## The axes of a shaft that points `up` degrees above level and `left` degrees off straight ahead, rolled about itself; it runs along z.
static func _pointing(up: float, left: float, roll: float) -> Basis:
	return Basis(Vector3.UP, deg_to_rad(left)) * Basis(Vector3.RIGHT, -deg_to_rad(up)) * Basis(
		Vector3.BACK,
		deg_to_rad(roll),
	)


static func _wielded(a: Dictionary, part: String, u: float) -> Color:
	var arm: Dictionary = GameData.ARMS[a.arm]
	var now := wield(a, u)
	if part == "hand_r":
		var d: Vector3 = now.fist - arm.hand
		return Color(d.y, d.x, d.z, 0)
	var rest := _pointing(arm.shaft.x, arm.shaft.y, 0)
	var q := Quaternion.IDENTITY
	if part == "pole":
		q = (now.turn * rest.inverse()).get_rotation_quaternion()
	elif part == "ball":
		var k := _keyed(a, "ball", u)
		q = Quaternion(Vector3.UP, deg_to_rad(k.y)) * Quaternion(Vector3.RIGHT, -deg_to_rad(k.x))
	elif part.ends_with("_r"):
		q = _bent(arm, arm.hand, now.fist, part == "upper_r")
	elif arm.has("left"):
		q = _bent(arm.left, arm.hand + rest.z * arm.apart, now.left, part == "upper_l")
	return Color(q.x, q.y, q.z, q.w)


## How far the upper arm (else the forearm) of `arm` turns when its hand goes from `rest` to `to`.
static func _bent(arm: Dictionary, rest: Vector3, to: Vector3, upper: bool) -> Quaternion:
	var from := _elbow(arm, rest)
	var now := _elbow(arm, to)
	return _turn(from[0] - arm.shoulder, now[0] - arm.shoulder) if upper else _turn(
		from[1] - from[0],
		now[1] - now[0],
	)


## Elbow and hand of `arm` (GameData.ARMS) reaching for `to`; an arm too short stretches towards it.
static func _elbow(arm: Dictionary, to: Vector3) -> Array[Vector3]:
	var d: Vector3 = to - arm.shoulder
	var dist := clampf(d.length(), 0.001, arm.upper + arm.fore - 0.001)
	d = d.normalized()
	var along: float = (arm.upper * arm.upper - arm.fore * arm.fore + dist * dist) / (2.0 * dist)
	var side: Vector3 = (arm.elbow - d * arm.elbow.dot(d)).normalized()
	return [
		arm.shoulder + d * along + side * sqrt(maxf(arm.upper * arm.upper - along * along, 0.0)),
		arm.shoulder + d * dist,
	]


static func _turn(from: Vector3, to: Vector3) -> Quaternion:
	return Quaternion(from.normalized(), to.normalized())


## Hands a group's buffer to the MultiMesh: room for every instance written, only those drawn.
func _flush(g: Group) -> void:
	var cap := g.buf.size() / MM_STRIDE
	if g.mm.instance_count != cap:
		g.mm.instance_count = cap
	g.mm.visible_instance_count = g.n
	if g.n > 0:
		g.mm.buffer = g.buf


func _flash_overlay() -> StandardMaterial3D:
	if _flash_material == null:
		_flash_material = StandardMaterial3D.new()
		_flash_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_flash_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_flash_material.albedo_color = Color(1.0, 1.0, 1.0, FLASH_ALPHA)
	return _flash_material


## Deterministic 0..1 noise from a unit id (same on every run); k picks which of the independent values.
func _noise(id: int, k: int) -> float:
	return float(hash(id * 7919 + k * 104729) & 0xFFFF) / 65535.0


func _material_of(side: int, tint := TINTS / 2) -> ShaderMaterial:
	var at := side * TINTS + tint
	while _materials.size() <= at:
		var i := _materials.size()
		if _shader == null:
			_shader = load("res://view/team_colour.gdshader")
		var m := ShaderMaterial.new()
		m.shader = _shader
		m.set_shader_parameter(
			"side_color",
			_colours[i / TINTS] if i / TINTS < _colours.size() else FALLBACK_COLOUR,
		)
		m.set_shader_parameter(
			"tint",
			1.0 + ((i % TINTS) / float(TINTS - 1) * 2.0 - 1.0) * TINT_JITTER,
		)
		_materials.append(m)
	return _materials[at]


func _meshes_of(key: String) -> Array[Mesh]:
	if _meshes.has(key):
		return _meshes[key]
	var out: Array[Mesh] = []
	var model := GameData.model_of(key) # a hero type may share another type's model until it has its own
	var i := 0
	while true:
		var path := "res://assets/models/%s%s_ss.glb" % [model, "" if i == 0 else "_v%d" % i]
		if not ResourceLoader.exists(path):
			break
		var mesh := _load_mesh(path)
		if mesh != null:
			out.append(mesh)
		i += 1
	if out.is_empty():
		push_error("UnitRenderer: no model mesh for unit key '%s'" % key)
	_meshes[key] = out
	return out


func _load_mesh(path: String) -> Mesh:
	var mesh: Mesh = null
	var root: Node = (load(path) as PackedScene).instantiate()
	var stack: Array[Node] = [root]
	while not stack.is_empty() and mesh == null:
		var c: Node = stack.pop_back()
		if c is MeshInstance3D:
			mesh = c.mesh
		stack.append_array(c.get_children())
	root.free()
	return mesh


func _get_ring_mesh() -> TorusMesh:
	if _ring_mesh == null:
		_ring_mesh = TorusMesh.new()
		_ring_mesh.inner_radius = 0.9
		_ring_mesh.outer_radius = 1.0
		_ring_mesh.rings = 24
		_ring_mesh.ring_segments = 4
		_ring_material = StandardMaterial3D.new()
		_ring_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_ring_material.albedo_color = RING_COLOUR
		_ring_mesh.material = _ring_material
	return _ring_mesh
