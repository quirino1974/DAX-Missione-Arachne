extends SceneTree
## Strumento: costruisce le mesh delle gallerie e del pozzo e le salva in res://assets/level/ (caricamento istantaneo sul telefono).
## Uso: godot --headless --path . --script res://tools/bake_level.gd

func _save(res: Resource, path: String) -> void:
	var e := ResourceSaver.save(res, path)
	if e != OK:
		push_error("salvataggio fallito " + path)

func _init() -> void:
	var t0 := Time.get_ticks_msec()
	DirAccess.make_dir_recursive_absolute("res://assets/level")
	for f in DirAccess.get_files_at("res://assets/level"):
		DirAccess.remove_absolute("res://assets/level/" + f)
	var a := Layout.tube_a()
	var b := Layout.tube_b(a)
	for t in [a, b]:
		var chunks: Array = t.build_chunks()
		for c in chunks:
			_save(c["mesh"], "res://assets/level/tube%s_%02d.res" % [t.name, c["index"]])
			_save(c["shape"], "res://assets/level/tube%s_%02d_shape.res" % [t.name, c["index"]])
		for c in t.build_chunks(2):
			_save(c["mesh"], "res://assets/level/tube%s_%02d_lod1.res" % [t.name, c["index"]])
		print("tubo ", t.name, ": ", chunks.size(), " blocchi")
	_save(a.build_cap(false), "res://assets/level/capA_start.res")
	_save(b.build_cap(true), "res://assets/level/capB_end.res")
	var shaft := Layout.build_shaft(a, b)
	_save(shaft, "res://assets/level/shaft.res")
	_save(shaft.create_trimesh_shape(), "res://assets/level/shaft_shape.res")
	var sh := Layout.shaft_info(a)
	print("pozzo centro ", sh["center"], " ytop ", sh["ytop"], " ybot ", sh["ybot"])
	print("B origine ", b.origin, " fine A ", a.frame_at(a.s1).origin, " fine B ", b.frame_at(b.s1).origin)
	print("bake in ", Time.get_ticks_msec() - t0, " ms")
	quit()
