extends Node
## MusicManager (rifatto): musica heavy metal propria di sottofondo, a strati. Ogni zona ha due stem allineati (a = ambiente, b = metallo)
## piu' lo strato di combattimento condiviso; il passaggio tra zone e tra strati e' una dissolvenza (nessun taglio tra intro, titolo, miniera, galleria, base).
## Volume musica separato (Music.volume, bus "Music", salvato da AudioSettings), mute, pausa e ducking dinamico.
##
## Perche' prima non si sentiva: (1) la musica era SPENTA con qualsiasi argomento da riga di comando (anche --test, --level=1): ora e' spenta solo
## in headless (salvo --music), con --nomusic o con --selftest; (2) nel settings.cfg reale c'era Master_mute=true: ora il Master muto non si carica ne' si salva;
## (3) nessun controllo di livello: ora ogni stem ha un livello pareggiato (STEM_DB) e un livello generale (MIX_DB) tarati sulle misure.

const DIR := "res://assets/audio/music/"
const SILENT := -60.0

## livello generale della musica (dB, applicato ai player, NON al bus: lo slider del menu resta 0..100% del bus Music)
const MIX_DB := 2.0
## pareggio dei brani (dB): tutti portati allo stesso livello RMS
const STEM_DB := {"intro": -2.7, "mine_a": -5.6, "mine_b": 1.7, "base_a": -9.0, "base_b": -1.3, "combat": -5.1, "reactor_slow": -3.8, "reactor_fast": -4.0,
	"st_death": -4.3, "st_door": 4.9, "st_key": 5.7, "st_win": -7.7}      # = -22 dBFS RMS meno l'RMS grezzo di ogni OGG
## ducking dinamico (dB sotto): voce/registrazioni (bus Voice), messaggi del drone e del robot (GameState.message), sparo (picco sul bus SFX)
const DUCK_VOICE := 5.0
const DUCK_MSG := 4.0
const DUCK_SHOT := 3.0
## zona sicura (arma abbassata): solo ambiente, piu' bassa
const SAFE_A_DB := -7.0

var enabled := true
var zone := ""
var combat_on := false
var safe_on := false
var ducked := false
var players: Dictionary = {}     # nome stem -> AudioStreamPlayer
var target_db: Dictionary = {}
var duck_db := 0.0               # ducking corrente (dB, <= 0)
var _poll := 0.0
var _duck_t := 0.0
var _rec: AudioEffectRecord
var _dump_left := -1.0
var _dump_path := ""

## volume e mute della musica sono quelli del bus "Music" (AudioSettings)
var volume: float:
	get: return float(AudioSettings.vol["Music"])
	set(v): AudioSettings.set_volume("Music", v)
var muted: bool:
	get: return bool(AudioSettings.mute["Music"])
	set(v): AudioSettings.set_mute("Music", v)

# quali stem compongono ogni zona: [stem ambiente, stem metal]
const ZONES := {"intro": ["intro", ""], "mine": ["mine_a", "mine_b"], "base": ["base_a", "base_b"], "reactor": ["reactor_slow", ""], "reactor_fast": ["reactor_fast", ""]}

## la musica e' attiva sempre, tranne: headless senza --music, --nomusic, --selftest (e i comandi di prova che la spegnono apposta)
static func enabled_for(args: PackedStringArray, headless: bool) -> bool:
	if args.has("--nomusic") or args.has("--selftest"):
		return false
	if headless and not args.has("--music"):
		return false
	return true

static func should_be_enabled() -> bool:
	return enabled_for(LaunchArgs.get_user(), DisplayServer.get_name() == "headless")

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_audiodump_setup()
	enabled = should_be_enabled()
	if not enabled:
		return
	GameState.player_died.connect(func(): stinger("st_death"))
	GameState.clue_collected.connect(func(_id): stinger("st_key"))
	GameState.message.connect(func(t: String): _duck_t = maxf(_duck_t, 2.0 + t.length() * 0.05))

func _player(nm: String, loop := true) -> AudioStreamPlayer:
	if players.has(nm):
		return players[nm]
	var path := DIR + nm + ".ogg"
	if not ResourceLoader.exists(path):
		return null
	var st = load(path)
	if st is AudioStreamOggVorbis:
		(st as AudioStreamOggVorbis).loop = loop
	var p := AudioStreamPlayer.new()
	p.stream = st
	p.volume_db = SILENT
	p.bus = "Music"
	add_child(p)
	players[nm] = p
	target_db[nm] = SILENT
	return p

## cambia zona con dissolvenza; "" = silenzio
func set_zone(z: String) -> void:
	if not enabled or z == zone:
		return
	zone = z
	for nm in target_db.keys():
		target_db[nm] = SILENT
	if ZONES.has(z):
		for nm in ZONES[z]:
			if nm == "":
				continue
			var p := _player(nm)
			if p != null and not p.playing:
				p.play()
		_apply_levels()
	if combat_on:
		_player("combat")

func combat(on: bool) -> void:
	if not enabled or on == combat_on:
		return
	combat_on = on
	if on:
		var p := _player("combat")
		if p != null and not p.playing:
			p.play()
	_apply_levels()

func safe(on: bool) -> void:
	if on == safe_on:
		return
	safe_on = on
	_apply_levels()

func duck(on: bool) -> void:
	ducked = on
	_duck_t = 4.0 if on else 0.0

func stinger(nm: String) -> void:
	if not enabled or muted:
		return
	var p := _player(nm, false)
	if p != null:
		p.volume_db = -4.0 + float(STEM_DB.get(nm, 0.0)) + MIX_DB
		p.play()

## livelli di destinazione di ogni stem (dB prima di MIX_DB, STEM_DB e ducking)
func _apply_levels() -> void:
	if not ZONES.has(zone):
		return
	var st: Array = ZONES[zone]
	var has_metal: bool = st[1] != ""
	var a_db := -3.0 if has_metal else -1.0
	var b_db := -5.0 if has_metal else SILENT      # in giro: ambiente e metallo insieme, il metallo un poco dietro
	if safe_on:
		a_db = SAFE_A_DB                               # zona sicura: piu' bassa, senza metallo
		b_db = SILENT
	elif combat_on:
		a_db = -9.0 if has_metal else -4.0             # combattimento: il brano di combattimento davanti, il metallo della zona sotto
		b_db = -6.0 if has_metal else SILENT
	target_db[st[0]] = a_db
	if has_metal:
		target_db[st[1]] = b_db
	if players.has("combat"):
		target_db["combat"] = 1.0 if (combat_on and not safe_on) else SILENT

func _process(delta: float) -> void:
	_audiodump_step(delta)
	if not enabled:
		return
	if _duck_t > 0.0:
		_duck_t -= delta
	ducked = _duck_t > 0.0
	# ducking dinamico: voce (registrazioni) e sparo si leggono dal picco dei bus; i messaggi del drone/robot dal segnale
	var want_duck := 0.0
	if _bus_peak("Voice") > -42.0:
		want_duck = -DUCK_VOICE
	if ducked:
		want_duck = minf(want_duck, -DUCK_MSG)
	if _bus_peak("SFX") > -14.0:
		want_duck = minf(want_duck, -DUCK_SHOT)
	duck_db = move_toward(duck_db, want_duck, delta * (40.0 if want_duck < duck_db else 5.0))      # attacco veloce, rilascio lento
	for nm in target_db.keys():
		var p: AudioStreamPlayer = players.get(nm)
		if p == null or not p.playing or p.stream is AudioStreamOggVorbis and not (p.stream as AudioStreamOggVorbis).loop:
			continue
		var tdb: float = float(target_db[nm])
		var want := (tdb + float(STEM_DB.get(nm, 0.0)) + MIX_DB + duck_db) if tdb > SILENT else SILENT
		p.volume_db = move_toward(p.volume_db, want, delta * 24.0)
		if tdb <= SILENT and p.volume_db <= SILENT + 0.5:
			p.stop()
	_poll += delta
	if _poll > 0.5:
		_poll = 0.0
		_watch()

func _bus_peak(bus: String) -> float:
	var i := AudioServer.get_bus_index(bus)
	if i < 0:
		return -80.0
	return maxf(AudioServer.get_bus_peak_volume_left_db(i, 0), AudioServer.get_bus_peak_volume_right_db(i, 0))

## combattimento: nemici vivi vicini al giocatore; zona tranquilla: campo base, stazione e sala giochi (player.in_rest_area)
func _watch() -> void:
	var pl := get_tree().get_first_node_in_group("player")
	if pl == null:
		return
	var near := false
	for e in get_tree().get_nodes_in_group("enemies"):
		if e is Node3D and is_instance_valid(e) and (e as Node3D).global_position.distance_to((pl as Node3D).global_position) < 16.0:
			near = true
			break
	if pl.has_method("in_rest_area"):
		safe(bool(pl.call("in_rest_area")) and not near)
	combat(near)

## stato per selftest e prove
func state() -> Dictionary:
	var playing: Array = []
	for nm in players.keys():
		if (players[nm] as AudioStreamPlayer).playing:
			playing.append(nm)
	return {"enabled": enabled, "zone": zone, "combat": combat_on, "safe": safe_on, "playing": playing, "duck_db": duck_db}

## --audiodump=<file.wav>[,secondi] (o DAX_AUDIODUMP=<file.wav>): registra il bus Master (musica + effetti + voci) e salva un WAV
## dopo N secondi (30 se omesso); poi stampa AUDIODUMP con picco e RMS. Serve a misurare il mix in una partita vera (finestra reale o headless).
func _audiodump_setup() -> void:
	var spec := OS.get_environment("DAX_AUDIODUMP")
	for a in LaunchArgs.get_user():
		if a.begins_with("--audiodump="):
			spec = a.substr(12)
	if spec == "":
		return
	var parts := spec.split(",")
	_dump_path = parts[0]
	_dump_left = float(parts[1]) if parts.size() > 1 else 30.0
	_rec = AudioEffectRecord.new()
	AudioServer.add_bus_effect(0, _rec)
	_rec.set_recording_active(true)

func _audiodump_step(delta: float) -> void:
	if _dump_left < 0.0:
		return
	_dump_left -= delta
	if _dump_left > 0.0:
		return
	_dump_left = -1.0
	_rec.set_recording_active(false)
	var w: AudioStreamWAV = _rec.get_recording()
	if w == null:
		print("AUDIODUMP nessuna registrazione")
		return
	w.save_to_wav(_dump_path)
	var d := w.data
	var n := d.size() / 2
	var pk := 0.0
	var ss := 0.0
	for i in n:
		var v := float(d.decode_s16(i * 2)) / 32768.0
		pk = maxf(pk, absf(v))
		ss += v * v
	print("AUDIODUMP %s picco=%.1f dBFS rms=%.1f dBFS durata=%.1f s" % [_dump_path, linear_to_db(maxf(pk, 1e-6)), linear_to_db(sqrt(ss / float(maxi(n, 1))) + 1e-9), float(n) / float(w.mix_rate) / (2.0 if w.stereo else 1.0)])
