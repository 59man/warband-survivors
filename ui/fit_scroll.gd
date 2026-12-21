class_name FitScroll
extends ScrollContainer
## A ScrollContainer for a panel that must fit the screen: it asks for its content's height, but at most `max_share` of the
## viewport's, so a tall panel (many cards, a big interface size) scrolls instead of running off the screen. (A
## ScrollContainer's own minimum size cannot be overridden from a script, so this sets `custom_minimum_size`.)

@export var max_share := 0.92


func _init() -> void:
	horizontal_scroll_mode = SCROLL_MODE_DISABLED
	follow_focus = true # a focused button scrolls into view (keyboard and pad)
	child_entered_tree.connect(
		func(n: Node) -> void:
			if n is Control:
				(n as Control).minimum_size_changed.connect(_fit)
	)


func _enter_tree() -> void:
	get_viewport().size_changed.connect(_fit)
	_fit.call_deferred()


func _exit_tree() -> void:
	if get_viewport().size_changed.is_connected(_fit):
		get_viewport().size_changed.disconnect(_fit)


func _fit() -> void:
	if get_child_count() == 0 or not is_inside_tree():
		return
	var inner := (get_child(0) as Control).get_combined_minimum_size()
	var want := minf(inner.y, get_viewport_rect().size.y * max_share)
	if not is_equal_approx(custom_minimum_size.y, want):
		custom_minimum_size.y = want
