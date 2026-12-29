class_name Interactable
extends Node3D
## Punto di interazione (leggere un indizio, leva, generatore). Il giocatore mostra il pulsante USA quando e' vicino.

var prompt := "UI_USE"
var reach := 1.9
var callback := Callable()
var enabled := true
var once := false
var zone := Callable()        # zone.call(cam_pos) -> bool: li' dentro il comando e' proposto da ogni posizione e angolazione (ascensore)
var zone_wins := false        # nella zona prevale su ogni altro comando (cabina dell'ascensore)
var label := Callable()       # scritta a schermo, se diversa da prompt (cambia con lo stato)

func text() -> String:
	return String(label.call()) if label.is_valid() else prompt

func _ready() -> void:
	add_to_group("interactables")

func use() -> void:
	if not enabled:
		return
	if callback.is_valid():
		GameState.direct(callback)      # La risposta scavalca la coda dei messaggi
	if once:
		enabled = false
		remove_from_group("interactables")

## sceglie l'oggetto da usare: prima il piu' vicino; ma tra quelli quasi alla stessa distanza (entro 0,6 m, p.es. i comandi del banco di guida del treno a 0,35 m uno dall'altro) vince quello piu' vicino al centro del mirino
static func pick(list: Array, cam_pos: Vector3, fwd: Vector3) -> Interactable:
	var cands: Array = []
	var best := 99.0
	var fallback: Interactable = null
	for n in list:
		var it := n as Interactable
		if it == null or not it.enabled:
			continue
		if it.zone.is_valid() and it.zone.call(cam_pos):
			if it.zone_wins:
				return it
			fallback = it
		var d := it.global_position - cam_pos
		var dist := d.length()
		if dist < it.reach and d.normalized().dot(fwd) > -0.1:
			cands.append([it, dist, d.normalized().dot(fwd)])
			best = minf(best, dist)
	var res: Interactable = null
	var best_cos := -2.0
	for c in cands:
		if float(c[1]) <= best + 0.6 and float(c[2]) > best_cos:
			best_cos = float(c[2])
			res = c[0]
	return res if res != null else fallback
