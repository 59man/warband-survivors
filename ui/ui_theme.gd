class_name UiTheme
extends RefCounted
## One look for the menu and campaign screens: panels are stained parchment inside a riveted iron frame, buttons are
## oak boards with iron straps and gold letters (OakPlate), bars are iron, headings are IM Fell English SC in blood red, body text is Alegreya. The gamepad
## cursor is a thick gold outline with a dark halo, visible on oak and on parchment. Text 20 px (never under 18),
## titles 26 px.
## Colours: INK / INK_DIM / BLOOD / WARN are for text on parchment (panels); TEXT / DIM / GOLD are for text on the dark
## backdrop or on iron. Textures come from tools/make_ui_textures.gd and tools/blender/menu.py (assets/ui/), fonts are in assets/fonts/.

const FONT := 20
const TITLE := 26
const GOLD := Color("#e0b84a")
const TEXT := Color("#e8e4d4")
const DIM := Color("#a8a592")
const BAR_WARN := Color("#ee8470") # a warning on the iron bars (upkeep the gold cannot pay); WARN is the dark red for parchment
const INCOME := Color("#5e8a3d") # income shown beside a store's number
const PANEL := Color("#23261c")
const INK := Color("#2a1c10")
const INK_DIM := Color("#5a4630")
const BLOOD := Color("#74120f")
const WARN := Color("#8c2208")
const BODY_FONT := "res://assets/fonts/Alegreya.ttf"
const HEAD_FONT := "res://assets/fonts/IMFeENsc28P.ttf"
const PANEL_TEXTURE := "res://assets/ui/panel.png"
const MENU_PICTURES := "res://assets/ui/menu/" # one folder of pictures for each faction (tools/blender/menu.py)
const BACKDROP_DIM := Color(0.27, 0.27, 0.3)
const BAR_TEXTURE := "res://assets/ui/iron_normal.png"
const LETTERS := Color("#f0d8a0") # on oak
const LETTERS_LIT := Color("#fff3cf") # on the lighter oak of the button pointed at
const PANEL_MARGIN := 36 # the frame and the burnt paper edge in panel.png: the 9-slice border
const PAD_NAMES := {
	JOY_BUTTON_A: "A",
	JOY_BUTTON_B: "B",
	JOY_BUTTON_X: "X",
	JOY_BUTTON_Y: "Y",
	JOY_BUTTON_START: "Start",
	JOY_BUTTON_BACK: "Back",
	JOY_BUTTON_LEFT_SHOULDER: "LB",
	JOY_BUTTON_RIGHT_SHOULDER: "RB",
	JOY_BUTTON_LEFT_STICK: "L3",
	JOY_BUTTON_RIGHT_STICK: "R3",
	JOY_BUTTON_DPAD_UP: "D-pad up",
	JOY_BUTTON_DPAD_DOWN: "D-pad down",
	JOY_BUTTON_DPAD_LEFT: "D-pad left",
	JOY_BUTTON_DPAD_RIGHT: "D-pad right",
}
const KEY_NAMES := { "Escape": "Esc", "Kp Enter": "Enter" }

static var _fonts := { }


static func box(bg: Color, border: Color, width := 2, draw_center := true) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.draw_center = draw_center
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(4)
	s.set_content_margin_all(8)
	return s


## "body", "bold" (Alegreya weight 700) or "head" (IM Fell English SC); loaded once.
static func font(kind := "body") -> Font:
	if not _fonts.has(kind):
		var f: Font = load(HEAD_FONT if kind == "head" else BODY_FONT)
		if kind == "bold":
			var v := FontVariation.new()
			v.base_font = f
			v.variation_opentype = { TextServerManager.get_primary_interface().name_to_tag("wght"): 700 }
			f = v
		_fonts[kind] = f
	return _fonts[kind]


## The iron of the bars.
static func _plate() -> StyleBoxTexture:
	var s := StyleBoxTexture.new()
	s.texture = load(BAR_TEXTURE)
	s.set_texture_margin_all(8)
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	return s


## The gamepad cursor: a thick gold line with a dark halo outside it (visible on parchment); the board stays in sight.
static func _focus() -> StyleBoxFlat:
	var s := box(Color.TRANSPARENT, GOLD, 4, false)
	s.set_corner_radius_all(2)
	s.set_expand_margin_all(3)
	s.shadow_color = Color(0, 0, 0, 0.9)
	s.shadow_size = 4
	return s


static func make() -> Theme:
	var t := Theme.new()
	t.default_font = font()
	t.default_font_size = FONT
	t.set_color(&"font_color", &"Label", INK)
	t.set_font(&"font", &"Button", font("bold"))
	t.set_font_size(&"font_size", &"Button", FONT)
	t.set_color(&"font_color", &"Button", LETTERS)
	for c in [&"font_hover_color", &"font_focus_color", &"font_hover_pressed_color"]:
		t.set_color(c, &"Button", LETTERS_LIT)
	t.set_constant(&"outline_size", &"Button", 4)
	t.set_color(&"font_outline_color", &"Button", Color(0.08, 0.04, 0.02, 0.85))
	t.set_color(&"font_pressed_color", &"Button", GOLD)
	t.set_color(&"font_disabled_color", &"Button", Color("#9a9486"))
	for state in ["normal", "hover", "pressed", "disabled"]:
		t.set_stylebox(state, &"Button", OakPlate.make(state))
	t.set_stylebox(&"hover_pressed", &"Button", OakPlate.make("pressed"))
	t.set_stylebox(&"focus", &"Button", _focus())
	var p := StyleBoxTexture.new()
	p.texture = load(PANEL_TEXTURE)
	p.set_texture_margin_all(PANEL_MARGIN)
	p.set_content_margin_all(26)
	t.set_stylebox(&"panel", &"PanelContainer", p)
	# tooltips: ink on a parchment slip (without these the Label's ink colour lands on the engine's dark tooltip panel)
	t.set_stylebox(&"panel", &"TooltipPanel", box(Color("#e6d6ae"), INK, 2))
	t.set_color(&"font_color", &"TooltipLabel", INK)
	t.set_font_size(&"font_size", &"TooltipLabel", 18)
	return t


static func label(parent: Node, text: String, size := FONT, colour := INK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", colour)
	if size >= TITLE:
		l.add_theme_font_override("font", font("head"))
	parent.add_child(l)
	return l


## A heading on parchment: IM Fell English SC, blood red.
static func heading(parent: Node, text: String, size := TITLE) -> Label:
	return label(parent, text, size, BLOOD)


static func turns(n: int) -> String:
	return "%d turn%s" % [n, "" if n == 1 else "s"]


## The tooltip of the label that follows the gold on the top bars: what the faction's troops weigh against what its cities
## support and what that costs, or for a faction whose economy runs on bones (the Dead, phase 8 Part 2) what its bones
## are and how many men its buildings bind.
static func upkeep_tip(c: Campaign, faction: int) -> String:
	if not CampaignData.economy(c.faction_kind(faction)).get("food", true):
		return "Bones: %d. Binding: %d of %d men. At the cap nothing new can be hired, and nobody ever deserts." % [
			c.bones(faction),
			c.bound(faction),
			c.binding(faction),
		]
	return "Upkeep: troops %d / support %d. Troops above the support cost x%d upkeep." % [
		roundi(c.feed(faction)),
		c.support(faction),
		CampaignData.OVER_SUPPORT_UPKEEP,
	]


## The top bar of the campaign screens: an iron plate at `rect` (a Panel, so it is no PanelContainer) with a row of
## widgets in it; returns the row. The one action in it (Help) is an oak plate, as every button.
static func top_bar(parent: Control, rect: Rect2) -> HBoxContainer:
	var bar := Control.new()
	bar.name = "TopBar"
	bar.position = rect.position
	bar.size = rect.size
	bar.anchor_right = 1.0 # as far from the right edge as `rect` is at 1280, on any wider window
	bar.offset_right = rect.end.x - 1280.0
	parent.add_child(bar)
	var plate := Panel.new()
	plate.name = "Plate"
	plate.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var st := _plate()
	st.set_content_margin_all(0)
	plate.add_theme_stylebox_override("panel", st)
	bar.add_child(plate)
	var row := HBoxContainer.new()
	row.name = "Row"
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 16.0
	row.offset_right = -10.0
	row.offset_top = 6.0
	row.offset_bottom = -6.0
	row.add_theme_constant_override("separation", 14)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_child(row)
	return row


## A sunken slot in a bar: an icon square (`symbol`) and a number label (the value, returned). The slot's tooltip is
## `tip` (the resource's name on hover). A small income label (green) sits beside the number as a child named
## "Income"; callers show it for the gold slot only.
static func stat_slot(parent: Control, symbol: String, tip: String) -> Label:
	var slot := Panel.new()
	slot.name = "StatSlot"
	slot.custom_minimum_size = Vector2(132, 38)
	var st := _plate()
	st.set_content_margin_all(0)
	slot.add_theme_stylebox_override("panel", st)
	var row := HBoxContainer.new()
	row.name = "Row"
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.add_theme_constant_override("separation", 8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var icon := Ink.Symbol.new(symbol, UiTheme.TEXT, 26.0)
	icon.name = "Icon"
	row.add_child(icon)
	var num := UiTheme.label(row, "", UiTheme.FONT, UiTheme.TEXT)
	num.name = "Number"
	num.add_theme_font_override("font", UiTheme.font("bold"))
	var inc := UiTheme.label(row, "", 18, INCOME)
	inc.name = "Income"
	inc.visible = false
	slot.add_child(row)
	parent.add_child(slot)
	slot.tooltip_text = tip
	slot.mouse_filter = Control.MOUSE_FILTER_STOP
	return num


## The faction whose place the main menu shows, drawn by lot once for each run of the game (owner note 32).
static var menu_kind := ""


static func menu_folder() -> String:
	if menu_kind == "":
		menu_kind = GameData.FACTIONS.keys().pick_random()
	return MENU_PICTURES + menu_kind + "/"


## The main menu's picture, which also lies dimmed behind the other menu screens.
static func backdrop_path() -> String:
	return menu_folder() + "street.webp"


## The menu backdrop: that picture over the whole parent, covering it (cropped, never stretched), taking no clicks.
static func backdrop(parent: Control) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load(backdrop_path())
	t.modulate = BACKDROP_DIM
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(t)
	return t


## A button with a hover name: `tip` ("Name" plus one line of use) is its tooltip; when `tip` is empty the tooltip is
## the button's text itself (phase 9 UI Task 7: every button has a hover name).
static func button(parent: Node, text: String, min_size := Vector2(0, 48), tip := "") -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.tooltip_text = tip if tip != "" else text
	parent.add_child(b)
	return b


## For help pages only (no button or hint line carries a key): the keyboard key and the pad button of an action as read
## from the InputMap, e.g. "C · Y"; one name if only one device has it or both are named the same ("X"), "" for an
## unknown action.
static func hint(action: StringName) -> String:
	var key := key_name(action)
	var pad := pad_name(action)
	if key == "" or pad == "" or key == pad:
		return key if pad == "" or key == pad else pad
	return key + " · " + pad


## The keyboard key of an action ("Esc", "C"), "" if it has none.
static func key_name(action: StringName) -> String:
	if not InputMap.has_action(action):
		return ""
	for e in InputMap.action_get_events(action):
		if e is InputEventKey:
			var ke := e as InputEventKey
			var k := ke.as_text_keycode() if ke.physical_keycode == KEY_NONE else ke.as_text_physical_keycode()
			return KEY_NAMES.get(k, k) # as_text_*keycode already carries Ctrl+ / Shift+ / Alt+ (BUG-56: checked, nothing dropped)
	return ""


## The pad button or axis of an action ("Y", "RT"), "" if it has none.
static func pad_name(action: StringName) -> String:
	if not InputMap.has_action(action):
		return ""
	for e in InputMap.action_get_events(action):
		if e is InputEventJoypadButton:
			return PAD_NAMES.get((e as InputEventJoypadButton).button_index, "pad")
		elif e is InputEventJoypadMotion:
			return _axis_name(e as InputEventJoypadMotion)
	return ""


static func _axis_name(e: InputEventJoypadMotion) -> String:
	match e.axis:
		JOY_AXIS_TRIGGER_LEFT:
			return "LT"
		JOY_AXIS_TRIGGER_RIGHT:
			return "RT"
		JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y:
			return "Left stick"
	return "Right stick"
