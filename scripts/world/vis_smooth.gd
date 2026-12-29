extends Node
## Chi si muove al passo della fisica (60 Hz) si vede a scatti (fotogrammi fermi e doppi quando lo schermo va a 90/120 Hz o il telefono perde fotogrammi).
## Uso: const VisSmooth := preload(questo file); VisSmooth.attach(corpo, [pezzi visibili]). Questo nodo mette i pezzi VISIBILI sotto un nodo "Liscio" e a ogni fotogramma lo sposta fra la posizione del passo precedente e quella attuale.
## Collisioni, mira, intelligenza e posizioni di gioco restano quelle del corpo. Se il corpo viene spostato fuori dalla fisica (teletrasporto, ascensore,
## animazioni di regia) lo scarto e' zero. Meta "vis_off" sul corpo: scarto (globale) di cio' che si vede, per chi lo segue (droni).

const JUMP := 0.6      # spostamento in un passo oltre il quale e' un salto voluto: niente interpolazione
static var disabled := OS.has_environment("DAX_NOSMOOTH")      # solo prova: confronto prima/dopo

var body: Node3D
var turn := true      # interpola anche la rotazione (eroe: no, la visuale segue subito il dito)
var holder: Node3D
var prev := Transform3D.IDENTITY
var last := Transform3D.IDENTITY
var have := false

static func attach(b: Node3D, parts: Array, with_turn := true) -> Node:
	var s = load("res://scripts/world/vis_smooth.gd").new()
	s.name = "VisSmooth"
	s.body = b
	s.turn = with_turn
	s.holder = Node3D.new()
	s.holder.name = "Liscio"
	b.add_child(s.holder)
	for p in parts:
		if p == null or not is_instance_valid(p):
			continue
		var n := p as Node3D
		if n.get_parent() != null:
			n.get_parent().remove_child(n)
		s.holder.add_child(n)
	b.add_child(s)
	return s

func _ready() -> void:
	Engine.physics_jitter_fix = 0.0      # indispensabile con l'interpolazione: il correttore falsa la frazione di passo
	process_priority = -1000      # prima delle animazioni che leggono la posizione del modello (zampe del ragno)
	process_physics_priority = -1000
	var after := PhysicsEnd.new()
	after.owner_s = self
	after.process_physics_priority = 1000
	add_child(after)

## prima del passo del corpo
func _physics_process(_d: float) -> void:
	prev = body.global_transform

func end_tick() -> void:
	last = body.global_transform
	have = true

func _process(_d: float) -> void:
	apply()

func apply() -> void:
	if holder == null or not body.is_inside_tree():
		return
	var now := body.global_transform
	var off := Vector3.ZERO
	var xf := Transform3D.IDENTITY
	# su una piattaforma che si muove (cabina del treno, ascensore) si resta al passo della fisica, insieme a lei: altrimenti la cabina tremerebbe
	var cb := body as CharacterBody3D
	var riding := cb != null and cb.is_on_floor() and cb.get_platform_velocity().length_squared() > 0.0025
	if have and not disabled and not riding and now.origin.distance_squared_to(last.origin) < 0.000001 and prev.origin.distance_to(last.origin) < JUMP:
		var f := clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0)
		var p := prev.origin.lerp(now.origin, f)
		off = p - now.origin
		var basis_v := now.basis
		if turn:
			basis_v = Basis(prev.basis.get_rotation_quaternion().slerp(now.basis.get_rotation_quaternion(), f)).scaled(now.basis.get_scale())
		xf = now.affine_inverse() * Transform3D(basis_v, p)
	holder.transform = xf
	body.set_meta("vis_off", off)

class PhysicsEnd extends Node:
	var owner_s: Node      # non "VisSmooth": lo script non ha class_name e su una copia pulita non compilava nulla

	func _physics_process(_d: float) -> void:
		owner_s.end_tick()
