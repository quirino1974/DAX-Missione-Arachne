extends Node
const KeysC := preload("res://scripts/ui/robot_voice_keys.gd")
## Voices of Moschito, Rex and the Lenin Drone lines that used to be subtitle-only (voice 178).
## Listens to GameState.message: when the text equals tr(KEY) for a key in robot_voice_keys.gd, plays
## res://assets/audio/voices/rv_<key lowercase>.ogg on bus Voice. The HUD message stays on screen as the subtitle.
## Clips are generated offline by tools/gen_robot_voices.py (Piper joe/john/kristin + ru_RU dmitri, licences in CREDITS.txt).

const DIR := "res://assets/audio/voices/"
const MAX_QUEUE := 3
var player: AudioStreamPlayer
var by_text := {}          # translated text -> key
var queue: Array = []
var patterns: Array = []   # [RegEx, key] for messages with numbers (GameState.say formats %d before emitting); clips composed from KeysC.PARTS

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for k in KeysC.KEYS:
		by_text[tr(k)] = String(k)
	for k in KeysC.PARTS:      # "%d" -> (\d+): the numbers are read from the text and spoken with rv_n_NN clips (0..99)
		var re := RegEx.new()
		re.compile("^" + RegEx.create_from_string("[.+*?^$()\\[\\]{}|\\\\]").sub(tr(k), "\\$0", true).replace("%d", "(\\d+)") + "$")
		patterns.append([re, String(k)])
	player = AudioStreamPlayer.new()
	player.bus = "Voice"
	player.volume_db = -1.0      # same level as LeninVoice (clips are normalised to about -20 dBFS RMS like lenin_*.wav)
	add_child(player)
	player.finished.connect(_next)
	GameState.message.connect(_on_message)

func _on_message(text: String) -> void:
	var paths: Array = []
	if by_text.has(text):
		paths.append(DIR + "rv_" + String(by_text[text]).to_lower() + ".ogg")
	else:
		for pr in patterns:
			var m: RegExMatch = (pr[0] as RegEx).search(text)
			if m == null:
				continue
			for part in KeysC.PARTS[pr[1]]:
				if part is int:
					paths.append(DIR + "rv_n_%02d.ogg" % clampi(int(m.get_string(int(part) + 1)), 0, 99))
				else:
					paths.append(DIR + "rv_" + String(part) + ".ogg")
			break
	for path in paths:
		if not ResourceLoader.exists(path):
			return
	if paths.is_empty():
		return
	if paths.size() == 1 and (queue.has(paths[0]) or (player.playing and player.stream != null and player.stream.resource_path == paths[0])):
		return      # the same line is already playing or waiting (talking to the robot again and again)
	if queue.size() + paths.size() > MAX_QUEUE + 5:      # a numbered message is up to 5 clips: drop the oldest waiting clips
		queue = queue.slice(maxi(0, queue.size() + paths.size() - (MAX_QUEUE + 5)))
	queue.append_array(paths)
	if not player.playing and not _recording() and not _hero():
		_next()

## Durante la registrazione di bordo le voci dei robot non si sovrappongono: restano in pausa e riprendono dopo
func _recording() -> bool:
	return is_inside_tree() and get_tree().get_first_node_in_group("recording") != null

func _process(_delta: float) -> void:
	var rec := _recording()
	if player.stream_paused != rec and player.stream != null:
		player.stream_paused = rec
	if not rec and not queue.is_empty() and not player.playing and not _hero():
		_next()

## Mentre parla l'eroe le voci dei robot aspettano
func _hero() -> bool:
	var h := get_tree().get_first_node_in_group("hero_lines") if is_inside_tree() else null
	return h != null and h.speaking()

func _next() -> void:
	if queue.is_empty():
		return
	var st := load(String(queue.pop_front())) as AudioStream
	if st == null:
		_next()
		return
	player.stream = st
	player.play()
	print("ROBOTVOICE ", st.resource_path.get_file(), " ", snappedf(st.get_length(), 0.1), " s")
