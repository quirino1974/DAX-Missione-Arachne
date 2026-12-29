extends Node
## Impostazioni audio: bus Godot Master, Music, SFX, Ambient, Voice; volume lineare 0..1 mappato in dB, mute per bus,
## valori salvati in user://settings.cfg (sezione "audio_buses") e riapplicati all'avvio. Il menu e' scripts/ui/settings.gd.

const BUS_NAMES := ["Master", "Music", "SFX", "Ambient", "Voice"]
const DEFAULTS := {"Master": 1.0, "Music": 0.7, "SFX": 1.0, "Ambient": 1.0, "Voice": 1.0}
const REAL_PATH := "user://settings.cfg"
const TEST_PATH := "user://settings_test.cfg"
## Bandiere e variabili d'ambiente di PROVA: se ce n'e' una, volumi e mute si salvano in settings_test.cfg e NON nel file reale
## del giocatore, cosi' nessuna prova dei dev puo' lasciargli il gioco silenziato.
const TEST_FLAGS := ["--selftest", "--test", "--route", "--fullroute", "--secretplay", "--perf", "--noquit", "--dxtest", "--dumpdraw", "--stagelog", "--pilelog", "--nomusic", "--fpsprobe", "--bootshots", "--audiodump"]
const TEST_ENVS := ["DAX_NODOG", "DAX_SFXDUMP", "DAX_RELOADTEST", "DAX_AUDIODUMP", "DAX_HERO_TEST", "DAX_INTRO_TEST", "DAX_SCENE_TEST", "DAX_REX_SHOTS", "DAX_DRONE_LOG", "DAX_DRONE_SHOT", "DAX_POD_SHOT", "DAX_HANDFIRE"]
var path := REAL_PATH
var vol: Dictionary = DEFAULTS.duplicate()
var mute: Dictionary = {"Master": false, "Music": false, "SFX": false, "Ambient": false, "Voice": false}

## true se il processo e' una prova (bandiera o variabile d'ambiente di prova)
static func is_test_run() -> bool:
	for a in LaunchArgs.get_user():
		for f in TEST_FLAGS:
			if a == f or a.begins_with(f + "="):
				return true
	for e in TEST_ENVS:
		if OS.has_environment(e):
			return true
	return false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if is_test_run():
		path = TEST_PATH
	for b in BUS_NAMES:
		if b != "Master" and AudioServer.get_bus_index(b) == -1:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, b)
			AudioServer.set_bus_send(i, "Master")
	load_settings()
	apply_all()

## mappatura slider lineare -> dB (0 = silenzio)
static func to_db(v: float) -> float:
	if v <= 0.001:
		return -80.0
	return linear_to_db(clampf(v, 0.0, 1.0))

func set_volume(b: String, v: float) -> void:
	vol[b] = clampf(v, 0.0, 1.0)
	_apply(b)
	save_settings()

func set_mute(b: String, m: bool) -> void:
	mute[b] = m
	_apply(b)
	save_settings()

func reset_defaults() -> void:
	vol = DEFAULTS.duplicate()
	for b in BUS_NAMES:
		mute[b] = false
	apply_all()
	save_settings()

func _apply(b: String) -> void:
	var i := AudioServer.get_bus_index(b)
	if i < 0:
		return
	AudioServer.set_bus_volume_db(i, to_db(float(vol[b])))
	AudioServer.set_bus_mute(i, bool(mute[b]))

func apply_all() -> void:
	for b in BUS_NAMES:
		_apply(b)

func save_settings() -> void:
	var cf := ConfigFile.new()
	cf.load(path)
	for b in BUS_NAMES:
		cf.set_value("audio_buses", b + "_vol", float(vol[b]))
		cf.set_value("audio_buses", b + "_mute", bool(mute[b]) and b != "Master")      # il Master muto non si salva mai
	cf.save(path)

func load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(path) != OK:
		# migrazione dai valori della prima versione (solo musica)
		return
	for b in BUS_NAMES:
		vol[b] = clampf(float(cf.get_value("audio_buses", b + "_vol", DEFAULTS[b])), 0.0, 1.0)
		mute[b] = bool(cf.get_value("audio_buses", b + "_mute", false)) and b != "Master"      # il gioco non parte mai con il Master muto
