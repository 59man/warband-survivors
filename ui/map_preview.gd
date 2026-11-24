class_name MapPreview
extends Control
## A small ink picture of a generated map (MapGen.make) for the new campaign screen: rivers, roads, cities, and each faction's
## home as a flag-coloured disc. Not the war map: no names, no grounds, no armies.

const PAPER := Color("#d8c8a0")
const RIVER := Color("#5f7f95")
const MARGIN := 14.0

var _map := { }
var _colours: Array[Color] = []


## `map` is a MapGen.make result; `colours[i]` the colour of the faction whose home is map.homes[i].
func show_map(map: Dictionary, colours: Array[Color]) -> void:
	_map = map
	_colours = colours
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), PAPER)
	draw_rect(Rect2(Vector2.ZERO, size), UiTheme.INK_DIM, false, 2.0)
	if _map.is_empty():
		return
	var rect: Rect2 = _map.rect
	var k := minf((size.x - 2 * MARGIN) / rect.size.x, (size.y - 2 * MARGIN) / rect.size.y)
	var origin := (size - rect.size * k) / 2.0
	var at := func(p: Vector2) -> Vector2:
		return origin + p * k
	for river: PackedVector2Array in _map.rivers:
		draw_polyline(PackedVector2Array(Array(river).map(at)), RIVER, 4.0, true)
	for road: Array in _map.roads:
		draw_line(
			at.call(_map.nodes[road[0]].pos),
			at.call(_map.nodes[road[1]].pos),
			UiTheme.INK_DIM,
			1.5,
			true,
		)
	for i in _map.nodes.size():
		var n: Dictionary = _map.nodes[i]
		if n.city != "":
			draw_circle(at.call(n.pos), 5.0, UiTheme.INK)
		else:
			draw_circle(at.call(n.pos), 1.8, UiTheme.INK_DIM)
	for i in _map.homes.size():
		var p: Vector2 = at.call(_map.nodes[_map.homes[i]].pos)
		draw_circle(p, 10.0, UiTheme.INK)
		draw_circle(p, 7.5, _colours[i] if i < _colours.size() else Color.GRAY)
