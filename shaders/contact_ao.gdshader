shader_type spatial;
render_mode unshaded, blend_mix, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Voce 118: ombre di contatto dal solo buffer di profondita' (il renderer Mobile non ha SSAO). Solo livello Alta.
// Scurisce gli angoli e le basi degli oggetti; si annulla in lontananza per non sporcare la nebbia.

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 main_cam_pos;       // il quadro vale solo per la camera di gioco (non per specchi e sonde)
uniform float radius = 0.35;
uniform float strength = 0.75;
uniform float max_dist = 14.0;

varying flat float main_cam;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
	main_cam = distance(CAMERA_POSITION_WORLD, main_cam_pos) < 0.05 ? 1.0 : 0.0;
}

vec3 view_pos(vec2 uv, mat4 inv_proj) {
	float d = textureLod(depth_tex, uv, 0.0).r;
	vec4 v = inv_proj * vec4(uv * 2.0 - 1.0, d, 1.0);
	return v.xyz / v.w;
}

void fragment() {
	// nero trasparente e non moltiplicazione: il Mobile riscala il colore in uscita e la moltiplicazione scuriva tutto lo schermo
	ALBEDO = vec3(0.0);
	ALPHA = 0.0;
	if (main_cam > 0.5) {
		vec3 p = view_pos(SCREEN_UV, INV_PROJECTION_MATRIX);
		float dist = -p.z;
		if (dist < max_dist) {
			vec3 n = normalize(cross(dFdx(p), dFdy(p)));
			if (dot(n, p) > 0.0) {
				n = -n;
			}
			// raggio in pixel di schermo proiettato dal raggio in metri
			vec2 r_uv = vec2(abs(PROJECTION_MATRIX[0][0]), abs(PROJECTION_MATRIX[1][1])) * 0.5 * radius / max(dist, 0.4);
			float a0 = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) * 6.2831853;
			float occ = 0.0;
			for (int i = 0; i < 8; i++) {
				float a = a0 + float(i) * 2.3999632;
				float k = (float(i) + 0.5) / 8.0;
				vec3 s = view_pos(SCREEN_UV + vec2(cos(a), sin(a)) * r_uv * k, INV_PROJECTION_MATRIX) - p;
				float l = length(s);
				occ += max(dot(n, s / max(l, 0.001)) - 0.12, 0.0) * (1.0 - smoothstep(radius * 0.8, radius * 2.0, l));
			}
			float ao = clamp(1.0 - occ / 8.0 * 2.2 * strength, 0.25, 1.0);
			ALPHA = (1.0 - ao) * (1.0 - smoothstep(max_dist * 0.5, max_dist, dist));
		}
	}
}
