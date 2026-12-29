class_name SpiderGait
extends RefCounted
## Locomozione procedurale dei ragni: otto zampe con IK a due segmenti (femore + tibia, ginocchio che si piega),
## passo a gruppi alternati (una zampa non parte se una vicina e' in volo), piccoli ritardi casuali per zampa, punta ferma
## nel punto di appoggio finche' non tocca a lei (niente scivolamento), appoggio trovato con un raggio lungo la "giu'"
## della superficie (terra, muro, soffitto). Il corpo ondeggia e si abbassa tra i passi.
## Riusabile: serve un nodo "rig" (la cui Y locale e' la normale della superficie), il "body" con le anche come figli
## (hip -> fem -> knee, meta: side, idx, fem, knee) e il nodo che possiede la fisica per escluderlo dai raggi.

const L2 := 1.38             # lunghezza tibia + artiglio (unita' del rig)
const REACH := 1.12          # distanza orizzontale a riposo dell'anca alla punta
const HIP_H := 0.5           # quota a riposo del corpo sulla superficie
const STEP_THR := 0.42       # distanza dal punto "casa" oltre cui la zampa deve fare un passo
const ARC := 0.34

var rig: Node3D
var body: Node3D
var legs: Array = []         # nodi hip
var exclude: Array[RID] = []
var mask := 1
var f: Array = []            # per zampa: Dictionary
var seeded := false
var last_pos := Vector3.ZERO
var sway := 0.0
var dip := 0.0
var swing_n := 0
var ground_fn := Callable()      # facoltativo: superficie analitica (es. un vetro senza collisione): punto globale -> punto globale sulla superficie

func setup(rig_node: Node3D, body_node: Node3D, hips: Array, excl: Array[RID], coll_mask := 1) -> void:
	rig = rig_node
	body = body_node
	legs = hips
	exclude = excl
	mask = coll_mask
	f.clear()
	for h in legs:
		var hip := h as Node3D
		var fem: Node3D = hip.get_meta("fem")
		var kn: Node3D = hip.get_meta("knee")
		f.append({
			"l1": kn.position.y, "sx": float(hip.get_meta("side")), "idx": int(hip.get_meta("idx")),
			"foot": Vector3.ZERO, "from": Vector3.ZERO, "to": Vector3.ZERO,
			"swing": false, "t": 0.0, "dur": 0.2, "wait": randf() * 0.1, "thr": STEP_THR * randf_range(0.9, 1.2),
			"base_yaw": float(hip.get_meta("base_yaw")),
		})
	seeded = false

## punto "casa" della zampa nel sistema locale del rig (y = superficie)
func _home_local(i: int) -> Vector3:
	var d: Dictionary = f[i]
	var hip := legs[i] as Node3D
	var psi: float = d["base_yaw"]
	var sx: float = d["sx"]
	var out := Vector3(cos(psi), 0.0, -sin(psi)) * sx
	var hp := body.position + hip.position
	return Vector3(hp.x, 0.0, hp.z) + out * REACH

## trova l'appoggio vero lungo la "giu'" locale del rig, vicino al punto casa
func _ground(local_pt: Vector3) -> Vector3:
	if ground_fn.is_valid():
		return ground_fn.call(rig.to_global(local_pt))
	var space := rig.get_world_3d().direct_space_state
	var up := rig.global_transform.basis.y.normalized()
	var a := rig.to_global(local_pt) + up * 0.9
	var b := rig.to_global(local_pt) - up * 1.3
	var q := PhysicsRayQueryParameters3D.create(a, b, mask, exclude)
	var r := space.intersect_ray(q)
	if r.is_empty():
		return rig.to_global(local_pt)
	return r["position"]

func reseed() -> void:
	for i in legs.size():
		var d: Dictionary = f[i]
		d["foot"] = _ground(_home_local(i))
		d["swing"] = false
		d["wait"] = randf() * 0.15
	last_pos = rig.global_position
	seeded = true

func _neighbor_swinging(i: int) -> bool:
	var d: Dictionary = f[i]
	for j in legs.size():
		if j == i:
			continue
		var e: Dictionary = f[j]
		if not e["swing"]:
			continue
		var same_side: bool = e["sx"] == d["sx"] and absi(int(e["idx"]) - int(d["idx"])) == 1
		var opposite: bool = e["sx"] != d["sx"] and e["idx"] == d["idx"]
		if same_side or opposite:
			return true
	return false

## mode 0 camminata, 1 assalto (k 0..1: le anteriori si sollevano)
func update(delta: float, mode := 0, k := 0.0) -> void:
	if not rig.is_inside_tree():
		return
	if not seeded or rig.global_position.distance_to(last_pos) > 2.5:
		reseed()
	var vel_w := (rig.global_position - last_pos) / maxf(delta, 0.001)
	last_pos = rig.global_position
	var vel_l := rig.global_transform.basis.inverse() * vel_w
	vel_l /= maxf(rig.scale.x, 0.01)
	var spd := vel_l.length()
	swing_n = 0
	var lead := vel_l * 0.16
	if lead.length() > 0.6:
		lead = lead.normalized() * 0.6
	lead.y = 0.0
	for i in legs.size():
		var d: Dictionary = f[i]
		var hip := legs[i] as Node3D
		if mode == 1 and int(d["idx"]) == 0:
			# zampa anteriore sollevata nell'attacco: punta in alto davanti al corpo
			var hl := _home_local(i)
			var tgt_l := hl + Vector3(-float(d["sx"]) * 0.1, 0.55 + 0.7 * sin(k * PI), -0.55 - 0.4 * sin(k * PI))
			d["foot"] = rig.to_global(tgt_l)
			d["swing"] = false
			d["wait"] = 0.0
		elif mode == 1:
			# salto: le altre zampe si raccolgono sotto il corpo e si riappoggiano all'atterraggio
			d["foot"] = rig.to_global(_home_local(i) + Vector3(0.0, 0.6 * sin(k * PI), 0.0))
			d["swing"] = false
			d["wait"] = 0.0
		elif d["swing"]:
			swing_n += 1
			d["t"] = float(d["t"]) + delta
			var u := clampf(float(d["t"]) / float(d["dur"]), 0.0, 1.0)
			var us := u * u * (3.0 - 2.0 * u)
			var p: Vector3 = (d["from"] as Vector3).lerp(d["to"], us)
			p += rig.global_transform.basis.y.normalized() * (sin(u * PI) * ARC * rig.scale.x)
			d["foot"] = p
			if u >= 1.0:
				d["swing"] = false
				d["foot"] = d["to"]
				d["wait"] = randf() * 0.05
		else:
			d["wait"] = float(d["wait"]) - delta
			var home_l := _home_local(i)
			var foot_l := rig.to_local(d["foot"])
			var dist := Vector2(foot_l.x - home_l.x, foot_l.z - home_l.z).length()
			var too_far := (rig.to_local(d["foot"]) - (body.position + hip.position)).length() > (float(d["l1"]) + L2) * 0.97
			if (dist > float(d["thr"]) or too_far) and float(d["wait"]) <= 0.0 and (too_far or not _neighbor_swinging(i)):
				var tgt := _ground(home_l + lead)
				d["from"] = d["foot"]
				d["to"] = tgt
				d["t"] = 0.0
				d["dur"] = clampf(0.5 / (spd + 2.5), 0.11, 0.24) * randf_range(0.9, 1.15)
				d["swing"] = true
				d["thr"] = STEP_THR * randf_range(0.9, 1.2)
				swing_n += 1
		_ik(i, hip)
	# corpo: si abbassa mentre piu' zampe sono in volo e ondeggia verso il lato in volo
	var want_dip := 0.035 * float(swing_n) / 4.0
	dip = lerpf(dip, want_dip, minf(1.0, delta * 12.0))
	var sw := 0.0
	for i in legs.size():
		if f[i]["swing"]:
			sw += float(f[i]["sx"])
	sway = lerpf(sway, -sw * 0.012 * minf(1.0, spd * 0.3 + 0.3), minf(1.0, delta * 10.0))

## IK analitica a due segmenti nel piano verticale dell'anca
func _ik(i: int, hip: Node3D) -> void:
	var d: Dictionary = f[i]
	var sx: float = d["sx"]
	var l1: float = d["l1"]
	var p: Vector3 = body.to_local(d["foot"])
	var rel := p - hip.position
	hip.rotation.y = atan2(-rel.z * sx, rel.x * sx)
	var h := Vector2(rel.x, rel.z).length()
	var dy := rel.y
	var dd := clampf(Vector2(h, dy).length(), absf(l1 - L2) + 0.08, l1 + L2 - 0.02)
	var phi := atan2(h, dy)
	var alpha := acos(clampf((l1 * l1 + dd * dd - L2 * L2) / (2.0 * l1 * dd), -1.0, 1.0))
	var gam := acos(clampf((L2 * L2 + dd * dd - l1 * l1) / (2.0 * L2 * dd), -1.0, 1.0))
	var a := phi - alpha
	var t := phi + gam
	(hip.get_meta("fem") as Node3D).rotation.z = -sx * a
	(hip.get_meta("knee") as Node3D).rotation.z = -sx * (t - a)
