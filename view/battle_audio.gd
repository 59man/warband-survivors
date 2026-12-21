class_name BattleAudio
extends Node
## Battle sounds. Sim events become clips near the camera focus: melee clashes, arrows, gate hits and the gate
## break, plus a distant-battle loop that never drops below LOOP_FLOOR_DB while the battle runs (silent in deployment
## and pause) and swells with the hits per second heard, an order horn and the result
## stings. Players are pooled (MAX_VOICES one-shots, PRIORITY_VOICES for the crashes of a gate, tower or wall, one loop, one
## sting, the horn and a cue player); none is created while playing. Effects play on the SFX bus, the loop on Music.
## Sounds are not positional: a hit is heard or not by its distance to the camera focus (HEAR_RADIUS).

const MAX_VOICES := 8
const PRIORITY_VOICES := 2 # their own players: a melee clash can never cut a gate_break off
const HEAR_RADIUS := 60.0 # metres from the camera focus
const DIR := "res://assets/sounds/"
const CLASH := ["clash_1", "clash_2", "clash_3"]
const LOOP_FULL_HPS := 30.0 # hits per second heard at which the loop is at full volume
const LOOP_SILENT_DB := -60.0
const LOOP_FLOOR_DB := -26.0 # the quiet battle bed under everything while the battle runs
const LOOP_FULL_DB := -8.0
const LOOP_SMOOTH := 1.5 # seconds the heard hit rate is averaged over
const LOOP_FADE := 0.4 # seconds the bed takes to cover its whole range: no jump (a click) on pause or at the end
const HIT_DB := -6.0

var running := true # false in deployment and pause (set by Battle): the loop is silent
var _camera: CameraRig
var _voices: Array[AudioStreamPlayer] = []
var _next := 0
var _prio: Array[AudioStreamPlayer] = []
var _prio_next := 0
var _cue: AudioStreamPlayer # the run / halt / ability / split cues, apart from the horn
var _loop: AudioStreamPlayer
var _horn: AudioStreamPlayer
var _sting: AudioStreamPlayer
var _streams := { }
var _rate := 0.0 # smoothed heard hits per second
var _heard := 0 # hits heard since the last _process
var _rng := RandomNumberGenerator.new()


## Hits (and gate events) the person hears: within HEAR_RADIUS of `focus`, nearest first, at most MAX_VOICES.
## A gate_break (and a tower_break or wall_break, the same crash) is always heard and comes first, then at most one gate_hit (also always heard: the battering is
## the siege's sound). The distance of a hit is its target's.
static func pick(events: Array[Dictionary], sim: BattleSim, focus: Vector2) -> Array[Dictionary]:
	var breaks: Array[Dictionary] = []
	var has_gate_hit := false
	var heard: Array[Dictionary] = []
	var dist := { } # the event dictionary to its distance
	for e in events:
		match e.get("kind", ""):
			"gate_break", "tower_break", "wall_break":
				breaks.append(e)
			"gate_hit":
				if not has_gate_hit:
					has_gate_hit = true
					breaks.append(e)
			"hit":
				var at: Variant = e.get("pos", null)
				if at == null:
					var id: int = e.get("target", -1)
					if id < 0 or id >= sim.units.size():
						continue
					at = sim.units[id].pos
				var d: float = (at as Vector2).distance_to(focus)
				if d <= HEAR_RADIUS:
					dist[e] = d
					heard.append(e)
	heard.sort_custom(
		func(a: Dictionary, b: Dictionary) -> bool:
			return dist[a] < dist[b],
	)
	var out := breaks
	out.append_array(heard)
	out.resize(mini(out.size(), MAX_VOICES))
	return out


func setup(camera: CameraRig) -> void:
	_camera = camera
	_rng.seed = 1
	for i in MAX_VOICES:
		_voices.append(_player(HIT_DB))
	for i in PRIORITY_VOICES:
		_prio.append(_player(HIT_DB))
	_loop = _player(LOOP_SILENT_DB, "Music")
	_horn = _player(-6.0)
	_cue = _player(-8.0)
	_sting = _player(-4.0)
	_loop.stream = _stream("battle_loop")
	if _loop.stream is AudioStreamOggVorbis:
		_loop.stream.loop = true
	_horn.stream = _stream("order_horn")
	_loop.play()


## Plays what pick() chose; call after each sim step with `sim.events`.
func play_events(events: Array[Dictionary], sim: BattleSim) -> void:
	if _camera == null:
		return
	for e in events:
		if e.get("kind", "") == "hit" and _in_range(e, sim):
			_heard += 1
	for e in pick(events, sim, _camera.focus):
		var key := "gate_hit"
		match e.kind:
			"hit":
				key = "arrow" if e.get("ranged", false) else CLASH[_rng.randi() % CLASH.size()]
			"gate_break", "tower_break", "wall_break":
				key = "gate_break"
		_play(key, key == "gate_break")


## Stops every player and drops its stream, so no playback handle outlives the node (they leaked at exit).
func _exit_tree() -> void:
	for p in get_children():
		if p is AudioStreamPlayer:
			p.stop()
			p.stream = null
	_streams.clear()


## The order horn. `cue` says which order it was: "run", "halt", "ability" and "split" sound the horn on the cue player at another
## pitch (the files are the same; new sounds are a later pass), anything else the plain horn.
const CUE_PITCH := { run = 1.3, halt = 0.75, ability = 1.6, split = 1.15 }


func order_given(cue := "") -> void:
	if _horn == null:
		return
	if CUE_PITCH.has(cue):
		_cue.stream = _stream("order_horn")
		_cue.pitch_scale = CUE_PITCH[cue]
		_cue.play()
	else:
		_horn.play()


func victory() -> void:
	_sting_play("victory")


func defeat() -> void:
	_sting_play("defeat")


## Current volume of the battle loop in dB (tests, tuning).
func loop_volume_db() -> float:
	return _loop.volume_db


func _process(delta: float) -> void:
	tick(delta)


## Moves the loop volume toward the hits per second heard since the last tick.
func tick(delta: float) -> void:
	if _loop == null:
		return
	var k := 1.0 - exp(-delta / LOOP_SMOOTH)
	_rate = lerpf(_rate, _heard / maxf(delta, 0.001), k)
	_heard = 0
	var swell := clampf(_rate / LOOP_FULL_HPS, 0.0, 1.0)
	var target := lerpf(LOOP_FLOOR_DB, LOOP_FULL_DB, swell) if running else LOOP_SILENT_DB
	_loop.volume_db = move_toward(_loop.volume_db, target, (LOOP_FULL_DB - LOOP_SILENT_DB) / LOOP_FADE * delta)


func _in_range(e: Dictionary, sim: BattleSim) -> bool:
	var at: Variant = e.get("pos", null)
	if at == null:
		var id: int = e.get("target", -1)
		if id < 0 or id >= sim.units.size():
			return false
		at = sim.units[id].pos
	return (at as Vector2).distance_to(_camera.focus) <= HEAR_RADIUS


func _play(key: String, priority := false) -> void:
	var p: AudioStreamPlayer
	if priority:
		p = _prio[_prio_next]
		_prio_next = (_prio_next + 1) % _prio.size()
	else:
		p = _voices[_next]
		_next = (_next + 1) % _voices.size()
	p.stream = _stream(key)
	p.pitch_scale = _rng.randf_range(0.92, 1.08)
	p.play()


func _sting_play(key: String) -> void:
	_sting.stream = _stream(key)
	_sting.play()


func _stream(key: String) -> AudioStream:
	if not _streams.has(key):
		_streams[key] = load(DIR + key + ".ogg")
	return _streams[key]


func _player(db: float, bus := "SFX") -> AudioStreamPlayer:
	Settings.ensure_buses()
	var p := AudioStreamPlayer.new()
	p.volume_db = db
	p.bus = bus
	add_child(p)
	return p
