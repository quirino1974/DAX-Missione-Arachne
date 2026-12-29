extends Node3D
## Livello 1, tappa A: discesa in profondita' dall'ingresso fino al fondo del pozzo e alla galleria del convoglio.
## Le mesh delle gallerie sono pre-calcolate (tools/bake_level.gd); qui si montano, si illuminano e si arredano.
const Timber := preload("res://scripts/level/timber.gd")

var A: Tube
var B: Tube
var shaft: Dictionary
var rng := RandomNumberGenerator.new()
var lamps: Array = []        # [light, energia, fase]
var player: Node3D
var level_env: Environment      # ambiente del livello (il laboratorio del bunker lo schiarisce e lo neutralizza)
var elevator: Elevator
var generator_light: OmniLight3D
var generator_audio: AudioStreamPlayer3D
var t_acc := 0.0
var shadow_timer := 0.0
var noise := FastNoiseLite.new()
var end_point := Vector3.ZERO
var end_reached := false
var tubes := {}
var convoy: Convoy
var solids: Array = []        # [tipo, corpo statico] per il selftest sulle collisioni
const LOD_NEAR := 30.0
const LOD_FAR := 80.0

signal progress(f: float)
signal built
var staged := false           # true: costruzione a fasi con un frame tra l'una e l'altra (schermata Loading)
var is_built := false
var prebuild := false         # Costruito di nascosto (lontano, processi spenti) mentre si e' nel livello 0; adopt lo porta in scena
var _we_pending: WorldEnvironment
const STAGES := 12
var _stage_n := 0
var stage_log := false

var _tick_n := 0
func tick() -> void:
	_tick_n += 1
	progress.emit(minf(0.95, (float(_stage_n) + 0.08 * float(_tick_n)) / float(STAGES)))
	if stage_log:
		print("TICK ", _tick_n, " t=", Time.get_ticks_msec())
	if staged:
		await get_tree().process_frame
		await get_tree().process_frame

func sub_stage(i: int, n: int) -> void:
	progress.emit((float(_stage_n) + float(i) / float(n)) / float(STAGES))
	if stage_log:
		print("SUB ", i, "/", n, " t=", Time.get_ticks_msec())
	if staged:
		await get_tree().process_frame
		await get_tree().process_frame

## fetta di tempo: in costruzione a fasi cede il frame se sono passati slice_ms dall'ultima cessione, cosi' l'intro e il titolo restano fluidi
var slice_ms := 6
var _slice_t := 0
var _slice_last := 0
func slice(tag := "") -> void:
	if not staged:
		return
	var now := Time.get_ticks_msec()
	if stage_log and now - _slice_last > 100:
		print("SLICEGAP ", tag, " ", now - _slice_last, " ms")
	if now - _slice_t >= slice_ms:
		await get_tree().process_frame
		_slice_t = Time.get_ticks_msec()
	_slice_last = Time.get_ticks_msec()

## tempo CPU del processo (utime+stime da /proc/self/stat), per confrontare le costruzioni anche con la macchina carica
func cpu_s() -> float:
	var f := FileAccess.open("/proc/self/stat", FileAccess.READ)
	if f == null:
		return -1.0
	var parts := f.get_line().rsplit(")", true, 1)[1].strip_edges().split(" ")
	return (float(parts[11]) + float(parts[12])) / 100.0

func _stage() -> void:
	_stage_n += 1
	progress.emit(float(_stage_n) / float(STAGES))
	if stage_log:
		print("STAGE ", _stage_n, " t=", Time.get_ticks_msec(), " cpu=", cpu_s())
	if staged:
		await get_tree().process_frame
		await get_tree().process_frame

func _ready() -> void:
	set_process(false)
	set_physics_process(false)
	stage_log = LaunchArgs.get_user().has("--stagelog")
	rng.seed = 7
	noise.seed = 3
	noise.frequency = 0.8
	A = Layout.tube_a()
	B = Layout.tube_b(A)
	shaft = Layout.shaft_info(A)
	tubes = {"A": A, "B": B}
	_environment()
	await _stage()
	_load_geometry()
	await _stage()
	for t in [A, B]:
		_timbers(t)
	await _stage()
	_rails(A, [[2.0, 84.0], [111.0, 205.0]], [[130.0, 150.0], [60.0, 70.0]])
	_rails(B, [[2.0, 108.0]], [[20.0, 36.0], [84.0, 100.0]])
	# respingenti poveri a ogni capo di binario: la faccia guarda l'interno del tratto (dir +1 = verso +s)
	_mine_buffer(B, 108.0, -1, -1.5)      # E' l'unico accesso alla sala, va di lato come gli altri capi attraversati
	# capi che il giocatore e il bot attraversano (ordine di Jerry): respingente spostato di lato, fuori dal corridoio camminabile, collisione solo sul suo ingombro
	_mine_buffer(A, 2.6, 1, 1.5)
	_mine_buffer(A, 84.0, -1, -1.5)
	_mine_buffer(A, 111.0, 1, 1.5)
	_mine_buffer(A, 205.0, -1, -1.5)
	_mine_buffer(B, 3.2, 1, 1.5)      # A destra; a sinistra c'e' la pulsantiera della cabina e uscendo dritti si sbatteva contro il respingente
	_seal1_rubble()
	_stairs()
	await _stage()
	_pebbles(A, 2.0, 210.0, 500)
	_pebbles(B, 2.0, 122.0, 300)
	_puddles()
	await _stage()
	_portal(A, A.s1)
	_portal(B, B.s0)
	_shaft_setup()
	await _stage()
	if not GameState.flags.has("nolamps"):
		_lamps()
	await _stage()
	await _decor()
	await _stage()
	await _dress_galleries()
	await _stage()
	_gear()
	_pickups()
	_clues()
	await _stage()
	_generator()
	if not GameState.flags.has("noprobes"):
		_probes()
		_bats()
	await _stage()
	_finale()
	await _stage()
	if not prebuild:
		set_process(true)
		set_physics_process(true)
	is_built = true
	built.emit()
	_snap_wall_mounts()

## Porta in scena il livello costruito in anticipo (stessa posizione e stato di un caricamento normale)
func adopt() -> void:
	prebuild = false
	position = Vector3.ZERO
	visible = true
	process_mode = Node.PROCESS_MODE_INHERIT
	_resync_moving_bodies(self)
	if _we_pending != null:
		add_child(_we_pending)
		_we_pending = null
	GameState.keys.clear()
	GameState.convoy_node = convoy
	set_process(true)
	set_physics_process(true)

## I corpi mobili con sync_to_physics (cabina dell'ascensore, contrappeso, treno) non seguono lo spostamento del genitore: il server fisico li teneva
## ai 20 km della costruzione anticipata e al primo passo riportava li' anche il nodo (cabina sparita, "Call lift" rispondeva che era gia' in cima).
## Qui, prima di quel passo, si da' al server la posizione giusta.
func _resync_moving_bodies(n: Node) -> void:
	if n is AnimatableBody3D and (n as AnimatableBody3D).sync_to_physics:
		var b := n as AnimatableBody3D
		PhysicsServer3D.body_set_state(b.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, b.global_transform)
	for c in n.get_children():
		_resync_moving_bodies(c)

# ------------------------------------------------------------------ percorso e quote
func tube_pos(t: Tube, s: float, x: float, dy := 0.0) -> Vector3:
	return t.floor_point(s, x, dy)

## segreto 1: sigillo sotto un cumulo di detriti nella galleria A; a mano e' troppo pesante, DOG-999 lo scava se e' vicino
func _seal1_rubble() -> void:
	var holder := Node3D.new()
	holder.name = "DetritiSigillo1"
	for k in 3:
		var rb: Node3D = load("res://assets/models/props/rockblock_%d.glb" % [2 + k]).instantiate()
		rb.position = Vector3(float(k - 1) * 0.35, 0.0, float(k % 2) * 0.25 - 0.1)
		rb.rotation.y = float(k) * 1.7
		rb.scale = Vector3.ONE * (0.55 + 0.1 * float(k))
		holder.add_child(rb)
	place(A, 44.0, 1.5, 0.0, holder)
	var plate: Node3D = load("res://assets/models/props/seal_plate.glb").instantiate()
	plate.position = Vector3(0.0, 0.18, 0.0)
	plate.rotation = Vector3(-PI / 2.0, 0.0, 0.0)
	plate.visible = false
	holder.add_child(plate)
	var it := Interactable.new()
	it.prompt = "LBL_SEAL_DIG"
	it.reach = 2.4
	it.position = Vector3(0.0, 0.5, 0.0)
	holder.add_child(it)
	# senza torcia il cumulo si perde nel buio: una piccola spia ambra caduta tra i massi, rivolta verso la galleria
	var lamp: Node3D = preload("res://scripts/world/hint_lamp.gd").make(holder, Vector3(-0.66, 0.09, 0.08), -PI / 2.0, 0.28, 1.3)
	var open_pile := func():
		for c in holder.get_children():
			if c != plate and c is Node3D and not (c is Interactable):
				c.visible = false
		plate.visible = true
	if Secrets.seals.has(1):
		open_pile.call()
		it.enabled = false
	it.callback = func():
		if Secrets.seals.has(1):
			return
		var dog := get_tree().get_first_node_in_group("dog999") as Node3D
		if dog != null and dog.global_position.distance_to(holder.global_position) < 5.0:
			GameState.say("MSG_SEAL_DIG_YES")
			open_pile.call()
			Secrets.claim_seal(1)
			it.enabled = false
		else:
			GameState.say("MSG_SEAL_DIG_NO")
	Secrets.register_spot("seal1", it)

var track_ends: Array = []
func _mine_buffer(t: Tube, s: float, dir: int, lat := 0.0) -> void:
	var body := StaticBody3D.new()
	body.name = "RespingenteMiniera_%s%d" % [t.name, int(s)]      # nome unico: senza, i doppioni diventano @StaticBody3D@N
	var m: Node3D = load("res://assets/models/props/buffer_mine.glb").instantiate()
	m.scale = Vector3(1.0, 1.0, 0.65)
	body.add_child(m)
	_box_body(body, Vector3(0.9, 1.0, 1.3), Vector3(-0.35, 0.5, 0.0))
	place(t, s, lat, -90.0 * dir, body, 1.0, 0.06)
	track_ends.append([t.name, s, dir, lat])

func spawn_transform() -> Transform3D:
	var xf := A.frame_at(1.0)
	return Transform3D(Basis(Vector3.UP, A.yaw[int((1.0 - A.s0) / Tube.DS)]), A.floor_point(1.0, 0.0, 0.12))

func place(t: Tube, s: float, x: float, yaw_deg: float, node: Node3D, sc := 1.0, dy := 0.0) -> Node3D:
	var xf := t.frame_at(s)
	node.transform = Transform3D(xf.basis.rotated(xf.basis.y, deg_to_rad(yaw_deg)).scaled(Vector3.ONE * sc), t.floor_point(s, x, dy))
	add_child(node)
	return node

func model(name: String) -> Node3D:
	if name == "Barrel":
		return Modern.oil_drum()
	if name in ["Crate_Wooden", "Crate_Metal", "Chest_Wood"]:
		return Modern.crate_visual(name)        # niente bauli: solo casse moderne
	var res = load("res://assets/props/%s.gltf" % name)
	if res == null:
		push_warning("modello mancante " + name)
		return Node3D.new()
	return res.instantiate()

func _box_body(parent: Node3D, size: Vector3, center: Vector3) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	cs.position = center
	parent.add_child(cs)
	return cs

## riquadro del modello nello spazio del nodo radice (somma delle mesh figlie)
func _model_aabb(root: Node3D) -> AABB:
	var out := [AABB(), false]
	_aabb_walk(root, Transform3D.IDENTITY, out)
	return out[0]

func _aabb_walk(n: Node, xf: Transform3D, out: Array) -> void:
	for c in n.get_children():
		if c is Node3D:
			var cx: Transform3D = xf * (c as Node3D).transform
			if c is MeshInstance3D and (c as MeshInstance3D).mesh != null:
				var a: AABB = cx * (c as MeshInstance3D).mesh.get_aabb()
				out[0] = a if not out[1] else (out[0] as AABB).merge(a)
				out[1] = true
			_aabb_walk(c, cx, out)

## oggetto solido: la collisione e' un box ricavato dalle misure reali del modello (per scala)
func solid_prop(t: Tube, s: float, x: float, yaw_deg: float, mname: String, sc: float, _unused := Vector3.ZERO, destructible := false, dy := 0.0) -> Node3D:
	var body: StaticBody3D
	if destructible:
		body = Destructible.new()
	else:
		body = StaticBody3D.new()
	var m := model(mname)
	m.scale = Vector3.ONE * sc
	body.add_child(m)
	var bb := _model_aabb(m)
	bb = AABB(bb.position * sc, bb.size * sc)
	var sz := bb.size.max(Vector3(0.1, 0.1, 0.1))
	_box_body(body, sz, bb.position + bb.size * 0.5)
	body.name = mname + "_s%d" % int(s)
	place(t, s, x, yaw_deg, body, 1.0, dy)
	solids.append([mname, body])
	return body

## segmento di legno solido (palo, trave, puntone): box orientato lungo a-b
func _beam_col(body: StaticBody3D, a: Vector3, b: Vector3, w: float, h: float, up := Vector3.UP) -> void:
	var d := b - a
	var len := d.length()
	if len < 0.01:
		return
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(w, h, len)
	cs.shape = bx
	var zb := -d.normalized()
	var u := up if absf(up.normalized().dot(zb)) < 0.95 else Vector3.RIGHT
	var xb := u.cross(zb).normalized()
	var yb := zb.cross(xb)
	cs.transform = Transform3D(Basis(xb, yb, zb), (a + b) * 0.5)
	body.add_child(cs)

## parete sottile solida tra due punti a terra (ringhiere): alta h dal piano a-b
func _wall_col(body: StaticBody3D, a: Vector3, b: Vector3, h: float, thick := 0.1) -> void:
	var up := Vector3.UP
	_beam_col(body, a + up * (h * 0.5), b + up * (h * 0.5), thick, h, up)

# ------------------------------------------------------------------ ambiente
func _environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.004, 0.004, 0.005)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.3, 0.34, 0.36)
	env.ambient_light_energy = 0.62
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.15
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_bloom = 0.03
	env.glow_hdr_threshold = 1.0
	env.fog_enabled = true
	env.fog_light_color = Color(0.085, 0.1, 0.105)
	env.fog_density = 0.024
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.2
	env.adjustment_saturation = 0.85
	env.adjustment_color_correction = Level0.grade_lut(Color(0.0, 0.05, 0.06), Color(1.0, 0.86, 0.68))
	if GameState.flags.has("noglow"):
		env.glow_enabled = false
	if GameState.flags.has("noadjust"):
		env.adjustment_enabled = false
	if GameState.flags.has("nofog"):
		env.fog_enabled = false
	if GameState.flags.has("noaces"):
		env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = env
	if prebuild:
		_we_pending = we      # l'ambiente del livello 1 non deve sostituire quello del livello 0: si aggiunge in adopt()
	else:
		add_child(we)
	level_env = env

func _load_geometry() -> void:
	for tn in ["A", "B"]:
		var body := StaticBody3D.new()
		body.name = "Collisione" + tn
		add_child(body)
		var parent := Node3D.new()
		parent.name = "Galleria" + tn
		add_child(parent)
		var i := 0
		while ResourceLoader.exists("res://assets/level/tube%s_%02d.res" % [tn, i]):
			var mesh: ArrayMesh = load("res://assets/level/tube%s_%02d.res" % [tn, i])
			var mi := MeshInstance3D.new()
			mi.mesh = mesh
			mi.set_surface_override_material(0, Mats.rock_wall())
			mi.set_surface_override_material(1, Mats.floor_mat())
			mi.visibility_range_end = LOD_NEAR
			mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
			parent.add_child(mi)
			# livello di dettaglio lontano: un quarto dei triangoli, senza ombre, fino al limite di visibilita'
			var lp := "res://assets/level/tube%s_%02d_lod1.res" % [tn, i]
			if ResourceLoader.exists(lp):
				var lod := MeshInstance3D.new()
				lod.mesh = load(lp)
				lod.set_surface_override_material(0, Mats.rock_wall())
				lod.set_surface_override_material(1, Mats.floor_mat())
				lod.visibility_range_begin = LOD_NEAR
				lod.visibility_range_end = LOD_FAR
				lod.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				parent.add_child(lod)
			var cs := CollisionShape3D.new()
			cs.shape = load("res://assets/level/tube%s_%02d_shape.res" % [tn, i])
			body.add_child(cs)
			i += 1
	# pozzo
	var sm: ArrayMesh = load("res://assets/level/shaft.res")
	var smi := MeshInstance3D.new()
	smi.mesh = sm
	smi.name = "Pozzo"
	smi.set_surface_override_material(0, Mats.rock_wall())
	smi.set_surface_override_material(1, Mats.floor_mat())
	add_child(smi)
	var sb := StaticBody3D.new()
	var scs := CollisionShape3D.new()
	scs.shape = load("res://assets/level/shaft_shape.res")
	# il fondo del pozzo e' avvolto verso il basso: senza collisione sulle facce posteriori si cadeva nel vuoto uscendo dalla cabina
	(scs.shape as ConcavePolygonShape3D).backface_collision = true
	sb.add_child(scs)
	add_child(sb)
	# tappi neri
	for n in ["capA_start", "capB_end"]:   # A termina nel pozzo: niente tappo in fondo
		if n == "capB_end":      # B finisce nel muro del bunker (convoy.gd): niente tappo di roccia, il passaggio resta libero quando il portone si apre
			continue
		var cm := MeshInstance3D.new()
		cm.mesh = load("res://assets/level/%s.res" % n)
		cm.material_override = Mats.rock_wall()     # roccia vera (mai nero), con la stessa texture delle pareti
		add_child(cm)
		var cbody := StaticBody3D.new()
		cbody.name = "Collisione_" + n
		var ccs := CollisionShape3D.new()
		var cshape := cm.mesh.create_trimesh_shape()
		cshape.backface_collision = true
		ccs.shape = cshape
		cbody.add_child(ccs)
		add_child(cbody)
		if n == "capB_end":
			_end_wall_debris()
	# apertura iniziale: luce del giorno oltre l'imbocco
	var xf0 := A.frame_at(A.s0)
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(9, 8)
	q.mesh = qm
	var day := StandardMaterial3D.new()
	day.albedo_color = Color(1, 0.95, 0.85)
	day.emission_enabled = true
	day.emission = Color(1.0, 0.93, 0.8)
	day.emission_energy_multiplier = 4.0
	day.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	q.material_override = day
	q.transform = Transform3D(xf0.basis, xf0 * Vector3(0, 1.3, -0.2))
	add_child(q)
	var dl := OmniLight3D.new()
	dl.light_color = Color(0.85, 0.92, 1.0)
	dl.light_energy = 4.0
	dl.omni_range = 14.0
	dl.position = xf0 * Vector3(0, 2.0, 1.5)
	add_child(dl)

# ------------------------------------------------------------------ centine
func _timbers(t: Tube) -> void:
	# sostegni vari: portali di legno di spessore e inclinazione diversi, puntelli singoli, archi d'acciaio, tratti non armati,
	# tavole sopra la trave e un cavo che segue la galleria. Passo irregolare.
	var wood := Timber.new(t.seed_ * 7)      # legni modellati in Blender
	var mbs := MB.new(t.seed_ * 11)
	var cbody := StaticBody3D.new()
	cbody.name = "CollisioneCentine" + t.name
	add_child(cbody)
	solids.append(["centina", cbody])
	var s := t.s0 + 4.0
	var cable_prev := Vector3.ZERO
	var has_cable := false
	var cable_side := 1.0 if rng.randf() < 0.5 else -1.0
	while s < (t.s1 - 4.0 if t == A else 150.0):      # tratto B oltre il blocco: niente centine di legno, solo cemento
		var wlv := t.wl(s)
		var wrv := t.wr(s)
		var h := t.hh(s)
		var pitch_steep := absf(t.pitch[int((s - t.s0) / Tube.DS)]) > deg_to_rad(15.0)
		if maxf(wlv, wrv) > 2.5 or h > 3.4 or pitch_steep:
			s += 6.0
			has_cable = false
			continue
		var xf := t.frame_at(s)
		wood.set_position(s)
		var ytop := maxf(minf(h * 0.62, 2.1), minf(1.95, h * 0.78))   # trave trasversale sopra la testa del giocatore
		var col := Color.WHITE.darkened(rng.randf() * 0.35)
		var kind := rng.randf()
		var thick := rng.randf_range(0.14, 0.27)
		var tilt := rng.randf_range(-0.05, 0.05)
		# cavo di servizio appeso a un lato
		var cw := (wrv if cable_side > 0.0 else wlv) * 0.86
		var cp := xf * Vector3(cable_side * cw, ytop - 0.15 - rng.randf() * 0.1, 0)
		if has_cable and cp.distance_to(cable_prev) < 14.0:
			mbs.beam(cable_prev, cp, 0.03, 0.03, xf.basis.x, Color(0.15, 0.15, 0.17))
		cable_prev = cp
		has_cable = true
		if kind < 0.14:                  # tratto non armato: roccia viva
			s += rng.randf_range(8.0, 14.0)
			continue
		if kind < 0.30:                  # arco d'acciaio (centina metallica a tre segmenti)
			var pxs := minf(wlv, wrv) * 0.72
			var pts := [Vector3(-pxs, t.floor_y(-pxs, s) - 0.1, 0), Vector3(-pxs * 0.92, ytop * 0.8, 0), Vector3(-pxs * 0.5, ytop + 0.12, 0),
				Vector3(pxs * 0.5, ytop + 0.12, 0), Vector3(pxs * 0.92, ytop * 0.8, 0), Vector3(pxs, t.floor_y(pxs, s) - 0.1, 0)]
			for i in range(pts.size() - 1):
				mbs.beam(xf * pts[i], xf * pts[i + 1], 0.13, 0.07, xf.basis.z.cross(pts[i + 1] - pts[i]).normalized() if false else xf.basis.z, Color(0.5, 0.52, 0.55))
				_beam_col(cbody, xf * pts[i], xf * pts[i + 1], 0.16, 0.16, xf.basis.z)
			s += rng.randf_range(4.5, 8.0)
			continue
		var broken := rng.randf() < 0.1
		var tops := []
		var single := kind < 0.45         # solo i due puntelli, senza trave (rozzi, inclinati)
		for side in [-1.0, 1.0]:
			var w := wrv if side > 0.0 else wlv
			var px := w * rng.randf_range(0.72, 0.86)
			var lean := 0.07 + tilt + rng.randf_range(-0.04, 0.1)
			var bot := Vector3(side * px, t.floor_y(side * px, s) - 0.1, 0)
			var top := Vector3(side * (px - lean), ytop + rng.randf_range(-0.12, 0.1), 0)
			if broken and side > 0.0:
				top = Vector3(side * (px + 0.35), ytop - 0.55, 0)   # montante spezzato che cede
			var th := thick * (1.0 if not single else 1.25)
			wood.log_beam(xf * bot, xf * top, th * 1.05, th * rng.randf_range(0.85, 1.05), xf.basis.x, col, 0.8)
			_beam_col(cbody, xf * bot, xf * top, th + 0.06, th + 0.06, xf.basis.x)
			tops.append(top)
			if rng.randf() < 0.7:
				var inner := Vector3(side * (px - lean - rng.randf_range(0.35, 0.7)), ytop, 0)
				var low := Vector3(side * (px - lean), ytop - rng.randf_range(0.45, 0.8), 0)
				wood.square_beam(xf * low, xf * inner, 0.11, 0.11, xf.basis.x, col, 0.3)
				_beam_col(cbody, xf * low, xf * inner, 0.18, 0.18, xf.basis.x)
		if not single:
			var ta: Vector3 = tops[0]
			var tb: Vector3 = tops[1]
			var dy := 0.3 if broken else rng.randf_range(-0.08, 0.08)
			wood.square_beam(xf * Vector3(ta.x * 1.08, ta.y + 0.05, 0), xf * Vector3(tb.x * 1.08, tb.y + 0.05 - dy, 0), thick + 0.04, thick + 0.04, xf.basis.y, col, 0.1)
			# puntoncino sotto la trave, cuneo di legno verso la volta e piastre di ferro bullonate sulle due facce del giunto
			for tp in [ta, tb]:
				var sx := signf(tp.x)
				var lift: float = tp.y + 0.05 + thick * 0.5 - (dy if tp == tb else 0.0)
				wood.square_beam(xf * Vector3(tp.x, tp.y - 0.34, 0.0), xf * Vector3(tp.x - sx * 0.3, tp.y - 0.02, 0.0), 0.11, 0.11, xf.basis.x, col.darkened(0.2), 0.2)
				wood.wedge(xf * Vector3(tp.x + sx * 0.04, lift + 0.035, 0.0), xf * Vector3(tp.x - sx * 0.3, lift + 0.035, 0.0), 0.08, thick * 0.8, xf.basis.y, col.lightened(0.1))
				for face in [-1.0, 1.0]:
					wood.strap(xf * Vector3(tp.x, tp.y - 0.06 - (dy if tp == tb else 0.0), face * (thick * 0.5 + 0.026)), xf.basis.x, xf.basis.y, xf.basis.z * face)
			_beam_col(cbody, xf * Vector3(ta.x, ta.y + 0.05, 0), xf * Vector3(tb.x, tb.y + 0.05 - dy, 0), thick + 0.1, thick + 0.1, xf.basis.y)
			if rng.randf() < 0.4:        # tavole di rivestimento sopra la trave, verso la volta
				for q in 3:
					var zz := (q - 1) * 0.16
					wood.square_beam(xf * Vector3(ta.x * 0.9, ta.y + 0.2 + q * 0.015, zz), xf * Vector3(tb.x * 0.9, tb.y + 0.2 + q * 0.015, zz), 0.15, 0.04, xf.basis.y, col.darkened(0.15))
		s += rng.randf_range(3.6, 9.5)
	wood.build(self, "Centine" + t.name, Mats.wood(), Mats.plain(Color(0.3, 0.2, 0.14), 0.65, 0.35))
	add_child(MB.instance(mbs.commit(Mats.plain(Color(0.46, 0.46, 0.48), 0.6, 0.05)), "CentineAcciaio" + t.name))

func _portal(t: Tube, s: float) -> void:
	# cornice di legno all'imbocco del pozzo: copre le giunture con la roccia del pozzo
	var mb := MB.new(99)
	var xf := t.frame_at(s)
	var wlv := t.wl(s)
	var wrv := t.wr(s)
	var h := t.hh(s)
	var dz := 0.0
	var ytop := h * 0.72
	var pbody := StaticBody3D.new()
	pbody.name = "CollisionePortale" + t.name
	add_child(pbody)
	solids.append(["portale", pbody])
	_beam_col(pbody, xf * Vector3(-wlv - 0.1, -0.2, dz), xf * Vector3(-wlv - 0.1, ytop, dz), 0.55, 0.45, xf.basis.x)
	_beam_col(pbody, xf * Vector3(wrv + 0.1, -0.2, dz), xf * Vector3(wrv + 0.1, ytop, dz), 0.55, 0.45, xf.basis.x)
	_beam_col(pbody, xf * Vector3(-wlv - 0.3, ytop + 0.1, dz), xf * Vector3(wrv + 0.3, ytop + 0.1, dz), 0.6, 0.5, xf.basis.y)
	var wood := Timber.new(int(s) + 99)
	wood.square_beam(xf * Vector3(-wlv - 0.1, -0.2, dz), xf * Vector3(-wlv - 0.1, ytop, dz), 0.55, 0.45, xf.basis.x, Color.WHITE, 0.7)
	wood.square_beam(xf * Vector3(wrv + 0.1, -0.2, dz), xf * Vector3(wrv + 0.1, ytop, dz), 0.55, 0.45, xf.basis.x, Color.WHITE, 0.7)
	wood.square_beam(xf * Vector3(-wlv - 0.5, ytop + 0.1, dz), xf * Vector3(wrv + 0.5, ytop + 0.1, dz), 0.6, 0.5, xf.basis.y)
	for side in [-wlv - 0.1, wrv + 0.1]:
		for face in [-1.0, 1.0]:
			wood.strap(xf * Vector3(side, ytop - 0.05, dz + face * 0.33), xf.basis.x, xf.basis.y, xf.basis.z * face)
	wood.build(self, "PortaleLegno" + t.name, Mats.wood(), Mats.plain(Color(0.3, 0.2, 0.14), 0.65, 0.35))
	# nasconde la parte alta tra architrave e soffitto
	mb.box(Transform3D(xf.basis, xf * Vector3((wrv - wlv) * 0.5, (ytop + h) * 0.5 + 0.35, dz)), Vector3(wlv + wrv + 1.0, h - ytop + 0.4, 0.3), Color(0.55, 0.5, 0.45))
	add_child(MB.instance(mb.commit(Mats.wood()), "Portale" + t.name))

# ------------------------------------------------------------------ binari, traversine, scale
func _rails(t: Tube, ranges: Array, broken: Array) -> void:
	var rail_mesh: Mesh = _rail_seg_mesh()      # profilo a doppio T (tools/blender/rail_seg.py)
	var rmm := MultiMesh.new()
	rmm.transform_format = MultiMesh.TRANSFORM_3D
	rmm.mesh = rail_mesh
	var smb := MB.new(1)
	smb.box(Transform3D.IDENTITY, Vector3(1.3, 0.07, 0.18))
	var sleeper_mesh := smb.commit(Mats.wood())
	var smm := MultiMesh.new()
	smm.transform_format = MultiMesh.TRANSFORM_3D
	smm.mesh = sleeper_mesh
	var rails := {}
	var sleepers := {}
	for r in ranges:
		var s: float = r[0]
		while s < r[1]:
			var in_broken := false
			for bz in broken:
				if s >= bz[0] and s <= bz[1]:
					in_broken = true
			for side in [-0.45, 0.45]:
				if rng.randf() < (0.3 if in_broken else 0.01):
					continue
				var pa := t.floor_point(s, side, 0.06)
				var pb := t.floor_point(s + Tube.DS, side, 0.06)
				var z := (pb - pa).normalized()
				var up := t.frame_at(s).basis.y
				var x := up.cross(z).normalized()
				var y := z.cross(x)
				var bas := Basis(x, y, z)
				if in_broken and rng.randf() < 0.4:
					bas = bas.rotated(x, deg_to_rad(rng.randf_range(8, 30)))
					bas = bas.rotated(y, deg_to_rad(rng.randf_range(-8, 8)))
				_group(rails, s).append(Transform3D(bas, (pa + pb) * 0.5))
			var xf := t.frame_at(s)
			if not (in_broken and rng.randf() < 0.25):
				var sb := xf.basis.rotated(xf.basis.y, rng.randf_range(-0.05, 0.05))
				_group(sleepers, s).append(Transform3D(sb, t.floor_point(s, 0.0, 0.03)))
			s += Tube.DS
	_flush(rail_mesh, rails, Mats.rust(), "Binari" + t.name)
	_flush(sleeper_mesh, sleepers, null, "Traversine" + t.name)

func _rail_seg_mesh() -> Mesh:
	var sc := (load("res://assets/models/props/rail_seg.glb") as PackedScene).instantiate()
	var found: Mesh = null
	for mi in sc.find_children("*", "MeshInstance3D", true, false):
		found = (mi as MeshInstance3D).mesh
		break
	sc.free()
	if found == null:
		var bm := BoxMesh.new()
		bm.size = Vector3(0.07, 0.11, Tube.DS + 0.03)
		return bm
	return found

## raggruppa le istanze per tratti di 20 m: cosi' il culling scarta i tratti lontani
func _group(d: Dictionary, s: float) -> Array:
	var k := int(s / 20.0)
	if not d.has(k):
		d[k] = []
	return d[k]

func _flush(mesh: Mesh, groups: Dictionary, mat: Material, nm: String, colors := {}) -> void:
	for k in groups:
		var arr: Array = groups[k]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = not colors.is_empty()
		mm.mesh = mesh
		mm.instance_count = arr.size()
		for i in arr.size():
			mm.set_instance_transform(i, arr[i])
			if not colors.is_empty():
				mm.set_instance_color(i, colors[k][i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		if mat != null:
			mi.material_override = mat
		mi.name = "%s_%d" % [nm, k]
		mi.visibility_range_end = LOD_FAR
		add_child(mi)

func _stairs() -> void:
	# scala di servizio: gradini di tavole + fianchi, sulla rampa ripida di A (collisione = la rampa stessa)
	var mb := MB.new(55)
	var rb := MB.new(56)
	var s := 86.0
	while s < 108.0:
		var xf := A.frame_at(s)
		var wlv := A.wl(s)
		var wrv := A.wr(s)
		var sc := Color.WHITE.darkened(rng.randf() * 0.3)
		var missing := rng.randf() < 0.08
		if not missing:
			mb.box(Transform3D(xf.basis, A.floor_point(s, 0.0, 0.035)), Vector3(minf(wlv, wrv) * 2.0 - 0.5, 0.07, 0.3), sc)
		s += 0.46
	var rbody := StaticBody3D.new()
	rbody.name = "CollisioneCorrimano"
	add_child(rbody)
	solids.append(["ringhiera", rbody])
	for side in [-1.0, 1.0]:
		var pa := A.floor_point(86.0, side * 1.1, 0.0)
		var pb := A.floor_point(108.0, side * 1.1, 0.0)
		_wall_col(rbody, pa, pb, 1.0)
		rb.beam(pa + Vector3(0, 0.95, 0), pb + Vector3(0, 0.95, 0), 0.08, 0.08, Vector3.UP)
		var ss := 86.0
		while ss < 108.0:
			var p := A.floor_point(ss, side * 1.1, 0.0)
			rb.beam(p, p + Vector3(0, 0.95, 0), 0.07, 0.07, Vector3.RIGHT)
			ss += 4.0
	add_child(MB.instance(mb.commit(Mats.wood()), "Scale"))
	add_child(MB.instance(rb.commit(Mats.metal()), "CorrimanoScale"))

func _pebbles(t: Tube, a: float, b: float, count: int) -> void:
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 0.8
	sm.radial_segments = 6
	sm.rings = 3
	var groups := {}
	var colors := {}
	for i in count:
		var s := rng.randf_range(a, b)
		var w := t.wr(s) if rng.randf() < 0.5 else -t.wl(s)
		var x := w * (rng.randf() ** 0.6) * 0.97
		var big := rng.randf() < 0.12 and absf(x) > 0.9
		var sz := rng.randf_range(0.05, 0.15) * (3.0 if big else 1.0)
		var bas := Basis.from_euler(Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU)).scaled(Vector3(sz, sz * rng.randf_range(0.5, 0.9), sz * rng.randf_range(0.7, 1.2)))
		var grp := _group(groups, s)
		grp.append(Transform3D(bas, t.floor_point(s, x, sz * 0.15)))
		var k := int(s / 20.0)
		if not colors.has(k):
			colors[k] = []
		var g := rng.randf_range(0.35, 0.75)
		colors[k].append(Color(g, g * 0.95, g * 0.88))
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = Mats.tex("Rock030_Color")
	mat.normal_enabled = true
	mat.normal_texture = Mats.tex("Rock030_NormalGL")
	mat.vertex_color_use_as_albedo = true
	mat.uv1_scale = Vector3(1.5, 1.5, 1)
	mat.roughness = 0.9
	_flush(sm, groups, mat, "Ciottoli" + t.name, colors)

func _puddles() -> void:
	var spec := [["A", 9.0, -0.15, 0.7], ["A", 16.0, 0.35, 0.55], ["A", 23.0, -0.4, 0.8], ["A", 38.0, 0.8, 1.0], ["A", 55.0, -0.3, 0.6],
		["A", 70.0, 0.2, 0.7], ["A", 118.0, -0.5, 0.9], ["A", 135.0, 0.3, 0.8], ["A", 145.0, -0.2, 0.7], ["A", 168.0, 0.0, 1.2], ["A", 195.0, 0.2, 0.7],
		["B", 6.0, 0.2, 0.6], ["B", 22.0, -0.3, 0.9], ["B", 47.0, 0.2, 0.8], ["B", 64.0, -0.5, 1.3], ["B", 90.0, 0.1, 0.8]]
	var nz := FastNoiseLite.new()
	nz.seed = 9
	nz.frequency = 0.9
	for sp in spec:
		var t: Tube = tubes[sp[0]]
		var s: float = sp[1]
		var cx: float = sp[2]
		var rad: float = sp[3]
		var xf := t.frame_at(s)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var seg := 28
		var pc := xf * Vector3(cx, t.floor_y(cx, s) + 0.022, 0)
		for i in seg:
			var a0 := TAU * i / seg
			var a1 := TAU * (i + 1) / seg
			var r0 := rad * (0.7 + 0.4 * nz.get_noise_2d(cos(a0) * 2.0 + s, sin(a0) * 2.0))
			var r1 := rad * (0.7 + 0.4 * nz.get_noise_2d(cos(a1) * 2.0 + s, sin(a1) * 2.0))
			var x0 := cx + cos(a0) * r0
			var x1 := cx + cos(a1) * r1
			var p0 := xf * Vector3(x0, t.floor_y(x0, s + sin(a0) * r0 * 1.7) + 0.022, sin(a0) * r0 * 1.7)
			var p1 := xf * Vector3(x1, t.floor_y(x1, s + sin(a1) * r1 * 1.7) + 0.022, sin(a1) * r1 * 1.7)
			var tri := [pc, p0, p1]
			if (p0 - pc).cross(p1 - pc).dot(xf.basis.y) > 0.0:
				tri = [pc, p1, p0]
			for v in tri:
				st.set_normal(xf.basis.y)
				st.add_vertex(v)
		st.set_material(Mats.puddle())
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)

## pipistrelli innocui appesi al soffitto della prima galleria: volano via quando l'eroe si avvicina, una volta sola
func _bats() -> void:
	var bt := Bats.make(tubes["A"], 34.0, 220)      # sciame di centinaia (MultiMesh, un solo draw call)
	add_child(bt)
	var bt2 := Bats.make(tubes["A"], 150.0, 160)
	add_child(bt2)

func _probes() -> void:
	for def in [["A", 8.0], ["A", 36.0], ["A", 100.0], ["A", 165.0], ["B", 20.0], ["B", 65.0], ["B", 125.0]]:
		var t: Tube = tubes[def[0]]
		var xf := t.frame_at(def[1])
		var p := ReflectionProbe.new()
		p.size = Vector3(10, 6, 26)
		p.interior = true
		p.box_projection = true
		p.intensity = 0.7
		p.update_mode = ReflectionProbe.UPDATE_ONCE
		p.transform = Transform3D(xf.basis, xf * Vector3(0, 1.5, 0))
		add_child(p)

# ------------------------------------------------------------------ lampade
func _add_lamp(t: Tube, s: float, side: float, lit := true, strong := 1.0) -> void:
	var w := t.wr(s) if side > 0.0 else t.wl(s)
	var px := minf(w * 0.8 - 0.18, 1.5)
	var node := place(t, s, side * px, -90.0 * side, Modern.led_lamp(lit), 1.0, 1.9)
	node.add_to_group("wall_mount")      # La piastra della lampada va a contatto con la parete vera (vedi _snap_wall_mounts)
	node.set_meta("mount_h", 0.0)
	var xf := t.frame_at(s)
	if not lit:
		return
	var l := OmniLight3D.new()
	l.light_color = Color(0.86, 0.92, 1.0)
	l.light_energy = 2.6 * strong
	l.omni_range = 11.0
	l.omni_attenuation = 1.5
	l.distance_fade_enabled = true
	l.distance_fade_begin = 26.0
	l.distance_fade_length = 10.0
	l.position = xf * Vector3(side * (px - 0.45), 1.85, 0)
	add_child(l)
	lamps.append([l, l.light_energy, rng.randf() * 100.0])
	node.set_meta("mount_parts", [l])
	var cone := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.bottom_radius = 1.2
	cm.top_radius = 0.3
	cm.height = 1.7
	cm.radial_segments = 16
	cm.rings = 1
	cm.cap_top = false
	cm.cap_bottom = false
	cone.mesh = cm
	cone.material_override = Mats.cone_shader()
	cone.transform = Transform3D(xf.basis, xf * Vector3(side * (px - 0.42), 1.85 - 0.85, 0))
	cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(cone)
	(node.get_meta("mount_parts") as Array).append(cone)

## Cartelli a parete e lampade a staffa vanno a contatto con la parete reale della galleria (raggio verso il retro, entro 4,5 m): se non c'e' parete non restano sospesi, si tolgono
var snap_report := ""
func _snap_wall_mounts() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	var ds := get_world_3d().direct_space_state
	var moved := 0
	var removed := 0
	var sign_moved := 0
	var sign_hidden := 0
	var big := 0.0
	for n in get_tree().get_nodes_in_group("wall_mount"):
		var nd := n as Node3D
		if nd == null or not is_instance_valid(nd) or not is_ancestor_of(nd):
			continue
		var h: float = float(nd.get_meta("mount_h", 0.0))
		var back := -nd.global_transform.basis.z.normalized()
		var origin := nd.global_position + Vector3(0, h, 0)
		var q := PhysicsRayQueryParameters3D.create(origin - back * 0.4, origin + back * 1.6)
		var hit := ds.intersect_ray(q)
		if hit.is_empty():
			removed += 1      # nessuna parete entro 1,6 m: la lampada/cartello sospeso si nasconde (con luce e cono) invece di restare in aria
			print("WALLSNAP senza parete ", nd.name, " ", nd.global_position)
			nd.visible = false
			for part in nd.get_meta("mount_parts", []):
				if is_instance_valid(part):
					(part as Node3D).visible = false
			continue
		var tgt: Vector3 = (hit["position"] as Vector3) + (hit["normal"] as Vector3) * 0.02
		var delta := tgt - origin
		delta.y = 0.0
		if absf(delta.dot(back)) > 0.03 or true:
			nd.global_position += delta
			big = maxf(big, delta.length())
			moved += 1
			for part in nd.get_meta("mount_parts", []):
				if is_instance_valid(part):
					(part as Node3D).global_position += delta
			for ch in nd.get_children():      # I cartelli del gruppo stanno a +-0,8 m dal centro: su pareti curve o oblique ognuno va appoggiato da solo (altrimenti resta sospeso)
				if not String(ch.name).begins_with("sign_") or not (ch is Node3D):
					continue
				var cn := ch as Node3D
				var cback := -cn.global_transform.basis.z.normalized()
				var cq := PhysicsRayQueryParameters3D.create(cn.global_position - cback * 0.4, cn.global_position + cback * 1.6)
				var cht := ds.intersect_ray(cq)
				if cht.is_empty():
					cn.visible = false
					sign_hidden += 1
				else:
					# Su pareti curve il cartello si orienta sulla normale della parete ma resta SEMPRE dritto (asse verticale), niente inclinazioni
					var hn: Vector3 = cht["normal"]
					hn.y = 0.0
					if hn.length() < 0.2:
						hn = -cback
					hn = hn.normalized()
					var yb := Basis(Vector3.UP, atan2(hn.x, hn.z)).scaled(cn.global_transform.basis.get_scale())
					cn.global_transform = Transform3D(yb, (cht["position"] as Vector3) + hn * 0.02)
					if _fit_sign(cn, ds):
						sign_moved += 1
					else:
						cn.visible = false      # nessun punto vicino dove stia a filo senza affondare
						sign_hidden += 1
	snap_report = "appoggiati %d, nascosti %d (nessuna parete entro 1,6 m), spostamento max %.2f m; cartelli del gruppo: appoggiati %d, nascosti %d" % [moved, removed, big, sign_moved, sign_hidden]
	print("WALLSNAP ", snap_report)

## La parete della galleria e' curva; il raggio al centro non basta, un angolo restava dentro la roccia. Raggi su una griglia 5x5 del retro del cartello:
## lo si inclina sull'asse orizzontale come la volta (mai di lato: resta dritto) e lo si porta fuori quanto serve perche' nessun punto affondi.
func sign_sunk_depth(cn: Node3D, ds: PhysicsDirectSpaceState3D) -> Array:
	var out: Array = []
	var mi := cn.get_node_or_null("Modello") as MeshInstance3D
	if mi == null or mi.mesh == null:
		return out
	var bb: AABB = mi.transform * mi.mesh.get_aabb()
	var fwd := cn.global_transform.basis.z.normalized()
	for iy in 5:
		for ix in 5:
			var lp := Vector3(lerpf(bb.position.x, bb.end.x, ix * 0.25), lerpf(bb.position.y, bb.end.y, iy * 0.25), bb.position.z)
			var p := cn.global_transform * lp
			var hit := ds.intersect_ray(PhysicsRayQueryParameters3D.create(p + fwd * 0.5, p - fwd * 1.0))
			if not hit.is_empty() and String((hit["collider"] as Node).name).begins_with("Collisione"):      # solo la roccia: non eroe, cane, casse
				out.append([lp.y, ((hit["position"] as Vector3) - p).dot(fwd)])      # positivo = la roccia e' davanti al retro
	return out

## dopo l'adattamento il centro deve restare entro 0,25 m dalla parete (su uno spigolo o una sporgenza il cartello veniva spinto in aria):
## se no si prova poco piu' in la' lungo la parete; false = nessun posto buono
func _fit_sign(cn: Node3D, ds: PhysicsDirectSpaceState3D) -> bool:
	var base := cn.global_transform
	for off in [0.0, -0.35, 0.35, -0.7, 0.7, -1.1, 1.1]:
		var side := base.basis.x.normalized()
		var fwd := base.basis.z.normalized()
		var from: Vector3 = base.origin + side * float(off)
		var h := ds.intersect_ray(PhysicsRayQueryParameters3D.create(from + fwd * 0.4, from - fwd * 1.0))
		if h.is_empty():
			continue
		cn.global_transform = Transform3D(base.basis, (h["position"] as Vector3) + fwd * 0.02)
		_fit_sign_corners(cn, ds)
		var back := -cn.global_transform.basis.z.normalized()
		if ds.intersect_ray(PhysicsRayQueryParameters3D.create(cn.global_position, cn.global_position + back * 0.25)).is_empty():
			continue
		var clear := true      # un angolo dietro una centina della galleria resta coperto: si cambia posto
		for q in sign_sunk_depth(cn, ds):
			if q[1] > 0.0:
				clear = false
				break
		if clear:
			return true
	return false

func _fit_sign_corners(cn: Node3D, ds: PhysicsDirectSpaceState3D) -> void:
	var smp := sign_sunk_depth(cn, ds)
	if smp.size() < 6:
		return
	var my := 0.0
	var md := 0.0
	for s in smp:
		my += s[0]
		md += s[1]
	my /= smp.size()
	md /= smp.size()
	var num := 0.0
	var den := 0.0
	for s in smp:
		num += (s[0] - my) * (s[1] - md)
		den += (s[0] - my) * (s[0] - my)
	var pitch := clampf(atan(num / maxf(den, 0.0001)), -0.3, 0.3)      # profondita' che cresce verso l'alto = volta che rientra: la testa del cartello viene avanti
	var sc := cn.global_transform.basis.get_scale()
	var rb := cn.global_transform.basis.orthonormalized()
	var nb := rb * Basis(Vector3.RIGHT, pitch)
	cn.global_transform = Transform3D(nb * Basis.from_scale(sc), cn.global_position)
	var push := -1.0
	for s in sign_sunk_depth(cn, ds):
		push = maxf(push, s[1])
	if push > -0.015:
		cn.global_position += cn.global_transform.basis.z.normalized() * (push + 0.015)

func _lamps() -> void:
	var la := [[7.0, -1, true], [21.0, 1, true], [33.0, -1, true], [41.0, 1, true], [56.0, -1, true], [70.0, 1, false], [82.0, -1, true], [98.0, 1, true], [113.0, -1, true], [118.0, 1, true],
		[133.0, 1, true], [147.0, -1, false], [162.0, 1, true], [176.0, -1, true], [190.0, 1, true], [203.0, -1, true]]
	for d in la:
		_add_lamp(A, d[0], d[1], d[2])
	var lb := [[3.0, 1, true], [20.0, -1, true], [38.0, 1, false], [55.0, -1, true], [64.0, 1, true], [82.0, -1, false], [96.0, 1, true]]
	for d in lb:
		_add_lamp(B, d[0], d[1], d[2], 0.9)

# ------------------------------------------------------------------ arredi
func _decor() -> void:
	# ingresso e slargo
	solid_prop(A, 11.0, 1.15, 20.0, "Crate_Metal", 1.2, Vector3(0.9, 0.7, 0.9))
	solid_prop(A, 12.6, 1.3, 0.0, "Barrel", 1.3, Vector3(0.7, 0.9, 0.7), true)
	solid_prop(A, 13.4, 1.05, 40.0, "Barrel", 1.3, Vector3(0.7, 0.9, 0.7), true)
	solid_prop(A, 31.0, 2.6, 15.0, "Crate_Wooden", 1.2, Vector3(0.9, 0.9, 0.9), true)
	solid_prop(A, 31.0, 2.6, 0.0, "Crate_Wooden", 1.2, Vector3(0.9, 0.9, 0.9), true, 0.9)
	solid_prop(A, 44.0, -2.4, 0.0, "Crate_Wooden", 1.2, Vector3(0.9, 0.9, 0.9), true)
	solid_prop(A, 24.0, -1.1, 30.0, "Bucket_Metal", 1.3, Vector3.ZERO)
	place(A, 28.0, 1.0, 0.0, model("Rope_1"), 1.5)
	place(A, 29.0, -1.2, 25.0, model("Chain_Coil"), 1.5)
	place(A, 48.0, -0.7, 70.0, model("Pickaxe_Bronze"), 1.6, 0.04)
	# ufficio (nicchia sinistra)
	solid_prop(A, 38.0, -4.0, 90.0, "Table_Large", 1.0, Vector3(1.6, 0.85, 0.9))
	solid_prop(A, 36.2, -3.9, 40.0, "Stool", 1.0, Vector3.ZERO)
	solid_prop(A, 41.0, -4.6, 90.0, "Shelf_Simple", 1.0, Vector3(1.2, 1.8, 0.4))
	# scale
	place(A, 70.0, 0.7, 0.0, model("Torch_Metal"), 1.5)
	solid_prop(A, 74.0, -1.1, 10.0, "Barrel", 1.3, Vector3(0.7, 0.9, 0.7), true)
	# pianerottolo e nicchia zaino
	solid_prop(A, 118.0, 3.6, 0.0, "Crate_Wooden", 1.2, Vector3(0.9, 0.9, 0.9), true)
	solid_prop(A, 116.0, 4.3, 120.0, "Bag", 1.4, Vector3.ZERO)
	# tratto lungo
	solid_prop(A, 140.0, -1.1, 0.0, "Crate_Metal", 1.2, Vector3(0.9, 0.7, 0.9))
	solid_prop(A, 142.0, 1.2, 0.0, "Chest_Wood", 1.3, Vector3.ZERO)
	# sala del generatore
	solid_prop(A, 164.0, -2.8, 90.0, "Workbench", 1.1, Vector3(1.8, 0.95, 0.8))
	solid_prop(A, 178.0, -2.3, 0.0, "Barrel", 1.3, Vector3(0.7, 0.9, 0.7), true)
	solid_prop(A, 179.0, -2.9, 30.0, "Barrel", 1.3, Vector3(0.7, 0.9, 0.7), true)
	solid_prop(A, 160.0, 2.4, 0.0, "Crate_Metal", 1.2, Vector3(0.9, 0.7, 0.9))
	# galleria B
	solid_prop(B, 12.0, -1.1, 10.0, "Crate_Wooden", 1.2, Vector3(0.9, 0.9, 0.9), true)
	solid_prop(B, 14.0, 1.0, 0.0, "Bucket_Wooden_1", 1.3, Vector3.ZERO)
	solid_prop(B, 37.0, 3.4, 90.0, "Crate_Wooden", 1.2, Vector3(0.9, 0.9, 0.9), true)
	solid_prop(B, 38.5, 3.6, 70.0, "Crate_Metal", 1.2, Vector3(0.9, 0.7, 0.9))
	# accampamento B 58-72
	solid_prop(B, 62.0, -2.6, 90.0, "Table_Large", 1.0, Vector3(1.6, 0.85, 0.9))
	solid_prop(B, 60.5, -2.4, 40.0, "Stool", 1.0, Vector3.ZERO)
	solid_prop(B, 66.0, 2.5, 20.0, "Bag", 1.4, Vector3.ZERO)
	solid_prop(B, 68.0, -2.7, 100.0, "Bag", 1.4, Vector3.ZERO)
	solid_prop(B, 70.0, 2.4, 0.0, "Pouch_Large", 1.5, Vector3.ZERO)
	solid_prop(B, 90.0, 1.1, 0.0, "Barrel", 1.3, Vector3(0.7, 0.9, 0.7), true)
	# camera finale: carri del convoglio (segnaposto per la tappa B)
	await _carts()

## attrezzature di cantiere lungo le gallerie A e B: un oggetto ogni ~6 m, alternando i lati, con zone piu' piene negli slarghi
## fondo del tratto B: detriti ai piedi della parete di roccia e un cartello di fine lavori
func _end_wall_debris() -> void:
	var xf := B.frame_at(B.s1 - 0.8)
	var mb := MB.new(77)
	var r := RandomNumberGenerator.new()
	r.seed = 5
	for i in 12:
		var x := r.randf_range(-1.8, 1.8)
		var p := B.floor_point(B.s1 - 0.9 - r.randf() * 1.2, x)
		mb.blob(Transform3D(Basis(Vector3.UP, r.randf() * TAU), p), Vector3(0.2 + r.randf() * 0.35, 0.14 + r.randf() * 0.2, 0.25 + r.randf() * 0.3), 8, 5, 0.3)
	var mi := MB.instance(mb.commit(Mats.rock_wall()), "DetritiFondo")
	add_child(mi)
	var sn: Node3D
	if GSigns.old_mode():
		var sg := PB.new()
		sg.rbox(Vector3(0, 1.5, 0), Vector3(0.8, 0.5, 0.04), 0.01, "yellow")
		sg.rbox(Vector3(0, 1.5, 0.025), Vector3(0.74, 0.44, 0.01), 0.005, "dark")
		sn = sg.build("CartelloFine")
		Gear.text_decal(sn, "WORK AREA CLOSED", Vector3(0, 1.5, 0.03), 0.0, 0.11, Color(0.95, 0.8, 0.1), 0.1)
	else:
		sn = GSigns.make("sign_work_closed")      # Cartello Blender su palo (stesso testo, geometria vera, atlas condiviso)
		sn.name = "CartelloFine"
	sn.transform = Transform3D(xf.basis, B.floor_point(B.s1 - 0.55, 0.0))
	add_child(sn)

## Cartelli di indicazione e di storia nella galleria (modelli Blender, appoggiati alla parete dallo snap di livello). [galleria, s, lato, tipo, quota]
## Frecce: il cartello freccia-a-destra indica AVANTI (+s) solo sulla parete SINISTRA (lato -1); sulla destra indicherebbe indietro. Stazione, ventilazione e dormitori stanno tutti oltre il pozzo e la sala del convoglio (galleria B, binari, Zogred-2): freccia sempre avanti.
const NAV_SIGNS := [
	["A", 22.0, 1.0, "sign_gallery_a", 1.7], ["A", 49.0, -1.0, "sign_shaft_9", 1.5], ["A", 75.0, 1.0, "sign_notice", 1.5],
	["A", 110.0, -1.0, "sign_dir_station", 1.55], ["A", 150.0, -1.0, "sign_dir_vent", 1.55], ["A", 185.0, -1.0, "sign_dir_dorm", 1.55],
	["B", 20.0, -1.0, "sign_level_1", 1.5], ["B", 50.0, 1.0, "sign_reactor", 1.6], ["B", 80.0, -1.0, "sign_dir_station", 1.55],
]
func _nav_signs() -> void:
	if GSigns.old_mode():
		return
	for e in NAV_SIGNS:
		var t: Tube = tubes[e[0]]
		var s: float = e[1]
		var side: float = e[2]
		var sn := Node3D.new()
		sn.name = "Cartelli_" + String(e[3])
		sn.add_to_group("wall_mount")
		sn.set_meta("mount_h", float(e[4]))
		var g := GSigns.make(e[3])
		g.name = "sign_" + String(e[3]).substr(5)
		g.position = Vector3(0, float(e[4]), 0.02)
		sn.add_child(g)
		var w := t.wr(s) if side > 0.0 else t.wl(s)
		var wx := (minf(w, 3.2) - 0.12) * side
		var wxf := t.frame_at(s)
		sn.transform = Transform3D(wxf.basis.rotated(wxf.basis.y, deg_to_rad(-90.0 * side)), t.floor_point(s, wx, 0.0))
		add_child(sn)
	# cartello di legno all'imbocco della galleria A (asse dipinto su due pali)
	var wd := GSigns.make("sign_wood_zogred")
	var ta: Tube = tubes["A"]
	var wxf2 := ta.frame_at(12.0)
	wd.transform = Transform3D(wxf2.basis.rotated(wxf2.basis.y, deg_to_rad(12.0)), ta.floor_point(12.0, 1.7))
	add_child(wd)

func _gear() -> void:
	var gr := RandomNumberGenerator.new()
	gr.seed = 2026
	var used := []
	for e in solids:
		var b: Node3D = e[1]
		if is_instance_valid(b):
			used.append(b.global_position)
	var idx := 0
	for def in [["A", 14.0, 193.0], ["B", 8.0, 97.0]]:
		var t: Tube = tubes[def[0]]
		var s: float = def[1]
		var side := 1.0
		while s < def[2]:
			s += gr.randf_range(4.5, 8.0)
			side = -side if gr.randf() < 0.8 else side
			var w := t.wr(s) if side > 0.0 else t.wl(s)
			var items := 1 + (1 if w > 3.0 else 0) + (1 if w > 3.8 else 0)     # piu' oggetti negli slarghi
			for k in items:
				var ss := s + k * 1.6
				var xo := side * (minf(w, 3.2) - 0.55 - k * 0.0)
				var wp := t.floor_point(ss, xo)
				var ok := true
				for u in used:
					if (u as Vector3).distance_to(wp) < 2.0:
						ok = false
						break
				if not ok:
					continue
				var obj: StaticBody3D = Gear.by_index(gr.randi())
				var xf := t.frame_at(ss)
				obj.transform = Transform3D(xf.basis.rotated(xf.basis.y, deg_to_rad(-90.0 * side + gr.randf_range(-14, 14))), wp)
				add_child(obj)
				Gear.cull(obj)
				solids.append(["attrezzatura", obj])
				used.append(wp)
				idx += 1
			# cartelli di sicurezza e tubazioni al piede della parete, senza ostacolare il passaggio
			if gr.randf() < 0.35:
				var sn := Gear.wall_signs()
				var wx := (minf(w, 3.2) - 0.12) * side
				var wxf := t.frame_at(s)
				sn.transform = Transform3D(wxf.basis.rotated(wxf.basis.y, deg_to_rad(-90.0 * side)), t.floor_point(s, wx * (0.9 if absf(wx) > 2.0 else 1.0) * 0.0 + wx, 0.0) + Vector3(0, 0, 0))
				add_child(sn)
				Gear.cull(sn)
		# tubazioni (modello Blender) e cavi lungo il piede delle pareti
		var cm := MB.new(98)
		var pipe_ps: PackedScene = load("res://assets/models/props/pipe.glb") if ResourceLoader.exists("res://assets/models/props/pipe.glb") else null
		var ss2: float = def[1]
		while ss2 < def[2]:
			for sd in [-1.0, 1.0]:
				var wl := t.wr(ss2) if sd > 0.0 else t.wl(ss2)
				var xx: float = sd * (minf(wl, 3.2) - 0.2)
				var xf2 := t.frame_at(ss2)
				if pipe_ps != null:
					var pn: Node3D = pipe_ps.instantiate()
					pn.transform = Transform3D(xf2.basis.rotated(xf2.basis.y, deg_to_rad(-90.0 * sd)), t.floor_point(ss2, xx - sd * 0.12, 0.0))
					add_child(pn)
					Gear.cull(pn, 60.0)
				else:
					var pp := t.floor_point(ss2, xx, 0.28)
					var pm := MB.new(99)
					pm.box(Transform3D(xf2.basis, pp), Vector3(0.14, 0.14, 3.1))
					add_child(MB.instance(pm.commit(Mats.plain(Color(0.35, 0.38, 0.4), 0.45, 0.5)), "Tubazioni" + def[0]))
				var pc := t.floor_point(ss2, xx - sd * 0.18, 0.12)
				cm.box(Transform3D(xf2.basis, pc), Vector3(0.05, 0.05, 3.1))
			ss2 += 3.0
		var ci := MB.instance(cm.commit(Mats.plain(Color(0.04, 0.04, 0.04), 0.8)), "Cavi" + def[0])
		ci.visibility_range_end = 60.0
		add_child(ci)
	print("DAXGEAR oggetti ", idx)
	_nav_signs()
	Gear.cull_small(self, 40.0)

func _carts() -> void:
	convoy = Convoy.new()
	convoy.name = "Convoglio"
	add_child(convoy)
	await convoy.build(self, B)
	ExtraSupplies.place(self, convoy)      # Batterie della torcia in piu' nelle zone principali
	preload("res://scripts/world/extra_health.gd").place(self, convoy)      # Cassette di salute in piu' nella base e nel tunnel
	preload("res://scripts/world/magnum_ammo.gd").place(self, convoy)      # Cartucce .44 sparse
	preload("res://scripts/world/fifty_wagon.gd").scatter(convoy)      # Scatole di .50 in giro
	preload("res://scripts/level/tunnel_horde.gd").build(convoy)      # Orda nel tunnel, munizioni, treno che travolge
	preload("res://scripts/level/ambushes.gd").build(convoy)      # Griglie e tombini che saltano, poi i ragni
	preload("res://scripts/level/bathroom_detail.gd").place(convoy)      # Dettagli del bagno della base
	end_point = B.floor_point(160.0, 0.0)

# ------------------------------------------------------------------ utility
func _spawn_pickup(kind: String, t: Tube, s: float, x: float, amount := 8, dy := 0.45) -> void:
	var p := Pickup.make(kind, amount)
	var xf := t.frame_at(s)
	p.position = t.floor_point(s, x, dy)
	p.rotation = xf.basis.get_euler()
	add_child(p)

func _pickups() -> void:
	_spawn_pickup("ammo", A, 14.0, 1.1, 8)
	_spawn_pickup("battery", A, 24.0, -1.0)
	_spawn_pickup("ammo", A, 30.0, 0.5, 8)
	_spawn_pickup("card", A, 36.2, -2.3, 1, 1.05)
	_card_beacon(get_child(get_child_count() - 1) as Pickup)      # Faro sulla tessera del generatore
	_spawn_pickup("health", A, 58.0, -0.9, 35)
	_spawn_pickup("filter", A, 67.0, 0.9)
	_spawn_pickup("ammo", A, 76.0, 1.0, 8)
	_spawn_pickup("health", A, 117.0, 4.0, 35)
	_spawn_pickup("ammo", A, 126.0, -0.8, 8)
	_spawn_pickup("battery", A, 148.0, 1.0)
	_spawn_pickup("ammo", A, 172.0, -0.5, 8)
	_spawn_pickup("health", A, 195.0, 0.8, 35)
	_spawn_pickup("ammo", B, 16.0, 0.9, 8)
	_spawn_pickup("health", B, 22.0, -1.0, 35)
	_spawn_pickup("battery", B, 26.0, 0.6)
	_spawn_pickup("filter", B, 39.0, 3.2)
	_spawn_pickup("ammo", B, 66.0, 0.4, 8)
	_spawn_pickup("health", B, 69.0, -2.5, 35)
	_spawn_pickup("ammo", B, 88.0, -0.8, 8)
	_spawn_pickup("filter", B, 98.0, 0.9)
	_spawn_pickup("battery", B, 104.0, -1.0)
	_spawn_pickup("ammo", B, 112.0, 5.0, 8)
	_spawn_pickup("health", B, 144.0, -5.0, 35)
	_spawn_pickup("ammo", B, 141.0, 5.0, 8)

# ------------------------------------------------------------------ indizi
func _clue_object(t: Tube, s: float, x: float, id: String, kind: String, yaw_deg := 0.0, dy := 0.0) -> void:
	var holder := Node3D.new()
	var pos := t.floor_point(s, x, dy)
	match kind:
		"sign":
			var sbody := StaticBody3D.new()
			sbody.name = "Cartello_" + id
			_box_body(sbody, Vector3(0.9, 1.4, 0.2), Vector3(0, 0.7, 0.05))
			holder.add_child(sbody)
			solids.append(["cartello", sbody])
			holder.add_child(Modern.safety_sign("red" if id == "clue_04" else "yellow"))
		_:
			holder.add_child(Modern.clue_model(kind, 1.8 if kind != "floppy" and kind != "badge" else 2.6))
	holder.position = pos
	var xf2 := t.frame_at(s)
	holder.basis = xf2.basis.rotated(xf2.basis.y, deg_to_rad(yaw_deg))
	add_child(holder)
	# alone che segnala l'indizio
	var g := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.8, 0.8)
	g.mesh = q
	g.material_override = Mats.glow(Color(1.0, 0.85, 0.5, 0.6))
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.position = Vector3(0, 0.45 if kind != "sign" else 1.15, 0.05)
	holder.add_child(g)
	var it := Interactable.new()
	it.prompt = "LBL_CLUE"
	it.reach = 2.0
	it.position = Vector3(0, 0.4 if kind != "sign" else 1.0, 0)
	it.callback = func():
		var is_new := GameState.add_clue(id)
		if is_new:
			Sfx.play("note")
			GameState.say("EV_CLUE_NOTE")
		GameState.read_requested.emit(id)
	holder.add_child(it)

func _clues() -> void:
	_clue_object(A, 6.0, -1.15, "clue_01", "sign", 20.0)
	_clue_object(A, 38.0, -4.0, "clue_02", "tablet", 20.0, 0.84)
	_clue_object(A, 165.0, -2.8, "clue_03", "laptop", 60.0, 0.95)
	_clue_object(A, 204.0, -1.1, "clue_04", "sign", 10.0)
	_clue_object(A, 116.5, 4.4, "clue_05", "phone", 0.0, 0.05)
	_clue_object(A, 66.0, -1.2, "clue_10", "sign", -15.0)
	_clue_object(B, 8.0, -1.2, "clue_06", "notebook", 20.0, 0.0)
	_clue_object(B, 37.0, 3.4, "clue_07", "rugged", 0.0, 1.1)
	_clue_object(B, 62.0, -2.6, "clue_08", "recorder", 80.0, 0.84)
	_clue_object(B, 86.0, 1.2, "clue_09", "radio", 10.0, 0.0)
	_clue_object(B, 100.0, -1.3, "clue_11", "usb", 30.0, 0.0)
	_clue_object(B, 112.0, -4.5, "clue_12", "badge", 0.0, 0.0)

# ------------------------------------------------------------------ generatore
## La chiave del generatore segnalata nel gioco
const GEN_CARD_WHERE := "Moschito: the hoist generator needs a service card. The night shift left it back up the gallery, near the start, under a flashing amber light."
const GEN_CARD_SEEN := "Moschito: that flashing amber light is the generator service card. Take it: the hoist will not start without it."
var card_pos := Vector3.INF
var gen_pos := Vector3.INF

## lampada ambra lampeggiante sulla tessera: la si vede da lontano anche al buio
func _card_beacon(p: Pickup) -> void:
	p.name = "TesseraGeneratore"
	var l := OmniLight3D.new()
	l.name = "Faro"
	l.light_color = Color(1.0, 0.68, 0.15)
	l.light_energy = 2.5
	l.omni_range = 5.0
	l.shadow_enabled = false
	l.position = Vector3(0, 0.45, 0)
	p.add_child(l)
	var tw := l.create_tween().set_loops()
	tw.tween_property(l, "light_energy", 0.3, 0.55)
	tw.tween_property(l, "light_energy", 2.5, 0.55)
	card_pos = p.position

## Moschito avvisa una volta vicino alla tessera, e una volta arrivando al generatore senza
func _gen_card_hints() -> void:
	if GameState.has_card or GameState.generator_on or player == null:
		return
	var pp := player.global_position
	if not GameState.flags.has("gencard_seen") and pp.distance_to(card_pos) < 13.0:
		GameState.flags["gencard_seen"] = true
		GameState.say(GEN_CARD_SEEN)
		Objectives.lead("gencard")
	elif not GameState.flags.has("gencard_miss") and pp.distance_to(gen_pos) < 14.0:
		GameState.flags["gencard_miss"] = true
		GameState.say(GEN_CARD_WHERE)
		Objectives.lead("gencard")

func _generator() -> void:
	var s := 170.0
	var x := 5.0
	var body := StaticBody3D.new()
	var mb := MB.new(90)
	mb.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.55, 0)), Vector3(1.7, 0.9, 0.8))
	mb.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.05, 0)), Vector3(1.9, 0.12, 1.0))
	mb.cylinder(Transform3D(Basis(Vector3(0, 0, 1), PI / 2), Vector3(0.0, 1.25, 0)), 0.32, 1.5, 14)
	mb.cylinder(Transform3D(Basis.IDENTITY, Vector3(0.7, 1.55, 0.2)), 0.07, 0.9, 8)
	mb.box(Transform3D(Basis.IDENTITY, Vector3(-0.55, 0.9, 0.42)), Vector3(0.6, 0.45, 0.05))
	body.add_child(MB.instance(mb.commit(Mats.rust()), "Generatore"))
	var ind := MeshInstance3D.new()
	var im := BoxMesh.new()
	im.size = Vector3(0.12, 0.12, 0.03)
	ind.mesh = im
	ind.position = Vector3(-0.55, 0.95, 0.45)
	ind.material_override = Mats.emissive(Color(0.9, 0.1, 0.05), 2.0)
	body.add_child(ind)
	_box_body(body, Vector3(1.9, 1.5, 1.0), Vector3(0, 0.75, 0))
	body.name = "Generatore"
	solids.append(["generatore", body])
	place(A, s, x, 0.0, body)
	gen_pos = body.position
	var it := Interactable.new()
	it.prompt = "LBL_GENERATOR"
	it.reach = 2.4
	it.position = Vector3(0, 0.9, 0.7)
	it.callback = func(): _generator_use(ind)
	body.add_child(it)
	generator_light = OmniLight3D.new()
	generator_light.light_color = Color(0.5, 1.0, 0.6)
	generator_light.light_energy = 0.0
	generator_light.omni_range = 6.0
	generator_light.position = Vector3(0, 1.0, 0.8)
	body.add_child(generator_light)
	generator_audio = AudioStreamPlayer3D.new()
	generator_audio.bus = "Ambient"
	generator_audio.stream = Sfx.streams["hum"]
	generator_audio.unit_size = 6.0
	generator_audio.volume_db = -8.0
	body.add_child(generator_audio)

func _generator_use(indicator: MeshInstance3D) -> void:
	if GameState.generator_on:
		return
	if not GameState.has_card:
		GameState.say("MSG_GEN_NEED")
		GameState.say(GEN_CARD_WHERE)
		Objectives.lead("gencard")
		Sfx.play("click")
		return
	GameState.key_used("generator")
	GameState.generator_on = true
	GameState.say("MSG_GEN_ON")
	GameState.score += 100
	Sfx.play("lever")
	indicator.material_override = Mats.emissive(Color(0.2, 1.0, 0.3), 2.5)
	generator_light.light_energy = 1.2
	generator_audio.play()
	elevator.power_on()

func _shaft_setup() -> void:
	elevator = Elevator.new()
	add_child(elevator)
	elevator.setup(shaft)
	solids.append(["guida ascensore", elevator.guides_body])

func _finale() -> void:
	pass

# ------------------------------------------------------------------ aggiornamento
func _process(delta: float) -> void:
	var _t0 := Time.get_ticks_usec()
	_process_impl(delta)
	GameState.prof_add("level1", Time.get_ticks_usec() - _t0)

func _process_impl(delta: float) -> void:
	t_acc += delta
	for l in lamps:
		var f := 1.0 + 0.12 * noise.get_noise_1d(t_acc * 6.0 + l[2]) + 0.05 * noise.get_noise_1d(t_acc * 15.0 + l[2])
		l[0].light_energy = l[1] * f
	shadow_timer += delta
	if player != null:
		var tgt := 0.04 if player.global_position.y < -3.0 else 0.0
		if convoy != null:
			tgt = maxf(tgt, convoy.tox_at(player.global_position))
		GameState.air_tox = move_toward(GameState.air_tox, tgt, delta * 0.25)
		_gen_card_hints()
	if shadow_timer > 0.4 and player != null:
		shadow_timer = 0.0
		_update_shadows()
		_check_end()
		GameState.depth_m = maxf(0.0, -player.global_position.y)

## le ombre delle lampade sono gestite per livello di qualita' da scripts/render/light_director.gd
func _update_shadows() -> void:
	pass

func _check_end() -> void:
	if end_reached:
		return
	if player.global_position.distance_to(end_point) < 3.5:
		end_reached = true
		GameState.say("MSG_STAGE_B_END")
		GameState.score += 200


# ------------------------------------------------------------------ gallerie nuovo stile: blocchi di roccia a strati, erba secca, attrezzi appoggiati, luci calde e fredde
var _grass_tex: ImageTexture
func _glb_mesh(path: String) -> Array:
	var root: Node = load(path).instantiate()
	var found: Array = []
	var stack: Array = [root]
	while stack.size() > 0:
		var n: Node = stack.pop_back()
		if n is MeshInstance3D and found.is_empty():
			found = [(n as MeshInstance3D).mesh, (n as MeshInstance3D).transform]
		for c in n.get_children():
			stack.append(c)
	root.queue_free()
	return found

func _grass_material() -> StandardMaterial3D:
	if _grass_tex == null:
		var n := 64
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		var r := RandomNumberGenerator.new()
		r.seed = 5
		for b in 16:
			var x0 := r.randf_range(8, n - 8)
			var lean := r.randf_range(-0.35, 0.35)
			var hgt := r.randf_range(34, 62)
			var col := Color(0.62, 0.52, 0.26).lerp(Color(0.45, 0.36, 0.16), r.randf())
			for y in range(int(hgt)):
				var t := float(y) / hgt
				var x := int(x0 + lean * y * 0.5)
				var wd := 2 if t < 0.55 else 1
				for dx in range(-wd + 1, wd):
					if x + dx >= 0 and x + dx < n:
						img.set_pixel(x + dx, n - 1 - y, col)
		img.generate_mipmaps()
		_grass_tex = ImageTexture.create_from_image(img)
	var m := StandardMaterial3D.new()
	m.albedo_texture = _grass_tex
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.5
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 1.0
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return m

func _debris_mesh(seed_: int) -> ArrayMesh:
	var mb := MB.new(seed_)
	var r := RandomNumberGenerator.new()
	r.seed = seed_
	for i in 72:
		var ang := r.randf() * TAU
		var rad := sqrt(r.randf()) * 1.1
		var hgt := maxf(0.0, 0.85 - rad * 0.75) * r.randf_range(0.5, 1.15)
		var sz := r.randf_range(0.08, 0.2) if i > 22 else r.randf_range(0.25, 0.48)
		var pos := Vector3(cos(ang) * rad, hgt + sz * 0.35, sin(ang) * rad)
		var shade := r.randf_range(0.55, 1.0)
		mb.blob(Transform3D(Basis.from_euler(Vector3(r.randf() * TAU, r.randf() * TAU, r.randf() * TAU)), pos), Vector3(sz, sz * r.randf_range(0.55, 0.9), sz * r.randf_range(0.7, 1.2)), 7, 5, 0.35, Color(shade, shade * 0.95, shade * 0.9), true)
	for k in 5:     # lastre piatte staccate dalla volta
		var ang2 := r.randf() * TAU
		mb.box(Transform3D(Basis.from_euler(Vector3(r.randf_range(-0.3, 0.3), r.randf() * TAU, r.randf_range(-0.3, 0.3))), Vector3(cos(ang2) * 0.5, 0.18 + r.randf() * 0.25, sin(ang2) * 0.5)), Vector3(r.randf_range(0.3, 0.5), 0.07, r.randf_range(0.25, 0.4)), Color(0.8, 0.75, 0.7))
	for k in 30:    # ghiaia sparsa a terra
		var a3 := r.randf() * TAU
		var rr := r.randf_range(0.7, 1.3)
		mb.blob(Transform3D(Basis.from_euler(Vector3(r.randf() * TAU, r.randf() * TAU, 0)), Vector3(cos(a3) * rr, 0.03, sin(a3) * rr)), Vector3(0.05, 0.03, 0.05), 5, 4, 0.3, Color(0.7, 0.66, 0.6), true)
	var dm := StandardMaterial3D.new()
	dm.albedo_texture = Mats.tex("ph_dark_rock_Color")
	dm.normal_enabled = true
	dm.normal_texture = Mats.tex("ph_dark_rock_NormalGL")
	dm.roughness = 0.95
	dm.albedo_color = Color(1.9, 1.55, 1.2)
	dm.uv1_triplanar = true
	dm.uv1_scale = Vector3(0.7, 0.7, 0.7)
	dm.vertex_color_use_as_albedo = true
	return mb.commit(dm)

func _dress_galleries() -> void:
	var drng := RandomNumberGenerator.new()
	drng.seed = 4242
	# --- blocchi di roccia (10 varianti, un MultiMesh ciascuna) e ciuffi d'erba secca
	var variants: Array = []
	for v in 10:
		await slice("rockblock")
		var gm := _glb_mesh("res://assets/models/props/rockblock_%d.glb" % v)
		variants.append({"mesh": gm, "xf": []})
	var grass_xf: Array = []
	var rbody := StaticBody3D.new()
	rbody.name = "CollisioneBlocchiRoccia"
	add_child(rbody)
	for tn in [A, B]:
		var t: Tube = tn
		var s: float = t.s0 + 4.0
		while s < t.s1 - 4.0:
			await slice("rocks")
			var step := drng.randf_range(2.4, 5.0)
			var xf := t.frame_at(s)
			var steep := absf(t.pitch[int((s - t.s0) / Tube.DS)]) > deg_to_rad(12.0)
			if not steep and t.wl(s) < 3.2 and t.wr(s) < 3.2:
				var side := 1.0 if drng.randf() < 0.5 else -1.0
				var w: float = t.wr(s) if side > 0.0 else t.wl(s)
				if drng.randf() < 0.6:
					var sc := drng.randf_range(0.55, 1.05)
					var px := side * (w * drng.randf_range(0.95, 1.02))
					var fp: Vector3 = t.floor_point(s, px, -0.12)
					var yaw := drng.randf() * TAU
					var vi := drng.randi() % 10
					var bs := Basis(Vector3.UP, yaw).scaled(Vector3.ONE * sc)
					variants[vi]["xf"].append(Transform3D(bs, fp))
					var cs := CollisionShape3D.new()
					var bx := BoxShape3D.new()
					bx.size = Vector3(0.85, 0.85, 0.85) * sc
					cs.shape = bx
					cs.transform = Transform3D(Basis(Vector3.UP, yaw), fp + Vector3(0, 0.4 * sc, 0))
					rbody.add_child(cs)
				for k in drng.randi_range(1, 3):
					var gx := side * w * drng.randf_range(0.7, 0.98)
					var gp: Vector3 = t.floor_point(s + drng.randf_range(-1.2, 1.2), gx, -0.02)
					var gs := drng.randf_range(0.35, 0.65)
					grass_xf.append(Transform3D(Basis(Vector3.UP, drng.randf() * PI).scaled(Vector3(gs, gs, gs)), gp))
			s += step
	for v in 10:
		await slice("rockmm")
		var lst: Array = variants[v]["xf"]
		var gm: Array = variants[v]["mesh"]
		if lst.is_empty() or gm.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = gm[0]
		mm.instance_count = lst.size()
		for i in lst.size():
			mm.set_instance_transform(i, (lst[i] as Transform3D) * (gm[1] as Transform3D))
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "BlocchiRoccia%d" % v
		mmi.multimesh = mm
		mmi.visibility_range_end = 26.0
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
	await slice("grass")
	if grass_xf.size() > 0:
		var q := QuadMesh.new()
		q.size = Vector2(1.0, 1.0)
		q.center_offset = Vector3(0, 0.5, 0)
		q.material = _grass_material()
		var gmm := MultiMesh.new()
		gmm.transform_format = MultiMesh.TRANSFORM_3D
		gmm.mesh = q
		gmm.instance_count = grass_xf.size() * 2
		for i in grass_xf.size():
			var gx: Transform3D = grass_xf[i]
			gmm.set_instance_transform(i * 2, gx)
			gmm.set_instance_transform(i * 2 + 1, Transform3D(gx.basis.rotated(Vector3.UP, PI * 0.5), gx.origin))
		var gi := MultiMeshInstance3D.new()
		gi.name = "ErbaSecca"
		gi.multimesh = gmm
		gi.visibility_range_end = 20.0
		gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(gi)
	# --- attrezzi e props di miniera appoggiati alle pareti (con collisione)
	var items := [
		[A, 19.0, -1.0, "ladder", 1.0, 14.0, Vector3(0.6, 2.4, 0.2)], [A, 34.0, 1.0, "planks", 1.0, 0.0, Vector3(0.3, 0.3, 1.9)],
		[A, 52.0, 1.0, "shovel", 1.0, 10.0, Vector3(0.3, 1.1, 0.1)], [A, 53.0, 1.0, "sledge", 1.0, 8.0, Vector3(0.2, 0.6, 0.1)],
		[A, 57.0, -1.0, "bucket", 1.0, 0.0, Vector3(0.4, 0.35, 0.4)], [A, 125.0, -1.0, "woodcart", 1.0, 0.0, Vector3(0.85, 0.8, 1.35)],
		[A, 128.0, 1.0, "ropecoil", 1.0, 0.0, Vector3(0.4, 0.2, 0.4)], [A, 150.0, -1.0, "ladder", 1.0, 14.0, Vector3(0.6, 2.4, 0.2)],
		[B, 25.0, 1.0, "ladder", 1.0, 14.0, Vector3(0.6, 2.4, 0.2)], [B, 46.0, -1.0, "woodcart", 1.0, 0.0, Vector3(0.85, 0.8, 1.35)],
		[B, 78.0, -1.0, "planks", 1.0, 0.0, Vector3(0.3, 0.3, 1.9)], [B, 100.0, 1.0, "bucket", 1.0, 0.0, Vector3(0.4, 0.35, 0.4)],
		[B, 101.0, 1.0, "sledge", 1.0, 8.0, Vector3(0.2, 0.6, 0.1)]]
	for it in items:
		await slice("items")
		var t: Tube = it[0]
		var s2: float = it[1]
		var side2: float = it[2]
		var ww := t.wr(s2) if side2 > 0.0 else t.wl(s2)
		var node := Node3D.new()
		var pm := load("res://assets/models/props/%s.glb" % it[3]).instantiate() as Node3D
		node.add_child(pm)
		var fx := t.frame_at(s2)
		var base := t.floor_point(s2, side2 * (ww * 0.84), 0.0)
		var yaw_basis := fx.basis.rotated(fx.basis.y, deg_to_rad(90.0 if side2 > 0.0 else -90.0))
		var lean_deg: float = it[5]
		var lean_axis: Vector3 = fx.basis.z
		node.transform = Transform3D(Basis(lean_axis, deg_to_rad(-lean_deg * side2)) * yaw_basis, base)
		add_child(node)
		var body := StaticBody3D.new()
		var cs2 := CollisionShape3D.new()
		var bx2 := BoxShape3D.new()
		var bs: Vector3 = it[6]
		bx2.size = bs
		cs2.shape = bx2
		cs2.position = Vector3(0, bs.y * 0.5, 0)
		body.add_child(cs2)
		node.add_child(body)
	# --- cataste: detriti di roccia, casse impilate, bidoni, tubi accatastati contro le pareti (con collisione)
	var prng := RandomNumberGenerator.new()
	prng.seed = 9001
	for tn2 in [A, B]:
		var tp: Tube = tn2
		var sp: float = tp.s0 + 8.0
		var kind := 0
		while sp < tp.s1 - 8.0:
			await slice("piles")
			sp += prng.randf_range(8.0, 14.0)
			var steep2 := absf(tp.pitch[clampi(int((sp - tp.s0) / Tube.DS), 0, tp.pitch.size() - 1)]) > deg_to_rad(10.0)
			if steep2 or tp.wl(sp) < 2.6 or tp.wr(sp) < 2.6:
				continue
			var sd := 1.0 if prng.randf() < 0.5 else -1.0
			var wv: float = tp.wr(sp) if sd > 0.0 else tp.wl(sp)
			var fxp := tp.frame_at(sp)
			var basep := tp.floor_point(sp, sd * wv * 0.78, 0.0)
			var ybas := fxp.basis.rotated(fxp.basis.y, deg_to_rad(90.0 if sd > 0.0 else -90.0))
			var root := Node3D.new()
			root.transform = Transform3D(ybas.rotated(fxp.basis.y, prng.randf_range(-0.25, 0.25)), basep)
			add_child(root)
			var csz := Vector3(1.2, 0.8, 1.2)
			kind = (kind + 1 + prng.randi() % 2) % 4
			match kind:
				0:      # cumulo di detriti: mucchio di schegge angolari (grandi in basso, minute sopra) con lastre e ghiaia sparsa
					if LaunchArgs.get_user().has("--pilelog"):
						print("DETRITI ", "A" if tp == A else "B", " s=", snappedf(sp, 0.1), " side=", sd)
					var mi := MeshInstance3D.new()
					mi.mesh = _debris_mesh(prng.randi())
					mi.rotation.y = prng.randf() * TAU
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					root.add_child(mi)
					csz = Vector3(2.0, 0.9, 2.0)
				1:      # casse impilate
					var c1 := load("res://assets/models/props/crates.glb").instantiate() as Node3D
					root.add_child(c1)
					var c2 := load("res://assets/models/props/case.glb").instantiate() as Node3D
					c2.position = Vector3(0.1, 0.5, 0.0)
					c2.rotation.y = prng.randf_range(-0.4, 0.4)
					root.add_child(c2)
					csz = Vector3(1.9, 1.0, 1.0)
				2:      # bidoni: tre in piedi e uno sdraiato sopra
					var cols := ["red", "blue", "green", "grey"]
					for d in 3:
						var dm := load("res://assets/models/props/oildrum_%s.glb" % cols[prng.randi() % 4]).instantiate() as Node3D
						dm.position = Vector3(-0.32 + d * 0.33, 0.0, prng.randf_range(-0.08, 0.08))
						dm.rotation.y = prng.randf() * TAU
						root.add_child(dm)
					var dl := load("res://assets/models/props/oildrum_%s.glb" % cols[prng.randi() % 4]).instantiate() as Node3D
					dl.rotation = Vector3(PI / 2, prng.randf() * TAU, 0.0)
					dl.position = Vector3(0.0, 1.15, 0.0)
					root.add_child(dl)
					csz = Vector3(1.2, 1.3, 0.7)
				3:      # tubi accatastati a piramide
					for pz in [[0.0, 0.0], [0.17, 0.0], [0.085, 0.14]]:
						var pp := load("res://assets/models/props/pipe.glb").instantiate() as Node3D
						pp.position = Vector3(0.0, pz[1], pz[0])
						root.add_child(pp)
					var pl := load("res://assets/models/props/planks.glb").instantiate() as Node3D
					pl.position = Vector3(0.0, 0.0, 0.7)
					root.add_child(pl)
					csz = Vector3(3.0, 0.5, 0.9)
			var pbody := StaticBody3D.new()
			var pcs := CollisionShape3D.new()
			var pbx := BoxShape3D.new()
			pbx.size = csz
			pcs.shape = pbx
			pcs.position = Vector3(0, csz.y * 0.5, 0)
			pbody.add_child(pcs)
			root.add_child(pbody)
	# --- luci: calde puntuali accanto agli attrezzi, una fredda azzurra in fondo a ciascuna galleria (luce dall'esterno)
	for wl in [[A, 52.0, 1.0], [A, 125.0, -1.0], [B, 46.0, -1.0], [B, 78.0, -1.0]]:
		var tt: Tube = wl[0]
		var wlight := OmniLight3D.new()
		wlight.light_color = Color(1.0, 0.62, 0.28)
		wlight.light_energy = 1.1
		wlight.omni_range = 6.5
		wlight.distance_fade_enabled = true
		wlight.distance_fade_begin = 18.0
		wlight.distance_fade_length = 8.0
		wlight.position = tt.floor_point(wl[1], wl[2] * tt.wr(wl[1]) * 0.5, 1.6)
		add_child(wlight)
	for ct in [[A, A.s1 - 10.0], [B, B.s1 - 8.0]]:
		var ctt: Tube = ct[0]
		var cl := OmniLight3D.new()
		cl.light_color = Color(0.45, 0.68, 1.0)
		cl.light_energy = 1.8 if ctt == A else 0.4
		cl.omni_range = 11.0
		cl.distance_fade_enabled = true
		cl.distance_fade_begin = 30.0
		cl.distance_fade_length = 10.0
		cl.position = ctt.floor_point(ct[1], 0.0, 1.9)
		add_child(cl)
