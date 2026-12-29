class_name RecordingOverlay
extends CanvasLayer
## Registrazione di bordo: schermo scuro, disturbo grafico (righe, grana, strappi orizzontali) piu' forte su certe frasi, sottotitoli uno alla volta (~40 s), pulsante Salta.

signal finished

const SHADER := """
shader_type canvas_item;
uniform float intensity = 0.4;
uniform float t = 0.0;
float h(vec2 p){ return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment(){
	vec2 uv = SCREEN_UV;
	float line = floor(uv.y * 220.0);
	float tear = step(0.985 - intensity * 0.06, h(vec2(line, floor(t * 12.0)))) * intensity;
	float g = h(uv * vec2(640.0, 360.0) + t);
	float scan = 0.5 + 0.5 * sin(uv.y * 900.0 + t * 30.0);
	float bar = smoothstep(0.0, 0.03, abs(fract(uv.y - t * 0.2) - 0.5) - 0.46);
	float v = 0.02 + g * (0.1 + intensity * 0.45) + scan * 0.04 + tear * 0.6 + (1.0 - bar) * intensity * 0.35;
	COLOR = vec4(vec3(v * 0.8, v, v * 0.9), 1.0);
}
"""

const PHOTO_SHADER := """
shader_type canvas_item;
uniform float intensity = 0.4;
uniform float t = 0.0;
uniform float talk = 0.0;
float h(vec2 p){ return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment(){
	vec2 uv = UV;
	float line = floor(uv.y * 120.0);
	float tear = step(0.97 - intensity * 0.05, h(vec2(line, floor(t * 10.0)))) * intensity;
	uv.x += (h(vec2(line, floor(t * 10.0))) - 0.5) * 0.08 * tear;
	uv.y += sin(t * 3.0) * 0.002 * (0.3 + intensity) + talk * 0.004;
	vec3 c = texture(TEXTURE, uv).rgb;
	float g = h(uv * vec2(320.0, 420.0) + t);
	float scan = 0.5 + 0.5 * sin(uv.y * 700.0 + t * 25.0);
	float l = dot(c, vec3(0.3, 0.55, 0.15));
	vec3 mono = vec3(l * 0.75, l, l * 0.85);
	c = mix(c * vec3(0.9, 1.0, 0.92), mono, 0.35 + 0.4 * intensity);
	c *= 0.85 + 0.15 * scan;
	c += (g - 0.5) * (0.05 + intensity * 0.35);
	c += vec3(0.1, 0.3, 0.15) * tear;
	float vig = smoothstep(0.95, 0.35, length(UV - 0.5) * 1.35);
	COLOR = vec4(c * vig, 1.0);
}
"""

var photo: TextureRect
var rp      # pista G: persona 3D con effetto VHS (convoglio: 2026, base: 1992) (se il modello esiste sostituisce ritratto e foto)
var rec_id := "convoy"
var photo_mat: ShaderMaterial
var lines: Array = []
var idx := -1
var t_line := 0.0
var dur := 1.0
var t_all := 0.0
var rect: ColorRect
var sub: Label
var sig: Label
var title: Label
var mat: ShaderMaterial
var skip: Button
var portrait: Control
var intens := 0.3
var done := false
var paused := false
var audio: AudioStreamPlayer
var voice: AudioStreamPlayer      # voce registrata (assets/audio/voices/rec_N.wav), sul bus Voice
var pause_btn: Button
# righe con disturbo forte (indici 0-based di REC_1..REC_6)
const STRONG := [2, 3]
# righe chiave: il disturbo cala per far vedere bene il volto ("do not open the container", "get out")
const CLEAR := [4, 5]
# intensita' del disturbo scelta dal giocatore (0..1), vale finche' il gioco e' aperto
static var user_noise := 0.35
var noise_slider: HSlider
var noise_label: Label

func _ready() -> void:
	layer = 40
	add_to_group("recording")      # Finche' e' aperta, le voci dei robot aspettano (robot_voice.gd)
	process_mode = Node.PROCESS_MODE_ALWAYS
	rect = ColorRect.new()
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var sh := Shader.new()
	sh.code = SHADER
	mat = ShaderMaterial.new()
	mat.shader = sh
	rect.material = mat
	add_child(rect)
	title = Label.new()
	title.text = tr("REC_TITLE")
	title.position = Vector2(40, 30)
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color(0.75, 0.95, 0.8))
	add_child(title)
	sig = Label.new()
	sig.text = tr("REC_SIGNAL")
	sig.add_theme_font_size_override("font_size", 26)
	sig.add_theme_color_override("font_color", Color(1.0, 0.3, 0.25))
	sig.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	sig.position.x -= 360
	sig.position.y += 30
	add_child(sig)
	sub = Label.new()
	sub.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	sub.offset_top = -215      # sopra cursore del disturbo e pulsanti (nessuna sovrapposizione anche su due righe)
	sub.offset_bottom = -115
	sub.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING      # il testo si scrive con la voce senza spostarsi
	sub.offset_left = 80
	sub.offset_right = -80
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.add_theme_font_size_override("font_size", 40)
	sub.add_theme_color_override("font_color", Color(0.95, 0.97, 0.9))
	sub.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	sub.add_theme_constant_override("outline_size", 8)
	add_child(sub)
	portrait = load("res://scripts/ui/portrait.gd").new()
	add_child(portrait)
	var ptx = load("res://assets/textures/gemini/ritratto_registrazione.png")
	if ptx != null:      # ritratto fotografico del capo squadra (immagine di Gemini): sostituisce il disegno 2D
		photo = TextureRect.new()
		photo.texture = ptx
		photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		photo.custom_minimum_size = Vector2(480, 640)
		photo.size = Vector2(480, 640)
		photo_mat = ShaderMaterial.new()
		photo_mat.shader = Shader.new()
		photo_mat.shader.code = PHOTO_SHADER
		photo.material = photo_mat
		add_child(photo)
		move_child(photo, rect.get_index() + 1)      # sotto titolo, sottotitoli e pulsanti
		portrait.visible = false
	rp = load("res://scripts/ui/rec_person.gd").make(rec_id)      # via load: non dipende dalla cache delle classi
	if rp != null:
		add_child(rp)
		move_child(rp, rect.get_index() + 1)
		rp.layout(get_viewport().get_visible_rect().size)
		portrait.visible = false
		if photo != null:
			photo.visible = false
	noise_label = Label.new()
	noise_label.text = tr("REC_NOISE")
	noise_label.add_theme_font_size_override("font_size", 24)
	noise_label.add_theme_color_override("font_color", Color(0.75, 0.95, 0.8))
	noise_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	noise_label.position = Vector2(40, -104)
	add_child(noise_label)
	noise_slider = HSlider.new()
	noise_slider.min_value = 0.0
	noise_slider.max_value = 1.0
	noise_slider.step = 0.05
	noise_slider.value = user_noise
	noise_slider.custom_minimum_size = Vector2(260, 44)
	noise_slider.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	noise_slider.position = Vector2(40, -66)
	noise_slider.size = Vector2(260, 44)
	noise_slider.value_changed.connect(func(v: float): user_noise = v)
	add_child(noise_slider)
	if rp != null and rp.digital:      # convoglio di OGGI: schermo pulito ed etichetta digitale (la base resta VHS 1992); il disturbo si regola anche qui
		rect.material = null
		rect.color = Color(0.03, 0.035, 0.04)
		noise_label.text = "SIGNAL NOISE"
	skip = Button.new()
	skip.text = tr("REC_SKIP")
	skip.add_theme_font_size_override("font_size", 30)
	skip.custom_minimum_size = Vector2(220, 80)
	skip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	skip.position = Vector2(-260, -110)
	skip.pressed.connect(finish)
	add_child(skip)
	pause_btn = Button.new()
	pause_btn.text = "II"
	pause_btn.add_theme_font_size_override("font_size", 30)
	pause_btn.custom_minimum_size = Vector2(120, 80)
	pause_btn.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	pause_btn.position = Vector2(-400, -110)
	pause_btn.pressed.connect(toggle_pause)
	add_child(pause_btn)
	audio = AudioStreamPlayer.new()
	audio.bus = "Voice"
	audio.stream = Sfx.streams["static_loop"]
	audio.volume_db = -14.0
	add_child(audio)
	audio.play()
	var ri := 1
	while tr("REC_%d" % ri) != "REC_%d" % ri:      # fino alla prima chiave mancante (max 20 s in totale, vedi selftest)
		lines.append(tr("REC_%d" % ri))
		ri += 1
	_next()

func _next() -> void:
	idx += 1
	if idx >= lines.size():
		finish()
		return
	sub.text = lines[idx]
	sub.visible_ratio = 0.0
	dur = 1.4 + 0.058 * (lines[idx] as String).length()
	t_line = 0.0
	_play_voice()
	if audio != null:
		audio.volume_db = -7.0 if idx in STRONG else -14.0
	if rp != null:
		rp.set_line(lines[idx], dur, idx in STRONG, idx in CLEAR, voice.stream if voice != null else null)

## voce della riga idx: res://assets/audio/voices/rec_<idx+1>.wav (se manca resta il comportamento senza voce)
func _play_voice() -> void:
	if voice != null:
		voice.stop()
	var path := "res://assets/audio/voices/rec_%d.wav" % (idx + 1)
	if not ResourceLoader.exists(path):
		return
	var st := load(path) as AudioStream
	if st == null:
		return
	if voice == null:
		voice = AudioStreamPlayer.new()
		voice.bus = "Voice"
		voice.volume_db = -1.5
		add_child(voice)
	voice.stream = st
	voice.play()
	dur = st.get_length() + 0.1      # con la voce la riga dura quanto il clip (+0,1 s): totale 19,9 s (limite 20 s)
	print("RECVOICE ", idx + 1, " ", snappedf(st.get_length(), 0.1), " s")

## quota di sottotitolo gia' scritta: segue la voce e finisce poco prima della fine del clip
static func subtitle_ratio(t: float, d: float) -> float:
	return clampf(t / maxf(d * 0.8, 0.1), 0.0, 1.0)

func toggle_pause() -> void:
	if done:
		return
	paused = not paused
	pause_btn.text = ">" if paused else "II"
	if paused:
		audio.stop()
		if voice != null:
			voice.stream_paused = true
	else:
		audio.play()
		if voice != null:
			voice.stream_paused = false

func _process(delta: float) -> void:
	if done or paused:
		return
	delta = minf(delta, 0.1)
	t_all += delta
	t_line += delta
	if voice != null and voice.playing:      # sottotitoli e bocca agganciati alla voce anche se i frame rallentano
		t_line = maxf(t_line, voice.get_playback_position())
	sub.visible_ratio = subtitle_ratio(t_line, dur)
	var strong := idx in STRONG
	var target := 0.85 if strong else 0.22
	if idx in CLEAR:
		target = 0.05
	if strong and fmod(t_all, 1.7) < 0.2:
		target = 1.0
	intens = lerpf(intens, target, minf(1.0, delta * 6.0))
	var shown := intens * (0.15 + 1.7 * user_noise)      # cursore del giocatore: 0 = quasi pulito, 1 = molto disturbato
	mat.set_shader_parameter("intensity", clampf(shown, 0.0, 1.0))
	mat.set_shader_parameter("t", t_all)
	if rp != null:
		rp.drive(t_all, t_line, dur, clampf(shown, 0.0, 1.0))
	portrait.scale = Vector2(1.3, 1.3)
	portrait.position = Vector2(get_viewport().get_visible_rect().size.x * 0.5 - 150.0 * 1.3, 62.0)
	portrait.noise = clampf(shown, 0.0, 1.0)
	portrait.female = idx % 2 == 1
	if photo != null:
		photo.position = Vector2(get_viewport().get_visible_rect().size.x * 0.5 - 240.0, 40.0)
		photo_mat.set_shader_parameter("intensity", clampf(shown, 0.0, 1.0))
		photo_mat.set_shader_parameter("t", t_all)
		photo_mat.set_shader_parameter("talk", (0.5 + 0.5 * sin(t_all * 17.0)) * (0.55 + 0.45 * sin(t_all * 5.3)) if t_line < dur - 0.3 else 0.0)
	portrait.talk = (0.5 + 0.5 * sin(t_all * 17.0)) * (0.55 + 0.45 * sin(t_all * 5.3)) if t_line < dur - 0.3 else 0.0
	sig.visible = fmod(t_all, 0.9) < 0.6 or strong
	sub.modulate.a = 1.0 if t_line < dur - 0.2 else maxf(0.0, (dur - t_line) / 0.2)
	if strong and randf() < 0.1:
		sub.position.x = randf_range(-6, 6)
	else:
		sub.position.x = 0
	if t_line >= dur:
		_next()

func finish() -> void:
	if done:
		return
	if done:
		return
	done = true
	remove_from_group("recording")
	paused = true
	if audio != null:
		audio.stop()
		audio.stream = null
	if voice != null:
		voice.stop()
		voice.stream = null
	Sfx.stop_all()
	rect.visible = false
	sub.visible = false
	portrait.visible = false
	if photo != null:
		photo.visible = false
	if rp != null:
		rp.visible = false
	sig.visible = false
	noise_slider.visible = false
	noise_label.visible = false
	skip.disabled = true
	pause_btn.disabled = true
	finished.emit()
	queue_free()
