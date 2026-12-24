class_name Tips
extends RefCounted
## First-time tips: one box the first time something can be done (select an army, march, end turn, ...). The box
## shows a title and at most three lines, with "Got it" (the key is saved in Settings.seen_tips) and "No more tips"
## (Settings.tips becomes false); both save the settings. A tip never shows while Settings.tips is off or after its
## key is in seen_tips (phase 9 UI Task 7).

const TIPS := {
	"select_army": {
		title = "Your army",
		lines = ["Left click your army, or its name on the left, to pick it."],
	},
	"march": {
		title = "March",
		lines = ["Right click the land to march there, a town to take it, a foe to attack."],
	},
	"town": {
		title = "Your town",
		lines = ["Double click your town to build in it and to hire troops."],
	},
	"camp": {
		title = "Your camp",
		lines = ["Encamp ends the move: the camp then grows, builds and hires. See it with Open camp."],
	},
	"end_turn": {
		title = "End turn",
		lines = ["Nothing left to do? End turn, bottom right. Then the other factions move."],
	},
	"converts": { # the Cult's (economy `converts`), once the pool holds some
		title = "Converts",
		lines = ["Beaten men and taken towns bring converts. Enough for a regiment? Place converts: it is free."],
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
		lines = ["Right click to hold or attack. The oak plates above the cards give the same orders."],
	},
	"deploy": {
		title = "Deploy",
		lines = ["Place the army before the battle: right click a point, or drag a line, then Start."],
	},
	"siege": {
		title = "Siege",
		lines = ["Right click a foe town to march on it and lay siege. The panel then has Assault."],
	},
}

## Shows the tip for `key` near `near` (parent coordinates) when tips are on and the key has not been seen. Only one
## tip shows at a time: showing another replaces it. `parent` may be any node (a CanvasLayer for the battle HUD):
## when it is not a Control, the viewport size places the tip.
static func show(parent: Node, key: String, near: Rect2) -> void:
	if not Settings.tips or Tutorial.lesson != "": # a lesson says it all itself, and keeps nothing
		return
	if Settings.seen_tips.has(key):
		return
	if not TIPS.has(key):
		return
	var data: Dictionary = TIPS[key]
	var old := parent.get_node_or_null("Tip")
	if old != null and old.get_meta(&"key") == key:
		return
	clear(parent) # out of the tree now, so the new box can take the name "Tip"
	var panel := _make_panel(key, data)
	panel.name = "Tip"
	panel.set_meta(&"key", key)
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


## The player did what tip `key` tells: it is seen, and its box goes.
static func done(parent: Node, key: String) -> void:
	if Tutorial.lesson != "":
		return
	if not Settings.seen_tips.has(key):
		Settings.seen_tips.append(key)
		Settings.save_settings()
	var tip := parent.get_node_or_null("Tip")
	if tip != null and tip.get_meta(&"key") == key:
		clear(parent)


## Takes the box away without counting the tip as seen (a question or a panel opens).
static func clear(parent: Node) -> void:
	var tip := parent.get_node_or_null("Tip")
	if tip != null:
		parent.remove_child(tip)
		tip.queue_free()



## `keep_it`: the key goes to seen_tips (Got it). Otherwise Settings.tips is switched off (No more tips). Both save.
static func _dismiss(key: String, keep_it: bool, panel: Control) -> void:
	panel.queue_free()
	if keep_it:
		if not Settings.seen_tips.has(key):
			Settings.seen_tips.append(key)
	else:
		Settings.tips = false
	Settings.save_settings()
