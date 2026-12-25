class_name WarBanner
extends Control
## A faction's standard from tools/blender/endings.py: the post, the long cloth in the faction's colour (torn for a
## defeat) that stirs, and the bar with the finial and the faction's sign. Its size is in pixels of the 2560 x 1440 picture it
## was drawn for; `at` is where it stands in that picture. A kind without pictures of its own uses the Lantern Holds'.

const ART := "res://assets/ui/endings/%s/"
const RIPPLE := "res://assets/ui/endings/ripple.gdshader"

var at := Rect2() # in picture pixels
var cloth: TextureRect


static func art_of(kind: String) -> String:
	return ART % (kind if ResourceLoader.exists(ART % kind + "victory.json") else "humans")


## What tools/blender/endings.py noted for the `look` ("victory" or "defeat") of a faction kind.
static func places(kind: String, look: String) -> Dictionary:
	return (load(art_of(kind) + look + ".json") as JSON).data


func _init(kind: String, colour: Color, torn := false, post := true) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var layers: Dictionary = places(kind, "victory").layers
	var names: Array[String] = ["cloth", "trim"]
	if torn:
		names[0] = "cloth_torn"
		layers = layers.merged(places(kind, "defeat").layers)
	if post:
		names.push_front("pole")
	for n in names:
		var r := MainMenu._rect(layers[n])
		at = r if at.size == Vector2.ZERO else at.merge(r)
	size = at.size
	for n in names:
		var r := MainMenu._rect(layers[n])
		var t := TextureRect.new()
		t.texture = load(art_of(kind) + n + ".webp")
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.position = r.position - at.position
		t.size = r.size
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(t)
		if n.begins_with("cloth"):
			cloth = t
			t.modulate = colour.lightened(0.12) # the pale cloth takes some of the colour away again
			t.material = ShaderMaterial.new()
			t.material.shader = load(RIPPLE)
