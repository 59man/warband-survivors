class_name Minimap
extends Control
## A round minimap drawn from data (no second camera). It shows the whole campaign ground, towns and seen armies as
## coloured dots, and a box for the camera's view. Clicking the ground emits `jump` with the sim point under the
## pointer so the map camera can centre there.
##
## `set_world` gives the sim-unit rectangle the ground image covers. `set_ground` provides the ground picture (fog
## dimmed is baked into it by the caller). `set_marks` gives dots as {pos: Vector2, colour: Color, size: float}, or little flags (`flag` true).
## `set_view` gives the camera's view box as the four world-space corners. `jump` is emitted with a world point when
## the ground is clicked.

signal jump(world: Vector2)

const BORDER := 2.0 # px of the rim around the circle
const FILL := 0.92 # the ground image fills this share of the circle's diameter

var _world := Rect2()            # sim units the ground image covers
var _ground: Image = null
var _ground_tex: ImageTexture = null
var _marks: Array[Dictionary] = []
var _view: PackedVector2Array = []


## The sim-unit rectangle the ground image covers.
func set_world(rect: Rect2) -> void:
	_world = rect
	queue_redraw()


## The ground picture, one pixel per cell, drawn with nearest filtering so cells stay sharp blocks (the caller applies
## the fog).
func set_ground(img: Image) -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ground = img
	_ground_tex = ImageTexture.create_from_image(img)
	queue_redraw()


## Dots drawn on the map: {pos: Vector2, colour: Color, size: float}.
func set_marks(marks: Array[Dictionary]) -> void:
	_marks = marks.duplicate()
	queue_redraw()


## The camera's view box, as the four world-space corners of the viewport.
func set_view(poly: PackedVector2Array) -> void:
	_view = poly.duplicate()
	queue_redraw()


## The rectangle (in this control's local coordinates) the ground image is drawn in, kept inside the circle and
## preserving the world's aspect ratio.
func _image_rect() -> Rect2:
	var s := size
	var R := minf(s.x, s.y) * 0.44 # circle radius
	var centre := s * 0.5
	if _world.size.x <= 0.0 or _world.size.y <= 0.0:
		var d := minf(s.x, s.y) * 0.88
		return Rect2(centre - Vector2(d, d) * 0.5, Vector2(d, d))
	var aspect := _world.size.x / _world.size.y
	# largest centred rect whose corners stay on the circle: (w/2)^2 + (h/2)^2 = R^2, h = w / aspect
	var w := 2.0 * R / sqrt(1.0 + 1.0 / (aspect * aspect))
	var h := w / aspect
	return Rect2(centre - Vector2(w, h) * 0.5, Vector2(w, h))


## A sim point -> this control's local coordinates, y down as in the 3D view (y up made a mirror image of the field) (outside the image rect returns a point outside it).
func _to_local(p: Vector2) -> Vector2:
	var r := _image_rect()
	if _world.size.x <= 0.0 or _world.size.y <= 0.0:
		return Vector2(-1, -1)
	var fx := clampf((p.x - _world.position.x) / _world.size.x, 0.0, 1.0)
	var fy := clampf((p.y - _world.position.y) / _world.size.y, 0.0, 1.0)
	return r.position + Vector2(fx * r.size.x, fy * r.size.y)


## A local point -> sim coordinates.
func _to_world(local: Vector2) -> Vector2:
	var r := _image_rect()
	if _world.size.x <= 0.0 or _world.size.y <= 0.0 or r.size.x <= 0.0 or r.size.y <= 0.0:
		return Vector2.ZERO
	var fx := clampf((local.x - r.position.x) / r.size.x, 0.0, 1.0)
	var fy := clampf((local.y - r.position.y) / r.size.y, 0.0, 1.0)
	return _world.position + Vector2(fx * _world.size.x, fy * _world.size.y)


func _draw() -> void:
	var s := size
	var R := minf(s.x, s.y) * 0.44
	var centre := s * 0.5
	var r := _image_rect()
	# the rim
	draw_circle(centre, R, Color(0, 0, 0, 0.6))
	draw_circle(centre, R - BORDER, Color(0.42, 0.36, 0.26), false, BORDER)
	# the ground image
	if _ground_tex != null:
		draw_texture_rect(_ground_tex, r, false)
	# marks: towns and seen armies
	for m: Dictionary in _marks:
		var p := _to_local(Vector2(m.get("pos", Vector2.ZERO)))
		var size := float(m.get("size", 5.0))
		if m.get("pulse", false): # a routing regiment flashes
			size += 1.5 * (0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.012))
		if m.get("flag", false): # planted at the place, dark round the edge so it stands out from the men there
			var c := Color(m.get("colour", Color.WHITE))
			var cloth := PackedVector2Array([p + Vector2(0, -16), p + Vector2(12, -12), p + Vector2(0, -8)])
			draw_line(p, p + Vector2(0, -17), Color(0.1, 0.08, 0.06), 3.0)
			draw_colored_polygon(cloth, c.lightened(0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.012)) if m.get("pulse", false) else c)
			cloth.append(cloth[0])
			draw_polyline(cloth, Color(0.1, 0.08, 0.06), 1.5)
			continue
		draw_circle(p, size, Color(m.get("colour", Color.WHITE)))
	# the view box
	if _view.size() >= 4:
		var poly := PackedVector2Array()
		for i in 4:
			poly.append(_to_local(Vector2(_view[i])))
		poly.append(poly[0])
		draw_polyline(poly, Color(0.95, 0.82, 0.55, 0.9), 2.0)
		draw_circle(poly[0], 3.0, Color(0.95, 0.82, 0.55))


var _dragging := false


## A left press on the ground jumps there, and the pointer held down keeps panning the camera along.
func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if not e.pressed:
			_dragging = false
		elif _world.size.x > 0.0 and _world.size.y > 0.0 and _image_rect().has_point(e.position):
			_dragging = true
			get_viewport().set_input_as_handled()
			jump.emit(_to_world(e.position))
	elif e is InputEventMouseMotion and _dragging:
		if not e.button_mask & MOUSE_BUTTON_MASK_LEFT: # released outside the control
			_dragging = false
		else:
			get_viewport().set_input_as_handled()
			jump.emit(_to_world(e.position))
