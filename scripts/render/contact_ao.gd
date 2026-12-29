extends MeshInstance3D
## Quadro a tutto schermo delle ombre di contatto (shaders/contact_ao.gdshader). Visibile solo in Alta sul renderer Mobile; --noao lo spegne.

var mat: ShaderMaterial
var off := LaunchArgs.has("--noao")

func _init() -> void:
	name = "ContactAO"
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	mesh = q
	mat = ShaderMaterial.new()
	mat.shader = preload("res://shaders/contact_ao.gdshader")
	mat.render_priority = -128      # prima degli altri materiali trasparenti (fumo, fiamme, vetri non vengono scuriti)
	material_override = mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-1e5, -1e5, -1e5), Vector3(2e5, 2e5, 2e5))
	process_priority = 100      # dopo la camera

func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	visible = cam != null and not off and RenderFx.current >= 2 and RenderingServer.get_current_rendering_method() == "mobile"
	if visible:
		mat.set_shader_parameter("main_cam_pos", cam.global_position)
