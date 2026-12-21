class_name FitScroll
extends ScrollContainer
## A ScrollContainer for a panel that must fit the screen: it asks for its content's size, but at most `max_share` of the
## viewport's height, so a tall panel (many cards, a big interface size) scrolls instead of running off the screen.

@export var max_share := 0.92


func _init() -> void:
	horizontal_scroll_mode = SCROLL_MODE_DISABLED
	follow_focus = true # a focused button scrolls into view (keyboard and pad)
	child_entered_tree.connect(
		func(n: Node) -> void:
			if n is Control:
				(n as Control).minimum_size_changed.connect(update_minimum_size)
	)


func _get_minimum_size() -> Vector2:
	if get_child_count() == 0:
		return Vector2.ZERO
	var inner := (get_child(0) as Control).get_combined_minimum_size()
	var room := get_viewport_rect().size.y * max_share if is_inside_tree() else inner.y
	return Vector2(inner.x, minf(inner.y, room))
