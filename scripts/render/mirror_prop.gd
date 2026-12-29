class_name MirrorProp
extends RefCounted
## Specchio completo (pista H): cornice in lamiera con viti/ruggine + velatura di polvere/crepe/macchie (modelli propri, tools/blender/pista_h/mirrors.py)
## + il vetro riflettente (nodo Mirror della pista F). Uso: parent.add_child(MirrorProp.make("mirror_med")); poi position/rotation del nodo restituito.
## La FACCIA guarda +Z locale, l'origine e' il centro del vetro. Varianti: mirror_wide 3,8x0,95 (bagni), mirror_med 1,2x0,9 (lavabo), mirror_tall 0,58x1,75 (a figura intera, spogliatoio), mirror_small 0,46x0,62.
const SIZES := {
	"mirror_wide": Vector2(3.80, 0.95),
	"mirror_med": Vector2(1.20, 0.90),
	"mirror_tall": Vector2(0.58, 1.75),
	"mirror_small": Vector2(0.46, 0.62),
}

## velatura di polvere e crepe: con la torcia di fronte faceva un velo bianco che copriva il riflesso (eroe invisibile).
## Niente riflesso speculare, piu' scura e trasparente, e sul livello dello specchio (la camera speculare non la ridisegna dentro l'immagine).
static func _dim_overlay(mi: MeshInstance3D) -> void:
	mi.layers = 1 << (Mirror.MIRROR_LAYER - 1)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var src := mi.mesh.surface_get_material(0) as BaseMaterial3D
	if src == null:
		return
	var m := src.duplicate() as BaseMaterial3D
	m.metallic_specular = 0.0
	m.roughness = 1.0
	m.albedo_color = Color(0.3, 0.3, 0.3, 0.5)
	mi.set_surface_override_material(0, m)

static func make(variant: String, max_dist := 7.0) -> Node3D:
	var root := Node3D.new()
	root.name = "Specchio"        # nome storico: le prove (--room, HeroRig) lo cercano cosi'
	var path := "res://assets/models/pista_h/%s.glb" % variant
	if ResourceLoader.exists(path):
		var m := (load(path) as PackedScene).instantiate() as Node3D
		m.name = "Telaio"
		for o in m.find_children("Overlay*", "MeshInstance3D", true, false):
			_dim_overlay(o as MeshInstance3D)
		root.add_child(m)
	var sz: Vector2 = SIZES.get(variant, Vector2(1.0, 1.0))
	var mir := Mirror.make(sz, max_dist)
	mir.name = "Vetro"
	root.add_child(mir)
	return root
