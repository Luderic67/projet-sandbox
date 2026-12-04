class_name DetailTypeDef
extends RefCounted
## A detail kind (ADR-0013): one channel of a layer's details image, drawn with a motif.

enum Motif { BRINS, FLEURS, CAILLOUX }
const MOTIF_NAMES := ["brins", "fleurs", "cailloux"]
const MAX_FACTOR := 4.0

var id: String
var name: String
var channel: int
var motif: int
## Multiplies the number of motifs drawn (0..4).
var quantite := 1.0
## Multiplies the size of the motifs (0..4).
var taille := 1.0


func _init(p_id: String, p_name: String, p_channel: int, p_motif: int, p_quantite := 1.0, p_taille := 1.0) -> void:
	id = p_id
	name = p_name
	channel = p_channel
	motif = p_motif
	quantite = clampf(p_quantite, 0.0, MAX_FACTOR)
	taille = clampf(p_taille, 0.0, MAX_FACTOR)
