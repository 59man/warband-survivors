class_name Cursors
extends RefCounted
## The game's own mouse pointers (owner 2026-12-22): the pointer says what a click there does. "point" an iron arrowhead,
## "select" the same with three gold ticks, "attack" a sword, "shoot" a bow, "siege" a ram's head on a beam, "march" a
## flag, "climb" a ladder, "stairs" the steps up one's own wall. Drawn as SVG at the interface scale; `use` sets one, and does nothing when it is already set.

const SIZE := 32.0 # pixels at interface scale 1
const HOT := { point = Vector2(2, 2), select = Vector2(7, 7), attack = Vector2(2, 2), shoot = Vector2(16, 16), siege = Vector2(3, 16), climb = Vector2(16, 9), stairs = Vector2(16, 20), march = Vector2(8, 29) }
const ARROWHEAD := '<path d="M2 2 L23 12 L15 15 L12 23 Z" fill="#c9ccd1" stroke="#17140f" stroke-width="2" stroke-linejoin="round"/><path d="M4 4 L15 15 L12 21 Z" fill="#7e838b"/><path d="M15 15 L22 22" stroke="#17140f" stroke-width="6" stroke-linecap="round"/><path d="M15 15 L22 22" stroke="#b08a3c" stroke-width="3" stroke-linecap="round"/>'
const ART := {
	point = ARROWHEAD,
	select = '<g transform="translate(5 5)">' + ARROWHEAD + '</g><path d="M1 9 L5 11 M9 1 L11 5 M2 2 L5 5" stroke="#17140f" stroke-width="4" stroke-linecap="round"/><path d="M1 9 L5 11 M9 1 L11 5 M2 2 L5 5" stroke="#f2c84b" stroke-width="2" stroke-linecap="round"/>',
	attack = '<path d="M2 2 L8 3 L22 17 L17 22 L3 8 Z" fill="#d5d8dd" stroke="#17140f" stroke-width="2" stroke-linejoin="round"/><path d="M4 4 L19 19" stroke="#7e838b" stroke-width="1.5"/><path d="M14 25 L25 14" stroke="#17140f" stroke-width="6" stroke-linecap="round"/><path d="M14 25 L25 14" stroke="#b08a3c" stroke-width="3" stroke-linecap="round"/><path d="M21 21 L28 28" stroke="#17140f" stroke-width="6" stroke-linecap="round"/><path d="M21 21 L28 28" stroke="#8c2f25" stroke-width="3" stroke-linecap="round"/>',
	shoot = '<path d="M8 3 Q29 3 29 24" fill="none" stroke="#17140f" stroke-width="6" stroke-linecap="round"/><path d="M8 3 Q29 3 29 24" fill="none" stroke="#a8763a" stroke-width="3" stroke-linecap="round"/><path d="M8 3 L29 24" stroke="#17140f" stroke-width="3"/><path d="M8 3 L29 24" stroke="#efe6cf" stroke-width="1.2"/><path d="M5 27 L25 7" stroke="#17140f" stroke-width="4.5" stroke-linecap="round"/><path d="M5 27 L25 7" stroke="#efe6cf" stroke-width="2"/><path d="M29 3 L20 6 L26 12 Z" fill="#c9ccd1" stroke="#17140f" stroke-width="1.5" stroke-linejoin="round"/>',
	siege = '<path d="M12 16 L30 16" stroke="#17140f" stroke-width="9" stroke-linecap="round"/><path d="M12 16 L30 16" stroke="#8a5e34" stroke-width="6" stroke-linecap="round"/><path d="M3 16 L11 9 L16 10 L16 22 L11 23 Z" fill="#aeb2b9" stroke="#17140f" stroke-width="2" stroke-linejoin="round"/><path d="M21 11 L21 21 M26 11 L26 21" stroke="#3b3d42" stroke-width="2.5"/>',
	climb = '<path d="M9 29 L12 3 M23 29 L20 3 M11 9 L21 9 M10 16 L22 16 M10 23 L22 23" stroke="#17140f" stroke-width="6" stroke-linecap="round"/><path d="M9 29 L12 3 M23 29 L20 3 M11 9 L21 9 M10 16 L22 16 M10 23 L22 23" stroke="#c9a24a" stroke-width="2.6" stroke-linecap="round"/>',
	stairs = '<path d="M3 29 L3 23 L10 23 L10 17 L17 17 L17 11 L24 11 L24 5 L30 5 L30 29 Z" fill="#aeb2b9" stroke="#17140f" stroke-width="2" stroke-linejoin="round"/><path d="M4 24 L10 24 M11 18 L17 18 M18 12 L24 12 M25 6 L29 6" stroke="#e6e8ec" stroke-width="1.6"/><path d="M4 14 L13 5 M7 4 L14 4 L14 11" fill="none" stroke="#17140f" stroke-width="5" stroke-linecap="round" stroke-linejoin="round"/><path d="M4 14 L13 5 M7 4 L14 4 L14 11" fill="none" stroke="#f2c84b" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/>',
	march = '<path d="M8 29 L8 4" stroke="#17140f" stroke-width="5" stroke-linecap="round"/><path d="M8 29 L8 4" stroke="#b08a3c" stroke-width="2.2" stroke-linecap="round"/><path d="M9 4 L27 7 L21 12 L27 17 L9 18 Z" fill="#c9a24a" stroke="#17140f" stroke-width="2" stroke-linejoin="round"/>',
}

static var now := "" # the pointer shown
static var _made := { } # [kind, scale] to its texture


static func use(kind: String) -> void:
	var s := _scale()
	var key := "%s %.2f" % [kind, s]
	if key == now:
		return
	now = key
	Input.set_custom_mouse_cursor(texture(kind, s), Input.CURSOR_ARROW, HOT[kind] * s)


static func texture(kind: String, s: float) -> ImageTexture:
	var key := "%s %.2f" % [kind, s]
	if not _made.has(key):
		var img := Image.new()
		img.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 32 32">%s</svg>' % ART[kind], s)
		_made[key] = ImageTexture.create_from_image(img)
	return _made[key]


## The interface scale in quarter steps; a hardware pointer may be 128 px at most.
static func _scale() -> float:
	var s := Settings.ui_scale if Settings.ui_scale > 0.0 else Settings.auto_ui_scale(DisplayServer.window_get_size())
	return clampf(snappedf(s, 0.25), 1.0, 4.0)
