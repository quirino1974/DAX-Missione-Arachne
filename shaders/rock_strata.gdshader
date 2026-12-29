shader_type spatial;
// Roccia delle gallerie a strati arancio-ocra con vene dorate leggere e muschio sui punti umidi.
// COLOR.r = occlusione, COLOR.g = quantita' di calcare chiaro, COLOR.b = bagnato (come rock_blend).
uniform sampler2D alb_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nor_a : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rou_a : hint_roughness_gray, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D alb_b : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nor_b : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float scale_a = 0.45;
uniform float scale_b = 0.4;
uniform float normal_depth = 1.3;
uniform float strata_freq = 2.0;
uniform float vein_glow = 0.55;
uniform float moss_amount = 1.0;
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 ua = UV * scale_a;
	vec2 ub = UV * scale_b + vec2(0.37, 0.61);
	vec3 ta = texture(alb_a, ua).rgb;
	vec3 tb = texture(alb_b, ub).rgb;
	float lum = dot(ta, vec3(0.33, 0.33, 0.34));
	// strati: bande orizzontali ondulate dalla texture, tre tinte piu' una sottile linea scura tra uno strato e l'altro
	float band = wpos.y * strata_freq + (lum - 0.3) * 0.9 + sin(wpos.x * 0.37 + wpos.z * 0.29) * 0.35;
	float id = floor(band);
	float f = fract(band);
	float r = fract(sin(id * 12.9898) * 43758.5453);
	vec3 c1 = vec3(1.0, 0.40, 0.08);
	vec3 c2 = vec3(0.92, 0.62, 0.30);
	vec3 c3 = vec3(0.50, 0.22, 0.09);
	vec3 pal = r < 0.38 ? c1 : (r < 0.72 ? c2 : c3);
	pal = mix(pal, c2, COLOR.g * 0.6);
	float seam = smoothstep(0.0, 0.07, f) * smoothstep(1.0, 0.93, f);
	pal *= mix(0.4, 1.0, seam);
	vec3 col = pal * (0.85 + 1.6 * lum);
	col = mix(col, tb * vec3(0.95, 0.85, 0.7), COLOR.g * 0.5);
	// muschio: chiazze verdi dove e' umido e nei punti bassi
	float mmask = smoothstep(0.52, 0.72, texture(alb_b, UV * 0.23).g + COLOR.b * 0.5 + (1.0 - clamp((wpos.y + 60.0) * 0.5, 0.0, 1.0)) * 0.0) * moss_amount * (0.25 + COLOR.b * 0.75);
	col = mix(col, vec3(0.16, 0.26, 0.08) * (0.6 + lum), mmask * 0.75);
	col *= mix(1.0, 0.5, COLOR.b);
	ALBEDO = col * COLOR.r;
	NORMAL_MAP = texture(nor_a, ua).rgb;
	NORMAL_MAP_DEPTH = normal_depth;
	ROUGHNESS = mix(texture(rou_a, ua).r, 0.2, COLOR.b);
	// vene dorate sottili, appena emissive
	float vv = abs(sin(wpos.x * 2.1 + wpos.z * 1.7 + wpos.y * 0.9 + lum * 4.0));
	float vein = (1.0 - smoothstep(0.0, 0.035, vv)) * smoothstep(0.5, 0.75, texture(alb_b, UV * 0.11).r);
	ALBEDO = mix(ALBEDO, vec3(0.85, 0.62, 0.15), vein);
	EMISSION = vec3(1.0, 0.7, 0.2) * vein * vein_glow * 0.5;
	METALLIC = vein * 0.6;
}
