class_name ChunkView
extends Sprite2D
## Displays one unlocked chunk with the procedural ground shader (ADR-0012), from the combined result of its
## layers rendered by the ChunkCompositor (ADR-0013). Reads the world; never modifies it.

const GROUND_SHADER := preload("res://src/view/shaders/ground.gdshader")

const SAND := "sable_fin"

static var _white: ImageTexture
static var _default_details: DetailTypeRegistry

var coord: Vector2i
var _compositor: ChunkCompositor
var _details: DetailTypeRegistry


## details: the detail catalogue (the default file when null).
func setup(_world: WorldData, c: Vector2i, compositor: ChunkCompositor, registry: GroundTypeRegistry, grid_everywhere: bool,
		details: DetailTypeRegistry = null, heights: HeightTextures = null) -> void:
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
	if heights != null:
		mat.set_shader_parameter("height_tex", heights.texture_of(c))
	material = mat
	if details == null:
		if _default_details == null:
			_default_details = DetailTypeRegistry.new()
			_default_details.load_from_file(DetailTypeRegistry.DEFAULT_PATH)
		details = _default_details
	_details = details
	refresh(registry)


## Reloads the palette uniforms of the combined result (vierge always in slot 0): ground types with how they
## receive marks, and the detail kinds of the 8 combined details slots, in drawing order (ADR-0014).
func refresh(registry: GroundTypeRegistry) -> void:
	var palette := _compositor.result_palette(coord)
	var ids := registry.ids()
	var colors := PackedColorArray()
	var motifs := PackedInt32Array()
	var params: Array[Vector4] = []
	var tints := PackedFloat32Array()
	var seeds := PackedFloat32Array()
	var marks: Array[Vector4] = []
	var shadows := PackedColorArray()
	for i in ChunkData.MAX_PALETTE:
		var id := palette[i] if i < palette.size() else ""
		if id == GroundTypeRegistry.DEFAULT_GROUND_ID:
			id = SAND # nothing painted: the bare sand (ADR-0022 §3)
		var def := registry.get_def(id)
		var tex: GroundTexture = def.texture if def != null else GroundTexture.new()
		var m: GroundMarks = def.marks if def != null else GroundMarks.default_marks()
		colors.append(registry.color_of(id) if not id.is_empty() else Color.BLACK)
		motifs.append(tex.motif)
		params.append(tex.params())
		tints.append(tex.teinte)
		seeds.append(float(maxi(ids.find(id), 0)))
		marks.append(m.params())
		shadows.append(m.shadow)
	material.set_shader_parameter("palette_colors", colors)
	material.set_shader_parameter("motifs", motifs)
	material.set_shader_parameter("tex_params", params)
	material.set_shader_parameter("tex_tint", tints)
	material.set_shader_parameter("type_seeds", seeds)
	material.set_shader_parameter("vierge_slot", 0)
	material.set_shader_parameter("tex_marks", marks)
	material.set_shader_parameter("mark_shadow", shadows)
	_set_detail_uniforms(_compositor.result_detail_palette(coord))


func set_grid_everywhere(on: bool) -> void:
	material.set_shader_parameter("grid_everywhere", on)


## Motif (-1: empty slot), quantity and size of the detail kind of each combined details slot, and the slots
## sorted in drawing order (marks pressed into the ground first, then plants and objects).
func _set_detail_uniforms(detail_palette: PackedStringArray) -> void:
	var motif := PackedInt32Array([-1, -1, -1, -1, -1, -1, -1, -1])
	var quantite := PackedFloat32Array([1, 1, 1, 1, 1, 1, 1, 1])
	var taille := PackedFloat32Array([1, 1, 1, 1, 1, 1, 1, 1])
	var order: Array[int] = []
	for s in detail_palette.size():
		var d := _details.get_def(detail_palette[s])
		if d == null:
			continue
		motif[s] = d.motif
		quantite[s] = d.quantite
		taille[s] = d.taille
		order.append(s)
	order.sort_custom(func(a: int, b: int): return DetailTypeDef.DRAW_ORDER.find(motif[a]) < DetailTypeDef.DRAW_ORDER.find(motif[b]))
	var slots := PackedInt32Array([-1, -1, -1, -1, -1, -1, -1, -1])
	for i in order.size():
		slots[i] = order[i]
	material.set_shader_parameter("detail_motif", motif)
	material.set_shader_parameter("detail_quantite", quantite)
	material.set_shader_parameter("detail_taille", taille)
	material.set_shader_parameter("detail_order", slots)
