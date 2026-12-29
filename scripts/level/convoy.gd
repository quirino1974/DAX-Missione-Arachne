class_name Convoy
extends Node3D
## Il convoglio della spedizione, nella grande sala di B: camper laboratorio, due container (campioni e rimorchio scuro), generatore, rack, frigo,
## contenitori con simboli di rischio. Regia della sequenza dopo la registrazione e fusto esplosivo che apre il passaggio verso le rovine.
## Coordinate locali: origine al centro del pavimento della sala, il fondo e' -Z, la sala va da z=+20 a z=-22 (strettoia con le macerie a z=-25.5).

var level: Node3D
var tube: Tube
var hf := Transform3D.IDENTITY
var solids_ref: Array
var obstacles: Array = []        # Rect2 in locale (x,z)
var astar: AStarGrid2D
const GX0 := -6.6
const GZ0 := -27.0
const CELL := 0.5
const GW := 27
const GH := 94

var recorder: Interactable
var phase := 0
var pt := 0.0
var flags := {}
var enemies: Array = []
var mutants: MutantZones          # Zone dei mutanti fuori dalla grotta (dormitori, sala del propulsore, laboratori, ventilazione)
var grotto: GrottoEvents         # Fessura con i 4 ragni, ante dei container con i 2 mutanti
var drum: ExplosiveBarrel
var drum_armed := false
var rubble: Node3D
var rubble_body: StaticBody3D
var breach_open := false
var lights: Array = []           # [OmniLight3D, base energy, phase]
var beacon: OmniLight3D
var overlay: RecordingOverlay
var eyes: Array = []
var cart: Node3D
var bucket: Node3D
var rat_spawn := Vector3(3.9, 0.0, -6.8)
var sample_light: OmniLight3D
var hint_t := 0.0
var sealed_said := false
var drone: Drone
var spawn_q: Array = []          # [tempo, tipo, posizione locale]
var announced := false

func L(x: float, y: float, z: float) -> Vector3:
	return hf * Vector3(x, y, z)

func build(lv: Node3D, t: Tube) -> void:
	GameState.convoy_node = self
	if not bool(lv.get("prebuild")):
		GameState.keys.clear()       # lo stato del convoglio riparte da zero a ogni caricamento del livello: l'inventario chiavi con lui (in prebuild lo fa adopt())
	if not GameState.clue_collected.is_connected(_on_clue_hint):
		GameState.clue_collected.connect(_on_clue_hint)      # Il documento clue_15 (raffreddamento instabile) e' l'indizio "doc"
	level = lv
	tube = t
	var f0 := t.frame_at(128.0).origin
	var f1 := t.frame_at(129.0).origin
	var fw := f1 - f0
	fw.y = 0
	fw = fw.normalized()
	hf = Transform3D(Basis.looking_at(fw, Vector3.UP), t.floor_point(128.0, 0.0))
	transform = hf
	await lv.sub_stage(0, 10)
	_hall_lights()
	await lv.sub_stage(1, 10)
	_camper()
	await lv.sub_stage(2, 10)
	_sample_trailer()
	await lv.sub_stage(3, 10)
	_dark_trailer()
	grotto = GrottoEvents.build(self)
	await lv.sub_stage(4, 10)
	_cabs()
	await lv.sub_stage(5, 10)
	_prebuild_debris()
	await lv.sub_stage(6, 10)
	_equipment()
	await lv.sub_stage(7, 10)
	_far_end()
	await lv.sub_stage(8, 10)
	await _bunker()
	_bunker_power_gate()
	await lv.sub_stage(9, 10)
	_build_grid()
	StoryCorpses.build(self)      # Cadaveri del racconto ambientale
	mutants = MutantZones.build(self)
	preload("res://scripts/enemy/base_threats.gd").build(self)      # Inseguitori nella base e sentinelle russe
	trim.flush()      # Battiscopa e sporco di tutte le pareti registrate, una mesh per stanza
	GameState.noise_made.connect(func(_p, _l): pass)

# ------------------------------------------------------------------ utilita'
func _on_clue_hint(id: String) -> void:
	if id == "clue_15":
		GameState.flags["hint_cooling_doc"] = true

## fetta di tempo (avvio sotto LOADING): cede il frame se sono passati slice_ms dall'ultima cessione (SLICEGAP con --stagelog dice dove restano pezzi lunghi).
## A costruzione finita non fa nulla: le stanze si costruiscono a pezzi di pochi ms invece di un frame unico di molti secondi.
var _noslice := LaunchArgs.get_user().has("--noslice")      # prova: senza fette, per il confronto "prima" dei tempi di avvio
func _yield(tag := "") -> void:
	if not _noslice and level != null and level.has_method("slice") and not bool(level.get("is_built")):
		await level.slice(tag)

func _tick() -> void:
	if level != null and level.has_method("tick"):
		await level.tick()

func _reg_solid(body: Node3D, nm: String) -> void:
	solids_ref.append([nm, body])

func _rect(cx: float, cz: float, w: float, l: float, margin := 0.5) -> void:
	obstacles.append(Rect2(cx - w * 0.5 - margin, cz - l * 0.5 - margin, w + margin * 2.0, l + margin * 2.0))

## striscia decorativa sulla fiancata, interrotta dall'apertura della porta (door_z fuori dalla lunghezza = nessuna porta)
func _strip(p: PB, x: float, y: float, h: float, len: float, door_z: float, door_w: float, key: String) -> void:
	var a := -len * 0.5 + 0.1
	var b := len * 0.5 - 0.1
	var g0 := door_z - door_w * 0.5 - 0.08
	var g1 := door_z + door_w * 0.5 + 0.08
	var segs := []
	if g1 < a or g0 > b:
		segs = [[a, b]]
	else:
		segs = [[a, g0], [g1, b]]
	for sg in segs:
		if sg[1] - sg[0] > 0.05:
			p.box(Vector3(x, y, (sg[0] + sg[1]) * 0.5), Vector3(0.04, h, sg[1] - sg[0]), key)

## decalcomania 'MDSC LAB' sulla fiancata (testo pulito su fondo chiaro o scuro)
func _decal(parent: Node3D, pos: Vector3, yaw: float, size := 0.3, col := Color(0.08, 0.1, 0.16)) -> void:
	_label(parent, "MDSC LAB", pos, yaw, size, col)

func _hazard(p: PB, pos: Vector3, yaw := 0.0, sz := 0.28) -> void:
	var xf := Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, PI / 4), pos)
	p.boxx(xf, Vector3(sz, sz, 0.015), "yellow")
	p.boxx(Transform3D(xf.basis, pos + xf.basis.z * 0.009), Vector3(sz * 0.62, sz * 0.62, 0.008), "dark")
	p.boxx(Transform3D(xf.basis, pos + xf.basis.z * 0.014), Vector3(sz * 0.4, sz * 0.4, 0.008), "yellow")

func _label(parent: Node3D, text: String, pos: Vector3, yaw: float, size := 0.28, col := Color(0.1, 0.1, 0.1), spray := false, maxw := Gear.WALL_TEXT_MAXW) -> Decal:
	return Gear.text_decal(parent, text, pos, yaw, size, col, 0.14, spray, maxw)

## Cartello Blender (atlante condiviso gallery_signs.glb) al posto di una scritta Label/Decal; yaw come _label (0 = fronte verso +z). Ritorna null con DAX_OLDSIGNS=1 (si usa la scritta di prima)
func _gsign(parent: Node3D, id: String, pos: Vector3, yaw: float) -> Node3D:
	if GSigns.old_mode():
		return null
	var g := GSigns.make(id)
	g.position = pos
	g.rotation.y = yaw
	parent.add_child(g)
	return g

## scritta su porta o pannello sottile: piano a una faccia, visibile solo dal lato del lettore
func _label_q(parent: Node3D, text: String, pos: Vector3, yaw: float, size := 0.28, col := Color(0.1, 0.1, 0.1), maxw := Gear.WALL_TEXT_MAXW, spray := false) -> Decal:
	return Gear.text_decal(parent, text, pos, yaw, size, col, 0.14, spray, maxw, true)

## scritta a vernice spray, grande e mezza sbiadita: due passate sfalsate con poca opacita' (alone e colatura) come nei sotterranei
func _spray_label(parent: Node3D, text: String, pos: Vector3, yaw: float, size: float, col := Color(0.55, 0.06, 0.04), maxw := Gear.WALL_TEXT_MAXW) -> void:
	_label(parent, text, pos, yaw, size, Color(col.r, col.g, col.b, 0.9), true, maxw)

func _omni(pos: Vector3, col: Color, energy: float, rng_m: float, parent: Node3D = self, flicker := false) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng_m
	l.shadow_enabled = false
	l.position = pos
	parent.add_child(l)
	lights.append([l, energy, randf() * 100.0, flicker])
	return l

# ------------------------------------------------------------------ guscio dei container (cavi, con porta e collisione)
func _shell(p: PB, len: float, wid: float, hei: float, ds: float, door_z: float, door_w: float, ext: String, rear_open := false) -> void:
	var t := 0.12
	var hw := wid * 0.5
	var hl := len * 0.5
	# parete opposta alla porta
	p.box(Vector3(-ds * (hw - t * 0.5), hei * 0.5, 0), Vector3(t, hei, len), ext)
	p.solid(Vector3(-ds * (hw - t * 0.5), hei * 0.5, 0), Vector3(t, hei, len))
	# parete con la porta: due tratti e architrave
	var z0 := -hl
	var z1 := door_z - door_w * 0.5
	var z2 := door_z + door_w * 0.5
	var z3 := hl
	for seg in [[z0, z1], [z2, z3]]:
		var sl: float = seg[1] - seg[0]
		if sl > 0.05:
			p.box(Vector3(ds * (hw - t * 0.5), hei * 0.5, (seg[0] + seg[1]) * 0.5), Vector3(t, hei, sl), ext)
			p.solid(Vector3(ds * (hw - t * 0.5), hei * 0.5, (seg[0] + seg[1]) * 0.5), Vector3(t, hei, sl))
	p.box(Vector3(ds * (hw - t * 0.5), (2.25 + hei) * 0.5, door_z), Vector3(t, hei - 2.25, door_w), ext)
	p.solid(Vector3(ds * (hw - t * 0.5), (2.25 + hei) * 0.5, door_z), Vector3(t, hei - 2.25, door_w))
	# cornice della porta
	for sz in [-1.0, 1.0]:
		p.box(Vector3(ds * (hw + 0.01), 1.12, door_z + sz * (door_w * 0.5 + 0.03)), Vector3(0.05, 2.25, 0.06), "dark")
	p.box(Vector3(ds * (hw + 0.01), 2.27, door_z), Vector3(0.05, 0.06, door_w + 0.12), "dark")
	# testate
	p.box(Vector3(0, hei * 0.5, -hl + t * 0.5), Vector3(wid, hei, t), ext)
	p.solid(Vector3(0, hei * 0.5, -hl + t * 0.5), Vector3(wid, hei, t))
	if rear_open:
		pass
	p.box(Vector3(0, hei * 0.5, hl - t * 0.5), Vector3(wid, hei, t), ext)
	p.solid(Vector3(0, hei * 0.5, hl - t * 0.5), Vector3(wid, hei, t))
	# tetto
	p.rbox(Vector3(0, hei + 0.05, 0), Vector3(wid + 0.12, 0.12, len + 0.12), 0.04, ext)
	p.solid(Vector3(0, hei + 0.05, 0), Vector3(wid, 0.2, len))
	# pavimento visivo (senza collisione: il pavimento e' quello della sala)
	p.box(Vector3(0, 0.03, 0), Vector3(wid - 0.2, 0.04, len - 0.2), "dark")
	# nervature esterne
	var n := int(len / 0.55)
	for i in n:
		var z := -hl + 0.4 + i * (len - 0.8) / maxf(1.0, n - 1.0)
		p.box(Vector3(-ds * (hw + 0.02), hei * 0.5, z), Vector3(0.05, hei - 0.2, 0.07), ext)
		if z < z1 - 0.2 or z > z2 + 0.2:
			p.box(Vector3(ds * (hw + 0.02), hei * 0.5, z), Vector3(0.05, hei - 0.2, 0.07), ext)
	# zoccolo e angolari smussati
	p.box(Vector3(0, 0.12, 0), Vector3(wid + 0.1, 0.24, len + 0.1), "dark")

# ------------------------------------------------------------------ camper laboratorio
## sostituisce la grafica del guscio a scatole con il modello Blender; collisione e interno restano
func _container_model(root: Node3D, path: String, yaw: float) -> bool:
	if not ResourceLoader.exists(path):
		return false
	var shell: Node = root.get_child(root.get_child_count() - 1)
	for c in shell.get_children():
		if c is MeshInstance3D:
			(c as MeshInstance3D).visible = false
	var m: Node3D = load(path).instantiate()
	m.rotation.y = yaw
	root.add_child(m)
	Wheels.attach(m, "container")
	return true

func _camper() -> void:
	var cx := -3.95
	var cz := 12.5
	var len := 7.0
	var wid := 2.7
	var hei := 3.0
	var root := Node3D.new()
	root.name = "CamperLaboratorio"
	root.position = Vector3(cx, 0, cz)
	add_child(root)
	var p := PB.new()
	_shell(p, len, wid, hei, 1.0, 0.8, 1.15, "white")
	# strisce blu e rosse, finestre, prese d'aria, condizionatore sul tetto, antenna, pannello solare
	_strip(p, 1.37, 1.0, 0.22, len, 0.8, 1.15, "blue")
	_strip(p, 1.37, 0.82, 0.07, len, 0.8, 1.15, "red")
	_strip(p, -1.37, 1.0, 0.22, len, 99.0, 0.0, "blue")
	_strip(p, -1.37, 0.82, 0.07, len, 99.0, 0.0, "red")
	for z in [-2.4, -0.9, 2.2]:
		p.rbox(Vector3(1.37, 1.85, z), Vector3(0.05, 0.55, 0.85), 0.03, "dark")
		p.rbox(Vector3(1.395, 1.85, z), Vector3(0.03, 0.47, 0.77), 0.02, "glass")
	for z in [-2.0, 0.0, 2.0]:
		p.rbox(Vector3(0, hei + 0.22, z), Vector3(1.4, 0.28, 0.9), 0.06, "lgrey")
	p.rcyl(Vector3(0.9, hei + 0.45, 3.0), 0.02, 1.4, "dark", 1, 0.004, 6)
	p.rbox(Vector3(-0.6, hei + 0.2, -3.0), Vector3(1.0, 0.04, 0.8), 0.01, "blue")
	p.rbox(Vector3(0.4, hei + 0.2, -3.0), Vector3(1.0, 0.04, 0.8), 0.01, "blue")
	# lampeggiante di emergenza sul tetto
	p.rcyl(Vector3(0, hei + 0.22, 3.2), 0.12, 0.2, "red", 1, 0.02, 12)
	p.rbox(Vector3(1.37, 2.55, 2.8), Vector3(0.08, 0.15, 0.6), 0.02, "led")
	_hazard(p, Vector3(1.4, 1.45, 3.15), PI / 2, 0.32)
	var scocca := p.build_body("ScoccaCamper")
	root.add_child(scocca)
	solids_ref.append(["camper", scocca])
	# guscio esterno: modello Blender (tools/blender/camper.py); le collisioni a scatola restano quelle di _shell
	var cm := Gear.camper_shell()
	if cm != null:
		for c in scocca.get_children():
			if c is MeshInstance3D:
				(c as MeshInstance3D).visible = false
		root.add_child(cm)
	else:
		_decal(root, Vector3(1.43, 2.45, -1.6), PI / 2, 0.42)
		_decal(root, Vector3(-1.43, 2.0, 0.0), -PI / 2, 0.55)
		_label(root, "FIELD UNIT 2", Vector3(1.43, 1.55, -1.6), PI / 2, 0.16, Color(0.1, 0.1, 0.2))
	beacon = _omni(Vector3(0, hei + 0.6, 3.2), Color(1.0, 0.12, 0.05), 1.2, 6.0, root)
	_rect(cx, cz, wid, len)
	# interno
	var bx := -1.0   # lato banco (parete opposta alla porta: x negativo)
	# banco continuo lungo la parete di fondo con piano e cassettiera
	_prop(root, "camper_bench", Vector3(-0.95, 0.0, 0.0), PI / 2.0)      # banco, cassettiera e rack strumenti: modello proprio (tools/blender/camper_lab.py)
	# monitor, tastiere, laptop
	var lap := Modern.laptop()
	lap.position = Vector3(-0.9, 0.955, 0.3)
	lap.rotation.y = PI / 2 + PI
	lap.scale = Vector3.ONE * 1.3
	root.add_child(lap)
	# microscopio
	var mic := PB.new()
	mic.rbox(Vector3(0, 0.02, 0), Vector3(0.26, 0.04, 0.2), 0.01, "dark")
	mic.rcyl(Vector3(0, 0.2, 0.07), 0.03, 0.36, "lgrey", 1, 0.005, 10)
	mic.rbox(Vector3(0, 0.38, -0.03), Vector3(0.07, 0.07, 0.2), 0.01, "lgrey", Vector3(0.5, 0, 0))
	mic.rcyl(Vector3(0, 0.12, -0.04), 0.018, 0.14, "dark", 1, 0.003, 8)
	mic.rbox(Vector3(0, 0.1, 0.0), Vector3(0.18, 0.015, 0.14), 0.004, "steel")
	var micn := mic.build("Microscopio")
	micn.position = Vector3(-0.92, 0.955, 1.3)
	micn.rotation.y = PI / 2
	micn.scale = Vector3.ONE * 1.25
	root.add_child(micn)
	# frigo campioni: bianco con sportello vetrato e display blu
	_prop(root, "camper_fridge", Vector3(-1.0, 0.0, -3.3), PI / 2.0)
	# armadietti, bombole, tavolo e sgabello, cavi, estintore, centrifuga, lavagna, kit, casse, rivestimento e LED: un solo modello proprio (tools/blender/camper_interior.py)
	_prop(root, "camper_interior", Vector3.ZERO, 0.0)
	var q := PB.new()
	_hazard(q, Vector3(0.715, 1.5, -2.8), -PI / 2, 0.25)
	root.add_child(q.build("InternoCamper"))
	# contenitori di campioni con simbolo di rischio sul banco e a terra
	for def in [[-0.95, 0.955, -0.7, 0.28], [-0.95, 0.955, 0.05, 0.22]]:
		var bc := PB.new()
		bc.rbox(Vector3(0, def[3] * 0.5, 0), Vector3(0.3, def[3], 0.22), 0.02, "orange")
		bc.rbox(Vector3(0, def[3] + 0.015, 0), Vector3(0.32, 0.03, 0.24), 0.01, "dark")
		_hazard(bc, Vector3(0.16, def[3] * 0.5, 0), PI / 2, 0.14)
		var bn := bc.build("Contenitore")
		bn.position = Vector3(def[0], def[1], def[2])
		root.add_child(bn)
	# centrifuga, portaprovette, lavagnetta, kit di primo soccorso, casse di campioni
	# luce interna calda e bassa, LED sul soffitto
	_omni(Vector3(0, 2.2, -1.0), Color(1.0, 0.78, 0.5), 0.45, 5.0, root, true)
	_omni(Vector3(0, 2.2, 2.0), Color(1.0, 0.78, 0.5), 0.3, 4.0, root)
	# registratore digitale (interattivo) sul tavolo in fondo
	var rec := (load("res://assets/models/props/recorder.glb") as PackedScene).instantiate() as Node3D
	rec.position = Vector3(0.3, 0.75, 3.0)
	rec.scale = Vector3.ONE * 1.9
	rec.rotation.y = PI
	root.add_child(rec)
	# faretto sul registratore, spia di registrazione lampeggiante con alone rosso
	var rspot := SpotLight3D.new()
	rspot.light_color = Color(1.0, 0.92, 0.75)
	rspot.light_energy = 3.0
	rspot.spot_range = 3.0
	rspot.spot_angle = 28.0
	rspot.shadow_enabled = false
	rspot.position = Vector3(0.3, 1.9, 2.8)
	rspot.rotation_degrees = Vector3(-85, 0, 0)
	root.add_child(rspot)
	var rled := rec.find_child("RecLed", true, false) as Node3D
	var rglow := OmniLight3D.new()
	rglow.light_color = Color(1.0, 0.1, 0.05)
	rglow.light_energy = 0.0
	rglow.omni_range = 1.6
	rglow.shadow_enabled = false
	rglow.position = Vector3(0.3, 0.95, 3.0)
	root.add_child(rglow)
	var rtw := rglow.create_tween().set_loops()
	rtw.tween_callback(func():
		rglow.light_energy = 1.2
		if rled != null: rled.visible = true)
	rtw.tween_interval(0.5)
	rtw.tween_callback(func():
		rglow.light_energy = 0.0
		if rled != null: rled.visible = false)
	rtw.tween_interval(0.5)
	recorder = Interactable.new()
	recorder.prompt = "LBL_RECORDER"
	recorder.reach = 2.2
	recorder.position = Vector3(0.3, 1.0, 3.0)
	recorder.callback = start_recording
	root.add_child(recorder)
	room_pts["recorder"] = [root, Vector3(0.3, 0.15, 1.4)]

# ------------------------------------------------------------------ container campioni (danneggiato, aperto)
func _sample_trailer() -> void:
	var cx := -3.95
	var cz := -2.4
	var len := 7.0
	var wid := 2.7
	var hei := 3.0
	var root := Node3D.new()
	root.name = "ContainerCampioni"
	root.position = Vector3(cx, 0, cz)
	add_child(root)
	var p := PB.new()
	_shell(p, len, wid, hei, 1.0, 0.0, 1.3, "olive")
	_hazard(p, Vector3(1.4, 2.35, 2.4), PI / 2, 0.4)
	_hazard(p, Vector3(1.4, 2.35, -2.4), PI / 2, 0.4)
	root.add_child(p.build_body("ScoccaContainer"))
	solids_ref.append(["container", root.get_child(root.get_child_count() - 1)])
	if not _container_model(root, "res://assets/models/vehicles/container_campioni.glb", 0.0):
		_label(root, "SAMPLES", Vector3(1.42, 1.5, -2.9), PI / 2, 0.18, Color(0.1, 0.1, 0.1), true)
		_decal(root, Vector3(1.42, 2.4, -0.1), PI / 2, 0.36, Color(0.95, 0.95, 0.9))
		_decal(root, Vector3(-1.42, 1.8, 0.0), -PI / 2, 0.5, Color(0.95, 0.95, 0.9))
		_label(root, "BIOHAZARD", Vector3(1.42, 1.9, 2.4), PI / 2, 0.16, Color(0.1, 0.1, 0.1))
	_rect(cx, cz, wid, len)
	var q := PB.new()
	# scaffalature con contenitori etichettati lungo la parete di fondo: modello proprio (tools/blender/trailer_shelf.py)
	_prop(root, "trailer_shelf", Vector3(-1.1, 0.0, 0.0), PI / 2.0)
	# bombole e casse
	var gases := PB.new()
	for k in 2:
		gases.add(Geo.lathe([Vector2(0, 0), Vector2(0.1, 0), Vector2(0.115, 0.04), Vector2(0.115, 1.05), Vector2(0.09, 1.28), Vector2(0.03, 1.34), Vector2(0.03, 1.4), Vector2(0, 1.4)], 14), Transform3D(Basis.IDENTITY, Vector3(0.9, 0, 2.9 - k * 0.3)), ["green", "blue"][k])
	root.add_child(gases.build("BomboleC"))
	for def in [[0.6, 2.9, 0.5], [0.7, 1.9, 0.4]]:
		q.rbox(Vector3(def[0] * 0.2 + 0.3, def[2] * 0.5, -3.0), Vector3(0.8, def[2], 0.5), 0.03, "grey")
	# banco da laboratorio lungo la parete destra: microscopi, ecografo, computer, portaprovette, centrifuga
	_prop(root, "trailer_bench", Vector3(1.08, 0.0, -2.05), 0.0)      # banco con microscopi, provette e centrifuga: modello proprio (tools/blender/trailer_bench.py)
	var bench := StaticBody3D.new()
	bench.name = "BancoLab"
	var bcs := CollisionShape3D.new()
	var bbs := BoxShape3D.new()
	bbs.size = Vector3(0.55, 0.85, 2.4)
	bcs.shape = bbs
	bcs.position = Vector3(1.08, 0.425, -2.05)
	bench.add_child(bcs)
	root.add_child(bench)
	var lap2 := Modern.laptop()
	lap2.position = Vector3(1.08, 0.845, -1.5)
	lap2.rotation.y = PI / 2 + PI
	lap2.scale = Vector3.ONE * 1.3
	root.add_child(lap2)
	var econ := _prop(root, "trailer_echo", Vector3(0.7, 0, 1.8), PI / 2 + 0.25)      # ecografo su carrello: modello proprio
	var ebody := StaticBody3D.new()
	var ecs := CollisionShape3D.new()
	var ebs := BoxShape3D.new()
	ebs.size = Vector3(0.55, 1.5, 0.5)
	ecs.shape = ebs
	ecs.position = Vector3(0, 0.75, 0)
	ebody.add_child(ecs)
	econ.add_child(ebody)
	# contenitore del campione: scatola di acciaio al centro, coperchio divelto, liquido verde e fumo, vetri rotti
	var cont := Node3D.new()
	cont.name = "ContenitoreCampione"
	cont.position = Vector3(0.0, 0, 0.3)
	root.add_child(cont)
	var cp := PB.new()
	cp.rbox(Vector3(0, 0.55, 0), Vector3(0.95, 1.1, 0.8), 0.06, "steel")
	cp.rbox(Vector3(0, 1.02, 0), Vector3(0.78, 0.1, 0.62), 0.03, "screen_g")
	cp.rbox(Vector3(0.15, 1.19, 0.3), Vector3(0.95, 0.08, 0.8), 0.03, "steel", Vector3(0.55, 0.2, 0.9))
	for k in 4:
		cp.rbox(Vector3(-0.42 + k * 0.28, 0.1, 0.41), Vector3(0.04, 0.12, 0.02), 0.004, "dark")
	_hazard(cp, Vector3(0.0, 0.62, 0.411), 0.0, 0.34)
	cp.rbox(Vector3(0.5, 0.02, 0.55), Vector3(0.7, 0.01, 0.6), 0.004, "screen_g")
	cp.rbox(Vector3(-0.2, 0.015, 0.7), Vector3(0.5, 0.01, 0.4), 0.004, "screen_g")
	for k in 6:
		cp.rbox(Vector3(-0.5 + k * 0.22, 0.01, 0.8 - (k % 3) * 0.15), Vector3(0.05, 0.01, 0.04), 0.002, "glass", Vector3(0, k, 0))
	cont.add_child(cp.build("ContenitoreMesh"))
	var cbody := StaticBody3D.new()
	var ccs := CollisionShape3D.new()
	var cbs := BoxShape3D.new()
	cbs.size = Vector3(0.95, 1.1, 0.8)
	ccs.shape = cbs
	ccs.position = Vector3(0, 0.55, 0)
	cbody.add_child(ccs)
	cont.add_child(cbody)
	sample_light = _omni(Vector3(0, 1.4, 0.3), Color(0.35, 1.0, 0.45), 1.5, 5.0, root, true)
	_omni(Vector3(0, 2.5, -1.5), Color(1.0, 0.82, 0.58), 0.4, 5.0, root)
	var li := PB.new()
	for z in [-2.0, 1.2]:
		li.rbox(Vector3(0, hei - 0.1, z), Vector3(0.12, 0.04, 1.2), 0.01, "led")
	root.add_child(li.build("LedSoffitto2"))
	root.add_child(q.build("InternoContainer"))
	var ln2 := PB.new()
	ln2.box(Vector3(-1.225, 1.45, 0), Vector3(0.02, 2.8, 6.76), "lining")
	ln2.box(Vector3(0, 2.92, 0), Vector3(2.5, 0.02, 6.76), "lining")
	ln2.box(Vector3(0, 1.45, 3.32), Vector3(2.5, 2.8, 0.02), "lining")
	ln2.box(Vector3(1.225, 1.45, 2.4), Vector3(0.02, 2.8, 1.8), "lining")
	ln2.box(Vector3(1.225, 1.45, -2.3), Vector3(0.02, 2.8, 2.6), "lining")
	ln2.box(Vector3(0, 0.055, 0), Vector3(2.4, 0.02, 6.7), "rubber")
	for i in 3:
		ln2.add(Geo.lathe([Vector2(0, 0), Vector2(0.14, 0), Vector2(0.16, 0.03), Vector2(0.16, 0.7), Vector2(0.11, 0.8), Vector2(0, 0.8)], 16), Transform3D(Basis.IDENTITY, Vector3(0.75, 0.25, -2.6 + i * 0.4)), "lgrey")
	ln2.rbox(Vector3(0.75, 0.2, -2.2), Vector3(0.5, 0.05, 1.4), 0.01, "steel")
	root.add_child(ln2.build("RivestimentoContainer"))
	# fumo verde che sale dal contenitore
	var sm := CPUParticles3D.new()
	sm.amount = 18
	sm.lifetime = 4.0
	sm.direction = Vector3.UP
	sm.spread = 20.0
	sm.initial_velocity_min = 0.2
	sm.initial_velocity_max = 0.45
	sm.gravity = Vector3(0, 0.05, 0)
	sm.scale_amount_min = 0.4
	sm.scale_amount_max = 0.9
	var sph := SphereMesh.new()
	sph.radius = 0.14
	sph.height = 0.28
	sph.radial_segments = 6
	sph.rings = 3
	sm.mesh = sph
	var sm_mat := StandardMaterial3D.new()
	sm_mat.albedo_color = Color(0.3, 0.9, 0.4, 0.18)
	sm_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.material_override = sm_mat
	sm.position = Vector3(0, 1.2, 0.3)
	root.add_child(sm)

# ------------------------------------------------------------------ rimorchio scuro (da dove escono i topi)
func _dark_trailer() -> void:
	var cx := 3.95
	var cz := -1.6
	var len := 7.0
	var wid := 2.7
	var hei := 3.0
	var root := Node3D.new()
	root.name = "RimorchioScuro"
	root.position = Vector3(cx, 0, cz)
	add_child(root)
	var p := PB.new()
	# porta laterale verso la sala (ds=-1), il retro (-z) e' aperto/divelto: niente testata dietro
	_shell(p, len, wid, hei, -1.0, 1.0, 1.2, "grey")
	p.box(Vector3(0.0, 0.3, -3.5), Vector3(0.1, 0.1, 0.1), "dark")
	_hazard(p, Vector3(-1.4, 2.3, 2.5), -PI / 2, 0.38)
	root.add_child(p.build_body("ScoccaRimorchio"))
	solids_ref.append(["rimorchio", root.get_child(root.get_child_count() - 1)])
	if not _container_model(root, "res://assets/models/vehicles/container_rimorchio.glb", PI):
		_label(root, "UNIT C", Vector3(-1.42, 1.3, -1.8), -PI / 2, 0.2, Color(0.9, 0.9, 0.9))
		_decal(root, Vector3(-1.42, 2.3, 0.0), -PI / 2, 0.36, Color(0.95, 0.95, 0.9))
		_decal(root, Vector3(1.42, 1.8, 0.0), PI / 2, 0.5, Color(0.95, 0.95, 0.9))
	_rect(cx, cz, wid, len)
	# la testata di fondo (z=-3.5) ha un grosso squarcio: copriamo la collisione con un varco centrale rimuovendo visuale con un riquadro nero
	var q := PB.new()
	q.rbox(Vector3(0.7, 0.5, 2.5), Vector3(0.7, 1.0, 0.7), 0.04, "wood")
	q.rbox(Vector3(0.9, 0.4, 0.6), Vector3(0.6, 0.8, 0.9), 0.04, "khaki")
	q.rbox(Vector3(-0.8, 0.12, -1.8), Vector3(0.5, 0.2, 0.5), 0.02, "dark")
	root.add_child(q.build("InternoRimorchio"))
	# tubo e rete dell'impianto di aerazione, un faretto da emergenza rosso
	_omni(Vector3(0.0, 2.6, 2.0), Color(1.0, 0.2, 0.12), 0.9, 4.5, root, true)

# ------------------------------------------------------------------ cabine (motrici, modelli Blender nostri) e attrezzatura esterna
func _cabs() -> void:
	# cabina del camper (furgone nostro, cab_van.glb) davanti al camper, a sinistra
	var van := Modern.cab("van", "van", 1.6, Color(0.78, 0.8, 0.84), Vector3(2.0, 2.3, 4.4))
	van.position = Vector3(-3.95, 0.0, 6.2)
	add_child(van)
	solids_ref.append(["cabina camper", van])
	_rect(-3.95, 6.2, 2.4, 4.4)
	# motrice del container campioni
	var tr := Modern.cab("truck", "truck", 1.55, Color(0.62, 0.7, 0.62), Vector3(2.4, 3.1, 4.6))
	tr.position = Vector3(-3.95, 0.0, -8.4)
	add_child(tr)
	solids_ref.append(["motrice", tr])
	_rect(-3.95, -8.4, 2.4, 4.6)
	# furgone del convoglio parcheggiato a destra
	var amb := Modern.cab("ambulance", "ambulance", 1.45, Color(0.9, 0.9, 0.9), Vector3(2.0, 2.7, 5.0))
	amb.position = Vector3(3.9, 0.0, 12.2)
	amb.rotation.y = deg_to_rad(8)
	add_child(amb)
	solids_ref.append(["ambulanza", amb])
	_rect(3.9, 12.2, 2.4, 5.0)

## ragnatele agli angoli del container campioni e sopra il punto dove escono i ragni
func _webs() -> void:
	var specs := [
		[Vector3(-2.62, 3.0, -5.9), Vector3(0, 90, 0), 1.3, 0],
		[Vector3(-2.62, 3.0, 1.1), Vector3(0, 90, 0), 1.1, 1],
		[Vector3(-5.3, 3.0, 1.12), Vector3(0, 0, 0), 1.2, 2],
		[Vector3(-5.3, 3.0, -5.92), Vector3(0, 180, 0), 1.4, 3],
		[Vector3(3.9, 2.6, -6.8), Vector3(55, 20, 0), 1.7, 1],
		[Vector3(4.4, 2.9, -5.6), Vector3(0, 90, 0), 1.3, 2],
	]
	for sp in specs:
		var w := Modern.cobweb(sp[2], sp[3])
		w.position = sp[0]
		w.rotation_degrees += sp[1]
		add_child(w)

func _equipment() -> void:
	# generatore diesel grande, casse, bombole, cavi, lampade LED su treppiede
	var g := Modern.portable_generator()
	g.position = Vector3(2.2, 0, 7.6)
	g.rotation.y = deg_to_rad(180)
	g.scale = Vector3.ONE * 1.4
	add_child(g)
	solids_ref.append(["generatore", g])
	_rect(2.2, 7.6, 1.2, 0.9, 0.3)
	for def in [[1.0, 17.0, 12.0], [5.2, 6.5, -20.0], [2.4, 2.0, 40.0], [0.4, -9.2, 5.0], [5.4, -6.6, 100.0]]:
		var cc := Modern.crate_case(Vector3(0.9, 0.5, 0.6), ["orange", "olive", "dark"][int(def[2]) % 3])
		cc.position = Vector3(def[0], 0, def[1])
		cc.rotation.y = deg_to_rad(def[2])
		add_child(cc)
		solids_ref.append(["valigia", cc])
		_rect(def[0], def[1], 0.9, 0.7, 0.2)
	for pos in [Vector2(0.9, 15.0), Vector2(0.6, -10.5)]:
		var tp := Modern.led_tripod(2.4)
		tp.position = Vector3(pos.x, 0, pos.y)
		add_child(tp)
		_omni(Vector3(pos.x, 2.4, pos.y + (-0.3 if pos.y > 0 else 0.3)), Color(1.0, 0.98, 0.92), 2.0, 13.0, self, true)
		_rect(pos.x, pos.y, 0.8, 0.8, 0.2)
	# bombole sciolte, fusti blu e taniche con simbolo di rischio vicino al generatore
	var gp := PB.new()
	for k in 2:
		gp.add(Geo.lathe([Vector2(0, 0), Vector2(0.27, 0), Vector2(0.3, 0.03), Vector2(0.3, 0.86), Vector2(0.27, 0.9), Vector2(0, 0.9)], 18), Transform3D(Basis.IDENTITY, Vector3(5.2 + k * 0.7, 0, 9.4)), "blue")
	for k in 2:
		_hazard(gp, Vector3(5.2 + k * 0.7, 0.5, 9.7), 0.0, 0.22)
	var gn := gp.build_body("BomboleEFusti")
	for def in [[5.4, 15.6, 1.3, 0.7], [5.45, 9.4, 1.6, 0.7]]:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(def[2], 1.4, def[3])
		cs.shape = bs
		cs.position = Vector3(def[0], 0.7, def[1])
		gn.add_child(cs)
	add_child(gn)
	solids_ref.append(["bombole e fusti", gn])
	# attrezzature modellate in Blender lungo la parete est: bombole, quadro elettrico, ventilatore, vagoncino, martello
	for def in [["cylinders", 5.4, 15.6, -90.0], ["cabinet", 5.62, 3.5, -90.0], ["fan", 5.2, -13.5, -90.0], ["ore_cart", 5.0, -14.9, -90.0], ["jackhammer", -4.6, -19.5, 70.0]]:
		var obj: StaticBody3D = Gear.cylinders() if def[0] == "cylinders" else (Gear.cabinet() if def[0] == "cabinet" else (Gear.fan() if def[0] == "fan" else (Gear.ore_cart() if def[0] == "ore_cart" else Gear.jackhammer())))
		obj.position = Vector3(def[1], 0, def[2])
		obj.rotation.y = deg_to_rad(def[3])
		add_child(obj)
		solids_ref.append(["attrezzatura", obj])
		_rect(def[1], def[2], 1.2, 1.2, 0.2)
	# arredi da deposito sotterraneo (modelli propri): scaffale con vecchi computer, carrello arancio, lampade a gabbia sulla parete est
	for def in [["shelfpc", 5.55, -6.0, -90.0, Vector3(1.2, 1.8, 0.5)], ["trolley", 4.2, -10.0, 25.0, Vector3(0.95, 1.3, 0.65)]]:
		var fb := StaticBody3D.new()
		fb.name = def[0]
		var fm: Node3D = Modern.prop_glb(def[0])
		fb.add_child(fm)
		var fcs := CollisionShape3D.new()
		var fbs := BoxShape3D.new()
		fbs.size = def[4]
		fcs.shape = fbs
		fcs.position = Vector3(0, def[4].y * 0.5, 0)
		fb.add_child(fcs)
		fb.position = Vector3(def[1], 0, def[2])
		fb.rotation.y = deg_to_rad(def[3])
		add_child(fb)
		solids_ref.append(["arredo", fb])
		_rect(def[1], def[2], 1.2, 1.2, 0.2)
	for lz in [-3.0, -12.0]:
		var lp: Node3D = Modern.prop_glb("cagelamp")
		lp.position = Vector3(5.72, 2.3, lz)
		lp.rotation.y = deg_to_rad(90.0)
		add_child(lp)
		_omni(Vector3(5.2, 2.2, lz), Color(1.0, 0.8, 0.45), 0.5, 5.0, self)
	# postazione scientifica in un angolo accanto ai veicoli: si accende da vicino, mostra BIOS e avvio Linux, poi il referto dell'energia sconosciuta
	var sc := SciConsole.new()
	sc.name = "ConsoleScientifica"
	sc.position = Vector3(5.0, 0, -21.2)
	sc.rotation.y = deg_to_rad(-90.0)
	add_child(sc)
	_rect(5.0, -19.8, 0.9, 5.4, 0.3)
	# generatore ausiliario accanto alla postazione: spento, va avviato dal giocatore
	var ag := Modern.portable_generator()
	ag.position = Vector3(4.2, 0, -16.9)
	ag.rotation.y = deg_to_rad(-90.0)
	ag.scale = Vector3.ONE * 1.1
	add_child(ag)
	solids_ref.append(["generatore aux", ag])
	_rect(4.2, -16.9, 1.1, 0.9, 0.3)
	var agi := Interactable.new()
	agi.prompt = "LBL_GENERATOR"
	agi.reach = 2.4
	agi.position = Vector3(4.2, 0.8, -16.9)
	agi.callback = func():
		if is_instance_valid(sc):
			sc.power_on()
		agi.queue_free()
	add_child(agi)
	# cavo di alimentazione dal generatore alla postazione, steso a terra con qualche fascetta
	var cab_pts := [Vector3(2.2, 0.035, 7.0), Vector3(2.7, 0.035, -2.0), Vector3(3.3, 0.035, -11.0), Vector3(3.8, 0.035, -16.0), Vector3(4.3, 0.035, -17.6), Vector3(4.7, 0.035, -18.4)]
	var cbm := MB.new(61)
	for ci in cab_pts.size() - 1:
		cbm.beam(cab_pts[ci], cab_pts[ci + 1], 0.055, 0.05, Vector3.UP)
	for ci in cab_pts.size():
		cbm.box(Transform3D(Basis.IDENTITY, cab_pts[ci] + Vector3(0, 0.0, 0)), Vector3(0.12, 0.07, 0.07))
	add_child(MB.instance(cbm.commit(Mats.plain(Color(0.05, 0.05, 0.055), 0.6)), "CavoConsole"))
	_rect(5.4, 15.6, 1.3, 0.7, 0.2)
	_rect(5.45, 9.4, 1.6, 0.7, 0.2)
	# cavo spesso che unisce generatore, camper e container
	var cb := PB.new()
	cb.rcyl(Vector3(-0.6, 0.035, 9.5), 0.03, 6.0, "dark", 2, 0.006, 6)
	cb.rcyl(Vector3(0.9, 0.035, 8.0), 0.03, 4.0, "dark", 0, 0.006, 6)
	add_child(cb.build("CaviGenerale"))
	# carrello portastrumenti (si muove da solo durante gli avvistamenti)
	var ct := PB.new()
	ct.rbox(Vector3(0, 0.55, 0), Vector3(0.7, 0.04, 0.45), 0.01, "steel")
	ct.rbox(Vector3(0, 0.95, 0), Vector3(0.7, 0.04, 0.45), 0.01, "steel")
	for sx in [-0.32, 0.32]:
		for sz in [-0.2, 0.2]:
			ct.rcyl(Vector3(sx, 0.5, sz), 0.015, 1.0, "grey", 1, 0.003, 6)
			ct.rcyl(Vector3(sx, 0.07, sz), 0.07, 0.05, "rubber", 0, 0.01, 10)
	ct.rbox(Vector3(0.1, 0.65, 0), Vector3(0.28, 0.18, 0.26), 0.02, "orange")
	ct.rbox(Vector3(-0.15, 1.02, 0), Vector3(0.25, 0.1, 0.2), 0.02, "dark")
	cart = ct.build_body("CarrelloStrumenti")
	var ccs := CollisionShape3D.new()
	var cbs := BoxShape3D.new()
	cbs.size = Vector3(0.75, 1.0, 0.5)
	ccs.shape = cbs
	ccs.position.y = 0.5
	cart.add_child(ccs)
	cart.position = Vector3(0.7, 0, 3.4)
	cart.rotation.y = deg_to_rad(90)
	add_child(cart)
	# secchio di metallo in equilibrio sulla mensola del rimorchio: cadra' durante gli avvistamenti
	var res = load("res://assets/props/Bucket_Metal.gltf")
	bucket = res.instantiate() if res != null else Node3D.new()
	bucket.position = Vector3(0.7, 1.0, 3.4)
	bucket.scale = Vector3.ONE * 1.1
	add_child(bucket)

# ------------------------------------------------------------------ fondo della sala: macerie, fusto, ex membro
func _far_end() -> void:
	# strettoia verso le rovine, chiusa da un cumulo di massi
	rubble = Node3D.new()
	rubble.name = "Macerie"
	rubble.position = Vector3(0, 0, -25.4)
	add_child(rubble)
	var rb := MB.new(81)
	var rr := RandomNumberGenerator.new()
	rr.seed = 4411
	# due cumuli ai lati del sigillo (massi facettati grandi alla base, piccoli in cima) e ghiaia al centro
	for side in [-1.0, 1.0]:
		for i in 60:
			var ux := rr.randf()
			var px: float = side * (0.9 + ux * 1.6)
			var pz: float = rr.randf_range(0.2, 2.5)
			var hmax: float = 2.9 * (1.0 - ux * 0.75) * (1.0 - abs(pz - 1.3) / 2.6)
			var py: float = rr.randf() * maxf(hmax, 0.1)
			var sz := lerpf(0.7, 0.22, py / 2.9) * rr.randf_range(0.8, 1.3)
			rb.blob(Transform3D(Basis(Vector3.UP, rr.randf() * TAU).rotated(Vector3(1, 0, 0), rr.randf_range(-0.4, 0.4)), Vector3(px, py + sz * 0.5, pz)), Vector3(sz * 1.2, sz, sz * 1.1), 8, 5, 0.3, Color.WHITE, true)
	for i in 40:
		var gx := rr.randf_range(-2.7, 2.7)
		var gz := rr.randf_range(1.0, 3.2)
		var gs := rr.randf_range(0.06, 0.16)
		rb.blob(Transform3D(Basis(Vector3.UP, rr.randf() * TAU), Vector3(gx, gs * 0.5, gz)), Vector3(gs * 1.3, gs, gs), 6, 4, 0.3, Color.WHITE, true)
	# rottami metallici che spuntano dai cumuli: putrelle piegate, lamiera, bidone schiacciato, tubo
	var sc := PB.new()
	sc.rbox(Vector3(-1.9, 1.1, 1.5), Vector3(0.16, 0.16, 2.2), 0.01, "rust", Vector3(0.5, 0.4, 0.2))
	sc.rbox(Vector3(-1.55, 0.7, 1.9), Vector3(0.12, 0.45, 1.4), 0.01, "steel", Vector3(0.3, 0.6, 0.9))
	sc.rbox(Vector3(1.8, 1.25, 1.4), Vector3(0.18, 0.18, 2.6), 0.01, "rust", Vector3(-0.4, -0.3, 0.25))
	sc.rbox(Vector3(2.1, 0.5, 2.0), Vector3(1.0, 0.04, 0.7), 0.005, "steel", Vector3(0.35, 0.5, 0.25))
	sc.rbox(Vector3(-2.3, 0.45, 2.3), Vector3(0.9, 0.04, 0.6), 0.005, "rust", Vector3(-0.2, 0.2, -0.3))
	sc.rcyl(Vector3(2.35, 0.4, 2.7), 0.28, 0.8, "orange", 0, 0.02, 12)
	sc.rcyl(Vector3(-1.2, 0.35, 2.9), 0.09, 1.8, "lgrey", 2, 0.01, 8)
	rubble.add_child(sc.build("Rottami"))
	# filo di gas verde che trapela dal blocco: poco, ma visibile (si ferma quando il varco si apre perche' la roccia cade)
	var gas := CPUParticles3D.new()
	gas.name = "GasVerde"
	gas.amount = 14
	gas.lifetime = 4.5
	gas.preprocess = 4.5
	gas.position = Vector3(0.2, 0.9, 1.5)
	gas.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	gas.emission_box_extents = Vector3(1.6, 0.6, 0.2)
	gas.direction = Vector3(0, 0.3, 1)
	gas.spread = 25.0
	gas.initial_velocity_min = 0.08
	gas.initial_velocity_max = 0.25
	gas.gravity = Vector3(0, 0.03, 0)
	gas.scale_amount_min = 0.9
	gas.scale_amount_max = 1.6
	var gcv := Curve.new()
	gcv.add_point(Vector2(0, 0.4))
	gcv.add_point(Vector2(1, 1.6))
	gas.scale_amount_curve = gcv
	var gg := Gradient.new()
	gg.offsets = PackedFloat32Array([0.0, 0.25, 0.7, 1.0])
	gg.colors = PackedColorArray([Color(0.4, 1.0, 0.3, 0.0), Color(0.4, 1.0, 0.3, 0.32), Color(0.3, 0.9, 0.25, 0.2), Color(0.3, 0.8, 0.2, 0.0)])
	gas.color_ramp = gg
	var gq := QuadMesh.new()
	gq.size = Vector2(1.0, 1.0)
	gas.mesh = gq
	var gm := StandardMaterial3D.new()
	gm.albedo_texture = ExplosiveBarrel._puff_tex()
	gm.vertex_color_use_as_albedo = true
	gm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	gm.billboard_keep_scale = true
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.cull_mode = BaseMaterial3D.CULL_DISABLED
	gas.material_override = gm
	rubble.add_child(gas)
	var gl := OmniLight3D.new()
	gl.light_color = Color(0.3, 1.0, 0.3)
	gl.light_energy = 0.35
	gl.omni_range = 4.0
	gl.position = Vector3(0, 1.2, 1.8)
	rubble.add_child(gl)
	rubble.add_child(MB.instance(rb.commit(_rubble_mat()), "Massi"))
	# travi di sostegno spezzate che spuntano dal cumulo
	var tb := MB.new(83)
	for i in 6:
		tb.box(Transform3D(Basis(Vector3(0, 0, 1), -0.7 + i * 0.28).rotated(Vector3.UP, 0.3 - i * 0.12), Vector3(-2.0 + i * 0.85, 1.3 + (i % 2) * 0.6, 0.55)), Vector3(0.14, 0.16, 2.3 - (i % 3) * 0.4))
	rubble.add_child(MB.instance(tb.commit(Mats.plain(Color(0.2, 0.13, 0.07), 0.9)), "TraviSpezzate"))
	# lastra di roccia dietro le macerie: la parete non mostra mai il buio del cunicolo prima dell'esplosione
	var back := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(7.0, 4.4, 0.6)
	back.mesh = bm
	back.material_override = Mats.rock_wall()
	back.position = Vector3(0, 1.9, -0.55)
	rubble.add_child(back)
	rubble_body = StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(6.4, 4.0, 1.8)
	cs.shape = bs
	cs.position = Vector3(0, 2.0, 0)
	rubble_body.add_child(cs)
	var cs_seal := CollisionShape3D.new()      # tampone di calcestruzzo del sigillo: ha la sua collisione, cosi' i cartelli si appoggiano alla parete invece di nascondersi
	var bs_seal := BoxShape3D.new()
	bs_seal.size = Vector3(4.8, 3.3, 0.25)
	cs_seal.shape = bs_seal
	cs_seal.position = Vector3(0, 1.65, 1.15)
	rubble_body.add_child(cs_seal)
	rubble.add_child(rubble_body)
	# il cunicolo e' stato chiuso di proposito: tampone di calcestruzzo, piastra d'acciaio saldata, nastro, sigilli e cartelli
	var sl := PB.new()
	sl.rbox(Vector3(0, 1.65, 1.15), Vector3(4.8, 3.3, 0.25), 0.03, "concrete")
	sl.rbox(Vector3(0, 1.7, 1.3), Vector3(2.4, 1.7, 0.06), 0.01, "grey")
	for bx in [-1.05, 1.05]:
		for by in [1.0, 2.4]:
			sl.rcyl(Vector3(bx, by, 1.345), 0.035, 0.03, "dark", 2, 0.005, 8)
	sl.rbox(Vector3(-1.9, 1.65, 1.35), Vector3(0.18, 3.3, 0.14), 0.01, "dark")
	sl.rbox(Vector3(1.9, 1.65, 1.35), Vector3(0.18, 3.3, 0.14), 0.01, "dark")
	sl.rbox(Vector3(0, 0.5, 1.5), Vector3(4.8, 0.18, 0.22), 0.02, "yellow")
	sl.rbox(Vector3(0, 0.5, 1.51), Vector3(4.6, 0.04, 0.2), 0.005, "dark")
	for sg in [-1.0, 1.0]:      # nastro giallo e nero in diagonale
		sl.rbox(Vector3(0, 1.7, 1.55), Vector3(5.2, 0.12, 0.012), 0.003, "yellow", Vector3(0, 0, sg * 0.5))
	for k in 3:                 # cordoli di calcestruzzo colato
		sl.rbox(Vector3(-1.5 + k * 1.5, 3.1, 1.3), Vector3(1.1, 0.25, 0.3), 0.06, "concrete")
	rubble.add_child(sl.build("SigilloCunicolo"))
	if _gsign(rubble, "sign_sealed", Vector3(0, 2.0, 1.37), 0.0) == null:
		_label(rubble, "ACCESS SEALED", Vector3(0, 2.15, 1.37), 0.0, 0.2, Color(0.75, 0.1, 0.08))
		_label(rubble, "MDSC LAB - DO NOT OPEN", Vector3(0, 1.85, 1.37), 0.0, 0.11, Color(0.95, 0.9, 0.8), true)
		_label(rubble, "SEALED / DO NOT OPEN", Vector3(0, 1.62, 1.37), 0.0, 0.09, Color(0.95, 0.9, 0.8))
	for sd in [["sign_noentry", -1.05, 2.7], ["sign_warn", 1.05, 2.7]]:      # al centro e in alto: ai lati i massi li nascondevano
		var sgn: Node3D = Modern.prop_glb(sd[0])
		if not GSigns.old_mode():      # Stessi cartelli, modelli dell'atlante condiviso (teschio / alta tensione)
			sgn = GSigns.make("sign_danger_skull" if sd[0] == "sign_noentry" else "sign_high_voltage")
		sgn.position = Vector3(sd[1], sd[2], 1.285)
		sgn.scale = Vector3.ONE * (1.5 if GSigns.old_mode() else 1.15)
		sgn.add_to_group("wall_mount")      # Il livello li appoggia alla parete vera del sigillo (raggio verso il retro), se non c'e' si nascondono
		sgn.set_meta("mount_h", 0.0)
		rubble.add_child(sgn)
	_omni(Vector3(0, 2.7, -22.6), Color(0.85, 0.92, 1.0), 0.9, 5.5, self)     # lampada di segnalazione sul sigillo
	# polvere che filtra dalle macerie
	_omni(Vector3(0, 2.2, -23.2), Color(1.0, 0.6, 0.3), 0.7, 6.0, self, true)
	# fusto esplosivo
	drum = ExplosiveBarrel.make()
	drum.position = Vector3(0.9, 0, -22.3)
	add_child(drum)
	drum.exploded.connect(_on_drum)
	drum.armed_check = func(): return drum_armed
	_rect(0.9, -22.3, 0.8, 0.8, 0.3)
	# due fusti comuni accanto, per far capire quale e' diverso
	var extra := Modern.crate_case(Vector3(0.8, 0.5, 0.5), "olive")
	extra.position = Vector3(-1.2, 0, -21.4)
	add_child(extra)

## roccia (texture nostra pd_dark_rock) proiettata in triplanare sui massi; luce propria leggera per non perdersi nel buio
## fondo del cunicolo oltre il blocco: muro di mattoni e cemento con portone blindato a due ante ondulate color sabbia-rosato (stile deposito),
## stella rossa e scritte cirilliche a vernice spray invecchiata; un comando accanto apre le ante su un vestibolo cieco (la tappa C non e' iniziata)
var bunker_open := false
var lenin_said := false
var lab_t := 0.0
var lab_lit := false          # neon accesi
var lab_glass_m: StandardMaterial3D
var lab_frost_m: StandardMaterial3D
var lab_corr_m: StandardMaterial3D
var lab_corr_l: OmniLight3D
var lab_switch_led: StandardMaterial3D
var lab_screen_mat: StandardMaterial3D
var lab_hint := 0
var hall_c := Vector3.ZERO         # centro del salone dell'incrocio (coordinate di Sala4)
const TRAIN_TRACK_END := 176.0   # fine del binario 1 (coordinate locali della stazione)
const TRAIN_HALL_X := 140.0      # inizio della stazione di arrivo (fine della galleria)
const TRAIN_RUN := 207.0         # corsa massima del treno (m): dalla partenza fino ai respingenti della stazione dell'energia; naso a 70,7 m + corsa = 277,7, respingente a 279,1
const TRAIN_RUN_LAB := 100.0     # corsa finche' la porta stagna del settore B e' chiusa (senza corrente): il treno si ferma nella stazione dei laboratori
const ARCADE_DOOR_X := 62.0   # porta della sala giochi nella parete sud della stazione (coordinate locali)
const STA_SHIFT := 8.0      # di quanto e' piu' lungo il corridoio verso la stazione
const DEP_TUNNEL_X := 47.5  # Fondo del tronco di galleria dietro il treno in partenza (la stazione comincia a x 52): vagone e respingente entravano nel muro
const DC_SHIFT := 10.0      # di quanto e' piu' lungo il corridoio verso il data center
const COMMS_X := 49.0       # porta dell'ufficio comunicazioni sul corridoio del data center
var station_c := Vector3.ZERO
var comms_open := false
var comms_leaf: Node3D
var comms_block: StaticBody3D
var dc_c := Vector3.ZERO
var sala4_node: Node3D
var dc_log_i := 0
var data_recovered := false
var said_junction := false
var vent_spiders := false
var said_station := false
var said_dc := false
var lab_scouted := false
var office_key := false       # chiave degli uffici (sala 4)
var lab_sector_key := false   # chiave del settore laboratori: sta nell'ufficio 5 (biblioteca), apre la porta LABORATORIES in fondo alla sala 2
var mid_station: Node3D
var reactor_key := false       # chiave del pannello del reattore: sta nella mensa della stazione intermedia
var reactor_key_pickup: Node3D
var mid_hint_done := false
var dc_key := false           # chiave di data center e stazione: sta DENTRO i laboratori, apre le due porte del salone dell'incrocio
var labs_open := false
var dc_door_open := [false, false]
var dc_door_leaves: Array = []
var dc_door_blocks: Array = []
var sala2_node: Node3D
var said_labs := false
var said_o5 := false
var lab_key := false          # chiave elettronica presa
var lab_reader_mat: StandardMaterial3D
var lab_power := false        # generatore della base avviato
var lab_blend := 0.0          # 0 = ambiente della miniera (verdastro, nebbia), 1 = laboratorio illuminato (neutro, limpido)
var env_orig := {}
var gate_leaves: Array = []
var gate_block: StaticBody3D
var lab_neons: Array = []      # [materiale emissivo, luce, energia, acceso, indice]

func _brick_box(parent: Node3D, pos: Vector3, size: Vector3, tint := Color(0.85, 0.8, 0.76)) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var m := Mats.ph("bunker_brick", "Bricks084", tint)
	var mm := m.duplicate() as StandardMaterial3D
	mm.uv1_triplanar = true
	mm.uv1_scale = Vector3(0.6, 0.6, 0.6)
	mi.material_override = mm
	mi.position = pos
	parent.add_child(mi)

## stella spray: poligono a 5 punte con bordo sfumato, macchie di vernice consumata e colature
static func _spray_star_tex() -> ImageTexture:
	var n := 192
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var fn := FastNoiseLite.new()
	fn.seed = 12
	fn.frequency = 0.07
	var pts: Array[Vector2] = []
	for i in 10:
		var rr := 0.44 if i % 2 == 0 else 0.18
		var an := PI * 0.5 + i * PI / 5.0
		pts.append(Vector2(0.5 + cos(an) * rr, 0.46 - sin(an) * rr))
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var drips := [[0.38, 0.86], [0.52, 0.98], [0.66, 0.74]]
	for y in n:
		for x in n:
			var q := Vector2(x + 0.5, y + 0.5) / float(n)
			var inside := Geometry2D.is_point_in_polygon(q, PackedVector2Array(pts))
			var a := 0.0
			if inside:
				a = 1.0
			for dr in drips:
				if absf(q.x - float(dr[0])) < 0.012 and q.y > 0.6 and q.y < float(dr[1]) and Geometry2D.is_point_in_polygon(Vector2(q.x, 0.62), PackedVector2Array(pts)):
					a = 0.8
			var wear := fn.get_noise_2d(x * 1.7, y * 1.7) * 0.5 + 0.5
			a *= clampf(wear * 1.4 + 0.25, 0.55, 1.0)
			a *= 0.85 + 0.15 * rng.randf()
			img.set_pixel(x, y, Color(1, 1, 1, clampf(a, 0.0, 1.0)))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _bunker() -> void:
	var bz := -45.4
	var bk := Node3D.new()
	bk.name = "Bunker"
	bk.position = Vector3(0, 0, bz)
	add_child(bk)
	# muro di blocchi di cemento (modello Blender bunker_wall), due ante ondulate (bunker_leaf_l / _r)
	bk.add_child((load(Gear.PR + "bunker_wall.glb") as PackedScene).instantiate())
	var leaves := []
	for sd in [-1.0, 1.0]:
		var lf := Node3D.new()
		lf.name = "Anta" + ("S" if sd < 0 else "D")
		lf.position = Vector3(sd * 0.75, 0, 0.22)
		bk.add_child(lf)
		lf.add_child((load(Gear.PR + ("bunker_leaf_r.glb" if sd > 0 else "bunker_leaf_l.glb")) as PackedScene).instantiate())
		leaves.append(lf)
		lf.set_meta("sd", sd)
		# faccia interna dell'anta: stessa lamiera ondulata, rivolta verso la sala, si muove insieme all'anta
		var inner := (load(Gear.PR + ("bunker_leaf_r.glb" if sd > 0 else "bunker_leaf_l.glb")) as PackedScene).instantiate() as Node3D
		inner.name = "FacciaInterna"
		inner.rotation.y = PI
		inner.position = Vector3(0, 0, -0.5)
		lf.add_child(inner)
		DoorSolid.solid_auto(lf, "Portone del bunker " + ("S" if sd < 0 else "D"), "portone a due ante scorrevoli", func(): debug_gate_open())      # Collisione dell'anta che scorre con lei; la prova apre come il gioco (ante + blocco del varco)
	# stella rossa e scritte cirilliche a spray, consumate
	preload("res://scripts/world/door_dust.gd").place(bk, leaves)      # Portone impolverato, nessuno passa da anni
	var spr := _spray_star_tex()
	var sdc := Decal.new()
	sdc.name = "StellaSpray"
	sdc.texture_albedo = spr
	sdc.size = Vector3(1.15, 0.14, 1.15)
	sdc.modulate = Color(0.85, 0.08, 0.06)
	sdc.normal_fade = 0.0
	sdc.position = Vector3(0.0, 1.5, 0.1)
	sdc.basis = Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN)
	leaves[0].add_child(sdc)
	_label_q(leaves[1], "ЭКСПЕРИМЕНТАЛЬНАЯ", Vector3(0.05, 1.82, 0.125), 0.0, 0.085, Color(0.1, 0.09, 0.08, 1.0), Gear.WALL_TEXT_MAXW, true)
	_label_q(leaves[1], "БАЗА «ЛЕНИН»", Vector3(0.05, 1.68, 0.125), 0.0, 0.085, Color(0.1, 0.09, 0.08, 1.0), Gear.WALL_TEXT_MAXW, true)
	_label_q(leaves[1], "СССР", Vector3(0.0, 1.38, 0.1), 0.0, 0.2, Color(0.85, 0.08, 0.06, 1.0), Gear.WALL_TEXT_MAXW, true)
	var vl: OmniLight3D = await _lab_room(bk, bz)
	var wall_body := StaticBody3D.new()
	for bx in [[Vector3(-2.6, 2.1, 0), Vector3(2.4, 4.4, 0.8)], [Vector3(2.6, 2.1, 0), Vector3(2.4, 4.4, 0.8)], [Vector3(0, 3.6, 0), Vector3(3.0, 1.6, 0.8)]]:
		var cw := CollisionShape3D.new()
		var bw := BoxShape3D.new()
		bw.size = bx[1]
		cw.shape = bw
		cw.position = bx[0]
		wall_body.add_child(cw)
	bk.add_child(wall_body)
	var door_block := StaticBody3D.new()
	gate_block = door_block
	gate_leaves = leaves
	var dcs := CollisionShape3D.new()
	var dbs := BoxShape3D.new()
	dbs.size = Vector3(3.0, 2.7, 0.2)
	dcs.shape = dbs
	dcs.position = Vector3(0, 1.35, 0.22)
	door_block.add_child(dcs)
	bk.add_child(door_block)
	_omni(Vector3(0, 3.0, bz + 1.0), Color(1.0, 0.25, 0.15), 0.45, 5.0, self, true)
	_omni(Vector3(0, 2.4, bz + 2.0), Color(1.0, 0.88, 0.7), 0.3, 5.0)
	# fumo verde che esce dall'angolo in alto a destra del portone: poco ma visibile
	var gas2 := CPUParticles3D.new()
	gas2.name = "FumoVerdePorta"
	gas2.amount = 10
	gas2.lifetime = 4.0
	gas2.preprocess = 4.0
	gas2.position = Vector3(1.5, 2.62, 0.55)
	gas2.direction = Vector3(0.25, 0.7, 0.5)
	gas2.spread = 22.0
	gas2.initial_velocity_min = 0.1
	gas2.initial_velocity_max = 0.3
	gas2.gravity = Vector3(0, 0.05, 0)
	gas2.scale_amount_min = 0.5
	gas2.scale_amount_max = 0.9
	var gcv2 := Curve.new()
	gcv2.add_point(Vector2(0, 0.4))
	gcv2.add_point(Vector2(1, 1.7))
	gas2.scale_amount_curve = gcv2
	var gg2 := Gradient.new()
	gg2.offsets = PackedFloat32Array([0.0, 0.25, 0.7, 1.0])
	gg2.colors = PackedColorArray([Color(0.4, 1.0, 0.3, 0.0), Color(0.4, 1.0, 0.3, 0.4), Color(0.3, 0.9, 0.25, 0.25), Color(0.3, 0.8, 0.2, 0.0)])
	gas2.color_ramp = gg2
	var gq2 := QuadMesh.new()
	gq2.size = Vector2(1.0, 1.0)
	gas2.mesh = gq2
	var gm2 := StandardMaterial3D.new()
	gm2.albedo_texture = ExplosiveBarrel._puff_tex()
	gm2.vertex_color_use_as_albedo = true
	gm2.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	gm2.billboard_keep_scale = true
	gm2.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm2.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm2.cull_mode = BaseMaterial3D.CULL_DISABLED
	gas2.material_override = gm2
	bk.add_child(gas2)
	_omni(Vector3(1.5, 2.5, bz + 1.0), Color(0.3, 1.0, 0.3), 0.2, 3.0)
	# comando di apertura sul muro, a destra del portone
	var open_gate := func():
		if bunker_open:
			return
		bunker_open = true
		GameState.say("MSG_BUNKER_OPEN")
		var vtw := create_tween()      # luce di emergenza rossa che sale piano mentre le ante scorrono: transizione graduale
		vtw.tween_property(vl, "light_energy", 0.8, 3.5).set_trans(Tween.TRANS_SINE)
		get_tree().create_timer(2.5).timeout.connect(func():
			GameState.say("MSG_DRONE_TOX_UP")
			if is_instance_valid(drone):
				drone.chirp())
		for lf2 in leaves:
			var tw := create_tween()
			tw.tween_property(lf2, "position:x", float(lf2.get_meta("sd")) * 2.2, 3.5).set_trans(Tween.TRANS_SINE)
		door_block.collision_layer = 0
		door_block.collision_mask = 0
		door_block.process_mode = Node.PROCESS_MODE_DISABLED
	# pannello a tastierino sul muro a destra del portone: codice a 4 cifre (suggerito dal drone)
	var cmd := Interactable.new()
	cmd.prompt = "LBL_BUNKER_PANEL"
	cmd.reach = 2.6
	cmd.position = Vector3(2.0, 1.3, bz + 0.8)
	cmd.callback = func():
		if bunker_open:
			return
		var hud = level.player.hud if level != null and level.player != null else null
		if hud != null and hud.keypad != null:
			if not hud.keypad.solved.is_connected(open_gate):
				hud.keypad.solved.connect(open_gate, CONNECT_ONE_SHOT)
			hud.keypad.open()
	add_child(cmd)
	bunker_cmd = cmd
	# aprire direttamente il portone non funziona: dice di usare il pannello
	var dcmd := Interactable.new()
	dcmd.prompt = "LBL_BUNKER_OPEN"
	dcmd.reach = 3.0
	dcmd.position = Vector3(0, 1.3, bz + 1.0)
	dcmd.callback = func():
		if bunker_open:
			return
		GameState.say("MSG_BUNKER_USE_PANEL")
	add_child(dcmd)

## dentro il laboratorio, a luci accese, l'ambiente diventa neutro e limpido (niente nebbia verdastra, ombre non tinte): la transizione e' graduale
func _lab_env(pl: Node3D, delta: float) -> void:
	var env: Environment = level.get("level_env") as Environment if level != null else null
	if env == null:
		return
	if env_orig.is_empty():
		env_orig = {"fog": env.fog_density, "amb": env.ambient_light_color, "ae": env.ambient_light_energy, "lut": env.adjustment_color_correction, "con": env.adjustment_contrast, "sat": env.adjustment_saturation, "fogc": env.fog_light_color}
	var l := to_local(pl.global_position)
	var inside := l.z < -45.2 or l.distance_to(VAULT_AT) < 15.0      # Anche la sala dei campioni ha la luce neutra della base, non il filtro verde della miniera
	var tgt := 1.0 if (inside and lab_lit) else 0.0
	lab_blend = move_toward(lab_blend, tgt, delta * 0.5)
	# nebbia: scende gradualmente avvicinandosi al portone aperto, cosi' la sala si vede dal cunicolo senza stacchi
	var near := clampf((-38.0 - l.z) / 7.2, 0.0, 1.0) if bunker_open else 0.0
	var fog_k := maxf(lab_blend, near * near * (3.0 - 2.0 * near) * 0.8)
	env.fog_density = lerpf(float(env_orig["fog"]), 0.004, fog_k)
	env.fog_light_color = (env_orig["fogc"] as Color).lerp(Color(0.35, 0.36, 0.38), fog_k)
	env.ambient_light_color = (env_orig["amb"] as Color).lerp(Color(0.62, 0.62, 0.64), lab_blend)
	env.ambient_light_energy = lerpf(float(env_orig["ae"]), 0.12, lab_blend)
	env.adjustment_contrast = lerpf(float(env_orig["con"]), 1.0, lab_blend)
	env.adjustment_saturation = lerpf(float(env_orig["sat"]), 1.0, lab_blend)
	env.adjustment_color_correction = null if lab_blend > 0.5 else env_orig["lut"]

## prova: porta del bunker gia' aperta (--gate): ante spalancate, collisione tolta, luci spente
func debug_gate_open() -> void:
	if bunker_open:
		return
	bunker_open = true
	for lf in gate_leaves:
		(lf as Node3D).position.x = float(lf.get_meta("sd")) * 2.2
	if gate_block != null:
		gate_block.collision_layer = 0
		gate_block.collision_mask = 0
		gate_block.process_mode = Node.PROCESS_MODE_DISABLED

## interruttore: i neon si accendono a scatti, uno dopo l'altro, e restano con un lieve sfarfallio; la luce della sala viene solo da loro
## porta della sala 2: telaio, targa smaltata (cirillico + italiano) e anta. style "glass" = porta blindata a vetri chiusa con lettore; "open" = anta d'acciaio spalancata sul guardaroba. yaw = verso l'interno della sala
static var _grime_cache: ImageTexture
## trama di sporco per le insegne: macchie scure da umidita', graffi chiari, angoli scrostati (tutto disegnato a codice)
static func _grime_tex() -> ImageTexture:
	if _grime_cache != null:
		return _grime_cache
	var w := 256
	var h := 86
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var fn := FastNoiseLite.new()
	fn.seed = 7
	fn.frequency = 0.035
	var rng := RandomNumberGenerator.new()
	rng.seed = 91
	for y in h:
		for x in w:
			var n := fn.get_noise_2d(float(x), float(y) * 1.5)
			var a := clampf((n - 0.05) * 2.4, 0.0, 0.75)
			var c := Color(0.1, 0.07, 0.04, a)
			var cx := minf(float(x), float(w - 1 - x))
			var cy := minf(float(y), float(h - 1 - y))
			if cx + cy < 22.0 and (x * 7 + y * 13) % 5 != 0:      # angolo scrostato: la vernice manca
				c = Color(0.45, 0.38, 0.3, 0.9)
			img.set_pixel(x, y, c)
	for k in 16:                                                    # graffi
		var sx := rng.randf_range(0.0, float(w))
		var sy := rng.randf_range(0.0, float(h))
		var ang := rng.randf_range(-0.6, 0.6)
		for t in int(rng.randf_range(20.0, 70.0)):
			var px := int(sx + cos(ang) * float(t))
			var py := int(sy + sin(ang) * float(t))
			if px >= 0 and px < w and py >= 0 and py < h:
				img.set_pixel(px, py, Color(0.85, 0.82, 0.7, 0.8))
	_grime_cache = ImageTexture.create_from_image(img)
	return _grime_cache

func _sala2_door(parent: Node3D, pos: Vector3, yaw: float, cyr: String, lat: String, style: String, ajar := 0.0, num := "") -> void:
	var d := Node3D.new()
	d.name = "Porta_" + lat
	d.position = pos
	d.rotation.y = yaw
	parent.add_child(d)
	_prop(d, "door_frame", Vector3.ZERO, 0.0)      # telaio porta: modello proprio (tools/blender/door_parts.py)
	if style == "glass":
		var lw := 1.62
		var lh := 2.36
		var lf := Node3D.new()
		lf.position = Vector3(0, 0, 0.19)
		d.add_child(lf)
		_prop(lf, "door_glass_frame", Vector3.ZERO, 0.0)      # cornice, fascia, maniglione, zoccolo e rete dell'anta: modello proprio
		DoorSolid.solid(lf, Vector3(lw, lh, 0.06), Vector3(0, lh / 2.0, 0), "Porta " + lat, "scorrevole a vetro (a mano)", func(): lf.position.x = -1.55)      # L'anta aperta resta solida
		var gm := StandardMaterial3D.new()
		gm.albedo_color = Color(0.55, 0.78, 0.82, 0.22)
		gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		gm.roughness = 0.05
		gm.metallic = 0.2
		gm.metallic_specular = 0.9
		var gl := MeshInstance3D.new()
		var gbm := BoxMesh.new()
		gbm.size = Vector3(lw - 0.2, lh - 0.28, 0.02)
		gl.mesh = gbm
		gl.material_override = gm
		gl.position = Vector3(0, lh / 2, 0)
		lf.add_child(gl)
		var fr := MeshInstance3D.new()
		var frb := BoxMesh.new()
		frb.size = Vector3(lw - 0.2, 0.3, 0.024)
		fr.mesh = frb
		var frm := StandardMaterial3D.new()
		frm.albedo_color = Color(0.85, 0.92, 0.95, 0.55)
		frm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		frm.roughness = 0.8
		fr.material_override = frm
		fr.position = Vector3(0, 1.55, 0)
		lf.add_child(fr)
		# lettore con LED rosso e tastierino accanto alla porta
		_prop(d, "door_reader", Vector3(1.15, 1.3, 0.0), 0.0)      # lettore con tastierino: modello proprio
		var it := Interactable.new()
		it.prompt = "LBL_SIDE_DOOR"
		it.reach = 2.0
		it.position = Vector3(0, 1.2, 0.9)
		var it2 := Interactable.new()          # stesso comando anche dal lato opposto
		it2.prompt = "LBL_SIDE_DOOR"
		it2.reach = 2.0
		it2.position = Vector3(0, 1.2, -0.9)
		if lat == "OFFICES" or lat == "LABORATORIES":
			var oblk := StaticBody3D.new()
			var ocs := CollisionShape3D.new()
			var osh := BoxShape3D.new()
			osh.size = Vector3(1.7, 2.4, 0.2)
			ocs.shape = osh
			oblk.add_child(ocs)
			oblk.position = Vector3(0, 1.2, 0.1)
			d.add_child(oblk)
			var is_labs := lat == "LABORATORIES"
			DoorSolid.set_fns(lf, func(): oblk.process_mode = Node.PROCESS_MODE_DISABLED; lf.position.x = -1.55, func(): oblk.process_mode = Node.PROCESS_MODE_INHERIT; lf.position.x = 0.0)      # Prova = stessa apertura del gioco (blocco tolto, anta che scorre)
			it.callback = func():
				if not (lab_sector_key if is_labs else office_key):
					GameState.say("MSG_LABS_NOKEY" if is_labs else "MSG_OFFICE_NOKEY")
					Objectives.lead("office5" if is_labs else "offices")      # Pista nel Diario
					return
				if it.enabled:
					it.enabled = false
					it2.enabled = false
					GameState.key_used("labsector" if is_labs else "offices")
					if is_labs:
						labs_open = true
					else:
						office_door_open = true
					GameState.say("MSG_LABS_OPEN" if is_labs else "MSG_OFFICE_OPEN")
					Sfx.play("pickup")
					oblk.process_mode = Node.PROCESS_MODE_DISABLED
					var otw := create_tween()
					otw.tween_property(lf, "position:x", -1.55, 1.6).set_trans(Tween.TRANS_SINE)
		else:
			it.callback = func(): GameState.say("MSG_DOOR_LOCKED2")
		it2.callback = it.callback
		d.add_child(it)
		d.add_child(it2)
	elif style == "steel":
		var hg := Node3D.new()
		hg.position = Vector3(-0.72, 0, 0.1)
		d.add_child(hg)
		var sp := PB.new()
		sp.rbox(Vector3(0.72, 1.1, 0), Vector3(1.44, 2.2, 0.06), 0.01, "grey")
		for py in [0.6, 1.7]:
			sp.rbox(Vector3(0.72, py, 0.04), Vector3(1.05, 0.8 if py > 1.0 else 0.7, 0.02), 0.01, "dark")
		sp.rbox(Vector3(1.26, 1.05, 0.06), Vector3(0.05, 0.4, 0.05), 0.01, "steel")
		sp.rbox(Vector3(0.72, 0.07, 0.04), Vector3(1.44, 0.14, 0.02), 0.003, "yellow")
		sp.rbox(Vector3(0.72, 1.55, 0.075), Vector3(0.2, 0.28, 0.006), 0.001, "paper", Vector3(0, 0, 0.12))
		sp.rbox(Vector3(0.45, 1.35, 0.075), Vector3(0.16, 0.22, 0.006), 0.001, "khaki", Vector3(0, 0, -0.2))
		sp.rbox(Vector3(0.9, 0.35, 0.075), Vector3(0.5, 0.18, 0.006), 0.001, "dark", Vector3(0, 0, 0.1))
		sp.rbox(Vector3(1.0, 0.2, 0.075), Vector3(0.22, 0.04, 0.006), 0.001, "dark", Vector3(0, 0, -0.4))
		sp.rbox(Vector3(0.72, 2.05, 0.075), Vector3(0.22, 0.14, 0.01), 0.003, "yellow")
		hg.add_child(sp.build("AntaChiusa"))
		DoorSolid.solid(hg, Vector3(1.44, 2.2, 0.07), Vector3(0.72, 1.1, 0), "Porta " + lat, "battente d'acciaio", func(): hg.rotation.y = -1.75, "aperta" if absf(ajar) > 0.3 else ("socchiusa" if absf(ajar) > 0.0 else "chiusa"), func(): hg.rotation.y = 0.0)      # Collisione che ruota con l'anta
		if num != "":
			_label_q(hg, num, Vector3(0.72, 2.05, 0.083), 0.0, 0.1, Color(0.1, 0.08, 0.05, 0.95))
		hg.rotation.y = -1.75 if absf(ajar) > 0.3 else ajar      # Una porta aperta lo e' del tutto (100 gradi): il varco resta largo
		var sblk := StaticBody3D.new()
		var scs := CollisionShape3D.new()
		var ssh := BoxShape3D.new()
		ssh.size = Vector3(1.5, 2.4, 0.15)
		scs.shape = ssh
		sblk.add_child(scs)
		sblk.position = Vector3(0, 1.2, 0.1)
		d.add_child(sblk)
		var sit := Interactable.new()
		sit.prompt = "LBL_SIDE_DOOR"
		sit.reach = 2.2
		sit.position = Vector3(0, 1.2, 0.9)
		var sopen := [absf(ajar) > 0.3]
		DoorSolid.set_fns(hg, func(): sblk.process_mode = Node.PROCESS_MODE_DISABLED; hg.rotation.y = -1.75, func(): sblk.process_mode = Node.PROCESS_MODE_INHERIT; hg.rotation.y = 0.0)
		if sopen[0]:
			sblk.process_mode = Node.PROCESS_MODE_DISABLED
		sit.callback = func():
			sopen[0] = not sopen[0]
			Sfx.play("click")
			sblk.process_mode = Node.PROCESS_MODE_DISABLED if sopen[0] else Node.PROCESS_MODE_INHERIT
			var stw := create_tween()
			stw.tween_property(hg, "rotation:y", -1.75 if sopen[0] else 0.0, 0.7).set_trans(Tween.TRANS_SINE)
		d.add_child(sit)
		var sit2 := Interactable.new()          # comando anche dall'interno della stanza
		sit2.prompt = "LBL_SIDE_DOOR"
		sit2.reach = 2.2
		sit2.position = Vector3(0, 1.2, -0.9)
		sit2.callback = sit.callback
		d.add_child(sit2)
	else:
		# anta d'acciaio spalancata verso l'interno della sala, cerniera a sinistra
		var hinge := Node3D.new()
		hinge.position = Vector3(-0.72, 0, 0.1)
		hinge.rotation.y = -1.75
		d.add_child(hinge)
		var op := PB.new()
		op.rbox(Vector3(0.68, 1.1, 0), Vector3(1.36, 2.2, 0.06), 0.01, "grey")
		for py in [0.6, 1.7]:
			op.rbox(Vector3(0.68, py, 0.04), Vector3(1.05, 0.8 if py > 1.0 else 0.7, 0.02), 0.01, "dark")
		op.rbox(Vector3(1.22, 1.05, 0.06), Vector3(0.05, 0.4, 0.05), 0.01, "steel")
		op.rbox(Vector3(0.68, 0.07, 0.04), Vector3(1.36, 0.14, 0.02), 0.003, "yellow")
		hinge.add_child(op.build("AntaAperta"))
		DoorSolid.solid(hinge, Vector3(1.36, 2.2, 0.07), Vector3(0.68, 1.1, 0), "Porta " + lat, "battente d'acciaio (sempre aperto)", func(): hinge.rotation.y = -1.75, "aperta", func(): hinge.rotation.y = 0.0)
	var plq := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(1.5, 0.395)
	plq.mesh = qm
	var pm := StandardMaterial3D.new()
	pm.albedo_texture = _plaque_tex()
	pm.roughness = 0.5
	pm.metallic = 0.3
	plq.material_override = pm
	plq.position = Vector3(0, 2.78, 0.03)
	d.add_child(plq)
	_label(d, cyr, Vector3(0, 2.87, 0.036), 0.0, 0.13, Color(0.93, 0.9, 0.78, 0.92), false, 1.4)
	_label(d, lat, Vector3(0, 2.66, 0.036), 0.0, 0.065, Color(0.93, 0.9, 0.78, 0.85), false, 1.4)
	if int(abs(hash(lat))) % 3 != 0:      # insegna invecchiata: macchie, graffi, angoli scrostati
		var gdc := Decal.new()
		gdc.name = "InvecchiamentoInsegna"
		gdc.texture_albedo = _grime_tex()
		gdc.size = Vector3(2.4, 0.2, 0.8)
		gdc.modulate = Color(1, 1, 1, 0.9)
		gdc.normal_fade = 0.0
		gdc.position = Vector3(0, 2.77, 0.04)
		gdc.basis = Basis(Vector3.UP, 0.0) * Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN)
		d.add_child(gdc)

## guardaroba (sala 3) dietro la porta aperta di sinistra: armadietti misti aperti e chiusi, un solo neon fioco, manifesto che vieta le armi, rastrelliera, panca; qui l'eroe trova pugnale, doppietta e la chiave degli uffici
## console dei programmatori (segreto 13): terminale nel data center, si sblocca con il numero di matricola di Rex (0999, inciso sulla targhetta del cane: SN 0999-17); il log racconta il campione
func _programmers_console(parent: Node3D, pos: Vector3) -> void:
	room_pts["progcon"] = [parent, pos + Vector3(-2.2, 0.15, -0.4)]
	_prop(parent, "ctl_desk_seg", pos, -PI / 2.0)
	_prop(parent, "crt_monitor", pos + Vector3(0.0, 0.9, 0.0), -PI / 2.0)
	_label(parent, "PROGRAMMERS", Vector3(pos.x + 0.52, 1.75, pos.z), -PI / 2.0, 0.07, Color(0.9, 0.85, 0.3, 0.9), false, 1.2)
	_label(parent, "UNIT ID REQUIRED", Vector3(pos.x + 0.52, 1.6, pos.z), -PI / 2.0, 0.045, Color(0.85, 0.85, 0.8, 0.9), false, 1.2)
	var it := Interactable.new()
	it.prompt = "LBL_PROG_CONSOLE"
	it.reach = 2.2
	it.position = pos + Vector3(-0.7, 1.1, 0.0)
	it.callback = func():
		if Secrets.has_flag("console"):
			GameState.say("MSG_PROG_LOG")
			return
		var hud = level.player.hud if level != null and level.player != null else null
		if hud != null and hud.keypad != null:
			var kp = hud.keypad
			if not kp.solved.is_connected(_prog_console_open):
				kp.solved.connect(_prog_console_open, CONNECT_ONE_SHOT)
			kp.open_with("0999")
	parent.add_child(it)
	Secrets.register_spot("console", it)

func _prog_console_open() -> void:
	Secrets.set_flag("console")
	GameState.say("MSG_PROG_LOG")

## frugare un cadavere (segreto 9): un oggetto addosso con un indizio nascosto sul luogo di un sigillo; una sola volta per corpo, nessuna area chiusa richiesta
func _search_body(parent: Node3D, at: Vector3, id: int) -> void:
	var it := Interactable.new()
	it.prompt = "LBL_SEARCH_BODY"
	it.reach = 1.9
	it.position = at
	it.callback = func():
		GameState.say("MSG_BODY_%d" % id)
		Secrets.set_flag("body_%d" % id)
	parent.add_child(it)
	Secrets.register_spot("body_%d" % id, it)

## manifesto di scena: quad con texture Gemini (2:3, 1024 px) con cornice o nastro adesivo (modelli propri poster_frame / poster_tape); pos = centro sulla parete,
## yaw come i quad (PI/2 = normale verso +x), sc = scala uniforme (0.6 x 0.9 m a scala 1), roll = rotazione nel piano, fade = scolorimento 0..1
func _poster(parent: Node3D, tex: String, pos: Vector3, yaw: float, sc := 1.0, roll := 0.0, style := "frame", fade := 1.0) -> Node3D:
	var n := Node3D.new()
	n.name = "Manifesto_" + tex
	n.transform = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3(0, 0, 1), roll) * Basis.from_scale(Vector3.ONE * sc), pos)
	parent.add_child(n)
	var mi := Gear.image_quad(n, tex, Vector3(0, 0, 0.02 if style == "frame" else 0.001), 0.0, Vector2(0.6, 0.9))
	(mi.material_override as StandardMaterial3D).albedo_color = Color(fade, fade, fade * 0.94)
	if style == "frame":
		_prop(n, "poster_frame", Vector3.ZERO, 0.0)
	else:
		_prop(n, "poster_tape", Vector3.ZERO, 0.0)
	return n

## segreto 4: griglia di aerazione nella sala radio; solo il drone (Moschito) passa nel condotto e porta fuori il sigillo 4
func _vent_seal4(o: Node3D, pos: Vector3, yaw: float) -> void:
	_prop(o, "vent_grille", pos, yaw)
	# idea B: avviso di manutenzione accanto alla griglia, come indizio per il drone
	var side := Vector3(cos(yaw), 0, -sin(yaw)) * 1.0
	Gear.text_decal(o, "MAINT NOTE\nVENT 4 SEALED TO\nPEOPLE. SMALL THINGS\nMAY STILL FIT.\nUSE A REMOTE PROBE.", pos + side * 1.12 + Vector3(0, 0.9, 0.0) - Vector3(sin(yaw), 0, cos(yaw)) * 0.08, yaw, 0.1, Color(0.12, 0.1, 0.08, 0.85), 0.1, false, 1.5)      # vicino al muro: a 11 cm il decal non lo toccava; il monitor a sinistra copriva la V di VENT
	room_pts["vent"] = [o, Vector3(pos.x, 0.15, pos.z) + Vector3(sin(yaw), 0, cos(yaw)) * 2.2]
	var it := Interactable.new()
	it.prompt = "LBL_VENT"
	it.reach = 2.2
	it.position = pos + Vector3(0.0, 0.1, 0.0) + Vector3(sin(yaw), 0, cos(yaw)) * 0.5
	# senza torcia la griglia si perde nel buio: spia ambra di manutenzione sopra le lamelle, spenta a sigillo recuperato
	var lamp: Node3D = preload("res://scripts/world/hint_lamp.gd").make(o, pos + Vector3(0, 0.36, 0) + Vector3(sin(yaw), 0, cos(yaw)) * 0.05, yaw)
	lamp.visible = not Secrets.seals.has(4)
	it.callback = func():
		if Secrets.seals.has(4):
			GameState.say("MSG_VENT_EMPTY")
		elif is_instance_valid(drone) and drone.global_position.distance_to(o.to_global(pos)) < 9.0:
			GameState.say("MSG_VENT_DRONE")
			Secrets.claim_seal(4)
			lamp.visible = false
		else:
			GameState.say("MSG_VENT_NO")
	o.add_child(it)
	Secrets.register_spot("vent4", it)

## segreto 3: armadietto 7 del guardaroba, si apre con il codice letto sullo specchio del bagno (a luce ultravioletta); dentro c'e' il sigillo 3
func _locker7(parent: Node3D, x: float, z: float) -> void:
	_prop(parent, "locker2", Vector3(x, 0.0, z), PI / 2.0)
	_label(parent, "7", Vector3(x + 0.33, 1.72, z), PI / 2.0, 0.13, Color(0.9, 0.9, 0.85), false, 0.3)
	var it := Interactable.new()
	it.prompt = "LBL_LOCKER7"
	it.reach = 2.0
	it.position = Vector3(x + 0.7, 1.2, z)
	it.callback = func():
		if Secrets.seals.has(3):
			GameState.say("MSG_LOCKER7_EMPTY")
			return
		var hud = level.player.hud if level != null and level.player != null else null
		if hud != null and hud.keypad != null:
			var kp = hud.keypad
			if not kp.solved.is_connected(_locker7_open):
				kp.solved.connect(_locker7_open, CONNECT_ONE_SHOT)
			kp.open_with("6192")
	parent.add_child(it)
	Secrets.register_spot("locker7", it)

## SALA DEI CAMPIONI e tomba dei ragni (segreto 10, fase B): si apre solo con i sei sigilli; la stanza e' una scatola separata lontano dal convoglio
## (nessuna area chiusa richiesta, nessuna modifica alle chiavi); il campione di ragno resta nella tomba
const VAULT_AT := Vector3(300.0, -30.0, 300.0)
var vault_back := Vector3.ZERO
var vault_back_yaw := 0.0
func _vault_hatch(b: Node3D, at: Vector3) -> void:
	_prop(b, "seal_plate", at + Vector3(0.0, 1.45, 0.08), 0.0)       # placca sul primo armadietto: la fessura per i sei sigilli
	var it := Interactable.new()
	it.prompt = "LBL_VAULT_HATCH"
	it.reach = 2.0
	it.position = at + Vector3(0.0, 1.2, 0.3)
	it.callback = func():
		if Secrets.count() < 6:
			GameState.say("MSG_VAULT_LOCKED")
			return
		var pl = level.player if level != null else null
		if pl == null:
			return
		vault_back = pl.global_position
		vault_back_yaw = pl.rotation.y
		GameState.say("MSG_VAULT_OPEN")
		Secrets.set_flag("vault")
		pl.teleport(to_global(VAULT_AT + Vector3(0.0, 0.12, 4.0)), rotation.y, 0.0)
	b.add_child(it)
	Secrets.register_spot("vault", it)
	_build_vault()

func _build_vault() -> void:
	var v := Node3D.new()
	v.name = "SalaCampioni"
	room_pts["vault"] = [v, Vector3(0.0, 0.15, 1.8)]
	v.position = VAULT_AT
	add_child(v)
	var pb := PB.new()
	pb.box(Vector3(0, -0.05, 0), Vector3(9.0, 0.1, 11.0), "lgrey")            # pavimento
	var vw := MB.new(66)      # Stesso cemento delle altre sale (prima un grigio a parte, verde sotto la luce della teca)
	vw.box(Transform3D(Basis.IDENTITY, Vector3(0, 3.25, 0)), Vector3(9.0, 0.1, 11.0))      # soffitto
	for s66 in [-1.0, 1.0]:
		vw.box(Transform3D(Basis.IDENTITY, Vector3(s66 * 4.55, 1.6, 0)), Vector3(0.1, 3.2, 11.0))
		vw.box(Transform3D(Basis.IDENTITY, Vector3(0, 1.6, s66 * 5.55)), Vector3(9.0, 3.2, 0.1))
	v.add_child(MB.instance(vw.commit(wall_base), "MuriSalaCampioni"))
	trim.shell(v, Vector3.ZERO, Vector3(9.0, 3.2, 11.0))
	_lab_solid(v, Vector3(0, -0.05, 0), Vector3(9.0, 0.1, 11.0))
	_lab_solid(v, Vector3(-4.55, 1.6, 0), Vector3(0.1, 3.2, 11.0))
	_lab_solid(v, Vector3(4.55, 1.6, 0), Vector3(0.1, 3.2, 11.0))
	_lab_solid(v, Vector3(0, 1.6, -5.55), Vector3(9.0, 3.2, 0.1))
	_lab_solid(v, Vector3(0, 1.6, 5.55), Vector3(9.0, 3.2, 0.1))
	# tomba: sarcofago basso di cemento con teca di vetro e il campione di ragno; fasce di seta bianca intorno
	_prop(v, "vault_tomb", Vector3(0, 0, -1.5))      # sarcofago proprio (tools/blender/vault_parts.py)
	pb.box(Vector3(0, 1.25, -1.5), Vector3(1.0, 0.5, 0.6), "glass")
	pb.cyl(Vector3(0, 1.2, -1.5), 0.12, 0.3, "screen_g")
	_lab_solid(v, Vector3(0, 0.5, -1.5), Vector3(2.6, 1.0, 1.4))
	# sei nicchie sulla parete di fondo, una per sigillo
	for k in 6:
		var nx := -3.5 + float(k) * 1.4
		_prop(v, "vault_niche", Vector3(nx, 0, -5.4), 0.0)
		_prop(v, "seal_plate", Vector3(nx, 1.45, -5.28), 0.0)
	# arredi propri della sala (pista C, tools/blender/pista_c/vaultprops_pc.py): scaffali con campioni lungo le pareti, casse da trasporto, banco da laboratorio con strumenti
	for sgn in [-1.0, 1.0]:
		for sz in [-3.6, -1.8, 0.0, 1.8]:
			_prop(v, "shelf_metal", Vector3(sgn * 4.25, 0.0, sz), -sgn * PI / 2.0)
			_lab_solid(v, Vector3(sgn * 4.25, 1.0, sz), Vector3(0.5, 2.0, 1.6))
		_prop(v, "crate_sample", Vector3(sgn * 3.5, 0.0, -4.9), 0.2 * sgn)
		_prop(v, "crate_sample", Vector3(sgn * 3.5, 0.52, -4.9), -0.15 * sgn)
		_prop(v, "crate_sample", Vector3(sgn * 2.6, 0.0, -4.95), PI / 2.0)
		_prop(v, "bench_lab", Vector3(sgn * 3.0, 0.0, 5.12), PI)
		_lab_solid(v, Vector3(sgn * 3.0, 0.45, 5.12), Vector3(1.8, 0.9, 0.75))
	v.add_child(pb.build("SalaCampioniArredo"))
	var lt := OmniLight3D.new()
	lt.position = Vector3(0, 2.8, 0)
	lt.light_color = Color(0.86, 1.0, 0.92)      # Appena verde, non piu' pareti verdi
	lt.light_energy = 2.0
	lt.omni_range = 12.0
	v.add_child(lt)
	Gear.text_decal(v, "SPECIMEN ARACHNE 1-6\nSEALED JULY 1992", Vector3(0, 2.45, -5.42), 0.0, 0.1, Color(0.07, 0.08, 0.06, 0.97), 0.1)
	if _gsign(v, "sign_sector_closed", Vector3(0, 2.95, -5.42), 0.0) == null:
		_label(v, "СЕКТОР ЗАКРЫТ", Vector3(0, 2.9, -5.45), 0.0, 0.2, Color(0.8, 0.12, 0.1, 0.95))
	var lg := Interactable.new()
	lg.prompt = "LBL_VAULT_LOG"
	lg.reach = 2.2
	lg.position = Vector3(-1.6, 1.2, -1.5)
	lg.callback = func():
		GameState.say("MSG_VAULT_TRUTH")
		Secrets.set_flag("vault_truth")
	v.add_child(lg)
	var sm := Interactable.new()
	sm.prompt = "LBL_VAULT_SAMPLE"
	sm.reach = 2.2
	sm.position = Vector3(0.0, 1.3, -0.7)
	sm.callback = func():
		GameState.say("MSG_VAULT_SAMPLE")
		Secrets.set_flag("sample_left")
	v.add_child(sm)
	_prop(v, "bulkhead_door", Vector3(0.0, 0.0, 5.45), PI)      # Senza una porta "Go back up" indicava un muro liscio
	var ex := Interactable.new()
	ex.prompt = "LBL_VAULT_EXIT"
	ex.reach = 2.2
	ex.position = Vector3(0.0, 1.2, 5.2)
	ex.callback = func():
		var pl = level.player if level != null else null
		if pl != null:
			pl.teleport(vault_back, vault_back_yaw, 0.0)
	v.add_child(ex)

## rubli rari (segreto 14, fase C): una moneta d'oro vecchio sopra un oggetto alto; vale 15 rubli, una volta sola; nessuna area chiusa
func _rare_ruble(parent: Node3D, at: Vector3, id: String) -> void:
	var pbr := PB.new()
	pbr.cyl(at, 0.05, 0.008, "yellow", Vector3(0.3, 0.0, 0.2), 14)
	parent.add_child(pbr.build("RubloRaro"))
	var it := Interactable.new()
	it.prompt = "LBL_RARE_RUBLE"
	it.reach = 2.4
	it.position = at
	it.once = true
	it.callback = func():
		Sfx.play("pickup")
		GameState.add_rubles(15)
		GameState.say("MSG_RARE_RUBLE")
		Secrets.set_flag("ruble_" + id)
	parent.add_child(it)
	Secrets.register_spot("ruble_" + id, it)

func _locker7_open() -> void:
	GameState.say("MSG_LOCKER7_OPEN")
	Secrets.claim_seal(3)

## quaderno cifrato (segreto 8): sul banco dell'officina; letto, entra nel diario con un testo cifrato (cifrario di Cesare, spostamento 3, scritto sull'ultima pagina)
func _cipher_book_spot(b: Node3D, pos: Vector3) -> void:
	_prop(b, "cipher_book", pos, -0.5)
	var it := Interactable.new()
	it.prompt = "LBL_CIPHER"
	it.reach = 2.0
	it.position = pos + Vector3(0.0, 0.15, 0.0)
	it.callback = func():
		GameState.say("MSG_CIPHER")
		Secrets.set_flag("cipher")
	b.add_child(it)
	Secrets.register_spot("cipher", it)

## torcia ultravioletta sul banco dell'officina (segreto 7 di SECRET.md)
func _uv_torch_spot(b: Node3D, pos: Vector3) -> void:
	var tm := _prop(b, "uv_torch", pos, 0.4)
	var it := Interactable.new()
	it.prompt = "LBL_UV_TORCH"
	it.reach = 2.0
	it.once = true
	it.position = pos + Vector3(0.0, 0.15, 0.0)
	if Secrets.has_uv():
		tm.visible = false
		it.enabled = false
	it.callback = func():
		tm.visible = false
		Secrets.set_flag("uv_torch")
		GameState.say("MSG_UV_FOUND")
	b.add_child(it)
	Secrets.register_spot("uv_torch", it)

func _cloakroom(s2: Node3D, wall_m: Material, floor_m: Material, w2: float) -> void:
	var cl := Node3D.new()
	cl.name = "Guardaroba"
	s2.add_child(cl)
	room_pts["spogliatoio"] = [cl, Vector3(-w2 / 2 - 0.2 - 1.9, 0.15, -6.0)]
	_locker7(cl, -w2 / 2 - 0.2 - 3.8 + 0.34, -5.3)
	var x0 := -w2 / 2 - 0.2
	var x1 := x0 - 3.8
	var zc := -6.0
	var cm := MB.new(41)
	cm.box(Transform3D(Basis.IDENTITY, Vector3((x0 + x1) / 2, 3.1, zc)), Vector3(3.8 + 0.4, 0.2, 3.8))
	cm.box(Transform3D(Basis.IDENTITY, Vector3(x1 - 0.1, 1.5, zc + 0.65)), Vector3(0.2, 3.0, 2.5))       # parete ovest con il varco verso i bagni (z da -7,8 a -6,6)
	cm.box(Transform3D(Basis.IDENTITY, Vector3(x1 - 0.1, 2.65, zc - 1.25)), Vector3(0.2, 0.7, 1.3))
	cm.box(Transform3D(Basis.IDENTITY, Vector3(x1 - 0.1, 1.5, zc - 1.85)), Vector3(0.2, 3.0, 0.1))
	cm.box(Transform3D(Basis.IDENTITY, Vector3((x0 + x1) / 2, 1.5, zc - 1.9 - 0.1)), Vector3(3.8 + 0.2, 3.0, 0.2))
	cm.box(Transform3D(Basis.IDENTITY, Vector3((x0 + x1) / 2, 1.5, zc + 1.9 + 0.1)), Vector3(3.8 + 0.2, 3.0, 0.2))
	cl.add_child(MB.instance(cm.commit(wall_m), "MuriGuardaroba"))
	for sz2 in [-1.9, 1.9]:      # Finiture del guardaroba (la parete ovest ha il varco dei bagni)
		trim.face(cl, Vector3(x0, 0, zc + sz2), Vector3(x1, 0, zc + sz2), Vector3(0, 0, -signf(sz2)), 3.0)
	trim.face(cl, Vector3(x1, 0, zc - 0.6), Vector3(x1, 0, zc + 1.9), Vector3.RIGHT, 3.0)
	var fl := MeshInstance3D.new()
	fl.mesh = Shell.floor_slab(Vector3(3.8, 0.1, 3.8), floor_m, 4.0)
	fl.position = Vector3((x0 + x1) / 2, -0.05, zc)
	cl.add_child(fl)
	_lab_solid(cl, Vector3((x0 + x1) / 2, -0.15, zc), Vector3(4.2, 0.3, 4.2))
	_lab_solid(cl, Vector3((x0 + x1) / 2, 3.2, zc), Vector3(4.2, 0.4, 4.2))
	_lab_solid(cl, Vector3(x1 - 0.1, 1.5, zc + 0.65), Vector3(0.2, 3.0, 2.5))
	_lab_solid(cl, Vector3(x1 - 0.1, 2.65, zc - 1.25), Vector3(0.2, 0.7, 1.3))
	_lab_solid(cl, Vector3(x1 - 0.1, 1.5, zc - 1.9), Vector3(0.2, 3.0, 0.2))
	_label(cl, "RESTROOM", Vector3(x1 + 0.02, 2.55, zc - 1.2), PI / 2.0, 0.07, Color(0.9, 0.9, 0.85, 0.95), false, 1.1)
	var cmt := MirrorProp.make("mirror_tall")      # (pista H): specchio a figura intera sulla parete nord (z = zc - 1,85)
	cmt.position = Vector3(x1 + 1.0, 1.1, zc + 1.9 - 0.03)      # parete sud (la nord e piena di armadietti)
	cmt.rotation.y = PI
	cl.add_child(cmt)
	var cms := MirrorProp.make("mirror_small")      # specchietto vicino alla porta RESTROOM (parete ovest, sotto/accanto al varco)
	cms.position = Vector3(x1 + 0.36, 1.5, zc - 1.9 + 0.03)      # parete nord, tra l'angolo e gli armadietti (liberi da x1+0,0 a x1+0,68)
	cl.add_child(cms)
	_lab_solid(cl, Vector3((x0 + x1) / 2, 1.5, zc - 2.0), Vector3(4.2, 3.0, 0.2))
	_lab_solid(cl, Vector3((x0 + x1) / 2, 1.5, zc + 2.0), Vector3(4.2, 3.0, 0.2))
	var rail_x := x1 + 0.25
	_prop(cl, "cloak_set", Vector3(x1, 0.0, zc), 0.0)      # asta, panca, stivali, camice, secchio, cassetta, elmetto e fogli: modello proprio (tools/blender/cloak_set.py)
	var cols := ["white", "dark", "olive", "white", "khaki"]
	for k in 5:
		var hc := _prop(cl, "coat_hung_%d" % [0, 1, 2, 0, 3][k], Vector3(rail_x, 0.3, zc + 1.4 - k * 0.45), PI / 2.0 + 0.08 * float(k % 2))
		hc.scale = Vector3(0.8, 0.8, 0.8)
	# armadietti lungo la parete nord, misti: 7 posti, alcuni spalancati con camici dentro: modello proprio (tools/blender/cloak_lockers.py)
	var lz := zc - 1.9
	_prop(cl, "cloak_lockers", Vector3(x1 + 0.9, 0.0, lz + 0.2), 0.0)
	# un solo neon appeso, fioco
	var cn_m := StandardMaterial3D.new()
	cn_m.albedo_color = Color(0.55, 0.56, 0.58)
	cn_m.emission_enabled = true
	cn_m.emission = Color(0.85, 0.95, 1.0)
	cn_m.emission_energy_multiplier = 0.0
	var cn := _prop(cl, "neon_fixture", Vector3((x0 + x1) / 2, 2.78, zc), 0.0)      # modello proprio
	cn.scale = Vector3(1.0, 1.0, 1.3 / 2.5)
	for cnt in cn.find_children("*tube*", "MeshInstance3D", true, false):
		(cnt as MeshInstance3D).material_override = cn_m
	var cn_l := OmniLight3D.new()
	cn_l.light_color = Color(0.85, 0.95, 1.0)
	cn_l.light_energy = 0.0
	cn_l.omni_range = 6.0
	cn_l.shadow_enabled = false
	cn_l.position = Vector3((x0 + x1) / 2, 2.5, zc)
	cl.add_child(cn_l)
	lab_neons.append([cn_m, cn_l, 0.55, false, lab_neons.size()])
	# scritte e manifesto
	_label(cl, "ЗАЛ № 3", Vector3(x1 + 0.02, 2.5, zc + 0.9), PI / 2, 0.3, Color(0.12, 0.11, 0.1, 0.9), true)
	_label(cl, "ROOM 3", Vector3(x1 + 0.02, 2.15, zc + 0.9), PI / 2, 0.16, Color(0.12, 0.11, 0.1, 0.85))
	var pzx := x0 - 1.4
	_prop(cl, "board_frame_poster", Vector3(pzx, 1.85, zc + 1.885), PI)
	var pz := MeshInstance3D.new()
	var pzq := QuadMesh.new()
	pzq.size = Vector2(1.04, 1.54)
	pz.mesh = pzq
	var pzm := StandardMaterial3D.new()
	pzm.albedo_texture = _noweapons_tex()
	pzm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	pzm.roughness = 0.8
	pz.material_override = pzm
	pz.position = Vector3(pzx, 1.85, zc + 1.868)
	pz.rotation.y = PI
	cl.add_child(pz)
	_label(cl, "ВНИМАНИЕ!", Vector3(pzx, 2.45, zc + 1.865), PI, 0.13, Color(0.96, 0.92, 0.8, 0.98))
	_label(cl, "WARNING", Vector3(pzx, 2.33, zc + 1.865), PI, 0.07, Color(0.96, 0.92, 0.8, 0.95))
	_label(cl, "ВХОД С ОРУЖИЕМ", Vector3(pzx, 1.38, zc + 1.865), PI, 0.075, Color(0.6, 0.05, 0.04, 0.97))
	_label(cl, "СТРОГО ЗАПРЕЩЁН", Vector3(pzx, 1.27, zc + 1.865), PI, 0.075, Color(0.6, 0.05, 0.04, 0.97))
	_label(cl, "NO WEAPONS ALLOWED", Vector3(pzx, 1.14, zc + 1.865), PI, 0.05, Color(0.1, 0.1, 0.1, 0.92))
	_label(cl, "WEAPONS STORED AT ENTRANCE", Vector3(pzx, 1.06, zc + 1.865), PI, 0.032, Color(0.1, 0.1, 0.1, 0.85))
	# oggetti da raccogliere: pugnale sulla panca, doppietta a terra, chiave degli uffici dentro un armadietto aperto
	var dg := Pickup.make("dagger")
	dg.position = Vector3((x0 + x1) / 2, 0.36, zc + 1.55)
	cl.add_child(dg)
	var sg := Pickup.make("doublebarrel")
	sg.position = Vector3((x0 + x1) / 2 + 0.5, 0.3, zc - 0.5)
	cl.add_child(sg)
	var ok := Pickup.make("officekey")
	ok.position = Vector3((x0 + x1) / 2 - 0.5, 1.0, zc + 1.55)   # sulla panca al centro, ben visibile
	ok.on_collect = func():
		office_key = true
		GameState.key_found("offices")
		GameState.say("MSG_OFFICEKEY")
	cl.add_child(ok)
	room_pts["key_off"] = [cl, Vector3(ok.position.x, 0.15, ok.position.z - 1.5)]


## porta a saracinesca con lettore nel varco del salone dell'incrocio: si apre solo con la chiave di data center e stazione (che sta nei laboratori)
func _key_door(o: Node3D, xb: float, zz: float, idx: int) -> void:
	var d := Node3D.new()
	d.name = "PortaChiave%d" % idx
	room_pts["keydoor%d" % idx] = [o, Vector3(xb - 2.6, 0.15, zz)]
	d.position = Vector3(xb + 0.1, 0.0, zz)
	o.add_child(d)
	# Saracinesca blindata modellata con scritte a stencil dipinte e cotte nella texture (tools/blender/junction_door.py); le scritte salgono con l'anta
	var leaf := Node3D.new()
	leaf.name = "SaracinescaChiave"
	var lm := (load("res://assets/models/props/junction_%s.glb" % ("datacenter" if idx == 1 else "station")) as PackedScene).instantiate() as Node3D
	lm.rotation.y = -PI / 2.0      # fronte verso il salone
	leaf.add_child(lm)
	d.add_child(leaf)
	var fr := (load("res://assets/models/props/junction_frame.glb") as PackedScene).instantiate() as Node3D
	fr.name = "TelaioSaracinesca"
	fr.rotation.y = -PI / 2.0
	d.add_child(fr)
	dc_door_leaves.append(leaf)
	DoorSolid.solid(leaf, Vector3(0.1, 2.6, 2.4), Vector3(0, 1.3, 0), "Saracinesca " + ("DATA CENTER" if idx == 1 else "STATION"), "saracinesca a scorrimento verticale", func(): leaf.position.y = 2.7)
	# il lettore (scatola nera con riquadro rosso, "affare sospeso" dell'immagine 37) e' stato TOLTO; resta la scritta KEY REQUIRED sulla saracinesca
	var blk := StaticBody3D.new()
	var bcs := CollisionShape3D.new()
	var bsh := BoxShape3D.new()
	bsh.size = Vector3(0.3, 2.8, 2.4)
	bcs.shape = bsh
	blk.add_child(bcs)
	blk.position = Vector3(0, 1.4, 0)
	d.add_child(blk)
	dc_door_blocks.append(blk)
	DoorSolid.set_fns(leaf, func(): blk.process_mode = Node.PROCESS_MODE_DISABLED; leaf.position.y = 2.7, func(): blk.process_mode = Node.PROCESS_MODE_INHERIT; leaf.position.y = 0.0)
	var its := []
	for sx in [-0.9, 0.9]:
		var it := Interactable.new()
		it.prompt = "LBL_SIDE_DOOR"
		it.reach = 2.4
		it.position = Vector3(sx, 1.2, 0)
		d.add_child(it)
		its.append(it)
	var cb := func():
		if dc_door_open[idx]:
			return
		if not dc_key:
			GameState.say("MSG_DC_DOOR_NOKEY")
			Objectives.lead("junction")
			GameState.convoy_event.emit("dc_door_locked")      # Per (audio/obiettivi)
			Sfx.play("click", -6.0, 0.6)
			return
		open_dc_door(idx)
	for it in its:
		(it as Interactable).callback = cb

func open_dc_door(idx: int) -> void:
	if dc_door_open[idx]:
		return
	dc_door_open[idx] = true
	GameState.key_used("datacenter")
	GameState.say("MSG_DC_DOOR_OPEN")
	GameState.convoy_event.emit("dc_door_opened")
	Sfx.play("pickup")
	(dc_door_blocks[idx] as StaticBody3D).process_mode = Node.PROCESS_MODE_DISABLED
	(dc_door_blocks[idx] as StaticBody3D).collision_layer = 0
	var tw := create_tween()
	tw.tween_property(dc_door_leaves[idx], "position:y", 2.7, 1.8).set_trans(Tween.TRANS_SINE)
	for it in (dc_door_leaves[idx] as Node3D).get_parent().get_children():
		if it is Interactable:
			(it as Interactable).enabled = false

## corridoio di 20 m tra la porta LABORATORIES e il laboratorio: neon (alcuni guasti, altri che sfarfallano), tubi e passerella cavi a soffitto, costole portanti, strisce a terra, cartelli in inglese, estintori; sul fondo la parete d'ingresso del laboratorio con il varco
## ragnatele del corridoio del laboratorio e della sala 2: piu' fitte verso il laboratorio 2
func _corridor_webs(s2: Node3D, d0: float) -> void:
	var z0 := -d0 - 0.2
	var h := 2.97
	Webs.hang(s2, "corner", Vector3(-1.58, h, z0 - 1.0), Vector3(0, 0, -90), 1.0)
	Webs.hang(s2, "corner", Vector3(1.58, h, z0 - 3.5), Vector3(0, 0, 180), 1.1)
	Webs.hang(s2, "corner", Vector3(-1.58, h, z0 - 7.5), Vector3(0, 0, -90), 1.2)
	Webs.hang(s2, "net", Vector3(0, h, z0 - 11.0), Vector3.ZERO, 2.4)
	Webs.hang(s2, "corner", Vector3(1.58, h, z0 - 13.5), Vector3(0, 0, 180), 1.3)
	Webs.hang(s2, "net", Vector3(0, h, z0 - 16.0), Vector3.ZERO, 2.4)
	Webs.hang(s2, "corner", Vector3(-1.58, h, z0 - 18.5), Vector3(0, 0, -90), 1.4)
	Webs.hang(s2, "corner", Vector3(-4.95, 3.55, -0.3), Vector3(0, 0, -90), 1.0)
	Webs.hang(s2, "corner", Vector3(4.95, 3.55, -11.7), Vector3(0, 0, 180), 1.0)

func _lab_approach(s2: Node3D, wall_m: Material, floor_m: Material, d0: float, cl: float) -> void:
	var cw := 3.2
	var chh := 3.0
	room_pts["labcorr"] = [s2, Vector3(0, 0.15, -d0 - 0.2 - 1.0)]
	var zc := -d0 - 0.2 - cl / 2.0
	_lab_shell(s2, Vector3(0, 0, zc), Vector3(cw, chh, cl), wall_m, floor_m, 92, 14)
	await _lab2(s2, wall_m, floor_m, d0, cl, cw, chh)
	_corridor_webs(s2, d0)
	var z_end := -d0 - 0.2 - cl      # fine del corridoio = inizio del laboratorio
	# parete d'ingresso del laboratorio, con il varco del corridoio
	var fw := MB.new(93)
	fw.box(Transform3D(Basis.IDENTITY, Vector3(-3.4, 1.9, z_end + 0.1)), Vector3(3.6, 3.8, 0.2))
	fw.box(Transform3D(Basis.IDENTITY, Vector3(3.4, 1.9, z_end + 0.1)), Vector3(3.6, 3.8, 0.2))
	fw.box(Transform3D(Basis.IDENTITY, Vector3(0, 3.4, z_end + 0.1)), Vector3(3.2, 0.8, 0.2))
	s2.add_child(MB.instance(fw.commit(wall_m), "ParetePortaLab"))
	trim.wall_x(s2, -5.2, -1.6, z_end + 0.1, 3.8)
	trim.wall_x(s2, 1.6, 5.2, z_end + 0.1, 3.8)
	_lab_solid(s2, Vector3(-3.4, 1.9, z_end + 0.1), Vector3(3.6, 3.8, 0.2))
	_lab_solid(s2, Vector3(3.4, 1.9, z_end + 0.1), Vector3(3.6, 3.8, 0.2))
	var cp := PB.new()
	# neon a soffitto (la guasta/sfarfalla e' decisa dall'indice globale dei neon)
	for k in 8:      # neon sui muri laterali, a staffa, alternati
		var nside := -1.0 if k % 2 == 0 else 1.0
		_wall_neon(s2, Vector3(-nside * (cw / 2.0 - 0.16), 2.2, -d0 - 0.2 - 1.2 - float(k) * 2.45), -nside, 1.2, 1.2)
	# costole portanti e passerella dei cavi
	for k in 6:      # campate: modello proprio (tools/blender/corridor_bay.py), portale + passerella + tubi
		_prop(s2, "corridor_bay", Vector3(0, 0, -d0 - 0.2 - 1.6 - float(k) * 3.6), 0.0)
	for k in 8:
		var bz := -d0 - 0.2 - 1.0 - float(k) * 2.4
		cp.box(Vector3(-1.2, chh - 0.2, bz), Vector3(0.3, 0.04, 0.05), "dark")
	# strisce gialle e nere a terra lungo le pareti, un tratto verde della via di fuga al centro
	for k in 10:
		var sz := -d0 - 0.2 - 1.0 - float(k) * 2.0
		cp.box(Vector3(-1.3, 0.012, sz), Vector3(0.12, 0.01, 1.0), "yellow")
		cp.box(Vector3(1.3, 0.012, sz), Vector3(0.12, 0.01, 1.0), "yellow")
	# bocchette di ventilazione e grate sulle pareti
	for k in 4:
		var vz := -d0 - 0.2 - 2.5 - float(k) * 4.8
		for sgn in [-1.0, 1.0]:
			cp.box(Vector3(float(sgn) * (cw / 2.0 - 0.03), 2.2, vz), Vector3(0.05, 0.4, 0.6), "dark")
			for sl in 4:
				cp.box(Vector3(float(sgn) * (cw / 2.0 - 0.06), 2.1 + 0.1 * float(sl), vz), Vector3(0.02, 0.02, 0.5), "steel")
	# estintori e cassette di primo soccorso
	for k in 2:
		var ez := -d0 - 0.2 - 4.0 - float(k) * 9.0
		var az := ez + (1.5 if k == 0 else -2.0)      # la prima fuori dalla colonna del portale (corridor_bay a -d0-1,8), la seconda fuori dalle vetrate del laboratorio 2
		_prop(s2, "extinguisher", Vector3(-cw / 2.0 + 0.03, 0.0, ez), PI / 2.0)
		_prop(s2, "first_aid_box", Vector3(cw / 2.0, 1.4, az), -PI / 2.0)      # modello proprio (tools/blender/first_aid_box.py)
	# sporcizia: qualche scatola e un carrello rovesciato lungo il percorso, senza ostruirlo
	cp.rbox(Vector3(-1.25, 0.2, -d0 - 0.2 - 7.0), Vector3(0.5, 0.4, 0.5), 0.01, "khaki", Vector3(0, 0.3, 0))
	cp.rbox(Vector3(-1.2, 0.5, -d0 - 0.2 - 7.0), Vector3(0.4, 0.2, 0.4), 0.01, "khaki", Vector3(0, -0.2, 0))
	cp.rbox(Vector3(1.2, 0.16, -d0 - 0.2 - 13.5), Vector3(0.6, 0.32, 0.45), 0.01, "khaki", Vector3(0, 0.5, 0))
	s2.add_child(cp.build("LabApproachArredo"))
	_lab_solid(s2, Vector3(-1.25, 0.35, -d0 - 0.2 - 7.0), Vector3(0.55, 0.7, 0.55))
	_lab_solid(s2, Vector3(1.2, 0.16, -d0 - 0.2 - 13.5), Vector3(0.65, 0.32, 0.5))
	# cartelli e scritte (inglese; una targa cirillica)
	var sgs := [["LABORATORY SECTOR", -3.0, 1], ["BIOHAZARD - AUTHORIZED PERSONNEL ONLY", -7.8, -1], ["SAMPLE TRANSFER ROUTE", -11.5, 1], ["FIRE EXTINGUISHER", -4.4, -1], ["SECTOR 1 - 20 m", -15.0, -1], ["NO FOOD OR DRINK BEYOND THIS POINT", -17.6, 1]]
	for sg in sgs:
		var sgz := -d0 - 0.2 + float(sg[1])
		var side: int = int(sg[2])
		_label(s2, String(sg[0]), Vector3(float(side) * (cw / 2.0 - 0.02), 1.7, sgz), -PI / 2.0 if side > 0 else PI / 2.0, 0.07, Color(0.1, 0.09, 0.08, 0.92))
	_spray_label(s2, "ЛАБОРАТОРИИ", Vector3(-cw / 2.0 + 0.02, 1.2, -d0 - 0.2 - 9.5), PI / 2.0, 0.16, Color(0.55, 0.06, 0.04))
	# luce fioca che arriva dal laboratorio in fondo e una luce rossa di emergenza a meta' corridoio
	var el := OmniLight3D.new()
	el.light_color = Color(1.0, 0.2, 0.15)
	el.light_energy = 0.0
	el.omni_range = 4.0
	el.shadow_enabled = false
	el.position = Vector3(0, 2.5, -d0 - 0.2 - 10.0)
	s2.add_child(el)

## settore laboratori dietro la porta LABORATORIES in fondo alla sala 2: banchi, cappa, gabbie aperte e vuote, la chiave di data center e stazione
func _laboratory(s2: Node3D, wall_m: Material, floor_m: Material, d2: float) -> void:
	var lw := 10.0
	var ld := 9.0
	var lh := 3.8
	var zc0 := -d2 - 0.2 - ld / 2.0
	room_pts["lab"] = [s2, Vector3(0, 0.15, zc0)]
	room_pts["cages"] = [s2, Vector3(-1.6, 0.15, zc0 + 2.9)]
	_lab_shell(s2, Vector3(0, 0, zc0), Vector3(lw, lh, ld), wall_m, floor_m, 91, 8)
	var lp := PB.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1992
	# banchi lunghi con piano scuro, armadietti bianchi, vetreria
	for bx in [[-2.6, 5.6, 0.0], [2.6, 4.4, 0.6]]:
		var bxx: float = bx[0]
		var bl: float = bx[1]
		var bz: float = zc0 + float(bx[2])
		var nmod := maxi(1, int(round(bl)))
		var mscale := bl / float(nmod)
		for mk in nmod:
			var mpr := _prop(s2, "bench_module", Vector3(bxx, 0.0, bz - bl / 2.0 + (float(mk) + 0.5) * mscale), PI / 2.0 if bxx < 0.0 else -PI / 2.0)
			mpr.scale = Vector3(mscale, 1.0, 1.0)
		_lab_solid(s2, Vector3(bxx, 0.45, bz), Vector3(1.1, 0.9, bl + 0.1))
		for k in 9:
			var gz := bz - bl / 2.0 + 0.4 + rng.randf() * (bl - 0.8)
			var gx := bxx + rng.randf_range(-0.3, 0.3)
			var gk: String = ["glass", "green", "white", "glass"][k % 4]
			if bxx > 0.0 and gz < zc0 + 1.0:
				continue      # il tavolo destro e' libero per i silos
			lp.cyl(Vector3(gx, 0.91 + 0.09, gz), 0.035 + rng.randf() * 0.025, 0.18 + rng.randf() * 0.08, gk)
	# vassoi di campioni sul banco sinistro
	for k in 3:
		lp.box(Vector3(-2.45, 0.93, zc0 - 0.9 + k * 0.4), Vector3(0.3, 0.03, 0.22), "steel", Vector3(0, rng.randf_range(-0.3, 0.3), 0))
	# al posto della cappa: due scrivanie con computer sulla parete di fondo
	_office_desk(lp, Vector3(-0.95, 0, -d2 - 0.2 - ld + 1.0), 0.0, s2)
	# due cadaveri sul pavimento (uno prono in camice, uno supino in giacca) e un contenitore stagno trasparente con fluido rosa
	_corpse_cad(s2, Vector3(-0.9, 0.0, zc0 + 1.3), 0.5, "scienziato_fianco")
	_corpse_cad(s2, Vector3(0.9, 0.0, zc0 - 1.2), 1.2, "spedizione_prono")
	_search_body(s2, Vector3(-0.9, 0.5, zc0 + 1.3), 1)
	_search_body(s2, Vector3(0.9, 0.5, zc0 - 1.2), 2)
	await _pink_tank(s2, Vector3(1.5, 0.0, zc0 + 1.9))
	_office_desk(lp, Vector3(0.85, 0, -d2 - 0.2 - ld + 1.0), 0.0, s2)
	_lab_solid(s2, Vector3(-0.95, 0.4, -d2 - 0.2 - ld + 1.0), Vector3(1.6, 0.8, 0.8))
	_lab_solid(s2, Vector3(0.85, 0.4, -d2 - 0.2 - ld + 1.0), Vector3(1.6, 0.8, 0.8))
	# rastrelliera di gabbie sulla parete sinistra: aperte e vuote
	var cgx := -lw / 2.0 + 0.45
	for lvl in 3:
		lp.box(Vector3(cgx, 0.32 + lvl * 0.62, zc0 + 2.9), Vector3(0.7, 0.03, 2.0), "steel")
		for k in 3:
			var cz := zc0 + 2.1 + k * 0.7
			_prop(s2, "lab_cage", Vector3(cgx, 0.335 + lvl * 0.62, cz), 0.0)
	_lab_solid(s2, Vector3(cgx, 1.0, zc0 + 2.9), Vector3(0.8, 2.0, 2.1))
	# Unita' criogenica con targa (sigla inventata LV-09) sulla parete sinistra
	_prop(s2, "cq_cryo", Vector3(-lw / 2.0, 0.0, zc0 - 1.5), PI / 2.0)
	_lab_solid(s2, Vector3(-lw / 2.0 + 0.32, 1.03, zc0 - 1.5), Vector3(0.64, 2.06, 0.98))
	# scaffale a destra con barattoli verdi e fascicoli
	var sgx := lw / 2.0 - 0.3
	for sh in 5:
		lp.box(Vector3(sgx, 0.25 + sh * 0.42, zc0 - 0.5), Vector3(0.4, 0.03, 4.0), "steel")
		for k in 8:
			if rng.randf() < 0.75:
				lp.cyl(Vector3(sgx + rng.randf_range(-0.08, 0.08), 0.33 + sh * 0.42, zc0 - 2.3 + k * 0.5), 0.06, 0.15, "green" if (k + sh) % 3 else "glass")
	_lab_solid(s2, Vector3(sgx, 1.1, zc0 - 0.5), Vector3(0.5, 2.2, 4.1))
	# scrivania con terminale spento nell'angolo in fondo a destra
	_office_desk(lp, Vector3(3.4, 0, -d2 - 0.2 - ld + 1.0), 0.0, s2)
	_lab_solid(s2, Vector3(3.4, 0.4, -d2 - 0.2 - ld + 1.0), Vector3(1.6, 0.8, 0.8))
	Gear.image_quad(s2, "poster_mdsc_01", Vector3(lw / 2.0 - 0.04, 1.75, zc0 + 3.3), -PI / 2.0, Vector2(0.9, 1.35))      # poster aziendale MDSC LAB (immagine di Gemini)
	_room_mess(lp, 0.0, zc0, lw - 1.0, ld - 1.0, 777, 2, true)
	s2.add_child(lp.build("ArredoLaboratori"))
	_room_neon(s2, Vector3(-1.2, lh - 0.3, zc0 + 1.4), false, 1.6, 1.2)
	_room_neon(s2, Vector3(1.2, lh - 0.3, zc0 - 1.8), false, 1.6, 1.2)
	# attrezzature: microscopi sul banco sinistro, due ecografi, cilindri di contenimento con liquido verde in fondo, ventilatori a soffitto
	var lab_back := zc0 - 4.0
	for mz in [-1.5, -2.3]:
		var mic := Gear.microscope()
		mic.position = Vector3(-2.6, 0.91, zc0 + mz)
		mic.rotation.y = PI / 2.0
		s2.add_child(mic)
	for ez in [[-0.2, zc0 + 3.3, 0.4], [1.4, zc0 + 3.6, -0.3]]:
		var us := Gear.ultrasound()
		us.position = Vector3(float(ez[0]), 0.0, float(ez[1]))
		us.rotation.y = float(ez[2])
		s2.add_child(us)
	# tre silos di contenimento appoggiati sul piano del tavolo destro (piano a y 0.905, banco x 2.05..3.15), centrati e distanziati; il terzo e' rotto
	var silo_zs := [zc0 - 1.1, zc0 - 0.35, zc0 + 0.4]
	for ck in 3:
		var pc := Gear.plasmacell(ck == 2)
		pc.position = Vector3(2.6, 0.905, float(silo_zs[ck]))
		pc.name = "Silos%d" % ck
		s2.add_child(pc)
		if ck < 2:
			_bubbles(s2, Vector3(2.6, 1.15, float(silo_zs[ck])), 0.09, 1.0, 2.2)
		else:
			_bubbles(s2, Vector3(2.6, 1.15, float(silo_zs[ck])), 0.09, 0.45, 2.2)
	var smoke := _gas_wisp(s2, Vector3(2.6, 1.75, float(silo_zs[2]) - 0.2))
	smoke.amount = 14
	smoke.scale_amount_min = 0.6
	smoke.scale_amount_max = 1.0
	smoke.initial_velocity_min = 0.25
	smoke.initial_velocity_max = 0.5
	# centralina a parete che gestisce i silos, con tre cavi spessi che salgono dalle valvole dei silos
	var pan := (load("res://assets/models/props/silo_panel.glb") as PackedScene).instantiate() as Node3D
	pan.name = "CentralinaSilos"
	var panx := lw / 2.0 - 0.14
	var pany := 2.55
	var panz: float = float(silo_zs[1])
	pan.position = Vector3(panx, pany, panz)
	pan.rotation.y = -PI / 2.0
	s2.add_child(pan)
	_label(s2, "SILO CONTROL UNIT", Vector3(panx - 0.14, pany + 0.7, panz), -PI / 2.0, 0.06, Color(0.9, 0.9, 0.85, 0.95))
	var cell_txt := ["CELL 1\nPRESSURE OK", "CELL 2\nPRESSURE OK", "CELL 3\nLEAK - OFFLINE"]
	for ck in 3:
		var lz: float = float(silo_zs[ck]) - 0.0
		_label(s2, String(cell_txt[ck]).split("\n")[0], Vector3(panx - 0.15, pany + 0.56 - 0.0 + 0.0, lz), -PI / 2.0, 0.04, Color(0.7, 1.0, 0.8, 0.95))
		_label(s2, String(cell_txt[ck]).split("\n")[1], Vector3(panx - 0.15, pany + 0.5, lz), -PI / 2.0, 0.035, Color(1.0, 0.45, 0.35, 0.95) if ck == 2 else Color(0.7, 1.0, 0.8, 0.95))
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = Color(0.05, 0.05, 0.055)
	cmat.roughness = 0.55
	cmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var cab_root := Node3D.new()
	cab_root.name = "CaviSilos"
	s2.add_child(cab_root)
	for ck in 3:
		var sz: float = float(silo_zs[ck])
		var p0 := Vector3(2.6, 0.905 + 1.6, sz)
		var gz := panz + float(ck - 1) * 0.55
		var p3 := Vector3(panx - 0.1, pany - 0.02, gz)
		var p1 := Vector3(2.6, 3.0, sz)
		var p2 := Vector3(panx - 0.1, 1.9, gz)
		if ck == 2:
			# cavo scollegato: pende dal pannello con il capo staccato
			p3 = Vector3(panx - 0.9, 1.75, sz + 0.1)
			p2 = Vector3(panx - 1.5, 2.3, sz)
			p1 = Vector3(2.6, 3.0, sz)
		var cpts: Array[Vector3] = []
		for q in 17:
			var tq := float(q) / 16.0
			cpts.append(p0 * pow(1.0 - tq, 3.0) + p1 * 3.0 * tq * pow(1.0 - tq, 2.0) + p2 * 3.0 * tq * tq * (1.0 - tq) + p3 * pow(tq, 3.0))
		var cm := _cable_mesh(cpts, 0.028)
		cm.material_override = cmat
		cm.name = "Cavo%d" % ck
		cab_root.add_child(cm)
		var clp := PB.new()
		for q in [3, 8, 13]:
			clp.box(cpts[q], Vector3(0.07, 0.07, 0.07), "steel")
		clp.box(p0, Vector3(0.09, 0.05, 0.09), "steel")
		cab_root.add_child(clp.build("FissaggiCavo%d" % ck))
	# scintille all'estremita' del cavo staccato
	var sp := CPUParticles3D.new()
	sp.name = "ScintilleCavo"
	sp.position = Vector3(panx - 0.9, 1.75, float(silo_zs[2]) + 0.1)
	sp.amount = 10
	sp.lifetime = 0.6
	sp.explosiveness = 0.7
	sp.direction = Vector3(0, -0.3, 0)
	sp.spread = 80.0
	sp.initial_velocity_min = 0.8
	sp.initial_velocity_max = 1.8
	sp.gravity = Vector3(0, -6.0, 0)
	sp.scale_amount_min = 0.012
	sp.scale_amount_max = 0.025
	var spq := QuadMesh.new()
	spq.size = Vector2(1.0, 1.0)
	sp.mesh = spq
	var spm := StandardMaterial3D.new()
	spm.albedo_color = Color(1.0, 0.85, 0.4)
	spm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	spm.billboard_keep_scale = true
	sp.material_override = spm
	s2.add_child(sp)
	var pl := OmniLight3D.new()
	pl.light_color = Color(0.3, 1.0, 0.4)
	pl.light_energy = 0.7
	pl.omni_range = 3.2
	pl.shadow_enabled = false
	pl.position = Vector3(2.2, 1.5, float(silo_zs[1]))
	s2.add_child(pl)
	# turbine di espulsione aria industriali a soffitto: involucro fisso con flangia imbullonata e griglia, rotore a pale che gira
	for fz in [-1.6, 1.8]:
		var tcase := (load("res://assets/models/props/turbine_case.glb") as PackedScene).instantiate() as Node3D
		tcase.name = "TurbinaInvolucro"
		tcase.position = Vector3(0.0, lh - 0.52, zc0 + float(fz))
		s2.add_child(tcase)
		var trot := Node3D.new()
		trot.name = "TurbinaRotore"
		trot.position = Vector3(0.0, lh - 0.52 + 0.3, zc0 + float(fz))
		var tmesh := (load("res://assets/models/props/turbine_rotor.glb") as PackedScene).instantiate() as Node3D
		trot.add_child(tmesh)
		s2.add_child(trot)
		var ftw := trot.create_tween().set_loops()
		ftw.tween_property(trot, "rotation:y", TAU, 1.1).as_relative()
	await _lab_spiders(s2, zc0, lw, lh)
	_spray_label(s2, "ЛАБОРАТОРИЯ № 1", Vector3(0, 3.1, -d2 - 0.21), PI, 0.3, Color(0.55, 0.06, 0.04))
	_label(s2, "LABORATORY 1 - SAMPLE PREPARATION", Vector3(0, 2.6, -d2 - 0.21), PI, 0.1, Color(0.12, 0.11, 0.1, 0.9))
	# chiave di data center e stazione sul banco sinistro, con l'appunto del turno di notte
	var dk := Pickup.make("dckey")
	dk.position = Vector3(-1.5, 0.95, zc0 + 0.9)   # La chiave e' sul dottor Smirnov (cadavere), ben visibile, rotante e luminosa come le altre
	dk.on_collect = func():
		dc_key = true
		GameState.key_found("datacenter")
		GameState.say("MSG_DCKEY")
	s2.add_child(dk)
	room_pts["key_dc"] = [s2, Vector3(-0.6, 0.15, zc0 + 0.9)]
	var nit := Interactable.new()
	nit.prompt = "LBL_NOTE"
	nit.reach = 2.0
	nit.position = Vector3(-2.0, 1.1, zc0 + 0.6)
	nit.callback = func():
		GameState.say("MSG_LAB_NOTE")
		Objectives.lead("labkey")
	s2.add_child(nit)
	# il dottor Smirnov, rimasto accanto al banco con la chiave del data center: disteso a terra nel camice, un telo non basta a coprirlo del tutto
	var lgx := -1.5
	var lgz := zc0 + 0.9
	_corpse_cad(s2, Vector3(lgx, 0.0, lgz), 0.35, "smirnov")      # camice_supino: il dottor Smirnov, modello proprio della libreria cadaveri
	var lgi := Interactable.new()
	lgi.prompt = "LBL_EXAMINE"
	lgi.reach = 2.2
	lgi.position = Vector3(lgx, 0.5, lgz)
	lgi.callback = func():
		GameState.say("MSG_LINGERIN")
		Sfx.play("note")
	s2.add_child(lgi)

## manifesto 256x380: fascia rossa in alto, cerchio rosso barrato con fucile e pistola, carta ingiallita, macchie e pieghe
static var _nw_cache: ImageTexture
static func _noweapons_tex() -> ImageTexture:
	if _nw_cache != null:
		return _nw_cache
	var w := 256
	var h := 380
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var fn := FastNoiseLite.new()
	fn.seed = 31
	fn.frequency = 0.03
	for y in h:
		for x in w:
			var n := fn.get_noise_2d(x, y) * 0.08
			var c := Color(0.92 + n, 0.88 + n, 0.72 + n)
			if y < 90:
				c = Color(0.68 + n, 0.06, 0.05)
			if minf(minf(x, w - 1 - x), minf(y, h - 1 - y)) < 6:
				c = Color(0.1, 0.09, 0.08)
			if y > 100 and y < 104 or y == 90 or y == 89:
				c = Color(0.1, 0.09, 0.08)
			if absf(y - 190.0) < 1.0:
				c = c.darkened(0.12)
			img.set_pixel(x, y, c)
	var ink := Color(0.1, 0.1, 0.1)
	var red := Color(0.75, 0.06, 0.05)
	var cc := Vector2(128, 200)
	# fucile: calcio, cassa, canna, mirino, ponticello; pistola sotto
	img.fill_rect(Rect2i(56, 196, 30, 22), ink)
	img.fill_rect(Rect2i(86, 192, 40, 14), ink)
	img.fill_rect(Rect2i(110, 186, 80, 8), ink)
	img.fill_rect(Rect2i(190, 184, 6, 4), ink)
	img.fill_rect(Rect2i(120, 198, 16, 14), ink)
	img.fill_rect(Rect2i(96, 206, 18, 6), ink)
	img.fill_rect(Rect2i(104, 210, 14, 28), ink)
	img.fill_rect(Rect2i(100, 232, 40, 12), ink)
	img.fill_rect(Rect2i(100, 244, 14, 22), ink)
	for y in h:
		for x in w:
			var d := Vector2(x, y).distance_to(cc)
			if d < 88 and d > 72:
				img.set_pixel(x, y, red)
	for k in range(-72, 73):
		var px := int(128 + k * 0.7071)
		var py := int(200 - k * 0.7071)
		img.fill_rect(Rect2i(px - 4, py - 4, 9, 9), red)
	img.fill_rect(Rect2i(24, 306, w - 48, 3), ink)
	img.fill_rect(Rect2i(24, 340, w - 48, 3), ink)
	_poster_wear(img, 31, 0.8)
	_nw_cache = ImageTexture.create_from_image(img)
	return _nw_cache

## muri pieni (visibili + colliders) di un vano: pavimento, soffitto e quattro pareti, centrato in c con dimensioni sz (interno); le pareti con z mancante si possono saltare con open_w
func _lab_shell(parent: Node3D, c: Vector3, sz: Vector3, wall_m: Material, floor_m: Material, seed_: int, skip := 0, hole := Rect2()) -> void:
	# skip: 1 = parete -x, 2 = parete +x, 4 = parete -z, 8 = parete +z
	var om := MB.new(seed_)
	var hx := sz.x / 2
	var hz := sz.z / 2
	om.box(Transform3D(Basis.IDENTITY, c + Vector3(0, sz.y + 0.1, 0)), Vector3(sz.x + 0.4, 0.2, sz.z + 0.4))
	var walls := [[1, Vector3(-hx - 0.1, sz.y / 2, 0), Vector3(0.2, sz.y, sz.z + 0.4)], [2, Vector3(hx + 0.1, sz.y / 2, 0), Vector3(0.2, sz.y, sz.z + 0.4)],
		[4, Vector3(0, sz.y / 2, -hz - 0.1), Vector3(sz.x + 0.4, sz.y, 0.2)], [8, Vector3(0, sz.y / 2, hz + 0.1), Vector3(sz.x + 0.4, sz.y, 0.2)]]
	for wl in walls:
		if (skip & int(wl[0])) == 0:
			om.box(Transform3D(Basis.IDENTITY, c + (wl[1] as Vector3)), wl[2] as Vector3)
	parent.add_child(MB.instance(om.commit(wall_m), "Muri"))
	trim.shell(parent, c, sz, skip)
	if hole.has_area():
		# pavimento con un'apertura vera: quattro lastre attorno al foro, visive e di collisione
		var fx0 := c.x - sz.x / 2.0
		var fx1 := c.x + sz.x / 2.0
		var fz0 := c.z - sz.z / 2.0
		var fz1 := c.z + sz.z / 2.0
		var pieces := [Rect2(fx0, fz0, hole.position.x - fx0, sz.z), Rect2(hole.end.x, fz0, fx1 - hole.end.x, sz.z),
			Rect2(hole.position.x, fz0, hole.size.x, hole.position.y - fz0), Rect2(hole.position.x, hole.end.y, hole.size.x, fz1 - hole.end.y)]
		for pc in pieces:
			var r: Rect2 = pc
			if r.size.x <= 0.001 or r.size.y <= 0.001:
				continue
			var fp := MeshInstance3D.new()
			fp.mesh = Shell.floor_slab(Vector3(r.size.x, 0.1, r.size.y), floor_m, 4.0)
			fp.position = Vector3(r.position.x + r.size.x / 2.0, -0.05, r.position.y + r.size.y / 2.0)
			parent.add_child(fp)
			_lab_solid(parent, Vector3(r.position.x + r.size.x / 2.0, -0.15, r.position.y + r.size.y / 2.0), Vector3(r.size.x, 0.3, r.size.y))
	else:
		var fl := MeshInstance3D.new()
		fl.mesh = Shell.floor_slab(Vector3(sz.x, 0.1, sz.z), floor_m, 4.0)
		fl.position = c + Vector3(0, -0.05, 0)
		parent.add_child(fl)
		_lab_solid(parent, c + Vector3(0, -0.15, 0), Vector3(sz.x + 0.4, 0.3, sz.z + 0.4))
	_lab_solid(parent, c + Vector3(0, sz.y + 0.2, 0), Vector3(sz.x + 0.4, 0.4, sz.z + 0.4))
	for wl in walls:
		if (skip & int(wl[0])) == 0:
			_lab_solid(parent, c + (wl[1] as Vector3), wl[2] as Vector3)

## parete lunga lungo x con varchi per le porte (1,5 x 2,4): fasce piene tra i varchi e architravi; face_z = faccia interna, out = -1 verso -z, +1 verso +z
func _wall_with_doors(parent: Node3D, xa: float, xb: float, face_z: float, out: float, h: float, door_xs: Array, wall_m: Material, seed_: int, half := 0.75, dh := 2.4) -> void:
	var om := MB.new(seed_)
	var zc2 := face_z + out * 0.1
	var cur := xa
	var xs := door_xs.duplicate()
	xs.sort()
	for dx in xs:
		door_log.append([parent, float(dx), face_z, out])
		var x1: float = float(dx) - half
		if x1 > cur:
			trim.wall_x(parent, cur, x1, zc2, h, 0.0, true, false)
			om.box(Transform3D(Basis.IDENTITY, Vector3((cur + x1) / 2, h / 2, zc2)), Vector3(x1 - cur, h, 0.2))
			_lab_solid(parent, Vector3((cur + x1) / 2, h / 2, zc2), Vector3(x1 - cur, h, 0.2))
		om.box(Transform3D(Basis.IDENTITY, Vector3(float(dx), dh + (h - dh) / 2, zc2)), Vector3(half * 2.0, h - dh, 0.2))
		_lab_solid(parent, Vector3(float(dx), dh + (h - dh) / 2, zc2), Vector3(half * 2.0, h - dh, 0.2))
		cur = float(dx) + half
	if xb > cur:
		trim.wall_x(parent, cur, xb, zc2, h, 0.0, true, false)
		om.box(Transform3D(Basis.IDENTITY, Vector3((cur + xb) / 2, h / 2, zc2)), Vector3(xb - cur, h, 0.2))
		_lab_solid(parent, Vector3((cur + xb) / 2, h / 2, zc2), Vector3(xb - cur, h, 0.2))
	trim.wall_x(parent, xa, xb, zc2, h, 0.0, false, true)      # alone in alto in un pezzo solo, senza giunte sulle porte
	parent.add_child(MB.instance(om.commit(wall_m), "ParetiCorridoio"))

## scrivania con computer (monitor a tubo spento, tastiera, torre) e carte; yaw ruota il gruppo; local z>0 e' il lato di chi siede
func _office_desk(pb: PB, at: Vector3, yaw: float, par: Node3D = null) -> void:
	var b := Basis(Vector3.UP, yaw)
	var have_pc := par != null and ResourceLoader.exists("res://assets/models/props/computer.glb")
	if have_pc:
		var pcn := (load("res://assets/models/props/computer.glb") as PackedScene).instantiate() as Node3D
		pcn.name = "Computer"
		pcn.position = at + b * Vector3(-0.35, 0.765, -0.22)
		pcn.rotation.y = yaw
		par.add_child(pcn)
	if par != null and ResourceLoader.exists("res://assets/models/props/desk_office.glb"):
		_prop(par, "desk_office", at, yaw)
		_prop(par, "chair_office", at + b * Vector3(0.0, 0.0, 0.85), yaw + PI + 0.25)
		return
	pb.rbox(at + b * Vector3(0, 0.74, 0), Vector3(1.6, 0.05, 0.8), 0.01, "wood", Vector3(0, yaw, 0))
	pb.rbox(at + b * Vector3(-0.75, 0.37, 0), Vector3(0.05, 0.74, 0.7), 0.005, "grey", Vector3(0, yaw, 0))
	pb.rbox(at + b * Vector3(0.75, 0.37, 0), Vector3(0.05, 0.74, 0.7), 0.005, "grey", Vector3(0, yaw, 0))
	pb.rbox(at + b * Vector3(0.45, 0.4, 0.0), Vector3(0.5, 0.5, 0.65), 0.01, "grey", Vector3(0, yaw, 0))
	if not have_pc:
		pb.rbox(at + b * Vector3(-0.35, 0.95, -0.12), Vector3(0.42, 0.34, 0.36), 0.03, "lgrey", Vector3(0, yaw, 0))
	if not have_pc:
		pb.rbox(at + b * Vector3(-0.35, 0.96, 0.07), Vector3(0.34, 0.26, 0.02), 0.002, "dark", Vector3(0, yaw, 0))
	if not have_pc:
		pb.rbox(at + b * Vector3(-0.35, 0.78, 0.1), Vector3(0.1, 0.03, 0.08), 0.004, "lgrey", Vector3(0, yaw, 0))
	if not have_pc:
		pb.rbox(at + b * Vector3(-0.35, 0.775, 0.22), Vector3(0.42, 0.02, 0.15), 0.004, "lgrey", Vector3(0, yaw, 0))
	pb.rbox(at + b * Vector3(0.45, 0.8, -0.2), Vector3(0.3, 0.015, 0.22), 0.002, "paper", Vector3(0, yaw + 0.3, 0))
	pb.rbox(at + b * Vector3(0.25, 0.78, 0.15), Vector3(0.3, 0.02, 0.24), 0.004, "khaki", Vector3(0, yaw - 0.2, 0))
	pb.rbox(at + b * Vector3(0.0, 0.28, 0.85), Vector3(0.45, 0.06, 0.45), 0.02, "dark", Vector3(0, yaw, 0))
	pb.rbox(at + b * Vector3(0.0, 0.58, 1.07), Vector3(0.42, 0.5, 0.05), 0.02, "dark", Vector3(0, yaw, 0))

## schedario metallico a 4 cassetti con maniglie e targhette; carte che escono da un cassetto socchiuso
func _filing_cabinet(pb: PB, at: Vector3, yaw: float, open_k := -1, par: Node3D = null) -> void:
	var b := Basis(Vector3.UP, yaw)
	if par != null and ResourceLoader.exists("res://assets/models/props/filing_cabinet.glb"):
		_prop(par, "filing_cabinet", at, yaw)
		return
	pb.rbox(at + b * Vector3(0, 0.65, 0), Vector3(0.5, 1.3, 0.6), 0.01, "olive", Vector3(0, yaw, 0))
	for k in 4:
		var oz := 0.0 if k != open_k else 0.22
		pb.rbox(at + b * Vector3(0, 0.2 + k * 0.3, 0.31 + oz), Vector3(0.44, 0.26, 0.02), 0.004, "olive", Vector3(0, yaw, 0))
		pb.rbox(at + b * Vector3(0, 0.28 + k * 0.3, 0.335 + oz), Vector3(0.16, 0.025, 0.02), 0.004, "steel", Vector3(0, yaw, 0))
		pb.rbox(at + b * Vector3(0, 0.15 + k * 0.3, 0.325 + oz), Vector3(0.12, 0.05, 0.005), 0.001, "paper", Vector3(0, yaw, 0))
		if k == open_k:
			pb.rbox(at + b * Vector3(0, 0.2 + k * 0.3, 0.2), Vector3(0.4, 0.2, 0.4), 0.004, "dark", Vector3(0, yaw, 0))
			pb.rbox(at + b * Vector3(0, 0.3 + k * 0.3, 0.2), Vector3(0.34, 0.1, 0.36), 0.004, "paper", Vector3(0, yaw, 0))

## neon appeso al soffitto di una stanza (si accende col generatore insieme agli altri)
func _room_neon(parent: Node3D, pos: Vector3, along_x: bool, len := 1.2, energy := 1.3) -> void:
	var nm := StandardMaterial3D.new()
	nm.albedo_color = Color(0.55, 0.56, 0.58)
	nm.emission_enabled = true
	nm.emission = Color(0.85, 0.95, 1.0)
	nm.emission_energy_multiplier = 0.0
	var fx := _prop(parent, "neon_fixture", pos, PI / 2.0 if along_x else 0.0)      # modello proprio (tools/blender/neon_fixture.py), accorciato alla lunghezza richiesta
	fx.scale = Vector3(1.0, 1.0, (len + 0.1) / 2.5)
	for mi in fx.find_children("*tube*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = nm
	var l := OmniLight3D.new()
	l.light_color = Color(0.85, 0.95, 1.0)
	l.light_energy = 0.0
	l.omni_range = 6.5
	l.shadow_enabled = false
	l.position = pos + Vector3(0, -0.3, 0)
	parent.add_child(l)
	lab_neons.append([nm, l, energy, false, lab_neons.size()])

## neon applicato al muro con staffe (side -1 = muro a -x, +1 = muro a +x; tubo lungo z), registrato come gli altri: puo' essere guasto o sfarfallare
## neon a muro: modello proprio (tools/blender/wall_neon.py), tubo con il materiale animato dal chiamante; side = lato del muro, ax = tubo lungo x
func _wall_neon_model(parent: Node3D, pos: Vector3, side: float, len: float, ax: bool, nm: Material) -> void:
	var yaw := (-side * PI / 2.0) if ax else (0.0 if side > 0.0 else PI)
	var m := _prop(parent, "wall_neon", pos, yaw)
	m.scale = Vector3(1.0, 1.0, len / 1.2)
	for mi in m.find_children("*tube*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = nm

func _wall_neon(parent: Node3D, pos: Vector3, side: float, len := 1.2, energy := 1.2) -> void:
	var nm := StandardMaterial3D.new()
	nm.albedo_color = Color(0.55, 0.56, 0.58)
	nm.emission_enabled = true
	nm.emission = Color(0.85, 0.95, 1.0)
	nm.emission_energy_multiplier = 0.0
	_wall_neon_model(parent, pos, side, len, false, nm)
	var l := OmniLight3D.new()
	l.light_color = Color(0.85, 0.95, 1.0)
	l.light_energy = 0.0
	l.omni_range = 6.5
	l.shadow_enabled = false
	l.position = pos + Vector3(-side * 0.4, 0.2, 0)
	parent.add_child(l)
	lab_neons.append([nm, l, energy, false, lab_neons.size()])

var neon_fx: Array = []         # neon statici delle gallerie: [materiale, tipo (0 normale, 1 sfarfalla, 2 guasto), fase]
var neon_fx_n := 0
var neon_steady := false      # neon senza guasto ne' sfarfallio (corridoi del treno)

## neon statico laterale su staffe; l'indice decide se e' guasto (spento) o se sfarfalla
func _wall_neon_static(parent: Node3D, bk: PB, pos: Vector3, side: float, len: float, ax := false) -> void:
	var nm := StandardMaterial3D.new()
	nm.albedo_color = Color(0.7, 0.72, 0.75)
	nm.emission_enabled = true
	nm.emission = Color(0.85, 0.95, 1.0)
	nm.emission_energy_multiplier = 2.2
	var kind := 0
	if neon_steady:
		pass
	elif neon_fx_n % 5 == 3:
		kind = 2
		nm.emission_energy_multiplier = 0.0
	elif neon_fx_n % 5 == 1:
		kind = 1
	if not neon_steady:
		neon_fx.append([nm, kind, float(neon_fx_n) * 1.7])
		neon_fx_n += 1
	_wall_neon_model(parent, pos, side, len, ax, nm)

func _neon_fx_step(t: float) -> void:
	for f in neon_fx:
		if int(f[1]) != 1:
			continue
		var ph: float = f[2]
		var v := sin(t * 23.0 + ph) * sin(t * 7.3 + ph * 2.0)
		(f[0] as StandardMaterial3D).emission_energy_multiplier = 2.2 if v > -0.35 else 0.15

## ingombro lasciato dalla fuga: fogli sparsi, camici e giacche per terra, scarpe, tazze, sedia rovesciata
func _room_mess(pb: PB, cx: float, cz: float, w: float, d: float, seed_: int, coats: int, chair := true) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	for k in int(w * d * 1.6):
		var px := cx + rng.randf_range(-w / 2 + 0.3, w / 2 - 0.3)
		var pz := cz + rng.randf_range(-d / 2 + 0.3, d / 2 - 0.3)
		if k % 6 == 0:
			pb.rbox(Vector3(px, 0.05, pz), Vector3(0.12, 0.09, 0.11), 0.03, "paper", Vector3(rng.randf() * 3.0, rng.randf() * TAU, 0))
		else:
			pb.rbox(Vector3(px, 0.011, pz), Vector3(0.21, 0.005, 0.3), 0.001, "paper" if k % 3 != 0 else "khaki", Vector3(0, rng.randf() * TAU, 0))
	var ck := ["white", "khaki", "dark", "olive"]
	for k in coats:
		var px2 := cx + rng.randf_range(-w / 2 + 0.6, w / 2 - 0.6)
		var pz2 := cz + rng.randf_range(-d / 2 + 0.6, d / 2 - 0.6)
		var ry := rng.randf() * TAU
		var ckey: String = ck[k % 4]
		pb.rbox(Vector3(px2, 0.04, pz2), Vector3(0.55, 0.06, 0.7), 0.03, ckey, Vector3(0, ry, 0))
		pb.rbox(Vector3(px2 + 0.28 * cos(ry), 0.05, pz2 - 0.28 * sin(ry)), Vector3(0.5, 0.05, 0.16), 0.025, ckey, Vector3(0, ry + 0.8, 0))
		pb.rbox(Vector3(px2 - 0.2 * cos(ry), 0.05, pz2 + 0.2 * sin(ry)), Vector3(0.14, 0.07, 0.36), 0.03, "dark", Vector3(0, ry + 0.3, 0))
	if chair:
		var chx := cx + rng.randf_range(-0.8, 0.8)
		var chz := cz + rng.randf_range(-0.6, 0.6)
		pb.rbox(Vector3(chx, 0.22, chz), Vector3(0.45, 0.06, 0.45), 0.02, "dark", Vector3(1.4, 0.5, 0.2))
		pb.rbox(Vector3(chx + 0.1, 0.4, chz + 0.1), Vector3(0.42, 0.5, 0.05), 0.02, "dark", Vector3(1.4, 0.5, 0.2))
	for k in 2:
		pb.rcyl(Vector3(cx + rng.randf_range(-w / 2 + 0.4, w / 2 - 0.4), 0.05, cz + rng.randf_range(-d / 2 + 0.4, d / 2 - 0.4)), 0.04, 0.1, "white", 1, 0.005, 8)

## carta geografica dell'URSS disegnata da noi (contorno semplificato a mano, riempimento a righe, reticolo e bordo): nessuna immagine esterna
static var _ussr_tex: ImageTexture

static func _ussr_map_tex() -> ImageTexture:
	if _ussr_tex != null:
		return _ussr_tex
	var iw := 400
	var ih := 220
	var img := Image.create(iw, ih, false, Image.FORMAT_RGB8)
	img.fill(Color(0.8, 0.76, 0.62))
	# mare: azzurro spento
	for y in range(8, ih - 8):
		for x in range(8, iw - 8):
			img.set_pixel(x, y, Color(0.62, 0.72, 0.74))
	var ll := [Vector2(19.7, 54.4), Vector2(21.1, 55.7), Vector2(21, 56.8), Vector2(24, 57), Vector2(23.5, 58.4), Vector2(23.8, 59.4), Vector2(28, 59.5), Vector2(30, 60), Vector2(28.7, 60.7), Vector2(30, 61.5), Vector2(31.6, 62.9), Vector2(29.9, 64.8), Vector2(29, 66.8), Vector2(28.9, 69), Vector2(30.8, 69.8), Vector2(33, 69.4), Vector2(36, 69.2), Vector2(41, 67.2), Vector2(40, 66), Vector2(44, 68.2), Vector2(53, 68.4), Vector2(60, 69), Vector2(66, 69.5), Vector2(68, 73), Vector2(73, 72.6), Vector2(80, 73.5), Vector2(88, 75.2), Vector2(100, 77), Vector2(104, 77.7), Vector2(112, 75.9), Vector2(113, 73.7), Vector2(128, 72.5), Vector2(140, 72.5), Vector2(150, 71.5), Vector2(160, 69.7), Vector2(170, 70.1), Vector2(180, 68.9), Vector2(190, 66), Vector2(180, 64.5), Vector2(179, 62.5), Vector2(173, 61), Vector2(164, 59.8), Vector2(162, 57.5), Vector2(160, 53), Vector2(156.7, 51), Vector2(156, 55), Vector2(155.5, 57.5), Vector2(158, 58), Vector2(155, 59.5), Vector2(150, 59.3), Vector2(143, 59.3), Vector2(137, 54), Vector2(141, 52.5), Vector2(140.5, 48.5), Vector2(138, 46), Vector2(135.2, 43.5), Vector2(131.9, 43), Vector2(130.7, 42.3), Vector2(131, 44.5), Vector2(133, 45), Vector2(133.5, 48.2), Vector2(135, 48.4), Vector2(127, 50), Vector2(126, 52.5), Vector2(121, 53.3), Vector2(119.5, 50.4), Vector2(117.7, 49.6), Vector2(115.5, 50.3), Vector2(113, 49.6), Vector2(108, 49.4), Vector2(106, 50.3), Vector2(102, 51.5), Vector2(98, 52), Vector2(98.5, 50.5), Vector2(88, 49.2), Vector2(85.5, 47), Vector2(83, 47.2), Vector2(80, 45), Vector2(80, 42.5), Vector2(75, 40.3), Vector2(74.9, 37.3), Vector2(71.5, 37), Vector2(68, 37.2), Vector2(66.5, 37.4), Vector2(61.2, 36.5), Vector2(60, 36), Vector2(54.5, 37.3), Vector2(53.9, 37.3), Vector2(49, 38.4), Vector2(44.8, 39.7), Vector2(43.5, 41.1), Vector2(41.5, 41.5), Vector2(39.5, 43.5), Vector2(37.5, 44.7), Vector2(36.5, 45.2), Vector2(35, 45), Vector2(33.5, 44.4), Vector2(32.5, 45.4), Vector2(33.5, 46), Vector2(31.7, 46.6), Vector2(30, 45.7), Vector2(29.7, 45.2), Vector2(28.2, 45.5), Vector2(28.2, 46.3), Vector2(26.6, 48.2), Vector2(25, 47.9), Vector2(22.2, 48.6), Vector2(23.5, 51.5), Vector2(23.7, 52.5), Vector2(23.5, 53.9), Vector2(22.8, 54.4)]
	var pts: Array[Vector2] = []
	for v in ll:
		pts.append(Vector2(14.0 + (v.x - 18.0) / 176.0 * float(iw - 28), 14.0 + (82.0 - v.y) / 46.0 * float(ih - 28)))
	for y in range(ih):
		var xs: Array[float] = []
		for i in pts.size():
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[(i + 1) % pts.size()]
			if (a.y <= float(y) and b.y > float(y)) or (b.y <= float(y) and a.y > float(y)):
				xs.append(a.x + (float(y) - a.y) / (b.y - a.y) * (b.x - a.x))
		xs.sort()
		var i2 := 0
		while i2 + 1 < xs.size():
			for x in range(int(xs[i2]), int(xs[i2 + 1]) + 1):
				if x >= 0 and x < iw:
					img.set_pixel(x, y, Color(0.66, 0.6, 0.38))
			i2 += 2
	var cas := [Vector2(47.5, 45.0), Vector2(49.5, 46.5), Vector2(53.0, 45.5), Vector2(53.0, 42.0), Vector2(54.0, 40.0), Vector2(53.9, 37.3), Vector2(50.0, 37.0), Vector2(49.0, 38.5), Vector2(49.5, 40.5), Vector2(48.5, 42.0), Vector2(47.5, 43.5)]
	var cpts: Array[Vector2] = []
	for v2 in cas:
		cpts.append(Vector2(14.0 + (v2.x - 18.0) / 176.0 * float(iw - 28), 14.0 + (82.0 - v2.y) / 46.0 * float(ih - 28)))
	for y in range(ih):
		var cxs: Array[float] = []
		for i in cpts.size():
			var ca: Vector2 = cpts[i]
			var cb: Vector2 = cpts[(i + 1) % cpts.size()]
			if (ca.y <= float(y) and cb.y > float(y)) or (cb.y <= float(y) and ca.y > float(y)):
				cxs.append(ca.x + (float(y) - ca.y) / (cb.y - ca.y) * (cb.x - ca.x))
		cxs.sort()
		var ci := 0
		while ci + 1 < cxs.size():
			for x in range(int(cxs[ci]), int(cxs[ci + 1]) + 1):
				if x >= 0 and x < iw:
					img.set_pixel(x, y, Color(0.62, 0.72, 0.74))
			ci += 2
	for i in pts.size():
		var a2: Vector2 = pts[i]
		var b2: Vector2 = pts[(i + 1) % pts.size()]
		var n := int(a2.distance_to(b2)) + 1
		for k in n + 1:
			var q := a2.lerp(b2, float(k) / float(n))
			for dx in 2:
				for dy in 2:
					var px := int(q.x) + dx
					var py := int(q.y) + dy
					if px >= 0 and px < iw and py >= 0 and py < ih:
						img.set_pixel(px, py, Color(0.25, 0.15, 0.08))
	# reticolo dei meridiani e dei paralleli
	for gx in range(1, 8):
		var x2 := int(float(gx) * float(iw) / 8.0)
		for y in range(8, ih - 8):
			if y % 3 != 0:
				img.set_pixel(x2, y, img.get_pixel(x2, y).darkened(0.18))
	for gy in range(1, 5):
		var y2 := int(float(gy) * float(ih) / 5.0)
		for x in range(8, iw - 8):
			if x % 3 != 0:
				img.set_pixel(x, y2, img.get_pixel(x, y2).darkened(0.18))
	# cornice
	for t in 4:
		for x in iw:
			img.set_pixel(x, t, Color(0.25, 0.15, 0.08))
			img.set_pixel(x, ih - 1 - t, Color(0.25, 0.15, 0.08))
		for y in ih:
			img.set_pixel(t, y, Color(0.25, 0.15, 0.08))
			img.set_pixel(iw - 1 - t, y, Color(0.25, 0.15, 0.08))
	_ussr_tex = ImageTexture.create_from_image(img)
	return _ussr_tex

## carta appesa alla parete con listelli di legno, e appendiabiti a stelo con camice bianco
func _ussr_map(parent: Node3D, pos: Vector3, yaw: float) -> void:
	var holder := Node3D.new()
	holder.name = "CartaURSS"
	holder.position = pos
	holder.rotation.y = yaw
	parent.add_child(holder)
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(1.6, 0.88)
	q.mesh = qm
	var mm := StandardMaterial3D.new()
	mm.albedo_texture = _ussr_map_tex()
	mm.roughness = 0.9
	q.material_override = mm
	holder.add_child(q)
	var fp := PB.new()
	fp.box(Vector3(0, 0.46, -0.01), Vector3(1.68, 0.04, 0.03), "wood")
	fp.box(Vector3(0, -0.46, -0.01), Vector3(1.68, 0.04, 0.03), "wood")
	holder.add_child(fp.build("ListelliCarta"))
	_label(holder, "СССР - ФИЗИЧЕСКАЯ КАРТА", Vector3(0, -0.56, 0.0), 0.0, 0.06, Color(0.2, 0.1, 0.05, 0.9))

func _coat_rack(parent: Node3D, at: Vector3, yaw: float) -> void:
	var holder := Node3D.new()
	holder.name = "Appendiabiti"
	holder.position = at
	holder.rotation.y = yaw
	parent.add_child(holder)
	var r := PB.new()
	r.cyl(Vector3(0, 0.9, 0), 0.025, 1.8, "wood")
	r.cyl(Vector3(0, 0.03, 0), 0.22, 0.05, "wood", Vector3.ZERO, 16)
	for k in 4:
		var a := float(k) * PI / 2.0 + 0.4
		r.box(Vector3(cos(a) * 0.1, 1.78, sin(a) * 0.1), Vector3(0.22, 0.025, 0.025), "wood", Vector3(0, -a, 0.35))
	# camice: modello Blender proprio (tools/blender/coat.py, v2) appeso al braccio dell'appendiabiti
	var cmod := _prop(holder, "coat_hung_0", Vector3(cos(0.4) * 0.2, -0.1, sin(0.4) * 0.2), -0.4 - PI / 2.0 + PI)
	cmod.name = "CamiceAppeso"
	holder.add_child(r.build("AppendiabitiStelo"))
	_lab_solid(holder, Vector3(0, 0.9, 0), Vector3(0.6, 1.8, 0.4))

## stanza laterale numerata del corridoio uffici, di forma e dimensioni proprie. kind: 0 contabilita', 1 direttore (con il computer dei documenti), 2 personale, 3 archivio. door_side: -1 sul lato -z del corridoio, +1 sul lato +z
func _side_room(o: Node3D, cx: float, cz_door: float, door_side: float, kind: int, wall_m: Material, floor_m: Material) -> void:
	var dims := [Vector2(5.0, 4.4), Vector2(6.6, 5.4), Vector2(4.0, 6.4), Vector2(6.0, 3.8), Vector2(7.0, 5.6)]
	var w: float = dims[kind].x
	var depth: float = dims[kind].y
	var zc3 := cz_door + door_side * (0.2 + depth / 2.0)
	room_pts["side%d" % kind] = [o, Vector3(cx, 0.15, zc3 - door_side * 1.4) if kind == 3 else Vector3(cx, 0.15, zc3)]
	var skip := 8 if door_side < 0.0 else 4
	_lab_shell(o, Vector3(cx, 0, zc3), Vector3(w, 3.0, depth), wall_m, floor_m, 60 + kind, skip)
	var pb := PB.new()
	var far := door_side
	var fy := 0.0 if far < 0.0 else PI          # rotazione per mobili addossati alla parete di fondo
	var zf := zc3 + far * (depth / 2.0 - 0.35)  # z dei mobili appoggiati alla parete di fondo
	match kind:
		0:
			_office_desk(pb, Vector3(cx - 0.5, 0, zc3 + far * 0.3), fy, o)
			for k in 4:
				_filing_cabinet(pb, Vector3(cx - 2.0 + k * 0.55, 0, zf), fy, 1 if k == 2 else -1, o)
			for k in 3:
				_filing_cabinet(pb, Vector3(cx + w / 2 - 0.35, 0, zc3 + far * (0.6 - k * 0.6)), -PI / 2, 2 if k == 1 else -1, o)
			pb.rbox(Vector3(cx - 0.9, 0.8, zc3 + far * 0.1), Vector3(0.2, 0.12, 0.18), 0.02, "dark")
			_room_neon(o, Vector3(cx, 2.8, zc3), true, 1.2)
			_prop(o, "water_cooler", Vector3(cx + w / 2 - 0.4, 0.0, zc3 - far * 1.4), fy - PI / 2.0)
			_prop(o, "plant_dry", Vector3(cx - w / 2 + 0.4, 0.0, zc3 - far * 1.5), 0.0)
			# Nota di consegna sulla scrivania, indizio per le munizioni dum dum nell'ufficio del direttore (stanza 2)
			var ddn := Interactable.new()
			ddn.prompt = "LBL_CLUE"
			ddn.reach = 1.1
			ddn.position = Vector3(cx - 0.5, 0.95, zc3 + far * 0.3)
			ddn.callback = func():
				Sfx.play("note")
				GameState.flags["dd_hint"] = true
				GameState.say("Delivery slip: one crate, DUM DUM, 50 rounds, 12-gauge hollow-point, for pest control. Stored in the Director's office, next to the safe. Not for security staff.")
			o.add_child(ddn)
			# Pareti della contabilita', prima spoglie (tools/blender/cq_set.py)
			_prop(o, "cq_ledger_shelf", Vector3(cx + w / 2.0, 1.85, zc3), -PI / 2.0)      # sopra gli schedari di destra
			_prop(o, "cq_ledger_shelf", Vector3(cx + 1.35, 1.55, zc3 + far * depth / 2.0), fy)
			_prop(o, "cq_key_cabinet", Vector3(cx - w / 2.0, 1.55, zc3 + far * 0.45), PI / 2.0)
			_prop(o, "cq_calendar", Vector3(cx - w / 2.0 + 0.005, 1.6, zc3 - far * 0.45), PI / 2.0)
		1:
			_office_desk(pb, Vector3(cx, 0, zc3 + far * 0.8), fy, o)
			pb.rbox(Vector3(cx, 0.015, zc3 - far * 0.2), Vector3(3.0, 0.02, 2.2), 0.003, "red")
			for k in 3:
				_filing_cabinet(pb, Vector3(cx - 2.4 + k * 0.55, 0, zf), fy, -1, o)
			for k in 2:
				_prop(o, "bookshelf", Vector3(cx + 1.75 + k * 1.0, 0.0, zc3 + far * (depth / 2.0 - 0.2)), fy)
			_prop(o, "office_safe", Vector3(cx - w / 2 + 0.4, 0.0, zc3 - far * 1.0), PI / 2.0)      # cassaforte propria (tools/blender/office_safe.py)
			_room_neon(o, Vector3(cx - 1.6, 2.8, zc3), true, 1.2)
			_room_neon(o, Vector3(cx + 1.6, 2.8, zc3), true, 1.2)
			_coat_rack(o, Vector3(cx + w / 2 - 0.5, 0.0, zc3 - far * (depth / 2.0 - 0.8)), fy + 0.3)
			Gear.image_quad(o, "poster_company_01", Vector3(cx - w / 2.0 + 0.04, 1.7, zc3 + far * 1.6), PI / 2.0, Vector2(0.9, 1.35))      # poster freddo della Compagnia (immagine di Gemini)
			_ussr_map(o, Vector3(cx - 0.4, 1.85, zc3 + far * (depth / 2.0 - 0.05)), fy)
			# Scatola di COLPI DUM DUM davanti alla cassaforte del direttore (indizio: nota sulla scrivania della contabilita', stanza 1)
			var ddp: Pickup = Pickup.make("dd_crate", 50)      # Cassa da 50 con la scritta DUM DUM - 50 ROUNDS (modello dd_crate50_pc)
			ddp.position = Vector3(cx - w / 2 + 1.15, 0.02, zc3 - far * 1.0)
			ddp.rotation.y = PI / 2.0 if far > 0 else -PI / 2.0
			ddp.name = "ScatolaDumDum"
			o.add_child(ddp)
		2:
			for k in 3:
				_office_desk(pb, Vector3(cx + 0.35, 0, zc3 + far * (-0.9 + k * 1.6)), -PI / 2 + (0.0 if k != 1 else 0.15), o)   # 433: scrivanie spostate, la prima era davanti alla porta
			for k in 4:
				_filing_cabinet(pb, Vector3(cx - w / 2 + 0.35, 0, zc3 + far * (-2.0 + k * 1.4)), PI / 2, 0 if k == 2 else -1, o)
			pb.rbox(Vector3(cx + w / 2 - 0.15, 1.5, zc3 + far * 2.7), Vector3(0.05, 0.05, 1.0), 0.01, "steel")
			for k in 3:
				_prop(o, "coat_hung_%d" % [0, 1, 2][k], Vector3(cx + w / 2 - 0.25, -0.35, zc3 + far * (2.35 + k * 0.35)), -PI / 2.0 + 0.1 * float(k))      # giacche a modello proprio (prima tre scatole)
			_room_neon(o, Vector3(cx, 2.8, zc3 - far * 1.2), false, 1.3)
			_room_neon(o, Vector3(cx, 2.8, zc3 + far * 1.6), false, 1.3)
			_prop(o, "bin_mesh", Vector3(cx + 1.0, 0.0, zc3 + far * 0.85), 0.0)
			_prop(o, "whiteboard", Vector3(cx + w / 2 - 0.15, 0.0, zc3 - far * 0.2), -PI / 2.0)
			_prop(o, "plant_dry", Vector3(cx + w / 2 - 0.4, 0.0, zc3 - far * 2.8), 0.0)
			# Ufficio del personale, casellario sul fondo, marcatempo e calendario sopra gli schedari
			_prop(o, "cq_pigeonholes", Vector3(cx, 1.45, zc3 + far * depth / 2.0), fy)
			_prop(o, "cq_time_clock", Vector3(cx - w / 2.0, 1.85, zc3 - far * 0.9), PI / 2.0)
			_prop(o, "cq_calendar", Vector3(cx - w / 2.0 + 0.005, 1.8, zc3 + far * 0.7), PI / 2.0)
		3:
			# archivio pieno: scaffali grigi con raccoglitori, scatole d'archivio e pile di carte (modelli propri, tools/blender/archive_set.py: archive_shelf_0..2, archive_cart, archive_boxes_0/1)
			# Scaffali solo lungo le pareti (5 in fondo, 2 a sinistra), scrivania di consultazione con sedia a destra, centro e ingresso liberi (prima una fila di 2 scaffali tagliava la stanza a meta')
			for k in 5:
				_prop(o, "archive_shelf_%d" % (k % 3), Vector3(cx - 2.3 + float(k) * 1.15, 0.0, zc3 + far * (depth / 2.0 - 0.35)), fy)
			for k in 2:
				_prop(o, "archive_shelf_%d" % ((k + 1) % 3), Vector3(cx - w / 2.0 + 0.3, 0.0, zc3 - far * (0.9 - float(k) * 1.15)), PI / 2.0)
			_office_desk(pb, Vector3(cx + w / 2.0 - 0.5, 0.0, zc3 + far * 0.3), -PI / 2.0, o)      # piu' avanti il soldato seduto contro la parete (story_corpses) resta libero
			# pile di scatole negli angoli liberi e carrello davanti agli scaffali di fondo
			_prop(o, "archive_boxes_0", Vector3(cx + 2.65, 0.0, zc3 - far * 1.6), 0.0)
			_prop(o, "archive_boxes_1", Vector3(cx - 1.85, 0.0, zc3 - far * 1.55), 0.0)
			pb.rbox(Vector3(cx - 1.9, 0.15, zc3 + far * 0.95), Vector3(0.5, 0.3, 0.4), 0.02, "khaki", Vector3(0, 0.4, 0))
			_prop(o, "archive_cart", Vector3(cx - 0.9, 0.0, zc3 + far * 0.85), 0.0)
			_room_neon(o, Vector3(cx - 1.5, 2.8, zc3), true, 1.2)
			_room_neon(o, Vector3(cx + 1.5, 2.8, zc3), true, 1.2)
		4:
			_office5_furniture(pb, cx, zc3, far, w, depth, o)
	_room_mess(pb, cx, zc3, w, depth, 900 + kind, 3 if kind not in [3, 4] else 1, kind != 3)
	o.add_child(pb.build("ArredoStanza%d" % (kind + 1)))
	# collider dei mobili principali
	match kind:
		0:
			_lab_solid(o, Vector3(cx - 0.5, 0.4, zc3 + far * 0.3), Vector3(1.6, 0.8, 0.8))
			_lab_solid(o, Vector3(cx - 1.2, 0.65, zf), Vector3(2.3, 1.3, 0.6))
		1:
			_lab_solid(o, Vector3(cx, 0.4, zc3 + far * 0.8), Vector3(1.6, 0.8, 0.8))
			_lab_solid(o, Vector3(cx - 1.8, 0.65, zf), Vector3(1.8, 1.3, 0.6))
			_lab_solid(o, Vector3(cx + 2.7, 1.0, zf), Vector3(1.4, 2.0, 0.5))
		2:
			for k in 3:
				_lab_solid(o, Vector3(cx + 0.35, 0.4, zc3 + far * (-0.9 + k * 1.6)), Vector3(0.8, 0.8, 1.6))
			_lab_solid(o, Vector3(cx - w / 2 + 0.35, 0.65, zc3 + far * 0.1), Vector3(0.6, 1.3, 5.0))
		3:
			_lab_solid(o, Vector3(cx, 1.0, zc3 + far * (depth / 2.0 - 0.35)), Vector3(5.6, 2.0, 0.4))      # fila lunga contro la parete di fondo
			_lab_solid(o, Vector3(cx - w / 2.0 + 0.3, 1.0, zc3 - far * 0.32), Vector3(0.4, 2.0, 2.3))    # scaffali a sinistra
			_lab_solid(o, Vector3(cx + w / 2.0 - 0.5, 0.4, zc3 + far * 0.3), Vector3(0.8, 0.8, 1.6))    # scrivania
			_lab_solid(o, Vector3(cx - 0.9, 0.35, zc3 + far * 0.85), Vector3(0.9, 0.7, 0.5))             # carrello
		4:
			_lab_solid(o, Vector3(cx, 1.1, zf), Vector3(w - 0.8, 2.2, 0.6))                     # libreria a muro
			_lab_solid(o, Vector3(cx - 1.0, 0.4, zc3 + far * 0.2), Vector3(1.6, 0.8, 0.8))      # scrivania
			_lab_solid(o, Vector3(cx + w / 2 - 0.4, 0.65, zc3 - far * 0.5), Vector3(0.6, 1.3, 2.4))   # schedari
	var tlabel: String = ["КАБИНЕТ № 1", "КАБИНЕТ № 2", "КАБИНЕТ № 3", "АРХИВ № 4", "КАБИНЕТ № 5"][kind]
	_label(o, tlabel, Vector3(cx, 2.75 if kind == 3 else 2.4, zc3 + far * (depth / 2.0 - 0.01)), 0.0 if far < 0.0 else PI, 0.14, Color(0.12, 0.11, 0.1, 0.85))      # In archivio sopra le scatole in cima agli scaffali
	# oggetto da raccogliere in ogni stanza
	var item: String = ["ammo", "health", "battery", "filter", "battery"][kind]
	var ipk := Pickup.make(item, 8 if item == "ammo" else (35 if item == "health" else 1))
	ipk.position = Vector3(cx + (0.9 if kind != 2 else 0.0), 0.82 if kind in [0, 1] else 0.3, zc3 + far * (0.3 if kind == 0 else (0.8 if kind == 1 else 2.2)) + (0.15 if kind == 0 else 0.0))
	if kind == 4:
		# chiave del settore laboratori sulla scrivania dell'ufficio con la libreria
		var lsk := Pickup.make("lskey")
		lsk.position = Vector3(cx - 1.0, 1.55, zc3 + far * 0.2)
		lsk.on_collect = func():
			lab_sector_key = true
			GameState.key_found("labsector")
			GameState.say("MSG_LSKEY")
		o.add_child(lsk)
		room_pts["key_ls"] = [o, Vector3(cx + 0.4, 0.15, zc3 + far * 0.2)]
	if kind == 3:
		ipk.position = Vector3(cx + 1.6, 0.3, zc3 - far * 1.45)
	o.add_child(ipk)
	if kind == 1:
		_office_computer(o, Vector3(cx - 0.35, 0.95, zc3 + far * 0.66))
	if kind == 4:
		var o5pc := Interactable.new()
		o5pc.prompt = "LBL_COMPUTER"
		o5pc.reach = 2.0
		o5pc.position = Vector3(cx - 0.65, 0.9, zc3 + far * 0.75)
		o5pc.callback = func():
			GameState.say("MSG_O5_PC" if lab_power else "MSG_LAB_NO_POWER")
		o.add_child(o5pc)
		_label(o, "OFFICE 5 - RECORDS", Vector3(cx, 2.55, zc3 + far * (depth / 2.0 - 0.01)), 0.0 if far < 0.0 else PI, 0.1, Color(0.12, 0.11, 0.1, 0.85), true)
	if kind == 3:
		_label(o, "СТРОГО СЕКРЕТНО", Vector3(cx + w / 2.0 - 0.01, 1.7, zc3 + far * 0.3), -PI / 2.0, 0.13, Color(0.6, 0.05, 0.04, 0.8))      # Sopra la scrivania (prima dietro gli scaffali)

## computer del direttore: schermo che si accende col generatore; leggendolo si aprono tre documenti sul Centro (bilancio, esperimenti, esperimenti fuori controllo)
var lab_pc_mat: StandardMaterial3D
var lab_pc_i := 0
func _office_computer(o: Node3D, at: Vector3) -> void:
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.02, 0.03, 0.02)
	sm.emission_enabled = true
	sm.emission = Color(0.3, 1.0, 0.45)
	sm.emission_energy_multiplier = 0.0
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.3, 0.22)
	q.mesh = qm
	q.material_override = sm
	q.position = at + Vector3(0, 0.0, 0.0)
	q.rotation.y = 0.0
	o.add_child(q)
	lab_pc_mat = sm
	var it := Interactable.new()
	it.prompt = "LBL_COMPUTER"
	it.reach = 1.8
	it.position = at + Vector3(0, 0.0, 0.5)
	it.callback = func():
		if not lab_power:
			GameState.say("MSG_LAB_NO_POWER")
			return
		var cid: String = ["clue_17", "clue_18", "clue_19"][lab_pc_i % 3]
		lab_pc_i += 1
		if GameState.add_clue(cid):
			Sfx.play("note")
			GameState.say("EV_CLUE_NOTE")
		GameState.read_requested.emit(cid)
	o.add_child(it)

## sala 4 (uffici amministrativi) dietro la porta di vetro di destra: lungo corridoio buio con luce d'emergenza rossa che porta a un ufficio
func _sala4(s2: Node3D, wall_m: Material, floor_m: Material, w2: float) -> void:
	var o := Node3D.new()
	o.name = "Sala4"
	s2.add_child(o)
	var x0 := w2 / 2 + 0.2
	var cor_l := 27.0
	var zc := -6.0
	# corridoio 9 x 2 x 3
	_lab_shell(o, Vector3(x0 + cor_l / 2, 0, zc), Vector3(cor_l, 3.2, 3.6), wall_m, floor_m, 43, 15)
	# pareti lunghe del corridoio con i varchi delle porte e le stanze laterali
	var lds := [x0 + 6.0, x0 + 13.0, x0 + 20.0]
	_wall_with_doors(o, x0, x0 + cor_l, zc - 1.8, -1.0, 3.2, lds, wall_m, 46)
	_wall_with_doors(o, x0, x0 + cor_l, zc + 1.8, 1.0, 3.2, [x0 + 13.0, x0 + 22.0], wall_m, 47)
	for k in 3:
		_side_room(o, float(lds[k]), zc - 1.8, -1.0, k, wall_m, floor_m)
	await _tick()
	_side_room(o, x0 + 13.0, zc + 1.8, 1.0, 3, wall_m, floor_m)
	await _tick()
	_side_room(o, x0 + 22.0, zc + 1.8, 1.0, 4, wall_m, floor_m)
	sala4_node = o
	# salone dell'incrocio in fondo al corridoio 8 x 7 (le due uscite sono sulla parete di fondo)
	var rx := x0 + cor_l + 4.0
	_lab_shell(o, Vector3(rx, 0, zc), Vector3(8.0, 3.4, 7.0), wall_m, floor_m, 44, 3)
	await _branches(o, rx, zc, wall_m, floor_m)
	# parete di fondo del corridoio con vano (1,5 x 2,4) verso l'ufficio
	var ex0 := x0 + cor_l
	var ew := MB.new(45)
	var seg := (3.6 - 1.5) * 0.5
	ew.box(Transform3D(Basis.IDENTITY, Vector3(ex0 + 0.1, 1.6, zc - 0.75 - seg * 0.5)), Vector3(0.2, 3.2, seg))
	ew.box(Transform3D(Basis.IDENTITY, Vector3(ex0 + 0.1, 1.6, zc + 0.75 + seg * 0.5)), Vector3(0.2, 3.2, seg))
	ew.box(Transform3D(Basis.IDENTITY, Vector3(ex0 + 0.1, 2.4 + 0.4, zc)), Vector3(0.2, 0.8, 1.5))
	o.add_child(MB.instance(ew.commit(wall_m), "FondoCorridoio"))
	trim.wall_z(o, zc - 1.8, zc - 0.75, ex0 + 0.1, 3.2)
	trim.wall_z(o, zc + 0.75, zc + 1.8, ex0 + 0.1, 3.2)
	_lab_solid(o, Vector3(ex0 + 0.1, 1.6, zc - 0.75 - seg * 0.5), Vector3(0.2, 3.2, seg))
	_lab_solid(o, Vector3(ex0 + 0.1, 1.6, zc + 0.75 + seg * 0.5), Vector3(0.2, 3.2, seg))
	_lab_solid(o, Vector3(ex0 + 0.1, 2.8, zc), Vector3(0.2, 0.8, 1.5))
	# porte: 3 a sinistra, 1 a destra, 1 in fondo (aperta sull'ufficio)
	_sala2_door(o, Vector3(x0 + 6.0, 0, zc - 1.8), 0.0, "КАБИНЕТ № 1", "1 - ACCOUNTING", "steel", -0.7, "1")
	_sala2_door(o, Vector3(x0 + 13.0, 0, zc - 1.8), 0.0, "КАБИНЕТ № 2", "2 - MANAGEMENT", "steel", 0.0, "2")
	_sala2_door(o, Vector3(x0 + 20.0, 0, zc - 1.8), 0.0, "КАБИНЕТ № 3", "3 - PERSONNEL", "steel", -1.75, "3")
	_sala2_door(o, Vector3(x0 + 13.0, 0, zc + 1.8), PI, "АРХИВ № 4", "4 - ARCHIVE", "steel", -0.3, "4")
	_sala2_door(o, Vector3(x0 + 22.0, 0, zc + 1.8), PI, "КАБИНЕТ № 5", "5 - RECORDS", "steel", -0.5, "5")
	_spray_label(o, "КОРИДОР АДМИНИСТРАТИВНЫХ ОФИСОВ", Vector3(x0 + 21.5, 2.2, zc + 1.79), PI, 0.3)
	_spray_label(o, "ADMINISTRATIVE OFFICES CORRIDOR", Vector3(x0 + 21.5, 1.6, zc + 1.79), PI, 0.2, Color(0.1, 0.1, 0.1))
	# cartacce sul pavimento del corridoio: fogli sparsi e accartocciati, una cartella aperta
	var lit := PB.new()
	var lrng := RandomNumberGenerator.new()
	lrng.seed = 1992
	for k in 38:
		var lx := x0 + 1.0 + lrng.randf() * (cor_l - 2.0)
		var lz := zc + lrng.randf_range(-1.5, 1.5)
		var lr := lrng.randf() * TAU
		if k % 5 == 0:
			lit.rbox(Vector3(lx, 0.05, lz), Vector3(0.13, 0.09, 0.12), 0.03, "paper", Vector3(lrng.randf() * 3.0, lr, 0))
		else:
			lit.rbox(Vector3(lx, 0.012, lz), Vector3(0.21, 0.006, 0.3), 0.001, "paper" if k % 3 != 0 else "khaki", Vector3(0, lr, 0))
	lit.rbox(Vector3(x0 + 15.0, 0.02, zc + 0.3), Vector3(0.3, 0.03, 0.4), 0.005, "khaki", Vector3(0, 0.6, 0))
	lit.rbox(Vector3(x0 + 15.12, 0.04, zc + 0.35), Vector3(0.28, 0.02, 0.36), 0.003, "paper", Vector3(0, 0.75, 0))
	o.add_child(lit.build("CartacceCorridoio"))
	# Avviso appeso alla parete del corridoio, prima della porta 1: dice dove si firmano le chiavi di settore
	var nb := PB.new()
	nb.box(Vector3(x0 + 3.0, 1.45, zc - 1.77), Vector3(0.42, 0.55, 0.012), "khaki")
	nb.box(Vector3(x0 + 3.0, 1.45, zc - 1.765), Vector3(0.36, 0.48, 0.006), "paper")
	nb.box(Vector3(x0 + 3.0, 1.74, zc - 1.76), Vector3(0.05, 0.04, 0.02), "red")
	o.add_child(nb.build("AvvisoChiavi"))
	_label(o, "NOTICE", Vector3(x0 + 3.0, 1.62, zc - 1.755), 0.0, 0.07, Color(0.55, 0.06, 0.04, 0.95))
	_label(o, "SIGN OUT KEYS", Vector3(x0 + 3.0, 1.45, zc - 1.755), 0.0, 0.035, Color(0.12, 0.11, 0.1, 0.9))
	var nbi := Interactable.new()
	nbi.prompt = "LBL_NOTICE"
	nbi.reach = 2.2
	nbi.position = Vector3(x0 + 3.0, 1.2, zc - 1.2)
	nbi.callback = func():
		GameState.say("MSG_NOTICE_OFFICES")
		Objectives.lead("office5")
		Sfx.play("note")
	o.add_child(nbi)
	for vk in 4:
		_vent(o, Vector3(x0 + 4.5 + vk * 6.2, 3.2, zc + (1.0 if vk % 2 == 0 else -1.0)))
	_wall_vent(o, Vector3(x0 + 16.5, 0.0, zc - 1.8), 0.0)
	# neon a soffitto, quasi tutti spenti: solo il 3 e il 6 funzionano
	for nk in 7:
		var nx := x0 + 2.0 + nk * 3.9
		var nmat := StandardMaterial3D.new()
		nmat.albedo_color = Color(0.55, 0.56, 0.58)
		nmat.emission_enabled = true
		nmat.emission = Color(0.85, 0.95, 1.0)
		nmat.emission_energy_multiplier = 0.0
		var nfx := _prop(o, "neon_fixture", Vector3(nx, 2.95, zc), PI / 2.0)      # modello proprio (neon_fixture.glb), lunghezza 1,2 m
		nfx.scale = Vector3(1.0, 1.0, 1.3 / 2.5)
		for nti in nfx.find_children("*tube*", "MeshInstance3D", true, false):
			(nti as MeshInstance3D).material_override = nmat
		if nk == 2 or nk == 5:
			var nlt := OmniLight3D.new()
			nlt.light_color = Color(0.85, 0.95, 1.0)
			nlt.light_energy = 0.0
			nlt.omni_range = 7.0
			nlt.shadow_enabled = false
			nlt.position = Vector3(nx, 2.7, zc)
			o.add_child(nlt)
			lab_neons.append([nmat, nlt, 1.5, false, lab_neons.size()])
	var rl := OmniLight3D.new()
	rl.light_color = Color(1.0, 0.48, 0.34)      # Rosso d'emergenza meno carico, il cemento resta dello stesso colore delle altre zone
	rl.light_energy = 0.25
	rl.omni_range = 6.0
	rl.position = Vector3(rx, 3.0, zc)
	o.add_child(rl)
	_spray_label(o, "ЗАЛ № 4", Vector3(x0 + 0.2, 2.45, zc - 1.77), 0.0, 0.4)
	_spray_label(o, "ROOM 4", Vector3(x0 + 0.2, 2.0, zc - 1.77), 0.0, 0.22, Color(0.1, 0.1, 0.1))
	# il salone: pochi segni di fuga, un cartello sul varco del corridoio
	_label(o, "TO STATION / DATA CENTER", Vector3(ex0 - 0.02, 2.75, zc), -PI / 2, 0.08, Color(0.12, 0.11, 0.1, 0.85))

## ufficio 5 (archivio del direttore): grande libreria a muro piena di fascicoli, scrivania con computer e carte, schedari a cassetti, appendiabiti con camice, segni di fuga in fretta
func _office5_furniture(pb: PB, cx: float, zc3: float, far: float, w: float, depth: float, par: Node3D = null) -> void:
	var zf := zc3 + far * (depth / 2.0 - 0.35)
	var inward := -far            # verso l'interno della stanza
	# libreria a muro: montanti, ripiani e fascicoli di colori diversi (cartelline, faldoni, raccoglitori)
	pb.box(Vector3(cx, 1.1, zf + far * 0.2), Vector3(w - 0.8, 2.2, 0.08), "wood")
	for sx in range(0, 6):
		pb.box(Vector3(cx - (w - 0.8) / 2 + sx * (w - 0.8) / 5.0, 1.1, zf), Vector3(0.05, 2.2, 0.5), "wood")
	var rng := RandomNumberGenerator.new()
	rng.seed = 55
	var cols := ["khaki", "olive", "blue", "red", "paper", "dark", "grey"]
	for sh in 6:
		pb.box(Vector3(cx, 0.15 + sh * 0.38, zf), Vector3(w - 0.8, 0.04, 0.5), "wood")
		if sh == 5:
			continue
		var xcur := cx - (w - 0.8) / 2 + 0.1
		while xcur < cx + (w - 0.8) / 2 - 0.15:
			var fw := rng.randf_range(0.05, 0.14)
			var fh := rng.randf_range(0.22, 0.33)
			if rng.randf() < 0.1:
				xcur += rng.randf_range(0.15, 0.4)       # buco: un faldone e' stato portato via
				continue
			var tilt := rng.randf_range(-0.25, 0.25) if rng.randf() < 0.12 else 0.0       # qualche fascicolo storto
			pb.box(Vector3(xcur + fw / 2, 0.17 + sh * 0.38 + fh / 2, zf + inward * 0.02), Vector3(fw, fh, 0.32), cols[rng.randi() % cols.size()], Vector3(0, 0, tilt))
			pb.box(Vector3(xcur + fw / 2, 0.17 + sh * 0.38 + fh * 0.6, zf + inward * 0.19), Vector3(fw * 0.8, 0.05, 0.01), "paper")      # etichetta sul dorso
			xcur += fw + 0.01
	# scrivania con computer d'epoca e carte, un fascicolo aperto
	_office_desk(pb, Vector3(cx - 1.0, 0, zc3 + far * 0.2), 0.0 if far < 0.0 else PI, par)
	pb.box(Vector3(cx - 0.55, 0.79, zc3 + far * 0.35), Vector3(0.34, 0.02, 0.26), "khaki", Vector3(0, 0.3, 0))
	pb.box(Vector3(cx - 0.55, 0.8, zc3 + far * 0.35), Vector3(0.3, 0.01, 0.22), "paper", Vector3(0, 0.38, 0))
	for k in 4:
		pb.box(Vector3(cx - 1.4 + k * 0.22, 0.79 + k * 0.004, zc3 + far * 0.55), Vector3(0.21, 0.006, 0.3), "paper", Vector3(0, 0.6 * k, 0))
	# schedari a cassetti lungo la parete di destra, due con i cassetti aperti
	for k in 4:
		_filing_cabinet(pb, Vector3(cx + w / 2 - 0.4, 0, zc3 + far * (1.1 - k * 0.6)), -PI / 2 if far < 0.0 else PI / 2, 1 if k == 1 else (2 if k == 3 else -1), par)
	# scaffale metallico aperto con faldoni, lungo la parete sinistra
	for sh in 4:
		pb.box(Vector3(cx - w / 2 + 0.3, 0.35 + sh * 0.5, zc3 - far * 0.9), Vector3(0.45, 0.03, 1.4), "grey")
		for k in 4:
			pb.box(Vector3(cx - w / 2 + 0.3, 0.55 + sh * 0.5, zc3 - far * (0.4 + k * 0.33)), Vector3(0.3, 0.3, 0.26), "khaki" if (k + sh) % 2 == 0 else "olive")
	for sy in [-0.65, 0.65]:
		pb.box(Vector3(cx - w / 2 + 0.07, 1.0, zc3 - far * 0.9 + sy), Vector3(0.04, 2.0, 0.04), "grey")
	# appendiabiti con camice storto
	var hx := cx + w / 2 - 0.4
	var hz := zc3 - far * 1.7
	pb.box(Vector3(hx, 0.9, hz), Vector3(0.05, 1.8, 0.05), "dark")
	pb.box(Vector3(hx, 1.78, hz), Vector3(0.5, 0.04, 0.04), "dark", Vector3(0, 0.3, 0))
	if par != null:
		var cm5 := _prop(par, "coat_hung_0", Vector3(hx - 0.02, -0.02, hz), 0.3)                # camice a modello proprio
		cm5.rotation.z = 0.05
	# fascicoli caduti a terra, cassetto della scrivania aperto
	for k in 6:
		pb.box(Vector3(cx - 0.5 + k * 0.35, 0.03, zc3 + inward * (0.8 + 0.1 * k)), Vector3(0.24, 0.05, 0.32), cols[k % cols.size()], Vector3(0, 0.5 * k, 0))
	pb.box(Vector3(cx - 0.4, 0.55, zc3 + far * 0.9), Vector3(0.5, 0.12, 0.4), "dark")

## dal fondo del corridoio uffici: salone dell'incrocio con due corridoi, a sinistra la stazione del treno per i laboratori, a destra il data center
func _branches(o: Node3D, rx: float, zc: float, wall_m: Material, floor_m: Material) -> void:
	var xb := rx + 4.0           # parete di fondo del salone (x)
	hall_c = Vector3(rx, 1.5, zc)
	# parete di fondo con due varchi (2,4 m) a zc-2,2 (sinistra, stazione) e zc+2,2 (destra, data center)
	var bw := MB.new(71)
	var segs := [[zc - 3.5, zc - 3.4], [zc - 1.0, zc + 1.0], [zc + 3.4, zc + 3.5]]
	for sg in segs:
		var zl: float = float(sg[1]) - float(sg[0])
		bw.box(Transform3D(Basis.IDENTITY, Vector3(xb + 0.1, 1.7, (float(sg[0]) + float(sg[1])) / 2.0)), Vector3(0.2, 3.4, zl))
		_lab_solid(o, Vector3(xb + 0.1, 1.7, (float(sg[0]) + float(sg[1])) / 2.0), Vector3(0.2, 3.4, zl))
	for zz in [zc - 2.2, zc + 2.2]:
		bw.box(Transform3D(Basis.IDENTITY, Vector3(xb + 0.1, 3.0, zz)), Vector3(0.2, 0.8, 2.4))
	o.add_child(MB.instance(bw.commit(wall_m), "FondoSalone"))
	for sg in segs:
		trim.face(o, Vector3(xb, 0, float(sg[0])), Vector3(xb, 0, float(sg[1])), Vector3.LEFT, 3.4, true, false)
	trim.face(o, Vector3(xb, 0, zc - 3.5), Vector3(xb, 0, zc + 3.5), Vector3.LEFT, 3.4, false)
	# corridoio a sinistra verso la stazione e a destra verso il data center
	_lab_shell(o, Vector3((xb + 52.0 + STA_SHIFT) / 2.0, 0, zc - 2.2), Vector3(52.0 + STA_SHIFT - xb, 3.4, 2.4), wall_m, floor_m, 72, 3)
	# corridoio del data center lungo: parete +z con una porta a meta' verso l'ufficio comunicazioni
	var mh_x := 52.0 + DC_SHIFT - 8.0
	var mh_z := zc + 2.55
	_lab_shell(o, Vector3((xb + 48.0 + DC_SHIFT) / 2.0, 0, zc + 2.2), Vector3(48.0 + DC_SHIFT - xb, 3.4, 2.4), wall_m, floor_m, 73, 3 | 8, Rect2(mh_x - 0.5, mh_z - 0.5, 1.0, 1.0))
	manhole = Manhole.new()
	manhole.name = "TombinoAperto"
	manhole.position = Vector3(mh_x, 0.0, mh_z)
	o.add_child(manhole)
	room_pts["manhole"] = [o, Vector3(mh_x - 3.5, 0.15, zc + 1.9)]
	room_pts["manhole3"] = [o, Vector3(mh_x - 0.9, 0.15, mh_z - 0.6)]
	room_pts["manhole2"] = [o, Vector3(mh_x - 2.6, 0.15, zc + 1.7)]
	_wall_with_doors(o, xb, 48.0 + DC_SHIFT, zc + 3.4, 1.0, 3.4, [COMMS_X], wall_m, 78)
	await _comms_office(o, zc, wall_m, floor_m)
	# cartelli del bivio (inglese): i due rami, ultimo treno, ordine di chiusura
	_spray_label(o, "STATION - LABORATORY LINE", Vector3(xb - 0.02, 2.93, zc - 2.2), -PI / 2, 0.12, Color(0.85, 0.8, 0.15), 1.95)      # sull'architrave, fra le due lesene (prima erano tagliate le ultime lettere)
	_spray_label(o, "DATA CENTER", Vector3(xb - 0.02, 2.9, zc + 2.2), -PI / 2, 0.14, Color(0.85, 0.8, 0.15))
	# manifesti EternityDB retro nel corridoio d'accesso al CED: parete nord lontano dalla porta delle comunicazioni (x 49) e dal tombino
	for pd2 in [["poster_eternitydb_02_retro", 44.0, zc + 3.28, PI, 1.2, 0.04], ["poster_eternitydb_03_retro80", 52.5, zc + 3.28, PI, 1.2, -0.05],
			["poster_eternitydb_02_retro", 56.2, zc + 3.28, PI, 1.1, 0.03], ["poster_eternitydb_03_retro80", 51.0, zc + 1.12, 0.0, 1.15, 0.05]]:
		_poster(o, pd2[0], Vector3(pd2[1], 1.7, pd2[2]), pd2[3], pd2[4], pd2[5], "frame", 0.82)
	_atrium_extras(o, rx, zc, xb)
	# prima c'era un pannello di carta bianca (box) davanti alla scritta che la copriva e la faceva sembrare un rettangolo bianco emissivo.
	# Ora la scritta e' una vernice consumata direttamente sul muro, rosso scuro opaco, senza emissione (size < 0.15) e senza pannello.
	_label(o, "CLOSURE ORDER:\nALL AREAS SEALED.\nJULY 1992.", Vector3(xb - 0.02, 1.1, zc), -PI / 2, 0.1, Color(0.4, 0.05, 0.04, 0.95))
	_key_door(o, xb, zc - 2.2, 0)
	_key_door(o, xb, zc + 2.2, 1)
	await _tick()
	await _build_station(o, xb, zc, wall_m, floor_m)
	await _tick()
	await _build_datacenter(o, xb, zc, wall_m, floor_m)

## carrello con materiale: kind 1 casse e scatole, kind 2 valige (stesso telaio del carrello dei bidoni)
func _cart_goods(parent: Node3D, at: Vector3, kind: int, yaw := 0.0) -> void:
	var holder := Node3D.new()
	holder.name = "CarrelloMateriale"
	holder.position = at
	holder.rotation.y = yaw
	parent.add_child(holder)
	_prop(holder, "cart_base_a", Vector3.ZERO, 0.0)      # carrello: modello proprio (tools/blender/cart_base.py)
	var c := PB.new()
	if kind == 1:
		var cr := [["wood", Vector3(-0.2, 0.34 + 0.2, -0.38), Vector3(0.4, 0.4, 0.5), 0.05], ["khaki", Vector3(0.22, 0.34 + 0.15, -0.35), Vector3(0.36, 0.3, 0.44), -0.08],
			["olive", Vector3(-0.2, 0.34 + 0.62, -0.36), Vector3(0.34, 0.24, 0.4), 0.2], ["wood", Vector3(0.0, 0.34 + 0.19, 0.28), Vector3(0.6, 0.38, 0.42), -0.04],
			["grey", Vector3(0.1, 0.34 + 0.55, 0.3), Vector3(0.36, 0.28, 0.3), 0.3], ["yellow", Vector3(-0.22, 0.34 + 0.51, 0.3), Vector3(0.2, 0.2, 0.22), 0.0]]
		for b in cr:
			var bp: Vector3 = b[1]
			var bs: Vector3 = b[2]
			c.rbox(bp, bs, 0.012, String(b[0]), Vector3(0, float(b[3]), 0))
			c.rbox(bp + Vector3(0, bs.y * 0.5 + 0.004, 0), Vector3(bs.x + 0.02, 0.012, 0.05), 0.003, "dark", Vector3(0, float(b[3]), 0))
		c.rbox(Vector3(0.0, 0.34 + 0.84, -0.1), Vector3(0.3, 0.2, 0.34), 0.012, "khaki", Vector3(0, 0.5, 0))
	else:
		var cols := ["red", "dark", "olive", "khaki", "blue", "wood"]
		var sy := 0.34
		var k := 0
		for tier in 2:
			for col in 2:
				for row in 2:
					var w := 0.52 - 0.04 * float((k + tier) % 3)
					var bp2 := Vector3(-0.2 + 0.4 * float(col), sy + 0.11, -0.38 + 0.74 * float(row))
					var bs2 := Vector3(0.32, 0.2, w)
					c.rbox(bp2, bs2, 0.02, String(cols[k % cols.size()]), Vector3(0, 0.12 * float(k % 3 - 1), 0))
					c.rbox(bp2 + Vector3(0, 0.0, bs2.z * 0.5 + 0.004), Vector3(0.05, 0.05, 0.01), 0.002, "steel")
					c.rbox(bp2 + Vector3(0, bs2.y * 0.5 + 0.02, 0), Vector3(0.1, 0.035, 0.03), 0.01, "dark")
					c.rbox(bp2 + Vector3(0, 0.0, -bs2.z * 0.5 - 0.003), Vector3(0.3, 0.012, 0.012), 0.002, "steel")
					k += 1
			sy += 0.24
		c.rbox(Vector3(0.0, 0.34 + 0.5, 0.0), Vector3(0.36, 0.12, 0.56), 0.02, "red", Vector3(0, 0.4, 0))
	holder.add_child(c.build("Carico"))
	_lab_solid(holder, Vector3(0, 0.6, 0), Vector3(0.95, 1.2, 1.55))

## tombino sul pavimento (r 0,8, dettagliato): telaio rialzato con bulloni, coperchio chiuso con nervature a raggiera, cerchi e rombi, due fori per il piede di porco, cerniera, ruggine; oppure aperto con il coperchio accanto e gas verde che sale
func _manhole(parent: Node3D, at: Vector3, open: bool) -> void:
	# modello proprio manhole.glb (tools/blender/manhole.py): telaio con foro vero, pozzo di mattoni, coperchio in ghisa spesso (niente piu' primitive)
	var mh := Manhole.new()
	mh.name = "Tombino"
	mh.decor = false
	mh.closed = not open
	mh.position = at
	parent.add_child(mh)
	if open:
		var ag := CPUParticles3D.new()
		ag.name = "GasTombino"
		ag.amount = 14
		ag.lifetime = 4.0
		ag.preprocess = 4.0
		ag.position = at + Vector3(0, 0.1, 0)
		ag.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		ag.emission_sphere_radius = 0.25
		ag.direction = Vector3(0, 1, 0)
		ag.spread = 25.0
		ag.initial_velocity_min = 0.25
		ag.initial_velocity_max = 0.5
		ag.gravity = Vector3(0, 0.02, 0)
		ag.scale_amount_min = 0.6
		ag.scale_amount_max = 1.0
		var agc := Curve.new()
		agc.add_point(Vector2(0, 0.5))
		agc.add_point(Vector2(1, 2.2))
		ag.scale_amount_curve = agc
		var agr := Gradient.new()
		agr.offsets = PackedFloat32Array([0.0, 0.2, 0.7, 1.0])
		agr.colors = PackedColorArray([Color(0.4, 1.0, 0.3, 0.0), Color(0.4, 1.0, 0.3, 0.45), Color(0.3, 0.9, 0.25, 0.3), Color(0.3, 0.8, 0.2, 0.0)])
		ag.color_ramp = agr
		var aq := QuadMesh.new()
		aq.size = Vector2(1.0, 1.0)
		ag.mesh = aq
		var am := StandardMaterial3D.new()
		am.albedo_texture = ExplosiveBarrel._puff_tex()
		am.vertex_color_use_as_albedo = true
		am.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		am.billboard_keep_scale = true
		am.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		am.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		am.cull_mode = BaseMaterial3D.CULL_DISABLED
		ag.material_override = am
		parent.add_child(ag)
		var gl := OmniLight3D.new()
		gl.light_color = Color(0.3, 1.0, 0.3)
		gl.light_energy = 0.8
		gl.omni_range = 3.5
		gl.shadow_enabled = false
		gl.position = at + Vector3(0, 0.5, 0)
		parent.add_child(gl)

## atrio davanti al bivio: neon, tre tombini (uno aperto con gas verde), carrelli con barili, casse e valige, avviso dell'ultimo treno di carta
func _atrium_extras(o: Node3D, rx: float, zc: float, xb: float) -> void:
	for nz in [-1.9, 1.9]:
		for nx in [-1.6, 1.4]:
			_room_neon(o, Vector3(rx + nx, 3.3, zc + nz), true, 1.2, 1.4)
	_manhole(o, Vector3(rx - 1.4, 0, zc + 2.2), false)
	room_pts["tombinochiuso"] = [o, Vector3(rx - 1.4, 0.15, zc + 1.0)]
	_manhole(o, Vector3(rx + 1.6, 0, zc - 2.4), false)
	await _yield("_atrium_extras+:2879")
	_manhole(o, Vector3(rx - 0.2, 0, zc + 0.8), true)
	_cart(o, Vector3(rx - 2.9, 0, zc - 2.6))
	_cart_goods(o, Vector3(rx - 2.9, 0, zc + 2.7), 2, 0.1)
	_cart_goods(o, Vector3(rx + 0.6, 0, zc - 2.7), 1, -0.15)
	# avviso di carta appeso a un angolo, staccato e obliquo, con la scritta grande
	var tilt := 0.32
	var pp := PB.new()
	await _yield("_atrium_extras+:2886")
	var pc := Vector3(xb - 0.1, 1.95, zc)
	pp.box(pc, Vector3(0.012, 0.8, 0.7), "paper", Vector3(tilt, 0, 0))
	pp.box(pc + Vector3(0.002, 0.36 * cos(tilt), 0.3), Vector3(0.016, 0.07, 0.07), "khaki", Vector3(tilt + 0.5, 0, 0))
	o.add_child(pp.build("AvvisoUltimoTreno"))
	var lines := [["LAST TRAIN", 0.25, 0.14, Color(0.55, 0.04, 0.03, 0.95)], ["23:40", 0.0, 0.2, Color(0.08, 0.08, 0.08, 0.95)], ["NO FURTHER DEPARTURES", -0.24, 0.05, Color(0.1, 0.1, 0.1, 0.9)]]
	for ln in lines:
		var dy: float = ln[1]
		var d := _label(o, String(ln[0]), Vector3(xb - 0.05, pc.y + dy * cos(tilt), pc.z + dy * sin(tilt)), -PI / 2, float(ln[2]), ln[3], false, 0.62)      # dentro il foglio largo 0,7 m
		if d != null:
			d.basis = Basis(Vector3.RIGHT, tilt) * d.basis

## ---- ragni da combattimento: terrari, monitor, poster e nota di ricerca (grafica propria, generata da codice)
static func _img_line(img: Image, a: Vector2, b: Vector2, col: Color, w := 1) -> void:
	var n := int(a.distance_to(b)) + 1
	for k in n + 1:
		var q := a.lerp(b, float(k) / float(n))
		for dx in w:
			for dy in w:
				var px := int(q.x) + dx
				var py := int(q.y) + dy
				if px >= 0 and px < img.get_width() and py >= 0 and py < img.get_height():
					img.set_pixel(px, py, col)

static func _img_disc(img: Image, c: Vector2, rx: float, ry: float, col: Color) -> void:
	for y in range(int(c.y - ry), int(c.y + ry) + 1):
		for x in range(int(c.x - rx), int(c.x + rx) + 1):
			if x >= 0 and x < img.get_width() and y >= 0 and y < img.get_height():
				var nx := (float(x) - c.x) / rx
				var ny := (float(y) - c.y) / ry
				if nx * nx + ny * ny <= 1.0:
					img.set_pixel(x, y, col)

## ragno visto dall'alto: cefalotorace, addome, 8 zampe a due segmenti, cheliceri. scale 1.0 = occupa circa 110 px
static func _img_spider(img: Image, c: Vector2, sc: float, col: Color, lw := 2) -> void:
	for side in [-1.0, 1.0]:
		for k in 4:
			var ang := (-0.55 + 0.37 * float(k)) * 1.0
			var joint := c + Vector2(float(side) * 34.0 * sc, (-30.0 + 20.0 * float(k)) * sc + 0.0)
			var tip := joint + Vector2(float(side) * 26.0 * sc, (-16.0 + 12.0 * float(k)) * sc + ang * 20.0 * sc)
			_img_line(img, c + Vector2(float(side) * 10.0 * sc, (-8.0 + 7.0 * float(k)) * sc), joint, col, lw)
			_img_line(img, joint, tip, col, lw)
	_img_disc(img, c + Vector2(0, -16.0 * sc), 12.0 * sc, 11.0 * sc, col)
	_img_disc(img, c + Vector2(0, 8.0 * sc), 17.0 * sc, 22.0 * sc, col)
	_img_line(img, c + Vector2(-5.0 * sc, -28.0 * sc), c + Vector2(-3.0 * sc, -36.0 * sc), col, lw)
	_img_line(img, c + Vector2(5.0 * sc, -28.0 * sc), c + Vector2(3.0 * sc, -36.0 * sc), col, lw)

static var _spider_poster_tex: ImageTexture
static var _spider_screen_tex: Array = []

static func _poster_curve(img: Image, pts: Array, col: Color, w := 2) -> void:
	for q in range(pts.size() - 1):
		_img_line(img, pts[q], pts[q + 1], col, w)

## lamina didattica 768x538: vista frontale (sinistra) e laterale (destra) del ragno da combattimento, linee di richiamo rosse (esterno) e blu (interno), barra di scala
static func _spider_poster() -> ImageTexture:
	if _spider_poster_tex != null:
		return _spider_poster_tex
	var iw := 768
	var ih := 538
	var img := Image.create(iw, ih, false, Image.FORMAT_RGB8)
	img.fill(Color(0.84, 0.8, 0.66))
	var ink := Color(0.16, 0.1, 0.07)
	var red := Color(0.55, 0.08, 0.06)
	var blue := Color(0.1, 0.25, 0.5)
	for t in 3:
		_img_line(img, Vector2(8, 8 + t), Vector2(iw - 8, 8 + t), ink, 1)
		_img_line(img, Vector2(8, ih - 10 - t), Vector2(iw - 8, ih - 10 - t), ink, 1)
		_img_line(img, Vector2(8 + t, 8), Vector2(8 + t, ih - 10), ink, 1)
		_img_line(img, Vector2(iw - 8 - t, 8), Vector2(iw - 8 - t, ih - 10), ink, 1)
	_img_line(img, Vector2(384, 50), Vector2(384, 470), ink, 1)
	# --- vista frontale
	var fc := Vector2(190, 300)
	for side in [-1.0, 1.0]:
		for k in 4:
			var sx := float(side)
			var kn := Vector2(fc.x + sx * (60.0 + 14.0 * float(k)), fc.y - 55.0 - 6.0 * float(k))
			var tp2 := Vector2(fc.x + sx * (118.0 + 24.0 * float(k)), 395.0 - 3.0 * float(k))
			_poster_curve(img, [fc + Vector2(sx * 22.0, -8.0 + 5.0 * float(k)), kn, tp2], ink, 3)
	_img_disc(img, fc + Vector2(0, -52), 32, 36, ink)           # addome dietro
	_img_disc(img, fc, 40, 34, ink)                              # cefalotorace
	for e in [[-14.0, -14.0, 5.0], [14.0, -14.0, 5.0], [-26.0, -6.0, 3.0], [26.0, -6.0, 3.0], [-8.0, -22.0, 3.0], [8.0, -22.0, 3.0], [-20.0, -20.0, 2.0], [20.0, -20.0, 2.0]]:
		_img_disc(img, fc + Vector2(float(e[0]), float(e[1])), float(e[2]), float(e[2]), Color(0.9, 0.85, 0.6))
	for side in [-1.0, 1.0]:
		var sx2 := float(side)
		_poster_curve(img, [fc + Vector2(sx2 * 12.0, 26.0), fc + Vector2(sx2 * 14.0, 52.0), fc + Vector2(sx2 * 8.0, 66.0)], ink, 6)     # cheliceri
		_img_line(img, fc + Vector2(sx2 * 8.0, 66.0), fc + Vector2(sx2 * 5.0, 76.0), red, 2)                                              # zanna
		_poster_curve(img, [fc + Vector2(sx2 * 30.0, 22.0), fc + Vector2(sx2 * 44.0, 36.0), fc + Vector2(sx2 * 40.0, 52.0)], ink, 3)    # pedipalpi
	_img_line(img, Vector2(40, 396), Vector2(340, 396), ink, 1)
	# --- vista laterale
	var sc2 := Vector2(570, 300)
	for k in 4:
		var kx := float(k)
		var hip := sc2 + Vector2(-20.0 + 14.0 * kx, 14.0)
		var kn2 := hip + Vector2(-30.0 + 34.0 * kx, -52.0 - 4.0 * kx)
		var ft := Vector2(kn2.x - 18.0 + 12.0 * kx, 396.0)
		_poster_curve(img, [hip, kn2, ft], ink, 3)
	_img_disc(img, sc2 + Vector2(-62, -22), 64, 46, ink)         # addome
	_img_disc(img, sc2 + Vector2(36, -6), 42, 30, ink)           # cefalotorace
	_img_disc(img, sc2 + Vector2(58, -16), 5, 5, Color(0.9, 0.85, 0.6))
	_poster_curve(img, [sc2 + Vector2(66, 8), sc2 + Vector2(78, 30), sc2 + Vector2(72, 44)], ink, 6)
	_img_line(img, sc2 + Vector2(72, 44), sc2 + Vector2(68, 54), red, 2)
	_poster_curve(img, [sc2 + Vector2(56, 8), sc2 + Vector2(66, 26), sc2 + Vector2(60, 36)], ink, 3)
	# unita' di controllo a onde sul dorso: scatola con antenna
	for t in 2:
		_img_line(img, sc2 + Vector2(-82, -76 + t * 14), sc2 + Vector2(-42, -76 + t * 14), Color(0.9, 0.85, 0.6), 1)
	_img_line(img, sc2 + Vector2(-82, -76), sc2 + Vector2(-82, -62), Color(0.9, 0.85, 0.6), 1)
	_img_line(img, sc2 + Vector2(-42, -76), sc2 + Vector2(-42, -62), Color(0.9, 0.85, 0.6), 1)
	_img_line(img, sc2 + Vector2(-62, -76), sc2 + Vector2(-62, -96), Color(0.9, 0.85, 0.6), 2)
	_img_disc(img, sc2 + Vector2(-62, -98), 3, 3, red)
	# ghiandola del veleno nell'addome (tratteggio blu), spinnerette sul retro
	_img_disc(img, sc2 + Vector2(-34, -16), 20, 14, blue)
	_img_disc(img, sc2 + Vector2(-34, -16), 16, 10, Color(0.6, 0.7, 0.85))
	_img_line(img, sc2 + Vector2(-20, -10), sc2 + Vector2(40, 0), blue, 2)       # dotto del veleno
	_img_disc(img, sc2 + Vector2(-122, -8), 6, 8, ink)
	_img_line(img, Vector2(400, 396), Vector2(740, 396), ink, 1)
	# barra di scala 10 cm
	_img_line(img, Vector2(460, 440), Vector2(620, 440), ink, 3)
	for tk in 5:
		_img_line(img, Vector2(460 + tk * 40, 432), Vector2(460 + tk * 40, 448), ink, 2)
	# linee di richiamo: (da, a, colore)
	var leads := [
		[Vector2(190, 120), fc + Vector2(0, -16), red],              # occhi
		[Vector2(190, 62), fc + Vector2(0, -78), blue],              # unita' di controllo sul dorso
		[Vector2(70, 190), fc + Vector2(-44, 44), red],              # pedipalpi
		[Vector2(190, 455), fc + Vector2(14, 74), red],              # cheliceri
		[Vector2(330, 205), Vector2(fc.x + 118.0, 245), red],        # zampe
		[Vector2(520, 100), sc2 + Vector2(-62, -98), blue],          # antenna / unita' di controllo
		[Vector2(430, 215), sc2 + Vector2(-122, -8), red],           # filiere
		[Vector2(470, 395), sc2 + Vector2(-34, -16), blue],          # ghiandola
		[Vector2(690, 120), sc2 + Vector2(40, -20), red],            # cefalotorace
		[Vector2(710, 330), sc2 + Vector2(72, 50), red],             # zanne
		[Vector2(725, 220), sc2 + Vector2(54, -52), red]]            # zampa
	for ld in leads:
		_img_line(img, ld[0], ld[1], ld[2], 1)
		_img_disc(img, ld[1], 3, 3, ld[2])
	_spider_poster_tex = ImageTexture.create_from_image(img)
	return _spider_poster_tex

static func _spider_screen(k: int) -> ImageTexture:
	while _spider_screen_tex.size() <= k:
		var iw := 128
		var ih := 96
		var img := Image.create(iw, ih, false, Image.FORMAT_RGB8)
		img.fill(Color(0.02, 0.1, 0.05))
		for y in range(0, ih, 3):
			_img_line(img, Vector2(0, y), Vector2(iw, y), Color(0.03, 0.14, 0.07), 1)
		var gc := Color(0.35, 1.0, 0.5)
		var variant := _spider_screen_tex.size()
		if variant == 0:
			_img_spider(img, Vector2(64, 50), 0.8, gc, 1)
		elif variant == 1:
			for q in 14:
				_img_spider(img, Vector2(20.0 + float((q * 37) % 90), 14.0 + float((q * 23) % 70)), 0.22, gc, 1)
		else:
			_img_spider(img, Vector2(44, 52), 0.5, gc, 1)
			_img_spider(img, Vector2(88, 40), 0.35, gc, 1)
			_img_line(img, Vector2(4, 90), Vector2(124, 90), gc, 1)
			for q in 8:
				_img_line(img, Vector2(8 + q * 15, 90), Vector2(8 + q * 15, 86 - (q * 5) % 14), gc, 1)
		_spider_screen_tex.append(ImageTexture.create_from_image(img))
	return _spider_screen_tex[k]

## ragnetto da terrario: corpo, addome e 8 zampe in una sola mesh (un solo materiale)
func _tiny_spider() -> Node3D:
	var sp := Node3D.new()
	if ResourceLoader.exists("res://assets/models/creatures/spider_tiny.glb"):
		sp.add_child((load("res://assets/models/creatures/spider_tiny.glb") as PackedScene).instantiate())      # modello proprio (tools/blender/spider_tiny.py): corpo, occhi e 8 zampe articolate
		return sp
	var b := PB.new()
	b.rbox(Vector3(0, 0.014, 0), Vector3(0.022, 0.014, 0.026), 0.004, "dark")
	b.rbox(Vector3(0, 0.017, 0.028), Vector3(0.03, 0.02, 0.036), 0.006, "dark")
	for side in [-1.0, 1.0]:
		for k in 4:
			var zz := -0.012 + 0.009 * float(k)
			b.box(Vector3(float(side) * 0.03, 0.02, zz), Vector3(0.04, 0.004, 0.004), "dark", Vector3(0, float(side) * (0.5 - 0.3 * float(k)), 0.5 * float(side)))
			b.box(Vector3(float(side) * 0.058, 0.008, zz + 0.006 * float(side) * 0.0), Vector3(0.004, 0.022, 0.004), "dark", Vector3(0.0, 0.0, 0.4 * float(side)))
	sp.add_child(b.build("Ragnetto"))
	return sp

## cavo spesso: tubo a 8 lati lungo una spezzata, in un'unica mesh
func _cable_mesh(pts: Array[Vector3], r: float) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 8
	var rings: Array = []
	for i in pts.size():
		var tdir: Vector3 = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var up := Vector3.UP if absf(tdir.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
		var u := tdir.cross(up).normalized()
		var v := tdir.cross(u).normalized()
		var ring: Array = []
		for k in sides:
			var a := TAU * float(k) / float(sides)
			ring.append(pts[i] + (u * cos(a) + v * sin(a)) * r)
		rings.append(ring)
	for i in pts.size() - 1:
		for k in sides:
			var k2 := (k + 1) % sides
			var a0: Vector3 = rings[i][k]
			var a1: Vector3 = rings[i][k2]
			var b0: Vector3 = rings[i + 1][k]
			var b1: Vector3 = rings[i + 1][k2]
			st.add_vertex(a0)
			st.add_vertex(b0)
			st.add_vertex(a1)
			st.add_vertex(a1)
			st.add_vertex(b0)
			st.add_vertex(b1)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	return mi

## bollicine che salgono di continuo da un punto del fondo del terrario
func _bubbles(parent: Node3D, at: Vector3, spread: float, height: float, size := 1.0) -> void:
	var bp := CPUParticles3D.new()
	bp.name = "Bollicine"
	bp.amount = 9
	bp.lifetime = 2.6
	bp.preprocess = 2.6
	bp.position = at
	bp.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	bp.emission_box_extents = Vector3(spread, 0.0, spread)
	bp.direction = Vector3(0, 1, 0)
	bp.spread = 6.0
	bp.initial_velocity_min = height / 2.6 * 0.9
	bp.initial_velocity_max = height / 2.6 * 1.1
	bp.gravity = Vector3.ZERO
	bp.scale_amount_min = 0.014 * size
	bp.scale_amount_max = 0.03 * size
	var bq := QuadMesh.new()
	bq.size = Vector2(1.0, 1.0)
	bp.mesh = bq
	var bm := StandardMaterial3D.new()
	bm.albedo_texture = ExplosiveBarrel._puff_tex()
	bm.albedo_color = Color(0.85, 1.0, 0.9, 0.75)
	bm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	bm.billboard_keep_scale = true
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bp.material_override = bm
	parent.add_child(bp)

## filo di gas verde che esce dal coperchio
func _gas_wisp(parent: Node3D, at: Vector3) -> CPUParticles3D:
	var ag := CPUParticles3D.new()
	ag.name = "GasTerrario"
	ag.amount = 8
	ag.lifetime = 3.5
	ag.preprocess = 3.5
	ag.position = at
	ag.direction = Vector3(0.1, 1, 0.05)
	ag.spread = 18.0
	ag.initial_velocity_min = 0.1
	ag.initial_velocity_max = 0.22
	ag.gravity = Vector3(0, 0.01, 0)
	ag.scale_amount_min = 0.25
	ag.scale_amount_max = 0.4
	var agc := Curve.new()
	agc.add_point(Vector2(0, 0.5))
	agc.add_point(Vector2(1, 2.0))
	ag.scale_amount_curve = agc
	var agr := Gradient.new()
	agr.offsets = PackedFloat32Array([0.0, 0.2, 0.7, 1.0])
	agr.colors = PackedColorArray([Color(0.4, 1.0, 0.3, 0.0), Color(0.4, 1.0, 0.3, 0.4), Color(0.3, 0.9, 0.25, 0.25), Color(0.3, 0.8, 0.2, 0.0)])
	ag.color_ramp = agr
	var aq := QuadMesh.new()
	aq.size = Vector2(1.0, 1.0)
	ag.mesh = aq
	var am := StandardMaterial3D.new()
	am.albedo_texture = ExplosiveBarrel._puff_tex()
	am.vertex_color_use_as_albedo = true
	am.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	am.billboard_keep_scale = true
	am.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	am.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	am.cull_mode = BaseMaterial3D.CULL_DISABLED
	ag.material_override = am
	parent.add_child(ag)
	return ag

## tre terrari sul banco destro con ragnetti che camminano, monitor e poster sulle pareti, nota di ricerca interagibile
func _lab_spiders(s2: Node3D, zc0: float, lw: float, lh: float) -> void:
	var back_z := zc0 - 4.5
	# tre terrari sul banco SINISTRO (x -2.6): due pieni di liquido verde con bollicine continue (uno con un filo di gas dal coperchio), uno rotto e mezzo svuotato
	var tp := PB.new()
	var gb := MB.new(95)
	var tx := -2.6
	for tk in 3:
		var tz := zc0 + 0.8 + float(tk) * 0.8
		var broken := false
		_prop(s2, "terrarium", Vector3(tx, 0.93, tz), 0.0)      # vassoio, sabbia, montanti, coperchio, rocce: modello proprio (tools/blender/terrarium.py)
		_lab_solid(s2, Vector3(tx, 1.2, tz), Vector3(0.64, 0.5, 0.74))
		if broken:
			# terrario rotto: niente liquido, vetri sparsi sul banco
			for sk in 5:
				tp.box(Vector3(tx + 0.28 + 0.11 * float(sk), 0.94, tz + 0.3 - 0.13 * float(sk % 3)), Vector3(0.08, 0.004, 0.05), "glass", Vector3(0.0, 0.7 * float(sk), 0.0))
		# vetri: pannelli sottili, nel terrario rotto il fronte e' sfondato (resta solo una striscia in basso) e c'e' una crepa
		gb.box(Transform3D(Basis.IDENTITY, Vector3(tx, 1.17, tz - 0.35)), Vector3(0.58, 0.42, 0.006))
		gb.box(Transform3D(Basis.IDENTITY, Vector3(tx - 0.3, 1.17, tz)), Vector3(0.006, 0.42, 0.68))
		gb.box(Transform3D(Basis.IDENTITY, Vector3(tx, 1.17, tz + 0.35)), Vector3(0.58, 0.42, 0.006)) if not broken else gb.box(Transform3D(Basis.IDENTITY, Vector3(tx, 1.02, tz + 0.35)), Vector3(0.58, 0.1, 0.006))
		gb.box(Transform3D(Basis.IDENTITY, Vector3(tx + 0.3, 1.17, tz)), Vector3(0.006, 0.42, 0.68)) if not broken else gb.box(Transform3D(Basis.IDENTITY, Vector3(tx + 0.3, 1.0, tz - 0.18)), Vector3(0.006, 0.3, 0.3))
		if not broken:
			tp.box(Vector3(tx, 1.15, tz), Vector3(0.52, 0.005, 0.005), "paper")
		var n_sp := 3
		for sk in n_sp:
			var sp := _tiny_spider()
			var pts: Array[Vector3] = []
			for q in 4:
				pts.append(Vector3(sin(float(tk * 7 + sk * 5 + q * 3)) * 0.2, 0.0, cos(float(tk * 5 + sk * 11 + q * 2)) * 0.26))
			sp.position = Vector3(tx, 0.985, tz) + pts[0]
			s2.add_child(sp)
			lab_spider_nodes.append(sp)
			sp.add_to_group("life_forms")
			var tw := sp.create_tween().set_loops()
			var cur := pts[0]
			for q in 4:
				var nxt: Vector3 = pts[(q + 1) % 4]
				var dd := nxt - cur
				tw.tween_property(sp, "rotation:y", atan2(-dd.x, -dd.z), 0.35)
				tw.tween_property(sp, "position", Vector3(tx, 0.985, tz) + nxt, 2.0 + 0.8 * float(sk) + 0.3 * float(q)).set_trans(Tween.TRANS_SINE)
				tw.tween_interval(0.4 + 0.3 * float((tk + q) % 3))
				cur = nxt
	await _yield("_lab_spiders:3202")
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(0.6, 0.8, 0.85, 0.16)
	gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gmat.roughness = 0.05
	gmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	s2.add_child(tp.build("Terrari"))
	s2.add_child(MB.instance(gb.commit(gmat), "VetriTerrari"))
	# poster del ragno con le sue parti sulla parete sinistra
	var pq := MeshInstance3D.new()
	var pqm := QuadMesh.new()
	pqm.size = Vector2(1.6, 1.12)
	pq.mesh = pqm
	var pm := StandardMaterial3D.new()
	pm.albedo_texture = _spider_poster()
	pm.roughness = 0.9
	pq.material_override = pm
	pq.position = Vector3(-lw / 2.0 + 0.06, 1.75, zc0 - 0.4)
	pq.rotation.y = PI / 2.0
	pq.name = "PosterRagno"
	s2.add_child(pq)
	await _yield("_lab_spiders:3222")
	_label(s2, "COMBAT ARACHNID TYPE I - ANATOMICAL PLATE 3", Vector3(-lw / 2.0 + 0.04, 2.4, zc0 - 0.4), PI / 2.0, 0.06, Color(0.16, 0.1, 0.07, 0.95))
	# etichette: [testo, px, py, colore]; px,py in pixel del poster 768x538
	var spots := [["FIG. 1 - FRONT VIEW", 190, 30, 0], ["FIG. 2 - LATERAL VIEW", 570, 30, 0],
		["EYES x8", 190, 108, 1], ["WAVE CONTROL UNIT", 190, 50, 2], ["PALPS (SENSORS)", 78, 178, 1], ["MANDIBLES", 190, 470, 1], ["LEGS x8", 335, 192, 1],
		["RADIO ANTENNA", 520, 86, 2], ["SPINNERETS", 430, 202, 1], ["VENOM GLAND", 470, 410, 2], ["CEPHALOTHORAX", 690, 106, 1], ["FANGS", 712, 346, 1], ["LEG SEGMENTS", 725, 206, 1],
		["SCALE BAR = 10 CM", 540, 470, 0], ["RED = EXTERNAL  BLUE = INTERNAL", 190, 505, 0]]
	var pcol := [Color(0.16, 0.1, 0.07, 0.95), Color(0.45, 0.06, 0.05, 0.95), Color(0.08, 0.2, 0.45, 0.95)]
	for sp2 in spots:
		var pu := (float(sp2[1]) / 768.0 - 0.5) * 1.6
		var pv := (0.5 - float(sp2[2]) / 538.0) * 1.12
		_label(s2, String(sp2[0]), Vector3(-lw / 2.0 + 0.04, 1.75 + pv, zc0 - 0.4 - pu), PI / 2.0, 0.032, pcol[int(sp2[3])])
	# tre monitor a parete sul fondo, con i ragni a video
	var mp_root := Node3D.new()
	mp_root.name = "MonitorRagni"
	s2.add_child(mp_root)
	for mk in 3:
		var mx := 2.0 + float(mk) * 1.2
		_prop(mp_root, "wall_monitor_spider", Vector3(mx, 2.0, back_z + 0.12), 0.0)
	for mk in 3:
		var mx2 := 2.0 + float(mk) * 1.2
		var sq := MeshInstance3D.new()
		var sqm := QuadMesh.new()
		sqm.size = Vector2(0.84, 0.62)
		sq.mesh = sqm
		var sm := StandardMaterial3D.new()
		sm.albedo_texture = _spider_screen(mk)
		sm.emission_enabled = true
		sm.emission_texture = _spider_screen(mk)
		sm.emission_energy_multiplier = 1.2
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sq.material_override = sm
		sq.position = Vector3(mx2, 2.02, back_z + 0.235)
		sq.name = "SchermoRagno%d" % mk
		s2.add_child(sq)
	await _yield("_lab_spiders:3256")
	_label(s2, "SPECIMEN LOG - LIVE FEED", Vector3(3.2, 2.5, back_z + 0.03), 0.0, 0.06, Color(0.35, 0.9, 0.45, 0.9))
	# nota di ricerca (tre pagine, si legge premendo piu volte)
	var note := PB.new()
	note.box(Vector3(0, 0.0, 0), Vector3(0.3, 0.012, 0.4), "paper", Vector3(0, 0.3, 0))
	note.box(Vector3(0.04, 0.012, 0.02), Vector3(0.28, 0.01, 0.36), "khaki", Vector3(0, -0.2, 0))
	var nholder := Node3D.new()
	nholder.position = Vector3(2.6, 0.915, zc0 + 2.5)
	nholder.add_child(note.build("NotaRicerca"))
	s2.add_child(nholder)
	var ni := Interactable.new()
	ni.prompt = "LBL_SPIDER_NOTE"
	ni.reach = 2.2
	ni.position = Vector3(2.4, 1.1, zc0 + 2.5)
	var nstate := [0]
	ni.callback = func() -> void:
		var keys := ["MSG_SPIDER_1", "MSG_SPIDER_2", "MSG_SPIDER_3"]
		var i: int = nstate[0]
		GameState.say(keys[i % 3])
		nstate[0] = i + 1
		if i >= 2:
			lab_spider_read = true
	await _yield("_lab_spiders:3277")
	s2.add_child(ni)

var lab_spider_read := false
var lab_spider_nodes: Array = []

## ufficio comunicazioni lungo il corridoio del data center (x 44..54, z da zc+3.5 a zc+9.5): porta scorrevole, radio, quadro, scrivanie, robot di servizio fermo
func _comms_office(o: Node3D, zc: float, wall_m: Material, floor_m: Material) -> void:
	var cx0 := 44.0
	var cx1 := 54.0
	var cz0 := zc + 3.5
	var cz1 := zc + 9.5
	room_pts["control"] = [o, Vector3((cx0 + cx1) / 2.0 - 1.0, 0.15, (cz0 + cz1) / 2.0)]
	room_pts["commsdoor"] = [o, Vector3(COMMS_X, 0.15, zc + 1.8)]
	await _yield("_comms_office+:3301")
	_lab_shell(o, Vector3((cx0 + cx1) / 2.0, 0, (cz0 + cz1) / 2.0), Vector3(cx1 - cx0, 3.4, cz1 - cz0), wall_m, floor_m, 79, 4)
	# porta scorrevole nel varco della parete del corridoio
	var d := Node3D.new()
	d.name = "PortaComunicazioni"
	d.position = Vector3(COMMS_X, 0.0, zc + 3.5)
	o.add_child(d)
	var lp := PB.new()
	await _yield("_comms_office+:3308")
	lp.rbox(Vector3(0, 1.2, 0), Vector3(1.4, 2.4, 0.08), 0.01, "grey")
	lp.rbox(Vector3(0, 1.5, -0.05), Vector3(0.5, 0.35, 0.02), 0.003, "paper")
	lp.rbox(Vector3(-0.5, 1.1, -0.05), Vector3(0.05, 0.3, 0.04), 0.004, "steel")
	comms_leaf = lp.build("PortaComm")
	d.add_child(comms_leaf)
	DoorSolid.solid(comms_leaf, Vector3(1.4, 2.4, 0.08), Vector3(0, 1.2, 0), "Porta COMMUNICATIONS", "scorrevole", func(): comms_block.process_mode = Node.PROCESS_MODE_DISABLED; comms_leaf.position.x = 1.5, "chiusa", func(): comms_block.process_mode = Node.PROCESS_MODE_INHERIT; comms_leaf.position.x = 0.0)
	var blk := StaticBody3D.new()
	await _yield("_comms_office:3303")
	var bcs := CollisionShape3D.new()
	var bsh := BoxShape3D.new()
	bsh.size = Vector3(1.5, 2.6, 0.3)
	bcs.shape = bsh
	blk.add_child(bcs)
	blk.position = Vector3(0, 1.3, 0)
	await _yield("_comms_office+:3321")
	d.add_child(blk)
	comms_block = blk
	# Targhe vere al posto delle scritte sul muro, poco leggibili (tools/blender/cq_set.py, testi in CREDITS.txt)
	# sulla parete della porta: quella di fondo e' coperta dai tre monitor
	_prop(o, "cq_plaque_wells", Vector3(cx0 + 2.2, 2.2, cz0 + 0.1), 0.0)      # cz0 e' l'asse della parete del corridoio: faccia interna a +0,1
	_prop(o, "cq_plaque_rur", Vector3(cx0 + 7.4, 1.7, cz0 + 0.1), 0.0)
	_label_q(d, "COMMUNICATIONS", Vector3(0, 2.2, -0.045), PI, 0.1, Color(0.93, 0.9, 0.78, 0.92), 1.3)
	_label_q(d, "RADIO ROOM - STAFF ONLY", Vector3(0, 2.05, -0.045), PI, 0.06, Color(0.6, 0.05, 0.04, 0.95), 1.3)
	await _yield("_comms_office+:3328")
	for side in [-1.0, 1.0]:
		var it := Interactable.new()
		it.prompt = "LBL_SIDE_DOOR"
		it.reach = 2.3
		it.position = Vector3(side * 0.9, 1.2, -0.2 * side * 0.0)
		it.callback = func(): open_comms_door()
		d.add_child(it)
	# arredo
	await _yield("_comms_office:3324")
	var pb := PB.new()
	# quadro radio sulla parete di fondo con manopole e led
	await _control_room_furnish(o, pb, cx0, cx1, cz0, cz1)
	_vent_seal4(o, Vector3(cx0 + 2.2, 0.6, cz1 - 0.11), PI)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2212
	await _yield("_comms_office+:3343")
	for k in 8:
		pb.box(Vector3(rng.randf_range(cx0 + 1.0, cx1 - 1.0), 0.012, rng.randf_range(cz0 + 0.6, cz1 - 1.2)), Vector3(0.21, 0.006, 0.3), "paper", Vector3(0, rng.randf() * TAU, 0))
	pb.box(Vector3(cx0 + 3.6, 0.12, cz0 + 3.0), Vector3(0.45, 0.06, 0.45), "dark", Vector3(1.2, 0.5, 0.4))
	# robot di servizio spento: modello Blender (props.py PROP=robot); senza GLB ripiega su scatole
	var rx := cx1 - 2.9
	var rz := cz1 - 1.5
	if ResourceLoader.exists("res://scripts/world/lenin_drone.gd"):      # LENIN DRONE SERIES 01042 (pista E: modello proprio, stencil nel modello, luci spente finche non si attiva)
		var rb := LeninDrone.new()
		rb.name = "RobotServizio04"
		rb.position = Vector3(rx, 0.0, rz)
		rb.rotation.y = PI + 0.25
		rb.scale = Vector3.ONE * 1.3
		o.add_child(rb)
		comms_robot = rb
		room_pts["lenin"] = [o, Vector3(rx - 0.3, 0.15, rz - 2.6)]      # prova: 4 viste dal punto davanti al robot (--roomshots --roomsel=lenin)
	else:
		pb.box(Vector3(rx, 0.55, rz), Vector3(0.7, 0.5, 0.55), "olive")
		pb.box(Vector3(rx, 1.0, rz), Vector3(0.5, 0.45, 0.4), "grey")
		pb.box(Vector3(rx, 1.4, rz), Vector3(0.32, 0.26, 0.28), "lgrey")
	await _yield("_comms_office:3349")
	_lab_solid(o, Vector3(rx, 0.55, rz), Vector3(0.95, 1.1, 1.2))
	o.add_child(pb.build("UfficioComunicazioni"))
	_label(o, "CALL ON 4.2 MHZ - NO ANSWER", Vector3(cx0 + 2.2, 1.6, cz0 + 0.02), 0.0, 0.09, Color(0.08, 0.06, 0.05, 0.97))
	var el := OmniLight3D.new()
	el.light_color = Color(1.0, 0.52, 0.36)      # Meno marrone sulle pareti
	el.light_energy = 0.6
	await _yield("_comms_office+:3369")
	el.omni_range = 6.0
	el.shadow_enabled = false
	el.position = Vector3((cx0 + cx1) / 2.0, 3.1, (cz0 + cz1) / 2.0)
	o.add_child(el)
	var ri := Interactable.new()
	ri.prompt = "LBL_ROBOT"
	ri.reach = 2.4
	await _yield("_comms_office+:3376")
	ri.position = Vector3(rx, 1.0, rz - 0.9)
	ri.callback = func():
		if not comms_reset:
			GameState.say("MSG_ROBOT_DEAD")
			Sfx.play("click", -6.0, 0.6)
			return
		if not robot_english():      #finche non ha il pacchetto inglese il robot parla solo russo (sottotitolo inglese)
			GameState.say("MSG_ROBOT_RU_AGAIN")
			Sfx.play("static", -12.0, 1.0)
			return
		GameState.convoy_event.emit("lenin_ask")      # Apre il menu domande; se non c'e' (flag lenin_menu) resta la frase fissa
		if not bool(GameState.flags.get("lenin_menu", false)):
			GameState.say("MSG_ROBOT_1" if not said_robot else "MSG_ROBOT_2")
		said_robot = true
		Sfx.play("note")
	await _yield("_comms_office:3377")
	o.add_child(ri)
	await _radio_wall_panel(o, cx0, cz0, cz1)
	comms_light = el
	# schermo grande sulla parete est e terminale di programmazione del drone
	var sp2 := PB.new()
	var scz := (cz0 + cz1) / 2.0
	await _yield("_comms_office+:3398")
	sp2.box(Vector3(cx1 - 0.1, 2.0, scz), Vector3(0.14, 1.95, 3.9), "dark")
	sp2.box(Vector3(cx1 - 0.19, 2.0, scz), Vector3(0.02, 1.7, 3.65), "dark")
	for sg in [-1.0, 1.0]:
		sp2.box(Vector3(cx1 - 0.2, 2.0, scz + sg * 1.84), Vector3(0.03, 1.8, 0.05), "steel")
		sp2.box(Vector3(cx1 - 0.2, 2.0 + sg * 0.88, scz), Vector3(0.03, 0.05, 3.7), "steel")
	for k in 12:
		sp2.box(Vector3(cx1 - 0.2, 1.1, scz - 1.5 + float(k) * 0.27), Vector3(0.03, 0.04, 0.12), "screen_g" if k % 5 != 2 else "screen_r")
	await _yield("_comms_office+:3405")
	o.add_child(sp2.build("SchermoComunicazioni"))
	comms_scr.clear()
	for k in 5:
		var ln := Label3D.new()
		ln.name = "RigaSchermo%d" % k
		ln.pixel_size = 0.0042
		ln.font_size = 56 if k == 0 else 44
		ln.outline_size = 0
		ln.shaded = false
		ln.modulate = Color(0.55, 1.0, 0.65) if k == 0 else Color(1.0, 0.35, 0.25)
		ln.position = Vector3(cx1 - 0.21, 2.65 - float(k) * 0.28, scz)
		ln.rotation.y = -PI / 2.0
		ln.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		o.add_child(ln)
		comms_scr.append(ln)
	await _yield("_comms_office:3405")
	_comms_screen_update()
	var tp := PB.new()
	_office_desk(tp, Vector3(cx1 - 0.7, 0, scz), PI / 2.0, o)
	o.add_child(tp.build("TerminaleDrone"))
	_lab_solid(o, Vector3(cx1 - 0.7, 0.4, scz), Vector3(0.9, 0.8, 1.7))
	var dpi := Interactable.new()
	await _yield("_comms_office+:3427")
	dpi.prompt = "LBL_DRONE_PROG"
	dpi.reach = 2.2
	dpi.position = Vector3(cx1 - 1.6, 1.0, scz)
	dpi.callback = func():
		if not comms_reset:
			GameState.say("MSG_DRONE_PROG_LOCKED")
			Sfx.play("click", -6.0, 0.6)
			return
		if GameState.drone_reprog:
			GameState.say("MSG_DRONE_PROG_DONE")
			return
		GameState.drone_reprog = true
		Sfx.play("pickup")
		GameState.say("MSG_DRONE_PROG_OK")
		_comms_screen_update()
	await _yield("_comms_office:3426")
	o.add_child(dpi)
	var lki := Interactable.new()      #collegamento al robot e download della lingua inglese (passi guidati dal drone)
	lki.prompt = "LBL_ROBOT_LINK"
	lki.reach = 1.3
	lki.position = Vector3(cx1 - 1.6, 1.0, scz + 0.9)
	lki.callback = func(): lang_press()
	await _yield("_comms_office+:3449")
	o.add_child(lki)
	_label(o, "REMOTE UNIT PROGRAMMING", Vector3(cx1 - 0.08, 1.3, scz - 1.3), -PI / 2.0, 0.05, Color(0.9, 0.9, 0.85, 0.9))

var comms_scr: Array = []

## testi dello schermo grande: tre stati (guasto, torre riavviata, drone riprogrammato)
func _comms_screen_update() -> void:
	var tx: Array
	var col := Color(1.0, 0.35, 0.25)
	if comms_reset and lang_step >= 2 and not robot_english():
		var fill := int(round(lang_dl * 20.0))
		tx = ["ROVENGA 0023050 - LANGUAGE LINK", "LANGUAGE PACK: ENGLISH v2.1", "[" + "#".repeat(fill) + "-".repeat(20 - fill) + "] %d%%" % int(lang_dl * 100.0), "STATUS: " + ("SELECT PACK" if lang_step == 2 else "DOWNLOADING"), "DO NOT POWER OFF"]
		col = Color(0.5, 0.9, 1.0)
	elif not comms_reset:
		tx = ["COMMS TOWER 02 - STATUS", "TOWER: OFFLINE - POWER FAULT", "UPLINK: NO CARRIER", "MOSCHITO LINK: LOCKED", "THROW THE MAIN LEVER"]
	elif not GameState.drone_reprog:
		tx = ["COMMS TOWER 02 - STATUS", "TOWER: ONLINE", "UPLINK: LOCAL ONLY - SURFACE LINE LOST", "MOSCHITO LINK: FIRMWARE PATCH AVAILABLE", "USE THE MOSCHITO TERMINAL"]
		col = Color(1.0, 0.8, 0.3)
	else:
		tx = ["COMMS TOWER 02 - STATUS", "TOWER: ONLINE", "UPLINK: LOCAL ONLY - SURFACE LINE LOST", "MOSCHITO LINK: FIRMWARE 2.1 INSTALLED", "LIFE-FORM SCAN RANGE: EXTENDED"]
		col = Color(0.5, 1.0, 0.6)
	for k in comms_scr.size():
		var ln: Label3D = comms_scr[k]
		ln.text = String(tx[k])
		if k > 0:
			ln.modulate = col

var said_robot := false
var lang_step := 0        # 0 nessun collegamento, 1 cavo, 2 terminale aperto, 3 download in corso
var lang_dl := 0.0        # avanzamento del download 0..1
var lang_dl_time := 8.0   # durata del download in secondi
func robot_english() -> bool:
	return bool(GameState.flags.get("robot_en", false))
## passi guidati dal drone: cavo, terminale, pacchetto lingua + download con barra, riavvio del robot in inglese
func lang_press() -> void:
	if not comms_reset:
		GameState.say("MSG_LANG_LOCKED")
		Sfx.play("click", -6.0, 0.6)
		return
	if robot_english():
		GameState.say("MSG_LANG_ALREADY")
		return
	match lang_step:
		0:
			lang_step = 1
			Sfx.play("click", -4.0, 1.0)
			GameState.say("MSG_LANG_1")
		1:
			lang_step = 2
			Sfx.play("pickup", -6.0, 0.9)
			GameState.say("MSG_LANG_2")
			_comms_screen_update()
		2:
			lang_step = 3
			lang_dl = 0.0
			Sfx.play("hum", -8.0, 1.0)
			GameState.say("MSG_LANG_DL")
			var tw := create_tween()
			tw.tween_method(func(v: float):
				lang_dl = v
				_comms_screen_update(), 0.0, 1.0, lang_dl_time)
			tw.tween_callback(_lang_done)
			_comms_screen_update()
		_:
			GameState.say("MSG_LANG_DL")
func _lang_done() -> void:
	GameState.say("MSG_LANG_DONE")
	Sfx.play("clang", -8.0, 0.7)
	var rb := comms_robot as LeninDrone
	if rb != null:
		rb.deactivate()
	get_tree().create_timer(2.0).timeout.connect(func():
		if rb != null and is_instance_valid(rb):
			rb.activate()
			rb.look_at_node = level.player
		GameState.flags["robot_en"] = true
		lang_step = 0
		_comms_screen_update()
		GameState.say("MSG_ROBOT_WAKE")
		GameState.convoy_event.emit("lenin_woken")      # clip 1 in inglese
		get_tree().create_timer(4.0).timeout.connect(func():
			if not said_robot:
				GameState.say("MSG_ROBOT_1")
				said_robot = true))
var comms_reset := false
var said_comms := false
var comms_seq := 0
var comms_light: OmniLight3D

var dc_glass: Array = []      # [foglia sinistra, foglia destra, aperta 0..1] (compatibilita': prima porta a vetri)
var dc_glass_node: Node3D
var gl_doors: Array = []      # tutte le porte a vetri: [holder, anta sinistra, anta destra, apertura 0..1]
var _gl_mat: StandardMaterial3D

## porta a vetri scorrevole a due ante con modelli propri (tools/blender/glass_door.py: telaio con cassone motore, sensore, soglia; ante con profili, vetro, pellicola di sicurezza, maniglia).
## Il piano della porta e' YZ (scorrimento su Z): yaw PI/2 per un varco lungo X. wsc/hsc scalano la larghezza (2,4 m) e l'altezza (3,1 m) del telaio. Si apre da sola entro 3,2 m dal giocatore (anche Rex e Moschito lo seguono).
func _glass_door(parent: Node3D, at: Vector3, yaw: float, wsc := 1.0, hsc := 1.0, title := "") -> Node3D:
	var holder := Node3D.new()
	holder.name = "PortaVetri%d" % gl_doors.size()
	holder.position = at
	holder.rotation.y = yaw
	holder.scale = Vector3(1.0, hsc, wsc)
	parent.add_child(holder)
	holder.add_child((load("res://assets/models/props/glass_door_frame.glb") as PackedScene).instantiate())
	if _gl_mat == null:
		_gl_mat = StandardMaterial3D.new()
		_gl_mat.albedo_color = Color(0.55, 0.75, 0.8, 0.2)
		_gl_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_gl_mat.metallic = 0.3
		_gl_mat.roughness = 0.06
		_gl_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var leaves: Array = []
	for side in 2:
		var leaf := StaticBody3D.new()
		leaf.name = "AntaVetro%d" % side
		leaf.position = Vector3(-0.045 if side == 0 else 0.045, 0.06, -0.58 if side == 0 else 0.58)
		var lm := (load("res://assets/models/props/glass_door_leaf.glb") as PackedScene).instantiate() as Node3D
		if side == 1:
			lm.rotation.y = PI      # maniglia verso il centro
		leaf.add_child(lm)
		for mi in lm.find_children("*", "MeshInstance3D", true, false):
			if String((mi as MeshInstance3D).name).begins_with("Vetro"):
				(mi as MeshInstance3D).material_override = _gl_mat
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(0.08, 2.9, 1.16)
		cs.shape = bs
		cs.position = Vector3(0, 1.5, 0)
		leaf.add_child(cs)
		holder.add_child(leaf)
		leaves.append(leaf)
		DoorSolid.enroll(leaf, String(holder.name), "scorrevole a vetro automatica (sensore)", bs.size, cs.position)      # La collisione e' figlia dell'anta e scorre con lei
	gl_doors.append([holder, leaves[0], leaves[1], 0.0])
	if title != "":
		_label(holder, title, Vector3(-0.1, 2.35, 0), -PI / 2, 0.07, Color(0.85, 0.85, 0.8, 0.9))
	return holder

func _in_bunker(n: Node) -> bool:
	var bk := get_node_or_null("Bunker")
	return bk != null and bk.is_ancestor_of(n)

var glass_nopower_ms := -100000
func _glass_doors_step(pl: Node3D, delta: float) -> void:
	for e in gl_doors:
		var h: Node3D = e[0]
		if not is_instance_valid(h):
			continue
		var want := 1.0 if pl.global_position.distance_to(h.global_position + Vector3(0, 1.0, 0)) < 3.2 else 0.0
		if not lab_power and _in_bunker(h):
			# Il gioco dice perche' non si apre (una volta ogni tanto, solo a chi ci arriva davanti)
			var gp: Vector3 = h.global_position + Vector3(0, 1.0, 0)
			if pl.global_position.distance_to(gp) < 2.4 and Time.get_ticks_msec() - glass_nopower_ms > 9000:
				glass_nopower_ms = Time.get_ticks_msec()
				GameState.say("MSG_GLASS_NOPOWER")
			want = 0.0      # porta elettrica del bunker: resta chiusa finche' il generatore e' fermo
		var cur: float = e[3]
		var nv := move_toward(cur, want, delta * 1.6)
		if nv != cur:
			e[3] = nv
			var k := smoothstep(0.0, 1.0, nv)
			(e[1] as Node3D).position.z = -0.58 - k * 1.1
			(e[2] as Node3D).position.z = 0.58 + k * 1.1
			if (cur == 0.0) != (nv == 0.0):
				Sfx.play("lever", -14.0, 1.3)

## porta a vetri del data center (ora con i modelli propri)
func _dc_glass_door(parent: Node3D, at: Vector3) -> void:
	var gd := _glass_door(parent, at, 0.0, 1.04, 0.93, "DATA CENTER - AUTHORIZED PERSONNEL")
	dc_glass_node = gd
	dc_glass = [gl_doors[gl_doors.size() - 1][1], gl_doors[gl_doors.size() - 1][2], 0.0]

func _dc_glass_step(_pl: Node3D, _delta: float) -> void:
	pass

func open_comms_door() -> void:
	if comms_open:
		return
	comms_open = true
	Sfx.play("pickup")
	comms_block.process_mode = Node.PROCESS_MODE_DISABLED
	comms_block.collision_layer = 0
	var tw := create_tween()
	tw.tween_property(comms_leaf, "position:x", 1.5, 1.4).set_trans(Tween.TRANS_SINE)
	for it in comms_leaf.get_parent().get_children():
		if it is Interactable:
			(it as Interactable).enabled = false
	_comms_sw_apply()


## ---- stazione della sala energia (seconda stazione), galleria con neon e impianti, scala a tre livelli come una torre
var en_doors: Array = []        # [holder, anta0, anta1, apertura 0..1, larghezza]
var en_door_msg_t := 0.0

## porta stagna a due ante scorrevoli (sul piano x = at.x): si apre da sola avvicinandosi quando c'e' l'alimentazione di emergenza
func _en_door(parent: Node3D, at: Vector3, width: float, height: float, title: String, heavy := false) -> void:
	var holder := Node3D.new()
	holder.name = "PortaStagna%d" % en_doors.size()
	holder.position = at
	parent.add_child(holder)
	_prop(holder, "en_frame_h" if heavy else "en_frame_n", Vector3.ZERO)      # telaio proprio (tools/blender/en_door.py)
	var rec: Array = [holder, null, null, 0.0, width]
	for side in 2:
		var leaf := StaticBody3D.new()
		leaf.name = "AntaStagna%d" % side
		var lw: float = width / 2.0
		leaf.position = Vector3(0, 0, (-lw / 2.0) if side == 0 else (lw / 2.0))
		_prop(leaf, "en_leaf_%s%d" % ["h" if heavy else "n", side], Vector3.ZERO)      # anta propria
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(0.3, height, lw)
		cs.shape = bs
		cs.position = Vector3(0, height / 2.0, 0)
		leaf.add_child(cs)
		holder.add_child(leaf)
		rec[1 + side] = leaf
		DoorSolid.enroll(leaf, String(holder.name), "porta stagna a due ante (corrente di emergenza)", bs.size, cs.position)
	if title != "":
		_label(holder, title, Vector3(-0.22, height + 0.7, 0.0), -PI / 2.0, 0.09, Color(0.9, 0.86, 0.3, 0.95), false, width)
	_label(holder, "WATERTIGHT DOOR - POWER REQUIRED", Vector3(-0.22, height - 0.25, 0.0), -PI / 2.0, 0.05, Color(0.85, 0.85, 0.8, 0.9), false, width)
	en_doors.append(rec)

func _en_door_step(pl: Node3D, delta: float) -> void:
	en_door_msg_t = maxf(0.0, en_door_msg_t - delta)
	for rec in en_doors:
		var h: Node3D = rec[0]
		if h == null or not is_instance_valid(h):
			continue
		var d := pl.global_position.distance_to(h.global_position + Vector3(0, 1.0, 0))
		var want := 1.0 if (d < 4.0 and station_power) else 0.0
		if station_power and train != null and is_instance_valid(train) and absf(h.position.z - train.position.z) < 2.0:
			var nose_gap := h.position.x - (train.position.x + 70.7)      # distanza del naso dalla porta (positiva = porta davanti)
			if nose_gap > -19.0 and nose_gap < 16.0:      # aperta finche' non e' passata anche la coda (convoglio lungo 17,9 m, cabina arretrata)
				want = 1.0
		if d < 2.4 and not station_power and en_door_msg_t <= 0.0:
			en_door_msg_t = 6.0
			GameState.say("MSG_EN_DOOR_LOCKED")
		var cur: float = rec[3]
		var nv := move_toward(cur, want, delta * 0.9)
		if nv != cur:
			rec[3] = nv
			var lw: float = float(rec[4]) / 2.0
			(rec[1] as Node3D).position.z = (-lw / 2.0) - nv * (lw - 0.1)
			(rec[2] as Node3D).position.z = (lw / 2.0) + nv * (lw - 0.1)

## tubo al neon sempre acceso (solo emissione, nessuna luce reale: pochi OmniLight per i telefoni)
func _neon_static(parent: Node3D, pos: Vector3, along_x: bool, len: float) -> void:
	var fx : = ( load ( "res://assets/models/props/ceil_neon.glb" ) as PackedScene ) . instantiate ( ) as Node3D      # Plafoniera propria (tools/blender/ceil_neon.py)
	if _ceil_neon_mat == null :
		_ceil_neon_mat = StandardMaterial3D . new ( )
		_ceil_neon_mat . albedo_color = Color ( 0.7 , 0.72 , 0.75 )
		_ceil_neon_mat . emission_enabled = true
		_ceil_neon_mat . emission = Color ( 0.85 , 0.95 , 1.0 )
		_ceil_neon_mat . emission_energy_multiplier = 2.2
	for ft in fx . find_children ( "*tube*" , "MeshInstance3D" , true , false ) :
		( ft as MeshInstance3D ) . material_override = _ceil_neon_mat
	fx . position = pos
	fx . rotation . y = PI / 2.0 if along_x else 0.0
	fx . scale = Vector3 ( 1.0 , 1.0 , len / 1.6 )
	parent . add_child ( fx )
static var _ceil_neon_mat : StandardMaterial3D
static var _trefoil_cache : ImageTexture
static func _trefoil_tex ( ) -> ImageTexture :
	if _trefoil_cache != null :
		return _trefoil_cache
	var n : = 256
	var img : = Image . create ( n , n , false , Image . FORMAT_RGB8 )
	var yel : = Color ( 0.96 , 0.78 , 0.04 )
	var blk : = Color ( 0.04 , 0.04 , 0.04 )
	var rb : = float ( n ) * 0.4
	for y in n :
		for x in n :
			var dx : = float ( x ) - float ( n ) / 2.0
			var dy : = float ( y ) - float ( n ) / 2.0
			var r : = sqrt ( dx * dx + dy * dy )
			var c : = yel
			if x < 10 or y < 10 or x >= n - 10 or y >= n - 10 :
				c = blk
			elif r <= rb * 0.17 :
				c = blk
			elif r >= rb * 0.28 and r <= rb :
				var ang : = atan2 ( dy , dx )
				for k in 3 :
					var ca : = - PI / 2.0 + float ( k ) * TAU / 3.0
					var da : = absf ( wrapf ( ang - ca , - PI , PI ) )
					if da <= PI / 6.0 :
						c = blk
			img . set_pixel ( x , y , c )
	_trefoil_cache = ImageTexture . create_from_image ( img )
	return _trefoil_cache
func _stair_flight ( parent : Node3D , pb : PB , a : Vector3 , b : Vector3 , width : float , rail_side : float ) -> void :
	var n : = 20
	var dx : = b . x - a . x
	var dy : = b . y - a . y
	for k in n :
		var t : = ( float ( k ) + 0.5 ) / float ( n )
		var px : = a . x + dx * t
		var py : = a . y + dy * t
		pb . box ( Vector3 ( px , py - 0.09 , a . z ) , Vector3 ( absf ( dx ) / float ( n ) + 0.02 , 0.18 , width ) , "grey" )
		pb . box ( Vector3 ( px + ( absf ( dx ) / float ( n ) ) * 0.5 * ( -1.0 if dx > 0.0 else 1.0 ) , py - 0.01 , a . z ) , Vector3 ( 0.03 , 0.02 , width ) , "yellow" )
	var th : = atan ( dy / dx ) if dx > 0.0 else atan ( - dy / - dx )
	var mid : = ( a + b ) * 0.5
	var nrm : = Vector3 ( - sin ( th ) , cos ( th ) , 0.0 )
	var ln : = sqrt ( dx * dx + dy * dy )
	pb . box ( mid - nrm * 0.18 , Vector3 ( ln , 0.12 , width + 0.1 ) , "steel" , Vector3 ( 0 , 0 , th ) )
	var sb : = StaticBody3D . new ( )
	var cs : = CollisionShape3D . new ( )
	var bs : = BoxShape3D . new ( )
	bs . size = Vector3 ( ln , 0.2 , width )
	cs . shape = bs
	sb . add_child ( cs )
	sb . position = mid - nrm * 0.1
	sb . rotation . z = th
	parent . add_child ( sb )
	var rz : = a . z + rail_side * ( width / 2.0 + 0.05 )
	var rot_s : = Vector3 ( 0 , 0 , th - PI / 2.0 )
	pb . cyl ( Vector3 ( mid . x , mid . y + 0.97 , rz ) , 0.035 , ln , "steel" , rot_s , 10 )
	pb . cyl ( Vector3 ( mid . x , mid . y + 0.52 , rz ) , 0.02 , ln , "steel" , rot_s , 8 )
	pb . cyl ( Vector3 ( mid . x , mid . y + 0.1 , rz ) , 0.02 , ln , "steel" , rot_s , 8 )
	for k in 7 :
		var t2 : = float ( k ) / 6.0
		var qx : = a . x + dx * t2
		var qy : = a . y + dy * t2
		_turned_post ( pb , Vector3 ( qx , qy , rz ) )
	_lab_solid ( parent , Vector3 ( mid . x , mid . y + 0.5 , rz ) , Vector3 ( absf ( dx ) , absf ( dy ) + 1.3 , 0.1 ) )
func _turned_post ( pb : PB , at : Vector3 ) -> void :
	pb . cyl ( at + Vector3 ( 0 , 0.03 , 0 ) , 0.06 , 0.06 , "steel" , Vector3 . ZERO , 12 )
	pb . cyl ( at + Vector3 ( 0 , 0.5 , 0 ) , 0.022 , 0.9 , "steel" , Vector3 . ZERO , 10 )
	for h in [ 0.28 , 0.5 , 0.72 ] :
		pb . cyl ( at + Vector3 ( 0 , h , 0 ) , 0.034 , 0.04 , "steel" , Vector3 . ZERO , 10 )
	pb . cyl ( at + Vector3 ( 0 , 0.97 , 0 ) , 0.045 , 0.07 , "steel" , Vector3 . ZERO , 12 )
	pb . cyl ( at + Vector3 ( 0 , 1.02 , 0 ) , 0.032 , 0.05 , "steel" , Vector3 . ZERO , 10 )
func _rail_edge ( parent : Node3D , pb : PB , c : Vector3 , along_z : bool , length : float ) -> void :
	var sz : = Vector3 ( 0.1 , 1.1 , length ) if along_z else Vector3 ( length , 1.1 , 0.1 )
	var rot_h : = Vector3 ( PI / 2.0 , 0 , 0 ) if along_z else Vector3 ( 0 , 0 , PI / 2.0 )
	pb . cyl ( c + Vector3 ( 0 , 0.97 , 0 ) , 0.035 , length , "steel" , rot_h , 10 )
	pb . cyl ( c + Vector3 ( 0 , 0.52 , 0 ) , 0.02 , length , "steel" , rot_h , 8 )
	var nposts : = int ( length / 1.1 ) + 1
	for k in nposts :
		var f : = float ( k ) / float ( maxi ( 1 , nposts - 1 ) ) - 0.5
		_turned_post ( pb , c + ( Vector3 ( 0 , 0 , f * length ) if along_z else Vector3 ( f * length , 0 , 0 ) ) )
	_lab_solid ( parent , c + Vector3 ( 0 , 0.55 , 0 ) , sz )
func _energy_section ( o : Node3D , lz : float , wall_m : Material , floor_m : Material ) -> void :
	var tz : = lz
	var tx0 : = TRAIN_TRACK_END + 0.2
	var hx0 : = tx0 + 62.0
	var hx1 : = hx0 + 44.0
	var hz0 : = tz - 6.6
	var hz1 : = tz + 8.0
	var mgap : = MidStation . gap ( tx0 )
	_lab_shell ( o , Vector3 ( ( tx0 + hx0 ) / 2.0 , 0 , tz ) , Vector3 ( hx0 - tx0 , 3.6 , 3.8 ) , wall_m , floor_m , 98 , 3 | 8 )
	_wall_with_doors ( o , tx0 - 0.2 , mgap . x , tz + 1.9 , 1.0 , 3.6 , [ ] , wall_m , 98 )
	_wall_with_doors ( o , mgap . y , hx0 + 0.2 , tz + 1.9 , 1.0 , 3.6 , [ ] , wall_m , 99 )
	var tb : = PB . new ( )
	_track_run ( o , TRAIN_TRACK_END - 0.5 , hx0 + 0.5 , tz )
	for k in 10 :
		var rx : = tx0 + 3.0 + float ( k ) * 6.0
		tb . box ( Vector3 ( rx , 1.7 , tz - 1.85 ) , Vector3 ( 0.2 , 3.4 , 0.14 ) , "steel" )
		tb . box ( Vector3 ( rx , 1.7 , tz + 1.85 ) , Vector3 ( 0.2 , 3.4 , 0.14 ) , "steel" )
		tb . box ( Vector3 ( rx , 3.5 , tz ) , Vector3 ( 0.2 , 0.14 , 3.8 ) , "steel" )
		neon_steady = true
		for nsd in [ -1.0 , 1.0 ] :
			if mgap . x - 0.5 < rx + 3.0 and rx + 3.0 < mgap . y + 0.5 and nsd > 0.0 :
				continue
			_wall_neon_static ( o , tb , Vector3 ( rx + 3.0 , 2.4 , tz + nsd * 1.74 ) , nsd , 1.4 , true )
		neon_steady = false
		if k % 2 == 0 :
			var nside2 : = -1.0 if ( k / 2 ) % 2 == 0 else 1.0
			if nside2 > 0.0 and rx + 3.0 > mgap . x - 0.5 and rx + 3.0 < mgap . y + 0.5 :
				nside2 = -1.0
			var nl : = OmniLight3D . new ( )
			nl . light_color = Color ( 0.82 , 0.92 , 1.0 )
			nl . light_energy = 1.5
			nl . omni_range = 8.5
			nl . shadow_enabled = false
			nl . position = Vector3 ( rx + 3.0 , 2.2 , tz + nside2 * 1.2 )
			o . add_child ( nl )
	await _yield("_energy_section:3798")
	tb . cyl ( Vector3 ( ( tx0 + hx0 ) / 2.0 , 3.2 , tz - 1.2 ) , 0.12 , hx0 - tx0 - 0.4 , "grey" , Vector3 ( 0 , 0 , PI / 2.0 ) )
	tb . cyl ( Vector3 ( ( tx0 + hx0 ) / 2.0 , 3.05 , tz - 0.8 ) , 0.06 , hx0 - tx0 - 0.4 , "rust" , Vector3 ( 0 , 0 , PI / 2.0 ) )
	tb . cyl ( Vector3 ( ( tx0 + hx0 ) / 2.0 , 3.25 , tz + 1.1 ) , 0.08 , hx0 - tx0 - 0.4 , "yellow" , Vector3 ( 0 , 0 , PI / 2.0 ) )
	tb . box ( Vector3 ( ( tx0 + hx0 ) / 2.0 , 3.28 , tz + 0.2 ) , Vector3 ( hx0 - tx0 - 0.4 , 0.04 , 0.45 ) , "steel" )
	for k in 60 :
		tb . box ( Vector3 ( tx0 + 1.0 + float ( k ) * 1.0 , 3.25 , tz + 0.2 ) , Vector3 ( 0.04 , 0.03 , 0.45 ) , "dark" )
	var valves : Array [ Transform3D ] = [ ]      # I dischi rossi sembravano palline sospese: ora sono volantini col mozzo contro il muro (modello reactor_valve_wheel)
	for k in 10 :
		var vx : = tx0 + 5.0 + float ( k ) * 6.0
		if absf ( vx - ( hx0 - 9.0 ) ) > 1.6 :      # li' c'e' il ventolone
			valves . append ( Transform3D ( Basis ( Vector3 . UP , - PI / 2.0 ) . scaled ( Vector3 . ONE * 0.8 ) , Vector3 ( vx , 1.3 , tz - 1.9 + 0.056 ) ) )
		if vx + 2.0 < mgap . x - 0.5 or vx + 2.0 > mgap . y + 0.5 :
			tb . box ( Vector3 ( vx + 2.0 , 1.5 , tz + 1.85 ) , Vector3 ( 0.5 , 0.4 , 0.1 ) , "dark" )      # a filo del muro (tz + 1,9), prima staccate di 5 cm
			tb . box ( Vector3 ( vx + 2.0 , 1.55 , tz + 1.79 ) , Vector3 ( 0.12 , 0.08 , 0.02 ) , "screen_g" )
	WallTrim . repeat ( o , "reactor_valve_wheel" , valves )
	o . add_child ( tb . build ( "GalleriaEnergia" ) )
	room_pts [ "tunnel" ] = [ o , Vector3 ( tx0 + 4.0 , 0.15 , tz ) ]
	room_pts [ "tunnel2" ] = [ o , Vector3 ( tx0 + 36.0 , 0.15 , tz ) ]
	if _gsign ( o , "sign_energy_line" , Vector3 ( tx0 + 0.9 , 1.95 , tz - 1.87 ) , 0.0 ) == null :
		_label ( o , "ENERGY LINE - 62 m" , Vector3 ( tx0 + 0.6 , 2.2 , tz - 1.88 ) , 0.0 , 0.07 , Color ( 0.9 , 0.9 , 0.85 , 0.95 ) )
	if _gsign ( o , "sign_no_smoking_hv" , Vector3 ( tx0 + 14.0 , 1.75 , tz + 1.87 ) , PI ) == null :
		_label ( o , "NO SMOKING - HIGH VOLTAGE" , Vector3 ( tx0 + 14.0 , 2.0 , tz + 1.88 ) , PI , 0.08 , Color ( 0.78 , 0.1 , 0.05 , 1.0 ) )
	var tl : = OmniLight3D . new ( )
	tl . light_color = Color ( 1.0 , 0.3 , 0.2 )
	tl . light_energy = 0.9
	await _yield("_energy_section:3818")
	tl . omni_range = 7.0
	tl . shadow_enabled = false
	tl . position = Vector3 ( tx0 + 50.0 , 3.0 , tz )
	o . add_child ( tl )
	var gf : = GiantFan . make ( )
	gf . scale = Vector3 . ONE * 0.5
	gf . position = Vector3 ( hx0 - 9.0 , 1.9 , tz - 1.9 + 0.2 )
	gf . rotation . y = PI / 2.0
	o . add_child ( gf )
	_lab_solid ( o , Vector3 ( hx0 - 9.0 , 1.9 , tz - 1.9 + 0.1 ) , Vector3 ( 2.7 , 2.7 , 0.4 ) )
	room_pts [ "ventola" ] = [ o , Vector3 ( hx0 - 14.0 , 0.15 , tz + 0.3 ) ]
	mid_station = MidStation . build ( self , o , tx0 , hx0 , tz , wall_m , floor_m )
	if _gsign ( o , "sign_vent_clear" , Vector3 ( hx0 - 9.0 , 0.62 , tz - 1.87 ) , 0.0 ) == null :
		_label ( o , "VENTILATION - KEEP CLEAR" , Vector3 ( hx0 - 9.0 , 0.6 , tz - 1.88 ) , 0.0 , 0.07 , Color ( 0.85 , 0.7 , 0.1 , 0.95 ) )
	var hw : = ( hz0 + hz1 ) / 2.0
	var xd : = hx0 + 28.0
	_lab_shell ( o , Vector3 ( ( hx0 + hx1 ) / 2.0 , 0 , hw ) , Vector3 ( hx1 - hx0 , 5.0 , hz1 - hz0 ) , wall_m , floor_m , 99 , 3 | 8 )
	var ew : = MB . new ( 100 )
	ew . box ( Transform3D ( Basis . IDENTITY , Vector3 ( hx0 + 0.1 , 2.5 , ( hz0 + tz - 1.9 ) / 2.0 ) ) , Vector3 ( 0.2 , 5.0 , tz - 1.9 - hz0 ) )
	ew . box ( Transform3D ( Basis . IDENTITY , Vector3 ( hx0 + 0.1 , 2.5 , ( tz + 1.9 + hz1 ) / 2.0 ) ) , Vector3 ( 0.2 , 5.0 , hz1 - tz - 1.9 ) )
	ew . box ( Transform3D ( Basis . IDENTITY , Vector3 ( hx0 + 0.1 , 4.3 , tz ) ) , Vector3 ( 0.2 , 1.4 , 3.8 ) )
	await _yield("_energy_section:3838")
	ew . box ( Transform3D ( Basis . IDENTITY , Vector3 ( hx1 + 0.1 , 2.5 , hw ) ) , Vector3 ( 0.2 , 5.0 , hz1 - hz0 + 0.4 ) )
	ew . box ( Transform3D ( Basis . IDENTITY , Vector3 ( ( hx0 + xd - 1.6 ) / 2.0 , 2.5 , hz1 + 0.1 ) ) , Vector3 ( xd - 1.6 - hx0 , 5.0 , 0.2 ) )
	ew . box ( Transform3D ( Basis . IDENTITY , Vector3 ( ( xd + 1.6 + hx1 ) / 2.0 , 2.5 , hz1 + 0.1 ) ) , Vector3 ( hx1 - xd - 1.6 , 5.0 , 0.2 ) )
	ew . box ( Transform3D ( Basis . IDENTITY , Vector3 ( xd , 3.9 , hz1 + 0.1 ) ) , Vector3 ( 3.2 , 2.2 , 0.2 ) )
	o . add_child ( MB . instance ( ew . commit ( wall_m ) , "PareteStazioneEnergia" ) )
	trim . face ( o , Vector3 ( hx0 + 0.2 , 0 , hz0 ) , Vector3 ( hx0 + 0.2 , 0 , tz - 1.9 ) , Vector3 . RIGHT , 5.0 )
	trim . face ( o , Vector3 ( hx0 + 0.2 , 0 , tz + 1.9 ) , Vector3 ( hx0 + 0.2 , 0 , hz1 ) , Vector3 . RIGHT , 5.0 )
	trim . face ( o , Vector3 ( hx1 , 0 , hz0 ) , Vector3 ( hx1 , 0 , hz1 ) , Vector3 . LEFT , 5.0 )
	trim . face ( o , Vector3 ( hx0 , 0 , hz1 ) , Vector3 ( xd - 1.6 , 0 , hz1 ) , Vector3 . FORWARD , 5.0 )
	trim . face ( o , Vector3 ( xd + 1.6 , 0 , hz1 ) , Vector3 ( hx1 , 0 , hz1 ) , Vector3 . FORWARD , 5.0 )
	_lab_solid ( o , Vector3 ( hx0 + 0.1 , 2.5 , ( hz0 + tz - 1.9 ) / 2.0 ) , Vector3 ( 0.2 , 5.0 , tz - 1.9 - hz0 ) )
	_lab_solid ( o , Vector3 ( hx0 + 0.1 , 2.5 , ( tz + 1.9 + hz1 ) / 2.0 ) , Vector3 ( 0.2 , 5.0 , hz1 - tz - 1.9 ) )
	_lab_solid ( o , Vector3 ( hx0 + 0.1 , 4.3 , tz ) , Vector3 ( 0.2 , 1.4 , 3.8 ) )
	_lab_solid ( o , Vector3 ( hx1 + 0.1 , 2.5 , hw ) , Vector3 ( 0.2 , 5.0 , hz1 - hz0 + 0.4 ) )
	_lab_solid ( o , Vector3 ( ( hx0 + xd - 1.6 ) / 2.0 , 2.5 , hz1 + 0.1 ) , Vector3 ( xd - 1.6 - hx0 , 5.0 , 0.2 ) )
	_lab_solid ( o , Vector3 ( ( xd + 1.6 + hx1 ) / 2.0 , 2.5 , hz1 + 0.1 ) , Vector3 ( hx1 - xd - 1.6 , 5.0 , 0.2 ) )
	_lab_solid ( o , Vector3 ( xd , 3.9 , hz1 + 0.1 ) , Vector3 ( 3.2 , 2.2 , 0.2 ) )
	var sp : = PB . new ( )
	var sw_toe : = hx0 + 36.7
	var sw_end : = hx0 + 16.7
	var track_spans : Array = [ [ tz , hx0 + 1.0 , hx1 - 3.0 ] , [ tz - 3.6 , hx0 + 1.0 , sw_end ] ]
	for tsp in track_spans :
		var tzz : float = tsp [ 0 ]
		var ta : float = tsp [ 1 ]
		var tbe : float = tsp [ 2 ]
		_track_run ( o , ta , mini ( tbe , hx1 - 3.5 ) , tzz )
	await _yield("_energy_section:3859")
	var swm : = _prop ( o , "turnout" , Vector3 ( sw_toe , 0.0 , tz ) , PI )
	swm . name = "Scambio"
	room_pts [ "scambio" ] = [ o , Vector3 ( sw_toe - 6.0 , 3.6 , tz - 1.8 ) ]
	room_pts [ "scambio2" ] = [ o , Vector3 ( hx0 + 10.5 , 1.5 , tz + 0.5 ) ]
	room_pts [ "trainend" ] = [ o , Vector3 ( hx1 - 14.0 , 1.6 , tz + 2.3 ) ]
	_buffer ( o , "buffer_a" , Vector3 ( hx1 - 3.05 , 0.0 , tz ) , PI , 1.0 )
	_buffer ( o , "buffer_a" , Vector3 ( hx0 + 2.3 , 0.0 , tz - 3.6 ) , 0.0 , 1.0 )
	# Il respingente all'ingresso del binario principale (hx0 + 2.3) e' stato tolto: il treno entra in stazione e si ferma solo al respingente di fondo (hx1 - 3.05)
	if OS.get_cmdline_user_args().has("--oldbuffer"):      # solo per lo screenshot "prima" della modifica
		_buffer ( o , "buffer_a" , Vector3 ( hx0 + 2.3 , 0.0 , tz ) , 0.0 , 1.0 )
	sp . box ( Vector3 ( ( hx0 + hx1 ) / 2.0 , 0.02 , tz + 1.15 ) , Vector3 ( hx1 - hx0 - 5.0 , 0.04 , 0.25 ) , "dark" )
	sp . box ( Vector3 ( ( hx0 + hx1 ) / 2.0 , 0.012 , tz + 2.0 ) , Vector3 ( hx1 - hx0 - 2.0 , 0.012 , 0.18 ) , "yellow" )
	for k in 10 :
		var cx : = hx0 + 4.0 + float ( k ) * 3.6
		if absf ( cx - xd ) < 2.4 :
			continue
		var on_bench : = false
		for jb in 5 :
			var bxj : = hx0 + 7.0 + 7.0 * float ( jb )
			if absf ( cx - bxj ) < 2.5 or absf ( cx + 0.8 - bxj ) < 1.8 :
				on_bench = true
		if on_bench :
			continue
		sp . box ( Vector3 ( cx , 0.3 , hz1 - 0.4 ) , Vector3 ( 0.9 , 0.6 , 0.5 ) , "olive" )
		if k % 3 == 0 :
			sp . cyl ( Vector3 ( cx + 0.8 , 0.55 , hz1 - 0.8 ) , 0.14 , 1.1 , "yellow" )
	await _yield("_energy_section:3885")
	var wx : = hx0 + 10.5
	sp . box ( Vector3 ( xd , 3.0 , hz1 - 0.02 ) , Vector3 ( 3.5 , 0.2 , 0.2 ) , "yellow" )
	for sg in [ -1.0 , 1.0 ] :
		sp . box ( Vector3 ( xd + sg * 1.65 , 1.5 , hz1 - 0.02 ) , Vector3 ( 0.2 , 3.0 , 0.2 ) , "yellow" )
	o . add_child ( sp . build ( "StazioneEnergia" ) )
	var wg : = ( load ( Gear . PR + "wagon.glb" ) as PackedScene ) . instantiate ( ) as Node3D
	wg . name = "VagoneStazione"
	Wheels . attach ( wg , "wagon" )
	wg . position = Vector3 ( wx , 0.0 , tz - 3.6 )
	o . add_child ( wg )
	WagonFit . station ( wg )      # Interno percorribile, porta apribile sul lato banchina (collisioni e lamiera usurata)
	preload("res://scripts/world/launcher_station.gd").place(wg)      # Lanciagranate e granate nel vagone
	for sgn in [ 1.0 , -1.0 ] :
		var wyaw : = 0.0 if sgn > 0.0 else PI
		var zs : float = tz - 3.6 + sgn * 1.37
		WagonFit . outside ( _label ( o , "СОСТАВ № 001 · БАЗА «ЛЕНИН»" , Vector3 ( wx + 2.75 , 1.7 , zs ) , wyaw , 0.16 , Color ( 0.93 , 0.9 , 0.8 , 1.0 ) , true ) )      # Scritte sulla lamiera liscia, lontane da porta, montanti e stella
		WagonFit . outside ( Gear . stencil_decal ( o , "vagone7" , Vector3 ( wx - 2.15 , 1.58 , zs ) , wyaw , 1.45 , Color ( 1 , 1 , 1 , 0.92 ) ) )
		WagonFit . outside ( _label ( o , "№ 0388-86" , Vector3 ( wx + 2.75 , 1.34 , zs ) , wyaw , 0.11 , Color ( 0.93 , 0.9 , 0.8 , 0.95 ) ) )      # matricola propria: quella stencil e' del vagone del treno
		var wst : = Decal . new ( )
		wst . name = "StellaVagone"
		wst . texture_albedo = _spray_star_tex ( )
		wst . size = Vector3 ( 0.9 , 0.5 , 0.9 )
		wst . modulate = Color ( 0.85 , 0.08 , 0.06 )
		wst . normal_fade = 0.0
		wst . position = Vector3 ( wx - 3.95 , 1.5 , zs )
		WagonFit . outside ( wst )
		wst . basis = Basis ( Vector3 . RIGHT , Vector3 . BACK , Vector3 . DOWN )
		o . add_child ( wst )
	await _yield("_energy_section:3910")
	var ax : = hx1 - 13.5
	var az : = hz1 - 1.3
	room_pts [ "m60" ] = [ o , Vector3 ( ax - 0.6 , 0.15 , az - 4.2 ) ]
	var ac1 : = _prop ( o , "crates" , Vector3 ( ax , 0.0 , az ) , PI )
	ac1 . name = "CasseM60"
	_lab_solid ( o , Vector3 ( ax , 0.4 , az ) , Vector3 ( 1.7 , 0.8 , 0.7 ) )
	var m6p : = Pickup . make ( "m60" )
	m6p . position = Vector3 ( ax - 0.1 , 0.95 , az )
	o . add_child ( m6p )
	var ac2 : = _prop ( o , "crates" , Vector3 ( ax + 2.4 , 0.0 , az ) , PI + 0.1 )
	ac2 . name = "CasseMunizioni"
	_lab_solid ( o , Vector3 ( ax + 2.4 , 0.4 , az ) , Vector3 ( 1.7 , 0.8 , 0.7 ) )
	for bk in 3 :
		var bp_ : = Pickup . make ( "belt" , 100 )
		bp_ . position = Vector3 ( ax + 1.8 + 0.6 * float ( bk ) , 0.95 , az + 0.05 )
		o . add_child ( bp_ )
	_label ( o , "EMERGENCY ARMORY - SECTOR B" , Vector3 ( ax + 1.2 , 2.1 , hz1 - 0.04 ) , PI , 0.07 , Color ( 0.9 , 0.85 , 0.3 , 0.95 ) )
	_label ( o , "АВАРИЙНЫЙ АРСЕНАЛ" , Vector3 ( ax + 1.2 , 1.8 , hz1 - 0.04 ) , PI , 0.05 , Color ( 0.85 , 0.2 , 0.15 , 0.95 ) )
	var arl : = OmniLight3D . new ( )
	arl . light_color = Color ( 1.0 , 0.7 , 0.35 )
	await _yield("_energy_section:3930")
	arl . light_energy = 1.6
	arl . omni_range = 5.5
	arl . shadow_enabled = false
	arl . position = Vector3 ( ax + 1.2 , 2.8 , az - 0.8 )
	o . add_child ( arl )
	for k in 14 :
		_neon_static ( o , Vector3 ( hx0 + 4.0 + float ( k ) * 3.0 , 4.92 , tz - 2.0 ) , true , 1.6 )
		_neon_static ( o , Vector3 ( hx0 + 4.0 + float ( k ) * 3.0 , 4.92 , tz + 4.5 ) , true , 1.6 )
	for k in 5 :
		var hl : = OmniLight3D . new ( )
		hl . light_color = Color ( 0.85 , 0.95 , 1.0 ) if k != 2 else Color ( 1.0 , 0.3 , 0.2 )
		hl . light_energy = 0.9
		hl . omni_range = 11.0
		hl . shadow_enabled = false
		hl . position = Vector3 ( hx0 + 6.0 + float ( k ) * 8.0 , 4.4 , hw )
		o . add_child ( hl )
	await _station_furnish ( o , hx0 + 1.0 , hx1 - 1.0 , hz0 , hz1 , tz + 2.0 , hz1 , 5.0 , [ [ xd - 2.6 , xd + 2.6 ] ] , [ "DEPARTURES" , "00:10 REACTOR SHAFT - STAFF ONLY" , "00:40 LABORATORY LINE - SUSPENDED" , "01:15 ENERGY LINE - NO SERVICE" ] , 41 )
	_label ( o , "ENERGY STATION" , Vector3 ( ( hx0 + hx1 ) / 2.0 , 3.6 , hz0 + 0.14 ) , 0.0 , 0.22 , Color ( 0.93 , 0.9 , 0.78 , 0.92 ) )
	_label ( o , "СТАНЦИЯ ЭНЕРГИИ" , Vector3 ( ( hx0 + hx1 ) / 2.0 , 3.1 , hz0 + 0.14 ) , 0.0 , 0.14 , Color ( 0.85 , 0.8 , 0.2 , 0.85 ) )
	_label ( o , "STAIRS TO REACTOR LEVELS -1 TO -3" , Vector3 ( xd , 3.6 , hz1 - 0.15 ) , PI , 0.07 , Color ( 0.9 , 0.9 , 0.85 , 0.95 ) )
	await _yield("_energy_section:3950")
	var zS : = hz1 + 10.0
	_lab_shell ( o , Vector3 ( xd , 0 , hz1 + 5.0 ) , Vector3 ( 2.8 , 4.2 , 10.0 ) , wall_m , floor_m , 103 , 12 )
	room_pts [ "scalecorr" ] = [ o , Vector3 ( xd , 0.15 , hz1 + 1.0 ) ]
	var cpp : = PB . new ( )
	for k in 3 :
		cpp . box ( Vector3 ( xd , 4.12 , hz1 + 1.8 + float ( k ) * 3.0 ) , Vector3 ( 2.8 , 0.14 , 0.2 ) , "steel" )
		var nside3 : = -1.0 if k % 2 == 0 else 1.0
		_wall_neon_static ( o , cpp , Vector3 ( xd + nside3 * 1.28 , 2.3 , hz1 + 2.3 + float ( k ) * 3.0 ) , nside3 , 1.4 )
	_prop ( o , "pipe_run_a" , Vector3 ( xd + 1.2 , 2.7 , hz1 + 4.4 ) , 0.0 )
	_prop ( o , "pipe_run_b" , Vector3 ( xd - 1.2 , 2.5 , hz1 + 4.4 ) , PI )
	for pe in [ [ 1.2 , 2.7 , 0.1 ] , [ -1.2 , 2.5 , 0.07 ] ] :
		cpp . cyl ( Vector3 ( xd + float ( pe [ 0 ] ) , float ( pe [ 1 ] ) , hz1 + 8.2 ) , float ( pe [ 2 ] ) , 0.08 , "steel" , Vector3 ( PI / 2.0 , 0 , 0 ) )
		cpp . box ( Vector3 ( xd + float ( pe [ 0 ] ) * 1.12 , float ( pe [ 1 ] ) - 0.3 , hz1 + 8.45 ) , Vector3 ( 0.2 , 0.7 , 0.25 ) , "steel" )
	for tx in [ -0.8 , 0.0 , 0.8 ] :
		for hz_off in [ 2.55 , 7.25 ] :
			_prop ( o , "cable_tray_a" if tx != 0.0 else "cable_tray_b" , Vector3 ( xd + tx , 3.88 , hz1 + hz_off ) , 0.0 )
	for k in 5 :
		cpp . cyl ( Vector3 ( xd + 0.2 + float ( k ) * 0.06 , 3.9 , hz1 + 9.55 ) , 0.05 , 0.1 , "dark" )
	cpp . cyl ( Vector3 ( xd + 1.0 , 3.3 , hz1 + 1.0 ) , 0.09 , 1.2 , "dark" )
	for k in 5 :
		cpp . box ( Vector3 ( xd , 0.012 , hz1 + 1.0 + float ( k ) * 2.0 ) , Vector3 ( 0.12 , 0.01 , 1.0 ) , "yellow" )
	await _yield("_energy_section:3971")
	o . add_child ( cpp . build ( "CorridoioScale" ) )
	_label ( o , "REACTOR STAIRS - STAFF ONLY" , Vector3 ( xd - 1.38 , 1.8 , hz1 + 4.0 ) , PI / 2.0 , 0.07 , Color ( 0.9 , 0.9 , 0.85 , 0.95 ) )
	var o2 : = Node3D . new ( )
	o2 . name = "PozzoScale"
	o2 . position = Vector3 ( xd + 6.8 , 0.0 , zS )
	o2 . rotation . y = - PI / 2.0
	o . add_child ( o2 )
	_lab_shell ( o2 , Vector3 ( 7.0 , -10.5 , 4.0 ) , Vector3 ( 14.0 , 15.1 , 8.0 ) , wall_m , floor_m , 101 , 3 )
	_shaft_east_wall ( o2 , wall_m )
	var dm : = MB . new ( 102 )
	dm . box ( Transform3D ( Basis . IDENTITY , Vector3 ( -0.1 , 2.3 , 2.8 ) ) , Vector3 ( 0.2 , 4.6 , 5.6 ) )
	dm . box ( Transform3D ( Basis . IDENTITY , Vector3 ( -0.1 , 2.3 , 8.1 ) ) , Vector3 ( 0.2 , 4.6 , 0.2 ) )
	dm . box ( Transform3D ( Basis . IDENTITY , Vector3 ( -0.1 , 3.9 , 6.8 ) ) , Vector3 ( 0.2 , 1.4 , 2.4 ) )
	dm . box ( Transform3D ( Basis . IDENTITY , Vector3 ( -0.1 , -2.3 , 4.0 ) ) , Vector3 ( 0.2 , 4.6 , 8.4 ) )
	dm . box ( Transform3D ( Basis . IDENTITY , Vector3 ( -0.1 , -8.75 , 4.0 ) ) , Vector3 ( 0.2 , 3.5 , 8.4 ) )
	dm . box ( Transform3D ( Basis . IDENTITY , Vector3 ( -0.1 , -5.8 , 1.4 ) ) , Vector3 ( 0.2 , 2.4 , 3.2 ) )
	dm . box ( Transform3D ( Basis . IDENTITY , Vector3 ( -0.1 , -5.8 , 6.6 ) ) , Vector3 ( 0.2 , 2.4 , 3.2 ) )
	o2 . add_child ( MB . instance ( dm . commit ( wall_m ) , "PareteIngressoPozzo" ) )
	_lab_solid ( o2 , Vector3 ( -0.1 , 2.3 , 2.8 ) , Vector3 ( 0.2 , 4.6 , 5.6 ) )
	_lab_solid ( o2 , Vector3 ( -0.1 , 2.3 , 8.1 ) , Vector3 ( 0.2 , 4.6 , 0.2 ) )
	await _yield("_energy_section:3991")
	_lab_solid ( o2 , Vector3 ( -0.1 , 3.9 , 6.8 ) , Vector3 ( 0.2 , 1.4 , 2.4 ) )
	_lab_solid ( o2 , Vector3 ( -0.1 , -2.3 , 4.0 ) , Vector3 ( 0.2 , 4.6 , 8.4 ) )
	_lab_solid ( o2 , Vector3 ( -0.1 , -8.75 , 4.0 ) , Vector3 ( 0.2 , 3.5 , 8.4 ) )
	_lab_solid ( o2 , Vector3 ( -0.1 , -5.8 , 1.4 ) , Vector3 ( 0.2 , 2.4 , 3.2 ) )
	_lab_solid ( o2 , Vector3 ( -0.1 , -5.8 , 6.6 ) , Vector3 ( 0.2 , 2.4 , 3.2 ) )
	_en_door ( o2 , Vector3 ( 0.0 , 0.0 , 6.8 ) , 2.4 , 3.1 , "" , true )
	var tq : = MeshInstance3D . new ( )
	var tqm : = QuadMesh . new ( )
	tqm . size = Vector2 ( 0.46 , 0.46 )
	tq . mesh = tqm
	var tmat : = StandardMaterial3D . new ( )
	tmat . albedo_texture = _trefoil_tex ( )
	tmat . roughness = 0.7
	tq . material_override = tmat
	tq . position = Vector3 ( -0.23 , 3.85 , 5.95 )
	tq . rotation . y = - PI / 2.0
	tq . name = "TrifoglioRadioattivo"
	o2 . add_child ( tq )
	var plp : = PB . new ( )
	plp . box ( Vector3 ( -0.2 , 3.85 , 7.3 ) , Vector3 ( 0.05 , 0.6 , 1.8 ) , "dark" )
	await _yield("_energy_section:4011")
	plp . box ( Vector3 ( -0.22 , 3.85 , 7.3 ) , Vector3 ( 0.02 , 0.52 , 1.72 ) , "yellow" )
	plp . box ( Vector3 ( -0.235 , 3.85 , 7.3 ) , Vector3 ( 0.02 , 0.46 , 1.66 ) , "dark" )
	o2 . add_child ( plp . build ( "TargaReattore" ) )
	_label ( o2 , "ЗОНА ЯДЕРНОГО" , Vector3 ( -0.255 , 3.95 , 7.3 ) , - PI / 2.0 , 0.08 , Color ( 0.96 , 0.8 , 0.1 , 0.98 ) , false , 1.55 )
	_label ( o2 , "РЕАКТОРА" , Vector3 ( -0.255 , 3.74 , 7.3 ) , - PI / 2.0 , 0.05 , Color ( 0.96 , 0.8 , 0.1 , 0.98 ) , false , 1.55 )
	var sb : = PB . new ( )
	var la : = 6.8
	var lb : = 1.2
	var slabs : = [ [ 2.0 , 0.0 , 4.0 ] , [ 12.0 , -3.5 , 4.0 ] , [ 2.0 , -7.0 , 4.0 ] ]
	for sl in slabs :
		sb . box ( Vector3 ( float ( sl [ 0 ] ) , float ( sl [ 1 ] ) - 0.15 , 4.0 ) , Vector3 ( float ( sl [ 2 ] ) , 0.3 , 8.0 ) , "grey" )
		_lab_solid ( o2 , Vector3 ( float ( sl [ 0 ] ) , float ( sl [ 1 ] ) - 0.15 , 4.0 ) , Vector3 ( float ( sl [ 2 ] ) , 0.3 , 8.0 ) )
	_stair_flight ( o2 , sb , Vector3 ( 4.0 , 0.0 , la ) , Vector3 ( 10.0 , -3.5 , la ) , 2.0 , -1.0 )
	_stair_flight ( o2 , sb , Vector3 ( 10.0 , -3.5 , lb ) , Vector3 ( 4.0 , -7.0 , lb ) , 2.0 , 1.0 )
	_stair_flight ( o2 , sb , Vector3 ( 4.0 , -7.0 , la ) , Vector3 ( 10.0 , -10.5 , la ) , 2.0 , -1.0 )
	_rail_edge ( o2 , sb , Vector3 ( 4.0 , 0.0 , 2.85 ) , true , 5.7 )
	_rail_edge ( o2 , sb , Vector3 ( 10.0 , -3.5 , 4.0 ) , true , 3.4 )
	_rail_edge ( o2 , sb , Vector3 ( 4.0 , -7.0 , 4.0 ) , true , 3.4 )
	var pz : Array = [ 0.7 , 1.6 , 6.4 , 7.3 ]
	for k in 4 :
		sb . cyl ( Vector3 ( 13.7 , -5.0 , float ( pz [ k ] ) ) , 0.12 + 0.03 * float ( k % 2 ) , 15.0 , "grey" )
	# zoccolo giallo della parete est del pozzo: interrotto davanti al varco della porta nucleare (z 2.65..5.35), cosi' la porta si vede per intero
	await _yield("_energy_section:4033")
	sb . box ( Vector3 ( 13.9 , -10.2 , 1.2 ) , Vector3 ( 0.1 , 0.5 , 2.4 ) , "yellow" )
	sb . box ( Vector3 ( 13.9 , -10.2 , 6.8 ) , Vector3 ( 0.1 , 0.5 , 2.4 ) , "yellow" )
	o2 . add_child ( sb . build ( "PozzoEnergia" ) )
	for lv in 3 :
		var ly : = -3.5 * float ( lv )
		_neon_static ( o2 , Vector3 ( 2.0 , ly + 3.2 , 4.0 ) , false , 3.0 )
		_neon_static ( o2 , Vector3 ( 12.0 , ly - 0.3 , 4.0 ) , false , 3.0 )
	_spray_label ( o2 , "УРОВЕНЬ -1" , Vector3 ( 7.0 , 1.9 , 7.95 ) , PI , 0.42 , Color ( 1.0 , 0.9 , 0.2 ) , 7.0 )
	_spray_label ( o2 , "УРОВЕНЬ -2" , Vector3 ( 13.96 , 0.9 , 4.0 ) , - PI / 2.0 , 0.42 , Color ( 1.0 , 0.9 , 0.2 ) , 7.0 )
	_spray_label ( o2 , "УРОВЕНЬ -3" , Vector3 ( 7.0 , -5.1 , 0.05 ) , 0.0 , 0.42 , Color ( 1.0 , 0.9 , 0.2 ) , 7.0 )
	_nuclear_door ( o2 )
	nest = EggNest . make ( )
	nest . position = Vector3 ( 11.3 , -6.9 , 4.0 )
	o2 . add_child ( nest )
	nest . spawn_cb = Callable ( self , "_nest_guard" )
	nest . spawn_small_cb = Callable ( self , "_nest_spiderling" )      # Ragnetti che escono dalle uova rotte
	_prop ( o2 , "nest_hanger" , nest . position , 0.0 )      # Trave da parete a parete e quattro catene che reggono il nido (modello proprio tools/blender/nest_hanger.py)
	for csk in 3 :      # Ragni che camminano sul soffitto attorno al nido (IK a zampe singole, raggio per punta)
		var cs : = ClimbSpider . make ( 0.3 )
		o2 . add_child ( cs )
		cs . position = nest . position + Vector3 ( -1.5 + float ( csk ) * 1.6 , 0.3 , -1.6 + float ( csk ) * 1.3 )
		cs . call_deferred ( "snap" )
	await _yield("_energy_section:4054")
	room_pts [ "nido" ] = [ o2 , Vector3 ( 5.0 , -10.45 , 4.0 ) ]
	_label ( o2 , "CAUTION - BIOLOGICAL HAZARD" , Vector3 ( 13.93 , -8.2 , 2.2 ) , - PI / 2.0 , 0.07 , Color ( 0.9 , 0.75 , 0.1 , 0.95 ) )
	reactor = ReactorRoom . new ( )
	o2 . add_child ( reactor )
	reactor . build ( self , wall_m , floor_m )
	reactor_o2 = o2
	room_pts [ "reactor" ] = [ reactor , Vector3 ( 21.0 , -10.35 , 4.0 ) ]
	room_pts [ "reactorlobby" ] = [ reactor , Vector3 ( 15.5 , -10.35 , 4.0 ) ]
	room_pts [ "duct" ] = [ reactor , Vector3 ( 21.6 , -10.35 , 13.0 ) ]
	room_pts [ "hall" ] = [ reactor , Vector3 ( 30.0 , -10.35 , 4.0 ) ]
	reactor . finished . connect ( _reactor_finished )
	await _stair_rooms ( o2 , wall_m , floor_m )
	var gl : = OmniLight3D . new ( )
	gl . light_color = Color ( 0.3 , 1.0 , 0.5 )
	gl . light_energy = 0.5      # Ambiente del nido quasi al buio
	gl . omni_range = 9.0
	gl . shadow_enabled = false
	gl . position = Vector3 ( 11.0 , -9.0 , 4.0 )
	o2 . add_child ( gl )
	var gl2 : = OmniLight3D . new ( )
	await _yield("_energy_section:4074")
	gl2 . light_color = Color ( 0.85 , 0.95 , 1.0 )
	gl2 . light_energy = 0.8
	gl2 . omni_range = 8.0
	gl2 . shadow_enabled = false
	gl2 . position = Vector3 ( 7.0 , 1.5 , 4.0 )
	o2 . add_child ( gl2 )
func _shaft_east_wall ( o2 : Node3D , wall_m : Material ) -> void :
	var wm : = MB . new ( 103 )
	var parts : Array = [
		[ Vector3 ( 14.1 , -7.0 , 1.3 ) , Vector3 ( 0.2 , 7.0 , 2.7 ) ] ,
		[ Vector3 ( 14.1 , -7.0 , 6.7 ) , Vector3 ( 0.2 , 7.0 , 2.7 ) ] ,
		[ Vector3 ( 14.1 , -5.4 , 4.0 ) , Vector3 ( 0.2 , 3.8 , 2.7 ) ] ,
		[ Vector3 ( 14.1 , 1.8 , 4.0 ) , Vector3 ( 0.2 , 5.6 , 8.4 ) ] ,
		[ Vector3 ( 14.1 , -2.25 , 1.45 ) , Vector3 ( 0.2 , 2.5 , 3.1 ) ] ,
		[ Vector3 ( 14.1 , -2.25 , 6.55 ) , Vector3 ( 0.2 , 2.5 , 3.1 ) ] ]
	for pr in parts :
		wm . box ( Transform3D ( Basis . IDENTITY , pr [ 0 ] as Vector3 ) , pr [ 1 ] as Vector3 )
		_lab_solid ( o2 , pr [ 0 ] as Vector3 , pr [ 1 ] as Vector3 )
	o2 . add_child ( MB . instance ( wm . commit ( wall_m ) , "PareteEstPozzo" ) )
func _nuke_solid ( parent : Node3D , pos : Vector3 , size : Vector3 ) -> Node :
	var b : = StaticBody3D . new ( )
	var cs : = CollisionShape3D . new ( )
	var sh : = BoxShape3D . new ( )
	sh . size = size
	cs . shape = sh
	cs . position = pos
	b . add_child ( cs )
	parent . add_child ( b )
	return b
var reactor : ReactorRoom
var reactor_o2 : Node3D
func _reactor_finished ( escaped : bool ) -> void :
	var pl = level . player if level != null else null
	if pl == null :
		return
	reactor . reset_camera ( )
	var cl : = CanvasLayer . new ( )
	cl . layer = 30
	cl . process_mode = Node . PROCESS_MODE_ALWAYS
	pl . get_tree ( ) . root . add_child ( cl )
	var bg : = ColorRect . new ( )
	bg . set_anchors_and_offsets_preset ( Control . PRESET_FULL_RECT )
	bg . color = Color ( 1 , 1 , 1 , 0.0 ) if not escaped else Color ( 0 , 0 , 0 , 0.0 )
	cl . add_child ( bg )
	var outdoor : FinalScene = null
	if escaped :
		outdoor = FinalScene . new ( )
		cl . add_child ( outdoor )
	var lab : = Label . new ( )
	lab . set_anchors_and_offsets_preset ( Control . PRESET_FULL_RECT )
	lab . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lab . vertical_alignment = VERTICAL_ALIGNMENT_TOP if escaped else VERTICAL_ALIGNMENT_CENTER
	lab . autowrap_mode = TextServer . AUTOWRAP_WORD_SMART
	lab . add_theme_font_size_override ( "font_size" , 26 if escaped else 30 )
	lab . add_theme_color_override ( "font_color" , Color ( 0.95 , 0.85 , 0.5 ) if escaped else Color ( 0.9 , 0.1 , 0.05 ) )
	lab . text = tr ( "MSG_END_ESCAPE" ) if escaped else tr ( "MSG_END_BLAST" )
	if escaped and Secrets . has_flag ( "vault" ) :
		lab . text += "\n\n" + tr ( "MSG_END_VAULT_LEFT" if Secrets . has_flag ( "sample_left" ) else "MSG_END_VAULT_TRUTH" )
	lab . modulate . a = 0.0
	if escaped :
		lab . offset_top = 36.0
		var band : = ColorRect . new ( )
		band . color = Color ( 0 , 0 , 0 , 0.0 )
		lab . add_theme_constant_override ( "outline_size" , 10 )
		lab . add_theme_color_override ( "font_outline_color" , Color ( 0.05 , 0.03 , 0.0 , 0.95 ) )
		band . position = Vector2 . ZERO
		band . size = Vector2 ( 4000 , 250 )
		cl . add_child ( band )
	cl . add_child ( lab )
	var ld : Control = null
	if escaped :      # La scena finale parte dal nero: LOADING finche' non si accende
		ld = ( load ( "res://scripts/ui/loading_screen.gd" ) as GDScript ) . call ( "attach" , cl , - 1 , "LOADING" , 0.0 )
		ld . set ( "auto_fill" , true )
	Music . set_zone ( "" )
	if not escaped :
		Sfx . play ( "explosion" , 2.0 , 0.6 )
	else :
		Music . stinger ( "st_win" )
	var tw : = cl . create_tween ( )
	if not escaped :
		tw . tween_property ( bg , "color:a" , 1.0 , 0.25 )
		tw . tween_property ( bg , "color" , Color ( 0 , 0 , 0 , 1 ) , 1.5 )
	else :
		tw . tween_property ( bg , "color:a" , 1.0 , 1.5 )
		tw . tween_callback ( ld . dismiss . bind ( 1.5 ) )
		tw . tween_property ( outdoor , "light" , 1.0 , 2.0 )
		tw . tween_interval ( 31.5 )
	tw . tween_property ( lab , "modulate:a" , 1.0 , 1.0 )
	if escaped :      # Un tocco salta la scena e porta subito al testo finale
		outdoor . skip_requested . connect ( func ( ) : tw . custom_step ( maxf ( 0.0 , 35.0 - tw . get_total_elapsed_time ( ) ) ) )
	tw . tween_interval ( ( 9.0 + ( 4.0 if Secrets . has_flag ( "vault" ) else 0.0 ) ) if escaped else 5.0 )
	tw . tween_callback ( func ( ) :
		GameState . flags [ "ending" ] = "win" if escaped else "dead"
		cl . queue_free ( )
		GameState . player_died . emit ( ) )
func _nuke_use ( ) -> void :
	if nuke_col == null :
		return
	if not bool ( comms_sw [ "droid" ] ) :
		GameState . say ( "MSG_NUKE_SEALED" )
		Sfx . play ( "click" , -6.0 , 0.6 )
		return
	if not reactor_key :
		GameState . say ( "MSG_NUKE_NEEDKEY" )
		Objectives . lead ( "reactorkey" )
		Sfx . play ( "click" , -6.0 , 0.6 )
		return
	GameState . key_used ( "reactor" )
	nuke_col . queue_free ( )
	nuke_col = null
	GameState . say ( "MSG_NUKE_OPEN" )
	Sfx . play ( "clang" , -3.0 , 0.5 )
	var tw : = nuke_node . create_tween ( )
	tw . tween_property ( nuke_node , "position:y" , -3.4 , 2.0 )
func _nuclear_door ( o2 : Node3D ) -> void :
	var pb : = PB . new ( )
	var y0 : = -10.5
	pb . box ( Vector3 ( 13.95 , y0 + 1.6 , 4.0 ) , Vector3 ( 0.2 , 3.2 , 2.7 ) , "yellow" )
	pb . box ( Vector3 ( 13.8 , y0 + 1.55 , 4.0 ) , Vector3 ( 0.14 , 3.1 , 2.4 ) , "steel" )
	pb . box ( Vector3 ( 13.72 , y0 + 1.55 , 4.0 ) , Vector3 ( 0.03 , 2.9 , 2.2 ) , "grey" )
	for k in 5 :
		pb . box ( Vector3 ( 13.7 , y0 + 0.4 + float ( k ) * 0.6 , 4.0 ) , Vector3 ( 0.03 , 0.06 , 2.2 ) , "dark" )
	for sz in [ -1.0 , 1.0 ] :
		for k in 6 :
			pb . cyl ( Vector3 ( 13.7 , y0 + 0.3 + float ( k ) * 0.55 , 4.0 + sz * 1.05 ) , 0.03 , 0.03 , "rust" , Vector3 ( 0 , 0 , PI / 2.0 ) , 8 )
		pb . box ( Vector3 ( 13.86 , y0 + 0.5 , 4.0 + sz * 1.3 ) , Vector3 ( 0.18 , 0.3 , 0.2 ) , "dark" )
		pb . box ( Vector3 ( 13.86 , y0 + 2.6 , 4.0 + sz * 1.3 ) , Vector3 ( 0.18 , 0.3 , 0.2 ) , "dark" )
	pb . cyl ( Vector3 ( 13.64 , y0 + 1.5 , 4.0 ) , 0.36 , 0.05 , "red" , Vector3 ( 0 , 0 , PI / 2.0 ) , 20 )
	pb . cyl ( Vector3 ( 13.6 , y0 + 1.5 , 4.0 ) , 0.08 , 0.1 , "steel" , Vector3 ( 0 , 0 , PI / 2.0 ) , 10 )
	for k in 3 :
		pb . box ( Vector3 ( 13.6 , y0 + 1.5 , 4.0 ) , Vector3 ( 0.04 , 0.72 , 0.04 ) , "steel" , Vector3 ( float ( k ) * PI / 3.0 , 0 , 0 ) )
	pb . box ( Vector3 ( 13.7 , y0 + 2.25 , 3.2 ) , Vector3 ( 0.06 , 0.34 , 0.3 ) , "dark" )
	pb . box ( Vector3 ( 13.66 , y0 + 2.25 , 3.2 ) , Vector3 ( 0.02 , 0.08 , 0.08 ) , "screen_r" )
	pb . box ( Vector3 ( 13.7 , y0 + 0.8 , 4.0 + 0.7 ) , Vector3 ( 0.1 , 0.1 , 0.3 ) , "steel" )
	nuke_node = pb . build ( "PortaNucleare" )
	o2 . add_child ( nuke_node )
	nuke_col = _nuke_solid ( o2 , Vector3 ( 13.8 , y0 + 1.55 , 4.0 ) , Vector3 ( 0.3 , 3.1 , 2.7 ) )
	if _gsign ( nuke_node , "sign_reactor" , Vector3 ( 13.64 , y0 + 2.45 , 4.0 ) , - PI / 2.0 ) == null :      # cartello sul portone: scende con lui (su o2 restava sospeso nel varco aperto) #: al posto del quad col trifoglio e delle due scritte
		var tq : = MeshInstance3D . new ( )
		var tqm : = QuadMesh . new ( )
		tqm . size = Vector2 ( 0.5 , 0.5 )
		tq . mesh = tqm
		var tmat : = StandardMaterial3D . new ( )
		tmat . albedo_texture = _trefoil_tex ( )
		tq . material_override = tmat
		tq . position = Vector3 ( 13.69 , y0 + 2.4 , 4.7 )
		tq . rotation . y = - PI / 2.0
		o2 . add_child ( tq )
		_label ( o2 , "REACTOR HALL - SEALED" , Vector3 ( 13.69 , y0 + 0.95 , 4.0 ) , - PI / 2.0 , 0.07 , Color ( 0.85 , 0.15 , 0.1 , 0.95 ) , false , 1.9 )
		_label ( o2 , "RADIATION - NO ENTRY" , Vector3 ( 13.69 , y0 + 0.7 , 4.0 ) , - PI / 2.0 , 0.05 , Color ( 0.9 , 0.85 , 0.2 , 0.95 ) , false , 1.9 )
	_spray_label ( o2 , "ЯДЕРНАЯ ЭЛЕКТРОСТАНЦИЯ" , Vector3 ( 13.96 , y0 + 4.25 , 4.0 ) , - PI / 2.0 , 0.32 , Color ( 0.95 , 0.9 , 0.15 ) , 6.2 )
	var ni : = Interactable . new ( )
	ni . prompt = "LBL_NUKE_DOOR"
	ni . reach = 2.6
	ni . position = Vector3 ( 12.9 , y0 + 1.2 , 4.0 )
	ni . callback = func ( ) : _nuke_use ( )
	o2 . add_child ( ni )
var scr_anim : Array = [ ]
var room_pts : Dictionary = { }
var nuke_node : Node3D
var manhole : Manhole
var nest : EggNest
var manhole_warned : = false
var manhole_ann := false      # Allarme anticipato del tombino gia' dato
var vent_ann := false         # Allarme anticipato del corridoio amministrativo
var manhole_dead : = false
var manhole_test : = false
var manhole_fx_test := false     # In prova la caduta con effetti gira lo stesso (senza uccidere)
var manhole_fall_done := false      # Sequenza di caduta finita
var manhole_fall_s := 0.0      # durata misurata della caduta (s)
var manhole_fall_depth := 0.0      # metri scesi rispetto all'ingresso nel foro
var manhole_wave : = 0
var manhole_t : = 0.0
var bunker_cmd : Node3D
var code_hint_t : = -1000.0
var code_hint_n : = 0
var code_away : = false
var nuke_col : Node
func room_global ( nm : String ) -> Variant :
	if not room_pts . has ( nm ) :
		return null
	var rp : Array = room_pts [ nm ]
	if rp [ 0 ] == null or not is_instance_valid ( rp [ 0 ] ) :
		return null
	return ( rp [ 0 ] as Node3D ) . to_global ( rp [ 1 ] as Vector3 )
func debug_open_all ( ) -> void :
	office_key = true
	lab_sector_key = true
	dc_key = true
	reactor_key = true
	labs_open = true
	debug_lab_on ( )
	for i in 2 :
		if not dc_door_open [ i ] :
			open_dc_door ( i )
	if not comms_open :
		open_comms_door ( )
	if nuke_node != null :
		nuke_node . visible = false
		for c in nuke_node . get_children ( ) :
			pass
	if nuke_col != null :
		nuke_col . queue_free ( )
		nuke_col = null
var scr_spin : Array = [ ]
static var _tex_cache2 : Dictionary = { }
static func _scope_tex ( kind : int ) -> Texture2D :
	if _tex_cache2 . has ( kind ) :
		return _tex_cache2 [ kind ]
	var png : String = ""      # pista H: schermate con testo inglese stile 1992 (tools/blender/pista_h/screens.py)
	if kind >= 0 and kind <= 2 :
		png = [ "scr_wall_0" , "scr_wall_1" , "scr_wall_2" ] [ kind ]
	elif kind >= 10 and kind <= 11 :
		png = [ "scr_crt_0" , "scr_crt_1" ] [ kind - 10 ]
	if png != "" and ResourceLoader . exists ( "res://assets/tex/pista_h/%s.png" % png ) :
		_tex_cache2 [ kind ] = load ( "res://assets/tex/pista_h/%s.png" % png )
		return _tex_cache2 [ kind ]
	var w : = 128
	var h : = 96
	var img : = Image . create ( w , h , false , Image . FORMAT_RGB8 )
	var bg : = Color ( 0.02 , 0.07 , 0.04 ) if kind != 1 else Color ( 0.08 , 0.05 , 0.01 )
	var fg : = Color ( 0.35 , 1.0 , 0.5 ) if kind != 1 else Color ( 1.0 , 0.7 , 0.15 )
	img . fill ( bg )
	for x in w :
		for y in h :
			if x % 16 == 0 or y % 16 == 0 :
				img . set_pixel ( x , y , bg . lerp ( fg , 0.18 ) )
	if kind == 0 :
		for x in w :
			var yy : = int ( h / 2.0 + sin ( TAU * 3.0 * x / w ) * 22.0 + sin ( TAU * 11.0 * x / w ) * 6.0 )
			for dy in [ -1 , 0 , 1 ] :
				img . set_pixel ( x , clampi ( yy + dy , 0 , h - 1 ) , fg )
	elif kind == 1 :
		for k in 16 :
			var bh : = int ( 10.0 + 60.0 * absf ( sin ( float ( k ) * 1.7 + 0.5 ) ) )
			for x in range ( k * 8 + 1 , k * 8 + 7 ) :
				for y in range ( h - bh , h ) :
					img . set_pixel ( x , y , fg . darkened ( 0.2 if k % 2 == 0 else 0.0 ) )
	else :
		for x in w :
			var yy2 : = int ( h * 0.6 - 18.0 * sin ( TAU * 2.0 * x / w ) - 6.0 * sin ( TAU * 7.0 * x / w ) )
			img . set_pixel ( x , clampi ( yy2 , 0 , h - 1 ) , fg )
			img . set_pixel ( x , clampi ( yy2 + 1 , 0 , h - 1 ) , fg )
			if x % 6 < 3 :
				img . set_pixel ( x , 20 , Color ( 1.0 , 0.25 , 0.2 ) )
	var t : = ImageTexture . create_from_image ( img )
	_tex_cache2 [ kind ] = t
	return t
static func _plant_map_tex ( ) -> ImageTexture :
	if _tex_cache2 . has ( 100 ) :
		return _tex_cache2 [ 100 ]
	var w : = 256
	var h : = 160
	var img : = Image . create ( w , h , false , Image . FORMAT_RGB8 )
	img . fill ( Color ( 0.12 , 0.2 , 0.15 ) )
	var line : = func ( x0 : int , y0 : int , x1 : int , y1 : int , c : Color ) -> void :
		var n : = maxi ( absi ( x1 - x0 ) , absi ( y1 - y0 ) )
		for i in n + 1 :
			var f : = float ( i ) / float ( maxi ( n , 1 ) )
			var px : = int ( lerpf ( float ( x0 ) , float ( x1 ) , f ) )
			var py : = int ( lerpf ( float ( y0 ) , float ( y1 ) , f ) )
			for d in [ 0 , 1 ] :
				if px + d < w and py < h :
					img . set_pixel ( px + d , py , c )
	var rect : = func ( x0 : int , y0 : int , x1 : int , y1 : int , c : Color ) -> void :
		for x in range ( x0 , x1 ) :
			for y in range ( y0 , y1 ) :
				img . set_pixel ( x , y , c )
	var red : = Color ( 0.9 , 0.2 , 0.15 )
	var blue : = Color ( 0.3 , 0.55 , 0.95 )
	var wht : = Color ( 0.9 , 0.9 , 0.8 )
	var amb : = Color ( 0.95 , 0.75 , 0.2 )
	rect . call ( 20 , 50 , 70 , 110 , Color ( 0.5 , 0.52 , 0.5 ) )
	for y in range ( 60 , 100 ) :
		for x in range ( 30 , 60 ) :
			if ( x - 45 ) * ( x - 45 ) + ( y - 80 ) * ( y - 80 ) < 200 :
				img . set_pixel ( x , y , red )
	rect . call ( 110 , 40 , 150 , 70 , Color ( 0.45 , 0.5 , 0.55 ) )
	rect . call ( 110 , 90 , 150 , 120 , Color ( 0.45 , 0.5 , 0.55 ) )
	rect . call ( 190 , 30 , 230 , 130 , Color ( 0.4 , 0.45 , 0.42 ) )
	for k in 3 :
		rect . call ( 196 + k * 12 , 40 , 204 + k * 12 , 120 , blue . darkened ( 0.3 ) )
	line . call ( 70 , 70 , 110 , 55 , red )
	line . call ( 70 , 90 , 110 , 105 , red )
	line . call ( 150 , 55 , 190 , 55 , blue )
	line . call ( 150 , 105 , 190 , 105 , blue )
	line . call ( 190 , 135 , 40 , 135 , blue )
	line . call ( 40 , 135 , 40 , 110 , blue )
	line . call ( 130 , 20 , 130 , 40 , wht )
	line . call ( 20 , 20 , 235 , 20 , amb )
	line . call ( 20 , 145 , 235 , 145 , amb )
	for k in 12 :
		rect . call ( 30 + k * 18 , 8 , 36 + k * 18 , 14 , [ red , amb , Color ( 0.3 , 0.9 , 0.4 ) ] [ k % 3 ] )
	var t : = ImageTexture . create_from_image ( img )
	_tex_cache2 [ 100 ] = t
	return t
func _anim_screen ( parent : Node3D , pos : Vector3 , size : Vector2 , yaw : float , kind : int , spd : float , col : = Color ( 1 , 1 , 1 ) ) -> MeshInstance3D :
	var q : = MeshInstance3D . new ( )
	var qm : = QuadMesh . new ( )
	qm . size = size
	q . mesh = qm
	var m : = StandardMaterial3D . new ( )
	m . albedo_texture = _scope_tex ( ( 10 + kind % 2 ) if size . x / size . y < 1.4 else kind )
	m . shading_mode = BaseMaterial3D . SHADING_MODE_UNSHADED
	m . albedo_color = col
	m . texture_filter = BaseMaterial3D . TEXTURE_FILTER_NEAREST
	q . material_override = m
	q . position = pos
	q . rotation . y = yaw
	parent . add_child ( q )
	scr_anim . append ( [ m , spd , 1.0 , q , kind <= 2 or size . x / size . y < 1.4 ] )      # 5o: schermo di testo (scorre a righe)
	return q
var snack_buys : = 0
var ghost_last : = -1
var ghost_n : = 0
func _scr_anim_step ( pl : Node3D , t : float ) -> void :
	for nd in comms_needles :
		var nn : Node3D = nd [ 0 ]
		if nn != null and is_instance_valid ( nn ) :
			nn . rotation . z = float ( nd [ 1 ] ) + sin ( t * float ( nd [ 3 ] ) + float ( nd [ 4 ] ) ) * float ( nd [ 2 ] )
	if not comms_cyc . is_empty ( ) and pl . global_position . distance_to ( comms_cyc [ 0 ] [ 0 ] . global_position ) < 16.0 :
		for cy in comms_cyc :
			var lb : Label3D = cy [ 0 ]
			var lines : Array = cy [ 1 ]
			lb . text = String ( lines [ int ( t / float ( cy [ 2 ] ) ) % lines . size ( ) ] )
	if bool ( comms_sw [ "radio" ] ) and comms_radio_lbl != null and pl . global_position . distance_to ( comms_radio_lbl . global_position ) < 9.0 and randf ( ) < 0.03 :
		Sfx . play ( "click" , -24.0 , randf_range ( 0.25 , 0.5 ) )
	if bool ( comms_sw [ "radio" ] ) and int ( comms_sw [ "freq" ] ) == 1 and comms_radio_lbl != null and pl . global_position . distance_to ( comms_radio_lbl . global_position ) < 7.0 :
		var gi : = int ( t / 13.0 )
		if gi != ghost_last :
			ghost_last = gi
			ghost_n += 1
			GameState . say ( "MSG_GHOST_%d" % [ ( ghost_n - 1 ) % 4 + 1 ] )
			Sfx . play ( "static" , -10.0 )
			if ghost_n >= 3 :
				Secrets . set_flag ( "ghost_radio" )
	for sr in scr_spin :
		var sn : Node3D = sr [ 0 ]
		if sn != null and is_instance_valid ( sn ) and float ( sr [ 1 ] ) > 0.0 and sn . global_position . distance_to ( pl . global_position ) < 14.0 :
			sn . rotation . x = t * float ( sr [ 1 ] )
	for rec in scr_anim :
		var q : Node3D = rec [ 3 ]
		if q == null or not is_instance_valid ( q ) :
			continue
		if q . global_position . distance_to ( pl . global_position ) > 14.0 :
			continue
		var m : StandardMaterial3D = rec [ 0 ]
		if rec . size ( ) > 4 and bool ( rec [ 4 ] ) :      # testo: scorre a righe, in verticale, piano
			m . uv1_offset . y = 0.0      # testo fermo (niente giunzione), resta lo sfarfallio
		else :
			m . uv1_offset . x = fmod ( t * float ( rec [ 1 ] ) , 1.0 )
		var fl : = 0.82 + 0.18 * sin ( t * 37.0 + float ( rec [ 1 ] ) * 5.0 ) * sin ( t * 3.1 )
		m . albedo_color = Color ( fl , fl , fl )
func _scr_frame ( pb : PB , pos : Vector3 , size : Vector2 , yaw : float ) -> void :
	var b : = Basis . from_euler ( Vector3 ( 0 , yaw , 0 ) )
	pb . boxx ( Transform3D ( b , pos ) , Vector3 ( size . x + 0.12 , size . y + 0.12 , 0.12 ) , "dark" )
func _stair_rooms ( o2 : Node3D , wall_m : Material , floor_m : Material ) -> void :
	var a : = Node3D . new ( )
	a . name = "StanzaQuadri"
	o2 . add_child ( a )
	room_pts [ "quadri" ] = [ a , Vector3 ( 16.0 , -3.4 , 4.0 ) ]
	_lab_shell ( a , Vector3 ( 17.4 , -3.5 , 4.0 ) , Vector3 ( 6.4 , 2.9 , 7.0 ) , wall_m , floor_m , 111 , 1 )
	var pa : = PB . new ( )
	var sw : Array = [ 1.0 , 2.2 , 5.8 , 7.0 ]
	for k in 4 :
		var z : float = float ( sw [ k ] )
		_prop ( a , "switch_cabinet" , Vector3 ( 20.2 , -3.5 , z ) , - PI / 2.0 )
	_lab_solid ( a , Vector3 ( 20.2 , -2.4 , 4.0 ) , Vector3 ( 0.8 , 2.2 , 7.0 ) )
	pa . box ( Vector3 ( 17.4 , -3.5 + 2.65 , 6.6 ) , Vector3 ( 5.6 , 0.05 , 0.5 ) , "steel" )
	for k in 5 :
		pa . cyl ( Vector3 ( 17.4 , -3.5 + 2.7 , 6.45 + float ( k ) * 0.07 ) , 0.03 , 5.6 , [ "dark" , "red" , "dark" , "rust" , "dark" ] [ k ] , Vector3 ( 0 , 0 , PI / 2.0 ) , 8 )
	_prop ( a , "pipe_manifold" , Vector3 ( 17.2 , -3.5 , 0.62 ) , 0.0 )
	pa . box ( Vector3 ( 16.4 , -3.5 + 0.45 , 7.0 ) , Vector3 ( 1.4 , 0.06 , 0.7 ) , "wood" )
	for sx in [ -0.6 , 0.6 ] :
		pa . box ( Vector3 ( 16.4 + sx , -3.5 + 0.22 , 7.0 ) , Vector3 ( 0.06 , 0.44 , 0.6 ) , "steel" )
	_lab_solid ( a , Vector3 ( 16.4 , -3.5 + 0.25 , 7.0 ) , Vector3 ( 1.4 , 0.5 , 0.7 ) )
	await _yield("_stair_rooms:4435")
	pa . cyl ( Vector3 ( 16.0 , -3.5 + 0.55 , 7.0 ) , 0.16 , 0.18 , "rust" , Vector3 ( PI / 2.0 , 0 , 0 ) , 14 )
	_prop ( a , "oildrum_green" , Vector3 ( 15.5 , -3.5 , 5.4 ) , 0.4 )
	_prop ( a , "oildrum_red" , Vector3 ( 15.5 , -3.5 , 4.8 ) , 1.9 )
	_lab_solid ( a , Vector3 ( 15.5 , -3.5 + 0.45 , 5.1 ) , Vector3 ( 0.6 , 0.9 , 1.2 ) )
	_prop ( a , "first_aid_box" , Vector3 ( 14.3 , -3.5 + 1.4 , 6.6 ) , PI / 2.0 )
	pa . box ( Vector3 ( 19.0 , -3.5 + 0.012 , 4.0 ) , Vector3 ( 0.1 , 0.012 , 7.0 ) , "yellow" )
	pa . box ( Vector3 ( 14.15 , -3.5 + 2.45 , 4.0 ) , Vector3 ( 0.3 , 0.1 , 2.1 ) , "yellow" )
	pa . box ( Vector3 ( 14.15 , -3.5 + 1.2 , 3.05 ) , Vector3 ( 0.3 , 2.4 , 0.1 ) , "yellow" )
	pa . box ( Vector3 ( 14.15 , -3.5 + 1.2 , 4.95 ) , Vector3 ( 0.3 , 2.4 , 0.1 ) , "yellow" )
	a . add_child ( pa . build ( "ArredoQuadri" ) )
	_label ( a , "SWITCHGEAR ROOM" , Vector3 ( 20.58 , -3.5 + 2.55 , 4.0 ) , - PI / 2.0 , 0.2 , Color ( 0.93 , 0.9 , 0.78 , 0.95 ) , false , 4.0 )
	if _gsign ( a , "sign_high_voltage" , Vector3 ( 20.56 , -3.5 + 1.6 , 4.0 ) , - PI / 2.0 ) == null :
		_label ( a , "HIGH VOLTAGE - AUTHORIZED STAFF ONLY" , Vector3 ( 20.58 , -3.5 + 2.2 , 4.0 ) , - PI / 2.0 , 0.09 , Color ( 0.8 , 0.12 , 0.08 , 0.95 ) , false , 3.2 )
	if _gsign ( a , "sign_no_flame" , Vector3 ( 14.31 , -3.5 + 1.6 , 1.6 ) , PI / 2.0 ) == null :
		_label ( a , "NO SMOKING - NO OPEN FLAME" , Vector3 ( 14.22 , -3.5 + 2.2 , 1.6 ) , PI / 2.0 , 0.05 , Color ( 0.85 , 0.82 , 0.3 , 0.95 ) , false , 1.6 )
	_room_neon ( a , Vector3 ( 17.0 , -3.5 + 2.82 , 2.6 ) , false , 1.2 )
	_room_neon ( a , Vector3 ( 17.0 , -3.5 + 2.82 , 5.4 ) , false , 1.2 )
	var la : = OmniLight3D . new ( )
	la . light_color = Color ( 0.9 , 0.95 , 1.0 )
	la . light_energy = 0.8
	la . omni_range = 7.0
	la . position = Vector3 ( 17.4 , -3.5 + 2.4 , 4.0 )
	await _yield("_stair_rooms:4455")
	a . add_child ( la )
	var b : = Node3D . new ( )
	b . name = "OfficinaManutenzione"
	o2 . add_child ( b )
	var y0 : = -7.0
	room_pts [ "officina" ] = [ b , Vector3 ( -3.4 , -6.9 , 4.0 ) ]
	_lab_shell ( b , Vector3 ( -3.4 , y0 , 4.0 ) , Vector3 ( 6.4 , 3.2 , 7.0 ) , wall_m , floor_m , 112 , 2 )
	var pb : = PB . new ( )
	_prop ( b , "workbench_long" , Vector3 ( -6.1 , y0 , 4.0 ) , 0.0 )
	_lab_solid ( b , Vector3 ( -6.1 , y0 + 0.5 , 4.0 ) , Vector3 ( 0.8 , 1.0 , 5.3 ) )
	_prop ( b , "vise" , Vector3 ( -6.0 , y0 + 0.935 , 2.3 ) , PI / 2.0 )
	for k in 12 :
		var kz : = 1.7 + float ( k ) * 0.42
		var tl : = _prop ( b , [ "tool_hammer" , "tool_wrench" , "tool_pliers" , "tool_saw" , "tool_screwdriver" ] [ k % 5 ] , Vector3 ( -6.5 , y0 + 2.4 - 0.1 * float ( k % 3 ) , kz ) , PI / 2.0 )
		tl . scale = Vector3 ( 1.3 , 1.3 , 1.3 )
	for k in 4 :
		_prop ( b , "locker2" , Vector3 ( -5.4 + float ( k ) * 0.9 , y0 , 0.55 ) , 0.0 )
	_uv_torch_spot ( b , Vector3 ( -6.05 , y0 + 0.94 , 2.3 ) )
	_cipher_book_spot ( b , Vector3 ( -6.0 , y0 + 0.94 , 3.5 ) )
	_vault_hatch ( b , Vector3 ( -5.4 , y0 , 0.95 ) )
	await _yield("_stair_rooms:4475")
	_rare_ruble ( b , Vector3 ( -3.0 , y0 + 1.95 , 0.55 ) , "a" )
	_lab_solid ( b , Vector3 ( -4.05 , y0 + 1.0 , 0.8 ) , Vector3 ( 3.7 , 2.0 , 0.5 ) )
	for k in 3 :
		_prop ( b , [ "oildrum_grey" , "oildrum_green" , "oildrum_red" ] [ k ] , Vector3 ( -1.2 - float ( k ) * 0.6 , y0 , 6.7 ) , float ( k ) * 1.3 )
	_prop ( b , "jerrycan" , Vector3 ( -0.7 , y0 , 6.2 ) , 0.6 )
	_prop ( b , "jerrycan" , Vector3 ( -0.55 , y0 , 5.8 ) , -0.4 )
	_lab_solid ( b , Vector3 ( -1.8 , y0 + 0.45 , 6.7 ) , Vector3 ( 1.8 , 0.9 , 0.6 ) )
	_prop ( b , "gas_cart" , Vector3 ( -3.0 , y0 , 6.7 ) , 0.0 )
	_lab_solid ( b , Vector3 ( -3.0 , y0 + 0.5 , 6.7 ) , Vector3 ( 0.9 , 1.0 , 0.55 ) )
	var rr : = RandomNumberGenerator . new ( )
	rr . seed = 1987
	for k in 6 :
		pb . rbox ( Vector3 ( rr . randf_range ( -5.0 , -1.0 ) , y0 + 0.02 , rr . randf_range ( 1.5 , 6.0 ) ) , Vector3 ( 0.3 , 0.03 , 0.22 ) , 0.01 , "khaki" , Vector3 ( 0 , rr . randf ( ) * TAU , 0 ) )
	var cpts : Array [ Vector3 ] = [ ]
	for k in 8 :
		cpts . append ( Vector3 ( -4.8 + float ( k ) * 0.45 , y0 + 0.03 , 3.8 + sin ( float ( k ) * 0.9 ) * 0.5 ) )
	b . add_child ( _cable_mesh ( cpts , 0.02 ) )
	pb . cyl ( Vector3 ( -3.4 , y0 + 3.0 , 4.0 ) , 0.03 , 0.4 , "steel" , Vector3 . ZERO , 6 )
	pb . cyl ( Vector3 ( -3.4 , y0 + 2.72 , 4.0 ) , 0.22 , 0.2 , "dark" , Vector3 . ZERO , 14 )
	b . add_child ( pb . build ( "ArredoOfficina" ) )
	await _yield("_stair_rooms:4495")
	var oil : = MeshInstance3D . new ( )
	var oq : = QuadMesh . new ( )
	oq . size = Vector2 ( 1.1 , 0.8 )
	oil . mesh = oq
	var omt : = StandardMaterial3D . new ( )
	omt . albedo_color = Color ( 0.02 , 0.02 , 0.025 , 0.9 )
	omt . transparency = BaseMaterial3D . TRANSPARENCY_ALPHA
	omt . roughness = 0.05
	omt . metallic_specular = 1.0
	oil . material_override = omt
	oil . rotation . x = - PI / 2.0
	oil . position = Vector3 ( -4.0 , y0 + 0.008 , 2.6 )
	b . add_child ( oil )
	_label ( b , "MAINTENANCE WORKSHOP" , Vector3 ( -3.4 , y0 + 2.6 , 0.54 ) , 0.0 , 0.14 , Color ( 0.93 , 0.9 , 0.78 , 0.95 ) , false , 3.6 )
	_label ( b , "TOOLS: SIGN OUT AT THE DESK" , Vector3 ( -6.58 , y0 + 2.2 , 4.0 ) , PI / 2.0 , 0.045 , Color ( 0.85 , 0.85 , 0.8 , 0.9 ) , false , 2.0 )
	_label ( b , "LOCKERS 1-4" , Vector3 ( -4.3 , y0 + 2.18 , 0.54 ) , 0.0 , 0.05 , Color ( 0.85 , 0.85 , 0.8 , 0.9 ) , false , 1.4 )
	_label ( b , "FLAMMABLE" , Vector3 ( -1.8 , y0 + 1.3 , 7.48 ) , PI , 0.05 , Color ( 0.85 , 0.15 , 0.1 , 0.9 ) , false , 1.2 )
	var lb2 : = OmniLight3D . new ( )
	lb2 . light_color = Color ( 1.0 , 0.85 , 0.6 )
	lb2 . light_energy = 1.0
	await _yield("_stair_rooms:4515")
	lb2 . omni_range = 7.0
	lb2 . position = Vector3 ( -3.4 , y0 + 2.5 , 4.0 )
	b . add_child ( lb2 )
	var fb : = PB . new ( )
	fb . box ( Vector3 ( 0.15 , y0 + 2.45 , 4.0 ) , Vector3 ( 0.3 , 0.1 , 2.2 ) , "yellow" )
	fb . box ( Vector3 ( 0.15 , y0 + 1.2 , 2.95 ) , Vector3 ( 0.3 , 2.4 , 0.1 ) , "yellow" )
	fb . box ( Vector3 ( 0.15 , y0 + 1.2 , 5.05 ) , Vector3 ( 0.3 , 2.4 , 0.1 ) , "yellow" )
	b . add_child ( fb . build ( "TelaioVarcoOfficina" ) )
func _station_furnish ( o : Node3D , xa : float , xb : float , zlo : float , zhi : float , zline : float , zwall : float , ch : float , skip : Array , board : Array , seed_ : int ) -> void :
	var r : = RandomNumberGenerator . new ( )
	r . seed = seed_
	var fp : = PB . new ( )
	room_pts [ "stz%d" % seed_ ] = [ o , Vector3 ( ( xa + xb ) / 2.0 , 0.15 , zline + 0.5 ) ]
	var free : = func ( x : float , wdt : float ) -> bool :
		for sk in skip :
			if x + wdt > float ( sk [ 0 ] ) and x - wdt < float ( sk [ 1 ] ) :
				return false
		return true
	var x : = xa + 1.5
	while x < xb :
		fp . box ( Vector3 ( x , ch - 0.2 , ( zlo + zhi ) / 2.0 ) , Vector3 ( 0.3 , 0.3 , zhi - zlo - 0.3 ) , "steel" )
		fp . box ( Vector3 ( x , ch - 0.38 , zline - 2.0 ) , Vector3 ( 0.5 , 0.06 , 1.4 ) , "dark" )
		x += 3.2
	var px : = xa + 3.0
	while px < xb - 1.0 :
		if free . call ( px , 0.5 ) :
			var pil : = _prop ( o , "station_pillar" , Vector3 ( px , 0.0 , zline - 0.3 ) , 0.0 )      # fuori dalla sagoma del treno (a -0,55 entravano di 15 cm in cabina e vagone)
			pil . scale = Vector3 ( 1.0 , ch / 5.0 , 1.0 )
			_lab_solid ( o , Vector3 ( px , ch / 2.0 , zline - 0.3 ) , Vector3 ( 0.45 , ch , 0.45 ) )
		px += 6.4
	await _yield("_station_furnish:4545")
	var tx : = xa
	while tx < xb :
		if free . call ( tx , 0.1 ) :
			fp . box ( Vector3 ( tx , 0.014 , zline + 0.28 ) , Vector3 ( 0.26 , 0.012 , 0.26 ) , "yellow" )
		tx += 0.6
	var ax : = xa + 2.2
	while ax < xb - 2.0 and not free . call ( ax , 0.8 ) :
		ax += 1.0
	var bx : = xa + 4.0
	var nb : = 0
	var bench_xs : Array = [ ]
	while bx < xb - 4.0 and nb < 5 :
		if free . call ( bx , 1.2 ) and ( bx < ax - 1.5 or bx > ax + 3.2 ) :
			bench_xs . append ( bx )
			_prop ( o , "bench_station" , Vector3 ( bx , 0.0 , zwall - 0.3 ) , PI )
			_lab_solid ( o , Vector3 ( bx , 0.45 , zwall - 0.55 ) , Vector3 ( 1.8 , 0.9 , 0.6 ) )
			nb += 1
			bx += 7.0
		else :
			bx += 2.0
	await _yield("_station_furnish:4565")
	_prop ( o , "bin_station" , Vector3 ( ax , 0.0 , zwall - 0.35 ) , PI )
	_prop ( o , "extinguisher" , Vector3 ( ax + 0.9 , 0.0 , zwall - 0.03 ) , PI )
	_prop ( o , "ticket_machine" , Vector3 ( ax + 1.8 , 0.0 , zwall - 0.3 ) , PI )
	_lab_solid ( o , Vector3 ( ax + 1.8 , 1.0 , zwall - 0.3 ) , Vector3 ( 0.7 , 2.0 , 0.5 ) )
	for k in 3 :
		fp . box ( Vector3 ( ax + 3.4 + float ( k ) * 0.8 , 1.7 , zwall - 0.04 ) , Vector3 ( 0.6 , 0.85 , 0.03 ) , "paper" )
		fp . box ( Vector3 ( ax + 3.4 + float ( k ) * 0.8 , 1.7 , zwall - 0.02 ) , Vector3 ( 0.7 , 0.95 , 0.02 ) , "dark" )
	var cx : = ax + 6.4
	if not free . call ( cx , 1.5 ) :
		cx = xa + 1.5
	_prop ( o , "wall_clock" , Vector3 ( cx , 3.2 , zwall - 0.02 ) , PI )
	var bdx : = cx + 3.0
	if not free . call ( bdx , 2.0 ) :
		bdx = xa + 6.0
	_prop ( o , "departure_board" , Vector3 ( bdx , 3.2 , zwall - 0.07 ) , PI )
	o . add_child ( fp . build ( "ArredoStazione%d" % seed_ ) )
	var pnames : = [ "poster_lenin_01" , "poster_partito_01" , "poster_falcemartello_01" ]
	var pxs : = xa + 2.5
	var npst : = 0
	while pxs < xb - 2.0 and npst < 3 :
		var okp : bool = free . call ( pxs , 0.9 )
		for bxx in bench_xs :
			if absf ( pxs - float ( bxx ) ) < 1.6 :
				okp = false
		if pxs > ax - 1.0 and pxs < ax + 6.4 + 0.0 :
			okp = false
		if absf ( pxs - cx ) < 1.6 or absf ( pxs - bdx ) < 2.3 :
			okp = false
		if okp :
			_poster ( o , pnames [ ( npst + seed_ ) % 3 ] , Vector3 ( pxs , 1.75 , zwall - 0.1 ) , PI , 1.3 , [ 0.04 , -0.05 , 0.03 ] [ npst ] , "tape" , 0.85 )
			npst += 1
			pxs += 8.0
		else :
			pxs += 0.7
	await _yield("_station_furnish:4599")
	var pst : Array = [ [ "ВНИМАНИЕ" , "MIND THE GAP" ] , [ "ТИХО" , "TUNNEL: NO RUNNING" ] , [ "ПОЕЗД 23:40" , "LAST TRAIN" ] ]
	for k in 3 :
		var pxk : = ax + 3.4 + float ( k ) * 0.8
		_label ( o , String ( pst [ k ] [ 0 ] ) , Vector3 ( pxk , 1.95 , zwall - 0.07 ) , PI , 0.075 , Color ( 0.5 , 0.05 , 0.04 , 0.95 ) , false , 0.56 )
		_label ( o , String ( pst [ k ] [ 1 ] ) , Vector3 ( pxk , 1.6 , zwall - 0.07 ) , PI , 0.045 , Color ( 0.12 , 0.1 , 0.08 , 0.95 ) , false , 0.56 )
	for k in board . size ( ) :
		_label ( o , String ( board [ k ] ) , Vector3 ( bdx , 3.62 - float ( k ) * 0.22 , zwall - 0.14 ) , PI , 0.075 if k > 0 else 0.1 , Color ( 1.0 , 0.72 , 0.15 , 0.95 ) )
	_label ( o , "11:48" , Vector3 ( cx , 2.65 , zwall - 0.1 ) , PI , 0.07 , Color ( 0.9 , 0.9 , 0.85 , 0.9 ) )
	var hx : = ( xa + xb ) / 2.0
	var hp : = PB . new ( )
	for sg in [ -1.0 , 1.0 ] :
		hp . box ( Vector3 ( hx + sg * 1.1 , ch - 0.4 , zline + 1.0 ) , Vector3 ( 0.03 , 0.8 , 0.03 ) , "steel" )
	hp . box ( Vector3 ( hx , ch - 0.95 , zline + 1.0 ) , Vector3 ( 2.6 , 0.6 , 0.06 ) , "dark" )
	o . add_child ( hp . build ( "InsegnaAppesa%d" % seed_ ) )
	_label ( o , "PLATFORM 1 ->" , Vector3 ( hx , ch - 0.95 , zline + 1.04 ) , 0.0 , 0.14 , Color ( 0.93 , 0.9 , 0.78 , 0.95 ) )
	_label ( o , "<- PLATFORM 1" , Vector3 ( hx , ch - 0.95 , zline + 0.96 ) , PI , 0.14 , Color ( 0.93 , 0.9 , 0.78 , 0.95 ) )
var track_ends : Array = [ ]
func _buffer ( parent : Node3D , mname : String , at : Vector3 , yaw : float , sc : float ) -> Node3D :
	var bf : = _prop ( parent , mname , at , yaw )
	bf . scale = Vector3 ( 1.0 , 1.0 , sc )
	var dirx : = Vector3 ( cos ( yaw ) , 0.0 , - sin ( yaw ) )
	_lab_solid ( parent , at - dirx * 0.35 + Vector3 ( 0 , 0.55 , 0 ) , Vector3 ( 0.7 , 1.1 , 2.0 * sc ) if absf ( dirx . x ) > 0.5 else Vector3 ( 2.0 * sc , 1.1 , 0.7 ) )
	track_ends . append ( [ mname , parent . to_global ( at ) ] )
	return bf
## Sala giochi ben segnalata: il treno in sosta nasconde la porta a chi arriva dal
## corridoio. Insegna luminosa appesa sopra il binario, cartelli al passaggio dietro il vagone e sopra la porta, frecce a terra lungo il percorso.
## Tutto non illuminato (si vede al buio) e con lampade a batteria propria.
func _game_room_signs(o: Node3D, lz: float, door_z: float) -> void:
	_lit_sign(o, "InsegnaGiochiBinario", Vector3(55.4, 3.78, lz + 3.5), 0.0, "GAME ROOM", "<<<  AROUND THE BACK OF THE TRAIN", 3.6, 4.6)
	_lit_sign(o, "InsegnaGiochiCoda", Vector3(52.12, 3.3, lz + 3.55), PI / 2.0, "GAME ROOM", "BEHIND THE LAST CAR  >>>", 1.9, 0.0)
	_lit_sign(o, "InsegnaGiochiPorta", Vector3(ARCADE_DOOR_X, 4.2, door_z + 0.12), 0.0, "GAME ROOM", "ARCADE - ENTRANCE", 3.0, 0.0)
	var am := StandardMaterial3D.new()
	am.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	am.albedo_color = Color(0.95, 0.66, 0.08)
	var pts := [Vector2(53.6, lz + 6.4), Vector2(53.2, lz + 2.0), Vector2(51.4, lz + 1.5), Vector2(50.8, lz), Vector2(51.4, lz - 1.5), Vector2(53.2, lz - 2.0), Vector2(57.5, lz - 4.6), Vector2(61.6, door_z + 1.2)]
	var k := 0
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var n := maxi(1, int(a.distance_to(b) / 1.3))
		var d := (b - a).normalized()
		for j in n:
			var q := a.lerp(b, (j + 0.5) / n)
			var ch := Node3D.new()
			ch.name = "FrecciaGiochi%d" % k
			k += 1
			ch.position = Vector3(q.x, 0.028, q.y)
			ch.rotation.y = atan2(-d.x, -d.y)      # la punta guarda lungo il percorso
			for sd in [-1.0, 1.0]:
				var mi := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(0.09, 0.006, 0.42)
				mi.mesh = bm
				mi.material_override = am
				mi.position = Vector3(sd * 0.13, 0.0, 0.0)
				mi.rotation.y = sd * 0.7
				ch.add_child(mi)
			o.add_child(ch)

func _lit_sign(o: Node3D, nm: String, pos: Vector3, yaw: float, title: String, sub: String, w: float, ceil_y: float) -> void:
	var g := Node3D.new()
	g.name = nm
	g.position = pos
	g.rotation.y = yaw
	o.add_child(g)
	var hgt := w * 0.24
	var parts := [[Vector3.ZERO, Vector3(w, hgt, 0.08), Color(0.035, 0.02, 0.06)]]
	for sy in [-1.0, 1.0]:
		parts.append([Vector3(0, sy * hgt / 2.0, 0.045), Vector3(w + 0.06, 0.05, 0.02), Color(1.0, 0.2, 0.75)])
		parts.append([Vector3(sy * w / 2.0, 0, 0.045), Vector3(0.05, hgt, 0.02), Color(0.2, 0.9, 1.0)])
	if ceil_y > 0.0:
		for sx in [-1.0, 1.0]:
			var rod := ceil_y - pos.y - hgt / 2.0
			parts.append([Vector3(sx * w * 0.4, hgt / 2.0 + rod / 2.0, 0), Vector3(0.03, rod, 0.03), Color(0.12, 0.12, 0.13)])
	for pt in parts:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = pt[1]
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = pt[2]
		mi.mesh = bm
		mi.material_override = mat
		mi.position = pt[0]
		g.add_child(mi)
	for ln in [[title, hgt * 0.13, w * 0.00135, Color(1.0, 0.9, 0.3)], [sub, -hgt * 0.28, w * 0.00055, Color(0.45, 0.95, 1.0)]]:
		var l := Label3D.new()
		l.text = ln[0]
		l.font_size = 96
		l.outline_size = 0
		l.pixel_size = ln[2]
		l.modulate = ln[3]
		l.shaded = false
		l.position = Vector3(0, ln[1], 0.06)
		g.add_child(l)
	var lt := OmniLight3D.new()
	lt.name = "Luce"
	lt.light_color = Color(1.0, 0.3, 0.75)
	lt.light_energy = 0.9
	lt.omni_range = 3.2
	lt.shadow_enabled = false
	lt.set_meta("own_battery", true)
	lt.position = Vector3(0, -hgt, 0.5)
	g.add_child(lt)

## Galleria di coda dietro il vagone fermo: muri, centine d'acciaio, tubi e due neon; il binario finisce al respingente, staccato dal treno
func _dep_tail_tunnel(o: Node3D, sx0: float, lz: float, wall_m: Material, floor_m: Material) -> void:
	var len_ := sx0 - DEP_TUNNEL_X
	_lab_shell(o, Vector3((DEP_TUNNEL_X + sx0) / 2.0, 0, lz), Vector3(len_, 4.2, 5.0), wall_m, floor_m, 86, 2)
	var tb := PB.new()
	for rx in [DEP_TUNNEL_X + 0.6, DEP_TUNNEL_X + 2.5, sx0 - 0.1]:
		for sd in [-1.0, 1.0]:
			tb.box(Vector3(rx, 2.1, lz + sd * 2.42), Vector3(0.22, 4.2, 0.16), "steel")
		tb.box(Vector3(rx, 4.1, lz), Vector3(0.22, 0.2, 5.0), "steel")
	tb.cyl(Vector3((DEP_TUNNEL_X + sx0) / 2.0, 3.75, lz - 2.1), 0.1, len_, "rust", Vector3(0, 0, PI / 2.0))
	tb.cyl(Vector3((DEP_TUNNEL_X + sx0) / 2.0, 3.55, lz + 2.2), 0.06, len_, "grey", Vector3(0, 0, PI / 2.0))
	neon_steady = true
	for sd in [-1.0, 1.0]:
		_wall_neon_static(o, tb, Vector3(DEP_TUNNEL_X + 2.2, 2.7, lz + sd * 2.34), sd, 1.4, true)
	neon_steady = false
	o.add_child(tb.build("GalleriaCoda"))
	_label(o, "END OF LINE", Vector3(DEP_TUNNEL_X + 0.03, 2.4, lz), PI / 2.0, 0.22, Color(0.9, 0.15, 0.1, 0.95))
	var l := OmniLight3D.new()
	l.name = "LuceCoda"
	l.light_color = Color(1.0, 0.3, 0.2)
	l.light_energy = 0.8
	l.omni_range = 4.0
	l.shadow_enabled = false
	l.position = Vector3(DEP_TUNNEL_X + 0.7, 1.9, lz)
	o.add_child(l)
func _build_station ( o : Node3D , _xb : float , zc : float , wall_m : Material , floor_m : Material ) -> void :
	var sx0 : = 52.0
	var sx1 : = 74.0
	var ext : = 3.0
	var scz : = zc - 7.0 - ext / 2.0
	station_c = Vector3 ( ( sx0 + sx1 ) / 2.0 + STA_SHIFT , 1.5 , scz )
	var st : = Node3D . new ( )
	st . name = "StazioneSpostata"
	st . position . x = STA_SHIFT
	o . add_child ( st )
	o = st
	_lab_shell ( o , Vector3 ( ( sx0 + sx1 ) / 2.0 , 0 , scz ) , Vector3 ( sx1 - sx0 , 4.6 , 12.0 + ext ) , wall_m , floor_m , 74 , 7 )
	_wall_with_doors ( o , sx0 - 0.2 , sx1 + 0.2 , scz - ( 12.0 + ext ) / 2.0 , -1.0 , 4.6 , [ ARCADE_DOOR_X ] , wall_m , 77 )
	_glass_door ( o , Vector3 ( ARCADE_DOOR_X , 0.0 , scz - ( 12.0 + ext ) / 2.0 - 0.1 ) , PI / 2.0 , 0.625 , 0.775 , "" )
	await _arcade_room ( o , scz - ( 12.0 + ext ) / 2.0 , wall_m , floor_m )
	var wm : = MB . new ( 75 )
	# La parete ovest si apre sulla galleria di coda del binario (varco largo 5 m, alto 4,2)
	var wz_a : = zc - 8.2 - ext / 2.0 - ( 9.6 + ext ) / 2.0
	var wz_b : = zc - 8.2 - ext / 2.0 + ( 9.6 + ext ) / 2.0
	var tlz : = zc - 6.2 - ext
	var west : = [ [ 2.3 , 4.6 , wz_a , tlz - 2.5 ] , [ 2.3 , 4.6 , tlz + 2.5 , wz_b ] , [ 4.4 , 0.4 , tlz - 2.5 , tlz + 2.5 ] ]
	for wp in west :
		wm . box ( Transform3D ( Basis . IDENTITY , Vector3 ( sx0 - 0.1 , wp [ 0 ] , ( wp [ 2 ] + wp [ 3 ] ) / 2.0 ) ) , Vector3 ( 0.2 , wp [ 1 ] , wp [ 3 ] - wp [ 2 ] ) )
	wm . box ( Transform3D ( Basis . IDENTITY , Vector3 ( sx0 - 0.1 , 3.9 , zc - 2.2 ) ) , Vector3 ( 0.2 , 1.4 , 2.4 ) )
	o . add_child ( MB . instance ( wm . commit ( wall_m ) , "ParetePartenzaStazione" ) )
	for wp in west :
		_lab_solid ( o , Vector3 ( sx0 - 0.1 , wp [ 0 ] , ( wp [ 2 ] + wp [ 3 ] ) / 2.0 ) , Vector3 ( 0.2 , wp [ 1 ] , wp [ 3 ] - wp [ 2 ] ) )
	_dep_tail_tunnel ( o , sx0 , tlz , wall_m , floor_m )
	await _yield("_build_station:4643")
	var pb : = PB . new ( )
	pb . box ( Vector3 ( ( sx0 + sx1 ) / 2.0 , 0.012 , zc - 4.3 - ext ) , Vector3 ( sx1 - sx0 - 1.0 , 0.012 , 0.18 ) , "yellow" )
	for tz in [ zc - 6.2 - ext ] :
		var tend : = TRAIN_TRACK_END
		for rz in [ -0.72 , 0.72 ] :
			pb . box ( Vector3 ( ( DEP_TUNNEL_X + 0.35 + tend - 0.1 ) / 2.0 , 0.09 , tz + rz ) , Vector3 ( tend - DEP_TUNNEL_X - 0.45 , 0.08 , 0.07 ) , "steel" )
		var tx : = DEP_TUNNEL_X + 0.5
		while tx < tend - 0.6 :
			pb . box ( Vector3 ( tx , 0.035 , tz ) , Vector3 ( 0.22 , 0.06 , 2.0 ) , "wood" )
			tx += 0.7
	var lz : = zc - 6.2 - ext
	room_pts [ "partenzabuf" ] = [ o , Vector3 ( sx0 + 0.5 , 1.3 , lz + 2.3 ) ]
	room_pts [ "galleria" ] = [ o , Vector3 ( sx1 - 7.0 , 0.15 , lz + 0.5 ) ]
	room_pts [ "galleria2" ] = [ o , Vector3 ( TRAIN_HALL_X - 20.0 , 0.15 , lz + 0.5 ) ]
	_buffer ( o , "buffer_a" , Vector3 ( DEP_TUNNEL_X + 1.2 , 0.0 , lz ) , 0.0 , 1.0 )
	await _train_build ( o , lz )
	var ew : = MB . new ( 82 )
	ew . box ( Transform3D ( Basis . IDENTITY , Vector3 ( sx1 + 0.1 , 2.3 , zc - 10.9 - ext ) ) , Vector3 ( 0.2 , 4.6 , 4.4 ) )
	ew . box ( Transform3D ( Basis . IDENTITY , Vector3 ( sx1 + 0.1 , 2.3 , zc - 2.3 - ext / 2.0 ) ) , Vector3 ( 0.2 , 4.6 , 2.8 + ext ) )
	ew . box ( Transform3D ( Basis . IDENTITY , Vector3 ( sx1 + 0.1 , 4.4 , lz ) ) , Vector3 ( 0.2 , 0.4 , 5.0 ) )
	await _yield("_build_station:4663")
	o . add_child ( MB . instance ( ew . commit ( wall_m ) , "ParetePartenzaEst" ) )
	_lab_solid ( o , Vector3 ( sx1 + 0.1 , 2.3 , zc - 10.9 - ext ) , Vector3 ( 0.2 , 4.6 , 4.4 ) )
	_lab_solid ( o , Vector3 ( sx1 + 0.1 , 2.3 , zc - 2.3 - ext / 2.0 ) , Vector3 ( 0.2 , 4.6 , 2.8 + ext ) )
	_lab_solid ( o , Vector3 ( sx1 + 0.1 , 4.4 , lz ) , Vector3 ( 0.2 , 0.4 , 5.0 ) )
	_lab_shell ( o , Vector3 ( ( sx1 + TRAIN_HALL_X ) / 2.0 , 0 , lz ) , Vector3 ( TRAIN_HALL_X - sx1 , 4.2 , 5.0 ) , wall_m , floor_m , 80 , 3 | 8 )
	_vent_gallery ( o , lz , sx1 , wall_m , floor_m )
	var tn1 : = PB . new ( )
	neon_steady = true
	var nxx : = sx1 + 5.0
	while nxx < TRAIN_HALL_X - 4.0 :
		for nsd1 in [ -1.0 , 1.0 ] :
			_wall_neon_static ( o , tn1 , Vector3 ( nxx , 2.9 , lz + nsd1 * 2.34 ) , nsd1 , 1.4 , true )
		nxx += 7.0
	neon_steady = false
	o . add_child ( tn1 . build ( "NeonGalleriaPartenza" ) )
	await _lab_station ( o , lz , wall_m , floor_m )
	o . add_child ( pb . build ( "Stazione" ) )
	var spb : = PB . new ( )
	var pnl_x0 : = ( sx0 + sx1 ) / 2.0 - 7.0
	var pnl_x1 : = ( sx0 + sx1 ) / 2.0 + 7.0
	await _yield("_build_station:4683")
	var gap0 : = ARCADE_DOOR_X - 2.6
	var gap1 : = ARCADE_DOOR_X + 2.6
	var awz : float = zc - 12.97 - ext
	_label ( o , "ARCADE" , Vector3 ( ARCADE_DOOR_X , 3.55 , awz ) , 0.0 , 0.36 , Color ( 1.0 , 0.92 , 0.35 , 1.0 ) )
	_label ( o , "ИГРОВОЙ ЗАЛ" , Vector3 ( ARCADE_DOOR_X , 2.95 , awz ) , 0.0 , 0.16 , Color ( 0.3 , 0.95 , 1.0 , 1.0 ) )
	for ax_ in [ -1.0 , 1.0 ] :
		_label ( o , ">>>" if ax_ < 0.0 else "<<<" , Vector3 ( ARCADE_DOOR_X + ax_ * 4.2 , 3.55 , awz ) , 0.0 , 0.3 , Color ( 1.0 , 0.85 , 0.2 , 1.0 ) )
	var arc_l : = OmniLight3D . new ( )
	arc_l . name = "LuceSalaGiochi"
	arc_l . set_meta ( "own_battery" , true )      # Insegna della sala giochi accesa anche senza corrente
	arc_l . light_color = Color ( 1.0 , 0.2 , 0.7 )
	arc_l . light_energy = 2.2
	arc_l . omni_range = 7.0
	arc_l . shadow_enabled = false
	arc_l . position = Vector3 ( ARCADE_DOOR_X , 2.8 , awz + 1.2 )
	o . add_child ( arc_l )
	var arc_l2 : = OmniLight3D . new ( )
	arc_l2 . light_color = Color ( 0.2 , 0.85 , 1.0 )
	arc_l2 . set_meta ( "own_battery" , true )
	arc_l2 . light_energy = 1.4
	arc_l2 . omni_range = 6.0
	arc_l2 . shadow_enabled = false
	await _yield("_build_station:4703")
	arc_l2 . position = Vector3 ( ARCADE_DOOR_X , 0.8 , awz + 2.2 )
	o . add_child ( arc_l2 )
	var fl_tx : = load ( "res://assets/textures/stencil/freccia.png" ) as Texture2D
	for fk in 4 :
		var fd : = Decal . new ( )
		fd . name = "FrecciaSalaGiochi%d" % fk
		fd . set_meta ( "txt" , "FRECCIA" )
		fd . texture_albedo = fl_tx
		fd . size = Vector3 ( 1.4 , 0.3 , 1.4 * float ( fl_tx . get_height ( ) ) / float ( fl_tx . get_width ( ) ) )
		fd . modulate = Color ( 1.0 , 0.8 , 0.15 , 0.95 )
		fd . normal_fade = 0.0
		fd . position = Vector3 ( ARCADE_DOOR_X + ( -1.0 if fk < 2 else 1.0 ) * ( 4.6 + 2.2 * float ( fk % 2 ) ) , 0.1 , zc - 12.0 - ext + 0.5 )
		fd . basis = Basis ( Vector3 . UP , 0.0 if fk < 2 else PI )
		o . add_child ( fd )
	_game_room_signs ( o , lz , zc - 7.0 - ext / 2.0 - ( 12.0 + ext ) / 2.0 )
	for pz in [ zc - 4.1 - ext , zc - 8.5 - ext ] :
		spb . box ( Vector3 ( sx1 - 1.2 , 1.5 , pz ) , Vector3 ( 0.1 , 3.0 , 0.1 ) , "dark" )
		spb . box ( Vector3 ( sx1 - 1.2 , 3.0 , pz ) , Vector3 ( 0.3 , 0.3 , 0.14 ) , "screen_r" )
	o . add_child ( spb . build ( "PannelliStazione" ) )
	_label ( o , "PLATFORM 1 - LABORATORY LINE" , Vector3 ( sx0 + 3.0 , 3.4 , zc - 12.97 - ext ) , 0.0 , 0.14 , Color ( 0.9 , 0.85 , 0.2 , 0.9 ) )
	_label ( o , "LAST TRAIN 23:40" , Vector3 ( sx1 - 8.5 , 3.15 , zc - 12.97 - ext ) , 0.0 , 0.2 , Color ( 0.85 , 0.12 , 0.08 , 0.9 ) , true )
	await _yield("_build_station:4723")
	_label ( o , "EMERGENCY: POWER FROM CONTROL POST" , Vector3 ( sx0 + 0.02 , 2.2 , zc - 3.0 ) , PI / 2 , 0.08 , Color ( 0.9 , 0.9 , 0.85 , 0.9 ) )
	_label ( o , "ВОКЗАЛ ЛАБОРАТОРИИ" , Vector3 ( sx1 - 8.5 , 3.75 , zc - 12.97 - ext ) , 0.0 , 0.14 , Color ( 0.85 , 0.8 , 0.2 , 0.85 ) )
	for lx in [ sx0 + 4.0 , 62.0 , sx1 - 4.0 ] :
		var el : = OmniLight3D . new ( )
		el . light_color = Color ( 1.0 , 0.25 , 0.15 )
		el . light_energy = 0.9
		el . omni_range = 9.0
		el . shadow_enabled = false
		el . position = Vector3 ( lx , 3.9 , scz + ext / 2.0 - 1.0 )
		o . add_child ( el )
	await _control_post ( o , zc )
	await _station_furnish ( o , sx0 + 0.5 , sx1 - 0.5 , zc - 13.0 - ext , zc - 1.0 , zc - 4.3 - ext , zc - 1.0 , 4.6 , [ [ 62.5 , 73.5 ] ] , [ "DEPARTURES" , "23:40 LABORATORY LINE - LAST TRAIN" , "00:15 ENERGY LINE - NO SERVICE" , "00:40 DATA CENTER - CANCELLED" ] , 31 )
var dog_root : Node3D
var dog_head : Node3D
var dog_legs : Array = [ ]
var dog_eyes : Array = [ ]
var dog_a : = Vector3 . ZERO
var dog_b : = Vector3 . ZERO
var dog_t : = 0.0
var dog_dir : = 1.0
var dog_phase : = 0.0
var dog_alert : = false
var dog_msg_t : = 0.0
var dog_wait : = 0.0
var dog_beep_t : = 0.0
func _robodog ( o : Node3D , a : Vector3 , b : Vector3 ) -> void :
	if not ResourceLoader . exists ( Gear . PR + "robodog_body.glb" ) :
		return
	dog_root = Node3D . new ( )
	dog_root . name = "RobotCane"
	dog_a = a
	dog_b = b
	dog_root . position = a
	o . add_child ( dog_root )
	dog_root . add_child ( ( load ( Gear . PR + "robodog_body.glb" ) as PackedScene ) . instantiate ( ) )
	dog_head = Node3D . new ( )
	dog_head . position = Vector3 ( 0 , 0.64 , 0.5 )
	dog_head . add_child ( ( load ( Gear . PR + "robodog_head.glb" ) as PackedScene ) . instantiate ( ) )
	dog_root . add_child ( dog_head )
	dog_eyes . clear ( )
	for sx in [ -1.0 , 1.0 ] :
		var em : = MeshInstance3D . new ( )
		var sm : = SphereMesh . new ( )
		sm . radius = 0.028
		sm . height = 0.056
		sm . radial_segments = 10
		sm . rings = 5
		em . mesh = sm
		var mt : = StandardMaterial3D . new ( )
		mt . albedo_color = Color ( 0.1 , 0.2 , 0.3 )
		mt . emission_enabled = true
		mt . emission = Color ( 0.3 , 0.75 , 1.0 )
		mt . emission_energy_multiplier = 3.0
		em . material_override = mt
		em . position = Vector3 ( float ( sx ) * 0.075 , 0.0 , 0.332 )
		em . scale = Vector3 ( 1 , 1 , 0.6 )
		dog_head . add_child ( em )
		dog_eyes . append ( mt )
	dog_legs . clear ( )
	var legs : = [ [ 1.0 , 0.33 , 0.0 ] , [ -1.0 , 0.33 , PI ] , [ 1.0 , -0.33 , PI ] , [ -1.0 , -0.33 , 0.0 ] ]
	for lg in legs :
		var up : = Node3D . new ( )
		up . position = Vector3 ( float ( lg [ 0 ] ) * 0.235 , 0.62 , float ( lg [ 1 ] ) )
		up . add_child ( ( load ( Gear . PR + "robodog_upper.glb" ) as PackedScene ) . instantiate ( ) )
		var lo : = Node3D . new ( )
		lo . position = Vector3 ( 0 , -0.3 , 0 )
		lo . add_child ( ( load ( Gear . PR + "robodog_lower.glb" ) as PackedScene ) . instantiate ( ) )
		up . add_child ( lo )
		dog_root . add_child ( up )
		dog_legs . append ( [ up , lo , float ( lg [ 2 ] ) ] )
	var sb : = StaticBody3D . new ( )
	var cs : = CollisionShape3D . new ( )
	var bs : = BoxShape3D . new ( )
	bs . size = Vector3 ( 0.5 , 0.9 , 1.1 )
	cs . shape = bs
	cs . position = Vector3 ( 0 , 0.45 , 0 )
	sb . add_child ( cs )
	dog_root . add_child ( sb )
	_label ( dog_root , "K-9 PATROL" , Vector3 ( 0.225 , 0.66 , 0.0 ) , PI / 2.0 , 0.05 , Color ( 0.15 , 0.12 , 0.1 , 0.95 ) )
	_label ( dog_root , "K-9 PATROL" , Vector3 ( -0.225 , 0.66 , 0.0 ) , - PI / 2.0 , 0.05 , Color ( 0.15 , 0.12 , 0.1 , 0.95 ) )
	_label ( dog_root , "K9-0417" , Vector3 ( 0.225 , 0.58 , -0.2 ) , PI / 2.0 , 0.03 , Color ( 0.15 , 0.12 , 0.1 , 0.95 ) )
	var dl : = OmniLight3D . new ( )
	dl . light_color = Color ( 0.5 , 0.8 , 1.0 )
	dl . light_energy = 0.4
	dl . omni_range = 2.5
	dl . shadow_enabled = false
	dl . position = Vector3 ( 0 , 0.7 , 0.6 )
	dog_root . add_child ( dl )
func _robodog_step ( pl : Node3D , delta : float ) -> void :
	if dog_root == null or not is_instance_valid ( dog_root ) :
		return
	dog_msg_t = maxf ( 0.0 , dog_msg_t - delta )
	dog_beep_t = maxf ( 0.0 , dog_beep_t - delta )
	var gp : = dog_root . global_position
	var pp : = pl . global_position
	var flat : = Vector2 ( pp . x - gp . x , pp . z - gp . z )
	var near : = flat . length ( ) < 6.0 and absf ( pp . y - gp . y ) < 2.0
	if near != dog_alert :
		dog_alert = near
		for mt in dog_eyes :
			( mt as StandardMaterial3D ) . emission = Color ( 1.0 , 0.15 , 0.1 ) if near else Color ( 0.3 , 0.75 , 1.0 )
	var moving : = false
	if dog_alert :
		var to_pl : = ( dog_root . to_local ( pp ) * Vector3 ( 1 , 0 , 1 ) )
		var yaw_to : = atan2 ( to_pl . x , to_pl . z )
		dog_root . rotation . y += clampf ( yaw_to , -1.2 * delta , 1.2 * delta )
		dog_head . rotation . y = lerpf ( dog_head . rotation . y , clampf ( yaw_to * 0.4 , -0.5 , 0.5 ) + sin ( Time . get_ticks_msec ( ) / 250.0 ) * 0.12 , 6.0 * delta )
		if dog_beep_t <= 0.0 :
			dog_beep_t = 2.5
			Sfx . play ( "note" , -8.0 , 1.6 )
		if dog_msg_t <= 0.0 :
			dog_msg_t = 12.0
			GameState . say ( "MSG_DOG_ALERT" )
	else :
		dog_head . rotation . y = sin ( Time . get_ticks_msec ( ) / 900.0 ) * 0.45
		if dog_wait > 0.0 :
			dog_wait -= delta
		else :
			var plen : = dog_a . distance_to ( dog_b )
			dog_t += dog_dir * 0.9 * delta / plen
			moving = true
			if dog_t >= 1.0 or dog_t <= 0.0 :
				dog_t = clampf ( dog_t , 0.0 , 1.0 )
				dog_dir = - dog_dir
				dog_wait = 2.0
			dog_root . position = dog_a . lerp ( dog_b , dog_t )
			var dv : = ( dog_b - dog_a ) * dog_dir
			dog_root . rotation . y = lerp_angle ( dog_root . rotation . y , atan2 ( dv . x , dv . z ) , 5.0 * delta )
	if moving :
		dog_phase += delta * 6.5
	for lg in dog_legs :
		var ph : float = dog_phase + float ( lg [ 2 ] )
		var amp : = 0.45 if moving else 0.0
		( lg [ 0 ] as Node3D ) . rotation . x = lerpf ( ( lg [ 0 ] as Node3D ) . rotation . x , sin ( ph ) * amp , 12.0 * delta )
		( lg [ 1 ] as Node3D ) . rotation . x = lerpf ( ( lg [ 1 ] as Node3D ) . rotation . x , ( maxf ( 0.0 , - cos ( ph ) ) * 0.8 + 0.15 ) * ( 1.0 if moving else 0.4 ) , 12.0 * delta )
var comms_sw : = { "lights" : false , "screens" : false , "door" : false , "radio" : false , "droid" : false , "freq" : 2 }
var comms_bar_mat : StandardMaterial3D
var comms_bar_lights : Array = [ ]
var comms_scr_nodes : Array = [ ]
var comms_radio_lbl : Label3D
var comms_cyc : Array = [ ]
var comms_needles : Array = [ ]
var comms_leds : Dictionary = { }
var comms_levers : Array = [ ]
var comms_knob_rx : Node3D
var comms_knob_fq : Node3D
var comms_droid_lamp : OmniLight3D
static func _hall_tex ( ) -> ImageTexture :
	if _tex_cache2 . has ( 200 ) :
		return _tex_cache2 [ 200 ]
	var w : = 128
	var h : = 64
	var img : = Image . create ( w , h , false , Image . FORMAT_RGB8 )
	for y in h :
		for x in w :
			var g : = 0.05 + 0.08 * float ( y ) / float ( h )
			img . set_pixel ( x , y , Color ( g * 0.8 , g , g * 1.2 ) )
	var rr : = RandomNumberGenerator . new ( )
	rr . seed = 7
	for row in 3 :
		for k in 14 :
			var lx : = 6 + k * 9 + rr . randi_range ( -1 , 1 )
			var ly : = 14 + row * 14
			var on : = rr . randf ( ) < 0.45
			for dx in 3 :
				for dy in 2 :
					img . set_pixel ( lx + dx , ly + dy , Color ( 0.7 , 0.85 , 0.7 ) if on else Color ( 0.12 , 0.14 , 0.12 ) )
			for dx in 7 :
				img . set_pixel ( clampi ( lx - 2 + dx , 0 , w - 1 ) , ly + 6 + row , Color ( 0.05 , 0.06 , 0.05 ) )
	var t : = ImageTexture . create_from_image ( img )
	_tex_cache2 [ 200 ] = t
	return t
func _led_mat ( c : Color , on : bool ) -> StandardMaterial3D :
	var m : = StandardMaterial3D . new ( )
	m . albedo_color = c . darkened ( 0.6 )
	m . emission_enabled = true
	m . emission = c
	m . emission_energy_multiplier = 2.5 if on else 0.0
	return m
func _led_set ( name : String , on : bool , col_on : = Color ( 0.3 , 1.0 , 0.4 ) , col_off : = Color ( 1.0 , 0.2 , 0.15 ) ) -> void :
	if not comms_leds . has ( name ) :
		return
	var m : StandardMaterial3D = comms_leds [ name ]
	m . emission = col_on if on else col_off
	m . albedo_color = ( col_on if on else col_off ) . darkened ( 0.6 )
	m . emission_energy_multiplier = 2.5 if on else 0.8
func _control_room_furnish ( o : Node3D , pb : PB , cx0 : float , cx1 : float , cz0 : float , cz1 : float ) -> void :
	var xm : = cx0 + 4.4
	var cc : = Vector3 ( xm , 0.0 , cz0 + 2.5 )
	var arc : Array = [ -56.0 , -28.0 , 0.0 , 28.0 , 56.0 ]
	var R : = 1.65
	var seg_pos : Array = [ ]
	for ang in arc :
		var a : = deg_to_rad ( float ( ang ) )
		var pos : = cc + Vector3 ( sin ( a ) * R , 0.0 , cos ( a ) * R )
		seg_pos . append ( pos )
		_prop ( o , "ctl_desk_seg" , pos , a + PI )
	_lab_solid ( o , cc + Vector3 ( 0 , 0.45 , 1.3 ) , Vector3 ( 3.0 , 0.9 , 1.1 ) )
	_lab_solid ( o , cc + Vector3 ( -1.4 , 0.45 , 0.9 ) , Vector3 ( 0.9 , 0.9 , 1.0 ) )
	_lab_solid ( o , cc + Vector3 ( 1.4 , 0.45 , 0.9 ) , Vector3 ( 0.9 , 0.9 , 1.0 ) )
	for si in [ 1 , 3 ] :
		var sp : Vector3 = seg_pos [ si ]
		var dd : = ( cc - sp ) . normalized ( )
		var yw : = atan2 ( dd . x , dd . z )
		_prop ( o , "crt_monitor" , sp + Vector3 ( 0 , 0.8 , 0 ) , yw )
		var sq : = _anim_screen ( o , sp + Vector3 ( 0 , 1.02 , 0 ) + dd * 0.205 , Vector2 ( 0.4 , 0.3 ) , yw , 0 if si == 1 else 2 , 0.18 , Color ( 0.9 , 1 , 0.9 ) )
		comms_scr_nodes . append ( sq )
	await _yield("_control_room_furnish:4930")
	var s2p : Vector3 = seg_pos [ 2 ]
	_prop ( o , "kit_keyboard" , s2p + Vector3 ( 0 , 0.81 , -0.1 ) , PI )
	_prop ( o , "kit_papers" , seg_pos [ 3 ] + Vector3 ( -0.1 , 0.81 , -0.05 ) , 0.5 )
	_prop ( o , "kit_papers" , seg_pos [ 0 ] + Vector3 ( -0.15 , 0.81 , -0.12 ) , -0.4 )
	for pi in [ 0 , 4 ] :
		var pp : Vector3 = seg_pos [ pi ]
		var pa : = deg_to_rad ( float ( arc [ pi ] ) )
		_prop ( o , "kit_phone" , pp + Vector3 ( 0 , 0.81 , 0 ) - Vector3 ( sin ( pa ) , 0 , cos ( pa ) ) * 0.05 , pa + PI )
	var rp : Vector3 = seg_pos [ 0 ]
	_prop ( o , "radio" , rp + Vector3 ( 0.1 , 0.81 , 0.2 ) , PI )
	pb . cyl ( rp + Vector3 ( 0.3 , 1.35 , 0.28 ) , 0.008 , 0.7 , "steel" , Vector3 ( 0.1 , 0 , 0.12 ) , 6 )
	var rl : = Label3D . new ( )
	rl . pixel_size = 0.0016
	rl . font_size = 64
	rl . shaded = false
	rl . modulate = Color ( 0.4 , 1.0 , 0.5 )
	rl . text = "RX OFF"
	rl . position = rp + Vector3 ( 0.1 , 1.08 , 0.035 )
	rl . rotation . y = PI
	o . add_child ( rl )
	await _yield("_control_room_furnish:4950")
	comms_radio_lbl = rl
	var hp : Vector3 = seg_pos [ 3 ] + Vector3 ( 0.32 , 0.8 , 0.0 )
	_prop ( o , "kit_headset" , hp - Vector3 ( 0 , 0.0 , 0.0 ) , PI + 0.5 )
	_prop ( o , "kit_mug" , seg_pos [ 1 ] + Vector3 ( -0.1 , 0.81 , -0.1 ) , 0.0 )
	_prop ( o , "kit_mug" , seg_pos [ 4 ] + Vector3 ( 0.12 , 0.81 , 0.05 ) , 2.0 )
	var ch : = cc + Vector3 ( 0.1 , 0 , -0.15 )
	_prop ( o , "swivel_chair" , ch , 0.35 )
	_lab_solid ( o , ch + Vector3 ( 0 , 0.5 , 0 ) , Vector3 ( 0.5 , 1.0 , 0.55 ) )
	var mon_x : Array = [ xm - 1.85 , xm , xm + 1.85 ]
	for k in 3 :
		var mx : float = mon_x [ k ]
		_prop ( o , "wall_monitor" , Vector3 ( mx , 2.25 , cz1 - 0.12 ) , PI )
		var bq : = _anim_screen ( o , Vector3 ( mx , 2.25 , cz1 - 0.205 ) , Vector2 ( 1.54 , 1.02 ) , PI , k , [ 0.12 , 0.0 , 0.07 ] [ k ] )
		comms_scr_nodes . append ( bq )
		var cl : = Label3D . new ( )
		cl . pixel_size = 0.0028
		cl . font_size = 48
		cl . shaded = false
		cl . modulate = [ Color ( 0.5 , 1.0 , 0.55 ) , Color ( 1.0 , 0.8 , 0.25 ) , Color ( 0.5 , 1.0 , 0.55 ) ] [ k ]
		cl . outline_size = 0
		cl . position = Vector3 ( mx , 2.25 - 0.98 , cz1 - 0.215 )      # sotto lo schermo, non sopra il testo (pista H)
		cl . rotation . y = PI
		cl . text = "..."
		o . add_child ( cl )
		comms_scr_nodes . append ( cl )
		var txts : Array = [ [ "CARRIER: NONE" , "SCAN 3.8-4.6 MHZ" , "NO ANSWER" , "LINE 2: BUSY" ] , [ "TOWER 02  LOAD 12%" , "PWR BUS: FAULT" , "BACKUP: 4 H 12 M" , "COOLING: LOW" ] , [ "UPLINK: LOST" , "SURFACE: NO SIGNAL" , "LOCAL NET: OK" , "MOSCHITO LINK: STBY" ] ] [ k ]
		comms_cyc . append ( [ cl , txts , 2.2 + 0.4 * float ( k ) ] )
	await _yield("_control_room_furnish:4977")
	var wx : = cx1 - 1.5
	pb . box ( Vector3 ( wx , 2.0 , cz1 - 0.06 ) , Vector3 ( 2.0 , 1.4 , 0.06 ) , "dark" )
	_prop ( o , "window_frame" , Vector3 ( wx , 2.0 , cz1 - 0.1 ) , PI )
	var wq : = MeshInstance3D . new ( )
	var wqm : = QuadMesh . new ( )
	wqm . size = Vector2 ( 1.96 , 1.34 )
	wq . mesh = wqm
	var wmt : = StandardMaterial3D . new ( )
	wmt . albedo_texture = _hall_tex ( )
	wmt . shading_mode = BaseMaterial3D . SHADING_MODE_UNSHADED
	wmt . texture_filter = BaseMaterial3D . TEXTURE_FILTER_NEAREST
	wq . material_override = wmt
	wq . position = Vector3 ( wx , 2.0 , cz1 - 0.092 )
	wq . rotation . y = PI
	o . add_child ( wq )
	_label ( o , "OBSERVATION WINDOW" , Vector3 ( wx , 1.1 , cz1 - 0.02 ) , PI , 0.04 , Color ( 0.85 , 0.85 , 0.8 , 0.9 ) , false , 1.2 )
	var bar : = MeshInstance3D . new ( )
	bar . mesh = Shell.mesh("light_bar")
	await _yield("_control_room_furnish:4997")
	comms_bar_mat = StandardMaterial3D . new ( )
	comms_bar_mat . albedo_color = Color ( 0.7 , 0.72 , 0.75 )
	comms_bar_mat . emission_enabled = true
	comms_bar_mat . emission = Color ( 0.85 , 0.95 , 1.0 )
	comms_bar_mat . emission_energy_multiplier = 3.0
	bar . material_override = comms_bar_mat
	bar . position = Vector3 ( xm , 3.3 , cc . z + 1.0 )
	o . add_child ( bar )
	pb . box ( Vector3 ( xm , 3.34 , cc . z + 1.0 ) , Vector3 ( 3.5 , 0.03 , 0.22 ) , "dark" )
	for lx in [ xm - 1.0 , xm + 1.0 ] :
		var bl : = OmniLight3D . new ( )
		bl . light_color = Color ( 0.85 , 0.95 , 1.0 )
		bl . light_energy = 0.9
		bl . omni_range = 6.0
		bl . shadow_enabled = false
		bl . position = Vector3 ( lx , 3.0 , cc . z + 1.0 )
		o . add_child ( bl )
		comms_bar_lights . append ( bl )
	_label ( o , "RADIO CONTROL - OPERATOR 1" , Vector3 ( xm , 1.1 , cz1 - 0.02 ) , PI , 0.045 , Color ( 0.85 , 0.85 , 0.8 , 0.9 ) , false , 2.2 )
	var gq : = MeshInstance3D . new ( )
	await _yield("_control_room_furnish:5017")
	var gqm : = QuadMesh . new ( )
	gqm . size = Vector2 ( 1.96 , 1.34 )
	gq . mesh = gqm
	var gmt : = StandardMaterial3D . new ( )
	gmt . albedo_color = Color ( 0.62 , 0.78 , 0.9 , 0.12 )
	gmt . transparency = BaseMaterial3D . TRANSPARENCY_ALPHA
	gmt . metallic = 0.9
	gmt . roughness = 0.04
	gmt . specular_mode = BaseMaterial3D . SPECULAR_SCHLICK_GGX
	gq . material_override = gmt
	gq . position = Vector3 ( wx , 2.0 , cz1 - 0.165 )
	gq . rotation . y = PI
	gq . name = "VetroOsservazione"
	o . add_child ( gq )
	_prop ( o , "cable_bundle" , Vector3 ( xm , 3.05 , cz1 - 0.3 ) , 0.0 )
	_prop ( o , "cable_cover" , Vector3 ( xm + 0.2 , 0.0 , cc . z + 2.2 ) , 0.05 )
	var wl : = cx0 + 0.05
	var items : Array = [ [ "comms_map" , Vector3 ( wl , 1.9 , cz0 + 3.25 ) , 1.25 , 0.95 ] , [ "comms_schema" , Vector3 ( wl , 1.9 , cz0 + 4.6 ) , 1.0 , 0.75 ] , [ "comms_schedule" , Vector3 ( wl , 1.75 , cz0 + 5.5 ) , 0.5 , 0.7 ] ]
	for it in items :
		var ip : Vector3 = it [ 1 ]
		var fr : = _prop ( o , "wall_frame" , ip , PI / 2.0 )
		fr . scale = Vector3 ( float ( it [ 2 ] ) + 0.08 , float ( it [ 3 ] ) + 0.08 , 1.0 )
		Gear . image_quad ( o , String ( it [ 0 ] ) , ip + Vector3 ( 0.026 , 0 , 0 ) , PI / 2.0 , Vector2 ( float ( it [ 2 ] ) , float ( it [ 3 ] ) ) , 0.0 , "comms" )
	await _yield("_control_room_furnish:5040")
	_prop ( o , "sign_exit" , Vector3 ( cx1 - 0.05 , 2.7 , cz0 + 0.8 ) , - PI / 2.0 )
	_prop ( o , "sign_warn" , Vector3 ( cx1 - 0.05 , 1.7 , cz0 + 3.6 ) , - PI / 2.0 )
func _comms_sw_apply ( refresh_only : = false ) -> void :
	var on_l : bool = bool ( comms_sw [ "lights" ] )
	if comms_bar_mat != null :
		comms_bar_mat . emission_energy_multiplier = 3.0 if on_l else 0.0
	for bl in comms_bar_lights :
		( bl as OmniLight3D ) . visible = on_l
	for sn in comms_scr_nodes :
		if sn != null and is_instance_valid ( sn ) :
			( sn as Node3D ) . visible = bool ( comms_sw [ "screens" ] )
	if comms_radio_lbl != null :
		comms_radio_lbl . text = ( "RX %.1f MHZ" % ( 3.8 + 0.2 * float ( int ( comms_sw [ "freq" ] ) ) ) ) if bool ( comms_sw [ "radio" ] ) else "RX OFF"
	if comms_droid_lamp != null :
		comms_droid_lamp . visible = bool ( comms_sw [ "droid" ] )
	comms_sw [ "door" ] = comms_open
	_led_set ( "lights" , on_l , Color ( 1.0 , 0.85 , 0.3 ) , Color ( 0.35 , 0.3 , 0.1 ) )
	_led_set ( "screens" , bool ( comms_sw [ "screens" ] ) , Color ( 0.3 , 1.0 , 0.4 ) , Color ( 0.35 , 0.1 , 0.1 ) )
	_led_set ( "door" , comms_open , Color ( 1.0 , 0.85 , 0.3 ) , Color ( 0.35 , 0.3 , 0.1 ) )
	_led_set ( "droid" , bool ( comms_sw [ "droid" ] ) , Color ( 0.3 , 1.0 , 0.4 ) , Color ( 0.35 , 0.1 , 0.1 ) )
	_led_set ( "radio" , bool ( comms_sw [ "radio" ] ) , Color ( 0.3 , 1.0 , 0.4 ) , Color ( 0.35 , 0.1 , 0.1 ) )
	if comms_knob_rx != null :
		comms_knob_rx . rotation . z = -1.2 if bool ( comms_sw [ "radio" ] ) else 0.0
	if comms_knob_fq != null :
		comms_knob_fq . rotation . z = 1.0 - 0.5 * float ( int ( comms_sw [ "freq" ] ) )
	for k in comms_levers . size ( ) :
		var lv : Node3D = comms_levers [ k ] [ 0 ]
		var engaged : bool = comms_reset
		lv . rotation . x = -0.6 if engaged else 0.6
		_led_set ( "lever%d" % k , engaged )
func _lever_flick_back ( ) -> void :
	for k in comms_levers . size ( ) :
		var lv : Node3D = comms_levers [ k ] [ 0 ]
		lv . rotation . x = 0.6
		_led_set ( "lever%d" % k , false )
func _comms_press ( key : String ) -> void :
	Sfx . play ( "click" , -3.0 , 1.1 )
	if key == "door" :
		_comms_door_set ( not comms_open )
	else :
		comms_sw [ key ] = not bool ( comms_sw [ key ] )
	_comms_sw_apply ( )
	GameState . say ( "MSG_SW_%s_%s" % [ key . to_upper ( ) , "ON" if ( comms_open if key == "door" else bool ( comms_sw [ key ] ) ) else "OFF" ] )
func _comms_main ( ) -> void :
	if comms_reset :
		GameState . say ( "MSG_RESET_DONE" )
		Sfx . play ( "click" , -6.0 , 1.0 )
		return
	comms_reset = true
	Sfx . play ( "lever" , -2.0 , 0.8 )
	_comms_sw_apply ( )
	var tr : = get_tree ( )
	tr . create_timer ( 0.35 ) . timeout . connect ( func ( ) :
		comms_sw [ "lights" ] = true
		Sfx . play ( "click" , -3.0 , 0.7 )
		_comms_sw_apply ( ) )
	tr . create_timer ( 0.55 ) . timeout . connect ( func ( ) :
		comms_sw [ "lights" ] = false
		_comms_sw_apply ( ) )
	tr . create_timer ( 0.8 ) . timeout . connect ( func ( ) :
		comms_sw [ "lights" ] = true
		Sfx . play ( "hum" , -8.0 , 1.0 )
		_comms_sw_apply ( ) )
	tr . create_timer ( 1.4 ) . timeout . connect ( func ( ) :
		comms_sw [ "screens" ] = true
		Sfx . play ( "pickup" , -6.0 , 0.8 )
		_comms_screen_update ( )
		_comms_sw_apply ( ) )
	tr . create_timer ( 2.0 ) . timeout . connect ( func ( ) :
		comms_sw [ "radio" ] = true
		Sfx . play ( "static" , -12.0 , 1.0 )
		_comms_sw_apply ( ) )
	tr . create_timer ( 2.8 ) . timeout . connect ( func ( ) :
		comms_sw [ "droid" ] = true
		Sfx . play ( "clang" , -10.0 , 0.7 )
		if comms_robot is LeninDrone :      # Il robot si accende (luci, ottica, sguardo verso l'eroe)
			( comms_robot as LeninDrone ) . activate ( )
			( comms_robot as LeninDrone ) . look_at_node = level . player
		if is_instance_valid ( comms_light ) :
			comms_light . light_color = Color ( 0.4 , 1.0 , 0.5 )
		_comms_sw_apply ( ) )
	tr . create_timer ( 3.6 ) . timeout . connect ( func ( ) :
		GameState . flags [ "lenin_woken" ] = true
		if robot_english ( ) :
			GameState . say ( "MSG_ROBOT_WAKE" )
			GameState . convoy_event . emit ( "lenin_woken" )      # Parte lenin_01, poi 02-04
		else :      #il robot si presenta in russo, sottotitolo inglese; il drone suggerisce di scaricare l inglese
			GameState . say ( "MSG_ROBOT_RU" )
			Sfx . play ( "static" , -10.0 , 1.0 )
			tr . create_timer ( 6.0 ) . timeout . connect ( func ( ) :
				if not robot_english ( ) :
					GameState . say ( "MSG_DRONE_LANG" ) )
		Sfx . play ( "note" ) )
	tr . create_timer ( 7.5 ) . timeout . connect ( func ( ) :
		if not said_robot and robot_english ( ) :
			GameState . say ( "MSG_ROBOT_1" )
			said_robot = true )
	for st in [ [ "MSG_COMPANY_1" , 16.0 ] , [ "MSG_DAX_1" , 27.0 ] , [ "MSG_ROBOT_3" , 37.0 ] , [ "MSG_MOSCHITO_PLAN" , 48.0 ] ] :
		tr . create_timer ( float ( st [ 1 ] ) ) . timeout . connect ( func ( ) :
			if String ( st [ 0 ] ) == "MSG_ROBOT_3" and not robot_english ( ) :      # il robot non parla ancora inglese
				return
			GameState . say ( String ( st [ 0 ] ) )
			if String ( st [ 0 ] ) == "MSG_DAX_1" :      # Indizio sul raffreddamento (radio: la Compagnia sapeva)
				GameState . flags [ "hint_cooling_radio" ] = true
			elif String ( st [ 0 ] ) == "MSG_ROBOT_3" :      # Il robot indica il raffreddamento come punto debole
				GameState . flags [ "hint_cooling_robot" ] = true )
func debug_sw ( names : PackedStringArray ) -> void :
	for nm in names :
		match nm :
			"main" : _comms_main ( )
			"gen" :      # prova: avvia il generatore del bunker come farebbe il giocatore
				if lab_gen_it != null and lab_gen_it.callback.is_valid ( ) :
					lab_gen_it.callback.call ( )
			"dcopen" :      # prova: data center aperto con la chiave del dott. Smirnov
				dc_key = true
				open_dc_door ( 0 )
				open_dc_door ( 1 )
			"lab2arc" : lab2_force = true
			"reactor" :
				comms_sw [ "droid" ] = true
				_nuke_use ( )
			"cool" :
				if reactor != null :
					reactor . valve_a = true
					reactor . valve_b = true
					reactor . stop_cooling ( )
			"cracks" :
				if reactor != null :
					reactor . crack_stage = 3
					reactor . _apply_cracks ( )
			"escape" :
				if reactor != null :
					reactor . escape ( )
			"explode" :
				if reactor != null :
					reactor . timer_left = 0.5
			_ : _comms_press ( nm )
func _comms_door_set ( open : bool ) -> void :
	if open :
		open_comms_door ( )
	elif comms_open :
		comms_open = false
		Sfx . play ( "pickup" , -4.0 , 0.7 )
		comms_block . process_mode = Node . PROCESS_MODE_INHERIT
		comms_block . collision_layer = 1
		var tw : = create_tween ( )
		tw . tween_property ( comms_leaf , "position:x" , 0.0 , 1.2 ) . set_trans ( Tween . TRANS_SINE )
		for it in comms_leaf . get_parent ( ) . get_children ( ) :
			if it is Interactable :
				( it as Interactable ) . enabled = true
func _radio_hw ( nm : String ) -> Node3D :
	var path : String = Weapons . _pc ( "radio_" + nm )
	if not ResourceLoader . exists ( path ) :
		return null
	return ( load ( path ) as PackedScene ) . instantiate ( ) as Node3D
func _radio_wall_panel ( o : Node3D , cx0 : float , cz0 : float , _cz1 : float ) -> void :
	var pn : = Node3D . new ( )
	pn . name = "QuadroRadio"
	pn . position = Vector3 ( cx0 + 0.04 , 1.45 , cz0 + 1.35 )
	pn . rotation . y = PI / 2.0
	o . add_child ( pn )
	_prop ( pn , "switchboard" , Vector3 . ZERO , 0.0 )
	_label ( pn , "MAIN SWITCHBOARD - RADIO ROOM" , Vector3 ( 0 , 0.64 , 0.045 ) , 0.0 , 0.05 , Color ( 0.1 , 0.1 , 0.08 , 0.95 ) , false , 1.8 )
	_label ( pn , "MAIN POWER LEVER: UP = ON" , Vector3 ( 0 , -0.69 , 0.045 ) , 0.0 , 0.04 , Color ( 0.1 , 0.1 , 0.08 , 0.95 ) , false , 1.8 )
	for gi in 2 :
		var gq : = MeshInstance3D . new ( )
		var gqm : = QuadMesh . new ( )
		gqm . size = Vector2 ( 0.38 , 0.38 )
		gq . mesh = gqm
		var gm : = StandardMaterial3D . new ( )
		gm . albedo_texture = _dial_tex ( 0.7 , 10 )
		gm . transparency = BaseMaterial3D . TRANSPARENCY_ALPHA
		gq . material_override = gm
		gq . position = Vector3 ( 0.45 if gi == 0 else 0.82 , -0.5 , 0.052 )
		pn . add_child ( gq )
		var nd : = Node3D . new ( )
		nd . position = gq . position + Vector3 ( 0 , 0 , 0.004 )
		var nhw : = _radio_hw ( "needle" )
		if nhw != null :
			nd . add_child ( nhw )
		else :
			var np : = PB . new ( )
			np . box ( Vector3 ( 0 , 0.08 , 0 ) , Vector3 ( 0.012 , 0.16 , 0.004 ) , "red" )
			np . cyl ( Vector3 . ZERO , 0.02 , 0.006 , "steel" , Vector3 ( PI / 2.0 , 0 , 0 ) , 8 )
			nd . add_child ( np . build ( "Lancetta" ) )
		var dbz : = _radio_hw ( "dialbezel" )
		if dbz != null :
			dbz . position = gq . position + Vector3 ( 0 , 0 , 0.006 )
			pn . add_child ( dbz )
			var glass : = MeshInstance3D . new ( )
			var glm : = QuadMesh . new ( )
			glm . size = Vector2 ( 0.37 , 0.37 )
			glass . mesh = glm
			var gmat : = StandardMaterial3D . new ( )
			gmat . albedo_color = Color ( 0.75 , 0.9 , 0.9 , 0.07 )
			gmat . transparency = BaseMaterial3D . TRANSPARENCY_ALPHA
			gmat . roughness = 0.04
			gmat . metallic_specular = 1.0
			glass . material_override = gmat
			glass . position = gq . position + Vector3 ( 0 , 0 , 0.02 )
			glass . cast_shadow = GeometryInstance3D . SHADOW_CASTING_SETTING_OFF
			pn . add_child ( glass )
		pn . add_child ( nd )
		comms_needles . append ( [ nd , 0.3 if gi == 0 else -0.2 , 0.35 , 0.9 + 0.5 * float ( gi ) , float ( gi ) * 2.0 ] )
	await _yield("_radio_wall_panel:5244")
	comms_levers . clear ( )
	var names : = [ "AUX 1" , "MAIN POWER" , "AUX 2" ]
	for k in 3 :
		var lx : = -0.7 + float ( k ) * 0.7
		var slot : = PB . new ( )
		slot . rbox ( Vector3 ( lx , 0.28 , 0.05 ) , Vector3 ( 0.24 , 0.42 , 0.02 ) , 0.01 , "dark" )
		slot . rbox ( Vector3 ( lx , 0.28 , 0.062 ) , Vector3 ( 0.05 , 0.3 , 0.01 ) , 0.005 , "steel" )
		slot . cyl ( Vector3 ( lx , 0.28 , 0.07 ) , 0.05 , 0.04 , "steel" , Vector3 ( PI / 2.0 , 0 , 0 ) , 14 )
		pn . add_child ( slot . build ( "FessuraLeva%d" % k ) )
		var pv : = Node3D . new ( )
		pv . position = Vector3 ( lx , 0.28 , 0.08 )
		var lhw : = _radio_hw ( "lever" )
		if lhw != null :
			pv . add_child ( lhw )
		else :
			var lp : = PB . new ( )
			lp . cyl ( Vector3 ( 0 , 0 , 0.1 ) , 0.014 , 0.2 , "steel" , Vector3 ( PI / 2.0 , 0 , 0 ) , 8 )
			lp . cyl ( Vector3 ( 0 , 0 , 0.21 ) , 0.035 , 0.06 , "red" , Vector3 ( PI / 2.0 , 0 , 0 ) , 10 )
			pv . add_child ( lp . build ( "Leva%d" % k ) )
		pn . add_child ( pv )
		comms_levers . append ( [ pv ] )
		var led : = MeshInstance3D . new ( )
		led . mesh = Shell.mesh("radio_dome")
		var lmat : = _led_mat ( Color ( 1.0 , 0.2 , 0.15 ) , false )
		led . material_override = lmat
		led . position = Vector3 ( lx , 0.55 - 0.02 , 0.06 )
		pn . add_child ( led )
		var lbz : = _radio_hw ( "ledbezel" )
		if lbz != null :
			lbz . position = Vector3 ( lx , 0.53 , 0.046 )
			pn . add_child ( lbz )
		comms_leds [ "lever%d" % k ] = lmat
		_label ( pn , String ( names [ k ] ) , Vector3 ( lx , 0.02 + 0.0 , 0.045 ) + Vector3 ( 0 , 0.0 , 0 ) , 0.0 , 0.045 , Color ( 0.1 , 0.1 , 0.08 , 0.95 ) , false , 0.5 )
		if k == 1 :
			var swi : = Interactable . new ( )
			swi . prompt = "LBL_SW_MAIN"
			swi . reach = 2.1
			swi . position = Vector3 ( lx , 0.28 , 0.5 )
			swi . callback = func ( ) : _comms_main ( )
			pn . add_child ( swi )
	await _yield("_radio_wall_panel:5289")
	var btn : Array = [ [ "lights" , "LIGHTS" , Color ( 0.9 , 0.7 , 0.1 ) ] , [ "screens" , "SCREENS" , Color ( 0.15 , 0.55 , 0.2 ) ] , [ "door" , "DOOR" , Color ( 0.7 , 0.1 , 0.08 ) ] , [ "droid" , "DROID" , Color ( 0.15 , 0.25 , 0.6 ) ] ]
	for k in 4 :
		var bx : = -0.75 + float ( k ) * 0.5
		var bhw : = _radio_hw ( "btnbase" )
		if bhw != null :
			bhw . position = Vector3 ( bx , -0.15 , 0.058 )
			pn . add_child ( bhw )
		else :
			var bp : = PB . new ( )
			bp . cyl ( Vector3 ( bx , -0.15 , 0.055 ) , 0.065 , 0.02 , "dark" , Vector3 ( PI / 2.0 , 0 , 0 ) , 16 )
			pn . add_child ( bp . build ( "BaseBottone%d" % k ) )
		var bm : = MeshInstance3D . new ( )
		bm . mesh = Shell.mesh("radio_cap")
		bm . material_override = Mats . plain ( btn [ k ] [ 2 ] as Color , 0.4 )
		bm . rotation . x = PI / 2.0
		bm . position = Vector3 ( bx , -0.15 , 0.08 )
		pn . add_child ( bm )
		var led2 : = MeshInstance3D . new ( )
		led2 . mesh = Shell.mesh("radio_lens")
		var lmat2 : = _led_mat ( Color ( 0.3 , 1.0 , 0.4 ) , true )
		led2 . material_override = lmat2
		led2 . position = Vector3 ( bx , -0.07 + 0.19 - 0.19 , 0.06 ) + Vector3 ( 0 , 0.0 , 0 )
		led2 . position . y = -0.255
		pn . add_child ( led2 )
		comms_leds [ String ( btn [ k ] [ 0 ] ) ] = lmat2
		_label ( pn , String ( btn [ k ] [ 1 ] ) , Vector3 ( bx , -0.31 , 0.045 ) , 0.0 , 0.04 , Color ( 0.1 , 0.1 , 0.08 , 0.95 ) , false , 0.46 )
		var bi : = Interactable . new ( )
		bi . prompt = "LBL_SW_" + String ( btn [ k ] [ 1 ] )
		bi . reach = 2.1
		bi . position = Vector3 ( bx , -0.15 , 0.5 )
		var key : String = String ( btn [ k ] [ 0 ] )
		bi . callback = func ( ) :
			bm . position . z = 0.06
			get_tree ( ) . create_timer ( 0.15 ) . timeout . connect ( func ( ) : bm . position . z = 0.08 )
			_comms_press ( key )
		pn . add_child ( bi )
	await _yield("_radio_wall_panel:5332")
	var kn : Array = [ [ "RX PWR" , -0.82 ] , [ "FREQ" , -0.5 ] ]
	for k in 2 :
		var kx : float = kn [ k ] [ 1 ]
		var kp : = PB . new ( )
		kp . cyl ( Vector3 ( kx , -0.52 , 0.055 ) , 0.085 , 0.02 , "dark" , Vector3 ( PI / 2.0 , 0 , 0 ) , 18 )
		pn . add_child ( kp . build ( "BaseManopola%d" % k ) )
		var kn_n : = Node3D . new ( )
		kn_n . position = Vector3 ( kx , -0.52 , 0.07 )
		var khw : = _radio_hw ( "knob" )
		if khw != null :
			kn_n . add_child ( khw )
		else :
			var kb : = PB . new ( )
			kb . cyl ( Vector3 ( 0 , 0 , 0.02 ) , 0.06 , 0.04 , "steel" , Vector3 ( PI / 2.0 , 0 , 0 ) , 16 )
			kb . box ( Vector3 ( 0 , 0.04 , 0.045 ) , Vector3 ( 0.012 , 0.05 , 0.01 ) , "red" )
			kn_n . add_child ( kb . build ( "Manopola%d" % k ) )
		pn . add_child ( kn_n )
		if k == 0 :
			comms_knob_rx = kn_n
		else :
			comms_knob_fq = kn_n
		_label ( pn , String ( kn [ k ] [ 0 ] ) , Vector3 ( kx , -0.66 + 0.0 , 0.045 ) , 0.0 , 0.04 , Color ( 0.1 , 0.1 , 0.08 , 0.95 ) , false , 0.4 )
		var ki : = Interactable . new ( )
		ki . prompt = "LBL_SW_RXPWR" if k == 0 else "LBL_SW_FREQ"
		ki . reach = 2.1
		ki . position = Vector3 ( kx , -0.52 , 0.5 )
		var kk : = k
		ki . callback = func ( ) :
			Sfx . play ( "click" , -3.0 , 0.8 )
			if kk == 0 :
				comms_sw [ "radio" ] = not bool ( comms_sw [ "radio" ] )
				GameState . say ( "MSG_SW_RADIO_ON" if bool ( comms_sw [ "radio" ] ) else "MSG_SW_RADIO_OFF" )
			else :
				comms_sw [ "freq" ] = ( int ( comms_sw [ "freq" ] ) + 1 ) % 5
				GameState . say ( "MSG_SW_FREQ" )
			_comms_sw_apply ( )
		pn . add_child ( ki )
	await _yield("_radio_wall_panel:5369")
	if comms_robot != null :
		comms_droid_lamp = OmniLight3D . new ( )
		comms_droid_lamp . light_color = Color ( 1.0 , 0.6 , 0.2 )
		comms_droid_lamp . light_energy = 0.6
		comms_droid_lamp . omni_range = 2.5
		comms_droid_lamp . shadow_enabled = false
		comms_droid_lamp . position = Vector3 ( 0 , 0.9 , 0 )
		comms_droid_lamp . add_to_group ( "lenin_lamp" )      # Pulsazione a tempo col parlato
		comms_robot . add_child ( comms_droid_lamp )
	_comms_sw_apply ( )
static func _stain_tex ( kind : int ) -> ImageTexture :
	if _tex_cache2 . has ( 300 + kind ) :
		return _tex_cache2 [ 300 + kind ]
	var w : = 32
	var h : = 96
	var img : = Image . create ( w , h , false , Image . FORMAT_RGBA8 )
	var fnz : = FastNoiseLite . new ( )
	fnz . seed = 11 + kind
	fnz . frequency = 0.09
	for y in h :
		for x in w :
			var cx : = float ( x ) - float ( w ) / 2.0 + fnz . get_noise_2d ( 0.0 , float ( y ) ) * 6.0
			var wd : = 3.0 + 6.0 * ( 1.0 - float ( y ) / float ( h ) ) * ( 0.5 + 0.5 * fnz . get_noise_2d ( float ( x ) , 7.0 ) )
			var a : = clampf ( 1.0 - absf ( cx ) / wd , 0.0 , 1.0 ) * clampf ( float ( y ) / 14.0 , 0.0 , 1.0 ) * clampf ( 1.2 - float ( y ) / float ( h ) , 0.0 , 1.0 )
			var c : = Color ( 0.45 , 0.2 , 0.07 , a * 0.75 ) if kind == 0 else Color ( 0.05 , 0.09 , 0.08 , a * 0.6 )
			img . set_pixel ( x , y , c )
	var t : = ImageTexture . create_from_image ( img )
	_tex_cache2 [ 300 + kind ] = t
	return t
func _stain_quad ( parent : Node3D , pos : Vector3 , size : Vector2 , yaw : float , kind : int ) -> void :
	var q : = MeshInstance3D . new ( )
	var qm : = QuadMesh . new ( )
	qm . size = size
	q . mesh = qm
	var m : = StandardMaterial3D . new ( )
	m . albedo_texture = _stain_tex ( kind )
	m . transparency = BaseMaterial3D . TRANSPARENCY_ALPHA
	m . roughness = 0.5
	q . material_override = m
	q . position = pos
	q . rotation . y = yaw
	parent . add_child ( q )
var flick_neons : Array = [ ]
var flick_hum_t : = 0.0
func _flick_neon ( parent : Node3D , pos : Vector3 , len : float , seed_ : float , _unused : float ) -> void :
	var nm : = StandardMaterial3D . new ( )
	nm . albedo_color = Color ( 0.55 , 0.56 , 0.58 )
	nm . emission_enabled = true
	nm . emission = Color ( 0.85 , 0.97 , 1.0 )
	nm . emission_energy_multiplier = 3.0
	# neon: modello proprio (neon_fixture.glb) col tubo emissivo animato
	var tube : Node3D = _prop(parent, "neon_fixture", pos + Vector3(0, -0.02, 0), PI / 2.0)
	tube.scale = Vector3(1.0, 1.0, (len + 0.1) / 2.5)
	for ftb in tube.find_children("*tube*", "MeshInstance3D", true, false):
		(ftb as MeshInstance3D).material_override = nm
	var lt := OmniLight3D.new()
	lt.light_color = Color(0.8, 0.95, 1.0)
	lt.light_energy = 1.1
	lt.omni_range = 5.5
	lt.shadow_enabled = false
	lt.position = pos + Vector3(0, -0.25, 0)
	parent.add_child(lt)
	var halo := MeshInstance3D.new()                 # alone: parallelepipedo morbido additivo attorno al tubo
	var hm := BoxMesh.new()
	hm.size = Vector3(len + 0.3, 0.25, 0.3)
	halo.mesh = hm
	var hmt := StandardMaterial3D.new()
	hmt.albedo_color = Color(0.6, 0.85, 1.0, 0.1)
	hmt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hmt.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	hmt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hmt.cull_mode = BaseMaterial3D.CULL_FRONT
	halo.material_override = hmt
	halo.position = pos + Vector3(0, -0.04, 0)
	parent.add_child(halo)
	flick_neons.append([nm, lt, hmt, seed_, tube, 1.1])

static func _flick_level(t: float, seed_: float) -> float:
	# base quasi sempre acceso con piccole instabilita'; ogni ~7 s una crisi di 1,2 s con accensioni e spegnimenti rapidi
	var lv := 1.0
	var n := sin(t * 11.0 + seed_) * sin(t * 4.7 + seed_ * 2.0) * sin(t * 29.0 + seed_ * 3.0)
	if n > 0.42:
		lv = 0.25
	var cyc := fmod(t + seed_ * 1.3, 7.0)
	if cyc < 1.2:
		var burst := sin(cyc * 52.0 + seed_) + sin(cyc * 17.0)
		lv = 1.0 if burst > 0.7 else (0.1 if burst < -0.2 else 0.45)
	elif cyc > 3.0 and cyc < 3.12:
		lv = 0.0
	return lv

func _flick_step(pl: Node3D, t: float, delta: float) -> void:
	flick_hum_t -= delta
	for fn in flick_neons:
		var tube: Node3D = fn[4]
		if tube == null or not is_instance_valid(tube):
			continue
		var near := tube.global_position.distance_to(pl.global_position)
		var lv := _flick_level(t, float(fn[3]))
		(fn[0] as StandardMaterial3D).emission_energy_multiplier = 3.0 * lv
		(fn[1] as OmniLight3D).light_energy = float(fn[5]) * lv
		var hc := (fn[2] as StandardMaterial3D).albedo_color
		hc.a = 0.12 * lv
		(fn[2] as StandardMaterial3D).albedo_color = hc
		if near < 7.0:
			if flick_hum_t <= 0.0:
				flick_hum_t = 1.8
				Sfx.play("hum", -26.0 + (7.0 - near) * 1.2, 2.4)       # ronzio del reattore del neon
			if lv < 0.5 and randf() < 0.25:
				Sfx.play("click", -16.0 + (7.0 - near), randf_range(1.4, 2.2))     # scatto nelle accensioni rapide

# --------------------------------------------------------------- LABORATORIO 2: stanza a est del corridoio, vista solo dalle vetrate; porta a vetri sempre chiusa, serratura distrutta in corto circuito
var lab2_light: OmniLight3D
var lab2_arc_light: OmniLight3D
var lab2_red: SpotLight3D
var lab2_sparks: CPUParticles3D
var lab2_snd: AudioStreamPlayer3D
var lab2_arc_t := 1.0
var lab2_arc_on := 0.0
var lab2_zm := 0.0
var lab2_force := false

func _lab2(s2: Node3D, wall_m: Material, floor_m: Material, d0: float, cl: float, cw: float, chh: float) -> void:
	var zm := -d0 - 0.2 - 10.5
	lab2_zm = zm
	var xw := cw / 2.0 + 0.1          # asse della parete est del corridoio
	room_pts["lab2door"] = [s2, Vector3(xw - 3.2, 0.15, zm)]
	var z_top := -d0 - 0.2 + 0.2
	var z_bot := -d0 - 0.2 - cl - 0.2
	var a := zm + 3.0
	var b := zm - 3.0
	# parete est con apertura di 6 m per porta e vetrate
	var wm := MB.new(94)
	wm.box(Transform3D(Basis.IDENTITY, Vector3(xw, chh / 2.0, (z_top + a) / 2.0)), Vector3(0.2, chh, z_top - a))
	wm.box(Transform3D(Basis.IDENTITY, Vector3(xw, chh / 2.0, (b + z_bot) / 2.0)), Vector3(0.2, chh, b - z_bot))
	wm.box(Transform3D(Basis.IDENTITY, Vector3(xw, 0.45, zm + 2.15)), Vector3(0.2, 0.9, 1.7))       # davanzali solo ai lati: la porta centrale e' di vetro fino a terra
	wm.box(Transform3D(Basis.IDENTITY, Vector3(xw, 0.45, zm - 2.15)), Vector3(0.2, 0.9, 1.7))
	wm.box(Transform3D(Basis.IDENTITY, Vector3(xw, 2.8, zm)), Vector3(0.2, 0.4, 6.0))
	s2.add_child(MB.instance(wm.commit(wall_m), "ParetiLab2"))
	trim.wall_z(s2, a, z_top, xw, chh)
	trim.wall_z(s2, z_bot, b, xw, chh)
	_lab_solid(s2, Vector3(xw, chh / 2.0, (z_top + a) / 2.0), Vector3(0.2, chh, z_top - a))
	_lab_solid(s2, Vector3(xw, chh / 2.0, (b + z_bot) / 2.0), Vector3(0.2, chh, b - z_bot))
	_lab_solid(s2, Vector3(xw, chh / 2.0, zm), Vector3(0.2, chh, 6.0))      # vetrate e porta: non si attraversano
	# telaio metallico: montanti, traversi e due ante
	await _yield("_lab2:5512")
	_prop(s2, "lab2_window", Vector3(xw, 0.0, zm), 0.0)      # telaio vetrata, ante e lettore: modello proprio (tools/blender/lab2_window.py)
	var rz := zm + 1.5
	_lab_solid(s2, Vector3(xw - 0.32, 0.55, rz), Vector3(0.12, 1.1, 0.12))      # palo del lettore
	# vetro: trasparente, leggermente sporco
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.62, 0.8, 0.78, 0.16)
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.roughness = 0.05
	gm.metallic_specular = 0.9
	for g in [[zm + 2.15, 1.7], [zm - 2.15, 1.7], [zm + 0.5, 1.9], [zm - 0.5, 1.9]]:
		var gq := MeshInstance3D.new()
		var gb := BoxMesh.new()
		var door_glass: bool = float(g[1]) > 1.8
		gb.size = Vector3(0.02, 2.55 if door_glass else 1.7, float(g[1]) / (2.0 if door_glass else 1.0) - 0.05)
		gq.mesh = gb
		gq.material_override = gm
		gq.position = Vector3(xw - 0.01, 1.35 if door_glass else 1.77, float(g[0]))
		s2.add_child(gq)
	for k in 5:
		_stain_quad(s2, Vector3(xw - 0.03, 1.7 + 0.2 * float(k % 3), zm + 2.3 - float(k) * 1.1), Vector2(0.4, 1.0), -PI / 2.0, 1)
	await _yield("_lab2:5532")
	_label(s2, "LABORATORY 2", Vector3(xw - 0.08, 2.8, zm), -PI / 2.0, 0.1, Color(0.9, 0.88, 0.78, 0.95), false, 2.4)
	_prop(s2, "cq_plaque_frank", Vector3(xw - 0.1, 1.65, zm + 4.0), -PI / 2.0)      # Targa accanto alla vetrata (la scritta sopra la porta non si leggeva)
	# serratura rotta: scintille a intermittenza, luce azzurra, fumo sottile, ronzio spazializzato
	var rp := Vector3(xw - 0.45, 1.2, rz)      # lettore su palo (lab2_window.py, RX = -0.32)
	lab2_arc_light = OmniLight3D.new()
	lab2_arc_light.light_color = Color(0.55, 0.8, 1.0)
	lab2_arc_light.light_energy = 0.0
	lab2_arc_light.omni_range = 4.5
	lab2_arc_light.shadow_enabled = false
	lab2_arc_light.position = rp + Vector3(-0.15, 0, 0)
	s2.add_child(lab2_arc_light)
	lab2_red = SpotLight3D.new()                       # faretto rosso lampeggiante sopra la porta
	lab2_red.light_color = Color(1.0, 0.1, 0.05)
	lab2_red.light_energy = 0.0
	lab2_red.spot_range = 5.0
	lab2_red.spot_angle = 55.0
	lab2_red.shadow_enabled = false
	lab2_red.position = Vector3(xw - 0.25, 2.55, zm + 1.5)
	lab2_red.rotation = Vector3(-0.9, PI / 2.0, 0.0)
	s2.add_child(lab2_red)
	await _yield("_lab2:5552")
	_prop(s2, "cable_bundle", Vector3(xw - 0.4, 1.05, rz + 0.05), -PI / 2.0)      # cavi bruciati che penzolano dal lettore
	lab2_sparks = CPUParticles3D.new()
	lab2_sparks.amount = 14
	lab2_sparks.lifetime = 0.35
	lab2_sparks.one_shot = true
	lab2_sparks.explosiveness = 0.9
	lab2_sparks.emitting = false
	lab2_sparks.direction = Vector3(-1, 0.2, 0)
	lab2_sparks.spread = 55.0
	lab2_sparks.initial_velocity_min = 1.2
	lab2_sparks.initial_velocity_max = 3.4
	lab2_sparks.gravity = Vector3(0, -6, 0)
	var spm := SphereMesh.new()
	spm.radius = 0.016
	spm.height = 0.032
	spm.radial_segments = 4
	spm.rings = 2
	lab2_sparks.mesh = spm
	lab2_sparks.material_override = Mats.emissive(Color(0.7, 0.9, 1.0), 6.0)
	lab2_sparks.position = rp
	await _yield("_lab2:5572")
	s2.add_child(lab2_sparks)
	var smk := CPUParticles3D.new()
	smk.amount = 4
	smk.lifetime = 3.0
	smk.preprocess = 3.0
	smk.direction = Vector3(-0.2, 1, 0)
	smk.spread = 12.0
	smk.initial_velocity_min = 0.1
	smk.initial_velocity_max = 0.22
	smk.gravity = Vector3.ZERO
	var sm2 := SphereMesh.new()
	sm2.radius = 0.05
	sm2.height = 0.1
	sm2.radial_segments = 6
	sm2.rings = 3
	smk.mesh = sm2
	var smm := StandardMaterial3D.new()
	smm.albedo_color = Color(0.25, 0.25, 0.27, 0.22)
	smm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	await _yield("_lab2:5592")
	smk.material_override = smm
	smk.position = rp + Vector3(-0.05, 0.12, 0)
	s2.add_child(smk)
	lab2_snd = AudioStreamPlayer3D.new()
	lab2_snd.bus = "Ambient"
	lab2_snd.stream = Sfx.streams["static"]
	lab2_snd.unit_size = 2.5
	lab2_snd.max_distance = 14.0
	lab2_snd.volume_db = -14.0
	lab2_snd.position = rp
	s2.add_child(lab2_snd)
	# annerimento attorno al lettore
	var soot := MeshInstance3D.new()
	var sq := QuadMesh.new()
	sq.size = Vector2(0.7, 0.8)
	soot.mesh = sq
	var sot := StandardMaterial3D.new()
	sot.albedo_texture = _stain_tex(1)
	sot.albedo_color = Color(0, 0, 0, 1)
	sot.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	await _yield("_lab2:5612")
	soot.material_override = sot
	soot.rotation.y = -PI / 2.0
	soot.position = Vector3(xw - 0.062, 1.3, rz)
	s2.add_child(soot)
	var li := Interactable.new()
	li.prompt = "LBL_LAB2_LOCK"
	li.reach = 2.2
	li.position = Vector3(xw - 0.6, 1.2, rz)
	li.callback = func():
		GameState.say("MSG_LAB2_LOCK")
		Sfx.play("click", -6.0, 1.8)
		lab2_arc_t = 0.0
	s2.add_child(li)
	# ---- interno: stanza 7 x 9 x 3, arredo diverso dal laboratorio 1 (isola centrale con microscopi, cappa a vetri, frigo campioni, schedari, scrivanie, lavagna)
	var cx := xw + 0.1 + 3.5
	room_pts["lab2in"] = [s2, Vector3(cx - 1.5, 0.15, zm + 1.5)]
	_lab_shell(s2, Vector3(cx, 0, zm), Vector3(7.0, chh, 9.0), wall_m, floor_m, 95, 1)
	var ip := PB.new()
	_prop(s2, "lab2_island", Vector3(cx, 0.0, zm), 0.0)      # isola con microscopi e provette: modello proprio (tools/blender/lab2_furniture.py)
	_lab_solid(s2, Vector3(cx, 0.46, zm), Vector3(1.45, 0.93, 3.55))
	# cappa chimica con vetri sulla parete est
	await _yield("_lab2:5633")
	var ex := cx + 3.5 - 0.5
	_prop(s2, "lab2_hood", Vector3(ex, 0.0, zm - 1.5), -PI / 2.0)
	_lab_solid(s2, Vector3(ex, 1.5, zm - 1.5), Vector3(1.0, 3.0, 2.7))
	# frigo campioni e schedari sulla parete nord
	var nz := zm - 4.5 + 0.45
	_prop(s2, "fridge_ind", Vector3(cx - 1.8, 0.0, nz), 0.0)      # frigo campioni: modello proprio gia' in uso altrove
	_lab_solid(s2, Vector3(cx - 1.8, 0.95, nz), Vector3(0.85, 1.9, 0.8))
	for k in 3:
		_prop(s2, "filing_cabinet", Vector3(cx - 0.4 + float(k) * 0.55, 0.0, nz - 0.1), 0.0)      # schedari: modello proprio gia' in uso altrove
	_lab_solid(s2, Vector3(cx + 0.4, 0.7, nz - 0.1), Vector3(1.7, 1.4, 0.55))
	# scrivanie con monitor sulla parete sud e sedia, camice appeso
	_office_desk(ip, Vector3(cx - 1.2, 0, zm + 4.0), PI, s2)
	_office_desk(ip, Vector3(cx + 1.6, 0, zm + 4.0), PI, s2)
	_prop(s2, "coat_hung_0", Vector3(cx - 3.4, 0.0, zm + 2.0), PI / 2.0)                         # camice a modello proprio, a un gancio sulla parete ovest
	_prop(s2, "lab2_extras", Vector3(cx, 0.0, zm), 0.0)      # lavagna, sedia, gancio, mensole con barattoli, fogli, sgabello, becher, neon: modello proprio (tools/blender/lab2_extras.py)
	s2.add_child(ip.build("ArredoLab2"))
	# scritte e indizi (inglese)
	_label(s2, "SERUM 9 - DO NOT OPEN", Vector3(cx + 2.2, 1.8, zm - 4.5 + 0.09), 0.0, 0.05, Color(0.8, 0.1, 0.08, 0.95), false, 1.5)
	_label(s2, "BATCH 9: NO CONTACT SINCE JUNE", Vector3(cx + 2.2, 1.55, zm - 4.5 + 0.09), 0.0, 0.04, Color(0.1, 0.12, 0.35, 0.95), false, 1.5)
	_label(s2, "SAMPLES -20 C", Vector3(cx - 1.8, 1.7, nz + 0.41), 0.0, 0.045, Color(0.1, 0.1, 0.1, 0.95), false, 0.7)
	await _yield("_lab2:5653")
	_label(s2, "FUME HOOD 2", Vector3(ex - 0.34, 2.4, zm - 1.5), -PI / 2.0, 0.06, Color(0.1, 0.1, 0.1, 0.95), false, 1.5)
	_label(s2, "LAB 2 - SEALED BY ORDER", Vector3(cx, 2.7, zm + 4.45), PI, 0.08, Color(0.8, 0.1, 0.08, 0.95), false, 2.5)
	lab2_light = OmniLight3D.new()
	lab2_light.light_color = Color(0.85, 0.95, 1.0)
	lab2_light.light_energy = 1.5
	lab2_light.omni_range = 9.0
	lab2_light.shadow_enabled = false
	lab2_light.position = Vector3(cx, 2.6, zm)
	s2.add_child(lab2_light)
	await _lab2_infest(s2, xw, zm, cx)

# --- Laboratorio 2: infestato e sigillato. Ragni in continuo movimento su vetro, pareti, soffitto, pavimento e isola, ragnatele, bozzoli, uova, crepe sul vetro
var lab2_mm: MultiMesh
var lab2_mmi: MultiMeshInstance3D
var lab2_dead := {}      # Ragnetti uccisi dal gas insetticida
var lab2_sp: Array = []         # [pos, normale, dir avanti, bersaglio, velocita, pausa, superficie, scala, fase]
var lab2_dom: Array = []        # superfici: [origine, normale, asse u, asse v, estensione u (min,max), estensione v (min,max)]

static var _web_tex_c: ImageTexture
static func _web_tex() -> ImageTexture:
	if _web_tex_c != null:
		return _web_tex_c
	var n := 128
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var c := Vector2(0, n - 1)        # angolo in basso a sinistra: la tela parte dall'angolo
	for k in 9:
		var a := float(k) / 8.0 * PI / 2.0
		for t in range(0, n * 14 / 10):
			var q := c + Vector2(cos(a), -sin(a)) * float(t)
			if q.x >= 0 and q.x < n and q.y >= 0 and q.y < n:
				img.set_pixel(int(q.x), int(q.y), Color(0.9, 0.9, 0.88, 0.55))
	for ring in range(1, 8):
		var rr := float(ring) * 15.0
		var a2 := 0.0
		while a2 < PI / 2.0:
			var q2 := c + Vector2(cos(a2), -sin(a2)) * (rr + 3.0 * sin(a2 * 9.0))
			if q2.x >= 0 and q2.x < n and q2.y >= 0 and q2.y < n:
				img.set_pixel(int(q2.x), int(q2.y), Color(0.9, 0.9, 0.88, 0.4))
			a2 += 0.012
	_web_tex_c = ImageTexture.create_from_image(img)
	return _web_tex_c

static var _lab2crack_tex_c: ImageTexture
static func _lab2crack_tex() -> ImageTexture:
	if _lab2crack_tex_c != null:
		return _lab2crack_tex_c
	var n := 128
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 304
	var c := Vector2(60, 64)
	for k in 11:
		var a := rng.randf() * TAU
		var q := c
		for st in 40:
			a += rng.randf_range(-0.35, 0.35)
			q += Vector2(cos(a), sin(a)) * 2.2
			if q.x < 0 or q.x >= n or q.y < 0 or q.y >= n:
				break
			img.set_pixel(int(q.x), int(q.y), Color(0.95, 0.97, 1.0, 0.85))
			if st % 11 == 5:
				var b := a + rng.randf_range(-1.2, 1.2)
				var q3 := q
				for s3 in 9:
					q3 += Vector2(cos(b), sin(b)) * 2.0
					if q3.x >= 0 and q3.x < n and q3.y >= 0 and q3.y < n:
						img.set_pixel(int(q3.x), int(q3.y), Color(0.95, 0.97, 1.0, 0.6))
	_lab2crack_tex_c = ImageTexture.create_from_image(img)
	return _lab2crack_tex_c

func _lab2_quad(parent: Node3D, tex: Texture2D, pos: Vector3, size: Vector2, yaw: float, rolled := 0.0, col := Color(1, 1, 1, 1)) -> void:
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = size
	q.mesh = qm
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.albedo_color = col
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.6
	q.material_override = m
	q.position = pos
	q.rotation = Vector3(0, yaw, rolled)
	parent.add_child(q)

func _lab2_infest(s2: Node3D, xw: float, zm: float, cx: float) -> void:
	var x0 := xw + 0.12
	var x1 := cx + 3.5 - 0.1
	# crepe, graffi e sangue sul lato interno del vetro, ragnatele negli angoli
	for k in 4:
		_lab2_quad(s2, _lab2crack_tex(), Vector3(xw + 0.045, 1.75 + 0.1 * float(k % 2), zm + 2.2 - float(k) * 1.45), Vector2(0.9, 0.9), PI / 2.0)
	_stain_quad(s2, Vector3(xw + 0.05, 1.5, zm + 0.5), Vector2(0.5, 1.2), PI / 2.0, 0)
	preload("res://scripts/render/blood_fx.gd").reg(s2.get_child(s2.get_child_count() - 1))
	_stain_quad(s2, Vector3(xw + 0.05, 1.6, zm - 2.2), Vector2(0.4, 1.0), PI / 2.0, 0)
	preload("res://scripts/render/blood_fx.gd").reg(s2.get_child(s2.get_child_count() - 1))
	for wp in [[zm + 2.9, 2.5, 0.0], [zm - 2.9, 2.5, -PI / 2.0], [zm + 1.3, 2.55, 0.0], [zm - 1.3, 2.55, -PI / 2.0]]:
		_lab2_quad(s2, _web_tex(), Vector3(xw + 0.04, float(wp[1]) - 0.3, float(wp[0]) + (-0.3 if float(wp[2]) == 0.0 else 0.3)), Vector2(0.9, 0.9), PI / 2.0, float(wp[2]))
	for wp in [[x1 - 0.05, zm - 4.4, 0.0], [x1 - 0.05, zm + 4.4, 0.0], [x0 + 0.1, zm - 4.4, 0.0]]:
		_lab2_quad(s2, _web_tex(), Vector3(float(wp[0]), 2.6, float(wp[1]) + (0.04 if float(wp[1]) < zm else -0.04)), Vector2(1.0, 1.0), 0.0 if float(wp[1]) < zm else PI)
	# bozzoli e uova: sfere allungate bianche sul pavimento e sulle pareti, ammassi di sacche
	var ew := StandardMaterial3D.new()
	ew.albedo_color = Color(0.82, 0.8, 0.7)
	ew.roughness = 0.5
	var rr := RandomNumberGenerator.new()
	rr.seed = 3041
	var pod_hq: bool = AutoQuality.rich()
	var pod_scn := load("res://assets/models/props/nest_cocoon.glb") as PackedScene      # Stessa famiglia scura dei bozzoli del nido
	await _yield("_lab2_infest:5757")
	for k in 7:
		var cc := Node3D.new()
		if pod_scn != null:
			var pod_i := pod_scn.instantiate() as Node3D
			pod_i.scale = Vector3.ONE * 0.6
			NestEgg._fix_mats(pod_i)
			cc.add_child(pod_i)
		var onwall := k % 2 == 0
		cc.position = Vector3(x1 - 0.5, 0.0, zm - 3.0 + rr.randf() * 6.0) if onwall else Vector3(x0 + 0.6 + rr.randf() * 2.0, 0.0, zm - 4.0 + rr.randf() * 8.0)
		cc.rotation = Vector3(0, rr.randf() * TAU, 0)
		if onwall:
			cc.rotation = Vector3(0, 0, -0.25)      # appoggiato alla parete
		s2.add_child(cc)
	var eggs := PB.new()
	for k in 22:
		var ex := x1 - 0.15 - rr.randf() * 0.5
		var ez := zm + 3.6 + rr.randf() * 0.7
		eggs.rbox(Vector3(ex, 0.07 + rr.randf() * 0.18, ez), Vector3(0.1, 0.1, 0.1), 0.04, "paper", Vector3(rr.randf(), rr.randf() * TAU, 0))
	# terrari rotti rovesciati sul bancone
	eggs.box(Vector3(cx + 0.1, 1.0, zm + 1.2), Vector3(0.5, 0.004, 0.45), "glass", Vector3(0.0, 0.3, 0.25))
	eggs.box(Vector3(cx - 0.1, 1.1, zm + 1.0), Vector3(0.004, 0.26, 0.4), "glass", Vector3(0.0, 0.3, 0.6))
	eggs.box(Vector3(cx + 0.3, 0.98, zm - 0.6), Vector3(0.4, 0.004, 0.36), "glass", Vector3(0.1, 1.0, 0.0))
	s2.add_child(eggs.build("UovaLab2"))
	# luci fioche rossa e verde
	for lc in [[Color(1.0, 0.15, 0.1), Vector3(x1 - 0.8, 2.5, zm + 3.4), 0.7], [Color(0.3, 1.0, 0.4), Vector3(x0 + 1.0, 2.5, zm - 3.4), 0.45]]:
		var cl := OmniLight3D.new()
		cl.light_color = lc[0]
		cl.light_energy = float(lc[2])
		cl.omni_range = 5.0
		cl.shadow_enabled = false
		cl.position = lc[1]
		s2.add_child(cl)
	# ragni: un solo MultiMesh (un draw call). Taglie da piccolo a gatto
	await _yield("_lab2_infest:5785")
	var tn := _tiny_spider()
	var mi: MeshInstance3D = tn.find_children("*", "MeshInstance3D", true, false)[0]
	lab2_mm = MultiMesh.new()
	lab2_mm.transform_format = MultiMesh.TRANSFORM_3D
	lab2_mm.mesh = mi.mesh
	var n_sp := 30
	lab2_mm.instance_count = n_sp
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "RagniLab2"
	mmi.multimesh = lab2_mm
	mmi.material_override = mi.material_override if mi.material_override != null else null
	mmi.custom_aabb = AABB(Vector3(x0 - 1.0, -0.5, zm - 5.0), Vector3(9.0, 4.0, 10.0))
	s2.add_child(mmi)
	lab2_mmi = mmi
	lab2_dead.clear()
	# superfici: [origine, normale, u, v, (umin,umax), (vmin,vmax)]
	lab2_dom = [
		[Vector3(xw + 0.035, 0, zm), Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0), Vector2(zm - 2.8, zm + 2.8), Vector2(1.0, 2.55)],       # vetro, lato interno
		[Vector3(0, 0.1, 0), Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(1, 0, 0), Vector2(zm - 4.2, zm + 4.2), Vector2(x0 + 0.2, cx - 0.9)],  # pavimento libero
		[Vector3(0, 2.94, 0), Vector3(0, -1, 0), Vector3(0, 0, 1), Vector3(1, 0, 0), Vector2(zm - 4.2, zm + 4.2), Vector2(x0 + 0.2, x1 - 0.3)],   # soffitto
		[Vector3(0, 0, zm - 4.45), Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0), Vector2(x0 + 0.3, x1 - 0.3), Vector2(0.3, 2.7)],       # parete nord
		[Vector3(0, 0, zm + 4.45), Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, 1, 0), Vector2(x0 + 0.3, x1 - 0.3), Vector2(0.3, 2.7)],      # parete sud
		[Vector3(x1 - 0.02, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0), Vector2(zm - 4.2, zm + 4.2), Vector2(0.3, 2.7)],     # parete est
		[Vector3(0, 0.96, 0), Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(1, 0, 0), Vector2(zm - 1.6, zm + 1.6), Vector2(cx - 0.6, cx + 0.6)]]  # piano dell'isola
	await _yield("_lab2_infest:5807")
	for i in n_sp:
		var si := 0 if i < 8 else 1 + (i - 8) % 6      # 8 sul vetro (erano 14: troppi per lo spazio, si fondevano)
		var sc := 3.6 + rr.randf() * 3.2
		var pos := _lab2_pt(si, rr.randf(), rr.randf())
		for tryk in 12:      # posizione iniziale distanziata dagli altri
			var okp := true
			for q in lab2_sp:
				if int((q as Array)[6]) == si and ((q as Array)[0] as Vector3).distance_to(pos) < 0.85:
					okp = false
					break
			if okp:
				break
			pos = _lab2_pt(si, rr.randf(), rr.randf())
		lab2_sp.append([pos, (lab2_dom[si][1] as Vector3), Vector3.ZERO, pos, 0.15 + rr.randf() * 0.35, rr.randf() * 0.5, si, sc, rr.randf() * TAU])
		(lab2_sp[i] as Array)[2] = ((lab2_dom[si][2] as Vector3) * (1.0 if rr.randf() < 0.5 else -1.0))

func _lab2_pt(si: int, a: float, b: float) -> Vector3:
	var d: Array = lab2_dom[si]
	var u: float = lerpf((d[4] as Vector2).x, (d[4] as Vector2).y, a)
	var v: float = lerpf((d[5] as Vector2).x, (d[5] as Vector2).y, b)
	var o: Vector3 = d[0]
	var uu: Vector3 = d[2]
	var vv: Vector3 = d[3]
	# u e v sono coordinate assolute lungo gli assi indicati (z, x o y)
	var res := o
	if uu.z != 0.0:
		res.z = u
	elif uu.x != 0.0:
		res.x = u
	if vv.y != 0.0:
		res.y = v
	elif vv.x != 0.0:
		res.x = v
	return res

func _lab2_spiders_step(pl: Node3D, delta: float) -> void:
	if lab2_mm == null or lab2_sp.is_empty():
		return
	var cam_d := pl.global_position.distance_to(lab2_arc_light.global_position)
	if cam_d > 30.0:
		return
	var plz: Vector3 = lab2_arc_light.get_parent().to_local(pl.global_position)
	var near_glass := cam_d < 7.0
	for i in lab2_sp.size():
		if lab2_dead.has(i):
			continue
		var e: Array = lab2_sp[i]
		var pos: Vector3 = e[0]
		var tgt: Vector3 = e[3]
		var nrm: Vector3 = e[1]
		var pause: float = e[5]
		var fwd: Vector3 = e[2]
		var wob: float = e[8]
		if pause > 0.0:
			e[5] = pause - delta
		else:
			var dv := tgt - pos
			var dl := dv.length()
			var spd: float = float(e[4]) * (2.2 if (near_glass and int(e[6]) == 0) else 1.0)
			if dl < 0.05:
				var si: int = int(e[6])
				var a := randf()
				var b := randf()
				var np := _lab2_pt(si, a, b)
				if si == 0 and near_glass:        # si ammassano contro il vetro davanti al giocatore
					var d0: Array = lab2_dom[0]
					var zz := clampf(plz.z + randf_range(-0.9, 0.9), lab2_zm - 2.8, lab2_zm + 2.8)
					np.z = zz
				# passi corti e scatti: tragitti da 0,3 a 1,2 m
				var step := np - pos
				if step.length() > 1.2:
					np = pos + step.normalized() * randf_range(0.3, 1.2)
					np = _lab2_clamp(si, np)
				for tryk in 10:      # distanza minima tra i ragni: niente sovrapposizioni ne' "fusioni" sul vetro
					if _lab2_free(i, si, np):
						break
					np = _lab2_clamp(si, pos + (np - pos).rotated(nrm, randf_range(0.8, 2.4)) * randf_range(0.5, 1.0))
				e[3] = np
				e[5] = randf_range(0.02, 0.5) if randf() < 0.6 else 0.0
				e[4] = randf_range(0.12, 0.55)
			else:
				var dir := dv / dl
				pos += dir * minf(spd * delta, dl)
				e[0] = pos
				fwd = fwd.lerp(dir, clampf(delta * 8.0, 0.0, 1.0)).normalized()
				e[2] = fwd
		wob += delta * 18.0
		e[8] = wob
		var z_ax := -fwd
		var x_ax := nrm.cross(z_ax).normalized()
		var bs := Basis(x_ax, nrm, z_ax).scaled(Vector3.ONE * float(e[7]))
		bs = bs * Basis(Vector3.UP, sin(wob) * 0.05)
		lab2_mm.set_instance_transform(i, Transform3D(bs, pos + nrm * 0.004 * float(e[7])))

## Il gas insetticida uccide i ragnetti liberi del laboratorio 2 entro r dal punto c (mondo); torna quanti
func gas_lab2(c: Vector3, r: float) -> int:
	if lab2_mm == null or lab2_mmi == null or not is_instance_valid(lab2_mmi):
		return 0
	var n := 0
	for i in lab2_sp.size():
		var at: Vector3 = lab2_mmi.to_global((lab2_sp[i] as Array)[0])
		if lab2_dead.has(i) or at.distance_to(c) > r:
			continue
		lab2_dead[i] = true
		lab2_mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), (lab2_sp[i] as Array)[0]))
		ClimbSpider.splat(lab2_mmi.get_parent(), (lab2_sp[i] as Array)[0], (lab2_sp[i] as Array)[1], 0.2)
		n += 1
	return n

## vero se nessun altro ragno dello stesso piano sta (o sta andando) entro 0,85 m dal punto p
func _lab2_free(i: int, si: int, p: Vector3) -> bool:
	for j in lab2_sp.size():
		if j == i:
			continue
		var o: Array = lab2_sp[j]
		if int(o[6]) != si:
			continue
		if (o[0] as Vector3).distance_to(p) < 0.85 or (o[3] as Vector3).distance_to(p) < 0.85:
			return false
	return true

func _lab2_clamp(si: int, p: Vector3) -> Vector3:
	var d: Array = lab2_dom[si]
	var uu: Vector3 = d[2]
	var vv: Vector3 = d[3]
	var res := p
	if uu.z != 0.0:
		res.z = clampf(p.z, (d[4] as Vector2).x, (d[4] as Vector2).y)
	elif uu.x != 0.0:
		res.x = clampf(p.x, (d[4] as Vector2).x, (d[4] as Vector2).y)
	if vv.y != 0.0:
		res.y = clampf(p.y, (d[5] as Vector2).x, (d[5] as Vector2).y)
	elif vv.x != 0.0:
		res.x = clampf(p.x, (d[5] as Vector2).x, (d[5] as Vector2).y)
	return res

func _lab2_step(pl: Node3D, delta: float) -> void:
	if lab2_arc_light == null or not is_instance_valid(lab2_arc_light):
		return
	var dd := lab2_arc_light.global_position.distance_to(pl.global_position)
	if dd < 8.0 and GameState.map_marks != null and not GameState.mapped.has(13):
		GameState.mapped[13] = true
		GameState.map_ver += 1
	_lab2_spiders_step(pl, delta)
	lab2_arc_t -= delta
	if lab2_arc_t <= 0.0:
		lab2_arc_t = randf_range(0.25, 2.2) if randf() < 0.7 else randf_range(2.5, 4.5)
		lab2_arc_on = randf_range(0.05, 0.14)
		lab2_sparks.restart()
		lab2_sparks.emitting = true
		if dd < 14.0:
			lab2_snd.pitch_scale = randf_range(1.4, 2.4)
			lab2_snd.play()
	if lab2_force:
		lab2_arc_on = 1.0
		lab2_arc_t = 0.12
	lab2_arc_on -= delta
	lab2_arc_light.light_energy = (2.5 + randf() * 2.0) if lab2_arc_on > 0.0 else (0.12 if randf() < 0.3 else 0.0)
	if lab2_red != null:
		lab2_red.light_energy = 6.0 if fmod(Time.get_ticks_msec() / 1000.0, 1.2) < 0.35 else 0.0

# ---------------------------------------------------------------- stanza bagni (accanto al guardaroba) con specchio che riflette l'eroe
var mirrors: Array = []         # {vp, cam, node, w, h}
var bath_drips: Array = []

## tessera di piastrelle consumate: fughe scure, tessere crepate e macchiate, muffa e ruggine in basso
static var _tile_cache: ImageTexture
static func _tile_tex() -> ImageTexture:
	if _tile_cache != null:
		return _tile_cache
	var n := 256
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1982
	var fn := FastNoiseLite.new()
	fn.seed = 5
	fn.frequency = 0.05
	var t := n / 4
	for y in n:
		for x in n:
			var tx := x / t
			var ty := y / t
			var base := Color(0.62, 0.7, 0.66).lerp(Color(0.5, 0.58, 0.55), float((tx * 3 + ty * 5) % 4) * 0.18)
			var lx := x % t
			var ly := y % t
			if lx < 2 or ly < 2:
				base = Color(0.16, 0.17, 0.16)
			else:
				base = base.darkened(0.12 * float(lx + ly) / float(2 * t) * 0.0 + 0.1 * fn.get_noise_2d(x, y) * 3.0)
				if (tx + ty * 4) % 7 == 3 and absf(float(lx) - float(ly) * 0.8 - 6.0) < 1.2:
					base = Color(0.1, 0.1, 0.1)      # crepa in diagonale
			var grime := clampf((fn.get_noise_2d(x * 2.0, y * 0.6 + 40.0) + 0.1) * 1.6, 0.0, 1.0) * clampf(float(y) / float(n) * 1.6 - 0.2, 0.0, 1.0)
			base = base.lerp(Color(0.16, 0.22, 0.1), grime * 0.5)       # muffa verdastra
			img.set_pixel(x, y, base)
	img.generate_mipmaps()
	_tile_cache = ImageTexture.create_from_image(img)
	return _tile_cache

func _tile_quad(parent: Node3D, pos: Vector3, size: Vector2, yaw: float) -> void:
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = size
	q.mesh = qm
	var mt := StandardMaterial3D.new()
	mt.albedo_texture = _tile_tex()
	mt.uv1_scale = Vector3(size.x / 1.0, size.y / 1.0, 1.0)
	mt.roughness = 0.35
	mt.metallic_specular = 0.6
	q.material_override = mt
	q.position = pos
	q.rotation.y = yaw
	parent.add_child(q)

func _bathroom(s2: Node3D, wall_m: Material, floor_m: Material, w2: float) -> void:
	var xe := -w2 / 2 - 0.2 - 3.8 - 0.2         # faccia interna est (lato guardaroba)
	var xw := xe - 5.4
	var zn := -9.4
	var zs := -5.0
	var bt := Node3D.new()
	bt.name = "Bagni"
	await _yield("_bathroom+:6075")
	s2.add_child(bt)
	room_pts["bagni"] = [bt, Vector3((xe + xw) / 2.0, 0.15, -7.2)]
	var wm := MB.new(61)
	wm.box(Transform3D(Basis.IDENTITY, Vector3((xe + xw) / 2.0, 3.1, (zn + zs) / 2.0)), Vector3(xe - xw + 0.4, 0.2, zs - zn + 0.4))
	wm.box(Transform3D(Basis.IDENTITY, Vector3(xw - 0.1, 1.5, (zn + zs) / 2.0)), Vector3(0.2, 3.0, zs - zn + 0.4))
	wm.box(Transform3D(Basis.IDENTITY, Vector3((xe + xw) / 2.0, 1.5, zn - 0.1)), Vector3(xe - xw + 0.4, 3.0, 0.2))
	wm.box(Transform3D(Basis.IDENTITY, Vector3((xe + xw) / 2.0, 1.5, zs + 0.1)), Vector3(xe - xw + 0.4, 3.0, 0.2))
	await _yield("_bathroom+:6082")
	bt.add_child(MB.instance(wm.commit(wall_m), "MuriBagni"))
	var fl := MeshInstance3D.new()
	fl.mesh = Shell.floor_slab(Vector3(xe - xw + 0.2, 0.1, zs - zn + 0.2), floor_m, 4.0)
	await _yield("_bathroom:6023")
	fl.position = Vector3((xe + xw) / 2.0, -0.05, (zn + zs) / 2.0)
	bt.add_child(fl)
	_lab_solid(bt, Vector3((xe + xw) / 2.0, -0.15, (zn + zs) / 2.0), Vector3(xe - xw + 0.6, 0.3, zs - zn + 0.6))
	_lab_solid(bt, Vector3((xe + xw) / 2.0, 3.2, (zn + zs) / 2.0), Vector3(xe - xw + 0.6, 0.4, zs - zn + 0.6))
	_lab_solid(bt, Vector3(xw - 0.1, 1.5, (zn + zs) / 2.0), Vector3(0.2, 3.0, zs - zn + 0.6))
	_lab_solid(bt, Vector3((xe + xw) / 2.0, 1.5, zn - 0.1), Vector3(xe - xw + 0.6, 3.0, 0.2))
	await _yield("_bathroom+:6095")
	_lab_solid(bt, Vector3((xe + xw) / 2.0, 1.5, zs + 0.1), Vector3(xe - xw + 0.6, 3.0, 0.2))
	# piastrelle: fasce alte 1,9 m sulle quattro pareti (la parete est ha il varco)
	_tile_quad(bt, Vector3((xe + xw) / 2.0, 0.95, zn + 0.005), Vector2(xe - xw, 1.9), 0.0)
	_tile_quad(bt, Vector3((xe + xw) / 2.0, 0.95, zs - 0.005), Vector2(xe - xw, 1.9), PI)
	_tile_quad(bt, Vector3(xw + 0.005, 0.95, (zn + zs) / 2.0), Vector2(zs - zn, 1.9), -PI / 2.0)
	_tile_quad(bt, Vector3(xe - 0.005, 0.95, (zn + -7.8) / 2.0), Vector2(-7.8 - zn, 1.9), PI / 2.0)
	_tile_quad(bt, Vector3(xe - 0.005, 0.95, (-6.6 + zs) / 2.0), Vector2(zs + 6.6, 1.9), PI / 2.0)
	await _yield("_bathroom+:6102")
	var pb := PB.new()
	pb.box(Vector3((xe + xw) / 2.0, 1.92, zn + 0.02), Vector3(xe - xw, 0.04, 0.04), "dark")         # cornice superiore delle piastrelle
	pb.box(Vector3((xe + xw) / 2.0, 1.92, zs - 0.02), Vector3(xe - xw, 0.04, 0.04), "dark")
	# lavandini in fila sulla parete nord
	for k in 4:
		var sx := xe - 1.2 - float(k) * 1.0
		_prop(bt, "bath_sink", Vector3(sx, 0.0, zn), 0.0)      # lavabo a colonna: modello proprio (tools/blender/bath_fixtures.py)
		_lab_solid(bt, Vector3(sx, 0.85, zn + 0.28), Vector3(0.6, 0.3, 0.46))
		if k % 2 == 0:
			pb.rbox(Vector3(sx + 0.5, 1.2, zn + 0.1), Vector3(0.12, 0.2, 0.1), 0.02, "grey")        # dispenser di sapone
			pb.box(Vector3(sx + 0.5, 1.1, zn + 0.1), Vector3(0.04, 0.04, 0.03), "dark")
	await _yield("_bathroom:6047")
	pb.rbox(Vector3(xe - 4.9, 1.2, zn + 0.1), Vector3(0.28, 0.4, 0.12), 0.02, "steel")                # distributore di asciugamani di carta
	# cabine WC lungo la parete sud con divisori, porte (una aperta), vasi e portarotoli
	var px: Array = [xe - 0.9, xe - 2.2, xe - 3.5, xe - 4.8]
	for k in 4:
		_prop(bt, "stall_divider", Vector3(float(px[k]), 0.0, zs - 0.8), 0.0)      # divisorio con telaio e piedini (tools/blender/stall_divider.py)
		_lab_solid(bt, Vector3(float(px[k]), 1.1, zs - 0.8), Vector3(0.08, 2.1, 1.6))
	await _yield("_bathroom+:6120")
	for k in 3:
		var cx: float = (float(px[k]) + float(px[k + 1])) / 2.0
		_prop(bt, "bath_wc", Vector3(cx, 0.0, zs), PI)      # vaso con cassetta alta, scarico e portarotoli: modello proprio
		_lab_solid(bt, Vector3(cx, 0.4, zs - 0.3), Vector3(0.5, 0.8, 0.7))
		var dz := zs - 1.6
		if k == 1:
			_prop(bt, "stall_door", Vector3(float(px[k]) + 0.06, 0.0, dz + 0.3), PI / 2.0)     # porta spalancata contro il divisorio (tools/blender/stall_door.py)
		else:
			_prop(bt, "stall_door", Vector3(cx, 0.0, dz), 0.0 if k == 0 else -0.25)      # porta con cerniere, feritoie e chiavistello
	# orinatoi sulla parete est, a nord del varco
	await _yield("_bathroom+:6130")
	for k in 2:
		var uz := zn + 0.6 + float(k) * 0.6
		_prop(bt, "bath_urinal", Vector3(xe, 0.0, uz), -PI / 2.0)
	_lab_solid(bt, Vector3(xe - 0.2, 0.7, zn + 0.9), Vector3(0.34, 1.4, 1.3))
	# docce a vista sulla parete ovest: piatto, tubo e soffione, rubinetti, griglia di scarico, divisorio basso
	await _yield("_bathroom:6068")
	for k in 2:
		var dzc := zn + 0.9 + float(k) * 1.15
		_prop(bt, "bath_shower", Vector3(xw, 0.0, dzc), PI / 2.0)      # doccia a vista: modello proprio (bath_fixtures.py)
		if k == 0:
			pb.box(Vector3(xw + 0.8, 0.9, dzc + 0.58), Vector3(1.0, 1.8, 0.03), "grey")           # divisorio
		_lab_solid(bt, Vector3(xw + 0.5, 0.06, dzc), Vector3(0.9, 0.12, 0.95))
	# tubature e valvole a vista lungo la parete nord e agli angoli, cestini, scarichi a pavimento
	await _yield("_bathroom+:6143")
	pb.cyl(Vector3((xe + xw) / 2.0, 2.45, zn + 0.1), 0.04, xe - xw - 0.4, "steel", Vector3(0, 0, PI / 2.0), 10)
	pb.cyl(Vector3((xe + xw) / 2.0, 2.2, zn + 0.1), 0.03, xe - xw - 0.4, "rust", Vector3(0, 0, PI / 2.0), 10)
	for vx in [xe - 1.5, xe - 3.0, xe - 4.5]:
		pb.cyl(Vector3(vx, 2.33, zn + 0.1), 0.025, 0.25, "steel", Vector3.ZERO, 8)
		pb.cyl(Vector3(vx, 2.47, zn + 0.1), 0.07, 0.03, "red", Vector3(PI / 2.0, 0, 0), 12)          # volantino della valvola
	pb.cyl(Vector3(xw + 0.15, 1.3, zs - 0.15), 0.04, 2.6, "steel", Vector3.ZERO, 10)
	pb.cyl(Vector3(xe - 1.5, 0.15, -6.0), 0.17, 0.3, "dark", Vector3.ZERO, 12)                          # cestino
	await _yield("_bathroom+:6150")
	pb.cyl(Vector3((xe + xw) / 2.0, 0.006, -7.2), 0.12, 0.012, "dark", Vector3.ZERO, 14)                # scarico a pavimento
	pb.cyl(Vector3((xe + xw) / 2.0, 0.008, -7.2), 0.09, 0.012, "steel", Vector3.ZERO, 14)
	# --- dettagli: scopini, cestini stracolmi, secchio con mocio, asciugamani appesi, sapone, rotoli e oggetti a terra
	for k in 3:
		var cx2: float = (float(px[k]) + float(px[k + 1])) / 2.0
		pb.cyl(Vector3(cx2 - 0.28, 0.16, zs - 0.12), 0.05, 0.3, "dark", Vector3.ZERO, 8)           # supporto dello scopino
		pb.cyl(Vector3(cx2 - 0.28, 0.2, zs - 0.12), 0.012, 0.42, "wood", Vector3(0.08, 0, 0), 6)
	await _yield("_bathroom:6089")
	pb.cyl(Vector3(xe - 0.7, 0.2, zn + 3.3), 0.19, 0.4, "yellow", Vector3.ZERO, 14)                    # secchio
	pb.cyl(Vector3(xe - 0.7, 0.41, zn + 3.3), 0.2, 0.02, "dark", Vector3.ZERO, 14)
	pb.cyl(Vector3(xe - 0.5, 0.62, zn + 3.38), 0.014, 1.25, "wood", Vector3(0.28, 0, 0.25), 6)           # manico del mocio
	pb.cyl(Vector3(xe - 0.78, 0.14, zn + 3.28), 0.12, 0.18, "paper", Vector3.ZERO, 8)                 # testa del mocio
	pb.rcyl(Vector3(xe - 3.6, 0.17, zn + 0.15), 0.17, 0.34, "dark", 1, 0.01, 12)                       # cestini di metallo
	pb.rbox(Vector3(xe - 3.6, 0.38, zn + 0.15), Vector3(0.3, 0.08, 0.26), 0.03, "paper", Vector3(0.2, 0.4, 0.1))       # carta che trabocca
	await _yield("_bathroom+:6164")
	for k in 5:
		pb.rbox(Vector3(xe - 3.1 + float(k) * 0.26, 0.015, zn + 1.5 + float((k * 3) % 4) * 0.5), Vector3(0.14, 0.03, 0.14), 0.01, "paper", Vector3(0, float(k) * 1.3, 0))   # carta e stracci a terra
	pb.cyl(Vector3(xe - 2.0, 0.045, zn + 2.2), 0.05, 0.09, "paper", Vector3(PI / 2.0, 0.6, 0), 10)     # rotolo caduto
	pb.rbox(Vector3(xe - 1.0, 0.03, zn + 1.7), Vector3(0.12, 0.05, 0.28), 0.02, "khaki", Vector3(0, 0.7, 0))  # scarpa
	pb.cyl(Vector3(xe - 4.4, 0.1, zn + 1.9), 0.035, 0.2, "green", Vector3(PI / 2.0, 0.4, 0), 8)       # bottiglia
	for k in 3:       # ganci con asciugamani accanto alle docce e panca
		pb.box(Vector3(xw + 0.04, 1.75, zn + 2.9 + float(k) * 0.35), Vector3(0.04, 0.02, 0.02), "steel")
		pb.box(Vector3(xw + 0.05, 1.45, zn + 2.9 + float(k) * 0.35), Vector3(0.03, 0.55, 0.28), ["white", "khaki", "olive"][k], Vector3(0, 0, 0.03))
	await _yield("_bathroom+:6172")
	pb.box(Vector3(xw + 0.35, 0.22, zs - 1.6), Vector3(0.4, 0.05, 1.5), "wood")                           # panca
	pb.box(Vector3(xw + 0.35, 0.1, zs - 1.1), Vector3(0.35, 0.2, 0.05), "steel")
	pb.box(Vector3(xw + 0.35, 0.1, zs - 2.1), Vector3(0.35, 0.2, 0.05), "steel")
	pb.box(Vector3(xw + 0.35, 0.27, zs - 1.4), Vector3(0.3, 0.05, 0.4), "white", Vector3(0, 0.3, 0))      # asciugamano sulla panca
	for k in 4:       # saponette e bicchieri sui lavandini, mensola sotto lo specchio
		var shx := xe - 1.2 - float(k) * 1.0
		pb.box(Vector3(shx - 0.32, 0.99, zn + 0.28), Vector3(0.06, 0.025, 0.04), "paper" if k % 2 == 0 else "olive")
		if k % 2 == 1:
			pb.cyl(Vector3(shx + 0.33, 1.02, zn + 0.16), 0.03, 0.09, "glass", Vector3.ZERO, 8)
	await _yield("_bathroom:6112")
	pb.box(Vector3(xe - 2.7, 1.2, zn + 0.1), Vector3(3.9, 0.025, 0.14), "steel")                           # mensola
	for k in 5:
		pb.cyl(Vector3(xe - 1.4 - float(k) * 0.55, 1.255, zn + 0.1), 0.025, 0.08, ["white", "red", "blue", "white", "olive"][k], Vector3.ZERO, 8)
	pb.box(Vector3(xe - 2.7, 1.755, zn + 0.045), Vector3(0.02, 0.98, 0.04), "steel")                      # montante centrale: due specchi con cornice
	# colature di ruggine e perdite d'acqua sulle piastrelle (texture a strisce con trasparenza)
	var rs := RandomNumberGenerator.new()
	await _yield("_bathroom+:6188")
	rs.seed = 1993
	for k in 7:
		var sxp := xe - 0.9 - float(k) * 0.72
		_stain_quad(bt, Vector3(sxp, 1.2, zn + 0.012), Vector2(0.28, 1.1), 0.0, k % 2)
	for k in 4:
		_stain_quad(bt, Vector3(xw + 0.012, 1.2, zn + 0.9 + float(k) * 1.0), Vector2(0.3, 1.2), -PI / 2.0 * -1.0, 1)
	for k in 4:
		_stain_quad(bt, Vector3(float(px[k]) + 0.0, 1.5, zs - 0.012), Vector2(0.4, 1.0), PI, k % 2)
	# graffiti e avvisi scritti a mano / pennarello
	await _yield("_bathroom+:6197")
	_label(bt, "COLD AGAIN", Vector3(xw + 0.02, 1.35, zn + 3.6), PI / 2.0, 0.05, Color(0.1, 0.12, 0.35, 0.75), true, 0.8)
	_label(bt, "FIX THE DRAIN!", Vector3(xe - 3.4, 0.75, zn + 0.012), 0.0, 0.05, Color(0.5, 0.08, 0.06, 0.8), true, 0.9)
	_label(bt, "SHIFT B WAS HERE", Vector3(float(px[1]) + 0.01, 1.3, zs - 1.2), PI / 2.0, 0.04, Color(0.1, 0.1, 0.1, 0.7), true, 0.7)
	_label(bt, "OUT OF ORDER", Vector3(float(px[2]) + 0.45, 1.3, zs - 1.62), 0.0, 0.05, Color(0.8, 0.1, 0.08, 0.9), false, 0.6)
	_label(bt, "PLEASE FLUSH", Vector3((float(px[0]) + float(px[1])) / 2.0, 1.55, zs - 0.03), PI, 0.04, Color(0.12, 0.12, 0.1, 0.9), false, 0.5)
	await _yield("_bathroom:6132")
	bt.add_child(pb.build("ArredoBagni"))
	# pozzanghere di acqua sporca (lucide) sotto i lavandini e davanti alle docce
	for pz in [[xe - 2.4, zn + 0.9, 0.7], [xw + 1.2, -7.7, 0.6], [(xe + xw) / 2.0, -7.2, 0.9], [xe - 4.0, zn + 0.8, 0.45]]:
		var pq := MeshInstance3D.new()
		var pqm := QuadMesh.new()
		pqm.size = Vector2(float(pz[2]) * 1.6, float(pz[2]))
		pq.mesh = pqm
		var pmt := StandardMaterial3D.new()
		pmt.albedo_color = Color(0.04, 0.06, 0.06, 0.82)
		pmt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pmt.roughness = 0.03
		pmt.metallic_specular = 1.0
		pq.material_override = pmt
		pq.rotation.x = -PI / 2.0
		pq.position = Vector3(float(pz[0]), 0.006, float(pz[1]))
		bt.add_child(pq)
	# gocce animate: rubinetto del secondo lavandino e soffione della doccia
	await _yield("_bathroom+:6220")
	for dp in [[Vector3(xe - 2.2, 1.0, zn + 0.22), 0.0], [Vector3(xw + 0.34, 2.25, zn + 0.9 + 0.0), 0.6]]:
		var dr := MeshInstance3D.new()
		var dsm := SphereMesh.new()
		dsm.radius = 0.012
		dsm.height = 0.04
		dr.mesh = dsm
		dr.material_override = Mats.plain(Color(0.6, 0.7, 0.75), 0.05)
		dr.position = dp[0]
		bt.add_child(dr)
		var y0: float = (dp[0] as Vector3).y
		var tw := bt.create_tween().set_loops()
		tw.tween_interval(float(dp[1]))
		tw.tween_callback(func(): dr.visible = true)
		tw.tween_property(dr, "position:y", 0.12 if y0 < 1.5 else 0.14, 0.45 if y0 < 1.5 else 0.7).from(y0)
		tw.tween_callback(func(): dr.visible = false)
		tw.tween_interval(0.9)
	# luci: due neon, uno sfarfallante, e cartelli grandi in inglese
	await _yield("_bathroom:6166")
	_flick_neon(bt, Vector3((xe + xw) / 2.0 + 1.0, 2.95, -7.6), 1.2, 1.7, 0.0)
	_flick_neon(bt, Vector3((xe + xw) / 2.0 - 1.0, 2.95, -6.2), 1.2, 3.9, 0.6)
	_flick_neon(bt, Vector3(xe - 2.7, 2.95, zn + 0.9), 1.2, 6.2, 0.3)
	_label(bt, "WASH YOUR HANDS", Vector3(xe - 2.7, 2.74, zn + 0.02), 0.0, 0.07, Color(0.95, 0.9, 0.2, 0.95), false, 2.6)
	_label(bt, "SHOWERS", Vector3(xw + 0.02, 2.65, (zn + zs) / 2.0 - 1.0), PI / 2.0, 0.08, Color(0.95, 0.9, 0.2, 0.95), false, 1.8)
	_label(bt, "WC", Vector3(xe - 2.7, 2.1, zs - 0.03), PI, 0.1, Color(0.95, 0.9, 0.2, 0.95), false, 1.0)
	await _yield("_bathroom+:6244")
	_label(bt, "REPORT LEAKS TO MAINTENANCE", Vector3(xw + 0.02, 2.2, zs - 1.6), PI / 2.0, 0.045, Color(0.8, 0.15, 0.1, 0.95), false, 1.4)
	var bl := OmniLight3D.new()
	bl.light_color = Color(0.8, 0.95, 0.9)
	bl.light_energy = 0.9
	bl.omni_range = 7.0
	bl.shadow_enabled = false
	bl.position = Vector3((xe + xw) / 2.0, 2.7, -7.2)
	await _yield("_bathroom+:6251")
	bt.add_child(bl)
	# specchio unico sopra i lavandini: riflette in tempo reale l'eroe (SubViewport + camera speculare, attivo solo da vicino)
	var mir_w := MirrorProp.make("mirror_wide")      # (pista H): specchio con cornice propria e vetro riflettente (nodo Mirror della pista F)
	mir_w.position = Vector3(xe - 2.7, 1.75, zn + 0.03)
	bt.add_child(mir_w)
	var mir_m := MirrorProp.make("mirror_med")      # secondo specchio vicino alle docce, sulla parete sud
	mir_m.position = Vector3((xe + xw) / 2.0 + 0.6, 1.6, zs - 0.03)
	await _yield("_bathroom:6186")
	mir_m.rotation.y = PI
	bt.add_child(mir_m)
	# segreto 3: scritta fluorescente sullo specchio, visibile solo con la torcia ultravioletta; il codice apre l'armadietto 7 del guardaroba
	var uvl := Label3D.new()
	uvl.text = "LOCKER 7\n6 1 9 2"
	uvl.font_size = 96
	await _yield("_bathroom+:6265")
	uvl.pixel_size = 0.0027
	uvl.modulate = Color(0.75, 0.55, 1.0)
	uvl.outline_size = 0
	uvl.shaded = false
	uvl.double_sided = false
	uvl.position = Vector3(xe - 2.7, 1.78, zn + 0.045)
	uvl.visible = false
	await _yield("_bathroom+:6272")
	uvl.add_to_group("uv_marks")
	bt.add_child(uvl)
	Secrets.register_spot("mirror", uvl)

## specchio piano: SubViewport con camera a frustum obliquo posta nella posizione riflessa dell'osservatore; si aggiorna solo se il giocatore e' vicino e davanti
func _make_mirror(parent: Node3D, pos: Vector3, w: float, h: float) -> void:
	var node := Node3D.new()
	node.name = "Specchio"
	node.position = pos
	parent.add_child(node)       # la faccia dello specchio guarda +z (verso la stanza)
	var vp := SubViewport.new()
	vp.size = Vector2i(512, int(512.0 * h / w))
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.transparent_bg = false
	node.add_child(vp)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_FRUSTUM
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.size = w
	cam.near = 0.5
	cam.far = 25.0
	vp.add_child(cam)
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(w, h)
	q.mesh = qm
	var mt := StandardMaterial3D.new()
	mt.albedo_texture = vp.get_texture()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.albedo_color = Color(0.82, 0.88, 0.86)          # specchio un po' sporco e scuro
	mt.uv1_scale = Vector3(-1.0, 1.0, 1.0)
	mt.uv1_offset = Vector3(1.0, 0.0, 0.0)
	q.material_override = mt
	q.position.z = 0.002
	node.add_child(q)
	# cornice, macchie e una crepa
	var fp := PB.new()
	fp.box(Vector3(0, h / 2.0 + 0.03, 0.01), Vector3(w + 0.12, 0.06, 0.04), "steel")
	fp.box(Vector3(0, -h / 2.0 - 0.03, 0.01), Vector3(w + 0.12, 0.06, 0.04), "steel")
	for sg in [-1.0, 1.0]:
		fp.box(Vector3(sg * (w / 2.0 + 0.03), 0, 0.01), Vector3(0.06, h + 0.12, 0.04), "steel")
	node.add_child(fp.build("CorniceSpecchio"))
	var dq := MeshInstance3D.new()
	var dqm := QuadMesh.new()
	dqm.size = Vector2(w, h)
	dq.mesh = dqm
	var dmt := StandardMaterial3D.new()
	dmt.albedo_texture = _crack_tex(21)
	dmt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dmt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dmt.albedo_color = Color(1, 1, 1, 0.8)
	dq.material_override = dmt
	dq.position.z = 0.004
	node.add_child(dq)
	mirrors.append({"vp": vp, "cam": cam, "node": node, "w": w, "h": h})

func _mirror_step(pl: Node3D) -> void:
	if mirrors.is_empty():
		return
	var pcam = pl.get("cam")
	var eye: Vector3 = (pcam as Camera3D).global_position if pcam != null else pl.global_position + Vector3(0, 1.6, 0)
	for m in mirrors:
		var node: Node3D = m["node"]
		var vp: SubViewport = m["vp"]
		var cam: Camera3D = m["cam"]
		var le := node.to_local(eye)
		var active: bool = le.z > 0.4 and le.z < 7.0 and absf(le.x) < float(m["w"]) * 0.9 and absf(le.y) < 3.0
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED
		if not active:
			continue
		# camera nella posizione riflessa (dietro il muro), rivolta verso la stanza; il frustum passa per il rettangolo dello specchio
		var vl := Vector3(le.x, le.y, -le.z)
		cam.global_transform = Transform3D(node.global_basis * Basis(Vector3.UP, PI), node.to_global(vl))
		cam.near = maxf(le.z, 0.1)
		cam.frustum_offset = Vector2(le.x, -le.y)

# ---------------------------------------------------------------- treno guidabile
var train: AnimatableBody3D
var train_x := 0.0
var train_v := 0.0
var train_engine := 0         # 0 spento .. 3 in marcia (tre passi: interruttore generale, pressione, fari)
var train_dir := 1            # +1 verso i laboratori (est), -1 verso la stazione di partenza
var train_thr := 0            # 0 fermo, 1 lento, 2 veloce
var train_braking := false
var train_arrived := false
var _traintest_t := 0.0
var _traintest_done := false
var train_lamp: SpotLight3D
var train_snd: AudioStreamPlayer3D

func _train_box(c: Vector3, sz: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = sz
	cs.shape = sh
	cs.position = c
	train.add_child(cs)

const CAB_OFF := Vector3(-5.6, 0.86, 0.0)      # cabina arretrata: spostamento di cruscotto e comandi dalle quote del primo treno

## motrice con cabina percorribile arretrata (porta sul lato banchina, banco rivolto a est sopra il cofano) e vagone a ovest, su un corpo animato: il giocatore a bordo viene trasportato
func _train_build(o: Node3D, lz: float) -> void:
	train = AnimatableBody3D.new()
	train.name = "Treno"
	train.sync_to_physics = true
	o.add_child(train)
	var wag_light := OmniLight3D.new()
	wag_light.position = Vector3(57.3, 1.9, lz)
	wag_light.omni_range = 5.5
	wag_light.light_energy = 0.9
	wag_light.light_color = Color(1.0, 0.92, 0.72)
	train.add_child(wag_light)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.55, 0.7, 0.75, 0.16)
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.roughness = 0.05
	for wx in range(0, 5):
		for sg in [-1.0, 1.0]:
			if wx == 2 and sg > 0.0:      # Li' c'e' la porta del vagone
				continue
			var gi := MeshInstance3D.new()
			var gb := BoxMesh.new()
			gb.size = Vector3(1.1, 0.7, 0.02)
			gi.mesh = gb
			gi.material_override = gm
			gi.position = Vector3(53.8 + wx * 1.8, 1.55, lz + sg * 1.25)
			train.add_child(gi)
	await _yield("_train_build:6323")
	var wsm := StandardMaterial3D.new()
	wsm.albedo_color = Color(0.8, 0.9, 1.0, 0.05)
	wsm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wsm.roughness = 0.05
	var wsi := MeshInstance3D.new()
	var wsb := BoxMesh.new()
	wsb.size = Vector3(0.02, 0.49, 2.24)
	wsi.mesh = wsb
	wsi.material_override = wsm
	wsi.position = Vector3(64.765, 2.495, lz)
	train.add_child(wsi)
	for cg in [[63.04, -1.235, 1.04], [64.06, -1.235, 1.08], [64.15, 1.235, 0.94]]:   # vetri della cabina nei vani (loco_tem.py)
		var cgi := MeshInstance3D.new()
		var cgb := BoxMesh.new()
		cgb.size = Vector3(float(cg[2]), 0.64, 0.02)
		cgi.mesh = cgb
		cgi.material_override = gm
		cgi.position = Vector3(float(cg[0]), 2.4, lz + float(cg[1]))
		train.add_child(cgi)
	var tbm := _prop(train, "train_body", Vector3(0.0, 0.0, lz), 0.0)   # 321/350: cassa di vagone con modello proprio (tools/blender/train_body.py)
	await _yield("_train_build:6343")
	_prop(train, "loco_detail", Vector3(0.0, 0.0, lz), 0.0)
	_prop(train, "loco_tem", Vector3(0.0, 0.0, lz), 0.0)      # motrice da manovra (tools/blender/loco_tem.py): cabina 62.0..64.8, cofano e muso fino a 70.65
	var trw := Node3D.new()      # ruote del treno sulle rotaie (scripts/level/wheels.gd)
	trw.position.z = lz
	train.add_child(trw)
	Wheels.attach(trw, "train")
	room_pts["wagon"] = [train, Vector3(58.0, 0.15, lz + 4.2)]
	_label(train, "07", Vector3(70.1, 0.66, lz + 0.75), PI / 2.0, 0.16,Color(0.93, 0.9, 0.78, 0.95))      # matricola nostra: traversa e fianchi di cabina
	for sg in [-1.0, 1.0]:
		_label(train, "ЗГ2-07", Vector3(64.15, 1.55, lz + sg * 1.365), 0.0 if sg > 0.0 else PI, 0.17, Color(0.93, 0.9, 0.78, 0.95))
	# scritte a vernice sulle fiancate del vagone: nome della linea in cirillico, matricola, avvisi; sbiadite
	room_pts["trainside"] = [train, Vector3(56.0, 0.15, lz + 4.6)]
	room_pts["traincab"] = [train, Vector3(62.8, 1.0, lz)]
	for sg in [-1.0, 1.0]:
		var wy: float = 0.0 if sg > 0.0 else PI
		var wz: float = lz + sg * 1.285
		WagonFit.outside(Gear.text_decal(train, "ЗОГРЕД-2", Vector3(55.45, 0.88, wz), wy, 0.27, Color(0.95, 0.92, 0.8, 0.9), 0.14, true, 4.4))      # Scritte fuori dalla porta e senza sovrapposizioni
		WagonFit.outside(Gear.stencil_decal(train, "matricola", Vector3(59.0, 0.82, wz), wy, 1.1, Color(1, 1, 1, 0.92)))      # matricola a stencil consumato
		WagonFit.outside(_label(train, "DO NOT LEAN OUT", Vector3(60.6, 0.94, wz), wy, 0.07, Color(0.95, 0.8, 0.15, 1.0), false, 1.5))
		WagonFit.outside(_label(train, "НЕ ВЫСОВЫВАТЬСЯ", Vector3(60.6, 0.77, wz), wy, 0.065, Color(0.95, 0.8, 0.15, 1.0), false, 1.5))
	# motrice: basamento della cabina (pavimento a y 0.9), cofano con passerelle, traversa; poi pareti, porta, banco e tetto
	_train_box(Vector3(63.4, 0.45, lz), Vector3(2.8, 0.9, 2.5))
	_train_box(Vector3(67.3, 1.1, lz), Vector3(5.0, 2.2, 2.5))
	_train_box(Vector3(70.15, 0.6, lz), Vector3(0.7, 1.2, 2.5))
	WagonFit.train(train, tbm, lz)      # Vagone percorribile (porta sul lato banchina, panche, rampa)
	_train_box(Vector3(63.4, 1.95, lz - 1.22), Vector3(2.8, 2.1, 0.1))
	_train_box(Vector3(62.16, 1.95, lz + 1.22), Vector3(0.32, 2.1, 0.1))
	_train_box(Vector3(64.13, 1.95, lz + 1.22), Vector3(1.34, 2.1, 0.1))
	_train_box(Vector3(62.89, 2.93, lz + 1.22), Vector3(1.14, 0.14, 0.1))
	await _yield("_train_build:6363")
	_train_box(Vector3(62.03, 1.95, lz), Vector3(0.1, 2.1, 2.5))
	_train_box(Vector3(64.77, 2.6, lz), Vector3(0.1, 0.8, 2.5))
	_train_box(Vector3(64.25, 1.45, lz), Vector3(0.7, 1.1, 2.04))
	_train_box(Vector3(63.4, 3.08, lz), Vector3(2.9, 0.16, 2.6))
	# luci di cabina (rosse finche' non e' in marcia) e faro anteriore
	var cl := OmniLight3D.new()
	cl.light_color = Color(1.0, 0.7, 0.4)
	cl.light_energy = 0.6
	cl.omni_range = 4.5
	cl.shadow_enabled = false
	cl.position = Vector3(63.4, 2.8, lz)
	train.add_child(cl)
	train_lamp = SpotLight3D.new()
	train_lamp.light_color = Color(1.0, 0.95, 0.8)
	train_lamp.light_energy = 4.5
	train_lamp.spot_range = 48.0
	train_lamp.spot_angle = 36.0
	train_lamp.shadow_enabled = false
	train_lamp.position = Vector3(70.0, 1.85, lz)
	train_lamp.rotation.y = -PI / 2.0
	train_lamp.visible = false
	var lens_m := StandardMaterial3D.new()      # fari accesi: dischi luminosi davanti ai vetri di loco_tem.py, figli del faro (compaiono con lui)
	lens_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lens_m.albedo_color = Color(1.0, 0.94, 0.76)
	for lp in [[Vector3(0.0, 0.0, 0.42), 0.14], [Vector3(-0.9, -0.6, 0.03), 0.09], [Vector3(0.9, -0.6, 0.03), 0.09]]:
		var lens := MeshInstance3D.new()
		var lc := CylinderMesh.new()
		lc.top_radius = float(lp[1])
		lc.bottom_radius = float(lp[1])
		lc.height = 0.012
		lc.radial_segments = 16
		lc.rings = 0
		lens.mesh = lc
		lens.material_override = lens_m
		lens.position = lp[0]
		lens.rotation.x = PI / 2.0
		train_lamp.add_child(lens)
	await _yield("_train_build:6383")
	train.add_child(train_lamp)
	train_snd = AudioStreamPlayer3D.new()
	train_snd.bus = "Ambient"
	train_snd.stream = Sfx.streams["hum"]
	train_snd.volume_db = -6.0
	train_snd.unit_size = 10.0
	train_snd.position = Vector3(66.5, 1.4, lz)
	train.add_child(train_snd)
	# salita: punto chiaro sul lato banchina (prompt "Board"), porta in cabina; discesa dalla cabina; comandi sul cruscotto
	var ti := Interactable.new()
	ti.prompt = "LBL_TRAIN_BOARD"
	ti.reach = 4.6
	ti.position = Vector3(62.9, 1.2, lz + 2.2)
	ti.callback = func(): _train_board(lz)
	train.add_child(ti)
	var te := Interactable.new()
	te.prompt = "LBL_TRAIN_EXIT"
	te.reach = 1.6
	te.position = Vector3(62.9, 1.86, lz + 0.8)
	te.callback = func(): _train_leave(lz)
	await _yield("_train_build:6403")
	train.add_child(te)
	var ctl := [["LBL_TRAIN_START", -0.9, 0], ["LBL_TRAIN_HORN", -0.55, 4], ["LBL_TRAIN_DIR", -0.2, 1], ["LBL_TRAIN_THR", 0.15, 2], ["LBL_TRAIN_BRAKE", 0.5, 3], ["LBL_TRAIN_EMERG", 0.85, 5]]
	for c in ctl:
		var ci := Interactable.new()
		ci.prompt = String((c as Array)[0])
		ci.reach = 0.85      # 0.5 era troppo poco: il banco ferma il giocatore a ~0,5 m dalla camera (prova a mano k_td1)
		ci.position = Vector3(69.1 + CAB_OFF.x, 1.15 + CAB_OFF.y, lz + float((c as Array)[1]))
		var kk: int = (c as Array)[2]
		ci.callback = func(): _train_control(kk)
		train.add_child(ci)
	_train_dashboard(lz)

var td_speed: Node3D
var comms_robot: Node3D
var td_air: Node3D
var td_thr: Node3D
var td_brk: Node3D
var td_dir: Node3D
var td_lamps: Array = []
var train_emerg := false

## quadrante circolare 0..30 km/h: ticks bianchi, fascia rossa oltre il limite di 22 km/h
static var _dial_cache := {}
static func _dial_tex(red_from: float, ticks: int) -> ImageTexture:
	var key := "%s_%d" % [str(red_from), ticks]
	if _dial_cache.has(key):
		return _dial_cache[key]
	var n := 160
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var dx := float(x) - float(n) / 2.0 + 0.5
			var dy := float(y) - float(n) / 2.0 + 0.5
			var r := sqrt(dx * dx + dy * dy) / (float(n) / 2.0)
			var c := Color(0, 0, 0, 0)
			if r <= 1.0:
				c = Color(0.03, 0.03, 0.035)
				if r > 0.93:
					c = Color(0.55, 0.56, 0.58)
				var ang := atan2(dy, dx) + PI / 2.0
				var a := wrapf(ang + 2.356, 0.0, TAU)         # 0 all'inizio della scala (-135 gradi)
				if a <= 4.712 and r > 0.62 and r < 0.9:
					var f := a / 4.712
					var tk := f * float(ticks)
					var near := absf(tk - roundf(tk))
					if near < 0.06 and r > 0.7:
						c = Color(0.95, 0.95, 0.9) if f < red_from else Color(0.95, 0.2, 0.15)
					if r > 0.84 and f >= red_from:
						c = Color(0.85, 0.12, 0.1)
			img.set_pixel(x, y, c)
	var t := ImageTexture.create_from_image(img)
	_dial_cache[key] = t
	return t

func _train_gauge(parent: Node3D, pos: Vector3, rad: float, red_from: float, ticks: int, title: String) -> Node3D:
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(rad * 2.0, rad * 2.0)
	q.mesh = qm
	var mt := StandardMaterial3D.new()
	mt.albedo_texture = _dial_tex(red_from, ticks)
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mt.roughness = 0.4
	q.material_override = mt
	q.position = pos
	q.rotation.y = -PI / 2.0
	parent.add_child(q)
	var ring := PB.new()
	ring.cyl(pos + Vector3(0.02, 0, 0), rad * 1.08, 0.03, "steel", Vector3(0, 0, PI / 2.0), 20)
	parent.add_child(ring.build("CornicieQuadrante"))
	var piv := Node3D.new()
	piv.position = pos + Vector3(-0.012, 0, 0)
	var nd := PB.new()
	nd.box(Vector3(0, rad * 0.4, 0), Vector3(0.006, rad * 0.8, rad * 0.06), "red")
	nd.cyl(Vector3.ZERO, rad * 0.12, 0.012, "dark", Vector3(0, 0, PI / 2.0), 10)
	piv.add_child(nd.build("Lancetta"))
	parent.add_child(piv)
	piv.rotation.x = -2.356
	_label(parent, title, pos + Vector3(-0.015, -rad * 0.45, 0), -PI / 2.0, 0.045, Color(0.9, 0.9, 0.85, 0.95))
	return piv

func _train_dashboard(lz: float) -> void:
	var dash := Node3D.new()      # cruscotto, quadranti, spie e leve: quote del primo treno spostate di CAB_OFF nella cabina arretrata
	dash.name = "Cruscotto"
	dash.position = CAB_OFF
	train.add_child(dash)
	_prop(dash, "train_dash", Vector3(70.0, 0.0, lz), 0.0)      # cruscotto: modello proprio (tools/blender/train_dash.py)
	var offs := [-0.9, -0.55, -0.2, 0.15, 0.5, 0.85]
	td_speed = _train_gauge(dash, Vector3(70.05, 1.33, lz - 0.55), 0.18, 0.73, 6, "KM/H")      # sopra il piano (prima erano nascosti sotto)
	td_air = _train_gauge(dash, Vector3(70.05, 1.29, lz + 0.05), 0.13, 2.0, 4, "AIR")
	var tg := _train_gauge(dash, Vector3(70.05, 1.29, lz + 0.45), 0.13, 2.0, 4, "OIL")
	tg.rotation.x = -0.6
	_label(dash, "LIMIT 22", Vector3(70.04, 1.53, lz - 0.55), -PI / 2.0, 0.035, Color(0.95, 0.3, 0.25, 0.95))
	# spie
	td_lamps.clear()
	var lc := [Color(0.3, 1.0, 0.4), Color(1.0, 0.8, 0.2), Color(0.5, 0.8, 1.0), Color(1.0, 0.25, 0.2)]
	var ln := ["ENGINE", "AIR", "LIGHTS", "BRAKE"]
	for k in 4:
		var lm := MeshInstance3D.new()
		lm.mesh = Shell.mesh("radio_lens")
		lm.rotation.y = -PI / 2
		lm.scale = Vector3(0.8, 1.67, 1.33)
		var mt := StandardMaterial3D.new()
		mt.albedo_color = (lc[k] as Color).darkened(0.7)
		mt.emission_enabled = true
		mt.emission = lc[k]
		mt.emission_energy_multiplier = 0.0
		lm.material_override = mt
		lm.position = Vector3(70.03, 1.34, lz + 0.6 + float(k) * 0.14)
		dash.add_child(lm)
		td_lamps.append(mt)
		_label(dash, String(ln[k]), Vector3(70.04, 1.25, lz + 0.6 + float(k) * 0.14), -PI / 2.0, 0.03, Color(0.85, 0.85, 0.8, 0.9))
	# leve mobili: direzione, acceleratore, freno (pomello rosso)
	var lev := [-0.2, 0.15, 0.5]
	for k in 3:
		var piv := Node3D.new()
		piv.position = Vector3(69.72, 1.13, lz + float(lev[k]))
		var lp := PB.new()
		lp.cyl(Vector3(0, 0.08, 0), 0.012, 0.16, "steel", Vector3.ZERO, 8)
		lp.cyl(Vector3(0, 0.18, 0), 0.03, 0.05, "red" if k == 2 else "dark", Vector3.ZERO, 12)
		piv.add_child(lp.build("Leva"))
		dash.add_child(piv)
		if k == 0:
			td_dir = piv
		elif k == 1:
			td_thr = piv
		else:
			td_brk = piv
	var tx := ["START", "HORN", "DIRECTION", "THROTTLE", "BRAKE", "E-STOP"]
	for k in 6:
		_label(dash, String(tx[k]), Vector3(69.485, 0.9, lz + float(offs[k])), -PI / 2.0, 0.045, Color(0.95, 0.95, 0.9, 0.95))
	_train_box(Vector3(62.36, 1.2, lz - 0.87), Vector3(0.46, 0.6, 0.46))      # sedile del macchinista (modello in loco_tem.py)
	_train_dash_update()

func _train_dash_update() -> void:
	if td_speed == null:
		return
	var kmh := absf(train_v) * 3.6
	td_speed.rotation.x = -2.356 + clampf(kmh / 30.0, 0.0, 1.0) * 4.712
	var airs: Array = [0.05, 0.4, 0.85, 0.85]
	td_air.rotation.x = -2.356 + float(airs[clampi(train_engine, 0, 3)]) * 4.712
	td_thr.rotation.z = [0.5, 0.0, -0.5][clampi(train_thr, 0, 2)]
	td_brk.rotation.z = -0.6 if train_braking else 0.5
	td_dir.rotation.z = -0.5 if train_dir > 0 else 0.5
	var on := [train_engine >= 3, train_engine >= 2, train_engine >= 3, train_braking]
	for k in td_lamps.size():
		(td_lamps[k] as StandardMaterial3D).emission_energy_multiplier = 2.5 if bool(on[k]) else 0.0

func _train_board(lz: float) -> void:
	var pl = level.player if level != null else null
	if pl == null:
		return
	pl.teleport(train.to_global(Vector3(63.1, 0.98, lz + 0.1)), rotation.y + deg_to_rad(-90.0), -0.04)
	train_lamp.visible = station_power      # fari accesi appena in cabina
	GameState.say("MSG_TRAIN_BOARDED" if station_power else "MSG_TRAIN_DEAD")
	if not station_power:
		Objectives.lead("station")

func _train_leave(lz: float) -> void:
	if absf(train_v) > 0.3:
		GameState.say("MSG_TRAIN_EXIT_STOP")
		return
	var pl = level.player if level != null else null
	if pl == null:
		return
	var out := train.to_global(Vector3(62.9, 0.12, lz + 2.5))
	if not _train_exit_ok(pl, out):      # tra una stazione e l'altra c'e' solo la galleria: scendendo li' si cadeva fuori dal livello
		GameState.say("MSG_TRAIN_NO_PLATFORM")
		return
	pl.teleport(out, rotation.y, 0.0)

## sotto il punto di discesa c'e' un pavimento
func _train_exit_ok(pl: CharacterBody3D, at: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3(0, 1.0, 0), at - Vector3(0, 0.6, 0), 1, [pl.get_rid()])
	return not get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func _train_control(k: int) -> void:
	match k:
		0:
			if not station_power:
				GameState.say("MSG_TRAIN_NOPOWER")
				Sfx.play("click", -6.0, 0.6)
			elif train_engine >= 3:
				GameState.say("MSG_TRAIN_ALREADY")
			else:
				train_engine += 1
				Sfx.play("lever")
				GameState.say(["", "MSG_TRAIN_S1", "MSG_TRAIN_S2", "MSG_TRAIN_S3"][train_engine])
				if train_engine >= 3:
					train_lamp.visible = true
					if not train_snd.playing:
						train_snd.play()
		1:
			if absf(train_v) > 0.3:
				GameState.say("MSG_TRAIN_STOP_FIRST")
				return
			train_dir = -train_dir
			Sfx.play("lever")
			GameState.say("MSG_TRAIN_FWD" if train_dir > 0 else "MSG_TRAIN_REV")
		2:
			if train_engine < 3:
				GameState.say("MSG_TRAIN_NOENG")
				Sfx.play("click", -6.0, 0.6)
				return
			train_braking = false
			train_thr = (train_thr + 1) % 3
			Sfx.play("lever")
			GameState.say(["MSG_TRAIN_THR0", "MSG_TRAIN_THR1", "MSG_TRAIN_THR2"][train_thr])
		3:
			train_thr = 0
			train_braking = true
			Sfx.play("lever")
			GameState.say("MSG_TRAIN_BRAKE")
		4:
			Sfx.play("note", -2.0, 0.32)
			Sfx.play("note", -4.0, 0.4)
		5:
			train_thr = 0
			train_braking = true
			train_emerg = true
			Sfx.play("squeal", -6.0, 0.7)
			GameState.say("MSG_TRAIN_EMERG")

func _wagon_shots() -> void:
	var pl = level.player if level != null else null
	if pl == null:
		return
	var sdir := "user://"
	for ta in LaunchArgs.get_user():
		if String(ta).begins_with("--shotdir="):
			sdir = String(ta).substr(10)
	var lz := 0.0
	for it in get_tree().get_nodes_in_group("interactables"):
		if it.prompt == "LBL_TRAIN_BOARD":
			lz = it.position.z - 2.2
	var k := 0
	for xx in [57.3, 62.0]:
		for yw in [90.0, -90.0]:
			pl.teleport(train.to_global(Vector3(xx, 0.12, lz)), rotation.y + deg_to_rad(yw), 0.1)
			await get_tree().create_timer(1.2).timeout
			get_viewport().get_texture().get_image().save_png("%s/wagon_%d.png" % [sdir, k])
			k += 1
	get_tree().quit()

## prova (--traindrive): l'eroe sale e usa i comandi uno per uno camminando davvero (come _use_test): foto prima/dopo, esito sul log TRAINDRIVE
func _train_drive_test() -> void:
	var pl = level.player if level != null else null
	if pl == null:
		return
	var sdir := "user://"
	for ta in LaunchArgs.get_user():
		if String(ta).begins_with("--shotdir="):
			sdir = String(ta).substr(10)
	var snap := func(nm: String): get_viewport().get_texture().get_image().save_png("%s/train_%s.png" % [sdir, nm])
	var find := func(pr: String) -> Interactable:
		for it in get_tree().get_nodes_in_group("interactables"):
			if it.prompt == pr:
				return it
		return null
	var use := func(pr: String, look_down := 0.0) -> bool:
		var best: Interactable = find.call(pr)
		if best == null:
			print("TRAINDRIVE ", pr, " NON TROVATO")
			return false
		var t := 0.0
		while t < 8.0 and pl.current_interact != best:
			var d := Vector2(best.global_position.x - pl.global_position.x, best.global_position.z - pl.global_position.z)
			pl.yaw = lerp_angle(pl.yaw, atan2(-d.x, -d.y), 0.5)
			var hl := maxf(d.length(), 0.05)
			pl.pitch = lerp(pl.pitch, atan2(best.global_position.y - pl.cam.global_position.y, hl) if look_down != 0.0 else 0.0, 0.5)      # mira il comando come un giocatore (sceglie quello al centro del mirino)
			pl.hud.move_vec = Vector2(0, -1) if d.length() > 0.25 and pl.current_interact != best else Vector2.ZERO
			await get_tree().create_timer(0.1).timeout
			t += 0.1
		pl.hud.move_vec = Vector2.ZERO
		var ok: bool = pl.current_interact == best
		print("TRAINDRIVE ", pr, " raggiungibile=", ok, " t=", t, " dist_camera=", best.global_position.distance_to(pl.cam.global_position), " reach=", best.reach, " scelto=", (pl.current_interact.prompt if pl.current_interact != null else "nessuno"), " pos_eroe=", pl.global_position)
		if ok:
			pl.do_interact()
		await get_tree().create_timer(0.5).timeout
		return ok
	var tb: Interactable = find.call("LBL_TRAIN_BOARD")
	pl.teleport(tb.global_position + Vector3(0.0, -1.08, 2.6), 0.0, 0.0)
	await get_tree().create_timer(1.0).timeout
	await use.call("LBL_TRAIN_BOARD")
	await get_tree().create_timer(1.0).timeout
	snap.call("1_in_cabina")
	for k in 3:
		await use.call("LBL_TRAIN_START", -0.5)
		snap.call("2_avvio%d" % (k + 1))
	await use.call("LBL_TRAIN_DIR", -0.5)
	print("TRAINDRIVE dopo DIR train_dir=", train_dir)
	await use.call("LBL_TRAIN_DIR", -0.5)
	print("TRAINDRIVE dopo DIR di nuovo train_dir=", train_dir)
	await use.call("LBL_TRAIN_HORN", -0.5)
	await use.call("LBL_TRAIN_THR", -0.5)
	await use.call("LBL_TRAIN_THR", -0.5)
	pl.pitch = 0.0
	pl.yaw = rotation.y + deg_to_rad(-90.0)
	for k in 4:
		await get_tree().create_timer(2.5).timeout
		snap.call("3_marcia%d" % k)
		print("TRAINDRIVE marcia x=", train_x, " v=", train_v)
	await use.call("LBL_TRAIN_BRAKE", -0.5)
	await get_tree().create_timer(3.0).timeout
	snap.call("4_frenato")
	print("TRAINDRIVE dopo frenata x=", train_x, " v=", train_v)
	await use.call("LBL_TRAIN_THR", -0.5)
	await use.call("LBL_TRAIN_THR", -0.5)
	var tw := 0.0
	while not train_arrived and tw < 90.0:
		await get_tree().create_timer(2.0).timeout
		tw += 2.0
	snap.call("5_arrivo")
	print("TRAINDRIVE arrivo=", train_arrived, " x=", train_x, " t=", tw)
	await use.call("LBL_TRAIN_EXIT")
	await get_tree().create_timer(1.0).timeout
	snap.call("6_sceso")
	print("TRAINDRIVE FINE")
	get_tree().quit()

var _trainx_done := false
var _trainlog := false
var _trainlog_t := 0.0
func _train_step(delta: float) -> void:
	if train == null or not is_instance_valid(train):
		return
	if not _trainx_done:      # prova (solo desktop): --trainx=N posiziona il treno a N metri dalla partenza; con --trainpower la corrente e' gia' ripristinata
		_trainx_done = true
		for ta in LaunchArgs.get_user():
			if String(ta).begins_with("--trainx="):
				train_x = float(String(ta).substr(9))
				train.position.x = train_x
			elif ta == "--trainpower":
				station_power = true
			elif ta == "--lampscan":      # prova: lampade e neon dei modelli senza nulla di solido attorno
				get_tree().create_timer(16.0).timeout.connect(_lamp_scan)
			elif ta == "--glasscycle":      # prova: porta di vetro del reattore chiusa a 5 s, riaperta a 9 s, richiusa a 13 s
				get_tree().create_timer(5.0).timeout.connect(func(): reactor.close_glass())
				get_tree().create_timer(9.0).timeout.connect(func(): reactor.open_glass())
				get_tree().create_timer(13.0).timeout.connect(func(): reactor.close_glass())
			elif ta == "--wagonshots":      # prova: foto dentro il vagone (neon, luci) verso ovest e verso est
				get_tree().create_timer(6.0).timeout.connect(_wagon_shots)
			elif ta == "--traindrive":      # prova: guida a mano, con interazione vera (distanza dal comando), foto in marcia in train_*.png
				station_power = true
				get_tree().create_timer(5.0).timeout.connect(_train_drive_test)
			elif ta == "--trainrun":      # prova: motore acceso, marcia avanti a piena potenza (come dal banco di guida)
				_trainlog = true
				train_engine = 3
				train_thr = 2
				train_dir = 1
				train_braking = false
	var running := train_engine >= 3
	var target := 0.0
	if running and not train_braking:
		target = float(train_dir) * (0.0 if train_thr == 0 else (2.5 if train_thr == 1 else 6.0))
	var acc := 1.4 if absf(target) > absf(train_v) else 3.0
	if train_braking:
		acc = 3.5
	if train_emerg:
		acc = 7.0
		if absf(train_v) < 0.05:
			train_emerg = false
	# frenata automatica in vista della fine della linea
	var lim := _train_limit()
	var dist_end := (lim - train_x) if train_v > 0.0 else train_x
	if absf(train_v) > 0.1 and dist_end < train_v * train_v / (2.0 * 2.6) + 1.2:
		target = 0.0
		acc = maxf(acc, 2.8)
	train_v = move_toward(train_v, target, acc * delta)
	var nx := clampf(train_x + train_v * delta, 0.0, lim)
	if nx <= 0.0 or nx >= lim:
		train_v = 0.0
	train_x = nx
	train.position.x = train_x
	if _trainlog:
		_trainlog_t += delta
		if _trainlog_t >= 2.0:
			_trainlog_t = 0.0
			print("TRAINLOG x=%.1f v=%.2f" % [train_x, train_v])
		# prova automatica: il treno deve arrivare alla fine linea senza fermarsi prima nel tunnel, e fermarsi li' entro il limite
		_traintest_t += delta
		if running and not train_braking and train_thr > 0 and _traintest_t > 3.0 and absf(train_v) < 0.05 and train_x < lim - 4.0 and not _traintest_done:
			_traintest_done = true
			print("TRAINTEST FAIL fermo nel tunnel a x=%.1f (limite %.1f)" % [train_x, lim])
			get_tree().quit(1)
		if train_x > lim - 3.0 and absf(train_v) < 0.05 and not _traintest_done:
			_traintest_done = true
			var okf := train_x <= lim + 0.01
			print("TRAINTEST %s arrivo a x=%.2f (limite %.1f, margine %.2f m), v=%.3f, dopo %.1f s, porta stagna/corrente: %s" % ["OK" if okf else "FAIL", train_x, lim, lim - train_x, train_v, _traintest_t, str(station_power)])
			# Quanto manca tra il muso del treno e il primo ostacolo davanti (muro, respingente, binario morto)
			var par := train.get_parent() as Node3D
			var fwd_w := par.global_transform.basis.x.normalized()
			var nose := par.to_global(Vector3(train_x + 70.7, 1.0, train.position.z))
			print("TRAINTEST muso in coordinate mondo ", nose, " direzione ", fwd_w, " binario z=", train.global_position.z, " y=", train.global_position.y)
			var qy := PhysicsRayQueryParameters3D.create(nose - fwd_w * 2.0, nose + fwd_w * 14.0, 1, [train.get_rid()])
			var hy := train.get_world_3d().direct_space_state.intersect_ray(qy)
			if hy.is_empty():
				print("TRAINTEST davanti al muso: nessun ostacolo entro 14 m")
			else:
				var dn := (hy["position"] as Vector3).distance_to(nose)
				print("TRAINTEST davanti al muso: ostacolo '%s' a %.2f m dal muso (%s)" % [(hy["collider"] as Node).name, dn, "ok" if dn >= 0.3 else "TROPPO VICINO / compenetrato"])
			get_tree().quit(0 if okf else 1)
		elif _traintest_t > 150.0 and not _traintest_done:
			_traintest_done = true
			print("TRAINTEST FAIL tempo scaduto, x=%.1f v=%.2f" % [train_x, train_v])
			get_tree().quit(1)
	_train_dash_update()
	if running:
		train_snd.pitch_scale = 0.7 + absf(train_v) * 0.12
		if not train_snd.playing:
			train_snd.play()
	if not train_arrived and train_x > lim - 3.0 and absf(train_v) < 0.2:
		train_arrived = true
		GameState.say("MSG_TRAIN_ARRIVED" if lim < TRAIN_RUN - 1.0 else "MSG_TRAIN_ARRIVED_END")
	elif train_arrived and train_x < lim - 6.0:
		train_arrived = false

## prova (lampscan): per ogni modello lampada/neon collocato, raggi dal centro del suo ingombro nelle 6 direzioni (0,35 m oltre l'ingombro): se nessuno tocca un solido, la lampada e' sospesa in aria
func _lamp_scan() -> void:
	var ds := get_world_3d().direct_space_state
	var n_all := 0
	var n_bad := 0
	for e in prop_log:
		var nm: String = e[0]
		var nd: Node3D = e[1]
		if not is_instance_valid(nd) or not (nm.contains("lamp") or nm.contains("neon") or nm.contains("light")):
			continue
		var bb := AABB()
		var first := true
		for mi in nd.find_children("*", "MeshInstance3D", true, false):
			var m3 := mi as MeshInstance3D
			var wb: AABB = m3.global_transform * m3.get_aabb()
			bb = wb if first else bb.merge(wb)
			first = false
		if first:
			continue
		n_all += 1
		var c := bb.get_center()
		var hit := false
		var ex := bb.size / 2.0 + Vector3.ONE * 0.35
		for d in [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
			var q := PhysicsRayQueryParameters3D.create(c, c + d * (absf(d.x) * ex.x + absf(d.y) * ex.y + absf(d.z) * ex.z))
			if not ds.intersect_ray(q).is_empty():
				hit = true
				break
		if not hit:
			n_bad += 1
			var up := ds.intersect_ray(PhysicsRayQueryParameters3D.create(c, c + Vector3.UP * 6.0))
			var upd := -1.0 if up.is_empty() else (up["position"] as Vector3).y - bb.end.y
			print("LAMPSCAN SOSPESA ", nm, " mondo ", c, " dim ", bb.size, " soffitto sopra a ", "%.2f" % upd, " m")
	print("LAMPSCAN totale ", n_all, " sospese ", n_bad)
	get_tree().quit()

## fine corsa: con la porta stagna chiusa il treno si ferma nella stazione dei laboratori, con la corrente passa e arriva ai respingenti della stazione dell'energia
func _train_limit() -> float:
	return TRAIN_RUN if station_power else TRAIN_RUN_LAB

func _physics_process(delta: float) -> void:
	_train_step(delta)

## attrezzature stoccate lungo la parete destra della stazione dei laboratori: casse militari con stencil, bombole, scaffale, bobine di cavo, pallet, taniche, utensili; ben distanziate e con luce di lavoro
func _station_storage(o: Node3D, pb: PB, hx0: float, hx1: float, lz: float) -> void:
	var zw := lz + 4.85
	var x := hx0 + 3.0
	# 1) pila di casse militari con stencil
	_prop(o, "stor_crates", Vector3(x, 0.0, zw), 0.0)      # modello proprio (tools/blender/station_storage.py)
	_lab_solid(o, Vector3(x, 0.6, zw), Vector3(1.2, 1.2, 0.6))
	_label(o, "BASE SUPPLY", Vector3(x, 0.9, zw - 0.33), PI, 0.09, Color(0.93, 0.9, 0.78, 0.95), true, 1.0)      # Fronte verso i binari (con yaw 0 guardavano il muro)
	_label(o, "LOT 0417", Vector3(x, 0.3, zw - 0.33), PI, 0.08, Color(0.93, 0.9, 0.78, 0.9), true, 1.0)
	x += 3.3
	# 2) bombole
	var cyl_p := Gear.cylinders()
	cyl_p.position = Vector3(x, 0.0, zw)
	o.add_child(cyl_p)
	x += 3.0
	# 3) scaffale metallico con scatole e taniche
	_prop(o, "stor_shelf", Vector3(x, 0.0, zw), 0.0)
	_lab_solid(o, Vector3(x, 1.0, zw), Vector3(1.95, 2.0, 0.55))
	_label(o, "SPARE PARTS", Vector3(x, 1.87, zw - 0.27), PI, 0.065, Color(0.9, 0.85, 0.2, 0.95), true, 1.5)
	x += 3.3
	# 4) due bobine di cavo
	_prop(o, "stor_reels", Vector3(x, 0.0, zw - 0.15), 0.0)
	_lab_solid(o, Vector3(x + 0.58, 0.45, zw - 0.15), Vector3(2.3, 0.9, 0.5))
	_label(o, "CABLE 3x2.5", Vector3(x, 0.45, zw - 0.34), PI, 0.07, Color(0.93, 0.9, 0.78, 0.95), false, 0.7)
	x += 3.8
	# 5) pallet con sacchi e scatole
	_prop(o, "stor_pallet", Vector3(x, 0.0, zw), 0.0)
	_lab_solid(o, Vector3(x, 0.45, zw), Vector3(1.2, 0.9, 0.9))
	x += 3.2
	# 6) cassetta degli attrezzi e tavolo di servizio
	var tc := Gear.tool_crate()
	tc.position = Vector3(x, 0.0, zw)
	o.add_child(tc)
	var sv := Gear.service_table()
	sv.position = Vector3(x + 1.4, 0.0, zw)
	o.add_child(sv)
	x += 3.6
	# 7) taniche e secchio
	var jc := Gear.jerrycans()
	jc.position = Vector3(x, 0.0, zw)
	o.add_child(jc)
	x += 3.0
	# 8) due casse mediche e una cassa di munizioni, con scritte
	_prop(o, "stor_med", Vector3(x, 0.0, zw), 0.0)
	_lab_solid(o, Vector3(x + 0.5, 0.25, zw), Vector3(1.9, 0.5, 0.5))
	_label(o, "MEDICAL", Vector3(x, 0.45, zw - 0.28), PI, 0.06, Color(0.8, 0.08, 0.06, 0.95), true, 0.8)
	_label(o, "AMMO 7.62", Vector3(x + 1.0, 0.25, zw - 0.29), PI, 0.08, Color(0.93, 0.9, 0.78, 0.95), true, 0.8)
	# luci di lavoro: tre lampade calde sopra i gruppi
	for lx in [hx0 + 8.0, hx0 + 18.5, hx0 + 28.5]:
		var wl := OmniLight3D.new()
		wl.light_color = Color(1.0, 0.82, 0.55)
		wl.light_energy = 0.7
		wl.omni_range = 5.0
		wl.shadow_enabled = false
		wl.position = Vector3(lx, 2.9, zw - 0.8)
		o.add_child(wl)

## stazione di arrivo dei laboratori (x 140..176): banchina lungo il binario 1, scritte, lampade d'emergenza, porta stagna in fondo (chiusa: oltre non si va)
func _lab_station(o: Node3D, lz: float, wall_m: Material, floor_m: Material) -> void:
	var hx0 := TRAIN_HALL_X
	var hx1 := TRAIN_TRACK_END
	_lab_shell(o, Vector3((hx0 + hx1) / 2.0, 0, lz + 1.5), Vector3(hx1 - hx0, 4.6, 8.0), wall_m, floor_m, 83, 3)
	# parete est con il varco della porta stagna (verso la stazione dell'energia)
	var ewm := MB.new(97)
	ewm.box(Transform3D(Basis.IDENTITY, Vector3(hx1 + 0.1, 2.3, lz - 2.05)), Vector3(0.2, 4.6, 1.1))
	ewm.box(Transform3D(Basis.IDENTITY, Vector3(hx1 + 0.1, 2.3, lz + 3.55)), Vector3(0.2, 4.6, 4.1))
	ewm.box(Transform3D(Basis.IDENTITY, Vector3(hx1 + 0.1, 3.9, lz)), Vector3(0.2, 1.4, 3.0))
	o.add_child(MB.instance(ewm.commit(wall_m), "ParetePortaEnergia"))
	_lab_solid(o, Vector3(hx1 + 0.1, 2.3, lz - 2.05), Vector3(0.2, 4.6, 1.1))
	_lab_solid(o, Vector3(hx1 + 0.1, 2.3, lz + 3.55), Vector3(0.2, 4.6, 4.1))
	_lab_solid(o, Vector3(hx1 + 0.1, 3.9, lz), Vector3(0.2, 1.4, 3.0))
	var wm := MB.new(84)
	wm.box(Transform3D(Basis.IDENTITY, Vector3(hx0 - 0.1, 2.3, lz + 4.0)), Vector3(0.2, 4.6, 3.0))
	wm.box(Transform3D(Basis.IDENTITY, Vector3(hx0 - 0.1, 4.4, lz)), Vector3(0.2, 0.4, 5.0))
	o.add_child(MB.instance(wm.commit(wall_m), "ParetePartenzaArrivo"))
	trim.face(o, Vector3(hx1, 0, lz - 2.5), Vector3(hx1, 0, lz - 1.5), Vector3.LEFT, 4.6)      # Stazione dei laboratori
	trim.face(o, Vector3(hx1, 0, lz + 1.5), Vector3(hx1, 0, lz + 5.5), Vector3.LEFT, 4.6)
	trim.face(o, Vector3(hx0, 0, lz + 2.5), Vector3(hx0, 0, lz + 5.5), Vector3.RIGHT, 4.6)
	_lab_solid(o, Vector3(hx0 - 0.1, 2.3, lz + 4.0), Vector3(0.2, 4.6, 3.0))
	_lab_solid(o, Vector3(hx0 - 0.1, 4.4, lz), Vector3(0.2, 0.4, 5.0))
	var pb := PB.new()
	pb.box(Vector3((hx0 + hx1) / 2.0, 0.012, lz + 2.0), Vector3(hx1 - hx0 - 4.0, 0.012, 0.18), "yellow")
	_station_storage(o, pb, hx0, hx1, lz)
	o.add_child(pb.build("StazioneLaboratori"))
	_en_door(o, Vector3(hx1 + 0.1, 0.0, lz), 3.0, 3.2, "SECTOR B - ENERGY LINE")
	await _energy_section(o, lz, wall_m, floor_m)
	_label(o, "LABORATORY STATION", Vector3((hx0 + hx1) / 2.0, 3.3, lz + 5.38), PI, 0.2, Color(0.93, 0.9, 0.78, 0.92))
	_label(o, "ЛАБОРАТОРНАЯ СТАНЦИЯ", Vector3((hx0 + hx1) / 2.0, 2.9, lz + 5.38), PI, 0.12, Color(0.85, 0.8, 0.2, 0.85))
	for lx in [146.0, 158.0, 170.0]:
		var el := OmniLight3D.new()
		el.light_color = Color(1.0, 0.25, 0.15)
		el.light_energy = 0.9
		el.omni_range = 10.0
		el.shadow_enabled = false
		el.position = Vector3(lx, 3.9, lz + 1.5)
		o.add_child(el)
	for lx in [95.0, 120.0]:
		var tl := OmniLight3D.new()
		tl.light_color = Color(1.0, 0.45, 0.2)
		tl.light_energy = 0.5
		tl.omni_range = 10.0
		tl.shadow_enabled = false
		tl.position = Vector3(lx, 3.7, lz)
		o.add_child(tl)

var station_power := false
var post_lamp: OmniLight3D
var post_led_mat: StandardMaterial3D

## posto di controllo della stazione (coordinate locali della stazione, x 64..72 contro la parete nord): cabina aperta sul lato binari, console con leve e schermi,
## tre persone rimaste al posto (vestite, immobili; nessuna scena cruenta), registro di servizio e avvio dell'alimentazione di emergenza
## SALA GIOCHI a sud della stazione principale: quattro cabinati propri (arcade_cabinet.glb) con giochi propri, un barattolo di gettoni (rubli del gioco), luci colorate, moquette, insegna
func _arcade_room(o: Node3D, zw: float, wall_m: Material, floor_m: Material) -> void:
	var rw := 18.0
	var rd := 9.0
	var cx := ARCADE_DOOR_X
	var c := Vector3(cx, 0, zw - 0.2 - rd / 2.0)
	_lab_shell(o, c, Vector3(rw, 3.8, rd), wall_m, floor_m, 90, 8)
	var pb := PB.new()
	# moquette scura con riquadro e battiscopa
	pb.box(Vector3(cx, 0.012, c.z), Vector3(rw - 0.6, 0.02, rd - 0.6), "dark")
	pb.box(Vector3(cx, 0.014, c.z), Vector3(rw - 2.0, 0.02, rd - 2.0), "olive")
	for sx in [-1.0, 1.0]:
		pb.box(Vector3(cx + sx * (rw / 2.0 - 0.04), 0.1, c.z), Vector3(0.06, 0.2, rd), "dark")
	pb.box(Vector3(cx, 0.1, c.z - rd / 2.0 + 0.04), Vector3(rw, 0.2, 0.06), "dark")
	# tavolino con lattine: modello proprio (tools/blender/arcade_table.py)
	_prop(o, "arcade_table", Vector3(cx + 6.5, 0.0, c.z + 2.4), 0.0)
	o.add_child(pb.build("ArredoSalaGiochi"))
	_lab_solid(o, Vector3(cx + 6.5, 0.4, c.z + 2.4), Vector3(1.6, 0.8, 0.8))
	room_pts["arcade"] = [o, Vector3(cx, 0.15, zw - 1.3)]
	room_pts["arcade2"] = [o, Vector3(cx - 1.0, 0.15, c.z + 2.4)]
	# i quattro cabinati lungo la parete di fondo, fronte verso la sala
	await _yield("_arcade_room:6981")
	var names := ["TENNIS FOR TWO", "SPACE DUEL", "WORM", "MOON LANDING", "TIC-TAC-TOE"]
	var zf := c.z - rd / 2.0 + 0.55
	var gx0 := cx - 7.0            # gruppo compatto di cabinati a pochi cm uno dall'altro, a sinistra della parete di fondo
	for k in 5:
		var cab := ArcadeCabinet.new()
		cab.name = "Cabinato%d" % k
		cab.game_name = String(names[k])
		cab.position = Vector3(gx0 + float(k) * 0.82, 0.0, zf)
		o.add_child(cab)
		_lab_solid(o, Vector3(cab.position.x, 0.9, zf), Vector3(0.78, 1.8, 0.9))
		_label(o, String(names[k]), Vector3(cab.position.x, 2.2, c.z - rd / 2.0 + 0.04), 0.0, 0.05, Color(0.95, 0.9, 0.6, 0.95))
	# tappeto sotto la fila e sgabelli davanti a ciascun cabinato
	var rg := PB.new()
	rg.box(Vector3(gx0 + 1.64, 0.03, zf + 1.0), Vector3(5.0, 0.02, 1.9), "red")
	o.add_child(rg.build("TappetoCabinati"))
	for k in 5:
		_prop(o, "stool_%d" % (k % 3), Vector3(gx0 + float(k) * 0.82, 0.0, zf + 1.05), 0.0)
	# bar: banco con retrobanco contro la parete di fondo a destra, sgabelli davanti
	var bx := cx + 5.0
	var bz := c.z - rd / 2.0 + 1.2
	await _yield("_arcade_room:7001")
	_prop(o, "bar", Vector3(bx, 0.0, bz), 0.0)
	_lab_solid(o, Vector3(bx, 1.0, bz - 0.2), Vector3(4.0, 2.0, 1.4))
	for k in 4:
		_prop(o, "stool_%d" % ((k + 1) % 3), Vector3(bx - 1.35 + float(k) * 0.9, 0.0, bz + 0.95), 0.3 * float(k))
	var bar_l := OmniLight3D.new()
	bar_l.light_color = Color(1.0, 0.75, 0.4)
	bar_l.light_energy = 1.0
	bar_l.omni_range = 6.0
	bar_l.shadow_enabled = false
	bar_l.position = Vector3(bx, 2.6, bz + 0.6)
	o.add_child(bar_l)
	# insegna al neon BAR / БАР e lavagna del listino (immagini di Gemini), poi le locandine della sala
	var wz0 := c.z - rd / 2.0 + 0.03
	Gear.image_quad(o, "insegna_bar", Vector3(bx, 3.0, wz0), 0.0, Vector2(2.3, 0.986), 1.1)
	Gear.image_quad(o, "listino_bar", Vector3(bx + 3.35, 1.9, wz0), 0.0, Vector2(1.0, 0.667))
	var pw := Vector2(0.8, 1.2)
	for pk in 4:      # parete di fondo, tra i cabinati e il bar
		Gear.image_quad(o, "poster_arcade_0%d" % [1, 3, 8, 2][pk], Vector3(cx - 2.2 + float(pk) * 1.4, 1.65, wz0), 0.0, pw)
	var lwx := cx - rw / 2.0 + 0.05
	var rwx := cx + rw / 2.0 - 0.05
	await _yield("_arcade_room:7021")
	Gear.image_quad(o, "poster_arcade_07", Vector3(lwx, 1.65, c.z - 2.0), PI / 2.0, pw)
	Gear.image_quad(o, "poster_arcade_04", Vector3(rwx, 1.65, c.z - 2.0), -PI / 2.0, pw)
	Gear.image_quad(o, "poster_arcade_05", Vector3(lwx, 1.65, c.z + 0.6), PI / 2.0, pw)
	Gear.image_quad(o, "poster_arcade_06", Vector3(rwx, 1.65, c.z + 1.0), -PI / 2.0, pw)
	var bar_i := Interactable.new()
	bar_i.prompt = "LBL_BAR_ORDER"
	bar_i.reach = 2.6
	bar_i.position = Vector3(bx, 1.0, bz + 1.2)
	bar_i.callback = func():
		if GameState.health >= GameState.MAX_HEALTH:
			GameState.say("MSG_BAR_FULL")
		elif GameState.spend_rubles(4):
			GameState.add_health(15)
			Sfx.play("pickup", -6.0, 0.8)
			GameState.say("MSG_BAR_SOUP")
		else:
			Sfx.play("click", -6.0, 0.6)
			GameState.say("MSG_BAR_NOMONEY")
	o.add_child(bar_i)
	# biliardo al centro-destra con le sue palle
	await _yield("_arcade_room:7041")
	_prop(o, "billiard", Vector3(cx + 3.0, 0.0, c.z + 0.9), 0.0)
	_lab_solid(o, Vector3(cx + 3.0, 0.5, c.z + 0.9), Vector3(2.3, 1.0, 1.3))
	# Seconda cassa di dum dum (20) contro la parete laterale, accanto ai cabinati, e il post-it che la indica
	var ddc: Pickup = Pickup.make("dd_crate", 20)
	ddc.position = Vector3(cx - rw / 2.0 + 0.55, 0.02, c.z - rd / 2.0 + 1.9)
	ddc.rotation.y = PI / 2.0
	ddc.name = "CassaDumDumSala"
	o.add_child(ddc)
	var ddn2 := Interactable.new()
	ddn2.prompt = "LBL_CLUE"
	ddn2.reach = 1.3
	ddn2.position = Vector3(cx + 6.5, 0.95, c.z + 3.3)
	ddn2.callback = func():
		Sfx.play("note")
		GameState.flags["dd_hint2"] = true
		GameState.say("Post-it: Pavel, the left-over pest-control rounds are in the small crate behind the first cabinet, against the left wall. Do not tell the Director.")
	o.add_child(ddn2)
	# Valigetta dei "premi del torneo" con due SMG (submachine gun) nell'angolo in fondo a destra, oltre il bar, con un biglietto sul banco e una scritta sulla parete che la indicano
	# Tavolo illuminato in mezzo alla sala, di fronte all'ingresso, valigetta
	# inclinata verso chi entra; si prende con USE. Ai lati restano piu' di 2 m di passaggio e cabinati e bar non sono coperti.
	var tz_smg := c.z - 1.2
	_prop(o, "camp_table", Vector3(cx, 0.0, tz_smg), 0.0)
	_lab_solid(o, Vector3(cx, 0.4, tz_smg), Vector3(1.5, 0.8, 0.76))
	var smgs := PB.new()
	smgs.rbox(Vector3(cx, 0.82, tz_smg - 0.12), Vector3(0.7, 0.12, 0.1), 0.01, "dark")      # sostegno sotto il lato alzato
	o.add_child(smgs.build("SostegnoValigetta"))
	var smgp: Pickup = Pickup.make("smg_pair")
	smgp.use_only = true
	smgp.position = Vector3(cx, 0.9, tz_smg + 0.03)
	smgp.rotation = Vector3(-0.5, PI, 0.0)      # coperchio dietro, piano con le armi inclinato verso l'ingresso
	smgp.scale = Vector3.ONE * 1.35
	smgp.name = "ValigettaSMG"
	var smgu := Interactable.new()
	smgu.name = "PrendiSMG"
	smgu.prompt = "TAKE THE SUBMACHINE GUNS"
	smgu.reach = 2.3
	smgu.position = Vector3(cx, 1.0, tz_smg + 0.1)
	smgu.callback = func():
		smgp.collect()
	smgp.use_node = smgu
	o.add_child(smgp)
	o.add_child(smgu)
	room_pts["smg_case"] = [o, Vector3(cx, 0.15, tz_smg + 1.3)]      # prova (--room=smg_case): davanti al tavolo
	var smgl := SpotLight3D.new()      # faretto caldo dall'alto: si nota appena si entra
	smgl.light_color = Color(1.0, 0.85, 0.6)
	smgl.light_energy = 5.0
	smgl.spot_range = 4.0
	smgl.spot_angle = 30.0
	smgl.shadow_enabled = false
	smgl.position = Vector3(cx, 3.3, tz_smg + 0.5)
	smgl.name = "FarettoSMG"
	smgl.set_meta("own_battery", true)      # acceso anche senza corrente, altrimenti la valigetta e' nera
	smgl.rotation.x = -PI / 2.0 + 0.19
	o.add_child(smgl)
	var smgo := OmniLight3D.new()      # riflesso vicino: le armi si staccano dalla gommapiuma anche a corrente spenta
	smgo.light_color = Color(1.0, 0.82, 0.55)
	smgo.light_energy = 1.3
	smgo.omni_range = 2.2
	smgo.shadow_enabled = false
	smgo.position = Vector3(cx, 1.55, tz_smg + 0.45)
	smgo.name = "LuceValigetta"
	smgo.set_meta("own_battery", true)
	o.add_child(smgo)
	_label(o, "TOURNAMENT PRIZES - STAFF ONLY", Vector3(cx, 2.55, c.z - rd / 2.0 + 0.04), 0.0, 0.1, Color(0.95, 0.8, 0.35, 0.95))
	var smgn := Interactable.new()
	smgn.prompt = "LBL_CLUE"
	smgn.reach = 1.4
	smgn.position = Vector3(cx + 6.8, 1.05, bz + 0.95)
	smgn.callback = func():
		Sfx.play("note")
		GameState.flags["smg_hint"] = true
		GameState.say("Note on the bar: The tournament prizes are on the table in the middle of the room, under the lamp. Two of them, one for each hand. Not toys. Do not tell the Director.")
	o.add_child(smgn)
	var bil_i := Interactable.new()
	bil_i.prompt = "LBL_BILLIARD"
	bil_i.reach = 2.4
	bil_i.position = Vector3(cx + 3.0, 1.0, c.z + 1.9)
	bil_i.callback = func(): GameState.say("MSG_BILLIARD")
	o.add_child(bil_i)
	# Jukebox ORBIT 45 contro la parete destra, tra i due manifesti, fronte verso la sala; USE accende/cambia brano, musica 3D dal suo altoparlante
	var jbx: Node3D = preload("res://scripts/world/jukebox.gd").new()
	jbx.name = "Jukebox"
	jbx.position = Vector3(cx + rw / 2.0 - 0.36, 0.0, c.z - 0.6)
	jbx.rotation.y = -PI / 2.0
	o.add_child(jbx)
	_lab_solid(o, Vector3(cx + rw / 2.0 - 0.34, 0.75, c.z - 0.6), Vector3(0.6, 1.5, 0.9))
	room_pts["jukebox"] = [o, Vector3(cx + 6.4, 0.15, c.z - 0.6)]
	var bl := OmniLight3D.new()
	bl.light_color = Color(0.95, 1.0, 0.85)
	bl.light_energy = 1.2
	bl.omni_range = 4.5
	bl.shadow_enabled = false
	bl.position = Vector3(cx + 3.0, 2.3, c.z + 0.9)
	o.add_child(bl)
	# Flipper d'epoca contro la parete sinistra, fra le due locandine, fronte verso la sala
	var pin: Node3D = preload("res://scripts/world/pinball.gd").new()
	pin.name = "Flipper"
	pin.power_fn = func() -> bool: return station_power
	pin.position = Vector3(cx - rw / 2.0 + 0.77, 0.0, c.z - 0.7)
	pin.rotation.y = PI / 2.0
	o.add_child(pin)
	_lab_solid(o, Vector3(cx - rw / 2.0 + 0.77, 0.55, c.z - 0.7), Vector3(1.42, 1.1, 0.76))
	_lab_solid(o, Vector3(cx - rw / 2.0 + 0.17, 1.5, c.z - 0.7), Vector3(0.22, 0.8, 0.76))
	room_pts["flipper"] = [o, Vector3(cx - rw / 2.0 + 2.1, 0.15, c.z - 0.7)]
	# angolo salotto a sinistra del fronte: divano, poltrone, tavolino, lampada e TV
	var lx := cx - 5.5
	var lz := c.z + 3.7
	_prop(o, "sofa3_0", Vector3(lx, 0.0, lz), 0.0)
	_lab_solid(o, Vector3(lx, 0.45, lz), Vector3(2.1, 0.9, 0.9))
	await _yield("_arcade_room:7061")
	_prop(o, "armchair_1", Vector3(lx - 2.4, 0.0, lz - 0.6), -PI / 2.0)
	_lab_solid(o, Vector3(lx - 2.4, 0.45, lz - 0.6), Vector3(0.95, 0.9, 0.95))
	_prop(o, "armchair_0", Vector3(lx + 2.4, 0.0, lz - 0.6), PI / 2.0)
	_lab_solid(o, Vector3(lx + 2.4, 0.45, lz - 0.6), Vector3(0.95, 0.9, 0.95))
	_prop(o, "coffee_table", Vector3(lx, 0.0, lz - 1.3), 0.0)
	_prop(o, "floor_lamp", Vector3(lx - 1.6, 0.0, lz + 0.2), 0.0)
	_prop(o, "tv_cart", Vector3(lx, 0.0, lz - 3.2), PI)
	_lab_solid(o, Vector3(lx, 0.6, lz - 3.2), Vector3(0.8, 1.2, 0.5))
	var sl := OmniLight3D.new()
	sl.light_color = Color(1.0, 0.85, 0.55)
	sl.light_energy = 0.8
	sl.omni_range = 4.0
	sl.shadow_enabled = false
	sl.position = Vector3(lx - 1.6, 1.5, lz + 0.2)
	o.add_child(sl)
	var nl := OmniLight3D.new()
	nl.light_color = Color(0.7, 0.85, 1.0)
	nl.light_energy = 1.1
	nl.omni_range = 6.0
	nl.shadow_enabled = false
	await _yield("_arcade_room:7081")
	nl.position = Vector3(gx0 + 1.64, 2.7, zf + 1.3)
	o.add_child(nl)
	_label(o, "GAME ROOM", Vector3(gx0 + 1.64, 3.0, c.z - rd / 2.0 + 0.04), 0.0, 0.22, Color(0.95, 0.9, 0.6, 0.95), true)
	_label(o, "ARCADE - 5 RUBLES A GAME", Vector3(cx, 3.2, c.z - rd / 2.0 + 0.04), 0.0, 0.2, Color(0.95, 0.35, 0.2, 0.95), true)
	_label(o, "HIGH SCORES SAVED - NO REAL MONEY", Vector3(cx, 3.0, c.z - rd / 2.0 + 0.04), 0.0, 0.07, Color(0.9, 0.9, 0.85, 0.8))
	# luci d'ambiente colorate (nessuna ombra)
	for i in 3:
		var l := OmniLight3D.new()
		l.light_color = [Color(1.0, 0.3, 0.6), Color(0.3, 0.6, 1.0), Color(1.0, 0.7, 0.2)][i]
		l.light_energy = 0.9
		l.omni_range = 7.0
		l.shadow_enabled = false
		l.position = Vector3(cx - 5.5 + i * 5.5, 3.3, c.z)
		o.add_child(l)
	# barattolo di gettoni sul tavolino: 20 rubli una volta sola
	var jar := Interactable.new()
	jar.prompt = "LBL_ARCADE_TOKENS"
	jar.reach = 2.0
	jar.once = true
	jar.position = Vector3(cx + 6.5, 0.7, c.z + 2.4)
	await _yield("_arcade_room:7101")
	jar.callback = func():
		GameState.add_rubles(20)
		Sfx.play("pickup")
		GameState.say("MSG_ARCADE_TOKENS")
	o.add_child(jar)
	var jm := MeshInstance3D.new()
	jm.mesh = Shell.mesh("token_jar")
	var jmat := StandardMaterial3D.new()
	jmat.albedo_color = Color(0.9, 0.75, 0.3)
	jmat.metallic = 0.7
	jmat.roughness = 0.35
	jmat.emission_enabled = true
	jmat.emission = Color(0.9, 0.7, 0.2)
	jmat.emission_energy_multiplier = 0.5
	jm.material_override = jmat
	jm.position = jar.position
	await _yield("_arcade_room:7121")
	o.add_child(jm)

var post_levers: Array = []
var post_lamp_mat: StandardMaterial3D
var post_breaker := false
var post_feed := false

## Passi del quadro di emergenza del posto di controllo (0 interruttore generale, 1 alimentazione di linea); la spia diventa verde e il treno si accende
func _post_step(k: int) -> void:
	if station_power:
		GameState.say("MSG_POST_ALREADY")
		return
	if k == 0:
		if post_breaker:
			GameState.say("MSG_POST_BREAKER_DONE")
			return
		post_breaker = true
		Sfx.play("lever")
		GameState.say("MSG_POST_BREAKER")
		if post_levers.size() > 0:
			create_tween().tween_property(post_levers[0], "rotation:x", -0.7, 0.35)
		return
	if not post_breaker:
		Sfx.play("click", -6.0, 0.6)
		GameState.say("MSG_POST_FEED_DEAD")
		return
	if post_feed:
		return
	post_feed = true
	Sfx.play("lever")
	GameState.say("MSG_POST_FEED")
	if post_levers.size() > 1:
		create_tween().tween_property(post_levers[1], "rotation:x", -0.7, 0.35)
	if post_lamp_mat != null:
		post_lamp_mat.emission = Color(1.0, 0.65, 0.1)      # ambra: la linea si sta caricando
	var tw := create_tween()
	tw.tween_interval(1.6)
	tw.tween_callback(_post_power_on)

func _post_power_on() -> void:
	station_power = true
	post_breaker = true
	post_feed = true
	GameState.say("MSG_POST_POWER")
	Sfx.play("pickup")
	_post_lamp_green()
	if train_lamp != null:
		train_lamp.visible = true      # il treno si accende
	GameState.changed.emit()

func _post_lamp_green() -> void:
	if is_instance_valid(post_lamp):
		post_lamp.light_color = Color(0.3, 1.0, 0.4)
	if post_lamp_mat != null:
		post_lamp_mat.emission = Color(0.1, 1.0, 0.3)
		post_lamp_mat.albedo_color = Color(0.02, 0.3, 0.06)
	for i in post_levers.size():
		(post_levers[i] as Node3D).rotation.x = -0.7

func _control_post(o: Node3D, zc: float) -> void:
	var px0 := 64.0
	var px1 := 72.0
	var pz0 := zc - 3.4
	var pz1 := zc - 1.1
	room_pts["post"] = [o, Vector3(px0 + 4.0, 0.15, pz0 + 0.55)]
	var pb := PB.new()
	# Cabina (pedana, fiancate, tetto, cornici della vetrata) e banco sono un modello proprio (control_post.glb, tools/blender/control_post.py); qui restano solo i vetri
	_prop(o, "control_post", Vector3((px0 + px1) / 2.0, 0.0, (pz0 + pz1) / 2.0), 0.0)
	for gx in [[px0 + 0.05, px0 + 2.6], [px1 - 2.6, px1 - 0.05]]:
		pb.box(Vector3((float(gx[0]) + float(gx[1])) / 2.0, 1.57, pz0), Vector3(float(gx[1]) - float(gx[0]), 1.0, 0.03), "glass")
	# console lungo la parete nord: banco, schermi, leve, pulsanti
	var cz := pz1 - 0.55
	# schermi con cornice e vetro, pulsanti, levette e manometri sono ora la plancia a modello proprio (console_reactor.glb, tools/blender/console.py), accorciata a 5,6 m
	var cpm := _prop(o, "console_reactor", Vector3((px0 + px1) / 2.0, 0.0, cz + 0.45), PI)
	cpm.scale = Vector3(0.78, 1.0, 1.0)
	cpm.name = "PlanciaPosto"
	_prop(o, "swivel_chair_worn", Vector3(px0 + 2.2, 0.0, pz1 - 1.5), 0.3)      # pista H: sedia usurata, vinile strappato
	_prop(o, "cable_tray", Vector3((px0 + px1) / 2.0, 2.6, pz1 - 0.15), 0.0)      # pista H: canalina portacavi con fasci
	for si in 6:      # pista H: testo vero sugli schermi della plancia (prima erano riquadri piatti)
		_anim_screen(o, Vector3((px0 + px1) / 2.0 + (3.0 - float(si) * 1.2) * 0.78, 1.55, cz + 0.45 - 0.363), Vector2(0.655, 0.44), PI, si % 3, [0.0, 0.0, 0.0][si % 3], Color(1, 1, 1))
	await _yield("_control_post:7201")
	_prop(o, "cable_cover", Vector3(px0 + 1.2, 0.0, pz1 - 0.9), 1.57)
	_lab_solid(o, Vector3((px0 + px1) / 2.0, 0.55, cz), Vector3(5.6, 1.1, 0.8))
	# tre persone rimaste al posto: una accasciata sulla sedia, una distesa coperta da un telo, una appoggiata alla parete laterale
	var bx := px0 + 2.2
	# i tre corpi a scatole sono sostituiti dai modelli della libreria cadaveri (bodies.py): uno prono davanti alla console, uno supino, uno in camice
	var tz := pz0 + 0.9
	_corpse_cad(o, Vector3(bx, 0.0, pz1 - 1.75), 0.4, "sovietico_prono")
	_corpse_cad(o, Vector3(px1 - 2.0, 0.0, tz), PI / 2.0, "operaio_gas")
	_corpse_cad(o, Vector3(px1 - 0.42, 0.0, pz0 + 1.6), PI / 2.0, "capoturno_parete")      # Seduto con la schiena alla fiancata (spostato di 0,5 m verso la parete)
	_lab_solid(o, Vector3(bx, 0.7, pz1 - 1.5), Vector3(0.7, 1.3, 0.7))
	o.add_child(pb.build("PostoControllo"))
	_label(o, "CONTROL POST", Vector3((px0 + px1) / 2.0, 2.45, pz0 - 0.04), PI, 0.18, Color(0.93, 0.9, 0.78, 0.92))
	_label(o, "ПОСТ УПРАВЛЕНИЯ", Vector3((px0 + px1) / 2.0, 2.2, pz0 - 0.04), PI, 0.1, Color(0.85, 0.8, 0.2, 0.85))
	# lampada della cabina (rossa finche' manca la corrente di emergenza, poi verde)
	post_lamp = OmniLight3D.new()
	post_lamp.light_color = Color(1.0, 0.2, 0.12)
	post_lamp.light_energy = 0.8
	post_lamp.omni_range = 6.0
	post_lamp.shadow_enabled = false
	post_lamp.position = Vector3((px0 + px1) / 2.0, 2.6, (pz0 + pz1) / 2.0)
	await _yield("_control_post:7221")
	o.add_child(post_lamp)
	# Quadro di emergenza sul banco, sequenza in tre passi: interruttore generale, alimentazione di linea, spia verde (poi il treno si accende)
	var qx := px0 + 3.4
	var qy := 1.16
	var qz := cz - 0.12
	var qb := PB.new()
	# Pannello chiaro (grigio salvia) con cornice scura e fascia gialla, cosi leve, spia e scritte si leggono sul banco scuro
	qb.box(Vector3(qx, qy, qz), Vector3(1.7, 0.05, 0.46), "paper")
	qb.box(Vector3(qx, qy + 0.28, qz + 0.2), Vector3(1.7, 0.56, 0.04), "dark")
	qb.box(Vector3(qx, qy + 0.28, qz + 0.178), Vector3(1.62, 0.5, 0.012), "paper")
	qb.box(Vector3(qx, qy + 0.535, qz + 0.17), Vector3(1.62, 0.025, 0.012), "yellow")
	o.add_child(qb.build("QuadroEmergenza"))
	var q_light := OmniLight3D.new()      # luce propria del quadro: leggibile anche a torcia spenta
	q_light.light_color = Color(1.0, 0.93, 0.8)
	q_light.light_energy = 0.9
	q_light.omni_range = 1.6
	q_light.shadow_enabled = false
	q_light.position = Vector3(qx, qy + 0.75, qz - 0.35)
	o.add_child(q_light)
	var q_mat := StandardMaterial3D.new()
	await _yield("_control_post:7241")
	q_mat.albedo_color = Color(0.75, 0.7, 0.1)
	q_mat.metallic = 0.5
	q_mat.roughness = 0.5
	post_levers.clear()
	for li_ in 2:
		var lv := Node3D.new()
		lv.name = "LevaQuadro%d" % li_
		lv.position = Vector3(qx + 0.5 - float(li_) * 0.5, qy + 0.03, qz)      # Letti da chi sta al banco, da sinistra a destra: MAIN BREAKER, LINE FEED, STATUS
		lv.add_child((load("res://assets/models/props/post_lever.glb") as PackedScene).instantiate())      # Leva con pomello rosso, modello proprio (tools/blender/post_lever.py)
		lv.rotation.x = 0.7      # leva in basso verso l'operatore = aperta (spenta)
		o.add_child(lv)
		post_levers.append(lv)
	await _yield("_control_post:7270")
	var lamp_m := (load("res://assets/models/props/post_lamp.glb") as PackedScene).instantiate() as Node3D      # Spia con ghiera e gabbia, modello proprio
	post_lamp_mat = StandardMaterial3D.new()
	post_lamp_mat.albedo_color = Color(0.3, 0.02, 0.02)
	post_lamp_mat.emission_enabled = true
	post_lamp_mat.emission = Color(1.0, 0.1, 0.05)
	post_lamp_mat.emission_energy_multiplier = 2.0
	for lg in lamp_m.find_children("*glass*", "MeshInstance3D", true, false):
		(lg as MeshInstance3D).material_override = post_lamp_mat
	lamp_m.position = Vector3(qx - 0.5, qy + 0.12, qz)
	lamp_m.name = "SpiaQuadro"
	o.add_child(lamp_m)
	for tl in [["MAIN BREAKER", 0.5], ["LINE FEED", 0.0], ["STATUS", -0.5]]:
		var t3 := Label3D.new()
		t3.text = String(tl[0])
		t3.font_size = 28
		t3.pixel_size = 0.0021
		t3.modulate = Color(0.06, 0.05, 0.04)      # Inchiostro scuro sul pannello chiaro, davanti alla piastra (prima era dietro la faccia e non si vedeva)
		t3.outline_size = 0
		t3.position = Vector3(qx + float(tl[1]), qy + 0.42, qz + 0.168)
		t3.rotation.y = PI
		o.add_child(t3)
	await _yield("_control_post:7294")
	var bi := Interactable.new()
	bi.prompt = "LBL_POST_BREAKER"
	bi.reach = 2.2
	bi.position = Vector3(qx + 0.5, 1.25, qz - 0.55)
	bi.callback = func(): _post_step(0)
	o.add_child(bi)
	var fi := Interactable.new()
	fi.prompt = "LBL_POST_FEED"
	fi.reach = 2.2
	fi.position = Vector3(qx, 1.25, qz - 0.55)
	fi.callback = func(): _post_step(1)
	o.add_child(fi)
	# registro di servizio sul banco
	var li := Interactable.new()
	li.prompt = "LBL_POST_LOG"
	li.reach = 2.4
	li.position = Vector3(px0 + 1.0, 1.2, cz - 0.7)
	li.callback = func():
		GameState.say("MSG_POST_LOG")
		Sfx.play("note")
	await _yield("_control_post:7314")
	o.add_child(li)

## data center (x 48..60, z da zc+1 a zc+11): file di server con led, armadi con nastri, terminali, luci d'emergenza; leggendo i terminali si recuperano i dati
func _build_datacenter(o: Node3D, _xb: float, zc: float, wall_m: Material, floor_m: Material) -> void:
	var dx0 := 48.0
	var dx1 := 60.0
	var dcz := zc + 6.0
	dc_c = Vector3((dx0 + dx1) / 2.0 + DC_SHIFT, 1.5, dcz)
	var dcn := Node3D.new()
	dcn.name = "DataCenterSpostato"
	await _yield("_build_datacenter+:7417")
	dcn.position.x = DC_SHIFT
	o.add_child(dcn)
	o = dcn
	_lab_shell(o, Vector3((dx0 + dx1) / 2.0, 0, dcz), Vector3(dx1 - dx0, 3.6, 10.0), wall_m, floor_m, 76, 1)
	var wm := MB.new(77)
	wm.box(Transform3D(Basis.IDENTITY, Vector3(dx0 - 0.1, 1.8, zc + 7.2)), Vector3(0.2, 3.6, 7.6))
	wm.box(Transform3D(Basis.IDENTITY, Vector3(dx0 - 0.1, 3.2, zc + 2.2)), Vector3(0.2, 0.8, 2.4))
	await _yield("_build_datacenter+:7424")
	o.add_child(MB.instance(wm.commit(wall_m), "PareteDataCenter"))
	trim.face(o, Vector3(dx0, 0, zc + 3.4), Vector3(dx0, 0, zc + 11.0), Vector3.RIGHT, 3.6, true, false)
	trim.face(o, Vector3(dx0, 0, zc + 1.0), Vector3(dx0, 0, zc + 11.0), Vector3.RIGHT, 3.6, false)
	_lab_solid(o, Vector3(dx0 - 0.1, 1.8, zc + 7.2), Vector3(0.2, 3.6, 7.6))
	_dc_glass_door(o, Vector3(dx0 - 0.1, 0.0, zc + 2.2))
	var pb := PB.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1992
	await _yield("_build_datacenter:7337")
	room_pts["dc"] = [o, Vector3(dx0 + 2.0, 0.15, zc + 5.9)]
	room_pts["dc2"] = [o, Vector3(dx1 - 3.5, 0.15, zc + 5.9)]
	_programmers_console(o, Vector3(dx1 - 0.55, 0.0, zc + 9.7))
	# manifesti pubblicitari EternityDB in stile retro: ad altezza occhi (1,85 m) sulle pareti nord e sud, mai su porte, console o punti interattivi
	var dz0 := zc + 1.0
	var dz1 := zc + 11.0
	await _yield("_build_datacenter+:7437")
	for pd in [["poster_eternitydb_02_retro", dx0 + 3.2, dz0 + 0.12, 0.0, 1.45, 0.03], ["poster_eternitydb_03_retro80", dx0 + 6.4, dz0 + 0.12, 0.0, 1.45, -0.04],
			["poster_eternitydb_02_retro", dx0 + 9.4, dz0 + 0.12, 0.0, 1.35, 0.05], ["poster_eternitydb_03_retro80", dx0 + 4.4, dz1 - 0.12, PI, 1.45, -0.03],
			["poster_eternitydb_02_retro", dx0 + 8.0, dz1 - 0.12, PI, 1.4, 0.04]]:
		_poster(o, pd[0], Vector3(pd[1], 1.85, pd[2]), pd[3], pd[4], pd[5], "frame", 0.82)      # ad altezza occhi (era 2.85); le pareti nord e sud del CED non hanno armadi
	# due file di armadi server lungo x, con porta frontale e led
	for row in 2:
		var rz := zc + 4.4 + row * 3.4
		for k in 8:
			var rxp := dx0 + 1.6 + k * 1.2
			_prop(o, "rack_server_%d" % ((k + row) % 3), Vector3(rxp, 0.0, rz), 0.0 if row == 0 else PI)
		_lab_solid(o, Vector3(dx0 + 1.6 + 3.5 * 1.2 + 0.0, 1.05, rz), Vector3(8 * 1.2, 2.1, 0.95))
	# armadi dei nastri magnetici sulla parete di fondo, due aperti con bobine
	await _yield("_build_datacenter+:7449")
	for k in 5:
		_prop(o, "tape_cabinet", Vector3(dx1 - 0.45, 0.0, zc + 2.3 + k * 1.7), -PI / 2.0)
		for rs in [-0.25, 0.25]:      # bobine del nastro: nodi separati che girano (piu' veloce la bobina piccola)
			var reel := Node3D.new()
			reel.position = Vector3(dx1 - 0.8, 1.5, zc + 2.3 + k * 1.7 + rs)
			var rp := PB.new()
			rp.cyl(Vector3.ZERO, 0.18, 0.05, "dark", Vector3(0, 0, PI / 2))
			rp.cyl(Vector3(-0.03, 0, 0), 0.05, 0.03, "steel", Vector3(0, 0, PI / 2), 8)
			for sp in 3:
				rp.box(Vector3(-0.03, 0, 0), Vector3(0.02, 0.32, 0.03), "steel", Vector3(float(sp) * PI / 3.0, 0, 0))
			reel.add_child(rp.build("Bobina"))
			o.add_child(reel)
			scr_spin.append([reel, 2.2 + 0.7 * float((k + int(rs * 4.0)) % 3) if k % 2 == 0 else 0.0])
		pb.box(Vector3(dx1 - 0.15, 1.15, zc + 2.3 + k * 1.7), Vector3(0.04, 0.06, 0.5), "screen_g" if k % 2 == 0 else "screen_r")
	await _yield("_build_datacenter:7369")
	_lab_solid(o, Vector3(dx1 - 0.45, 1.0, zc + 6.2), Vector3(0.7, 2.0, 9.0))
	# terminali (tre scrivanie con monitor) vicino all'ingresso
	for tk in 2:
		var tzz := zc + 2.8 + tk * 1.6
		_prop(o, "crt_desk", Vector3(dx0 + 3.0, 0.0, tzz), PI / 2.0)      # scrivania, CRT, tastiera, cassettiera e fogli: modello proprio (tools/blender/crt_desk.py)
		_anim_screen(o, Vector3(dx0 + 3.045, 0.96, tzz), Vector2(0.27, 0.2), PI / 2.0, 0 if tk == 0 else 2, 0.1 + 0.05 * float(tk), Color(0.9, 1.0, 0.9))
		# fuga in fretta: sedia rovesciata e fogli a terra
		pb.box(Vector3(dx0 + 3.8, 0.12, tzz + 0.4), Vector3(0.45, 0.06, 0.45), "dark", Vector3(1.2, 0.3 * tk, 0.4))
		for fk in 4:
			pb.box(Vector3(dx0 + 2.0 + fk * 0.4, 0.012, tzz + rng.randf_range(-0.8, 0.8)), Vector3(0.21, 0.006, 0.3), "paper", Vector3(0, rng.randf() * TAU, 0))
	await _yield("_build_datacenter+:7474")
	_lab_solid(o, Vector3(dx0 + 3.0, 0.4, zc + 3.6), Vector3(0.9, 0.8, 2.6))
	for wk in 2:      # due grandi schermi di stato sopra gli armadi dei nastri
		var wz := zc + 3.8 + float(wk) * 4.6
		pb.box(Vector3(dx1 - 0.12, 2.5, wz), Vector3(0.14, 0.7, 1.3), "dark")
		_anim_screen(o, Vector3(dx1 - 0.2, 2.5, wz), Vector2(1.18, 0.58), -PI / 2.0, 1 + wk, 0.05)
	o.add_child(pb.build("DataCenter"))
	_label(o, "DATA CENTER - AUTHORISED PERSONNEL ONLY", Vector3(dx0 + 0.02, 2.7, zc + 6.5), PI / 2, 0.08, Color(0.9, 0.9, 0.85, 0.9))
	await _yield("_build_datacenter+:7481")
	_label(o, "ВЫЧИСЛИТЕЛЬНЫЙ ЦЕНТР", Vector3(dx1 - 0.02, 2.6, zc + 6.5), -PI / 2, 0.16, Color(0.85, 0.8, 0.2, 0.85), true)
	_label(o, "ALL DATA: BACKUP TAPES 1970-1992", Vector3(dx1 - 0.02, 2.3, zc + 6.5), -PI / 2, 0.08, Color(0.9, 0.9, 0.85, 0.9))
	# luci d'emergenza rosse e un neon bianco che funziona col generatore
	await _yield("_build_datacenter:7389")
	for lp in [[dx0 + 3.0, zc + 3.0], [dx0 + 8.0, zc + 8.0]]:
		var el := OmniLight3D.new()
		el.light_color = Color(1.0, 0.5, 0.35)      # Meno marrone sulle pareti
		el.light_energy = 0.65
		el.omni_range = 8.0
		el.shadow_enabled = false
		el.position = Vector3(float(lp[0]), 3.2, float(lp[1]))
		o.add_child(el)
	await _yield("_build_datacenter+:7493")
	_room_neon(o, Vector3(dx0 + 6.0, 3.4, dcz), true, 1.4)
	# i terminali: ogni lettura mostra una riga del registro (cronologia degli esperimenti e dell'incidente), l'ultima completa il recupero dei dati
	var it := Interactable.new()
	it.prompt = "LBL_DC_TERMINAL"
	it.reach = 2.2
	it.position = Vector3(dx0 + 2.6, 1.0, zc + 3.6)
	it.callback = func():
		var ids := ["MSG_DC_1", "MSG_DC_2", "MSG_DC_3", "MSG_DC_4", "MSG_DC_5"]
		GameState.say(ids[mini(dc_log_i, ids.size() - 1)])
		dc_log_i += 1
		if dc_log_i >= ids.size():
			Objectives.lead("reactorline")      # L'ultimo log indica la linea dell'energia
		Sfx.play("note")
		if dc_log_i >= ids.size() and not data_recovered:
			data_recovered = true
			GameState.score += 100
			GameState.changed.emit()
			GameState.say("MSG_DC_DONE")
	o.add_child(it)


## aeratore a soffitto con filo di fumo verde tossico
func _vent(parent: Node3D, av: Vector3) -> void:
	var ap := PB.new()
	ap.rcyl(av + Vector3(0, -0.06, 0), 0.4, 0.12, "dark", 1, 0.01, 16)
	ap.rcyl(av + Vector3(0, -0.13, 0), 0.34, 0.03, "grey", 1, 0.005, 16)
	for gk in range(-3, 4):
		ap.rbox(av + Vector3(gk * 0.08, -0.16, 0), Vector3(0.025, 0.02, 0.56), 0.003, "dark")
	parent.add_child(ap.build("Aeratore"))
	var ag := CPUParticles3D.new()
	ag.name = "FumoAeratore"
	ag.amount = 9
	ag.lifetime = 5.0
	ag.preprocess = 5.0
	ag.position = av + Vector3(0, -0.2, 0)
	ag.direction = Vector3(0.15, -1.0, 0.1)
	ag.spread = 28.0
	ag.initial_velocity_min = 0.12
	ag.initial_velocity_max = 0.3
	ag.gravity = Vector3(0, -0.04, 0)
	ag.scale_amount_min = 0.5
	ag.scale_amount_max = 0.9
	var agc := Curve.new()
	agc.add_point(Vector2(0, 0.4))
	agc.add_point(Vector2(1, 1.8))
	ag.scale_amount_curve = agc
	var agr := Gradient.new()
	agr.offsets = PackedFloat32Array([0.0, 0.25, 0.7, 1.0])
	agr.colors = PackedColorArray([Color(0.4, 1.0, 0.3, 0.0), Color(0.4, 1.0, 0.3, 0.4), Color(0.3, 0.9, 0.25, 0.25), Color(0.3, 0.8, 0.2, 0.0)])
	ag.color_ramp = agr
	var aq := QuadMesh.new()
	aq.size = Vector2(1.0, 1.0)
	ag.mesh = aq
	var am := StandardMaterial3D.new()
	am.albedo_texture = ExplosiveBarrel._puff_tex()
	am.vertex_color_use_as_albedo = true
	am.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	am.billboard_keep_scale = true
	am.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	am.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	am.cull_mode = BaseMaterial3D.CULL_DISABLED
	ag.material_override = am
	parent.add_child(ag)

## aeratore basso a parete con la griglia staccata appoggiata a terra e vapori verdi che escono nel corridoio (yaw 0 = rivolto verso +z)
func _wall_vent(parent: Node3D, pos: Vector3, yaw: float) -> void:
	var n := Node3D.new()
	n.name = "AeratoreParete"
	n.position = pos
	n.rotation.y = yaw
	parent.add_child(n)
	var vp := PB.new()
	vp.rbox(Vector3(0, 0.45, 0.04), Vector3(0.9, 0.7, 0.08), 0.01, "dark")
	vp.rbox(Vector3(0, 0.45, 0.085), Vector3(0.76, 0.56, 0.02), 0.005, "dark")
	for k in 4:
		vp.rbox(Vector3(0, 0.25 + k * 0.13, 0.065), Vector3(0.74, 0.02, 0.03), 0.003, "steel")
	for cx in [-0.41, 0.41]:
		vp.rbox(Vector3(cx, 0.45, 0.09), Vector3(0.05, 0.72, 0.03), 0.004, "steel")
	vp.rbox(Vector3(0, 0.82, 0.09), Vector3(0.9, 0.05, 0.03), 0.004, "steel")
	vp.rbox(Vector3(0, 0.08, 0.09), Vector3(0.9, 0.05, 0.03), 0.004, "steel")
	# griglia staccata, appoggiata alla parete a sinistra con un angolo storto, viti penzolanti
	vp.rbox(Vector3(-0.85, 0.4, 0.3), Vector3(0.72, 0.58, 0.03), 0.004, "steel", Vector3(-0.35, 0.5, 0.15))
	for k in 4:
		vp.rbox(Vector3(-0.85, 0.2 + k * 0.12, 0.31), Vector3(0.66, 0.02, 0.02), 0.002, "dark", Vector3(-0.35, 0.5, 0.15))
	vp.rbox(Vector3(-0.35, 0.03, 0.2), Vector3(0.03, 0.03, 0.03), 0.005, "steel")
	vp.rbox(Vector3(0.1, 0.02, 0.45), Vector3(0.03, 0.03, 0.03), 0.005, "steel")
	n.add_child(vp.build("BocchettaAperta"))
	var ag := CPUParticles3D.new()
	ag.name = "VaporiAeratore"
	ag.amount = 16
	ag.lifetime = 4.5
	ag.preprocess = 4.5
	ag.position = Vector3(0, 0.45, 0.15)
	ag.direction = Vector3(0, 0.35, 1.0)
	ag.spread = 24.0
	ag.initial_velocity_min = 0.2
	ag.initial_velocity_max = 0.5
	ag.gravity = Vector3(0, 0.06, 0)
	ag.scale_amount_min = 0.5
	ag.scale_amount_max = 0.9
	var agc := Curve.new()
	agc.add_point(Vector2(0, 0.4))
	agc.add_point(Vector2(1, 2.2))
	ag.scale_amount_curve = agc
	var agr := Gradient.new()
	agr.offsets = PackedFloat32Array([0.0, 0.2, 0.7, 1.0])
	agr.colors = PackedColorArray([Color(0.4, 1.0, 0.3, 0.0), Color(0.4, 1.0, 0.3, 0.5), Color(0.3, 0.9, 0.25, 0.3), Color(0.3, 0.8, 0.2, 0.0)])
	ag.color_ramp = agr
	var aq := QuadMesh.new()
	aq.size = Vector2(1.0, 1.0)
	ag.mesh = aq
	var am := StandardMaterial3D.new()
	am.albedo_texture = ExplosiveBarrel._puff_tex()
	am.vertex_color_use_as_albedo = true
	am.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	am.billboard_keep_scale = true
	am.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	am.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	am.cull_mode = BaseMaterial3D.CULL_DISABLED
	ag.material_override = am
	n.add_child(ag)
	var gl := OmniLight3D.new()
	gl.light_color = Color(0.3, 1.0, 0.3)
	gl.light_energy = 0.35
	gl.omni_range = 2.5
	gl.position = Vector3(0, 0.5, 0.4)
	n.add_child(gl)

## carrello d'acciaio con quattro bidoni colorati sopra
func _cart(parent: Node3D, at: Vector3) -> void:
	var c := PB.new()
	_prop(parent, "cart_base_b", at, 0.0)      # carrello: modello proprio (tools/blender/cart_base.py)
	var cols := ["red", "yellow", "blue", "olive"]
	var k := 0
	for bx in [-0.21, 0.21]:
		for bz in [-0.38, 0.38]:
			var bc: String = cols[k]
			k += 1
			c.rcyl(at + Vector3(bx, 0.35 + 0.32, bz), 0.19, 0.64, bc, 1, 0.02, 14)
			c.rcyl(at + Vector3(bx, 0.35 + 0.64, bz), 0.2, 0.03, "dark", 1, 0.005, 14)
			c.rcyl(at + Vector3(bx, 0.35 + 0.25, bz), 0.2, 0.03, "dark", 1, 0.005, 14)
			c.rcyl(at + Vector3(bx, 0.35 + 0.45, bz), 0.2, 0.03, "dark", 1, 0.005, 14)
	parent.add_child(c.build("CarrelloBidoni"))
	_lab_solid(parent, at + Vector3(0, 0.6, 0), Vector3(0.95, 1.2, 1.55))

## stanze della mappa del complesso: [testo, x, y, w, h, tipo]
const MAP_ROOMS := [
	["ТУННЕЛЬ B", 60, 470, 400, 22, 0], ["ВОРОТА", 352, 436, 64, 28, 1],
	["ЗАЛ 1", 300, 300, 168, 130, 2], ["ШАХТА", 60, 330, 90, 80, 3],
	["ЗАЛ 2", 310, 170, 148, 100, 2], ["ЗАЛ 3", 170, 190, 110, 60, 2], ["ЗАЛ 4", 490, 190, 120, 60, 2],
	["ЛАБ 1", 320, 60, 128, 80, 4], ["ЛАБ 2", 150, 60, 130, 80, 4], ["ЛАБ 3", 480, 60, 130, 80, 4],
	["ЦОД", 684, 140, 76, 66, 5], ["ХОЛЛ", 606, 196, 40, 24, 2], ["СТАНЦИЯ", 692, 214, 68, 52, 4], ["LAB 2 - SEALED", 396, 146, 100, 22, 4]]
const MAP_CORR := [[378, 270, 12, 30], [378, 140, 12, 30], [280, 212, 30, 10], [458, 212, 32, 10], [280, 94, 40, 10], [448, 94, 32, 10], [100, 410, 10, 60], [380, 430, 10, 6], [150, 360, 150, 10], [646, 210, 46, 8], [646, 196, 38, 8]]

## Porta della sala giochi in coordinate del convoglio (marcatore sulla mappa)
func arcade_map_pos() -> Vector3:
	var st := find_child("InsegnaGiochiPorta", true, false) as Node3D
	return to_local(st.global_position) if st != null else Vector3.ZERO

## posizione approssimata del giocatore sulla mappa del complesso (pixel 768x512), da coordinate locali del convoglio
static func map_px_of(l: Vector3) -> Vector2:
	if l.z > -45.4:
		return Vector2(clampf(384.0 + l.x * 14.0, 60.0, 460.0), 470.0)
	if l.z > -68.5:
		return Vector2(384.0 + l.x * 14.0, remap(l.z, -45.4, -68.5, 436.0, 300.0))
	var y := remap(l.z, -69.0, -81.0, 270.0, 170.0)
	if l.z < -81.0:
		y = remap(l.z, -81.0, -101.0, 170.0, 142.0) if l.z >= -101.0 else remap(l.z, -101.0, -110.0, 142.0, 70.0)
	if l.x > 40.0:
		return Vector2(clampf(644.0 + (l.x - 40.0) * 2.4, 644.0, 764.0), 190.0 + clampf((-l.z - 69.0) * 3.0, -50.0, 80.0))
	if l.x > 32.0:
		return Vector2(490.0 + (l.x - 5.2) * 4.4, 190.0 + clampf((-l.z - 69.0) * 3.0, 0.0, 40.0))
	if l.x > 5.2:
		return Vector2(490.0 + (l.x - 5.2) * 4.4, 190.0 + clampf(-l.z - 69.0, 0.0, 12.0) * 2.5)
	if l.x < -5.2:
		return Vector2(170.0 + (l.x + 9.0) * 25.0, 220.0)
	return Vector2(384.0 + l.x * 14.0, y)

static func _map_px_world(px: float, py: float) -> Vector2:
	return Vector2((px / 768.0 - 0.5) * 3.0, (0.5 - py / 512.0) * 2.0)

## mappa del complesso sotterraneo 768x512: carta tecnica color seppia, griglia, locali per funzione, corridoi, pozzo, percorso rosso, bussola e scala
static var _cmap_cache: ImageTexture
static func _complex_map_tex() -> ImageTexture:
	if _cmap_cache != null:
		return _cmap_cache
	var w := 768
	var h := 512
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var fn := FastNoiseLite.new()
	fn.seed = 70
	fn.frequency = 0.02
	var fn2 := FastNoiseLite.new()
	fn2.seed = 5
	fn2.frequency = 0.5
	for y in h:
		for x in w:
			var n := fn.get_noise_2d(x, y) * 0.07 + fn2.get_noise_2d(x, y) * 0.02
			var ed := minf(minf(x, w - 1 - x), minf(y, h - 1 - y))
			var burn := clampf(1.0 - ed / 40.0, 0.0, 1.0) * 0.18
			img.set_pixel(x, y, Color(0.80 + n - burn, 0.75 + n - burn, 0.58 + n - burn * 1.2))
	var ink := Color(0.1, 0.16, 0.36)
	for gx in range(0, w, 32):
		img.fill_rect(Rect2i(gx, 0, 1, h), Color(0.62, 0.62, 0.55))
	for gy in range(0, h, 32):
		img.fill_rect(Rect2i(0, gy, w, 1), Color(0.62, 0.62, 0.55))
	for t in 3:
		img.fill_rect(Rect2i(14 + t, 14 + t, w - 28 - t * 2, 1), ink)
		img.fill_rect(Rect2i(14 + t, h - 15 - t, w - 28 - t * 2, 1), ink)
		img.fill_rect(Rect2i(14 + t, 14 + t, 1, h - 28 - t * 2), ink)
		img.fill_rect(Rect2i(w - 15 - t, 14 + t, 1, h - 28 - t * 2), ink)
	var fills := [Color(0.62, 0.64, 0.66), Color(0.9, 0.8, 0.4), Color(0.72, 0.8, 0.9), Color(0.82, 0.72, 0.55), Color(0.78, 0.9, 0.75), Color(0.9, 0.62, 0.55)]
	for c in MAP_CORR:
		img.fill_rect(Rect2i(int(c[0]), int(c[1]), int(c[2]), int(c[3])), Color(0.45, 0.47, 0.55))
	for r in MAP_ROOMS:
		var rr := Rect2i(int(r[1]), int(r[2]), int(r[3]), int(r[4]))
		var fc: Color = fills[int(r[5])]
		img.fill_rect(rr, fc)
		if int(r[5]) != 0:
			for hy in range(rr.position.y + 4, rr.position.y + rr.size.y - 2, 6):
				img.fill_rect(Rect2i(rr.position.x + 3, hy, rr.size.x - 6, 1), fc.darkened(0.08))
		for t in 2:
			img.fill_rect(Rect2i(rr.position.x + t, rr.position.y + t, rr.size.x - t * 2, 1), ink)
			img.fill_rect(Rect2i(rr.position.x + t, rr.position.y + rr.size.y - 1 - t, rr.size.x - t * 2, 1), ink)
			img.fill_rect(Rect2i(rr.position.x + t, rr.position.y + t, 1, rr.size.y - t * 2), ink)
			img.fill_rect(Rect2i(rr.position.x + rr.size.x - 1 - t, rr.position.y + t, 1, rr.size.y - t * 2), ink)
	for y in range(340, 400):
		for x in range(70, 140):
			var d := Vector2(x - 105.0, y - 370.0).length()
			if d < 24.0 and d > 20.0:
				img.set_pixel(x, y, ink)
	for k in range(-17, 18):
		img.fill_rect(Rect2i(105 + k, 370 + k, 2, 2), ink)
		img.fill_rect(Rect2i(105 + k, 370 - k, 2, 2), ink)
	for y in range(100, 190):
		for x in range(650, 730):
			var d2 := Vector2(x - 690.0, y - 150.0).length()
			if absf(d2 - 32.0) < 1.5 or absf(d2 - 20.0) < 1.5 or absf(d2 - 8.0) < 2.0:
				img.set_pixel(x, y, Color(0.6, 0.1, 0.06))
	var red := Color(0.72, 0.08, 0.06)
	for yy in range(150, 470, 14):
		img.fill_rect(Rect2i(383, yy, 3, 9), red)
	for k in range(0, 14):
		img.fill_rect(Rect2i(384 - k, 150 + k, 3, 3), red)
		img.fill_rect(Rect2i(384 + k, 150 + k, 3, 3), red)
	for y in range(80, 124):
		for x in range(364, 408):
			var v := Vector2(x - 386.0, y - 104.0)
			var ang := atan2(v.y, v.x) + PI / 2.0
			var sr := 20.0 * (0.45 + 0.55 * pow(absf(cos(ang * 2.5)), 3.0))
			if v.length() < sr:
				img.set_pixel(x, y, red)
	for k in range(0, 40):
		img.fill_rect(Rect2i(716 - k / 8, 440 + k, 1 + k / 4, 1), ink)
	img.fill_rect(Rect2i(40, 40, 120, 3), ink)
	for k in 5:
		img.fill_rect(Rect2i(40 + k * 30, 36, 2, 11), ink)
	_cmap_cache = ImageTexture.create_from_image(img)
	return _cmap_cache

## segmento tondeggiante (capsula) da a a b: braccia, gambe, busto del cadavere
static func _capsule(parent: Node3D, a: Vector3, b: Vector3, r: float, mat: Material, widen := 1.0) -> void:
	var mi := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = r
	cm.height = a.distance_to(b) + 2.0 * r
	cm.radial_segments = 10
	cm.rings = 4
	mi.mesh = cm
	mi.material_override = mat
	var dir := (b - a).normalized()
	var bs := Basis(Quaternion(Vector3.UP, dir))
	mi.transform = Transform3D(bs.scaled(Vector3(widen, 1.0, 1.0)) if widen != 1.0 else bs, (a + b) * 0.5)
	parent.add_child(mi)

static func _ball(parent: Node3D, p: Vector3, r: float, mat: Material, sc := Vector3.ONE) -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 12
	sm.rings = 6
	mi.mesh = sm
	mi.material_override = mat
	mi.position = p
	mi.scale = sc
	parent.add_child(mi)

## trama di crepe sottili sul vetro (linee ramificate che partono da un punto d'urto)
static func _crack_tex(seed_v: int) -> ImageTexture:
	var img := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var org := Vector2(rng.randf_range(70, 190), rng.randf_range(60, 190))
	for k in 9:
		var a := float(k) * TAU / 9.0 + rng.randf_range(-0.25, 0.25)
		var p := org
		var ln := rng.randf_range(60, 130)
		var st := 0.0
		while st < ln:
			a += rng.randf_range(-0.22, 0.22)
			var q := p + Vector2(cos(a), sin(a)) * 4.0
			for t in 4:
				var pp := p.lerp(q, float(t) / 4.0)
				var ix := int(pp.x)
				var iy := int(pp.y)
				if ix > 0 and iy > 0 and ix < 255 and iy < 255:
					img.set_pixel(ix, iy, Color(0.95, 0.97, 1.0, 0.95))
					if st < ln * 0.4:
						img.set_pixel(ix + 1, iy, Color(0.9, 0.95, 1.0, 0.5))
			p = q
			st += 4.0
			if rng.randf() < 0.07 and st < ln * 0.7:      # ramo secondario
				var a2 := a + rng.randf_range(-1.0, 1.0)
				var p2 := p
				for u in 10:
					p2 += Vector2(cos(a2), sin(a2)) * 4.0
					a2 += rng.randf_range(-0.3, 0.3)
					if p2.x > 0 and p2.y > 0 and p2.x < 255 and p2.y < 255:
						img.set_pixel(int(p2.x), int(p2.y), Color(0.95, 0.97, 1.0, 0.8))
	return ImageTexture.create_from_image(img)

## contenitore stagno da laboratorio (piccolo, caduto e incrinato): telaio d'acciaio, vetro con crepe e schegge, fluido magenta emissivo, coperchio con bulloni, fluido colato a terra
func _pink_tank(parent: Node3D, at: Vector3) -> void:
	var root := Node3D.new()
	root.name = "ContenitoreStagnoRosa"
	root.position = at
	root.rotation.y = 0.4
	parent.add_child(root)
	var sc := 0.62                                 # contenitore piu' piccolo
	var tp := PB.new()
	var hw := 0.5 * sc
	tp.box(Vector3(0, 0.03, 0), Vector3(1.0 * sc + 0.1, 0.06, 1.0 * sc + 0.1), "steel")
	tp.box(Vector3(0, 0.075, 0), Vector3(1.0 * sc, 0.03, 1.0 * sc), "dark")
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			tp.box(Vector3(sx * hw, 0.04 + 0.5 * sc, sz * hw), Vector3(0.045, 1.0 * sc, 0.045), "steel")
	var top_y := 0.04 + 1.0 * sc
	tp.box(Vector3(0, top_y + 0.035, 0), Vector3(1.0 * sc + 0.1, 0.07, 1.0 * sc + 0.1), "steel")
	tp.box(Vector3(0, top_y - 0.005, 0), Vector3(1.0 * sc, 0.02, 1.0 * sc), "dark")
	for k in 8:
		var ba := float(k) * TAU / 8.0
		tp.cyl(Vector3(cos(ba) * hw * 0.82, top_y + 0.08, sin(ba) * hw * 0.82), 0.018, 0.02, "dark", Vector3.ZERO, 6)
	await _yield("_pink_tank:7734")
	tp.cyl(Vector3(0.0, top_y + 0.12, 0.0), 0.04, 0.09, "steel", Vector3.ZERO, 12)
	tp.box(Vector3(0.0, top_y + 0.18, 0.0), Vector3(0.14, 0.02, 0.02), "red")
	tp.box(Vector3(0.0, 0.16, hw + 0.06), Vector3(0.24, 0.08, 0.01), "yellow")
	var ptp: String = Weapons._pc("pink_tank")      # pista C: telaio Blender (angolari, bulloni, volantino, manometro); ripiego sul vecchio telaio a scatole
	if ResourceLoader.exists(ptp) and load(ptp) is PackedScene:
		var ptm := (load(ptp) as PackedScene).instantiate() as Node3D
		ptm.name = "TelaioContenitore"
		root.add_child(ptm)
	else:
		root.add_child(tp.build("TelaioContenitore"))
	# vetro: quattro lastre sottili (la frontale manca di un angolo: scheggiata) invece di un cubo pieno
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.75, 0.9, 0.95, 0.16)
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.roughness = 0.05
	var gh := 1.0 * sc - 0.04
	var gy := 0.06 + gh / 2.0
	for pl in [[Vector3(0, gy, hw - 0.01), Vector3(1.0 * sc, gh, 0.012)], [Vector3(0, gy, -hw + 0.01), Vector3(1.0 * sc, gh, 0.012)], [Vector3(hw - 0.01, gy, 0), Vector3(0.012, gh, 1.0 * sc)], [Vector3(-hw + 0.01, gy, 0), Vector3(0.012, gh, 1.0 * sc)]]:
		var gl := MeshInstance3D.new()
		var gb := BoxMesh.new()
		gb.size = pl[1]
		gl.mesh = gb
		gl.material_override = gm
		gl.position = pl[0]
		root.add_child(gl)
	# crepe sottili su due facce
	await _yield("_pink_tank:7760")
	var cm := StandardMaterial3D.new()
	cm.albedo_texture = _crack_tex(11)
	cm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cm.cull_mode = BaseMaterial3D.CULL_DISABLED
	cm.albedo_color = Color(1, 1, 1, 0.85)
	for cf in [[Vector3(0, gy, hw + 0.004), 0.0, 3], [Vector3(hw + 0.004, gy, 0), PI / 2.0, 7]]:
		var cq := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(1.0 * sc, gh)
		cq.mesh = qm
		var cm2 := cm.duplicate() as StandardMaterial3D
		cm2.albedo_texture = _crack_tex(int(cf[2]))
		cq.material_override = cm2
		cq.position = cf[0]
		cq.rotation.y = cf[1]
		root.add_child(cq)
	# fluido magenta, un po' emissivo, abbassato (e' fuoriuscito)
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.85, 0.05, 0.42, 0.82)
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.emission_enabled = true
	fm.emission = Color(1.0, 0.1, 0.55)
	fm.emission_energy_multiplier = 0.6
	fm.roughness = 0.08
	var lq := MeshInstance3D.new()
	var lb := BoxMesh.new()
	lb.size = Vector3(1.0 * sc - 0.05, gh * 0.62, 1.0 * sc - 0.05)
	lq.mesh = lb
	lq.material_override = fm
	lq.position = Vector3(0, 0.075 + gh * 0.31, 0)
	lq.name = "FluidoRosa"
	root.add_child(lq)
	_bubbles(root, Vector3(0, 0.15, 0), 0.12, 0.3, 0.7)
	# fluido colato a terra e schegge di vetro
	var sp := MeshInstance3D.new()
	var spm := CylinderMesh.new()
	spm.top_radius = 1.0
	spm.bottom_radius = 1.0
	spm.height = 0.006
	spm.radial_segments = 20
	sp.mesh = spm
	sp.material_override = fm
	sp.position = Vector3(0.1, 0.004, hw + 0.4)
	sp.scale = Vector3(0.42, 1.0, 0.55)
	root.add_child(sp)
	var sp2 := MeshInstance3D.new()
	sp2.mesh = spm
	sp2.material_override = fm
	sp2.position = Vector3(-0.1, 0.0045, hw + 0.8)
	sp2.scale = Vector3(0.14, 1.0, 0.2)
	root.add_child(sp2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for k in 9:
		var sh := MeshInstance3D.new()
		var shm := BoxMesh.new()
		shm.size = Vector3(rng.randf_range(0.03, 0.09), 0.004, rng.randf_range(0.03, 0.08))
		sh.mesh = shm
		sh.material_override = gm
		sh.position = Vector3(rng.randf_range(-0.35, 0.5), 0.007, hw + rng.randf_range(0.08, 0.7))
		sh.rotation.y = rng.randf() * TAU
		root.add_child(sh)
	_lab_solid(parent, at + Vector3(0, 0.4, 0), Vector3(1.0 * sc + 0.25, 0.8, 1.0 * sc + 0.25))
	_label(root, "SEALED", Vector3(0.0, 0.16, hw + 0.072), 0.0, 0.04, Color(0.1, 0.08, 0.05, 0.95), false, 0.4)

## Cadaveri realistici modellati in Blender (tools/blender/corpse.py: anatomia, pose, vestiti con pieghe, texture PBR), con oggetti accanto (corpse_props.py)
## e sangue a decal (blood_decals.py). Spedizione americana = corpo recente con segni dell'infezione; base 1992 = resti mummificati. Versione MEDIA (_lo) se AutoQuality non e' ricca.
## nodi: "Cadavere_<id>_<n>" (modello e oggetti), "SangueCadavere" (decal). Posizione e numero dei corpi restano quelli decisi nei punti di chiamata.
static var _cad_n := 0
static var _cad_mats: Dictionary = {}
const CAD_DEF := {
	# id: stato del sangue ("wet" spedizione, "dry" base), centro del busto e della testa (x, z locali), grandezza pozza, oggetti [nome, x, z, yaw, scala], scia di trascinamento [x, z, yaw]
	"sovietico_prono": {"st": "dry", "pool": Vector3(0.0, 0.55, 0.55), "props": [["maschera", 0.62, 0.70, 0.9, 1.0]], "drag": []},
	"operaio_gas": {"st": "dry", "pool": Vector3(0.0, -0.78, 0.5), "props": [["maschera", 0.52, -0.25, -0.5, 1.0]], "drag": []},
	"capoturno_parete": {"st": "dry", "pool": Vector3(0.0, -0.1, 0.0), "props": [["tessera", 0.40, -0.50, 0.5, 1.0]], "drag": []},
	"scienziato_fianco": {"st": "dry", "pool": Vector3(-0.3, 0.4, 1.5), "props": [], "drag": [], "prints": [-1.1, 0.9, 2.3]},      # Pozza diffusa attorno al corpo e impronte
	"smirnov": {"st": "dry", "pool": Vector3(0.0, -0.5, 1.5), "props": [], "drag": [], "prints": [0.9, 0.3, -1.2]},
	"spedizione_prono": {"st": "wet", "pool": Vector3(0.0, 0.35, 1.5), "props": [["torcia", -0.72, 0.30, 1.9, 1.0], ["radio", 0.62, 0.28, 0.5, 1.0]], "drag": [0.0, -0.6, 0.0]},
	"spedizione_supino": {"st": "wet", "pool": Vector3(0.1, -0.4, 1.4), "props": [["torcia", -0.88, -0.12, 1.2, 1.0], ["radio", 0.72, -0.45, -0.4, 1.0], ["zaino", -1.15, -0.55, 0.7, 1.0]], "drag": [0.0, 0.5, PI]},
	# Pose in piu' per i corpi del racconto ambientale (scripts/level/story_corpses.gd); oggetti di default, ogni punto di chiamata puo' sostituirli
	"spedizione_seduto": {"st": "wet", "pool": Vector3(0.0, 0.45, 1.0), "props": [["radio", 0.62, -0.55, 0.4, 1.0], ["torcia", -0.7, -0.35, 1.9, 1.0]], "drag": []},
	"spedizione_fianco": {"st": "wet", "pool": Vector3(0.1, -0.1, 1.1), "props": [["zaino", -0.95, 0.1, 0.5, 1.0], ["tessera_mdsc", 0.6, -0.3, 0.4, 1.0]], "drag": []},
	"spedizione_teso": {"st": "wet", "pool": Vector3(0.0, 0.35, 1.5), "props": [["torcia", 0.62, -1.3, 1.1, 1.0]], "drag": [0.0, -0.6, 0.0]},
	"operaio_seduto": {"st": "dry", "pool": Vector3(0.0, 0.3, 0.7), "props": [["maschera", 0.6, -0.5, -0.5, 1.0]], "drag": []},
	"operaio_prono": {"st": "dry", "pool": Vector3(0.0, 0.55, 0.55), "props": [["maschera", 0.6, 0.6, 0.9, 1.0]], "drag": []},
	"sovietico_seduto": {"st": "dry", "pool": Vector3(0.0, 0.3, 0.7), "props": [["tessera", 0.5, -0.6, 0.5, 1.0]], "drag": []},
	"sovietico_fianco": {"st": "dry", "pool": Vector3(0.1, -0.1, 0.8), "props": [], "drag": []},
	"scienziato_seduto": {"st": "dry", "pool": Vector3(0.0, 0.3, 0.7), "props": [], "drag": []},
}

func _cad_mat(kind: String) -> StandardMaterial3D:
	if _cad_mats.has(kind):
		return _cad_mats[kind]
	var m := StandardMaterial3D.new()
	var f := "res://assets/textures/decals/blood_%s.png" % kind
	if ResourceLoader.exists(f):
		m.albedo_texture = load(f)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.18 if kind == "wet" else 0.85
	m.metallic_specular = 0.9 if kind == "wet" else 0.2
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if kind == "dry" and ResourceLoader.exists("res://assets/textures/decals/blood_dry_n.png"):
		m.normal_enabled = true
		m.normal_texture = load("res://assets/textures/decals/blood_dry_n.png")
		m.normal_scale = 0.8
	_cad_mats[kind] = m
	return m

func _cad_quad(parent: Node3D, kind: String, pos: Vector3, size: float, rot_y: float, prio := 0) -> void:
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(size, size)
	q.mesh = qm
	q.material_override = _cad_mat(kind)
	q.rotation = Vector3(-PI / 2.0, rot_y, 0.0)
	q.position = pos
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(q.material_override as BaseMaterial3D).render_priority = prio
	parent.add_child(q)

func _corpse_cad(parent: Node3D, at: Vector3, yaw: float, id: String, extra := {}) -> Node3D:      # extra: "props" sostituisce gli oggetti di CAD_DEF
	if "--oldcorpses" in LaunchArgs.get_user():      # prova: i vecchi modelli (bodies.py) per le foto "prima"
		_corpse(parent, at, yaw, {"scienziato_fianco": 3, "spedizione_prono": 4, "smirnov": 3, "sovietico_prono": 2, "operaio_gas": 1, "capoturno_parete": 0, "spedizione_supino": 0}.get(id, 0))
		return null
	var d: Dictionary = CAD_DEF[id] if CAD_DEF.has(id) else StoryCorpses.DEFS[id]      # Pose e oggetti in piu' stanno in StoryCorpses.DEFS
	var lo: bool = not AutoQuality.rich()
	var path := "res://assets/models/bodies/cad_%s%s.glb" % [id, "_lo" if lo else ""]
	if not ResourceLoader.exists(path):
		path = "res://assets/models/bodies/cad_%s.glb" % id
	_cad_n += 1
	var cb := (load(path) as PackedScene).instantiate() as Node3D
	cb.name = "Cadavere_%s_%d" % [id, _cad_n]
	cb.position = at + Vector3(0.0, float(extra.get("lift", 0.0)), 0.0)      #"lift" = corpo su uno sgabello (il sangue resta a terra)
	cb.rotation.y = yaw
	parent.add_child(cb)
	for pr in (extra["props"] if extra.has("props") else d["props"]):
		var pp := "res://assets/models/bodies/cad_prop_%s.glb" % String(pr[0])
		if ResourceLoader.exists(pp):
			var po := (load(pp) as PackedScene).instantiate() as Node3D
			po.name = "Oggetto_" + String(pr[0])
			po.position = Vector3(float(pr[1]), 0.0, float(pr[2]))
			po.rotation.y = float(pr[3])
			po.scale = Vector3.ONE * float(pr[4])
			cb.add_child(po)
	preload("res://scripts/render/blood_fx.gd").reg(cb, "corpse")
	if String(d["st"]) == "none":      # Bozzoli e corpi senza sangue (niente decal)
		return cb
	# sangue a decal: pozza sotto il busto (fresca e lucida per la spedizione, rappresa e screpolata per la base), schizzi, scia; ombra di contatto morbida
	var bp := Node3D.new()
	bp.name = "SangueCadavere_%d" % _cad_n
	bp.position = at
	bp.rotation.y = yaw
	parent.add_child(bp)
	var pl: Vector3 = d["pool"]
	var st: String = d["st"]
	var shq := MeshInstance3D.new()
	var shm := QuadMesh.new()
	shm.size = Vector2(1.5, 2.2)
	shq.mesh = shm
	var shmt := StandardMaterial3D.new()
	shmt.albedo_texture = _contact_shadow_tex()
	shmt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shmt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shq.material_override = shmt
	shq.rotation.x = -PI / 2.0
	shq.position = Vector3(pl.x, 0.003, pl.y)
	shq.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bp.add_child(shq)
	var first := bp.get_child_count()      # everything after the contact shadow is blood
	_cad_quad(bp, st, Vector3(pl.x, 0.005, pl.y), pl.z, float(_cad_n) * 1.3, 1)
	if st == "wet":
		_cad_quad(bp, "splat", Vector3(pl.x + 0.15, 0.007, pl.y + 0.1), pl.z * 1.3, float(_cad_n) * 0.7, 2)
		var dr: Array = d["drag"]
		if not dr.is_empty():
			_cad_quad(bp, "drag", Vector3(float(dr[0]), 0.006, float(dr[1])), 1.5, float(dr[2]), 2)
	else:
		_cad_quad(bp, "splat", Vector3(pl.x - 0.1, 0.007, pl.y + 0.2), pl.z * 0.8, float(_cad_n) * 2.1, 2)
	if d.has("prints"):      # Impronte di scarpe che escono dalla pozza [x, z, yaw]
		var fp: Array = d["prints"]
		_cad_quad(bp, "prints", Vector3(float(fp[0]), 0.008, float(fp[1])), 1.4, float(fp[2]), 3)
	for i in range(first, bp.get_child_count()):
		preload("res://scripts/render/blood_fx.gd").reg(bp.get_child(i))
	return cb

## cadavere di uno scienziato a pancia in giu' in camice bianco: busto, bacino, gambe (una piegata), braccia (una distesa in avanti), testa girata con capelli, scarpe, macchie di sangue sul camice, pozza irregolare con scia
func _corpse(parent: Node3D, at: Vector3, yaw: float, variant := 0) -> void:
	var libf: String = ["camice_prono", "tuta_supino", "divisa_prono", "camice_supino", "tuta_prono", "divisa_supino"][variant % 6]
	var libp := "res://assets/models/bodies/%s.glb" % libf
	if ResourceLoader.exists(libp):      # libreria cadaveri in Blender (tools/blender/bodies.py)
		var cb := (load(libp) as PackedScene).instantiate() as Node3D
		_cad_n += 1
		cb.name = "Cadavere_%s_%d" % [libf, _cad_n]
		cb.position = at
		cb.rotation.y = yaw
		parent.add_child(cb)
		preload("res://scripts/render/blood_fx.gd").reg(cb, "corpse")
		# pozza di sangue scuro e secco come decal sul pavimento, ombra di contatto, schizzi e impronte
		var bp := Node3D.new()
		bp.name = "SangueCadavere"
		bp.position = at
		bp.rotation.y = yaw
		parent.add_child(bp)
		var shq := MeshInstance3D.new()
		var shm := QuadMesh.new()
		shm.size = Vector2(1.5, 2.3)
		shq.mesh = shm
		var shmt := StandardMaterial3D.new()
		shmt.albedo_texture = _contact_shadow_tex()
		shmt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		shmt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		shq.material_override = shmt
		shq.rotation.x = -PI / 2.0
		shq.position = Vector3(0.0, 0.004, -0.2)
		shq.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bp.add_child(shq)
		for bi in 2:
			var pq := MeshInstance3D.new()
			var pqm := QuadMesh.new()
			pqm.size = Vector2(1.9, 1.9) if bi == 0 else Vector2(1.2, 1.2)
			pq.mesh = pqm
			var pmt2 := StandardMaterial3D.new()
			pmt2.albedo_texture = _blood_tex()
			pmt2.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			pmt2.roughness = 0.25
			pmt2.metallic_specular = 0.8
			pq.material_override = pmt2
			pq.rotation.x = -PI / 2.0
			pq.rotation.z = 0.7 + float(bi) * 2.1 + float(variant)
			pq.position = Vector3(0.1 - float(bi) * 0.3, 0.006 + 0.002 * float(bi), -0.15 + float(bi) * 0.4)
			pq.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			bp.add_child(pq)
			preload("res://scripts/render/blood_fx.gd").reg(pq)
		return
	var body := Node3D.new()
	body.name = "CadavereCamice"
	body.position = at
	body.rotation.y = yaw
	parent.add_child(body)
	var pose := Node3D.new()      # corpo vero e proprio: la variante 1 e' supina (ruotata di 180 gradi sull'asse lungo), la pozza resta a terra
	body.add_child(pose)
	if variant == 1:
		pose.rotation.z = PI
		pose.position.y = 0.345
	var coat := Mats.plain(Color(0.84, 0.84, 0.8) if variant == 0 else Color(0.5, 0.47, 0.34), 0.85)
	var coat_d := Mats.plain(Color(0.7, 0.7, 0.66) if variant == 0 else Color(0.38, 0.35, 0.25), 0.9)
	var trou := Mats.plain(Color(0.13, 0.13, 0.15) if variant == 0 else Color(0.22, 0.17, 0.12), 0.8)
	var skin := Mats.plain(Color(0.74, 0.6, 0.5) if variant == 0 else Color(0.7, 0.58, 0.5), 0.7)
	var skin_d := Mats.plain(Color(0.55, 0.4, 0.34), 0.8)
	var sock := Mats.plain(Color(0.85, 0.85, 0.82), 0.9)
	var dkm := Mats.plain(Color(0.03, 0.03, 0.03), 0.6)
	var hair := Mats.plain(Color(0.17, 0.12, 0.09) if variant == 0 else Color(0.55, 0.55, 0.52), 0.8)
	var shoe := Mats.plain(Color(0.07, 0.05, 0.04), 0.5)
	var blood := Mats.plain(Color(0.25, 0.02, 0.02), 0.2)
	# busto e bacino
	_capsule(pose, Vector3(0, 0.16, 0.02), Vector3(0, 0.16, 0.42), 0.17, coat, 1.3)
	_capsule(pose, Vector3(0, 0.13, -0.28), Vector3(0, 0.13, -0.02), 0.15, coat, 1.2)
	# falde del camice aperte sul pavimento
	var tail := MeshInstance3D.new()
	var tb := BoxMesh.new()
	tb.size = Vector3(0.5, 0.015, 0.46)
	tail.mesh = tb
	tail.material_override = coat_d
	tail.position = Vector3(0.12, 0.012, -0.5)
	tail.rotation.y = 0.35
	pose.add_child(tail)
	var tail2 := tail.duplicate() as MeshInstance3D
	tail2.position = Vector3(-0.2, 0.012, -0.45)
	tail2.rotation.y = -0.25
	pose.add_child(tail2)
	# gambe: sinistra quasi dritta, destra piegata al ginocchio
	_capsule(pose, Vector3(-0.1, 0.09, -0.3), Vector3(-0.14, 0.07, -0.78), 0.075, trou)
	_capsule(pose, Vector3(-0.14, 0.07, -0.78), Vector3(-0.17, 0.055, -1.2), 0.062, trou)
	_ball(pose, Vector3(-0.17, 0.06, -1.3), 0.06, shoe, Vector3(1.0, 0.7, 1.7))
	_capsule(pose, Vector3(0.1, 0.09, -0.3), Vector3(0.36, 0.08, -0.66), 0.075, trou)
	_capsule(pose, Vector3(0.36, 0.08, -0.66), Vector3(0.2, 0.06, -1.05), 0.062, trou)
	_ball(pose, Vector3(0.17, 0.06, -1.15), 0.06, shoe, Vector3(1.0, 0.7, 1.7))
	# braccia: sinistra ripiegata sotto il petto, destra tesa in avanti con la mano aperta
	_capsule(pose, Vector3(-0.27, 0.15, 0.36), Vector3(-0.46, 0.08, 0.28), 0.058, coat)
	_capsule(pose, Vector3(-0.46, 0.08, 0.28), Vector3(-0.3, 0.06, 0.12), 0.05, coat)
	_ball(pose, Vector3(-0.27, 0.05, 0.08), 0.042, skin)
	_capsule(pose, Vector3(0.27, 0.15, 0.4), Vector3(0.45, 0.08, 0.78), 0.058, coat)
	_capsule(pose, Vector3(0.45, 0.08, 0.78), Vector3(0.52, 0.05, 1.18), 0.05, coat)
	_ball(pose, Vector3(0.53, 0.04, 1.27), 0.045, skin, Vector3(1.0, 0.5, 1.3))
	# collo, testa girata di lato, capelli, orecchio
	_capsule(pose, Vector3(0, 0.15, 0.46), Vector3(0.02, 0.13, 0.58), 0.06, skin)
	_ball(pose, Vector3(0.04, 0.12, 0.7), 0.115, skin, Vector3(0.9, 1.0, 1.1))
	_ball(pose, Vector3(0.02, 0.16, 0.67), 0.118, hair, Vector3(0.95, 0.75, 1.0))
	_ball(pose, Vector3(0.13, 0.12, 0.68), 0.025, skin, Vector3(0.5, 1.0, 1.0))
	# distintivo sul taschino e macchie di sangue sul camice
	var bad := MeshInstance3D.new()
	var bb := BoxMesh.new()
	bb.size = Vector3(0.06, 0.01, 0.08)
	bad.mesh = bb
	bad.material_override = Mats.plain(Color(0.9, 0.85, 0.3), 0.5)
	bad.position = Vector3(0.12, 0.335, 0.22)
	pose.add_child(bad)
	for bp in [[Vector3(-0.04, 0.33, 0.12), 0.1], [Vector3(0.1, 0.3, -0.12), 0.13], [Vector3(-0.1, 0.27, -0.3), 0.08]]:
		_ball(pose, bp[0], float(bp[1]), blood, Vector3(1.0, 0.12, 1.0))
		preload("res://scripts/render/blood_fx.gd").reg(pose.get_child(pose.get_child_count() - 1))
	# dettagli: viso (occhi chiusi, sopracciglia, naso, bocca), mani con dita e pollice, orologio, colletto, cintura con fibbia, cuciture, calze e suole
	_ball(pose, Vector3(-0.1, 0.12, 0.7), 0.024, skin_d, Vector3(1.0, 1.1, 1.0))                  # naso
	for ez in [0.63, 0.77]:
		_ball(pose, Vector3(-0.07, 0.145, ez), 0.016, dkm, Vector3(0.35, 0.45, 1.4))            # occhio chiuso
		_ball(pose, Vector3(-0.065, 0.168, ez), 0.015, hair, Vector3(0.3, 0.3, 1.8))            # sopracciglio
	_ball(pose, Vector3(-0.07, 0.085, 0.7), 0.02, dkm, Vector3(0.35, 0.4, 2.0))                 # bocca
	for fi in 4:                                                                                  # mano destra tesa: quattro dita e pollice
		_capsule(pose, Vector3(0.5 + float(fi) * 0.027, 0.035, 1.29), Vector3(0.48 + float(fi) * 0.045, 0.028, 1.38), 0.0095, skin)
	_capsule(pose, Vector3(0.47, 0.035, 1.25), Vector3(0.41, 0.03, 1.31), 0.011, skin)
	for fi in 4:                                                                                  # mano sinistra sotto il petto
		_capsule(pose, Vector3(-0.28 - float(fi) * 0.02, 0.04, 0.06), Vector3(-0.3 - float(fi) * 0.035, 0.03, -0.02), 0.009, skin)
	var dt := PB.new()
	dt.box(Vector3(0.505, 0.058, 1.12), Vector3(0.06, 0.016, 0.05), "steel")                      # orologio
	dt.box(Vector3(0.505, 0.056, 1.12), Vector3(0.07, 0.01, 0.025), "dark")
	dt.box(Vector3(0.0, 0.34, 0.47), Vector3(0.24, 0.02, 0.08), "white" if variant == 0 else "khaki")   # colletto
	dt.box(Vector3(0.0, 0.335, 0.2), Vector3(0.012, 0.004, 0.5), "dark")                          # cucitura centrale della schiena
	dt.box(Vector3(0.0, 0.3, -0.02), Vector3(0.34, 0.008, 0.04), "dark")                          # cintura
	dt.box(Vector3(0.0, 0.304, -0.02), Vector3(0.04, 0.012, 0.03), "yellow")                       # fibbia
	dt.box(Vector3(0.0, 0.295, -0.13), Vector3(0.012, 0.004, 0.3), "dark")                        # cucitura dei pantaloni
	for sgn in [-1.0, 1.0]:
		dt.box(Vector3(sgn * 0.1, 0.26, -0.22), Vector3(0.1, 0.004, 0.012), "dark")               # tasche posteriori
	dt.box(Vector3(-0.17, 0.012, -1.3), Vector3(0.1, 0.022, 0.19), "dark")                        # suola
	dt.box(Vector3(0.17, 0.012, -1.15), Vector3(0.1, 0.022, 0.19), "dark")
	pose.add_child(dt.build("DettagliCadavere"))
	_capsule(pose, Vector3(-0.17, 0.055, -1.17), Vector3(-0.17, 0.055, -1.25), 0.05, sock)     # calze
	_capsule(pose, Vector3(0.18, 0.055, -1.03), Vector3(0.17, 0.055, -1.1), 0.05, sock)
	_capsule(pose, Vector3(0.5, 0.05, 1.1), Vector3(0.52, 0.05, 1.18), 0.058, coat_d)            # polsino della manica
	# pozza di sangue irregolare con scia verso la mano tesa
	var pool := MeshInstance3D.new()
	var pq := QuadMesh.new()
	pq.size = Vector2(2.4, 2.4)
	pool.mesh = pq
	var pmt := StandardMaterial3D.new()
	pmt.albedo_texture = _blood_tex()
	pmt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pmt.roughness = 0.12
	pmt.metallic = 0.15
	pool.material_override = pmt
	pool.rotation.x = -PI / 2
	pool.position = Vector3(0.15, 0.006 + 0.002 * float(variant), 0.1)
	body.add_child(pool)
	preload("res://scripts/render/blood_fx.gd").reg(pool)

## ombra di contatto morbida sotto un corpo (macchia scura sfumata)
static var _shadow_cache: ImageTexture
static func _contact_shadow_tex() -> ImageTexture:
	if _shadow_cache != null:
		return _shadow_cache
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var d := Vector2((x - 32.0) / 32.0, (y - 32.0) / 32.0).length()
			img.set_pixel(x, y, Color(0, 0, 0, clampf(1.0 - d, 0.0, 1.0) * 0.55))
	_shadow_cache = ImageTexture.create_from_image(img)
	return _shadow_cache

## pozza di sangue 256x256 con trasparenza: massa irregolare dai bordi lobati, gocce staccate e scia che si allunga in avanti; centro piu' scuro e lucido, bordo piu' chiaro
static var _blood_cache: ImageTexture
static func _blood_tex() -> ImageTexture:
	if _blood_cache != null:
		return _blood_cache
	var n := 256
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var fn := FastNoiseLite.new()
	fn.seed = 1992
	fn.frequency = 0.045
	var fn2 := FastNoiseLite.new()
	fn2.seed = 7
	fn2.frequency = 0.12
	var drops: Array = [Vector3(190, 60, 7), Vector3(210, 90, 4), Vector3(60, 200, 5), Vector3(40, 150, 3), Vector3(215, 130, 4), Vector3(150, 30, 3)]
	for y in n:
		for x in n:
			var p := Vector2(x - 120.0, y - 150.0)
			var d := p.length()
			var ang := atan2(p.y, p.x)
			var edge := 62.0 + 26.0 * fn.get_noise_2d(cos(ang) * 40.0 + 50.0, sin(ang) * 40.0 + 50.0) + 14.0 * fn2.get_noise_2d(x, y)
			var a := clampf((edge - d) / 7.0, 0.0, 1.0)
			# scia: striscia stretta e ondulata verso l'alto (la mano tesa), a larghezza decrescente
			var trail_t := (150.0 - y) / 120.0
			if trail_t > 0.0 and trail_t < 1.0:
				var cx := 120.0 + 30.0 * trail_t + 7.0 * sin(trail_t * 9.0)
				var hw := 13.0 * (1.0 - trail_t) + 2.5 + 2.0 * fn2.get_noise_2d(x, y * 2.0)
				a = maxf(a, clampf((hw - absf(x - cx)) / 4.0, 0.0, 1.0) * (1.0 - trail_t * 0.4))
			for dr in drops:
				var dd := Vector2(x, y).distance_to(Vector2(dr.x, dr.y))
				a = maxf(a, clampf((dr.z - dd) / 2.0, 0.0, 1.0))
			var depth := clampf(1.0 - d / 70.0, 0.0, 1.0)
			var c := Color(0.32, 0.03, 0.03).lerp(Color(0.1, 0.0, 0.0), depth)
			c = c.lerp(Color(0.46, 0.06, 0.04), clampf((fn2.get_noise_2d(x + 40.0, y) - 0.3) * 1.5, 0.0, 0.5))
			img.set_pixel(x, y, Color(c.r, c.g, c.b, a * 0.94))
	_blood_cache = ImageTexture.create_from_image(img)
	return _blood_cache

## corridoio dietro la porta di vetro: si accende con un breve sfarfallio all'avvio del generatore, il vetro si schiarisce
func _lab_corridor_on() -> void:
	if lab_glass_m == null:
		return
	var tw := create_tween()
	tw.tween_interval(1.5)
	tw.tween_property(lab_glass_m, "albedo_color", Color(0.55, 0.78, 0.82, 0.22), 1.2)
	tw.parallel().tween_property(lab_frost_m, "albedo_color", Color(0.85, 0.92, 0.95, 0.55), 1.2)
	if lab_pc_mat != null:
		tw.parallel().tween_property(lab_pc_mat, "emission_energy_multiplier", 1.6, 1.2)

## neon guasti: uno ogni cinque resta spento per sempre (zone d'ombra), uno ogni cinque (sfalsato) e' in fin di vita e sfarfalla forte
static func _neon_dead(nn: Array) -> bool:
	return int(nn[4]) % 5 == 3 and int(nn[4]) > 4

static func _neon_faulty(nn: Array) -> bool:
	return int(nn[4]) % 5 == 1 and int(nn[4]) > 4

## All'ingresso nel bunker tutto cio' che emette luce (schermi, led, lampade non a neon) e' SPENTO finche' il generatore non parte; [tipo 0 materiale / 1 luce, oggetto, valore originale]
var bunker_gated: Array = []
func _bunker_power_gate() -> void:
	var bk := get_node_or_null("Bunker")
	if bk == null:
		return
	var skip_m: Array = [lab_glass_m, lab_frost_m]
	for nn in lab_neons:
		skip_m.append(nn[0])
	var skip_l: Array = [lab2_arc_light, lab2_red]
	for nn in lab_neons:
		skip_l.append(nn[1])
	for mi in bk.find_children("*", "MeshInstance3D", true, false):
		var inst := mi as MeshInstance3D
		if inst.mesh == null:
			continue
		for si in inst.mesh.get_surface_count():
			var m: Material = inst.get_active_material(si)
			var bm := m as BaseMaterial3D
			if bm == null or not bm.emission_enabled or bm.emission_energy_multiplier < 0.05 or m in skip_m:
				continue
			if bunker_gated.any(func(g): return g[1] == m):
				continue
			bunker_gated.append([0, m, bm.emission_energy_multiplier])
			bm.emission_enabled = false
	for lt in bk.find_children("*", "Light3D", true, false):
		var l := lt as Light3D
		if l in skip_l or not l.visible or l.light_energy <= 0.01 or l.has_meta("own_battery"):      # Lampade a batteria propria (premi, insegna sala giochi)
			continue
		bunker_gated.append([1, l, l.light_energy])
		l.visible = false
	bunker_dark = true

## i materiali in cache (statici) sopravvivono alla ricarica della scena: senza riaccenderli qui il gate della partita dopo li trova gia' spenti, non li registra e il generatore non li riaccende piu'
func _exit_tree() -> void:
	for g in bunker_gated:
		if int(g[0]) == 0 and is_instance_valid(g[1]):
			(g[1] as BaseMaterial3D).emission_enabled = true

var bunker_dark := false
var lab_gen_it: Interactable
var lab_led_m: StandardMaterial3D
var office_door_open := false

## ---- salvataggio (pista B): stato del convoglio da salvare e da ripristinare ----
## chiavi del Dictionary: office_key, lab_sector_key, dc_key, reactor_key, lab_key, lab_power, labs_open, office_door_open, dc_door_open (Array di 2 bool), bunker_open,
## comms_open, comms_sw (Dictionary: lights, screens, door, radio, droid, freq), vent_mode, station_power, data_recovered, nuke_open, train_x
func get_saved_state() -> Dictionary:
	return {
		"office_key": office_key, "lab_sector_key": lab_sector_key, "dc_key": dc_key, "reactor_key": reactor_key, "lab_key": lab_key,
		"lab_power": lab_power, "labs_open": labs_open, "office_door_open": office_door_open, "dc_door_open": (dc_door_open as Array).duplicate(),
		"bunker_open": bunker_open, "comms_open": comms_open, "comms_sw": comms_sw.duplicate(), "vent_mode": vent_mode,
		"station_power": station_power, "data_recovered": data_recovered, "nuke_open": nuke_col == null, "train_x": train_x,
		"comms_reset": comms_reset, "said_robot": said_robot}      # leva del quadro comunicazioni (robot sveglio) e prima frase del robot:

## prova per il selftest (non distruttiva): rilegge lo stato corrente, lo riapplica e lo rilegge; poi cambia la ventilazione (reversibile) e la rimette: tutto deve combaciare
func save_roundtrip_report() -> Array:
	var want := get_saved_state()
	apply_saved_state(want)
	var got := get_saved_state()
	var diffs: Array = []
	for k in want:
		if str(want[k]) != str(got.get(k, null)):
			diffs.append("%s: salvato %s, riletto %s" % [k, str(want[k]), str(got.get(k, null))])
	var w2 := want.duplicate(true)
	w2["vent_mode"] = (int(want["vent_mode"]) + 1) % 3
	apply_saved_state(w2)
	if vent_mode != int(w2["vent_mode"]):
		diffs.append("vent_mode non applicato")
	apply_saved_state(want)
	if vent_mode != int(want["vent_mode"]):
		diffs.append("vent_mode non ripristinato")
	return diffs

## ripristina porte, corrente, generatore e luci in modo coerente con la (generatore spento = tutto spento); tutto istantaneo, senza messaggi di gioco
func apply_saved_state(d: Dictionary) -> void:
	for k in ["office_key", "lab_sector_key", "dc_key", "reactor_key", "lab_key", "data_recovered"]:
		if d.has(k):
			set(k, bool(d[k]))
	if bool(d.get("bunker_open", false)):
		debug_gate_open()
	if bool(d.get("comms_open", false)) and not comms_open:
		open_comms_door()
	var dco: Array = d.get("dc_door_open", [false, false])
	for i in 2:
		if i < dco.size() and bool(dco[i]) and not bool(dc_door_open[i]):
			open_dc_door(i)
	# porte della sala 2 (uffici, laboratori): si riapre col comando della porta con la chiave simulata, poi si rimettono i valori salvati
	if sala2_node != null:
		for pair in [["OFFICES", "office_door_open"], ["LABORATORIES", "labs_open"]]:
			if bool(d.get(pair[1], false)):
				var dn := sala2_node.find_child("Porta_" + String(pair[0]), true, false)
				if dn != null:
					var sv_o := office_key
					var sv_l := lab_sector_key
					office_key = true
					lab_sector_key = true
					for ch in dn.get_children():
						if ch is Interactable and (ch as Interactable).enabled:
							(ch as Interactable).callback.call()
							break
					office_key = sv_o if not bool(d.get("office_key", false)) else true
					lab_sector_key = sv_l if not bool(d.get("lab_sector_key", false)) else true
	labs_open = bool(d.get("labs_open", labs_open))
	office_door_open = bool(d.get("office_door_open", office_door_open))
	if d.has("comms_reset"):      # Leva abbassata = robot LENIN sveglio, schermo grande aggiornato (la lingua sta nel flag robot_en, salvato coi flags)
		comms_reset = bool(d["comms_reset"])
	if d.has("said_robot"):
		said_robot = bool(d["said_robot"])
	if d.has("comms_sw"):
		for ck in (d["comms_sw"] as Dictionary):
			comms_sw[ck] = d["comms_sw"][ck]
		_comms_sw_apply(true)
		if comms_reset and bool(comms_sw.get("droid", false)):
			if comms_robot is LeninDrone:
				(comms_robot as LeninDrone).activate()
				(comms_robot as LeninDrone).look_at_node = level.player
			if comms_light != null and is_instance_valid(comms_light):
				comms_light.light_color = Color(0.4, 1.0, 0.5)
		if not comms_scr.is_empty():
			_comms_screen_update()
	if bool(d.get("nuke_open", false)) and nuke_col != null:      # Dopo la ripresa la porta nucleare tornava chiusa (salvata ma mai riapplicata)
		nuke_col.queue_free()
		nuke_col = null
		if nuke_node != null:
			nuke_node.position.y = -3.4
	if d.has("station_power"):
		station_power = bool(d["station_power"])
		if train_lamp != null:
			train_lamp.visible = station_power
		if station_power:
			post_breaker = true
			post_feed = true
			_post_lamp_green()
	if d.has("train_x"):
		train_x = float(d["train_x"])
		if train != null:
			train.position.x = train_x
	if d.has("vent_mode") and int(d["vent_mode"]) != vent_mode:
		vent_set_mode(int(d["vent_mode"]), false)
	if bool(d.get("lab_power", false)):
		var sp := station_power
		debug_lab_on()
		station_power = sp
		if train_lamp != null:
			train_lamp.visible = sp
		if lab_gen_it != null:
			lab_gen_it.enabled = false
		if lab_led_m != null:
			lab_led_m.emission_energy_multiplier = 3.0
		if lab_reader_mat != null:
			lab_reader_mat.emission = Color(0.1, 1.0, 0.2)
		if lab_screen_mat != null:
			lab_screen_mat.emission_energy_multiplier = 1.6
	else:
		lab_power = false
## accensione progressiva al generatore: prima le lampade, poi gli schermi e i led uno alla volta con uno sfarfallio breve (instant = prova --labon)
func _bunker_power_restore(instant := false) -> void:
	if not bunker_dark:
		return
	bunker_dark = false
	var rng := RandomNumberGenerator.new()
	rng.seed = 115
	var li := 0
	var mi2 := 0
	for g in bunker_gated:
		if not is_instance_valid(g[1]):      # prima del cast: assegnare un oggetto gia' liberato a una variabile tipata e' un errore
			continue
		var oid: int = (g[1] as Object).get_instance_id()      # le lambda catturano l'id, non l'oggetto (che puo' essere liberato prima del timer)
		var t0 := 0.0
		if not instant:
			if int(g[0]) == 1:
				t0 = 1.5 + float(li) * 0.18 + rng.randf() * 0.2
				li += 1
			else:
				t0 = 5.0 + float(mi2) * 0.45 + rng.randf() * 0.3
				mi2 += 1
			t0 = minf(t0, 22.0 + rng.randf() * 3.0)
		var on_fn := func(on: bool):
			var obj := instance_from_id(oid)
			if obj == null:
				return
			if int(g[0]) == 1:
				(obj as Light3D).visible = on
			else:
				(obj as BaseMaterial3D).emission_enabled = on
		if instant:
			on_fn.call(true)
		else:
			for st in [[0.0, true], [0.1, false], [0.18, true], [0.3, false], [0.5, true]]:
				get_tree().create_timer(t0 + float(st[0])).timeout.connect(func(): on_fn.call(bool(st[1])))
	if not instant:
		Sfx.play("note", -4.0, 0.6)

func _lab_power_on() -> void:
	_bunker_power_restore(false)
	GameState.say("MSG_LAB_LIGHTS")
	Sfx.play("note")
	var stp := minf(0.7, 12.0 / float(maxi(1, lab_neons.size())))      # accensione a cascata: al massimo 12 s in tutto
	for i in lab_neons.size():
		var nn: Array = lab_neons[i]
		if _neon_dead(nn):
			continue
		var t0 := 0.4 + float(i) * stp
		for step in [[0.0, true], [0.12, false], [0.2, true], [0.3, false], [0.55, true]]:
			get_tree().create_timer(t0 + float(step[0])).timeout.connect(func():
				if not is_instance_valid(nn[1]):
					return
				var on: bool = step[1]
				nn[3] = on
				(nn[1] as OmniLight3D).light_energy = float(nn[2]) if on else 0.0
				(nn[0] as StandardMaterial3D).emission_energy_multiplier = 3.0 if on else 0.0)
	get_tree().create_timer(0.4 + float(lab_neons.size()) * stp + 0.7).timeout.connect(func(): lab_lit = true)

## prova: accende subito i neon del laboratorio (--labon)
func debug_lab_on() -> void:
	lab_power = true
	_bunker_power_restore(true)
	station_power = true      # prova: corrente di emergenza e fari del treno
	if train_lamp != null:
		train_lamp.visible = true
	_lab_corridor_on()
	for nn in lab_neons:
		if _neon_dead(nn):
			continue
		(nn[1] as OmniLight3D).light_energy = float(nn[2])
		(nn[0] as StandardMaterial3D).emission_energy_multiplier = 3.0
		nn[3] = true
	lab_lit = true

## targa smaltata invecchiata 608x160: fondo verde scuro, doppio bordo crema, stella rossa a sinistra, scrostature, ruggine e graffi
static var _plaque_cache := {}
static func _plaque_tex(with_star := true) -> ImageTexture:
	if _plaque_cache.has(with_star):
		return _plaque_cache[with_star]
	var w := 912
	var h := 240
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	var fn := FastNoiseLite.new()
	fn.seed = 1970
	fn.frequency = 0.03
	var fn2 := FastNoiseLite.new()
	fn2.seed = 5
	fn2.frequency = 0.9
	var fn3 := FastNoiseLite.new()
	fn3.seed = 77
	fn3.frequency = 0.012
	var star: PackedVector2Array = []
	for k in 10:
		var ang := -PI / 2 + k * PI / 5.0
		var rr := 78.0 if k % 2 == 0 else 31.0
		star.append(Vector2(138.0 + cos(ang) * rr, 122.0 + sin(ang) * rr))
	var star_o: PackedVector2Array = []
	for k in 10:
		var ang2 := -PI / 2 + k * PI / 5.0
		var rr2 := 90.0 if k % 2 == 0 else 38.0
		star_o.append(Vector2(138.0 + cos(ang2) * rr2, 122.0 + sin(ang2) * rr2))
	var bolt_pts := [Vector2(30, 30), Vector2(w - 30, 30), Vector2(30, h - 30), Vector2(w - 30, h - 30)]
	for y in h:
		for x in w:
			var ed := minf(minf(x, w - 1 - x), minf(y, h - 1 - y))
			var c := Color(0.09, 0.26, 0.21)                        # smalto verde scuro
			c = c.lerp(Color(0.13, 0.31, 0.25), clampf(1.0 - y / float(h), 0.0, 1.0) * 0.35)    # riflesso piu' chiaro in alto
			# cornice in rilievo: bordo esterno metallo, filetto crema
			if ed <= 8:
				c = Color(0.5, 0.48, 0.42)
				if y <= 4 or x <= 4:
					c = c.lightened(0.18)
			elif ed > 13 and ed <= 18:
				c = Color(0.9, 0.86, 0.72)
				if y <= 15 or x <= 15:
					c = c.lightened(0.06)
			elif ed > 26 and ed <= 29:
				c = Color(0.86, 0.82, 0.68)
			if with_star and Geometry2D.is_point_in_polygon(Vector2(x, y), star_o):
				c = Color(0.9, 0.86, 0.72)                         # contorno crema della stella
			if with_star and Geometry2D.is_point_in_polygon(Vector2(x, y), star):
				c = Color(0.74, 0.06, 0.04)
				if y < 110:
					c = c.lightened(0.07)
			for bp in bolt_pts:
				var dd := Vector2(x, y).distance_to(bp)
				if dd < 11.0:
					c = Color(0.55, 0.54, 0.5).darkened(clampf(dd / 22.0, 0.0, 0.5)) if dd > 3.0 else Color(0.2, 0.2, 0.2)
			var n1 := fn.get_noise_2d(x, y) * 0.5 + 0.5
			var n2 := fn2.get_noise_2d(x, y) * 0.5 + 0.5
			var n3 := fn3.get_noise_2d(x, y) * 0.5 + 0.5
			c = c.darkened(0.2 * n1 + 0.07 * n2 + 0.2 * (y / float(h)) * n3)      # sporco, piu' scuro in basso
			# ruggine: dai bordi, dalle viti e a colate verso il basso
			var rust := clampf(1.0 - ed / 36.0, 0.0, 1.0) * (0.3 + 0.7 * n1)
			for bp in bolt_pts:
				var rx := absf(x - bp.x)
				if y > bp.y and rx < 7.0 + 5.0 * n2:
					rust = maxf(rust, clampf(1.0 - (y - bp.y) / (70.0 + 70.0 * n3), 0.0, 1.0) * 0.8)
			var rn := fn.get_noise_2d(x * 1.6 + 70.0, y * 1.6)
			if rn > 0.34:
				rust = maxf(rust, (rn - 0.34) * 1.5)
			c = c.lerp(Color(0.45, 0.22, 0.08), clampf(rust, 0.0, 0.88))
			# scheggiature dello smalto con metallo a vista
			if fn2.get_noise_2d(x * 0.7, y * 0.7 + 200.0) > 0.66 and (ed < 60 or n3 > 0.62):
				c = Color(0.42, 0.4, 0.37) if n2 > 0.5 else Color(0.28, 0.2, 0.14)
			img.set_pixel(x, y, c)
	var rng := RandomNumberGenerator.new()
	rng.seed = 92
	for k in 60:
		var sx := rng.randi_range(10, w - 120)
		var sy := rng.randi_range(8, h - 8)
		var sl := rng.randi_range(20, 120)
		var sl2 := rng.randf_range(-0.2, 0.2)
		var light := rng.randf() > 0.4
		for t in sl:
			var px := sx + t
			var py := sy + int(t * sl2)
			if px < w and py >= 0 and py < h:
				var pc := img.get_pixel(px, py)
				img.set_pixel(px, py, pc.lightened(0.22) if light else pc.darkened(0.3))
	var ptx := ImageTexture.create_from_image(img)
	_plaque_cache[with_star] = ptx
	return ptx

static func _in_rrect(p: Vector2, c: Vector2, half: Vector2, ang: float) -> bool:
	var d := (p - c).rotated(-ang)
	return absf(d.x) <= half.x and absf(d.y) <= half.y

## usura realistica di un manifesto/cartello: colori sbiaditi, macchie di umidita' con bordo scuro, pieghe, polvere in basso, bordi e angoli strappati (alfa), angolo scollato, buchi e graffi. Richiede alfa (scissor sul materiale)
static func _poster_wear(img: Image, seed_i: int, torn := 1.0) -> void:
	img.convert(Image.FORMAT_RGBA8)
	var w := img.get_width()
	var h := img.get_height()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_i * 7 + 3
	var nz := FastNoiseLite.new()
	nz.seed = seed_i + 101
	nz.frequency = 0.012
	var nz2 := FastNoiseLite.new()
	nz2.seed = seed_i + 202
	nz2.frequency = 0.09
	# angolo strappato (diagonale) e angolo scollato (piega chiara con ombra)
	var tc := rng.randi() % 4
	var cut := rng.randf_range(0.13, 0.26) * float(minf(w, h)) * torn
	var peel_c := (tc + 2) % 4
	var peel := rng.randf_range(0.1, 0.16) * float(minf(w, h))
	var creases_x := [rng.randf_range(0.3, 0.7) * w]
	var creases_y := [rng.randf_range(0.3, 0.45) * h, rng.randf_range(0.6, 0.78) * h]
	var holes: Array = []
	for k in 2:
		holes.append([Vector2(rng.randf_range(0.15, 0.85) * w, rng.randf_range(0.2, 0.9) * h), rng.randf_range(4.0, 12.0) * torn])
	for y in h:
		for x in w:
			var c := img.get_pixel(x, y)
			var ed := minf(minf(float(x), float(w - 1 - x)), minf(float(y), float(h - 1 - y)))
			var a := 1.0
			# bordo irregolare strappato
			var tear := (nz2.get_noise_2d(x * 1.3, y * 1.3) * 0.5 + 0.5) * 9.0 * torn + (nz.get_noise_2d(x * 3.0, y * 3.0) * 0.5 + 0.5) * 7.0 * torn
			if ed < tear:
				a = 0.0
			# angolo strappato
			var fx := float(x) if tc == 0 or tc == 3 else float(w - 1 - x)
			var fy := float(y) if tc == 0 or tc == 1 else float(h - 1 - y)
			if fx + fy < cut + nz2.get_noise_2d(x * 2.0, y * 2.0) * 6.0:
				a = 0.0
			# angolo scollato: triangolo piu' chiaro, con ombra sul foglio
			var px2 := float(x) if peel_c == 0 or peel_c == 3 else float(w - 1 - x)
			var py2 := float(y) if peel_c == 0 or peel_c == 1 else float(h - 1 - y)
			if px2 + py2 < peel and a > 0.0:
				c = Color(0.82, 0.78, 0.66)
			elif px2 + py2 < peel * 1.5 and a > 0.0:
				c = c.darkened(0.3 * (1.0 - (px2 + py2 - peel) / (peel * 0.5)))
			for hh in holes:
				if Vector2(x, y).distance_to(hh[0]) < float(hh[1]) + nz2.get_noise_2d(x * 3.0, y * 3.0) * 3.0:
					a = 0.0
			# colori sbiaditi (meno saturi, piu' chiari)
			var gr := (c.r + c.g + c.b) / 3.0
			c = c.lerp(Color(gr, gr, gr), 0.35).lerp(Color(0.78, 0.74, 0.62), 0.22)
			# macchie di umidita': zone morbide brune con bordo piu' scuro
			var wn := nz.get_noise_2d(x * 0.9, y * 0.9)
			if wn > 0.2:
				c = c.lerp(Color(0.42, 0.33, 0.18), clampf((wn - 0.2) * 1.4, 0.0, 0.55))
				if wn < 0.26:
					c = c.darkened(0.18)
			# pieghe: linee scure con riflesso accanto
			for cxv in creases_x:
				var dd := absf(float(x) - float(cxv) - nz2.get_noise_2d(0, y) * 3.0)
				if dd < 0.8:
					c = c.darkened(0.28)
				elif dd < 2.0:
					c = c.lightened(0.1)
			for cyv in creases_y:
				var dd2 := absf(float(y) - float(cyv) - nz2.get_noise_2d(x, 0) * 3.0)
				if dd2 < 0.8:
					c = c.darkened(0.3)
				elif dd2 < 2.0:
					c = c.lightened(0.1)
			# polvere: si accumula in basso e sui bordi, con granelli
			var dust := clampf((float(y) / float(h) - 0.55) * 0.6, 0.0, 0.3) + (0.06 if nz2.get_noise_2d(x * 5.0, y * 5.0) > 0.45 else 0.0)
			c = c.lerp(Color(0.6, 0.58, 0.54), dust)
			# graffi e abrasioni chiare
			if nz2.get_noise_2d(x * 0.15, y * 6.0) > 0.62:
				c = c.lightened(0.18)
			c.a = a
			img.set_pixel(x, y, c)

## finitura comune dei manifesti: carta invecchiata, macchie, pieghe, bordo crema e usura
static func _age_poster(img: Image, seed_i: int) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var fn := FastNoiseLite.new()
	fn.seed = seed_i
	fn.frequency = 0.03
	var fn2 := FastNoiseLite.new()
	fn2.seed = seed_i + 9
	fn2.frequency = 0.8
	for y in h:
		for x in w:
			var c := img.get_pixel(x, y)
			var ed := minf(minf(x, w - 1 - x), minf(y, h - 1 - y))
			if ed < 7:
				c = Color(0.9, 0.84, 0.68)
			var n1 := fn.get_noise_2d(x, y) * 0.5 + 0.5
			var n2 := fn2.get_noise_2d(x, y) * 0.5 + 0.5
			c = c.darkened(0.2 * n1 + 0.06 * n2)
			if absi(x - w / 2) < 1 or absi(y - h / 2) < 1:
				c = c.lightened(0.1)
			c = c.darkened(clampf(1.0 - ed / 26.0, 0.0, 1.0) * 0.3)
			var st := fn.get_noise_2d(x * 0.5 + 300.0, y * 0.5)
			if st > 0.3:
				c = c.lerp(Color(0.4, 0.28, 0.12), clampf((st - 0.3) * 2.0, 0.0, 0.5))
			img.set_pixel(x, y, c)

## manifesto di Lenin 276x372: ritratto grafico a campiture piatte (fronte alta, barbetta e baffi, giacca scura, cravatta) su fondo rosso; il testo e' dipinto a parte
static var _lenin_cache: ImageTexture
## manifesto con falce e martello 276x372: simbolo giallo su rosso, stella in alto
static var _emblem_cache: ImageTexture
## carta geografica ingiallita: terre in rilievo da rumore, mari, reticolo di meridiani e paralleli, rotte tratteggiate e un cerchio rosso sulla base
static var _map_cache: ImageTexture
static func _map_tex() -> ImageTexture:
	if _map_cache != null:
		return _map_cache
	var w := 440
	var h := 300
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	var fn := FastNoiseLite.new()
	fn.seed = 1970
	fn.frequency = 0.012
	fn.fractal_octaves = 5
	var fp := FastNoiseLite.new()
	fp.seed = 33
	fp.frequency = 0.6
	for y in h:
		for x in w:
			var v := fn.get_noise_2d(x, y)
			var paper := 0.9 + fp.get_noise_2d(x, y) * 0.05
			var c := Color(0.62, 0.72, 0.74) * paper                      # mare
			if v > 0.0:
				c = Color(0.74, 0.76, 0.52).lerp(Color(0.62, 0.5, 0.3), clampf(v * 2.2, 0.0, 1.0)) * paper    # terra, piu' scura in quota
			if absf(v) < 0.012:
				c = Color(0.2, 0.17, 0.12)                                  # costa
			if x % 44 == 0 or y % 50 == 0:
				c = c.darkened(0.25)                                        # meridiani e paralleli
			var ed := minf(minf(x, w - 1 - x), minf(y, h - 1 - y))
			if ed < 5:
				c = Color(0.22, 0.17, 0.1)
			c = c.darkened(clampf(1.0 - ed / 22.0, 0.0, 1.0) * 0.22)
			var st := fn.get_noise_2d(x * 0.7 + 300.0, y * 0.7)
			if st > 0.3:
				c = c.lerp(Color(0.45, 0.32, 0.15), clampf((st - 0.3) * 2.0, 0.0, 0.5))
			if (x == w / 2 or y == h / 2) and ed >= 5:
				c = c.darkened(0.12)
			img.set_pixel(x, y, c)
	# rotte tratteggiate e segni rossi
	for k in 160:
		var t := k / 160.0
		var px := int(lerpf(40.0, 300.0, t))
		var py := int(150.0 + sin(t * 5.0) * 40.0 - t * 60.0)
		if k % 4 < 2:
			img.set_pixel(px, py, Color(0.6, 0.06, 0.05))
			img.set_pixel(px, py + 1, Color(0.6, 0.06, 0.05))
	for ang in 120:
		var a2 := ang / 120.0 * TAU
		for rr in [14.0, 15.0]:
			img.set_pixel(clampi(int(300.0 + cos(a2) * rr), 0, w - 1), clampi(int(100.0 + sin(a2) * rr), 0, h - 1), Color(0.75, 0.05, 0.04))
	for dx in range(-3, 4):
		for dy in range(-3, 4):
			img.set_pixel(300 + dx, 100 + dy, Color(0.75, 0.05, 0.04))
	_poster_wear(img, 55, 0.7)
	_map_cache = ImageTexture.create_from_image(img)
	return _map_cache

## manifesto invecchiato: carta ingiallita con fibre, bordo scuro, bande colorate, pieghe, macchie e angoli consumati
static var _poster_cache := {}
static func _poster_tex(base: Color, seed_i: int) -> ImageTexture:
	var key := str(base) + str(seed_i % 4)
	if _poster_cache.has(key):
		return _poster_cache[key]
	var w := 192
	var h := 240
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	var fn := FastNoiseLite.new()
	fn.seed = 100 + seed_i
	fn.frequency = 0.03
	var fn2 := FastNoiseLite.new()
	fn2.seed = 7 + seed_i
	fn2.frequency = 0.5
	var band := Color(0.62, 0.07, 0.05) if base.r > 0.88 and base.b < 0.3 else Color(0.55, 0.08, 0.06)
	for y in h:
		for x in w:
			var c := base
			var n1 := fn.get_noise_2d(x, y) * 0.5 + 0.5
			var n2 := fn2.get_noise_2d(x, y) * 0.5 + 0.5
			c = c.darkened(0.25 * n1 + 0.06 * n2)
			# fascia colorata in alto e linea sottile in basso
			if y < 26 or (y > h - 18 and y < h - 12):
				c = c.lerp(band, 0.9)
			# bordo interno
			if x < 6 or x > w - 7 or y < 3 or y > h - 4:
				c = c.darkened(0.18)
			# pieghe a croce
			if abs(x - w / 2) < 1 or abs(y - h / 2) < 1:
				c = c.darkened(0.12)
			# bordi e angoli consumati e macchie d'umidita'
			var ed := minf(minf(x, w - 1 - x), minf(y, h - 1 - y))
			c = c.darkened(clampf(1.0 - ed / 14.0, 0.0, 1.0) * 0.28)
			var st := fn.get_noise_2d(x * 0.4 + 90.0, y * 0.4 + 40.0)
			if st > 0.35:
				c = c.lerp(Color(0.42, 0.3, 0.14), clampf((st - 0.35) * 2.5, 0.0, 0.55))
			img.set_pixel(x, y, c)
	var tx := ImageTexture.create_from_image(img)
	_poster_cache[key] = tx
	return tx

## texture piastrelle: 4x4 piastre da 0,8 m, fughe scure, tono variabile per piastra, granulosita' e chiazze di usura
static func _floor_tile_tex() -> ImageTexture:
	var n := 512
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	var fn := FastNoiseLite.new()
	fn.seed = 31
	fn.frequency = 0.02
	var gn := FastNoiseLite.new()
	gn.seed = 8
	gn.frequency = 0.6
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var tone: Array[float] = []
	for i in 16:
		tone.append(rng.randf_range(0.85, 1.12))
	var ts := n / 4
	for y in n:
		for x in n:
			var tx := x / ts
			var ty := y / ts
			var lx := x % ts
			var ly := y % ts
			var edge := mini(mini(lx, ts - 1 - lx), mini(ly, ts - 1 - ly))
			var v := 0.32 * tone[ty * 4 + tx]
			v *= 0.9 + 0.2 * (fn.get_noise_2d(x, y) * 0.5 + 0.5)
			v *= 0.94 + 0.12 * (gn.get_noise_2d(x, y) * 0.5 + 0.5)
			if edge < 4:
				v *= 0.35
			elif edge < 7:
				v *= 0.8
			var wear := fn.get_noise_2d(x * 2.3 + 90.0, y * 2.3)
			if wear > 0.35:
				v *= 1.0 + (wear - 0.35) * 0.9
			img.set_pixel(x, y, Color(v, v * 1.01, v * 1.03))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _lab_solid(parent: Node3D, pos: Vector3, size: Vector3) -> void:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	cs.position = pos
	b.add_child(cs)
	parent.add_child(b)

## laboratorio dietro il portone (riferimento: laboratorio HL2 buio): cemento, tubi al soffitto, scaffali con vecchi computer, tavoli con monitor CRT,
## parete di vetro, rack in fondo, seconda porta con stella rossa sulla parete sinistra. Al buio finche' non si preme l'interruttore
## sulla parete destra (da cercare con la torcia): poi i neon si accendono a scatti, uno dopo l'altro.
func _lab_room(bk: Node3D, bz: float) -> OmniLight3D:
	# SOLO MURI, tutti uniformi (ripartenza da zero): pavimento, soffitto e quattro pareti dello stesso cemento chiaro; nessun arredo
	var room := Node3D.new()
	room.name = "LaboratorioBunker"
	room.position = Vector3(0, 0, -0.4)
	bk.add_child(room)
	var W := 12.0
	await _yield("_lab_room+:8721")
	var D := 22.5
	var H := 5.0
	var m := Mats.ph("lab_wall", "kit_concrete", Color(0.82, 0.82, 0.8)).duplicate() as StandardMaterial3D
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.45, 0.45, 0.45)
	var mb := MB.new(5)
	mb.box(Transform3D(Basis.IDENTITY, Vector3(0, H + 0.1, -D / 2)), Vector3(W, 0.2, D))
	await _yield("_lab_room+:8728")
	mb.box(Transform3D(Basis.IDENTITY, Vector3(-W / 2 - 0.1, H / 2, -D / 2)), Vector3(0.2, H, D))
	mb.box(Transform3D(Basis.IDENTITY, Vector3(W / 2 + 0.1, H / 2, -D / 2)), Vector3(0.2, H, D))
	var bw2 := (W + 0.4 - 1.5) * 0.5
	mb.box(Transform3D(Basis.IDENTITY, Vector3(-(0.75 + bw2 * 0.5), H / 2, -D - 0.1)), Vector3(bw2, H, 0.2))
	mb.box(Transform3D(Basis.IDENTITY, Vector3((0.75 + bw2 * 0.5), H / 2, -D - 0.1)), Vector3(bw2, H, 0.2))
	mb.box(Transform3D(Basis.IDENTITY, Vector3(0, 2.4 + (H - 2.4) * 0.5, -D - 0.1)), Vector3(1.5, H - 2.4, 0.2))
	# parete d'ingresso rivestita dentro con lo stesso cemento (vano porta 3,0 x 2,7): da dentro non si vede piu' il muro di blocchi
	await _yield("_lab_room:8637")
	var ow := 3.0
	var oh := 2.7
	var sw := (W + 0.4 - ow) * 0.5
	mb.box(Transform3D(Basis.IDENTITY, Vector3(-(ow * 0.5 + sw * 0.5), H / 2, -0.12)), Vector3(sw, H, 0.24))
	mb.box(Transform3D(Basis.IDENTITY, Vector3((ow * 0.5 + sw * 0.5), H / 2, -0.12)), Vector3(sw, H, 0.24))
	mb.box(Transform3D(Basis.IDENTITY, Vector3(0, oh + (H - oh) * 0.5, -0.12)), Vector3(ow, H - oh, 0.24))
	await _yield("_lab_room+:8742")
	room.add_child(MB.instance(mb.commit(m), "MuriUniformi"))
	wall_base = m
	for sx in [-1.0, 1.0]:      # Finiture della sala 1 (lati, fondo col vano della porta, ingresso col vano del portone)
		trim.face(room, Vector3(sx * W / 2, 0, -D), Vector3(sx * W / 2, 0, -0.24), Vector3(-sx, 0, 0), H)
		trim.face(room, Vector3(sx * 0.75, 0, -D), Vector3(sx * W / 2, 0, -D), Vector3.BACK, H, true, false)
		trim.face(room, Vector3(sx * 1.5, 0, -0.24), Vector3(sx * W / 2, 0, -0.24), Vector3.FORWARD, H, true, false)
	trim.face(room, Vector3(-W / 2, 0, -D), Vector3(W / 2, 0, -D), Vector3.BACK, H, false)
	trim.face(room, Vector3(-W / 2, 0, -0.24), Vector3(W / 2, 0, -0.24), Vector3.FORWARD, H, false)
	# pavimento a piastrelle grigio scuro con fughe, piastre di tono diverso e usura
	var fm := StandardMaterial3D.new()
	fm.albedo_texture = _floor_tile_tex()
	fm.roughness = 0.82
	fm.uv1_triplanar = true
	fm.uv1_scale = Vector3(0.3125, 0.3125, 0.3125)
	await _yield("_lab_room+:8749")
	fm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var fmi := MeshInstance3D.new()
	fmi.name = "Pavimento"
	fmi.mesh = Shell.floor_slab(Vector3(W, 0.1, D), fm, 4.0)
	await _yield("_lab_room:8657")
	fmi.position = Vector3(0, -0.05, -D / 2)
	room.add_child(fmi)
	_lab_solid(room, Vector3(0, -0.15, -D / 2), Vector3(W + 0.4, 0.3, D))
	_lab_solid(room, Vector3(0, H + 0.2, -D / 2), Vector3(W + 0.4, 0.4, D))
	_lab_solid(room, Vector3(-W / 2 - 0.1, H / 2, -D / 2), Vector3(0.2, H, D))
	_lab_solid(room, Vector3(W / 2 + 0.1, H / 2, -D / 2), Vector3(0.2, H, D))
	await _yield("_lab_room+:8763")
	_lab_solid(room, Vector3(-(0.75 + bw2 * 0.5), H / 2, -D - 0.1), Vector3(bw2, H, 0.2))
	_lab_solid(room, Vector3((0.75 + bw2 * 0.5), H / 2, -D - 0.1), Vector3(bw2, H, 0.2))
	_lab_solid(room, Vector3(0, 2.4 + (H - 2.4) * 0.5, -D - 0.1), Vector3(1.5, H - 2.4, 0.2))
	# neon appesi al soffitto con catenelle: due per fila, tubo emissivo in un reggineon metallico
	var neon_m := StandardMaterial3D.new()
	neon_m.albedo_color = Color(0.95, 0.97, 1.0)
	neon_m.emission_enabled = true
	await _yield("_lab_room+:8770")
	neon_m.emission = Color(0.9, 0.95, 1.0)
	neon_m.emission_energy_multiplier = 2.5
	var hold_m := StandardMaterial3D.new()
	hold_m.albedo_color = Color(0.2, 0.21, 0.22)
	hold_m.metallic = 0.6
	hold_m.roughness = 0.5
	var nrow := Node3D.new()
	await _yield("_lab_room:8677")
	nrow.name = "NeonAppesi"
	room.add_child(nrow)
	for nz in [-4.0, -11.0, -18.0]:
		for nx in [-3.0, 3.0]:
			var ny := H - 1.0
			var nm := neon_m.duplicate() as StandardMaterial3D
			nm.emission_energy_multiplier = 0.0
			nm.albedo_color = Color(0.55, 0.56, 0.58)
			_neon_fixture(nrow, Vector3(nx, ny, nz), nm)
			var nl := OmniLight3D.new()
			nl.light_color = Color(0.92, 0.96, 1.0)
			nl.light_energy = 0.0
			nl.omni_range = 13.0
			nl.shadow_enabled = false
			nl.position = Vector3(nx, ny - 0.3, nz)
			room.add_child(nl)
			lab_neons.append([nm, nl, 3.4, false, lab_neons.size()])
	# armadietti metallici sulla parete sinistra: due file lunghe, alcune ante aperte
	await _yield("_lab_room+:8796")
	for blk in [[-3.0, 9], [-14.0, 9]]:
		_prop(room, "lab_lockers", Vector3(-W / 2 + 0.28, 0.0, float(blk[0])), PI / 2.0)      # file di armadietti: modello proprio (tools/blender/lab_lockers.py)
	# parete opposta agli armadietti: scrivanie con monitor CRT, scaffali con apparecchiature, rack; carte sparse a terra (stile laboratorio HL2)
	await _yield("_lab_room:8698")
	var dp := PB.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1509
	var rx := W / 2
	for dz in [-3.5, -8.5, -13.5, -18.5]:
		var dx := rx - 0.45
		_prop(room, "lab_desk2", Vector3(dx, 0.0, dz), -PI / 2.0)      # scrivania doppia con CRT, tastiere e sedia: modello proprio (tools/blender/lab_desk2.py)
	# scaffali con apparecchiature tra le scrivanie e rack in fondo
	await _yield("_lab_room+:8808")
	for sz in [-6.0, -11.0, -16.0]:
		var sx := rx - 0.3
		_prop(room, "lab_shelf_equip", Vector3(sx, 0.0, sz), -PI / 2.0)      # scaffale con apparecchiature: modello proprio (tools/blender/lab_shelf_equip.py)
	for rz in [-20.4, -21.2]:
		_prop(room, "rack_server_0" if rz < -20.8 else "rack_server_1", Vector3(rx - 0.5, 0.0, rz), -PI / 2.0)      # rack server (modello proprio)
	room.add_child(dp.build("ScrivanieImpianti"))
	_lab_solid(room, Vector3(rx - 0.45, 0.4, -11.0), Vector3(0.85, 0.8, 18.0))
	# carte sparse a terra
	await _yield("_lab_room+:8816")
	var pm := MB.new(6)
	await _tick()
	for k in 60:
		var px := rng.randf_range(0.0, rx - 1.2)
		var pz := rng.randf_range(-D + 1.0, -1.5)
		var pr := Basis(Vector3.UP, rng.randf_range(0, TAU))
		pm.box(Transform3D(pr, Vector3(px, 0.005 + rng.randf() * 0.004, pz)), Vector3(0.21, 0.004, 0.297))
	await _yield("_lab_room:8721")
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.9, 0.88, 0.8)
	pmat.roughness = 0.95
	room.add_child(MB.instance(pm.commit(pmat), "CarteSparse"))
	# impianti sulle pareti: quadri elettrici, banchi di monitor, manifesti in cirillico sulla base
	var wp := PB.new()
	await _yield("_lab_room+:8830")
	var wall_specs := [
		[Vector3(0, 0, 1), Vector3(0, 0, -D)],             # parete di fondo, normale +Z
		[Vector3(0, 0, -1), Vector3(0, 0, -0.24)],         # parete d'ingresso, normale -Z
		[Vector3(1, 0, 0), Vector3(-W / 2, 0, 0)],         # parete sinistra
		[Vector3(-1, 0, 0), Vector3(W / 2, 0, 0)]]         # parete destra
	var cabs := [[0, 3.4], [0, 4.25], [1, -4.6], [1, -3.7], [2, -13.2]]
	for cb in cabs:
		var ws: Array = wall_specs[cb[0]]
		var wn: Vector3 = ws[0]
		var wo: Vector3 = ws[1]
		var tg := Vector3(wn.z, 0, -wn.x) if absf(wn.x) > 0.5 else Vector3(1, 0, 0)
		var along: float = cb[1]
		var base := wo + (tg * along if absf(wn.x) < 0.5 else Vector3(0, 0, along))
		_prop(room, "wall_cab_tall" if cb[0] != 2 else "wall_cab_small", base + Vector3(0, 0.0 if cb[0] != 2 else 1.1, 0), atan2(wn.x, wn.z))      # quadro elettrico a muro: modello proprio (tools/blender/wall_gear.py)
	# banchi di monitor a muro (2x2 schermi per banco)
	await _yield("_lab_room:8742")
	var banks := [[0, 2.0, 1.7], [2, -11.7, 1.9], [3, -1.0, 1.9]]
	for bk2 in banks:
		var ws2: Array = wall_specs[bk2[0]]
		var n2: Vector3 = ws2[0]
		var o2: Vector3 = ws2[1]
		var t2 := Vector3(1, 0, 0) if absf(n2.z) > 0.5 else Vector3(0, 0, 1)
		var c2: Vector3 = o2 + t2 * float(bk2[1])
		if absf(n2.x) > 0.5:
			c2 = Vector3(o2.x, 0, float(bk2[1]))
		_prop(room, "wall_monitor_bank", c2 + Vector3(0, float(bk2[2]) - 0.24, 0), atan2(n2.x, n2.z))      # banco di 4 monitor CRT: modello proprio
	await _yield("_lab_room+:8856")
	room.add_child(wp.build("ImpiantiParete"))
	# manifesti della prima sala (immagini di Gemini): Lenin sopra la prima fila di armadietti, falce e martello sulla seconda; solo elementi di scena
	var lp_q := Gear.image_quad(room, "poster_lenin_01", Vector3(-W / 2 + 0.012, 1.75, -8.9), PI / 2.0, Vector2(1.03, 1.55))      # ad altezza occhi nel tratto di parete sgombro tra le due file di armadietti (niente quadri o monitor davanti)
	lp_q.rotation.z = 0.07      # appeso storto: la fuga e' stata improvvisa
	await _tick()
	var hp_q := Gear.image_quad(room, "poster_falcemartello_01", Vector3(-W / 2 + 0.012, 1.75, -10.1), PI / 2.0, Vector2(1.03, 1.55))
	hp_q.rotation.z = -0.2      # penzola da un solo angolo
	# un secondo esemplare caduto a terra davanti agli armadietti, calpestato
	await _yield("_lab_room+:8864")
	var fp_q := Gear.image_quad(room, "poster_falcemartello_01", Vector3(-W / 2 + 1.5, 0.014, -17.8), 0.0, Vector2(0.9, 1.35))
	fp_q.rotation = Vector3(-PI / 2, 0.0, 0.7)
	await _yield("_lab_room:8762")
	fp_q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# una sola grande carta geografica appesa alla parete sinistra, sopra il tavolo dei fascicoli
	var mp3 := MeshInstance3D.new()
	var mbm := BoxMesh.new()
	mbm.size = Vector3(2.2, 1.5, 0.02)
	mp3.mesh = mbm
	await _yield("_lab_room+:8873")
	var mmt := StandardMaterial3D.new()
	mmt.albedo_texture = _map_tex()
	mmt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mmt.roughness = 0.9
	mp3.material_override = mmt
	mp3.position = Vector3(-W / 2 + 0.012, 3.7, -11.0)
	mp3.rotation.y = PI / 2
	await _yield("_lab_room+:8880")
	room.add_child(mp3)
	_prop(room, "board_frame_map", Vector3(-W / 2 + 0.006, 3.7, -11.0), PI / 2)
	await _yield("_lab_room:8782")
	_label(room, "БАЗА «ЛЕНИН»", Vector3(-W / 2 + 0.03, 4.62, -11.0), PI / 2, 0.09, Color(0.85, 0.82, 0.7, 1.0))
	# grosso generatore dell'intera base, nell'angolo in fondo a sinistra, con il quadro comandi sul lato verso la sala e due rack di computer accanto
	await _yield("_lab_room+:8894")
	var gx := -4.0
	var gzc := -21.5
	_prop(room, "base_generator", Vector3(gx, 0.0, gzc), 0.0)      # generatore: modello proprio (tools/blender/base_generator.py)
	await _tick()
	for gm in 2:                                                                         # manometri con quadrante e lancetta
		var gq := MeshInstance3D.new()
		var gqm := QuadMesh.new()
		gqm.size = Vector2(0.22, 0.22)
		gq.mesh = gqm
		var gmt := StandardMaterial3D.new()
		gmt.albedo_texture = _dial_tex(0.75, 6)
		gmt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		gq.material_override = gmt
		gq.position = Vector3(gx + 0.0 + float(gm) * 0.4, 1.08, gzc + 0.738)
		room.add_child(gq)
		var gnp := PB.new()
		gnp.box(Vector3(gq.position.x + 0.03, 1.12, gzc + 0.745), Vector3(0.008, 0.08, 0.004), "red", Vector3(0, 0, -0.6 + float(gm) * 0.9))
		room.add_child(gnp.build("LancettaManometro%d" % gm))
	await _yield("_lab_room:8806")
	var gcm := StandardMaterial3D.new()
	gcm.albedo_color = Color(0.04, 0.04, 0.045)
	gcm.roughness = 0.45
	for ck2 in 3:                                                                        # grossi cavi di gomma dalla sommita' al soffitto
		var gx0: float = gx + 0.15 + float(ck2) * 0.32
		var gpts: Array[Vector3] = []
		for q in 13:
			var tq2 := float(q) / 12.0
			gpts.append(Vector3(gx0 + sin(tq2 * 3.0 + float(ck2)) * 0.12, 1.95 + tq2 * 3.0, gzc - 0.15 * tq2 + sin(tq2 * 5.0) * 0.1))
		var gcab := _cable_mesh(gpts, 0.045)
		gcab.material_override = gcm
		gcab.name = "CavoGomma%d" % ck2
		room.add_child(gcab)
	await _yield("_lab_room+:8926")
	_label(room, "ГЕНЕРАТОР № 1", Vector3(gx + 0.55, 1.45, gzc + 0.745), 0.0, 0.062, Color(0.95, 0.85, 0.25, 1.0), true, 1.5)
	_label(room, "ПУСК", Vector3(gx - 0.95, 0.72, gzc + 0.76), 0.0, 0.06, Color(0.9, 0.9, 0.85, 1.0), true)
	_lab_solid(room, Vector3(gx, 0.9, gzc), Vector3(3.2, 1.8, 1.5))
	var rp := PB.new()
	var led_m := StandardMaterial3D.new()
	lab_led_m = led_m
	led_m.albedo_color = Color(0.1, 0.12, 0.1)
	await _yield("_lab_room:8826")
	led_m.emission_enabled = true
	led_m.emission = Color(0.2, 1.0, 0.35)
	led_m.emission_energy_multiplier = 0.0
	var led_mb := MB.new(9)
	for rxx in [-2.0, -1.3]:
		rp.rbox(Vector3(rxx, 1.05, gzc + 0.1), Vector3(0.62, 2.1, 0.8), 0.02, "dark")
		for ry2 in [0.3, 0.62, 0.94, 1.26, 1.58, 1.9]:
			rp.rbox(Vector3(rxx, ry2, gzc + 0.52), Vector3(0.54, 0.24, 0.04), 0.005, "grey")
			led_mb.box(Transform3D(Basis.IDENTITY, Vector3(rxx + 0.2, ry2 + 0.06, gzc + 0.545)), Vector3(0.05, 0.03, 0.01))
			led_mb.box(Transform3D(Basis.IDENTITY, Vector3(rxx + 0.12, ry2 + 0.06, gzc + 0.545)), Vector3(0.03, 0.03, 0.01))
	await _yield("_lab_room+:8944")
	room.add_child(rp.build("RackGeneratore"))
	room.add_child(MB.instance(led_mb.commit(led_m), "LedRack"))
	_lab_solid(room, Vector3(-1.65, 1.05, gzc + 0.1), Vector3(1.4, 2.1, 0.8))
	var gen_it := Interactable.new()
	lab_gen_it = gen_it
	gen_it.prompt = "LBL_GENERATOR"
	gen_it.reach = 2.4
	await _yield("_lab_room+:8951")
	gen_it.position = Vector3(gx - 0.95, 1.1, gzc + 1.0)
	gen_it.callback = func():
		if lab_power:
			return
		lab_power = true
		gen_it.enabled = false
		Sfx.play("note")
		GameState.say("MSG_LAB_GEN_ON")
		var twg := create_tween()
		twg.tween_property(led_m, "emission_energy_multiplier", 3.0, 2.0)
		if lab_reader_mat != null:
			lab_reader_mat.emission = Color(0.1, 1.0, 0.2)
		if lab_screen_mat != null:
			lab_screen_mat.emission_energy_multiplier = 1.6
		_lab_corridor_on()
		_lab_power_on()
	await _yield("_lab_room:8859")
	room.add_child(gen_it)
	# molti cavi al generatore: risalite verso un canale portacavi al soffitto, canale lungo la sala con derivazioni alle scrivanie e ai quadri, cavi a terra verso i rack
	var cb_black := MB.new(21)
	var cb_red := MB.new(22)
	var cb_yel := MB.new(23)
	var gen_tops := [Vector3(gx - 1.2, 1.8, gzc - 0.3), Vector3(gx - 0.8, 1.8, gzc + 0.1), Vector3(gx - 0.3, 1.95, gzc - 0.2), Vector3(gx + 0.2, 1.95, gzc + 0.2), Vector3(gx + 0.7, 1.95, gzc - 0.3), Vector3(gx + 1.2, 1.8, gzc + 0.1), Vector3(gx + 1.4, 1.8, gzc - 0.3)]
	await _yield("_lab_room+:8974")
	for gi in gen_tops.size():
		var gt: Vector3 = gen_tops[gi]
		var lane := -0.15 + gi * 0.05
		var tgt: MB = cb_red if gi % 3 == 0 else (cb_yel if gi % 3 == 1 else cb_black)
		tgt.beam(gt, Vector3(gt.x, 4.6, gt.z), 0.06, 0.06)
		tgt.beam(Vector3(gt.x, 4.6, gt.z), Vector3(lane, 4.66, gt.z + 0.0), 0.06, 0.06)
		tgt.beam(Vector3(lane, 4.66, gzc), Vector3(lane, 4.66, -2.0), 0.05, 0.05)
	await _yield("_lab_room+:8981")
	var tray := PB.new()
	tray.rbox(Vector3(0, 4.74, -11.5), Vector3(0.55, 0.05, 19.5), 0.006, "grey")
	await _tick()
	for tz in range(0, 20):
		tray.rbox(Vector3(0, 4.7, -2.0 - tz * 1.0), Vector3(0.6, 0.03, 0.05), 0.004, "dark")
	room.add_child(tray.build("CanalePortacavi"))
	for dz in [-3.5, -8.5, -13.5, -18.5]:
		cb_black.beam(Vector3(0.0, 4.66, dz), Vector3(5.8, 4.66, dz), 0.05, 0.05)
		cb_red.beam(Vector3(0.05, 4.62, dz), Vector3(5.85, 4.62, dz), 0.04, 0.04)
		if dz == -3.5 or dz == -18.5:
			cb_black.beam(Vector3(5.8, 4.66, dz), Vector3(5.8, 1.1, dz), 0.05, 0.05)
			cb_yel.beam(Vector3(5.85, 4.62, dz), Vector3(5.85, 0.8, dz + 0.08), 0.04, 0.04)
	await _yield("_lab_room:8884")
	for sz in [-6.0, -11.0, -16.0]:
		cb_black.beam(Vector3(0.0, 4.66, sz), Vector3(5.6, 4.66, sz), 0.04, 0.04)
		if sz != -11.0:
			cb_black.beam(Vector3(5.6, 4.66, sz), Vector3(5.6, 2.4, sz), 0.04, 0.04)
	for lz in [-8.0, -13.8, -19.0]:
		cb_yel.beam(Vector3(-0.05, 4.62, lz), Vector3(-5.7, 4.62, lz), 0.04, 0.04)
		cb_black.beam(Vector3(-5.7, 4.62, lz), Vector3(-5.7, 3.0, lz), 0.04, 0.04)
	await _yield("_lab_room+:9001")
	room.add_child(MB.instance(cb_black.commit(Mats.plain(Color(0.04, 0.04, 0.045), 0.55)), "CaviNeri"))
	room.add_child(MB.instance(cb_red.commit(Mats.plain(Color(0.45, 0.04, 0.03), 0.55)), "CaviRossi"))
	room.add_child(MB.instance(cb_yel.commit(Mats.plain(Color(0.75, 0.6, 0.08), 0.55)), "CaviGialli"))
	# SALA 2, dietro la porta di vetro: stesso stile della sala 1, vuota, con una porta per lato (uffici a destra, guardaroba a sinistra, laboratori di fronte), neon appesi e un cadavere in camice bianco
	var W2 := 10.0
	var D2 := 12.0
	var H2 := 4.5
	await _yield("_lab_room+:9008")
	var s2 := Node3D.new()
	s2.name = "Sala2"
	s2.position = Vector3(0, 0, -D - 0.2)
	room.add_child(s2)
	var mb2 := MB.new(33)
	mb2.box(Transform3D(Basis.IDENTITY, Vector3(0, H2 + 0.1, -D2 / 2)), Vector3(W2 + 0.4, 0.2, D2 + 0.2))
	# parete sinistra con il vano della porta aperta del guardaroba (z da -6,75 a -5,25, alto 2,35)
	await _yield("_lab_room:8905")
	mb2.box(Transform3D(Basis.IDENTITY, Vector3(-W2 / 2 - 0.1, H2 / 2, -2.625)), Vector3(0.2, H2, 5.25))
	mb2.box(Transform3D(Basis.IDENTITY, Vector3(-W2 / 2 - 0.1, H2 / 2, -(6.75 + (D2 - 6.75) / 2))), Vector3(0.2, H2, D2 - 6.75 + 0.2))
	mb2.box(Transform3D(Basis.IDENTITY, Vector3(-W2 / 2 - 0.1, 2.35 + (H2 - 2.35) / 2, -6.0)), Vector3(0.2, H2 - 2.35, 1.5))
	mb2.box(Transform3D(Basis.IDENTITY, Vector3(W2 / 2 + 0.1, H2 / 2, -2.625)), Vector3(0.2, H2, 5.25))
	mb2.box(Transform3D(Basis.IDENTITY, Vector3(W2 / 2 + 0.1, H2 / 2, -(6.75 + (D2 - 6.75) / 2))), Vector3(0.2, H2, D2 - 6.75 + 0.2))
	mb2.box(Transform3D(Basis.IDENTITY, Vector3(W2 / 2 + 0.1, 2.35 + (H2 - 2.35) / 2, -6.0)), Vector3(0.2, H2 - 2.35, 1.5))
	await _yield("_lab_room+:9022")
	var fwx := (W2 + 0.4 - 1.5) * 0.5       # parete di fondo con il vano della porta LABORATORIES (1,5 x 2,4)
	mb2.box(Transform3D(Basis.IDENTITY, Vector3(-(0.75 + fwx * 0.5), H2 / 2, -D2 - 0.1)), Vector3(fwx, H2, 0.2))
	mb2.box(Transform3D(Basis.IDENTITY, Vector3((0.75 + fwx * 0.5), H2 / 2, -D2 - 0.1)), Vector3(fwx, H2, 0.2))
	mb2.box(Transform3D(Basis.IDENTITY, Vector3(0, 2.4 + (H2 - 2.4) * 0.5, -D2 - 0.1)), Vector3(1.5, H2 - 2.4, 0.2))
	# parete d'ingresso della sala 2 (lato dentro): fasce attorno al vano della porta di vetro
	var sw2 := (W2 - 1.5) * 0.5
	mb2.box(Transform3D(Basis.IDENTITY, Vector3(-(0.75 + sw2 * 0.5), H2 / 2, 0.0)), Vector3(sw2, H2, 0.06))
	await _yield("_lab_room+:9029")
	mb2.box(Transform3D(Basis.IDENTITY, Vector3((0.75 + sw2 * 0.5), H2 / 2, 0.0)), Vector3(sw2, H2, 0.06))
	mb2.box(Transform3D(Basis.IDENTITY, Vector3(0, 2.4 + (H2 - 2.4) * 0.5, 0.0)), Vector3(1.5, H2 - 2.4, 0.06))
	s2.add_child(MB.instance(mb2.commit(m), "MuriSala2"))
	for sx in [-1.0, 1.0]:      # Finiture della sala 2 (i lati saltano i vani delle porte a z = -6)
		var wx := float(sx) * W2 / 2
		trim.face(s2, Vector3(wx, 0, 0), Vector3(wx, 0, -5.25), Vector3(-sx, 0, 0), H2, true, false)
		trim.face(s2, Vector3(wx, 0, -6.75), Vector3(wx, 0, -D2), Vector3(-sx, 0, 0), H2, true, false)
		trim.face(s2, Vector3(wx, 0, 0), Vector3(wx, 0, -D2), Vector3(-sx, 0, 0), H2, false)
		trim.face(s2, Vector3(sx * 0.75, 0, -D2), Vector3(wx, 0, -D2), Vector3.BACK, H2, true, false)
		trim.face(s2, Vector3(sx * 0.75, 0, -0.03), Vector3(wx, 0, -0.03), Vector3.FORWARD, H2, true, false)
	trim.face(s2, Vector3(-W2 / 2, 0, -D2), Vector3(W2 / 2, 0, -D2), Vector3.BACK, H2, false)
	var f2 := MeshInstance3D.new()
	f2.name = "PavimentoSala2"
	await _yield("_lab_room:8925")
	f2.mesh = Shell.floor_slab(Vector3(W2, 0.1, D2), fm, 4.0)
	f2.position = Vector3(0, -0.05, -D2 / 2)
	s2.add_child(f2)
	await _tick()
	_lab_solid(s2, Vector3(0, -0.15, -D2 / 2), Vector3(W2 + 0.4, 0.3, D2 + 0.2))
	await _yield("_lab_room+:9043")
	_lab_solid(s2, Vector3(0, H2 + 0.2, -D2 / 2), Vector3(W2 + 0.4, 0.4, D2 + 0.2))
	_lab_solid(s2, Vector3(-W2 / 2 - 0.1, H2 / 2, -2.625), Vector3(0.2, H2, 5.25))
	_lab_solid(s2, Vector3(-W2 / 2 - 0.1, H2 / 2, -(6.75 + (D2 - 6.75) / 2)), Vector3(0.2, H2, D2 - 6.75 + 0.2))
	_lab_solid(s2, Vector3(-W2 / 2 - 0.1, 2.35 + (H2 - 2.35) / 2, -6.0), Vector3(0.2, H2 - 2.35, 1.5))
	_lab_solid(s2, Vector3(W2 / 2 + 0.1, H2 / 2, -2.625), Vector3(0.2, H2, 5.25))
	_lab_solid(s2, Vector3(W2 / 2 + 0.1, H2 / 2, -(6.75 + (D2 - 6.75) / 2)), Vector3(0.2, H2, D2 - 6.75 + 0.2))
	_lab_solid(s2, Vector3(W2 / 2 + 0.1, 2.35 + (H2 - 2.35) / 2, -6.0), Vector3(0.2, H2 - 2.35, 1.5))
	await _yield("_lab_room+:9050")
	_lab_solid(s2, Vector3(-(0.75 + fwx * 0.5), H2 / 2, -D2 - 0.1), Vector3(fwx, H2, 0.2))
	_lab_solid(s2, Vector3((0.75 + fwx * 0.5), H2 / 2, -D2 - 0.1), Vector3(fwx, H2, 0.2))
	_lab_solid(s2, Vector3(0, 2.4 + (H2 - 2.4) * 0.5, -D2 - 0.1), Vector3(1.5, H2 - 2.4, 0.2))
	sala2_node = s2
	# neon appesi (si accendono col generatore, come quelli della sala 1)
	var n2row := Node3D.new()
	n2row.name = "NeonSala2"
	await _yield("_lab_room:8945")
	s2.add_child(n2row)
	for nz in [-3.5, -8.5]:
		for nx in [-2.5, 2.5]:
			var ny := H2 - 1.0
			var nm2 := neon_m.duplicate() as StandardMaterial3D
			nm2.emission_energy_multiplier = 0.0
			nm2.albedo_color = Color(0.55, 0.56, 0.58)
			_neon_fixture(n2row, Vector3(nx, ny, nz), nm2)
			var nl2 := OmniLight3D.new()
			nl2.light_color = Color(0.92, 0.96, 1.0)
			nl2.light_energy = 0.0
			nl2.omni_range = 13.0
			nl2.shadow_enabled = false
			nl2.position = Vector3(nx, ny - 0.3, nz)
			s2.add_child(nl2)
			if nx > 0.0 and nz < -8.0:
				nl2.queue_free()      # questo neon e' guasto: spento per sempre
			else:
				lab_neons.append([nm2, nl2, 3.4, false, lab_neons.size()])
	# cavi degli impianti lungo le pareti della sala 2
	await _yield("_lab_room:8965")
	var wc := MB.new(55)
	for cy in [3.6, 3.72, 3.84]:
		wc.beam(Vector3(-W2 / 2 + 0.05, cy, -0.5), Vector3(-W2 / 2 + 0.05, cy, -5.0), 0.035, 0.035)
		wc.beam(Vector3(-W2 / 2 + 0.05, cy + 0.0, -7.0), Vector3(-W2 / 2 + 0.05, cy, -D2 + 0.1), 0.035, 0.035)
		wc.beam(Vector3(W2 / 2 - 0.05, cy + 0.4, -0.5), Vector3(W2 / 2 - 0.05, cy + 0.4, -D2 + 0.1), 0.035, 0.035)
		wc.beam(Vector3(-W2 / 2 + 0.1, cy, -D2 + 0.05), Vector3(-0.9, cy, -D2 + 0.05), 0.035, 0.035)
	await _yield("_lab_room+:9085")
	wc.beam(Vector3(-W2 / 2 + 0.05, 3.6, -9.5), Vector3(-W2 / 2 + 0.05, 0.3, -9.5), 0.04, 0.04)
	wc.beam(Vector3(W2 / 2 - 0.05, 4.12, -2.5), Vector3(W2 / 2 - 0.05, 0.4, -2.5), 0.04, 0.04)
	s2.add_child(MB.instance(wc.commit(Mats.plain(Color(0.04, 0.04, 0.045), 0.6)), "CaviSala2"))
	var wc2 := MB.new(56)
	wc2.beam(Vector3(W2 / 2 - 0.05, 4.36, -0.5), Vector3(W2 / 2 - 0.05, 4.36, -D2 + 0.1), 0.035, 0.035)
	wc2.beam(Vector3(-W2 / 2 + 0.05, 3.96, -7.0), Vector3(-W2 / 2 + 0.05, 3.96, -D2 + 0.1), 0.035, 0.035)
	s2.add_child(MB.instance(wc2.commit(Mats.plain(Color(0.65, 0.05, 0.04), 0.6)), "CaviRossiSala2"))
	# aeratori a soffitto con fumo tossico
	await _yield("_lab_room+:9093")
	for av2 in [Vector3(-2.0, H2, -3.0), Vector3(2.5, H2, -10.0), Vector3(-2.5, H2, -9.5)]:
		_vent(s2, av2)
	_cart(s2, Vector3(-3.7, 0.0, -9.6))
	# grande mappa del complesso sotterraneo sulla parete destra
	var gmq := MeshInstance3D.new()
	var gqm := QuadMesh.new()
	await _yield("_lab_room:8985")
	gqm.size = Vector2(3.0, 2.0)
	gmq.mesh = gqm
	var gmm := StandardMaterial3D.new()
	gmm.albedo_texture = _complex_map_tex()
	gmm.roughness = 0.85
	gmq.material_override = gmm
	await _yield("_lab_room+:9106")
	gmq.position = Vector3(W2 / 2 - 0.02, 2.3, -9.6)
	gmq.rotation.y = -PI / 2
	s2.add_child(gmq)
	await _yield("_lab_room+:9113")
	_prop(s2, "board_frame_plan", Vector3(W2 / 2 - 0.005, 2.3, -9.6), -PI / 2)
	_label(s2, "ПЛАН КОМПЛЕКСА", Vector3(W2 / 2 - 0.05, 3.55, -9.6), -PI / 2, 0.14, Color(0.85, 0.82, 0.7, 1.0))
	for mr in MAP_ROOMS:
		var mp2 := _map_px_world(float(mr[1]) + float(mr[3]) * 0.5, float(mr[2]) + float(mr[4]) * 0.5)
		_label(s2, String(mr[0]), Vector3(W2 / 2 - 0.045, 2.3 + mp2.y, -9.6 + mp2.x), -PI / 2, 0.075, Color(0.08, 0.12, 0.3, 0.95))
	await _yield("_lab_room:9005")
	_label(s2, "ВЫ ЗДЕСЬ", Vector3(W2 / 2 - 0.045, 2.3 + _map_px_world(384, 285).y, -9.6 + _map_px_world(384, 285).x), -PI / 2, 0.06, Color(0.6, 0.05, 0.04, 1.0))
	_label(s2, "МАСШТАБ 1:500   ГЛУБИНА -49 м", Vector3(W2 / 2 - 0.045, 2.3 - 0.9, -9.6 - 0.9), -PI / 2, 0.045, Color(0.08, 0.12, 0.3, 0.9))
	# tre porte con targa in cirillico e italiano: destra uffici (vetro, chiusa), sinistra guardaroba (aperta), di fronte laboratori (vetro, chiusa)
	_sala2_door(s2, Vector3(W2 / 2, 0, -6.0), -PI / 2, "ОФИСЫ", "OFFICES", "glass")
	_sala2_door(s2, Vector3(-W2 / 2, 0, -6.0), PI / 2, "ГАРДЕРОБ", "CLOAKROOM", "open")
	_sala2_door(s2, Vector3(0, 0, -D2), 0.0, "ЛАБОРАТОРИИ", "LABORATORIES", "glass")
	await _yield("_lab_room+:9127")
	_cloakroom(s2, m, fm, W2)
	await _bathroom(s2, m, fm, W2)
	await _tick()
	await _sala4(s2, m, fm, W2)
	await _tick()
	await _lab_approach(s2, m, fm, D2, 20.0)
	await _laboratory(s2, m, fm, D2 + 20.0)
	# scritta dipinta sulla parete di fondo: sala 2
	await _yield("_lab_room+:9135")
	_label(s2, "ЗАЛ № 2", Vector3(-3.3, 2.9, -D2 + 0.02), 0.0, 0.55, Color(0.12, 0.11, 0.1, 0.9), true)
	_label(s2, "ROOM 2", Vector3(-3.3, 2.25, -D2 + 0.02), 0.0, 0.28, Color(0.12, 0.11, 0.1, 0.85))
	_corpse_cad(s2, Vector3(1.6, 0.0, -7.6), -0.45, "spedizione_supino")
	_search_body(s2, Vector3(1.6, 0.5, -7.6), 3)
	# aeratori a soffitto: bocchette con griglia da cui scende un filo di fumo verde tossico (poco, ma visibile anche al buio)
	var puff := ExplosiveBarrel._puff_tex()
	await _yield("_lab_room:9025")
	for av in [Vector3(-1.9, H, -7.5), Vector3(1.9, H, -13.5), Vector3(-1.9, H, -18.5), Vector3(2.3, H, -3.0)]:
		var ap := PB.new()
		ap.rcyl(av + Vector3(0, -0.06, 0), 0.4, 0.12, "dark", 1, 0.01, 16)
		ap.rcyl(av + Vector3(0, -0.13, 0), 0.34, 0.03, "grey", 1, 0.005, 16)
		for gk in range(-3, 4):
			ap.rbox(av + Vector3(gk * 0.08, -0.16, 0), Vector3(0.025, 0.02, 0.56), 0.003, "dark")
		room.add_child(ap.build("Aeratore"))
		var ag := CPUParticles3D.new()
		ag.name = "FumoAeratore"
		ag.amount = 9
		ag.lifetime = 5.0
		ag.preprocess = 5.0
		ag.position = av + Vector3(0, -0.2, 0)
		ag.direction = Vector3(0.15, -1.0, 0.1)
		ag.spread = 28.0
		ag.initial_velocity_min = 0.12
		ag.initial_velocity_max = 0.3
		ag.gravity = Vector3(0, -0.04, 0)
		ag.scale_amount_min = 0.5
		ag.scale_amount_max = 0.9
		var agc := Curve.new()
		agc.add_point(Vector2(0, 0.4))
		agc.add_point(Vector2(1, 1.8))
		ag.scale_amount_curve = agc
		var agr := Gradient.new()
		agr.offsets = PackedFloat32Array([0.0, 0.25, 0.7, 1.0])
		agr.colors = PackedColorArray([Color(0.4, 1.0, 0.3, 0.0), Color(0.4, 1.0, 0.3, 0.4), Color(0.3, 0.9, 0.25, 0.25), Color(0.3, 0.8, 0.2, 0.0)])
		ag.color_ramp = agr
		var aq := QuadMesh.new()
		aq.size = Vector2(1.0, 1.0)
		ag.mesh = aq
		var am := StandardMaterial3D.new()
		am.albedo_texture = puff
		am.vertex_color_use_as_albedo = true
		am.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		am.billboard_keep_scale = true
		am.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		am.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		am.cull_mode = BaseMaterial3D.CULL_DISABLED
		ag.material_override = am
		room.add_child(ag)
	# distributori automatici sulla parete d'ingresso a destra della porta, in stile HL: soda arancione con scritta grande e colonna di tasti, due macchine con vetrina
	await _yield("_lab_room:9067")
	room_pts["hall1"] = [room, Vector3(0.0, 0.15, -6.0)]
	room_pts["vend"] = [room, Vector3(3.5, 0.15, -3.3)]
	var vdefs := [[2.2, 0], [3.5, 1], [4.8, 2]]
	for vd in vdefs:
		var vx: float = vd[0]
		var kind: int = vd[1]
		# modello proprio con tre varianti di colore: corpo con spessore, vetrina, pulsanti rilevati, vano di prelievo
		_prop(room, ["vending_orange", "vending_blue", "vending_green"][kind], Vector3(vx, 0.0, -0.66), PI)
		if kind == 2:
			Secrets.register_spot("seal5", room)
			_rare_ruble(room, Vector3(vx, 1.95, -0.66), "b")
		_lab_solid(room, Vector3(vx, 0.95, -0.66), Vector3(1.1, 1.9, 0.8))
		var vit := Interactable.new()
		vit.prompt = ["LBL_BUY_COLA", "LBL_BUY_COFFEE", "LBL_BUY_SNACK"][kind]
		vit.reach = 1.6
		vit.position = Vector3(vx - 0.1, 1.2, -1.45)
		vit.callback = func():
			if not lab_power:
				GameState.say("MSG_VENDING_OFF")
				return
			var price := 2 if kind == 2 else 3
			if not GameState.spend_rubles(price):
				GameState.say("MSG_NO_RUBLES")
				return
			Sfx.play("pickup")
			if kind == 0:
				GameState.add_health(12)
				GameState.say("MSG_BOUGHT_COLA")
			elif kind == 1:
				GameState.add_battery(0.35)
				GameState.say("MSG_BOUGHT_COFFEE")
			else:
				GameState.add_health(8)
				GameState.say("MSG_BOUGHT_SNACK")
				snack_buys += 1
				if snack_buys >= 3 and not Secrets.seals.has(5):          # segreto: al terzo snack il distributore si inceppa e lascia cadere un sigillo
					get_tree().create_timer(1.2).timeout.connect(func():
						GameState.say("MSG_SEAL5_JAM")
						Secrets.claim_seal(5))
		room.add_child(vit)
	# scritta dipinta sulla parete destra: sala 1
	await _yield("_lab_room:9108")
	_label(room, "ЗАЛ № 1", Vector3(W / 2 - 0.02, 3.55, -11.0), -PI / 2, 0.6, Color(0.12, 0.11, 0.1, 0.9), true)
	_label(room, "ROOM 1", Vector3(W / 2 - 0.02, 2.95, -11.0), -PI / 2, 0.3, Color(0.12, 0.11, 0.1, 0.85))
	# interruttore dei neon all'inizio della sala, sulla parete destra vicino alla porta
	var swp := PB.new()
	swp.rbox(Vector3(W / 2 - 0.03, 1.3, -1.6), Vector3(0.06, 0.2, 0.13), 0.005, "grey")
	swp.rbox(Vector3(W / 2 - 0.07, 1.31, -1.6), Vector3(0.04, 0.07, 0.03), 0.004, "dark")
	await _yield("_lab_room+:9233")
	room.add_child(swp.build("InterruttoreNeon"))
	var sled_m := StandardMaterial3D.new()
	sled_m.albedo_color = Color(0.3, 0.02, 0.02)
	sled_m.emission_enabled = true
	sled_m.emission = Color(1.0, 0.15, 0.05)
	sled_m.emission_energy_multiplier = 2.5
	var sled := MeshInstance3D.new()
	await _yield("_lab_room+:9240")
	sled.mesh = Shell.mesh("radio_lens")
	sled.rotation.y = -PI / 2
	sled.scale = Vector3(0.25, 0.83, 1.33)
	sled.material_override = sled_m
	sled.position = Vector3(W / 2 - 0.07, 1.4, -1.6)
	room.add_child(sled)
	lab_switch_led = sled_m
	await _yield("_lab_room:9128")
	var lsw := Interactable.new()
	lsw.prompt = "LBL_LAB_SWITCH"
	lsw.reach = 2.2
	lsw.position = Vector3(W / 2 - 0.4, 1.3, -1.6)
	lsw.callback = func():
		if lab_lit:
			return
		if not lab_power:
			GameState.say("MSG_LAB_NO_POWER")
		return
	await _yield("_lab_room+:9258")
	room.add_child(lsw)
	# tavolo tra le due file di armadietti con i fascicoli da leggere
	var tp := PB.new()
	var tx := -W / 2 + 0.55
	var tcz := -11.0
	tp.rbox(Vector3(tx, 0.76, tcz), Vector3(0.9, 0.05, 2.6), 0.01, "wood")
	for ty in [-1.2, 1.2]:
		for tdx in [-0.38, 0.38]:
			tp.rbox(Vector3(tx + tdx, 0.37, tcz + ty), Vector3(0.05, 0.74, 0.05), 0.004, "dark")
	await _yield("_lab_room+:9267")
	var cov := ["olive", "blue", "grey", "dark"]
	await _yield("_lab_room:9148")
	for k in 4:
		var dz := tcz - 0.95 + k * 0.63
		tp.rbox(Vector3(tx + 0.05, 0.8, dz), Vector3(0.34, 0.04, 0.25), 0.004, cov[k], Vector3(0, 90 + rng.randf_range(-10, 10), 0))
		tp.rbox(Vector3(tx + 0.05, 0.83, dz), Vector3(0.3, 0.02, 0.21), 0.003, "paper", Vector3(0, 90 + rng.randf_range(-14, 14), 0))
	tp.rbox(Vector3(tx - 0.2, 0.9, tcz + 1.0), Vector3(0.1, 0.22, 0.1), 0.01, "dark")
	room.add_child(tp.build("TavoloFascicoli"))
	# chiave elettronica sul tavolo: tessera che ruota e brilla come gli altri oggetti raccoglibili, si prende avvicinandosi
	await _yield("_lab_room+:9276")
	var key_p := Pickup.make("labkey")
	key_p.position = Vector3(tx - 0.05, 1.15, tcz + 0.15)      # sopra il tavolo, in vista
	key_p.on_collect = func():
		lab_key = true
		GameState.key_found("hall2")
		GameState.say("MSG_KEYCARD")
	room.add_child(key_p)
	await _yield("_lab_room+:9283")
	room_pts["key_lab"] = [room, Vector3(key_p.position.x + 1.6, 0.15, key_p.position.z)]
	# appunto sul tavolo che rimanda alla tessera nascosta
	var note_it := Interactable.new()
	note_it.prompt = "LBL_NOTE"
	note_it.reach = 1.8
	note_it.position = Vector3(tx + 0.05, 0.95, tcz - 0.3)
	await _yield("_lab_room:9168")
	note_it.callback = func():
		GameState.say("MSG_NOTE_KEY")
		Objectives.lead("hall2")
	room.add_child(note_it)
	# rifornimenti sparsi nella sala, come nel resto del gioco: caricatori, batterie, filtro, kit medico
	var supplies := [["shotgun", Vector3(2.5, 0.35, -5.0)], ["shells", Vector3(2.9, 0.4, -5.6)], ["shells", Vector3(2.1, 0.4, -5.6)], ["shells", Vector3(5.45, 1.0, -9.2)], ["shells", Vector3(-0.8, 0.4, -19.2)], ["wallet", Vector3(2.6, 0.3, -21.0)],["ammo", Vector3(5.45, 0.98, -7.75)], ["ammo", Vector3(-2.9, 0.4, -19.6)], ["ammo", Vector3(5.45, 0.98, -17.75)],
		["battery", Vector3(5.45, 0.98, -13.75)], ["battery", Vector3(-2.2, 0.4, -19.7)], ["battery", Vector3(-3.4, 0.9, -11.0)],
		["filter", Vector3(5.45, 0.98, -4.25)], ["health", Vector3(0.0, 0.4, -20.5)]]
	await _yield("_lab_room+:9297")
	for sp in supplies:
		var spk: Pickup = Pickup.make(sp[0], 8 if sp[0] == "ammo" else (35 if sp[0] == "health" else 1))
		spk.position = sp[1]
		room.add_child(spk)
	_lab_solid(room, Vector3(tx, 0.4, tcz), Vector3(0.9, 0.8, 2.6))
	for k in 4:
		var doc := Interactable.new()
		doc.prompt = "LBL_CLUE"
		doc.reach = 1.0
		doc.position = Vector3(tx + 0.5, 0.95, tcz - 0.95 + k * 0.63)
		var cid := "clue_%02d" % (13 + k)
		doc.callback = func():
			if GameState.add_clue(cid):
				Sfx.play("note")
				GameState.say("EV_CLUE_NOTE")
			GameState.read_requested.emit(cid)
		room.add_child(doc)
	# porta blindata in vetro a scorrimento con apertura elettronica: telaio con mandate, guida e motore sopra, anta in vetro stratificato con cornice d'acciaio, lettore con schermo, tastierino e fessura per la tessera
	await _yield("_lab_room:9193")
	var DZ := -D + 0.19
	var fr := PB.new()
	for jx in [-0.84, 0.84]:
		fr.rbox(Vector3(jx, 1.25, -D + 0.07), Vector3(0.18, 2.5, 0.14), 0.01, "dark")
	fr.rbox(Vector3(0, 2.46, -D + 0.07), Vector3(1.86, 0.18, 0.14), 0.01, "dark")
	for hz in [-1.0, 1.0]:
		fr.rbox(Vector3(hz * 0.84, 0.3, -D + 0.15), Vector3(0.05, 0.6, 0.02), 0.002, "yellow")
		for ry in [0.2, 0.6, 1.0, 1.4, 1.8, 2.2]:
			fr.rcyl(Vector3(hz * 0.84, ry, -D + 0.145), 0.014, 0.01, "steel", 2, 0.002, 8)
	await _yield("_lab_room+:9325")
	fr.rbox(Vector3(-0.7, 2.62, DZ), Vector3(3.2, 0.14, 0.14), 0.01, "grey")
	fr.rbox(Vector3(-1.9, 2.74, DZ), Vector3(0.7, 0.18, 0.2), 0.02, "dark")
	fr.rbox(Vector3(0.0, 0.015, DZ), Vector3(1.8, 0.03, 0.06), 0.004, "steel")
	room.add_child(fr.build("TelaioPortaFondo"))
	var fl := Node3D.new()
	fl.name = "AntaPortaFondo"
	fl.position = Vector3(0, 0, DZ)
	await _yield("_lab_room+:9332")
	room.add_child(fl)
	var lf2 := PB.new()
	var LW := 1.62
	var LH := 2.46
	await _yield("_lab_room:9213")
	lf2.rbox(Vector3(0, 0.06, 0), Vector3(LW, 0.12, 0.06), 0.008, "dark")
	lf2.rbox(Vector3(0, LH - 0.07, 0), Vector3(LW, 0.14, 0.06), 0.008, "dark")
	lf2.rbox(Vector3(-LW / 2 + 0.05, LH / 2, 0), Vector3(0.1, LH, 0.06), 0.008, "dark")
	lf2.rbox(Vector3(LW / 2 - 0.05, LH / 2, 0), Vector3(0.1, LH, 0.06), 0.008, "dark")
	lf2.rbox(Vector3(0, 1.1, 0), Vector3(LW - 0.2, 0.1, 0.07), 0.008, "grey")
	lf2.rbox(Vector3(LW / 2 - 0.2, 1.1, 0.045), Vector3(0.22, 0.28, 0.04), 0.01, "steel")
	await _yield("_lab_room+:9343")
	lf2.rbox(Vector3(-LW / 2 + 0.3, 1.1, 0.05), Vector3(0.5, 0.05, 0.03), 0.006, "dark")
	lf2.rbox(Vector3(LW / 2 - 0.2, 0.55, 0.045), Vector3(0.05, 0.6, 0.04), 0.01, "steel")
	lf2.rbox(Vector3(0, 0.2, 0.04), Vector3(LW - 0.2, 0.1, 0.02), 0.003, "yellow")
	for ry in [0.2, 0.6, 1.4, 1.8, 2.2]:
		for rxx in [-LW / 2 + 0.05, LW / 2 - 0.05]:
			lf2.rcyl(Vector3(rxx, ry, 0.032), 0.014, 0.012, "steel", 2, 0.002, 8)
	fl.add_child(lf2.build("CorniceAnta"))
	await _yield("_lab_room+:9350")
	var gl_m := StandardMaterial3D.new()
	gl_m.albedo_color = Color(0.05, 0.07, 0.08, 0.5)
	lab_glass_m = gl_m
	gl_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gl_m.roughness = 0.05
	gl_m.metallic = 0.2
	gl_m.metallic_specular = 0.9
	await _yield("_lab_room:9233")
	var glass := MeshInstance3D.new()
	var gbm := BoxMesh.new()
	gbm.size = Vector3(LW - 0.2, LH - 0.28, 0.02)
	glass.mesh = gbm
	glass.material_override = gl_m
	glass.position = Vector3(0, LH / 2, 0)
	await _yield("_lab_room+:9364")
	fl.add_child(glass)
	DoorSolid.solid(fl, Vector3(LW, LH, 0.06), Vector3(0, LH / 2.0, 0), "Porta del laboratorio 1", "scorrevole a vetro", func(): fl.position.x = -1.55)
	var wm := MB.new(12)
	for wx in range(-5, 6):
		wm.box(Transform3D(Basis.IDENTITY, Vector3(wx * 0.13, LH / 2, 0.0)), Vector3(0.006, LH - 0.3, 0.004))
	for wy in range(0, 14):
		wm.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.25 + wy * 0.16, 0.0)), Vector3(LW - 0.22, 0.006, 0.004))
	fl.add_child(MB.instance(wm.commit(Mats.plain(Color(0.35, 0.38, 0.4), 0.4, 0.8)), "RetePortaVetro"))
	await _yield("_lab_room+:9371")
	var frost_m := StandardMaterial3D.new()
	frost_m.albedo_color = Color(0.1, 0.12, 0.13, 0.6)
	lab_frost_m = frost_m
	frost_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	frost_m.roughness = 0.8
	var frost := MeshInstance3D.new()
	var fbm2 := BoxMesh.new()
	await _yield("_lab_room:9253")
	fbm2.size = Vector3(LW - 0.2, 0.3, 0.024)
	frost.mesh = fbm2
	frost.material_override = frost_m
	frost.position = Vector3(0, 1.55, 0)
	fl.add_child(frost)
	_label(fl, "2", Vector3(0.0, 1.55, 0.015), 0.0, 0.2, Color(0.1, 0.1, 0.12, 0.9))
	# targa smaltata sopra la porta di vetro: ingresso al laboratorio Lenin, stella rossa, bordo scrostato, ruggine e graffi
	await _yield("_lab_room+:9386")
	var plq := MeshInstance3D.new()
	var plb := QuadMesh.new()
	plb.size = Vector2(1.9, 0.5)
	plq.mesh = plb
	var plm := StandardMaterial3D.new()
	plm.albedo_texture = _plaque_tex()
	plm.roughness = 0.5
	await _yield("_lab_room+:9393")
	plm.metallic = 0.3
	plq.material_override = plm
	plq.position = Vector3(0, 3.35, -D + 0.034)
	room.add_child(plq)
	await _yield("_lab_room:9273")
	await _yield("_lab_room+:9406")
	_prop(room, "plaque_lab", Vector3(0, 3.35, -D + 0.015))
	var pbolt := PB.new()
	for bx2 in [-0.9, 0.9]:
		for by2 in [-0.2, 0.2]:
			pbolt.rcyl(Vector3(bx2, 3.35 + by2, -D + 0.05), 0.024, 0.025, "steel", 2, 0.004, 8)
	await _yield("_lab_room+:9413")
	room.add_child(pbolt.build("BulloniTarga"))
	_label(room, "ВХОД В ЛАБОРАТОРИЮ", Vector3(0.2, 3.47, -D + 0.04), 0.0, 0.1, Color(0.93, 0.9, 0.78, 0.92), false, 1.4)      # entro la targa (1,9 m, centro scritta a +0,2): a corpo pieno sbordava a destra
	_label(room, "«ЛЕНИН»", Vector3(0.2, 3.25, -D + 0.04), 0.0, 0.13, Color(0.93, 0.9, 0.78, 0.92))
	var bolts := Node3D.new()
	room.add_child(bolts)
	var bm2 := PB.new()
	for by in [0.5, 1.25, 2.0]:
		bm2.rcyl(Vector3(0.7, by, DZ), 0.03, 0.2, "steel", 0, 0.004, 10)
	await _yield("_lab_room:9294")
	bolts.add_child(bm2.build("Mandate"))
	var rd := PB.new()
	rd.rbox(Vector3(1.3, 1.3, -D + 0.05), Vector3(0.24, 0.5, 0.09), 0.012, "dark")
	rd.rbox(Vector3(1.3, 1.46, -D + 0.1), Vector3(0.18, 0.1, 0.01), 0.002, "grey")
	rd.rbox(Vector3(1.3, 1.14, -D + 0.1), Vector3(0.12, 0.012, 0.012), 0.002, "yellow")
	for kr in 3:
		for kc in 3:
			rd.rbox(Vector3(1.24 + kc * 0.06, 1.34 - kr * 0.05, -D + 0.098), Vector3(0.04, 0.03, 0.01), 0.003, "grey")
	await _yield("_lab_room+:9430")
	room.add_child(rd.build("LettoreChiave"))
	var rled_m := StandardMaterial3D.new()
	rled_m.albedo_color = Color(0.2, 0.02, 0.02)
	rled_m.emission_enabled = true
	rled_m.emission = Color(1.0, 0.1, 0.05)
	rled_m.emission_energy_multiplier = 2.0
	var rled := MeshInstance3D.new()
	await _yield("_lab_room+:9437")
	rled.mesh = Shell.mesh("radio_lens")
	rled.scale = Vector3(1.8, 0.67, 0.8)
	rled.material_override = rled_m
	rled.position = Vector3(1.3, 1.1, -D + 0.1)
	await _yield("_lab_room:9314")
	room.add_child(rled)
	lab_reader_mat = rled_m
	var scr_m := StandardMaterial3D.new()
	scr_m.albedo_color = Color(0.02, 0.05, 0.06)
	scr_m.emission_enabled = true
	scr_m.emission = Color(0.3, 0.9, 1.0)
	await _yield("_lab_room+:9449")
	scr_m.emission_energy_multiplier = 0.0
	var scr := MeshInstance3D.new()
	scr.mesh = Shell.mesh("radio_lens")
	scr.scale = Vector3(1.6, 2.67, 0.67)
	scr.material_override = scr_m
	scr.position = Vector3(1.3, 1.46, -D + 0.108)
	await _yield("_lab_room+:9456")
	room.add_child(scr)
	lab_screen_mat = scr_m
	var fblock := StaticBody3D.new()
	var fcs := CollisionShape3D.new()
	var fbs := BoxShape3D.new()
	fbs.size = Vector3(1.5, 2.4, 0.3)
	fcs.shape = fbs
	await _yield("_lab_room:9334")
	fblock.add_child(fcs)
	fblock.position = Vector3(0, 1.2, -D + 0.1)
	room.add_child(fblock)
	DoorSolid.set_fns(fl, func(): fblock.process_mode = Node.PROCESS_MODE_DISABLED; fl.position.x = -1.55, func(): fblock.process_mode = Node.PROCESS_MODE_INHERIT; fl.position.x = 0.0)
	var fdi2 := Interactable.new()      # stesso comando dal lato della sala 2
	fdi2.prompt = "LBL_SIDE_DOOR"
	fdi2.reach = 2.3
	await _yield("_lab_room+:9470")
	fdi2.position = Vector3(-0.6, 1.2, -D - 0.9)
	var fdi := Interactable.new()
	fdi.prompt = "LBL_SIDE_DOOR"
	fdi.reach = 2.3
	fdi.position = Vector3(0.6, 1.2, -D + 0.9)
	fdi.callback = func():
		if not lab_key:
			GameState.say("MSG_LAB_DOOR_NOKEY")
		elif not lab_power:
			GameState.say("MSG_LAB_DOOR_NOPOWER")
		else:
			fdi.enabled = false
			GameState.key_used("hall2")
			fblock.process_mode = Node.PROCESS_MODE_DISABLED
			fblock.collision_layer = 0
			Sfx.play("note")
			GameState.say("MSG_LAB_DOOR_OPEN")
			var twd := create_tween()
			twd.tween_property(bolts, "position:x", 0.22, 0.6)
			twd.tween_interval(0.3)
			twd.tween_property(fl, "position:x", -1.55, 2.4).set_trans(Tween.TRANS_SINE)
			fdi2.enabled = false
	await _yield("_lab_room:9362")
	fdi2.callback = fdi.callback
	room.add_child(fdi)
	room.add_child(fdi2)
	_lab_solid(room, Vector3(-W / 2 + 0.28, 0.97, -3.0 - 4 * 0.62), Vector3(0.55, 1.94, 5.6))
	_lab_solid(room, Vector3(-W / 2 + 0.28, 0.97, -14.0 - 4 * 0.62), Vector3(0.55, 1.94, 5.6))
	lab_lit = false
	await _yield("_lab_room+:9499")
	var vl := OmniLight3D.new()
	vl.light_energy = 0.0
	room.add_child(vl)
	return vl

func _rubble_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = Mats.tex("ph_dark_rock_Color")
	m.normal_enabled = true
	m.normal_texture = Mats.tex("ph_dark_rock_NormalGL")
	m.roughness = 0.95
	m.albedo_color = Color(2.3, 2.0, 1.75)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.5, 0.5, 0.5)
	m.emission_enabled = true
	m.emission = Color(0.08, 0.06, 0.045)
	return m

func _on_drum(pos: Vector3) -> void:
	_open_breach(pos)

var after_debris: Node3D
var fx_warm := false

## detriti che restano a terra dopo il crollo: costruiti subito (nascosti) per non avere un picco nel momento dell'esplosione
func _prebuild_debris() -> void:
	var db := MB.new(84)
	for i in 20:
		db.blob(Transform3D(Basis(Vector3.UP, i * 1.3), Vector3(-2.6 + fmod(i * 0.83, 5.2), 0.12 + (i % 3) * 0.07, -22.8 - fmod(i * 0.61, 3.8))), Vector3(0.22 + (i % 4) * 0.08, 0.14 + (i % 3) * 0.05, 0.26), 7, 5, 0.3)
	after_debris = MB.instance(db.commit(_rubble_mat()), "MacerieDopo")
	after_debris.visible = false
	add_child(after_debris)

## riscaldamento: mostra per un attimo, minuscoli e davanti alla camera, i materiali di particelle e creature, cosi' le pipeline grafiche
## sono gia' compilate quando servono (niente scatti al primo ragno, al primo fumo, all'esplosione)
func _warm_fx(pl: Node3D) -> void:
	fx_warm = true
	var cam: Camera3D = pl.get("cam")
	if cam == null:
		return
	var holder := Node3D.new()
	cam.add_child(holder)
	holder.position = Vector3(0, 0, -2.2)
	for col in [Color(0.18, 0.15, 0.13), Color(1.0, 0.55, 0.15), Color(0.05, 0.05, 0.05)]:
		ExplosiveBarrel._burst(holder, holder.global_position, col, 2, 0.01, 0.03, 0.4, 0.0)
	for k in ["spider", "exmember"]:
		var m: Dictionary = EModels.spider() if k == "spider" else EModels.ex_member()
		var rig: Node3D = m["rig"]
		rig.scale = Vector3.ONE * 0.02
		holder.add_child(rig)
	var wl := OmniLight3D.new()
	wl.light_energy = 0.01
	wl.omni_range = 1.0
	holder.add_child(wl)
	if after_debris != null:
		after_debris.visible = true
		get_tree().create_timer(0.35).timeout.connect(func(): if is_instance_valid(after_debris) and not breach_open: after_debris.visible = false)
	get_tree().create_timer(0.5).timeout.connect(holder.queue_free)

func _open_breach(pos: Vector3) -> void:
	if breach_open:
		return
	breach_open = true
	if is_instance_valid(rubble):
		var tw := create_tween()
		tw.tween_property(rubble, "position:y", -4.5, 0.8)
		tw.tween_callback(rubble.queue_free)
	if is_instance_valid(rubble_body):
		rubble_body.collision_layer = 0
		rubble_body.collision_mask = 0
		rubble_body.process_mode = Node.PROCESS_MODE_DISABLED
	_fly_debris()
	ExplosiveBarrel._burst(self, to_global(Vector3(0, 1.0, -25.0)), Color(0.4, 0.35, 0.3), 70, 6.0, 3.0, 3.0, 4.0)
	ExplosiveBarrel._burst(self, to_global(Vector3(0, 1.4, -24.0)), Color(0.45, 0.4, 0.33), 40, 3.0, 6.0, 7.0, 4.0)    # nube di polvere
	if after_debris != null:
		after_debris.visible = true
	GameState.say("MSG_EXPLOSION")
	phase = 20
	pt = 0.0
	GameState.flags["breach"] = true

## tossicita' dell'aria (0..1) al punto dato: gas dal blocco, fumo verde del portone, aria sempre piu' viziata oltre il varco
## ---- prese d'aria della galleria (fumo bianco e giallo, griglie asportate) + scala d'acciaio che sale alla SALA DI CONTROLLO DELL'AREAZIONE con la console collegata alle prese e il lanciafiamme
var vent_mode := 0                 # 0 normale, 1 depurazione (ventole al massimo), 2 spenta (fumo denso, aria tossica, i ragni escono dalle prese aperte)
var vent_items: Array = []         # [tipo "smoke"/"open"/"plain", particelle o null, luce o null, posizione locale, lato]
var vent_lz := 0.0
var vent_x0 := 0.0
var vent_gx := 0.0
var vent_label: Label3D
var vent_spiders_out := false
var vent_console: Interactable
var vent_root: Node3D             # le coordinate delle prese e della sala areazione sono nel riferimento di questo nodo (Sala4), non del convoglio

func _vent_puff_tex() -> Texture2D:
	var gt := GradientTexture2D.new()
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 64
	gt.height = 64
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.0)])
	gt.gradient = g
	return gt

func _vent_smoke(parent: Node3D, pos: Vector3, dir: Vector3, yellow: bool) -> CPUParticles3D:
	var pt := CPUParticles3D.new()
	pt.name = "FumoPresa"
	pt.position = pos
	pt.amount = 30
	pt.lifetime = 4.2
	pt.preprocess = 4.2
	pt.direction = dir
	pt.spread = 28.0
	pt.initial_velocity_min = 0.25
	pt.initial_velocity_max = 0.55
	pt.gravity = Vector3(0, 0.07, 0)
	pt.damping_min = 0.15
	pt.damping_max = 0.3
	pt.scale_amount_min = 0.45
	pt.scale_amount_max = 0.7
	var cv := Curve.new()
	cv.add_point(Vector2(0, 0.45))
	cv.add_point(Vector2(1, 2.4))
	pt.scale_amount_curve = cv
	var cr := Gradient.new()
	cr.offsets = PackedFloat32Array([0.0, 0.2, 1.0])
	cr.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0.0)])
	pt.color_ramp = cr
	pt.color = Color(0.92, 0.78, 0.28) if yellow else Color(0.9, 0.93, 0.95)
	var qm := QuadMesh.new()
	qm.size = Vector2(1, 1)
	pt.mesh = qm
	var mt := StandardMaterial3D.new()
	mt.albedo_texture = _vent_puff_tex()
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.vertex_color_use_as_albedo = true
	mt.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mt.billboard_keep_scale = true
	mt.no_depth_test = false
	pt.material_override = mt
	pt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(pt)
	return pt

func _vent_gallery(o: Node3D, lz: float, sx1v: float, wall_m: Material, _floor_m: Material) -> void:
	vent_root = o
	vent_lz = lz
	vent_x0 = sx1v
	var gx := sx1v + 12.0
	vent_gx = gx
	# Accesso largo 2,4 m e alto 3 m davanti alla scala, con porta a vetri scorrevole (modello _glass_door)
	var vdx := gx
	_wall_with_doors(o, sx1v - 0.2, TRAIN_HALL_X + 0.2, lz + 2.5, 1.0, 4.2, [vdx], wall_m, 83, 1.2, 3.0)
	_glass_door(o, Vector3(vdx, 0.0, lz + 2.6), PI / 2.0, 1.0, 1.0, "")
	# prese d'aria lungo le due pareti, alternate: fumo (bianco o giallo), griglia asportata (con la griglia a terra), griglia chiusa
	var xx := sx1v + 6.0
	var i := 0
	while xx < TRAIN_HALL_X - 6.0:
		var side := -1.0 if i % 2 == 0 else 1.0
		if side > 0.0 and absf(xx - gx) < 3.4:
			xx += 3.0
			continue
		var typ := i % 3
		var yaw := -PI / 2.0 if side < 0.0 else PI / 2.0
		var inward := Vector3(0, 0, -side)
		var vp := Vector3(xx, 1.9, lz + side * 2.5)
		var mname := "wall_vent_open" if typ == 1 else "wall_vent_closed"
		var vm := _prop(o, mname, vp, yaw)
		vm.name = "PresaAria%d" % i
		var item: Array = ["open" if typ == 1 else ("smoke" if typ == 0 else "plain"), null, null, vp, side]
		if typ == 0:
			var yellow := (i / 3) % 2 == 1
			var sm := _vent_smoke(o, vp + inward * 0.12, (inward + Vector3(0, 0.2, 0)).normalized(), yellow)
			var lg := OmniLight3D.new()
			lg.light_color = Color(1.0, 0.85, 0.45) if yellow else Color(0.8, 0.9, 1.0)
			lg.light_energy = 0.7
			lg.omni_range = 3.8
			lg.shadow_enabled = false
			lg.position = vp + inward * 0.6
			o.add_child(lg)
			item[1] = sm
			item[2] = lg
		elif typ == 1:
			var gr := _prop(o, "vent_grille_loose", Vector3(xx + 0.15 * side, 0.0, lz + side * 1.6), 0.5 * float(i))
			gr.name = "GrigliaStaccata%d" % i
			var dk := OmniLight3D.new()      # luce fioca che esce dal condotto aperto
			dk.light_color = Color(0.4, 0.5, 0.35)
			dk.light_energy = 0.25
			dk.omni_range = 2.2
			dk.shadow_enabled = false
			dk.position = vp + inward * 0.4
			o.add_child(dk)
		vent_items.append(item)
		i += 1
		xx += 7.5
	# porta della sala areazione nella parete +z, atrio con la scala che sale al soppalco di controllo
	var hz0 := lz + 2.7
	var hl := 11.3
	var hall_c := Vector3(gx, 0.0, hz0 + hl / 2.0)
	_lab_shell(o, hall_c, Vector3(7.0, 6.6, hl), wall_m, _floor_m, 84, 4)
	var wtop := MB.new(85)      # Sopra la parete della galleria (alta 4,2 m) il lato -z dell'atrio era aperto sul vuoto: tamponamento fino al soffitto
	wtop.box(Transform3D(Basis.IDENTITY, Vector3(gx, 5.4, hz0 - 0.1)), Vector3(7.4, 2.4, 0.2))
	o.add_child(MB.instance(wtop.commit(wall_m), "ParetePienaAtrio"))
	for k in 3:
		_room_neon(o, Vector3(gx - 2.0 + 2.0 * float(k), 6.05, hz0 + 3.0), false, 1.2, 1.0)      # catenelle del modello (0,5 m) toccano il soffitto a 6,6 m (prima a 3 m: lampade a mezz'aria)
	_room_neon(o, Vector3(gx, 6.2, hz0 + 8.0), false, 1.4, 1.2)
	_room_neon(o, Vector3(gx + 1.0, 6.2, hz0 + 10.5), true, 1.4, 1.2)
	var st := _prop(o, "steel_stair", Vector3(gx - 2.6, 0.0, lz + 3.3), 0.0)
	st.name = "ScalaAreazione"
	var ang := atan2(0.2, 0.28)
	var rb := StaticBody3D.new()
	rb.name = "RampaScala"
	var rcs := CollisionShape3D.new()
	var rsh := BoxShape3D.new()
	rsh.size = Vector3(1.4, 0.1, 4.48 / cos(ang))
	rcs.shape = rsh
	rb.add_child(rcs)
	rb.position = Vector3(gx - 2.6, 1.6 + 0.0, lz + 3.3 + 2.24)
	rb.rotation.x = -ang
	o.add_child(rb)
	_lab_solid(o, Vector3(gx - 2.6, 3.1, lz + 3.3 + 4.48 + 0.3), Vector3(1.4, 0.2, 0.6))
	# soppalco: la sala di controllo dell'areazione
	var mb := MB.new(85)
	mb.box(Transform3D(Basis.IDENTITY, Vector3(gx, 3.1, lz + 11.0)), Vector3(7.0, 0.2, 6.0))
	o.add_child(MB.instance(mb.commit(wall_m), "Soppalco"))
	_lab_solid(o, Vector3(gx, 3.1, lz + 11.0), Vector3(7.0, 0.2, 6.0))
	for rk in 3:
		var rl := _prop(o, "steel_railing", Vector3(gx + 0.0 + 1.9 * (float(rk) - 0.0) + 0.0, 3.2, lz + 8.0), 0.0)
		rl.position.x = gx - 1.5 + 1.73 * float(rk)
		rl.scale = Vector3(0.867, 1.0, 1.0)
		rl.name = "Ringhiera%d" % rk
	_lab_solid(o, Vector3(gx + 1.2, 3.8, lz + 8.0), Vector3(5.2, 1.2, 0.1))
	# arredo del soppalco: console, sedia, scrivania con il lanciafiamme, taniche e fusti, mappa dei condotti
	var cz := lz + 13.2
	var cons := _prop(o, "console_reactor", Vector3(gx - 0.6, 3.2, cz), PI)
	cons.name = "ConsoleAreazione"
	_lab_solid(o, Vector3(gx - 0.6, 3.8, cz), Vector3(1.9, 1.2, 0.9))
	_prop(o, "swivel_chair", Vector3(gx - 0.5, 3.2, cz - 1.3), 0.3)
	# Il lanciafiamme e le ricariche di benzina stanno al CENTRO della sala, su un tavolo da campo (modello Blender proprio camp_table) con striscia emissiva debole e targhetta, non piu' contro la parete; a 0,2 m dal centro verso la scala per lasciare 0,4 m di aria al mutante seduto; passaggio libero 2,75 m per lato
	var ftab := _prop(o, "camp_table", Vector3(gx, 3.2, lz + 10.8), 0.0)
	ftab.name = "TavoloLanciafiamme"
	_prop_solid(ftab)
	_flame_table_dress(o, Vector3(gx, 3.2, lz + 10.8))
	_prop(o, "oildrum_red", Vector3(gx - 3.0, 3.2, lz + 13.3), 0.0)
	_prop(o, "oildrum_red", Vector3(gx - 2.3, 3.2, lz + 13.4), 0.6)
	_prop(o, "jerrycan", Vector3(gx - 3.0, 3.2, lz + 12.5), 0.4)
	_prop(o, "jerrycan", Vector3(gx + 3.1, 3.2, lz + 9.0), 1.0)
	_prop(o, "cable_bundle", Vector3(gx - 1.4, 3.2, cz + 0.2), 0.0)
	var zback := lz + 14.0 - 0.02
	_label(o, "VENTILATION CONTROL", Vector3(gx - 0.6, 5.2, zback), PI, 0.2, Color(0.9, 0.85, 0.3, 0.95))
	_label(o, "ПОСТ УПРАВЛЕНИЯ ВЕНТИЛЯЦИЕЙ", Vector3(gx - 0.6, 4.85, zback), PI, 0.08, Color(0.85, 0.2, 0.15, 0.95))
	_label(o, "DUCT MAP: GALLERY A - SMOKE / OPEN / SEALED", Vector3(gx + 2.5, 4.2, zback), PI, 0.05, Color(0.85, 0.9, 0.85, 0.9))
	_label(o, "VENTILATION CONTROL - STAIRS UP", Vector3(gx, 2.9, lz + 2.58), PI, 0.07, Color(0.9, 0.85, 0.3, 0.95))
	if not GSigns.old_mode():      # Cartello Blender "VENTILATION - CONTROL, STAIRS UP" nella galleria dei binari (indizio coerente con la voce del drone)
		var vsn := GSigns.make("sign_dir_vent")
		vsn.position = Vector3(gx - 1.6, 2.55, lz + 2.49)      # Prima dentro lo spessore del muro (2,5-2,7): ora sulla faccia, il raggio sul retro la trova
		vsn.rotation.y = PI
		o.add_child(vsn)
	var fl := Pickup.make("flamethrower")
	fl.position = Vector3(gx - 0.35, 4.3, lz + 10.8)      # Sul tavolo al centro del soppalco
	o.add_child(fl)
	for fk in 2:
		var fu := Pickup.make("fuel")
		fu.position = Vector3(gx + 0.25 + 0.35 * float(fk), 4.15, lz + 10.8)
		o.add_child(fu)
	# console: scritta di stato (viva) e interazione
	vent_label = Label3D.new()
	vent_label.name = "StatoAreazione"
	vent_label.font_size = 48
	vent_label.pixel_size = 0.0025
	vent_label.modulate = Color(0.4, 1.0, 0.5)
	vent_label.outline_size = 0
	vent_label.no_depth_test = false
	vent_label.position = Vector3(gx - 0.6, 4.2, cz - 0.55)
	vent_label.rotation.y = PI
	o.add_child(vent_label)
	vent_console = Interactable.new()
	vent_console.name = "PulsanteAreazione"
	vent_console.prompt = "LBL_VENT_CONSOLE"
	vent_console.reach = 2.6
	vent_console.position = Vector3(gx - 0.6, 3.9, cz - 0.9)
	vent_console.callback = func(): vent_set_mode((vent_mode + 1) % 3, true)
	o.add_child(vent_console)
	var vl := OmniLight3D.new()
	vl.light_color = Color(0.7, 1.0, 0.8)
	vl.light_energy = 0.9
	vl.omni_range = 6.0
	vl.shadow_enabled = false
	vl.position = Vector3(gx, 5.6, lz + 10.5)
	o.add_child(vl)
	room_pts["ventstair"] = [o, Vector3(gx, 0.15, lz + 3.3)]
	room_pts["ventroom"] = [o, Vector3(gx + 0.8, 3.35, lz + 9.5)]
	room_pts["ventgal"] = [o, Vector3(gx - 3.0, 0.15, lz)]
	vent_set_mode(0, false)

## console dell'areazione: cambia fumo, ragni e tossicita' dell'aria nella galleria
func vent_set_mode(m: int, announce: bool) -> void:
	vent_mode = m
	for it in vent_items:
		var pt = it[1]
		var lg = it[2]
		if pt != null and is_instance_valid(pt):
			(pt as CPUParticles3D).emitting = m != 1
			(pt as CPUParticles3D).speed_scale = 1.8 if m == 2 else 1.0
			(pt as CPUParticles3D).amount = 70 if m == 2 else 30
		if lg != null and is_instance_valid(lg):
			(lg as OmniLight3D).light_energy = 0.0 if m == 1 else (1.1 if m == 2 else 0.7)
	var names := ["NORMAL", "PURGE", "SHUTDOWN"]
	if vent_label != null:
		vent_label.text = "VENTILATION: %s" % names[m]
		vent_label.modulate = [Color(0.4, 1.0, 0.5), Color(0.4, 0.8, 1.0), Color(1.0, 0.3, 0.2)][m]
	if announce:
		Sfx.play("lever", -6.0, 0.8)
		GameState.say(["MSG_VENT_NORMAL", "MSG_VENT_PURGE", "MSG_VENT_OFF"][m])
	if m == 2 and not vent_spiders_out:
		vent_spiders_out = true
		for it in vent_items:
			if String(it[0]) == "open":
				var vp: Vector3 = it[3]
				var sd: float = it[4]
				Enemy.announce_incoming(get_tree(), "spider", vent_root.to_global(Vector3(vp.x, 0.5, vent_lz + sd * 2.1)), 2.8, 2)      # Avviso, poi escono i ragni
				for sk in 2:
					var spp := to_local(vent_root.to_global(Vector3(vp.x + (float(sk) - 0.5) * 0.7, 0.0, vent_lz + sd * 2.1)))
					get_tree().create_timer(2.8 + 0.4 * float(sk)).timeout.connect(func(): if is_inside_tree(): _spawn("spider", spp))

## tossicita' dell'aria della galleria e della sala areazione secondo la modalita' della console
func _vent_tox(gpos: Vector3) -> float:
	if vent_items.is_empty() or vent_root == null:
		return -1.0
	var l := vent_root.to_local(gpos)
	var in_gal := l.x > vent_x0 and l.x < TRAIN_HALL_X and absf(l.z - vent_lz) < 2.6 and l.y < 4.5
	var in_hall := absf(l.x - vent_gx) < 3.6 and l.z > vent_lz + 2.6 and l.z < vent_lz + 14.2
	if not (in_gal or in_hall):
		return -1.0      # fuori dalla zona della galleria: vale il calcolo normale
	var base: float = [0.1, 0.0, 0.6][vent_mode]
	if in_hall:
		base *= 0.5
	if vent_mode == 0 and in_gal:
		for it in vent_items:
			if String(it[0]) == "smoke":
				var vp: Vector3 = it[3]
				base = maxf(base, 0.35 * clampf(1.0 - Vector2(l.x - vp.x, l.z - vp.z).length() / 3.5, 0.0, 1.0))
	return base

func tox_at(gpos: Vector3) -> float:
	var vz := _vent_tox(gpos)
	if vz >= 0.0:      # galleria partenza-laboratori e sala areazione: l'aria dipende solo dalla console (tutti gli altri termini sono nel riferimento del convoglio)
		return vz
	var l := to_local(gpos)
	var t := 0.0
	if not breach_open:
		t = maxf(t, 0.5 * clampf(1.0 - Vector2(l.x, l.z + 25.4).length() / 9.0, 0.0, 1.0))
	if l.z < -25.0:
		t = maxf(t, 0.22 + 0.5 * clampf((-l.z - 25.0) / 18.0, 0.0, 1.0))
	t = maxf(t, 0.65 * clampf(1.0 - Vector2(l.x - 1.5, l.z + 44.9).length() / 10.0, 0.0, 1.0))
	if bunker_open and l.z < -44.0:      # dietro il portone l'aria peggiora di continuo
		t = maxf(t, 0.35 + 0.6 * clampf(lab_t / 40.0, 0.0, 1.0))
	return t

## i detriti saltano in aria: massi e rottami lanciati dal blocco, ricadono e si fermano nel cunicolo (si dissolvono dopo qualche secondo, senza intralciare)
func _fly_debris() -> void:
	var rr := RandomNumberGenerator.new()
	rr.seed = int(Time.get_ticks_msec())
	var mat := _rubble_mat()
	for i in 30:
		var rb := RigidBody3D.new()
		rb.collision_layer = 0
		rb.collision_mask = 1
		rb.mass = 20.0
		rb.gravity_scale = 1.0
		var sz := rr.randf_range(0.12, 0.42)
		var mb := MB.new(rr.randi())
		mb.blob(Transform3D(Basis.IDENTITY, Vector3.ZERO), Vector3(sz * 1.2, sz, sz * 1.1), 7, 4, 0.3, Color.WHITE, true)
		rb.add_child(MB.instance(mb.commit(mat), "Sasso"))
		var cs := CollisionShape3D.new()
		var sh := SphereShape3D.new()
		sh.radius = sz * 0.9
		cs.shape = sh
		rb.add_child(cs)
		add_child(rb)
		rb.position = Vector3(rr.randf_range(-1.8, 1.8), rr.randf_range(0.6, 2.4), -25.2)
		rb.linear_velocity = to_global(Vector3(rr.randf_range(-3.0, 3.0), rr.randf_range(3.0, 8.0), rr.randf_range(-9.0, 3.0))) - global_position
		rb.angular_velocity = Vector3(rr.randf_range(-8, 8), rr.randf_range(-8, 8), rr.randf_range(-8, 8))
		var tw := create_tween()
		tw.tween_interval(rr.randf_range(5.0, 8.0))
		tw.tween_property(rb, "scale", Vector3.ONE * 0.01, 1.2)
		tw.tween_callback(rb.queue_free)

# ------------------------------------------------------------------ griglia A* e percorsi
func _build_grid() -> void:
	astar = AStarGrid2D.new()
	astar.region = Rect2i(0, 0, GW, GH)
	astar.cell_size = Vector2(CELL, CELL)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_EUCLIDEAN
	astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_EUCLIDEAN
	astar.update()
	for gx in GW:
		for gz in GH:
			var x := GX0 + (gx + 0.5) * CELL
			var z := GZ0 + (gz + 0.5) * CELL
			if x < -5.4 or x > 5.4 or z > 19.5 or (z < -20.5 and absf(x) > 2.0) or z < -25.0:
				astar.set_point_solid(Vector2i(gx, gz), true)
	# ostacoli: si marcano solo le celle coperte da ciascun rettangolo (prima: tutte le celle x tutti i rettangoli)
	for r in obstacles:
		var rr: Rect2 = r
		var gx0 := maxi(0, int(floor((rr.position.x - GX0) / CELL - 0.5)))
		var gx1 := mini(GW - 1, int(ceil((rr.end.x - GX0) / CELL - 0.5)))
		var gz0 := maxi(0, int(floor((rr.position.y - GZ0) / CELL - 0.5)))
		var gz1 := mini(GH - 1, int(ceil((rr.end.y - GZ0) / CELL - 0.5)))
		for gx in range(gx0, gx1 + 1):
			for gz in range(gz0, gz1 + 1):
				if rr.has_point(Vector2(GX0 + (gx + 0.5) * CELL, GZ0 + (gz + 0.5) * CELL)):
					astar.set_point_solid(Vector2i(gx, gz), true)

func _cell(local: Vector3) -> Vector2i:
	return Vector2i(clampi(int((local.x - GX0) / CELL), 0, GW - 1), clampi(int((local.z - GZ0) / CELL), 0, GH - 1))

func _free_cell(c: Vector2i) -> Vector2i:
	if not astar.is_point_solid(c):
		return c
	for r in range(1, 6):
		for dx in range(-r, r + 1):
			for dz in range(-r, r + 1):
				var n := Vector2i(clampi(c.x + dx, 0, GW - 1), clampi(c.y + dz, 0, GH - 1))
				if not astar.is_point_solid(n):
					return n
	return c

## la griglia copre solo la sala del convoglio: fuori (uffici, data center, reattore...) non c'e' percorso
func _in_grid(local: Vector3) -> bool:
	return local.x > GX0 - 0.5 and local.x < GX0 + GW * CELL + 0.5 and local.z > GZ0 - 0.5 and local.z < GZ0 + GH * CELL + 0.5

func path(from_w: Vector3, to_w: Vector3) -> PackedVector3Array:
	var inv := global_transform.affine_inverse()
	if not _in_grid(inv * from_w) or not _in_grid(inv * to_w):
		return PackedVector3Array()      # il nemico va dritto al bersaglio; una cella di bordo lo mandava contro i muri e le porte
	var a := _free_cell(_cell(inv * from_w))
	var b := _free_cell(_cell(inv * to_w))
	var ids := astar.get_id_path(a, b)
	var out := PackedVector3Array()
	for id in ids:
		var lp := Vector3(GX0 + (id.x + 0.5) * CELL, 0.0, GZ0 + (id.y + 0.5) * CELL)
		var wp: Vector3 = global_transform * lp
		wp.y = from_w.y
		out.append(wp)
	return out

# ------------------------------------------------------------------ luci
func _hall_lights() -> void:
	pass

func _process(delta: float) -> void:
	var _t0 := Time.get_ticks_usec()
	_process_impl(delta)
	GameState.prof_add("convoy", Time.get_ticks_usec() - _t0)

func _process_impl(delta: float) -> void:
	var tt := Time.get_ticks_msec() * 0.001
	for l in lights:
		var o: OmniLight3D = l[0]
		if l[3]:
			o.light_energy = l[1] * (0.82 + 0.18 * sin(tt * 7.0 + l[2]) * sin(tt * 3.1 + l[2]))
	if beacon != null:
		beacon.light_energy = 1.2 * maxf(0.0, sin(tt * 4.0))
	var pl: Node3D = level.player if level != null else null
	if pl == null:
		return
	if not fx_warm:
		_warm_fx(pl)
	if not announced and pl.global_position.distance_to(to_global(Vector3(-3.9, 1, 12.5))) < 9.0:
		announced = true
		GameState.say("MSG_REC_FOUND")
	if bunker_open:
		lab_t += delta
	_lab_env(pl, delta)
	_dc_glass_step(pl, delta)
	_glass_doors_step(pl, delta)
	_en_door_step(pl, delta)
	_neon_fx_step(Time.get_ticks_msec() / 1000.0)
	_mirror_step(pl)
	_scr_anim_step(pl, Time.get_ticks_msec() / 1000.0)
	_flick_step(pl, Time.get_ticks_msec() / 1000.0, delta)
	_lab2_step(pl, delta)
	if reactor != null and is_instance_valid(reactor):
		reactor.tick(delta, pl)
		if reactor.escaped or reactor.exploded:
			pass
		elif reactor.entered:
			Music.set_zone("reactor_fast" if reactor.cooling_stopped else "reactor")
		elif to_local(pl.global_position).z < -50.0:
			Music.set_zone("base")
		else:
			Music.set_zone("mine")
	if comms_robot != null and not (comms_robot is LeninDrone) and comms_reset and bool(comms_sw["droid"]):      # dopo il riavvio il droide si volta verso il giocatore (LeninDrone lo fa da solo)
		var rd := comms_robot.global_position.direction_to(pl.global_position)
		comms_robot.global_rotation.y = lerp_angle(comms_robot.global_rotation.y, atan2(-rd.x, -rd.z) + PI, clampf(delta * 1.5, 0.0, 1.0))
	for nn in lab_neons:      # neon accesi: sfarfallio da vecchio neon
		if nn[3]:
			var st := floorf(tt * 11.0)
			var fv := fposmod(sin(st * 91.3 + float(nn[4]) * 13.7) * 43758.5, 1.0)
			var f := 0.25 if fv > 0.93 else (0.8 if fv > 0.8 else 1.0)
			if _neon_faulty(nn):
				f = 0.05 if fv > 0.55 else (0.5 if fv > 0.4 else 1.0)
			(nn[1] as OmniLight3D).light_energy = float(nn[2]) * f
			(nn[0] as StandardMaterial3D).emission_energy_multiplier = 3.0 * f
	if bunker_open and not lab_scouted and drone != null and is_instance_valid(drone) and to_local(pl.global_position).z > -45.0 and pl.global_position.distance_to(to_global(Vector3(0, 1.4, -45.4))) < 9.0:
		lab_scouted = true
		drone.scout_run([[to_global(Vector3(0, 1.9, -47.0)), "MSG_DRONE_SCOUT_GO"], [to_global(Vector3(-0.5, 2.1, -56.0)), "MSG_DRONE_SCOUT_AIR"], [to_global(Vector3(1.0, 2.2, -66.0)), "MSG_DRONE_SCOUT_RISKS"]])
	if lab_hint == 0 and not lab_lit and lab_scouted and (drone == null or not drone.busy()) and to_local(pl.global_position).z < -46.8:
		lab_hint = 1
		GameState.say("MSG_DRONE_LIGHTS")
		if drone != null:
			drone.chirp()
	if lab_hint == 1 and lab_power:
		lab_hint = 2
		if lab_switch_led != null:
			lab_switch_led.emission = Color(0.2, 1.0, 0.3)
		get_tree().create_timer(5.0).timeout.connect(func():
			if not lab_key:
				GameState.say("MSG_DRONE_KEY")
				Objectives.lead("hall2")
				if is_instance_valid(drone):
					drone.chirp())
	if sala2_node != null and is_instance_valid(sala2_node) and not said_labs and drone != null:
		var l2: Vector3 = sala2_node.to_local(pl.global_position)
		if l2.z < -12.8 and absf(l2.x) < 5.0:
			said_labs = true
			GameState.say("MSG_DRONE_LABS")
			Objectives.lead("labkey")
			drone.chirp()
	if sala4_node != null and is_instance_valid(sala4_node) and drone != null:
		var lp4: Vector3 = sala4_node.to_local(pl.global_position)
		if not said_o5 and absf(lp4.x - 27.2) < 3.0 and lp4.z > -4.0 and lp4.z < 1.4:
			said_o5 = true
			GameState.say("MSG_DRONE_O5")
			drone.chirp()
		# corridoio amministrativo: dall'aeratore basso senza griglia (x 21.7, parete z -7.8) escono 3 ragni piccoli quando ci si avvicina
		if not vent_ann and not vent_spiders and absf(lp4.x - 21.7) < 10.5 and absf(lp4.z + 6.0) < 2.0 and lp4.y > -1.0 and lp4.y < 3.0:
			vent_ann = true
			Enemy.announce_incoming(get_tree(), "spider", sala4_node.to_global(Vector3(21.7, 0.5, -7.4)), 2.6, 3)      # Il drone avvisa prima dell'aeratore basso
		if not vent_spiders and absf(lp4.x - 21.7) < 5.5 and absf(lp4.z + 6.0) < 2.0 and lp4.y > -1.0 and lp4.y < 3.0:
			vent_spiders = true
			GameState.say("MSG_VENT_SPIDERS")
			Sfx.play("skitter", -4.0, 1.1)
			for k in 3:
				var sp_pos := to_local(sala4_node.to_global(Vector3(21.7 + (k - 1) * 0.35, 0.0, -7.4 + k * 0.1)))
				_spawn("spider", sp_pos)
		if not said_junction and lp4.distance_to(hall_c) < 4.5:
			said_junction = true
			GameState.say("MSG_DRONE_JUNCTION")
			Objectives.lead("junction")
			drone.chirp()
		if not said_station and lp4.distance_to(station_c) < 9.0:
			said_station = true
			GameState.say("MSG_DRONE_STATION")
			Objectives.lead("station")
			drone.chirp()
		if not said_comms and lp4.distance_to(Vector3(49.0, 1.5, hall_c.z + 6.5)) < 4.5:
			said_comms = true
			GameState.say("MSG_DRONE_COMMS")
		if not said_dc and lp4.distance_to(dc_c) < 7.0:
			said_dc = true
			GameState.say("MSG_DRONE_DC")
			drone.chirp()
	if not lenin_said and pl.global_position.distance_to(to_global(Vector3(0, 1.4, -45.4))) < 7.5:
		lenin_said = true
		GameState.say("MSG_DRONE_LENIN")
		if drone != null:
			drone.chirp()
		get_tree().create_timer(9.0).timeout.connect(func():
			GameState.say("MSG_DRONE_SMOKE")
			if is_instance_valid(drone):
				drone.chirp()
			get_tree().create_timer(9.0).timeout.connect(func():
				if bunker_open:      # portone gia' aperto: il suggerimento del codice non serve piu'
					return
				GameState.say("MSG_DRONE_CODE")
				code_hint_t = Time.get_ticks_msec() / 1000.0
				if is_instance_valid(drone):
					drone.chirp()))
	_code_hint_step(pl)
	_manhole_step(pl, delta)
	_mid_step(pl)
	_tracks_step(pl)
	_tracker_step(pl, delta)
	_director(delta, pl)

##tornando davanti alla porta non ancora aperta, il drone ripete il codice (dopo un po' e solo dopo essersi allontanati)
## tombino aperto: avviso di Moschito, ragni che escono dal pozzo a ondate brevi, morte per caduta
## rilevatore di movimento di Rex e Moschito (omaggio non letterale): un bip che accelera quando i ragni vivi sono vicini
var tracker_t := 0.0
func _tracker_step(pl: Node3D, delta: float) -> void:
	var dmin := 999.0
	for e in enemies:
		if is_instance_valid(e) and e.state != Enemy.S.DEAD and String(e.kind) == "spider":
			dmin = minf(dmin, e.global_position.distance_to(pl.global_position))
	if dmin > 14.0:
		tracker_t = 0.0
		return
	tracker_t += delta
	var period := clampf(dmin / 14.0, 0.12, 1.0) * 1.1
	if tracker_t >= period:
		tracker_t = 0.0
		Sfx.play("click", -14.0, 2.2 - 0.6 * clampf(dmin / 14.0, 0.0, 1.0))

## Scesi nella galleria dei binari (sei metri dopo la banchina di partenza) il drone vola davanti alla porta del controllo ventilazione e
## segnala poi la stazione intermedia con mensa e dormitori; una sola volta per partita (il testo resta nel Diario, pagina OBJECTIVES, sezione LEADS)
func _tracks_step(pl: Node3D) -> void:
	if vent_root == null or not is_instance_valid(vent_root) or bool(GameState.flags.get("tracks_said", false)):
		return
	if drone == null or not is_instance_valid(drone) or drone.busy() or drone.global_position.distance_to(pl.global_position) > 16.0:
		return      # il drone deve essere con l'eroe (distrutto, lontano o impegnato: nessuna segnalazione, riprova dopo)
	var lp := vent_root.to_local(pl.global_position)
	if lp.x > vent_x0 + 6.0 and lp.x < vent_gx + 8.0 and absf(lp.z - vent_lz) < 2.4 and lp.y > -1.0 and lp.y < 3.0:
		GameState.flags["tracks_said"] = true
		Objectives.lead("tracks")
		drone.scout_run([[vent_root.to_global(Vector3(vent_gx, 1.85, vent_lz + 1.1)), "MSG_DRONE_TRACKS_1"], [vent_root.to_global(Vector3(vent_gx + 4.0, 2.1, vent_lz)), "MSG_DRONE_TRACKS_2"]])

## In quale delle tre stanze segnalate si trova il punto (mondo): "vent", "mess", "dorm" oppure ""
var track_boxes := {}      # riempito da MidStation.build: "mess" e "dorm" = Rect2 (x, z) nel sistema della stazione intermedia
func track_room_at(wp: Vector3) -> String:
	if vent_root != null and is_instance_valid(vent_root):
		var l := vent_root.to_local(wp)
		if l.y > 2.6 and absf(l.x - vent_gx) < 4.6 and l.z > vent_lz + 3.5 and l.z < vent_lz + 14.5:
			return "vent"
	if mid_station != null and is_instance_valid(mid_station):
		var m := mid_station.to_local(wp)
		if m.y > -1.0 and m.y < 4.0:
			for k in track_boxes:
				if (track_boxes[k] as Rect2).has_point(Vector2(m.x, m.z)):
					return String(k)
	return ""

func _mid_step(pl: Node3D) -> void:
	if mid_hint_done or reactor_key or reactor_key_pickup == null or not is_instance_valid(reactor_key_pickup):
		return
	if reactor_key_pickup.global_position.distance_to(pl.global_position) < 7.0:
		mid_hint_done = true
		GameState.say("MSG_DRONE_REACTORKEY")
		Objectives.lead("reactorkey")

func _manhole_step(pl: Node3D, delta: float) -> void:
	if manhole == null or not is_instance_valid(manhole):
		return
	var d := manhole.dist_h(pl.global_position)
	if manhole_wave == 0 and not manhole_ann and d < 10.0:
		manhole_ann = true
		Enemy.announce_incoming(get_tree(), "spider", manhole.global_position, 2.8, 5)      # Il drone avvisa prima dei ragni del tombino
	if not manhole_warned and d < 6.5:
		manhole_warned = true
		GameState.say("MSG_DRONE_MANHOLE")
	if manhole.is_falling(pl.global_position):
		manhole_fall()
		return
	if manhole_wave == 0 and d < 3.6:
		manhole_wave = 1
		manhole_t = 0.0
	if manhole_wave > 0 and manhole_wave < 6:
		manhole_t += delta
		if manhole_t > (0.5 if manhole_wave == 1 else 1.1) and _live() < 6:
			manhole_t = 0.0
			manhole_wave += 1
			manhole_spawn_one()

## un ragno piccolo esce dal bordo del pozzo
func manhole_spawn_one() -> Enemy:
	var a := randf() * TAU
	var gp := manhole.global_position + Vector3(cos(a), 0.12, sin(a)) * 0.55
	Sfx.play("squeal", -14.0, 1.4)
	return _spawn("spider", to_local(gp))

func manhole_fall() -> void:
	if manhole_dead:
		return
	manhole_dead = true
	GameState.say("MSG_MANHOLE_DEATH")
	GameState.flags["death_cause"] = "manhole"
	var mpl = level.player if level != null else null
	if mpl != null and is_instance_valid(mpl) and (manhole_fx_test or not manhole_test):
		# La caduta si vede (camera che scende, zoom, tremore, vignetta, suono di caduta e tonfo) e solo alla fine arriva la morte di sempre
		var fxs: GDScript = load("res://scripts/world/manhole_fall_fx.gd")
		fxs.start(self, mpl, manhole.global_position, not manhole_test)
		return
	Sfx.play("thud", -4.0, 0.6)
	Sfx.play("explosion", -12.0, 0.5)
	if manhole_test:
		return      # prova automatica: non uccide davvero
	var g := GameState.god
	GameState.god = false
	GameState.hurt(9999)
	GameState.god = g

func _code_hint_step(pl: Node3D) -> void:
	if bunker_cmd != null and not bunker_open and code_hint_t > 0.0:
		var dpan := pl.global_position.distance_to(bunker_cmd.global_position)
		if dpan > 12.0:
			code_away = true
		elif dpan < 4.0 and code_away and Time.get_ticks_msec() / 1000.0 - code_hint_t > 30.0:
			code_away = false
			code_hint_t = Time.get_ticks_msec() / 1000.0
			code_hint_n += 1
			GameState.say("MSG_DRONE_CODE_AGAIN")
			if is_instance_valid(drone):
				drone.chirp()

func scare(t := 2.0) -> void:
	var pl = level.player
	if pl != null:
		pl.scare_t = t

# ------------------------------------------------------------------ regia
func start_recording() -> void:
	if phase != 0:
		return
	phase = 1
	var pl = level.player
	pl.input_enabled = false
	pl.hud.fire_held = false
	overlay = RecordingOverlay.new()
	level.add_child(overlay)
	overlay.finished.connect(_rec_done)
	recorder.enabled = false
	GameState.flags["recording"] = true

func _rec_done() -> void:
	var pl = level.player
	pl.input_enabled = true
	GameState.say("MSG_REC_DONE")
	GameState.convoy_event.emit("recording_done")
	phase = 2
	pt = 0.0
	flags.clear()

func _once(key: String, at: float) -> bool:
	if pt >= at and not flags.has(key):
		flags[key] = true
		return true
	return false

## Un ragnetto che esce da un uovo rotto (ragno normale con un solo punto vita)
func _nest_spiderling(pos: Vector3) -> Enemy:
	var e := _spawn("spider", to_local(pos))
	e.hp = 1
	return e

## le tre guardie del nido: ragni normali (mai il gigante) attorno al nido, a terra
func _nest_guard(i: int) -> Enemy:
	var offs := [Vector3(-1.6, -3.7, 1.6), Vector3(-1.6, -3.7, -1.6), Vector3(0.3, -3.7, 2.3)]
	var e := _spawn("spider", to_local(nest.global_position + (offs[i % 3] as Vector3)))
	e.hp = 3
	return e

const WallTrim := preload("res://scripts/level/wall_trim.gd")
const Wheels := preload("res://scripts/level/wheels.gd")
const WagonFit := preload("res://scripts/level/wagon_fit.gd")
var trim := WallTrim.new()      # Finiture delle pareti (battiscopa, canalina, sporco)
var wall_base: Material      # Il cemento delle sale, uguale in tutte le zone (preso da _lab_room)
## modello Blender proprio della libreria arredi, posato a terra nel locale (nessuna collisione: la aggiunge il chiamante con _lab_solid)
var door_log: Array = []      # [nodo padre, x, z della parete, direzione out] di ogni porta ricavata con _wall_with_doors: il selftest controlla che davanti non ci sia nessun oggetto
var prop_log: Array = []      # [nome modello, nodo] di ogni prop collocato: serve alla tabella di solidita' del selftest
## neon appeso con catenelle: modello proprio (tools/blender/neon_fixture.py); la mesh 'tube' prende il materiale animato dal generatore
func _neon_fixture(parent: Node3D, pos: Vector3, tube_m: Material) -> void:
	var m := _prop(parent, "neon_fixture", pos, 0.0)
	for mi in m.find_children("*tube*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = tube_m

## tratto di binario fra due x: moduli da 2,8 m (rotaie con profilo, traverse, piastre), leggermente scalati in X per coprire la lunghezza
func _track_run(parent: Node3D, xa: float, xb: float, z: float) -> void:
	var ln := xb - xa
	if ln < 0.5:
		return
	var n := maxi(1, roundi(ln / 2.8))
	var sc := ln / (float(n) * 2.8)
	for i in n:
		var m := _prop(parent, "track_module", Vector3(xa + (float(i) + 0.5) * ln / float(n), 0.0, z), 0.0)
		m.scale = Vector3(sc, 1.0, 1.0)

## Indizio del tavolo del lanciafiamme (centro del soppalco): striscia emissiva arancio debole sul bordo e targhetta con scritta, visibili dalla scala; nessuna luce dinamica in piu'
func _flame_table_dress(o: Node3D, c: Vector3) -> void:
	var em := StandardMaterial3D.new()
	em.albedo_color = Color(0.25, 0.08, 0.04)
	em.emission_enabled = true
	em.emission = Color(1.0, 0.42, 0.12)
	em.emission_energy_multiplier = 0.7
	var strip := MeshInstance3D.new()
	strip.name = "StrisciaFiamma"
	strip.mesh = Shell.mesh("flame_strip")
	strip.material_override = em
	strip.position = c + Vector3(0.0, 0.775, -0.385)      # sul bordo anteriore del piano (piano a 0,76 m)
	o.add_child(strip)
	_prop(o, "plaque_flame", c + Vector3(0.0, 0.6, -0.388), PI).name = "TarghettaFiamma"
	var lb := Label3D.new()
	lb.name = "ScrittaFiamma"
	lb.text = "FLAMETHROWER\nFOR CLEARING NESTS ONLY"
	lb.font_size = 32
	lb.pixel_size = 0.0021
	lb.modulate = Color(0.85, 0.2, 0.12)
	lb.outline_size = 0
	lb.no_depth_test = false
	lb.rotation.y = PI      # fronte verso -z (la scala)
	lb.position = c + Vector3(0.0, 0.6, -0.396)
	o.add_child(lb)

func _prop(parent: Node3D, mname: String, pos: Vector3, yaw := 0.0) -> Node3D:
	var ps: PackedScene = null
	if mname in PC_PROPS:      # pista C: versione Blender dettagliata (ALTA/MEDIA secondo AutoQuality), ripiego sul modello di prima
		var pcp: String = Weapons._pc(mname)
		if ResourceLoader.exists(pcp):
			ps = load(pcp) as PackedScene
	if ps == null:
		ps = load("res://assets/models/props/%s.glb" % mname) as PackedScene
	if ps == null:      # modello mancante o non ancora importato: nodo vuoto al suo posto, niente crash
		push_warning("prop mancante: " + mname)
		ps = PackedScene.new()
		var emp := Node3D.new()
		ps.pack(emp)
		emp.free()
	var m := ps.instantiate() as Node3D
	m.position = pos
	m.rotation.y = yaw
	parent.add_child(m)
	prop_log.append([mname, m])
	if mname in SOLID_PROPS or mname.begins_with("rack_server") or mname.begins_with("vending_") or mname.begins_with("oildrum") or mname.begins_with("bunk_") or mname.begins_with("armchair"):
		_prop_solid(m)
	return m

## 431: mobili e arredi pieni diventano solidi per eroe, Rex, Moschito e raggi delle armi (stessa maschera di muri e porte): scatola di collisione sull'ingombro del modello, ridotta di 3 cm per lato cosi' non chiude i passaggi
const Shell := preload("res://scripts/level/shell_kit.gd")      # moduli e pezzi Blender al posto delle primitive
const PC_PROPS := ["locker2", "shelf_metal", "crate_sample", "bench_lab"]
const SOLID_PROPS := ["filing_cabinet", "desk_office", "bench_module", "mess_table", "locker2", "tape_cabinet", "bench_station", "plant_dry", "kitchen_line", "fridge_ind", "floor_lamp", "crates", "coffee_table", "bookshelf", "bin_station", "whiteboard", "water_cooler", "tv_cart", "toilet", "sofa3_0", "sofa3_1", "shower", "self_service", "gas_cart", "coat_stand", "billiard", "bar", "office_safe"]

func _prop_solid(m: Node3D) -> void:
	var box := AABB()
	var first := true
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		var xf := Transform3D.IDENTITY
		var nd: Node = mi
		while nd != null and nd != m:
			xf = (nd as Node3D).transform * xf
			nd = nd.get_parent()
		var bb: AABB = xf * (mi as MeshInstance3D).get_aabb()
		box = bb if first else box.merge(bb)
		first = false
	if first or box.size.x < 0.1 or box.size.z < 0.1:
		return
	var b := StaticBody3D.new()
	b.name = "Collisione"
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(maxf(box.size.x - 0.06, 0.05), box.size.y, maxf(box.size.z - 0.06, 0.05))
	cs.shape = sh
	cs.position = box.get_center()
	b.add_child(cs)
	m.add_child(b)

func _live() -> int:
	var n := 0
	for e in enemies:
		if is_instance_valid(e) and e.state != Enemy.S.DEAD:
			n += 1
	return n

func _spawn(kind: String, local_pos: Vector3, alert := true) -> Enemy:
	var e := Enemy.make(kind, self, level.player)
	level.add_child(e)
	e.global_position = to_global(local_pos)
	e.rotation.y = global_transform.basis.get_euler().y
	enemies.append(e)
	if alert and kind != "exmember":
		e.state = Enemy.S.CHASE
		e.last_known = level.player.global_position
	return e

func _director(delta: float, pl: Node3D) -> void:
	pt += delta
	if drone == null or not is_instance_valid(drone):
		drone = get_tree().get_first_node_in_group("drone") as Drone
		if drone == null:
			drone = Drone.make(pl)
			level.add_child(drone)
	var lz := to_local(pl.global_position).z
	if not sealed_said and phase >= 2 and lz < -8.0 and not breach_open:
		sealed_said = true
		GameState.say("MSG_SEALED")
		get_tree().create_timer(6.0).timeout.connect(func(): if not breach_open: GameState.say("MSG_DRONE_BEHIND"); drone.chirp())
	match phase:
		2:   # solo suoni, 26 s
			if _once("s1", 2.0): Sfx.play("scratch", -16.0, 0.9)
			if _once("s2", 6.0): Sfx.play("skitter", -14.0, 0.8)
			if _once("s3", 9.5): Sfx.play("static", -18.0, 0.7); GameState.say("MSG_REC_NOISES")
			if _once("s4", 13.0): Sfx.play("scratch", -10.0, 0.7); scare(1.5)
			if _once("s5", 17.0): Sfx.play("skitter", -9.0, 1.0)
			if _once("s6", 21.0): Sfx.play("growl", -16.0, 0.8); scare(2.0)
			if _once("s7", 24.5): Sfx.play("clang", -8.0, 0.8)
			if pt > 26.0:
				phase = 3
				pt = 0.0
				flags.clear()
		3:   # avvistamenti discreti, 30 s
			if _once("shadow", 1.0): Sfx.play("skitter", -6.0, 1.3)     # solo il rumore
			if _once("eyes", 9.0): _eyes()
			if _once("bucket", 17.0): _drop_bucket()
			if _once("cart", 23.0): _move_cart()
			if pt > 31.0:
				phase = 4
				pt = 0.0
				flags.clear()
		4:   # primo contatto: i quattro ragni escono uno dopo l'altro dalla fessura nella roccia
			if _once("rat1", 0.5):
				Sfx.play("squeal", -8.0, 0.8)
				GameState.say("MSG_DRONE_SPIDERS"); drone.chirp()
				if grotto != null:
					grotto.start_fissure()
			if pt > 4.0 and (grotto == null or grotto.fissure_done() or pt > 45.0):
				phase = 6
				pt = 0.0
				flags.clear()
				drum_armed = true
		6:   # i due mutanti della spedizione escono dai container
			if _once("w", 1.5):
				Sfx.play("thud", 0.0, 0.7)
				pl.shake(0.8)
				scare(1.0)
				if grotto != null:
					grotto.start_containers()
			if pt > 6.0 and (grotto == null or grotto.containers_done() or pt > 75.0):
				phase = 7
				pt = 0.0
				flags.clear()
		7:   # ex membro in fondo, di spalle
			if _once("lights", 1.0):
				scare(1.2)
			if _once("ex", 2.2):
				var e := _spawn("exmember", Vector3(-0.4, 0, -23.8), false)
				e.rotation.y = global_transform.basis.get_euler().y   # di spalle: guarda verso le macerie (-z locale)
				flags["exm"] = e
				GameState.say("MSG_DRONE_EX"); drone.chirp()
				Sfx.play("rasp", -14.0, 0.7)
			hint_t += delta
			if pt > 20.0 and hint_t > 20.0:
				hint_t = 0.0
				GameState.say("MSG_BARREL")
		20:
			if _once("done", 1.5):
				GameState.convoy_event.emit("breach")
			# rimane il resto della sala: non facciamo piu' nulla, il livello controlla l'arrivo al varco

func _override(n: Node, mat: Material) -> void:
	for c in n.get_children():
		if c is MeshInstance3D:
			(c as MeshInstance3D).material_override = mat
		_override(c, mat)

func _eyes() -> void:
	# occhi che riflettono la luce nell'oscurita' del rimorchio, poi spariscono
	var pos := to_global(Vector3(3.95, 0.35, -4.8))
	var holder := Node3D.new()
	level.add_child(holder)
	holder.global_position = pos
	for sx in [-0.09, 0.09]:
		var mi := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = 0.025
		s.height = 0.05
		s.radial_segments = 6
		s.rings = 3
		mi.mesh = s
		mi.material_override = Mats.emissive(Color(0.9, 1.0, 0.4), 4.0)
		mi.position = Vector3(sx, 0, 0)
		holder.add_child(mi)
	Sfx.play("scratch", -12.0, 1.2)
	var tw := create_tween()
	tw.tween_interval(0.7)
	tw.tween_callback(func(): holder.visible = false)
	tw.tween_interval(0.25)
	tw.tween_callback(func(): holder.visible = true)
	tw.tween_interval(1.0)
	tw.tween_callback(holder.queue_free)

func _drop_bucket() -> void:
	if bucket == null:
		return
	var tw := create_tween()
	tw.tween_property(bucket, "position:y", 0.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func(): Sfx.play("clang", -2.0, 1.0); level.player.shake(0.2))
	tw.tween_property(bucket, "position:y", 0.25, 0.12)
	tw.tween_property(bucket, "position:y", 0.0, 0.12)
	tw.tween_callback(func(): Sfx.play("clang", -8.0, 1.4))

func _move_cart() -> void:
	if cart == null:
		return
	Sfx.play("scratch", -8.0, 0.6)
	var tw := create_tween()
	tw.tween_property(cart, "position:z", cart.position.z - 2.0, 2.2).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(cart, "rotation:y", cart.rotation.y + 0.4, 2.2)

