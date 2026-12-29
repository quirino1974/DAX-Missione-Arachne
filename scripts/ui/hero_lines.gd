extends Node
## Voce delle battute dell'eroe (GameState.hero_line) e i due inneschi che non nascono da un'azione: arrivo alla miniera e primo nido visto.
## La voce aspetta che tacciano registrazione di bordo, Lenin Drone e voci di Moschito/Rex; mentre parla, le voci dei robot restano in coda.

const DIR := "res://assets/audio/voices/"
const ARRIVE_AFTER := 7.0      # secondi di gioco libero sul piazzale prima della battuta di arrivo
const NEST_RANGE := 22.0

var player: AudioStreamPlayer
var queue: Array = []
var calm_t := 0.0
var scan_t := 0.0

func _ready() -> void:
	name = "BattuteEroe"
	add_to_group("hero_lines")
	player = AudioStreamPlayer.new()
	player.bus = "Voice"
	player.volume_db = -1.0
	add_child(player)
	GameState.convoy_event.connect(_on_event)

func _on_event(ev: String) -> void:
	if ev.begins_with("hero_line_"):
		var id := ev.trim_prefix("hero_line_")
		queue.append(id)
		var k := 2      # battute lunghe: le parti successive (id_2, id_3) seguono, ognuna col suo sottotitolo quando parte la voce
		while GameState.HERO_LINES.has("%s_%d" % [id, k]):
			queue.append("%s_%d" % [id, k])
			k += 1

func speaking() -> bool:
	return player.playing

## un'altra voce sta parlando (o la registrazione di bordo e' in corso): si aspetta
func others_speaking() -> bool:
	if get_tree().get_first_node_in_group("recording") != null:
		return true
	var p := get_parent()
	if p == null:
		return false
	for c in p.get_children():
		if c != self and "player" in c and c.get("player") is AudioStreamPlayer and (c.get("player") as AudioStreamPlayer).playing:
			return true
	return false

func _process(delta: float) -> void:
	if not queue.is_empty() and not player.playing and not others_speaking():
		var id := String(queue.pop_front())
		if id.contains("_"):
			GameState.say(GameState.HERO_LINES[id])
		var path := DIR + "hero_line_" + id + ".wav"
		if ResourceLoader.exists(path):
			player.stream = load(path)
			player.play()
			print("HEROVOICE ", path.get_file())
	scan_t -= delta
	if scan_t > 0.0:
		return
	var step := 0.4
	scan_t = step
	_arrival(step)
	_nest()
	_places()

## davanti al portone ancora chiuso della base e all'ingresso nella sala del reattore
func _places() -> void:
	var cv: Object = GameState.convoy_node
	var m := _main()
	if cv == null or not is_instance_valid(cv) or m == null or m.get("player") == null or m.get("transitioning") == true:
		return
	if not GameState.hero_said.has("base") and not bool(cv.get("bunker_open")):
		var l: Vector3 = (cv as Node3D).to_local((m.player as Node3D).global_position)
		if at_base_door(l):
			GameState.hero_line("base")
	var r: Variant = cv.get("reactor")
	if not GameState.hero_said.has("reactor") and r != null and is_instance_valid(r) and bool(r.get("entered")) and not bool(r.get("cooling_stopped")):
		GameState.hero_line("reactor")

## p in coordinate del convoglio: il tratto di cunicolo davanti al portone (z -45,4)
static func at_base_door(p: Vector3) -> bool:
	return p.z > -45.2 and p.z < -38.0 and absf(p.x) < 4.0 and absf(p.y) < 2.5

func _main() -> Node:
	return get_tree().current_scene

## all'arrivo alla miniera (piazzale deserto): dopo l'intro e il messaggio del campo, quando nessuno parla
func _arrival(step: float) -> void:
	if GameState.hero_said.has("mine"):
		return
	var m := _main()
	if m == null or m.get("level_n") != 0 or m.get("transitioning") == true or m.get("player") == null or not m.player.input_enabled:
		calm_t = 0.0
		return
	if others_speaking():
		calm_t = minf(calm_t, ARRIVE_AFTER - 2.0)
		return
	calm_t += step
	if calm_t >= ARRIVE_AFTER:
		GameState.hero_line("mine")

## primo nido VISTO: davanti alla camera, entro NEST_RANGE e senza muri in mezzo
func _nest() -> void:
	if GameState.hero_said.has("nest"):
		return
	var cv: Object = GameState.convoy_node
	if cv == null or not is_instance_valid(cv):
		return
	var n: Variant = cv.get("nest")
	if n == null or not is_instance_valid(n) or bool(n.get("dead")):
		return
	var cam := get_viewport().get_camera_3d()
	if cam != null and sees(cam, n):
		GameState.hero_line("nest")

static func sees(cam: Camera3D, n: Node3D) -> bool:
	var at: Vector3 = n.global_position + Vector3(0, -0.6, 0)
	var from := cam.global_position
	if from.distance_to(at) > NEST_RANGE or not cam.is_position_in_frustum(at):
		return false
	var q := PhysicsRayQueryParameters3D.create(from, at)
	var pl := cam.get_tree().get_first_node_in_group("player")
	if pl is CollisionObject3D:
		q.exclude = [(pl as CollisionObject3D).get_rid()]
	var hit := cam.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return true
	var col := hit["collider"] as Node
	return col == n or col is NestEgg or n.is_ancestor_of(col)
