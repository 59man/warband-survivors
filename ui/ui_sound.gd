class_name UiSound
extends Node
## Interface sounds for the menu and campaign screens: a click on every Button pressed anywhere in the tree below
## `get_tree()`'s root, and a bell for a new turn. Two pooled players, nothing created while playing. A screen may also ask
## for music (`ensure(host, "menu_music")`): the tracks `menu_music.ogg`, `menu_music_2.ogg`, ... (tracks()) on the Music
## bus. One track loops; several play one after another in a shuffled order, never the same track twice in a row. A screen
## with the same music carries on with the track and the place the last one left.

const MUSIC_DB := -10.0
static var _music_key := "" # the track playing, e.g. "campaign_music_2"
static var _music_pos := 0.0
var _set := PackedStringArray() # the tracks of this screen's music
var _music: AudioStreamPlayer

var _click: AudioStreamPlayer
var _bell: AudioStreamPlayer


## The UiSound of a screen: made on first use as a child of `host` (the scene's root node, so it goes with the scene) and
## reused after. The main menu, the quick battle, the army builder, the new campaign, the campaign and the battle all call
## it from their _ready, so every button gets its click.
static func ensure(host: Node, music := "") -> UiSound:
	for c in host.get_children():
		if c is UiSound:
			if music != "":
				c._start_music(music)
			return c
	var n := UiSound.new()
	host.add_child(n)
	if music != "":
		n._start_music(music)
	return n


func _init() -> void:
	Settings.ensure_buses()
	_click = _player("ui_click", -8.0)
	_bell = _player("turn_bell", -6.0)


func _ready() -> void:
	get_tree().node_added.connect(_on_node_added)
	_hook(get_tree().root)


## The tracks of music `key`: `key`, then `key_2`, `key_3`, ... while the files exist.
static func tracks(key: String) -> PackedStringArray:
	var out := PackedStringArray()
	var n := 1
	while true:
		var k := key if n == 1 else "%s_%d" % [key, n]
		if not ResourceLoader.exists("res://assets/sounds/%s.ogg" % k):
			return out
		out.append(k)
		n += 1
	return out


## The music `key` of a faction kind: `key_kind` when it has tracks of its own, else `key` (the Humans' and everyone's).
static func faction_music(key: String, kind: String) -> String:
	var own := "%s_%s" % [key, kind]
	return own if not tracks(own).is_empty() else key


func _start_music(key: String) -> void:
	var wanted := tracks(key)
	if wanted.is_empty() or (_music != null and wanted == _set):
		return
	_set = wanted
	if _music != null:
		_music.queue_free()
	_music = _player(_set[0], MUSIC_DB)
	_music.bus = "Music"
	if _set.size() == 1:
		if _music.stream is AudioStreamOggVorbis:
			_music.stream.loop = true
	else:
		_music.finished.connect(_next_track)
	if _music_key in _set:
		_play(_music_key, _music_pos)
	else:
		_play(_set[randi() % _set.size()] if _set.size() > 1 else _set[0], 0.0)


func _play(track: String, from: float) -> void:
	if _music.stream == null or _music.stream.resource_path.get_file().get_basename() != track:
		_music.stream = load("res://assets/sounds/%s.ogg" % track)
	_music_key = track
	_music.play(from)


## The next track of a playlist: any other one of the set, picked at random.
func _next_track() -> void:
	var others := Array(_set).filter(func(k: String) -> bool: return k != _music_key)
	_play(others.pick_random() if not others.is_empty() else _music_key, 0.0)


func _exit_tree() -> void:
	if _music != null:
		_music_pos = _music.get_playback_position()
		_music.stop()
		_music.stream = null


func click() -> void:
	if is_inside_tree():
		_click.play()


func bell() -> void:
	if is_inside_tree(): # the first frame after ensure() it is not in yet
		_bell.play()


func _hook(n: Node) -> void:
	_on_node_added(n)
	for c in n.get_children():
		_hook(c)


func _on_node_added(n: Node) -> void:
	if n is Button and not n.pressed.is_connected(click):
		n.pressed.connect(click)


func _player(key: String, db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = load("res://assets/sounds/%s.ogg" % key)
	p.volume_db = db
	p.bus = "SFX"
	add_child(p)
	return p
