class_name RaceRoller
extends RefCounted
## Draws an individual from its race and its number (ADR-0016 §1). Every trait has its own hash, so changing one
## rule of the race only changes the individuals it touches. Variants and colours use the highest score: each
## candidate scores fnv1a("graine|trait|candidat") and the highest wins (equal chances, stable under additions and
## removals). Size, phase and blink period come from fnv1a("graine|trait") / 2^32.

const FNV_OFFSET := 2166136261
const FNV_PRIME := 16777619


## FNV-1a, 32 bits, over the UTF-8 bytes of text (stable across Godot versions, unlike hash()).
static func fnv1a(text: String) -> int:
	var h := FNV_OFFSET
	for b in text.to_utf8_buffer():
		h = ((h ^ b) * FNV_PRIME) & 0xFFFFFFFF
	return h


static func look(race: RaceDef, graine: int, parts: RacePartRegistry) -> IndividualLook:
	var l := IndividualLook.new()
	l.peau = _pick_color(race.peaux, graine, "peau")
	l.cheveux = _pick_color(race.cheveux, graine, "cheveux")
	l.tenue = _pick_color(race.tenues, graine, "tenue")
	for part in parts.part_ids():
		var known := PackedStringArray()
		for v in race.permis.get(part, PackedStringArray()):
			if parts.has_variant(part, v):
				known.append(v)
		if known.is_empty():
			known.append(parts.variant_ids(part)[0])
		l.variants[part] = _best(known, graine, part)
	l.size = 1.0 + (2.0 * _unit(graine, "taille") - 1.0) * race.ecart
	l.phase = _unit(graine, "phase")
	l.blink_period = 2.5 + 3.5 * _unit(graine, "clignement")
	return l


## The mark above the head, from the foot, in units: 2 above the top of the skull (ears and horns not counted).
static func head_anchor(race: RaceDef, l: IndividualLook) -> Vector2:
	var top := (-CharacterModel.HEAD_Y + CharacterModel.HEAD_R * race.tete) * race.taille * l.size
	return Vector2(0, -(top + CharacterModel.ANCHOR_MARGIN))


static func _unit(graine: int, trait_name: String) -> float:
	return fnv1a("%d|%s" % [graine, trait_name]) / 4294967296.0


static func _best(candidates: PackedStringArray, graine: int, trait_name: String) -> String:
	var best := ""
	var best_score := -1
	for c in candidates:
		var s := fnv1a("%d|%s|%s" % [graine, trait_name, c])
		if s > best_score:
			best_score = s
			best = c
	return best


static func _pick_color(palette: PackedColorArray, graine: int, trait_name: String) -> Color:
	if palette.is_empty():
		return Color.WHITE
	var names := PackedStringArray()
	for c in palette:
		names.append(c.to_html(false))
	return Color.html(_best(names, graine, trait_name))
