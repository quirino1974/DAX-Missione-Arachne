class_name Elevator
extends Node3D
## Pozzo con ascensore da riparare: generatore -> corrente -> leva in cima chiama la cabina -> leva in cabina per scendere/risalire.
## La cabina e' un AnimatableBody3D: il giocatore viaggia con lei.

const HALF := 1.4
var center := Vector3.ZERO
var fwd := Vector3.FORWARD      # direzione della galleria A verso il centro del pozzo
var right := Vector3.RIGHT      # direzione verso la galleria B
var ytop := 0.0
var ybot := 0.0
var cage: AnimatableBody3D
var cage_lamp: OmniLight3D
var cable: MeshInstance3D
var state := "top"              # bottom, top, moving.: la cabina parte IN CIMA, al piano dove arriva l'eroe (prima era parcheggiata 22 m sotto, al buio, e non si vedeva)
var powered := false
var gate_x: CollisionShape3D
var gate_z: CollisionShape3D
var gate_x_vis: Node3D
var gate_z_vis: Node3D
var top_gate_body: StaticBody3D
var top_gate_vis: Node3D
var guides_body: StaticBody3D
var lever_top_handle: Node3D      # ora e' la pulsantiera di chiamata in cima (il nome resta per route_bot)
var lever_cage_handle: Node3D     # pulsantiera di invio nella cabina
var panel_bottom: Node3D          # pulsantiera di chiamata in fondo (si chiama la cabina anche dal basso)
var panels: Array = []            # [{"root": Node3D, "btn": MeshInstance3D, "lamp": MeshInstance3D, "level": "top"|"bottom"|"cage", "bmat": StandardMaterial3D, "lmat": StandardMaterial3D}]
var beacon_t := 0.0
var gate_x_open_t: Tween
var gate_z_open_t: Tween
var shaft_lights: Array[OmniLight3D] = []
var ytot := 0.0
const MD := "res://assets/models/pista_e/"
const ROPE_TOP := 3.65          # quota (sopra il pianerottolo alto) della gola delle pulegge
const CAGE_ROPE_Y := 3.19       # bussola della fune sul giogo della cabina
const CW_X := -2.6              # contrappeso sul lato chiuso (-X della cabina)
var cw: AnimatableBody3D
var cw_blend := 0.0             # 0 = contrappeso a terra (fune spezzata), 1 = collegato
var cw_cable: MeshInstance3D
var rope_mat: StandardMaterial3D
var bulb_mat: StandardMaterial3D
var snd_loop: AudioStreamPlayer3D
var snd_fx: AudioStreamPlayer3D
var snd_creak: AudioStreamPlayer3D
var last_y := 0.0
var speed := 0.0
var creak_t := 3.0
var flick_t := 0.0
var seed_i := 0
var spie_node: MeshInstance3D
var rng := RandomNumberGenerator.new()

func setup(info: Dictionary) -> void:
	name = "Ascensore"
	center = info["center"]
	fwd = info["fwd"]
	right = info["right"]
	ytop = info["ytop"]
	ybot = info["ybot"]
	ytot = ytop + 4.6
	print("DAXELEV center=", center, " fwd=", fwd, " right=", right, " ytop=", ytop, " ybot=", ybot)
	rng.seed = 5
	var yaw := atan2(-fwd.x, -fwd.z)   # -Z locale = fwd
	_build_cage(yaw)
	_build_landing(yaw)
	_build_guides()
	_build_counterweight()
	_build_lights()
	_build_sound()
	_set_gates()
	last_y = cage.position.y
	if "--elevtest" in OS.get_cmdline_user_args():
		call_deferred("_ride_test")
	if "--elevview" in OS.get_cmdline_user_args():
		call_deferred("_view_test")

func basis_cage() -> Basis:
	return Basis(right, Vector3.UP, -fwd)

func _build_cage(_yaw: float) -> void:
	cage = AnimatableBody3D.new()
	cage.name = "Cabina"
	cage.sync_to_physics = true
	cage.transform = Transform3D(basis_cage(), Vector3(center.x, ytop if state == "top" else ybot, center.z))
	add_child(cage)
	var fl := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(HALF * 2, 0.25, HALF * 2)
	fl.shape = bs
	fl.position.y = -0.125
	cage.add_child(fl)
	# sponde fisse sui lati chiusi: -Z locale (verso il fondo) e -X locale
	for def in [[Vector3(0, 0.6, -HALF), Vector3(HALF * 2, 1.2, 0.1)], [Vector3(-HALF, 0.6, 0), Vector3(0.1, 1.2, HALF * 2)]]:
		var c := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = def[1]
		c.shape = b
		c.position = def[0]
		cage.add_child(c)
	# cancelli sui lati aperti: +X (verso B) e +Z (verso A)
	gate_x = CollisionShape3D.new()
	var bgx := BoxShape3D.new()
	bgx.size = Vector3(0.1, 1.3, HALF * 2)
	gate_x.shape = bgx
	gate_x.position = Vector3(HALF, 0.65, 0)
	cage.add_child(gate_x)
	gate_z = CollisionShape3D.new()
	var bgz := BoxShape3D.new()
	bgz.size = Vector3(HALF * 2, 1.3, 0.1)
	gate_z.shape = bgz
	gate_z.position = Vector3(0, 0.65, HALF)
	cage.add_child(gate_z)
	# aspetto: modello Blender (acciaio, rivetti, rete stirata, pannello comandi, lampada con gabbia)
	var res := load(MD + _lod("elevator_cage")) as PackedScene
	if res != null:
		var mdl := res.instantiate() as Node3D
		cage.add_child(mdl)
		var bulb := _find_mesh(mdl, "Lampadina")
		if bulb != null:
			bulb_mat = StandardMaterial3D.new()
			bulb_mat.albedo_color = Color(1.0, 0.8, 0.5)
			bulb_mat.emission_enabled = true
			bulb_mat.emission = Color(1.0, 0.75, 0.42)
			bulb_mat.emission_energy_multiplier = 0.15
			bulb.material_override = bulb_mat
		spie_node = _find_mesh(mdl, "Spie")
		if spie_node != null:
			spie_node.visible = false      # le spie del pannello restano spente finche' manca la corrente
	# cancelli visibili (rete a losanghe con telaio)
	gate_x_vis = _gate_visual(Vector3(HALF, 0, 0), true)
	gate_z_vis = _gate_visual(Vector3(0, 0, HALF), false)
	cage.add_child(gate_x_vis)
	cage.add_child(gate_z_vis)
	# colonna del pannello comandi: collisione (la colonna e' nel modello)
	var pcol := CollisionShape3D.new()
	var pbx := BoxShape3D.new()
	pbx.size = Vector3(0.46, 1.25, 0.26)
	pcol.shape = pbx
	pcol.position = Vector3(-1.0, 0.62, -1.2)
	cage.add_child(pcol)
	# pulsantiera di invio sulla colonna dei comandi (modello proprio tools/blender/pista_d/lift_panel.py): pulsante grande SEND LIFT e stop
	lever_cage_handle = _make_panel("lift_panel_send.glb", "cage")
	lever_cage_handle.position = Vector3(-1.0, 0.72, -1.2 + 0.13 + 0.03)
	cage.add_child(lever_cage_handle)
	var it := Interactable.new()
	it.prompt = "Send lift"
	it.reach = 1.9
	it.position = Vector3(-1.0, 1.0, -1.1)
	it.callback = Callable(self, "_cage_lever")
	it.zone = Callable(self, "_in_cab")      # USE in tutta la cabina, comunque si guardi (prima solo vicino alla colonna e guardandola)
	it.zone_wins = true                      # e le pulsantiere di chiamata, a portata da dentro, non lo sostituiscono
	it.label = Callable(self, "_cab_label")
	cage.add_child(it)
	cage_lamp = OmniLight3D.new()
	cage_lamp.light_color = Color(1.0, 0.75, 0.45)
	cage_lamp.light_energy = 0.0
	cage_lamp.omni_range = 7.5
	cage_lamp.omni_attenuation = 1.1
	cage_lamp.position = Vector3(0, 2.0, 0)
	cage.add_child(cage_lamp)
	# funi (cabina e contrappeso): texture a trefoli, la lunghezza cambia con la corsa
	rope_mat = StandardMaterial3D.new()
	rope_mat.albedo_texture = load(MD + "rope_albedo.png")
	rope_mat.normal_enabled = true
	rope_mat.normal_texture = load(MD + "rope_normal.png")
	rope_mat.roughness = 0.55
	rope_mat.metallic = 0.5
	rope_mat.uv1_scale = Vector3(1.0, 1.3, 1.0)
	cable = _make_rope()
	cw_cable = _make_rope()
	_update_cable()

func _make_rope() -> MeshInstance3D:
	var r := MeshInstance3D.new()
	r.mesh = preload("res://scripts/level/shell_kit.gd").mesh("lift_cable")
	r.material_override = rope_mat
	r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	r.extra_cull_margin = 60.0
	add_child(r)
	return r

## versione ALTA (28k triangoli la cabina) o MEDIA (decimata, senza rivetti, rete piu' larga, circa un terzo dei triangoli)
func _lod(base: String) -> String:
	return base + (".glb" if AutoQuality.rich() else "_med.glb")

func _find_mesh(n: Node, nm: String) -> MeshInstance3D:
	if n is MeshInstance3D and String(n.name).begins_with(nm):
		return n
	for c in n.get_children():
		var f := _find_mesh(c, nm)
		if f != null:
			return f
	return null

func _gate_visual(off: Vector3, along_z: bool) -> Node3D:
	var n := Node3D.new()
	n.position = off
	var res := load(MD + _lod("elevator_gate")) as PackedScene
	if res != null:
		var g := res.instantiate() as Node3D
		if along_z:
			g.rotation.y = PI * 0.5
		n.add_child(g)
	return n

func _make_lever_handle() -> Node3D:
	var h := Node3D.new()
	var rod := MeshInstance3D.new()
	var rm := BoxMesh.new()
	rm.size = Vector3(0.04, 0.4, 0.04)
	rod.mesh = rm
	rod.position.y = 0.2
	rod.material_override = Mats.plain(Color(0.55, 0.5, 0.45), 0.4, 0.8)
	h.add_child(rod)
	var knob := MeshInstance3D.new()
	var km := SphereMesh.new()
	km.radius = 0.055
	km.height = 0.11
	knob.mesh = km
	knob.position.y = 0.42
	knob.material_override = Mats.plain(Color(0.75, 0.1, 0.08), 0.5)
	h.add_child(knob)
	h.rotation.z = deg_to_rad(35)
	return h

## pulsantiera con pulsante grande animato (BtnMain) e lampada di stato (Spia); lvl = "top", "bottom" o "cage"
func _make_panel(fname: String, lvl: String) -> Node3D:
	var root := Node3D.new()
	var res := load("res://assets/models/pista_d/" + fname) as PackedScene
	var d := {"root": root, "level": lvl, "btn": null, "lamp": null}
	if res != null:
		var mdl := res.instantiate() as Node3D
		root.add_child(mdl)
		var btn := _find_mesh(mdl, "BtnMain")
		if btn != null:
			var bm := StandardMaterial3D.new()
			bm.albedo_color = Color(0.1, 0.12, 0.1)
			bm.emission_enabled = true
			bm.emission = Color(0.2, 0.9, 0.3)
			bm.emission_energy_multiplier = 0.0
			btn.material_override = bm
			d["btn"] = btn
			d["bmat"] = bm
		var lamp := _find_mesh(mdl, "Spia")
		if lamp != null:
			var lm := StandardMaterial3D.new()
			lm.albedo_color = Color(0.1, 0.05, 0.05)
			lm.emission_enabled = true
			lm.emission = Color(0.95, 0.15, 0.06)
			lm.emission_energy_multiplier = 0.0
			lamp.material_override = lm
			d["lamp"] = lamp
			d["lmat"] = lm
	panels.append(d)
	return root

## luci delle pulsantiere secondo lo stato: senza corrente spente; il pulsante pulsa piano quando e' usabile, la lampada e' verde se la cabina e' a quel piano
func _update_panels() -> void:
	for d in panels:
		var bm: StandardMaterial3D = d.get("bmat")
		var lm: StandardMaterial3D = d.get("lmat")
		var lvl: String = d["level"]
		if bm != null:
			if not powered:
				bm.emission_energy_multiplier = 0.0
			elif state == "moving":
				bm.emission = Color(0.95, 0.35, 0.08)
				bm.emission_energy_multiplier = 0.6
			else:
				bm.emission = Color(0.2, 0.9, 0.3) if lvl != "cage" else Color(0.95, 0.65, 0.12)
				bm.emission_energy_multiplier = 1.2 + 0.5 * sin(beacon_t * 3.0)
		if lm != null:
			var here := (lvl == "top" and state == "top") or (lvl == "bottom" and state == "bottom") or lvl == "cage"
			if not powered:
				lm.emission_energy_multiplier = 0.0
			elif state == "moving":
				lm.emission = Color(0.95, 0.55, 0.05)
				lm.emission_energy_multiplier = 1.0 if int(beacon_t * 3.0) % 2 == 0 else 0.1
			else:
				lm.emission = Color(0.1, 0.95, 0.25) if (here and lvl != "cage") else (Color(0.95, 0.15, 0.06) if lvl != "cage" else Color(0.1, 0.95, 0.25))
				lm.emission_energy_multiplier = 1.6 if here or lvl == "cage" else 0.7

## il pulsante grande affonda e si illumina forte per un istante
func _press_panel(root: Node3D) -> void:
	Sfx.play("click", -2.0, 0.8)
	for d in panels:
		if d["root"] != root:
			continue
		var btn: MeshInstance3D = d.get("btn")
		var bm: StandardMaterial3D = d.get("bmat")
		if btn == null:
			return
		var tw := create_tween()
		tw.tween_property(btn, "position:z", -0.018, 0.08)
		tw.tween_property(btn, "position:z", 0.0, 0.25).set_delay(0.25)
		if bm != null:
			bm.emission_energy_multiplier = 4.0

func _build_landing(_yaw: float) -> void:
	# piattaforma di legno dal bordo della galleria alla cabina, con parapetti
	var along0 := -(Layout.SHAFT_R - Layout.POKE) - 0.3   # distanza lungo fwd dal centro (negativa = verso A)
	var along1 := -HALF + 0.05
	var len := along1 - along0
	var mid := (along0 + along1) * 0.5
	var b := Basis(right, Vector3.UP, -fwd)
	var ctr := Vector3(center.x, ytop, center.z) + fwd * mid
	var body := StaticBody3D.new()
	body.name = "Pianerottolo"
	body.transform = Transform3D(b, ctr)
	add_child(body)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(HALF * 2 + 0.2, 0.3, len)
	cs.shape = bs
	cs.position.y = -0.15
	body.add_child(cs)
	for sx in [-1.0, 1.0]:
		var rc := CollisionShape3D.new()
		var rb := BoxShape3D.new()
		rb.size = Vector3(0.1, 2.6, len)      # alta: non si scavalca ne' si sale in cima (il bot e il giocatore salivano sul parapetto e cadevano nel pozzo)
		rc.shape = rb
		rc.position = Vector3(sx * (HALF + 0.1), 1.3, 0)
		body.add_child(rc)
	var wmb := MB.new(21)
	var smb := MB.new(22)
	var nplank := int(len / 0.3)
	for i in nplank:
		var z := -len * 0.5 + (i + 0.5) * len / nplank
		wmb.box(Transform3D(Basis.IDENTITY, Vector3(0, -0.06, z)), Vector3(HALF * 2 + 0.2, 0.1, len / nplank - 0.02), Color.WHITE.darkened(rng.randf() * 0.25))
	for sx in [-1.0, 1.0]:
		for i in 5:
			var z := -len * 0.5 + 0.2 + i * (len - 0.4) / 4.0
			smb.box(Transform3D(Basis.IDENTITY, Vector3(sx * (HALF + 0.1), 0.55, z)), Vector3(0.09, 1.1, 0.09), Color(0.36, 0.3, 0.2))
		wmb.box(Transform3D(Basis.IDENTITY, Vector3(sx * (HALF + 0.1), 1.05, 0)), Vector3(0.08, 0.08, len))
		wmb.box(Transform3D(Basis.IDENTITY, Vector3(sx * (HALF + 0.1), 0.6, 0)), Vector3(0.06, 0.06, len))
	# travi di sostegno sotto (si vedono guardando in basso)
	for sx in [-0.8, 0.8]:
		smb.box(Transform3D(Basis.IDENTITY, Vector3(sx, -0.4, 0)), Vector3(0.14, 0.2, len), Color(0.36, 0.3, 0.2))
	var m1 := MeshInstance3D.new()
	m1.mesh = wmb.commit(Mats.wood())
	body.add_child(m1)
	var m2 := MeshInstance3D.new()
	m2.mesh = smb.commit(Mats.metal())
	body.add_child(m2)
	# cancello di sicurezza tra pianerottolo e vuoto (attivo quando la cabina non e' in cima)
	top_gate_body = StaticBody3D.new()
	top_gate_body.transform = Transform3D(b, Vector3(center.x, ytop, center.z) + fwd * (-HALF + 0.12))
	add_child(top_gate_body)
	var gc := CollisionShape3D.new()
	var gb := BoxShape3D.new()
	gb.size = Vector3(HALF * 2 + 0.2, 1.4, 0.12)
	gc.shape = gb
	gc.position.y = 0.7
	top_gate_body.add_child(gc)
	top_gate_vis = Node3D.new()
	top_gate_body.add_child(top_gate_vis)
	var gres := load(MD + _lod("elevator_gate")) as PackedScene
	if gres != null:
		var gi := gres.instantiate() as Node3D
		gi.scale = Vector3((HALF * 2 + 0.2) / 2.8, 1.0, 1.0)
		top_gate_vis.add_child(gi)
	# leva di chiamata sul pianerottolo (parete destra)
	var lever_base := Node3D.new()
	lever_base.transform = Transform3D(b, Vector3(center.x, ytop, center.z) + fwd * (along0 + 1.6) + right * (HALF + 0.35))
	add_child(lever_base)
	lever_top_handle = _make_panel("lift_panel_call.glb", "top")
	lever_top_handle.position = Vector3(-0.05, 0.0, 0.0)
	lever_base.add_child(lever_top_handle)
	var it := Interactable.new()
	it.prompt = "Call lift"
	it.reach = 2.4        # la pulsantiera sta oltre il parapetto: si usa dal pianerottolo senza spingere contro la sponda
	it.position = Vector3(0.0, 0.95, 0.0)
	it.callback = Callable(self, "_top_lever")
	it.zone = Callable(self, "_at_top_landing")
	it.label = Callable(self, "_call_label").bind("top")
	lever_base.add_child(it)
	# pulsantiera di chiamata anche in fondo, accanto allo sbocco della galleria B (senza di lei la cabina rimaneva in cima)
	var bb := Basis(right, Vector3.UP, -fwd)
	panel_bottom = Node3D.new()
	panel_bottom.transform = Transform3D(bb, Vector3(center.x, ybot, center.z) + right * (HALF + 1.3) + fwd * 1.7)
	add_child(panel_bottom)
	var pb := _make_panel("lift_panel_call.glb", "bottom")
	panel_bottom.add_child(pb)
	var itb := Interactable.new()
	itb.prompt = "Call lift"
	itb.reach = 2.2
	itb.position = Vector3(0.0, 0.95, 0.0)
	itb.callback = Callable(self, "_bottom_call")
	itb.zone = Callable(self, "_at_shaft_floor")
	itb.label = Callable(self, "_call_label").bind("bottom")
	panel_bottom.add_child(itb)
	var pcol := StaticBody3D.new()
	var pcs := CollisionShape3D.new()
	var pbs := BoxShape3D.new()
	pbs.size = Vector3(0.32, 1.2, 0.3)
	pcs.shape = pbs
	pcs.position = Vector3(0, 0.6, 0)
	pcol.add_child(pcs)
	panel_bottom.add_child(pcol)

## zone d'uso dei comandi (p = posizione degli occhi dell'eroe)
func _in_cab(p: Vector3) -> bool:
	if state == "moving":
		return false
	var l := cage.to_local(p)
	return absf(l.x) <= HALF + 0.05 and absf(l.z) <= HALF + 0.05 and l.y > 0.2 and l.y < 3.0

## pianerottolo alto (e ultimo metro di galleria), solo se la cabina e' in fondo
func _at_top_landing(p: Vector3) -> bool:
	if state != "bottom":
		return false
	var rel := p - center
	var a := rel.dot(fwd)
	var h := p.y - ytop
	return h > 0.2 and h < 3.0 and absf(rel.dot(right)) < HALF + 0.3 and a > -(Layout.SHAFT_R - Layout.POKE) - 1.3 and a < -HALF

## fondo del pozzo e sbocco della galleria B, solo se la cabina e' in cima
func _at_shaft_floor(p: Vector3) -> bool:
	if state != "top":
		return false
	var h := p.y - ybot
	return h > 0.2 and h < 3.0 and Vector2(p.x - center.x, p.z - center.z).length() < Layout.SHAFT_R + 0.5

func _cab_label() -> String:
	if not powered:
		return "LIFT: NO POWER"
	if state == "moving":
		return "LIFT MOVING"
	return "LIFT: GO DOWN" if state == "top" else "LIFT: GO UP"

func _call_label(lvl: String) -> String:
	if not powered:
		return "LIFT: NO POWER"
	if state == lvl:
		return "LIFT HERE: STEP IN"
	return "LIFT MOVING" if state == "moving" else "CALL LIFT"

func _build_guides() -> void:
	# guide verticali agli angoli del pozzo e trave con puleggia in cima
	guides_body = StaticBody3D.new()
	guides_body.name = "CollisioneGuide"
	add_child(guides_body)
	var rail_mesh := _scene_mesh("elevator_rail.glb")
	var pos_list: Array[Transform3D] = []
	var rail_defs: Array = []          # [centro xz, quota alta]
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var p: Vector3 = center + right * (sx * (HALF + 0.25)) + fwd * (sz * (HALF + 0.25))
			var broken: bool = (sx > 0.0 and sz < 0.0)
			rail_defs.append([p, (ytop - 6.0) if broken else (ytop + 3.1)])
	# guide del contrappeso (due, ai lati della fune)
	for dz in [-0.5, 0.5]:
		var pc: Vector3 = center + right * CW_X + fwd * dz
		rail_defs.append([pc, ytop + 3.1])
	var yb0 := ybot - 0.3
	for d in rail_defs:
		var p: Vector3 = d[0]
		var top: float = d[1]
		var n := int(ceil((top - yb0) / 3.0))
		for i in n:
			pos_list.append(Transform3D(Basis.IDENTITY, Vector3(p.x, yb0 + i * 3.0, p.z)))
		var gcs := CollisionShape3D.new()
		var gbx := BoxShape3D.new()
		gbx.size = Vector3(0.12, top - ybot, 0.12)
		gcs.shape = gbx
		gcs.position = Vector3(p.x, (ybot + top) * 0.5, p.z)
		guides_body.add_child(gcs)
	if rail_mesh != null:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = rail_mesh
		mm.instance_count = pos_list.size()
		for i in pos_list.size():
			mm.set_instance_transform(i, pos_list[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.name = "GuideAcciaio"
		add_child(mmi)
	# telai di irrigidimento tra le quattro guide, lontano dai pianerottoli
	var bres := load(MD + "elevator_brace.glb") as PackedScene
	if bres != null:
		var yy := ybot + 6.0
		while yy < ytop - 6.0:
			var br := bres.instantiate() as Node3D
			br.transform = Transform3D(basis_cage(), Vector3(center.x, yy, center.z))
			add_child(br)
			yy += 6.0
	# testata: telaio, travi, due pulegge, fune sopra le pulegge, quadro del motore
	var hres := load(MD + "elevator_head.glb") as PackedScene
	if hres != null:
		var hd := hres.instantiate() as Node3D
		hd.transform = Transform3D(basis_cage(), Vector3(center.x, ytop, center.z))
		hd.name = "Testata"
		add_child(hd)
	# sbarre a vista lungo la parete (scala di servizio crollata)
	var wmb := MB.new(42)
	var base := center - fwd * (Layout.SHAFT_R - 0.6) + right * 1.6
	for i in 8:
		var yy := ytop - 1.5 - i * 0.6
		wmb.box(Transform3D(Basis(Vector3.UP, rng.randf_range(-0.2, 0.2)), Vector3(base.x, yy, base.z) + right * (i * 0.05)), Vector3(1.0, 0.07, 0.22))
	var wi := MeshInstance3D.new()
	wi.mesh = wmb.commit(Mats.wood())
	add_child(wi)

func _build_lights() -> void:
	for def in [[ytop + 2.6, 0.0], [ybot + 3.5, 0.6]]:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.8, 0.55)
		l.light_energy = def[1]
		l.omni_range = 16.0
		l.omni_attenuation = 1.2
		l.position = Vector3(center.x, def[0], center.z)
		add_child(l)
		shaft_lights.append(l)

func _scene_mesh(fname: String) -> Mesh:
	var res := load(MD + fname) as PackedScene
	if res == null:
		return null
	var inst := res.instantiate()
	var mi := _first_mesh(inst)
	var m: Mesh = mi.mesh if mi != null else null
	inst.free()
	return m

func _first_mesh(n: Node) -> MeshInstance3D:
	if n is MeshInstance3D:
		return n
	for c in n.get_children():
		var f := _first_mesh(c)
		if f != null:
			return f
	return null

func _build_counterweight() -> void:
	cw = AnimatableBody3D.new()
	cw.name = "Contrappeso"
	cw.sync_to_physics = true
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(0.7, 1.4, 0.8)
	cs.shape = bx
	cs.position.y = 0.7
	cw.add_child(cs)
	var res := load(MD + "elevator_cw.glb") as PackedScene
	if res != null:
		cw.add_child(res.instantiate())
	cw.transform = Transform3D(basis_cage(), center + right * CW_X + Vector3(0, ybot + 0.15, 0))
	add_child(cw)

func _build_sound() -> void:
	snd_loop = AudioStreamPlayer3D.new()
	var ls := load("res://assets/audio/pista_e/elevator_loop.wav") as AudioStreamWAV
	if ls != null:
		ls = ls.duplicate()
		ls.loop_mode = AudioStreamWAV.LOOP_FORWARD
		ls.loop_begin = 0
		ls.loop_end = int(ls.data.size() / 2)
		snd_loop.stream = ls
	snd_loop.bus = "Ambient"
	snd_loop.unit_size = 9.0
	snd_loop.volume_db = -80.0
	snd_loop.max_distance = 70.0
	cage.add_child(snd_loop)
	snd_fx = AudioStreamPlayer3D.new()
	snd_fx.bus = "SFX"
	snd_fx.unit_size = 10.0
	snd_fx.max_distance = 70.0
	cage.add_child(snd_fx)
	snd_creak = AudioStreamPlayer3D.new()
	snd_creak.bus = "Ambient"
	snd_creak.unit_size = 8.0
	snd_creak.stream = load("res://assets/audio/pista_e/elevator_creak.wav")
	snd_creak.position = Vector3(0, 3.2, 0)
	snd_creak.volume_db = -10.0
	cage.add_child(snd_creak)

func _fx(nm: String, db := -4.0) -> void:
	var st := load("res://assets/audio/pista_e/" + nm + ".wav") as AudioStream
	if st == null or snd_fx == null:
		return
	snd_fx.stream = st
	snd_fx.volume_db = db
	snd_fx.play()

func _process(delta: float) -> void:
	beacon_t += delta
	_update_panels()
	_update_cable()
	var dy := cage.position.y - last_y
	last_y = cage.position.y
	speed = lerpf(speed, absf(dy) / maxf(delta, 0.0001), minf(delta * 8.0, 1.0))
	# contrappeso: scende quando la cabina sale (e viceversa)
	var cwy := lerpf(ybot + 0.15, ybot + (ytop - cage.position.y) + 0.15, cw_blend)
	if cw != null:
		cw.position.y = cwy
	if snd_loop != null and snd_loop.stream != null:
		var k := clampf(speed / 4.0, 0.0, 1.0)
		snd_loop.volume_db = lerpf(-60.0, -6.0, sqrt(k))
		snd_loop.pitch_scale = 0.75 + 0.4 * k
		if state == "moving" and not snd_loop.playing:
			snd_loop.play()
		elif state != "moving" and k < 0.02 and snd_loop.playing:
			snd_loop.stop()
	if state == "moving":
		creak_t -= delta
		if creak_t <= 0.0 and snd_creak != null and snd_creak.stream != null:
			creak_t = randf_range(2.5, 5.5)
			snd_creak.pitch_scale = randf_range(0.8, 1.2)
			snd_creak.play()
		# la lampada ondeggia appena durante la corsa
		flick_t += delta
	if cage_lamp != null and powered:
		var fl := 1.0
		if state == "moving":
			fl = 1.0 + 0.06 * sin(flick_t * 17.0) + 0.04 * sin(flick_t * 41.0)
		cage_lamp.light_energy = 1.6 * fl * cage_power
		if bulb_mat != null:
			bulb_mat.emission_energy_multiplier = 2.2 * fl * cage_power
	elif bulb_mat != null and cage_lamp != null:
		# senza corrente: spia di emergenza rossa che lampeggia piano, cosi' la cabina in fondo al pozzo si vede dall'alto
		bulb_mat.emission = Color(1.0, 0.12, 0.05)
		bulb_mat.emission_energy_multiplier = 3.0 if fmod(beacon_t, 2.0) < 0.35 else 1.0      # La spia di emergenza non si spegne mai del tutto, la cabina si distingue sempre
		cage_lamp.light_color = Color(1.0, 0.25, 0.08)
		cage_lamp.light_energy = 1.8 if fmod(beacon_t, 2.0) < 0.35 else 0.9

var cage_power := 0.0

func _rope_set(r: MeshInstance3D, x: float, z: float, y0: float, y1: float) -> void:
	var len := maxf(y1 - y0, 0.1)
	r.scale = Vector3(1, len, 1)
	r.position = Vector3(x, y0 + len * 0.5, z)

func _update_cable() -> void:
	if cable == null:
		return
	var y0 := cage.position.y + CAGE_ROPE_Y
	var y1 := ytop + ROPE_TOP
	if state == "bottom" and not powered:
		y1 = y0 + 3.0      # cavo spezzato: pende dalla cabina
	_rope_set(cable, center.x, center.z, y0, y1)
	if cw_cable != null and cw != null:
		var cx: Vector3 = center + right * CW_X
		var c0 := cw.position.y + 1.55
		var c1 := ytop + ROPE_TOP
		if not powered and cw_blend < 0.01:
			c1 = c0 + 2.2
		_rope_set(cw_cable, cx.x, cx.z, c0, c1)
	# la texture segue la lunghezza: i trefoli non si stirano
	if rope_mat != null:
		rope_mat.uv1_scale = Vector3(1.0, maxf(cable.scale.y, 1.0) * 1.3, 1.0)

## cancelli: le reti salgono (aperti) e scendono (chiusi) con un colpo metallico, invece di comparire e sparire
func _set_gates(animate := false) -> void:
	var open_x := state == "bottom"
	var open_z := state == "top"
	gate_x.set_deferred("disabled", open_x)
	gate_z.set_deferred("disabled", open_z)
	_gate_move(gate_x_vis, open_x, animate)
	_gate_move(gate_z_vis, open_z, animate)
	top_gate_body.process_mode = Node.PROCESS_MODE_INHERIT
	for c in top_gate_body.get_children():
		if c is CollisionShape3D:
			c.set_deferred("disabled", state == "top")
	_gate_move(top_gate_vis, state == "top", animate)

func _gate_move(g: Node3D, open: bool, animate: bool) -> void:
	var y1 := 1.45 if open else 0.0
	if not animate:
		g.position.y = y1
		g.visible = not open
		return
	if absf(g.position.y - y1) < 0.01:
		return
	g.visible = true
	var tw := create_tween()
	tw.tween_property(g, "position:y", y1, 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func(): g.visible = not open)
	if g == gate_x_vis or g == gate_z_vis:
		Sfx.play("lever", -6.0, 0.7)

func power_on() -> void:
	powered = true
	if bulb_mat != null:
		bulb_mat.emission = Color(1.0, 0.75, 0.42)
	if cage_lamp != null:
		cage_lamp.light_color = Color(1.0, 0.75, 0.45)
	for l in shaft_lights:
		var tw := create_tween()
		tw.tween_property(l, "light_energy", 3.0, 1.5)
	var tw2 := create_tween()
	tw2.tween_property(self, "cage_power", 1.0, 1.5)
	if spie_node != null:
		spie_node.visible = true
	var tw3 := create_tween()
	tw3.tween_property(self, "cw_blend", 1.0, 3.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_fx("elevator_start", -8.0)
	_update_cable()

func _top_lever() -> void:
	_press_panel(lever_top_handle)
	if not powered:
		GameState.say("MSG_LEVER_NOPOWER")
		return
	if state == "bottom":
		GameState.say("MSG_CAGE_COMING")
		_move_to("top")
	elif state == "top":
		GameState.say("MSG_CAGE_READY")

## pulsantiera in fondo: chiama la cabina in basso
func _bottom_call() -> void:
	_press_panel(panel_bottom)
	if not powered:
		GameState.say("MSG_LEVER_NOPOWER")
		return
	if state == "top":
		GameState.say("MSG_CAGE_COMING")
		_move_to("bottom")
	elif state == "bottom":
		GameState.say("MSG_CAGE_READY")

func _cage_lever() -> void:
	_press_panel(lever_cage_handle)
	if not powered:
		GameState.say("MSG_LEVER_NOPOWER")
		return
	if state == "moving":
		return
	GameState.say("MSG_GOING_DOWN" if state == "top" else "MSG_CAGE_COMING")
	_move_to("bottom" if state == "top" else "top")

func _move_to(target: String) -> void:
	if state == "moving":
		return
	state = "moving"
	_set_gates(true)
	var y1 := ytop if target == "top" else ybot
	var dist := absf(cage.position.y - y1)
	var dur := clampf(dist / 3.6 + 2.5, 6.0, 18.0)
	_fx("elevator_start", -4.0)
	var tw := create_tween()
	tw.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)       # la cabina e' un corpo fisico: si muove con la fisica, senza scatti per chi viaggia su di lei
	tw.tween_interval(1.1)                                   # sgancio del freno prima di partire
	tw.tween_property(cage, "position:y", y1, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func():
		state = target
		_set_gates(true)
		_fx("elevator_stop", -3.0)
		if target == "top":
			GameState.say("MSG_CAGE_READY"))


func _shot(nm: String) -> void:
	var dir := "user://"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shotdir="):
			dir = a.substr(10)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, nm])
	print("DAXELEVSHOT ", nm)

## foto da una camera esterna posta a una quota rispetto alla cabina (per vedere la cabina che si muove): da sopra sul pianerottolo o da sotto
func _ext_shot(nm: String, pos: Vector3, look: Vector3) -> void:
	var pl := get_tree().get_first_node_in_group("player") as Node3D
	var prev := get_viewport().get_camera_3d()
	var cam := Camera3D.new()
	cam.fov = 75
	add_child(cam)
	cam.global_position = pos
	cam.look_at(look, Vector3.UP)
	cam.make_current()
	await get_tree().process_frame
	await _shot(nm)
	if prev != null:
		prev.make_current()
	cam.queue_free()

## prova (--elevtest, con --powered): foto del pianerottolo e della pulsantiera, poi eroe e Rex in cabina: discesa e risalita con foto durante la corsa, log delle quote relative alla cabina
func _ride_test() -> void:
	await get_tree().create_timer(14.0).timeout
	var pl := get_tree().get_first_node_in_group("player") as Node3D
	var dog := get_tree().get_first_node_in_group("dog999") as Node3D
	if pl == null:
		print("DAXRIDE eroe non trovato")
		return
	var yaw_b := atan2(-right.x, -right.z)
	# 1) pianerottolo in cima: la cabina e' in cima (--powered), si vede la pulsantiera
	var d0 := fwd
	if pl.has_method("teleport"):
		var land: Vector3 = center + fwd * (-3.3) + right * 0.3
		pl.teleport(Vector3(land.x, ytop + 0.12, land.z), atan2(-d0.x, -d0.z), deg_to_rad(-6))
	await get_tree().create_timer(2.0).timeout
	await _shot("e01_pianerottolo_cabina_in_cima")
	var along0 := -(Layout.SHAFT_R - Layout.POKE) - 0.3
	var panel_p: Vector3 = center + fwd * (along0 + 1.6) + right * (HALF + 0.35)
	if pl.has_method("teleport"):
		var st: Vector3 = panel_p - fwd * 1.3 - right * 1.3
		var dd := (panel_p - st)
		dd.y = 0.0
		pl.teleport(Vector3(st.x, ytop + 0.12, st.z), atan2(-dd.x, -dd.z), deg_to_rad(-6))
	await get_tree().create_timer(1.2).timeout
	await _shot("e02_pulsantiera_chiamata")
	# 2) in cabina, davanti alla pulsantiera di invio
	var bc := basis_cage()
	if pl.has_method("teleport"):
		var inpos := cage.global_position + bc * Vector3(0.2, 0.12, 0.7)
		var dw := bc * Vector3(-1.2, 0.0, -1.7)
		pl.teleport(inpos, atan2(-dw.x, -dw.z), deg_to_rad(-14))
	if dog != null:
		dog.global_position = cage.global_position + bc * Vector3(0.6, 0.2, 0.9)
	await get_tree().create_timer(1.5).timeout
	await _shot("e03_cabina_pulsantiera_invio")
	if pl.has_method("teleport"):
		pl.teleport(cage.global_position + bc * Vector3(0.2, 0.12, 0.7), yaw_b + deg_to_rad(25), deg_to_rad(6))
	await get_tree().create_timer(1.0).timeout
	for leg in ["bottom", "top"]:
		_cage_lever()      # il pulsante di invio nella cabina (giu' alla prima corsa, su alla seconda)
		var t := 0.0
		var shots_done := {}
		while state == "moving" or t < 5.0:
			await get_tree().create_timer(0.5).timeout
			t += 0.5
			var ry := pl.global_position.y - cage.global_position.y
			var dy := (dog.global_position.y - cage.global_position.y) if dog != null else 99.0
			var dx := (dog.global_position - cage.global_position).length() if dog != null else 99.0
			print("DAXRIDE %s t=%.1f cage=%.2f eroe_rel=%.2f rex_rel=%.2f rex_dist=%.2f" % [leg, t, cage.global_position.y, ry, dy, dx])
			for st in [4.0, 8.0, 12.0]:
				if t >= st and not shots_done.has(st) and state == "moving":
					shots_done[st] = true
					await _shot("e04_%s_a%d_a_bordo" % [leg, int(st)])
					# dall'esterno: camera sul bordo alto del pozzo (discesa) o sul fondo (risalita)
					if leg == "bottom":
						await _ext_shot("e05_%s_a%d_dall_alto" % [leg, int(st)], Vector3(center.x, ytop + 1.3, center.z) - fwd * 0.9, cage.global_position + Vector3(0, 1.0, 0))
					else:
						await _ext_shot("e05_%s_a%d_dal_fondo" % [leg, int(st)], Vector3(center.x, ybot + 1.2, center.z) + right * 3.4 + fwd * 1.0, cage.global_position + Vector3(0, 1.4, 0))
			if t > 60.0:
				break
		await _shot("e06_%s_arrivo_cancello_aperto" % leg)
		if pl.has_method("teleport"):
			pl.teleport(cage.global_position + Vector3(0.3, 0.12, 0.2), yaw_b + deg_to_rad(25), deg_to_rad(8))
	# 3) cabina vuota richiamata dal basso: l'eroe e' alla pulsantiera in fondo, preme CALL LIFT e la cabina scende
	if pl.has_method("teleport"):
		var pb: Vector3 = panel_bottom.global_position + panel_bottom.global_transform.basis.z * 1.3
		var dd2: Vector3 = panel_bottom.global_position - pb
		dd2.y = 0.0
		pl.teleport(Vector3(pb.x, ybot + 0.12, pb.z), atan2(-dd2.x, -dd2.z), deg_to_rad(-8))
	await get_tree().create_timer(1.5).timeout
	await _shot("e07_pulsantiera_in_fondo")
	_bottom_call()
	var t3 := 0.0
	var ext3 := false
	while state == "moving" or t3 < 3.0:
		await get_tree().create_timer(0.5).timeout
		t3 += 0.5
		if t3 >= 5.0 and not ext3 and state == "moving":
			ext3 = true
			await _ext_shot("e08_richiamo_dal_basso_cabina_in_arrivo", Vector3(center.x, ybot + 1.2, center.z) + right * 3.4 + fwd * 1.0, cage.global_position + Vector3(0, 1.4, 0))
		if t3 > 60.0:
			break
	await _shot("e09_cabina_arrivata_in_fondo")
	print("DAXRIDE fine")
	get_tree().quit()


## prova (elevview): foto dal punto di vista dell'eroe, con e senza torcia, in tutte le situazioni:
## (a) in cima al pozzo prima della corrente, (b) dopo corrente e chiamata (cabina in arrivo), (c) in fondo al pozzo, (d) dentro la cabina in discesa e in salita.
func _view_test() -> void:
	await get_tree().create_timer(14.0).timeout
	var pl := get_tree().get_first_node_in_group("player") as Node3D
	if pl == null or not pl.has_method("teleport"):
		return
	var yaw_f := atan2(-fwd.x, -fwd.z)
	var yaw_r := atan2(-right.x, -right.z)
	var land: Vector3 = Vector3(center.x, ytop + 0.12, center.z) + fwd * (-3.3)
	# (a) in cima, prima della corrente
	for tc in [true, false]:
		GameState.torch_on = tc
		var tn := "torcia" if tc else "buio"
		pl.teleport(land, yaw_f, deg_to_rad(-8))
		await get_tree().create_timer(1.2).timeout
		await _shot("v_a1_cima_%s_avanti" % tn)
		pl.teleport(land + fwd * 1.5, yaw_f, deg_to_rad(-35))
		await get_tree().create_timer(1.0).timeout
		await _shot("v_a2_cima_%s_giu" % tn)
	print("DAXVIEW a: stato=%s cabina_y=%.2f ytop=%.2f ybot=%.2f" % [state, cage.global_position.y, ytop, ybot])
	GameState.torch_on = true
	# (b) corrente e chiamata
	if not powered:
		power_on()
	await get_tree().create_timer(2.0).timeout
	pl.teleport(land + fwd * 1.2, yaw_f, deg_to_rad(-30))
	if state == "bottom":
		_top_lever()
	else:
		await _shot("v_b0_cima_corrente_cabina_gia_in_cima")
	var t := 0.0
	var k := 0
	while state == "moving" and t < 40.0:
		await get_tree().create_timer(2.0).timeout
		t += 2.0
		await _shot("v_b1_chiamata_%d" % k)
		k += 1
	await get_tree().create_timer(1.5).timeout
	pl.teleport(land + fwd * 1.0, yaw_f, deg_to_rad(-12))
	await get_tree().create_timer(1.0).timeout
	await _shot("v_b2_cabina_arrivata_in_cima")
	# (d) dentro la cabina, discesa con e senza torcia
	var bc := basis_cage()
	var inpos: Vector3 = cage.global_position + bc * Vector3(0.2, 0.12, 0.7)
	for tc in [true, false]:
		GameState.torch_on = tc
		var tn := "torcia" if tc else "buio"
		if state == "top":
			pl.teleport(cage.global_position + bc * Vector3(0.2, 0.12, 0.7), yaw_r + deg_to_rad(25), deg_to_rad(4))
			await get_tree().create_timer(1.0).timeout
			await _shot("v_d0_in_cabina_ferma_%s" % tn)
			var dcol: Vector3 = bc * Vector3(-1.2, 0.0, -1.9)
			pl.teleport(cage.global_position + bc * Vector3(0.4, 0.12, 0.5), atan2(-dcol.x, -dcol.z), deg_to_rad(-8))
			await get_tree().create_timer(1.0).timeout
			await _shot("v_d0b_in_cabina_colonna_comandi_%s" % tn)
			var dpl: Vector3 = bc * Vector3(0.0, 0.0, 1.0)
			pl.teleport(cage.global_position + bc * Vector3(0.0, 0.12, -0.3), atan2(-dpl.x, -dpl.z), deg_to_rad(28))
			await get_tree().create_timer(1.0).timeout
			await _shot("v_d0c_in_cabina_targa_tetto_%s" % tn)
			_cage_lever()
			t = 0.0
			var shot_n := 0
			while state == "moving" and t < 40.0:
				await get_tree().create_timer(2.5).timeout
				t += 2.5
				if shot_n < 3:
					await _shot("v_d1_discesa_%s_%d" % [tn, shot_n])
					shot_n += 1
		else:
			pl.teleport(cage.global_position + bc * Vector3(0.2, 0.12, 0.7), yaw_r + deg_to_rad(25), deg_to_rad(4))
			await get_tree().create_timer(1.0).timeout
			await _shot("v_d0_in_cabina_ferma_%s" % tn)
			_cage_lever()
			t = 0.0
			var shot_n2 := 0
			while state == "moving" and t < 40.0:
				await get_tree().create_timer(2.5).timeout
				t += 2.5
				if shot_n2 < 3:
					await _shot("v_d2_salita_%s_%d" % [tn, shot_n2])
					shot_n2 += 1
		await get_tree().create_timer(1.5).timeout
	# (c) in fondo al pozzo: se la cabina e' su, si chiama dal basso e la si vede scendere
	GameState.torch_on = true
	if state == "top":
		_cage_lever()
		while state == "moving":
			await get_tree().create_timer(1.0).timeout
	var bot: Vector3 = Vector3(center.x, ybot + 0.12, center.z) + right * 4.2
	for tc in [true, false]:
		GameState.torch_on = tc
		var tn := "torcia" if tc else "buio"
		pl.teleport(bot, atan2(right.x, right.z), deg_to_rad(-3))
		await get_tree().create_timer(1.0).timeout
		await _shot("v_c1_fondo_%s_cabina_ferma" % tn)
		pl.teleport(bot, atan2(right.x, right.z), deg_to_rad(25))
		await get_tree().create_timer(1.0).timeout
		await _shot("v_c2_fondo_%s_guardo_su" % tn)
	GameState.torch_on = true
	pl.teleport(bot, atan2(right.x, right.z), deg_to_rad(8))
	_bottom_call()
	t = 0.0
	var k3 := 0
	while state == "moving" and t < 40.0:
		await get_tree().create_timer(2.5).timeout
		t += 2.5
		await _shot("v_c3_fondo_chiamata_%d" % k3)
		k3 += 1
	print("DAXVIEW fine stato=%s cabina_y=%.2f" % [state, cage.global_position.y])
	get_tree().quit()
