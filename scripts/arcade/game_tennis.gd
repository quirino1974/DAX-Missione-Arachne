class_name GameTennis
extends ArcadeGame
## TENNIS FOR TWO (1958, ispirato all'esperimento da oscilloscopio): vista laterale, rete al centro, palla con gravita'.
## Premi AZIONE quando la palla e' vicina per colpirla; su/giu' scelgono l'angolo. Contro l'IA. Si perde dopo 3 scambi persi.

var ball := Vector2(120, 300)
var vel := Vector2(160, -120)
var lives := 3
var serve_t := 1.0
var ai_hit_cd := 0.0
var last_hitter := 0       # 0 nessuno, 1 giocatore, 2 IA
var rally := 0
var msg := ""
var msg_t := 0.0
var charge := 0.0
var prev_act := false
const NET_X := 320.0
const GROUND := 420.0
const G := 520.0

func _init() -> void:
	title = "TENNIS FOR TWO"
	col_fg = Color(0.45, 1.0, 0.55)
	col_bg = Color(0.0, 0.04, 0.02)

func _serve(from_player: bool) -> void:
	ball = Vector2(110 if from_player else 530, 330)
	vel = Vector2(150 if from_player else -150, -150)
	last_hitter = 1 if from_player else 2
	rally = 0
	serve_t = 0.8

func _ready() -> void:
	_serve(true)

func step(d: float) -> void:
	msg_t -= d
	if serve_t > 0.0:
		serve_t -= d
		return
	vel.y += G * d
	ball += vel * d
	ai_hit_cd -= d
	# rimbalzo a terra
	if ball.y >= GROUND:
		ball.y = GROUND
		if absf(vel.y) < 50.0 and ball.y >= GROUND - 1.0:
			pass
		vel.y = -vel.y * 0.72
		vel.x *= 0.96
		Sfx.play("click", -16.0, 0.7)
		_bounce()
	# rete
	if absf(ball.x - NET_X) < 6.0 and ball.y > GROUND - 70.0:
		vel.x = -vel.x * 0.5
		ball.x = NET_X + (8.0 if vel.x > 0.0 else -8.0)
	# il giocatore (sinistra) colpisce: tenendo premuto AZIONE si carica la potenza, al rilascio parte il colpo
	if inp["act"]:
		charge = minf(1.0, charge + d * 1.2)
	if prev_act and not inp["act"]:
		if ball.x < NET_X - 20.0 and ball.x > 40.0 and ball.y > 200.0 and last_hitter != 1:
			var ang := deg_to_rad(40.0 + (20.0 if inp["up"] else (-15.0 if inp["down"] else 0.0)))
			vel = Vector2(cos(ang), -sin(ang)) * (230.0 + 170.0 * charge)
			last_hitter = 1
			Sfx.play("click", -9.0, 1.4 + 0.5 * charge)
			rally += 1
			score += rally
		charge = 0.0
	prev_act = inp["act"]
	# l'IA (destra) colpisce con un po' di errore
	if ball.x > NET_X + 30.0 and ball.x < 600.0 and ball.y > 230.0 and last_hitter != 2 and ai_hit_cd <= 0.0 and vel.x > 0.0:
		if randf() < 0.9 - minf(0.3, float(rally) * 0.02):
			var ang2 := deg_to_rad(randf_range(35.0, 62.0))
			vel = Vector2(-cos(ang2), -sin(ang2)) * randf_range(300.0, 350.0)
			last_hitter = 2
			Sfx.play("click", -11.0, 1.1)
			ai_hit_cd = 0.5
	if ball.x < 0.0 or ball.x > W:
		_lost(ball.x < 0.0)

var bounces_side := {0: 0, 1: 0}
func _bounce() -> void:
	# palla rimbalzata due volte sullo stesso lato: punto all'altro
	var side := 0 if ball.x < NET_X else 1
	bounces_side[side] = int(bounces_side[side]) + 1
	bounces_side[1 - side] = 0
	if int(bounces_side[side]) >= 2:
		_lost(side == 0)

func _lost(player_lost: bool) -> void:
	bounces_side = {0: 0, 1: 0}
	if player_lost:
		lives -= 1
		msg = "POINT TO THE MACHINE"
		Sfx.play("thud", -12.0, 1.0)
		if lives <= 0:
			end_game()
	else:
		score += 5
		msg = "YOUR POINT"
		Sfx.play("pickup", -12.0, 1.1)
	msg_t = 1.2
	_serve(player_lost == false)

func paint() -> void:
	hud()
	txt(Vector2(16, 54), "LIVES %d" % lives, 18)
	draw_line(Vector2(40, GROUND + 6), Vector2(600, GROUND + 6), col_fg, 2.0)
	draw_line(Vector2(NET_X, GROUND + 6), Vector2(NET_X, GROUND - 70), col_fg, 2.0)
	# palla con scia
	draw_circle(ball, 5.0, col_fg)
	draw_circle(ball - vel * 0.02, 3.0, Color(col_fg.r, col_fg.g, col_fg.b, 0.5))
	draw_circle(ball - vel * 0.04, 2.0, Color(col_fg.r, col_fg.g, col_fg.b, 0.25))
	txt(Vector2(60, GROUND + 34), "YOU", 16)
	txt(Vector2(520, GROUND + 34), "MACHINE", 16)
	txt(Vector2(120, 460), "HOLD SPACE = POWER, RELEASE = HIT   UP/DOWN = ANGLE" if preload("res://scripts/ui/desktop.gd").on() else "HOLD ACTION = POWER, RELEASE = HIT   UP/DOWN = ANGLE", 14, Color(col_fg.r, col_fg.g, col_fg.b, 0.6))
	draw_rect(Rect2(260, 432, 120, 8), Color(col_fg.r, col_fg.g, col_fg.b, 0.4), false, 1.0)
	draw_rect(Rect2(260, 432, 120.0 * charge, 8), col_fg)
	if msg_t > 0.0:
		txt(Vector2(200, 200), msg, 26)
