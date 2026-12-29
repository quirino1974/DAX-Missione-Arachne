extends RefCounted
## Cassette di pronto soccorso in piu', lungo le pareti, con una luce rossa che le fa vedere al buio. Una volta presa non ricompare:
## l'identificativo finisce in GameState.flags (salvato con la partita), vedi Pickup.save_id.

const AMOUNT := 35

## gallerie: [id, tubo, s, x]
const TUBE_SPOTS := [["hp_a90", "A", 99.0, -0.7], ["hp_a162", "A", 162.0, 0.9], ["hp_b118", "B", 118.0, -0.9]]
## convoglio (galleria a piedi, tratta del treno, stanze della base): [id, posizione locale del convoglio]
const CONVOY_SPOTS := [
	["hp_gal1", Vector3(96.0, 0.45, -82.08)], ["hp_gal2", Vector3(122.0, 0.45, -85.32)], ["hp_train", Vector3(212.0, 0.45, -82.08)],
	["hp_labcorr", Vector3(0.9, 0.45, -83.0)], ["hp_dc", Vector3(61.3, 0.45, -68.6)], ["hp_station", Vector3(209.0, 0.45, -79.5)],
	["hp_energy", Vector3(270.0, 0.45, -81.2)], ["hp_reactor", Vector3(277.9, -10.05, -50.2)]]
## campo base (livello 0): x, z
const CAMP_SPOT := ["hp_camp", 3.6, -5.4]

static func place(lv: Node3D, cv: Node3D) -> void:
	for d in TUBE_SPOTS:
		var t: Tube = lv.A if d[1] == "A" else lv.B
		var p := _make(String(d[0]))
		p.position = t.floor_point(float(d[2]), float(d[3]), 0.45)
		lv.add_child(p)
	for d in CONVOY_SPOTS:
		var p := _make(String(d[0]))
		p.position = d[1]
		cv.add_child(p)

static func place_camp(lv: Node3D) -> void:
	var p := _make(String(CAMP_SPOT[0]))
	p.position = Vector3(CAMP_SPOT[1], lv.height(CAMP_SPOT[1], CAMP_SPOT[2]) + 0.55, CAMP_SPOT[2])
	lv.add_child(p)

static func _make(id: String) -> Pickup:
	var p := Pickup.make("health", AMOUNT)
	p.save_id = id
	p.name = id
	p.add_to_group("extra_health")
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.25, 0.2)
	l.light_energy = 0.9
	l.omni_range = 2.2
	l.shadow_enabled = false
	l.distance_fade_enabled = true      # telefono: la luce si spegne da lontano
	l.distance_fade_begin = 22.0
	l.distance_fade_length = 6.0
	l.position = Vector3(0, 0.25, 0)
	p.add_child(l)
	return p
