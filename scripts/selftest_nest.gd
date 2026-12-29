class_name SelftestNest
extends RefCounted
## Uova e bozzoli del nido distruggibili con le armi e bruciabili col lanciafiamme.

static func run(st: Node, lv: Node) -> void:
	var cv: Convoy = lv.convoy
	if cv == null or cv.nest == null:
		st.check("nido 179: nido presente", false)
		return
	var n: EggNest = cv.nest
	if n.eggs.is_empty():
		n._populate()
	st.check("nido 179: uova e bozzoli piazzati (%d) e ragnatele (%d)" % [n.eggs_total, n.webs.size()], n.eggs_total >= 10 and n.webs.size() >= 4)
	# Il passaggio dalla scala alla porta nucleare (nel riferimento del nido: z locale 2,65..5,35 rispetto al pozzo, cioe' |dz| < 1,35 dal nido) deve restare libero; i bozzoli guardano verso il passaggio
	var in_pass := 0
	var bad_face := 0
	for e in n.eggs:
		var ne := e as NestEgg
		var lp: Vector3 = n.to_local(ne.global_position)
		if absf(lp.z) < 1.35 + float(NestEgg.KINDS[ne.kind]["r"]) * ne.base_scale:
			in_pass += 1
		if ne.kind == "cocoon":
			var tl: Vector3 = n.global_transform.basis.inverse() * ne.face_dir()
			if tl.z * lp.z > 0.0:      # il volto guarda verso l'asse del pozzo (z locale che si avvicina a 0), non verso il muro
				bad_face += 1
	st.check("nido 179 (AR): nessun uovo o bozzolo nel passaggio libero (%d dentro)" % in_pass, in_pass == 0)
	st.check("nido 179 (AR): i bozzoli hanno il volto verso il passaggio (%d girati verso il muro)" % bad_face, bad_face == 0)
	var live: Array = []
	for e in n.eggs:
		live.append(e)
	var a: NestEgg = live[0]
	var b: NestEgg = live[1]
	var hp0 := a.hp
	a.take_damage(1, a.flame_center())
	st.check("nido 179: un colpo di pistola toglie salute all'uovo senza romperlo", a.hp == hp0 - 1 and a.state == NestEgg.St.INTACT)
	var d0 := n.eggs_destroyed
	a.take_damage(a.hp, a.flame_center())
	st.check("nido 179: colpi sufficienti lo scoppiano in guscio rotto e il conteggio sale", a.state == NestEgg.St.BURST and n.eggs_destroyed == d0 + 1)
	GameState.shot_dd = true
	b.take_damage(1, b.flame_center())
	GameState.shot_dd = false
	st.check("nido 179: un colpo dum dum fa esplodere l'uovo subito", b.state == NestEgg.St.BURST and n.eggs_destroyed == d0 + 2)
	# fuoco: il lanciafiamme scalda il bersaglio e lo incendia, il fuoco passa ai vicini
	var c: NestEgg = null
	for e in live:
		if (e as NestEgg).is_live():
			c = e
			break
	var neigh := 0
	for e in live:
		if e != c and (e as NestEgg).is_live() and (e as NestEgg).global_position.distance_to(c.global_position) < 1.9:
			neigh += 1
	for k in 6:
		c.flame(0.34)
	st.check("nido 179: il lanciafiamme incendia l'uovo", c.state == NestEgg.St.BURNING and c.fire != null)
	var pl: Node3D = st.main.player
	var hp_hero := GameState.health
	await st.get_tree().create_timer(2.5).timeout
	var spread := 0
	for e in live:
		if e != c and (e as NestEgg).state == NestEgg.St.BURNING:
			spread += 1
	st.check("nido 179: il fuoco si propaga alle uova vicine (%d vicine, %d accese)" % [neigh, spread], neigh == 0 or spread >= 1)
	await st.get_tree().create_timer(c.burn_len + 1.0).timeout
	st.check("nido 179: l'uovo bruciato resta come guscio carbonizzato", c.state == NestEgg.St.CHARRED and c.fire == null and n.eggs_burnt >= 1)
	st.check("nido 179: l'eroe lontano dal fuoco non prende danno", GameState.health == hp_hero or GameState.god)
	# ragnatele e nido appeso
	var w: NestWeb = n.webs[0] if is_instance_valid(n.webs[0]) else null
	if w != null:
		w.flame(1.0)
		await st.get_tree().create_timer(3.0).timeout
		st.check("nido 179: la ragnatela brucia e sparisce", not is_instance_valid(w))
	n.ignite()
	st.check("nido 179: il nido appeso si incendia (anche per il calore delle uova accese)", n.burning or n.charred)
	await st.get_tree().create_timer(9.0).timeout
	st.check("nido 179: bruciando crolla e resta carbonizzato", n.dead and n.charred)
