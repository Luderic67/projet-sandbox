class_name SimTheme
extends RefCounted
## The look of the adventurers' interface (bubbles, HUD, sheet, registry): night glass panels, paper cards, frost
## greys, and one muted colour per wish (Tiny Glade × WareTrack).

const NIGHT := Color("#0b0f14")
const GLASS := Color(16 / 255.0, 21 / 255.0, 28 / 255.0, 0.80)
const PAPER := Color("#fbfaf6")
const INK := Color("#24262b")
const FROST := Color("#e9eef3")
const FROST_2 := Color("#a9b4bf")
const FROST_3 := Color("#7d8893")
const OK := Color("#8cc49a")
const ALERT := Color("#d88a6f")
const RETURN := Color("#8fb3d9")
const GOLD := Color("#d9b25c")
const BRICK := Color("#b5614a") # filled red-brick buttons (deleting) on paper
const LINE := Color(1, 1, 1, 0.08)
const GLASS_TIP := Color(16 / 255.0, 21 / 255.0, 28 / 255.0, 0.94) # tooltips: over any ground, always readable
const FROST_HOVER := Color(233 / 255.0, 238 / 255.0, 243 / 255.0, 0.08)

const WISH_COLORS := {
	"metiers": Color("#8aa676"),
	"exploration": Color("#6fa3a0"),
	"quetes": Color("#cfa24a"),
	"social": Color("#7b98ae"),
	"combat": Color("#c4775a"),
}

static var _font: SystemFont
static var _font_bold: SystemFont
static var _font_italic: FontVariation


## The interface font: Segoe UI Variable Text, then Segoe UI, then the system's.
static func font(bold := false, italic := false) -> Font:
	if _font == null:
		_font = SystemFont.new()
		_font.font_names = PackedStringArray(["Segoe UI Variable Text", "Segoe UI"])
		_font_bold = SystemFont.new()
		_font_bold.font_names = _font.font_names
		_font_bold.font_weight = 600
		_font_italic = FontVariation.new() # a slanted regular, whatever italics the system font has
		_font_italic.base_font = _font
		_font_italic.variation_transform = Transform2D(Vector2(1, 0), Vector2(-0.2, 1), Vector2.ZERO)
	if italic:
		return _font_italic
	return _font_bold if bold else _font


## Drops the cached fonts (at exit, before the text server goes: static fonts would leak their RIDs).
static func release() -> void:
	_font = null
	_font_bold = null
	_font_italic = null


## A night glass panel: translucent, softly rounded, a hairline of light.
static func glass_box(radius := 12) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = GLASS
	b.set_corner_radius_all(radius)
	b.set_border_width_all(1)
	b.border_color = LINE
	b.shadow_color = Color(0, 0, 0, 0.28)
	b.shadow_size = 14
	b.shadow_offset = Vector2(0, 4)
	b.set_content_margin_all(12)
	b.anti_aliasing = true
	return b


## An off-white paper card with a soft shadow.
static func paper_box(radius := 10) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = PAPER
	b.set_corner_radius_all(radius)
	b.shadow_color = Color(0.08, 0.1, 0.04, 0.28)
	b.shadow_size = 10
	b.shadow_offset = Vector2(0, 3)
	b.set_content_margin_all(10)
	b.anti_aliasing = true
	return b


## The colour of a wish (Adventurer.WISHES); frost for an unknown one.
static func wish_color(w: String) -> Color:
	return WISH_COLORS.get(w, FROST_2)


## The Godot theme of the whole interface (ADR-0019 §1): frost text on glass, the active button frosted with a dark
## icon, disabled ones faded, chips for multiple choices, green switches, round white slider handles, glass tooltips.
static func build() -> Theme:
	var t := Theme.new()
	t.default_font = font()
	t.default_font_size = 14
	var glass := glass_box(16)
	t.set_stylebox("panel", "PanelContainer", glass)
	t.set_stylebox("panel", "Panel", glass)
	t.set_color("font_color", "Label", FROST)

	var faded := Color(FROST_2, 0.4)
	for kind in ["Button", "MenuButton", "OptionButton"]:
		t.set_stylebox("normal", kind, _fill(Color(0, 0, 0, 0), 12))
		t.set_stylebox("hover", kind, _fill(FROST_HOVER, 12))
		t.set_stylebox("pressed", kind, _fill(FROST, 12))
		t.set_stylebox("hover_pressed", kind, _fill(FROST, 12))
		t.set_stylebox("disabled", kind, _fill(Color(0, 0, 0, 0), 12))
		t.set_stylebox("focus", kind, StyleBoxEmpty.new())
		t.set_color("font_color", kind, FROST_2)
		t.set_color("font_hover_color", kind, FROST)
		t.set_color("font_pressed_color", kind, NIGHT)
		t.set_color("font_hover_pressed_color", kind, NIGHT)
		t.set_color("font_disabled_color", kind, faded)
		t.set_color("icon_normal_color", kind, FROST_2)
		t.set_color("icon_hover_color", kind, FROST)
		t.set_color("icon_pressed_color", kind, NIGHT)
		t.set_color("icon_hover_pressed_color", kind, NIGHT)
		t.set_color("icon_disabled_color", kind, faded)

	# Chips: several choices, off-white when ticked.
	var chip_off := _fill(Color(FROST, 0.06), 14, Color(1, 1, 1, 0.12))
	t.set_stylebox("normal", "CheckBox", chip_off)
	t.set_stylebox("hover", "CheckBox", _fill(Color(FROST, 0.12), 14, Color(1, 1, 1, 0.18)))
	t.set_stylebox("pressed", "CheckBox", _fill(PAPER, 14))
	t.set_stylebox("hover_pressed", "CheckBox", _fill(PAPER, 14))
	t.set_stylebox("disabled", "CheckBox", chip_off)
	t.set_stylebox("focus", "CheckBox", StyleBoxEmpty.new())
	t.set_color("font_color", "CheckBox", FROST_2)
	t.set_color("font_hover_color", "CheckBox", FROST)
	t.set_color("font_pressed_color", "CheckBox", INK)
	t.set_color("font_hover_pressed_color", "CheckBox", INK)
	t.set_color("font_disabled_color", "CheckBox", faded)
	var none := ImageTexture.new()
	for ic in ["checked", "unchecked", "checked_disabled", "unchecked_disabled", "radio_checked", "radio_unchecked"]:
		t.set_icon(ic, "CheckBox", none)

	# Switches: on / off, green when on.
	for kind in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		t.set_stylebox(kind, "CheckButton", StyleBoxEmpty.new())
	t.set_stylebox("focus", "CheckButton", StyleBoxEmpty.new())
	t.set_color("font_color", "CheckButton", FROST)
	t.set_color("font_hover_color", "CheckButton", FROST)
	t.set_color("font_pressed_color", "CheckButton", FROST)
	t.set_color("font_hover_pressed_color", "CheckButton", FROST)
	t.set_icon("checked", "CheckButton", _switch(true))
	t.set_icon("unchecked", "CheckButton", _switch(false))
	t.set_icon("checked_disabled", "CheckButton", _switch(true))
	t.set_icon("unchecked_disabled", "CheckButton", _switch(false))

	# Sliders: a thin track, the filled part frost, a round white handle.
	var track := _fill(Color(FROST, 0.14), 2)
	track.content_margin_top = 2
	track.content_margin_bottom = 2
	var filled := _fill(FROST, 2)
	filled.content_margin_top = 2
	filled.content_margin_bottom = 2
	t.set_stylebox("slider", "HSlider", track)
	t.set_stylebox("grabber_area", "HSlider", filled)
	t.set_stylebox("grabber_area_highlight", "HSlider", filled)
	var knob := _knob()
	t.set_icon("grabber", "HSlider", knob)
	t.set_icon("grabber_highlight", "HSlider", knob)
	t.set_icon("grabber_disabled", "HSlider", knob)

	# Text fields and lists on glass.
	var field := _fill(Color(0, 0, 0, 0.25), 10, Color(1, 1, 1, 0.12))
	t.set_stylebox("normal", "LineEdit", field)
	t.set_stylebox("focus", "LineEdit", _fill(Color(0, 0, 0, 0.25), 10, Color(FROST, 0.5)))
	t.set_color("font_color", "LineEdit", FROST)
	t.set_color("font_placeholder_color", "LineEdit", FROST_3)
	t.set_color("caret_color", "LineEdit", FROST)
	t.set_stylebox("panel", "ItemList", field)
	t.set_color("font_color", "ItemList", FROST_2)
	t.set_color("font_selected_color", "ItemList", NIGHT)
	t.set_stylebox("selected", "ItemList", _fill(FROST, 8))
	t.set_stylebox("selected_focus", "ItemList", _fill(FROST, 8))
	t.set_stylebox("focus", "ItemList", StyleBoxEmpty.new())

	# The layers tree: rows on glass, the active one lit with a white edge.
	t.set_stylebox("panel", "Tree", StyleBoxEmpty.new())
	t.set_stylebox("focus", "Tree", StyleBoxEmpty.new())
	var row_on := _fill(Color(FROST, 0.10), 10)
	row_on.border_width_left = 2
	row_on.border_color = Color.WHITE
	for s in ["selected", "selected_focus"]:
		t.set_stylebox(s, "Tree", row_on)
	for s in ["hovered", "hovered_dimmed"]:
		t.set_stylebox(s, "Tree", _fill(FROST_HOVER, 10))
	for s in ["cursor", "cursor_unfocused"]:
		t.set_stylebox(s, "Tree", StyleBoxEmpty.new())
	t.set_stylebox("button_hover", "Tree", _fill(FROST_HOVER, 8))
	t.set_stylebox("button_pressed", "Tree", _fill(Color(FROST, 0.16), 8))
	t.set_color("font_color", "Tree", FROST_2)
	t.set_color("font_hovered_color", "Tree", FROST)
	t.set_color("font_selected_color", "Tree", FROST)
	t.set_constant("button_margin", "Tree", 2)
	t.set_constant("v_separation", "Tree", 6)

	# Progress bars: a thin frost line on a faint track.
	t.set_stylebox("background", "ProgressBar", _fill(Color(FROST, 0.14), 3))
	t.set_stylebox("fill", "ProgressBar", _fill(FROST, 3))

	# Scrollbars: thin, frost.
	for kind in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", kind, _fill(Color(0, 0, 0, 0), 3))
		t.set_stylebox("grabber", kind, _fill(Color(FROST, 0.25), 3))
		t.set_stylebox("grabber_highlight", kind, _fill(Color(FROST, 0.4), 3))
		t.set_stylebox("grabber_pressed", kind, _fill(Color(FROST, 0.5), 3))

	# Tooltips: glass, frost text.
	var tip := _fill(GLASS_TIP, 8, LINE)
	tip.set_content_margin_all(8)
	t.set_stylebox("panel", "TooltipPanel", tip)
	t.set_color("font_color", "TooltipLabel", FROST)
	t.set_font_size("font_size", "TooltipLabel", 12)

	# Menus that still pop up (colour pickers): glass.
	t.set_stylebox("panel", "PopupPanel", glass)
	t.set_stylebox("panel", "PopupMenu", glass)
	t.set_color("font_color", "PopupMenu", FROST_2)
	t.set_color("font_hover_color", "PopupMenu", FROST)
	t.set_stylebox("hover", "PopupMenu", _fill(FROST_HOVER, 8))
	t.set_stylebox("separator", "HSeparator", _line())
	t.set_stylebox("separator", "VSeparator", _line())
	return t


static func _fill(bg: Color, radius: int, border := Color(0, 0, 0, 0)) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = bg
	b.set_corner_radius_all(radius)
	if border.a > 0.0:
		b.set_border_width_all(1)
		b.border_color = border
	b.content_margin_left = 10
	b.content_margin_right = 10
	b.content_margin_top = 6
	b.content_margin_bottom = 6
	b.anti_aliasing = true
	return b


static func _line() -> StyleBoxLine:
	var l := StyleBoxLine.new()
	l.color = Color(FROST, 0.14)
	l.thickness = 1
	return l


## A round white slider handle, 16 px.
static func _knob() -> ImageTexture:
	const N := 16
	var img := Image.create(N, N, false, Image.FORMAT_RGBA8)
	var c := Vector2(N, N) / 2.0
	for y in N:
		for x in N:
			var d := (Vector2(x, y) + Vector2(0.5, 0.5)).distance_to(c)
			img.set_pixel(x, y, Color(1, 1, 1, clampf(7.5 - d, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)


## A switch, 34 × 20: a pill (green when on) with a white round thumb.
static func _switch(on: bool) -> ImageTexture:
	const W := 34
	const H := 20
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var track := OK if on else Color(FROST, 0.22)
	var thumb := Vector2(W - H / 2.0, H / 2.0) if on else Vector2(H / 2.0, H / 2.0)
	for y in H:
		for x in W:
			var p := Vector2(x, y) + Vector2(0.5, 0.5)
			var cx := clampf(p.x, H / 2.0, W - H / 2.0)
			var a := clampf(H / 2.0 - p.distance_to(Vector2(cx, H / 2.0)), 0.0, 1.0)
			var col := Color(track, track.a * a)
			var k := clampf(H / 2.0 - 2.5 - p.distance_to(thumb), 0.0, 1.0)
			img.set_pixel(x, y, col.lerp(Color.WHITE, k) if k > 0.0 else col)
	return ImageTexture.create_from_image(img)


## A colour swatch: the colour fills the button but a thin rim (the buttons' margins would hide it otherwise).
static func style_swatch(b: ColorPickerButton) -> void:
	for state in ["normal", "hover", "pressed", "focus"]:
		var s := StyleBoxFlat.new()
		s.bg_color = Color(FROST, 0.12)
		s.set_corner_radius_all(7)
		s.set_content_margin_all(2)
		if state == "hover" or state == "pressed":
			s.set_border_width_all(1)
			s.border_color = Color(1, 1, 1, 0.6)
		elif state == "focus":
			s.draw_center = false
		b.add_theme_stylebox_override(state, s)
