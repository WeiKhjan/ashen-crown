shader_type spatial;
render_mode diffuse_lambert_wrap;
// The body's painted light and shade, re-tinted to any complexion.
uniform sampler2D skin_map : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D bump_map : hint_normal, repeat_enable, filter_linear_mipmap;
uniform vec3 tone : source_color = vec3(0.89, 0.71, 0.59);
uniform float blush = 1.0;

// The Compatibility renderer shades in sRGB, the others in linear light.
vec3 ink(vec3 c) {
	return OUTPUT_IS_SRGB ? c : pow(c, vec3(2.2));
}

void fragment() {
	vec3 t = texture(skin_map, UV).rgb;
	vec3 mean = ink(vec3(0.73, 0.52, 0.355));
	vec3 paint = clamp(t / mean, vec3(0.02), vec3(2.0));
	ALBEDO = tone * mix(vec3(dot(paint, vec3(0.333))), paint, 0.55 * blush);
	// Soften the baked shadows where they meet the runtime key light.
	ALBEDO = mix(ALBEDO, tone, 0.16);
	EMISSION = ALBEDO * 0.045;
	ROUGHNESS = 0.69;
	SPECULAR = 0.35;
	NORMAL_MAP = texture(bump_map, UV).rgb;
	NORMAL_MAP_DEPTH = 0.3;
	RIM = 0.12;
	RIM_TINT = 0.6;
}
