class_name CloudShadows
extends BorderLayer
## Cloud shadows drifting over the unlocked terrain (ADR-0021 §4). Same z_index as EdgeFog, added before it.

const SHADER := preload("res://src/view/shaders/cloud_shadows.gdshader")


func _init() -> void:
	super(SHADER)
	z_index = EdgeFog.Z
