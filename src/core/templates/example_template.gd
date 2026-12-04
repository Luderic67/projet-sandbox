class_name ExampleTemplate
extends RefCounted
## Starting template « Exemple » (ADR-0013): a small map painted by code through the session, on the 4 × 4
## starting chunks: grass, a dirt path in S, two zones of small grass, flowers and pebbles. Painted rather
## than copied from files: Godot imports the PNG files of res://, the raw files would be missing in an
## exported game.

const FILL_THRESHOLD := 0.5


static func apply(session: WorldSession) -> void:
	var o := float(WorldData.CHUNK_SIZE)
	var start := (WorldData.MAX_CHUNKS - WorldData.START_UNLOCKED) / 2
	var first := Vector2(start, start)
	var span := float(WorldData.START_UNLOCKED)
	# Terrain: grass, by filling each chunk (the first fill usually covers them all).
	var terrain := session.add_layer("Terrain")
	session.set_active_layer(terrain)
	for y in WorldData.START_UNLOCKED:
		for x in WorldData.START_UNLOCKED:
			_fill(session, BrushSettings.of(GroundBrush.Mode.PAINT, "herbe"), (first + Vector2(x + 0.5, y + 0.5)) * o)
	# Chemins: a dirt path in S, from the left edge to the right edge.
	session.set_active_layer(session.add_layer("Chemins"))
	session.begin_stroke(BrushSettings.of(GroundBrush.Mode.PAINT, "terre_battue", 96.0, 0.3, 0.8))
	var steps := 48
	for i in steps + 1:
		var t := float(i) / steps
		var p := Vector2(0.06 + 0.88 * t, 0.5 - 0.28 * sin(TAU * t))
		session.stroke_to((first + p * span) * o)
	session.end_stroke()
	# Fleurs: small grass, flowers and pebbles, natural distribution, in two zones, without ground.
	session.set_active_layer(session.add_layer("Fleurs"))
	var details := BrushSettings.of(GroundBrush.Mode.PAINT, "", 512.0, 0.3, 0.7)
	details.detail_channels = PackedInt32Array()
	for d in session.detail_registry.defs():
		details.detail_channels.append(d.channel)
	for zone in [[Vector2(0.3, 0.3), Vector2(0.45, 0.4)], [Vector2(0.62, 0.68), Vector2(0.8, 0.75)]]:
		session.begin_stroke(details)
		session.stroke_to((first + zone[0] * span) * o)
		session.stroke_to((first + zone[1] * span) * o)
		session.end_stroke()
	session.set_active_layer(terrain)
	session.history.clear()


static func _fill(session: WorldSession, settings: BrushSettings, pos: Vector2) -> void:
	session.start_fill(pos, settings, FILL_THRESHOLD)
	while session.is_busy() and not session.process_fill(1_000_000):
		pass
