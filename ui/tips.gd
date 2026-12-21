class_name Tips
extends RefCounted
## First-time tips: one box the first time something can be done (select an army, march, end turn, ...). The box
## shows a title and at most three lines, with "Got it" (the key is saved in Settings.seen_tips) and "No more tips"
## (Settings.tips becomes false); both save the settings. A tip never shows while Settings.tips is off or after its
## key is in seen_tips (phase 9 UI Task 7).

const TIPS := {
	"select_army": {
		title = "Select an army",
		lines = ["Left click one of your armies to pick it. Its card shows at the bottom."],
	},
	"march": {
		title = "March",
		lines = ["Right click ground to march the selected army there. Red means it cannot reach it this turn."],
	},
	"attack": {
		title = "Attack",
		lines = ["Right click a foe army you can see to attack it."],
	},
	"town": {
		title = "Town",
		lines = ["Left click a town to see it in the bottom panel. Double click to open it."],
	},
	"end_turn": {
		title = "End turn",
		lines = ["End your turn and pass to the next faction. The map plays every army's march."],
	},
	"army_panel": {
		title = "Army panel",
		lines = ["The bottom centre panel shows the selected army: its regiments, its men and its upkeep."],
	},
	"battle_camera": {
		title = "Camera",
		lines = ["The wheel zooms. Drag with the middle button to turn the camera."],
	},
	"battle_select": {
		title = "Select",
		lines = ["Left click a regiment to select it. Shift click adds more to the selection."],
	},
	"battle_orders": {
		title = "Orders",
		lines = ["Right click to hold or attack. The iron plates above the cards give the same orders."],
	},
	"deploy": {
		title = "Deploy",
		lines = ["Place the army before the battle: right click a point, or drag a line, then Start."],
	},
	"siege": {
		title = "Siege",
		lines = ["Right click a foe town to march on it and lay siege. Assault or Sally out from the panel."],
	},
}

## Shows the tip for `key` near `near` (parent coordinates) when tips are on and the key has not been seen. Only one
## tip shows at a time: showing another replaces it. `parent` may be any node (a CanvasLayer for the battle HUD):
## when it is not a Control, the viewport size places the tip.
static func show(parent: Node, key: String, near: Rect2) -> void:
	if not Settings.tips:
		return
	if Settings.seen_tips.has(key):
		return
	if not TIPS.has(key):
		return
	var data: Dictionary = TIPS[key]
	var old := parent.get_node_or_null("Tip")
	if old != null: # out of the tree now, so the new box can take the name "Tip"
		parent.remove_child(old)
		old.queue_free()
	var panel := _make_panel(key, data)
	panel.name = "Tip"
	parent.add_child(panel)
	var size := panel.get_combined_minimum_size()
	# the viewport's own size, not the window's: they differ under ui_scale, a SubViewport and a non-native resolution
	var vp := parent.get_viewport()
	var screen: Vector2 = vp.get_visible_rect().size if vp != null else Vector2(DisplayServer.window_get_size())
	if parent is Control and parent.size != Vector2.ZERO:
		screen = parent.size
	# above the thing it is about (below when there is no room), so the box never covers it; a rect with no size is
	# the box's own top-left corner; no rect at all centres it
	var at := Vector2(near.position.x, near.position.y - size.y - 8.0)
	if at.y < 0.0:
		at.y = near.end.y + 8.0
	if near.size == Vector2.ZERO:
		at = near.position
	if near == Rect2():
		at = (screen - size) * 0.5
	at.x = clampf(at.x, 0.0, maxf(screen.x - size.x, 0.0))
	at.y = clampf(at.y, 0.0, maxf(screen.y - size.y, 0.0))
	panel.position = at
	panel.size = size


## The tip box: a title, the lines and the two buttons.
static func _make_panel(key: String, data: Dictionary) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.theme = UiTheme.make()
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	var title := UiTheme.label(box, String(data.title), UiTheme.TITLE, UiTheme.BLOOD)
	var text := UiTheme.label(box, "\n".join(data.lines), UiTheme.FONT, UiTheme.INK)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.alignment = BoxContainer.ALIGNMENT_END
	box.add_child(row)
	var got_it := UiTheme.button(row, "Got it", Vector2(0, 34), "Dismiss this tip; it will not show again")
	got_it.name = "GotIt"
	got_it.pressed.connect(func() -> void: _dismiss(key, true, panel))
	var no_more := UiTheme.button(row, "No more tips", Vector2(0, 34), "Turn all first-time tips off in the options")
	no_more.name = "NoMoreTips"
	no_more.pressed.connect(func() -> void: _dismiss(key, false, panel))
	return panel


## `keep_it`: the key goes to seen_tips (Got it). Otherwise Settings.tips is switched off (No more tips). Both save.
static func _dismiss(key: String, keep_it: bool, panel: Control) -> void:
	panel.queue_free()
	if keep_it:
		if not Settings.seen_tips.has(key):
			Settings.seen_tips.append(key)
	else:
		Settings.tips = false
	Settings.save_settings()
