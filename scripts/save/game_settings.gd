class_name GameSettings
extends RefCounted
## Impostazioni di gioco aggiuntive (oltre ai volumi di AudioSettings): sensibilita' della camera, vibrazione. File separato user://game_settings.cfg.
## Nessun autoload: valori statici caricati alla prima lettura.

const PATH := "user://game_settings.cfg"
static var _loaded := false
static var sensitivity := 1.0      # 0.4 .. 2.0 (moltiplicatore della rotazione col tocco)
static var vibration := true
static var touch_scale := 1.0      # 0.8 .. 1.4 (raggio dei pulsanti di gioco)
static var second_drone_on := false      # Secondo drone volante (Calabrone); spento di default (leggero per il telefono)
static var tap_fire_on := false      # Tocco/clic spara dove si tocca (opzione; predefinito SPENTO: si spara col pulsante FIRE e si mira trascinandolo)
static var aim_assist_on := true     # aiuto alla mira leggero (scripts/player/aim_assist.gd), predefinito acceso
static var reduced_blood_on := false      # blood: false = realistic (default), true = reduced (scripts/render/blood_fx.gd)

static func _ensure() -> void:
	if _loaded:
		return
	_loaded = true
	var cf := ConfigFile.new()
	if cf.load(PATH) == OK:
		sensitivity = clampf(float(cf.get_value("game", "sensitivity", 1.0)), 0.4, 2.0)
		vibration = bool(cf.get_value("game", "vibration", true))
		touch_scale = clampf(float(cf.get_value("game", "touch_scale", 1.0)), 0.8, 1.3)
		# chiave nuova "tap_shoot": la vecchia "tap_fire" (salvata accesa da sola) viene ignorata, cosi' vale il nuovo predefinito
		tap_fire_on = bool(cf.get_value("game", "tap_shoot", false))
		aim_assist_on = bool(cf.get_value("game", "aim_assist", true))
		second_drone_on = bool(cf.get_value("game", "second_drone", false))
		reduced_blood_on = bool(cf.get_value("game", "reduced_blood", false))

static func sens() -> float:
	_ensure()
	return sensitivity

static func vibrate_on() -> bool:
	_ensure()
	return vibration

static func save() -> void:
	var cf := ConfigFile.new()
	cf.set_value("game", "sensitivity", sensitivity)
	cf.set_value("game", "vibration", vibration)
	cf.set_value("game", "touch_scale", touch_scale)
	cf.set_value("game", "tap_shoot", tap_fire_on)
	cf.set_value("game", "aim_assist", aim_assist_on)
	cf.set_value("game", "second_drone", second_drone_on)
	cf.set_value("game", "reduced_blood", reduced_blood_on)
	cf.save(PATH)

static func set_sensitivity(v: float) -> void:
	_ensure()
	sensitivity = clampf(v, 0.4, 2.0)
	save()

static func set_vibration(on: bool) -> void:
	_ensure()
	vibration = on
	save()

static func buzz(ms: int) -> void:
	if vibrate_on():
		Input.vibrate_handheld(ms)

static func touch() -> float:
	_ensure()
	return touch_scale

static func set_touch(v: float) -> void:
	_ensure()
	touch_scale = clampf(v, 0.8, 1.3)
	save()

static func aim_assist() -> bool:
	_ensure()
	return aim_assist_on

static func set_aim_assist(on: bool) -> void:
	_ensure()
	aim_assist_on = on
	save()

## Tocco-per-sparare (con arma carica, un tocco sposta il mirino e spara; pressione continua = ripetizione)
static func tap_fire() -> bool:
	_ensure()
	return tap_fire_on

static func set_tap_fire(on: bool) -> void:
	_ensure()
	tap_fire_on = on
	save()

## Interruttore SECONDO DRONE VOLANTE (spento/acceso, salvato; default spento)
static func second_drone() -> bool:
	_ensure()
	return second_drone_on

static func set_second_drone(on: bool) -> void:
	_ensure()
	second_drone_on = on
	save()

## blood setting: "realistic" (default) or "reduced"; "--reducedblood" forces reduced for a test run (desktop only, not saved)
static func reduced_blood() -> bool:
	_ensure()
	return reduced_blood_on or LaunchArgs.get_user().has("--reducedblood")

static func set_reduced_blood(on: bool) -> void:
	_ensure()
	reduced_blood_on = on
	save()
