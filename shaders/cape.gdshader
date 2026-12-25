shader_type spatial;
render_mode cull_disabled;
// A cloak hung from the shoulders. Vertex colour is the dye; UV2.x is how freely it sways here.
uniform sampler2D weave : hint_normal, repeat_enable, filter_linear_mipmap;
uniform float gust = 1.0;
varying float hang;

void vertex() {
	hang = UV2.x;
	float phase = TIME * 2.1 + UV.x * 4.0 + NODE_POSITION_WORLD.x * 1.7 + NODE_POSITION_WORLD.z;
	float free = hang * hang * gust;
	VERTEX.z -= free * (0.05 + 0.05 * sin(phase));
	VERTEX.x += free * 0.035 * sin(phase * 0.7 + 1.3);
}

// The Compatibility renderer shades in sRGB, the others in linear light.
vec3 ink(vec3 c) {
	return OUTPUT_IS_SRGB ? c : pow(c, vec3(2.2));
}

void fragment() {
	vec3 dye = ink(COLOR.rgb);
	float grime = texture(weave, UV * 2.0).r * 0.6 + texture(weave, UV * 7.0).g * 0.4;
	float mud = smoothstep(0.8, 1.0, hang) * (0.25 + 0.5 * grime);
	ALBEDO = mix(dye * (0.75 + 0.45 * grime), ink(vec3(0.31, 0.27, 0.225)), mud);
	if (!FRONT_FACING) {
		ALBEDO *= 0.5;
	}
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
	NORMAL_MAP = texture(weave, UV * 18.0).rgb;
	NORMAL_MAP_DEPTH = 0.7;
	RIM = 0.25;
	RIM_TINT = 0.7;
}
