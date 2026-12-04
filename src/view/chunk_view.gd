class_name ChunkView
extends Sprite2D
## Displays one unlocked chunk with the procedural ground shader (ADR-0012). Reads the world; never modifies it.

const GROUND_SHADER := preload("res://src/view/shaders/ground.gdshader")

static var _white: ImageTexture

var coord: Vector2i
var _tex: Array[ImageTexture] = []
var _edge_signature := PackedByteArray()


func setup(world: WorldData, c: Vector2i, registry: GroundTypeRegistry, grid_everywhere: bool) -> void:
	coord = c
	centered = false
	position = Vector2(c * WorldData.CHUNK_SIZE)
	if _white == null:
		var img := Image.create_empty(1, 1, false, Image.FORMAT_RGBA8)
		img.fill(Color.WHITE)
		_white = ImageTexture.create_from_image(img)
	texture = _white
	scale = Vector2.ONE * WorldData.CHUNK_SIZE
	var mat := ShaderMaterial.new()
	mat.shader = GROUND_SHADER
	mat.set_shader_parameter("grid_cells", float(WorldView.GRID_CELLS_PER_CHUNK))
	mat.set_shader_parameter("grid_everywhere", grid_everywhere)
	material = mat
	refresh(world, registry)


## Rebuilds the weight textures and palette uniforms. Returns true when the chunk's edges or palette
## changed (its neighbours must then rebuild their borders).
func refresh(world: WorldData, registry: GroundTypeRegistry) -> bool:
	# Interim (palier 1b, until task 9): shows the bottom layer, its transparent part as the slate.
	var layer := display_layer(world)
	var chunk := GroundTextureBuilder._chunk_or_blank(layer, coord)
	if chunk == null:
		return false
	var imgs := GroundTextureBuilder.build(layer, coord)
	if _tex.is_empty():
		_tex = [ImageTexture.create_from_image(imgs[0]), ImageTexture.create_from_image(imgs[1])]
		material.set_shader_parameter("ground0", _tex[0])
		material.set_shader_parameter("ground1", _tex[1])
	else:
		_tex[0].update(imgs[0])
		_tex[1].update(imgs[1])
	var ids := registry.ids()
	var colors := PackedColorArray()
	var motifs := PackedInt32Array()
	var params: Array[Vector4] = []
	var tints := PackedFloat32Array()
	var seeds := PackedFloat32Array()
	for i in ChunkData.MAX_PALETTE:
		var id := chunk.palette[i] if i < chunk.palette.size() else ""
		if id == ChunkData.TRANSPARENT:
			id = GroundTypeRegistry.DEFAULT_GROUND_ID
		var def := registry.get_def(id)
		var tex: GroundTexture = def.texture if def != null else GroundTexture.new()
		colors.append(registry.color_of(id) if not id.is_empty() else Color.BLACK)
		motifs.append(tex.motif)
		params.append(tex.params())
		tints.append(tex.teinte)
		seeds.append(float(maxi(ids.find(id), 0)))
	material.set_shader_parameter("palette_colors", colors)
	material.set_shader_parameter("motifs", motifs)
	material.set_shader_parameter("tex_params", params)
	material.set_shader_parameter("tex_tint", tints)
	material.set_shader_parameter("type_seeds", seeds)
	material.set_shader_parameter("vierge_slot", chunk.slot_of(ChunkData.TRANSPARENT))
	var sig := _signature(chunk)
	var changed := sig != _edge_signature
	_edge_signature = sig
	return changed


func set_grid_everywhere(on: bool) -> void:
	material.set_shader_parameter("grid_everywhere", on)


static func _signature(chunk: ChunkData) -> PackedByteArray:
	var n := WorldData.TEXELS_PER_CHUNK
	var out := ",".join(chunk.palette).to_utf8_buffer()
	for img in chunk.ground:
		for r in [Rect2i(0, 0, n, 1), Rect2i(0, n - 1, n, 1), Rect2i(0, 0, 1, n), Rect2i(n - 1, 0, 1, n)]:
			out.append_array(img.get_region(r).get_data())
	return out


## Interim (until task 9): the layer shown, the bottom one, or an empty one.
static func display_layer(world: WorldData) -> LayerData:
	return world.layers[0] if not world.layers.is_empty() else LayerData.new(world, -1, "")
