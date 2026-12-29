class_name SecondDroneKeeper
extends Node
## Tiene d'occhio l'interruttore SECONDO DRONE VOLANTE (Impostazioni, salvato) e accende o spegne il secondo drone (Calabrone: stessa famiglia FlyBot
## di Moschito, altro colore e sigla, segue l'eroe dall'altro lato a distanza diversa, protegge e perlustra come il primo). Figlio del drone principale: sparisce con lui.

var primary: Drone
var second: Drone
var check_t := 0.5

func _process(delta: float) -> void:
	check_t -= delta
	if check_t > 0.0 or primary == null or not is_instance_valid(primary):
		return
	check_t = 0.5
	var want := GameSettings.second_drone()
	if want and (second == null or not is_instance_valid(second)) and get_tree().get_nodes_in_group("drone2").is_empty():
		var hero: Node3D = primary.get("target") as Node3D
		var par := primary.get_parent()
		if hero == null or not is_instance_valid(hero) or par == null:
			return
		second = Drone.make(hero, true)
		par.add_child(second)
		second.global_position = hero.global_position + Vector3(-1.35, 1.65, 0)
	elif not want and second != null and is_instance_valid(second):
		second.queue_free()
		second = null

func _exit_tree() -> void:
	if second != null and is_instance_valid(second):
		second.queue_free()
