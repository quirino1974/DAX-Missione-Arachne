class_name RecPerson
extends Control
const VoiceEnvC := preload("res://scripts/ui/voice_env.gd")      # preload: non dipende dalla cache delle classi
## PISTA G: la PERSONA della registrazione. Modello 3D inventato (tools/blender/pista_g) in un SubViewport, mostrato come
## nastro VHS (righe, rumore, vignettatura, data e ora in sovrimpressione). La registrazione del CONVOGLIO e' della squadra MDSC LAB, di OGGI (2026,
## poche settimane prima di Dax); quelle dentro la base (mb, mid, level1) sono del 1992 e non vanno mai oltre il 1992.
## Lip-sync approssimato sul testo della riga (apertura della mascella a tempo), clip scelta dal tono della riga.
## Usato da RecordingOverlay: RecPerson.make(id) -> set_line() a ogni riga, drive() a ogni frame.

const VHS_SHADER := """
shader_type canvas_item;
uniform float intensity = 0.4;
uniform float t = 0.0;
uniform float dropout = 0.0;
float h(vec2 p){ return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment(){
	vec2 uv = UV;
	float rows = 240.0;
	float line = floor(uv.y * rows);
	float jit = (h(vec2(line, floor(t * 14.0))) - 0.5);
	float tear = step(0.975 - intensity * 0.05, h(vec2(line * 0.37, floor(t * 9.0)))) * intensity;
	float band = smoothstep(0.0, 0.04, abs(fract(uv.y * 0.9 - t * 0.12) - 0.5) - 0.455);
	uv.x += jit * 0.004 * (0.3 + intensity) + jit * 0.06 * tear + (1.0 - band) * 0.012 * sin(uv.y * 60.0 + t * 8.0) * intensity;
	// testine: ultime righe in basso strappate
	float foot = smoothstep(0.955, 1.0, uv.y);
	uv.x += foot * (h(vec2(line, floor(t * 20.0))) - 0.5) * 0.12;
	float ca = 0.0022 + 0.004 * intensity;
	vec3 c;
	c.r = texture(TEXTURE, uv + vec2(ca, 0.0)).r;
	c.g = texture(TEXTURE, uv).g;
	c.b = texture(TEXTURE, uv - vec2(ca, 0.0)).b;
	// sbavatura orizzontale del colore (crominanza a bassa risoluzione)
	vec3 c2 = texture(TEXTURE, uv + vec2(0.006, 0.0)).rgb;
	float l = dot(c, vec3(0.30, 0.55, 0.15));
	c = mix(vec3(l), c, 0.55);
	c = mix(c, vec3(c2.r * 0.9 + 0.05, c.g, c2.b), 0.25);
	c = c * vec3(1.02, 1.0, 0.92) + vec3(0.02, 0.015, 0.0);
	float scan = 0.5 + 0.5 * sin(UV.y * rows * 3.14159);
	c *= 0.80 + 0.20 * scan;
	float g = h(UV * vec2(360.0, 270.0) + t * 3.1);
	c += (g - 0.5) * (0.07 + intensity * 0.30);
	c += vec3(0.25, 0.3, 0.28) * tear * 0.6;
	float drop = step(0.9965 - 0.01 * intensity, h(vec2(floor(UV.y * 90.0), floor(t * 6.0)))) * smoothstep(0.1, 0.9, h(vec2(floor(t * 6.0), 3.0)));
	c = mix(c, vec3(0.85), drop * 0.8 * (0.3 + intensity));
	c = mix(c, vec3(0.08, 0.1, 0.09) + g * 0.3, dropout);
	c = (c - 0.5) * 1.12 + 0.5 - 0.02;
	float vig = smoothstep(0.98, 0.30, length((UV - 0.5) * vec2(1.0, 1.08)) * 1.25);
	COLOR = vec4(c * vig, 1.0);
}
"""

## Camera digitale moderna (squadra di OGGI, convoglio): piu' risoluzione, niente righe VHS, rumore digitale a grana colorata
## e piccoli blocchi di compressione che saltano o si congelano quando il segnale peggiora.
const DIGITAL_SHADER := """
shader_type canvas_item;
uniform float intensity = 0.4;
uniform float t = 0.0;
uniform float dropout = 0.0;
float h(vec2 p){ return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment(){
	vec2 uv = UV;
	vec2 grid = vec2(40.0, 30.0);       // blocchi da 16 px su 640x480
	vec2 bid = floor(uv * grid);
	float slot = floor(t * 7.0);
	float face = mix(0.25, 1.0, smoothstep(0.16, 0.42, length((uv - vec2(0.5, 0.42)) * vec2(1.35, 1.0))));      // sul volto meno blocchi
	float bad = step(1.0 - (0.002 + intensity * 0.20) * face, h(bid + slot * 1.7));
	float glitch_band = step(0.985 - intensity * 0.05, h(vec2(floor(uv.y * 30.0), slot)));
	// blocchi che saltano di posto o si congelano (tempo fermo al blocco precedente)
	vec2 off = (vec2(h(bid + 3.1 + slot), h(bid + 7.7 + slot)) - 0.5) * 2.0 / grid * 2.0;
	vec2 suv = mix(uv, uv + off, bad);
	suv.x += glitch_band * (h(vec2(slot, 4.0)) - 0.5) * 0.08;
	suv.x += 0.0015 * sin(uv.y * 40.0 + t * 3.0) * intensity;      // otturatore a scansione
	vec3 c = texture(TEXTURE, suv).rgb;
	// blocchi compressi: colore quantizzato, crominanza sbiadita
	vec3 q = floor(c * 14.0 + 0.5) / 14.0;
	float lum = dot(q, vec3(0.30, 0.55, 0.15));
	q = mix(vec3(lum), q, 0.6 + 0.3 * h(bid + slot));
	c = mix(c, q, bad);
	// grana digitale colorata, piu' forte nelle ombre
	vec3 n = vec3(h(UV * 640.0 + t * 7.0), h(UV * 640.0 + t * 7.0 + 11.0), h(UV * 640.0 + t * 7.0 + 23.0)) - 0.5;
	float shadow = 1.0 - smoothstep(0.0, 0.55, dot(c, vec3(0.3, 0.55, 0.15)));
	c += n * (0.02 + 0.18 * intensity + 0.14 * shadow * (0.3 + intensity));
	// bande di errore colorate (verde/magenta) quando il segnale e' molto disturbato
	float err = glitch_band * step(0.6, intensity);
	c = mix(c, c * vec3(0.4, 1.3, 0.5) + vec3(0.0, 0.1, 0.0), err * 0.5);
	c = (c - 0.5) * 1.06 + 0.5;
	c = mix(c, vec3(0.04, 0.05, 0.06) + n.x * 0.5, dropout);
	float vig = smoothstep(1.05, 0.45, length(UV - 0.5) * 1.25);
	COLOR = vec4(c * (0.82 + 0.18 * vig), 1.0);
}
"""

# id registrazione -> [personaggio, data, secondi dalla mezzanotte]; "convoy" = squadra di oggi (2026), le altre = base (1992)
const CAST := {
	"convoy": ["tech", "DEC 22 2026", 11520],
	"mb": ["sci", "MAR 02 1992", 31200],
	"mid": ["doc", "JUN 21 1992", 75300],
	"level1": ["doc", "JUL 13 1992", 49800],
}
# data/ora della sovrimpressione per registrazione: si cambia qui (o con RecPerson.stamp_override[id] = ["MMM GG AAAA", secondi_da_mezzanotte]); per le registrazioni della base l'anno viene sempre limitato a 1992
static var stamp_override := {}
const TODAY_IDS := ["convoy"]      # registrazioni di oggi (2026): non si limita l'anno
const TONE_CLIP := {0: "talk_calm", 1: "talk_grave", 2: "talk_urgent"}
const FRAME_ASPECT := 4.0 / 3.0

var digital := false      # camera digitale moderna (registrazioni di OGGI) invece del nastro VHS 1992
var who := "tech"
var rec_id := "convoy"
var vp: SubViewport
var tex_rect: TextureRect
var vmat: ShaderMaterial
var frame_bg: ColorRect
var lbl_date: Label
var lbl_play: Label
var lbl_cnt: Label
var cam: Camera3D
var person: Node3D
var skel: Skeleton3D
var anim: AnimationPlayer
var jaw_i := -1
var mc_i := [-1, -1]
var mc_rest: Array = []
var syl: Array = []            # [tempo, ampiezza, forma] della riga corrente (forma: 0 aperta, 1 tonda, 2 larga)
var line_dur := 1.0
var tone := 0
var env := PackedFloat32Array()      # inviluppo della voce (finestre da 20 ms, 0..1); vuoto = lip-sync solo sul testo
var jaw_v := 0.0
var round_v := 0.0
var wide_v := 0.0
var cur_clip := ""
var t_now := 0.0
var noise_now := 0.3
var stamp_t0 := 11520
var stamp_day := "DEC 22 2026"
var cam_base := Vector3(0, 0.63, 1.12)
var push := 0.0

static func model_path(w: String, hq: bool) -> String:
	return "res://assets/models/pista_g/person_%s%s.glb" % [w, "" if hq else "_med"]

static func make(id := "convoy"):
	if OS.has_environment("DAX_REC_ID"):      # solo per le prove a schermo
		id = OS.get_environment("DAX_REC_ID")
	var cast: Array = CAST.get(id, CAST["convoy"])
	var hq := AutoQuality.rich()
	var path := model_path(cast[0], hq)
	if not ResourceLoader.exists(path):
		path = model_path(cast[0], not hq)
		if not ResourceLoader.exists(path):
			return null
	var rp = load("res://scripts/ui/rec_person.gd").new()
	rp.rec_id = id
	rp.who = cast[0]
	rp.stamp_day = cast[1]
	rp.stamp_t0 = cast[2]
	if stamp_override.has(id):
		rp.stamp_day = str(stamp_override[id][0])
		rp.stamp_t0 = int(stamp_override[id][1])
	var yr: String = rp.stamp_day.get_slice(" ", 2)
	if yr.is_valid_int() and int(yr) > 1992 and not (id in TODAY_IDS and int(yr) == 2026):      #dentro la base mai oltre il 1992
		rp.stamp_day = rp.stamp_day.get_slice(" ", 0) + " " + rp.stamp_day.get_slice(" ", 1) + " 1992"
	rp.setup(path)
	return rp

func setup(path: String) -> void:
	digital = rec_id in TODAY_IDS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame_bg = ColorRect.new()
	frame_bg.color = Color(0.02, 0.02, 0.02)
	frame_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(frame_bg)
	vp = SubViewport.new()
	# Ritratto piu' definito (quasi il doppio dei pixel e bordi lisci dove il dispositivo regge)
	var rich := AutoQuality.rich()
	if digital:
		vp.size = Vector2i(960, 720) if rich else Vector2i(720, 540)
	else:
		vp.size = Vector2i(640, 480) if rich else Vector2i(480, 360)
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X if rich else Viewport.MSAA_2X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.03, 0.03, 0.035)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.58, 0.6)
	env.ambient_light_energy = 0.32
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var set_path := "res://assets/models/pista_g/set_%s.glb" % who
	if ResourceLoader.exists(set_path):
		vp.add_child((load(set_path) as PackedScene).instantiate())
	person = (load(path) as PackedScene).instantiate()
	vp.add_child(person)
	skel = _find_skel(person)
	anim = _find_anim(person)
	if skel != null:
		jaw_i = skel.find_bone("jaw")
		mc_i = [skel.find_bone("mouthc_L"), skel.find_bone("mouthc_R")]
		for i in 2:
			mc_rest.append(skel.get_bone_pose_position(mc_i[i]) if mc_i[i] >= 0 else Vector3.ZERO)
	if anim != null:
		for n in anim.get_animation_list():
			var a := anim.get_animation(n)
			if n != "RESET":
				a.loop_mode = Animation.LOOP_LINEAR
		_play("idle_calm", 0.0)
	# luci: lampada da tavolo calda a sinistra, riempimento freddo debole, luce da sopra
	var key := OmniLight3D.new()
	key.position = Vector3(-0.55, 1.05, 0.75)
	key.light_color = Color(1.0, 0.86, 0.66)
	key.light_energy = 0.9
	key.omni_range = 4.0
	vp.add_child(key)
	var fill := OmniLight3D.new()
	fill.position = Vector3(0.7, 0.8, 1.2)
	fill.light_color = Color(0.7, 0.82, 1.0)
	fill.light_energy = 0.3
	fill.omni_range = 4.0
	vp.add_child(fill)
	var top := OmniLight3D.new()
	top.position = Vector3(0.0, 1.5, 0.3)
	top.light_color = Color(0.95, 1.0, 0.95)
	top.light_energy = 0.35
	top.omni_range = 4.0
	vp.add_child(top)
	cam = Camera3D.new()
	cam.fov = 25.0
	cam.position = cam_base
	vp.add_child(cam)
	cam.look_at_from_position(cam_base, Vector3(0, 0.63, 0))
	cam.current = true
	tex_rect = TextureRect.new()
	tex_rect.texture = vp.get_texture()
	tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex_rect.stretch_mode = TextureRect.STRETCH_SCALE
	tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = DIGITAL_SHADER if digital else VHS_SHADER
	vmat = ShaderMaterial.new()
	vmat.shader = sh
	tex_rect.material = vmat
	add_child(tex_rect)
	lbl_date = _osd(Color(1.0, 0.95, 0.6))
	lbl_play = _osd(Color(0.9, 1.0, 0.9))
	lbl_cnt = _osd(Color(0.9, 1.0, 0.9))
	lbl_play.text = "PLAY >"
	if digital:
		lbl_play.text = "REC"
		lbl_play.add_theme_color_override("font_color", Color(1.0, 0.25, 0.2))
		lbl_cnt.add_theme_color_override("font_color", Color(1, 1, 1))
		lbl_date.add_theme_color_override("font_color", Color(1, 1, 1))
		for l in [lbl_date, lbl_play, lbl_cnt]:
			l.add_theme_font_size_override("font_size", 20)

func _osd(col: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", 22)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 5)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l

func _find_skel(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n
	for c in n.get_children():
		var r := _find_skel(c)
		if r != null:
			return r
	return null

func _find_anim(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n
	for c in n.get_children():
		var r := _find_anim(c)
		if r != null:
			return r
	return null

func _play(clip: String, blend := 0.6) -> void:
	if anim == null or clip == cur_clip or not anim.has_animation(clip):
		return
	cur_clip = clip
	anim.play(clip, blend)

## posiziona il riquadro: 4:3, centrato in alto sotto il titolo (lascia posto ai sottotitoli)
func layout(vp_size: Vector2) -> void:
	var h := vp_size.y * 0.58
	var w := h * FRAME_ASPECT
	size = Vector2(w, h)
	position = Vector2((vp_size.x - w) * 0.5, 70.0)
	frame_bg.position = Vector2(-8, -8)
	frame_bg.size = size + Vector2(16, 16)
	tex_rect.position = Vector2.ZERO
	tex_rect.size = size
	lbl_play.position = Vector2(18, 12)
	lbl_cnt.position = Vector2(18, 40)
	lbl_date.position = Vector2(18, h - 70)

## nuova riga di sottotitolo: sceglie la clip dal tono e prepara la sequenza di sillabe per la bocca
func set_line(text: String, dur: float, strong: bool, clear: bool, voice: AudioStream = null) -> void:
	line_dur = dur
	env = _envelope(voice)
	tone = 2 if clear else (1 if strong else 0)
	_play(TONE_CLIP[tone])
	syl.clear()
	var speak := maxf(dur - 0.45, 0.4)
	var weights: Array = []
	var total := 0.0
	var low := text.to_lower()
	for ch in low:
		var w := 1.0
		if ch == " ":
			w = 0.5
		elif ch in ",;:":
			w = 2.2
		elif ch in ".?!":
			w = 3.2
		weights.append(w)
		total += w
	var acc := 0.0
	var prev_v := false
	for i in low.length():
		var ch := low[i]
		var isv := ch in "aeiouy"
		if isv and not prev_v:
			var shape := 0
			if ch in "ou":
				shape = 1
			elif ch in "ei":
				shape = 2
			var amp := 1.0 if ch in "ao" else (0.75 if ch in "eu" else 0.55)
			syl.append([0.12 + speak * (acc + weights[i] * 0.5) / total, amp, shape])
		prev_v = isv
		acc += weights[i]

var env_win := 0.02      # durata di una finestra dell'inviluppo (0,05 s se precalcolato in voice_env.gd)

func _envelope(st: AudioStream) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	# i WAV importati sono compressi (QOA) e non si leggono a campioni: inviluppo precalcolato (scripts/ui/voice_env.gd)
	if st != null:
		var nm := st.resource_path.get_file().get_basename()
		var pre: Variant = VoiceEnvC.DATA.get(nm)
		if pre != null and (pre as Array).size() > 0:
			env_win = VoiceEnvC.WIN
			print("RECENV ", nm, " finestre=", (pre as Array).size())
			return PackedFloat32Array(pre)
	env_win = 0.02
	var w := st as AudioStreamWAV
	if w == null or w.format != AudioStreamWAV.FORMAT_16_BITS or w.data.size() < 2000:
		return out
	var ch := 2 if w.stereo else 1
	var win := int(w.mix_rate * 0.02) * ch
	var n := w.data.size() / 2
	var mx := 0.001
	var i := 0
	while i + win <= n:
		var acc := 0.0
		var cnt := 0
		var j := i
		while j < i + win:
			var v := float(w.data.decode_s16(j * 2)) / 32768.0
			acc += v * v
			cnt += 1
			j += 6 * ch
		var r := sqrt(acc / maxf(cnt, 1))
		out.append(r)
		mx = maxf(mx, r)
		i += win
	for k in out.size():
		out[k] = out[k] / mx
	return out

func _rot_world(i: int, axis: Vector3, ang: float) -> Quaternion:
	var par := skel.get_bone_parent(i)
	var pb := skel.get_bone_global_rest(par).basis if par >= 0 else Basis.IDENTITY
	var rest_q := skel.get_bone_rest(i).basis.get_rotation_quaternion()
	var r := Quaternion(axis, ang)
	return (pb.get_rotation_quaternion().inverse() * r * pb.get_rotation_quaternion() * rest_q).normalized()

func drive(t_all: float, t_line: float, dur: float, noise: float) -> void:
	var dt := t_all - t_now
	t_now = t_all
	noise_now = noise
	vmat.set_shader_parameter("intensity", noise)
	vmat.set_shader_parameter("t", t_all)
	vmat.set_shader_parameter("dropout", clampf(1.0 - t_all * 3.0, 0.0, 1.0) * 0.9)      # accensione del nastro
	# bocca: somma di impulsi sillaba
	var tgt := 0.0
	var tr_ := 0.0
	var tw_ := 0.0
	if t_line < dur - 0.3:
		for s in syl:
			var d: float = absf(t_line - s[0])
			if d < 0.085:
				var k: float = cos(d / 0.085 * PI * 0.5)
				k *= k
				tgt = maxf(tgt, k * s[1])
				if s[2] == 1:
					tr_ = maxf(tr_, k)
				elif s[2] == 2:
					tw_ = maxf(tw_, k)
	if env.size() > 0:      # con la voce: la bocca segue l'ampiezza reale del file
		var ei := int(t_line / env_win)
		tgt = env[ei] if ei < env.size() else 0.0
		tgt = clampf(tgt * 1.25, 0.0, 1.0)
	var gain: float = [1.0, 0.8, 1.3][tone]
	if env.size() > 0 and fmod(t_line, 0.5) < dt:      # prova: valori della bocca in log
		print("RECJAW t=", snappedf(t_line, 0.1), " env=", snappedf(tgt, 0.01))
	var a := minf(1.0, maxf(dt, 0.016) * 22.0)
	jaw_v = lerpf(jaw_v, tgt * gain, a)
	round_v = lerpf(round_v, tr_, a)
	wide_v = lerpf(wide_v, tw_, a)
	if skel != null and jaw_i >= 0:
		skel.set_bone_pose_rotation(jaw_i, _rot_world(jaw_i, Vector3.RIGHT, 0.02 + 0.30 * jaw_v))
		for i in 2:
			if mc_i[i] < 0:
				continue
			var sg := 1.0 if i == 0 else -1.0
			# tonda: angoli verso il centro e avanti; larga: angoli all'esterno; tono grave/urgente: angoli un po' in basso
			var off := Vector3(-sg * 0.006 * round_v + sg * 0.004 * wide_v, -0.0025 * (1.0 if tone > 0 else 0.0) - 0.002 * jaw_v, 0.0)
			var par := skel.get_bone_parent(mc_i[i])
			var pb := skel.get_bone_global_rest(par).basis
			skel.set_bone_pose_position(mc_i[i], mc_rest[i] + pb.inverse() * Vector3(off.x, off.y, -off.z))
	# camera a mano: leggera deriva, avanza piano sulle righe urgenti
	push = lerpf(push, 0.08 if tone == 2 else 0.0, minf(1.0, dt * 0.8))
	var sh := 0.0015 * (1.0 + tone)
	var p := cam_base + Vector3(sh * sin(t_all * 1.7) + 0.004 * sin(t_all * 0.31), sh * sin(t_all * 2.3 + 1.0), -push)
	cam.look_at_from_position(p, Vector3(0.0, 0.63 - 0.02 * push, 0))
	# sovrimpressione: data e ora (2026 per il convoglio, 1992 per la base), contatore del nastro
	var secs := stamp_t0 + int(t_all)
	lbl_date.text = "%s\n%02d:%02d:%02d" % [stamp_day, (secs / 3600) % 24, (secs / 60) % 60, secs % 60]
	if digital:
		lbl_date.text = "%s  %02d:%02d:%02d" % [stamp_day, (secs / 3600) % 24, (secs / 60) % 60, secs % 60]
		lbl_cnt.text = "%02d:%02d" % [int(t_all) / 60, int(t_all) % 60]
		lbl_play.visible = fmod(t_all, 1.2) < 0.8
		return
	lbl_cnt.text = "SP  0:%02d:%02d" % [int(t_all) / 60, int(t_all) % 60]
	lbl_play.visible = fmod(t_all, 1.6) < 1.1
