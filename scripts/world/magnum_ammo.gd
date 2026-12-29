extends RefCounted
## Le due .44 Magnum sul banco della baracca a sinistra dell'imbocco della galleria (guardandolo da fuori) e le scatole di
## cartucce .44 sparse ogni tanto nelle gallerie e nel tunnel del treno. Ogni presa resta in GameState.flags (salvata).

const BOX_ROUNDS := 12
## gallerie: [id, tubo, s, x]
const TUBE_SPOTS := [["m44_a40", "A", 40.0, 0.9], ["m44_a130", "A", 130.0, -0.9], ["m44_b60", "B", 60.0, 0.9], ["m44_b150", "B", 150.0, -0.9]]
## convoglio (galleria a piedi e tunnel del treno), coordinate locali del convoglio
const CONVOY_SPOTS := [["m44_gal", Vector3(108.0, 0.12, -82.2)], ["m44_train1", Vector3(160.0, 0.12, -85.2)], ["m44_train2", Vector3(232.0, 0.12, -82.2)],
	["m44_end", Vector3(262.0, 0.12, -81.4)]]

static func place(lv: Node3D, cv: Node3D) -> void:
	for d in TUBE_SPOTS:
		var t: Tube = lv.A if d[1] == "A" else lv.B
		var p := _box(String(d[0]))
		p.position = t.floor_point(float(d[2]), float(d[3]), 0.12)
		lv.add_child(p)
	for d in CONVOY_SPOTS:
		var p := _box(String(d[0]))
		p.position = d[1]
		cv.add_child(p)

## banco della baracca (coordinate locali della baracca): due revolver e quattro scatole
static func place_shed(shed: Node3D) -> void:
	var top := 0.94
	var z := -1.3
	var guns: Pickup = Pickup.make("magnum_pair")
	guns.use_only = true
	guns.name = "Magnum44"
	guns.position = Vector3(1.25, top, z)
	guns.save_id = "magnum_found"
	var u := Interactable.new()
	u.name = "PrendiMagnum"
	u.prompt = "TAKE THE .44 MAGNUMS"
	u.reach = 2.4
	u.position = Vector3(1.3, 1.05, z + 0.25)
	u.callback = func():
		guns.collect()
	guns.use_node = u
	shed.add_child(guns)
	shed.add_child(u)
	for i in 2:
		var b := _box("m44_shed%d" % i)
		b.position = Vector3(1.85 + 0.2 * i, top - 0.04, z + 0.06 * i)
		b.rotation.y = 0.25 - 0.4 * i
		shed.add_child(b)
	var lamp := OmniLight3D.new()      # si nota appena si entra
	lamp.light_color = Color(1.0, 0.82, 0.55)
	lamp.light_energy = 1.4
	lamp.omni_range = 2.4
	lamp.shadow_enabled = false
	lamp.position = Vector3(1.5, 1.6, z + 0.45)
	lamp.name = "LuceMagnum"
	shed.add_child(lamp)

static func _box(id: String) -> Pickup:
	var p := Pickup.make("ammo44", BOX_ROUNDS)
	p.save_id = id
	p.name = id
	p.add_to_group("ammo44")
	return p
