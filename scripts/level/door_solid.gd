class_name DoorSolid
extends RefCounted
## L'anta di una porta APERTA resta solida. Il collider e' un AnimatableBody3D figlio del nodo che si muove (ruota o scorre):
## segue l'anta per costruzione, scatola sottile, nessun mesh-collider (pochi poligoni per i telefoni). Eroe, Rex, Moschito e raggi delle armi
## (maschera 1) la vedono come qualsiasi muro. Ogni anta si iscrive al gruppo "aa_door_leaf" con i dati per il selftest (aa_test.gd).

const GROUP := "aa_door_leaf"

## aggiunge il collider all'anta; size/center nello spazio locale dell'anta. open_fn (facoltativo): porta l'anta nello stato aperto (per le prove)
static func solid(leaf: Node3D, size: Vector3, center: Vector3, door_name: String, type: String, open_fn := Callable(), before := "chiusa", close_fn := Callable()) -> AnimatableBody3D:
	var b := AnimatableBody3D.new()
	b.name = "AntaSolida"
	b.collision_layer = 1
	b.collision_mask = 0
	b.sync_to_physics = false
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = center
	b.add_child(cs)
	leaf.add_child(b)
	leaf.set_meta("aa_door", {"name": door_name, "type": type, "size": size, "center": center, "open": open_fn, "close": close_fn, "before": before})
	leaf.add_to_group(GROUP)
	return b

## anta di una porta che si apre da sola o a mano: solo iscrizione al gruppo (il collider esiste gia')
static func enroll(leaf: Node3D, door_name: String, type: String, size: Vector3, center: Vector3, open_fn := Callable(), before := "chiusa", close_fn := Callable()) -> void:
	leaf.set_meta("aa_door", {"name": door_name, "type": type, "size": size, "center": center, "open": open_fn, "close": close_fn, "before": before})
	leaf.add_to_group(GROUP)

## come solid(), ma la scatola e' l'ingombro dei mesh dell'anta (spazio locale dell'anta); spessore minimo 6 cm
static func solid_auto(leaf: Node3D, door_name: String, type: String, open_fn := Callable(), before := "chiusa", close_fn := Callable()) -> AnimatableBody3D:
	var box := AABB()
	var first := true
	for mi in leaf.find_children("*", "MeshInstance3D", true, false):
		var xf := Transform3D.IDENTITY
		var nd: Node = mi
		while nd != null and nd != leaf:
			xf = (nd as Node3D).transform * xf
			nd = nd.get_parent()
		var bb: AABB = xf * (mi as MeshInstance3D).get_aabb()
		box = bb if first else box.merge(bb)
		first = false
	if first:
		return null
	var sz := Vector3(maxf(box.size.x, 0.06), maxf(box.size.y, 0.06), maxf(box.size.z, 0.06))
	return solid(leaf, sz, box.get_center(), door_name, type, open_fn, before, close_fn)

## sostituisce le funzioni di apertura/chiusura dell'anta (per le prove: devono fare quello che fa il gioco, blocco di chiusura compreso)
static func set_fns(leaf: Node3D, open_fn: Callable, close_fn: Callable) -> void:
	var m: Dictionary = leaf.get_meta("aa_door")
	m["open"] = open_fn
	m["close"] = close_fn
	leaf.set_meta("aa_door", m)
