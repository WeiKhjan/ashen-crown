shader_type spatial;
render_mode diffuse_lambert_wrap;
// The body's painted light and shade, re-tinted to any complexion.
uniform sampler2D skin_map : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D bump_map : hint_normal, repeat_enable, filter_linear_mipmap;
uniform vec3 tone : source_color = vec3(0.89, 0.71, 0.59);
uniform float blush = 1.0;

void fragment() {
	vec3 t = texture(skin_map, UV).rgb;
	vec3 mean = vec3(0.50, 0.235, 0.102);
	vec3 paint = clamp(t / mean, vec3(0.02), vec3(2.0));
	ALBEDO = tone * mix(vec3(dot(paint, vec3(0.333))), paint, 0.55 * blush);
	ROUGHNESS = 0.62;
	SPECULAR = 0.35;
	NORMAL_MAP = texture(bump_map, UV).rgb;
	NORMAL_MAP_DEPTH = 0.45;
	RIM = 0.12;
	RIM_TINT = 0.6;
}
