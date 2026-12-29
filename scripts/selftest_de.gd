extends RefCounted
## Le gallerie della miniera si percorrono a piedi. La capsula del giocatore (raggio 0,32) viene passata lungo A e B:
## 1) si arriva da un capo all'altro (c'e' sempre un varco continuo); 2) nessun respingente sta sul corridoio centrale;
## 3) uscendo dall'ascensore, dritti o dal lato della pulsantiera (x = -1), non si sbatte contro un respingente.
## Gli altri solidi vicini all'asse (casse, ventilatori: si aggirano) sono solo elencati.
## Da sola: DAX_ONLY_DE=1 -- --selftest --level=1.

const STEP := 0.25
const LIFT := 0.25          # si parte sopra il pavimento irregolare
const TOP := 1.75           # testa: capsula del giocatore alta 1,7 m
const HALF_W := 2.0         # mezza larghezza esplorata per il varco (m)
# tratti camminabili: [tubo, da s, a s]
const PATHS := [["A", 1.0, 205.0], ["B", 1.0, 116.0]]

static func _hits(pl: CharacterBody3D, t: Tube, s: float, x: float) -> Array:
	var cap := CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = TOP - LIFT
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.transform = Transform3D(Basis.IDENTITY, t.floor_point(s, x, (TOP + LIFT) * 0.5))
	q.collision_mask = pl.collision_mask
	q.exclude = [pl.get_rid()]
	var out: Array = []
	for h in pl.get_world_3d().direct_space_state.intersect_shape(q, 8):
		if h["collider"] is StaticBody3D:
			out.append(String((h["collider"] as Node).name))
	return out

## avanza di un passo alla volta tenendo le corsie raggiungibili (ci si sposta al piu' di una corsia per passo); -1 = arrivati, altrimenti s del blocco
static func _blocked_at(pl: CharacterBody3D, t: Tube, s0: float, s1: float) -> float:
	var n := int(HALF_W / STEP)
	var reach: Dictionary = {}
	for i in range(-n, n + 1):
		if _hits(pl, t, s0, i * STEP).is_empty():
			reach[i] = true
	var s := s0 + STEP
	while s <= s1:
		var free: Dictionary = {}
		for i in range(-n, n + 1):
			free[i] = _hits(pl, t, s, i * STEP).is_empty()
		var now: Dictionary = {}
		for i in reach:
			for j in [i - 1, i, i + 1]:
				if free.get(j, false):
					now[j] = true
		var todo: Array = now.keys()      # di lato, nella stessa sezione
		while not todo.is_empty():
			var i: int = todo.pop_back()
			for j in [i - 1, i + 1]:
				if free.get(j, false) and not now.has(j):
					now[j] = true
					todo.append(j)
		if now.is_empty():
			return s
		reach = now
		s += STEP
	return -1.0

static func run(st: Node, level: Node, pl: CharacterBody3D) -> void:
	for p in PATHS:
		var t: Tube = level.tubes[p[0]]
		var blk := _blocked_at(pl, t, p[1], p[2])
		st.check("galleria %s: varco continuo per il giocatore da s=%.0f a s=%.0f (blocco a %.2f)" % [t.name, p[1], p[2], blk], blk < 0.0)
		var near: Dictionary = {}
		var buffers: Dictionary = {}
		var s: float = p[1]
		while s <= float(p[2]):
			for x in [-0.3, 0.0, 0.3]:
				for h in _hits(pl, t, s, x):
					near[h] = snappedf(s, 0.1)
					if h.begins_with("RespingenteMiniera"):
						buffers[h] = true
			s += STEP
		print("SELFTEST DE  galleria %s, solidi vicini all'asse (nome: s): %s" % [t.name, str(near)])
		st.check("galleria %s: nessun respingente sul corridoio centrale %s" % [t.name, str(buffers.keys())], buffers.is_empty())
	var b: Tube = level.tubes["B"]
	var urti: Array = []
	for x in [-1.0, 0.0]:
		var s := 1.0
		while s <= 3.5:
			for h in _hits(pl, b, s, x):
				if h.begins_with("RespingenteMiniera") and not urti.has(h):
					urti.append(h)
			s += STEP
	st.check("uscita dall'ascensore: nessun respingente davanti, al centro o dal lato della pulsantiera %s" % str(urti), urti.is_empty())
