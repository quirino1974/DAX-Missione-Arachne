class_name GameWorm
extends ArcadeGame
## WORM: un verme sulla griglia mangia e cresce; la velocita' aumenta. Ci si schianta contro i bordi o contro se stessi: game over.

const CELL := 20
const COLS := 30
const ROWS := 21
var body: Array = [Vector2i(10, 10), Vector2i(9, 10), Vector2i(8, 10)]
var dir := Vector2i(1, 0)
var next_dir := Vector2i(1, 0)
var food := Vector2i(20, 10)
var tick := 0.0
var speed := 0.16
var grow := 0

func _init() -> void:
	title = "WORM"
	col_fg = Color(1.0, 0.75, 0.2)
	col_bg = Color(0.04, 0.02, 0.0)

func _ready() -> void:
	_new_food()

func _new_food() -> void:
	for i in 100:
		var f := Vector2i(randi_range(0, COLS - 1), randi_range(0, ROWS - 1))
		if not body.has(f):
			food = f
			return

func step(d: float) -> void:
	if inp["left"] and dir.x == 0:
		next_dir = Vector2i(-1, 0)
	elif inp["right"] and dir.x == 0:
		next_dir = Vector2i(1, 0)
	elif inp["up"] and dir.y == 0:
		next_dir = Vector2i(0, -1)
	elif inp["down"] and dir.y == 0:
		next_dir = Vector2i(0, 1)
	tick += d
	if tick < speed:
		return
	tick = 0.0
	dir = next_dir
	var head: Vector2i = (body[0] as Vector2i) + dir
	if head.x < 0 or head.y < 0 or head.x >= COLS or head.y >= ROWS or body.has(head):
		Sfx.play("thud", -12.0, 1.4)
		end_game()
		return
	body.push_front(head)
	if head == food:
		score += 10
		grow += 1
		speed = maxf(0.05, speed - 0.004)
		Sfx.play("pickup", -16.0, 1.5)
		_new_food()
	else:
		body.pop_back()

func paint() -> void:
	hud()
	var ox := 20.0
	var oy := 40.0
	draw_rect(Rect2(ox - 2, oy - 2, COLS * CELL + 4, ROWS * CELL + 4), Color(col_fg.r, col_fg.g, col_fg.b, 0.7), false, 2.0)
	for i in body.size():
		var c: Vector2i = body[i]
		var f := 1.0 - float(i) / maxf(1.0, float(body.size())) * 0.5
		draw_rect(Rect2(ox + c.x * CELL + 1, oy + c.y * CELL + 1, CELL - 2, CELL - 2), Color(col_fg.r * f, col_fg.g * f, col_fg.b * f))
	draw_rect(Rect2(ox + food.x * CELL + 4, oy + food.y * CELL + 4, CELL - 8, CELL - 8), Color(1, 0.3, 0.25))
