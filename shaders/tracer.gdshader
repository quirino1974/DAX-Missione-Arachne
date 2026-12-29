shader_type spatial;
// Scia luminosa del proiettile tracciante: additiva, senza luci. UV.y: 0 coda (trasparente) -> 1 testa (luminosa).
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;
uniform vec3 col : source_color = vec3(1.0, 0.72, 0.3);
void fragment() {
	float w = 1.0 - abs(UV.x * 2.0 - 1.0);
	float a = (0.35 + 0.65 * pow(UV.y, 0.8)) * smoothstep(0.0, 0.7, w);
	ALBEDO = col * (3.0 + UV.y * 5.0);
	ALPHA = a;
}
