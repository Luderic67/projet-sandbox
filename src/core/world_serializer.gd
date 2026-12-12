class_name WorldSerializer
extends RefCounted
## Readable save format (ADR-0004): a folder with world.json + layers/<id>/<x>_<y>_ground{0,1}.png and
## <x>_<y>_details{0,1}.png and <x>_<y>_trace.png (format 3, ADR-0014). Formats 1 (chunks/<x>_<y>_ground{0,1}.png)
## and 2 (one <x>_<y>_details.png per chunk, a channel per kind) are still read and converted. Format 4 adds a
## "decors" list to each layer (ADR-0015 §5); older worlds open without decor. Format 5 adds the world's "races"
## (ADR-0016 §5); older worlds, or a format-5 world without races, open with the example races. Format 6 adds the
## "simulation" object (ADR-0017 §6); older worlds open with a server not yet opened.

## Format 8 adds height/<x>_<y>.png, one per unlocked chunk, the player's "water_choices" and the colour of the
## rivers (ADR-0022 §9); older worlds get their height from what is painted (LegacyWater).
const FORMAT_VERSION := 8
const WORLDS_ROOT := "user://worlds"
const WORLD_FILE := "world.json"
const CHUNKS_DIR := "chunks" # format 1
const LAYERS_DIR := "layers"

const ERR_UNREADABLE := "Fichier world.json introuvable ou illisible."
const ERR_FUTURE := "Ce monde vient d'une version plus récente du jeu (format %d)."
const ERR_CHUNK := "Données du bloc (%d, %d) manquantes ou invalides."
const WARN_UNKNOWN_GROUND := "Type de sol inconnu : %s"
const WARN_UNKNOWN_DECOR := "Type de décor inconnu : %s"
const WARN_UNKNOWN_TRACE := "Sorte de tracé inconnue : %s"
const WEAR_DIR := "sim/wear"
const HEIGHT_DIR := "height"
const WARN_UNKNOWN_VARIANT := "Variante de race inconnue : %s"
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
				entry["details"] = Array(details.palette)
				images.append(details.band(0))
				names.append(_details_file(c, 0))
				if details.palette.size() > 4:
					images.append(details.band(1))
					names.append(_details_file(c, 1))
				if details.trace != null:
					entry["trace"] = true
					images.append(details.trace)
					names.append(_trace_file(c))
			for i in images.size():
				expected_files[names[i]] = true
				err = images[i].save_png(lpath.path_join(names[i]))
				if err != OK:
					return err
			chunk_entries.append(entry)
		var traces := []
		for t in l.traces.all():
			var te := {"id": t.id, "type": t.type_id, "points": t.to_array()}
			if not t.colour_id.is_empty():
				te["couleur"] = t.colour_id
			traces.append(te)
		layer_entries.append({"id": l.id, "name": l.name, "visible": l.visible, "locked": l.locked,
			"opacity": l.opacity, "folder": l.folder_id, "chunks": chunk_entries, "decors": _decor_entries(l),
			"traces": traces})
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
		"races": world.races.map(func(r: RaceDef): return r.to_dict()),
		"simulation": world.sim.to_dict(),
		"next_trace_id": world.next_trace_id(),
		"water_choices": world.water_choices.map(func(w: WaterChoice):
			return {"ancre": [w.anchor.x, w.anchor.y], "type": w.type_id, "couleur": w.colour_id}),
	}
	err = _save_wear(world, dir_path)
	if err != OK:
		return err
	err = _save_heights(world, dir_path)
	if err != OK:
		return err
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


## decor_registry: to warn about unknown decor types (none when null). race_parts: to warn about unknown race
## variants and give a missing part its first variant (neither when null).
static func load_world(dir_path: String, registry: GroundTypeRegistry,
		decor_registry: DecorTypeRegistry = null, race_parts: RacePartRegistry = null,
		trace_registry: TraceTypeRegistry = null) -> WorldLoadResult:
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
	var result: WorldLoadResult
	var lakes := {} # Vector2i -> Image, the painted lakes of format 7
	if version <= 1:
		result = _load_v1(data, dir_path, world, registry)
	else:
		result = _load_v2(data, dir_path, world, registry, version, decor_registry, trace_registry, lakes)
	if result.world != null:
		if version < 8:
			LegacyWater.migrate(world, lakes, WaterCatalog.load_default())
		else:
			var err := _load_heights(data, dir_path, world)
			if not err.is_empty():
				return WorldLoadResult.failed(err)
	if result.world != null and not _load_races(data, version, result, race_parts):
		return WorldLoadResult.failed(ERR_UNREADABLE)
	if result.world != null:
		var sim = data.get("simulation") if version >= 6 else null
		result.world.sim = SimState.from_dict(sim) if sim is Dictionary else SimState.new()
		if version >= 7:
			_load_wear(result.world, dir_path)
	return result


## Format 5: the races of the world; before (or none listed), the example races. An entry that is not a dictionary,
## or has no id or no nom, makes the world unreadable (false).
static func _load_races(data: Dictionary, version: int, result: WorldLoadResult, race_parts: RacePartRegistry) -> bool:
	var world := result.world
	var entries = data.get("races", []) if version >= 5 else []
	if typeof(entries) != TYPE_ARRAY:
		return false
	var races: Array[RaceDef] = []
	var ids := {}
	var warned := {}
	for e in entries:
		if typeof(e) != TYPE_DICTIONARY or not _is_number(e.get("id")) or typeof(e.get("nom")) != TYPE_STRING:
			return false
		var r := RaceDef.from_dict(e)
		if r.id < 1 or ids.has(r.id) or r.name.strip_edges().is_empty():
			return false
		ids[r.id] = true
		if race_parts != null:
			for part in race_parts.part_ids():
				if not r.permis.has(part):
					r.permis[part] = PackedStringArray([race_parts.variant_ids(part)[0]])
				for v in r.permis[part]:
					if not race_parts.has_variant(part, v) and not warned.has(v):
						warned[v] = true
						result.warnings.append(WARN_UNKNOWN_VARIANT % v)
		races.append(r)
	if races.is_empty():
		races = RaceDef.examples()
	for r in races:
		world.reserve_race_ids(r.id)
	world.races = races
	return true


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
		_warn_unknown(_migrate(palette), registry, warned, result)
		world.add_unlocked(c)
		var chunk := ChunkData.from_images(c, _migrate(_rename(palette, GroundTypeRegistry.DEFAULT_GROUND_ID, ChunkData.TRANSPARENT)),
			images[0], images[1])
		chunk.genere_intact = entry.get("genere_intact", false)
		if not chunk.is_blank():
			terrain.set_chunk(chunk)
	world.set_stack([terrain] as Array[LayerData], [] as Array[LayerFolder])
	result.active_layer_id = terrain.id
	result.world = world
	return result


static func _load_v2(data: Dictionary, dir_path: String, world: WorldData, registry: GroundTypeRegistry,
		version: int, decor_registry: DecorTypeRegistry, trace_registry: TraceTypeRegistry, lakes: Dictionary) -> WorldLoadResult:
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
	var max_decor := 0
	var decor_ids := {}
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
			if not _valid_chunk_entry(ce) or not _valid_details_entry(ce, version):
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
			if version >= 3 and ce.has("details"):
				var det := _load_details_v3(ce, lpath, c)
				if det == null:
					return WorldLoadResult.failed(ERR_CHUNK % [c.x, c.y])
				l.set_details(c, det)
			elif ce.get("details", false):
				var det := _load_chunk_image(lpath.path_join("%d_%d_details.png" % [c.x, c.y]))
				if det == null:
					return WorldLoadResult.failed(ERR_CHUNK % [c.x, c.y])
				l.set_details(c, _details_from_v2(det))
			if version < 3:
				palette = _migrate(palette)
			_warn_unknown(palette, registry, warned, result)
			var chunk := ChunkData.from_images(c, palette, images[0], images[1])
			chunk.genere_intact = ce.get("genere_intact", false)
			l.set_chunk(chunk)
		if version >= 4:
			var decors = e.get("decors", [])
			if typeof(decors) != TYPE_ARRAY:
				return WorldLoadResult.failed(ERR_UNREADABLE)
			for de in decors:
				var it := _decor_from_entry(de)
				if it == null or decor_ids.has(it.id):
					return WorldLoadResult.failed(ERR_UNREADABLE)
				decor_ids[it.id] = true
				max_decor = maxi(max_decor, it.id)
				if decor_registry != null and not decor_registry.has(it.type_id) and not warned.has("decor:" + it.type_id):
					warned["decor:" + it.type_id] = true
					result.warnings.append(WARN_UNKNOWN_DECOR % it.type_id)
				l.decor.add(it)
		if version >= 7:
			var err_traces := _load_traces(e, l, trace_registry, warned, result)
			if not err_traces.is_empty():
				return WorldLoadResult.failed(err_traces)
		if version == 7:
			var water = e.get("water", [])
			if typeof(water) != TYPE_ARRAY:
				return WorldLoadResult.failed(ERR_UNREADABLE)
			for pair in water:
				if typeof(pair) != TYPE_ARRAY or pair.size() != 2 or not _is_number(pair[0]) or not _is_number(pair[1]):
					return WorldLoadResult.failed(ERR_UNREADABLE)
				var wc := Vector2i(int(pair[0]), int(pair[1]))
				var img := _load_l8(lpath.path_join(_water_file(wc)), WorldData.TEXELS_PER_CHUNK)
				if img == null or not world.is_unlocked(wc):
					return WorldLoadResult.failed(ERR_CHUNK % [wc.x, wc.y])
				lakes[wc] = img if not lakes.has(wc) else _lighter(lakes[wc], img)
		layers.append(l)
		max_layer = maxi(max_layer, id)
	world.reserve_ids(max_layer, max_folder)
	world.reserve_decor_ids(max_decor)
	if version >= 7:
		world.reserve_trace_ids(int(data.get("next_trace_id", 1)) - 1)
		for l in layers:
			for t in l.traces.all():
				world.reserve_trace_ids(t.id)
	world.set_stack(layers, folders)
	var active := int(data.get("active_layer", -1))
	result.active_layer_id = active if world.layer_by_id(active) != null else -1
	result.world = world
	return result


## {"id", "type", "x", "y", "forme", "taille", "angle" (degrees), "couleur": "naturelle" | "#rrggbb",
## "ecart": [t, s, v], "opacite" (omitted at 1)}.
static func _decor_entries(l: LayerData) -> Array:
	var out := []
	for it in l.decor.all():
		var e := {"id": it.id, "type": it.type_id, "x": it.pos.x, "y": it.pos.y, "forme": it.forme,
			"taille": it.taille, "angle": rad_to_deg(it.angle),
			"couleur": "naturelle" if it.naturelle else "#" + it.couleur.to_html(false),
			"ecart": [it.ecart.x, it.ecart.y, it.ecart.z]}
		if not is_equal_approx(it.opacite, 1.0):
			e["opacite"] = it.opacite
		out.append(e)
	return out


## The element an entry describes, null when the entry is invalid. An unknown type is kept.
static func _decor_from_entry(e: Variant) -> DecorItem:
	if typeof(e) != TYPE_DICTIONARY or not _has_fields(e, ["id", "type", "x", "y", "forme", "taille", "angle", "couleur", "ecart"]):
		return null
	for k in ["id", "x", "y", "forme", "taille", "angle"]:
		if not _is_number(e[k]):
			return null
	if typeof(e["type"]) != TYPE_STRING or (e["type"] as String).is_empty() or typeof(e["couleur"]) != TYPE_STRING \
			or not _is_number(e.get("opacite", 1.0)) or typeof(e["ecart"]) != TYPE_ARRAY or e["ecart"].size() != 3 \
			or not (e["ecart"] as Array).all(_is_number) or int(e["id"]) < 1 or int(e["forme"]) < 0:
		return null
	var couleur: String = e["couleur"]
	if couleur != "naturelle" and not (couleur.length() == 7 and couleur.begins_with("#") and Color.html_is_valid(couleur)):
		return null
	var it := DecorItem.new()
	it.id = int(e["id"])
	it.type_id = e["type"]
	it.pos = Vector2(float(e["x"]), float(e["y"]))
	it.forme = int(e["forme"])
	it.taille = float(e["taille"])
	it.angle = fposmod(deg_to_rad(float(e["angle"])), TAU)
	it.naturelle = couleur == "naturelle"
	if not it.naturelle:
		it.couleur = Color.html(couleur)
	it.ecart = Vector3(float(e["ecart"][0]), float(e["ecart"][1]), float(e["ecart"][2]))
	it.opacite = clampf(float(e.get("opacite", 1.0)), 0.0, 1.0)
	return it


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


static func _details_file(c: Vector2i, band: int) -> String:
	return "%d_%d_details%d.png" % [c.x, c.y, band]


static func _trace_file(c: Vector2i) -> String:
	return "%d_%d_trace.png" % [c.x, c.y]


## Format 3: "details" is the list of detail ids (8 at most), "trace" an optional boolean. Format 2: a boolean.
static func _valid_details_entry(ce: Dictionary, version: int) -> bool:
	if not ce.has("details"):
		return not ce.has("trace")
	if version < 3:
		return typeof(ce["details"]) == TYPE_BOOL
	return _is_string_array(ce["details"]) and (ce["details"] as Array).size() <= DetailChunk.MAX_SLOTS \
		and (not ce.has("trace") or typeof(ce["trace"]) == TYPE_BOOL)


static func _load_details_v3(ce: Dictionary, lpath: String, c: Vector2i) -> DetailChunk:
	var palette := PackedStringArray(ce["details"])
	var d := DetailChunk.create()
	d.palette = palette
	for b in (2 if palette.size() > 4 else 1):
		var img := _load_chunk_image(lpath.path_join(_details_file(c, b)))
		if img == null or img.get_size() != Vector2i(DetailChunk.N, DetailChunk.N):
			return null
		d.image.blit_rect(img, Rect2i(0, 0, DetailChunk.N, DetailChunk.N), Vector2i(0, b * DetailChunk.N))
	if ce.get("trace", false):
		d.trace = _load_chunk_image(lpath.path_join(_trace_file(c)))
		if d.trace == null or d.trace.get_size() != Vector2i(DetailChunk.N, DetailChunk.N):
			return null
	return d


## Format 2 details (channels 0-2: small grass, flowers, pebbles; ADR-0013) as a details palette (ADR-0014 §6).
static func _details_from_v2(img: Image) -> DetailChunk:
	var bytes := img.get_data()
	for i in range(3, bytes.size(), 4):
		bytes[i] = 0 # channel 3 was never used
	var d := DetailChunk.create()
	d.palette = PackedStringArray(["petites_herbes", "fleurs", "cailloux"])
	d.image.blit_rect(Image.create_from_data(DetailChunk.N, DetailChunk.N, false, Image.FORMAT_RGBA8, bytes),
		Rect2i(0, 0, DetailChunk.N, DetailChunk.N), Vector2i.ZERO)
	d.free_unused()
	return d


## Ground ids renamed in palier 1c (ADR-0014 §1).
static func _migrate(palette: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray()
	for id in palette:
		out.append(GroundTypeRegistry.migrate_id(id))
	return out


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


## Traces of a layer entry (format 7). Unknown sorts are skipped with a warning; malformed ones make the world
## unreadable (returns the error, "" when fine).
static func _load_traces(e: Dictionary, l: LayerData, trace_registry: TraceTypeRegistry, warned: Dictionary,
		result: WorldLoadResult) -> String:
	var list = e.get("traces", [])
	if typeof(list) != TYPE_ARRAY:
		return ERR_UNREADABLE
	for te in list:
		if typeof(te) != TYPE_DICTIONARY or not _is_number(te.get("id")) or typeof(te.get("type")) != TYPE_STRING \
				or typeof(te.get("points")) != TYPE_ARRAY:
			return ERR_UNREADABLE
		var t := Trace.from_array(int(te["id"]), te["type"], te["points"])
		if t == null or t.id < 1 or l.traces.has(t.id):
			return ERR_UNREADABLE
		t.colour_id = str(te.get("couleur", ""))
		if trace_registry != null and not trace_registry.has(t.type_id):
			if not warned.has("trace:" + t.type_id):
				warned["trace:" + t.type_id] = true
				result.warnings.append(WARN_UNKNOWN_TRACE % t.type_id)
			continue
		l.traces.add(t)
	return ""


static func _water_file(c: Vector2i) -> String:
	return "%d_%d_water.png" % [c.x, c.y]


## The highest of two lake coverages.
static func _lighter(a: Image, b: Image) -> Image:
	var da := a.get_data()
	var db := b.get_data()
	for i in da.size():
		da[i] = maxi(da[i], db[i])
	return Image.create_from_data(a.get_width(), a.get_height(), false, Image.FORMAT_L8, da)


static func _save_heights(world: WorldData, dir_path: String) -> Error:
	var hpath := dir_path.path_join(HEIGHT_DIR)
	var err := DirAccess.make_dir_recursive_absolute(hpath)
	if err != OK:
		return err
	var expected := {}
	for c in world.unlocked_coords():
		var name := "%d_%d.png" % [c.x, c.y]
		expected[name] = true
		err = world.get_height(c).image().save_png(hpath.path_join(name))
		if err != OK:
			return err
	_remove_files_except(hpath, expected)
	return OK


## Returns the error, "" when fine.
static func _load_heights(data: Dictionary, dir_path: String, world: WorldData) -> String:
	for c in world.unlocked_coords():
		var img := _load_l8(dir_path.path_join(HEIGHT_DIR).path_join("%d_%d.png" % [c.x, c.y]), HeightChunk.N)
		if img == null:
			return ERR_CHUNK % [c.x, c.y]
		world.set_height(c, HeightChunk.from_bytes(c, img.get_data()))
	var list = data.get("water_choices", [])
	if typeof(list) != TYPE_ARRAY:
		return ERR_UNREADABLE
	var choices: Array[WaterChoice] = []
	for e in list:
		if typeof(e) != TYPE_DICTIONARY or typeof(e.get("ancre")) != TYPE_ARRAY or e["ancre"].size() != 2 \
				or not (e["ancre"] as Array).all(_is_number):
			return ERR_UNREADABLE
		choices.append(WaterChoice.make(Vector2(float(e["ancre"][0]), float(e["ancre"][1])),
				str(e.get("type", "")), str(e.get("couleur", ""))))
	world.water_choices = choices
	return ""


## The wear baked at the current game minute, one L8 image per chunk under sim/wear (ADR-0020 §7).
static func _save_wear(world: WorldData, dir_path: String) -> Error:
	var wpath := dir_path.path_join(WEAR_DIR)
	var wear := world.sim.wear
	var now := world.sim.clock.minutes
	var expected := {}
	var n := WearMap.PER_CHUNK
	for c in wear.chunk_coords():
		var bytes := wear.chunk_values(c, now)
		if bytes.count(0) == bytes.size():
			continue
		var err := DirAccess.make_dir_recursive_absolute(wpath)
		if err != OK:
			return err
		var name := "%d_%d.png" % [c.x, c.y]
		expected[name] = true
		err = Image.create_from_data(n, n, false, Image.FORMAT_L8, bytes).save_png(wpath.path_join(name))
		if err != OK:
			return err
	if DirAccess.dir_exists_absolute(wpath):
		_remove_files_except(wpath, expected)
	return OK


static func _load_wear(world: WorldData, dir_path: String) -> void:
	var wpath := dir_path.path_join(WEAR_DIR)
	if not DirAccess.dir_exists_absolute(wpath):
		return
	for name in DirAccess.get_files_at(wpath):
		var parts := name.get_basename().split("_")
		if not name.ends_with(".png") or parts.size() != 2 or not parts[0].is_valid_int() or not parts[1].is_valid_int():
			continue
		var img := _load_l8(wpath.path_join(name), WearMap.PER_CHUNK)
		if img != null:
			world.sim.wear.load_chunk(Vector2i(parts[0].to_int(), parts[1].to_int()), img.get_data(), world.sim.clock.minutes)


static func _load_l8(path: String, size: int) -> Image:
	if not FileAccess.file_exists(path):
		return null
	var img := Image.load_from_file(path)
	if img == null or img.get_size() != Vector2i(size, size):
		return null
	if img.get_format() != Image.FORMAT_L8:
		img.convert(Image.FORMAT_L8)
	return img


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


