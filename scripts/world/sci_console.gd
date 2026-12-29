class_name SciConsole
extends Node3D
## Postazione scientifica: rack di strumenti e computer CRT. Avvicinandosi si accende, mostra BIOS/ROM e avvio di un sistema Linux, poi
## il referto dei sensori (energia sconosciuta rilevata piu' avanti). Il drone commenta a fine caricamento.

var vp: SubViewport
var lbl: Label
var screen_mat: StandardMaterial3D
var started := false
var t := 0.0
var shown := 0
var done := false
var lines: Array = []
var told := false
var powered := false
var hinted := false
var nopower_t := 0.0
var gen_light: OmniLight3D

func _boot_lines() -> Array:
	var out := [
		"MDSC LAB FIELD UNIT v6.2",
		"CPU: 8 CORES ... OK",
		"MEMORY TEST: 16 GB ... OK",
		"DETECTING SOLID-STATE DRIVES ... 1 FOUND",
		"LOADING ROM ... OK",
		"",
		"MDSC FIELD OS 6.2",
		"Mounting drive C: ... [ OK ]",
		"Starting sensor array ... [ OK ]",
		"Calibrating spectrometer ... [ OK ]",
		"Starting SCAN.EXE 2.1 ... [ OK ]",
		"",
		"LOGIN: OPERATOR",
		"C:\\> SCAN /SECTOR 7 /DEEP",
		"scanning ........ done",
		""]
	out += ["!! UNIDENTIFIED ENERGY ANOMALY", "SOURCE: 80 m AHEAD, BEYOND THE SEAL", "SIGNAL: ARTIFICIAL? NO. BIOLOGICAL? NO.", "SIGNATURE: UNKNOWN - INTERMITTENT", "ADVICE: DO NOT PROCEED WITHOUT REMOTE PROBE"]
	return out

func _glow(parent: Node3D, pos: Vector3, size: Vector2, col: Color, energy := 1.6) -> void:
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = size
	m.mesh = q
	m.material_override = Mats.emissive(col, energy)
	m.position = pos
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)

func _ready() -> void:
	var p := PB.new()
	# armadio-rack a tre colonne come nei laboratori sotterranei: telaio scuro, colonna sinistra con schermini ambra, due rack strumenti
	p.rbox(Vector3(0, 1.25, -0.3), Vector3(3.3, 2.5, 0.12), 0.02, "dark")                 # fondo
	p.rbox(Vector3(-1.65, 1.25, 0.0), Vector3(0.12, 2.5, 0.7), 0.02, "dark")              # montanti
	p.rbox(Vector3(1.65, 1.25, 0.0), Vector3(0.12, 2.5, 0.7), 0.02, "dark")
	p.rbox(Vector3(0, 2.5, 0.0), Vector3(3.4, 0.12, 0.7), 0.02, "dark")                   # traverso alto
	p.rbox(Vector3(0, 0.06, 0.0), Vector3(3.4, 0.12, 0.7), 0.02, "dark")                  # base
	p.rbox(Vector3(-1.0, 1.25, 0.22), Vector3(0.8, 2.25, 0.1), 0.015, "lgrey")            # colonna sinistra: pannello chiaro
	p.rbox(Vector3(-1.0, 0.35, 0.29), Vector3(0.5, 0.45, 0.03), 0.008, "dark")            # griglia altoparlante
	for g in 7:
		p.rbox(Vector3(-1.0, 0.18 + g * 0.06, 0.31), Vector3(0.46, 0.012, 0.01), 0.002, "grey")
	for i in 6:                                                                              # rack centrale
		var y := 0.28 + i * 0.36
		p.rbox(Vector3(0.0, y, 0.26), Vector3(1.0, 0.32, 0.06), 0.01, "grey" if i % 2 == 0 else "dark")
		for j in 9:
			p.rbox(Vector3(-0.4 + j * 0.052, y + 0.09, 0.3), Vector3(0.022, 0.03, 0.012), 0.003, "screen_g" if (i * 3 + j) % 4 != 0 else "screen_r")
		p.rcyl(Vector3(-0.3 + (i % 3) * 0.28, y - 0.05, 0.3), 0.045, 0.02, "white", 2, 0.003, 16)
		p.rcyl(Vector3(0.38, y - 0.04, 0.3), 0.032, 0.02, "dark", 2, 0.003, 12)
		p.rbox(Vector3(0.1, y - 0.06, 0.3), Vector3(0.3, 0.025, 0.01), 0.003, "dark")
	for i in 5:                                                                              # rack destro con fila di tasti e LED
		var y2 := 0.3 + i * 0.42
		p.rbox(Vector3(1.05, y2, 0.26), Vector3(0.9, 0.38, 0.06), 0.01, "lgrey" if i % 2 == 1 else "grey")
		for j in 10:
			p.rbox(Vector3(0.7 + j * 0.04, y2 + 0.1, 0.3), Vector3(0.02, 0.02, 0.012), 0.003, "screen_r" if (i + j) % 5 == 0 else "screen_g")
			p.rbox(Vector3(0.7 + j * 0.04, y2 - 0.02, 0.3), Vector3(0.026, 0.04, 0.012), 0.003, "white")
		p.rbox(Vector3(1.05, y2 - 0.12, 0.3), Vector3(0.7, 0.02, 0.01), 0.003, "dark")
	p.rbox(Vector3(0.45, 1.5, 0.3), Vector3(0.14, 0.2, 0.01), 0.003, "paper")             # appunto appeso
	for k in 7:                                                                              # cavi rossi e neri tra i rack
		p.rcyl(Vector3(0.52 + (k % 3) * 0.015, 1.2 + k * 0.16, 0.05), 0.012, 0.9, "red" if k % 2 == 0 else "dark", 1, 0.003, 6)
	for k in 4:
		p.rcyl(Vector3(-1.6 + k * 0.06, 0.3, 0.4), 0.02, 1.3, "dark", 0, 0.004, 6)
	# tavolo di lavoro con CRT principale, secondo monitor su una mensola, tower, tastiera e fogli
	p.rbox(Vector3(2.6, 0.78, 0.1), Vector3(1.6, 0.05, 0.85), 0.01, "wood")
	for sx in [-0.72, 0.72]:
		for sz in [-0.35, 0.35]:
			p.rbox(Vector3(2.6 + sx, 0.39, 0.1 + sz), Vector3(0.06, 0.78, 0.06), 0.005, "steel")
	p.rbox(Vector3(2.6, 1.0, -0.1), Vector3(0.72, 0.56, 0.6), 0.04, "sand")                # scocca CRT
	p.rbox(Vector3(2.6, 1.02, 0.22), Vector3(0.64, 0.48, 0.04), 0.012, "dark")             # cornice schermo
	p.rbox(Vector3(2.6, 0.83, 0.1), Vector3(0.36, 0.06, 0.36), 0.01, "sand")
	p.rbox(Vector3(2.55, 0.815, 0.45), Vector3(0.6, 0.03, 0.2), 0.006, "sand")             # tastiera
	p.rbox(Vector3(3.2, 0.98, 0.05), Vector3(0.26, 0.4, 0.55), 0.025, "sand")              # tower sul tavolo
	p.rbox(Vector3(3.2, 1.08, 0.34), Vector3(0.2, 0.02, 0.01), 0.003, "dark")
	p.rbox(Vector3(2.75, 0.815, 0.55), Vector3(0.4, 0.01, 0.3), 0.003, "paper", Vector3(0, 0.2, 0))   # fogli
	p.rbox(Vector3(2.0, 1.45, -0.1), Vector3(0.04, 1.4, 0.04), 0.004, "steel")             # mensola per il secondo monitor
	p.rbox(Vector3(2.0, 1.12, 0.0), Vector3(0.7, 0.03, 0.5), 0.005, "steel")
	p.rbox(Vector3(2.0, 1.34, -0.05), Vector3(0.5, 0.4, 0.4), 0.03, "sand")
	p.rbox(Vector3(2.0, 1.34, 0.16), Vector3(0.42, 0.32, 0.03), 0.01, "dark")
	p.rbox(Vector3(2.0, 1.55, 0.06), Vector3(0.3, 0.05, 0.2), 0.01, "dark")
	p.rbox(Vector3(2.6, 0.2, 0.0), Vector3(0.3, 0.4, 0.5), 0.025, "sand")                  # altro tower sotto il tavolo
	add_child(p.build_body("ConsoleCorpo"))
	_glow(self, Vector3(-1.0, 2.05, 0.285), Vector2(0.4, 0.22), Color(1.0, 0.6, 0.15))      # 4 schermini ambra nella colonna sinistra
	_glow(self, Vector3(-1.0, 1.75, 0.285), Vector2(0.4, 0.22), Color(1.0, 0.55, 0.12))
	_glow(self, Vector3(-1.0, 1.45, 0.285), Vector2(0.4, 0.22), Color(1.0, 0.62, 0.18))
	_glow(self, Vector3(-1.0, 1.15, 0.285), Vector2(0.4, 0.22), Color(1.0, 0.5, 0.1))
	_glow(self, Vector3(-0.05, 0.62, 0.34), Vector2(0.0, 0.0), Color.BLACK)
	_glow(self, Vector3(2.0, 1.34, 0.18), Vector2(0.36, 0.26), Color(0.4, 0.55, 1.0), 1.0)  # secondo monitor blu
	_glow(self, Vector3(0.05, 0.14, 0.3), Vector2(0.34, 0.2), Color(0.25, 0.4, 1.0), 1.4)    # piccolo CRT a schermo blu in basso
	# schermo: SubViewport con testo
	vp = SubViewport.new()
	vp.size = Vector2i(320, 240)
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(vp)
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.05, 0.03)
	bg.size = Vector2(320, 240)
	vp.add_child(bg)
	lbl = Label.new()
	lbl.position = Vector2(8, 6)
	lbl.size = Vector2(304, 228)
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", Color(0.35, 1.0, 0.5))
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	lbl.text = "MDSC LAB\nSTANDBY_"
	vp.add_child(lbl)
	var scr := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.58, 0.435)
	scr.mesh = q
	screen_mat = StandardMaterial3D.new()
	screen_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	screen_mat.albedo_texture = vp.get_texture()
	screen_mat.emission_enabled = true
	screen_mat.emission_texture = vp.get_texture()
	screen_mat.emission_energy_multiplier = 1.2
	scr.material_override = screen_mat
	scr.position = Vector3(2.6, 1.02, 0.245)
	add_child(scr)
	# luce del monitor e lampada a gabbia
	var l := OmniLight3D.new()
	l.light_color = Color(0.5, 1.0, 0.7)
	l.light_energy = 0.5
	l.omni_range = 3.5
	l.shadow_enabled = false
	l.position = Vector3(2.6, 1.1, 1.0)
	add_child(l)
	var lamp: Node3D = Modern.prop_glb("cagelamp")
	lamp.position = Vector3(0.0, 2.62, 0.2)
	lamp.rotation.y = PI
	add_child(lamp)
	var wl := OmniLight3D.new()
	wl.light_color = Color(1.0, 0.8, 0.5)
	wl.light_energy = 0.7
	wl.omni_range = 4.5
	wl.shadow_enabled = false
	wl.position = Vector3(0.0, 2.2, 0.8)
	add_child(wl)
	lines = _boot_lines()

func power_on() -> void:
	if powered:
		return
	powered = true
	Sfx.play("clang", -8.0, 0.6)
	Sfx.play("static", -12.0, 0.8)
	GameState.say("MSG_GEN_ON")
	lbl.text = "POWER OK\nBOOTING_"
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE

func _process(delta: float) -> void:
	var pl: Node3D = get_tree().get_first_node_in_group("player") as Node3D
	if pl == null:
		return
	var d := global_position.distance_to(pl.global_position)
	nopower_t = maxf(0.0, nopower_t - delta)
	if not hinted and d < 16.0:
		hinted = true
		GameState.say("MSG_DRONE_CONSOLE")
		var dr0 := get_tree().get_first_node_in_group("drone")
		if dr0 != null and dr0.has_method("chirp"):
			dr0.chirp()
	if not powered:
		if d < 3.6 and nopower_t <= 0.0:
			nopower_t = 14.0
			GameState.say("MSG_DRONE_NOPOWER")
			var dr1 := get_tree().get_first_node_in_group("drone")
			if dr1 != null and dr1.has_method("chirp"):
				dr1.chirp()
		return
	if not started and d < 4.2:
		started = true
		Sfx.play("static", -14.0, 1.4)
	if not started or done and d > 12.0:
		return
	if done:
		return
	t += delta
	var n := int(t / 0.32)
	if n > lines.size():
		n = lines.size()
	if n != shown:
		shown = n
		lbl.text = "\n".join(lines.slice(maxi(0, shown - 17), shown)) + ("_" if int(t * 3.0) % 2 == 0 else " ")
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	if shown >= lines.size():
		done = true
		lbl.text = "\n".join(lines.slice(maxi(0, lines.size() - 17), lines.size()))
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		if not told:
			told = true
			GameState.say("MSG_DRONE_ENERGY")
			var dr := get_tree().get_first_node_in_group("drone")
			if dr != null and dr.has_method("chirp"):
				dr.chirp()
