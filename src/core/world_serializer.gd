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


static func save_world(world: WorldData, dir_path: String) -> Error:
	var chunks_path := dir_path.path_join(CHUNKS_DIR)
	var err := DirAccess.make_dir_recursive_absolute(chunks_path)
	if err != OK:
		return err
	var chunk_entries := []
	var expected_files := {}
	for c in world.unlocked_coords():
		var chunk := world.get_chunk(c)
		chunk_entries.append({"x": c.x, "y": c.y, "palette": Array(chunk.palette)})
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
	var version := int(data["format_version"])
	if version > FORMAT_VERSION:
		return WorldLoadResult.failed(ERR_FUTURE % version)

	var result := WorldLoadResult.new()
	var world := WorldData.new()
	world.world_name = str(data["name"])
	world.world_seed = str(data["seed"]).to_int()
	var warned := {}
	for entry in data["chunks"]:
		if typeof(entry) != TYPE_DICTIONARY or not _has_fields(entry, ["x", "y", "palette"]):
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
		world.add_chunk(ChunkData.from_images(c, palette, images[0], images[1]))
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
	out = out.strip_edges()
	while out.begins_with(".") or out.ends_with(".") or out.begins_with(" ") or out.ends_with(" "):
		out = out.trim_prefix(".").trim_suffix(".").strip_edges()
	return "monde" if out.is_empty() else out


static func unique_dir_name(base: String, existing: PackedStringArray) -> String:
	if not existing.has(base):
		return base
	var n := 2
	while existing.has("%s %d" % [base, n]):
		n += 1
	return "%s %d" % [base, n]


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
