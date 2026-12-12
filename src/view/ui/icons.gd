class_name Icons
extends RefCounted
## Keyline line icons (keylineicons.com, MIT license: assets/icons/keyline/LICENSE), ADR-0019 §2. The SVG files keep
## Keyline's names and draw white 2 px strokes on a 24 × 24 box; each is rasterised once per display size, then tinted
## by the caller (modulate). An unknown name gives null.

const DIR := "res://assets/icons/keyline/"
## Icons drawn for the project in the same style where Keyline has none (palier 2: river, water, path).
const OWN_DIR := "res://assets/icons/traces/"
const OWN := ["river", "water", "path"]
const BOX := 24.0

## Every icon the interface uses; each has its file in DIR.
const NAMES := [
	# tool rail
	"move", "grid-2x2-plus", "wand-sparkles", "brush", "eraser", "paint-bucket", "droplet", "tree-deciduous",
	"paintbrush", "square-dashed", "person-standing", "layers",
	# menu dock
	"map", "dna", "users", "coins", "scroll", "bug",
	# top of the screen, world menu
	"sun", "moon", "pause", "play", "sliders-horizontal", "bell", "undo", "redo", "chevron-down", "chevron-left",
	"chevron-right", "chevron-up", "plus", "minus", "folder-open", "save",
	# layers, races, selection, windows, sheet
	"folder-plus", "eye", "eye-off", "lock", "unlock", "copy", "layers-merge", "bin", "dice-5", "user-minus",
	"rotate-ccw", "rotate-cw", "x", "locate-fixed",
	# adventurers' screens
	"sprout", "map-pin", "flag", "messages", "swords", "clock", "face-smile", "calendar", "star", "camera", "search",
	"log-out",
]

## The ids the adventurers' screens used before Keyline (LineIcons), and their Keyline icon.
const LEGACY := {
	"sprout": "sprout", "pin": "map-pin", "flag": "flag", "meet": "messages", "sword": "swords", "clock": "clock",
	"mood": "face-smile", "cal": "calendar", "star": "star", "coin": "coins", "camera": "camera", "close": "x",
	"search": "search", "sliders": "sliders-horizontal", "chev": "chevron-right", "up": "chevron-up",
	"down": "chevron-down", "logout": "log-out", "sun": "sun", "moon": "moon", "pause": "pause", "play": "play",
	"people": "users",
}

static var _cache := {}


## The icon `name` rasterised for a `side` × `side` box drawn at `scale` (the screen's content scale), or null.
static func texture(name: String, side: float, scale := 1.0) -> Texture2D:
	var px := maxi(1, roundi(side * scale))
	var key := "%s@%d" % [name, px]
	if _cache.has(key):
		return _cache[key]
	if not name in NAMES and not name in OWN:
		return null
	var svg := FileAccess.get_file_as_string((OWN_DIR if name in OWN else DIR) + name + ".svg")
	if svg.is_empty():
		return null
	var img := Image.new()
	if img.load_svg_from_string(svg, px / BOX) != OK:
		return null
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


## Drops the cached textures (at exit: static textures would leak their RIDs).
static func release() -> void:
	_cache.clear()
