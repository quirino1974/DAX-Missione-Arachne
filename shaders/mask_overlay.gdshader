shader_type canvas_item;
// Maschera antigas: visiera, vignettatura, appannamento che pulsa con il respiro, tinta di allarme, grana.
// Versione leggera per telefono: nessuna funzione matematica per pixel, solo due letture di texture precalcolate dal HUD
// (visor: R = bordo+vignetta, G = appannamento radiale, B = allarme radiale; grain: rumore tileable).
uniform sampler2D visor : filter_linear, repeat_disable;
uniform sampler2D grain : filter_nearest, repeat_enable;
uniform vec2 grain_off = vec2(0.0);
uniform vec2 grain_scale = vec2(3.5, 1.76);
uniform float breath = 0.0;
uniform float fogging = 0.15;
uniform float alert = 0.0;
uniform float pulse = 1.0;
uniform float aspect = 2.0;
uniform float enabled = 1.0;
uniform float grain_amt = 0.05;

void fragment() {
	vec4 v = texture(visor, UV);
	float fog = (fogging + breath * 0.22) * v.g;
	vec3 c = vec3(0.78, 0.84, 0.86) * fog;
	vec3 alert_c = vec3(0.45, 0.42, 0.05) * (alert * pulse * v.b * 0.7);
	float a = clamp(v.r + fog * 0.6, 0.0, 1.0) * enabled;
	vec3 outc = mix(c, vec3(0.01, 0.01, 0.012), v.r) + alert_c;
	float aa = max(a, length(alert_c) * 1.2) * enabled;
	if (grain_amt > 0.0) {
		float gh = texture(grain, UV * grain_scale + grain_off).r;
		float ga = grain_amt * (0.5 + abs(gh - 0.5) * 2.0);
		float a2 = aa + (1.0 - aa) * ga;
		vec3 c2 = (outc * aa + vec3(step(0.5, gh)) * ga * (1.0 - aa)) / max(a2, 0.0001);
		COLOR = vec4(c2, a2);
	} else {
		COLOR = vec4(outc, aa);
	}
}
