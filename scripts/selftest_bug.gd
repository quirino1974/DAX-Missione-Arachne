extends RefCounted
## Granate insetticide: nel vagone fermo al reattore (solo da dentro), pulsante GAS col conto, gas rosso che uccide solo i ragni piccoli,
## salvataggio e ripresa. Solo queste prove: DAX_ONLY_BUG=1 -- --selftest   (foto: DAX_BUG_SHOTS=cartella, a schermo)

const DY := preload("res://scripts/selftest_dy.gd")
const BugGrenade := preload("res://scripts/player/bug_grenade.gd")

static func _wait(st: Node, s: float) -> void:
	await st.get_tree().create_timer(s).timeout

static func _shot(st: Node, name_: String) -> void:
	var dir := OS.get_environment("DAX_BUG_SHOTS")
	if dir == "" or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	st.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, name_])

static func _look(pl, at: Vector3) -> void:
	var v: Vector3 = at - pl.cam.global_position
	pl.yaw = atan2(-v.x, -v.z)
	pl.pitch = atan2(v.y, Vector2(v.x, v.z).length())

static func _tap(pl, k: String) -> void:
	pl.hud._layout()
	var p: Vector2 = pl.hud.buttons[k][0]
	DY._touch(pl.hud, 9, p, true)
	DY._touch(pl.hud, 9, p, false)

static func _spider(cv: Convoy, lv, at: Vector3, kind := "spider") -> Enemy:
	var e: Enemy = cv._spawn(kind, cv.to_local(at), false)
	e.frozen = true
	return e

static func _alive(e) -> bool:
	return is_instance_valid(e) and not (e as Enemy).state == Enemy.S.DEAD

static func run(st: Node, lv, cv: Convoy, pl) -> void:
	var tree := st.get_tree()
	pl.input_enabled = true
	var god_was := GameState.god
	GameState.god = true
	GameState.bug_nades = 0
	var boxes := tree.get_nodes_in_group("bugnade")
	st.check("insetticida: due cassette nel vagone fermo al reattore (%d)" % boxes.size(), boxes.size() == 2)
	if boxes.is_empty():
		return
	var wg: Node3D = (boxes[0] as Node3D).get_parent() as Node3D
	pl.hud._layout()
	st.check("insetticida: senza granate il pulsante GAS non si preme", GameState.bug_nades == 0 and pl.hud._hit(pl.hud.buttons["gas"][0]) != "gas")
	# da fuori non si prende
	var u := wg.find_child("Prendi_bug_wagon1", true, false) as Interactable
	pl.teleport(wg.to_global(Vector3(3.4, 0.1, 2.0)), 0.0)
	await _wait(st, 0.5)
	_look(pl, (boxes[0] as Node3D).global_position)
	await _wait(st, 0.4)
	st.check("insetticida: da fuori il vagone non si prende", pl.current_interact != u)
	var n := 0
	for b in boxes:
		var bp := b as Pickup
		var use := wg.find_child("Prendi_" + String(bp.name), true, false) as Interactable
		var lx: float = bp.position.x
		pl.teleport(wg.to_global(Vector3(lx - 0.9 if lx > 2.0 else lx + 0.9, 1.05, 0.0)), 0.0)
		await _wait(st, 0.6)
		_look(pl, bp.global_position)
		await _wait(st, 0.6)
		st.check("insetticida: dentro il vagone compare il comando di %s (%s)" % [bp.name, pl.current_interact.prompt if pl.current_interact != null else "-"], pl.current_interact == use)
		GameState.torch_on = true
		await _wait(st, 0.6)
		await _shot(st, "a_vagone_" + String(bp.name))
		pl.teleport(wg.to_global(Vector3(lx - 0.45 if lx > 2.0 else lx + 0.45, 1.05, bp.position.z * 0.15)), 0.0)
		await _wait(st, 0.6)
		_look(pl, bp.global_position + Vector3(0, 0.05, 0))
		await _wait(st, 0.6)
		await _shot(st, "a_vagone_vicino_" + String(bp.name))
		GameState.torch_on = false
		_tap(pl, "use")
		await _wait(st, 0.5)
		n += 1
	st.check("insetticida: raccolte, contatore %d (atteso 12)" % GameState.bug_nades, GameState.bug_nades == 12)
	pl.hud._layout()
	st.check("insetticida: compare il pulsante GAS", pl.hud._hit(pl.hud.buttons["gas"][0]) == "gas")
	# lancio col tocco in galleria
	var at: Vector3 = lv.to_global(lv.A.floor_point(60.0, 0.0, 0.15))
	var fwd: Vector3 = lv.to_global(lv.A.floor_point(61.0, 0.0, 0.15)) - at
	fwd.y = 0.0
	fwd = fwd.normalized()
	var side := fwd.cross(Vector3.UP)
	pl.teleport(at, atan2(-fwd.x, -fwd.z))
	await _wait(st, 1.0)
	var target: Vector3 = lv.to_global(lv.A.floor_point(66.0, 0.0, 0.1))
	var near := [_spider(cv, lv, target + side * 0.8), _spider(cv, lv, target - side * 0.8), _spider(cv, lv, target + fwd * 1.0)]
	var far := _spider(cv, lv, lv.to_global(lv.A.floor_point(74.0, 0.0, 0.1)))
	var mut := _spider(cv, lv, target + fwd * 0.5 + side * 0.3, "mutant")
	var cs := ClimbSpider.make(0.15)
	cs.up = Vector3.UP
	lv.add_child(cs)
	cs.global_position = target - fwd * 0.6
	cs.set_process(false)
	var dog = tree.get_first_node_in_group("dog999")
	if dog != null:
		dog.global_position = target + side * 1.2
	await _wait(st, 0.5)
	_look(pl, lv.to_global(lv.A.floor_point(65.0, 0.0, 0.6)))
	await _wait(st, 0.4)
	await _shot(st, "b_prima")
	_tap(pl, "gas")
	await _wait(st, 0.3)
	st.check("insetticida: il tocco su GAS lancia una granata e il contatore scende (%d)" % GameState.bug_nades, GameState.bug_nades == 11 and tree.get_nodes_in_group("bug_grenades").size() == 1)
	await _shot(st, "c_lancio")
	await _wait(st, 2.0)
	await _shot(st, "d_gas")
	await _wait(st, 1.5)
	await _shot(st, "e_gas_dopo")
	var left := near.filter(func(e): return _alive(e)).size()
	st.check("insetticida: i ragni e i ragnetti nella nuvola muoiono (%d vivi)" % left, left == 0)
	st.check("insetticida: anche il ragno di superficie muore", not is_instance_valid(cs) or not cs.alive)
	st.check("insetticida: il ragno lontano resta", _alive(far))
	st.check("insetticida: il mutante non viene toccato", _alive(mut) and mut.hit_src != "gas")
	GameState.god = true
	await _wait(st, 6.0)
	st.check("insetticida: la nuvola sparisce", tree.get_nodes_in_group("bug_grenades").is_empty())
	for e in [far, mut]:
		if is_instance_valid(e):
			e.queue_free()
	# nuvola addosso a eroe e Rex, senza nemici intorno: nessun danno
	for e in near:
		if is_instance_valid(e):
			e.queue_free()
	GameState.god = false
	GameState.health = 90
	if dog != null:
		dog.global_position = pl.global_position + fwd * 0.8
	await _wait(st, 0.5)
	var dog_hp: float = dog.hp if dog != null else 0.0
	var cloud := BugGrenade.launch(lv, pl.global_position + Vector3(0, 0.6, 0), Vector3.DOWN)
	await _wait(st, 3.0)
	st.check("insetticida: dentro la nuvola eroe e Rex restano illesi (eroe %d, Rex %.1f -> %.1f)" % [GameState.health, dog_hp, dog.hp if dog != null else 0.0], GameState.health >= 90 and (dog == null or dog.hp >= dog_hp) and is_instance_valid(cloud))
	await _shot(st, "f_dentro_la_nuvola")
	GameState.god = true
	await _wait(st, 6.0)
	# tasto G
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_G
	ev.pressed = true
	pl._input(ev)
	await _wait(st, 0.3)
	st.check("insetticida: anche il tasto G lancia (%d)" % GameState.bug_nades, GameState.bug_nades == 10)
	await _wait(st, 9.0)
	# ragnetti liberi del laboratorio 2
	if cv.lab2_mm != null and cv.lab2_mmi != null and not cv.lab2_sp.is_empty():
		var p0: Vector3 = cv.lab2_mmi.to_global((cv.lab2_sp[0] as Array)[0])
		var k := cv.gas_lab2(p0, BugGrenade.RADIUS)
		st.check("insetticida: uccide i ragnetti del laboratorio 2 (%d)" % k, k >= 1 and cv.lab2_dead.has(0))
	else:
		st.check("insetticida: ragnetti del laboratorio 2 presenti", false)
	# salvataggio, morte e ripresa
	var d: Dictionary = SaveGame._unwrap(SaveGame._wrap(SaveGame.capture(st.main, {})))
	GameState.reset()
	st.check("insetticida: nuova partita, zero granate", GameState.bug_nades == 0)
	SaveGame.apply_gs(d.get("gs", {}))
	st.check("insetticida: la ripresa ridà le %d granate" % GameState.bug_nades, GameState.bug_nades == 10)
	st.check("insetticida: le cassette prese restano prese", GameState.flags.has("bug_wagon1") and GameState.flags.has("bug_wagon2"))
	GameState.god = god_was
	GameState.changed.emit()
