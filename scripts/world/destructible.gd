class_name Destructible
extends StaticBody3D
## Cassa o botte che si rompe sotto i colpi (bersaglio per provare lo sparo).

var hp := 2
var points := 10

func take_damage(n: int, _hit_pos := Vector3.ZERO) -> void:
	hp -= n
	Sfx.play("hit", -8.0, randf_range(0.8, 1.2))
	if hp > 0:
		return
	GameState.score += points
	GameState.changed.emit()
	Sfx.play("thud", -6.0)
	var p := CPUParticles3D.new()
	p.amount = 18
	p.one_shot = true
	p.explosiveness = 1.0
	p.lifetime = 0.8
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 3.5
	p.gravity = Vector3(0, -9.8, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	var m := BoxMesh.new()
	m.size = Vector3(0.07, 0.04, 0.12)
	p.mesh = m
	p.material_override = Mats.wood()
	p.global_position = global_position + Vector3(0, 0.4, 0)
	get_parent().add_child(p)
	p.emitting = true
	get_tree().create_timer(1.2).timeout.connect(p.queue_free)
	queue_free()
