class_name Weapons
extends RefCounted
## Modelli in prima persona di fucile e pistola, costruiti da primitive (canna verso -Z).

static func _mi(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.position = pos
	m.rotation = rot
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.layers = 2
	parent.add_child(m)
	return m

static func _box(s: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = s
	return b

static func _cyl(r: float, h: float, seg := 14) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c

## modello nostro in Blender (tools/blender/pista_c/*.py, assets/models/pista_c): canna lungo +X nel file, qui girata verso -Z. Se manca, si usa quello procedurale.
static func _external(path: String, length: float, muzzle_z: float, arms_path := "", bb_fixed := AABB()) -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	var res = load(path)
	if res == null:
		return null
	var m: Node3D = res.instantiate()
	var out := [AABB(), false]
	_aabb(m, Transform3D.IDENTITY, out)
	var bb: AABB = out[0]
	if bb_fixed.size.x > 0.0:      # modelli in piu' parti (doppietta): le misure sono quelle dell'arma intera
		bb = bb_fixed
	var sc := length / bb.size.x
	var holder := Node3D.new()
	holder.add_child(m)
	m.scale = Vector3.ONE * sc
	m.rotation.y = PI / 2
	m.position = Vector3(0, 0.02 - (bb.position.y + bb.size.y * 0.72) * sc, (bb.position.x + bb.size.x) * sc - muzzle_z)
	_prep(m)
	m.set_meta("pc_model", true)
	if arms_path != "" and ResourceLoader.exists(arms_path):      # braccia e mani nello stesso riferimento dell'arma: seguono bob, rinculo e ricarica
		var arms: Node3D = load(arms_path).instantiate()
		arms.name = "Braccia"
		m.add_child(arms)
	return holder

## modelli pista C in due livelli: ALTA (1K, ~20k triangoli) se AutoQuality.rich(), altrimenti MEDIA (512 px, decimata); i modelli si costruiscono all'avvio
static func _pc(base: String) -> String:
	var rich := false
	var ml := Engine.get_main_loop()
	if ml is SceneTree:
		var aq: Node = (ml as SceneTree).root.get_node_or_null("AutoQuality")
		rich = aq != null and aq.rich()
	var path := "res://assets/models/pista_c/%s_pc%s.glb" % [base, "" if rich else "_med"]
	return path if ResourceLoader.exists(path) else "res://assets/models/pista_c/%s_pc.glb" % base

## mani e avambracci del viewmodel (pista C, arms.py): figli del modello arma, quindi non lo spostano. Solo per il viewmodel (i pickup a terra non li hanno).
const ENABLE_ARMS := true      # false = niente mani/avambracci nel viewmodel

static func add_arms(holder: Node3D, base: String) -> void:
	if not ENABLE_ARMS:
		return
	if holder == null or holder.get_child_count() == 0:
		return
	var m: Node = holder.get_child(0)
	if not m.has_meta("pc_model"):
		return
	var path := _pc("arms_" + base)
	if not ResourceLoader.exists(path):
		return
	var arms: Node3D = load(path).instantiate()
	arms.name = "Braccia"
	_layer2(arms)
	m.add_child(arms)
	if (ENABLE_FIRE_HAND or OS.get_environment("DAX_HANDFIRE") == "1") and base in ["pistol", "rifle"]:      # pista H: stessa mano con l'indice sul grilletto, mostrata solo durante lo sparo
		var rich := false
		var ml := Engine.get_main_loop()
		if ml is SceneTree:
			var aq: Node = (ml as SceneTree).root.get_node_or_null("AutoQuality")
			rich = aq != null and aq.rich()
		var fp := "res://assets/models/pista_c/arms_%s_pc_fire%s.glb" % [base, "" if rich else "_med"]
		if ResourceLoader.exists(fp):
			var fa: Node3D = load(fp).instantiate()
			fa.name = "BracciaFuoco"
			_layer2(fa)
			fa.visible = false
			m.add_child(fa)

const ENABLE_FIRE_HAND := true      # pista H: indice sul grilletto allo sparo (pistola e mitra), verificato a schermo con DAX_HANDFIRE=1 (screenshots/h33/cmp.png); false = indice sempre fuori dal ponticello

## scambia mano a riposo / mano sul grilletto (modello fire) di un viewmodel
static func hand_fire(holder: Node3D, on: bool) -> void:
	if holder == null or holder.get_child_count() == 0:
		return
	var m: Node = holder.get_child(0)
	var fa := m.get_node_or_null("BracciaFuoco") as Node3D
	if fa == null:
		return
	fa.visible = on
	var r := m.get_node_or_null("Braccia") as Node3D
	if r != null:
		r.visible = not on

## doppietta: la ricarica espelle i bossoli e carica le cartucce nuove; tutte le coordinate qui sono nel riferimento di Blender
## (x avanti, y sinistra, z su) e convertite in Godot (x, z, -y). Le cartucce stanno nel riferimento del GRUPPO CANNE, che si apre attorno alla cerniera.
const SHELL_Y := 0.0128      # distanza delle canne dall'asse, Z canne 0.012
const HINGE := Vector3(0.047, 0.0, -0.026)      # cerniera (x, y, z di Blender)
const BREECH_X := 0.0625      # faccia delle canne (base delle cartucce in camera)
const OPEN_ANGLE := 0.34      # apertura massima delle canne (rad)
const CANE_PIV := Vector3(-0.045, 0.0228, 0.013)      # perno dei cani (y con segno)
const CANE_COCKED := -0.5      # rotazione del cane armato (rad, positivo = cade in avanti)
const CANE_DOWN := 0.28
const EJECT_AT := 0.17      # momento (0..1 della ricarica) in cui i bossoli escono dalle canne

static func _bl(p: Vector3) -> Vector3:
	return Vector3(p.x, p.z, -p.y)

static func _pcn(base: String) -> PackedScene:
	var path := _pc(base)
	return load(path) if ResourceLoader.exists(path) else null

## aggiunge al modello della doppietta il gruppo canne con cerniera, i due cani e le cartucce; torna falso se manca il modello in parti
static func add_double_parts(holder: Node3D) -> bool:
	if holder == null or holder.get_child_count() == 0:
		return false
	var m: Node = holder.get_child(0)
	if not m.has_meta("double2"):
		return false
	var piv := Node3D.new()
	piv.name = "PivotCanne"
	piv.position = _bl(HINGE)
	m.add_child(piv)
	var bs := _pcn("double2_bar")
	var bar: Node3D = bs.instantiate()
	bar.name = "Canne"
	bar.position = -_bl(HINGE)
	piv.add_child(bar)
	_layer2(bar)
	_prep(piv)
	var inbar := Node3D.new()      # riferimento dell'azione dentro il gruppo canne: le coordinate di Blender valgono qui come sono
	inbar.name = "Camere"
	inbar.position = -_bl(HINGE)
	piv.add_child(inbar)
	var cs := _pcn("double2_cane")
	for sy in [-1.0, 1.0]:
		var cp := Node3D.new()
		cp.name = "Cane" + ("S" if sy > 0.0 else "D")
		cp.position = _bl(Vector3(CANE_PIV.x, sy * CANE_PIV.y, CANE_PIV.z))
		m.add_child(cp)
		if cs != null:
			var ch: Node3D = cs.instantiate()
			cp.add_child(ch)
			_layer2(ch)
	_prep(m.get_node("CaneD"))
	_prep(m.get_node("CaneS"))
	for cn in [m.get_node("CaneD"), m.get_node("CaneS")]:      # Ora i cani sono in vista, l'acciaio chiaro pareva plastica rosa
		for mi in (cn as Node).find_children("*", "MeshInstance3D", true, false):
			for si in (mi as MeshInstance3D).mesh.get_surface_count():
				var cm := (mi as MeshInstance3D).get_surface_override_material(si) as StandardMaterial3D
				if cm != null:
					cm.albedo_color = Color(0.3, 0.29, 0.3)
	# cartucce: due esaurite (E) e due nuove (N), in due tipi (n = normale, d = dum dum)
	var root := Node3D.new()
	root.name = "Cartucce"
	root.visible = false
	inbar.add_child(root)
	for kind in ["n", "d"]:
		var sp := "res://assets/models/pista_c/%s.glb" % ("shell_pc" if kind == "n" else "dd_shell_pc")
		if not ResourceLoader.exists(sp):
			continue
		var sc: PackedScene = load(sp)
		for nm in ["E0", "E1", "N0", "N1"]:
			var sh: Node3D = sc.instantiate()
			sh.name = nm + kind
			sh.visible = false
			_layer2(sh)
			root.add_child(sh)
	m.set_meta("hammers", [1.0, 1.0])
	double_anim(holder, 0.0, 1.0, 1.0)
	return true

## apertura delle canne (0 chiuse .. 1 aperte) e cani (1 armato .. 0 caduto); D = canna destra (-Y), S = sinistra
static func double_anim(holder: Node3D, open: float, hd: float, hs: float) -> void:
	if holder == null or holder.get_child_count() == 0:
		return
	var m := holder.get_child(0)
	var piv := m.get_node_or_null("PivotCanne") as Node3D
	if piv == null:
		return
	piv.rotation.z = -open * OPEN_ANGLE
	var cd := m.get_node("CaneD") as Node3D
	var cl := m.get_node("CaneS") as Node3D
	cd.rotation.z = -lerpf(CANE_DOWN, CANE_COCKED, hd)
	cl.rotation.z = -lerpf(CANE_DOWN, CANE_COCKED, hs)

## stato dell'animazione di ricarica per il giocatore: apertura (0..1) a partire dal progresso rph (0..1)
static func double_open_of(rph: float) -> float:
	if rph < 0.0:
		return 0.0
	return smoothstep(0.03, 0.12, rph) - smoothstep(0.80, 0.90, rph)

## cartucce nella ricarica (rph 0..1; negativo = nascoste). eject = bossoli che escono (0..2), nload = cartucce nuove (0..2), old_dd/new_dd = tipo.
## Torna la lista di posizioni GLOBALI dei bossoli al momento in cui lasciano le canne (una volta, quando rph attraversa EJECT_AT) oppure vuota.
static func shells_anim(holder: Node3D, rph: float, eject := 2, nload := 2, old_dd := false, new_dd := false) -> void:
	if holder == null or holder.get_child_count() == 0:
		return
	var root := holder.get_child(0).get_node_or_null("PivotCanne/Camere/Cartucce") as Node3D
	if root == null:
		return
	if rph < 0.0:
		if root.visible:
			root.visible = false
		return
	root.visible = true
	for kind in ["n", "d"]:
		var is_old: bool = (kind == "d") == old_dd
		var is_new: bool = (kind == "d") == new_dd
		for i in 2:
			# esaurite: restano nella camera, poi l'estrattore le spinge indietro di 4,5 cm; da EJECT_AT in poi sono bossoli liberi nel mondo (ShellFx)
			var e := root.get_node_or_null("E%d%s" % [i, kind]) as Node3D
			var sy := -1.0 if i == 0 else 1.0      # la prima cartuccia sparata e' la canna destra (-Y)
			if e != null:
				var te := clampf((rph - 0.10) / (EJECT_AT - 0.10), 0.0, 1.0)
				e.visible = is_old and i < eject and rph > 0.03 and rph < EJECT_AT
				e.position = _bl(Vector3(BREECH_X - 0.045 * te, sy * SHELL_Y, 0.012 + 0.004 * te))
				e.rotation = Vector3.ZERO
			# nuove: da sotto-sinistra (la mano che sostiene) davanti alla camera, poi scivolano dentro
			var nn := root.get_node_or_null("N%d%s" % [i, kind]) as Node3D
			if nn != null:
				var sidx := (i if nload >= 2 else 0)      # se ne entra una sola va nella canna destra
				var ny := -1.0 if sidx == 0 else 1.0
				var t1 := clampf((rph - 0.40 - 0.03 * i) / 0.24, 0.0, 1.0)      # avvicinamento
				var t2 := clampf((rph - 0.66 - 0.02 * i) / 0.10, 0.0, 1.0)      # ingresso nella camera
				var e1 := t1 * t1 * (3.0 - 2.0 * t1)
				var e2 := t2 * t2 * (3.0 - 2.0 * t2)
				var start := Vector3(0.0, ny * 0.06 + 0.02, 0.012 - 0.09)
				var pre := Vector3(BREECH_X - 0.07, ny * SHELL_Y, 0.012 + 0.006)
				var pp := start.lerp(pre, e1) + Vector3(0.0, 0.0, 0.03 * sin(e1 * PI))
				pp = pp.lerp(Vector3(BREECH_X, ny * SHELL_Y, 0.012), e2)
				nn.visible = is_new and i < nload and rph > 0.40 and rph < 0.995
				nn.position = _bl(pp)
				nn.rotation = Vector3((1.0 - e1) * 1.4, 0.0, (1.0 - e1) * -0.9 * ny)

static func _layer2(n: Node) -> void:
	for c in n.get_children():
		if c is MeshInstance3D:
			(c as MeshInstance3D).layers = 2
			(c as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_layer2(c)

static func _aabb(n: Node, xf: Transform3D, out: Array) -> void:
	for c in n.get_children():
		var cx := xf
		if c is Node3D:
			cx = xf * (c as Node3D).transform
		if c is MeshInstance3D and (c as MeshInstance3D).mesh != null:
			var a: AABB = cx * (c as MeshInstance3D).mesh.get_aabb()
			out[0] = a if not out[1] else (out[0] as AABB).merge(a)
			out[1] = true
		_aabb(c, cx, out)

## vista in primo piano: layer 2, niente ombre, aspetto metallico con rugosita' e un po' di usura
static func _prep(n: Node) -> void:
	for c in n.get_children():
		if c is MeshInstance3D:
			var mi := c as MeshInstance3D
			mi.layers = 2
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for i in mi.mesh.get_surface_count():
				var m := mi.mesh.surface_get_material(i)
				if m is StandardMaterial3D:
					var d := (m as StandardMaterial3D).duplicate() as StandardMaterial3D
					d.metallic = 0.55
					d.metallic_specular = 0.6
					d.roughness = 0.42
					d.albedo_color = d.albedo_color.lerp(Color(0.5, 0.5, 0.5), 0.15)
					mi.set_surface_override_material(i, d)
		_prep(c)

static func rifle() -> Node3D:
	var ext := _external(_pc("rifle"), 0.68, 0.74)      # pista C (tools/blender/pista_c/rifle.py)
	if ext != null:
		return ext
	var n := Node3D.new()
	var steel := Mats.plain(Color(0.3, 0.3, 0.32), 0.5, 0.35)
	var wood := Mats.wood()
	var woodm := StandardMaterial3D.new()
	woodm.albedo_texture = Mats.tex("Wood_Color")
	woodm.albedo_color = Color(0.75, 0.6, 0.5)
	woodm.roughness = 0.6
	woodm.uv1_scale = Vector3(1.0, 3.0, 1.0)
	_mi(n, _cyl(0.014, 0.62), Vector3(0, 0.02, -0.38), steel, Vector3(PI / 2, 0, 0))
	_mi(n, _cyl(0.019, 0.05), Vector3(0, 0.02, -0.69), steel, Vector3(PI / 2, 0, 0))     # volata
	_mi(n, _box(Vector3(0.05, 0.07, 0.24)), Vector3(0, 0.0, -0.08), steel)               # castello
	_mi(n, _box(Vector3(0.05, 0.05, 0.3)), Vector3(0, -0.02, -0.33), woodm)              # cassa anteriore
	_mi(n, _box(Vector3(0.045, 0.09, 0.22)), Vector3(0, -0.055, 0.2), woodm, Vector3(-0.2, 0, 0))   # calcio
	_mi(n, _box(Vector3(0.04, 0.1, 0.05)), Vector3(0, -0.08, 0.02), woodm, Vector3(0.3, 0, 0))      # impugnatura
	_mi(n, _box(Vector3(0.035, 0.09, 0.07)), Vector3(0, -0.07, -0.1), steel)             # caricatore
	_mi(n, _box(Vector3(0.012, 0.025, 0.012)), Vector3(0, 0.05, -0.62), steel)           # mirino
	_mi(n, _box(Vector3(0.02, 0.012, 0.02)), Vector3(0, 0.045, -0.02), steel)            # tacca di mira
	_mi(n, _cyl(0.008, 0.08), Vector3(0.03, 0.03, -0.03), steel, Vector3(0, 0, PI / 2))  # leva otturatore
	return n

static func pistol() -> Node3D:
	var ext := _external(_pc("pistol"), 0.24, 0.27)      # pista C (tools/blender/pista_c/pistol.py)
	if ext != null:
		return ext
	var n := Node3D.new()
	var steel := Mats.plain(Color(0.3, 0.3, 0.32), 0.5, 0.35)
	var grip := Mats.plain(Color(0.2, 0.13, 0.08), 0.7)
	_mi(n, _box(Vector3(0.032, 0.04, 0.2)), Vector3(0, 0.02, -0.12), steel)               # carrello
	_mi(n, _cyl(0.009, 0.06), Vector3(0, 0.022, -0.235), steel, Vector3(PI / 2, 0, 0))   # bocca
	_mi(n, _box(Vector3(0.03, 0.025, 0.14)), Vector3(0, -0.012, -0.08), steel)           # fusto
	_mi(n, _box(Vector3(0.032, 0.11, 0.05)), Vector3(0, -0.07, 0.0), grip, Vector3(0.25, 0, 0))   # impugnatura
	_mi(n, _box(Vector3(0.022, 0.012, 0.05)), Vector3(0, -0.035, -0.04), steel)          # ponticello
	_mi(n, _box(Vector3(0.008, 0.012, 0.012)), Vector3(0, 0.045, -0.2), steel)           # mirino
	return n

## fucile a pompa: canna lunga con tubo serbatoio, carrello scorrevole in legno, castello, calcio e mirino a perlina (solo la canna in vista)
static func shotgun() -> Node3D:
	var ext := _external(_pc("shotgun"), 1.08, 0.8)      # modello proprio pista C (tools/blender/pista_c/shotgun.py)
	if ext != null:
		return ext
	var n := Node3D.new()
	var steel := Mats.plain(Color(0.12, 0.12, 0.13), 0.45, 0.6)
	var wood := Mats.plain(Color(0.32, 0.18, 0.09), 0.65)
	var dark := Mats.plain(Color(0.06, 0.06, 0.07), 0.5, 0.4)
	_mi(n, _cyl(0.016, 0.78, 16), Vector3(0, 0.03, -0.38), steel, Vector3(PI / 2, 0, 0))      # canna
	_mi(n, _cyl(0.013, 0.56, 14), Vector3(0, -0.005, -0.28), steel, Vector3(PI / 2, 0, 0))    # tubo serbatoio
	_mi(n, _box(Vector3(0.05, 0.05, 0.2)), Vector3(0, 0.0, -0.3), wood)                        # carrello a pompa
	_mi(n, _box(Vector3(0.045, 0.07, 0.2)), Vector3(0, 0.01, 0.04), dark)                      # castello
	_mi(n, _box(Vector3(0.04, 0.012, 0.1)), Vector3(0, 0.048, 0.03), steel)                    # bindella
	_mi(n, _box(Vector3(0.008, 0.016, 0.008)), Vector3(0, 0.052, -0.76), steel)                # mirino a perlina
	_mi(n, _box(Vector3(0.04, 0.09, 0.22)), Vector3(0, -0.03, 0.24), wood, Vector3(0.25, 0, 0))  # calcio
	return n

## doppietta: due canne affiancate, bascula con cani, calcio e asta in legno
## mitragliatrice a nastro M60 (modello proprio tools/blender/m60.py)
static func m60() -> Node3D:
	var ext := _external(_pc("m60"), 1.0, 0.92)      # pista C (tools/blender/pista_c)
	if ext != null:
		return ext
	return rifle()

## Posa in prima persona del lanciafiamme. La punta dell'ugello nel riferimento del modello (canna a z=-0,65, asse a y=0,045).
const FLAME_TIP := Vector3(0, 0.045, -0.65)
## posa voluta NELLO SPAZIO CAMERA (x, y, z, imbardata, beccheggio e rollio in gradi, scala): impugnatura posteriore e pompa dentro lo schermo, ugello a destra e sotto il mirino
const FLAME_POSE := [0.21, -0.15, -0.6, 20.0, 10.0, 0.95, -2.0]

static func flame_pose() -> Array:
	var p: Array = FLAME_POSE.duplicate()
	var ov := OS.get_environment("DAX_FLAME")      # solo prova: "x,y,z,imbardata,beccheggio,scala,rollio"
	if ov != "":
		var parts := ov.split(",")
		for i in mini(parts.size(), 7):
			p[i] = float(parts[i])
	return p

static func flamethrower() -> Node3D:
	var ext := _external(_pc("flame"), 0.72, 0.65)      # pista C (tools/blender/pista_c)
	if ext != null:
		return ext
	return rifle()

## posizione del nodo viewmodel per le armi lunghe (avanzata e alzata, cosi' si vede la mano sull'impugnatura)
const VM_LONG := Vector3(0.25, -0.172, -0.03)

## posa del viewmodel rispetto al nodo viewmodel (pos VM_LONG, imbardata 0,22, scala 1,35); la posa voluta e' in spazio camera.
## aspect = larghezza/altezza della finestra: in verticale (telefono) l'arma si sposta verso il centro, altrimenti serbatoio e mani escono dallo schermo
static func flame_xf(aspect: float) -> Transform3D:
	var p := flame_pose()
	var k := clampf((aspect - 0.5) / 1.28, 0.0, 1.0)      # 0 a 0,5 (molto stretto) ... 1 a 16:9
	var px: float = float(p[0]) * (0.3 + 0.7 * k)
	var base := Transform3D(Basis(Vector3.UP, 0.22).scaled(Vector3.ONE * 1.35), VM_LONG)
	var want := Transform3D(Basis.from_euler(Vector3(deg_to_rad(p[4]), deg_to_rad(p[3]), deg_to_rad(p[6])), EULER_ORDER_YXZ).scaled(Vector3.ONE * float(p[5])), Vector3(px, p[1], p[2]))
	return base.affine_inverse() * want

## viewmodel in prima persona (solo player.gd): stesso modello, posa in spazio camera
static func flamethrower_vm() -> Node3D:
	var ext := flamethrower()
	if ext.get_child_count() > 0 and ext.get_child(0).has_meta("pc_model"):
		ext.transform = flame_xf(16.0 / 9.0)
	return ext

static func double_barrel() -> Node3D:
	if ResourceLoader.exists(_pc("double2_body")) and ResourceLoader.exists(_pc("double2_bar")):      # Doppietta in tre parti (corpo, canne apribili, cani)
		var ex2 := _external(_pc("double2_body"), 0.78, 0.7, "", AABB(Vector3(-0.465, -0.079, -0.037), Vector3(1.165, 0.1263, 0.074)))
		if ex2 != null:
			ex2.get_child(0).set_meta("double2", true)
			add_double_parts(ex2)
			return ex2
	var ext := _external(_pc("double"), 0.78, 0.7)      # pista C (tools/blender/pista_c/double.py)
	if ext != null:
		return ext
	var n := Node3D.new()
	var steel := Mats.plain(Color(0.12, 0.12, 0.13), 0.4, 0.65)
	var wood := Mats.plain(Color(0.36, 0.2, 0.1), 0.6)
	var dark := Mats.plain(Color(0.06, 0.06, 0.07), 0.5, 0.4)
	for bx in [-0.016, 0.016]:
		_mi(n, _cyl(0.0145, 0.7, 16), Vector3(bx, 0.03, -0.34), steel, Vector3(PI / 2, 0, 0))
	_mi(n, _box(Vector3(0.05, 0.01, 0.7)), Vector3(0, 0.049, -0.34), steel)
	_mi(n, _box(Vector3(0.012, 0.016, 0.012)), Vector3(0, 0.058, -0.68), steel)
	_mi(n, _box(Vector3(0.06, 0.04, 0.2)), Vector3(0, 0.0, -0.22), wood)
	_mi(n, _box(Vector3(0.055, 0.075, 0.16)), Vector3(0, 0.012, 0.0), dark)
	for hx in [-0.012, 0.012]:
		_mi(n, _box(Vector3(0.008, 0.03, 0.012)), Vector3(hx, 0.06, 0.05), steel, Vector3(0.5, 0, 0))
	_mi(n, _box(Vector3(0.045, 0.085, 0.26)), Vector3(0, -0.035, 0.24), wood, Vector3(0.3, 0, 0))
	return n

## SMG (submachine gun, nome generico, nessun marchio) in prima persona. Modello proprio Blender (tools/blender/pista_c/smg.py: corpo, caricatore a parte, mano guantata arms_smg).
## Una sola arma modellata: la sinistra e' la stessa specchiata (scala X = -1 sul contenitore), quindi mano e cassetto di espulsione stanno sul lato esterno di ciascuna.
## Nel contenitore: Bocca e Porta (Marker3D nel riferimento del modello, canna +X) e Caricatore (nodo mobile per la ricarica).
const SMG_MUZZLE := Vector3(0.2235, 0.0, 0.0)      # punta del compensatore nel riferimento del modello
const SMG_PORT := Vector3(0.060, -0.0200, 0.0105)      # cassetto di espulsione (lato destro, -Y)

static func smg(mirror := false, with_arms := true) -> Node3D:
	var ext := _external(_pc("smg"), 0.38, 0.235)
	if ext == null:
		return null
	var m: Node3D = ext.get_child(0)
	var mp := _pc("smg_mag")
	if ResourceLoader.exists(mp):
		var mag: Node3D = load(mp).instantiate()
		mag.name = "Caricatore"
		_layer2(mag)
		m.add_child(mag)
	for mk in [["Bocca", SMG_MUZZLE], ["Porta", SMG_PORT]]:
		var n := Marker3D.new()
		n.name = mk[0]
		n.position = mk[1]
		m.add_child(n)
	if with_arms:
		add_arms(ext, "smg")
	if mirror:
		ext.scale.x = -1.0
	return ext

## pugnale da combattimento: lama d'acciaio, guardia, impugnatura di cuoio, pomolo
## torcia a mano (pista C, torch.py): modello con lente; "Lente" e' il disco luminoso che il giocatore accende con la torcia
static func torch() -> Node3D:
	var ext := _external(_pc("torch"), 0.21, 0.1)
	if ext == null:
		return null
	var lens := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.026
	cm.bottom_radius = 0.026
	cm.height = 0.002
	lens.mesh = cm
	lens.name = "Lente"
	lens.layers = 2
	lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lens.material_override = Mats.glow(Color(1.0, 0.95, 0.8, 1.0))
	lens.visible = false
	var m: Node3D = ext.get_child(0)      # nel riferimento del file (fascio +X): lente davanti al vetro
	var ap := _pc("arms_torch")      # pista H: mano guantata che stringe il corpo della torcia, niente avambraccio
	if ResourceLoader.exists(ap):
		var hand: Node3D = load(ap).instantiate()
		hand.name = "Braccia"
		_layer2(hand)
		m.add_child(hand)
	lens.position = Vector3(0.0866, 0, 0)
	lens.rotation.z = PI / 2
	m.add_child(lens)
	return ext

static func dagger() -> Node3D:
	var ext := _external(_pc("dagger"), 0.3, 0.44)      # pista C (tools/blender/pista_c)
	if ext != null:
		ext.position += Vector3(0.03, -0.02, -0.06)      # impugnato piu' in alto e al centro, lama inclinata in avanti
		ext.rotation = Vector3(0.5, 0.2, 0.0)
		return ext
	var n := Node3D.new()
	var steel := Mats.plain(Color(0.7, 0.72, 0.75), 0.25, 0.9)
	var dark := Mats.plain(Color(0.1, 0.09, 0.08), 0.5, 0.4)
	var grip := Mats.plain(Color(0.22, 0.1, 0.05), 0.8)
	_mi(n, _box(Vector3(0.012, 0.045, 0.3)), Vector3(0, 0.0, -0.3), steel)
	_mi(n, _box(Vector3(0.006, 0.02, 0.06)), Vector3(0, 0.0, -0.47), steel)
	_mi(n, _box(Vector3(0.006, 0.01, 0.28)), Vector3(0, 0.0, -0.3), Mats.plain(Color(0.45, 0.47, 0.5), 0.3, 0.9))
	_mi(n, _box(Vector3(0.012, 0.11, 0.02)), Vector3(0, 0, -0.14), dark)
	_mi(n, _box(Vector3(0.026, 0.034, 0.14)), Vector3(0, 0, -0.06), grip)
	_mi(n, _box(Vector3(0.03, 0.04, 0.02)), Vector3(0, 0, 0.02), dark)
	return n

## ---------------------------------------------------------------- revolver .44 (tools/blender/pista_c/magnum.py)
## Parti: corpo, tamburo (nodo "Gru" = braccetto, "Tamburo" sotto), sei cartucce singole e, per la ricarica, il caricatore rapido "Rapido".
## Le coordinate sono quelle di Blender (canna +X, Z su, destra = -Y), convertite con _bl. La sinistra e' la destra specchiata, come per le SMG.
const MAG_CZ := 0.006          # asse del tamburo
const MAG_CH := 0.0142         # distanza delle camere dall'asse
const MAG_CRANE := -0.020      # perno del braccetto (sotto l'asse)
const MAG_MUZZLE := Vector3(0.19, 0.0, 0.0202)
const MAG_PORT := Vector3(-0.03, 0.0, 0.006)      # da qui escono i bossoli (dietro il tamburo aperto)

static func magnum(mirror := false, with_arms := true) -> Node3D:
	var ext := _external(_pc("magnum"), 0.33, 0.2)
	if ext == null:
		return null
	var m: Node3D = ext.get_child(0)
	var crane := Node3D.new()
	crane.name = "Gru"
	crane.position = _bl(Vector3(0, 0, MAG_CRANE))
	m.add_child(crane)
	var drum := Node3D.new()      # origine sull'asse del tamburo: ruota su se stesso
	drum.name = "Tamburo"
	drum.position = _bl(Vector3(0, 0, MAG_CZ - MAG_CRANE))
	crane.add_child(drum)
	var cp := _pc("magnum_cyl")
	if ResourceLoader.exists(cp):
		var c: Node3D = load(cp).instantiate()
		c.position = _bl(Vector3(0, 0, -MAG_CZ))
		_layer2(c)
		_prep(c)
		drum.add_child(c)
	var rp := _pc("magnum_rnd")
	if ResourceLoader.exists(rp):
		var rs: PackedScene = load(rp)
		var quick := Node3D.new()
		quick.name = "Rapido"
		quick.visible = false
		crane.add_child(quick)
		for i in 6:
			var a := float(i) * PI / 3.0
			var off := Vector3(0, sin(a) * MAG_CH, cos(a) * MAG_CH)
			var r: Node3D = rs.instantiate()
			r.name = "C%d" % i
			r.position = _bl(Vector3(-0.0222, off.y, off.z))
			_layer2(r)
			drum.add_child(r)
			var q: Node3D = rs.instantiate()
			q.position = _bl(off)
			_layer2(q)
			quick.add_child(q)
		var knob := MeshInstance3D.new()      # corpo del caricatore rapido
		var km := CylinderMesh.new()
		km.top_radius = 0.019
		km.bottom_radius = 0.021
		km.height = 0.014
		km.radial_segments = 16
		knob.mesh = km
		knob.material_override = Mats.plain(Color(0.06, 0.06, 0.065), 0.5, 0.4)
		knob.position = _bl(Vector3(-0.010, 0, 0))
		knob.rotation.z = PI / 2.0
		knob.layers = 2
		knob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		quick.add_child(knob)
	for mk in [["Bocca", MAG_MUZZLE], ["Porta", MAG_PORT]]:
		var n := Marker3D.new()
		n.name = mk[0]
		n.position = _bl(mk[1])
		m.add_child(n)
	if with_arms:
		add_arms(ext, "magnum")
	if mirror:
		ext.scale.x = -1.0
	return ext

## stato del tamburo di un revolver. rph = avanzamento della ricarica (0..1, negativo = chiuso); loaded = cartucce in camera a riposo; spin = rotazione dello scatto
static func magnum_anim(holder: Node3D, rph: float, loaded: int, spin: float) -> void:
	if holder == null or holder.get_child_count() == 0:
		return
	var crane := holder.get_child(0).get_node_or_null("Gru") as Node3D
	if crane == null:
		return
	var drum := crane.get_node("Tamburo") as Node3D
	var quick := crane.get_node_or_null("Rapido") as Node3D
	var open := 0.0 if rph < 0.0 else smoothstep(0.04, 0.16, rph) - smoothstep(0.82, 0.92, rph)
	crane.rotation.x = -open * 1.45      # il tamburo esce di lato, verso il centro
	drum.rotation.x = spin
	var emptied := rph >= 0.24
	var filled := rph >= 0.68
	for i in 6:
		var c := drum.get_node_or_null("C%d" % i) as Node3D
		if c == null:
			continue
		var show := i < loaded if rph < 0.0 else (filled or not emptied)
		c.visible = show
		var out := 0.0 if rph < 0.0 or emptied else smoothstep(0.17, 0.24, rph)      # estrattore: i bossoli scorrono indietro e cadono
		c.position.x = -0.0222 - 0.035 * out
	if quick != null:
		quick.visible = rph > 0.40 and rph < 0.74
		if quick.visible:
			var t := smoothstep(0.40, 0.64, rph)
			var push := smoothstep(0.64, 0.70, rph)
			var away := smoothstep(0.70, 0.74, rph)
			var p := Vector3(-0.13, 0.05, -0.10).lerp(Vector3(-0.065, 0.0, 0.0), t)
			p = p.lerp(Vector3(-0.022, 0.0, 0.0), push)
			p += Vector3(-0.06, 0.0, -0.03) * away
			quick.position = _bl(p + Vector3(0, 0, MAG_CZ - MAG_CRANE))
			for ch in quick.get_children():
				if ch is Node3D and not (ch is MeshInstance3D):
					(ch as Node3D).visible = rph < 0.68      # dopo l'inserimento restano nel tamburo

## Lanciagranate a tamburo (tools/blender/pista_c/launcher.py): corpo, tamburo (nodo "Tamburo") e la granata che si inserisce in ricarica
const LAUNCHER_LOAD := Vector3(-0.155, -0.040, 0.0)      # da dove entra la granata (dietro la camera in basso... lato tamburo)

static func launcher() -> Node3D:
	var ext := _external(_pc("launcher"), 0.66, 0.66)
	if ext == null:
		return rifle()
	var m: Node3D = ext.get_child(0)
	for part in [["Tamburo", "launcher_drum", Vector3.ZERO], ["Granata", "launcher_nade", LAUNCHER_LOAD]]:
		var holder := Node3D.new()
		holder.name = part[0]
		holder.position = _bl(part[2])
		var path := _pc(part[1])
		if ResourceLoader.exists(path):
			var s: Node3D = load(path).instantiate()
			_layer2(s)
			_prep(s)
			holder.add_child(s)
		holder.visible = part[0] == "Tamburo"
		m.add_child(holder)
	return ext

## ---------------------------------------------------------------- pistole .50 (tools/blender/pista_c/fifty.py)
## Parti: fusto con canna fissa, carrello "Carrello" (arretra allo sparo), caricatore "Caricatore" (scorre lungo l'impugnatura in ricarica).
## Stesso riferimento e stessa impugnatura della .44: si usano le sue mani. La sinistra e' la destra specchiata.
const FIFTY_MUZZLE := Vector3(0.19, 0.0, 0.022)
const FIFTY_PORT := Vector3(-0.006, -0.02, 0.03)
const FIFTY_MAG_DIR := Vector3(-0.26, 0.0, -0.965)      # asse dell'impugnatura, verso il basso (coordinate Blender)

static func fifty(mirror := false, with_arms := true) -> Node3D:
	var ext := _external(_pc("fifty"), 0.33, 0.2)
	if ext == null:
		return null
	var m: Node3D = ext.get_child(0)
	for d in [["Carrello", "fifty_slide"], ["Caricatore", "fifty_mag"]]:
		var ps := _pcn(d[1])
		if ps == null:
			continue
		var n: Node3D = ps.instantiate()
		n.name = d[0]
		_layer2(n)
		_prep(n)
		m.add_child(n)
	for mk in [["Bocca", FIFTY_MUZZLE], ["Porta", FIFTY_PORT]]:
		var n := Marker3D.new()
		n.name = mk[0]
		n.position = _bl(mk[1])
		m.add_child(n)
	if with_arms:
		add_arms(ext, "magnum")
	if mirror:
		ext.scale.x = -1.0
	return ext

## slide_back 0..1 = carrello arretrato; mag_out 0..1 = caricatore sfilato (oltre 0,95 non si vede)
static func fifty_anim(holder: Node3D, slide_back: float, mag_out: float) -> void:
	if holder == null or holder.get_child_count() == 0:
		return
	var sl := holder.get_child(0).get_node_or_null("Carrello") as Node3D
	var mg := holder.get_child(0).get_node_or_null("Caricatore") as Node3D
	if sl != null:
		sl.position = _bl(Vector3(-0.036 * slide_back, 0.0, 0.0))
	if mg != null:
		mg.position = _bl(FIFTY_MAG_DIR * 0.17 * mag_out)
		mg.visible = mag_out < 0.95
