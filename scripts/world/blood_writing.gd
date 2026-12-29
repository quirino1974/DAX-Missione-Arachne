extends Node
## HELP scritto col sangue e strisciate di mano sulle pareti della base (texture nostre: tools/gen_help_blood.py).
## Il punto sulla parete si trova con un raggio (dopo il primo passo di fisica), poi il nodo si libera: restano solo i decal.
## [nome, riferimento, partenza del raggio (locale), direzione, texture, larghezza, altezza, rotazione in gradi]
const MARKS: Array = [
	["ScrittaHelp", "dc", Vector3(42.85, 1.5, -0.1), Vector3(0, 0, -1), "help_blood", 2.1, 1.05, 0.0],      # parete nuda di fronte, entrando nel data center
	["Strisciata0", "dc", Vector3(44.95, 1.05, -0.1), Vector3(0, 0, -1), "blood_smear", 0.42, 1.26, 5.0],
	["Strisciata1", "s4", Vector3(53.4, 1.0, 1.19), Vector3(0, 0, -1), "blood_smear", 0.38, 1.14, -12.0],
	["Strisciata2", "s2", Vector3(3.6, 1.05, -36.7), Vector3(0, 0, 1), "blood_smear", 0.4, 1.2, 9.0],
]

var cv: Convoy
var _wait := 2

static func place(c: Convoy) -> void:
	var n := (load("res://scripts/world/blood_writing.gd") as GDScript).new() as Node
	n.name = "ScrittureSangue"
	n.cv = c
	c.add_child(n)

func _physics_process(_dt: float) -> void:
	_wait -= 1
	if _wait > 0:
		return
	var sp := cv.get_world_3d().direct_space_state
	for m in MARKS:
		var fr: Node3D = StoryCorpses.frame(cv, String(m[1]))
		if fr == null:
			continue
		var from := fr.to_global(m[2])
		var q := PhysicsRayQueryParameters3D.create(from, fr.to_global(Vector3(m[2]) + Vector3(m[3]) * 9.0), 1)
		var hit := sp.intersect_ray(q)
		if hit.is_empty():
			push_warning("ScrittureSangue: nessuna parete per " + String(m[0]))
			continue
		var nrm: Vector3 = hit["normal"]
		var d := Decal.new()
		d.name = String(m[0])
		d.texture_albedo = load("res://assets/textures/decals/%s.png" % String(m[4]))
		d.size = Vector3(float(m[5]), 0.3, float(m[6]))
		d.upper_fade = 0.01
		d.lower_fade = 0.01
		d.normal_fade = 0.4
		d.distance_fade_enabled = true
		d.distance_fade_begin = 28.0
		d.distance_fade_length = 8.0
		fr.add_child(d)
		# il decal proietta lungo -Y: Y = normale della parete, -Z (in texture: l'alto) = verso il soffitto
		var right := Vector3.UP.cross(nrm).normalized()
		var basis := Basis(right, nrm, right.cross(nrm)).rotated(nrm, deg_to_rad(float(m[7])))
		d.global_transform = Transform3D(basis, Vector3(hit["position"]))
		preload("res://scripts/render/blood_fx.gd").reg(d, "paint" if String(m[4]) == "help_blood" else "hide")
	queue_free()
