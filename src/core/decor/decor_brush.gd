class_name DecorBrush
extends RefCounted
## The decor brush (ADR-0015 §2): a stamp every quarter of the diameter along the stroke. Each stamp aims at
## densite × 0.7 × stamp area ÷ espacement² elements in its circle (0.7: the most that random packing reaches),
## and adds random points whose foot is on an unlocked chunk, at least espacement away from every element of the
## layer, until the stamp reaches its target.

const ATTEMPTS_PER_ELEMENT := 6
const EXTRA_ATTEMPTS := 4
## Elements per espacement² that random sequential packing reaches (disks of diameter espacement).
const JAMMING := 0.7

var _layer: LayerData
var _label: String
var _settings: DecorSettings
var _registry: DecorTypeRegistry
var _picker: DecorPicker
## Water, paths and bridges the brush skips (ADR-0020), null for none.
var space: TraceSpace
var _added: Array[DecorItem] = []
var _last := Vector2.INF
var _step := 1.0


func _init(layer: LayerData, p_label: String, settings: DecorSettings, registry: DecorTypeRegistry, picker: DecorPicker) -> void:
	_layer = layer
	_label = p_label
	_settings = settings
	_registry = registry
	_picker = picker
	_step = maxf(settings.diametre * 0.25, 4.0)


func stroke_to(pos: Vector2) -> void:
	if _last == Vector2.INF:
		_stamp(pos)
		_last = pos
		return
	var d := _last.distance_to(pos)
	if d < _step:
		return
	var n := int(d / _step)
	var dir := (pos - _last) / d
	for i in n:
		_last += dir * _step
		_stamp(_last)


## The command of the stroke (already applied), null when nothing was placed.
func finish() -> DecorEditCommand:
	if _added.is_empty():
		return null
	return DecorEditCommand.new(_layer, _label, [] as Array[DecorItem], _added)


func _stamp(center: Vector2) -> void:
	var radius := _settings.diametre * 0.5
	var target := _settings.densite * JAMMING * PI * radius * radius / (_settings.espacement * _settings.espacement)
	var wanted := target - _layer.decor.in_circle(center, radius).size()
	if wanted <= 0.0:
		return
	var count := floori(wanted)
	if _picker.rand() < wanted - count:
		count += 1
	var world := _layer.world()
	var attempts := count * ATTEMPTS_PER_ELEMENT + EXTRA_ATTEMPTS
	while count > 0 and attempts > 0:
		attempts -= 1
		var a := _picker.rand() * TAU
		var p := center + Vector2(cos(a), sin(a)) * radius * sqrt(_picker.rand())
		if not world.is_unlocked(WorldData.chunk_coord_at(p)) or _layer.decor.any_within(p, _settings.espacement):
			continue
		var it := _picker.next(_settings, _registry)
		if it == null:
			return
		if space != null:
			var def := _registry.get_def(it.type_id)
			if space.blocks_decor(p, def.pied * it.taille if def != null else 0.0):
				continue
		it.id = world.new_decor_id()
		it.pos = p
		_layer.add_decor(it)
		_added.append(it)
		count -= 1
