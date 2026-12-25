shader_type spatial;
render_mode blend_mix, cull_back, specular_schlick_ggx;
uniform sampler2D waves : hint_normal, repeat_enable, filter_linear_mipmap;
uniform vec3 shallow : source_color = vec3(0.2, 0.55, 0.62);
uniform vec3 deep : source_color = vec3(0.05, 0.26, 0.4);
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = wpos.xz * 0.12;
	vec3 n1 = texture(waves, uv + vec2(TIME * 0.02, TIME * 0.013)).rgb;
	vec3 n2 = texture(waves, uv * 1.7 - vec2(TIME * 0.017, -TIME * 0.011)).rgb;
	NORMAL_MAP = mix(n1, n2, 0.5);
	NORMAL_MAP_DEPTH = 0.9;
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(deep, shallow, 0.45 + 0.3 * n1.r) ;
	ALPHA = 0.78 + 0.2 * f;
	ROUGHNESS = 0.08;
	METALLIC = 0.0;
	SPECULAR = 0.7;
}
