class_name EdgeFog
extends BorderLayer
## The front layer of fog at the terrain edge, over the decor and the characters (ADR-0021 §3).

const SHADER := preload("res://src/view/shaders/border_fog.gdshader")
const Z := 10 # above the decor (1), the adventurers (8) and the characters (9); under the names (8 + 3)


func _init() -> void:
	super(SHADER)
	z_index = Z
