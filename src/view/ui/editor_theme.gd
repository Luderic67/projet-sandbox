class_name EditorTheme
extends RefCounted
## Sober dark theme taken from the v2 mockup (auction house panel).

const BG := Color("#1c1a17")
const BG_HOVER := Color("#24211d")
const BG_PRESSED := Color("#2a2620")
const BORDER := Color("#3a352e")
const TEXT := Color("#d9d2c0")
const TITLE := Color("#f0e6cc")
const ACCENT := Color("#c8a86a")
const MUTED := Color("#8f8775")


static func build() -> Theme:
	var t := Theme.new()
	t.default_font_size = 14
	var panel := _box(BG, BORDER)
	t.set_stylebox("panel", "PanelContainer", panel)
	t.set_stylebox("panel", "Panel", panel)
	t.set_stylebox("panel", "AcceptDialog", _box(BG, BORDER, 12))
	t.set_stylebox("embedded_border", "Window", _box(BG, BORDER))
	t.set_color("title_color", "Window", TITLE)

	for kind in ["Button", "CheckBox"]:
		t.set_stylebox("normal", kind, _box(BG, BORDER, 6))
		t.set_stylebox("hover", kind, _box(BG_HOVER, BORDER, 6))
		t.set_stylebox("pressed", kind, _box(BG_PRESSED, ACCENT, 6))
		t.set_stylebox("hover_pressed", kind, _box(BG_PRESSED, ACCENT, 6))
		t.set_stylebox("disabled", kind, _box(BG, BORDER.darkened(0.3), 6))
		t.set_stylebox("focus", kind, StyleBoxEmpty.new())
		t.set_color("font_color", kind, TEXT)
		t.set_color("font_hover_color", kind, TITLE)
		t.set_color("font_pressed_color", kind, ACCENT)
		t.set_color("font_hover_pressed_color", kind, ACCENT)
		t.set_color("font_disabled_color", kind, MUTED.darkened(0.3))

	t.set_icon("unchecked", "CheckBox", _check_icon(false))
	t.set_icon("checked", "CheckBox", _check_icon(true))

	t.set_stylebox("normal", "LineEdit", _box(Color("#121110"), BORDER, 6))
	t.set_stylebox("focus", "LineEdit", _box(Color("#121110"), ACCENT, 6))
	t.set_color("font_color", "LineEdit", TEXT)
	t.set_color("font_placeholder_color", "LineEdit", MUTED)
	t.set_stylebox("panel", "ItemList", _box(Color("#121110"), BORDER, 6))
	t.set_color("font_color", "ItemList", TEXT)
	t.set_color("font_selected_color", "ItemList", TITLE)
	t.set_stylebox("selected", "ItemList", _box(BG_PRESSED, ACCENT, 4))
	t.set_stylebox("selected_focus", "ItemList", _box(BG_PRESSED, ACCENT, 4))
	t.set_color("font_color", "Label", TEXT)

	# Tree (layers panel): hovered row, selected row, and eye / lock buttons with hover and pressed states.
	t.set_stylebox("panel", "Tree", _box(Color("#121110"), BORDER, 4))
	t.set_stylebox("focus", "Tree", StyleBoxEmpty.new())
	t.set_stylebox("selected", "Tree", _box(BG_PRESSED, ACCENT, 2))
	t.set_stylebox("selected_focus", "Tree", _box(BG_PRESSED, ACCENT, 2))
	t.set_stylebox("hovered", "Tree", _box(BG_HOVER, BG_HOVER, 2))
	t.set_stylebox("hovered_dimmed", "Tree", _box(BG_HOVER, BG_HOVER, 2))
	t.set_stylebox("cursor", "Tree", StyleBoxEmpty.new())
	t.set_stylebox("cursor_unfocused", "Tree", StyleBoxEmpty.new())
	t.set_stylebox("button_hover", "Tree", _box(BORDER, MUTED, 3))
	t.set_stylebox("button_pressed", "Tree", _box(BG_PRESSED, ACCENT, 3))
	t.set_color("font_color", "Tree", TEXT)
	t.set_color("font_hovered_color", "Tree", TITLE)
	t.set_color("font_selected_color", "Tree", TITLE)
	t.set_constant("button_margin", "Tree", 2)
	t.set_constant("v_separation", "Tree", 6)
	return t


static func _box(bg: Color, border: Color, pad := 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(3)
	s.set_content_margin_all(pad)
	return s


static func _check_icon(checked: bool) -> ImageTexture:
	const N := 14
	var img := Image.create(N, N, false, Image.FORMAT_RGBA8)
	img.fill(Color("#121110"))
	for i in N:
		for p in [Vector2i(i, 0), Vector2i(i, N - 1), Vector2i(0, i), Vector2i(N - 1, i)]:
			img.set_pixelv(p, MUTED)
	if checked:
		img.fill_rect(Rect2i(3, 3, N - 6, N - 6), ACCENT)
	return ImageTexture.create_from_image(img)
