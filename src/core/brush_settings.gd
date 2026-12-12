class_name BrushSettings
extends RefCounted
## What a stroke or a fill writes (ADR-0013): a ground type and/or detail kinds, or what the eraser removes.

var mode := GroundBrush.Mode.PAINT
## "" = no ground (details only); ChunkData.TRANSPARENT = eraser.
var ground_id := ""
var diameter := 96.0
var hardness := 0.3
var strength := 0.45
## How fast the ground rises out of the water under the brush: index of HeightBrush.SPEEDS (ADR-0022).
var rise_speed := 1
## Detail kinds to paint (ids of data/detail_types.json).
var detail_ids := PackedStringArray()
## Distribution of the painted details: regular instead of natural.
var regular := false
## Eraser: removes the ground (paints transparent).
var erase_ground := true
## Eraser: detail kinds to remove.
var erase_ids := PackedStringArray()
## Eraser: removes decor elements (ADR-0015 §2), of the types listed in erase_decor_ids.
var erase_decor := false
var erase_decor_ids := PackedStringArray()
## The eraser also clears the natural trails (ADR-0020), on every layer.
var erase_wear := false


## Settings for a ground-only stroke or fill.
static func of(p_mode: int, p_ground_id: String, p_diameter := 96.0, p_hardness := 0.3, p_strength := 0.45) -> BrushSettings:
	var b := BrushSettings.new()
	b.mode = p_mode
	b.ground_id = p_ground_id
	b.diameter = p_diameter
	b.hardness = p_hardness
	b.strength = p_strength
	return b
