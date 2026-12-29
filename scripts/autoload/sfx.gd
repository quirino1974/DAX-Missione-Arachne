extends Node

## I rumori di Rex e Moschito (passi meccanici, rotori, suoni) partono al 70% del livello precedente (3,1 dB); il volume effetti li regola come prima
const COMPANION_DB := -3.1
## Effetti sonori sintetizzati in codice (autoload "Sfx"): nessun file audio esterno.

const RATE := 22050
var streams := {}
var players: Array[AudioStreamPlayer] = []
var next := 0
var enabled := true

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 8:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		players.append(p)
	# ogni arma ha un suono proprio (durata, timbro, rimbombo, eco diversi): pistola secca e acuta, fucile con colpo e rimbombo medio, pompa cupa e lunga, doppietta profonda con eco, M60 breve e metallica
	streams["rifle"] = _gun(0.42, 0.55, 120.0, 9.0, 5.0, 0.0, 0.0, 0.9)
	streams["shotgun"] = _gun(0.75, 0.28, 72.0, 5.0, 3.2, 0.0, 0.0, 0.5)
	streams["double"] = _gun(1.15, 0.2, 52.0, 4.0, 2.6, 0.13, 0.55, 0.45)
	streams["m60"] = _gun(0.17, 0.42, 150.0, 14.0, 9.0, 0.045, 0.35, 0.8)
	# La coppia di SMG ha due suoni propri, brevi e secchi, di timbro diverso (destra piu' acuta, sinistra piu' piena) e diversi da ogni altra arma; generati qui, non ascoltati (prova solo di livello e di unicita')
	streams["smg_r"] = _gun(0.11, 0.78, 340.0, 24.0, 16.0, 0.0, 0.0, 1.0)
	streams["smg_l"] = _gun(0.115, 0.6, 205.0, 21.0, 15.0, 0.02, 0.2, 0.9)
	streams["magnum"] = _gun(0.6, 0.62, 95.0, 8.0, 4.0, 0.09, 0.4, 0.7)      #.44, colpo secco con rimbombo grave
	streams["fifty"] = _gun(0.55, 0.85, 72.0, 7.0, 5.5, 0.075, 0.45, 1.0)      #.50, schiocco piu' forte e botta piu' bassa della .44
	streams["launcher"] = _gun(0.4, 0.14, 60.0, 9.0, 6.0, 0.0, 0.0, 0.2)      #"tonfo" del lanciagranate (lo scoppio e' "explosion")
	streams["stab"] = _swish(0.22)
	streams["bug_throw"] = _swish(0.35)      # Lancio e sbuffo della granata insetticida
	streams["gas_hiss"] = _hiss(2.4)
	streams["wings"] = _wings(1.3)
	streams["flame"] = _flame(0.5)
	streams["pistol"] = _gun(0.2, 0.9, 260.0, 18.0, 11.0, 0.0, 0.0, 1.0)
	streams["click"] = _shot(0.05, 0.5, 900.0)
	streams["reload"] = _reload()
	_reload_streams()
	streams["pickup"] = _beep(880.0, 1320.0, 0.18)
	streams["note"] = _beep(520.0, 440.0, 0.25)
	streams["hit"] = _shot(0.12, 0.7, 400.0)
	streams["thud"] = _shot(0.5, 0.9, 60.0)
	streams["lever"] = _shot(0.18, 0.8, 120.0)
	streams["hum"] = _hum()
	streams["fan_loop"] = _fan_loop()
	streams["heli_loop"] = _heli_loop()
	streams["explosion"] = _explosion()
	streams["squeal"] = _squeal(0.35, 2400.0, 3600.0)
	streams["screech"] = _squeal(0.6, 900.0, 2100.0)
	streams["scratch"] = _scratch(0.9)
	streams["skitter"] = _skitter(1.2)
	streams["growl"] = _growl(0.9, 70.0)
	streams["rasp"] = _growl(1.2, 45.0)
	streams["static"] = _static(2.0, false)
	streams["static_loop"] = _static(2.0, true)
	streams["drone"] = _drone(2.0)
	streams["clang"] = _clang()
	_pista_i_streams()
	if OS.get_environment("DAX_SFXDUMP") != "":      # solo prova: scrive i suoni di arma e ricarica in WAV nella cartella indicata, per misurarli senza ascoltarli
		for k in ["mag_out", "mag_in", "bolt_back", "bolt_fwd", "shell_in", "pump", "hinge", "snap", "belt_chain", "cover", "rifle", "pistol", "shotgun", "double", "m60", "flame", "smg_r", "smg_l", "reload", "stab", "click", "dd_ready", "clink"]:
			(streams[k] as AudioStreamWAV).save_to_wav(OS.get_environment("DAX_SFXDUMP") + "/" + k + ".wav")

func play(name: String, vol_db := -4.0, pitch := 1.0) -> void:
	if not enabled or not streams.has(name):
		return
	var st: AudioStream = streams[name]
	if st is AudioStreamWAV and (st as AudioStreamWAV).loop_mode != AudioStreamWAV.LOOP_DISABLED and name != "hum":
		return
	var p := players[next]
	next = (next + 1) % players.size()
	p.stream = streams[name]
	p.volume_db = vol_db
	p.pitch_scale = pitch
	p.play()

func _to_wav(samples: PackedFloat32Array, loop := false) -> AudioStreamWAV:
	var b := PackedByteArray()
	b.resize(samples.size() * 2)
	for i in samples.size():
		var v := int(clampf(samples[i], -1.0, 1.0) * 32000.0)
		b.encode_s16(i * 2, v)
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = b
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = samples.size()
	return w

## colpo d'arma con carattere: lp = filtro passa-basso del rumore (alto = secco/acuto, basso = cupo), thump_hz e thump_k = colpo basso e sua caduta, env_k = caduta dell'inviluppo,
## echo_t/echo_g = secondo colpo ritardato (rimbombo o seconda canna), crack = quanto e' netto lo scoppio iniziale
func _gun(dur: float, lp_k: float, thump_hz: float, thump_k: float, env_k: float, echo_t: float, echo_g: float, crack: float) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(thump_hz * 7.0)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var env := exp(-t * env_k * 2.0)
		lp += (rng.randf_range(-1, 1) - lp) * lp_k
		var v := lp * 1.1 * env + sin(TAU * thump_hz * t * exp(-t * thump_k)) * 0.85 * exp(-t * env_k)
		if t < 0.012:
			v += rng.randf_range(-1, 1) * crack * (1.0 - t / 0.012)
		s[i] = v
	if echo_g > 0.0:
		var d := int(echo_t * RATE)
		for i in range(n - 1, d - 1, -1):
			s[i] += s[i - d] * echo_g
	var pk := 0.01
	for i in n:
		pk = maxf(pk, absf(s[i]))
	for i in n:
		s[i] = s[i] / pk * 0.9
	var f := int(minf(0.03, dur * 0.25) * RATE)      # Il campione non va troncato mentre e' ancora forte (scatto a fine colpo): sfumo la coda
	for i in f:
		s[n - 1 - i] *= float(i) / float(f)
	return _to_wav(s)

## sibilo di una bomboletta che si scarica: scatto, poi rumore acuto che si spegne
func _hiss(dur: float) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 71
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var w := rng.randf_range(-1.0, 1.0)
		lp += (w - lp) * 0.25
		var v := (w - lp) * 0.75 * minf(t / 0.05, 1.0) * exp(-t * 1.1) * (0.85 + 0.15 * sin(TAU * 13.0 * t))
		if t < 0.05:
			v += sin(TAU * 140.0 * t) * (1.0 - t / 0.05) * 0.8
		s[i] = v * minf((dur - t) / 0.2, 1.0)
	return _to_wav(s)

## getto di lanciafiamme: rombo di rumore filtrato con soffio, attacco secco e coda
func _flame(dur: float) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4262
	var lp := 0.0
	var lp2 := 0.0
	for i in n:
		var t := float(i) / RATE
		var w := rng.randf_range(-1, 1)
		lp += (w - lp) * 0.12
		lp2 += (w - lp2) * 0.5
		var env := minf(t / 0.03, 1.0) * (1.0 - smoothstep(dur * 0.7, dur, t))
		var rumble := sin(TAU * 52.0 * t) * 0.35
		s[i] = (lp * 1.4 + (lp2 - lp) * 0.5 * (0.6 + 0.4 * sin(TAU * 31.0 * t)) + rumble) * env * 0.8
	return _to_wav(s)

## battito di centinaia di ali: rumore filtrato modulato a raffiche di 11-15 Hz con attacco e coda lenti
func _wings(dur: float) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4261
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		lp += (rng.randf_range(-1, 1) - lp) * 0.22
		var flap := 0.55 + 0.45 * sin(TAU * 12.5 * t + 3.0 * sin(TAU * 1.7 * t))
		var env := minf(t / 0.12, 1.0) * exp(-maxf(t - 0.35, 0.0) * 2.6)
		s[i] = lp * flap * env * 0.9
	return _to_wav(s)

func _shot(dur: float, noise_amt: float, thump_hz: float) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(thump_hz)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var env := exp(-t * (7.0 / dur))
		lp += (rng.randf_range(-1, 1) - lp) * 0.6
		s[i] = (lp * noise_amt + sin(TAU * thump_hz * t * exp(-t * 8.0)) * 0.8) * env
	return _to_wav(s)

## fendente: soffio di rumore filtrato che sale e si spegne, con un colpo secco in coda
func _swish(dur: float) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var lp := 0.0
	for i in n:
		var t := float(i) / n
		lp += (rng.randf_range(-1, 1) - lp) * lerpf(0.08, 0.5, t)
		var env := sin(PI * minf(t / 0.75, 1.0)) * (1.0 - smoothstep(0.75, 1.0, t))
		var tail := exp(-(t - 0.78) * 40.0) if t > 0.78 else 0.0
		s[i] = lp * 0.9 * env + sin(TAU * 140.0 * t * dur) * 0.4 * tail
	return _to_wav(s)

func _beep(f0: float, f1: float, dur: float) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / n
		var f := lerpf(f0, f1, t)
		s[i] = sin(TAU * f * float(i) / RATE) * 0.35 * (1.0 - t)
	return _to_wav(s)

## Suoni di ricarica per arma (sintetici propri; NON verificati all'ascolto, solo come forma d'onda)
## click metallico: somma di parziali non armoniche che decadono a velocita' diverse piu' un breve colpo di rumore iniziale
func _metal(dur: float, freqs: Array, decay: float, noise: float, seed_n: int) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_n
	var lp := 0.0
	var pk := 0.01
	for i in n:
		var t := float(i) / RATE
		var v := 0.0
		for k in freqs.size():
			v += sin(TAU * float(freqs[k]) * t) * exp(-t * decay * (1.0 + 0.45 * k)) / (1.0 + 0.5 * k)
		lp += (rng.randf_range(-1, 1) - lp) * 0.7
		v += lp * noise * exp(-t * 420.0)
		s[i] = v
		pk = maxf(pk, absf(v))
	for i in n:
		s[i] = s[i] / pk * 0.8
	return _to_wav(s)

## strisciata di metallo: rumore filtrato con inviluppo a rampa (otturatore, pompa, nastro)
func _scrape(dur: float, lp_k: float, seed_n: int, rattle_hz: float) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_n
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var u := t / dur
		lp += (rng.randf_range(-1, 1) - lp) * lp_k
		var env := minf(u / 0.1, 1.0) * (1.0 - smoothstep(0.7, 1.0, u))
		var chat := 1.0
		if rattle_hz > 0.0:
			chat = 0.35 + 0.65 * absf(sin(PI * rattle_hz * t))      # maglie del nastro che battono
		s[i] = lp * env * chat * 0.9
	return _to_wav(s)

func _reload_streams() -> void:
	streams["mag_out"] = _metal(0.16, [1250.0, 2310.0, 3650.0], 38.0, 0.5, 9101)
	streams["mag_in"] = _metal(0.2, [680.0, 1420.0, 2890.0], 30.0, 0.8, 9102)
	streams["bolt_back"] = _scrape(0.16, 0.3, 9103, 0.0)
	streams["bolt_fwd"] = _metal(0.22, [520.0, 1180.0, 2400.0], 24.0, 1.0, 9104)
	streams["shell_in"] = _metal(0.12, [2100.0, 3300.0], 55.0, 0.25, 9105)
	streams["pump"] = _scrape(0.3, 0.22, 9106, 0.0)
	streams["hinge"] = _metal(0.25, [310.0, 740.0, 1630.0], 20.0, 0.6, 9107)
	streams["snap"] = _metal(0.2, [430.0, 960.0, 2050.0], 28.0, 1.2, 9108)
	streams["belt_chain"] = _scrape(0.7, 0.55, 9109, 22.0)
	streams["cover"] = _metal(0.3, [210.0, 540.0, 1180.0, 2300.0], 16.0, 0.9, 9110)
	streams["clink"] = _metal(0.38, [3300.0, 5100.0, 7300.0], 50.0, 0.25, 9111)      # Bossolo di ottone che rimbalza sul pavimento
	streams["clink2"] = _metal(0.32, [2850.0, 4650.0, 6900.0], 58.0, 0.2, 9112)
	streams["splat"] = _shot(0.32, 0.95, 140.0)      # Ragno colpito da un dum dum
	streams["dd_ready"] = _metal(0.2, [780.0, 1650.0, 3100.0], 34.0, 0.5, 9113)

## sequenza di ricarica propria di ogni arma: (secondi dall'inizio, suono, volume dB, intonazione)
func play_reload(weapon: int) -> void:
	var seq: Array
	if weapon == GameState.Weapon.PISTOL:
		seq = [[0.0, "mag_out", -6.0, 1.2], [0.4, "mag_in", -5.0, 1.2], [0.65, "bolt_fwd", -8.0, 1.3]]
	elif weapon == GameState.Weapon.RIFLE:
		seq = [[0.0, "mag_out", -5.0, 0.9], [0.45, "mag_in", -4.0, 0.9], [0.7, "bolt_back", -8.0, 1.0], [0.85, "bolt_fwd", -5.0, 0.9]]
	elif weapon == GameState.Weapon.SHOTGUN:
		seq = [[0.15, "shell_in", -6.0, 0.9], [0.45, "shell_in", -6.0, 0.85], [0.75, "shell_in", -6.0, 0.95], [1.05, "shell_in", -6.0, 0.9], [1.3, "pump", -6.0, 0.8], [1.5, "bolt_fwd", -7.0, 0.7]]
	elif weapon == GameState.Weapon.DOUBLE:
		seq = [[0.08, "hinge", -4.0, 0.8], [0.13, "snap", -8.0, 1.5], [0.32, "clink", -9.0, 1.0], [0.72, "shell_in", -5.0, 0.8], [0.77, "shell_in", -5.0, 0.72], [1.0, "pump", -14.0, 1.4], [1.48, "hinge", -6.0, 1.0], [1.6, "snap", -3.0, 0.9]]      # Ciclo di circa 2 s (sparo doppio + ricarica di 1,8 s)
	elif weapon == GameState.Weapon.M60:
		seq = [[0.2, "cover", -4.0, 0.8], [0.8, "belt_chain", -8.0, 0.9], [1.9, "belt_chain", -9.0, 1.1], [2.6, "mag_in", -5.0, 0.6], [3.0, "cover", -3.0, 0.7]]
	elif weapon == GameState.Weapon.SMG:      # Due caricatori che escono, due che rientrano, due scatti dell'otturatore
		seq = [[0.12, "mag_out", -5.0, 1.15], [0.24, "mag_out", -8.0, 0.98], [1.2, "mag_in", -4.0, 1.1], [1.34, "mag_in", -6.0, 0.95], [1.85, "bolt_back", -8.0, 1.15], [1.97, "bolt_back", -10.0, 1.0], [2.08, "bolt_fwd", -6.0, 1.0]]
	elif weapon == GameState.Weapon.MAGNUM:      # Due tamburi che si aprono, bossoli a terra, caricatori rapidi, chiusura
		seq = [[0.15, "hinge", -6.0, 1.5], [0.25, "hinge", -9.0, 1.3], [0.75, "clink", -7.0, 1.0], [0.92, "clink", -10.0, 1.15], [1.9, "shell_in", -5.0, 1.1], [2.05, "shell_in", -7.0, 0.95], [2.55, "snap", -4.0, 1.0], [2.68, "snap", -6.0, 0.9]]
	elif weapon == GameState.Weapon.FIFTY:      # Due caricatori fuori, due dentro, due carrelli che scattano
		seq = [[0.12, "mag_out", -4.0, 0.85], [0.22, "mag_out", -7.0, 0.75], [1.2, "mag_in", -3.0, 0.82], [1.34, "mag_in", -5.0, 0.72], [1.78, "bolt_fwd", -5.0, 0.8], [1.88, "bolt_fwd", -7.0, 0.72]]
	elif weapon == GameState.Weapon.LAUNCHER:
		seq = [[0.15, "hinge", -5.0, 0.7], [0.6, "shell_in", -5.0, 0.6], [1.0, "shell_in", -5.0, 0.65], [1.4, "shell_in", -5.0, 0.55], [1.8, "shell_in", -5.0, 0.62], [2.2, "shell_in", -5.0, 0.58], [2.6, "shell_in", -5.0, 0.66], [3.0, "snap", -3.0, 0.6]]
	elif weapon == GameState.Weapon.FLAME:
		seq = [[0.3, "lever", -8.0, 0.7], [1.2, "thud", -10.0, 1.3], [2.4, "click", -6.0, 0.6]]
	else:
		seq = [[0.0, "reload", -4.0, 1.0]]
	_rl_queue.clear()
	_rl_t = 0.0
	for e in seq:
		if float(e[0]) <= 0.0:
			play(e[1], e[2], e[3])
		else:
			_rl_queue.append(e)

## I suoni di ricarica seguono la ricarica vera: fermi in pausa, annullati se la ricarica si interrompe (cambio arma, nuova partita)
var _rl_queue: Array = []
var _rl_t := 0.0

func _physics_process(delta: float) -> void:
	if _rl_queue.is_empty() or get_tree().paused:
		return
	if not GameState.reloading:
		_rl_queue.clear()
		return
	_rl_t += delta
	while not _rl_queue.is_empty() and float(_rl_queue[0][0]) <= _rl_t:
		var e: Array = _rl_queue.pop_front()
		play(e[1], e[2], e[3])

func _reload() -> AudioStreamWAV:
	var n := int(0.5 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	for i in n:
		var t := float(i) / RATE
		var e := 0.0
		for c in [0.02, 0.22, 0.42]:
			var d: float = t - c
			if d >= 0.0:
				e += exp(-d * 60.0)
		s[i] = rng.randf_range(-1, 1) * e * 0.5
	return _to_wav(s)

func _hum() -> AudioStreamWAV:
	var n := RATE
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / RATE
		s[i] = (sin(TAU * 50.0 * t) * 0.5 + sin(TAU * 100.0 * t) * 0.25 + sin(TAU * 150.0 * t) * 0.1) * 0.5
	return _to_wav(s, true)

## ventola gigante: rumore filtrato con modulazione al passaggio delle pale (4 Hz, 8 cicli in 2 s: giro perfetto) piu' un rombo a 55 Hz
func _fan_loop() -> AudioStreamWAV:
	var n := RATE * 2
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4949
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.06
		var m := 0.65 + 0.35 * sin(TAU * 4.0 * t)
		s[i] = (lp * 1.8 * m + sin(TAU * 55.0 * t) * 0.18 + sin(TAU * 110.0 * t) * 0.08) * 0.55
	var f := RATE / 50
	for i in f:       # sfumo di 20 ms ai bordi: niente click secco al giro
		var w := float(i) / float(f)
		s[i] *= w
		s[n - 1 - i] *= w
	return _to_wav(s, true)

## elicottero: colpi di pala a 11 Hz (22 cicli in 2 s) su rumore grave, perfettamente ciclico
func _heli_loop() -> AudioStreamWAV:
	var n := RATE * 2
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3131
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.03
		var ph := fmod(t * 11.0, 1.0)
		var thump := exp(-ph * 9.0)
		s[i] = (lp * 1.6 * (0.25 + 0.75 * thump) + sin(TAU * 38.0 * t) * 0.25 * thump + sin(TAU * 76.0 * t) * 0.1) * 0.6
	var f := RATE / 50
	for i in f:
		var w := float(i) / float(f)
		s[i] *= w
		s[n - 1 - i] *= w
	return _to_wav(s, true)

func _explosion() -> AudioStreamWAV:
	var n := int(2.2 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		lp += (rng.randf_range(-1, 1) - lp) * (0.25 if t < 0.3 else 0.08)
		s[i] = (lp * 1.4 + sin(TAU * 48.0 * t * exp(-t * 1.5)) * 1.0) * exp(-t * 2.2)
	return _to_wav(s)

func _squeal(dur: float, f0: float, f1: float) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / n
		var f := lerpf(f0, f1, sin(t * PI)) * (1.0 + 0.05 * sin(t * 60.0))
		ph += TAU * f / RATE
		s[i] = (sin(ph) * 0.5 + sin(ph * 2.01) * 0.2) * sin(t * PI) * 0.7
	return _to_wav(s)

func _scratch(dur: float) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var env := 0.0
	for i in n:
		var t := float(i) / RATE
		if rng.randf() < 0.0009:
			env = 1.0
		env *= 0.9992
		s[i] = rng.randf_range(-1, 1) * env * 0.35 * (0.5 + 0.5 * sin(t * 40.0))
	return _to_wav(s)

func _skitter(dur: float) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var tick := 0.0
	for i in n:
		var t := float(i) / RATE
		if rng.randf() < 0.004:
			tick = 1.0
		tick *= 0.985
		s[i] = rng.randf_range(-1, 1) * tick * 0.4 * minf(1.0, t * 4.0) * minf(1.0, (dur - t) * 4.0)
	return _to_wav(s)

func _growl(dur: float, f: float) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 13
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		lp += (rng.randf_range(-1, 1) - lp) * 0.15
		var am := 0.6 + 0.4 * sin(TAU * 22.0 * t)
		s[i] = (sin(TAU * f * t + sin(TAU * 7.0 * t) * 2.0) * 0.5 + lp * 0.5) * am * sin(PI * t / dur) * 0.8
	return _to_wav(s)

func _static(dur: float, loop := false) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	for i in n:
		var t := float(i) / RATE
		var gate := 1.0 if sin(t * 13.0) + sin(t * 5.3) > -0.8 else 0.2
		s[i] = rng.randf_range(-1, 1) * 0.28 * gate
	return _to_wav(s, loop)

func _drone(dur: float) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / RATE
		s[i] = (sin(TAU * 38.0 * t) * 0.5 + sin(TAU * 57.0 * t) * 0.3 + sin(TAU * 41.5 * t) * 0.3) * 0.5
	return _to_wav(s, false)

func _clang() -> AudioStreamWAV:
	var n := int(0.9 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / RATE
		s[i] = (sin(TAU * 310.0 * t) + sin(TAU * 523.0 * t) * 0.7 + sin(TAU * 811.0 * t) * 0.5) * exp(-t * 6.0) * 0.4
	return _to_wav(s)

## ferma tutto cio' che sta suonando nel pool (usato alla chiusura della registrazione)
func stop_all() -> void:
	for p in players:
		p.stop()


# ---------------------------------------------------------------- pista I: suoni di Moschito (drone) e Rex (robot quadrupede), tutti sintetizzati
func _pista_i_streams() -> void:
	streams["rotor_loop"] = _pi_rotor_loop()
	streams["bip_hi"] = _pi_tones([1900.0, 2500.0], 0.07, 0.04)
	streams["rex_beep"] = _pi_tones([1250.0, 1650.0], 0.09, 0.05)
	streams["rex_beep2"] = _pi_tones([900.0, 900.0, 1400.0], 0.07, 0.06)
	streams["rex_servo"] = _pi_servo(0.2, 360.0, 520.0)
	streams["rex_servo_lo"] = _pi_servo(0.28, 220.0, 150.0)
	streams["rex_piston"] = _pi_piston(0.3)
	streams["rex_hum_loop"] = _pi_hum_loop()
	streams["rex_scan"] = _pi_sweep(0.9, 500.0, 2600.0)
	streams["rex_spark"] = _pi_spark(0.5)
	streams["rex_alarm"] = _pi_tones([880.0, 660.0, 880.0, 660.0], 0.14, 0.02)
	streams["rex_off"] = _pi_sweep(1.1, 520.0, 50.0)
	streams["rex_on"] = _pi_sweep(0.9, 60.0, 700.0)
	streams["rex_land"] = _pi_thud(0.35)
	# segnali elettronici espressivi (niente parlato): conferma, comando, bersaglio, avviso, guasto
	streams["rex_ack"] = _pi_tones([1000.0, 1500.0], 0.06, 0.03)
	streams["rex_cmd"] = _pi_tones([700.0, 700.0, 1050.0, 1400.0], 0.06, 0.035)
	streams["rex_target"] = _pi_trill(1500.0, 2100.0, 8, 0.035)
	streams["rex_warn"] = _pi_tones([1500.0, 1100.0, 1500.0, 1100.0, 1500.0], 0.07, 0.05)
	streams["rex_fault"] = _pi_tones([600.0, 450.0, 300.0, 180.0], 0.12, 0.04)
	streams["rex_ready"] = _pi_tones([800.0, 1000.0, 1200.0, 1600.0], 0.05, 0.02)
	streams["drone_ping"] = _pi_tones([2200.0, 2200.0], 0.035, 0.05)
	streams["drone_report"] = _pi_tones([2600.0, 2100.0, 1700.0], 0.06, 0.04)
	streams["drone_alert"] = _pi_trill(2400.0, 1800.0, 10, 0.03)
	streams["drone_hostile"] = _pi_tones([1250.0, 2350.0, 1250.0, 2350.0], 0.11, 0.035)      # Allarme anticipato, sirena a due toni (riconoscibile)
	streams["drone_hostile_many"] = _pi_tones([1250.0, 2350.0, 1250.0, 2350.0, 1250.0, 2350.0, 1250.0, 2350.0], 0.085, 0.025)

func _pi_fade(s: PackedFloat32Array, ms := 20) -> void:
	var f := RATE * ms / 1000
	for i in mini(f, s.size() / 2):
		var w := float(i) / float(f)
		s[i] *= w
		s[s.size() - 1 - i] *= w

func _pi_rotor_loop() -> AudioStreamWAV:
	var n := RATE * 2
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7071
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.22
		var m := 0.7 + 0.3 * sin(TAU * 36.0 * t)
		s[i] = (sin(TAU * 190.0 * t) * 0.22 + sin(TAU * 380.0 * t) * 0.16 + sin(TAU * 570.0 * t) * 0.1 + sin(TAU * 1140.0 * t) * 0.05 + lp * 0.18) * m * 0.7
	_pi_fade(s)
	return _to_wav(s, true)

func _pi_tones(freqs: Array, dur: float, gap: float) -> AudioStreamWAV:
	var s := PackedFloat32Array()
	for f in freqs:
		var n := int(dur * RATE)
		for i in n:
			var t := float(i) / RATE
			var env := minf(1.0, t * 400.0) * minf(1.0, (dur - t) * 400.0)
			s.append(signf(sin(TAU * float(f) * t)) * 0.18 * env + sin(TAU * float(f) * t) * 0.2 * env)
		for i in int(gap * RATE):
			s.append(0.0)
	return _to_wav(s)

func _pi_servo(dur: float, f0: float, f1: float) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		var u := t / dur
		ph += TAU * lerpf(f0, f1, u) / RATE
		var env := sin(PI * u) * 0.9 + 0.1 * (1.0 - u)
		var saw := fmod(ph / TAU, 1.0) * 2.0 - 1.0
		s[i] = (saw * 0.16 + sin(ph * 2.0) * 0.1 + rng.randf_range(-1.0, 1.0) * 0.05) * env
	for i in 80:
		s[i] += (1.0 - float(i) / 80.0) * 0.25 * sin(float(i) * 0.9)
	_pi_fade(s, 8)
	return _to_wav(s)

func _pi_piston(dur: float) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 6161
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.7
		var hiss := (rng.randf_range(-1.0, 1.0) - lp * 0.6) * exp(-t * 11.0) * 0.28
		var thump := sin(TAU * 85.0 * t) * exp(-t * 28.0) * 0.55 * (1.0 if t > 0.05 else 0.0)
		s[i] = hiss + thump
	_pi_fade(s, 4)
	return _to_wav(s)

func _pi_hum_loop() -> AudioStreamWAV:
	var n := RATE * 2
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / RATE
		s[i] = (sin(TAU * 96.0 * t) * 0.3 + sin(TAU * 192.0 * t) * 0.14 + sin(TAU * 288.0 * t) * 0.06) * (0.8 + 0.2 * sin(TAU * 3.0 * t)) * 0.6
	return _to_wav(s, true)

func _pi_sweep(dur: float, f0: float, f1: float) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		var u := t / dur
		ph += TAU * lerpf(f0, f1, u) / RATE
		s[i] = sin(ph) * 0.3 * sin(PI * u) + sin(ph * 1.5) * 0.08 * sin(PI * u)
	_pi_fade(s, 6)
	return _to_wav(s)

func _pi_spark(dur: float) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8282
	for i in n:
		var t := float(i) / RATE
		var burst := 1.0 if rng.randf() < 0.012 * exp(-t * 3.0) * 6.0 else 0.0
		s[i] = (rng.randf_range(-1.0, 1.0) * burst * 0.9 + rng.randf_range(-1.0, 1.0) * 0.04) * exp(-t * 4.0)
	return _to_wav(s)

func _pi_thud(dur: float) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9393
	for i in n:
		var t := float(i) / RATE
		s[i] = (sin(TAU * 70.0 * t) * exp(-t * 14.0) * 0.7 + rng.randf_range(-1.0, 1.0) * exp(-t * 40.0) * 0.3 + sin(TAU * 520.0 * t) * exp(-t * 30.0) * 0.12)
	return _to_wav(s)

func _pi_trill(f0: float, f1: float, count: int, dur: float) -> AudioStreamWAV:
	var l: Array = []
	for i in count:
		l.append(f0 if i % 2 == 0 else f1)
	return _pi_tones(l, dur, 0.008)
