extends RefCounted
## Nel laboratorio il mutante e il ragno cacciatore possono chiudere l'eroe contro il banco sinistro (e' dove si fermava il
## percorso automatico dopo la chiave del data center). Non e' un blocco definitivo se, a bruciapelo, la pistola li abbatte e poi si passa.
## Da sola: DAX_ONLY_DP=1 -- --selftest --level=1.

const PIN := Vector3(-3.47, 0.1, -104.34)      # posizioni misurate nel giro fallito (locali al convoglio)
const MUT := Vector3(-4.07, 0.0, -104.11)
const HUN := Vector3(-3.6, 0.0, -103.6)
const SpiderRig := preload("res://scripts/enemy/spider_rig.gd")

static func run(t: Node, cv: Convoy, pl: CharacterBody3D) -> void:
	var tree := t.get_tree()
	var was_god := GameState.god
	var was_weapon := GameState.weapon
	var was_reserve := GameState.reserve
	GameState.god = true
	GameState.weapon = GameState.Weapon.PISTOL
	pl.teleport(cv.to_global(PIN), 0.0)
	var mu: Enemy = cv._spawn("mutant", MUT, true)
	var hu: Enemy = SpiderRig.hunter(cv, pl)
	cv.level.add_child(hu)
	hu.global_position = cv.to_global(HUN)
	cv.enemies.append(hu)
	await tree.create_timer(0.5).timeout
	for e: Enemy in [mu, hu]:
		var end := Time.get_ticks_msec() + 15000
		while e.state != Enemy.S.DEAD and Time.get_ticks_msec() < end:
			var aim: Vector3 = e.global_position
			for c in e.get_children():
				if c is CollisionShape3D:
					aim = (c as CollisionShape3D).global_position
			var d: Vector3 = aim - pl.cam.global_position
			pl.yaw = atan2(-d.x, -d.z)
			pl.pitch = clampf(atan2(d.y, Vector2(d.x, d.z).length()), -1.4, 1.4)
			await tree.physics_frame
			await tree.physics_frame
			GameState.reserve = maxi(GameState.reserve, 24)
			pl.try_fire()
			if GameState.mag() == 0:
				pl.start_reload()
			await tree.create_timer(0.15).timeout
	t.check("laboratorio: il mutante addosso all'eroe contro il banco si abbatte a bruciapelo", mu.state == Enemy.S.DEAD)
	t.check("laboratorio: il ragno cacciatore addosso all'eroe contro il banco si abbatte a bruciapelo", hu.state == Enemy.S.DEAD)
	var p0: Vector3 = cv.to_local(pl.global_position)
	var to: Vector3 = cv.to_global(Vector3(-3.6, p0.y, -101.6)) - pl.global_position
	pl.yaw = atan2(-to.x, -to.z)
	pl.pitch = 0.0
	pl.hud.move_vec = Vector2(0, -1)
	await tree.create_timer(1.2).timeout
	pl.hud.move_vec = Vector2.ZERO
	t.check("laboratorio: abbattuti i nemici l'eroe viene via dal banco", cv.to_local(pl.global_position).z - p0.z > 1.0)
	for e: Enemy in [mu, hu]:
		cv.enemies.erase(e)
		e.queue_free()
	GameState.god = was_god
	GameState.weapon = was_weapon
	GameState.reserve = was_reserve
