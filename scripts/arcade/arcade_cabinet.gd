class_name ArcadeCabinet
extends Node3D
## Cabinato da sala giochi: modello proprio arcade_cabinet.glb, schermo e insegna emissivi col titolo, luce che si riflette sul pavimento,
## punto di interazione "gioca" che costa 5 rubli (valuta del gioco, nessun denaro reale) e apre ArcadeUI.

const COST := 5
var game_name := "WORM"
var ui_path := "user://arcade.cfg"
var interact: Interactable

func _ready() -> void:
	var res := load("res://assets/models/props/arcade_cabinet.glb") as PackedScene
	if res == null:
		return
	var m := res.instantiate() as Node3D
	add_child(m)
	var col := Color(0.4, 1.0, 0.5)
	match game_name:
		"TENNIS FOR TWO": col = Color(0.45, 1.0, 0.55)
		"SPACE DUEL": col = Color(0.7, 0.9, 1.0)
		"WORM": col = Color(1.0, 0.75, 0.2)
		"MOON LANDING": col = Color(0.85, 0.95, 0.85)
		"TIC-TAC-TOE": col = Color(0.8, 0.95, 1.0)
	var scr := _find(m, "Screen")
	if scr:
		var sm := StandardMaterial3D.new()
		sm.albedo_color = Color(0.01, 0.02, 0.01)
		sm.emission_enabled = true
		sm.emission = Color.BLACK
		sm.emission_energy_multiplier = 2.2
		sm.emission_texture = _screen_tex(col)
		sm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		scr.material_override = sm
	var mq := _find(m, "Marquee")
	if mq:
		var mm := StandardMaterial3D.new()
		mm.albedo_color = Color(0.05, 0.04, 0.03)
		mm.emission_enabled = true
		mm.emission = Color.BLACK
		mm.emission_energy_multiplier = 1.8
		mm.emission_texture = _marquee_tex(col)
		mq.material_override = mm
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = 0.7
	l.omni_range = 3.2
	l.shadow_enabled = false
	l.position = Vector3(0, 1.3, 0.9)
	add_child(l)
	interact = Interactable.new()
	interact.prompt = "LBL_ARCADE_PLAY"
	interact.reach = 1.9
	interact.position = Vector3(0, 1.1, 0.8)
	interact.callback = _play
	add_child(interact)

func _find(n: Node, nm: String) -> MeshInstance3D:
	for c in n.find_children("*", "MeshInstance3D", true, false):
		if String(c.name).begins_with(nm):
			return c as MeshInstance3D
	return null

## immagine della schermata di attesa: i primi disegni sono astratti e diversi per gioco (linee e punti), il titolo e' sull'insegna
func _screen_tex(col: Color) -> ImageTexture:
	var w := 128
	var h := 96
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 1))
	match game_name:
		"TENNIS FOR TWO":
			for x in range(8, w - 8):
				img.set_pixel(x, 80, col)
			for y in range(52, 81):
				img.set_pixel(64, y, col)
			for k in 40:
				var t := float(k) / 40.0
				img.set_pixel(int(20 + t * 50.0), int(70 - 4.0 * 60.0 * t * (1.0 - t)), col)
		"SPACE DUEL":
			for a in 24:
				var an := float(a) / 24.0 * TAU
				img.set_pixel(64 + int(cos(an) * 3), 48 + int(sin(an) * 3), Color(1, 0.9, 0.5))
			for k in 3:
				img.set_pixel(24 + k, 30 + k * 2, col)
				img.set_pixel(100 - k, 66 - k * 2, Color(1, 0.55, 0.5))
		"WORM":
			for k in 30:
				img.set_pixel(20 + k, 40 + int(sin(float(k) * 0.4) * 6.0), col)
			img.set_pixel(70, 50, Color(1, 0.3, 0.25))
		"TIC-TAC-TOE":
			for k in 2:
				for q in range(14, 82):
					img.set_pixel(46 + k * 36, q, col)
					img.set_pixel(q + 20, 36 + k * 22, col)
			for k in 8:
				img.set_pixel(30 + k, 24 + k, col)
				img.set_pixel(38 - k, 24 + k, col)
		_:
			for x in w:
				img.set_pixel(x, 82 + int(sin(float(x) * 0.15) * 4.0), col)
			for k in 6:
				img.set_pixel(70 + k, 28 + k, col)
	return ImageTexture.create_from_image(img)

func _marquee_tex(col: Color) -> ImageTexture:
	# insegna: barre colorate; il titolo scritto e' nell'etichetta 3D sopra il cabinato
	var w := 64
	var h := 16
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(col * 0.45)
	for x in range(2, w - 2):
		for y in [2, 3, 12, 13]:
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)

func _play() -> void:
	if get_tree().paused:
		return
	if not GameState.spend_rubles(COST):
		GameState.say("MSG_ARCADE_NOCOINS")
		Sfx.play("thud", -14.0, 1.2)
		return
	Sfx.play("pickup", -10.0, 0.8)
	var ui := ArcadeUI.new()
	ui.path = ui_path
	get_tree().root.add_child(ui)
	ui.open(game_name)
