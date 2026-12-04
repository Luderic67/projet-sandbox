class_name WorldSerializer
extends RefCounted
## Readable save format (ADR-0004): a folder with world.json + layers/<id>/<x>_<y>_ground{0,1}.png and
## <x>_<y>_details.png (format 2, ADR-0013). Format 1 (chunks/<x>_<y>_ground{0,1}.png) is still read.

const FORMAT_VERSION := 2
const WORLDS_ROOT := "user://worlds"
const WORLD_FILE := "world.json"
const CHUNKS_DIR := "chunks" # format 1
const LAYERS_DIR := "layers"

const ERR_UNREADABLE := "Fichier world.json introuvable ou illisible."
const ERR_FUTURE := "Ce monde vient d'une version plus récente du jeu (format %d)."
const ERR_CHUNK := "Données du bloc (%d, %d) manquantes ou invalides."
const WARN_UNKNOWN_GROUND := "Type de sol inconnu : %s"
const MAX_DIR_NAME_LENGTH := 100
const RESERVED_NAMES := ["CON", "PRN", "AUX", "NUL",
	"COM1", "COM2", "COM3", "COM4", "COM5", "COM6", "COM7", "COM8", "COM9",
	"LPT1", "LPT2", "LPT3", "LPT4", "LPT5", "LPT6", "LPT7", "LPT8", "LPT9"]


static func save_world(world: WorldData, dir_path: String, active_layer_id := -1) -> Error:
	var layers_path := dir_path.path_join(LAYERS_DIR)
	var err := DirAccess.make_dir_recursive_absolute(layers_path)
	if err != OK:
		return err
	var unlocked := []
	for c in world.unlocked_coords():
		unlocked.append([c.x, c.y])
	var folders := []
	for fo in world.folders:
		folders.append({"id": fo.id, "name": fo.name, "visible": fo.visible, "locked": fo.locked, "collapsed": fo.collapsed})
	var layer_entries := []
	var expected_dirs := {}
	for l in world.layers:
		var lpath := layers_path.path_join(str(l.id))
		err = DirAccess.make_dir_recursive_absolute(lpath)
		if err != OK:
			return err
		expected_dirs[str(l.id)] = true
		var expected_files := {}
		var chunk_entries := []
		for c in l.chunk_coords():
			if not world.is_unlocked(c):
				continue # a layer only holds unlocked chunks
			var chunk := l.get_chunk(c)
			var entry := {"x": c.x, "y": c.y, "palette": Array(chunk.palette)}
			if chunk.genere_intact:
				entry["genere_intact"] = true # optional fields, absent = false (ADR-0008)
			var images: Array[Image] = [chunk.ground[0], chunk.ground[1]]
			var names: Array[String] = [_chunk_file(c, 0), _chunk_file(c, 1)]
			var details := l.get_details(c)
			if details != null:
				entry["details"] = true
				images.append(details)
				names.append(_details_file(c))
			for i in images.size():
				expected_files[names[i]] = true
				err = images[i].save_png(lpath.path_join(names[i]))
				if err != OK:
					return err
			chunk_entries.append(entry)
		layer_entries.append({"id": l.id, "name": l.name, "visible": l.visible, "locked": l.locked,
			"opacity": l.opacity, "folder": l.folder_id, "chunks": chunk_entries})
		_remove_files_except(lpath, expected_files)
	var data := {
		"format_version": FORMAT_VERSION,
		"name": world.world_name,
		"seed": str(world.world_seed), # string: JSON numbers are floats and would lose precision
		"size_in_chunks": WorldData.MAX_CHUNKS,
		"unlocked": unlocked,
		"active_layer": active_layer_id,
		"folders": folders,
		"layers": layer_entries,
	}
	var f := FileAccess.open(dir_path.path_join(WORLD_FILE), FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	# Layers no longer in the world, and the format-1 chunks folder, are removed.
	for sub in DirAccess.get_directories_at(layers_path):
		if not expected_dirs.has(sub):
			_remove_dir(layers_path.path_join(sub))
	if DirAccess.dir_exists_absolute(dir_path.path_join(CHUNKS_DIR)):
		_remove_dir(dir_path.path_join(CHUNKS_DIR))
	return OK


static func load_world(dir_path: String, registry: GroundTypeRegistry) -> WorldLoadResult:
	var json_path := dir_path.path_join(WORLD_FILE)
	if not FileAccess.file_exists(json_path):
		return WorldLoadResult.failed(ERR_UNREADABLE)
	var data = JSON.parse_string(FileAccess.get_file_as_string(json_path))
	if typeof(data) != TYPE_DICTIONARY or not _has_fields(data, ["format_version", "name", "seed"]):
		return WorldLoadResult.failed(ERR_UNREADABLE)
	if not _is_number(data["format_version"]) or not (_is_number(data["seed"]) or typeof(data["seed"]) == TYPE_STRING):
		return WorldLoadResult.failed(ERR_UNREADABLE)
	var version := int(data["format_version"])
	if version > FORMAT_VERSION:
		return WorldLoadResult.failed(ERR_FUTURE % version)
	var world := WorldData.new()
	world.world_name = str(data["name"])
	world.world_seed = str(data["seed"]).to_int() if typeof(data["seed"]) == TYPE_STRING else int(data["seed"])
	if version <= 1:
		return _load_v1(data, dir_path, world, registry)
	return _load_v2(data, dir_path, world, registry)


## Format 1 (palier 1): one set of chunks becomes the layer "Terrain" (id 1); chunks that are 100 % vierge
## are not stored, vierge becomes transparent (ADR-0013).
static func _load_v1(data: Dictionary, dir_path: String, world: WorldData, registry: GroundTypeRegistry) -> WorldLoadResult:
	if typeof(data.get("chunks")) != TYPE_ARRAY:
		return WorldLoadResult.failed(ERR_UNREADABLE)
	var result := WorldLoadResult.new()
	var warned := {}
	var terrain := LayerData.new(world, world.new_layer_id(), "Terrain")
	for entry in data["chunks"]:
		if not _valid_chunk_entry(entry):
			return WorldLoadResult.failed(ERR_UNREADABLE)
		var c := Vector2i(int(entry["x"]), int(entry["y"]))
		var palette := PackedStringArray(entry["palette"])
		var images: Array[Image] = []
		for i in 2:
			var img := _load_chunk_image(dir_path.path_join(CHUNKS_DIR).path_join(_chunk_file(c, i)))
			if img == null or not world.in_bounds(c) or palette.size() > ChunkData.MAX_PALETTE:
				return WorldLoadResult.failed(ERR_CHUNK % [c.x, c.y])
			images.append(img)
		_warn_unknown(palette, registry, warned, result)
		world.add_unlocked(c)
		var chunk := ChunkData.from_images(c, _rename(palette, GroundTypeRegistry.DEFAULT_GROUND_ID, ChunkData.TRANSPARENT), images[0], images[1])
		chunk.genere_intact = entry.get("genere_intact", false)
		if not chunk.is_blank():
			terrain.set_chunk(chunk)
	world.set_stack([terrain] as Array[LayerData], [] as Array[LayerFolder])
	result.active_layer_id = terrain.id
	result.world = world
	return result


static func _load_v2(data: Dictionary, dir_path: String, world: WorldData, registry: GroundTypeRegistry) -> WorldLoadResult:
	if typeof(data.get("unlocked")) != TYPE_ARRAY or typeof(data.get("layers")) != TYPE_ARRAY \
			or typeof(data.get("folders", [])) != TYPE_ARRAY or not _is_number(data.get("active_layer", -1)):
		return WorldLoadResult.failed(ERR_UNREADABLE)
	for pair in data["unlocked"]:
		if typeof(pair) != TYPE_ARRAY or pair.size() != 2 or not _is_number(pair[0]) or not _is_number(pair[1]):
			return WorldLoadResult.failed(ERR_UNREADABLE)
		var c := Vector2i(int(pair[0]), int(pair[1]))
		if not world.in_bounds(c):
			return WorldLoadResult.failed(ERR_UNREADABLE)
		world.add_unlocked(c)
	var folders: Array[LayerFolder] = []
	var max_folder := 0
	for e in data.get("folders", []):
		if typeof(e) != TYPE_DICTIONARY or not _is_number(e.get("id")) or typeof(e.get("name")) != TYPE_STRING \
				or not _optional_bools(e, ["visible", "locked", "collapsed"]):
			return WorldLoadResult.failed(ERR_UNREADABLE)
		var fo := LayerFolder.new()
		fo.id = int(e["id"])
		if fo.id < 1 or folders.any(func(x): return x.id == fo.id):
			return WorldLoadResult.failed(ERR_UNREADABLE)
		fo.name = e["name"]
		fo.visible = e.get("visible", true)
		fo.locked = e.get("locked", false)
		fo.collapsed = e.get("collapsed", false)
		folders.append(fo)
		max_folder = maxi(max_folder, fo.id)
	var result := WorldLoadResult.new()
	var warned := {}
	var layers: Array[LayerData] = []
	var max_layer := 0
	for e in data["layers"]:
		if typeof(e) != TYPE_DICTIONARY or not _is_number(e.get("id")) or typeof(e.get("name")) != TYPE_STRING \
				or not _is_number(e.get("opacity", 1.0)) or not _is_number(e.get("folder", -1)) \
				or typeof(e.get("chunks")) != TYPE_ARRAY or not _optional_bools(e, ["visible", "locked"]):
			return WorldLoadResult.failed(ERR_UNREADABLE)
		var id := int(e["id"])
		var folder := int(e.get("folder", -1))
		if id < 1 or layers.any(func(x): return x.id == id) \
				or (folder != -1 and not folders.any(func(x): return x.id == folder)):
			return WorldLoadResult.failed(ERR_UNREADABLE)
		var l := LayerData.new(world, id, e["name"])
		l.visible = e.get("visible", true)
		l.locked = e.get("locked", false)
		l.opacity = clampf(float(e.get("opacity", 1.0)), 0.0, 1.0)
		l.folder_id = folder
		var lpath := dir_path.path_join(LAYERS_DIR).path_join(str(id))
		for ce in e["chunks"]:
			if not _valid_chunk_entry(ce) or (ce.has("details") and typeof(ce["details"]) != TYPE_BOOL):
				return WorldLoadResult.failed(ERR_UNREADABLE)
			var c := Vector2i(int(ce["x"]), int(ce["y"]))
			var palette := PackedStringArray(ce["palette"])
			if not world.is_unlocked(c) or palette.size() > ChunkData.MAX_PALETTE or l.has_chunk(c):
				return WorldLoadResult.failed(ERR_CHUNK % [c.x, c.y])
			var images: Array[Image] = []
			for i in 2:
				var img := _load_chunk_image(lpath.path_join(_chunk_file(c, i)))
				if img == null:
					return WorldLoadResult.failed(ERR_CHUNK % [c.x, c.y])
				images.append(img)
			if ce.get("details", false):
				var det := _load_chunk_image(lpath.path_join(_details_file(c)))
				if det == null:
					return WorldLoadResult.failed(ERR_CHUNK % [c.x, c.y])
				l.set_details(c, det)
			_warn_unknown(palette, registry, warned, result)
			var chunk := ChunkData.from_images(c, palette, images[0], images[1])
			chunk.genere_intact = ce.get("genere_intact", false)
			l.set_chunk(chunk)
		layers.append(l)
		max_layer = maxi(max_layer, id)
	world.reserve_ids(max_layer, max_folder)
	world.set_stack(layers, folders)
	var active := int(data.get("active_layer", -1))
	result.active_layer_id = active if world.layer_by_id(active) != null else -1
	result.world = world
	return result


static func _valid_chunk_entry(entry) -> bool:
	return typeof(entry) == TYPE_DICTIONARY and _has_fields(entry, ["x", "y", "palette"]) \
		and _is_number(entry["x"]) and _is_number(entry["y"]) and _is_string_array(entry["palette"]) \
		and (not entry.has("genere_intact") or typeof(entry["genere_intact"]) == TYPE_BOOL)


static func _optional_bools(d: Dictionary, fields: Array) -> bool:
	for f in fields:
		if d.has(f) and typeof(d[f]) != TYPE_BOOL:
			return false
	return true


static func _warn_unknown(palette: PackedStringArray, registry: GroundTypeRegistry, warned: Dictionary,
		result: WorldLoadResult) -> void:
	for id in palette:
		if id != ChunkData.TRANSPARENT and not registry.has(id) and not warned.has(id):
			warned[id] = true
			result.warnings.append(WARN_UNKNOWN_GROUND % id)


static func _details_file(c: Vector2i) -> String:
	return "%d_%d_details.png" % [c.x, c.y]


## Removes the .png files of a folder that are not expected.
static func _remove_files_except(path: String, expected: Dictionary) -> void:
	for file_name in DirAccess.get_files_at(path):
		if file_name.ends_with(".png") and not expected.has(file_name):
			DirAccess.remove_absolute(path.path_join(file_name))


## Removes a folder and its files (one level of subfolders, as written by this serializer).
static func _remove_dir(path: String) -> void:
	for sub in DirAccess.get_directories_at(path):
		_remove_dir(path.path_join(sub))
	for file_name in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(file_name))
	DirAccess.remove_absolute(path)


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


