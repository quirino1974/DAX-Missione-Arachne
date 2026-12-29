class_name GiantFan
extends Node3D
## Ventola gigante che chiude il tunnel del treno dal lato reattore: rotore Blender con pale svergolate che gira, carenatura con griglia, vento che soffia verso il tunnel,
## polvere e carta nell'aria, luci che sfarfallano al passaggio delle pale, ombra rotante e suono. Il treno non la tocca mai: il tunnel finisce prima della flangia (`clear` m).
## L'asse della ventola e' lungo X (tunnel); `Rotor` gira attorno a quell'asse.

var rotor: Node3D
var housing: Node3D
var light: SpotLight3D
var rate := 2.6              # rad/s
var t := 0.0
var wind: CPUParticles3D
var snd: AudioStreamPlayer3D

static func make() -> GiantFan:
	var f := GiantFan.new()
	f.name = "VentolaGigante"
	var sc := (load("res://assets/models/props/fan_giant.glb") as PackedScene).instantiate() as Node3D
	f.add_child(sc)
	# il modello ha l'asse lungo +Z di Blender (= +Y glTF): lo giro in modo che l'asse stia lungo X
	sc.rotation.z = -PI / 2.0
	f.rotor = sc.find_child("Rotor", true, false) as Node3D
	f.housing = sc.find_child("Housing", true, false) as Node3D
	f.light = SpotLight3D.new()
	f.light.light_color = Color(0.9, 0.95, 1.0)
	f.light.light_energy = 3.0
	f.light.spot_range = 14.0
	f.light.spot_angle = 40.0
	f.light.shadow_enabled = true
	f.light.position = Vector3(-6.0, 0.4, 0.0)
	f.light.rotation_degrees = Vector3(0, -90, 0)
	f.add_child(f.light)
	f.wind = CPUParticles3D.new()
	f.wind.amount = 40
	f.wind.lifetime = 2.0
	f.wind.direction = Vector3(-1, 0, 0)
	f.wind.spread = 12.0
	f.wind.initial_velocity_min = 5.0
	f.wind.initial_velocity_max = 9.0
	f.wind.gravity = Vector3.ZERO
	f.wind.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	f.wind.emission_sphere_radius = 1.8
	var qm := QuadMesh.new()
	qm.size = Vector2(0.05, 0.07)
	f.wind.mesh = qm
	var pm := StandardMaterial3D.new()
	pm.albedo_color = Color(0.8, 0.78, 0.7)
	pm.cull_mode = BaseMaterial3D.CULL_DISABLED
	f.wind.material_override = pm
	f.wind.position = Vector3(-1.0, 0, 0)
	f.add_child(f.wind)
	f.snd = AudioStreamPlayer3D.new()
	f.snd.bus = "Ambient"
	f.snd.stream = Sfx.streams["fan_loop"]
	f.snd.volume_db = -4.0
	f.snd.unit_size = 8.0
	f.snd.max_distance = 60.0
	f.snd.autoplay = true
	f.snd.position = Vector3(-1.0, 0, 0)
	f.add_child(f.snd)
	return f

func _process(delta: float) -> void:
	t += delta
	if rotor != null:
		rotor.rotate_object_local(Vector3.UP, rate * delta)
	# la luce dello sfondo sfarfalla al passaggio delle pale (9 pale)
	if light != null:
		light.light_energy = 2.4 + 1.2 * sin(t * rate * 9.0) * sin(t * 1.3)
