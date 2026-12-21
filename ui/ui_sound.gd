class_name UiSound
extends Node
## Interface sounds for the menu and campaign screens: a click on every Button pressed anywhere in the tree below
## `get_tree()`'s root, and a bell for a new turn. Two pooled players, nothing created while playing.

static var _inst: UiSound

var _click: AudioStreamPlayer
var _bell: AudioStreamPlayer


## The one UiSound of the game, made on first use and kept on the tree's root across scenes: the main menu, the quick
## battle, the army builder, the campaign and the battle HUD all get their clicks from it.
static func ensure(tree: SceneTree) -> UiSound:
	if not is_instance_valid(_inst):
		_inst = UiSound.new()
		_inst.name = "UiSound"
		tree.root.add_child.call_deferred(_inst)
	return _inst


func _ready() -> void:
	Settings.ensure_buses()
	_click = _player("ui_click", -8.0)
	_bell = _player("turn_bell", -6.0)
	get_tree().node_added.connect(_on_node_added)
	_hook(get_tree().root)


func click() -> void:
	_click.play()


func bell() -> void:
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
