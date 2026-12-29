class_name HostileAlert
extends Node
## ALLARME ANTICIPATO del drone. Figlio di ogni drone volante (Moschito e il secondo drone): avvisa SEMPRE prima che ragni e mutanti
## arrivino, con tre elementi: (1) segnale sonoro del drone (distinto dalle altre voci), (2) indicatore visivo (luce rossa del drone che punta verso la
## provenienza e frecce sul bordo dello schermo), (3) scritta HUD HOSTILE LIFE FORM DETECTED (uno) o MULTIPLE HOSTILE LIFE FORMS DETECTED (due o piu').
## Fonti: i nodi che stanno per apparire chiamano Enemy.announce_incoming() (gruppo hostile_watchers, on_hostile_incoming del drone) e, per tutto
## cio' che non si annuncia, una scansione ogni 0,3 s dei nemici entro DETECT_R m (anche dietro pareti, soffitti, condotti, porte).
## Regole: un solo avviso per gruppo (raccolta di COLLECT s e finestra di GROUP_WINDOW s, anche misto ragni e mutanti), pausa di 8-10 s tra un avviso e
## l'altro, nessun avviso nelle zone sicure (arma abbassata) e se il drone non e' con l'eroe (distrutto, atterrato, a piu' di MAX_DRONE_DIST m), almeno
## tre varianti di frase per tipo (mai la stessa due volte di fila), scritte in coda senza sovrapposizioni (HostileOverlay).

const COOLDOWN_MIN := 8.0
const COOLDOWN_MAX := 10.0
const GROUP_WINDOW := 3.0
const COLLECT := 0.6
const DETECT_R := 15.0
const DETECT_DY := 5.0
const MAX_DRONE_DIST := 16.0

var drone: Node3D
var drone_name := "Moschito"
var enabled := true
var pending: Array = []        # {kind, pos, eta, count, t}
var collect_t := -1.0
var cooldown_until := 0.0
var group_until := 0.0
var scan_t := 0.0
var suppress: Array = []       # {pos, until}: zone gia' annunciate, la scansione non riavvisa
var last_sub := {}             # tipo -> ultima variante usata
var alerts: Array = []         # registro per i test: {t, plural, count, kinds, lead, dirs}
var dropped := 0               # segnalazioni scartate (pausa, gruppo gia' avvisato, zona sicura, drone assente)

static func now() -> float:
	return Time.get_ticks_msec() * 0.001

## il drone e' con l'eroe? (esiste, ha i rotori accesi, a meno di MAX_DRONE_DIST m)
func drone_with_hero() -> bool:
	if not enabled or drone == null or not is_instance_valid(drone) or not drone.is_inside_tree():
		return false
	var hero: Node3D = drone.get("target") as Node3D
	if hero == null or not is_instance_valid(hero):
		return false
	if float(drone.get("lift")) < 0.5 or bool(drone.get("disabled")):
		return false
	return drone.global_position.distance_to(hero.global_position) <= MAX_DRONE_DIST

## con due droni avvisa uno solo: il primo del gruppo che e' con l'eroe (di norma Moschito); se manca, il secondo
func is_leader() -> bool:
	if not drone_with_hero():
		return false
	for w in get_tree().get_nodes_in_group("hostile_watchers"):
		var al = w.get("alerter")
		if al != null and al != self and al.enabled and al.drone_with_hero():
			return w == drone
	return true

func _hero() -> Node3D:
	return drone.get("target") as Node3D if drone != null else null

func hero_in_safe_zone() -> bool:
	var h := _hero()
	return h != null and h.has_method("can_fire_here") and not bool(h.call("can_fire_here"))

## chiamata dal drone (gruppo hostile_watchers) quando qualcuno annuncia un arrivo
func on_incoming(kind: String, pos: Vector3, eta: float, count: int) -> void:
	suppress.append({"pos": pos, "until": now() + eta + 2.5 * float(count) + 4.0})
	_report(kind, pos, eta, count)

func _report(kind: String, pos: Vector3, eta: float, count: int) -> void:
	var t := now()
	if t < cooldown_until or t < group_until or hero_in_safe_zone() or not is_leader():
		dropped += 1
		return
	pending.append({"kind": kind, "pos": pos, "eta": eta, "count": maxi(1, count), "t": t})
	if collect_t < 0.0:
		collect_t = COLLECT

func _process(delta: float) -> void:
	if drone == null or not is_instance_valid(drone):
		return
	if collect_t >= 0.0:
		collect_t -= delta
		if collect_t < 0.0:
			collect_t = -1.0
			_fire()
	scan_t -= delta
	if scan_t <= 0.0:
		scan_t = 0.3
		if enabled and is_leader():      # solo chi avvisa scandisce: gli altri non devono 'consumare' i nemici rilevati
			_scan()

## nemici entro il raggio di rilevamento che il drone non ha ancora segnalato
func _scan() -> void:
	var h := _hero()
	if h == null or not is_instance_valid(h):
		return
	var t := now()
	for e in get_tree().get_nodes_in_group("enemies"):
		var en := e as Enemy
		if en == null or en.state == Enemy.S.DEAD or en.has_meta("hostile_noticed"):
			continue
		var dv := en.global_position - h.global_position
		if dv.length() > DETECT_R or absf(dv.y) > DETECT_DY:
			continue
		en.set_meta("hostile_noticed", true)
		var skip := false
		for s in suppress:
			if t < float(s["until"]) and (s["pos"] as Vector3).distance_to(en.global_position) < 12.0:
				skip = true
		if skip:
			continue
		var kind := "mutant" if (en.kind == "mutant" or en.kind == "exmember") else "spider"
		_report(kind, en.global_position, maxf(0.4, (dv.length() - 1.5) / maxf(en.speed, 1.0)), 1)

func _fire() -> void:
	if pending.is_empty():
		return
	if hero_in_safe_zone() or not is_leader():
		dropped += pending.size()
		pending.clear()
		return
	var t := now()
	var count := 0
	var kinds := {}
	var lead := 99.0
	var h := _hero()
	var dirs: Array = []
	var nearest := 99.0
	for p in pending:
		count += int(p["count"])
		kinds[String(p["kind"])] = true
		lead = minf(lead, float(p["eta"]) - (t - float(p["t"])))
		var pos: Vector3 = p["pos"]
		dirs.append(pos)
		nearest = minf(nearest, pos.distance_to(h.global_position))
	pending.clear()
	var plural := count >= 2
	cooldown_until = t + randf_range(COOLDOWN_MIN, COOLDOWN_MAX)
	group_until = t + GROUP_WINDOW
	lead = maxf(lead, 0.0)
	alerts.append({"t": t, "plural": plural, "count": count, "kinds": kinds.keys(), "lead": lead, "dirs": dirs.duplicate()})
	if alerts.size() > 64:
		alerts.pop_front()
	print("HOSTILEALERT drone=%s count=%d kinds=%s plural=%s anticipo=%.2f s distanza=%.1f m" % [drone_name, count, str(kinds.keys()), str(plural), lead, nearest])
	# (1) segnale sonoro
	var snd := "drone_hostile_many" if plural else "drone_hostile"
	if Sfx.streams.has(snd):
		Sfx.play(snd, -6.0 + Sfx.COMPANION_DB)
	# (2) luce del drone verso la provenienza
	if drone.has_method("alert_light"):
		drone.call("alert_light", dirs[0], 3.5)
	# (3) scritta HUD con direzioni sul bordo dello schermo
	var ov := get_tree().get_first_node_in_group("hostile_overlay") as HostileOverlay
	if ov != null:
		var sub_key := _sub_key(kinds, plural)
		ov.show_alert(tr("HOSTILE_MANY") if plural else tr("HOSTILE_ONE"), tr(sub_key), _spread(dirs), drone_name, plural, nearest, maxf(lead, 0.5))

## fino a tre direzioni principali (frecce distinte solo se arrivano da lati diversi)
func _spread(dirs: Array) -> Array:
	var out: Array = []
	var h := _hero()
	for d in dirs:
		var ok := true
		for o in out:
			var a := ((d as Vector3) - h.global_position)
			var b := ((o as Vector3) - h.global_position)
			a.y = 0.0
			b.y = 0.0
			if a.length() > 0.1 and b.length() > 0.1 and a.angle_to(b) < 0.6:
				ok = false
		if ok and out.size() < 3:
			out.append(d)
	return out

## variante di frase: mutanti (anche misti), gruppo, singolo ragno; non si ripete due volte di fila
func _sub_key(kinds: Dictionary, plural: bool) -> String:
	var fam := "N" if plural else ("M" if kinds.has("mutant") else "S")
	var n := 1 + (int(last_sub.get(fam, 0)) % 3) if last_sub.has(fam) else 1 + randi() % 3
	last_sub[fam] = n
	return "HOSTILE_SUB_%s%d" % [fam, n]
