class_name HeroRig
extends Node3D
## Corpo intero dell'eroe (pista H): modello assets/models/pista_h/hero_h*.glb con rig e clip (idle, walk, run, aim, shoot, interact).
## Serve SOLO al riflesso (specchi) e all'ombra: sta sul livello visivo 20, la camera principale non lo vede.
## Torcia a spalla destra (lente = materiale torch_lens): la SpotLight del giocatore parte da li' (vedi HERO_POS).
## Arma in mano: BoneAttachment3D sul bone "weapon" (telaio dell'arma, cotto nelle clip), mesh dalle stesse funzioni di Weapons.
const HERO_LAYER_BIT := 1 << 19
const SCALE := 0.955                         # il modello e' alto 1,78 m a occhi 1,67: scalato per avere gli occhi a 1,6 m (EYE del giocatore)
const HERO_POS := Vector3(0.023, 0.003, 0.088)   # allinea la lente della torcia a spalla con la SpotLight del giocatore (0.2,-0.16,-0.1 rispetto alla camera) con 3 cm di scarto
const WALK_V := 1.2
const RUN_V := 2.9

var model: Node3D
var skel: Skeleton3D
var ap: AnimationPlayer
var look: SkeletonModifier3D
var att: BoneAttachment3D
var att_l: BoneAttachment3D      # Mano sinistra (seconda SMG)
var smg_left: Node3D
var mag_left: Node3D      # Secondo revolver
var fifty_left: Node3D      # Seconda pistola .50
var smg_left_origin := Vector3(0.0, 0.05, -0.02)      # posizione della SMG sinistra rispetto alla mano sinistra, assi del giocatore: destra, su, indietro (DAX_SMGL="x,y,z" per tararla in prova)
var weapon_nodes: Dictionary = {}
var cur_weapon := -1
var lens_mats: Array[StandardMaterial3D] = []
var state := ""
var aim_t := 0.0
var once_t := 0.0
var prev_cd := 0.0
var pitch := 0.0
var player: CharacterBody3D
var test_v := -1.0           # solo prova: velocita' imposta dal pilota di prova (DAX_HERO_TEST)
var test_t := 0.0
var test_mirror: Node3D
var test_floor_off := 0.0

## ALTA se il livello grafico e' alto (DAXFX forza il livello nelle prove), altrimenti MEDIA
static func _model_path() -> String:
	var tier: int = int(OS.get_environment("DAXFX")) if OS.has_environment("DAXFX") else RenderFx.current
	return "res://assets/models/pista_h/hero_h.glb" if tier >= 2 else "res://assets/models/pista_h/hero_h_med.glb"

## materiale che scarta ogni pixel (ne' vista ne' ombra): serve a nascondere le superfici della torcia nel modello dell'eroe
static func _hidden_mat() -> StandardMaterial3D:
	var h := StandardMaterial3D.new()
	h.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	h.alpha_scissor_threshold = 0.5
	h.albedo_color = Color(1, 1, 1, 0)
	return h

func setup(pl: CharacterBody3D) -> bool:
	player = pl
	if OS.has_environment("DAX_NOHERO"):      # solo prova di peso: senza corpo (stessa scena e stesso pilota di prova)
		return true
	var path := _model_path()
	if not ResourceLoader.exists(path):
		return false
	model = (load(path) as PackedScene).instantiate() as Node3D
	model.name = "EroeModello"
	model.rotation.y = PI
	model.position = HERO_POS
	model.scale = Vector3.ONE * SCALE
	pl.add_child(model)
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		m.layers = HERO_LAYER_BIT
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		m.extra_cull_margin = 1.0
		for i in m.mesh.get_surface_count():
			var sm := m.mesh.surface_get_material(i)
			if sm != null and sm.resource_name in ["torch_lens", "torch_body"] and OS.get_environment("DAX_SHOWTORCH") != "1":      # La torcia sul corpo dell'eroe non si vede (neanche in specchi, ombra e foto); il fascio e' della SpotLight del giocatore
				m.set_surface_override_material(i, _hidden_mat())
	skel = model.find_child("Skeleton3D", true, false) as Skeleton3D
	ap = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap != null:
		for n in ["idle", "walk", "run", "aim", "idle1", "walk1", "run1", "aim1"]:
			if ap.has_animation(n):
				ap.get_animation(n).loop_mode = Animation.LOOP_LINEAR
		for n in ["shoot", "interact", "shoot1", "jump", "reload"]:
			if ap.has_animation(n):
				ap.get_animation(n).loop_mode = Animation.LOOP_NONE
		ap.play("idle")
	if skel != null:
		att = BoneAttachment3D.new()
		att.name = "ArmaAttacco"
		att.bone_name = "weapon"
		skel.add_child(att)
		att_l = BoneAttachment3D.new()
		att_l.name = "ArmaAttaccoSx"
		att_l.bone_name = "hand_L"
		skel.add_child(att_l)
		look = HeroLook.new()
		look.name = "HeroLook"
		skel.add_child(look)
		(look as HeroLook).rig = self
	GameState.weapon_changed.connect(_on_weapon)
	_on_weapon()
	return true

## posa della SMG sinistra nel riferimento dell'osso hand_L (da tarare a vista nello specchio, DAX_HERO_TEST=aim)
const SMG_LEFT_XF := Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)) * 1.35, Vector3(0.0, 0.0, 0.0))      # solo l'origine conta (la posizione vera e smg_left_origin); l'orientamento si ricalcola ogni frame in step()

## /CD e CE: le armi lunghe attraversavano busto e zaino. Per ognuna: scala e pose, porto e mira/sparo (e ricarica, se
## serve una posa sua), come [avanti, su, di lato, imbardata, beccheggio] (metri e gradi; rotazione attorno alla presa sinistra) rispetto
## alla posa delle clip. L'arma si inclina col petto e le mani la seguono (HeroLook: IK del braccio), cosi' la presa resta quella delle
## clip. Valori misurati sulle pose delle clip (punti dell'arma dentro il corpo senza braccia, portata delle braccia): se cambiano clip
## o modelli vanno rimisurati.
const LONG_HOLD := {
	GameState.Weapon.RIFLE: {"scale": 1.2, "carry": [0.0, 0.04, 0.0, 24.0, -6.0], "aim": [0.0, -0.025, 0.0, 4.0, 0.0]},
	GameState.Weapon.SHOTGUN: {"scale": 1.0, "carry": [-0.02, 0.033, 0.0, 28.0, -4.0], "aim": [0.0, 0.04, 0.01, 8.0, 0.0]},
	GameState.Weapon.DOUBLE: {"scale": 1.15, "carry": [0.0, 0.019, 0.02, 28.0, -2.0], "aim": [-0.01, 0.0, 0.0, 4.0, 0.0]},
	GameState.Weapon.M60: {"scale": 1.1, "carry": [0.006, 0.11, 0.0, 31.0, 0.0], "aim": [0.0, -0.02, 0.0, 7.5, 0.0], "reload": [0.03, 0.096, 0.0, 34.0, -2.0]},
	GameState.Weapon.LAUNCHER: {"scale": 1.1, "carry": [0.0, 0.07, 0.0, 26.0, -2.0], "aim": [0.0, 0.0, 0.0, 4.0, 0.0]},
	GameState.Weapon.FLAME: {"scale": 1.2, "carry": [0.0, 0.055, 0.0, 24.0, 0.0], "aim": [0.0, -0.015, 0.0, 0.0, 0.0]},
}
var hold_at: Dictionary = {}      # arma -> posizione del modello dentro il suo holder (Weapons._external)
var hold_aim := 0.0               # 0 = porto, 1 = mira/sparo
var hold_rl := 0.0                # 1 = clip di ricarica
var grip_on := false              # true con un'arma lunga in mano
var grip_move := Transform3D()    # spostamento dell'arma rispetto alla posa delle clip, nel telaio dell'osso "weapon"

## mette l'arma lunga in mano nella posa giusta per la clip in corso (chiamata a ogni frame da step, dopo la scelta della clip)
func _hold(delta: float) -> void:
	var holder := weapon_nodes.get(cur_weapon) as Node3D
	grip_on = holder != null and hold_at.has(cur_weapon)
	if not grip_on:
		return
	var h: Dictionary = LONG_HOLD[cur_weapon]
	hold_aim = move_toward(hold_aim, 1.0 if (state.begins_with("aim") or state.begins_with("shoot")) else 0.0, delta * 5.0)
	hold_rl = move_toward(hold_rl, 1.0 if state == "reload" else 0.0, delta * 5.0)
	var rl: Array = h.get("reload", h["carry"])
	var v: Array[float] = []
	for i in 5:
		v.append(lerpf(lerpf(h["carry"][i], h["aim"][i], hold_aim), rl[i], hold_rl))
	var rot := Basis(Vector3(0, 0, 1), deg_to_rad(v[3])) * Basis(Vector3(1, 0, 0), deg_to_rad(v[4]))
	var piv := Vector3(0.0, -0.215, -0.06)      # presa sinistra (GRIP_L di hero_h.py)
	var off := Vector3(v[2], -v[0], v[1])
	grip_move = Transform3D(rot, piv + rot * (off - piv))
	var b := Basis(Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)) * float(h["scale"])
	holder.transform = grip_move * Transform3D(b, -(b * (hold_at[cur_weapon] as Vector3)))

func _make_weapon(w: int) -> Node3D:
	var n: Node3D = null
	match w:
		GameState.Weapon.RIFLE: n = Weapons.rifle()
		GameState.Weapon.PISTOL: n = Weapons.pistol()
		GameState.Weapon.SHOTGUN: n = Weapons.shotgun()
		GameState.Weapon.DOUBLE: n = Weapons.double_barrel()
		GameState.Weapon.DAGGER: n = Weapons.dagger()
		GameState.Weapon.M60: n = Weapons.m60()
		GameState.Weapon.FLAME: n = Weapons.flamethrower()
		GameState.Weapon.SMG: n = Weapons.smg(false, false)      # SMG destra (la sinistra e' creata in _on_weapon)
		GameState.Weapon.LAUNCHER: n = Weapons.launcher()
		GameState.Weapon.MAGNUM: n = Weapons.magnum(false, false)      # Revolver destro (il sinistro in _on_weapon)
		GameState.Weapon.FIFTY: n = Weapons.fifty(false, false)
	if n == null:
		return null
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).layers = HERO_LAYER_BIT
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for c in n.find_children("*", "Light3D", true, false):
		c.queue_free()
	var holder := Node3D.new()
	holder.add_child(n)
	# telaio arma del rig: canna lungo -Y del bone, su +Z, destra -X; le armi del gioco hanno la canna su -Z e su +Y
	holder.basis = Basis(Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)) * 1.35
	holder.position = Vector3(0, 0.0, 0.0)
	# Armi lunghe, l'origine del file Blender (zona dell'impugnatura, dove le prese GRIP_R/GRIP_L di hero_h.py mettono le mani) deve stare sull'origine del bone "weapon";
	# Weapons._external sposta invece il modello col calcio all'origine (viewmodel): senza questa correzione il fucile resta ~0,5 m avanti alle mani, e inclinandosi (ricarica, salto) si stacca ancora di piu'
	if w != GameState.Weapon.PISTOL and w != GameState.Weapon.DAGGER and w != GameState.Weapon.SMG and w != GameState.Weapon.MAGNUM and w != GameState.Weapon.FIFTY and n.get_child_count() > 0 and n.get_child(0).has_meta("pc_model"):
		holder.position = -(holder.basis * (n.get_child(0) as Node3D).position)
	if LONG_HOLD.has(w) and n.get_child_count() > 0 and n.get_child(0).has_meta("pc_model"):      # Posa propria, applicata da _hold
		hold_at[w] = (n.get_child(0) as Node3D).position
	# una mano sola: il manico va nel palmo destro (presa GRIP_R di hero_h.py, telaio del bone "weapon")
	if w == GameState.Weapon.PISTOL or w == GameState.Weapon.SMG or w == GameState.Weapon.MAGNUM or w == GameState.Weapon.FIFTY:
		holder.position = Vector3(-0.045, 0.085, 0.015)
	elif w == GameState.Weapon.DAGGER:
		holder.position = Vector3(-0.005, 0.193, -0.053)
	return holder

func _one_hand() -> bool:
	return GameState.weapon == GameState.Weapon.PISTOL or GameState.weapon == GameState.Weapon.DAGGER or GameState.weapon == GameState.Weapon.SMG or GameState.weapon == GameState.Weapon.MAGNUM or GameState.weapon == GameState.Weapon.FIFTY

func _anim(n: String) -> String:
	if _one_hand() and ap != null and ap.has_animation(n + "1"):
		return n + "1"
	return n

func _on_weapon() -> void:
	if att == null:
		return
	var w: int = GameState.weapon
	if cur_weapon >= 0 and weapon_nodes.has(cur_weapon):
		(weapon_nodes[cur_weapon] as Node3D).visible = false
	if not weapon_nodes.has(w):
		var h := _make_weapon(w)
		weapon_nodes[w] = h
		if h != null:
			att.add_child(h)
	cur_weapon = w
	_hold(10.0)
	if weapon_nodes[w] != null:
		(weapon_nodes[w] as Node3D).visible = true
	if att_l != null:      # La seconda SMG sta nella mano sinistra (solo con la coppia in mano)
		if smg_left == null:
			var gl := Weapons.smg(false, false)      # non specchiata: lo specchio capovolgeva le facce (arma pallida)
			if gl != null:
				for mi in gl.find_children("*", "MeshInstance3D", true, false):
					(mi as MeshInstance3D).layers = HERO_LAYER_BIT
					(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				smg_left = Node3D.new()
				smg_left.add_child(gl)
				var sl := SMG_LEFT_XF
				var ovl := OS.get_environment("DAX_SMGL").split(",")      # solo prova: "x,y,z" posizione rispetto alla mano sinistra (destra, su, indietro)
				if ovl.size() >= 3:
					sl.origin = Vector3(float(ovl[0]), float(ovl[1]), float(ovl[2]))
				smg_left_origin = sl.origin
				smg_left.transform = sl
				att_l.add_child(smg_left)
		if smg_left != null:
			smg_left.visible = w == GameState.Weapon.SMG
		if w == GameState.Weapon.MAGNUM and mag_left == null:
			var gm := Weapons.magnum(false, false)
			if gm != null:
				for mi in gm.find_children("*", "MeshInstance3D", true, false):
					(mi as MeshInstance3D).layers = HERO_LAYER_BIT
					(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				mag_left = Node3D.new()
				mag_left.add_child(gm)
				att_l.add_child(mag_left)
		if mag_left != null:
			mag_left.visible = w == GameState.Weapon.MAGNUM
		if w == GameState.Weapon.FIFTY and fifty_left == null:
			var g5 := Weapons.fifty(false, false)
			if g5 != null:
				for mi in g5.find_children("*", "MeshInstance3D", true, false):
					(mi as MeshInstance3D).layers = HERO_LAYER_BIT
					(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				fifty_left = Node3D.new()
				fifty_left.add_child(g5)
				att_l.add_child(fifty_left)
		if fifty_left != null:
			fifty_left.visible = w == GameState.Weapon.FIFTY

func on_interact() -> void:
	_play("interact", 0.12, 1.0)
	once_t = 1.1

func _play(n: String, blend: float, speed: float) -> void:
	if ap == null or not ap.has_animation(n):
		return
	if state != n:
		state = n
		ap.play(n, blend, speed)
	ap.speed_scale = speed

## chiamata dal giocatore a ogni frame
func step(delta: float, pitch_in: float) -> void:
	if player == null:
		return
	pitch = pitch_in
	if smg_left != null and smg_left.visible and weapon_nodes.get(GameState.Weapon.SMG) != null:      # (tara BB): la mano sinistra pende, ma la SMG sinistra deve guardare avanti come la destra: stesso orientamento, posizione ancorata alla mano
		smg_left.global_basis = (weapon_nodes[GameState.Weapon.SMG] as Node3D).global_basis
		smg_left.global_position = att_l.global_position + (player as Node3D).global_basis * smg_left_origin
	if mag_left != null and mag_left.visible and weapon_nodes.get(GameState.Weapon.MAGNUM) != null:      # Come la SMG sinistra
		mag_left.global_basis = (weapon_nodes[GameState.Weapon.MAGNUM] as Node3D).global_basis
		mag_left.global_position = att_l.global_position + (player as Node3D).global_basis * smg_left_origin
	if fifty_left != null and fifty_left.visible and weapon_nodes.get(GameState.Weapon.FIFTY) != null:
		fifty_left.global_basis = (weapon_nodes[GameState.Weapon.FIFTY] as Node3D).global_basis
		fifty_left.global_position = att_l.global_position + (player as Node3D).global_basis * smg_left_origin
	if OS.has_environment("DAX_HERO_TEST"):
		_test_drive(delta)
	if OS.has_environment("DAX_INTRO_TEST") and not test_scene_done:      # prova: apre la scena intro di main.gd (3D) e la fotografa
		test_scene_done = true
		_test_intro()
	if OS.has_environment("DAX_SCENE_TEST") and not test_scene_done:
		test_scene_done = true
		_test_final()
	if ap == null:
		return
	# visibile (e animato) solo se c'e' uno specchio vicino; senza il gruppo "mirror" resta visibile (specchi vecchi)
	var want := true
	if get_tree().has_group("mirror"):
		want = false
		for m in get_tree().get_nodes_in_group("mirror"):
			if (m as Node3D).global_position.distance_to(player.global_position) < 9.0:
				want = true
				break
	if model.visible != want:
		model.visible = want
		if ap != null:
			ap.active = want
	if not want:
		return
	# spari: la cooldown del giocatore salta in alto quando si spara
	var cd: float = player.get("cooldown")
	if cd > prev_cd + 0.05:
		aim_t = 1.1
		once_t = 0.0
		if ap.has_animation("shoot"):
			state = _anim("shoot")
			ap.play(state, 0.04, 1.0)
			once_t = 0.45
	prev_cd = cd
	aim_t = maxf(0.0, aim_t - delta)
	_hold(delta)      # usa la clip scelta nel frame precedente: un frame di ritardo, coperto dalla transizione
	if once_t > 0.0:
		once_t -= delta
		return
	if test_v < 0.0 and ap.has_animation("jump") and not player.is_on_floor():      # Clip salto (una volta sola, tenuta a fine clip)
		_play("jump", 0.08, 1.0)
		return
	if GameState.reloading and not _one_hand() and ap.has_animation("reload"):      # Clip ricarica per le armi lunghe
		_play("reload", 0.12, 1.0)
		return
	var v := Vector2(player.velocity.x, player.velocity.z).length() if test_v < 0.0 else test_v
	if v > 1.9:
		_play(_anim("run"), 0.2, clampf(v / RUN_V, 0.6, 1.4))
	elif v > 0.3:
		_play(_anim("walk"), 0.2, clampf(v / WALK_V, 0.6, 1.6))
	elif aim_t > 0.0:
		_play(_anim("aim"), 0.12, 1.0)
	else:
		_play(_anim("idle"), 0.25, 1.0)
	var on: bool = GameState.torch_on and GameState.battery > 0.0
	for lm in lens_mats:
		lm.emission_energy_multiplier = 4.0 if on else 0.0


## aggiunge l'inclinazione della testa/busto al passaggio della camera, dopo l'animazione
class HeroLook extends SkeletonModifier3D:
	var rig: HeroRig
	func _process_modification() -> void:
		var sk := get_skeleton()
		if sk == null or rig == null:
			return
		var p: float = clampf(rig.pitch, -1.2, 1.2)
		var ic := sk.find_bone("chest")
		var chest0 := sk.get_bone_global_pose(ic) if rig.grip_on and ic >= 0 else Transform3D()
		for pair in [["spine", 0.25], ["chest", 0.25], ["neck", 0.2], ["head", 0.3]]:
			var i := sk.find_bone(pair[0])
			if i < 0 and pair[0] == "head":      # nel glb la mesh della testa si chiama "head": l'importatore di Godot rinomina l'osso in "head_2"
				i = sk.find_bone("head_2")
			if i < 0:
				continue
			var rest_g := sk.get_bone_global_rest(i).basis
			var rw := Basis(Vector3.RIGHT, -p * float(pair[1]))
			var q := (rest_g.inverse() * rw * rest_g).get_rotation_quaternion()
			sk.set_bone_pose_rotation(i, sk.get_bone_pose_rotation(i) * q)
		if rig.grip_on:
			# L'arma lunga (osso figlio di root) si inclina col petto, cosi' guardando in basso la testa non ci finisce dentro e in alto le mani ci arrivano
			var iw := sk.find_bone("weapon")
			if iw >= 0 and ic >= 0:
				sk.set_bone_global_pose(iw, sk.get_bone_global_pose(ic) * chest0.affine_inverse() * sk.get_bone_global_pose(iw))
			_follow_grip(sk, "R", Vector3(-0.065, 0.105, -0.021))
			_follow_grip(sk, "L", Vector3(0.027, -0.123, -0.072))

	## Porta la mano sull'arma spostata (IK a due ossa). grip = polso sulla presa nel telaio dell'arma (clip idle):
	## la mano che se ne allontana (ricarica alla cintura, mano tesa per interagire) resta dove la mette la clip.
	func _follow_grip(sk: Skeleton3D, side: String, grip: Vector3) -> void:
		var iw := sk.find_bone("weapon")
		var iu := sk.find_bone("upperarm_" + side)
		var ifa := sk.find_bone("forearm_" + side)
		var ih := sk.find_bone("hand_" + side)
		if iw < 0 or iu < 0 or ifa < 0 or ih < 0:
			return
		var wg := sk.get_bone_global_pose(iw)
		var hand := sk.get_bone_global_pose(ih)
		var k := 1.0 - smoothstep(0.07, 0.22, (wg.affine_inverse() * hand.origin).distance_to(grip))
		if k <= 0.0:
			return
		var goal := hand.interpolate_with(wg * rig.grip_move * wg.affine_inverse() * hand, k)
		var up := sk.get_bone_global_pose(iu)
		var fore := sk.get_bone_global_pose(ifa)
		var a := up.origin
		var b := fore.origin
		var c := hand.origin
		var l1 := a.distance_to(b)
		var l2 := b.distance_to(c)
		var axis := (a - b).cross(c - b)
		if axis.length() < 0.00001:
			return
		var d := clampf(a.distance_to(goal.origin), absf(l1 - l2) + 0.001, l1 + l2 - 0.001)
		var elbow := acos(clampf((l1 * l1 + l2 * l2 - d * d) / (2.0 * l1 * l2), -1.0, 1.0))
		var q1 := Basis(axis.normalized(), elbow - (a - b).angle_to(c - b))
		var c1 := b + q1 * (c - b)
		var q2 := Basis(Quaternion((c1 - a).normalized(), (goal.origin - a).normalized()))
		sk.set_bone_global_pose(iu, Transform3D(q2 * up.basis, a))
		sk.set_bone_global_pose(ifa, Transform3D(q2 * q1 * fore.basis, a + q2 * (b - a)))
		sk.set_bone_global_pose(ih, Transform3D(goal.basis, a + q2 * (c1 - a)))


## prova a schermo: DAX_HERO_TEST=idle,walk,run,aim,shoot,interact (sequenza, 6 s l'una) e DAX_HERO_SHOTS=cartella: salva le foto da solo
const TEST_SEG := 6.0
var test_shot_n := 0
var test_scene_done := false
func _test_drive(delta: float) -> void:
	test_t += delta
	if int(test_t * 2.0) != int((test_t - delta) * 2.0) and model != null:
		print("DAXHERO t=%.1f vis=%s ap=%s st=%s v=%.1f mir=%d" % [test_t, str(model.visible), str(ap != null and ap.is_playing()), state, test_v, player.get_tree().get_nodes_in_group("mirror").size()])
	if test_mirror == null or not is_instance_valid(test_mirror):
		var old: Node3D = null
		for m in player.get_tree().get_nodes_in_group("mirror"):
			if (m as Mirror).size.x > 3.0 and m != test_mirror:      # lo specchio largo dei bagni
				old = (m as Mirror)
		if old == null:
			return
		test_mirror = Node3D.new()      # specchio di prova a figura intera davanti a quello dei bagni (solo con DAX_HERO_TEST)
		old.get_parent().get_parent().add_child(test_mirror)
		test_mirror.global_transform = Transform3D(old.global_basis, old.global_position + old.global_basis.z * 1.0)
		var msz := Vector2(3.6, 2.1)
		if OS.has_environment("DAX_HERO_MIRSIZE"):      # prova: specchio piu' piccolo = piu' pixel per metro (primi piani)
			var ms := OS.get_environment("DAX_HERO_MIRSIZE").split(",")
			msz = Vector2(float(ms[0]), float(ms[1]))
		var big := Mirror.make(msz, 12.0)
		test_mirror.add_child(big)
		test_floor_off = old.global_position.y - player.global_position.y
		return
	test_mirror.global_position.y = player.global_position.y + (float(OS.get_environment("DAX_HERO_MIRY")) if OS.has_environment("DAX_HERO_MIRY") else 1.05)
	if OS.has_environment("DAX_HERO_YAW") and model != null:      # prova: eroe di tre quarti/profilo nello specchio
		model.rotation.y = PI + float(OS.get_environment("DAX_HERO_YAW"))
	var modes := OS.get_environment("DAX_HERO_TEST").split(",")
	var tt := test_t - 4.0
	if tt < 0.0:
		return
	var si := int(tt / TEST_SEG)
	if si >= modes.size():
		if OS.has_environment("DAX_HERO_SHOTS"):
			player.get_tree().quit()
		return
	var mode: String = modes[si]
	if OS.has_environment("DAX_HERO_WPN") and int(GameState.weapon) != int(OS.get_environment("DAX_HERO_WPN")):
		GameState.weapon = int(OS.get_environment("DAX_HERO_WPN"))
		GameState.weapon_changed.emit()
	var lt := tt - float(si) * TEST_SEG
	var th := test_mirror.global_basis.get_euler().y
	var spd := 0.0
	if mode == "walk":
		spd = 1.2
	elif mode == "run":
		spd = 2.9
	var dist := maxf(1.75, (4.0 if mode == "walk" else 4.2) - spd * lt) if spd > 0.0 else 2.0
	var near := mode.length() == 2 and mode.begins_with("n")      # n0..n6: arma N in posa di mira, primo piano nello specchio
	if mode == "jump" or mode == "reload":
		dist = 1.15      # prova: figura piu' grande nel riflesso
	if mode == "face":
		dist = 0.62
	elif near:
		dist = 1.05
	var pos := test_mirror.global_position + test_mirror.global_basis.z * dist
	pos.y = player.global_position.y
	player.global_position = pos
	player.velocity = Vector3.ZERO
	player.set("yaw", th)
	test_v = spd if dist > 1.76 else 0.0
	if near:
		aim_t = 1.0
		if int(GameState.weapon) != int(mode.substr(1)):
			GameState.weapon = int(mode.substr(1))
			GameState.weapon_changed.emit()
	if mode.length() == 2 and mode.begins_with("w"):      # w0..w6: arma in mano (GameState.Weapon) in posa di mira
		aim_t = 1.0
		if int(GameState.weapon) != int(mode.substr(1)):
			GameState.weapon = int(mode.substr(1))
			GameState.weapon_changed.emit()
	if mode == "aim" or mode == "shoot":
		aim_t = 1.0
	if OS.has_environment("DAX_HERO_PITCH"):      # prova: sguardo del corpo in basso (negativo) o in alto, in radianti; la camera non cambia
		pitch = float(OS.get_environment("DAX_HERO_PITCH"))
	if mode == "jump" and ap != null and ap.has_animation("jump") and fmod(lt, 3.0) < delta:      # prova: salto ogni 3 s
		state = "jump"
		ap.play("jump", 0.08, 1.0)
		once_t = 2.0
	if mode == "reload":      # prova: ricarica vera per le armi lunghe (clip "reload" scelta da step)
		GameState.reloading = true
	if mode == "shoot" and fmod(lt, 1.2) < delta:
		state = _anim("shoot")
		ap.play(state, 0.04, 1.0)
		once_t = 0.45
	if mode == "interact" and fmod(lt, 2.5) < delta:
		on_interact()
	if OS.has_environment("DAX_HERO_SHOTS"):
		var times := [0.7, 1.4, 2.1, 3.0] if spd > 0.0 else [1.0, 1.6, 2.2, 3.2]
		if mode == "jump":
			times = [0.2, 0.5, 0.8, 1.2]
		elif mode == "reload":
			times = [0.5, 1.5, 2.5, 4.0]
		for k in times.size():
			var key := si * 10 + k
			if lt >= times[k] and key > test_shot_n:
				test_shot_n = key
				var img := player.get_viewport().get_texture().get_image()
				img.save_png("%s/%s_%d.png" % [OS.get_environment("DAX_HERO_SHOTS"), mode, k])

## modello dell'eroe per le scene fuori dal gioco (menu, finale): stesso glb, clip "aim" in ciclo, livello normale (visibile alla camera)
static func display_model(anim := "aim") -> Node3D:
	var path := _model_path()
	if not ResourceLoader.exists(path):
		return null
	var m := (load(path) as PackedScene).instantiate() as Node3D
	var ap := m.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap != null and ap.has_animation(anim):
		ap.get_animation(anim).loop_mode = Animation.LOOP_LINEAR
		ap.play(anim)
	return m


func _test_intro() -> void:
	var tree := player.get_tree()
	var layer := CanvasLayer.new()
	layer.layer = 60
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	tree.root.add_child(layer)
	tree.current_scene._intro(layer)
	for t in [8.0, 17.0, 21.0]:
		tree.create_timer(t, true).timeout.connect(func():
			var img := player.get_viewport().get_texture().get_image()
			img.save_png("%s/intro_%d.png" % [OS.get_environment("DAX_INTRO_TEST"), int(t)])
			if t > 20.0:
				tree.quit())

## prova a schermo della scena finale (DAX_SCENE_TEST=cartella): costruisce FinalScene e salva alcune foto a tempi diversi
func _test_final() -> void:
	var fsc := FinalScene.new()
	player.get_tree().root.add_child(fsc)
	fsc.light = 1.0
	await player.get_tree().create_timer(2.0).timeout
	var n := 0
	for ft in [4.0, 9.0, 14.0, 20.0]:
		fsc.t = ft
		await player.get_tree().create_timer(0.8).timeout
		player.get_viewport().get_texture().get_image().save_png("%s/final_%d.png" % [OS.get_environment("DAX_SCENE_TEST"), n])
		n += 1
	player.get_tree().quit()
