class_name MapPreview
extends Control
## A small ink picture of a generated map (MapGen.make) for the new campaign screen: rivers, roads, towns, and each faction's
## home as a flag-coloured disc. Drawn with the ink kit (ui/ink.gd), so it matches the war map's hand-drawn look. Not the war
## map: no names, no grounds, no armies.

const PAPER := Color("#d8c8a0")
const MARGIN := 14.0
const RIVER_WIDTH := 6.0 # the preview is small, so its rivers are thinner than the war map's
const ROAD_WIDTH := 2.0
const TOWN_RADIUS := 4.5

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
	var seed: int = int(_map.get("seed", 0))
	for i in _map.rivers.size():
		Ink.river_line(self, PackedVector2Array(Array(_map.rivers[i]).map(at)), seed + i * 11, RIVER_WIDTH)
	for i in _map.roads.size():
		var road: Array = _map.roads[i]
		Ink.dotted(
			self,
			PackedVector2Array(
				[at.call(_map.nodes[road[0]].pos), at.call(_map.nodes[road[1]].pos)]
			),
			Ink.FADED,
			seed + 100 + i,
			ROAD_WIDTH,
			6.0,
			5.0,
		)
	for i in _map.nodes.size():
		var p: Vector2 = at.call(_map.nodes[i].pos)
		draw_circle(p, TOWN_RADIUS, Ink.PAPER, true, -1.0, true)
		draw_arc(p, TOWN_RADIUS, 0.0, TAU, 16, Ink.INK, 2.0, true)
		draw_circle(p, 1.4, Ink.INK, true, -1.0, true)
	for i in _map.homes.size():
		var p: Vector2 = at.call(_map.nodes[_map.homes[i]].pos)
		draw_circle(p, 9.0, Ink.INK)
		draw_circle(p, 6.5, _colours[i] if i < _colours.size() else Color.GRAY)
