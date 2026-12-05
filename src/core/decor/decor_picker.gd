class_name DecorPicker
extends RefCounted
## Draws the next element to place (ADR-0015 §2): its type by the proportions of the checked types, then a random
## shape, a full-turn angle, the size ± 12 % and a colour shift scaled by the variation.

const SIZE_JITTER := 0.12
## Colour shift at variation 1: hue, saturation, value.
const ECART_MAX := Vector3(0.04, 0.25, 0.20)

var _rng := RandomNumberGenerator.new()


func _init(p_seed: int) -> void:
	_rng.seed = p_seed


## The next element, without id, at the origin. Null when no checked type has a positive proportion or is known.
func next(settings: DecorSettings, registry: DecorTypeRegistry) -> DecorItem:
	var total := 0.0
	for ch in settings.choices:
		if registry.has(ch["type"]) and float(ch["proportion"]) > 0.0:
			total += float(ch["proportion"])
	if total <= 0.0:
		return null
	var pick := _rng.randf() * total
	var chosen: Dictionary = {}
	for ch in settings.choices:
		if not registry.has(ch["type"]) or float(ch["proportion"]) <= 0.0:
			continue
		chosen = ch
		pick -= float(ch["proportion"])
		if pick < 0.0:
			break
	var def := registry.get_def(chosen["type"])
	var it := DecorItem.new()
	it.type_id = def.id
	it.forme = _rng.randi_range(0, def.formes - 1)
	it.angle = _rng.randf() * TAU
	it.taille = settings.taille * (1.0 + _rng.randf_range(-SIZE_JITTER, SIZE_JITTER))
	it.naturelle = chosen["naturelle"]
	it.couleur = chosen["couleur"]
	var v := settings.variation
	it.ecart = Vector3(_rng.randf_range(-1.0, 1.0) * ECART_MAX.x * v, _rng.randf_range(-1.0, 1.0) * ECART_MAX.y * v,
		_rng.randf_range(-1.0, 1.0) * ECART_MAX.z * v)
	return it


## A random float in [0, 1) from the same sequence (for the brush).
func rand() -> float:
	return _rng.randf()
