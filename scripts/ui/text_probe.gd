extends Node
## Prova: con --textprobe mostra una dopo l'altra le scritte che prima comparivano grandi al centro
## (messaggio di sala, battuta di Rex, avviso obiettivi, allarme HOSTILE LIFE FORM DETECTED, avviso di Moschito) per le foto prima/dopo.
## Solo prova: non e' usato nel gioco normale. Si carica per percorso (nessun class_name).

var hud: Control

func _ready() -> void:
	get_tree().create_timer(4.0).timeout.connect(_go)

func _go() -> void:
	GameState.message.emit("Storage hall. The crates are stamped ZOGRED-2, all of them sealed. Nobody has been here for a long time.")
	await get_tree().create_timer(0.4).timeout
	GameState.message.emit("Rex: Boss, something is moving behind the shelves. I do not like this place.")
	await get_tree().create_timer(0.4).timeout
	if Objectives.notify.is_valid():
		Objectives.notify.call("New objective: find the way to the lower level")
	await get_tree().create_timer(0.5).timeout
	var ov := get_tree().get_first_node_in_group("hostile_overlay") as HostileOverlay
	if ov != null:
		ov.show_alert("HOSTILE LIFE FORM DETECTED", "Moschito: something is coming from the left, three metres.", [hud.player.global_position + Vector3(-6, 0, -3)], "MOSCHITO", false, 6.7, 4.0)
	await get_tree().create_timer(0.5).timeout
	GameState.message.emit("Moschito: I am reading a heat signature in the next room. Keep your torch low and watch the ceiling.")
