shader_type spatial;
render_mode blend_mix, cull_back, specular_schlick_ggx;
uniform sampler2D bed : repeat_disable, filter_linear;
uniform vec2 origin;
uniform float spacing;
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
	NORMAL_MAP_DEPTH = 0.54;
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec2 cell = (wpos.xz - origin) / spacing + 0.5;
	float depth = texture(bed, cell / vec2(textureSize(bed, 0))).r - 0.3;
	float ripple = (n1.x + n2.y - 1.0);
	float bank = 1.0 - smoothstep(0.02, 0.115, depth + ripple * 0.13);
	float foam = bank * smoothstep(-0.16, 0.19, n1.g - n2.r);
	vec3 body = mix(shallow, deep, smoothstep(0.12, 0.7, depth + ripple * 0.18));
	ALBEDO = mix(body, vec3(0.78, 0.94, 0.93), foam * 0.86);
	ALPHA = mix(0.58, 0.9, smoothstep(0.0, 0.56, depth)) + 0.09 * f + foam * 0.24;
	ROUGHNESS = mix(0.2, 0.67, foam);
	METALLIC = 0.0;
	SPECULAR = 0.7;
}
