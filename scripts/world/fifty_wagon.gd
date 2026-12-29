extends RefCounted
## Le due pistole .50 sulla
## panca davanti alla porta del vagone del treno, con due scatole di cartucce sulle panche vicine. Si prendono con USE e solo da dentro
## (come il lanciagranate, launcher_station.gd). Coordinate del nodo "Treno" (binario a z = lz), piano delle panche a y 0,665.
## In piu' qualche scatola in giro (tunnel del treno e galleria), raccolta a contatto.

const ROUNDS := 14
## coordinate locali del convoglio
const SPOTS := [["m50_train1", Vector3(184.0, 0.12, -81.6)], ["m50_train2", Vector3(214.0, 0.12, -85.0)], ["m50_end", Vector3(254.0, 0.12, -84.6)]]

static func place(train: Node3D, lz: float) -> void:
	var z := lz - 0.82
	var guns := Pickup.make("fifty_pair")
	guns.name = "Pistole50"
	_use(train, guns, Vector3(57.4, 0.675, z), "fifty_found", "PrendiPistole50", "TAKE THE .50 PISTOLS")
	var i := 0
	for x in [55.55, 59.25]:
		var b := Pickup.make("ammo50", ROUNDS)
		b.name = "m50_wagon%d" % i
		b.add_to_group("ammo50")
		_use(train, b, Vector3(x, 0.668, z), b.name, "Prendi_" + String(b.name), "TAKE THE .50 AMMO")
		i += 1
	var lamp := OmniLight3D.new()      # si notano dalla porta
	lamp.name = "Luce50"
	lamp.light_color = Color(1.0, 0.82, 0.55)
	lamp.light_energy = 0.8
	lamp.omni_range = 1.8
	lamp.shadow_enabled = false
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 14.0
	lamp.distance_fade_length = 6.0
	lamp.position = Vector3(57.4, 1.4, z + 0.35)
	train.add_child(lamp)
	var tm := Timer.new()
	tm.name = "DentroVagone50"
	tm.wait_time = 0.2
	tm.autostart = true
	tm.timeout.connect(func() -> void:
		var pl := train.get_tree().get_first_node_in_group("player") as Node3D
		var q := train.to_local(pl.global_position) if pl != null else Vector3(999, 0, 0)
		var inside := q.x > 52.9 and q.x < 61.7 and absf(q.z - lz) < 1.25 and q.y > 0.3 and q.y < 2.4
		for c in train.get_children():
			if c is Pickup and c.use_node != null and not c.taken:
				c.use_node.enabled = inside)
	train.add_child(tm)

## scatole sparse (figlie del convoglio)
static func scatter(cv: Node3D) -> void:
	for d in SPOTS:
		var p := Pickup.make("ammo50", ROUNDS)
		p.save_id = d[0]
		p.name = d[0]
		p.add_to_group("ammo50")
		p.position = d[1]
		cv.add_child(p)

static func _use(train: Node3D, p: Pickup, at: Vector3, id: String, uname: String, prompt: String) -> void:
	p.use_only = true
	p.save_id = id
	p.position = at
	var u := Interactable.new()
	u.name = uname
	u.prompt = prompt
	u.reach = 2.1
	u.position = at + Vector3(0.0, 0.1, 0.0)
	u.enabled = false
	u.callback = func() -> void:
		p.collect()
	p.use_node = u
	train.add_child(p)
	train.add_child(u)
