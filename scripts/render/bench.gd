extends Node
## Misura fps per stanza e livello di qualita'. Uso (desktop, build di sviluppo):
##   godot --path . --resolution 1280x720 -- --level=1 --gate --opendoors --torchon --god --nodebug --gfx=0|1|2 --bench=CARTELLA
##   opzioni: --benchrooms=control,lab (predefinite sotto), --noldsh (senza ombre delle lampade), --noao (senza ombre di contatto)
## Per ogni stanza: fps medi e peggiori su 4 s senza vsync, ms GPU, draw call, primitive, foto. Stampa righe DAXBENCH.

const ROOMS := ["control", "lab", "mensa", "dc", "alloggi", "stazione2"]

var dir := ""
var director: Node

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run()

func _wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout

func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	DirAccess.make_dir_recursive_absolute(dir)
	var rooms: Array = ROOMS
	var yaw := 0.0
	for a in LaunchArgs.get_user():
		if a.begins_with("--benchrooms="):
			rooms = Array(a.substr(13).split(","))
		elif a.begins_with("--benchyaw="):
			yaw = float(a.substr(11))
	var main: Node = null
	var cv: Node = null
	while cv == null:
		await _wait(1.0)
		main = get_tree().current_scene
		if main != null and main.get("level") != null and main.level.get("convoy") != null:
			cv = main.level.convoy
	await _wait(8.0)
	var vp := get_viewport()
	var rid := vp.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	for rm in rooms:
		var rg: Variant = cv.room_global(rm)
		if rg == null:
			print("DAXBENCH stanza ignota ", rm)
			continue
		main.player.teleport(rg as Vector3, deg_to_rad(yaw), 0.0)
		await _wait(4.0)
		var frames := 0
		var gpu := 0.0
		var worst := 0.0
		var t0 := Time.get_ticks_usec()
		var prev := t0
		while Time.get_ticks_usec() - t0 < 4000000:
			await get_tree().process_frame
			var now := Time.get_ticks_usec()
			worst = maxf(worst, (now - prev) / 1000.0)
			prev = now
			frames += 1
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(rid)
		var secs := (prev - t0) / 1000000.0
		print("DAXBENCH tier=%d stanza=%s fps=%.1f peggior_ms=%.1f gpu_ms=%.2f draw=%d prims=%d ombre=%d scala=%.2f renderer=%s" % [
			RenderFx.current, rm, frames / secs, worst, gpu / maxf(frames, 1),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			director.active_count(), vp.scaling_3d_scale, RenderingServer.get_current_rendering_method()])
		vp.get_texture().get_image().save_png(dir + "/%s.png" % rm)
	get_tree().quit()
