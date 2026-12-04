class_name WorldSerializer
extends RefCounted
## Readable save format: a folder with world.json + chunks/<x>_<y>_ground{0,1}.png (ADR-0004).

const FORMAT_VERSION := 1
const WORLDS_ROOT := "user://worlds"
const WORLD_FILE := "world.json"
const CHUNKS_DIR := "chunks"

const ERR_UNREADABLE := "Fichier world.json introuvable ou illisible."
const ERR_FUTURE := "Ce monde vient d'une version plus récente du jeu (format %d)."
const ERR_CHUNK := "Données du bloc (%d, %d) manquantes ou invalides."
const WARN_UNKNOWN_GROUND := "Type de sol inconnu : %s"
const MAX_DIR_NAME_LENGTH := 100
const RESERVED_NAMES := ["CON", "PRN", "AUX", "NUL",
	"COM1", "COM2", "COM3", "COM4", "COM5", "COM6", "COM7", "COM8", "COM9",
	"LPT1", "LPT2", "LPT3", "LPT4", "LPT5", "LPT6", "LPT7", "LPT8", "LPT9"]


static func save_world(world: WorldData, dir_path: String, _active_layer_id := -1) -> Error:
	var chunks_path := dir_path.path_join(CHUNKS_DIR)
	var err := DirAccess.make_dir_recursive_absolute(chunks_path)
	if err != OK:
		return err
	var chunk_entries := []
	var expected_files := {}
	for c in world.unlocked_coords():
		# Interim (palier 1b, tasks 2-7): only the bottom layer is saved, in format 1. Format 2 comes with task 8.
		var chunk := _v1_chunk(world, c)
		var entry := {"x": c.x, "y": c.y, "palette": Array(_rename(chunk.palette, ChunkData.TRANSPARENT, GroundTypeRegistry.DEFAULT_GROUND_ID))}
		if chunk.genere_intact:
			entry["genere_intact"] = true # optional field, absent = false (ADR-0008)
		chunk_entries.append(entry)
		for i in 2:
			var file_name := _chunk_file(c, i)
			expected_files[file_name] = true
			err = chunk.ground[i].save_png(chunks_path.path_join(file_name))
			if err != OK:
				return err
	var data := {
		"format_version": FORMAT_VERSION,
		"name": world.world_name,
		"seed": str(world.world_seed), # string: JSON numbers are floats and would lose precision
		"size_in_chunks": WorldData.MAX_CHUNKS,
		"chunks": chunk_entries,
	}
	var f := FileAccess.open(dir_path.path_join(WORLD_FILE), FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	# Remove files of chunks that are no longer unlocked.
	for file_name in DirAccess.get_files_at(chunks_path):
		if file_name.ends_with(".png") and not expected_files.has(file_name):
			DirAccess.remove_absolute(chunks_path.path_join(file_name))
	return OK


static func load_world(dir_path: String, registry: GroundTypeRegistry) -> WorldLoadResult:
	var json_path := dir_path.path_join(WORLD_FILE)
	if not FileAccess.file_exists(json_path):
		return WorldLoadResult.failed(ERR_UNREADABLE)
	var data = JSON.parse_string(FileAccess.get_file_as_string(json_path))
	if typeof(data) != TYPE_DICTIONARY or not _has_fields(data, ["format_version", "name", "seed", "chunks"]) \
			or typeof(data["chunks"]) != TYPE_ARRAY:
		return WorldLoadResult.failed(ERR_UNREADABLE)
	if not _is_number(data["format_version"]) or not (_is_number(data["seed"]) or typeof(data["seed"]) == TYPE_STRING):
		return WorldLoadResult.failed(ERR_UNREADABLE)
	var version := int(data["format_version"])
	if version > FORMAT_VERSION:
		return WorldLoadResult.failed(ERR_FUTURE % version)

	var result := WorldLoadResult.new()
	var world := WorldData.new()
	world.world_name = str(data["name"])
	world.world_seed = str(data["seed"]).to_int() if typeof(data["seed"]) == TYPE_STRING else int(data["seed"])
	var warned := {}
	var terrain := LayerData.new(world, world.new_layer_id(), "Terrain")
	for entry in data["chunks"]:
		if typeof(entry) != TYPE_DICTIONARY or not _has_fields(entry, ["x", "y", "palette"]) \
				or not _is_number(entry["x"]) or not _is_number(entry["y"]) or not _is_string_array(entry["palette"]):
			return WorldLoadResult.failed(ERR_UNREADABLE)
		if entry.has("genere_intact") and typeof(entry["genere_intact"]) != TYPE_BOOL:
			return WorldLoadResult.failed(ERR_UNREADABLE)
		var c := Vector2i(int(entry["x"]), int(entry["y"]))
		var palette := PackedStringArray(entry["palette"])
		var images: Array[Image] = []
		for i in 2:
			var img := _load_chunk_image(dir_path.path_join(CHUNKS_DIR).path_join(_chunk_file(c, i)))
			if img == null or not world.in_bounds(c) or palette.size() > ChunkData.MAX_PALETTE:
				return WorldLoadResult.failed(ERR_CHUNK % [c.x, c.y])
			images.append(img)
		for id in palette:
			if not registry.has(id) and not warned.has(id):
				warned[id] = true
				result.warnings.append(WARN_UNKNOWN_GROUND % id)
		world.add_unlocked(c)
		var chunk := ChunkData.from_images(c, _rename(palette, GroundTypeRegistry.DEFAULT_GROUND_ID, ChunkData.TRANSPARENT), images[0], images[1])
		chunk.genere_intact = entry.get("genere_intact", false)
		if not chunk.is_blank():
			terrain.set_chunk(chunk)
	world.set_stack([terrain] as Array[LayerData], [] as Array[LayerFolder])
	result.active_layer_id = terrain.id
	result.world = world
	return result


## Subfolders of root that contain a world.json, sorted.
static func list_worlds(root: String) -> PackedStringArray:
	var out := PackedStringArray()
	if not DirAccess.dir_exists_absolute(root):
		return out
	for sub in DirAccess.get_directories_at(root):
		if FileAccess.file_exists(root.path_join(sub).path_join(WORLD_FILE)):
			out.append(sub)
	out.sort()
	return out


static func sanitize_dir_name(world_name: String) -> String:
	var out := ""
	for ch in world_name:
		var code := ch.unicode_at(0)
		out += "_" if (code < 32 or "\\/:*?\"<>|".contains(ch)) else ch
	out = out.left(MAX_DIR_NAME_LENGTH).strip_edges()
	while out.begins_with(".") or out.ends_with(".") or out.begins_with(" ") or out.ends_with(" "):
		out = out.trim_prefix(".").trim_suffix(".").strip_edges()
	if out.get_slice(".", 0).to_upper() in RESERVED_NAMES:
		var dot := out.find(".")
		out = out + "_" if dot == -1 else out.insert(dot, "_")
	return "monde" if out.is_empty() else out


## Comparison ignores case: Windows file systems do.
static func unique_dir_name(base: String, existing: PackedStringArray) -> String:
	var taken := {}
	for e in existing:
		taken[e.to_lower()] = true
	if not taken.has(base.to_lower()):
		return base
	var n := 2
	while taken.has(("%s %d" % [base, n]).to_lower()):
		n += 1
	return "%s %d" % [base, n]


## Every subfolder of root, with or without a world.json.
static func existing_dir_names(root: String) -> PackedStringArray:
	if not DirAccess.dir_exists_absolute(root):
		return PackedStringArray()
	return DirAccess.get_directories_at(root)


static func _chunk_file(c: Vector2i, index: int) -> String:
	return "%d_%d_ground%d.png" % [c.x, c.y, index]


static func _load_chunk_image(path: String) -> Image:
	if not FileAccess.file_exists(path):
		return null
	var img := Image.load_from_file(path)
	if img == null:
		return null
	var n := WorldData.TEXELS_PER_CHUNK
	if img.get_size() != Vector2i(n, n):
		return null
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	return img


static func _has_fields(d: Dictionary, fields: Array) -> bool:
	for f in fields:
		if not d.has(f):
			return false
	return true


static func _is_number(v: Variant) -> bool:
	return typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT


static func _is_string_array(v: Variant) -> bool:
	if typeof(v) != TYPE_ARRAY:
		return false
	for item in v:
		if typeof(item) != TYPE_STRING:
			return false
	return true


static func _rename(palette: PackedStringArray, from: String, to: String) -> PackedStringArray:
	var out := palette.duplicate()
	var i := out.find(from)
	if i >= 0:
		out[i] = to
	return out


## Interim format-1 chunk: the bottom layer's chunk, or a fully transparent one.
static func _v1_chunk(world: WorldData, c: Vector2i) -> ChunkData:
	var chunk: ChunkData = null
	if not world.layers.is_empty():
		chunk = world.layers[0].get_chunk(c)
	return chunk if chunk != null else ChunkData.create_blank(c, ChunkData.TRANSPARENT)
