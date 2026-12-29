class_name FpsProbe
extends Node
## Prova (--fpsprobe): ogni 0.5 s scrive "DAXFPS t=<s dall'avvio> fps=<media> maxms=<frame piu' lungo> frames=<n>" in console.
## Serve a misurare intro, caricamenti e dissolvenze. Solo build di sviluppo (LaunchArgs).

var acc := 0.0
var frames := 0
var maxms := 0.0
var last := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	last = Time.get_ticks_usec()
	var shot_dir := "user://"
	var shots := PackedStringArray()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shotdir="):
			shot_dir = a.substr(10)
		elif a.begins_with("--bootshots="):
			shots = a.substr(12).split(",")
	for sq in shots:
		var sqq := sq
		get_tree().create_timer(float(sqq)).timeout.connect(func():
			get_viewport().get_texture().get_image().save_png(shot_dir + "/boot_" + sqq + ".png")
			print("DAXSHOT boot ", sqq))
	RenderingServer.frame_pre_draw.connect(func(): Edge.pre_t = Time.get_ticks_msec(); _ev("pre_draw"))
	RenderingServer.frame_post_draw.connect(func(): Edge.post_t = Time.get_ticks_msec(); _ev("post_draw"))
	get_tree().physics_frame.connect(func(): _ev("physics_frame"))
	get_tree().process_frame.connect(func(): _ev("process_frame"))

## DAXEVT: se tra due eventi consecutivi del ciclo del motore passano piu di 1500 ms dice quali (dove cade il frame lungo)
var _ev_last := 0
var _ev_name := ""
func _ev(n: String) -> void:
	var t := Time.get_ticks_msec()
	if _ev_last > 0 and t - _ev_last > 1500:
		print("DAXEVT %d ms tra %s e %s" % [t - _ev_last, _ev_name, n])
	_ev_last = t
	_ev_name = n

func _process(_d: float) -> void:
	_ev("probe_process")
	var now := Time.get_ticks_usec()
	var ms := (now - last) / 1000.0
	last = now
	frames += 1
	if ms > 2000.0:
		print("DAXBIG frame=%.0f ms; ultimo process-span=%d ms; draw-span=%d ms; TIME_PROCESS=%.0f TIME_PHYS=%.0f NAV=%.0f" % [ms, Edge.last_span, Edge.post_t - Edge.pre_t, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_NAVIGATION_PROCESS) * 1000.0])
	acc += ms
	maxms = maxf(maxms, ms)
	if acc >= 500.0:
		print("DAXFPS t=%.1f fps=%.1f maxms=%.0f frames=%d proc=%.0f phys=%.0f nodes=%d act=%d pairs=%d mem=%dMB vram=%dMB" % [Time.get_ticks_msec() / 1000.0, frames * 1000.0 / acc, maxms, frames, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), int(Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS)), int(Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS)), int(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0), int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0)])
		acc = 0.0
		frames = 0
		maxms = 0.0

## sonda doppia (priorita' estreme) per capire se un frame lungo e' nei _process dei nodi o altrove (fisica, rendering, chiamate differite)
class Edge extends Node:
	static var edge_t0 := 0
	static var last_span := 0
	static var pre_t := 0
	static var post_t := 0
	static var edge_p0 := 0
	var first := true
	var t0 := 0
	var tp0 := 0
	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		process_priority = -100000 if first else 100000
		process_physics_priority = process_priority
		set_physics_process(true)
	func _process(_d: float) -> void:
		if first:
			t0 = Time.get_ticks_msec()
			Edge.edge_t0 = t0
		else:
			var dt := Time.get_ticks_msec() - Edge.edge_t0
			Edge.last_span = dt
			if dt > 1500:
				print("DAXEDGE process-span ", dt, " ms (dal primo all'ultimo _process)")
	func _physics_process(_d: float) -> void:
		if first:
			Edge.edge_p0 = Time.get_ticks_msec()
		else:
			var dt := Time.get_ticks_msec() - Edge.edge_p0
			if dt > 1500:
				print("DAXEDGE physics-span ", dt, " ms")


func _enter_tree() -> void:
	for f in [true, false]:
		var e := Edge.new()
		e.first = f
		call_deferred("add_child", e)
