extends Node
## Ombre vere per le poche lampade accese piu' vicine, cosi' la luce si ferma contro muri e oggetti (zone d'ombra).
## Per livello (RenderFx.current): Alta 4 lampade, Media 1, Bassa 0. Le altre restano OmniLight senza ombra. Prova: --noldsh le spegne tutte.
## Gestisce solo OmniLight3D che nessuno ha gia' configurato con ombre; non cambia energia ne' colore (il buio resta buio).

const COUNT := [0, 1, 4]
const FADE := 2.5           # opacita' dell'ombra al secondo: niente scatti al cambio di lampada
var _lights := {}            # OmniLight3D -> true, riempito da node_added (niente scansioni dell'albero: la scena ha piu' di 10.000 nodi)
var _chosen := {}           # OmniLight3D -> true
var _ours := {}             # OmniLight3D -> true: ombra accesa da noi (anche in dissolvenza)
var _last_pos := {}
var _pick_t := 99.0
var off := LaunchArgs.has("--noldsh")

func budget() -> int:
	return 0 if off else COUNT[clampi(RenderFx.current, 0, 2)]

func active_count() -> int:
	return _ours.size()

func _enter_tree() -> void:
	if not get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.connect(_on_node_added)

func _on_node_added(n: Node) -> void:
	if n is OmniLight3D:
		_lights[n] = true

## lampade fisse, accese, di portata da stanza; escluse quelle dell'eroe (torcia, riempimento, vampa) e quelle che si muovono
func _eligible(l: OmniLight3D, pl: Node) -> bool:
	if not l.is_visible_in_tree() or l.light_energy < 0.2 or l.omni_range < 3.5:
		return false
	if l.shadow_enabled and not _ours.has(l):
		return false
	if pl != null and pl.is_ancestor_of(l):
		return false
	var p := l.global_position
	var prev: Vector3 = _last_pos.get(l, p)
	_last_pos[l] = p
	return prev.distance_squared_to(p) < 0.04

func _pick() -> void:
	var cam := get_viewport().get_camera_3d()
	var n := budget()
	var next := {}
	if cam != null and n > 0:
		var pl: Node = get_tree().get_first_node_in_group("player")
		var cp := cam.global_position
		var fwd := -cam.global_basis.z
		var ranked: Array = []
		for l in _lights.keys():
			if not is_instance_valid(l):
				_lights.erase(l)
				continue
			if not l.is_inside_tree() or not _eligible(l, pl):
				continue
			var to: Vector3 = l.global_position - cp
			var d := to.length()
			if d > l.omni_range + 10.0:
				continue
			var score: float = d
			if to.dot(fwd) < 0.0:
				score += 4.0          # alle spalle conta meno
			if _chosen.has(l):
				score -= 1.5          # isteresi
			ranked.append([score, l])
		ranked.sort_custom(func(a, b): return a[0] < b[0])
		for i in mini(n, ranked.size()):
			next[ranked[i][1]] = true
	_chosen = next

func _process(delta: float) -> void:
	_pick_t += delta
	if _pick_t > 0.4:
		_pick_t = 0.0
		_pick()
	for l in _chosen:
		if is_instance_valid(l) and not _ours.has(l):
			_ours[l] = true
			l.omni_shadow_mode = OmniLight3D.SHADOW_CUBE
			l.shadow_bias = 0.08
			l.shadow_normal_bias = 1.2
			l.shadow_opacity = 0.0
			l.shadow_enabled = true
	for l in _ours.keys():
		if not is_instance_valid(l):
			_ours.erase(l)
			continue
		var tgt := 1.0 if _chosen.has(l) else 0.0
		l.shadow_opacity = move_toward(l.shadow_opacity, tgt, delta * FADE)
		if tgt == 0.0 and (l.shadow_opacity <= 0.0 or budget() == 0):
			l.shadow_enabled = false
			l.shadow_opacity = 1.0
			_ours.erase(l)
