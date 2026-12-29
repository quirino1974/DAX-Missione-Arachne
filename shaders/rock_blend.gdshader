shader_type spatial;
// Roccia a due strati (A: roccia ocra, B: calcare chiaro / ghiaia) miscelati dal colore dei vertici.
// COLOR.r = occlusione, COLOR.g = quantita' di B, COLOR.b = bagnato.
uniform sampler2D alb_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nor_a : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rou_a : hint_roughness_gray, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D alb_b : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nor_b : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rou_b : hint_roughness_gray, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint_a : source_color = vec3(1.0);
uniform vec3 tint_b : source_color = vec3(1.0);
uniform float scale_a = 1.0;
uniform float scale_b = 1.0;
uniform float normal_depth = 1.0;
uniform float wet_darken = 0.45;

void fragment() {
	vec2 ua = UV * scale_a;
	vec2 ub = UV * scale_b + vec2(0.37, 0.61);
	vec3 ca = texture(alb_a, ua).rgb * tint_a;
	vec3 cb = texture(alb_b, ub).rgb * tint_b;
	// la soglia usa la luminosita' di A per un bordo irregolare, non una sfumatura piatta
	float lum = dot(ca, vec3(0.33, 0.33, 0.34));
	float m = smoothstep(0.35, 0.65, COLOR.g + (lum - 0.3) * 0.8);
	vec3 col = mix(ca, cb, m);
	float wet = COLOR.b;
	col *= mix(1.0, wet_darken, wet);
	ALBEDO = col * COLOR.r;
	vec3 na = texture(nor_a, ua).rgb;
	vec3 nb = texture(nor_b, ub).rgb;
	NORMAL_MAP = mix(na, nb, m);
	NORMAL_MAP_DEPTH = normal_depth;
	float ro = mix(texture(rou_a, ua).r, texture(rou_b, ub).r, m);
	ROUGHNESS = mix(ro, 0.18, wet);
	SPECULAR = mix(0.5, 0.8, wet);
}
