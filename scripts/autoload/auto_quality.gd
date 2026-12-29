extends Node
## Risoluzione adattiva: se gli fps restano sotto 27 abbassa la scala 3D, se restano sopra 55 la rialza (0.5 - 1.0). Frame pacing semplice.
var acc := 0.0
var n := 0
var scale := 0.75
var fixed := false
var low := 0
var setting := 3           # 0 Bassa, 1 Media, 2 Alta, 3 Automatica (default: parte da Media e si adatta)
const BASE := [0.6, 0.75, 1.0, 0.75]
const NAMES := ["LOW", "MED", "HIGH", "AUTO"]

## ombre della torcia: costano parecchio, si spengono a Bassa e quando l'automatica scende sotto 0.6
var env_ref: Environment
var env_t := 0.0
## Ombre delle lampade vicine e ombre di contatto (si spengono da soli sotto il loro livello)
var director: Node = preload("res://scripts/render/light_director.gd").new()

## il bagliore (glow) e' l'effetto a schermo intero piu' costoso sul telefono: solo in Alta (o in Automatica con margine)
func _apply_glow() -> void:
	env_t += 1.0
	if env_ref == null or env_t > 8.0:
		env_t = 0.0
		for n in get_tree().root.find_children("*", "WorldEnvironment", true, false):
			env_ref = (n as WorldEnvironment).environment
	if env_ref != null:
		env_ref.glow_enabled = rich() and not GameState.flags.has("noglow")
		RenderFx.apply_pc(get_viewport(), env_ref)

func _apply_shadows() -> void:
	_apply_glow()
	if not GameState.flags.has("nofx"):
		RenderFx.apply(get_viewport(), 2 if setting == 2 else (1 if (setting == 1 or (setting == 3 and scale >= 0.7)) else 0))   # Auto: mai MSAA (evita oscillazioni), solo FXAA
	for pl in get_tree().get_nodes_in_group("player"):
		if pl.get("torch") != null and not GameState.flags.has("notorchshadow"):
			pl.torch.shadow_enabled = rich()

## effetti costosi (ombre della torcia, grana a schermo intero): solo in Alta, o in Automatica quando c'e' margine (scala quasi piena)
## build leggera (APK MEDIA): senza i modelli ALTA nel pacchetto non si carica mai la serie ALTA
var media_only := not ResourceLoader.exists("res://assets/models/pista_h/hero_h.glb")

func rich() -> bool:
	if media_only:
		return false
	return setting == 2 or (setting == 3 and scale >= 0.95)

func label() -> String:
	return NAMES[setting].substr(0, 4)

func cycle() -> void:
	set_setting((setting + 1) % 4)

func set_setting(v: int) -> void:
	setting = v
	scale = BASE[v]
	get_viewport().scaling_3d_scale = scale
	var cf := ConfigFile.new()
	var qp: String = AudioSettings.path      # lo stesso file dei volumi (reale o di prova), caricato prima di scrivere: non cancella la sezione audio_buses
	cf.load(qp)
	cf.set_value("grafica", "qualita", v)
	cf.save(qp)
	print("DAXQUALITY impostazione ", NAMES[v], " scala ", scale)

func _ready() -> void:
	GameState.load_tracer()
	for a in LaunchArgs.get_user():
		if a.begins_with("--scale="):
			fixed = true
	var cf := ConfigFile.new()
	if cf.load(AudioSettings.path) == OK:
		setting = clampi(int(cf.get_value("grafica", "qualita", 3)), 0, 3)
	for a in LaunchArgs.get_user():
		if a.begins_with("--gfx="):      # prova: livello fisso 0/1/2 per questa esecuzione, senza salvarlo
			setting = clampi(int(a.substr(6)), 0, 2)
	scale = BASE[setting]
	if not fixed:
		get_viewport().scaling_3d_scale = scale
	if DisplayServer.get_name() != "headless":
		add_child(director)
		add_child(preload("res://scripts/render/contact_ao.gd").new())
		for a in LaunchArgs.get_user():
			if a.begins_with("--bench="):
				var bench: Node = preload("res://scripts/render/bench.gd").new()
				bench.dir = a.substr(8)
				bench.director = director
				add_child(bench)

var sh_t := 0.0

func _process(delta: float) -> void:
	sh_t += delta
	if sh_t > 0.5 and DisplayServer.get_name() != "headless":
		sh_t = 0.0
		_apply_shadows()
	if fixed or setting != 3 or DisplayServer.get_name() == "headless":
		return
	acc += delta
	n += 1
	if acc < 2.0:
		return
	var fps := n / acc
	acc = 0.0
	n = 0
	if fps < 27.0 and scale > 0.5:
		low += 1
		if low < 3:      # tre finestre da 2 s consecutive prima di abbassare
			return
		low = 0
		scale = maxf(0.5, scale - 0.08)
	elif fps > 55.0 and scale < 1.0:
		scale = minf(1.0, scale + 0.05)
	else:
		if fps >= 27.0:
			low = 0
		return
	get_viewport().scaling_3d_scale = scale
	print("DAXQUALITY scala ", scale, " fps ", fps)
