class_name UiSound
extends Node
## Interface sounds for the menu and campaign screens: a click on every Button pressed anywhere in the tree below
## `get_tree()`'s root, and a bell for a new turn. Two pooled players, nothing created while playing. A screen may also ask
## for a music track (`ensure(host, "menu_music")`): a looping player on the Music bus that carries on from where the last
## screen with the same track left it.

const MUSIC_DB := -10.0
static var _music_key := ""
static var _music_pos := 0.0
var _music: AudioStreamPlayer

var _click: AudioStreamPlayer
var _bell: AudioStreamPlayer


## The UiSound of a screen: made on first use as a child of `host` (the scene's root node, so it goes with the scene) and
## reused after. The main menu, the quick battle, the army builder, the new campaign, the campaign and the battle all call
## it from their _ready, so every button gets its click.
static func ensure(host: Node, music := "") -> UiSound:
	for c in host.get_children():
		if c is UiSound:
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


func _start_music(key: String) -> void:
	_music = _player(key, MUSIC_DB)
	_music.bus = "Music"
	if _music.stream is AudioStreamOggVorbis:
		_music.stream.loop = true
	_music.play(_music_pos if _music_key == key else 0.0)
	_music_key = key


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
