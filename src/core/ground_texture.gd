class_name GroundTexture
extends RefCounted
## Procedural grain of a ground type (ADR-0012): a motif known by the shader plus 5 parameters in [0, 1].

enum Motif { PRAIRIE, CAILLOUX, FISSURES, GRAIN, APLAT, TERRE_BATTUE, TERRE_CRAQUELEE, DALLES, SABLE_RIDE, SABLE_FIN,
	BOUE_RETOURNEE, BOUE_ARGILEUSE, NEIGE_POUDREUSE, NEIGE_SOUFFLEE, NEIGE_TASSEE }
const MOTIF_NAMES := ["prairie", "cailloux", "fissures", "grain", "aplat", "terre_battue", "terre_craquelee", "dalles",
	"sable_ride", "sable_fin", "boue_retournee", "boue_argileuse", "neige_poudreuse", "neige_soufflee", "neige_tassee"]
const PARAM_NAMES := ["nuance", "grain", "densite", "contraste", "teinte"]

var motif: int = Motif.APLAT
var nuance := 0.0
var grain := 0.0
var densite := 0.0
var contraste := 0.0
var teinte := 0.0


## (nuance, grain, densite, contraste), as sent to the shader.
func params() -> Vector4:
	return Vector4(nuance, grain, densite, contraste)


## Builds a texture from its JSON object. Unknown motif → aplat, with a warning appended to `warnings`.
static func from_dict(type_id: String, d: Dictionary, warnings: PackedStringArray) -> GroundTexture:
	var t := GroundTexture.new()
	var motif_name = d.get("motif", "aplat")
	var idx := MOTIF_NAMES.find(motif_name) if typeof(motif_name) == TYPE_STRING else -1
	if idx < 0:
		warnings.append("Type de sol « %s » : motif inconnu « %s », affiché en aplat." % [type_id, str(motif_name)])
		idx = Motif.APLAT
	t.motif = idx
	for p in PARAM_NAMES:
		t.set(p, _unit(d.get(p, 0.0)))
	return t


static func _unit(v) -> float:
	if typeof(v) != TYPE_FLOAT and typeof(v) != TYPE_INT:
		return 0.0
	return clampf(float(v), 0.0, 1.0)
