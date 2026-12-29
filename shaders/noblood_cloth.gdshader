// Reduced blood setting: corpse cloth without the baked blood stains. Pixels much redder than green/blue
// (the stains, linear colour) are repainted as ordinary dark grime; everything else is the original material.
shader_type spatial;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec2 uv_scale = vec2(1.0);
uniform float normal_depth = 1.0;
uniform float rough_k = 1.0;

void fragment() {
	vec2 uv = UV * uv_scale;
	vec3 c = texture(albedo_tex, uv).rgb;
	float red = c.r / (max(c.g, c.b) + 0.002);
	float k = smoothstep(1.7, 2.6, red);
	float lum = dot(c, vec3(0.2126, 0.7152, 0.0722));
	ALBEDO = mix(c, vec3(1.05, 1.0, 0.9) * (lum * 1.3 + 0.004), k) * tint.rgb;
	ROUGHNESS = mix(texture(orm_tex, uv).g * rough_k, 0.9, k);
	NORMAL_MAP = texture(normal_tex, uv).rgb;
	NORMAL_MAP_DEPTH = normal_depth;
}
