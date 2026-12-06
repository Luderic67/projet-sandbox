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
const LINE := Color(1, 1, 1, 0.08)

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
