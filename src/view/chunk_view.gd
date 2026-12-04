class_name ChunkView
extends Sprite2D
## Displays one unlocked chunk with the ground shader. Reads ChunkData; never modifies it.

const GROUND_SHADER := preload("res://src/view/shaders/ground_flat.gdshader")


func setup(chunk: ChunkData, registry: GroundTypeRegistry) -> void:
	centered = false
	position = Vector2(chunk.coord * WorldData.CHUNK_SIZE)
	scale = Vector2.ONE * WorldData.TEXEL_SIZE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var tex0 := ImageTexture.create_from_image(chunk.ground[0])
	var tex1 := ImageTexture.create_from_image(chunk.ground[1])
	texture = tex0
	var colors := PackedColorArray()
	for i in ChunkData.MAX_PALETTE:
		colors.append(registry.color_of(chunk.palette[i]) if i < chunk.palette.size() else Color.BLACK)
	var mat := ShaderMaterial.new()
	mat.shader = GROUND_SHADER
	mat.set_shader_parameter("ground0", tex0)
	mat.set_shader_parameter("ground1", tex1)
	mat.set_shader_parameter("palette_colors", colors)
	mat.set_shader_parameter("grid_cells", float(WorldView.GRID_CELLS_PER_CHUNK))
	material = mat
