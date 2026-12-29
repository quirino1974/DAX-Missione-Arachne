shader_type spatial;
// Terreno della collina di calcare: terra battuta in piano, roccia chiara sui pendii (proiezione triplanare in coordinate mondo).
uniform sampler2D alb_ground : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nor_ground : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D alb_rock : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nor_rock : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint_ground = vec3(0.86, 0.76, 0.64);
uniform vec3 tint_rock = vec3(1.0, 0.97, 0.9);
uniform float sat_rock = 0.3;
uniform float sat_ground = 0.55;
uniform float scale_ground = 0.18;
uniform float scale_rock = 0.16;

varying vec3 wpos;
varying vec3 wnor;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnor = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = normalize(wnor);
	vec3 bw = pow(abs(n), vec3(4.0));
	bw /= (bw.x + bw.y + bw.z);
	vec3 r = texture(alb_rock, wpos.zy * scale_rock).rgb * bw.x + texture(alb_rock, wpos.xz * scale_rock).rgb * bw.y + texture(alb_rock, wpos.xy * scale_rock).rgb * bw.z;
	vec3 g = texture(alb_ground, wpos.xz * scale_ground).rgb;
	vec3 g2 = texture(alb_ground, wpos.xz * scale_ground * 0.23 + 0.37).rgb;
	g = mix(g, g2, 0.4);
	float slope = smoothstep(0.55, 0.8, n.y);
	float terr = fract(wpos.y * 0.35);
	r = mix(vec3(dot(r, vec3(0.3, 0.59, 0.11))), r, sat_rock);
	g = mix(vec3(dot(g, vec3(0.3, 0.59, 0.11))), g, sat_ground);
	vec3 rock_col = r * tint_rock * (0.85 + 0.15 * terr);
	vec3 grd = g * tint_ground;
	ALBEDO = mix(rock_col, grd, slope);
	vec3 nr = texture(nor_rock, wpos.xz * scale_rock).rgb;
	vec3 ng = texture(nor_ground, wpos.xz * scale_ground).rgb;
	NORMAL_MAP = mix(vec3(0.5, 0.5, 1.0), ng, slope);
	NORMAL_MAP_DEPTH = 0.9;
	ROUGHNESS = mix(0.9, 0.95, slope);
}
