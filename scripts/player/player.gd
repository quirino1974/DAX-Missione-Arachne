extends CharacterBody3D
## Giocatore in prima persona: movimento su mesh con collisioni vere, sguardo, torcia con batteria,
## fucile e pistola con sparo hitscan, interazione con oggetti e raccolta utility.

const Desktop = preload("res://scripts/ui/desktop.gd")
const SPEED := 2.9
const EYE := 1.6
const RUN_K := 1.45      # corsa: pollice oltre l'anello del joystick, in avanti
const AimAssist := preload("res://scripts/player/aim_assist.gd")
const VisSmooth := preload("res://scripts/world/vis_smooth.gd")
const Unstick := preload("res://scripts/player/unstick.gd")
var smooth: Node

var hud: Control
var cam: Camera3D
var head: Node3D
var torch: SpotLight3D
var halo: SpotLight3D
var fill: OmniLight3D
var viewmodel: Node3D
var vm_rifle: Node3D
var vm_pistol: Node3D
var muzzle: Node3D
var muzzle_light: OmniLight3D
var muzzle_sparks: CPUParticles3D
var muzzle_flash: MeshInstance3D
var yaw := 0.0
var pitch := 0.0
var cooldown := 0.0
var reload_t := 0.0
var recoil := 0.0
var bob_t := 0.0
var flicker_t := 0.0
var current_interact: Interactable = null
var last_safe := Vector3.ZERO
var safe_timer := 0.0
var holes: Array[Node3D] = []
var noise := FastNoiseLite.new()
var t_acc := 0.0
var input_enabled := true
var shake_amt := 0.0
var scare_t := 0.0

## modello 3D dell'eroe (tools/blender/hero.py): invisibile in prima persona, proietta l'ombra della torcia e serve da base per il riflesso negli specchi; sta un po' dietro la camera
var hero_body: Node3D
var hero_rig: HeroRig
func _build_hero_body() -> void:
	hero_rig = HeroRig.new()
	hero_rig.name = "EroeRig"
	add_child(hero_rig)
	if not hero_rig.setup(self):
		hero_rig.queue_free()
		hero_rig = null
		return
	hero_body = hero_rig.model
	cam.cull_mask = 0xFFFFF & ~(1 << 19)      # il corpo sta sul livello 20: la camera principale non lo vede, quella degli specchi si

func _ready() -> void:
	add_to_group("player")
	floor_max_angle = deg_to_rad(52)
	floor_snap_length = 0.6
	floor_constant_speed = true
	floor_stop_on_slope = true
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = 1.7
	cs.shape = cap
	cs.position.y = 0.85
	add_child(cs)
	head = Node3D.new()
	head.position.y = EYE
	add_child(head)
	cam = Camera3D.new()
	cam.fov = 76
	cam.near = 0.05
	cam.far = 90
	head.add_child(cam)
	_build_hero_body()
	_build_torch()
	_build_viewmodel()
	_build_dust()
	noise.frequency = 1.0
	GameState.weapon_changed.connect(_on_weapon_changed)
	last_safe = global_position
	smooth = VisSmooth.attach(self, [head, hero_rig], false)      # Visuale e corpo senza scatti fra un passo di fisica e l'altro

func _build_torch() -> void:
	torch = SpotLight3D.new()
	torch.light_color = Color(1.0, 0.93, 0.82)
	torch.light_energy = 7.0
	torch.spot_range = 22.0
	torch.spot_angle = 34.0
	torch.spot_angle_attenuation = 1.6
	torch.spot_attenuation = 1.1
	torch.shadow_enabled = not GameState.flags.has("notorchshadow")
	torch.light_cull_mask = 0xFFFFF & ~(1 << 19)      # il corpo dell'eroe (livello 20) non fa ombra alla torcia che parte dalla sua spalla
	torch.shadow_blur = 1.5
	torch.shadow_bias = 0.03
	torch.position = Vector3(0.2, -0.16, -0.1)
	cam.add_child(torch)
	# alone largo e morbido: toglie il bordo netto del cono
	halo = SpotLight3D.new()
	halo.light_color = Color(1.0, 0.85, 0.65)
	halo.light_energy = 1.4
	halo.spot_range = 11.0
	halo.spot_angle = 68.0
	halo.spot_angle_attenuation = 2.8
	halo.spot_attenuation = 1.4
	halo.shadow_enabled = false
	halo.position = Vector3(0.2, -0.16, -0.1)
	cam.add_child(halo)
	fill = OmniLight3D.new()
	fill.light_color = Color(1.0, 0.8, 0.6)
	fill.light_energy = 0.25
	fill.omni_range = 4.5
	fill.shadow_enabled = false
	cam.add_child(fill)
	for l in [torch, halo, fill]:
		l.light_cull_mask = 0xFFFFF & ~2   # niente luce sulla arma in mano (ha la sua)
	var vl := OmniLight3D.new()
	vl.light_color = Color(1.0, 0.9, 0.75)
	vl.light_energy = 1.3
	vl.omni_range = 2.5
	vl.light_cull_mask = 2
	vl.position = Vector3(0.0, 0.25, 0.35)
	cam.add_child(vl)

func _build_viewmodel() -> void:
	viewmodel = Node3D.new()
	viewmodel.position = Vector3(0.32, -0.28, 0.14)
	viewmodel.rotation.y = 0.22       # canna inclinata di pochi gradi verso il mirino
	viewmodel.scale = Vector3.ONE * 1.35
	cam.add_child(viewmodel)
	vm_rifle = Weapons.rifle()
	vm_pistol = Weapons.pistol()
	vm_shotgun = Weapons.shotgun()
	viewmodel.add_child(vm_shotgun)
	vm_double = Weapons.double_barrel()
	viewmodel.add_child(vm_double)
	vm_m60 = Weapons.m60()
	viewmodel.add_child(vm_m60)
	vm_flame = Weapons.flamethrower_vm()      # Posa in spazio camera, mani visibili
	viewmodel.add_child(vm_flame)
	vm_dagger = Weapons.dagger()
	viewmodel.add_child(vm_dagger)
	vm_launcher = Weapons.launcher()
	viewmodel.add_child(vm_launcher)
	var ovp := OS.get_environment("DAX_SMGPOSE")      # solo prova: "x,y,z,imbardata" della SMG destra nello spazio del viewmodel
	if ovp != "":
		var op := ovp.split(",")
		smg_pose = Vector3(float(op[0]), float(op[1]), float(op[2]))
		if op.size() > 3:
			smg_yaw = float(op[3])
	vm_smg_r = Weapons.smg(false)      # Coppia di SMG, una per mano
	vm_smg_l = Weapons.smg(true)
	if vm_smg_r == null:
		vm_smg_r = Node3D.new()
	if vm_smg_l == null:
		vm_smg_l = Node3D.new()
	viewmodel.add_child(vm_smg_r)
	viewmodel.add_child(vm_smg_l)
	vm_mag_r = Weapons.magnum(false)      # Due revolver .44, uno per mano
	vm_mag_l = Weapons.magnum(true)
	if vm_mag_r == null:
		vm_mag_r = Node3D.new()
	if vm_mag_l == null:
		vm_mag_l = Node3D.new()
	viewmodel.add_child(vm_mag_r)
	viewmodel.add_child(vm_mag_l)
	vm_fifty_r = Weapons.fifty(false)      # Due pistole .50, una per mano
	vm_fifty_l = Weapons.fifty(true)
	if vm_fifty_r == null:
		vm_fifty_r = Node3D.new()
	if vm_fifty_l == null:
		vm_fifty_l = Node3D.new()
	viewmodel.add_child(vm_fifty_r)
	viewmodel.add_child(vm_fifty_l)
	viewmodel.add_child(vm_rifle)
	viewmodel.add_child(vm_pistol)
	for pr in [[vm_rifle, "rifle"], [vm_pistol, "pistol"], [vm_shotgun, "shotgun"], [vm_double, "double"], [vm_m60, "m60"], [vm_flame, "flame"], [vm_dagger, "dagger"], [vm_launcher, "launcher"]]:
		Weapons.add_arms(pr[0], pr[1])      # mani e avambracci (pista C), layer 2
	# La doppietta nasce in tre parti (Weapons.double_barrel): canne apribili, cani, cartucce animate dalla ricarica
	if OS.get_environment("DAX_FIRETEST") == "1":      # solo prova (pista H): un colpo vero (percorso try_fire) a 8 s
		get_tree().create_timer(8.0).timeout.connect(func(): try_fire())
	if OS.get_environment("DAX_RELOADTEST") != "":      # solo prova: a N secondi svuota l'arma in mano e avvia la ricarica vera (start_reload)
		get_tree().create_timer(float(OS.get_environment("DAX_RELOADTEST"))).timeout.connect(func():
			GameState.mags[GameState.weapon] = 0
			GameState.shells = maxi(GameState.shells, 6)
			GameState.reserve = maxi(GameState.reserve, 24)
			start_reload())
	if OS.get_environment("DAX_NODOG") == "1":      # solo prova: toglie Rex dalla scena dopo 2 s (inquadrature pulite del viewmodel)
		get_tree().create_timer(2.0).timeout.connect(func():
			for dg in get_tree().get_nodes_in_group("dog999"):
				(dg as Node).queue_free())
	if OS.get_environment("DAX_HANDFIRE") == "1":      # solo prova (pista H): mostra la mano con l'indice sul grilletto dopo 4 s
		get_tree().create_timer(4.0).timeout.connect(func():
			for hv in [vm_rifle, vm_pistol, vm_shotgun, vm_double]:
				Weapons.hand_fire(hv, true))
	vm_torch = Weapons.torch()      # torcia a mano in alto a sinistra (pista C); la lente si illumina con la torcia
	if vm_torch != null:
		vm_torch.position = Vector3(-0.25, 0.09, -0.46)      # pista H: in basso a sinistra, piu' piccola, inclinata in alto in avanti
		vm_torch.rotation = Vector3(0.62, 0.25, -0.3)
		vm_torch.scale = Vector3.ONE * 0.55
		viewmodel.add_child(vm_torch)
		for vi in ([] if OS.get_environment("DAX_SHOWTORCH") == "1" else vm_torch.find_children("*", "VisualInstance3D", true, false)):      # (DAX_SHOWTORCH=1: solo prova, rimostra la torcia per la foto "prima"): l'oggetto torcia (corpo, mano, lente) non si vede; resta il nodo "Lente" come origine del fascio
			(vi as VisualInstance3D).layers = 0
		(func():      # pista H: il fascio parte dalla lente della torcia in mano (direzione sempre quella dello sguardo)
			var ln0 := vm_torch.find_child("Lente", true, false) as Node3D
			if ln0 != null and torch != null:
				torch.position = cam.to_local(ln0.global_position)
				halo.position = torch.position).call_deferred()
	muzzle = Node3D.new()
	viewmodel.add_child(muzzle)
	var flash := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.35, 0.35)
	flash.mesh = q
	flash.material_override = Mats.glow(Color(1.0, 0.8, 0.4, 1.0))
	flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	muzzle.add_child(flash)
	muzzle_flash = flash
	# scintille di bocca: piccole particelle incandescenti in avanti
	muzzle_sparks = CPUParticles3D.new()
	muzzle_sparks.amount = 8
	muzzle_sparks.one_shot = true
	muzzle_sparks.emitting = false
	muzzle_sparks.explosiveness = 1.0
	muzzle_sparks.lifetime = 0.22
	muzzle_sparks.direction = Vector3(0, 0.1, -1)
	muzzle_sparks.spread = 28.0
	muzzle_sparks.initial_velocity_min = 2.0
	muzzle_sparks.initial_velocity_max = 5.0
	muzzle_sparks.gravity = Vector3(0, -4, 0)
	var spm := SphereMesh.new()
	spm.radius = 0.006
	spm.height = 0.012
	spm.radial_segments = 4
	spm.rings = 2
	muzzle_sparks.mesh = spm
	muzzle_sparks.material_override = Mats.emissive(Color(1.0, 0.75, 0.35), 3.0)
	muzzle.add_child(muzzle_sparks)
	muzzle_light = OmniLight3D.new()
	muzzle_light.light_color = Color(1.0, 0.75, 0.4)
	muzzle_light.light_energy = 0.0
	muzzle_light.omni_range = 7.0
	muzzle.add_child(muzzle_light)
	muzzle.visible = false
	_build_muzzle_l()
	_build_flame_fx()
	_on_weapon_changed()

## Lampo, scintille e luce della SMG sinistra (stessa fattura di quelli della bocca destra)
func _build_muzzle_l() -> void:
	muzzle_l = Node3D.new()
	viewmodel.add_child(muzzle_l)
	var q := QuadMesh.new()
	q.size = Vector2(0.26, 0.26)
	muzzle_l_flash = MeshInstance3D.new()
	muzzle_l_flash.mesh = q
	muzzle_l_flash.material_override = Mats.glow(Color(1.0, 0.82, 0.45, 1.0))
	muzzle_l_flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	muzzle_l.add_child(muzzle_l_flash)
	muzzle_l_sparks = muzzle_sparks.duplicate() as CPUParticles3D
	muzzle_l_sparks.emitting = false
	muzzle_l.add_child(muzzle_l_sparks)
	muzzle_l_light = OmniLight3D.new()
	muzzle_l_light.light_color = Color(1.0, 0.75, 0.4)
	muzzle_l_light.light_energy = 0.0
	muzzle_l_light.omni_range = 6.0
	muzzle_l.add_child(muzzle_l_light)
	muzzle_l.visible = false

## lanciafiamme: getto di fuoco con particelle (nucleo giallo, fiamma arancio, fumo scuro) e luce tremolante
func _build_flame_fx() -> void:
	flame_anchor = Node3D.new()      # il nodo della volata (muzzle) si nasconde: le fiamme stanno su un nodo fratello che ne segue la posizione
	flame_anchor.name = "AncoraFiamme"
	add_child(flame_anchor)      # figlio del giocatore, non del viewmodel: segue la bocca dell'arma a ogni frame
	var puff := GradientTexture2D.new()
	puff.fill = GradientTexture2D.FILL_RADIAL
	puff.fill_from = Vector2(0.5, 0.5)
	puff.fill_to = Vector2(1.0, 0.5)
	puff.width = 64
	puff.height = 64
	var pg := Gradient.new()
	pg.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	pg.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.8), Color(1, 1, 1, 0)])
	puff.gradient = pg
	for layer in 2:
		var fx := CPUParticles3D.new()
		fx.emitting = false
		fx.amount = 120 if layer == 0 else 26
		fx.lifetime = FLAME_LIFE if layer == 0 else 0.6
		fx.direction = Vector3(0, 0.05, -1)
		fx.spread = 11.0 if layer == 0 else 5.0
		fx.initial_velocity_min = FLAME_V * 0.9 if layer == 0 else FLAME_V * 0.95
		fx.initial_velocity_max = FLAME_V if layer == 0 else FLAME_V * 1.05
		fx.gravity = Vector3(0, 0.9, 0)
		fx.local_coords = false
		fx.scale_amount_min = 0.5 if layer == 0 else 0.3
		fx.scale_amount_max = 0.8 if layer == 0 else 0.45
		var sc := Curve.new()
		sc.add_point(Vector2(0, 0.35))
		sc.add_point(Vector2(1, 5.5 if layer == 0 else 3.0))
		fx.scale_amount_curve = sc
		var ramp := Gradient.new()
		if layer == 0:
			ramp.offsets = PackedFloat32Array([0.0, 0.25, 0.7, 1.0])
			ramp.colors = PackedColorArray([Color(1.0, 0.7, 0.2, 1.0), Color(1.0, 0.36, 0.05, 1.0), Color(0.6, 0.12, 0.03, 0.7), Color(0.1, 0.05, 0.04, 0.0)])
		else:
			ramp.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
			ramp.colors = PackedColorArray([Color(1.0, 0.95, 0.6, 0.5), Color(1.0, 0.7, 0.2, 0.35), Color(1.0, 0.35, 0.08, 0.0)])
		fx.color_ramp = ramp
		var qm := QuadMesh.new()
		qm.size = Vector2(1, 1)
		fx.mesh = qm
		var mt := StandardMaterial3D.new()
		mt.albedo_texture = puff
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mt.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if layer == 1 else BaseMaterial3D.BLEND_MODE_MIX
		mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mt.vertex_color_use_as_albedo = true
		mt.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mt.billboard_keep_scale = true
		fx.material_override = mt
		fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flame_anchor.add_child(fx)
		if layer == 0:
			flame_fx = fx
		else:
			flame_core = fx
	flame_light = OmniLight3D.new()
	flame_light.light_color = Color(1.0, 0.6, 0.25)
	flame_light.light_energy = 0.0
	flame_light.omni_range = 12.0
	flame_light.shadow_enabled = false
	flame_light.position = Vector3(0, 0, -3.0)
	flame_anchor.add_child(flame_light)

## Gittata doppia (11 m). La fiamma visibile arriva alla punta (velocita x vita = gittata); il danno cala con la distanza ma resta fino alla punta, oltre non c'e'
const FLAME_V := 12.5
const FLAME_LIFE := 0.88
var flame_tick := 0
const FlameBurn := preload("res://scripts/player/flame_burn.gd")

func _flame_fire(w: Dictionary) -> void:
	GameState.hero_line("flame")
	flame_tick += 1
	flame_t = 0.12
	flame_fx.emitting = true
	flame_core.emitting = true
	flame_snd_t -= float(w["cooldown"])
	if flame_snd_t <= 0.0:
		flame_snd_t = 0.32
		Sfx.play("flame", -3.0, randf_range(0.95, 1.05))
		GameState.noise_made.emit(global_position, 30.0)
	recoil = 0.012
	var from := cam.global_position
	var fw := aim_override if aim_override != Vector3.ZERO else -cam.global_transform.basis.z      # tocco: verso il punto toccato
	var rng: float = float(w["range"])
	FlameBurn.fire(self, from, fw, rng, flame_tick)      # Tutti i nemici, ustione (flame_burn.gd)
	NestEgg.flame_hit(get_tree(), get_world_3d().direct_space_state, from, fw, rng, get_rid(), flame_tick)      # Uova, ragnatele e nido prendono fuoco

func _on_weapon_changed() -> void:
	var wp: int = GameState.weapon
	var rifle := wp == GameState.Weapon.RIFLE
	var sg := wp == GameState.Weapon.SHOTGUN
	var dbl := wp == GameState.Weapon.DOUBLE
	var dag := wp == GameState.Weapon.DAGGER
	var m60 := wp == GameState.Weapon.M60
	var flame := wp == GameState.Weapon.FLAME
	var smg := wp == GameState.Weapon.SMG      # Coppia di SMG
	var gl := wp == GameState.Weapon.LAUNCHER
	vm_launcher.visible = gl
	var long_gun := rifle or sg or dbl or m60 or flame or gl
	var mag44 := wp == GameState.Weapon.MAGNUM
	vm_mag_r.visible = mag44
	vm_mag_l.visible = mag44
	var f50 := wp == GameState.Weapon.FIFTY
	vm_fifty_r.visible = f50
	vm_fifty_l.visible = f50
	vm_smg_r.visible = smg
	vm_smg_l.visible = smg
	vm_rifle.visible = rifle
	vm_pistol.visible = wp == GameState.Weapon.PISTOL
	vm_shotgun.visible = sg
	vm_double.visible = dbl
	vm_m60.visible = m60
	vm_flame.visible = flame
	vm_dagger.visible = dag
	muzzle.position = (vm_flame.transform * Weapons.FLAME_TIP) if flame else Vector3(0, 0.03, -0.9) if m60 else (Vector3(0, 0.03, -0.66) if long_gun else Vector3(0, 0.03, -0.3))
	viewmodel.position = Weapons.VM_LONG if long_gun else (Vector3(0.15, -0.2, -0.08) if dag else Vector3(0.09, -0.115, -0.33))      # Viste arretrate, la mano resta nello schermo
	viewmodel.rotation.y = 0.22 if long_gun else 0.07
	if smg:      # due armi simmetriche: il viewmodel sta al centro, senza imbardata (le pose delle singole SMG sono in _smg_step)
		viewmodel.position = Vector3(0.0, -0.165, 0.07)
		viewmodel.rotation.y = 0.0
		muzzle_l.visible = false
	if mag44 or f50:
		viewmodel.position = Vector3(0.0, -0.165, 0.07)
		viewmodel.rotation.y = 0.0
		muzzle_l.visible = false
	wall_y_prev = 0.0
	vm_pitch = 0.0
	recoil = -0.06
	draw_t = DRAW_TIME

func _build_dust() -> void:
	var gp := GPUParticles3D.new()
	gp.amount = 300
	gp.lifetime = 12.0
	gp.preprocess = 12.0
	gp.local_coords = false
	gp.visibility_aabb = AABB(Vector3(-12, -4, -12), Vector3(24, 8, 24))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(4.5, 1.6, 7.0)
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 180.0
	pm.initial_velocity_min = 0.01
	pm.initial_velocity_max = 0.08
	pm.gravity = Vector3(0, -0.01, 0)
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.25
	pm.turbulence_noise_scale = 2.0
	pm.scale_min = 0.5
	pm.scale_max = 1.3
	gp.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.05, 0.05)
	q.material = Mats.glow(Color(1.0, 0.88, 0.65, 0.45))
	gp.draw_pass_1 = q
	gp.position = Vector3(0, 1.4, -4.0)
	gp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(gp)

func teleport(pos: Vector3, new_yaw: float, new_pitch := 0.0) -> void:
	global_position = pos
	velocity = Vector3.ZERO
	yaw = new_yaw
	pitch = new_pitch
	last_safe = pos

# ------------------------------------------------------------------ input
func _input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo:
		match ev.physical_keycode:
			KEY_R: start_reload()
			KEY_F: GameState.toggle_torch(); Sfx.play("click")
			KEY_Q: switch_weapon()
			KEY_X: cycle_ammo()
			KEY_G: throw_bug_nade()
			KEY_E, KEY_SPACE: do_interact()
			KEY_TAB: if hud: hud.open_diary()
			KEY_M: GameState.drone_map_open = not GameState.drone_map_open; Sfx.play("click")
			KEY_V: GameState.drone_attack_toggle()
	elif ev is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and not Desktop.on():
		yaw -= ev.relative.x * 0.003
		pitch = clampf(pitch - ev.relative.y * 0.003, -1.45, 1.45)

func switch_weapon() -> void:
	if reload_t > 0.0:
		reload_t = 0.0
		GameState.reloading = false
	GameState.switch_weapon()
	Sfx.play("click")

func shake(a: float) -> void:
	shake_amt = maxf(shake_amt, a)

## Lancio di una granata insetticida (pulsante GAS, tasto G)
var bug_cd := 0.0
const BugGrenade := preload("res://scripts/player/bug_grenade.gd")
func throw_bug_nade() -> void:
	var now := Time.get_ticks_msec() * 0.001
	if GameState.bug_nades <= 0 or now < bug_cd or not input_enabled or GameState.health <= 0:
		return
	if not can_fire_here():
		warn_safe_zone()
		return
	bug_cd = now + BugGrenade.COOLDOWN
	GameState.bug_nades -= 1
	var b := cam.global_transform.basis
	var from := cam.global_position - b.z * 0.35 - b.x * 0.22 - b.y * 0.12
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, from, 1, [get_rid()])
	if not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
		from = cam.global_position
	BugGrenade.launch(get_parent(), from, -b.z)
	Sfx.play("bug_throw", -3.0)
	GameState.changed.emit()

## sceglie normale / dum dum per la prossima ricarica (tasto X, pulsante AMMO)
func cycle_ammo() -> void:
	if reload_t > 0.0:
		return
	if GameState.cycle_ammo():
		Sfx.play("dd_ready" if GameState.ammo_sel == 1 else "click", -6.0)

var rl_plan := {}      # piano della ricarica in corso: bossoli che escono, cartucce nuove, tipo
var rl_old_dd := false
var rl_new_dd := false
var _eject_done := true
var dbl_open_now := false
var dbl_h := [1.0, 1.0]      # cani della doppietta: 1 armato .. 0 caduto
var dbl_ht := [1.0, 1.0]
var shot_count := 0
var tap_shots := 0
var aim_dir := Vector3.ZERO      # direzione (mondo) del punto toccato, agganciata al tocco
var aim_override := Vector3.ZERO
var aim_single := false
var aim_hold := false
var aim_t := 0.0
var aim_marker_t := 0.0      # > 0: il mirino a schermo mostra anche il punto toccato
var _aim_req_seen := 0
var _aim_ver_seen := -1

func start_reload() -> void:
	if reload_t > 0.0 or not GameState.can_reload():
		return
	reload_t = GameState.WEAPONS[GameState.weapon]["reload"]
	GameState.reloading = true
	rl_plan = GameState.reload_plan()
	rl_old_dd = GameState.shot_is_dd()
	rl_new_dd = GameState.ammo_sel == 1
	_eject_done = false
	Sfx.play_reload(GameState.weapon)      # Sequenza di suoni propria di ogni arma (sfx.gd)

func do_interact() -> void:
	if hero_rig != null:
		hero_rig.on_interact()
	if current_interact != null and is_instance_valid(current_interact):
		current_interact.use()

# ------------------------------------------------------------------ fisica
func _physics_process(delta: float) -> void:
	var _t0 := Time.get_ticks_usec()
	_physics_process_impl(delta)
	GameState.prof_add("pl_phys", Time.get_ticks_usec() - _t0)

func _physics_process_impl(delta: float) -> void:
	var mv := Vector2.ZERO
	if input_enabled and hud != null:
		mv = hud.move_vec
	var kb := Vector2.ZERO
	kb.x = float(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)) - float(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT))
	kb.y = float(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)) - float(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP))
	if kb.length() > 0.1:
		mv = kb.normalized()
	rotation.y = yaw
	var dir := global_transform.basis * Vector3(mv.x, 0, mv.y)
	var spd := SPEED * (RUN_K if input_enabled and hud != null and hud.run_on else 1.0)
	velocity.x = dir.x * spd
	velocity.z = dir.z * spd
	if not is_on_floor():
		velocity.y -= 12.0 * delta
	else:
		velocity.y = -0.5
	var before := global_position
	var wanted := velocity
	move_and_slide()
	Unstick.step(self, before, wanted, delta)      # Mai piu' bloccato contro casse e arredi
	if mv.length() > 0.1 and is_on_floor():
		bob_t += delta * mv.length() * spd
	safe_timer += delta
	if safe_timer > 1.0 and is_on_floor():
		safe_timer = 0.0
		last_safe = global_position
	if global_position.y < -90.0:
		teleport(last_safe + Vector3(0, 0.3, 0), yaw, pitch)

func _process(delta: float) -> void:
	_update_tracers(delta)
	_update_laser()
	var _t0 := Time.get_ticks_usec()
	_process_impl(delta)
	GameState.prof_add("pl_proc", Time.get_ticks_usec() - _t0)

func _process_impl(delta: float) -> void:
	t_acc += delta
	if hud != null and input_enabled:
		var ld: Vector2 = hud.take_look()
		var sens_k := GameSettings.sens()      # impostazioni: sensibilita' della camera (pista B)
		var near := Vector3.INF      # aiuto alla mira: solo mentre si guarda o si spara, mai col pugnale
		if GameSettings.aim_assist() and not Desktop.on() and (hud.fire_held or ld != Vector2.ZERO) and GameState.weapon != GameState.Weapon.DAGGER:
			near = AimAssist.find(cam, self)
		if near != Vector3.INF:
			sens_k *= AimAssist.FRICTION
		yaw -= ld.x * 0.0042 * sens_k
		pitch = clampf(pitch - ld.y * 0.0042 * sens_k, -1.45, 1.45)
		if near != Vector3.INF and hud.fire_held:
			var yp := AimAssist.pull(cam, near, yaw, pitch, delta)
			yaw = yp.x
			pitch = yp.y
	_aim_step(delta)      # Tocco/clic sposta il mirino e spara
	if is_physics_processing() and not VisSmooth.disabled:      # La visuale gira a ogni fotogramma, non solo al passo di fisica
		rotation.y = yaw
		smooth.apply()
	head.rotation.x = pitch
	if hero_rig != null:
		hero_rig.step(delta, pitch)
	var bob := sin(bob_t * 2.6) * 0.022
	cam.position = Vector3(sin(bob_t * 1.3) * 0.012, bob, 0)
	if shake_amt > 0.001:
		cam.position += Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * 0.05 * shake_amt
		cam.rotation.z = randf_range(-1, 1) * 0.03 * shake_amt
		shake_amt = maxf(0.0, shake_amt - delta * 1.1)
	else:
		cam.rotation.z = 0.0
	GameState.tick(delta)
	_update_torch(delta)
	cooldown = maxf(0.0, cooldown - delta)
	if auto_rl_t > 0.0:      # Dopo lo sparo doppio la doppietta si apre da sola, espelle i due bossoli e ricarica
		auto_rl_t -= delta
		if auto_rl_t <= 0.0 and (GameState.weapon == GameState.Weapon.DOUBLE or GameState.weapon == GameState.Weapon.MAGNUM or GameState.weapon == GameState.Weapon.LAUNCHER or GameState.weapon == GameState.Weapon.FIFTY) and GameState.mag() <= 0:
			start_reload()
	if reload_t > 0.0:
		reload_t -= delta
		recoil = 0.05 * sin(clampf(1.0 - reload_t, 0.0, 1.0) * PI)
		if reload_t <= 0.0:
			GameState.do_reload()
			GameState.reloading = false
	else:
		recoil = lerpf(recoil, 0.0, minf(1.0, delta * 14.0))
	viewmodel.rotation.x = recoil * 1.6 + vm_pitch
	draw_t = maxf(draw_t - delta, 0.0)
	var draw_k := pow(draw_t / DRAW_TIME, 2.0)      # Estrazione dell'arma (sale dal basso e si raddrizza) dopo ogni cambio
	if reload_t > 0.0 and GameState.weapon != GameState.Weapon.DAGGER:      # animazione di ricarica per arma: la doppietta si piega, la M60 si inclina, pistola/fucile/pompa si abbassano e ruotano per il cambio caricatore o le cartucce
		var rph := clampf(1.0 - reload_t / float(GameState.WEAPONS[GameState.weapon]["reload"]), 0.0, 1.0)
		var amp := Vector2(0.3, 0.2)      # (inclinazione avanti, rollio)
		if GameState.weapon == GameState.Weapon.DOUBLE:
			amp = Vector2(0.55, 0.4)
		elif GameState.weapon == GameState.Weapon.M60:
			amp = Vector2(0.3, 0.25)
		elif GameState.weapon == GameState.Weapon.PISTOL:
			amp = Vector2(0.35, 0.3)
		elif GameState.weapon == GameState.Weapon.SMG:      # La ricarica delle due armi e' in _smg_step (inclinazione verso il centro, caricatori che scendono e risalgono)
			amp = Vector2(0.12, 0.0)
		elif GameState.weapon == GameState.Weapon.LAUNCHER:      # Si inclina di lato per mostrare il tamburo
			amp = Vector2(0.12, -0.75)
		elif GameState.weapon == GameState.Weapon.MAGNUM or GameState.weapon == GameState.Weapon.FIFTY:      # Le armi si inclinano in _magnum_step / _fifty_step
			amp = Vector2(0.1, 0.0)
		elif GameState.weapon == GameState.Weapon.SHOTGUN:
			amp = Vector2(0.28, 0.15)
		elif GameState.weapon == GameState.Weapon.FLAME:      # Il lanciafiamme e' lungo e basso, nella ricarica non deve salire a coprire lo schermo
			amp = Vector2(0.1, 0.06)
		viewmodel.rotation.x += sin(rph * PI) * amp.x
		viewmodel.rotation.z = sin(rph * PI) * amp.y
		if GameState.weapon == GameState.Weapon.DOUBLE:
			_double_anim(rph, delta)
	else:
		viewmodel.rotation.z = 0.0
		if GameState.weapon == GameState.Weapon.DOUBLE or dbl_open_now:
			_double_anim(-1.0, delta)
	if GameState.weapon == GameState.Weapon.LAUNCHER:
		_launcher_anim(clampf(1.0 - reload_t / float(GameState.WEAPONS[GameState.weapon]["reload"]), 0.0, 1.0) if reload_t > 0.0 else -1.0, delta)
	viewmodel.rotation.x += draw_k * 0.7
	# 431: contro un muro/mobile/porta l'arma arretra, si abbassa e alza la canna come negli FPS (prima: ray di 1 m e arretramento massimo 0,25 m, la canna entrava nei muri)
	var wq := PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position - cam.global_transform.basis.z * 1.3)
	wq.exclude = [get_rid()]
	var wh := get_world_3d().direct_space_state.intersect_ray(wq)
	var wall_target := 0.0
	if wh:
		wall_target = clampf((1.15 - cam.global_position.distance_to(wh["position"])) / 0.7, 0.0, 1.0)
	wall_k = lerpf(wall_k, wall_target, minf(1.0, delta * 14.0))
	var wall_back := wall_k * 0.7
	viewmodel.rotation.x += wall_k * 0.5
	var vm_dy := -wall_k * 0.22 - draw_k * 0.38
	viewmodel.position.y += vm_dy - wall_y_prev
	wall_y_prev = vm_dy
	var vm_z := Weapons.VM_LONG.z
	if GameState.weapon == GameState.Weapon.PISTOL:
		vm_z = -0.33
	elif GameState.weapon == GameState.Weapon.DAGGER:
		vm_z = -0.08
	elif GameState.weapon == GameState.Weapon.SHOTGUN or GameState.weapon == GameState.Weapon.DOUBLE:
		vm_z = -0.14      # calcio lungo: un poco piu' avanti, o la mano destra resta dietro la camera
	elif GameState.weapon == GameState.Weapon.SMG or GameState.weapon == GameState.Weapon.MAGNUM or GameState.weapon == GameState.Weapon.FIFTY:
		vm_z = 0.07
	viewmodel.position.z = vm_z + recoil * 1.2 + wall_back
	if input_enabled and hud != null and (hud.fire_held or hud.fire_tap_t > 0.0):      # fire_tap_t: un tocco rapido non va perso
		hud.fire_tap_t = maxf(0.0, hud.fire_tap_t - delta)
		if reload_t <= 0.0:
			if can_fire_here():
				try_fire()
				if cooldown > 0.0:
					hud.fire_tap_t = 0.0
			else:
				warn_safe_zone()
				hud.fire_tap_t = 0.0
	if GameState.weapon == GameState.Weapon.SMG or muzzle_l.visible:
		_smg_step(delta)      # Pose, rinculo, ricarica e lampi delle due SMG
	if GameState.weapon == GameState.Weapon.MAGNUM:
		_magnum_step(delta)
	if GameState.weapon == GameState.Weapon.FIFTY:
		_fifty_step(delta)
	if (muzzle.visible or muzzle_l.visible) and cooldown < GameState.WEAPONS[GameState.weapon]["cooldown"] - 0.06:
		muzzle_l.visible = false
		muzzle_l_light.light_energy = 0.0
	if muzzle.visible and cooldown < GameState.WEAPONS[GameState.weapon]["cooldown"] - 0.06:
		muzzle.visible = false
		muzzle_light.light_energy = 0.0
		for hv in [vm_rifle, vm_pistol, vm_shotgun, vm_double]:
			Weapons.hand_fire(hv, false)
	var vsz := get_viewport().get_visible_rect().size      # In verticale (telefono) il lanciafiamme si sposta verso il centro
	var vasp: float = vsz.x / maxf(vsz.y, 1.0)
	if absf(vasp - flame_asp) > 0.01:
		flame_asp = vasp
		vm_flame.transform = Weapons.flame_xf(vasp)
		if GameState.weapon == GameState.Weapon.FLAME:
			muzzle.position = vm_flame.transform * Weapons.FLAME_TIP
	if flame_fx != null:
		flame_anchor.global_position = muzzle.global_position      # La fiamma nasce dall'ugello...
		var fpt := cam.global_position - cam.global_transform.basis.z * 9.0      # ...e va verso il punto del mirino
		if fpt.distance_to(flame_anchor.global_position) > 0.5:
			flame_anchor.look_at(fpt, cam.global_transform.basis.y)
		else:
			flame_anchor.global_rotation = cam.global_rotation
		flame_t -= delta
		if flame_t <= 0.0:
			flame_fx.emitting = false
			flame_core.emitting = false
		if flame_t <= -0.06:      # A grilletto davvero lasciato, il prossimo getto ha subito il suo suono (prima una raffica breve ravvicinata restava muta)
			flame_snd_t = 0.0
		flame_light.light_energy = (0.7 + randf() * 0.4) if flame_t > 0.0 else 0.0
	_scan_interactables()
	_scan_pickups()

var _uv_shown := false
var wall_k := 0.0           # 0 libero .. 1 arma completamente ritratta contro un ostacolo
var wall_y_prev := 0.0

func _update_torch(delta: float) -> void:
	var on := GameState.torch_on and GameState.battery > 0.0
	var f := 1.0
	if scare_t > 0.0:
		scare_t -= delta
		if randf() < 0.35:
			f *= randf_range(0.0, 0.35)
	if on:
		f += 0.03 * noise.get_noise_1d(t_acc * 9.0)
		if GameState.battery < 0.2:
			flicker_t -= delta
			if flicker_t < 0.0:
				flicker_t = randf_range(0.05, 1.2)
			if flicker_t < 0.07:
				f *= randf_range(0.0, 0.5)
	torch.light_energy = 7.0 * f if on else 0.0
	halo.light_energy = 1.4 * f if on else 0.0
	torch.visible = on
	if vm_torch != null:
		var ln := vm_torch.find_child("Lente", true, false)
		if ln != null:
			ln.visible = on
	halo.visible = on
	fill.light_energy = 0.25 if on else 0.04
	var uv: bool = Secrets.uv_active()
	if uv != _uv_shown:
		_uv_shown = uv
		torch.light_color = Color(0.55, 0.3, 1.0) if uv else Color(1, 1, 1)
		halo.light_color = Color(0.5, 0.25, 1.0) if uv else Color(1, 1, 1)
		Secrets.apply_uv()

var auto_rl_t := 0.0
var _both := false      # doppietta: spara entrambe le canne insieme (pulsante DOPPIO)

## doppietta: entrambe le canne insieme se ne ha due in canna, altrimenti una sola
func fire_double() -> void:
	if GameState.weapon != GameState.Weapon.DOUBLE or cooldown > 0.0 or reload_t > 0.0:
		return
	if not can_fire_here():
		warn_safe_zone()
		return
	_both = GameState.mag() >= 2
	try_fire()
	_both = false

## doppietta: il danno dei pallini cala con la distanza (entro 8 m pieno, fino a 16 m dimezzato, oltre quasi nullo)
func _pellet_damage(dist: float, base: int) -> int:
	if GameState.weapon != GameState.Weapon.DOUBLE or GameState.shot_dd:      # il dum dum non perde forza con la distanza (entro la gittata)
		return base
	if dist < 8.0:
		return base
	if dist < 16.0:
		return maxi(1, base - 1)
	return 0

func _smoke_puff(big: bool) -> void:
	var sp := CPUParticles3D.new()
	sp.one_shot = true
	sp.amount = 14 if big else 7
	sp.lifetime = 1.6
	sp.explosiveness = 0.9
	sp.direction = Vector3(0, 0.4, -1)
	sp.spread = 28.0
	sp.initial_velocity_min = 0.4
	sp.initial_velocity_max = 1.4
	sp.gravity = Vector3(0, 0.15, 0)
	sp.scale_amount_min = 0.6
	sp.scale_amount_max = 1.6
	var q := QuadMesh.new()
	q.size = Vector2(0.12, 0.12)
	q.material = Mats.glow(Color(0.7, 0.7, 0.68, 0.35))
	sp.mesh = q
	sp.top_level = true
	add_child(sp)
	sp.global_position = muzzle.global_position
	sp.emitting = true
	get_tree().create_timer(2.2).timeout.connect(func(): if is_instance_valid(sp): sp.queue_free())

func try_fire() -> void:
	GameState.disturb()      # Chi spara o colpisce non recupera salute
	if cooldown > 0.0 or reload_t > 0.0:
		return
	var w: Dictionary = GameState.WEAPONS[GameState.weapon]
	if GameState.weapon == GameState.Weapon.DAGGER:
		_stab(w)
		return
	if GameState.weapon == GameState.Weapon.SMG:      # Raffica con entrambe le mani
		_fire_smg(w)
		return
	if GameState.weapon == GameState.Weapon.LAUNCHER:      # Granata (grenade.gd)
		_fire_launcher(w)
		return
	if GameState.weapon == GameState.Weapon.MAGNUM or GameState.weapon == GameState.Weapon.FIFTY:      # I due revolver sparano insieme (anche le due .50)
		_fire_magnum(w)
		return
	var auto_both := false
	if not GameState.use_shot():
		cooldown = 0.3
		Sfx.play("click")
		if GameState.reserve_now() > 0:
			start_reload()
		return
	cooldown = w["cooldown"]
	shot_count += 1
	if GameState.weapon == GameState.Weapon.DOUBLE and not _both and GameState.mag() >= 1:
		_both = true      # La doppietta spara DUE colpi insieme a ogni colpo (con una sola cartuccia parte una canna sola)
		auto_both = true
	if GameState.weapon == GameState.Weapon.FLAME:
		_flame_fire(w)
		return
	var dd := GameState.shot_is_dd()      # colpo dum dum
	if dd:
		GameState.hero_line("dumdum")
	if GameState.weapon == GameState.Weapon.DOUBLE:      # cani: il cane della canna sparata cade
		dbl_ht[clampi(int(GameState.spent[GameState.Weapon.DOUBLE]) - 1, 0, 1)] = 0.0
	if _both:
		GameState.use_shot()       # la seconda canna
		dbl_ht = [0.0, 0.0]
		cooldown = 0.3
	var sgun := GameState.weapon == GameState.Weapon.SHOTGUN or GameState.weapon == GameState.Weapon.DOUBLE
	var rifle := GameState.weapon != GameState.Weapon.PISTOL
	var sfx_n := "pistol"
	if GameState.weapon == GameState.Weapon.DOUBLE:
		sfx_n = "double"
	elif GameState.weapon == GameState.Weapon.SHOTGUN:
		sfx_n = "shotgun"
	elif GameState.weapon == GameState.Weapon.M60:
		sfx_n = "m60"
	elif rifle:
		sfx_n = "rifle"
	if _both:
		Sfx.play("double", 1.0, 0.82)      # un solo suono doppio, piu pieno
	else:
		Sfx.play(sfx_n, -2.0)
	if GameState.weapon == GameState.Weapon.DOUBLE:
		_smoke_puff(_both or dd)
	GameState.noise_made.emit(global_position, 35.0 if rifle else 25.0)
	recoil = 0.035 if GameState.weapon == GameState.Weapon.M60 else (0.07 if rifle else 0.05)
	muzzle.visible = true
	muzzle_light.light_energy = 3.0
	for hv in [vm_rifle, vm_pistol, vm_shotgun, vm_double]:
		Weapons.hand_fire(hv, true)      # pista H: indice sul grilletto allo sparo
	muzzle_flash.rotation.z = 0.0 if _both else randf() * TAU
	muzzle_flash.scale = Vector3.ONE * randf_range(0.7, 1.35) * (Vector3(1.9, 1.15, 1.0) if _both else Vector3.ONE)      # doppia fiammata: due canne affiancate
	if _both:
		muzzle_light.light_energy = 5.0
	muzzle_sparks.restart()
	muzzle_sparks.emitting = true
	pitch = clampf(pitch + (0.005 if GameState.weapon == GameState.Weapon.M60 else (0.012 if rifle else 0.008)), -1.45, 1.45)
	var from := cam.global_position
	var dirv := aim_override if aim_override != Vector3.ZERO else -cam.global_transform.basis.z      # tocco: il raggio passa dal punto toccato
	var to := from + dirv * float(w["range"])
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [get_rid()]
	GameState.shot_dd = dd
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var end := to
	if hit:
		end = hit["position"]
		var col: Object = hit["collider"]
		var cdmg := _pellet_damage(from.distance_to(end), int(w["damage"]))
		if col != null and col.has_method("take_damage") and cdmg > 0:
			col.take_damage(cdmg, end)
		_impact(hit["position"], hit["normal"], col)
	_tracer(muzzle.global_position, end, hit.size() > 0)
	if sgun:
		# fucile a pompa: altri 4 pallettini a ventaglio, ognuno vale due
		recoil = 0.14
		pitch = clampf(pitch + 0.02, -1.45, 1.45)
		if GameState.weapon == GameState.Weapon.DOUBLE:
			recoil = 0.3 if _both else 0.2        # rinculo forte
			pitch = clampf(pitch + (0.05 if _both else 0.03), -1.45, 1.45)
		var rt := cam.global_transform.basis
		var npell := int(w["pellets"]) * (2 if _both else 1)
		for pi in npell - 1:
			var pd := (dirv + rt.x * randf_range(-0.07, 0.07) + rt.y * randf_range(-0.07, 0.07)).normalized()
			var pq := PhysicsRayQueryParameters3D.create(from, from + pd * float(w["range"]))
			pq.exclude = [get_rid()]
			var ph := get_world_3d().direct_space_state.intersect_ray(pq)
			var pe: Vector3 = from + pd * float(w["range"])
			if ph:
				pe = ph["position"]
				var pc: Object = ph["collider"]
				var pdmg := _pellet_damage(from.distance_to(pe), int(w["damage"]))
				if pc != null and pc.has_method("take_damage") and pdmg > 0:
					pc.take_damage(pdmg, pe)
				_impact(ph["position"], ph["normal"], pc)
			_tracer(muzzle.global_position, pe, ph.size() > 0)
	GameState.shot_dd = false
	if auto_both:
		_both = false
	if GameState.weapon == GameState.Weapon.DOUBLE and GameState.mag() <= 0 and GameState.reserve_now() > 0:
		auto_rl_t = 0.28


## ---------------------------------------------------------------- lanciagranate a tamburo
func _fire_launcher(w: Dictionary) -> void:
	if not GameState.use_shot():
		cooldown = 0.3
		Sfx.play("click")
		if GameState.reserve_now() > 0:
			start_reload()
		return
	cooldown = w["cooldown"]
	shot_count += 1
	nade_step += 1
	var from := cam.global_position
	var dv := aim_override if aim_override != Vector3.ZERO else -cam.global_transform.basis.z
	Grenade.launch(get_parent(), from, dv)
	Sfx.play("launcher", 0.0)
	GameState.noise_made.emit(global_position, 30.0)
	recoil = 0.22
	pitch = clampf(pitch + 0.035, -1.45, 1.45)
	muzzle.visible = true
	muzzle_light.light_energy = 3.0
	muzzle_flash.scale = Vector3.ONE * 1.4
	_smoke_puff(true)
	GameState.hero_line("grenade")
	if GameState.mag() <= 0 and GameState.reserve_now() > 0:
		auto_rl_t = 0.6

## tamburo del lanciagranate: scatta a ogni colpo; in ricarica gira mentre le granate entrano una alla volta da dietro
func _launcher_anim(rph: float, delta: float) -> void:
	var m := vm_launcher.get_child(0) if vm_launcher.get_child_count() > 0 else null
	if m == null or m.get_node_or_null("Tamburo") == null:
		return
	var drum := m.get_node("Tamburo") as Node3D
	var nade := m.get_node("Granata") as Node3D
	var turn := float(nade_step) * PI / 3.0
	nade.visible = false
	if rph >= 0.0:
		var k := clampf((rph - 0.12) / 0.76, 0.0, 0.999) * 6.0
		var f := fmod(k, 1.0)
		turn += (floorf(k) + smoothstep(0.75, 1.0, f)) * PI / 3.0
		if rph > 0.12 and rph < 0.88:
			nade.visible = true
			nade.position = Weapons._bl(Weapons.LAUNCHER_LOAD).lerp(Weapons._bl(Weapons.LAUNCHER_LOAD + Vector3(0.085, 0, 0)), smoothstep(0.25, 0.75, f))
	nade_spin = lerpf(nade_spin, turn, minf(1.0, delta * 16.0))
	drum.rotation.x = nade_spin

## ---------------------------------------------------------------- due revolver .44 Magnum, uno per mano
func _magnum_step(delta: float) -> void:
	var vsz := get_viewport().get_visible_rect().size      # in verticale (telefono) le armi si avvicinano al centro
	var xk := 0.45 + 0.55 * clampf((vsz.x / maxf(vsz.y, 1.0) - 0.5) / 1.28, 0.0, 1.0)
	var rph := -1.0
	if reload_t > 0.0:
		rph = clampf(1.0 - reload_t / float(GameState.WEAPONS[GameState.Weapon.MAGNUM]["reload"]), 0.0, 1.0)
	var lift := 0.0 if rph < 0.0 else smoothstep(0.0, 0.14, rph) - smoothstep(0.86, 1.0, rph)
	for h in 2:      # 0 sinistra, 1 destra
		var gun: Node3D = vm_mag_r if h == 1 else vm_mag_l
		var sx := 1.0 if h == 1 else -1.0
		mag_kick[h] = maxf(0.0, float(mag_kick[h]) - delta * 4.5)
		var kk: float = pow(float(mag_kick[h]), 2.0)
		# in ricarica le canne salgono (i bossoli cadono) e le armi si avvicinano al centro, cosi' si vede il tamburo aperto
		var ej := 0.0 if rph < 0.0 else smoothstep(0.14, 0.22, rph) - smoothstep(0.34, 0.46, rph)
		gun.position = Vector3(mag_pose.x * sx * xk * (1.0 - 0.22 * lift), mag_pose.y + 0.03 * lift + 0.035 * kk, mag_pose.z + 0.07 * kk + 0.04 * lift)
		gun.rotation = Vector3(0.45 * kk + 0.95 * ej + 0.12 * lift, sx * (0.05 + 0.22 * lift), sx * 0.3 * lift)
		var cnt: int = GameState.mag44_r if h == 1 else GameState.mag44_l
		if rph >= 0.68:
			cnt = 6
		mag_spin[h] = lerpf(float(mag_spin[h]), float(mag_step[h]) * PI / 3.0, minf(1.0, delta * 18.0))
		Weapons.magnum_anim(gun, rph, cnt, float(mag_spin[h]))
		var mz: Node3D = muzzle if h == 1 else muzzle_l
		var bc := gun.find_child("Bocca", true, false) as Node3D
		if bc != null:
			mz.global_position = bc.global_position
	if rph >= 0.24 and not _eject_done:      # i bossoli cadono dai due tamburi aperti
		_eject_done = true
		for h in 2:
			var gun2: Node3D = vm_mag_r if h == 1 else vm_mag_l
			var port := gun2.find_child("Porta", true, false) as Node3D
			if port == null:
				continue
			var n := _cyl_shells(h)
			for i in n:
				var sv := Vector3(randf_range(-0.4, 0.4), randf_range(-0.7, -0.1), randf_range(-0.2, 0.3))
				ShellFx.spawn(get_parent(), port.global_position + cam.global_transform.basis * Vector3(randf_range(-0.012, 0.012), randf_range(-0.012, 0.012), 0.0), cam.global_transform.basis * sv, false, 0.42)

## bossoli nel tamburo di una mano al momento della ricarica (le camere sparate)
func _cyl_shells(h: int) -> int:
	return GameState.CYL_MAG - (GameState.mag44_r if h == 1 else GameState.mag44_l)

func _fire_magnum(w: Dictionary) -> void:
	var f50 := GameState.weapon == GameState.Weapon.FIFTY
	var hands: Array = []
	if (GameState.mag50_r if f50 else GameState.mag44_r) > 0:
		hands.append(1)
	if (GameState.mag50_l if f50 else GameState.mag44_l) > 0:
		hands.append(0)
	if hands.is_empty():
		cooldown = 0.3
		Sfx.play("click")
		if GameState.reserve_now() > 0:
			start_reload()
		return
	cooldown = w["cooldown"]
	shot_count += 1
	var from := cam.global_position
	var dir0 := aim_override if aim_override != Vector3.ZERO else -cam.global_transform.basis.z
	var rt := cam.global_transform.basis
	for h in hands:
		if f50:
			GameState.use_fifty_shot(h)
			var port := (vm_fifty_r if h == 1 else vm_fifty_l).find_child("Porta", true, false) as Node3D
			if port != null:      # la semiautomatica espelle il bossolo a ogni colpo
				var sx := 1.0 if h == 1 else -1.0
				ShellFx.spawn(get_parent(), port.global_position, rt * Vector3(sx * randf_range(0.8, 1.4), randf_range(0.7, 1.2), randf_range(-0.2, 0.3)), false, 0.5)
		else:
			GameState.use_magnum_shot(h)
		mag_kick[h] = 1.0
		mag_step[h] = int(mag_step[h]) + 1
		var mz: Node3D = muzzle if h == 1 else muzzle_l
		var fl: MeshInstance3D = muzzle_flash if h == 1 else muzzle_l_flash
		var li: OmniLight3D = muzzle_light if h == 1 else muzzle_l_light
		var sp: CPUParticles3D = muzzle_sparks if h == 1 else muzzle_l_sparks
		mz.visible = true
		li.light_energy = 4.5
		fl.rotation.z = randf() * TAU
		fl.scale = Vector3.ONE * randf_range(1.0, 1.4)
		sp.restart()
		sp.emitting = true
		var dv := (dir0 + rt.x * randf_range(-0.006, 0.006) + rt.y * randf_range(-0.006, 0.006)).normalized()
		var to := from + dv * float(w["range"])
		var q := PhysicsRayQueryParameters3D.create(from, to)
		q.exclude = [get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		var end := to
		if hit:
			end = hit["position"]
			var col: Object = hit["collider"]
			if col != null and col.has_method("take_damage"):
				col.take_damage(int(w["damage"]), end)
			_impact(hit["position"], hit["normal"], col)
		_tracer(mz.global_position, end, hit.size() > 0)
	Sfx.play("fifty" if f50 else "magnum", -1.0, randf_range(0.97, 1.03))
	GameState.noise_made.emit(global_position, 40.0)
	recoil = 0.11
	pitch = clampf(pitch + 0.012 * float(hands.size()), -1.45, 1.45)
	if not f50:
		GameState.hero_line("magnum")
	if GameState.mags[GameState.weapon] <= 0 and GameState.reserve_now() > 0:
		auto_rl_t = 0.45

## ---------------------------------------------------------------- due pistole .50, una per mano
func _fifty_step(delta: float) -> void:
	var vsz := get_viewport().get_visible_rect().size
	var xk := 0.45 + 0.55 * clampf((vsz.x / maxf(vsz.y, 1.0) - 0.5) / 1.28, 0.0, 1.0)
	var rph := -1.0
	if reload_t > 0.0:
		rph = clampf(1.0 - reload_t / float(GameState.WEAPONS[GameState.Weapon.FIFTY]["reload"]), 0.0, 1.0)
	var lift := 0.0 if rph < 0.0 else smoothstep(0.0, 0.14, rph) - smoothstep(0.86, 1.0, rph)
	for h in 2:      # 0 sinistra, 1 destra
		var gun: Node3D = vm_fifty_r if h == 1 else vm_fifty_l
		var sx := 1.0 if h == 1 else -1.0
		mag_kick[h] = maxf(0.0, float(mag_kick[h]) - delta * 4.5)
		var kk: float = pow(float(mag_kick[h]), 2.0)
		gun.position = Vector3(mag_pose.x * sx * xk * (1.0 - 0.22 * lift), mag_pose.y + 0.05 * lift + 0.035 * kk, mag_pose.z + 0.08 * kk + 0.04 * lift)
		gun.rotation = Vector3(0.5 * kk + 0.3 * lift, sx * (0.05 + 0.2 * lift), sx * 0.45 * lift)
		var cnt: int = GameState.mag50_r if h == 1 else GameState.mag50_l
		var back := clampf(float(mag_kick[h]) * 2.2 - 0.9, 0.0, 1.0)
		if cnt == 0 and rph < 0.82:      # carrello aperto a caricatore vuoto
			back = 1.0
		var out := 0.0 if rph < 0.0 else smoothstep(0.1, 0.34, rph) - smoothstep(0.5, 0.72, rph)
		Weapons.fifty_anim(gun, back, out)
		var mz: Node3D = muzzle if h == 1 else muzzle_l
		var bc := gun.find_child("Bocca", true, false) as Node3D
		if bc != null:
			mz.global_position = bc.global_position

## ---------------------------------------------------------------- coppia di SMG (submachine gun) a due mani
## Posa di ciascuna arma nel viewmodel, rinculo, ricarica (inclinazione verso il centro, caricatori che escono dal basso e rientrano) e posizione dei lampi sulle due bocche.
func _smg_step(delta: float) -> void:
	var vsz := get_viewport().get_visible_rect().size      # in verticale (telefono) le armi si avvicinano al centro, come il lanciafiamme
	var xk := 0.45 + 0.55 * clampf((vsz.x / maxf(vsz.y, 1.0) - 0.5) / 1.28, 0.0, 1.0)
	var rph := -1.0
	if reload_t > 0.0 and GameState.weapon == GameState.Weapon.SMG:
		rph = clampf(1.0 - reload_t / float(GameState.WEAPONS[GameState.Weapon.SMG]["reload"]), 0.0, 1.0)
	for h in 2:      # 0 sinistra, 1 destra
		var gun: Node3D = vm_smg_r if h == 1 else vm_smg_l
		var sx := 1.0 if h == 1 else -1.0
		smg_kick[h] = maxf(0.0, float(smg_kick[h]) - delta * 9.0)
		var kk: float = float(smg_kick[h])
		var tilt := sin(rph * PI) if rph >= 0.0 else 0.0
		gun.position = Vector3(smg_pose.x * sx * xk, smg_pose.y - 0.11 * tilt, smg_pose.z + 0.035 * kk)
		gun.rotation = Vector3(0.07 * kk + 0.45 * tilt, sx * smg_yaw, sx * 0.55 * tilt)
		var mg := gun.find_child("Caricatore", true, false) as Node3D
		if mg != null:      # in coordinate del modello (Z su): esce verso il basso nel primo quarto, rientra dal basso nel terzo
			var f := 0.0
			if rph >= 0.0:
				f = smoothstep(0.05, 0.28, rph) - smoothstep(0.55, 0.82, rph)
			mg.position.z = -0.17 * f
			mg.visible = f < 0.995
		var mz: Node3D = muzzle if h == 1 else muzzle_l
		var bc := gun.find_child("Bocca", true, false) as Node3D
		if bc != null and GameState.weapon == GameState.Weapon.SMG:
			mz.global_position = bc.global_position

## una raffica doppia: ogni mano spara il proprio colpo (due raggi dal mirino, doppio lampo, doppio suono, un bossolo per arma)
func _fire_smg(w: Dictionary) -> void:
	var hands: Array = []
	if GameState.smg_l > 0:
		hands.append(0)
	if GameState.smg_r > 0:
		hands.append(1)
	if hands.is_empty():
		cooldown = 0.3
		Sfx.play("click")
		if GameState.reserve_now() > 0:
			start_reload()
		return
	cooldown = w["cooldown"]
	shot_count += 1
	var from := cam.global_position
	var dir0 := aim_override if aim_override != Vector3.ZERO else -cam.global_transform.basis.z
	var rt := cam.global_transform.basis
	for h in hands:
		GameState.use_smg_shot(h)
		var gun: Node3D = vm_smg_r if h == 1 else vm_smg_l
		var mz: Node3D = muzzle if h == 1 else muzzle_l
		var fl: MeshInstance3D = muzzle_flash if h == 1 else muzzle_l_flash
		var li: OmniLight3D = muzzle_light if h == 1 else muzzle_l_light
		var sp: CPUParticles3D = muzzle_sparks if h == 1 else muzzle_l_sparks
		smg_kick[h] = 1.0
		mz.visible = true
		li.light_energy = 2.4
		fl.rotation.z = randf() * TAU
		fl.scale = Vector3.ONE * randf_range(0.6, 1.1)
		sp.restart()
		sp.emitting = true
		Sfx.play("smg_r" if h == 1 else "smg_l", -3.0, randf_range(0.96, 1.04))
		var dv := (dir0 + rt.x * randf_range(-0.012, 0.012) + rt.y * randf_range(-0.012, 0.012)).normalized()      # leggera dispersione di ciascuna arma
		var to := from + dv * float(w["range"])
		var q := PhysicsRayQueryParameters3D.create(from, to)
		q.exclude = [get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		var end := to
		if hit:
			end = hit["position"]
			var col: Object = hit["collider"]
			if col != null and col.has_method("take_damage"):
				col.take_damage(int(w["damage"]), end)
			_impact(hit["position"], hit["normal"], col)
		_tracer(mz.global_position, end, hit.size() > 0)
		var port := gun.find_child("Porta", true, false) as Node3D      # bossolo dal cassetto di espulsione (lato esterno dell'arma)
		if port != null:
			var pb := port.global_transform.basis
			var sv := pb * Vector3(randf_range(-0.1, 0.35), -randf_range(0.9, 1.5), randf_range(0.7, 1.3)) + rt.y * 0.4
			ShellFx.spawn(get_parent(), port.global_position, sv, false, 0.4)
	GameState.noise_made.emit(global_position, 38.0)
	recoil = 0.028
	pitch = clampf(pitch + 0.004 * float(hands.size()), -1.45, 1.45)

## doppietta in mano: apertura delle canne, cani, cartucce; rph = progresso della ricarica 0..1, negativo = non si ricarica
func _double_anim(rph: float, delta: float) -> void:
	var open := Weapons.double_open_of(rph)
	dbl_open_now = rph >= 0.0 or open > 0.001 or dbl_h[0] != dbl_ht[0] or dbl_h[1] != dbl_ht[1]
	if rph >= 0.05:
		dbl_ht = [1.0, 1.0]      # aprendo la doppietta i cani si armano
	for i in 2:
		dbl_h[i] = move_toward(dbl_h[i], dbl_ht[i], delta * (22.0 if dbl_ht[i] < dbl_h[i] else 7.0))
	Weapons.double_anim(vm_double, open, dbl_h[0], dbl_h[1])
	Weapons.shells_anim(vm_double, rph, int(rl_plan.get("eject", 2)), int(rl_plan.get("load", 2)), rl_old_dd, rl_new_dd)
	if rph >= Weapons.EJECT_AT and not _eject_done:
		_eject_shells()

## i bossoli vuoti lasciano le canne insieme: volano in alto e all'indietro a destra, rimbalzano (rumore metallico) e spariscono (ShellFx)
func _eject_shells() -> void:
	_eject_done = true
	var n := int(rl_plan.get("eject", 0))
	var root = vm_double.get_child(0).get_node_or_null("PivotCanne/Camere/Cartucce") if vm_double != null and vm_double.get_child_count() > 0 else null
	var par := get_parent()
	var cb := cam.global_transform.basis
	for i in n:
		var pos := cam.global_position + cb * Vector3(0.25 + 0.04 * i, -0.2, -0.35)
		if root != null:
			var e := root.get_node_or_null("E%d%s" % [mini(i, 1), "d" if rl_old_dd else "n"]) as Node3D
			if e != null:
				pos = e.global_position
		var v := cb * Vector3(randf_range(0.6, 1.3) + 0.25 * float(i), randf_range(1.7, 2.6), randf_range(-1.0, -0.2))      # in alto, a destra e un po' avanti: restano in vista e cadono sul pavimento
		ShellFx.spawn(par, pos, v, rl_old_dd)

## true se qui si puo' sparare. Unica zona sicura rimasta: il campo base (livello 0). Stazione principale e sala giochi sparano
func can_fire_here() -> bool:
	if GameState.flags.has("no_fire"):
		return false
	return not _at_camp()

func _at_camp() -> bool:
	var mn := get_parent()
	return mn != null and mn.get("level_n") != null and int(mn.get("level_n")) == 0

## luoghi tranquilli (campo base, stazione principale con la sala giochi): solo atmosfera (musica piu' bassa, compagni che perlustrano piu' spesso), le armi non c'entrano
func in_rest_area() -> bool:
	if _at_camp():
		return true
	var cv: Node3D = GameState.convoy_node
	if cv != null and is_instance_valid(cv):
		var sc: Vector3 = cv.get("station_c")      # nel riferimento di sala4_node (la stazione principale con la sala giochi a sud)
		var s4 = cv.get("sala4_node")
		if sc != Vector3.ZERO and s4 != null and is_instance_valid(s4):
			var l: Vector3 = (s4 as Node3D).to_local(global_position)
			if absf(l.x - sc.x) < 12.5 and l.z > sc.z - 17.0 and l.z < sc.z + 8.5 and l.y > -1.0 and l.y < 6.0:
				return true
	return false

## Avviso a schermo (bolla piccola a sinistra) quando il giocatore prova a sparare in una zona sicura; al massimo una volta ogni 6 s, mai per il blocco 'no_fire' delle scene
var _safe_warn_t := -100.0
const SAFE_WARN_TEXT := "Weapon lowered: no firing in the safe zone."
func warn_safe_zone() -> void:
	if GameState.flags.has("no_fire") or hud == null or not hud.has_method("bubble"):
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - _safe_warn_t < 6.0:
		return
	_safe_warn_t = now
	hud.bubble(SAFE_WARN_TEXT, Color(0.93, 0.72, 0.08), 3.5)

## l'HUD lo chiede al tocco: la pressione puo' diventare uno sparo? (opzione acceso, arma carica e non in ricarica, niente zona sicura, nessun menu)
func tap_fire_ok() -> bool:
	if not GameSettings.tap_fire() or not input_enabled or get_tree().paused or reload_t > 0.0 or not can_fire_here():
		return false
	return GameState.mag() > 0 or GameState.weapon == GameState.Weapon.DAGGER

func _dir_from_screen(p: Vector2) -> Vector3:
	return cam.project_ray_normal(p).normalized()

## Un tocco breve (hud.aim_req) o una pressione continua (hud.aim_active) con arma carica spostano il mirino sul punto toccato (rotazione rapida e fluida)
## e sparano li; tenendo premuto lo sparo si ripete con la cadenza dell'arma (la doppietta: due colpi, ricarica da sola, poi riparte se il dito e' ancora giu')
func _aim_step(delta: float) -> void:
	if hud == null or not input_enabled:
		aim_single = false
		aim_hold = false
		return
	if hud.aim_req != _aim_req_seen:
		_aim_req_seen = hud.aim_req
		aim_dir = _dir_from_screen(hud.aim_req_pos)
		aim_single = true
		aim_t = 0.0
		aim_marker_t = 0.7
	if hud.aim_active:
		if hud.aim_ver != _aim_ver_seen:
			_aim_ver_seen = hud.aim_ver
			aim_dir = _dir_from_screen(hud.aim_pos)
			aim_t = 0.0
		aim_hold = true
		aim_marker_t = 0.7
	else:
		aim_hold = false
	if not (aim_single or aim_hold):
		aim_marker_t = maxf(aim_marker_t - delta, 0.0)
		return
	if not can_fire_here():
		warn_safe_zone()
		aim_single = false
		aim_hold = false
		return
	if aim_hold and GameState.mag() <= 0 and reload_t <= 0.0 and cooldown <= 0.2 and GameState.can_reload():
		start_reload()      # canne vuote con il dito ancora giu': ricarica da sola (doppietta: due colpi, poi ricarica), poi il tiro riparte
		return
	var yt := atan2(-aim_dir.x, -aim_dir.z)
	var pt := asin(clampf(aim_dir.y, -1.0, 1.0))
	var k := 1.0 - exp(-delta * 24.0)
	yaw = lerp_angle(yaw, yt, k)
	pitch = clampf(lerpf(pitch, pt, k), -1.45, 1.45)
	var err := Vector2(wrapf(yt - yaw, -PI, PI) * cos(pitch), pt - pitch).length()
	aim_t += delta
	if err < 0.05 or aim_t > 0.25:      # allineato (o troppo lento: il colpo parte comunque nel punto toccato)
		if cooldown <= 0.0 and reload_t <= 0.0:
			var n0 := shot_count
			aim_override = aim_dir
			try_fire()
			aim_override = Vector3.ZERO
			if shot_count != n0:
				tap_shots += 1
				aim_single = false
				aim_marker_t = 0.5
			elif GameState.mag() <= 0 and GameState.reserve_now() <= 0:      # niente munizioni: un solo scatto a vuoto, poi la pressione non insiste
				aim_single = false
				aim_hold = false
				hud.aim_active = false
			else:
				aim_single = false
		elif aim_single and aim_t > 1.0:
			aim_single = false

## Pugnale: fendente a corto raggio, silenzioso, senza munizioni
func _stab(w: Dictionary) -> void:
	cooldown = w["cooldown"]
	Sfx.play("stab", -2.0, randf_range(0.9, 1.15))
	GameState.noise_made.emit(global_position, 5.0)
	recoil = -0.18
	var from := cam.global_position
	var dirv := -cam.global_transform.basis.z
	var q := PhysicsRayQueryParameters3D.create(from, from + dirv * float(w["range"]))
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit:
		var col: Object = hit["collider"]
		if col != null and col.has_method("take_damage"):
			col.take_damage(int(w["damage"]), hit["position"])
			Sfx.play("thud", -8.0, 1.8)
		_impact(hit["position"], hit["normal"], col)

## Puntatore laser rosso sul fucile: raggio sottile dalla bocca al punto mirato e puntino sulla superficie (si spegne con TRACE o con la pistola)
var laser_beam: MeshInstance3D
var vm_pitch := 0.0
const DRAW_TIME := 0.4
var draw_t := 0.0      # secondi residui dell'estrazione dell'arma
var vm_shotgun: Node3D
var vm_double: Node3D
var vm_m60: Node3D
var vm_smg_l: Node3D      # Le due SMG (la sinistra e' la destra specchiata)
var vm_smg_r: Node3D
var muzzle_l: Node3D      # lampo, scintille e luce della SMG sinistra (la destra usa muzzle)
var muzzle_l_flash: MeshInstance3D
var muzzle_l_light: OmniLight3D
var muzzle_l_sparks: CPUParticles3D
var smg_kick := [0.0, 0.0]      # rinculo di ciascuna SMG (0 sinistra, 1 destra), scende da 1 a 0
const SMG_POSE_R := Vector3(0.19, -0.04, -0.6)      # SMG destra nello spazio del viewmodel (la sinistra e' speculare in X)
var smg_pose := SMG_POSE_R
var smg_yaw := 0.06      # le canne convergono appena verso il mirino
var vm_launcher: Node3D      # Lanciagranate
var nade_step := 0
var nade_spin := 0.0
const Grenade := preload("res://scripts/player/grenade.gd")
var vm_fifty_l: Node3D      # Le due pistole .50
var vm_fifty_r: Node3D
var vm_mag_l: Node3D      # I due revolver .44
var vm_mag_r: Node3D
var mag_kick := [0.0, 0.0]
var mag_step := [0, 0]        # camere passate davanti alla canna (rotazione del tamburo)
var mag_spin := [0.0, 0.0]
var mag_pose := Vector3(0.17, -0.005, -0.6)      # revolver destro nel viewmodel (il sinistro e' speculare in X)
var vm_flame: Node3D
var flame_anchor: Node3D
var flame_fx: CPUParticles3D
var flame_core: CPUParticles3D
var flame_light: OmniLight3D
var flame_t := 0.0
var flame_asp := 1.7777
var flame_snd_t := 0.0
var vm_dagger: Node3D
var vm_torch: Node3D
var laser_dot: MeshInstance3D

func _update_laser() -> void:
	var on := GameState.tracer_on and GameState.weapon == GameState.Weapon.RIFLE and cam != null and muzzle != null and reload_t <= 0.0
	if laser_beam == null:
		if not on:
			return
		var bm := BoxMesh.new()
		bm.size = Vector3(0.004, 0.004, 1.0)
		laser_beam = MeshInstance3D.new()
		laser_beam.mesh = bm
		var mt := StandardMaterial3D.new()
		mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mt.albedo_color = Color(1.0, 0.05, 0.03, 0.55)
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mt.emission_enabled = true
		mt.emission = Color(1.0, 0.05, 0.03)
		mt.emission_energy_multiplier = 3.0
		laser_beam.material_override = mt
		laser_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		laser_beam.top_level = true
		laser_beam.extra_cull_margin = 4096.0
		add_child(laser_beam)
		var sm := SphereMesh.new()
		sm.radius = 0.5
		sm.height = 1.0
		sm.radial_segments = 8
		sm.rings = 4
		laser_dot = MeshInstance3D.new()
		laser_dot.mesh = sm
		var md := StandardMaterial3D.new()
		md.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		md.albedo_color = Color(1.0, 0.1, 0.05)
		md.emission_enabled = true
		md.emission = Color(1.0, 0.05, 0.02)
		md.emission_energy_multiplier = 6.0
		laser_dot.material_override = md
		laser_dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		laser_dot.top_level = true
		add_child(laser_dot)
	laser_beam.visible = on
	laser_dot.visible = on
	if not on:
		if GameState.weapon != GameState.Weapon.RIFLE:
			vm_pitch = 0.0
		return
	# la canna viene orientata in modo che il suo asse incroci il centro del mirino alla distanza della superficie mirata: raggio laser e canna sono la stessa linea
	var inv := cam.global_transform.affine_inverse()
	var cq := PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position + (-cam.global_transform.basis.z) * 60.0)
	cq.exclude = [get_rid()]
	var ch := get_world_3d().direct_space_state.intersect_ray(cq)
	var cdist := clampf(cam.global_position.distance_to(ch["position"]) if ch else 30.0, 3.0, 60.0)
	var tgt: Vector3 = inv * (cam.global_position + (-cam.global_transform.basis.z) * cdist)
	var mzl: Vector3 = inv * muzzle.global_position
	var dd := tgt - mzl
	var bax: Vector3 = inv.basis * (-muzzle.global_transform.basis.z)
	var dyaw := atan2(-dd.x, -dd.z) - atan2(-bax.x, -bax.z)
	var dpit := atan2(dd.y, -dd.z) - atan2(bax.y, -bax.z)
	viewmodel.rotation.y += clampf(dyaw, -0.2, 0.2) * 0.8
	vm_pitch += clampf(dpit, -0.2, 0.2) * 0.8
	var a := muzzle.global_position
	var dirv := (-muzzle.global_transform.basis.z).normalized()
	var q := PhysicsRayQueryParameters3D.create(a, a + dirv * 60.0)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var end: Vector3 = hit["position"] if hit else a + dirv * 60.0
	var from := cam.global_position
	var len := a.distance_to(end)
	if len < 0.05:
		laser_beam.visible = false
		laser_dot.visible = false
		return
	var zax := (end - a) / len
	var xax := zax.cross(Vector3.UP)
	if xax.length() < 0.01:
		xax = Vector3.RIGHT
	xax = xax.normalized()
	var yax := zax.cross(xax).normalized()
	laser_beam.global_transform = Transform3D(Basis(xax, yax, zax * len), (a + end) * 0.5)
	laser_dot.visible = hit.size() > 0
	laser_dot.global_position = end
	laser_dot.scale = Vector3.ONE * clampf(from.distance_to(end) * 0.0075, 0.018, 0.16)

## Traccianti: 6 scie riusate (pool), nessuna luce dinamica. Ogni scia viaggia dalla bocca al punto d'impatto a ~170 m/s, con coda di al piu' 7 m.
const TR_N := 6
const TR_SPEED := 110.0
const TR_TRAIL := 30.0
var tr_pool: Array = []
var tr_state: Array = []     # [attiva, t, a, dir, lunghezza]
var tr_mesh: ArrayMesh
var tr_mat: ShaderMaterial

func _tracer_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 2:       # due piani incrociati, lunghi 1 lungo +Z (poi scalati)
		var side := Vector3(0.13, 0, 0) if k == 0 else Vector3(0, 0.13, 0)
		var q := [[-side, Vector2(0, 0), 0.0], [side, Vector2(1, 0), 0.0], [side, Vector2(1, 1), 1.0], [-side, Vector2(0, 1), 1.0]]
		for idx in [0, 1, 2, 0, 2, 3]:
			st.set_uv(q[idx][1])
			st.add_vertex((q[idx][0] as Vector3) + Vector3(0, 0, float(q[idx][2])))
	return st.commit()

var tr_mk: Array = []
var tr_hit: Array = []
func _tracer(a: Vector3, b: Vector3, hit := false) -> void:
	if not GameState.tracer_on:
		return
	if tr_pool.is_empty():
		tr_mesh = _tracer_mesh()
		tr_mat = ShaderMaterial.new()
		tr_mat.shader = load("res://shaders/tracer.gdshader")
		for i in TR_N:
			var m := MeshInstance3D.new()
			m.mesh = tr_mesh
			m.material_override = tr_mat
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			m.top_level = true
			m.visible = false
			m.extra_cull_margin = 16384.0
			add_child(m)
			tr_pool.append(m)
			var mk := MeshInstance3D.new()          # marcatore del punto d'impatto (riusato)
			var sm := SphereMesh.new()
			sm.radius = 0.12
			sm.height = 0.24
			sm.radial_segments = 8
			sm.rings = 4
			mk.mesh = sm
			var mm := StandardMaterial3D.new()
			mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mm.albedo_color = Color(1.0, 0.85, 0.5)
			mm.emission_enabled = true
			mm.emission = Color(1.0, 0.8, 0.4)
			mm.emission_energy_multiplier = 4.0
			mk.material_override = mm
			mk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mk.top_level = true
			mk.visible = false
			add_child(mk)
			tr_mk.append(mk)
			tr_hit.append(Vector3.ZERO)
			tr_state.append([false, 0.0, Vector3.ZERO, Vector3.FORWARD, 0.0])
	var len := a.distance_to(b)
	if len < 0.5:
		return
	var slot := 0
	for i in TR_N:        # prima una scia libera, altrimenti si riusa la piu' vecchia
		if not tr_state[i][0]:
			slot = i
			break
		if tr_state[i][1] > tr_state[slot][1]:
			slot = i
	tr_state[slot] = [true, 0.0, a, (b - a) / len, len]
	tr_hit[slot] = b if hit else Vector3.INF
	(tr_pool[slot] as MeshInstance3D).visible = true

func _update_tracers(delta: float) -> void:
	for i in tr_pool.size():
		var s: Array = tr_state[i]
		if not s[0]:
			continue
		s[1] += delta
		var head: float = minf(s[1] * TR_SPEED, s[4])
		var tail: float = maxf(0.0, s[1] * TR_SPEED - TR_TRAIL)
		var m: MeshInstance3D = tr_pool[i]
		var mk: MeshInstance3D = tr_mk[i]
		if (tr_hit[i] as Vector3).is_finite() and s[1] * TR_SPEED >= s[4] and s[1] * TR_SPEED < s[4] + 55.0 and GameState.tracer_on:
			mk.visible = true
			mk.global_position = tr_hit[i]
			mk.scale = Vector3.ONE * clampf(1.0 - (s[1] * TR_SPEED - s[4]) / 55.0, 0.1, 1.0) * (1.0 + (s[4] * 0.02))
		else:
			mk.visible = false
		if tail >= s[4] - 0.05 or not GameState.tracer_on:
			s[0] = false
			m.visible = false
			mk.visible = false
			continue
		var dir: Vector3 = s[3]
		var x := dir.cross(Vector3.UP)
		if x.length() < 0.01:
			x = Vector3.RIGHT
		x = x.normalized()
		var y := dir.cross(x).normalized()
		var bas := Basis(x, y, dir * maxf(head - tail, 0.05))
		m.global_transform = Transform3D(bas, (s[2] as Vector3) + dir * tail)

func _impact(p: Vector3, n: Vector3, col: Object) -> void:
	var sp := CPUParticles3D.new()
	sp.amount = 10
	sp.one_shot = true
	sp.explosiveness = 1.0
	sp.lifetime = 0.35
	sp.direction = n
	sp.spread = 50.0
	sp.initial_velocity_min = 1.0
	sp.initial_velocity_max = 2.8
	sp.gravity = Vector3(0, -6, 0)
	var sm := SphereMesh.new()
	sm.radius = 0.012
	sm.height = 0.024
	sm.radial_segments = 4
	sm.rings = 2
	sp.mesh = sm
	sp.material_override = Mats.emissive(Color(1.0, 0.7, 0.3), 2.0)
	sp.position = p + n * 0.02
	get_parent().add_child(sp)
	sp.emitting = true
	get_tree().create_timer(0.6).timeout.connect(sp.queue_free)
	if col is Destructible or col is NestEgg or col is EggNest or col is CharacterBody3D:      # La poltiglia non lascia fori; su compagni e nemici il foro resterebbe sospeso in aria
		return
	# foro di proiettile
	var h := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.09, 0.09)
	h.mesh = q
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.02, 0.02, 0.02, 0.85)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	h.material_override = mat
	h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var door := col is AnimatableBody3D or (col is Node and (col as Node).is_in_group(DoorSolid.GROUP))      # sulle ante il foro scorre con la porta
	(col as Node if door else get_parent()).add_child(h)
	var up := Vector3.UP if absf(n.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT
	var x := up.cross(n).normalized()
	h.global_transform = Transform3D(Basis(x, n.cross(x), n), p + n * 0.01)
	holes.append(h)
	if holes.size() > 24:
		var old = holes.pop_front()
		if is_instance_valid(old):      # un foro su un'anta sparisce con la porta
			old.queue_free()

func _scan_interactables() -> void:
	current_interact = Interactable.pick(get_tree().get_nodes_in_group("interactables"), cam.global_position, -cam.global_transform.basis.z)

func _scan_pickups() -> void:
	var p := global_position
	for n in get_tree().get_nodes_in_group("pickups"):
		var pk := n as Pickup
		if pk == null or pk.taken:
			continue
		var d := pk.global_position - p
		var kk := pk.kind.ends_with("key") or pk.kind == "card"      # chiavi: area di raccolta piu' ampia (la chiave sul tavolo della mensa non si prendeva)
		if Vector2(d.x, d.z).length() < (2.2 if kk else 1.0) and d.y > (-0.9 if kk else -0.4) and d.y < (2.4 if kk else 1.9):
			pk.collect()
