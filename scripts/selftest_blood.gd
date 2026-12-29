extends RefCounted
## Blood setting (realistic / reduced): what changes, that it applies to what is already in the world and that it is saved.
## Photos of both settings when BLOOD_SHOTS=<folder> (needs a screen): HELP, corpses, bathroom, a hit on a spider.

const Blood := preload("res://scripts/render/blood_fx.gd")

static func run(st: Node, pl: Node3D) -> void:
	var was := GameSettings.reduced_blood()
	GameSettings.set_reduced_blood(false)
	Blood.refresh()
	var hide := Blood.items("hide")
	var paint := Blood.items("paint")
	var corpses := Blood.items("corpse")
	st.check("blood: registered %d pools/splats/smears, %d writing, %d corpses" % [hide.size(), paint.size(), corpses.size()], hide.size() >= 30 and paint.size() >= 1 and corpses.size() >= 10)
	st.check("blood: realistic by default shows everything", hide.all(func(n): return n.visible) and (paint[0] as Decal).modulate == Color.WHITE and _overrides(corpses) == 0)
	await _photos(st, pl, "realistic")
	GameSettings.set_reduced_blood(true)
	Blood.refresh()
	st.check("blood reduced: pools, splats, smears and footprints hidden", hide.all(func(n): return not n.visible))
	var help := paint[0] as Decal
	st.check("blood reduced: HELP stays, in dark paint", help.visible and help.modulate == Blood.PAINT and help.modulate.r < 0.2)
	var ov := _overrides(corpses)
	st.check("blood reduced: corpse materials repainted (%d surfaces)" % ov, ov >= 10)
	var late := Node3D.new()      # something created after the switch follows the setting too
	st.add_child(late)
	Blood.reg(late)
	st.check("blood reduced: new elements are born hidden", not late.visible)
	late.free()
	st.check("blood reduced: red goo turns dull, green goo stays", Blood.goo(Color(0.3, 0.05, 0.03)).r < 0.12 and Blood.goo(Color(0.16, 0.3, 0.07)) == Color(0.16, 0.3, 0.07))
	await _photos(st, pl, "reduced")
	var cf := ConfigFile.new()
	st.check("blood: the setting is saved", cf.load(GameSettings.PATH) == OK and bool(cf.get_value("game", "reduced_blood", false)))
	var menu: SettingsMenu = pl.hud.settings
	menu.open()
	menu.refresh()
	var t1: String = menu.blood_btn.text
	menu.blood_btn.pressed.emit()
	st.check("blood: the menu button switches back to realistic and updates the world", t1 == "BLOOD: REDUCED" and menu.blood_btn.text == "BLOOD: REALISTIC" and hide.all(func(n): return not is_instance_valid(n) or n.visible) and _overrides(corpses) == 0)
	if OS.get_environment("BLOOD_SHOTS") != "":
		await st.get_tree().create_timer(0.6, true).timeout
		_shot(st, "menu")
	menu.close()
	GameSettings.set_reduced_blood(was)
	Blood.refresh()

static func _overrides(corpses: Array) -> int:
	var n := 0
	for c in corpses:
		for m in (c as Node).find_children("*", "MeshInstance3D", true, false):
			for i in (m as MeshInstance3D).get_surface_override_material_count():
				if (m as MeshInstance3D).get_surface_override_material(i) != null:
					n += 1
	return n

static func _shot(st: Node, nm: String) -> void:
	var dir := OS.get_environment("BLOOD_SHOTS")
	DirAccess.make_dir_recursive_absolute(dir)
	st.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, nm])

## stands `dist` metres from `p` on the first side with a free line of sight and looks at it
static func _look(st: Node, pl: Node3D, p: Vector3, first: Vector3, dist: float, nm: String) -> void:
	var space := pl.get_world_3d().direct_space_state
	var dir := first
	for k in 8:
		var d := first.rotated(Vector3.UP, TAU * float(k) / 8.0)
		var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.9, 0), p + d * (dist + 0.3) + Vector3(0, 0.9, 0), 1)
		q.exclude = [(pl as CollisionObject3D).get_rid()]
		if space.intersect_ray(q).is_empty():
			dir = d
			break
	var floor_q := PhysicsRayQueryParameters3D.create(p + dir * dist + Vector3(0, 1.0, 0), p + dir * dist + Vector3(0, -3.0, 0), 1)
	floor_q.exclude = [(pl as CollisionObject3D).get_rid()]
	var hit := space.intersect_ray(floor_q)
	var from: Vector3 = hit["position"] if not hit.is_empty() else p + dir * dist - Vector3(0, 1.0, 0)
	pl.teleport(from, 0.0)
	await st.get_tree().create_timer(0.6).timeout
	var dv := p - (pl.get("cam") as Camera3D).global_position
	pl.set("yaw", atan2(-dv.x, -dv.z))
	pl.set("pitch", atan2(dv.y, Vector2(dv.x, dv.z).length()))
	GameState.torch_on = true
	await st.get_tree().create_timer(1.2).timeout
	_shot(st, nm)

static func _photos(st: Node, pl: Node3D, tag: String) -> void:
	if OS.get_environment("BLOOD_SHOTS") == "":
		return
	var help := Blood.items("paint")[0] as Decal
	var n := help.global_transform.basis.y.normalized()
	await _look(st, pl, help.global_position, n, 2.6, "help_" + tag)
	var done := {}
	for c in Blood.items("corpse"):
		var id := String((c as Node).name).get_slice("_", 1) + "_" + String((c as Node).name).get_slice("_", 2)
		for want in ["spedizione_prono", "spedizione_supino", "scienziato_fianco", "smirnov"]:
			if String((c as Node).name).contains(want) and not done.has(want):
				done[want] = true
				await _look(st, pl, (c as Node3D).global_position, Vector3(1, 0, 0), 1.7, "%s_%s" % [want, tag])
	for h in Blood.items("hide"):
		if String((h as Node).name) == "SangueMuroBagni" or String((h as Node).name) == "SangueTrascinato":
			await _look(st, pl, (h as Node3D).global_position, Vector3(0, 0, 1), 2.2, "%s_%s" % [String((h as Node).name), tag])
