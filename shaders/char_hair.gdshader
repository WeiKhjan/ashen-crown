shader_type spatial;
render_mode cull_disabled;
// The modelled long hair, buns and beards: strands from the texture, colour from the dye.
uniform vec3 dye : source_color = vec3(0.3, 0.2, 0.1);
uniform sampler2D strands : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D bump_map : hint_normal, repeat_enable, filter_linear_mipmap;

// The Compatibility renderer shades in sRGB, the others in linear light.
vec3 ink(vec3 c) {
	return OUTPUT_IS_SRGB ? c : pow(c, vec3(2.2));
}

void fragment() {
	vec3 t = texture(strands, UV).rgb;
	float l = dot(t, vec3(0.3, 0.6, 0.1));
	l = OUTPUT_IS_SRGB ? l * l : l;
	vec3 dull = mix(dye, vec3(dot(dye, vec3(0.3, 0.6, 0.1))), 0.3) * 0.85;
	ALBEDO = dull * clamp(0.35 + l * 5.0, 0.3, 1.1);
	ROUGHNESS = 0.62;
	SPECULAR = 0.35;
	NORMAL_MAP = texture(bump_map, UV).rgb;
	NORMAL_MAP_DEPTH = 0.8;
	RIM = 0.2;
	RIM_TINT = 0.8;
}
