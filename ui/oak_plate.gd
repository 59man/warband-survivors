class_name OakPlate
extends StyleBox
## The oak board of every button: a nine-slice whose picture has its own pixel density, so it stays sharp on a large
## screen (a StyleBoxTexture draws one picture pixel for one unit). High buttons (cards) take the picture with three
## boards. The pictures come from tools/blender/menu.py.

const DENSITY := 2.5 # picture pixels for one unit
const EDGE := Vector2(50, 20) # the broken end and the iron strap; the worn upper and lower edge (picture pixels)
const TALL := 84.0 # from this height on: three boards
const NARROW := 96.0 # below this width the ends shrink, so that the straps leave room for the text

var low: Texture2D
var tall: Texture2D


static func make(state: String) -> OakPlate:
	var s := OakPlate.new()
	s.low = load("res://assets/ui/oak_%s.png" % state)
	s.tall = load("res://assets/ui/oak_tall_%s.png" % state)
	s.content_margin_left = 18
	s.content_margin_right = 18
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	return s


func _draw(item: RID, rect: Rect2) -> void:
	var tex := tall if rect.size.y > TALL else low
	var k := minf(1.0, rect.size.x / NARROW) / DENSITY
	RenderingServer.canvas_item_add_set_transform(item, Transform2D(0.0, Vector2(k, k), 0.0, rect.position))
	RenderingServer.canvas_item_add_nine_patch(
		item,
		Rect2(Vector2.ZERO, rect.size / k),
		Rect2(Vector2.ZERO, tex.get_size()),
		tex.get_rid(),
		EDGE,
		EDGE,
	)
	RenderingServer.canvas_item_add_set_transform(item, Transform2D.IDENTITY)
