shader_type spatial;
render_mode unshaded, blend_add, shadows_disabled, cull_disabled, depth_draw_never;
uniform vec3 light_color : source_color;
varying float sparkle;

void vertex() {
	vec3 center = MODEL_MATRIX[3].xyz;
	float phase = TIME * 1.9 + dot(center, vec3(2.0, 1.0, 3.0));
	sparkle = COLOR.a * (0.6 + 0.4 * sin(phase));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX.xy += vec2(0.15 * cos(phase), 0.08 * sin(phase));
}
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float core = 1.0 - smoothstep(0.0, 0.22, r);
	ALBEDO = light_color * (1.1 + core * 2.4);
	ALPHA = sparkle * (core + 0.3 * pow(max(0.0, 1.0 - r), 2.0));
}
