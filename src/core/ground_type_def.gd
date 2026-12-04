class_name GroundTypeDef
extends RefCounted
## One ground type, as described in data/ground_types.json (ADR-0005).

var id: String
var display_name: String
var base_color: Color
var priority: int


func _init(p_id := "", p_name := "", p_color := Color.BLACK, p_priority := 0) -> void:
	id = p_id
	display_name = p_name
	base_color = p_color
	priority = p_priority
