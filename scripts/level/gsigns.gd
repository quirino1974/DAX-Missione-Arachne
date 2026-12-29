class_name GSigns
extends RefCounted
## I cartelli della galleria sono modelli Blender nostri (tools/blender/gallery_signs.py -> assets/models/signs/gallery_signs.glb):
## un solo file, un solo materiale/atlas (albedo, ORM, normale) condiviso da tutti i tipi. make() restituisce un nodo con la mesh condivisa (nessuna copia),
## nessuna luce per cartello e distanza di visibilita' (visibility_range_end). Con la variabile d'ambiente DAX_OLDSIGNS=1 si ottengono i cartelli di prima (foto "prima", prova).

const FILE := "res://assets/models/signs/gallery_signs.glb"
const VIS_END := 28.0
## I cartelli sono ingranditi per leggere il testo alla distanza di gioco (3-5 m in galleria); i cartelli su palo conservano il piede a terra
const SCALE := 1.35
## cartelli piccoli o con scritte minute: piu' grandi (leggibili a 2-3 m)
const SCALE_BY := {"sign_gallery_a": 1.9, "sign_reactor": 1.7, "sign_level_1": 1.7, "sign_notice": 1.7, "sign_shaft_9": 1.65, "sign_energy_line": 1.6, "sign_vent_clear": 1.6, "sign_sector_closed": 1.6}
## altezza dell'origine (centro lamiera) sopra il piede per i cartelli su palo o su assi
const POSTS := {"sign_work_closed": 1.2, "sign_no_entry": 1.2, "sign_wood_zogred": 0.7}
static var _meshes := {}
static var _loaded := false

static func old_mode() -> bool:
	return OS.has_environment("DAX_OLDSIGNS")

static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	var ps := load(FILE) as PackedScene
	if ps == null:
		push_warning("cartelli Blender mancanti: " + FILE)
		return
	var root := ps.instantiate()
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		_meshes[String(mi.name)] = (mi as MeshInstance3D).mesh
	# servono solo le mesh (con il materiale condiviso): l albero va liberato, i nodi orfani tenuti in una static facevano andare in errore la chiusura
	root.free()

## nodo del cartello `id`; vuoto se il modello manca
static func make(id: String) -> Node3D:
	var n := Node3D.new()
	n.name = ("safety_post_" + id) if POSTS.has(id) else id      # i cartelli su palo/assi sono "su palo" per il controllo --signscan
	_load()
	if not _meshes.has(id):
		return n
	var mi := MeshInstance3D.new()
	mi.name = "Modello"
	mi.mesh = _meshes[id]
	mi.visibility_range_end = VIS_END
	mi.visibility_range_end_margin = 3.0
	mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sc: float = float(SCALE_BY.get(id, SCALE))
	mi.scale = Vector3.ONE * sc
	mi.position.y = float(POSTS.get(id, 0.0)) * sc
	n.add_child(mi)
	return n

static func ids() -> Array:
	_load()
	return _meshes.keys()
