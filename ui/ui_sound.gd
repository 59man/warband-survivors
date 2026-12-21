class_name UiSound
extends Node
## Interface sounds for the menu and campaign screens: a click on every Button pressed anywhere in the tree below
## `get_tree()`'s root, and a bell for a new turn. Two pooled players, nothing created while playing.

var _click: AudioStreamPlayer
var _bell: AudioStreamPlayer


## The UiSound of a screen: made on first use as a child of `host` (the scene's root node, so it goes with the scene) and
## reused after. The main menu, the quick battle, the army builder, the new campaign, the campaign and the battle all call
## it from their _ready, so every button gets its click.
static func ensure(host: Node) -> UiSound:
	for c in host.get_children():
		if c is UiSound:
			return c
	var n := UiSound.new()
	host.add_child(n)
	return n


func _init() -> void:
	Settings.ensure_buses()
	_click = _player("ui_click", -8.0)
	_bell = _player("turn_bell", -6.0)


func _ready() -> void:
	get_tree().node_added.connect(_on_node_added)
	_hook(get_tree().root)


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
