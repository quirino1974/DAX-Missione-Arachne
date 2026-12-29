extends Node
## sonda di prova per il selftest: finge di essere il drone e registra l'ultimo annuncio anticipato ricevuto
var last_kind := ""
var last_pos := Vector3.ZERO
var last_eta := 0.0
var last_count := 0
func on_hostile_incoming(kind: String, world_pos: Vector3, eta_s: float, count: int) -> void:
	last_kind = kind
	last_pos = world_pos
	last_eta = eta_s
	last_count = count
