extends RefCounted
## Controlli: nessuna scritta grande al centro durante il gioco; messaggi, allarme HOSTILE, avvisi degli obiettivi e sottotitoli
## sono bolle piccole sul bordo sinistro (formato degli avvisi di Moschito). Si chiama dal selftest con
## `await preload("res://scripts/selftest_txt.gd").run(self)` (nessun class_name: niente --import).

static func run(st: Node) -> void:
	var main: Node = st.main
	var hud: Control = main.hud
	var sz: Vector2 = hud.size
	var pt: Control = hud.painter
	# 1) messaggio di sala (GameState.message): bolla a sinistra, stretta, sotto le barre, testo piccolo
	hud.msgs.clear()
	hud.pending.clear()
	GameState.message.emit("Storage hall. The crates are stamped ZOGRED-2, all of them sealed. Nobody has been here for a long time.")
	await main.get_tree().create_timer(0.3).timeout
	st.check("testi a schermo: un messaggio di sala entra nella pila del HUD", hud.msgs.size() == 1)
	var lay: Array = pt.msg_layout([hud.msgs[0][0]])
	var bx: float = lay[0][3]
	var bw: float = lay[0][2]
	st.check("testi a schermo: il messaggio e' una bolla sul bordo sinistro (x %.0f, larghezza %.0f su %.0f)" % [bx, bw, sz.x], bx <= 20.0 and bx + bw < sz.x * 0.45)
	st.check("testi a schermo: testo piccolo (corpo %d), come gli avvisi di Moschito (19)" % pt.MSG_FS, pt.MSG_FS <= 20)
	st.check("testi a schermo: la bolla sta sotto le barre e non copre il centro (y %.0f)" % float(lay[0][0]), float(lay[0][0]) >= pt.PANEL.end.y + 4.0 and float(lay[0][0]) + float(lay[0][1]) < sz.y * 0.55)
	# 1b) risposta diretta a un'azione: scavalca la coda, in cima, e l'avviso che non ci sta torna in coda
	hud.msgs.clear()
	hud.pending.clear()
	for i in 8:
		GameState.message.emit("Rex: warning number %d, something is moving behind the shelves of this hall." % i)
	var total: int = hud.msgs.size() + hud.pending.size()
	GameState.direct(func(): GameState.message.emit("The locker is empty."))
	st.check("testi a schermo: la risposta a un'azione entra subito in cima, davanti alla coda", hud.msgs.size() > 0 and String(hud.msgs[0][0]) == "The locker is empty.")
	st.check("testi a schermo: nessun avviso perso quando passa la risposta (%d + 1)" % total, hud.msgs.size() + hud.pending.size() == total + 1)
	GameState.direct(func(): GameState.message.emit("The locker is empty."))
	st.check("testi a schermo: ripetere l'azione non accumula doppioni", hud.msgs.size() + hud.pending.size() == total + 1)
	hud.msgs.clear()
	hud.pending.clear()
	GameState.message.emit("Storage hall. The crates are stamped ZOGRED-2, all of them sealed. Nobody has been here for a long time.")
	await main.get_tree().create_timer(0.3).timeout
	# 2) il messaggio resta il sottotitolo del robot: RobotVoice ascolta ancora GameState.message e il HUD lo mostra
	var rv_ok := false
	var rv_node: Node = null
	for c in GameState.message.get_connections():
		var o = (c["callable"] as Callable).get_object()
		if o != null and o is Node and o.get_script() != null and String(o.get_script().resource_path).ends_with("robot_voice.gd"):
			rv_ok = true
			rv_node = o
	st.check("testi a schermo: RobotVoice () e' ancora collegato a GameState.message", rv_ok or main.flow == null)
	# 2b): ogni chiave voiciata ha il suo clip (e ogni parte dei messaggi con numeri, e i numeri 0..99)
	var KeysC = preload("res://scripts/ui/robot_voice_keys.gd")
	var miss: Array = []
	for k in KeysC.KEYS:
		if not ResourceLoader.exists("res://assets/audio/voices/rv_" + String(k).to_lower() + ".ogg"):
			miss.append(k)
	for k in KeysC.PARTS:
		for part in KeysC.PARTS[k]:
			if part is String and not ResourceLoader.exists("res://assets/audio/voices/rv_" + part + ".ogg"):
				miss.append(part)
	for n in 100:
		if not ResourceLoader.exists("res://assets/audio/voices/rv_n_%02d.ogg" % n):
			miss.append("rv_n_%02d" % n)
	st.check("voci dei robot (): %d chiavi + %d messaggi con numeri, tutti i clip esistono (mancanti: %s)" % [KeysC.KEYS.size(), KeysC.PARTS.size(), str(miss)], miss.is_empty())
	# 2c) the Lenin Drone's two Russian lines are voiced (ru_RU dmitri), the subtitle stays in English
	var ru_bad: Array = []
	for k in ["MSG_ROBOT_RU", "MSG_ROBOT_RU_AGAIN"]:
		var path: String = "res://assets/audio/voices/rv_" + String(k).to_lower() + ".ogg"
		if not KeysC.KEYS.has(k) or not ResourceLoader.exists(path) or (load(path) as AudioStream).get_length() < 2.0:
			ru_bad.append(k + " clip")
		if not main.tr(k).contains("[Subtitle:"):
			ru_bad.append(k + " subtitle")
		if rv_node != null and String(rv_node.by_text.get(main.tr(k), "")) != k:
			ru_bad.append(k + " not linked")
	st.check("Russian robot lines: clip, English subtitle and link to RobotVoice (bad: %s)" % str(ru_bad), ru_bad.is_empty())
	# 3) avviso degli obiettivi: prima una riga grande in alto, ora una bolla
	hud.msgs.clear()
	hud.pending.clear()
	if Objectives.notify.is_valid():
		Objectives.notify.call("New objective: find the lower level")
		await main.get_tree().create_timer(0.2).timeout
		st.check("testi a schermo: l'avviso degli obiettivi e' una bolla del HUD, non una riga al centro", hud.msgs.size() == 1 and (main.flow == null or String(main.flow.toast.text) == ""))
	# 4) allarme HOSTILE LIFE FORM DETECTED: bolla piccola sul bordo sinistro
	var ov: HostileOverlay = hud.hostile_ov
	ov.show_alert("HOSTILE LIFE FORM DETECTED", "Moschito: something is coming.", [main.player.global_position + Vector3(-6, 0, -3)], "MOSCHITO", false, 6.0, 4.0)
	await main.get_tree().create_timer(0.8).timeout
	st.check("testi a schermo: la scritta HOSTILE LIFE FORM DETECTED e' una bolla sul bordo sinistro (larghezza %.0f, altezza %.0f)" % [ov.last_w, ov.last_h], ov.last_w > 50.0 and HostileOverlay.BUBBLE_X <= 20.0 and HostileOverlay.BUBBLE_X + ov.last_w < sz.x * 0.45 and ov.last_h < 130.0)
	hud.msgs.clear()
	hud.pending.clear()
	GameState.message.emit("Rex: boss, something is behind the shelves.")
	await main.get_tree().create_timer(0.3).timeout
	var lay2: Array = pt.msg_layout([hud.msgs[0][0]]) if hud.msgs.size() > 0 else [[0.0, 0.0, 0.0, 0.0], 0.0]
	st.check("testi a schermo: con l'allarme acceso i messaggi scendono sotto la bolla, senza sovrapporsi", float(lay2[0][0]) >= HostileOverlay.BUBBLE_Y + ov.last_h)
	# 5) sottotitolo di Lenin: bolla del HUD (metodo bubble), la riga grande non e' visibile
	st.check("testi a schermo: il HUD offre bubble() per i sottotitoli (Lenin)", hud.has_method("bubble") and hud.is_in_group("hud"))
	# 6) nessuna riga di testo grande visibile al centro in gioco (scansione di tutti i Label visibili fuori dai SubViewport)
	var bad := _scan_big(main.get_tree().root, sz)
	st.check("testi a schermo: nessun testo grande al centro durante il gioco%s" % ("" if bad == "" else " (" + bad + ")"), bad == "")
	hud.msgs.clear()
	hud.pending.clear()

## Label visibili con corpo > 24 e centro nella fascia centrale dello schermo; i Label dentro un SubViewport (schermi 3D) e le schermate di Flow sono esclusi
static func _scan_big(n: Node, sz: Vector2) -> String:
	var out := ""
	if n is SubViewport:
		return ""
	if n is Label and (n as Label).is_visible_in_tree() and String((n as Label).text) != "":
		var l := n as Label
		var fs := l.get_theme_font_size("font_size")
		var r := l.get_global_rect()
		var cx := r.get_center().x
		if fs > 24 and cx > sz.x * 0.25 and cx < sz.x * 0.75 and r.size.x > 0.0:
			out += "%s '%s' corpo %d; " % [n.get_path(), String(l.text).left(30), fs]
	for c in n.get_children():
		out += _scan_big(c, sz)
	return out
