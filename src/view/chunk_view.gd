class_name ChunkView
extends Sprite2D
## Displays one unlocked chunk with the procedural ground shader (ADR-0012), from the combined result of its
## layers rendered by the ChunkCompositor (ADR-0013). Reads the world; never modifies it.

const GROUND_SHADER := preload("res://src/view/shaders/ground.gdshader")

static var _white: ImageTexture
static var _default_details: DetailTypeRegistry

var coord: Vector2i
var _compositor: ChunkCompositor


## details: the detail kinds drawn on the details band (the default file when null).
func setup(_world: WorldData, c: Vector2i, compositor: ChunkCompositor, registry: GroundTypeRegistry, grid_everywhere: bool,
		details: DetailTypeRegistry = null) -> void:
	coord = c
	_compositor = compositor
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
	mat.set_shader_parameter("result", compositor.result_texture(c))
	mat.set_shader_parameter("result_nearest", compositor.result_texture(c)) # details: never interpolated
	material = mat
	_set_detail_uniforms(details)
	refresh(registry)


## Reloads the palette uniforms of the combined result (vierge always in slot 0).
func refresh(registry: GroundTypeRegistry) -> void:
	var palette := _compositor.result_palette(coord)
	var ids := registry.ids()
	var colors := PackedColorArray()
	var motifs := PackedInt32Array()
	var params: Array[Vector4] = []
	var tints := PackedFloat32Array()
	var seeds := PackedFloat32Array()
	for i in ChunkData.MAX_PALETTE:
		var id := palette[i] if i < palette.size() else ""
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
	material.set_shader_parameter("vierge_slot", 0)


func set_grid_everywhere(on: bool) -> void:
	material.set_shader_parameter("grid_everywhere", on)


## Motif (-1: empty channel), quantity and size of the detail kind of each channel (ADR-0013).
func _set_detail_uniforms(details: DetailTypeRegistry) -> void:
	if details == null:
		if _default_details == null:
			_default_details = DetailTypeRegistry.new()
			_default_details.load_from_file(DetailTypeRegistry.DEFAULT_PATH)
		details = _default_details
	var motif := PackedInt32Array([-1, -1, -1, -1])
	var quantite := PackedFloat32Array([0, 0, 0, 0])
	var taille := PackedFloat32Array([1, 1, 1, 1])
	for d in details.defs():
		motif[d.channel] = d.motif
		quantite[d.channel] = d.quantite
		taille[d.channel] = d.taille
	material.set_shader_parameter("detail_motif", motif)
	material.set_shader_parameter("detail_quantite", quantite)
	material.set_shader_parameter("detail_taille", taille)
