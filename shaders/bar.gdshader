shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_test_disabled;
uniform float frac = 1.0;
uniform float trail = 1.0;
uniform vec3 tint : source_color;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	vec2 p = abs(UV - 0.5);
	float x = (UV.x - 0.026) / 0.948;
	vec3 color = x < frac ? tint * (1.7 - UV.y * 0.9) : (x < trail ? vec3(1.6, 0.96, 0.5) : vec3(0.05, 0.04, 0.05));
	float edge = max(p.x / 0.474, p.y / 0.34);
	ALBEDO = mix(color, vec3(0.008, 0.008, 0.018), smoothstep(0.88, 1.1, edge));
	ALPHA = 1.0 - smoothstep(0.47, 0.5, p.x + p.y * 0.04);
}
