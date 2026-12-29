extends RefCounted
## ("studia movimenti piu' naturali per i mutanti che attaccano", "mutanti uccisi o colpiti senza braccia alzate"):
## misure sulla mesh deformata di tutte le varianti (morte), contraccolpo, colpo insieme al danno, piedi che non pattinano.
## Da solo: DAX_ONLY_FG=1.

const VARS: Array[String] = ["", "cave2", "cave3", "base1", "base2"]
const DEATHS: Array[String] = ["death", "death_b", "death_dumdum"]
const DT := 1.0 / 60.0

class Dummy:
	extends Node3D

static func _make(st: Node, variant: String, tgt: Node3D) -> Enemy:
	Enemy.mut_variant = variant
	var e := Enemy.make("mutant", GameState.convoy_node, tgt)
	st.add_child(e)
	e.set_physics_process(false)
	e.set_process(false)
	e.global_position = Vector3(0, 300, 0)      # in aria, lontano dal livello: si misura solo la posa
	var ap: AnimationPlayer = e.rig["ap"]
	ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	return e

## vertici deformati dallo scheletro: [y minima, y massima di tutto il corpo, y massima di braccia e mani], riferite ai piedi del nemico
static func _skin_bounds(e: Enemy, poses: Array) -> Array:
	var sk: Skeleton3D = e.find_children("*", "Skeleton3D", true, false)[0]
	var lo := 1e9
	var hi := -1e9
	var arm := -1e9
	for n in e.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.skin == null:
			continue
		var mats: Array[Transform3D] = []
		var is_arm: Array[bool] = []
		for j in mi.skin.get_bind_count():
			var bi := mi.skin.get_bind_bone(j)
			if bi < 0:
				bi = sk.find_bone(mi.skin.get_bind_name(j))
			var nm := String(sk.get_bone_name(bi))
			is_arm.append(nm.contains("forearm") or nm.contains("hand"))      # gomito, avambraccio e mano (la spalla di chi giace segue il torace)
			var gp: Transform3D = poses[bi] if not poses.is_empty() else sk.get_bone_global_pose(bi)
			mats.append(e.global_transform.affine_inverse() * sk.global_transform * gp * mi.skin.get_bind_pose(j))
		for s in mi.mesh.get_surface_count():
			var a := mi.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var b: PackedInt32Array = a[Mesh.ARRAY_BONES]
			var w: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
			var per := b.size() / maxi(v.size(), 1)
			for i in v.size():
				var p := Vector3.ZERO
				var arm_w := 0.0
				for k in per:
					var wk := w[i * per + k]
					if wk > 0.0:
						p += (mats[b[i * per + k]] * v[i]) * wk
						if is_arm[b[i * per + k]]:
							arm_w += wk
				lo = minf(lo, p.y)
				hi = maxf(hi, p.y)
				if arm_w > 0.6:
					arm = maxf(arm, p.y)
	return [lo, hi, arm]

static func _step(e: Enemy, physics: bool) -> void:
	if physics:
		e._physics_process_impl(DT)
		e.velocity = Vector3.ZERO
	e._process_impl(DT)
	(e.rig["ap"] as AnimationPlayer).advance(DT)

static func run(st: Node, _cv: Convoy, _pl: Node3D) -> void:
	var tree := st.get_tree()
	var tgt := Dummy.new()
	st.add_child(tgt)
	var god := GameState.god
	var hp0 := GameState.health
	GameState.god = true

	# ---- morti: corpo afflosciato a terra, nessun arto sollevato, per ogni variante e tipo di colpo
	var worst_hi := 0.0
	var worst_arm := 0.0
	var worst_lo := 0.0
	var bad: Array = []
	for v in VARS:
		for d in DEATHS:
			var e := _make(st, v, tgt)
			var ap: AnimationPlayer = e.rig["ap"]
			# muore a meta' di un colpo, col braccio alzato
			ap.play("attack")
			ap.seek(0.27, true)
			e.hp = 1
			if d == "death_dumdum":
				e.kill_dumdum()
			else:
				e.take_damage(9)
			e._process_impl(DT)
			e._mut_clip = d      # si provano tutte e tre le clip, qualunque sia quella scelta a sorte
			ap.play(d, 0.14)
			for i in 150:
				_step(e, false)
			var b := _skin_bounds(e, [])
			worst_lo = minf(worst_lo, b[0])
			worst_hi = maxf(worst_hi, b[1])
			worst_arm = maxf(worst_arm, b[2])
			if b[0] < -0.06 or b[1] > 0.68 or b[2] > 0.45 or e.state != Enemy.S.DEAD:
				bad.append("%s/%s %.2f %.2f %.2f" % [v if v != "" else "spedizione", d, b[0], b[1], b[2]])
			e.free()
	st.check("mutanti (FG): da morti stanno a terra, 5 varianti x 3 morti (punto piu' alto %.2f m, gomiti e mani %.2f m, piu' basso %.2f) %s" % [worst_hi, worst_arm, worst_lo, ", ".join(bad)], bad.is_empty())

	# ---- colpito in ogni fase di ogni attacco: il braccio scende, niente pose congelate
	var raised: Array = []
	var dropped := 0
	var cases := 0
	for clip in Enemy.MUT_ATTACKS:
		for phase in [0.1, 0.27, 0.4, 0.57, 0.9]:
			var e := _make(st, "", tgt)
			var ap: AnimationPlayer = e.rig["ap"]
			var sk: Skeleton3D = e.find_children("*", "Skeleton3D", true, false)[0]
			var hands := [sk.find_bone("hand.R"), sk.find_bone("hand.L")]
			if hands[0] < 0:
				hands = [sk.find_bone("hand_R"), sk.find_bone("hand_L")]
			var seen := {"y": 0.0, "min": 99.0}
			var grab := func() -> void:
				var top := maxf(sk.get_bone_global_pose(hands[0]).origin.y, sk.get_bone_global_pose(hands[1]).origin.y)
				seen["y"] = top
				seen["min"] = minf(seen["min"], top)
			sk.skeleton_updated.connect(grab)
			ap.play(clip)
			ap.seek(phase, true)
			await tree.process_frame
			await tree.process_frame
			var y0: float = seen["y"]
			var fl: SkeletonModifier3D = e.rig["flinch"]
			seen["min"] = 99.0
			for k in 4:      # raffica: quattro colpi ravvicinati
				fl.call("kick", 1.0)
				await tree.create_timer(0.03).timeout
			await tree.create_timer(0.15).timeout
			cases += 1
			if float(seen["min"]) < y0 - 0.03 or y0 < 1.15:      # la mano piu' alta scende, o era gia' bassa
				dropped += 1
			# fine del colpo senza piu' la preda: torna alla posa di riposo, mani basse
			e.state = Enemy.S.IDLE
			tgt.global_position = Vector3(0, 300, 40)
			for i in 40:
				e._process_impl(DT)
				ap.advance(DT)
			await tree.create_timer(0.9).timeout
			var y2: float = seen["y"]
			if y2 > 1.15:
				raised.append("%s@%.2f %.2f" % [clip, phase, y2])
			e.free()
	st.check("mutanti (FG): il colpo subito abbassa le braccia alzate (%d fasi su %d)" % [dropped, cases], dropped == cases)
	st.check("mutanti (FG): dopo i colpi, in ogni fase dei tre attacchi, le mani tornano basse %s" % ", ".join(raised), raised.is_empty())

	# ---- il contatto del colpo cade sul danno
	var e := _make(st, "", tgt)
	var ap: AnimationPlayer = e.rig["ap"]
	tgt.global_position = e.global_position + Vector3(0, 0, -1.1)
	e.state = Enemy.S.CHASE
	var errs: Array = []
	var used := {}
	for i in 600:      # 10 s di attacco
		e._physics_process_impl(DT)
		e.velocity = Vector3.ZERO
		if e.mut_struck:
			var pos := ap.current_animation_position if Enemy.MUT_ATTACKS.has(String(ap.current_animation)) else -1.0
			errs.append(absf(pos - Enemy.MUT_CONTACT))
			used[String(ap.current_animation)] = true
		e._process_impl(DT)
		ap.advance(DT)
	var worst := 0.0
	for q in errs:
		worst = maxf(worst, q)
	st.check("mutanti (FG): il colpo tocca quando arriva il danno (%d colpi, scarto massimo %.3f s, %d attacchi diversi)" % [errs.size(), worst, used.size()], errs.size() >= 7 and worst <= 0.07 and used.size() >= 2)
	e.free()

	# ---- camminata e corsa: il piede d'appoggio non pattina
	for c in [["walk", 1.7], ["run", 2.3], ["run", 2.75]]:
		e = _make(st, "", tgt)
		ap = e.rig["ap"]
		tgt.global_position = Vector3(0, 300, 40)
		e.state = Enemy.S.SEARCH
		var sk: Skeleton3D = e.find_children("*", "Skeleton3D", true, false)[0]
		var feet := [sk.find_bone("foot.R"), sk.find_bone("foot.L")]
		if feet[0] < 0:
			feet = [sk.find_bone("foot_R"), sk.find_bone("foot_L")]
		var prev := [Vector3.ZERO, Vector3.ZERO]
		var sum := 0.0
		var n := 0
		var spd: float = c[1]
		for i in 120:
			e.velocity = Vector3(0, 0, -spd)
			e.global_position.z -= spd * DT
			e._process_impl(DT)
			ap.advance(DT)
			for k in 2:
				var p: Vector3 = sk.global_transform * sk.get_bone_global_pose(feet[k]).origin
				var y := p.y - e.global_position.y
				if i > 30 and y < 0.125 and prev[k].y - e.global_position.y < 0.125:
					sum += absf(p.z - prev[k].z) / DT
					n += 1
				prev[k] = p
		var slide := sum / maxf(n, 1.0)
		st.check("mutanti (FG): %s a %.2f m/s, il piede a terra scivola %.2f m/s (meno di un quarto del passo)" % [c[0], spd, slide], n > 10 and slide < spd * 0.25)
		e.free()
	tgt.queue_free()
	GameState.god = god
	GameState.health = hp0
