class_name NestWeb
extends Node3D
## Ragnatela del nido: modello proprio di Webs, prende fuoco dal lanciafiamme o dalle uova che bruciano, brucia in fretta e sparisce.
## Gruppo "nest_flammable" (stessa interfaccia delle uova: flame_center, flame).

var heat := 0.0
var burning := false
var burn_t := 0.0
var fire: Node3D
var spread_t := 0.0
var nest: EggNest
var bs := {}

static var burnt_count := 0      # prove

func _ready() -> void:
	add_to_group("nest_flammable")

func flame_center() -> Vector3:
	return global_position + Vector3(0, 0.15, 0)

func flame(amount: float) -> void:
	if burning:
		return
	heat += amount * 1.6
	if heat >= 1.0:
		burning = true
		for c in get_children():
			if c is Node3D:
				bs[c] = (c as Node3D).scale
		fire = NestEgg.make_fire(0.9, 0.35)
		add_child(fire)
		Sfx.play("flame", -22.0, randf_range(1.4, 1.8))

func _process(delta: float) -> void:
	if not burning:
		if heat > 0.0:
			heat = maxf(0.0, heat - delta * 0.1)
		return
	burn_t += delta
	var k := clampf(burn_t / 2.4, 0.0, 1.0)
	for c in get_children():
		if bs.has(c):
			(c as Node3D).scale = (bs[c] as Vector3) * maxf(0.02, 1.0 - k)
	spread_t -= delta
	if spread_t <= 0.0:
		spread_t = 0.3
		NestEgg.heat_neighbors_of(get_tree(), self, flame_center(), 1.8, 0.3)
	if burn_t >= 2.4:
		burnt_count += 1
		if nest != null:
			nest.web_burnt()
		queue_free()
