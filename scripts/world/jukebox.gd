## (senza class_name apposta: il livello lo carica per percorso, cosi la cache delle classi non va rigenerata per partire)
extends Node3D
## Jukebox ORBIT 45 della sala giochi: modello proprio jukebox.glb (tools/blender/jukebox.py), quattro brani PROPRI (tools/music/jukebox.py,
## assets/audio/jukebox/*.ogg, nessun asset di terzi), musica 3D posizionale dal pannello dell'altoparlante (bus "Music": rispetta volume e mute di AudioSettings),
## tubi colorati che scorrono lungo l'arco (materiali emissivi jukebox_lamp0..4, nessuna luce dinamica), fondo della cupola che si accende.
## USE: spento -> A1 -> A2 -> B1 -> B2 -> spento. Si ferma da solo se parte il combattimento. Nessun costo (la targa dice FREE PLAY - STAFF).
## L'ascolto non e' verificabile dagli agenti: i controlli (--selftest) leggono lo stato, non il suono.

const TRACKS := [["A1", "NEON ROAD BOOGIE", "jukebox_a1"], ["A2", "LAST TRAM HOME", "jukebox_a2"], ["B1", "COPPER MOON TWIST", "jukebox_b1"], ["B2", "SNOWED IN AT BAR 12", "jukebox_b2"]]
const DIR := "res://assets/audio/jukebox/"
const SONG_DB := -6.0
const MAX_DIST := 11.0

var track := -1                  # -1 = spento
var interact: Interactable
var player3d: AudioStreamPlayer3D
var _lamp_mats: Array = []
var _back_mat: StandardMaterial3D
var _t := 0.0
var _glow := 0.0                 # 0..1, sale e scende dolcemente

func _ready() -> void:
	if OS.get_cmdline_user_args().has("--nojukebox"):      # prova: foto "prima" della sala senza jukebox
		queue_free()
		return
	var res := load("res://assets/models/props/jukebox.glb") as PackedScene
	if res != null:
		var m := res.instantiate() as Node3D
		add_child(m)
		for i in 5:
			var mi := _find(m, "jukebox_lamp%d" % i)
			if mi != null:
				var sm := _unique(mi)
				_lamp_mats.append(sm)
		var bk := _find(m, "jukebox_backlight")
		if bk != null:
			_back_mat = _unique(bk)
	player3d = AudioStreamPlayer3D.new()
	player3d.name = "JukeboxAudio"
	player3d.bus = "Music"
	player3d.unit_size = 2.2
	player3d.max_distance = MAX_DIST
	player3d.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	player3d.volume_db = SONG_DB
	player3d.position = Vector3(0, 0.3, 0.1)      # dietro la griglia dell'altoparlante
	add_child(player3d)
	interact = Interactable.new()
	interact.prompt = "Start the jukebox"
	interact.reach = 2.1
	interact.position = Vector3(0, 0.95, 0.55)
	interact.callback = use
	add_child(interact)
	_apply_glow(0.0)
	if OS.get_cmdline_user_args().has("--jukeon"):      # prova: lo accende subito (foto con i tubi accesi)
		call_deferred("use")

func _find(n: Node, nm: String) -> MeshInstance3D:
	for c in n.find_children("*", "MeshInstance3D", true, false):
		if String(c.name).begins_with(nm):
			return c as MeshInstance3D
	return null

func _unique(mi: MeshInstance3D) -> StandardMaterial3D:
	var src := mi.get_active_material(0) as StandardMaterial3D
	if src == null:
		return null
	var sm := src.duplicate() as StandardMaterial3D
	mi.set_surface_override_material(0, sm)
	sm.emission_enabled = true
	return sm

func is_on() -> bool:
	return track >= 0

func title() -> String:
	return "" if track < 0 else "%s - %s" % [TRACKS[track][0], TRACKS[track][1]]

## premi USE: accende, cambia brano, poi spegne dopo l'ultimo
func use() -> void:
	var nxt := track + 1
	if nxt >= TRACKS.size():
		stop(true)
		return
	Sfx.play("clink", -9.0, 1.35)
	var tw := get_tree().create_timer(0.45)
	tw.timeout.connect(func():
		Sfx.play("thud", -16.0, 1.6)
		Sfx.play("click", -10.0, 0.7))
	_start(nxt)
	GameState.say("Jukebox: " + title())

func _start(i: int) -> void:
	track = i
	interact.prompt = "Next song (now: %s)" % String(TRACKS[i][0])
	if Music.enabled and player3d != null:
		var st = load(DIR + String(TRACKS[i][2]) + ".ogg")
		if st is AudioStreamOggVorbis:
			(st as AudioStreamOggVorbis).loop = true
		player3d.stream = st
		player3d.play(0.0)

func stop(announce := false) -> void:
	if track < 0:
		return
	track = -1
	interact.prompt = "Start the jukebox"
	if player3d != null:
		player3d.stop()
	if announce:
		Sfx.play("click", -8.0, 0.6)
		GameState.say("Jukebox: off")

func _process(delta: float) -> void:
	_t += delta
	if track >= 0 and Music.combat_on:
		stop()
	_glow = move_toward(_glow, 1.0 if track >= 0 else 0.0, delta * 2.5)
	_apply_glow(_t)

func _apply_glow(t: float) -> void:
	for i in _lamp_mats.size():
		var sm: StandardMaterial3D = _lamp_mats[i]
		if sm == null:
			continue
		var ph := 0.5 + 0.5 * sin(t * 5.5 - float(i) * TAU / 5.0)      # il massimo scorre da un colore al successivo: i tubi "corrono"
		sm.emission_energy_multiplier = 0.12 + _glow * (0.25 + 3.2 * ph * ph)
	if _back_mat != null:
		_back_mat.emission_energy_multiplier = 0.15 + _glow * (0.9 + 0.12 * sin(t * 2.1))
