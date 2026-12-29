class_name GameTTT
extends ArcadeGame
## TIC-TAC-TOE (NOUGHTS AND CROSSES), gioco di pubblico dominio: il giocatore (X) contro la macchina (O). Tre livelli: EASY (mosse a caso), NORMAL (vince e blocca, altrimenti a caso),
## HARD (minimax, imbattibile). Frecce/WASD spostano il cursore, AZIONE mette il segno; si puo anche toccare una cella. Punteggio = serie di vittorie (3 punti per vittoria, 1 per pareggio),
## la partita finisce alla prima sconfitta. Segni disegnati a gesso su fondo da tubo catodico, bip sintetici propri (bus SFX).

var board: Array = [0, 0, 0, 0, 0, 0, 0, 0, 0]     # 0 vuoto, 1 giocatore X, 2 macchina O
var cursor := 4
var level := 1            # 0 easy, 1 normal, 2 hard
var wins := 0
var draws := 0
var losses := 0
var streak := 0
var turn := 1
var think := 0.0
var msg := ""
var msg_t := 0.0
var round_over := false
var prev := {"left": false, "right": false, "up": false, "down": false}
var picking := true       # schermata di scelta livello
const LINES := [[0, 1, 2], [3, 4, 5], [6, 7, 8], [0, 3, 6], [1, 4, 7], [2, 5, 8], [0, 4, 8], [2, 4, 6]]
const LNAMES := ["EASY", "NORMAL", "HARD"]
var win_line: Array = []

func _init() -> void:
	title = "TIC-TAC-TOE"
	col_fg = Color(0.8, 0.95, 1.0)
	col_bg = Color(0.0, 0.03, 0.05)

static func winner(b: Array) -> int:
	for l in LINES:
		if int(b[l[0]]) != 0 and b[l[0]] == b[l[1]] and b[l[1]] == b[l[2]]:
			return int(b[l[0]])
	return 0

static func full(b: Array) -> bool:
	return not b.has(0)

static func minimax(b: Array, who: int) -> int:
	var w := winner(b)
	if w == 2:
		return 1
	if w == 1:
		return -1
	if full(b):
		return 0
	var best := -2 if who == 2 else 2
	for i in 9:
		if int(b[i]) == 0:
			b[i] = who
			var v := minimax(b, 3 - who)
			b[i] = 0
			if who == 2:
				best = maxi(best, v)
			else:
				best = mini(best, v)
	return best

static func best_move(b: Array) -> int:
	var best := -2
	var mv := -1
	for i in 9:
		if int(b[i]) == 0:
			b[i] = 2
			var v := minimax(b, 1)
			b[i] = 0
			if v > best:
				best = v
				mv = i
	return mv

static func ai_move(b: Array, lvl: int) -> int:
	var empty: Array = []
	for i in 9:
		if int(b[i]) == 0:
			empty.append(i)
	if empty.is_empty():
		return -1
	if lvl >= 2:
		return best_move(b)
	if lvl == 1:
		for who in [2, 1]:       # vince, altrimenti blocca
			for i in empty:
				b[i] = who
				var w := winner(b)
				b[i] = 0
				if w == who:
					return int(i)
	return int(empty[randi() % empty.size()])

func _new_round() -> void:
	board = [0, 0, 0, 0, 0, 0, 0, 0, 0]
	win_line = []
	turn = 1
	round_over = false
	think = 0.0

func _place(i: int, who: int) -> void:
	board[i] = who
	Sfx.play("click", -12.0, 1.6 if who == 1 else 1.1)
	var w := winner(board)
	if w != 0:
		for l in LINES:
			if int(board[l[0]]) == w and board[l[0]] == board[l[1]] and board[l[1]] == board[l[2]]:
				win_line = l
		round_over = true
		if w == 1:
			wins += 1
			streak += 1
			score += 3
			msg = "YOU WIN"
			Sfx.play("pickup", -10.0, 1.3)
		else:
			losses += 1
			msg = "MACHINE WINS"
			Sfx.play("thud", -10.0, 1.2)
		msg_t = 1.6
	elif full(board):
		draws += 1
		score += 1
		msg = "DRAW"
		round_over = true
		msg_t = 1.4
	else:
		turn = 3 - who

func cell_at(p: Vector2) -> int:
	# p in coordinate logiche 640x480; griglia centrata 300x300
	var gx := (W - 300.0) / 2.0
	var gy := 100.0
	if p.x < gx or p.y < gy or p.x > gx + 300.0 or p.y > gy + 300.0:
		return -1
	return int((p.x - gx) / 100.0) + 3 * int((p.y - gy) / 100.0)

func tap(p: Vector2) -> void:
	if picking:
		return
	var c := cell_at(p)
	if c >= 0:
		cursor = c
		act_pressed = true

func step(d: float) -> void:
	if picking:
		if inp["up"] and not prev["up"]:
			level = (level + 2) % 3
		if inp["down"] and not prev["down"]:
			level = (level + 1) % 3
		if act_pressed:
			picking = false
			_new_round()
		_remember()
		return
	msg_t -= d
	if round_over:
		if msg_t <= 0.0:
			if losses > 0:
				end_game()
			else:
				_new_round()
		_remember()
		return
	if turn == 1:
		if inp["left"] and not prev["left"]:
			cursor = cursor - 1 if cursor % 3 > 0 else cursor
		if inp["right"] and not prev["right"]:
			cursor = cursor + 1 if cursor % 3 < 2 else cursor
		if inp["up"] and not prev["up"]:
			cursor = cursor - 3 if cursor >= 3 else cursor
		if inp["down"] and not prev["down"]:
			cursor = cursor + 3 if cursor < 6 else cursor
		if act_pressed and int(board[cursor]) == 0:
			_place(cursor, 1)
	else:
		think += d
		if think > 0.6:
			think = 0.0
			var mv := ai_move(board, level)
			if mv >= 0:
				_place(mv, 2)
	_remember()

func _remember() -> void:
	for k in prev:
		prev[k] = inp[k]

func paint() -> void:
	hud()
	if picking:
		txt(Vector2(190, 120), "CHOOSE LEVEL", 30)
		for i in 3:
			var sel := i == level
			txt(Vector2(250, 190 + i * 50), ("> " if sel else "  ") + LNAMES[i], 28, col_fg if sel else Color(col_fg.r, col_fg.g, col_fg.b, 0.45))
		txt(Vector2(150, 400), "UP/DOWN CHOOSE   ACTION START", 16, Color(col_fg.r, col_fg.g, col_fg.b, 0.7))
		txt(Vector2(150, 430), "INSERT COIN HAS BEEN ACCEPTED", 14, Color(1, 0.8, 0.3, 0.7))
		return
	txt(Vector2(16, 54), "W %d  D %d  L %d   %s" % [wins, draws, losses, LNAMES[level]], 16)
	var gx := (W - 300.0) / 2.0
	var gy := 100.0
	# griglia a gesso
	for k in [1, 2]:
		draw_line(Vector2(gx + k * 100.0, gy + 8), Vector2(gx + k * 100.0 + 2.0, gy + 292), col_fg, 3.0)
		draw_line(Vector2(gx + 8, gy + k * 100.0), Vector2(gx + 292, gy + k * 100.0 + 2.0), col_fg, 3.0)
	for i in 9:
		var c := Vector2(gx + float(i % 3) * 100.0 + 50.0, gy + float(i / 3) * 100.0 + 50.0)
		if int(board[i]) == 1:
			draw_line(c + Vector2(-26, -26), c + Vector2(26, 28), col_fg, 5.0)
			draw_line(c + Vector2(26, -26), c + Vector2(-28, 26), col_fg, 5.0)
		elif int(board[i]) == 2:
			draw_arc(c, 28.0, 0.0, TAU, 28, Color(1.0, 0.7, 0.4), 5.0)
	if turn == 1 and not round_over:
		var cc := Vector2(gx + float(cursor % 3) * 100.0, gy + float(cursor / 3) * 100.0)
		draw_rect(Rect2(cc + Vector2(6, 6), Vector2(88, 88)), Color(col_fg.r, col_fg.g, col_fg.b, 0.5 + 0.3 * sin(t * 6.0)), false, 2.0)
	if win_line.size() == 3:
		var a := Vector2(gx + float(int(win_line[0]) % 3) * 100.0 + 50.0, gy + float(int(win_line[0]) / 3) * 100.0 + 50.0)
		var b := Vector2(gx + float(int(win_line[2]) % 3) * 100.0 + 50.0, gy + float(int(win_line[2]) / 3) * 100.0 + 50.0)
		draw_line(a, b, Color(1, 0.9, 0.3), 6.0)
	if msg_t > 0.0 and round_over:
		txt(Vector2(230, 80), msg, 30, Color(1, 0.9, 0.3))
	txt(Vector2(120, 466), "ARROWS MOVE   ACTION PLACE X   TOUCH A CELL", 14, Color(col_fg.r, col_fg.g, col_fg.b, 0.6))
