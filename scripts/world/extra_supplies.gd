class_name ExtraSupplies
extends RefCounted
## Batterie della torcia in piu', una per ogni tratto buio importante e vicino ai punti dove si torna indietro.
## Prima del convoglio: A e B ne avevano 2 ciascuna; nelle stanze solo gli uffici 3 e 5 e la sala 1/2. Ora tutte le zone principali ne hanno una.
## Non nel reattore (porta a vetri e condotto): li' la torcia scarsa fa parte della tensione.

## gallerie: [tubo "A"/"B", s, x]
const TUBE_SPOTS := [["A", 92.0, -0.8], ["A", 186.0, 0.9], ["B", 64.0, 0.7]]
## stanze del convoglio: [chiave room_pts, spostamento locale]. La chiave e' un punto dove l'eroe sta in piedi: la batteria sta a un passo, sul pavimento
const ROOM_SPOTS := [["post", Vector3(0.9, 0.4, 0.0)], ["control", Vector3(1.1, 0.4, 0.0)], ["lab", Vector3(1.0, 0.4, 0.0)], ["dc", Vector3(0.0, 0.4, -0.9)],
	["mensa", Vector3(0.8, 0.4, 0.0)], ["alloggi", Vector3(0.0, 0.4, 0.9)], ["ventroom", Vector3(0.7, 0.4, 0.0)], ["stazione2", Vector3(0.0, 0.4, 0.9)],
	["reactorlobby", Vector3(0.0, 0.4, -1.2)]]

static func place(lv: Node3D, cv: Convoy) -> int:
	var n := 0
	for def in TUBE_SPOTS:
		var t: Tube = lv.A if def[0] == "A" else lv.B
		var p := Pickup.make("battery", 1)
		p.position = t.floor_point(float(def[1]), float(def[2]), 0.45)
		p.rotation = t.frame_at(float(def[1])).basis.get_euler()
		p.add_to_group("extra_battery")
		lv.add_child(p)
		n += 1
	for def in ROOM_SPOTS:
		if not cv.room_pts.has(def[0]):
			print("EXTRASUPPLIES manca room_pts ", def[0])
			continue
		var rp: Array = cv.room_pts[def[0]]
		var p2 := Pickup.make("battery", 1)
		p2.position = (rp[1] as Vector3) + (def[1] as Vector3)
		p2.add_to_group("extra_battery")
		(rp[0] as Node3D).add_child(p2)
		n += 1
	print("EXTRASUPPLIES batterie aggiunte ", n)
	return n
