extends RefCounted
## Nel vagone fermo alla stazione del reattore:
## lanciagranate sulla cassa libera, piu' due cassette da sei granate. Si prendono con USE (la
## raccolta a contatto le prenderebbe da fuori, attraverso la fiancata). Coordinate locali del vagone (piano a y 1,02).

const NADES := 6
const BUG_NADES := 6
const BUG_BOXES := [["bug_wagon1", Vector3(3.4, 1.4, 0.95)], ["bug_wagon2", Vector3(1.0, 1.02, -1.0)]]
const GUN_AT := Vector3(3.4, 1.56, -0.82)
const BOXES := [["g40_wagon1", Vector3(4.3, 1.52, 0.85)], ["g40_wagon2", Vector3(2.6, 1.02, -1.0)]]

static func place(wg: Node3D) -> void:
	var gun := Pickup.make("launcher")
	gun.name = "Lanciagranate"
	_use(wg, gun, GUN_AT, "launcher_found", "PrendiLanciagranate", "TAKE THE GRENADE LAUNCHER")
	for d in BOXES:
		var b := Pickup.make("ammo40", NADES)
		b.name = d[0]
		b.add_to_group("ammo40")
		_use(wg, b, d[1], d[0], "Prendi_" + String(d[0]), "TAKE THE GRENADES")
	for d in BUG_BOXES:      # Granate a mano insetticide
		var bb := Pickup.make("bugnade", BUG_NADES)
		bb.name = d[0]
		bb.add_to_group("bugnade")
		_use(wg, bb, d[1], d[0], "Prendi_" + String(d[0]), "TAKE THE BUG GRENADES")
	var lamp2 := OmniLight3D.new()
	lamp2.name = "LuceInsetticida"
	lamp2.light_color = Color(1.0, 0.55, 0.45)
	lamp2.light_energy = 0.7
	lamp2.omni_range = 1.6
	lamp2.shadow_enabled = false
	lamp2.distance_fade_enabled = true
	lamp2.distance_fade_begin = 14.0
	lamp2.distance_fade_length = 6.0
	lamp2.position = BUG_BOXES[0][1] + Vector3(0.0, 0.55, -0.3)
	wg.add_child(lamp2)
	var lamp := OmniLight3D.new()
	lamp.name = "LuceGranate"
	lamp.light_color = Color(1.0, 0.82, 0.55)
	lamp.light_energy = 0.8
	lamp.omni_range = 2.0
	lamp.shadow_enabled = false
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 14.0
	lamp.distance_fade_length = 6.0
	lamp.position = GUN_AT + Vector3(0.0, 0.7, 0.35)
	wg.add_child(lamp)
	# i comandi valgono solo con l'eroe dentro il vagone (Interactable non controlla i muri: da fuori si prendeva attraverso la fiancata)
	var tm := Timer.new()
	tm.name = "DentroVagone"
	tm.wait_time = 0.2
	tm.autostart = true
	tm.timeout.connect(func() -> void:
		var pl := wg.get_tree().get_first_node_in_group("player") as Node3D
		var q := wg.to_local(pl.global_position) if pl != null else Vector3(99, 0, 0)
		var inside := absf(q.x) < 4.9 and absf(q.z) < 1.3 and q.y > 0.8 and q.y < 2.5
		for c in wg.get_children():
			if c is Pickup and c.use_node != null and not c.taken:
				c.use_node.enabled = inside)
	wg.add_child(tm)

static func _use(wg: Node3D, p: Pickup, at: Vector3, id: String, uname: String, prompt: String) -> void:
	p.use_only = true
	p.save_id = id
	p.position = at
	var u := Interactable.new()
	u.name = uname
	u.prompt = prompt
	u.reach = 2.1
	u.position = at + Vector3(0.0, 0.1, 0.0)
	u.enabled = false      # si accende quando l'eroe e' dentro
	u.callback = func() -> void:
		p.collect()
	p.use_node = u
	wg.add_child(p)
	wg.add_child(u)
