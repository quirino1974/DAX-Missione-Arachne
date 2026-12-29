extends RefCounted
## I cadaveri non devono rimanere con il braccio alzato: misura sulla mesh realmente caricata dal gioco.
## La parte del corpo di ogni vertice sta in UV2 (tools/blender/corpse.py): 1 testa, 2/3 mano, 4/5 gomito, 6/7 braccio, 8/9 piede, 10..13 gambe, 0 tronco.
## Per mani, gomiti, piedi e testa: distanza verticale dalla superficie che li regge (pavimento y=0, piano del tavolo, mesh del corpo esclusa la stessa parte).

const HAND_GAP := 0.05
const ELBOW_GAP := 0.09
const FOOT_GAP := 0.06
const HEAD_GAP := 0.08

static func _collect(root: Node3D) -> Dictionary:
	var verts := PackedVector3Array()
	var codes := PackedInt32Array()
	var tris := PackedInt32Array()
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var xf := Transform3D.IDENTITY
		var nd: Node = mi
		var skip := false
		while nd != root:
			if String(nd.name).begins_with("Oggetto_"):
				skip = true
			if nd is Node3D:
				xf = (nd as Node3D).transform * xf
			nd = nd.get_parent()
		var m: Mesh = (mi as MeshInstance3D).mesh
		if skip or m == null:
			continue
		for s in m.get_surface_count():
			var a := m.surface_get_arrays(s)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var uv2 = a[Mesh.ARRAY_TEX_UV2]
			if uv2 == null or (uv2 as PackedVector2Array).size() != v.size():
				continue
			var base := verts.size()
			for i in v.size():
				verts.append(xf * v[i])
				codes.append(int(floor((uv2 as PackedVector2Array)[i].x * 16.0)))
			var idx = a[Mesh.ARRAY_INDEX]
			if idx == null:
				for i in v.size():
					tris.append(base + i)
			else:
				for i in (idx as PackedInt32Array):
					tris.append(base + i)
	return {"v": verts, "c": codes, "t": tris}

## distanza minima (verticale) della parte "part" da cio' che la regge; "own" = codici esclusi dall'appoggio; 99 se la parte non c'e'
static func _gap(d: Dictionary, part: int, own: Array, table: bool) -> float:
	var v: PackedVector3Array = d["v"]
	var c: PackedInt32Array = d["c"]
	var t: PackedInt32Array = d["t"]
	var pts: Array = []
	var lo := Vector2(1e9, 1e9)
	var hi := Vector2(-1e9, -1e9)
	for i in v.size():
		if c[i] == part:
			pts.append(v[i])
			lo = lo.min(Vector2(v[i].x, v[i].z))
			hi = hi.max(Vector2(v[i].x, v[i].z))
	if pts.is_empty():
		return 99.0
	var near: Array = []
	for k in range(0, t.size(), 3):
		if c[t[k]] in own or c[t[k + 1]] in own or c[t[k + 2]] in own:
			continue
		var a := v[t[k]]
		var b := v[t[k + 1]]
		var e := v[t[k + 2]]
		if maxf(a.x, maxf(b.x, e.x)) < lo.x or minf(a.x, minf(b.x, e.x)) > hi.x or maxf(a.z, maxf(b.z, e.z)) < lo.y or minf(a.z, minf(b.z, e.z)) > hi.y:
			continue
		near.append([a, b, e])
	var best := 99.0
	for p: Vector3 in pts:
		var sup := 0.0
		if table and p.z <= -0.22 and p.y > 0.72:
			sup = 0.763
		for tr: Array in near:
			var hit = Geometry3D.ray_intersects_triangle(Vector3(p.x, p.y + 0.03, p.z), Vector3.DOWN, tr[0], tr[1], tr[2])
			if hit != null:
				sup = maxf(sup, (hit as Vector3).y)
		best = minf(best, p.y - sup)
	return best

## gomito di un seduto che pende lungo il busto o la coscia: distanza dal corpo (non solo sotto)
static func _touch(d: Dictionary, part: int) -> float:
	var v: PackedVector3Array = d["v"]
	var c: PackedInt32Array = d["c"]
	var body: Array = []
	for i in v.size():
		if c[i] == 0 or c[i] >= 10:
			body.append(v[i])
	var best := 99.0
	for i in v.size():
		if c[i] == part:
			for q: Vector3 in body:
				best = minf(best, v[i].distance_to(q))
	return best

## "" se il corpo e' a posto, altrimenti l'elenco delle parti sollevate
static func check_body(root: Node3D, id: String) -> String:
	var d := _collect(root)
	if (d["v"] as PackedVector3Array).is_empty():
		return " mesh senza etichette di parte (UV2)"
	var table := id.contains("tavola")
	var stool := id.contains("sgabello")
	var seated := table or stool or id.contains("seduto") or id.contains("parete")
	var bad := ""
	for k in 2:
		var side: String = ["destra", "sinistra"][k]
		var own := [2 + k, 4 + k, 6 + k]
		var g := _gap(d, 2 + k, own, table)
		if g > HAND_GAP:
			bad += " mano %s %.2f" % [side, g]
		var ge := _gap(d, 4 + k, own, table)
		if ge > ELBOW_GAP and not (seated and _touch(d, 4 + k) <= 0.06):
			bad += " gomito %s %.2f" % [side, ge]
		if not stool:
			var gf := _gap(d, 8 + k, [8 + k], false)
			if gf > FOOT_GAP:
				bad += " piede %s %.2f" % [side, gf]
	if not seated or table:
		var gh := _gap(d, 1, [1], table)
		if gh > HEAD_GAP:
			bad += " testa %.2f" % gh
	return bad

## bozzoli (corpse_cocoon_af.py, senza UV2): la mano che esce dalla tela (materiale bozzolo_pelle) deve toccare la tela o il pavimento; torna lo stacco
static func cocoon_gap(root: Node3D) -> float:
	var hand := PackedVector3Array()
	var web := PackedVector3Array()
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m: Mesh = (mi as MeshInstance3D).mesh
		var xf := Transform3D.IDENTITY
		var nd: Node = mi
		while nd != root:
			xf = (nd as Node3D).transform * xf
			nd = nd.get_parent()
		for s in m.get_surface_count():
			var mat := m.surface_get_material(s)
			var nm := mat.resource_name if mat != null else ""
			if nm == "bozzolo_pelle" or nm == "bozzolo_membrana":
				for v: Vector3 in (m.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
					(hand if nm == "bozzolo_pelle" else web).append(xf * v)
	if hand.is_empty():
		return 0.0
	var best := 99.0
	for p: Vector3 in hand:
		best = minf(best, p.y)
		for q: Vector3 in web:
			best = minf(best, p.distance_to(q))
	return best

## tutti i file cad_*.glb (alta e _lo) caricati come li carica il gioco, e tutti i corpi presenti in scena
static func verify(cv: Node, check: Callable) -> void:
	var bad := ""
	var n := 0
	var dir := "res://assets/models/bodies"
	for f in ResourceLoader.list_directory(dir):
		if not f.begins_with("cad_") or not f.ends_with(".glb") or f.begins_with("cad_prop_"):
			continue
		var node := (load(dir + "/" + f) as PackedScene).instantiate() as Node3D
		var r := ""
		if f.begins_with("cad_bozzolo_"):
			var cg := cocoon_gap(node)
			if cg > 0.07:
				r = " mano del bozzolo %.2f" % cg
		else:
			r = check_body(node, f.get_basename())
		if r != "":
			bad += " [%s:%s]" % [f.get_basename(), r]
		n += 1
		node.free()
	check.call("cadaveri FF: in ogni modello (alta e media, %d file) mani, gomiti, piedi e testa poggiano (niente braccia alzate)%s" % [n, bad], n >= 58 and bad == "")
	var bad2 := ""
	var m := 0
	var seen := {}
	for b in (cv.get("level") if cv.get("level") != null else cv).find_children("Cadavere_*", "Node3D", true, false):
		var id := String(b.name).trim_prefix("Cadavere_")
		if id.begins_with("bozzolo") or id.begins_with("@"):
			continue
		var key := id.substr(0, id.rfind("_"))
		m += 1
		if seen.has(key):
			continue
		seen[key] = true
		var r2 := check_body(b as Node3D, key)
		if r2 != "":
			bad2 += " [%s:%s]" % [b.name, r2]
	check.call("cadaveri FF: i %d corpi in scena (modello caricato dal gioco) non hanno arti sollevati senza appoggio%s" % [m, bad2], m > 0 and bad2 == "")
