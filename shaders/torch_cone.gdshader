shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never;
uniform vec4 col : source_color = vec4(1.0, 0.6, 0.25, 1.0);
uniform float strength = 0.05;
void fragment() {
	float f = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float along = clamp(UV.y, 0.0, 1.0);
	ALBEDO = col.rgb;
	ALPHA = pow(f, 2.0) * (1.0 - along) * smoothstep(0.0, 0.25, 1.0 - along) * strength;
}
