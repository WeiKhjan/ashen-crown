shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
// Ground contact, enamel team rim, forward chevron and rotating selection gilding.
uniform vec3 tint : source_color;
uniform bool selected = false;
uniform bool spent = false;
uniform bool boss = false;

// Preserve the team marker when wading, including a cancelled move back to a ford.
void vertex() {
	VERTEX.y += max(0.0, -0.15 - MODEL_MATRIX[3].y);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float aa = max(fwidth(d), 0.006);
	float band = 1.0 - smoothstep(0.042, 0.042 + aa, abs(d - 0.73));
	float key = 1.0 - smoothstep(0.066, 0.066 + aa, abs(d - 0.73));
	vec3 team = spent ? tint * 0.38 : tint;
	vec3 c = mix(vec3(0.012, 0.016, 0.024), team * (1.1 + 0.65 * band), band);
	float alpha = max(0.58 * (1.0 - smoothstep(0.1, 0.74, d)), key);
	float tip = max(abs(p.x) * 0.96 + p.y - 0.99, 0.75 - p.y);
	float mark = 1.0 - smoothstep(0.0, aa, tip);
	if (selected || boss) {
		float phase = selected ? TIME * 1.7 : 0.0;
		float a = atan(p.y, p.x + 0.0001);
		float trim = (1.0 - smoothstep(0.018, 0.018 + aa, abs(d - 0.89))) * smoothstep(0.1, 0.32, cos(6.0 * a + phase));
		mark = max(mark, trim);
	}
	ALBEDO = mix(c, selected || boss ? vec3(2.4, 1.65, 0.44) : team * 2.0, mark);
	ALPHA = max(alpha, mark);
}
