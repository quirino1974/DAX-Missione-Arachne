class_name GameDuel
extends ArcadeGame
## SPACE DUEL (ispirato ai duelli spaziali dei primi calcolatori, anni 60): due astronavi attorno a una stella che le attrae; si ruota, si accelera e si spara.
## Sinistra/destra ruotano, SU spinge, AZIONE spara. Contro l'IA; 3 vite.

var ship := {"p": Vector2(120, 240), "v": Vector2(0, -40), "a": 0.0, "cd": 0.0}
var foe := {"p": Vector2(520, 240), "v": Vector2(0, 40), "a": PI, "cd": 1.0}
var shots: Array = []     # [pos, vel, vita, proprietario]
var lives := 3
var respawn := 0.0
var foe_respawn := 0.0
const STAR := Vector2(320, 240)
const GRAV := 26000.0

func _init() -> void:
	title = "SPACE DUEL"
	col_fg = Color(0.7, 0.9, 1.0)
	col_bg = Color(0.0, 0.0, 0.04)

func _grav(s: Dictionary, d: float) -> void:
	var dv: Vector2 = STAR - (s["p"] as Vector2)
	var r := maxf(dv.length(), 30.0)
	s["v"] = (s["v"] as Vector2) + dv.normalized() * GRAV / (r * r) * d * 60.0
	s["p"] = (s["p"] as Vector2) + (s["v"] as Vector2) * d
	var p: Vector2 = s["p"]
	p.x = fposmod(p.x, W)
	p.y = fposmod(p.y, H)
	s["p"] = p

func _fire(s: Dictionary, owner: int) -> void:
	var dir := Vector2.from_angle(float(s["a"]))
	shots.append([(s["p"] as Vector2) + dir * 14.0, (s["v"] as Vector2) + dir * 260.0, 1.6, owner])
	s["cd"] = 0.45
	Sfx.play("pistol", -16.0, 1.9)

func step(d: float) -> void:
	if respawn > 0.0:
		respawn -= d
		if respawn <= 0.0:
			ship = {"p": Vector2(120, 240), "v": Vector2(0, -40), "a": 0.0, "cd": 0.0}
	else:
		if inp["left"]:
			ship["a"] = float(ship["a"]) - 3.2 * d
		if inp["right"]:
			ship["a"] = float(ship["a"]) + 3.2 * d
		if inp["up"]:
			ship["v"] = (ship["v"] as Vector2) + Vector2.from_angle(float(ship["a"])) * 120.0 * d
		ship["cd"] = float(ship["cd"]) - d
		if inp["act"] and float(ship["cd"]) <= 0.0:
			_fire(ship, 1)
		_grav(ship, d)
		if (ship["p"] as Vector2).distance_to(STAR) < 12.0:
			_hit_player()
	# IA
	if foe_respawn > 0.0:
		foe_respawn -= d
		if foe_respawn <= 0.0:
			foe = {"p": Vector2(520, 240), "v": Vector2(0, 40), "a": PI, "cd": 1.0}
	else:
		var to_p: Vector2 = (ship["p"] as Vector2) - (foe["p"] as Vector2)
		var want := to_p.angle()
		var diff := wrapf(want - float(foe["a"]), -PI, PI)
		foe["a"] = float(foe["a"]) + clampf(diff, -2.4 * d, 2.4 * d)
		foe["cd"] = float(foe["cd"]) - d
		if absf(diff) < 0.25 and float(foe["cd"]) <= 0.0 and respawn <= 0.0 and to_p.length() < 380.0 and randf() < 0.5:
			_fire(foe, 2)
		if randf() < 0.01:
			foe["v"] = (foe["v"] as Vector2) + Vector2.from_angle(float(foe["a"])) * 45.0
		_grav(foe, d)
		if (foe["p"] as Vector2).distance_to(STAR) < 12.0:
			foe_respawn = 2.0
	# colpi
	for sh in shots:
		sh[0] = (sh[0] as Vector2) + (sh[1] as Vector2) * d
		sh[2] = float(sh[2]) - d
		sh[0] = Vector2(fposmod((sh[0] as Vector2).x, W), fposmod((sh[0] as Vector2).y, H))
		if int(sh[3]) == 1 and foe_respawn <= 0.0 and (sh[0] as Vector2).distance_to(foe["p"] as Vector2) < 12.0:
			score += 100
			foe_respawn = 2.0
			sh[2] = 0.0
		elif int(sh[3]) == 2 and respawn <= 0.0 and (sh[0] as Vector2).distance_to(ship["p"] as Vector2) < 10.0:
			_hit_player()
			sh[2] = 0.0
	shots = shots.filter(func(s): return float(s[2]) > 0.0)

func _hit_player() -> void:
	lives -= 1
	respawn = 2.0
	Sfx.play("explosion", -14.0, 1.6)
	if lives <= 0:
		end_game()

func _tri(s: Dictionary, col: Color) -> void:
	var p: Vector2 = s["p"]
	var a: float = s["a"]
	var pts := PackedVector2Array([p + Vector2.from_angle(a) * 14.0, p + Vector2.from_angle(a + 2.5) * 10.0, p + Vector2.from_angle(a - 2.5) * 10.0, p + Vector2.from_angle(a) * 14.0])
	draw_polyline(pts, col, 2.0)

func paint() -> void:
	hud()
	txt(Vector2(16, 54), "LIVES %d" % lives, 18)
	draw_circle(STAR, 7.0, Color(1, 0.9, 0.5))
	for k in 8:
		var a := float(k) * TAU / 8.0 + t * 2.0
		draw_line(STAR + Vector2.from_angle(a) * 9.0, STAR + Vector2.from_angle(a) * 15.0, Color(1, 0.9, 0.5, 0.6), 1.0)
	if respawn <= 0.0:
		_tri(ship, col_fg)
		if inp["up"]:
			draw_circle((ship["p"] as Vector2) - Vector2.from_angle(float(ship["a"])) * 12.0, 3.0, Color(1, 0.6, 0.2))
	if foe_respawn <= 0.0:
		_tri(foe, Color(1.0, 0.55, 0.5))
	for sh in shots:
		draw_circle(sh[0] as Vector2, 2.0, Color(1, 1, 1))
	txt(Vector2(120, 466), "LEFT/RIGHT TURN   UP THRUST   ACTION FIRE", 14, Color(col_fg.r, col_fg.g, col_fg.b, 0.6))
