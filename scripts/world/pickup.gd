class_name Pickup
extends Node3D
## Utility raccoglibile passandoci vicino: munizioni, kit medico, batteria, filtro, tessera.

var kind := "ammo"
var amount := 8
var base_y := 0.0
var t := 0.0
var taken := false
static var battery_taken := 0      # Batterie raccolte (conteggio per il percorso completo)
var on_collect := Callable()   # azione extra alla raccolta (es. chiave elettronica del laboratorio)
var save_id := ""      # Se non vuoto, la presa resta in GameState.flags (salvata) e l'oggetto non ricompare
var use_only := false      # Si prende solo con USE (non passandoci vicino)
var use_node: Interactable      # comando USE collegato, spento quando l'oggetto e' stato preso

func _ready() -> void:
	if not use_only:
		add_to_group("pickups")
	base_y = position.y
	t = randf() * 6.0

func _process(delta: float) -> void:
	var _t0 := Time.get_ticks_usec()
	_process_impl(delta)
	GameState.prof_add("pickup", Time.get_ticks_usec() - _t0)

func _process_impl(delta: float) -> void:
	t += delta
	if save_id != "" and not taken and GameState.flags.has(save_id):      # gia' presa nella partita ripresa (i flag arrivano anche dopo la costruzione del livello)
		taken = true
		if use_node != null and is_instance_valid(use_node):
			use_node.enabled = false
		queue_free()
		return
	if kind == "smg_pair" and not taken and GameState.flags.has("smg_found"):      # Salvataggio con le SMG gia' prese: valigetta vuota
		taken = true
		_empty()
	if kind == "ammo44" or kind == "magnum_pair" or kind == "ammo40" or kind == "bugnade" or kind == "launcher" or kind == "ammo50" or kind == "fifty_pair":      # Stanno ferme dove sono posate
		return
	if kind == "dd_crate" or kind == "smg_pair":      # la cassa dum dum e la valigetta delle SMG stanno ferme a terra
		return
	rotation.y += delta * (0.9 if (kind.ends_with("key") or kind == "card") else 1.2)
	position.y = base_y + sin(t * 2.0) * (0.06 if (kind.ends_with("key") or kind == "card") else 0.03)

func collect() -> void:
	if taken:
		return
	if kind == "health" and GameState.health >= GameState.MAX_HEALTH:      # A salute piena la carica resta a terra per dopo
		return
	taken = true
	if save_id != "":
		GameState.flags[save_id] = true
	match kind:
		"ammo": GameState.add_ammo(amount)
		"ammo44": GameState.add_44(amount)
		"ammo40": GameState.add_grenades(amount)
		"bugnade": GameState.add_bug_nades(amount)
		"ammo50": GameState.add_50(amount)
		"fifty_pair":      # Due pistole .50 cariche e quattro caricatori di scorta
			GameState.has_fifty = true
			GameState.mag50_l = GameState.FIFTY_CLIP
			GameState.mag50_r = GameState.FIFTY_CLIP
			GameState.fifty_sync()
			GameState.r50 += 4 * GameState.FIFTY_CLIP
			GameState.score += 40
			GameState.changed.emit()
			GameState.say("You found two .50 pistols, one for each hand, and four spare magazines.")
		"magnum_pair":      # Due revolver .44 pieni e 24 cartucce di scorta
			GameState.has_magnum = true
			GameState.mag44_l = GameState.CYL_MAG
			GameState.mag44_r = GameState.CYL_MAG
			GameState.magnum_sync()
			GameState.r44 += 24
			GameState.score += 40
			GameState.changed.emit()
			GameState.say("You found two .44 Magnum revolvers, one for each hand, and 24 spare rounds.")
		"launcher":
			GameState.has_launcher = true
			GameState.mags[GameState.Weapon.LAUNCHER] = 6
			GameState.score += 30
			GameState.changed.emit()
			GameState.say("You found a grenade launcher, loaded with six grenades. Keep your distance from the blast.")
		"health": GameState.add_health(amount)
		"battery":
			battery_taken += 1
			GameState.add_battery(GameState.BATTERY_REFILL)      # Ricarica piena (era 0,7)
		"filter": GameState.add_filter(0.6)
		"card": GameState.add_card()
		"labkey": pass
		"officekey": pass
		"lskey": pass
		"dckey": pass
		"reactorkey": pass
		"dagger":
			GameState.has_dagger = true
			GameState.score += 10
			GameState.changed.emit()
			GameState.say("MSG_DAGGER_FOUND")
		"doublebarrel":
			GameState.has_double = true
			GameState.mags[GameState.Weapon.DOUBLE] = 2
			GameState.add_shells(4)
			GameState.score += 20
			GameState.changed.emit()
			GameState.say("MSG_DOUBLE_FOUND")
		"shotgun":
			GameState.has_shotgun = true
			GameState.mags[GameState.Weapon.SHOTGUN] = 6
			GameState.score += 20
			GameState.changed.emit()
			GameState.say("MSG_SHOTGUN_FOUND")
		"shells": GameState.add_shells(6)
		"dd_box": GameState.add_dd(amount)      # scatola di COLPI DUM DUM
		"dd_crate":      # cassa di COLPI DUM DUM: 50 in amministrazione, 20 nella sala giochi
			GameState.add_dd(amount)
			if not GameState.flags.has("dd_line"):      # La battuta dell'eroe, una volta per partita (il flag e' nel salvataggio)
				GameState.flags["dd_line"] = true
				GameState.say("Good. Now we can go big game hunting.")
				GameState.convoy_event.emit("hero_dd1")
			elif not GameState.flags.has("dd_line2"):
				GameState.flags["dd_line2"] = true
				GameState.say("More of the good stuff.")
				GameState.convoy_event.emit("hero_dd2")
		"belt": GameState.add_belts(amount)
		"fuel": GameState.add_fuel(amount)
		"flamethrower":
			GameState.has_flame = true
			GameState.mags[GameState.Weapon.FLAME] = 100
			GameState.add_fuel(100)
			GameState.score += 30
			GameState.changed.emit()
			GameState.say("MSG_FLAME_FOUND")
			if not GameState.flags.has("flame_line"):      # Battuta dell'eroe alla prima raccolta (una volta, flag nel salvataggio)
				GameState.flags["flame_line"] = true
				GameState.say("Who said spiders on the grill aren't good?")
				GameState.convoy_event.emit("hero_flame")
		"m60":
			GameState.has_m60 = true
			GameState.mags[GameState.Weapon.M60] = 100
			GameState.add_belts(100)
			GameState.score += 30
			GameState.changed.emit()
			GameState.say("MSG_M60_FOUND")
		"smg_pair":      # Coppia di SMG (submachine gun) nella valigetta della sala giochi: 30 colpi per arma, 60 di scorta nel calibro della pistola
			GameState.has_smg = true
			GameState.smg_l = GameState.SMG_MAG
			GameState.smg_r = GameState.SMG_MAG
			GameState.smg_sync()
			GameState.reserve += 60
			GameState.score += 40
			GameState.flags["smg_found"] = true
			GameState.changed.emit()
			GameState.say("You found two submachine guns, one for each hand, with full magazines. Hold fire to empty both. They use the same rounds as the pistol.")
			if not GameState.flags.has("smg_line"):      # battuta dell'eroe alla prima raccolta (una volta, flag nel salvataggio)
				GameState.flags["smg_line"] = true
				GameState.say("Two hands, two guns. Now the spiders can queue.")      # solo testo: la battuta non ha ancora la clip vocale (come hero_flame)
		"wallet":
			GameState.add_rubles(15)
			GameState.say("MSG_WALLET_FOUND")
	if on_collect.is_valid():
		on_collect.call()
	Sfx.play("pickup")
	if kind == "dd_crate":      # La cassa resta nel mondo, aperta e con il coperchio rialzato (nessuna cancellazione)
		Sfx.play("hinge", -4.0, 0.7)
		for ch in get_children():
			ch.queue_free()
		add_child(_crate_model(amount, true))
		return
	if use_node != null and is_instance_valid(use_node) and kind != "smg_pair":
		use_node.enabled = false
	if kind == "smg_pair":      # La valigetta vuota resta sul tavolo
		_empty()
		return
	queue_free()

## toglie le due armi e l'alone, lascia la valigetta e spegne il comando USE
func _empty() -> void:
	for n in find_children("SmgInMostra*", "Node3D", true, false) + find_children("Alone", "MeshInstance3D", true, false):
		n.queue_free()
	if use_node != null and is_instance_valid(use_node):
		use_node.enabled = false

## Costruisce l'aspetto di ciascun tipo con mesh semplici ma curate.
static func make(kind: String, amount := 8) -> Pickup:
	var p := Pickup.new()
	p.kind = kind
	p.amount = amount
	var glow_col := Color(1, 0.8, 0.4, 0.5)
	match kind:
		"ammo":
			p.add_child(_model("ammo_can"))      # modello proprio (tools/blender/pickup_set.py)
			glow_col = Color(1, 0.75, 0.3, 0.5)
		"health":
			var fab := _model("first_aid_box")      # cassetta di pronto soccorso (tools/blender)
			fab.scale = Vector3.ONE * 0.5
			p.add_child(fab)
			glow_col = Color(1, 0.3, 0.3, 0.5)
		"battery":
			p.add_child(_model("battery_cell"))
			glow_col = Color(1, 0.9, 0.3, 0.5)
		"filter":
			p.add_child(_model("filter_can"))
			glow_col = Color(0.4, 1, 0.5, 0.5)
		"card":
			_box(p, Vector3(0.16, 0.012, 0.1), Vector3.ZERO, Mats.plain(Color(0.15, 0.3, 0.6), 0.4))
			_box(p, Vector3(0.14, 0.014, 0.02), Vector3(0, 0, 0.025), Mats.emissive(Color(0.9, 0.9, 1.0), 0.8))
			glow_col = Color(0.4, 0.6, 1, 0.6)
		"labkey":
			_box(p, Vector3(0.2, 0.014, 0.125), Vector3.ZERO, Mats.plain(Color(0.9, 0.9, 0.88), 0.4))
			_box(p, Vector3(0.2, 0.016, 0.03), Vector3(0, 0, 0.04), Mats.plain(Color(0.75, 0.06, 0.05), 0.4))
			_box(p, Vector3(0.04, 0.018, 0.03), Vector3(-0.06, 0, -0.015), Mats.emissive(Color(1.0, 0.85, 0.3), 1.0))
			glow_col = Color(1, 0.35, 0.3, 0.65)
		"officekey":
			_box(p, Vector3(0.2, 0.014, 0.125), Vector3.ZERO, Mats.plain(Color(0.85, 0.88, 0.92), 0.4))
			_box(p, Vector3(0.2, 0.016, 0.03), Vector3(0, 0, 0.04), Mats.plain(Color(0.1, 0.25, 0.7), 0.4))
			_box(p, Vector3(0.04, 0.018, 0.03), Vector3(-0.06, 0, -0.015), Mats.emissive(Color(0.4, 0.9, 1.0), 1.0))
			glow_col = Color(0.3, 0.6, 1, 0.65)
		"lskey":
			_box(p, Vector3(0.2, 0.014, 0.125), Vector3.ZERO, Mats.plain(Color(0.88, 0.88, 0.85), 0.4))
			_box(p, Vector3(0.2, 0.016, 0.03), Vector3(0, 0, 0.04), Mats.plain(Color(0.1, 0.5, 0.2), 0.4))
			_box(p, Vector3(0.04, 0.018, 0.03), Vector3(-0.06, 0, -0.015), Mats.emissive(Color(0.5, 1.0, 0.5), 1.0))
			glow_col = Color(0.4, 1, 0.5, 0.65)
		"dckey":
			_box(p, Vector3(0.2, 0.014, 0.125), Vector3.ZERO, Mats.plain(Color(0.2, 0.2, 0.22), 0.4))
			_box(p, Vector3(0.2, 0.016, 0.03), Vector3(0, 0, 0.04), Mats.plain(Color(0.9, 0.72, 0.08), 0.4))
			_box(p, Vector3(0.04, 0.018, 0.03), Vector3(-0.06, 0, -0.015), Mats.emissive(Color(1.0, 0.6, 0.2), 1.0))
			glow_col = Color(1, 0.75, 0.25, 0.7)
		"reactorkey":
			_box(p, Vector3(0.2, 0.014, 0.125), Vector3.ZERO, Mats.plain(Color(0.9, 0.9, 0.88), 0.4))
			_box(p, Vector3(0.2, 0.016, 0.03), Vector3(0, 0, 0.04), Mats.plain(Color(0.55, 0.1, 0.65), 0.4))
			_box(p, Vector3(0.04, 0.018, 0.03), Vector3(-0.06, 0, -0.015), Mats.emissive(Color(0.9, 0.5, 1.0), 1.0))
			glow_col = Color(0.8, 0.4, 1, 0.7)
		"dagger":
			var dg_ := Weapons.dagger()      # modello proprio pista C (stesso del viewmodel)
			dg_.scale = Vector3.ONE * 0.9
			dg_.rotation = Vector3(0, PI / 2, 0)
			_layer1(dg_)
			p.add_child(dg_)
			glow_col = Color(0.9, 0.95, 1, 0.55)
		"doublebarrel":
			var db_ := Weapons.double_barrel()
			db_.scale = Vector3.ONE * 0.9
			db_.rotation = Vector3(0, PI / 2, 0)
			_layer1(db_)
			p.add_child(db_)
			glow_col = Color(1, 0.75, 0.3, 0.6)
		"m60":
			var m6 := Weapons.m60()
			m6.scale = Vector3.ONE * 0.7
			m6.rotation = Vector3(0, PI / 2, 0)
			_layer1(m6)
			p.add_child(m6)
			glow_col = Color(1, 0.75, 0.3, 0.7)
		"flamethrower":
			var fl_ := Weapons.flamethrower()
			fl_.scale = Vector3.ONE * 0.8
			fl_.rotation = Vector3(0, PI / 2, 0)
			_layer1(fl_)
			p.add_child(fl_)
			glow_col = Color(1, 0.5, 0.2, 0.7)
		"bugnade":      # Cassetta di granate insetticide (tools/blender/pista_c/bugnade.py)
			p.add_child((load("res://assets/models/pista_c/bugnade_box_pc.glb") as PackedScene).instantiate())
			glow_col = Color(1, 0.25, 0.2, 0.5)
		"ammo40":      # Cassetta di granate (tools/blender/pista_c/launcher.py)
			p.add_child((load("res://assets/models/pista_c/launcher_box_pc.glb") as PackedScene).instantiate())
			glow_col = Color(1, 0.75, 0.3, 0.3)
		"launcher":
			var lg_ := Weapons.launcher()
			var lv_ := Node3D.new()      # coricato di fianco sulla cassa
			lv_.basis = Basis(Vector3.UP, PI / 2.0) * Basis(Vector3.BACK, PI / 2.0)
			lv_.position = Vector3(0.0, 0.035, 0.0)
			lg_.position = Vector3(0.0, 0.0, 0.34)
			lv_.add_child(lg_)
			_layer1(lv_)
			p.add_child(lv_)
			glow_col = Color(1, 0.75, 0.3, 0.3)
		"ammo44":      # Scatola di .44 (modello nostro tools/blender/pista_c/magnum.py)
			var bx := (load("res://assets/models/pista_c/magnum_box_pc.glb") as PackedScene).instantiate() as Node3D
			bx.scale = Vector3.ONE * 1.35
			p.add_child(bx)
			var lb := Label3D.new()
			lb.text = ".44 MAGNUM"
			lb.font_size = 48
			lb.pixel_size = 0.00045
			lb.modulate = Color(0.95, 0.85, 0.6)
			lb.outline_size = 8
			lb.position = Vector3(0, 0.028, 0.0585)
			p.add_child(lb)
			glow_col = Color(1, 0.75, 0.3, 0.35)
		"ammo50":      # Scatola di .50 (modello nostro tools/blender/pista_c/fifty.py)
			var b5 := (load("res://assets/models/pista_c/fifty_box_pc.glb") as PackedScene).instantiate() as Node3D
			b5.scale = Vector3.ONE * 1.35
			p.add_child(b5)
			var l5 := Label3D.new()
			l5.text = ".50 PISTOL"
			l5.font_size = 48
			l5.pixel_size = 0.00045
			l5.modulate = Color(0.95, 0.85, 0.6)
			l5.outline_size = 8
			l5.position = Vector3(0, 0.028, 0.062)
			p.add_child(l5)
			glow_col = Color(1, 0.75, 0.3, 0.35)
		"fifty_pair":      # Le due pistole posate di fianco
			for sy_ in [-1.0, 1.0]:
				var g5 := Weapons.fifty(false, false)
				if g5 != null:
					var pv_ := Node3D.new()
					pv_.basis = Basis(Vector3.UP, PI / 2.0 + sy_ * 0.22) * Basis(Vector3.BACK, sy_ * PI / 2.0)
					pv_.position = Vector3(sy_ * 0.13, 0.025, 0.0)
					g5.position = Vector3(0, 0, 0.165)
					pv_.add_child(g5)
					_layer1(pv_)
					p.add_child(pv_)
			glow_col = Color(1, 0.75, 0.3, 0.4)
		"magnum_pair":
			for sy_ in [-1.0, 1.0]:      # i due revolver di fianco, impugnature in fuori
				var g_ := Weapons.magnum(false, false)
				if g_ != null:
					var pv_ := Node3D.new()
					pv_.basis = Basis(Vector3.UP, PI / 2.0 + sy_ * 0.22) * Basis(Vector3.BACK, sy_ * PI / 2.0)
					pv_.scale = Vector3.ONE
					pv_.position = Vector3(sy_ * 0.13, 0.03, 0.0)
					g_.position = Vector3(0, 0, 0.165)
					pv_.add_child(g_)
					_layer1(pv_)
					p.add_child(pv_)
			glow_col = Color(1, 0.75, 0.3, 0.4)
		"smg_pair":
			var cs_ := (load("res://assets/models/pista_c/smg_case_pc.glb") as PackedScene).instantiate() as Node3D      # valigetta aperta con le due armi sulla gommapiuma
			p.add_child(cs_)
			for sy_ in [-1.0, 1.0]:      # le armi stanno di fianco sulla gommapiuma (caricatore verso il centro), canna lungo +X come nel file della valigetta
				var g_ := Weapons.smg(sy_ > 0.0, false)
				if g_ != null:
					var pv_ := Node3D.new()
					pv_.name = "SmgInMostra%d" % int(sy_ > 0.0)
					pv_.basis = Basis(Vector3.RIGHT, -sy_ * PI / 2.0) * Basis(Vector3.UP, -PI / 2.0)
					pv_.position = Vector3(0.04, 0.083, sy_ * 0.0975)
					pv_.add_child(g_)
					_layer1(pv_)
					cs_.add_child(pv_)
			glow_col = Color(1, 0.75, 0.3, 0.7)
		"fuel":
			var jc := (load("res://assets/models/props/fuel_can.glb" if ResourceLoader.exists("res://assets/models/props/fuel_can.glb") else "res://assets/models/props/jerrycan.glb") as PackedScene).instantiate() as Node3D      # Tanica rossa con scritta FUEL (modello Blender proprio tools/blender/fuel_can.py)
			jc.scale = Vector3.ONE * 0.9
			p.add_child(jc)
			glow_col = Color(1, 0.55, 0.2, 0.6)
		"belt":
			var bx_ := (load("res://assets/models/props/ammo_belt_box.glb") as PackedScene).instantiate() as Node3D if ResourceLoader.exists("res://assets/models/props/ammo_belt_box.glb") else null
			if bx_ != null:
				p.add_child(bx_)
			else:
				_box(p, Vector3(0.28, 0.16, 0.18), Vector3.ZERO, Mats.plain(Color(0.17, 0.2, 0.09), 0.6, 0.3))
			glow_col = Color(1, 0.75, 0.3, 0.6)
		"shotgun":
			var sgn := Weapons.shotgun()
			sgn.scale = Vector3.ONE * 0.9
			sgn.rotation = Vector3(0, PI / 2, 0)
			_layer1(sgn)
			p.add_child(sgn)
			glow_col = Color(1, 0.75, 0.3, 0.6)
		"shells":
			p.add_child(_model("shells_box"))
			glow_col = Color(1, 0.45, 0.3, 0.55)
		"dd_box":      # scatola di cartucce dum dum (tools/blender/pista_c/dumdum.py): cartone grigio-verde con fascia rossa e cartucce a punta d'argento
			var ddm := (load("res://assets/models/pista_c/dd_box_pc.glb") as PackedScene).instantiate() as Node3D
			ddm.scale = Vector3.ONE * 1.7
			p.add_child(ddm)
			glow_col = Color(1, 0.2, 0.15, 0.6)
		"dd_crate":
			p.add_child(_crate_model(amount, false))
			glow_col = Color(1, 0.2, 0.15, 0.45)
		"wallet":
			p.add_child(_model("wallet"))
			glow_col = Color(1, 0.85, 0.3, 0.6)
	if kind.ends_with("key") or kind == "card":
		# chiavi e tessere: ben visibili da lontano. La tessera sta in piedi, piu' grande, ruota sull'asse verticale,
		# galleggia (in _process), ha un alone e una piccola luce puntiforme che la rende leggibile anche al buio.
		#chiave vera in piedi (modello proprio key_*.glb: anello in alto, asta in basso), rotazione lenta sull'asse verticale (in _process)
		var kmap := {"labkey": "key_lab", "officekey": "key_office", "lskey": "key_ls", "dckey": "key_dc", "reactorkey": "key_reactor", "card": "key_mine"}
		for ch in p.get_children():
			p.remove_child(ch)
			ch.queue_free()
		var card := Node3D.new()
		card.name = "Chiave"
		var kp := "res://assets/models/props/%s.glb" % String(kmap.get(kind, "key_lab"))
		card.add_child((load(kp) as PackedScene).instantiate())
		card.scale = Vector3.ONE * 2.4
		p.add_child(card)
		var kl := OmniLight3D.new()
		kl.light_color = Color(glow_col.r, glow_col.g, glow_col.b)
		kl.light_energy = 0.8
		kl.omni_range = 2.6
		kl.shadow_enabled = false
		p.add_child(kl)
	var g := MeshInstance3D.new()
	g.name = "Alone"
	var q := QuadMesh.new()
	q.size = Vector2(0.55, 0.55)
	g.mesh = q
	g.material_override = Mats.glow(glow_col)
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if kind.ends_with("key") or kind == "card":
		q.size = Vector2(0.8, 0.8)
		g.material_override = Mats.glow(Color(glow_col.r, glow_col.g, glow_col.b, 0.9))
	p.add_child(g)
	return p

static func _crate_model(n: int, opened: bool) -> Node3D:
	var m := (load("res://assets/models/pista_c/dd_crate%d%s_pc.glb" % [50 if n >= 50 else 20, "_open" if opened else ""]) as PackedScene).instantiate() as Node3D
	m.scale = Vector3.ONE * 1.8
	return m

static func _model(nm: String) -> Node3D:
	return (load("res://assets/models/props/%s.glb" % nm) as PackedScene).instantiate() as Node3D

static func _layer1(n: Node) -> void:
	if n is VisualInstance3D:
		(n as VisualInstance3D).layers = 1
	for ch in n.get_children():
		_layer1(ch)

static func _box(parent: Node3D, size: Vector3, off: Vector3, mat: Material) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.position = off
	m.material_override = mat
	parent.add_child(m)
