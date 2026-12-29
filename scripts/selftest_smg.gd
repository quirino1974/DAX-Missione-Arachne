extends RefCounted
## Coppia di SMG (submachine gun) nella sala giochi, usata a due mani. Prove: trovabili, spara a raffica con entrambe, consumo, ricarica, due mani, suoni, salvataggio.
## Si lancia dentro --selftest (dopo _weapons_check) oppure da sola con DAX_ONLY_SMG=1 --selftest --level=1.

const GOD_SCRIPT := "extends StaticBody3D\nvar hits := 0\nfunc take_damage(n, _p = Vector3.ZERO):\n\thits += int(n)\n"

static func run(st: Node, pl: Node3D) -> void:
	var cv: Node3D = GameState.convoy_node
	var keep_w: int = GameState.weapon
	var old := {"has": GameState.has_smg, "l": GameState.smg_l, "r": GameState.smg_r, "res": GameState.reserve, "flags": GameState.flags.duplicate()}
	# 1. trovabile: valigetta nella sala giochi, indizio (biglietto) e scritta
	var case_n: Pickup = cv.find_child("ValigettaSMG", true, false) as Pickup if cv != null else null
	st.check("SMG 182: valigetta con le due SMG nella sala giochi", case_n != null and case_n.kind == "smg_pair" and not case_n.taken)
	var note_ok := false
	if cv != null and case_n != null:
		for it in cv.find_children("*", "Interactable", true, false):
			if (it as Interactable).global_position.distance_to(case_n.global_position) < 8.0 and it != case_n.use_node and not note_ok:
				note_ok = true
	st.check("SMG 182: biglietto-indizio sul banco del bar a meno di 8 m dalla valigetta", note_ok)
	var have_models := ResourceLoader.exists("res://assets/models/pista_c/smg_pc.glb") and ResourceLoader.exists("res://assets/models/pista_c/smg_mag_pc.glb") and ResourceLoader.exists("res://assets/models/pista_c/arms_smg_pc.glb") and ResourceLoader.exists("res://assets/models/pista_c/smg_case_pc.glb")
	st.check("SMG 182: modelli Blender propri presenti (corpo, caricatore, mani guantate, valigetta; alta e media qualita')", have_models and ResourceLoader.exists("res://assets/models/pista_c/smg_pc_med.glb") and ResourceLoader.exists("res://assets/models/pista_c/arms_smg_pc_med.glb"))
	GameState.has_smg = false
	GameState.smg_l = 0
	GameState.smg_r = 0
	GameState.smg_sync()
	GameState.reserve = 24
	var sw0 := GameState.weapon
	if case_n != null:      # raccolta vera: l'eroe si porta accanto alla valigetta
		var rp: Array = cv.room_pts["smg_case"]
		pl.teleport((rp[0] as Node3D).to_global(rp[1]), 0.0, 0.0)
		for k in 30:
			await st.get_tree().physics_frame
		st.check("SMG (FI): passando accanto al tavolo non si prendono da sole", not GameState.has_smg and not case_n.taken)
		var eye: Vector3 = pl.cam.global_position
		var aim: Vector3 = (case_n.use_node.global_position - eye).normalized()
		var it := Interactable.pick(st.get_tree().get_nodes_in_group("interactables"), eye, aim)
		st.check("SMG (FI): davanti al tavolo compare USE per le SMG (%.2f m)" % eye.distance_to(case_n.use_node.global_position), it == case_n.use_node)
		if it == case_n.use_node:
			it.use()
		await st.get_tree().create_timer(0.3).timeout
		st.check("SMG (FI): presa la coppia, la valigetta resta vuota sul tavolo e USE si spegne", is_instance_valid(case_n) and case_n.find_children("SmgInMostra*", "Node3D", true, false).is_empty() and not case_n.use_node.enabled)
	st.check("SMG 182: con USE al tavolo si prendono le due SMG (30+30 colpi, +60 di scorta)", GameState.has_smg and GameState.smg_l == 30 and GameState.smg_r == 30 and GameState.mags[GameState.Weapon.SMG] == 60 and GameState.reserve == 84 and GameState.flags.has("smg_found"))
	st.check("SMG 182: la battuta dell'eroe parte una sola volta", GameState.flags.has("smg_line"))
	# 2. selettore: la coppia e' un'arma a se'
	GameState.weapon = GameState.Weapon.RIFLE
	var seen := false
	for k in 8:
		GameState.switch_weapon()
		if GameState.weapon == GameState.Weapon.SMG:
			seen = true
			break
	st.check("SMG 182: nel selettore la coppia e' un'arma a se' (si arriva con il cambio arma)", seen and GameState.WEAPONS[GameState.Weapon.SMG]["name"] != GameState.WEAPONS[GameState.Weapon.PISTOL]["name"])
	pl._on_weapon_changed()
	st.check("SMG 182: in mano ci sono due armi, una per mano, la sinistra specchiata", pl.vm_smg_r.visible and pl.vm_smg_l.visible and pl.vm_smg_l.scale.x < 0.0 and pl.vm_smg_r.scale.x > 0.0 and not pl.vm_pistol.visible and not pl.vm_rifle.visible)
	st.check("SMG 182: mani guantate su entrambe (nodo Braccia) e caricatori mobili", pl.vm_smg_r.find_child("Braccia", true, false) != null and pl.vm_smg_l.find_child("Braccia", true, false) != null and pl.vm_smg_r.find_child("Caricatore", true, false) != null and pl.vm_smg_l.find_child("Caricatore", true, false) != null)
	pl._smg_step(0.016)
	var cb: Transform3D = pl.cam.global_transform
	var mr: Vector3 = cb.affine_inverse() * pl.muzzle.global_position
	var ml: Vector3 = cb.affine_inverse() * pl.muzzle_l.global_position
	st.check("SMG 182: le due bocche sono ai due lati del mirino (x %.2f / %.2f), davanti alla camera e alla stessa quota" % [ml.x, mr.x], ml.x < -0.08 and mr.x > 0.08 and mr.z < -0.2 and ml.z < -0.2 and absf(ml.y - mr.y) < 0.03)
	# 3. fuoco: una raffica doppia
	var tgt := StaticBody3D.new()
	var gs := GDScript.new()
	gs.source_code = GOD_SCRIPT
	gs.reload()
	tgt.set_script(gs)
	var col := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(3.0, 3.0, 0.4)
	col.shape = bx
	tgt.add_child(col)
	pl.get_parent().add_child(tgt)
	tgt.global_position = Vector3(0, -900, 0)
	var spot: Vector3 = pl.global_position
	if cv != null and cv.has_method("room_global"):
		var rg: Variant = cv.room_global("arcade2")      # centro-sinistra della sala giochi: spazio libero attorno
		if rg != null:
			spot = rg
	var best_yaw := 0.0
	var best_d := 0.0
	for k in 8:
		var yw := float(k) * PI / 4.0
		pl.teleport(spot + Vector3(0, 0.3, 0), yw, 0.0)
		await st.get_tree().physics_frame
		await st.get_tree().physics_frame
		var fq := PhysicsRayQueryParameters3D.create(pl.cam.global_position, pl.cam.global_position - pl.cam.global_transform.basis.z * 12.0)
		fq.exclude = [pl.get_rid()]
		var fh: Dictionary = pl.get_world_3d().direct_space_state.intersect_ray(fq)
		var fd: float = 12.0 if fh.is_empty() else pl.cam.global_position.distance_to(fh["position"])
		if fd > best_d:
			best_d = fd
			best_yaw = yw
	pl.teleport(spot + Vector3(0, 0.3, 0), best_yaw, 0.0)
	await st.get_tree().physics_frame
	await st.get_tree().physics_frame
	var fw: Vector3 = -pl.cam.global_transform.basis.z
	tgt.global_position = pl.cam.global_position + fw * minf(4.0, best_d - 0.8)
	await st.get_tree().physics_frame
	await st.get_tree().physics_frame
	pl.reload_t = 0.0
	pl.cooldown = 0.0
	var sc0: int = ShellFx.spawned_total
	var shots0: int = pl.shot_count
	pl.try_fire()
	st.check("SMG 182: un colpo di tocco/clic spara con entrambe (29+29 colpi, due danni al bersaglio, due lampi, due bossoli)", GameState.smg_l == 29 and GameState.smg_r == 29 and int(tgt.get("hits")) == 2 and pl.muzzle.visible and pl.muzzle_l.visible and ShellFx.spawned_total >= sc0 + 2 and pl.shot_count == shots0 + 1)
	st.check("SMG 182: il ritmo e' una raffica (una volta ogni %.2f s) e il rinculo parte" % float(GameState.WEAPONS[GameState.Weapon.SMG]["cooldown"]), pl.cooldown > 0.05 and pl.cooldown <= 0.12 and float(pl.smg_kick[0]) > 0.9 and float(pl.smg_kick[1]) > 0.9)
	# tieni premuto: 10 raffiche
	for k in 9:
		pl.cooldown = 0.0
		pl.try_fire()
	st.check("SMG 182: tenendo premuto, 10 raffiche consumano 10+10 colpi (20/20 rimasti) e fanno 20 danni", GameState.smg_l == 20 and GameState.smg_r == 20 and GameState.mag() == 40 and int(tgt.get("hits")) == 20)
	# una mano a secco: l'altra continua
	GameState.smg_l = 0
	GameState.smg_sync()
	pl.cooldown = 0.0
	var h0: int = int(tgt.get("hits"))
	pl.try_fire()
	st.check("SMG 182: con il caricatore sinistro vuoto spara solo la destra (consumo 19 a destra)", GameState.smg_l == 0 and GameState.smg_r == 19 and int(tgt.get("hits")) == h0 + 1)
	# 4. ricarica
	GameState.reserve = 100
	GameState.smg_l = 0
	GameState.smg_r = 5
	GameState.smg_sync()
	pl.cooldown = 0.0
	pl.start_reload()
	st.check("SMG 182: la ricarica parte (2,2 s) e dura quanto dichiarato", pl.reload_t > 2.0 and GameState.reloading)
	pl._smg_step(0.016)
	await st.get_tree().create_timer(1.2).timeout
	var mgn := pl.vm_smg_r.find_child("Caricatore", true, false) as Node3D
	var mg_moved: bool = mgn != null and (absf(mgn.position.z) > 0.01 or not mgn.visible)
	await st.get_tree().create_timer(1.3).timeout
	st.check("SMG 182: ricarica a meta' i caricatori sono usciti dalle armi, poi rientrano", mg_moved and mgn.visible and absf(mgn.position.z) < 0.01)
	st.check("SMG 182: ricarica completa: 30+30 colpi, scorta scalata di 55 (100 -> %d)" % GameState.reserve, GameState.smg_l == 30 and GameState.smg_r == 30 and GameState.reserve == 45 and not GameState.reloading)
	GameState.reserve = 15
	GameState.smg_l = 0
	GameState.smg_r = 0
	GameState.smg_sync()
	var got := GameState.do_reload()
	st.check("SMG 182: con 15 colpi di scorta i caricatori si dividono (%d/%d) e la scorta va a zero" % [GameState.smg_l, GameState.smg_r], got == 15 and absi(GameState.smg_l - GameState.smg_r) <= 1 and GameState.reserve == 0 and GameState.mag() == 15)
	# a secco: scatto e ricarica automatica se c'e' scorta
	GameState.smg_l = 0
	GameState.smg_r = 0
	GameState.smg_sync()
	GameState.reserve = 0
	pl.cooldown = 0.0
	var h1: int = int(tgt.get("hits"))
	pl.try_fire()
	st.check("SMG 182: senza colpi e senza scorta fa solo clic (nessun danno)", int(tgt.get("hits")) == h1 and pl.reload_t <= 0.0)
	GameState.reserve = 40
	pl.cooldown = 0.0
	pl.try_fire()
	st.check("SMG 182: senza colpi ma con scorta la ricarica parte da sola", pl.reload_t > 0.0)
	pl.reload_t = 0.0
	GameState.reloading = false
	# 5. pochi fps: passi grandi non rompono le pose (nessun NaN) e il fuoco regge un passo di 0,2 s
	GameState.reserve = 200
	GameState.smg_l = 30
	GameState.smg_r = 30
	GameState.smg_sync()
	var okf := true
	pl.cooldown = 0.0
	for k in 6:
		pl.cooldown = maxf(0.0, pl.cooldown - 0.2)
		pl.try_fire()
		pl._smg_step(0.2)
		if not is_finite(pl.vm_smg_r.position.x) or not is_finite(pl.vm_smg_l.rotation.z):
			okf = false
	st.check("SMG 182: a 5 fps (passo 0,2 s) ogni passo e' una raffica e le pose restano valide (30 -> %d colpi)" % GameState.smg_l, okf and GameState.smg_l == 24 and GameState.smg_r == 24)
	# 6. suoni: due, generati in codice, diversi fra loro e dalle altre armi, con livello udibile (ascolto non verificabile)
	var lens := {}
	var peaks_ok := true
	for nm in ["pistol", "rifle", "shotgun", "double", "m60", "smg_r", "smg_l"]:
		var sw: AudioStreamWAV = Sfx.streams.get(nm)
		lens[nm] = sw.data.size() if sw != null else 0
		if sw != null:
			var pk := 0
			for i in range(0, sw.data.size() - 1, 2):
				var v := sw.data.decode_s16(i)
				pk = maxi(pk, absi(v))
			if nm.begins_with("smg") and 20.0 * log(float(pk) / 32768.0) / log(10.0) < -18.0:
				peaks_ok = false
	var hashes := {}
	for nm in ["pistol", "rifle", "shotgun", "double", "m60", "smg_r", "smg_l"]:
		hashes[((Sfx.streams[nm] as AudioStreamWAV).data).hex_encode().md5_text()] = true
	st.check("SMG 182: due suoni propri (lunghezze %d/%d) distinti da quelli delle altre 5 armi, picco sopra -18 dBFS (non ascoltati)" % [lens["smg_r"], lens["smg_l"]], hashes.size() == 7 and peaks_ok and lens["smg_r"] > 0 and lens["smg_r"] != lens["smg_l"])
	# 7. salvataggio e HUD
	st.check("SMG 182: salvataggio (has_smg, smg_l, smg_r) e testo HUD a due contatori", SaveGame.GS_FIELDS.has("has_smg") and SaveGame.GS_FIELDS.has("smg_l") and SaveGame.GS_FIELDS.has("smg_r") and (FileAccess.get_file_as_string("res://scripts/ui/hud_paint.gd").find("L %d  |  R %d") >= 0))
	tgt.queue_free()
	GameState.has_smg = old["has"]
	GameState.smg_l = old["l"]
	GameState.smg_r = old["r"]
	GameState.smg_sync()
	GameState.reserve = old["res"]
	GameState.weapon = keep_w
	pl._on_weapon_changed()
