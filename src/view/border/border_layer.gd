class_name BorderLayer
extends Node2D
## The world rectangle drawn with one of the border shaders, which reads the chunk mask (ADR-0021). EdgeFog and
## CloudShadows are the two used above the decor and the characters.

var rect := Rect2()


func _init(shader: Shader) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	material = mat


func bind(mask: BorderMask, world_rect: Rect2) -> void:
	var mat := material as ShaderMaterial
	mat.set_shader_parameter("mask", mask.texture())
	mat.set_shader_parameter("chunk_size", float(WorldData.CHUNK_SIZE))
	mat.set_shader_parameter("max_chunks", WorldData.MAX_CHUNKS)
	rect = world_rect
	queue_redraw()


func shader_material() -> ShaderMaterial:
	return material as ShaderMaterial


func _draw() -> void:
	draw_rect(rect, Color.WHITE)
