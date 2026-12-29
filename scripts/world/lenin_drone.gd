class_name LeninDrone
extends Node3D
## LENIN DRONE SERIES 01042 (1992): droide sovietico sperimentale della sala controllo. Modello Blender in cinque parti (corpo, testa, ottica, due manipolatori) assemblate qui sui perni.
## Spento: tutte le luci a zero. activate lo riaccende. Poi: luci che pulsano, testa che si volta verso `look_at_node`, ottica che si alza/abbassa,
## manipolatori che oscillano appena; set_talking(true) o `talk_level` (0..1, scritto da fuori) muovono le sei barre LED rosse del petto.
const MD := "res://assets/models/pista_e/"
const HEAD_PIVOT := Vector3(0, 0.70, 0.04)
const OPTIC_POS := Vector3(0, 0.205, 0.16)       # rispetto al perno della testa
const ARM_PIVOT := Vector3(0.35, 0.60, 0.18)
var body: Node3D
var head: Node3D
var optic: Node3D
var arm_l: Node3D
var arm_r: Node3D
var active := false
var talking := false
var talk_level := 0.0        # 0..1: se > 0 comanda le barre; altrimenti usa l'onda interna quando talking
var look_at_node: Node3D
var power := 0.0             # 0..1, sale dopo activate()
var t := 0.0
var _mats := {}              # nome -> [materiale, energia massima]
var _bars: Array = []
var yaw_target := 0.0
var pitch_target := 0.0
var track_phase := 0.0

func _ready() -> void:
	body = _part("lenin_body.glb", Vector3.ZERO)
	head = _part("lenin_head.glb", HEAD_PIVOT)
	optic = _part("lenin_optic.glb", OPTIC_POS)
	head.add_child(optic)
	arm_l = _part("lenin_arm_l.glb", Vector3(-ARM_PIVOT.x, ARM_PIVOT.y, ARM_PIVOT.z))
	arm_r = _part("lenin_arm_r.glb", ARM_PIVOT)
	add_child(body)
	body.add_child(head)
	body.add_child(arm_l)
	body.add_child(arm_r)
	# optic e' figlio di head, ma _part l'ha messo come figlio di body: lo spostiamo
	for n in [body, head, optic, arm_l, arm_r]:
		_collect(n)
	set_process(true)

func _part(f: String, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	var res := load(MD + f) as PackedScene
	if res != null:
		n.add_child(res.instantiate())
	if f == "lenin_optic.glb":
		return n
	return n

func _collect(n: Node) -> void:
	for c in n.get_children():
		if c is MeshInstance3D:
			var nm := String(c.name)
			for key in ["Fari", "Occhi", "Lente", "CRT", "Lavoro", "Voce"]:
				if nm.begins_with(key):
					var sm := StandardMaterial3D.new()
					var src := (c as MeshInstance3D).get_active_material(0)
					var col := Color(1, 0.3, 0.1)
					if src is BaseMaterial3D:
						col = (src as BaseMaterial3D).emission if (src as BaseMaterial3D).emission_enabled else (src as BaseMaterial3D).albedo_color
					sm.albedo_color = col.darkened(0.7)
					sm.emission_enabled = true
					sm.emission = col
					sm.emission_energy_multiplier = 0.0
					sm.roughness = 0.3
					(c as MeshInstance3D).material_override = sm
					_mats[nm] = [sm, 3.0]
					if key == "Voce":
						_bars.append(sm)
					break
		_collect(c)

func activate() -> void:
	active = true

func deactivate() -> void:
	active = false

func set_talking(v: bool) -> void:
	talking = v

func _emis(name: String, k: float) -> void:
	if _mats.has(name):
		var m: StandardMaterial3D = _mats[name][0]
		m.emission_energy_multiplier = _mats[name][1] * k

func _process(delta: float) -> void:
	t += delta
	power = move_toward(power, 1.0 if active else 0.0, delta * 0.8)
	var pulse := 0.65 + 0.35 * sin(t * 2.2)
	var flick := 1.0
	if power < 1.0 and power > 0.0:
		flick = 0.5 + 0.5 * sin(t * 37.0) * sin(t * 11.0)       # accensione a scatti
	for nm in _mats.keys():
		var base := String(nm)
		var k := power * flick
		if base.begins_with("Fari"):
			k *= 0.5 + 0.2 * pulse
		elif base.begins_with("Occhi"):
			k *= pulse
		elif base.begins_with("Lente"):
			k *= 0.7 + 0.3 * sin(t * 1.3 + 1.0)
		elif base.begins_with("CRT"):
			k *= 0.8 + 0.2 * sin(t * 61.0)
		elif base.begins_with("Lavoro"):
			k *= 0.4 + 0.6 * pulse
		elif base.begins_with("Voce"):
			var i := int(base.substr(4))
			var lv := talk_level
			if lv <= 0.0 and talking:
				lv = 0.5 + 0.5 * sin(t * (9.0 + i * 1.7) + i * 2.1) * sin(t * 4.3)
				lv = clampf(lv, 0.0, 1.0)
			k *= 0.12 + 0.88 * lv if (talking or talk_level > 0.0) else 0.12 + 0.1 * sin(t * 0.8 + i)
		_emis(base, k)
	if power <= 0.0:
		return
	# testa e ottica verso il bersaglio, con inerzia meccanica
	if look_at_node != null and is_instance_valid(look_at_node):
		var to := look_at_node.global_position - head.global_position
		var local := global_transform.basis.inverse() * to
		yaw_target = clampf(atan2(local.x, local.z), -1.9, 1.9)
		pitch_target = clampf(-atan2(local.y - 0.1, Vector2(local.x, local.z).length()), -0.5, 0.6)
	else:
		yaw_target = 0.45 * sin(t * 0.37)
		pitch_target = 0.08 * sin(t * 0.61)
	head.rotation.y = lerp_angle(head.rotation.y, yaw_target, minf(delta * 2.2, 1.0))
	optic.rotation.x = lerpf(optic.rotation.x, pitch_target, minf(delta * 3.0, 1.0))
	# manipolatori: respiro lento
	arm_l.rotation.x = -0.25 + 0.06 * sin(t * 0.9) - (0.3 if talking else 0.0) * (0.5 + 0.5 * sin(t * 5.0))
	arm_r.rotation.x = -0.2 + 0.05 * sin(t * 0.8 + 1.3)
	arm_l.rotation.z = 0.08 + 0.03 * sin(t * 0.7)
	arm_r.rotation.z = -0.08 - 0.03 * sin(t * 0.6)
