extends SkeletonModifier3D
## Contraccolpo del mutante quando viene colpito: si somma all'animazione in corso senza fermarla. Una molla smorzata porta
## indietro busto, spalle e testa e fa ricadere le braccia verso il fianco (mai un braccio che resta teso in alto), poi torna a zero.
const STIFF := 14.0
const DAMP := 0.55
const KICK := 28.0
const LEAN := {"spine": 16.0, "chest": 21.0, "neck": 13.0, "head": 27.0}      # gradi all'indietro
const TWIST := {"spine": 11.0, "chest": 18.0, "head": 14.0}
const SWING := 32.0      # gradi: le braccia restano indietro rispetto al busto e lo seguono con un attimo di ritardo
const ARMS := {"upper_arm.R": 0.75, "upper_arm.L": 0.65, "forearm.R": 0.55, "forearm.L": 0.35}      # quanto il braccio ricade verso il riposo

var x := 0.0
var v := 0.0
var side := 1.0
var lag := 0.0
var _ids: Dictionary = {}

var _last := -1000

func kick(dir: float) -> void:
	var now := Time.get_ticks_msec()
	if now - _last < 220:      # fuoco continuo o raffica: un contraccolpo alla volta, mai una posa bloccata all'indietro
		return
	_last = now
	side = dir
	v = minf(v + KICK, KICK * 1.3)

func _process_modification_with_delta(delta: float) -> void:
	if x == 0.0 and v == 0.0:
		return
	var sk := get_skeleton()
	if _ids.is_empty():
		for i in sk.get_bone_count():
			var n := String(sk.get_bone_name(i))
			for k in ARMS.keys() + LEAN.keys():
				if n == k or n == String(k).replace(".", "_"):
					_ids[k] = i
	var left := minf(delta, 0.1)
	while left > 0.0:
		var h := minf(left, 1.0 / 90.0)
		left -= h
		v += (-STIFF * STIFF * x - 2.0 * DAMP * STIFF * v) * h
		x += v * h
	x = clampf(x, -0.5, 1.0)
	if absf(x) < 0.004 and absf(v) < 0.05:
		x = 0.0
		v = 0.0
		lag = 0.0
		return
	lag += (x - lag) * minf(1.0, delta * 9.0)
	for k in LEAN:
		if _ids.has(k):
			var i: int = _ids[k]
			var g := sk.get_bone_global_rest(i).basis.orthonormalized().get_rotation_quaternion()
			var r := Quaternion(Vector3.UP, deg_to_rad(float(TWIST.get(k, 0.0))) * x * side) * Quaternion(Vector3.RIGHT, deg_to_rad(float(LEAN[k])) * x)
			sk.set_bone_pose_rotation(i, sk.get_bone_pose_rotation(i) * (g.inverse() * r * g))
	for k in ARMS:
		if _ids.has(k):
			var i: int = _ids[k]
			var rest := sk.get_bone_rest(i).basis.get_rotation_quaternion()
			var q := sk.get_bone_pose_rotation(i).slerp(rest, clampf(x, 0.0, 1.0) * float(ARMS[k]))
			if String(k).begins_with("upper"):
				var g := sk.get_bone_global_rest(i).basis.orthonormalized().get_rotation_quaternion()
				q = q * (g.inverse() * Quaternion(Vector3.RIGHT, deg_to_rad(SWING) * clampf(lag - x, -0.6, 0.6)) * g)
			sk.set_bone_pose_rotation(i, q)
